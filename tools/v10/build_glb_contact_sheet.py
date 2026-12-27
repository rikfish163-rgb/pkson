#!/usr/bin/env python3
"""Build a crisp labeled contact sheet from rendered v10 Blender 3D GLB previews.

Composites all `*_preview.png` files under `build/v10/glb_previews/` into a warm
studio-styled labeled grid at `build/v10/glb_3d_contact_sheet.png`, annotating each
tile with its index, asset name, and matching `.glb` file size (when present).

Exit codes:
  0 — contact sheet generated (or `--self-test` passed)
  1 — no previews found (unless `--allow-empty`) or generation/self-test failed
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import tempfile
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_PREVIEW_DIR = REPO_ROOT / "build" / "v10" / "glb_previews"
DEFAULT_MODELS_DIR = REPO_ROOT / "game" / "assets" / "models" / "v10"
DEFAULT_OUTPUT = REPO_ROOT / "build" / "v10" / "glb_3d_contact_sheet.png"

CJK_FONT_CANDIDATES = [
    REPO_ROOT / "game" / "assets" / "fonts" / "lxgw_wenkai.ttf",
    Path("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"),
    Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
]
LATIN_BOLD_CANDIDATES = [
    Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    REPO_ROOT / "game" / "assets" / "fonts" / "lxgw_wenkai.ttf",
]
MONO_CANDIDATES = [
    Path("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"),
    Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"),
]

# Warm studio palette matching 《给明天留一份》
BG_COLOR = (24, 21, 19)
HEADER_BG = (32, 27, 24)
CARD_BG = (36, 31, 28)
CARD_BORDER = (68, 59, 52)
FOOTER_BG = (28, 24, 22)
TEXT_PRIMARY = (242, 232, 218)
TEXT_MUTED = (182, 168, 152)
ACCENT_GOLD = (224, 178, 112)
BADGE_OK = (128, 206, 146)
BADGE_WARN = (232, 176, 98)


def _load_font(candidates: list[Path], size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in candidates:
        if path.is_file():
            try:
                return ImageFont.truetype(str(path), size=size)
            except OSError:
                continue
    return ImageFont.load_default()


def _truncate_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    max_width: int,
) -> str:
    if draw.textlength(text, font=font) <= max_width:
        return text
    ellipsis = "..."
    lo, hi = 0, len(text)
    while lo < hi:
        mid = (lo + hi + 1) // 2
        if draw.textlength(text[:mid] + ellipsis, font=font) <= max_width:
            lo = mid
        else:
            hi = mid - 1
    return text[:lo] + ellipsis


def _choose_auto_layout(count: int, requested_cols: int, requested_tile: int) -> tuple[int, int]:
    """Select a crisp balanced landscape grid for 1..100+ GLB previews."""
    if requested_cols > 0:
        cols = max(1, min(requested_cols, count))
    elif count <= 4:
        cols = count
    elif count <= 12:
        cols = 4
    elif count <= 25:
        cols = 5
    elif count <= 36:
        cols = 6
    elif count <= 48:
        cols = 8
    elif count <= 63:
        cols = 9  # 54 previews -> exact 9x6 grid
    else:
        cols = min(12, math.ceil(math.sqrt(count * 1.45)))

    if requested_tile > 0:
        tile = requested_tile
    elif count <= 36:
        tile = 256
    elif count <= 63:
        tile = 224
    else:
        tile = 192
    return cols, tile


def build_contact_sheet(
    preview_dir: Path,
    models_dir: Path,
    output_path: Path,
    *,
    cols: int = 0,
    tile_size: int = 0,
) -> dict[str, Any]:
    previews = sorted(preview_dir.glob("*_preview.png")) if preview_dir.is_dir() else []
    count = len(previews)
    if count == 0:
        return {
            "status": "EMPTY",
            "preview_dir": str(preview_dir),
            "output": str(output_path),
            "count": 0,
            "width": 0,
            "height": 0,
            "entries": [],
        }

    eff_cols, tile_size = _choose_auto_layout(count, cols, tile_size)
    rows = math.ceil(count / eff_cols)

    pad = 16
    gutter = 14
    card_pad = 6
    footer_h = 44
    header_h = 74

    card_w = tile_size + card_pad * 2
    card_h = tile_size + card_pad * 2 + footer_h

    sheet_w = pad * 2 + eff_cols * card_w + (eff_cols - 1) * gutter
    sheet_h = header_h + pad * 2 + rows * card_h + (rows - 1) * gutter

    sheet = Image.new("RGB", (sheet_w, sheet_h), BG_COLOR)
    draw = ImageDraw.Draw(sheet)

    title_font = _load_font(CJK_FONT_CANDIDATES, 24)
    subtitle_font = _load_font(MONO_CANDIDATES, 14)
    label_font = _load_font(LATIN_BOLD_CANDIDATES, 13)
    meta_font = _load_font(MONO_CANDIDATES, 11)

    # Collect entries and matching GLB sizes
    entries: list[dict[str, Any]] = []
    total_glb_kb = 0.0
    matched_glbs = 0

    for idx, p_path in enumerate(previews, start=1):
        stem = p_path.name.removesuffix("_preview.png")
        glb_path = models_dir / f"{stem}.glb"
        has_glb = glb_path.is_file()
        glb_kb = round(glb_path.stat().st_size / 1024.0, 1) if has_glb else 0.0
        if has_glb:
            total_glb_kb += glb_kb
            matched_glbs += 1
        entries.append(
            {
                "index": idx,
                "name": stem,
                "preview": str(p_path),
                "has_glb": has_glb,
                "glb_kb": glb_kb,
            }
        )

    # Header bar
    draw.rectangle((0, 0, sheet_w, header_h), fill=HEADER_BG)
    draw.line((0, header_h - 1, sheet_w, header_h - 1), fill=CARD_BORDER, width=1)
    draw.text(
        (pad, 14),
        f"《给明天留一份》 v10.0 — 3D Keepsake & Prop GLB Contact Sheet ({count} Renders)",
        fill=TEXT_PRIMARY,
        font=title_font,
    )
    draw.text(
        (pad, 46),
        f"grid={eff_cols}x{rows}  tile={tile_size}px  matched_glbs={matched_glbs}/{count}  total_glb_size={total_glb_kb / 1024.0:.2f} MB",
        fill=ACCENT_GOLD,
        font=subtitle_font,
    )

    # Composite cards
    for i, entry in enumerate(entries):
        col = i % eff_cols
        row = i // eff_cols
        cx = pad + col * (card_w + gutter)
        cy = header_h + pad + row * (card_h + gutter)

        # Card background & border
        draw.rounded_rectangle(
            (cx, cy, cx + card_w - 1, cy + card_h - 1),
            radius=8,
            fill=CARD_BG,
            outline=CARD_BORDER,
            width=1,
        )

        # Load and fit preview cleanly into tile_size x tile_size
        with Image.open(entry["preview"]) as src:
            rgb = src.convert("RGB")
            if rgb.size != (tile_size, tile_size):
                rgb = rgb.resize((tile_size, tile_size), Image.Resampling.LANCZOS)
            sheet.paste(rgb, (cx + card_pad, cy + card_pad))

        # Footer strip
        fy = cy + card_pad + tile_size
        draw.rectangle(
            (cx + 1, fy, cx + card_w - 2, cy + card_h - 2),
            fill=FOOTER_BG,
        )
        draw.line((cx + 1, fy, cx + card_w - 2, fy), fill=CARD_BORDER, width=1)

        title_text = _truncate_text(
            draw,
            f"#{entry['index']:02d} {entry['name']}",
            label_font,
            card_w - 16,
        )
        draw.text((cx + 8, fy + 6), title_text, fill=TEXT_PRIMARY, font=label_font)

        if entry["has_glb"]:
            meta_text = f"GLB {entry['glb_kb']:.1f} KB"
            meta_color = BADGE_OK
        else:
            meta_text = "PREVIEW ONLY"
            meta_color = BADGE_WARN
        draw.text((cx + 8, fy + 24), meta_text, fill=meta_color, font=meta_font)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output_path, optimize=True)

    return {
        "status": "OK",
        "preview_dir": str(preview_dir),
        "models_dir": str(models_dir),
        "output": str(output_path),
        "count": count,
        "matched_glbs": matched_glbs,
        "total_glb_kb": round(total_glb_kb, 1),
        "cols": eff_cols,
        "rows": rows,
        "width": sheet_w,
        "height": sheet_h,
        "output_kb": round(output_path.stat().st_size / 1024.0, 1),
        "entries": entries,
    }


def run_self_test() -> int:
    with tempfile.TemporaryDirectory(prefix="v10_contact_sheet_selftest_") as tmp:
        tmp_dir = Path(tmp)
        p_dir = tmp_dir / "previews"
        m_dir = tmp_dir / "models"
        p_dir.mkdir()
        m_dir.mkdir()
        for idx, color in enumerate([(180, 110, 80), (95, 145, 110), (110, 120, 175)], start=1):
            im = Image.new("RGB", (512, 512), color)
            im.save(p_dir / f"sample_prop_{idx:02d}_3d_preview.png")
            if idx <= 2:
                (m_dir / f"sample_prop_{idx:02d}_3d.glb").write_bytes(b"glTF" + b"\x00" * 2048)

        out = tmp_dir / "sheet_small.png"
        report_small = build_contact_sheet(p_dir, m_dir, out, cols=0, tile_size=128)

        # Verify 54-item auto-grid selects exact 9x6 layout
        p54_dir = tmp_dir / "previews54"
        p54_dir.mkdir()
        base_im = Image.new("RGB", (64, 64), (160, 130, 105))
        for idx in range(1, 55):
            base_im.save(p54_dir / f"prop_{idx:02d}_3d_preview.png")
        out54 = tmp_dir / "sheet_54.png"
        report_54 = build_contact_sheet(p54_dir, m_dir, out54, cols=0, tile_size=0)

        ok = (
            report_small["status"] == "OK"
            and report_small["count"] == 3
            and report_small["cols"] == 3
            and report_small["matched_glbs"] == 2
            and out.is_file()
            and report_54["status"] == "OK"
            and report_54["count"] == 54
            and report_54["cols"] == 9
            and report_54["rows"] == 6
            and out54.is_file()
        )
        print(
            json.dumps(
                {
                    "mode": "self_test",
                    "verdict": "PASS" if ok else "FAIL",
                    "small": {"count": report_small["count"], "cols": report_small["cols"], "rows": report_small["rows"]},
                    "large_54": {
                        "count": report_54["count"],
                        "cols": report_54["cols"],
                        "rows": report_54["rows"],
                        "width": report_54["width"],
                        "height": report_54["height"],
                    },
                },
                indent=2,
            )
        )
        return 0 if ok else 1


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Composite all rendered v10 GLB preview PNGs into a labeled contact sheet."
    )
    parser.add_argument("--preview-dir", type=Path, default=DEFAULT_PREVIEW_DIR)
    parser.add_argument("--models-dir", type=Path, default=DEFAULT_MODELS_DIR)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--cols", type=int, default=0, help="Grid columns (0 = auto-grid for 1..64+ previews).")
    parser.add_argument("--tile-size", type=int, default=0, help="Tile px (0 = auto-size based on count).")
    parser.add_argument("--allow-empty", action="store_true")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.self_test:
        return run_self_test()

    report = build_contact_sheet(
        args.preview_dir.resolve(),
        args.models_dir.resolve(),
        args.output.resolve(),
        cols=args.cols,
        tile_size=args.tile_size,
    )
    if args.json:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    else:
        print(
            f"[build_glb_contact_sheet] status={report['status']} count={report['count']} "
            f"matched_glbs={report.get('matched_glbs', 0)} size={report['width']}x{report['height']} "
            f"output={report['output']}"
        )
    if report["status"] == "EMPTY" and not args.allow_empty:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
