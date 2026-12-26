#!/usr/bin/env python3
"""Harmony Pass & 2D Asset Post-Processor for Unruly Words.

Idempotently processes raw PNGs in assets/textures/editorial_2d/:
1. Backs up originals into editorial_2d/_raw/ (never overwrites existing backups)
   and always reads from _raw/ so repeated runs never double-process.
2. Applies HSV smooth saturation clamping (S <= 0.55) and warm cotton paper
   texture integration (#F7F1E5).
3. Generates Polaroid framed variants (*_framed.png) for polaroid_*.png.
4. Generates smooth anti-aliased transparent cutouts (*_alpha.png) for
   note_doodle_*.png, postmark_stamp.png, and wax_seal_emblem.png.
5. Writes editorial_2d/manifest_2d.json and atomically merges into
   assets/models/asset_manifest.json.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import shutil
import tempfile
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

DEFAULT_EDITORIAL_DIR = Path("/home/dianrobot/pkson/unruly_words/assets/textures/editorial_2d")
DEFAULT_ASSET_MANIFEST = Path("/home/dianrobot/pkson/unruly_words/assets/models/asset_manifest.json")

WARM_COTTON_RGB = np.array([247.0, 241.0, 229.0], dtype=np.float32)  # #F7F1E5
POLAROID_BORDER_RGBA = (251, 247, 238, 255)  # #FBF7EE
POLAROID_OUTER_EDGE = (230, 221, 208, 255)
POLAROID_RECESS_DARK = (206, 195, 180, 255)
POLAROID_RECESS_LIGHT = (236, 228, 215, 255)
SHADOW_COLOR_RGB = (42, 32, 24)


def atomic_write_json(path: Path, data: Any) -> None:
    """Atomically write JSON to path using a temp file in the same directory."""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.write("\n")
        os.replace(tmp_path, path)
    except Exception:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)
        raise


def rgb_to_hsv(rgb: np.ndarray) -> np.ndarray:
    """Vectorized RGB [0, 1] -> HSV [0, 1] float32 conversion."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    delta = maxc - minc

    h = np.zeros_like(maxc)
    mask = delta > 1e-6
    inv_delta = np.where(mask, 1.0 / np.maximum(delta, 1e-6), 0.0)

    rc = (maxc - r) * inv_delta
    gc = (maxc - g) * inv_delta
    bc = (maxc - b) * inv_delta

    is_r = mask & (r == maxc)
    is_g = mask & (g == maxc) & ~is_r
    is_b = mask & ~is_r & ~is_g

    h = np.where(is_r, bc - gc, h)
    h = np.where(is_g, 2.0 + rc - bc, h)
    h = np.where(is_b, 4.0 + gc - rc, h)
    h = (h / 6.0) % 1.0

    s = np.where(maxc > 1e-6, delta / np.maximum(maxc, 1e-6), 0.0)
    v = maxc
    return np.stack([h, s, v], axis=-1).astype(np.float32)


def hsv_to_rgb(hsv: np.ndarray) -> np.ndarray:
    """Vectorized HSV [0, 1] -> RGB [0, 1] float32 conversion."""
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = np.floor(h * 6.0).astype(np.int32)
    f = (h * 6.0) - i
    p = v * (1.0 - s)
    q = v * (1.0 - s * f)
    t = v * (1.0 - s * (1.0 - f))
    i = i % 6

    r = np.choose(i, [v, q, p, p, t, v])
    g = np.choose(i, [t, v, v, q, p, p])
    b = np.choose(i, [p, p, t, v, v, q])
    return np.clip(np.stack([r, g, b], axis=-1), 0.0, 1.0).astype(np.float32)


def smooth_clamp_saturation(rgb_u8: np.ndarray, s_max: float = 0.55, knee: float = 0.30) -> np.ndarray:
    """Smoothly clamp HSV saturation <= s_max with C1 continuity to avoid banding."""
    rgb = rgb_u8.astype(np.float32) / 255.0
    hsv = rgb_to_hsv(rgb)
    s = hsv[..., 1]
    span = s_max - knee
    s_clamped = np.where(
        s <= knee,
        s,
        knee + span * np.tanh((s - knee) / span),
    )
    hsv[..., 1] = np.clip(s_clamped, 0.0, s_max)
    out_rgb = hsv_to_rgb(hsv)
    return np.round(out_rgb * 255.0).astype(np.uint8)


def generate_procedural_cotton_tile(size: int = 512) -> np.ndarray:
    """Generate a deterministic, tileable warm cotton paper grain tile (#F7F1E5)."""
    rng = np.random.default_rng(20261226)
    fine = rng.normal(0.0, 3.2, size=(size, size)).astype(np.float32)
    coarse_small = rng.normal(0.0, 4.5, size=(size // 4, size // 4)).astype(np.float32)
    coarse_img = Image.fromarray(np.clip(coarse_small + 128.0, 0, 255).astype(np.uint8), mode="L")
    coarse = np.asarray(coarse_img.resize((size, size), Image.Resampling.BICUBIC), dtype=np.float32) - 128.0

    # Subtle directional cotton fibers via blurred sparse noise
    fibers_raw = np.zeros((size, size), dtype=np.float32)
    ys = rng.integers(0, size, size=600)
    xs = rng.integers(0, size, size=600)
    fibers_raw[ys, xs] = rng.uniform(-10.0, 10.0, size=600)
    fiber_img = Image.fromarray(np.clip(fibers_raw + 128.0, 0, 255).astype(np.uint8), mode="L")
    fiber_img = fiber_img.filter(ImageFilter.GaussianBlur(radius=1.2))
    fibers = np.asarray(fiber_img, dtype=np.float32) - 128.0

    grain = fine * 0.55 + coarse * 0.35 + fibers * 0.45
    tile = WARM_COTTON_RGB[None, None, :] + grain[..., None]
    return np.clip(np.round(tile), 0, 255).astype(np.uint8)


def load_paper_texture(editorial_dir: Path, raw_dir: Path) -> np.ndarray:
    """Load _raw/paper_cotton_tile.png or paper_cotton_tile.png, else procedural."""
    for candidate in (raw_dir / "paper_cotton_tile.png", editorial_dir / "paper_cotton_tile.png"):
        if candidate.is_file():
            try:
                with Image.open(candidate) as im:
                    return np.asarray(im.convert("RGB"), dtype=np.uint8)
            except Exception:
                pass
    return generate_procedural_cotton_tile(512)


def tile_texture_to_shape(tile_rgb: np.ndarray, height: int, width: int) -> np.ndarray:
    """Tile a paper texture array to cover (height, width)."""
    th, tw = tile_rgb.shape[:2]
    rep_y = (height + th - 1) // th
    rep_x = (width + tw - 1) // tw
    tiled = np.tile(tile_rgb, (rep_y, rep_x, 1))
    return tiled[:height, :width, :]


def apply_paper_overlay(rgb_u8: np.ndarray, paper_tile: np.ndarray, strength: float = 0.10) -> np.ndarray:
    """Overlay lightweight warm cotton paper texture without darkening highlights."""
    h, w = rgb_u8.shape[:2]
    tiled = tile_texture_to_shape(paper_tile, h, w).astype(np.float32)
    base = rgb_u8.astype(np.float32)

    # Extract zero-mean paper tooth plus gentle warm #F7F1E5 color harmony
    tile_mean = tiled.mean(axis=(0, 1), keepdims=True)
    tooth = tiled - tile_mean
    warm_tint = WARM_COTTON_RGB[None, None, :] / 255.0

    # Subtle warm multiply + paper tooth modulation
    tinted = base * ((1.0 - strength * 0.35) + (strength * 0.35) * warm_tint)
    textured = tinted + tooth * (strength * 2.2)
    return np.clip(np.round(textured), 0, 255).astype(np.uint8)


def apply_warm_temp_correction(rgb_u8: np.ndarray) -> np.ndarray:
    """Lightweight warm cotton color temperature correction for paper_cotton_tile.png."""
    rgb = rgb_u8.astype(np.float32)
    # Gentle nudge toward #F7F1E5 balance (warm highlights, no harsh blue cast)
    warm_scale = np.array([1.015, 1.002, 0.975], dtype=np.float32)
    corrected = rgb * warm_scale[None, None, :]
    return np.clip(np.round(corrected), 0, 255).astype(np.uint8)


def is_clean_bg_asset(name: str) -> bool:
    """Return True for assets whose paper background must stay clean."""
    return name.startswith("note_doodle_") or name in {"postmark_stamp.png", "wax_seal_emblem.png"}


def needs_alpha_cutout(name: str) -> bool:
    """Return True for assets requiring *_alpha.png generation."""
    return name.startswith("note_doodle_") or name in {"postmark_stamp.png", "wax_seal_emblem.png"}


def harmony_process_image(src_path: Path, dst_path: Path, paper_tile: np.ndarray) -> tuple[int, int]:
    """Run Harmony Pass reading from src_path (_raw) and writing to dst_path."""
    with Image.open(src_path) as im:
        has_alpha = im.mode in ("RGBA", "LA") or ("transparency" in im.info)
        rgba = im.convert("RGBA") if has_alpha else None
        rgb_u8 = np.asarray(im.convert("RGB"), dtype=np.uint8)

    rgb_u8 = smooth_clamp_saturation(rgb_u8, s_max=0.55, knee=0.30)

    name = src_path.name
    if name == "paper_cotton_tile.png":
        rgb_u8 = apply_warm_temp_correction(rgb_u8)
    elif not is_clean_bg_asset(name):
        rgb_u8 = apply_paper_overlay(rgb_u8, paper_tile, strength=0.10)

    if rgba is not None:
        alpha = np.asarray(rgba, dtype=np.uint8)[..., 3:4]
        out_arr = np.concatenate([rgb_u8, alpha], axis=-1)
        out_img = Image.fromarray(out_arr, mode="RGBA")
    else:
        out_img = Image.fromarray(rgb_u8, mode="RGB")

    out_img.save(dst_path, format="PNG", optimize=True)
    return out_img.size


def generate_polaroid_framed(processed_path: Path, framed_path: Path) -> None:
    """Generate Polaroid physical frame with soft shadow and recessed inner edge."""
    with Image.open(processed_path) as im:
        photo = im.convert("RGBA")

    pw, ph = photo.size
    side = max(12, round(pw * 0.06))
    top = side
    bottom = max(36, round(ph * 0.20))

    card_w = pw + 2 * side
    card_h = ph + top + bottom

    pad = max(24, round(max(card_w, card_h) * 0.045))
    shadow_dx = max(2, round(pad * 0.12))
    shadow_dy = max(4, round(pad * 0.28))
    blur_radius = max(6.0, pad * 0.42)

    canvas_w = card_w + 2 * pad
    canvas_h = card_h + 2 * pad
    card_x = pad
    card_y = pad

    # 1. Soft natural drop shadow
    shadow_mask = Image.new("L", (canvas_w, canvas_h), 0)
    sdraw = ImageDraw.Draw(shadow_mask)
    sdraw.rectangle(
        [
            card_x + shadow_dx,
            card_y + shadow_dy,
            card_x + card_w - 1 + shadow_dx,
            card_y + card_h - 1 + shadow_dy,
        ],
        fill=88,
    )
    shadow_mask = shadow_mask.filter(ImageFilter.GaussianBlur(radius=blur_radius))

    canvas = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    shadow_layer = Image.new("RGBA", (canvas_w, canvas_h), (*SHADOW_COLOR_RGB, 255))
    shadow_layer.putalpha(shadow_mask)
    canvas = Image.alpha_composite(canvas, shadow_layer)

    # 2. Warm white #FBF7EE Polaroid card + subtle outer paper edge
    card_layer = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(card_layer)
    cdraw.rectangle(
        [card_x, card_y, card_x + card_w - 1, card_y + card_h - 1],
        fill=POLAROID_BORDER_RGBA,
        outline=POLAROID_OUTER_EDGE,
        width=1,
    )
    canvas = Image.alpha_composite(canvas, card_layer)

    # 3. Inner photo + 1px recessed paper edge line
    photo_x = card_x + side
    photo_y = card_y + top
    canvas.paste(photo, (photo_x, photo_y), photo)

    rdraw = ImageDraw.Draw(canvas)
    x0, y0 = photo_x - 1, photo_y - 1
    x1, y1 = photo_x + pw, photo_y + ph
    # Top and left darker recessed lip, bottom and right subtle highlight lip
    rdraw.line([(x0, y0), (x1, y0)], fill=POLAROID_RECESS_DARK, width=1)
    rdraw.line([(x0, y0), (x0, y1)], fill=POLAROID_RECESS_DARK, width=1)
    rdraw.line([(x0, y1), (x1, y1)], fill=POLAROID_RECESS_LIGHT, width=1)
    rdraw.line([(x1, y0), (x1, y1)], fill=POLAROID_RECESS_LIGHT, width=1)

    canvas.save(framed_path, format="PNG", optimize=True)


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    """Hermite smoothstep interpolation in [0, 1]."""
    t = np.clip((x - edge0) / max(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def generate_alpha_cutout(processed_path: Path, alpha_path: Path) -> None:
    """Extract smooth anti-aliased transparent cutout by sampling 4 corners."""
    with Image.open(processed_path) as im:
        rgba = np.asarray(im.convert("RGBA"), dtype=np.uint8)

    rgb = rgba[..., :3].astype(np.float32)
    orig_alpha = rgba[..., 3].astype(np.float32) / 255.0
    h, w = rgb.shape[:2]

    k = max(4, min(16, min(h, w) // 20))
    corners = [
        rgb[:k, :k].reshape(-1, 3),
        rgb[:k, -k:].reshape(-1, 3),
        rgb[-k:, :k].reshape(-1, 3),
        rgb[-k:, -k:].reshape(-1, 3),
    ]
    corner_medians = np.stack([np.median(c, axis=0) for c in corners], axis=0)
    bg_rgb = np.median(corner_medians, axis=0)

    corner_all = np.concatenate(corners, axis=0)
    corner_dists = np.linalg.norm(corner_all - bg_rgb[None, :], axis=-1)
    bg_noise = float(np.percentile(corner_dists, 95))

    dist = np.linalg.norm(rgb - bg_rgb[None, None, :], axis=-1)
    low = max(10.0, bg_noise * 1.6)
    high = max(low + 24.0, 52.0)

    alpha = smoothstep(low, high, dist)

    # For wax seals, keep interior specular highlights opaque via exterior flood-fill
    if processed_path.name == "wax_seal_emblem.png":
        bg_mask_img = Image.fromarray(np.where(alpha < 0.25, 255, 0).astype(np.uint8), mode="L").copy()
        for seed in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
            if bg_mask_img.getpixel(seed) == 255:
                ImageDraw.floodfill(bg_mask_img, seed, 128)
        exterior = np.asarray(bg_mask_img, dtype=np.uint8) == 128
        # Anything not reachable from exterior paper stays opaque
        alpha = np.where(~exterior, np.maximum(alpha, 1.0), alpha)

    alpha = np.minimum(alpha, orig_alpha)

    # Gentle edge color decontamination to reduce paper halo on semi-transparent pixels
    decontam_mask = (alpha > 0.02) & (alpha < 0.95)
    safe_a = np.maximum(alpha[..., None], 0.15)
    fg_est = np.where(
        decontam_mask[..., None],
        (rgb - (1.0 - alpha[..., None]) * bg_rgb[None, None, :]) / safe_a,
        rgb,
    )
    fg_u8 = np.clip(np.round(fg_est), 0, 255).astype(np.uint8)
    alpha_u8 = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)

    out_rgba = np.concatenate([fg_u8, alpha_u8[..., None]], axis=-1)
    Image.fromarray(out_rgba, mode="RGBA").save(alpha_path, format="PNG", optimize=True)


def generate_wax_seal_height(processed_path: Path, alpha_path: Path, height_path: Path) -> None:
    """Generate grayscale heightmap (white=raised relief/rim, black=recessed/bg) for wax seal."""
    with Image.open(processed_path) as im:
        rgb = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0
    with Image.open(alpha_path) as aim:
        alpha = np.asarray(aim.convert("RGBA"), dtype=np.float32)[..., 3] / 255.0

    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    fg_mask = alpha > 0.5
    if np.any(fg_mask):
        fg_vals = lum[fg_mask]
        lo = float(np.percentile(fg_vals, 5))
        hi = float(np.percentile(fg_vals, 95))
        norm_lum = np.clip((lum - lo) / max(hi - lo, 1e-4), 0.0, 1.0)
    else:
        norm_lum = lum

    # Local high-pass relief detail
    lum_img = Image.fromarray(np.clip(np.round(norm_lum * 255.0), 0, 255).astype(np.uint8), mode="L")
    blurred = np.asarray(lum_img.filter(ImageFilter.GaussianBlur(radius=6.0)), dtype=np.float32) / 255.0
    relief = np.clip(0.20 + 0.65 * norm_lum + 0.45 * (norm_lum - blurred), 0.0, 1.0)

    height = relief * alpha
    height_img = Image.fromarray(np.clip(np.round(height * 255.0), 0, 255).astype(np.uint8), mode="L")
    height_img = height_img.filter(ImageFilter.GaussianBlur(radius=0.8))
    height_img.save(height_path, format="PNG", optimize=True)


def classify_asset_type(name: str) -> str:
    """Classify editorial 2D asset type from filename."""
    if name.startswith("polaroid_"):
        return "polaroid"
    if name.startswith("note_doodle_"):
        return "note_doodle"
    if name == "postmark_stamp.png":
        return "postmark_stamp"
    if name == "wax_seal_emblem.png":
        return "wax_seal_emblem"
    if name == "paper_cotton_tile.png":
        return "paper_texture"
    return "editorial_2d"


def to_res_path(path: Path) -> str:
    """Convert an absolute path under unruly_words/ to res:// path."""
    parts = path.parts
    if "assets" in parts:
        idx = parts.index("assets")
        return "res://" + "/".join(parts[idx:])
    return f"res://assets/textures/editorial_2d/{path.name}"


def run_harmony_pass(editorial_dir: Path, asset_manifest_path: Path) -> dict[str, Any]:
    """Execute full idempotent Harmony Pass pipeline and return manifest_2d data."""
    editorial_dir.mkdir(parents=True, exist_ok=True)
    raw_dir = editorial_dir / "_raw"
    raw_dir.mkdir(parents=True, exist_ok=True)

    # Scan top-level original PNGs only
    candidates = sorted(
        p
        for p in editorial_dir.iterdir()
        if p.is_file()
        and p.suffix.lower() == ".png"
        and not p.name.endswith("_framed.png")
        and not p.name.endswith("_alpha.png")
        and not p.name.endswith("_height.png")
    )

    # Idempotent backup: copy to _raw/ only if missing
    for src in candidates:
        backup_path = raw_dir / src.name
        if not backup_path.exists():
            shutil.copy2(src, backup_path)

    paper_tile = load_paper_texture(editorial_dir, raw_dir)
    now_iso = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")

    assets_entries: list[dict[str, Any]] = []
    for dst_path in candidates:
        raw_src = raw_dir / dst_path.name
        w, h = harmony_process_image(raw_src, dst_path, paper_tile)

        has_framed = False
        framed_res_path: str | None = None
        if dst_path.name.startswith("polaroid_"):
            framed_path = editorial_dir / f"{dst_path.stem}_framed.png"
            generate_polaroid_framed(dst_path, framed_path)
            has_framed = True
            framed_res_path = to_res_path(framed_path)

        has_alpha = False
        alpha_res_path: str | None = None
        has_height = False
        height_res_path: str | None = None
        if needs_alpha_cutout(dst_path.name):
            alpha_path = editorial_dir / f"{dst_path.stem}_alpha.png"
            generate_alpha_cutout(dst_path, alpha_path)
            has_alpha = True
            alpha_res_path = to_res_path(alpha_path)
            if dst_path.name == "wax_seal_emblem.png":
                height_path = editorial_dir / f"{dst_path.stem}_height.png"
                generate_wax_seal_height(dst_path, alpha_path, height_path)
                has_height = True
                height_res_path = to_res_path(height_path)

        entry: dict[str, Any] = {
            "name": dst_path.name,
            "res_path": to_res_path(dst_path),
            "size": {"width": w, "height": h},
            "type": classify_asset_type(dst_path.name),
            "has_framed": has_framed,
            "has_alpha": has_alpha,
            "has_height": has_height,
            "harmony_passed": True,
        }
        if framed_res_path:
            entry["framed_res_path"] = framed_res_path
        if alpha_res_path:
            entry["alpha_res_path"] = alpha_res_path
        if height_res_path:
            entry["height_res_path"] = height_res_path
        assets_entries.append(entry)

    manifest_2d: dict[str, Any] = {
        "schema_version": 1,
        "updated_at": now_iso,
        "count": len(assets_entries),
        "assets": assets_entries,
    }
    atomic_write_json(editorial_dir / "manifest_2d.json", manifest_2d)

    # Safe merge into asset_manifest.json
    existing_manifest: dict[str, Any] = {}
    if asset_manifest_path.is_file():
        with open(asset_manifest_path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                existing_manifest = loaded

    existing_manifest["editorial_2d"] = {
        "manifest_res_path": to_res_path(editorial_dir / "manifest_2d.json"),
        "count": len(assets_entries),
        "assets": assets_entries,
    }
    existing_manifest["updated_at"] = now_iso
    atomic_write_json(asset_manifest_path, existing_manifest)

    return manifest_2d


def main() -> int:
    parser = argparse.ArgumentParser(description="Run 2D Harmony Pass on editorial_2d assets.")
    parser.add_argument("--editorial-dir", type=Path, default=DEFAULT_EDITORIAL_DIR)
    parser.add_argument("--asset-manifest", type=Path, default=DEFAULT_ASSET_MANIFEST)
    args = parser.parse_args()

    result = run_harmony_pass(args.editorial_dir, args.asset_manifest)
    print(f"harmony_pass_2d: processed {result['count']} asset(s) at {result['updated_at']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
