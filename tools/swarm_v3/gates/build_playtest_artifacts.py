#!/usr/bin/env python3
"""Playtest artifact builder & deterministic visual auditor for Swarm v3.

Capabilities (Pillow + NumPy + auto-discovered ffmpeg.exe):
1) 2x2 Action Motion Strips (`strip_<verb>.png`, 1280x720):
   Reads `motion_<verb>_t0.png..t3.png` and places thin header bars above each
   quadrant (`T0 Hover | T1 Drag 35% | T2 Drag 80% | T3 Payoff`) WITHOUT
   covering game pixels.
2) Randomized A/B Comparison Sheet (`ab_sheet.png` + `ab_key.json`) and
   human-readable `compare_sheet.png` (`Before (iter-v0.X) | After (candidate)`):
   Randomizes Left/Right swap per run (seedable via `--seed`) to eliminate
   VLM position bias.
3) 20s Playtest MP4 Encoder (`playtest.mp4`):
   Reads `frame_*.png`, encodes H.264 yuv420p 1280x720 (`-framerate 15`,
   `-crf 23`, `-preset veryfast`, `-movflags +faststart`), verifies
   `playtest.mp4 > 100 KB`, and deletes raw `frame_*.png` if `--cleanup-frames`.
4) Deterministic Visual Audit Wrapper (`visual_audit.json`):
   Checks PNG magic bytes, non-blank/luminance bounds, dark-void ratio,
   broken magenta shader pixels, duplicate frame SHA-256 detection, and
   baseline-to-candidate SSIM/MAE delta.
"""

from __future__ import annotations

import argparse
import glob
import hashlib
import json
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
MIN_VIDEO_BYTES = 100 * 1024  # 100 KB
MOTION_LABELS = ("T0 Hover", "T1 Drag 35%", "T2 Drag 80%", "T3 Payoff")
MOTION_FILE_RE = re.compile(r"^motion_(.+)_t([0-3])\.png$", re.IGNORECASE)
FRAME_FILE_RE = re.compile(r"^frame_(\d+)\.png$", re.IGNORECASE)
GENERATED_PREFIXES = ("strip_", "ab_sheet", "compare_sheet", "contact_sheet")


def _configure_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="backslashreplace")


def _build_srgb_lut() -> np.ndarray:
    c = np.arange(256, dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


SRGB_LIN_LUT = _build_srgb_lut()


def load_font(size: int = 16) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    candidates = [
        r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\consola.ttf",
    ]
    for path in candidates:
        if os.path.isfile(path):
            try:
                return ImageFont.truetype(path, size=size)
            except OSError:
                continue
    return ImageFont.load_default()


def discover_ffmpeg(explicit: str | None = None) -> Path | None:
    if explicit:
        p = Path(explicit)
        return p if p.is_file() else None
    found = shutil.which("ffmpeg") or shutil.which("ffmpeg.exe")
    if found:
        return Path(found)
    local_app = os.environ.get("LOCALAPPDATA", "")
    if local_app:
        pattern = os.path.join(local_app, "Microsoft", "WinGet", "Packages", "Gyan.FFmpeg*", "**", "ffmpeg.exe")
        matches = sorted(glob.glob(pattern, recursive=True), reverse=True)
        if matches:
            return Path(matches[0])
    return None


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def is_generated_sheet(path: Path) -> bool:
    name = path.name.lower()
    return any(name.startswith(pref) for pref in GENERATED_PREFIXES)


def fit_contain(im: Image.Image, target_w: int, target_h: int, bg: tuple[int, int, int] = (20, 20, 24)) -> Image.Image:
    rgb = im.convert("RGB")
    scale = min(target_w / max(1, rgb.width), target_h / max(1, rgb.height))
    nw = max(1, int(round(rgb.width * scale)))
    nh = max(1, int(round(rgb.height * scale)))
    resized = rgb.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (target_w, target_h), bg)
    canvas.paste(resized, ((target_w - nw) // 2, (target_h - nh) // 2))
    return canvas


def build_motion_strips(capture_dir: Path, out_dir: Path) -> list[dict[str, Any]]:
    """Compose 1280x720 2x2 motion strips for each verb with `motion_<verb>_t0..t3.png`."""
    out_dir.mkdir(parents=True, exist_ok=True)
    verbs: dict[str, dict[int, Path]] = {}
    for p in sorted(capture_dir.iterdir()):
        if not p.is_file():
            continue
        m = MOTION_FILE_RE.match(p.name)
        if m:
            verb = m.group(1)
            idx = int(m.group(2))
            verbs.setdefault(verb, {})[idx] = p

    font = load_font(15)
    title_font = load_font(16)
    results: list[dict[str, Any]] = []
    header_h = 26
    top_banner_h = 28
    # Sheet is 1280x720: 2 rows, each row has header_h + tile_h = (720 - 28) / 2 = 346 -> tile_h = 320
    tile_w = 636
    tile_h = 318
    gap = 4

    for verb, frames in sorted(verbs.items()):
        missing = [i for i in range(4) if i not in frames]
        if missing:
            results.append({"verb": verb, "status": "SKIPPED", "missing_indices": missing})
            continue

        sheet = Image.new("RGB", (1280, 720), (18, 20, 24))
        draw = ImageDraw.Draw(sheet)
        draw.rectangle((0, 0, 1280, top_banner_h), fill=(28, 30, 36))
        draw.text((12, 5), f"Motion Strip: {verb}   |   T0 Hover | T1 Drag 35% | T2 Drag 80% | T3 Payoff", fill=(240, 236, 224), font=title_font)

        for idx in range(4):
            col = idx % 2
            row = idx // 2
            x0 = gap + col * (tile_w + gap)
            y0 = top_banner_h + gap + row * (header_h + tile_h + gap)
            # Label strip strictly ABOVE the game pixels
            draw.rectangle((x0, y0, x0 + tile_w, y0 + header_h), fill=(38, 42, 50))
            draw.text((x0 + 8, y0 + 5), MOTION_LABELS[idx], fill=(235, 224, 198), font=font)
            with Image.open(frames[idx]) as src:
                fitted = fit_contain(src, tile_w, tile_h)
            sheet.paste(fitted, (x0, y0 + header_h))

        out_path = out_dir / f"strip_{verb}.png"
        sheet.save(out_path, format="PNG")
        results.append({"verb": verb, "status": "OK", "path": out_path.as_posix()})

    return results


def _select_ab_pairs(baseline_dir: Path, candidate_dir: Path, max_pairs: int = 4) -> list[tuple[str, Path, Path]]:
    base_map = {
        p.name: p
        for p in sorted(baseline_dir.iterdir())
        if p.is_file() and p.suffix.lower() == ".png" and not is_generated_sheet(p) and not FRAME_FILE_RE.match(p.name)
    }
    cand_map = {
        p.name: p
        for p in sorted(candidate_dir.iterdir())
        if p.is_file() and p.suffix.lower() == ".png" and not is_generated_sheet(p) and not FRAME_FILE_RE.match(p.name)
    }
    common = sorted(set(base_map.keys()) & set(cand_map.keys()))
    if not common:
        return []
    if len(common) <= max_pairs:
        chosen = common
    else:
        # Spread evenly across sorted captures so opening, mid, and finale shots appear.
        indices = [int(round(i * (len(common) - 1) / max(1, max_pairs - 1))) for i in range(max_pairs)]
        chosen = [common[i] for i in dict.fromkeys(indices)]
    return [(name, base_map[name], cand_map[name]) for name in chosen]


def _render_pair_sheet(
    pairs: list[tuple[str, Path, Path]],
    out_path: Path,
    left_label: str,
    right_label: str,
    swap_lr: bool,
) -> None:
    cell_w = 620
    cell_h = 349
    row_header_h = 26
    top_h = 34
    pad = 12
    total_w = pad * 3 + cell_w * 2
    total_h = top_h + len(pairs) * (row_header_h + cell_h + pad) + pad

    sheet = Image.new("RGB", (total_w, total_h), (18, 20, 24))
    draw = ImageDraw.Draw(sheet)
    title_font = load_font(18)
    label_font = load_font(14)

    draw.rectangle((0, 0, total_w, top_h), fill=(30, 34, 42))
    draw.text((pad, 7), left_label, fill=(242, 236, 222), font=title_font)
    draw.text((pad * 2 + cell_w, 7), right_label, fill=(242, 236, 222), font=title_font)

    for row, (name, base_p, cand_p) in enumerate(pairs):
        y_hdr = top_h + pad + row * (row_header_h + cell_h + pad)
        y_img = y_hdr + row_header_h
        left_p, right_p = (cand_p, base_p) if swap_lr else (base_p, cand_p)

        draw.rectangle((pad, y_hdr, pad + cell_w, y_hdr + row_header_h), fill=(36, 40, 48))
        draw.rectangle((pad * 2 + cell_w, y_hdr, pad * 2 + cell_w * 2, y_hdr + row_header_h), fill=(36, 40, 48))
        draw.text((pad + 8, y_hdr + 5), f"{left_label}  —  {name}", fill=(215, 220, 230), font=label_font)
        draw.text((pad * 2 + cell_w + 8, y_hdr + 5), f"{right_label}  —  {name}", fill=(215, 220, 230), font=label_font)

        with Image.open(left_p) as im_l:
            sheet.paste(fit_contain(im_l, cell_w, cell_h), (pad, y_img))
        with Image.open(right_p) as im_r:
            sheet.paste(fit_contain(im_r, cell_w, cell_h), (pad * 2 + cell_w, y_img))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, format="PNG")


def build_ab_sheets(
    baseline_dir: Path,
    candidate_dir: Path,
    out_dir: Path,
    *,
    max_pairs: int = 4,
    seed: int | None = None,
    baseline_label: str = "Before (baseline)",
    candidate_label: str = "After (candidate)",
) -> dict[str, Any]:
    pairs = _select_ab_pairs(baseline_dir, candidate_dir, max_pairs=max_pairs)
    if not pairs:
        return {"ok": False, "reason": "no_matching_png_pairs", "pairs": 0}

    rng = random.Random(seed)
    swap_lr = bool(rng.randint(0, 1))
    left_is = "candidate" if swap_lr else "baseline"
    right_is = "baseline" if swap_lr else "candidate"

    ab_sheet_path = out_dir / "ab_sheet.png"
    ab_key_path = out_dir / "ab_key.json"
    compare_sheet_path = out_dir / "compare_sheet.png"

    # Blinded randomized A/B sheet for VLM critics
    _render_pair_sheet(pairs, ab_sheet_path, left_label="Option A", right_label="Option B", swap_lr=swap_lr)

    # Human-readable unmasked Before | After comparison sheet
    _render_pair_sheet(pairs, compare_sheet_path, left_label=baseline_label, right_label=candidate_label, swap_lr=False)

    key_data = {
        "seed": seed,
        "left_is": left_is,
        "right_is": right_is,
        "baseline_dir": baseline_dir.as_posix(),
        "candidate_dir": candidate_dir.as_posix(),
        "pairs": [
            {
                "filename": name,
                "left_is": left_is,
                "right_is": right_is,
                "baseline_path": base_p.as_posix(),
                "candidate_path": cand_p.as_posix(),
            }
            for name, base_p, cand_p in pairs
        ],
    }
    ab_key_path.write_text(json.dumps(key_data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    return {
        "ok": True,
        "pairs": len(pairs),
        "left_is": left_is,
        "right_is": right_is,
        "ab_sheet": ab_sheet_path.as_posix(),
        "ab_key": ab_key_path.as_posix(),
        "compare_sheet": compare_sheet_path.as_posix(),
    }


def encode_playtest_video(
    frames_dir: Path,
    video_out: Path,
    *,
    fps: int = 15,
    cleanup_frames: bool = False,
    ffmpeg_exe: str | None = None,
) -> dict[str, Any]:
    ffmpeg = discover_ffmpeg(ffmpeg_exe)
    if ffmpeg is None:
        return {"ok": False, "error": "ffmpeg.exe not found on PATH or WinGet Gyan.FFmpeg*"}

    matched: list[tuple[int, Path]] = []
    for p in frames_dir.iterdir():
        if not p.is_file():
            continue
        m = FRAME_FILE_RE.match(p.name)
        if m:
            matched.append((int(m.group(1)), p))
    matched.sort(key=lambda item: item[0])
    if not matched:
        return {"ok": False, "error": f"No frame_*.png files found in {frames_dir}"}

    video_out.parent.mkdir(parents=True, exist_ok=True)
    frame_paths = [p for _, p in matched]

    # Use concat demuxer so non-contiguous or arbitrary-width frame_N.png works cleanly.
    frame_dur = 1.0 / max(1, fps)
    with tempfile.NamedTemporaryFile(mode="w", suffix=".txt", delete=False, encoding="utf-8") as tf:
        concat_path = Path(tf.name)
        for fp in frame_paths:
            escaped = fp.resolve().as_posix().replace("'", "'\\''")
            tf.write(f"file '{escaped}'\n")
            tf.write(f"duration {frame_dur:.6f}\n")
        # Repeat last frame once per ffmpeg concat spec so duration is respected.
        last_esc = frame_paths[-1].resolve().as_posix().replace("'", "'\\''")
        tf.write(f"file '{last_esc}'\n")

    try:
        cmd = [
            str(ffmpeg),
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-f",
            "concat",
            "-safe",
            "0",
            "-i",
            str(concat_path),
            "-r",
            str(fps),
            "-vf",
            "scale=1280:720:flags=lanczos,format=yuv420p",
            "-c:v",
            "libx264",
            "-preset",
            "veryfast",
            "-crf",
            "23",
            "-movflags",
            "+faststart",
            str(video_out),
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", check=False)
    finally:
        if concat_path.exists():
            concat_path.unlink(missing_ok=True)

    if proc.returncode != 0:
        return {
            "ok": False,
            "error": f"ffmpeg failed (rc={proc.returncode}): {proc.stderr.strip()}",
            "ffmpeg": ffmpeg.as_posix(),
        }

    size_bytes = video_out.stat().st_size if video_out.is_file() else 0
    if size_bytes <= MIN_VIDEO_BYTES:
        return {
            "ok": False,
            "error": f"playtest video too small ({size_bytes} bytes <= {MIN_VIDEO_BYTES} bytes).",
            "video_out": video_out.as_posix(),
            "bytes": size_bytes,
            "frames": len(frame_paths),
        }

    deleted = 0
    if cleanup_frames:
        for fp in frame_paths:
            try:
                fp.unlink()
                deleted += 1
            except OSError:
                pass

    return {
        "ok": True,
        "ffmpeg": ffmpeg.as_posix(),
        "video_out": video_out.as_posix(),
        "bytes": size_bytes,
        "frames": len(frame_paths),
        "fps": fps,
        "cleaned_frames": deleted,
    }


def _box_mean(arr: np.ndarray, k: int = 7) -> np.ndarray:
    """Fast separable box filter using cumulative sums (pure NumPy, edge-padded)."""
    pad = k // 2
    p = np.pad(arr, ((pad, pad), (pad, pad)), mode="edge")
    cs = np.cumsum(p, axis=0, dtype=np.float64)
    cs = np.pad(cs, ((1, 0), (0, 0)), mode="constant")
    v = (cs[k:, :] - cs[:-k, :]) / k
    cs2 = np.cumsum(v, axis=1, dtype=np.float64)
    cs2 = np.pad(cs2, ((0, 0), (1, 0)), mode="constant")
    return (cs2[:, k:] - cs2[:, :-k]) / k


def compute_ssim_and_mae(img_a: np.ndarray, img_b: np.ndarray) -> tuple[float, float]:
    """Compute global windowed SSIM (on luminance) and RGB MAE in [0, 1]."""
    if img_a.shape != img_b.shape:
        im_b = Image.fromarray(img_b).resize((img_a.shape[1], img_a.shape[0]), Image.Resampling.BILINEAR)
        img_b = np.asarray(im_b, dtype=np.uint8)

    a = img_a.astype(np.float64) / 255.0
    b = img_b.astype(np.float64) / 255.0
    mae = float(np.mean(np.abs(a - b)))

    ya = 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
    yb = 0.2126 * b[..., 0] + 0.7152 * b[..., 1] + 0.0722 * b[..., 2]

    c1 = 0.01 ** 2
    c2 = 0.03 ** 2
    mu_x = _box_mean(ya, 7)
    mu_y = _box_mean(yb, 7)
    sigma_x2 = np.maximum(0.0, _box_mean(ya * ya, 7) - mu_x * mu_x)
    sigma_y2 = np.maximum(0.0, _box_mean(yb * yb, 7) - mu_y * mu_y)
    sigma_xy = _box_mean(ya * yb, 7) - mu_x * mu_y

    num = (2.0 * mu_x * mu_y + c1) * (2.0 * sigma_xy + c2)
    den = (mu_x * mu_x + mu_y * mu_y + c1) * (sigma_x2 + sigma_y2 + c2)
    ssim = float(np.mean(num / np.maximum(den, 1e-12)))
    return round(ssim, 5), round(mae, 5)


def run_visual_audit(
    audit_dir: Path,
    *,
    baseline_dir: Path | None = None,
    lum_min: float = 0.08,
    lum_max: float = 0.88,
    dark_max: float = 0.25,
    magenta_max: float = 0.0005,
    expected_width: int | None = None,
    expected_height: int | None = None,
) -> dict[str, Any]:
    pngs = sorted(
        p for p in audit_dir.iterdir()
        if p.is_file() and p.suffix.lower() == ".png" and not is_generated_sheet(p) and not FRAME_FILE_RE.match(p.name)
    )
    global_blockers: list[str] = []
    global_warnings: list[str] = []
    if not pngs:
        global_blockers.append(f"No capture PNGs found in {audit_dir}")

    frames: list[dict[str, Any]] = []
    key_hashes: dict[str, list[str]] = {}
    motion_hashes: dict[str, list[str]] = {}
    deltas: list[dict[str, Any]] = []

    for p in pngs:
        blockers: list[str] = []
        warnings: list[str] = []
        raw_head = p.read_bytes()[:8]
        digest = sha256_file(p)
        if raw_head != PNG_MAGIC:
            blockers.append(f"invalid_png_magic ({raw_head!r})")
            frames.append({"file": p.name, "sha256": digest, "status": "REJECT", "blockers": blockers, "warnings": warnings})
            continue

        try:
            with Image.open(p) as im:
                im.load()
                w, h = im.size
                rgb = im.convert("RGB")
                u8 = np.asarray(rgb, dtype=np.uint8)
        except Exception as exc:
            blockers.append(f"corrupt_png: {exc}")
            frames.append({"file": p.name, "sha256": digest, "status": "REJECT", "blockers": blockers, "warnings": warnings})
            continue

        if expected_width and w != expected_width:
            blockers.append(f"width_mismatch ({w} != {expected_width})")
        if expected_height and h != expected_height:
            blockers.append(f"height_mismatch ({h} != {expected_height})")

        lin = SRGB_LIN_LUT[u8]
        lum = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
        lum_mean = float(lum.mean())
        lum_std = float(lum.std())
        p1, p99 = [float(x) for x in np.percentile(lum, [1, 99])]
        dyn_range = p99 - p1
        dark_ratio = float((lum < 0.005).mean())

        rgb_f = u8.astype(np.float32) / 255.0
        magenta_mask = (rgb_f[..., 0] > 0.85) & (rgb_f[..., 1] < 0.15) & (rgb_f[..., 2] > 0.85)
        magenta_ratio = float(magenta_mask.mean())

        if lum_std < 0.008 or dyn_range < 0.025:
            blockers.append(f"blank_or_flat_frame (lum_std={lum_std:.4f}, p99-p1={dyn_range:.4f})")
        if lum_mean < lum_min or lum_mean > lum_max:
            blockers.append(f"lum_mean_out_of_range ({lum_mean:.4f} not in [{lum_min:.2f}, {lum_max:.2f}])")
        if dark_ratio > dark_max:
            blockers.append(f"dark_void_ratio_exceeded ({dark_ratio:.1%} > {dark_max:.1%})")
        if magenta_ratio > magenta_max:
            blockers.append(f"broken_magenta_shader ({magenta_ratio:.4%} > {magenta_max:.4%})")

        if MOTION_FILE_RE.match(p.name):
            motion_hashes.setdefault(digest, []).append(p.name)
        else:
            key_hashes.setdefault(digest, []).append(p.name)

        if baseline_dir is not None:
            base_p = baseline_dir / p.name
            if base_p.is_file() and base_p.read_bytes()[:8] == PNG_MAGIC:
                try:
                    with Image.open(base_p) as bim:
                        b_u8 = np.asarray(bim.convert("RGB"), dtype=np.uint8)
                    ssim, mae = compute_ssim_and_mae(b_u8, u8)
                    deltas.append({"file": p.name, "ssim": ssim, "mae": mae})
                except Exception as exc:
                    warnings.append(f"baseline_diff_failed: {exc}")

        status = "REJECT" if blockers else "PASS"
        frames.append({
            "file": p.name,
            "sha256": digest,
            "status": status,
            "blockers": blockers,
            "warnings": warnings,
            "metrics": {
                "width": w,
                "height": h,
                "bytes": p.stat().st_size,
                "lum_mean": round(lum_mean, 4),
                "lum_std": round(lum_std, 4),
                "dynamic_range_p99_p1": round(dyn_range, 4),
                "dark_void_ratio": round(dark_ratio, 4),
                "magenta_ratio": round(magenta_ratio, 5),
            },
        })

    for digest, names in key_hashes.items():
        if len(names) > 1:
            global_blockers.append(f"duplicate_key_frames_sha256 ({digest[:12]}): {names}")
    for digest, names in motion_hashes.items():
        if len(names) > 1:
            global_warnings.append(f"identical_motion_frames_sha256 ({digest[:12]}): {names}")

    rejected = sum(1 for f in frames if f["status"] == "REJECT")
    verdict = "PASS" if (rejected == 0 and not global_blockers) else "REJECT"
    return {
        "tool": "build_playtest_artifacts.visual_audit",
        "verdict": verdict,
        "ok": verdict == "PASS",
        "audit_dir": audit_dir.as_posix(),
        "baseline_dir": baseline_dir.as_posix() if baseline_dir else None,
        "total_frames": len(frames),
        "rejected_frames": rejected,
        "global_blockers": global_blockers,
        "global_warnings": global_warnings,
        "deltas": deltas,
        "frames": frames,
    }


def main(argv: list[str] | None = None) -> int:
    _configure_stdio()
    parser = argparse.ArgumentParser(description="Swarm v3 playtest artifacts & visual audit builder.")
    parser.add_argument("--capture-dir", type=Path, default=None, help="Directory with capture PNGs/motion frames.")
    parser.add_argument("--out-dir", type=Path, default=None, help="Output directory (defaults to capture-dir).")
    parser.add_argument("--motion-strips", action="store_true", help="Build 2x2 motion strips.")
    parser.add_argument("--baseline-dir", type=Path, default=None, help="Baseline captures dir for A/B & SSIM.")
    parser.add_argument("--candidate-dir", type=Path, default=None, help="Candidate captures dir for A/B (defaults to capture-dir).")
    parser.add_argument("--seed", type=int, default=None, help="Optional RNG seed for A/B left/right swap.")
    parser.add_argument("--ab-max-pairs", type=int, default=4)
    parser.add_argument("--baseline-label", type=str, default="Before (baseline)")
    parser.add_argument("--candidate-label", type=str, default="After (candidate)")
    parser.add_argument("--frames-dir", type=Path, default=None, help="Directory with frame_*.png for MP4 encoding.")
    parser.add_argument("--video-out", type=Path, default=None, help="Output MP4 path (default: <out-dir>/playtest.mp4).")
    parser.add_argument("--fps", type=int, default=15)
    parser.add_argument("--ffmpeg", type=str, default=None, help="Explicit path to ffmpeg.exe.")
    parser.add_argument("--cleanup-frames", action="store_true", help="Delete frame_*.png after verified MP4 encode.")
    parser.add_argument("--audit", action="store_true", help="Run deterministic visual audit.")
    parser.add_argument("--audit-out", type=Path, default=None, help="Output path for visual_audit.json.")
    parser.add_argument("--all", action="store_true", help="Run motion strips, A/B (if baseline set), video (if frames exist), and audit.")
    parser.add_argument("--lum-min", type=float, default=0.08)
    parser.add_argument("--lum-max", type=float, default=0.88)
    parser.add_argument("--dark-max", type=float, default=0.25)
    parser.add_argument("--magenta-max", type=float, default=0.0005)
    parser.add_argument("--expected-width", type=int, default=None)
    parser.add_argument("--expected-height", type=int, default=None)
    args = parser.parse_args(argv)

    cap_dir = (args.capture_dir or args.candidate_dir or args.frames_dir)
    if cap_dir is None:
        parser.error("Provide at least one of --capture-dir, --candidate-dir, or --frames-dir.")
    cap_dir = cap_dir.resolve()
    out_dir = (args.out_dir or cap_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    summary: dict[str, Any] = {"ok": True, "out_dir": out_dir.as_posix()}
    exit_code = 0

    if args.all or args.motion_strips:
        if cap_dir.is_dir():
            summary["motion_strips"] = build_motion_strips(cap_dir, out_dir)

    cand_dir = (args.candidate_dir or cap_dir).resolve()
    if args.baseline_dir is not None and cand_dir.is_dir():
        base_dir = args.baseline_dir.resolve()
        if base_dir.is_dir():
            ab = build_ab_sheets(
                base_dir,
                cand_dir,
                out_dir,
                max_pairs=args.ab_max_pairs,
                seed=args.seed,
                baseline_label=args.baseline_label,
                candidate_label=args.candidate_label,
            )
            summary["ab_sheets"] = ab
            if not ab.get("ok") and not args.all:
                exit_code = 1
                summary["ok"] = False

    if args.frames_dir is not None or args.all:
        f_dir = (args.frames_dir or cap_dir).resolve()
        has_frames = f_dir.is_dir() and any(FRAME_FILE_RE.match(p.name) for p in f_dir.iterdir() if p.is_file())
        if has_frames or args.frames_dir is not None:
            v_out = (args.video_out or (out_dir / "playtest.mp4")).resolve()
            vid = encode_playtest_video(
                f_dir,
                v_out,
                fps=args.fps,
                cleanup_frames=args.cleanup_frames,
                ffmpeg_exe=args.ffmpeg,
            )
            summary["video"] = vid
            if not vid.get("ok"):
                exit_code = 1
                summary["ok"] = False

    if args.audit or args.all:
        audit_rep = run_visual_audit(
            cand_dir,
            baseline_dir=args.baseline_dir.resolve() if args.baseline_dir and args.baseline_dir.is_dir() else None,
            lum_min=args.lum_min,
            lum_max=args.lum_max,
            dark_max=args.dark_max,
            magenta_max=args.magenta_max,
            expected_width=args.expected_width,
            expected_height=args.expected_height,
        )
        audit_out = (args.audit_out or (out_dir / "visual_audit.json")).resolve()
        audit_out.parent.mkdir(parents=True, exist_ok=True)
        audit_out.write_text(json.dumps(audit_rep, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        summary["visual_audit"] = {
            "verdict": audit_rep["verdict"],
            "path": audit_out.as_posix(),
            "rejected_frames": audit_rep["rejected_frames"],
            "global_blockers": audit_rep["global_blockers"],
        }
        if audit_rep["verdict"] != "PASS":
            exit_code = 1
            summary["ok"] = False

    print(json.dumps(summary, ensure_ascii=False, indent=2))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
