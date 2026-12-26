#!/usr/bin/env python3
"""L4 Automated Visual & WCAG 2.1 Contrast Auditor for Unruly Words (v8.0).

Audits all PNG screenshots in a target gallery directory across 5 quality gates:
1. Resolution check (default 1280x720).
2. Anti-black / anti-white / monochrome dead-screen detection (luminance mean,
   std dev, extreme dark/bright pixel ratios, dynamic range).
3. Luminance distribution health (p5/p50/p95 envelope) & HSV color saturation
   over-exposure warning.
4. Edge / HUD occupancy heuristic estimation (guards against 2D UI over-occluding
   the main 3D desk viewport).
5. Key text / high-contrast region WCAG 2.1 relative luminance contrast sampling
   with AA (4.5:1) and Large-Text (3.0:1) evaluation.

Generates an HD visual overview contact sheet (`contact_sheet.png`) and an
optional structured JSON report (`--json`). Returns a non-zero exit code when
any hard failure occurs (missing/empty directory, corrupt image, resolution
mismatch, or pure-black/pure-white/monochrome dead screen).
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import math
import os
from pathlib import Path
import sys
import tempfile
from typing import Any

from PIL import Image, ImageDraw, ImageFont

try:
    import numpy as np

    HAS_NUMPY = True
except ImportError:  # pragma: no cover - stdlib/Pillow fallback when numpy absent
    np = None  # type: ignore[assignment]
    HAS_NUMPY = False


REPO_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_GALLERY_DIR = REPO_ROOT / "build" / "v8_gallery"

# Contact sheet palette (warm dark editorial studio theme)
BG_CANVAS = (22, 20, 24)
BG_HEADER = (32, 28, 34)
BG_CARD = (38, 34, 40)
BG_THUMB_FRAME = (16, 15, 18)
TEXT_PRIMARY = (247, 241, 229)   # #F7F1E5 warm cotton paper
TEXT_SECONDARY = (196, 186, 172)
TEXT_MUTED = (142, 133, 122)

BADGE_COLORS: dict[str, tuple[tuple[int, int, int], tuple[int, int, int]]] = {
    "PASS": ((46, 125, 79), (247, 241, 229)),
    "WARN": ((204, 126, 34), (24, 18, 12)),
    "FAIL": ((198, 56, 43), (255, 248, 242)),
}

MODAL_FILENAME_HINTS = (
    "title",
    "drawer",
    "journal",
    "receipt",
    "finale",
    "seal",
    "coplay",
    "codex",
    "settings",
    "crisis",
)


def atomic_write_json(path: Path, payload: dict[str, Any]) -> None:
    """Atomically write JSON report to disk."""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(
        prefix=f".{path.name}.",
        suffix=".tmp",
        dir=str(path.parent),
    )
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def load_font(size: int, bold: bool = False, mono: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    """Load a crisp TrueType/OpenType font with safe fallbacks."""
    candidates: list[Path] = []
    if mono:
        candidates.extend([
            Path("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"),
            Path("/usr/share/fonts/truetype/noto/NotoSansMono-Bold.ttf"),
            Path("/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf"),
        ])
    if bold:
        candidates.extend([
            Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
            Path("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"),
            Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"),
        ])
    else:
        candidates.extend([
            Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
            Path("/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"),
            Path("/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf"),
        ])
    candidates.append(PROJECT_ROOT / "assets" / "fonts" / "PaperDesk.ttf")

    for font_path in candidates:
        if font_path.is_file():
            try:
                return ImageFont.truetype(str(font_path), size=size)
            except OSError:
                continue
    return ImageFont.load_default()


def _srgb_lut_256() -> list[float]:
    """Precompute exact WCAG 2.1 sRGB [0..255] -> linear channel luminance table."""
    lut: list[float] = []
    for i in range(256):
        c = i / 255.0
        if c <= 0.04045:
            lut.append(c / 12.92)
        else:
            lut.append(((c + 0.055) / 1.055) ** 2.4)
    return lut


SRGB_LIN_LUT = _srgb_lut_256()


def wcag_ratio(l_a: float, l_b: float) -> float:
    """Compute W3C WCAG 2.1 contrast ratio between two relative luminances."""
    lighter = max(l_a, l_b)
    darker = min(l_a, l_b)
    return (lighter + 0.05) / (darker + 0.05)


def _percentile_sorted(sorted_vals: list[float], q: float) -> float:
    """Compute percentile q in [0, 100] from a non-empty pre-sorted list."""
    if not sorted_vals:
        return 0.0
    if len(sorted_vals) == 1:
        return sorted_vals[0]
    pos = (q / 100.0) * (len(sorted_vals) - 1)
    lo = int(math.floor(pos))
    hi = int(math.ceil(pos))
    if lo == hi:
        return sorted_vals[lo]
    frac = pos - lo
    return sorted_vals[lo] * (1.0 - frac) + sorted_vals[hi] * frac


def _analyze_pixels_numpy(im_rgb: Image.Image, alpha_min_max: tuple[int, int]) -> dict[str, Any]:
    """Fast vectorized numpy implementation of all pixel, HUD, and WCAG metrics."""
    assert np is not None
    u8 = np.asarray(im_rgb, dtype=np.uint8)
    h, w, _ = u8.shape

    lut = np.array(SRGB_LIN_LUT, dtype=np.float64)
    lin = lut[u8]
    lum = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]

    lum_mean = float(lum.mean())
    lum_std = float(lum.std())
    dark_ratio = float((lum < 0.005).mean())
    bright_ratio = float((lum > 0.960).mean())

    p1, p5, p25, p50, p75, p95, p99 = [
        float(x) for x in np.percentile(lum, [1, 5, 25, 50, 75, 95, 99])
    ]

    rgb_f = u8.astype(np.float32) / 255.0
    rgb_channel_std_max = float(max(rgb_f[..., c].std() for c in range(3)))

    # HSV saturation & over-exposure metrics
    maxc = rgb_f.max(axis=-1)
    minc = rgb_f.min(axis=-1)
    sat = np.where(maxc > 1e-6, (maxc - minc) / np.maximum(maxc, 1e-6), 0.0)
    lit_mask = maxc >= 0.15
    if np.any(lit_mask):
        lit_sat = sat[lit_mask]
        sat_mean_lit = float(lit_sat.mean())
        sat_p95_lit = float(np.percentile(lit_sat, 95))
    else:
        sat_mean_lit = 0.0
        sat_p95_lit = 0.0
    oversat_ratio = float(((sat > 0.85) & (maxc >= 0.25)).mean())

    # Gradient & flat-pixel maps for HUD occupancy + WCAG glyph patch sampling
    gx = np.abs(np.diff(lum, axis=1, append=lum[:, -1:]))
    gy = np.abs(np.diff(lum, axis=0, append=lum[-1:, :]))
    grad = gx + gy
    sharp_edge = grad > 0.06
    edge_pixel_ratio = float(sharp_edge.mean())

    u16 = u8.astype(np.int16)
    dx_u8 = np.zeros((h, w), dtype=np.int16)
    dy_u8 = np.zeros((h, w), dtype=np.int16)
    if w > 1:
        dx_u8[:, :-1] = np.abs(u16[:, 1:] - u16[:, :-1]).max(axis=-1)
    if h > 1:
        dy_u8[:-1, :] = np.abs(u16[1:, :] - u16[:-1, :]).max(axis=-1)
    flat_px = (dx_u8 <= 1) & (dy_u8 <= 1)

    tile = 16
    th = max(1, h // tile)
    tw = max(1, w // tile)
    if h >= tile and w >= tile:
        ch, cw = th * tile, tw * tile
        lum_t = lum[:ch, :cw].reshape(th, tile, tw, tile).transpose(0, 2, 1, 3).reshape(th, tw, tile * tile)
        grad_t = grad[:ch, :cw].reshape(th, tile, tw, tile).transpose(0, 2, 1, 3).reshape(th, tw, tile * tile)
        edge_t = sharp_edge[:ch, :cw].reshape(th, tile, tw, tile).transpose(0, 2, 1, 3).mean(axis=(-2, -1))
        flat_t = flat_px[:ch, :cw].reshape(th, tile, tw, tile).transpose(0, 2, 1, 3).mean(axis=(-2, -1))
        val_t = maxc[:ch, :cw].reshape(th, tile, tw, tile).transpose(0, 2, 1, 3).mean(axis=(-2, -1))

        # Perimeter HUD zone vs 3D Desk Core zone
        yy = (np.arange(th) + 0.5) / th
        xx = (np.arange(tw) + 0.5) / tw
        grid_y, grid_x = np.meshgrid(yy, xx, indexing="ij")
        perimeter_mask = (grid_y < 0.12) | (grid_y > 0.86) | (grid_x < 0.10) | (grid_x > 0.90)
        core_mask = ~perimeter_mask

        t_std = lum_t.std(axis=-1)
        t_p90 = np.percentile(lum_t, 90, axis=-1)
        t_p10 = np.percentile(lum_t, 10, axis=-1)
        t_cr = (t_p90 + 0.05) / (t_p10 + 0.05)

        # Perimeter HUD widgets (text/icons/buttons in safe margin)
        perimeter_widget = perimeter_mask & ((edge_t > 0.045) | ((t_cr >= 2.8) & (flat_t > 0.45)))

        # Axis-aligned opaque UI chrome bars spanning rows in top/bottom perimeter
        uniform_lit_tile = (flat_t > 0.72) & (t_std < 0.005) & (val_t > 0.10)
        row_uniform_frac = uniform_lit_tile.mean(axis=1, keepdims=True)
        chrome_bar_tile = perimeter_mask & uniform_lit_tile & (row_uniform_frac >= 0.75)

        hud_tile_mask = perimeter_widget | chrome_bar_tile
        hud_estimated_ratio = float(hud_tile_mask.mean())
        perimeter_hud_activity = float(hud_tile_mask[perimeter_mask].mean()) if np.any(perimeter_mask) else 0.0
        core_flat_ratio = float(((flat_t > 0.70) & (t_std < 0.006))[core_mask].mean()) if np.any(core_mask) else 0.0

        # WCAG 2.1 Bimodal Text / High-Contrast Patch Sampling
        grad_mean = grad_t.mean(axis=-1)
        grad_max = grad_t.max(axis=-1)
        stroke_candidates = (grad_mean >= 0.020) & (grad_max >= 0.12)

        sampled_crs: list[float] = []
        low_contrast_glyph_suspects = 0
        high_freq_glyph_total = 0

        cand_indices = np.argwhere(stroke_candidates)
        for iy, ix in cand_indices:
            patch_vals = lum_t[iy, ix]
            mid = 0.5 * (t_p90[iy, ix] + t_p10[iy, ix])
            hi_vals = patch_vals[patch_vals >= mid]
            lo_vals = patch_vals[patch_vals < mid]
            # Require genuine foreground/background stroke area (>=12% each)
            if hi_vals.size < 30 or lo_vals.size < 30:
                continue
            l_hi = float(np.percentile(hi_vals, 75))
            l_lo = float(np.percentile(lo_vals, 25))
            cr_val = wcag_ratio(l_hi, l_lo)
            if grad_mean[iy, ix] >= 0.035 and cr_val >= 1.25:
                high_freq_glyph_total += 1
                if cr_val < 3.0:
                    low_contrast_glyph_suspects += 1
            if cr_val >= 1.50:
                sampled_crs.append(cr_val)
    else:
        # Tiny image fallback
        hud_estimated_ratio = 0.0
        perimeter_hud_activity = 0.0
        core_flat_ratio = 0.0
        cr_global = wcag_ratio(p95, p5)
        sampled_crs = [cr_global] if cr_global >= 1.5 else []
        low_contrast_glyph_suspects = 0
        high_freq_glyph_total = 0

    return {
        "alpha_min": alpha_min_max[0],
        "alpha_max": alpha_min_max[1],
        "lum_mean": lum_mean,
        "lum_std": lum_std,
        "dark_pixel_ratio": dark_ratio,
        "bright_pixel_ratio": bright_ratio,
        "lum_p1": p1,
        "lum_p5": p5,
        "lum_p25": p25,
        "lum_p50": p50,
        "lum_p75": p75,
        "lum_p95": p95,
        "lum_p99": p99,
        "rgb_channel_std_max": rgb_channel_std_max,
        "sat_mean_lit": sat_mean_lit,
        "sat_p95_lit": sat_p95_lit,
        "oversat_pixel_ratio": oversat_ratio,
        "edge_pixel_ratio": edge_pixel_ratio,
        "hud_estimated_ratio": hud_estimated_ratio,
        "perimeter_hud_activity": perimeter_hud_activity,
        "core_flat_ratio": core_flat_ratio,
        "sampled_crs": sampled_crs,
        "low_contrast_glyph_suspects": low_contrast_glyph_suspects,
        "high_freq_glyph_total": high_freq_glyph_total,
    }


def _analyze_pixels_stdlib(im_rgb: Image.Image, alpha_min_max: tuple[int, int]) -> dict[str, Any]:
    """Pure Python + Pillow fallback when numpy is unavailable."""
    w, h = im_rgb.size
    pixels = list(im_rgb.getdata())
    n = max(1, len(pixels))

    lums: list[float] = [0.0] * len(pixels)
    lit_sats: list[float] = []
    dark_count = 0
    bright_count = 0
    oversat_count = 0

    sum_r = sum_g = sum_b = 0.0
    sum_r2 = sum_g2 = sum_b2 = 0.0
    lut = SRGB_LIN_LUT

    for idx, (r, g, b) in enumerate(pixels):
        lv = 0.2126 * lut[r] + 0.7152 * lut[g] + 0.0722 * lut[b]
        lums[idx] = lv
        if lv < 0.005:
            dark_count += 1
        elif lv > 0.960:
            bright_count += 1

        rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
        sum_r += rf
        sum_g += gf
        sum_b += bf
        sum_r2 += rf * rf
        sum_g2 += gf * gf
        sum_b2 += bf * bf

        maxc = max(rf, gf, bf)
        minc = min(rf, gf, bf)
        s = (maxc - minc) / maxc if maxc > 1e-6 else 0.0
        if maxc >= 0.15:
            lit_sats.append(s)
        if s > 0.85 and maxc >= 0.25:
            oversat_count += 1

    lum_mean = sum(lums) / n
    lum_var = sum((x - lum_mean) ** 2 for x in lums) / n
    lum_std = math.sqrt(max(0.0, lum_var))

    std_r = math.sqrt(max(0.0, sum_r2 / n - (sum_r / n) ** 2))
    std_g = math.sqrt(max(0.0, sum_g2 / n - (sum_g / n) ** 2))
    std_b = math.sqrt(max(0.0, sum_b2 / n - (sum_b / n) ** 2))

    sorted_lums = sorted(lums)
    sorted_sats = sorted(lit_sats)

    tile = 16
    th, tw = h // tile, w // tile
    sampled_crs: list[float] = []
    hud_tiles = 0
    perim_tiles = 0
    perim_hud_tiles = 0
    sharp_edges = 0

    for ty in range(th):
        for tx in range(tw):
            patch: list[float] = []
            grad_sum = 0.0
            grad_max = 0.0
            edge_cnt = 0
            for py in range(ty * tile, (ty + 1) * tile):
                row_off = py * w
                for px in range(tx * tile, (tx + 1) * tile):
                    cur = lums[row_off + px]
                    nxt_x = lums[row_off + min(w - 1, px + 1)]
                    nxt_y = lums[min(h - 1, py + 1) * w + px]
                    g = abs(nxt_x - cur) + abs(nxt_y - cur)
                    grad_sum += g
                    if g > grad_max:
                        grad_max = g
                    if g > 0.06:
                        edge_cnt += 1
                    patch.append(cur)
            sharp_edges += edge_cnt
            patch_sorted = sorted(patch)
            p10 = _percentile_sorted(patch_sorted, 10)
            p90 = _percentile_sorted(patch_sorted, 90)
            fy = (ty + 0.5) / max(1, th)
            fx = (tx + 0.5) / max(1, tw)
            is_perim = fy < 0.12 or fy > 0.86 or fx < 0.10 or fx > 0.90
            if is_perim:
                perim_tiles += 1
                if (edge_cnt / 256.0) > 0.045:
                    hud_tiles += 1
                    perim_hud_tiles += 1
            if (grad_sum / 256.0) >= 0.020 and grad_max >= 0.12:
                mid = 0.5 * (p90 + p10)
                hi = [v for v in patch_sorted if v >= mid]
                lo = [v for v in patch_sorted if v < mid]
                if len(hi) >= 30 and len(lo) >= 30:
                    cr_val = wcag_ratio(_percentile_sorted(hi, 75), _percentile_sorted(lo, 25))
                    if cr_val >= 1.5:
                        sampled_crs.append(cr_val)

    total_tiles = max(1, th * tw)
    return {
        "alpha_min": alpha_min_max[0],
        "alpha_max": alpha_min_max[1],
        "lum_mean": lum_mean,
        "lum_std": lum_std,
        "dark_pixel_ratio": dark_count / n,
        "bright_pixel_ratio": bright_count / n,
        "lum_p1": _percentile_sorted(sorted_lums, 1),
        "lum_p5": _percentile_sorted(sorted_lums, 5),
        "lum_p25": _percentile_sorted(sorted_lums, 25),
        "lum_p50": _percentile_sorted(sorted_lums, 50),
        "lum_p75": _percentile_sorted(sorted_lums, 75),
        "lum_p95": _percentile_sorted(sorted_lums, 95),
        "lum_p99": _percentile_sorted(sorted_lums, 99),
        "rgb_channel_std_max": max(std_r, std_g, std_b),
        "sat_mean_lit": (sum(lit_sats) / len(lit_sats)) if lit_sats else 0.0,
        "sat_p95_lit": _percentile_sorted(sorted_sats, 95) if sorted_sats else 0.0,
        "oversat_pixel_ratio": oversat_count / n,
        "edge_pixel_ratio": sharp_edges / max(1, th * tw * 256),
        "hud_estimated_ratio": hud_tiles / total_tiles,
        "perimeter_hud_activity": perim_hud_tiles / max(1, perim_tiles),
        "core_flat_ratio": 0.0,
        "sampled_crs": sampled_crs,
        "low_contrast_glyph_suspects": 0,
        "high_freq_glyph_total": 0,
    }


def audit_single_image(
    png_path: Path,
    expected_width: int = 1280,
    expected_height: int = 720,
) -> dict[str, Any]:
    """Run all 5 L4 visual & WCAG checks on a single screenshot."""
    hard_failures: list[str] = []
    warnings: list[str] = []

    try:
        with Image.open(png_path) as im:
            im.load()
            width, height = im.size
            mode = im.mode
            if "A" in im.getbands():
                alpha_extrema = im.getchannel("A").getextrema()
                alpha_min_max = (int(alpha_extrema[0]), int(alpha_extrema[1]))
                rgba = im.convert("RGBA")
                bg = Image.new("RGBA", rgba.size, (0, 0, 0, 255))
                im_rgb = Image.alpha_composite(bg, rgba).convert("RGB")
            else:
                alpha_min_max = (255, 255)
                im_rgb = im.convert("RGB")
    except Exception as exc:
        return {
            "file": png_path.name,
            "path": str(png_path),
            "status": "FAIL",
            "hard_failures": [f"corrupt_or_unreadable_png: {exc}"],
            "warnings": [],
            "checks": {},
        }

    raw = (
        _analyze_pixels_numpy(im_rgb, alpha_min_max)
        if HAS_NUMPY
        else _analyze_pixels_stdlib(im_rgb, alpha_min_max)
    )

    # 1. Resolution check
    res_ok = (width == expected_width) and (height == expected_height)
    if not res_ok:
        hard_failures.append(
            f"resolution_mismatch: got {width}x{height}, expected {expected_width}x{expected_height}"
        )

    # 2. Dead-screen check (pure black / pure white / transparent / monochrome)
    lum_mean = raw["lum_mean"]
    lum_std = raw["lum_std"]
    dark_ratio = raw["dark_pixel_ratio"]
    bright_ratio = raw["bright_pixel_ratio"]
    dyn_range = raw["lum_p99"] - raw["lum_p1"]

    dead_reason: str | None = None
    if raw["alpha_max"] == 0:
        dead_reason = "fully_transparent_frame (alpha_max=0)"
    elif lum_mean < 0.008 or (dark_ratio > 0.985 and lum_std < 0.015):
        dead_reason = f"pure_black_dead_screen (lum_mean={lum_mean:.4f}, dark={dark_ratio:.1%})"
    elif lum_mean > 0.985 or (bright_ratio > 0.985 and lum_std < 0.015):
        dead_reason = f"pure_white_dead_screen (lum_mean={lum_mean:.4f}, bright={bright_ratio:.1%})"
    elif (lum_std < 0.004 and raw["rgb_channel_std_max"] < 0.006) or dyn_range < 0.010:
        dead_reason = f"monochrome_flat_dead_screen (lum_std={lum_std:.4f}, p99-p1={dyn_range:.4f})"

    if dead_reason is not None:
        hard_failures.append(dead_reason)

    # 3. Luminance distribution health & saturation over-exposure
    p5, p50, p95 = raw["lum_p5"], raw["lum_p50"], raw["lum_p95"]
    oversat_ratio = raw["oversat_pixel_ratio"]
    sat_mean_lit = raw["sat_mean_lit"]

    lum_health_issues: list[str] = []
    if dead_reason is None:
        if p95 < 0.10 or lum_mean < 0.020:
            lum_health_issues.append(f"underexposed_distribution (mean={lum_mean:.3f}, p95={p95:.3f})")
        if p5 > 0.82 or (p50 > 0.88 and bright_ratio > 0.55):
            lum_health_issues.append(f"overexposed_distribution (p5={p5:.3f}, p50={p50:.3f}, bright={bright_ratio:.1%})")
        if (p95 - p5) < 0.08:
            lum_health_issues.append(f"compressed_tonal_range (p95-p5={p95 - p5:.3f})")

    sat_warn = oversat_ratio > 0.12 or sat_mean_lit > 0.72
    if sat_warn:
        lum_health_issues.append(
            f"saturation_overexposure (oversat_px={oversat_ratio:.1%}, lit_sat_mean={sat_mean_lit:.2f})"
        )
    warnings.extend(lum_health_issues)

    # 4. Edge / HUD occupancy heuristic
    name_lower = png_path.stem.lower()
    is_modal_shot = any(hint in name_lower for hint in MODAL_FILENAME_HINTS)
    hud_ratio = raw["hud_estimated_ratio"]
    edge_ratio = raw["edge_pixel_ratio"]
    hud_warn_limit = 0.42 if is_modal_shot else 0.28

    hud_ok = True
    if hud_ratio > hud_warn_limit:
        hud_ok = False
        warnings.append(
            f"hud_over_occlusion (hud_est={hud_ratio:.1%} > {hud_warn_limit:.0%} limit)"
        )
    elif edge_ratio > 0.26:
        hud_ok = False
        warnings.append(f"excessive_edge_clutter (edge_px={edge_ratio:.1%})")

    # 5. WCAG 2.1 relative luminance contrast sampling
    crs_sorted = sorted(raw["sampled_crs"])
    sample_n = len(crs_sorted)
    if sample_n > 0:
        wcag_median = _percentile_sorted(crs_sorted, 50)
        wcag_rep_p75 = _percentile_sorted(crs_sorted, 75)
        wcag_p90 = _percentile_sorted(crs_sorted, 90)
        wcag_max = crs_sorted[-1]
        aa_45_rate = sum(1 for c in crs_sorted if c >= 4.5) / sample_n
        lg_30_rate = sum(1 for c in crs_sorted if c >= 3.0) / sample_n
    else:
        wcag_median = 1.0
        wcag_rep_p75 = 1.0
        wcag_p90 = 1.0
        wcag_max = wcag_ratio(p95, p5)
        aa_45_rate = 0.0
        lg_30_rate = 0.0

    aa_45_pass = sample_n >= 4 and wcag_rep_p75 >= 4.5
    large_30_pass = sample_n >= 4 and wcag_rep_p75 >= 3.0 and wcag_median >= 2.8

    if sample_n >= 4 and wcag_rep_p75 >= 7.0 and wcag_median >= 4.5:
        wcag_grade = "AAA"
    elif aa_45_pass:
        wcag_grade = "AA"
    elif large_30_pass:
        wcag_grade = "AA-LARGE"
    else:
        wcag_grade = "LOW"

    low_glyph_frac = (
        raw["low_contrast_glyph_suspects"] / raw["high_freq_glyph_total"]
        if raw["high_freq_glyph_total"] >= 10
        else 0.0
    )

    if dead_reason is None:
        if sample_n < 4:
            warnings.append(f"wcag_insufficient_contrast_regions (patches={sample_n})")
        elif not large_30_pass:
            warnings.append(
                f"wcag_below_large_text_3_0 (rep={wcag_rep_p75:.2f}:1, med={wcag_median:.2f}:1)"
            )
        elif not aa_45_pass:
            warnings.append(
                f"wcag_below_aa_4_5 (rep={wcag_rep_p75:.2f}:1 < 4.5:1; large_text_3_0=PASS)"
            )
        elif low_glyph_frac > 0.40:
            warnings.append(
                f"wcag_low_contrast_subtext_cluster ({low_glyph_frac:.0%} high-freq patches < 3.0:1)"
            )

    if hard_failures:
        status = "FAIL"
    elif warnings:
        status = "WARN"
    else:
        status = "PASS"

    return {
        "file": png_path.name,
        "path": str(png_path),
        "status": status,
        "hard_failures": hard_failures,
        "warnings": warnings,
        "checks": {
            "resolution": {
                "pass": res_ok,
                "width": width,
                "height": height,
                "expected_width": expected_width,
                "expected_height": expected_height,
                "mode": mode,
            },
            "dead_screen": {
                "pass": dead_reason is None,
                "reason": dead_reason,
                "lum_mean": round(lum_mean, 4),
                "lum_std": round(lum_std, 4),
                "dark_pixel_ratio": round(dark_ratio, 4),
                "bright_pixel_ratio": round(bright_ratio, 4),
                "dynamic_range_p99_p1": round(dyn_range, 4),
            },
            "luminance_saturation": {
                "pass": len(lum_health_issues) == 0,
                "lum_p5": round(p5, 4),
                "lum_p25": round(raw["lum_p25"], 4),
                "lum_p50": round(p50, 4),
                "lum_p75": round(raw["lum_p75"], 4),
                "lum_p95": round(p95, 4),
                "sat_mean_lit": round(sat_mean_lit, 4),
                "sat_p95_lit": round(raw["sat_p95_lit"], 4),
                "oversat_pixel_ratio": round(oversat_ratio, 4),
                "saturation_overexposed": sat_warn,
            },
            "hud_occupancy": {
                "pass": hud_ok,
                "is_modal_context": is_modal_shot,
                "hud_estimated_ratio": round(hud_ratio, 4),
                "hud_warn_limit": round(hud_warn_limit, 4),
                "perimeter_hud_activity": round(raw["perimeter_hud_activity"], 4),
                "edge_pixel_ratio": round(edge_ratio, 4),
                "desk_3d_visibility_est": round(max(0.0, 1.0 - hud_ratio), 4),
            },
            "wcag_contrast": {
                "grade": wcag_grade,
                "aa_4_5_pass": aa_45_pass,
                "large_3_0_pass": large_30_pass,
                "sample_patch_count": sample_n,
                "rep_contrast_p75": round(wcag_rep_p75, 2),
                "median_contrast_p50": round(wcag_median, 2),
                "headline_contrast_p90": round(wcag_p90, 2),
                "max_contrast": round(wcag_max, 2),
                "aa_4_5_patch_ratio": round(aa_45_rate, 4),
                "large_3_0_patch_ratio": round(lg_30_rate, 4),
            },
        },
    }


def _truncate_text(draw: ImageDraw.ImageDraw, text: str, font: Any, max_px: int) -> str:
    """Truncate text with ellipsis so rendered width stays <= max_px."""
    bbox = draw.textbbox((0, 0), text, font=font)
    if (bbox[2] - bbox[0]) <= max_px:
        return text
    ell = "..."
    lo, hi = 0, len(text)
    best = ell
    while lo <= hi:
        mid = (lo + hi) // 2
        cand = text[:mid].rstrip() + ell
        cb = draw.textbbox((0, 0), cand, font=font)
        if (cb[2] - cb[0]) <= max_px:
            best = cand
            lo = mid + 1
        else:
            hi = mid - 1
    return best


def render_contact_sheet(
    results: list[dict[str, Any]],
    out_path: Path,
    cols_override: int | None = None,
) -> None:
    """Render an HD visual contact sheet summarizing all audited screenshots."""
    n = len(results)
    if cols_override is not None and cols_override > 0:
        cols = min(cols_override, max(1, n))
    elif n <= 2:
        cols = max(1, n)
    elif n <= 4:
        cols = 2
    elif n <= 9:
        cols = 3
    else:
        cols = 4

    rows = max(1, math.ceil(n / cols))

    thumb_w, thumb_h = 480, 270
    card_pad = 14
    meta_h = 108
    card_w = thumb_w + card_pad * 2
    card_h = thumb_h + card_pad * 2 + meta_h
    gap = 20
    margin = 24
    header_h = 92

    grid_w = cols * card_w + (cols - 1) * gap
    sheet_w = max(1024, grid_w + margin * 2)
    sheet_h = header_h + margin + rows * card_h + (rows - 1) * gap + margin

    sheet = Image.new("RGB", (sheet_w, sheet_h), BG_CANVAS)
    draw = ImageDraw.Draw(sheet)

    font_title = load_font(22, bold=True)
    font_sub = load_font(14, bold=False)
    font_name = load_font(15, bold=True)
    font_badge = load_font(13, bold=True, mono=True)
    font_meta = load_font(13, bold=False, mono=True)
    font_note = load_font(12, bold=False)

    # Header bar
    draw.rectangle([0, 0, sheet_w, header_h], fill=BG_HEADER)
    draw.line([(0, header_h), (sheet_w, header_h)], fill=(68, 60, 72), width=2)

    pass_cnt = sum(1 for r in results if r["status"] == "PASS")
    warn_cnt = sum(1 for r in results if r["status"] == "WARN")
    fail_cnt = sum(1 for r in results if r["status"] == "FAIL")
    overall = "FAIL" if fail_cnt > 0 else ("WARN" if warn_cnt > 0 else "PASS")

    draw.text(
        (margin, 18),
        "UNRULY WORDS v8.0  ·  L4 VISUAL & WCAG 2.1 CONTRAST AUDIT",
        fill=TEXT_PRIMARY,
        font=font_title,
    )
    summary_line = (
        f"Shots: {n}   |   PASS: {pass_cnt}   WARN: {warn_cnt}   FAIL: {fail_cnt}   |   "
        f"Target: 1280x720  ·  WCAG AA >= 4.5:1 / Large >= 3.0:1"
    )
    draw.text((margin, 54), summary_line, fill=TEXT_SECONDARY, font=font_sub)

    # Overall status pill in top-right
    pill_bg, pill_fg = BADGE_COLORS[overall]
    pill_label = f"GATE {overall}"
    pb = draw.textbbox((0, 0), pill_label, font=font_name)
    pw = (pb[2] - pb[0]) + 28
    ph = 34
    px0 = sheet_w - margin - pw
    py0 = 28
    draw.rounded_rectangle([px0, py0, px0 + pw, py0 + ph], radius=8, fill=pill_bg)
    draw.text((px0 + 14, py0 + 7), pill_label, fill=pill_fg, font=font_name)

    grid_x_offset = (sheet_w - grid_w) // 2

    for idx, item in enumerate(results):
        r_idx = idx // cols
        c_idx = idx % cols
        x0 = grid_x_offset + c_idx * (card_w + gap)
        y0 = header_h + margin + r_idx * (card_h + gap)
        x1 = x0 + card_w
        y1 = y0 + card_h

        status = item["status"]
        badge_bg, badge_fg = BADGE_COLORS.get(status, BADGE_COLORS["FAIL"])

        draw.rounded_rectangle([x0, y0, x1, y1], radius=10, fill=BG_CARD, outline=badge_bg, width=2)

        tx0 = x0 + card_pad
        ty0 = y0 + card_pad
        draw.rectangle([tx0, ty0, tx0 + thumb_w, ty0 + thumb_h], fill=BG_THUMB_FRAME)

        # Render fitted thumbnail
        try:
            with Image.open(item["path"]) as src_im:
                thumb = src_im.convert("RGB").copy()
                thumb.thumbnail((thumb_w, thumb_h), Image.Resampling.LANCZOS)
                ox = tx0 + (thumb_w - thumb.width) // 2
                oy = ty0 + (thumb_h - thumb.height) // 2
                sheet.paste(thumb, (ox, oy))
        except Exception:
            draw.text((tx0 + 16, ty0 + 120), "UNREADABLE PNG", fill=BADGE_COLORS["FAIL"][0], font=font_name)

        # Corner overlay status badge on thumbnail
        b_text = f" {status} "
        bb = draw.textbbox((0, 0), b_text, font=font_badge)
        bw = (bb[2] - bb[0]) + 14
        bh = 24
        bx0 = tx0 + thumb_w - bw - 8
        by0 = ty0 + 8
        draw.rounded_rectangle([bx0, by0, bx0 + bw, by0 + bh], radius=5, fill=badge_bg)
        draw.text((bx0 + 7, by0 + 4), b_text, fill=badge_fg, font=font_badge)

        # Metadata rows
        my = ty0 + thumb_h + 10
        checks = item.get("checks", {})
        res_info = checks.get("resolution", {})
        dead_info = checks.get("dead_screen", {})
        ls_info = checks.get("luminance_saturation", {})
        hud_info = checks.get("hud_occupancy", {})
        wcag_info = checks.get("wcag_contrast", {})

        res_tag = f"{res_info.get('width', '?')}x{res_info.get('height', '?')}"
        res_bb = draw.textbbox((0, 0), res_tag, font=font_meta)
        res_w = res_bb[2] - res_bb[0]

        fname = _truncate_text(draw, item["file"], font_name, thumb_w - res_w - 14)
        draw.text((tx0, my), fname, fill=TEXT_PRIMARY, font=font_name)
        draw.text((tx0 + thumb_w - res_w, my + 2), res_tag, fill=TEXT_MUTED, font=font_meta)

        if checks:
            lum_line = (
                f"Lum u={dead_info.get('lum_mean', 0.0):.3f} (s={dead_info.get('lum_std', 0.0):.3f}) "
                f"p5/50/95={ls_info.get('lum_p5', 0.0):.2f}/{ls_info.get('lum_p50', 0.0):.2f}/{ls_info.get('lum_p95', 0.0):.2f}"
            )
            aa_mark = "PASS" if wcag_info.get("aa_4_5_pass") else ("3.0+" if wcag_info.get("large_3_0_pass") else "LOW")
            wcag_line = (
                f"WCAG {wcag_info.get('rep_contrast_p75', 1.0):.1f}:1 "
                f"(med {wcag_info.get('median_contrast_p50', 1.0):.1f}) [{wcag_info.get('grade', 'LOW')}/{aa_mark}] "
                f"HUD {hud_info.get('hud_estimated_ratio', 0.0) * 100.0:.1f}%"
            )
        else:
            lum_line = "Lum: N/A (corrupt image)"
            wcag_line = "WCAG: N/A"

        draw.text((tx0, my + 25), _truncate_text(draw, lum_line, font_meta, thumb_w), fill=TEXT_SECONDARY, font=font_meta)
        draw.text((tx0, my + 46), _truncate_text(draw, wcag_line, font_meta, thumb_w), fill=TEXT_SECONDARY, font=font_meta)

        issues = item["hard_failures"] + item["warnings"]
        if issues:
            note_text = issues[0]
            if len(issues) > 1:
                note_text += f" (+{len(issues) - 1} more)"
            note_color = BADGE_COLORS["FAIL"][0] if item["hard_failures"] else BADGE_COLORS["WARN"][0]
        else:
            note_text = "All 5 L4 visual & WCAG 2.1 checks healthy"
            note_color = (124, 198, 152)

        draw.text((tx0, my + 70), _truncate_text(draw, note_text, font_note, thumb_w), fill=note_color, font=font_note)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_png = tempfile.mkstemp(prefix=f".{out_path.name}.", suffix=".png", dir=str(out_path.parent))
    os.close(fd)
    try:
        sheet.save(tmp_png, format="PNG", optimize=True)
        os.replace(tmp_png, out_path)
    except Exception:
        if os.path.exists(tmp_png):
            os.unlink(tmp_png)
        raise


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="L4 Automated Visual & WCAG 2.1 Contrast Auditor for Unruly Words."
    )
    parser.add_argument(
        "--dir",
        type=Path,
        default=DEFAULT_GALLERY_DIR,
        help=f"Directory containing PNG screenshots (default: {DEFAULT_GALLERY_DIR})",
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=None,
        help="Output path for contact_sheet.png (default: <dir>/contact_sheet.png)",
    )
    parser.add_argument(
        "--json",
        nargs="?",
        const="__DEFAULT__",
        default=None,
        help="Optional output path for JSON audit report (if flag given without path, writes <dir>/wcag_audit.json)",
    )
    parser.add_argument(
        "--width",
        type=int,
        default=1280,
        help="Expected screenshot width in pixels (default: 1280)",
    )
    parser.add_argument(
        "--height",
        type=int,
        default=720,
        help="Expected screenshot height in pixels (default: 720)",
    )
    parser.add_argument(
        "--cols",
        type=int,
        default=None,
        help="Optional column count override for contact sheet grid",
    )
    parser.add_argument(
        "--strict-warn",
        action="store_true",
        help="Return non-zero exit code on WARN as well as hard FAIL",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    gallery_dir: Path = args.dir.expanduser().resolve()
    out_path: Path = (
        args.out.expanduser().resolve()
        if args.out is not None
        else (gallery_dir / "contact_sheet.png").resolve()
    )

    json_path: Path | None = None
    if args.json == "__DEFAULT__":
        json_path = gallery_dir / "wcag_audit.json"
    elif args.json is not None:
        json_path = Path(args.json).expanduser().resolve()

    if not gallery_dir.is_dir():
        msg = f"[L4-AUDIT FAIL] Directory does not exist: {gallery_dir}"
        print(msg, file=sys.stderr)
        if json_path is not None:
            atomic_write_json(
                json_path,
                {
                    "ok": False,
                    "gate_status": "FAIL",
                    "error": "directory_not_found",
                    "directory": str(gallery_dir),
                    "total_images": 0,
                    "results": [],
                },
            )
        return 2

    excluded_Resolved = {
        out_path,
        (gallery_dir / "contact_sheet.png").resolve(),
    }
    png_files = sorted(
        p for p in gallery_dir.iterdir()
        if p.is_file() and p.suffix.lower() == ".png" and p.resolve() not in excluded_Resolved
    )

    if not png_files:
        msg = f"[L4-AUDIT FAIL] No auditable .png screenshots found in: {gallery_dir}"
        print(msg, file=sys.stderr)
        if json_path is not None:
            atomic_write_json(
                json_path,
                {
                    "ok": False,
                    "gate_status": "FAIL",
                    "error": "empty_directory",
                    "directory": str(gallery_dir),
                    "total_images": 0,
                    "results": [],
                },
            )
        return 2

    results: list[dict[str, Any]] = [
        audit_single_image(p, expected_width=args.width, expected_height=args.height)
        for p in png_files
    ]

    render_contact_sheet(results, out_path=out_path, cols_override=args.cols)

    pass_count = sum(1 for r in results if r["status"] == "PASS")
    warn_count = sum(1 for r in results if r["status"] == "WARN")
    fail_count = sum(1 for r in results if r["status"] == "FAIL")
    gate_ok = (fail_count == 0) and (not args.strict_warn or warn_count == 0)
    gate_status = "FAIL" if fail_count > 0 else ("WARN" if warn_count > 0 else "PASS")

    report: dict[str, Any] = {
        "schema": "unruly_words.l4_visual_wcag_audit.v8",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "ok": gate_ok,
        "gate_status": gate_status,
        "backend": "numpy+pillow" if HAS_NUMPY else "stdlib+pillow",
        "directory": str(gallery_dir),
        "contact_sheet": str(out_path),
        "expected_resolution": f"{args.width}x{args.height}",
        "summary": {
            "total": len(results),
            "pass": pass_count,
            "warn": warn_count,
            "fail": fail_count,
        },
        "results": results,
    }

    if json_path is not None:
        atomic_write_json(json_path, report)

    print(
        f"[L4-AUDIT {gate_status}] Audited {len(results)} screenshot(s) in {gallery_dir} "
        f"(PASS={pass_count}, WARN={warn_count}, FAIL={fail_count})"
    )
    for item in results:
        checks = item.get("checks", {})
        dead = checks.get("dead_screen", {})
        wcag = checks.get("wcag_contrast", {})
        hud = checks.get("hud_occupancy", {})
        notes = item["hard_failures"] + item["warnings"]
        note_str = f"  -> {'; '.join(notes)}" if notes else ""
        print(
            f"  [{item['status']:4s}] {item['file']:28s} "
            f"lum={dead.get('lum_mean', 0.0):.3f}±{dead.get('lum_std', 0.0):.3f}  "
            f"WCAG={wcag.get('rep_contrast_p75', 0.0):.2f}:1 ({wcag.get('grade', 'N/A')})  "
            f"HUD={hud.get('hud_estimated_ratio', 0.0) * 100.0:.1f}%{note_str}"
        )
    print(f"[L4-AUDIT] Contact sheet: {out_path}")
    if json_path is not None:
        print(f"[L4-AUDIT] JSON report:   {json_path}")

    return 0 if gate_ok else 1


if __name__ == "__main__":
    sys.exit(main())
