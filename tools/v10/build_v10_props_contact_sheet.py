#!/usr/bin/env python3
"""Build a labeled checkerboard contact sheet for all v10 transparent RGBA props.

Composites all `*.png` assets under `game/assets/props/` and
`game/assets/props/v10/` onto a clean neutral checkerboard grid at
`build/v10/props_all_contact_sheet.png`, annotating each tile with its index,
asset name, source group (`BASE` / `V10`), dimensions, mode, and alpha coverage
statistics (`cov` = alpha > 0, `opq` = alpha > 128, `tr` = alpha == 0).

Exit codes:
  0 — contact sheet generated (or `--self-test` passed)
  1 — no props found (unless `--allow-empty`) or generation/self-test failed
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
DEFAULT_PROPS_DIR = REPO_ROOT / "game" / "assets" / "props"
DEFAULT_V10_DIR = DEFAULT_PROPS_DIR / "v10"
DEFAULT_OUTPUT = REPO_ROOT / "build" / "v10" / "props_all_contact_sheet.png"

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

# Warm studio frame + neutral high-contrast checkerboard for alpha inspection
BG_COLOR = (24, 21, 19)
HEADER_BG = (32, 27, 24)
CARD_BG = (36, 31, 28)
CARD_BORDER = (68, 59, 52)
FOOTER_BG = (28, 24, 22)
TEXT_PRIMARY = (242, 232, 218)
TEXT_MUTED = (182, 168, 152)
ACCENT_GOLD = (224, 178, 112)
TAG_V10_BG = (86, 64, 34)
TAG_V10_FG = (244, 204, 134)
TAG_BASE_BG = (52, 47, 43)
TAG_BASE_FG = (196, 184, 170)
BADGE_OK = (128, 206, 146)
BADGE_WARN = (232, 176, 98)

CHECKER_LIGHT = (218, 214, 208, 255)
CHECKER_DARK = (184, 179, 172, 255)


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
    if max_width <= 0:
        return ""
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


def _make_checkerboard(size: int, square: int = 12) -> Image.Image:
    """Create a clean RGBA checkerboard image of `(size, size)`."""
    sq = max(4, square)
    board = Image.new("RGBA", (size, size), CHECKER_LIGHT)
    draw = ImageDraw.Draw(board)
    for y in range(0, size, sq):
        row_idx = y // sq
        for x in range(0, size, sq):
            col_idx = x // sq
            if (row_idx + col_idx) % 2 == 1:
                draw.rectangle(
                    (x, y, min(x + sq - 1, size - 1), min(y + sq - 1, size - 1)),
                    fill=CHECKER_DARK,
                )
    return board


def _analyze_prop(path: Path, group: str) -> dict[str, Any]:
    with Image.open(path) as im:
        width, height = im.size
        mode = im.mode
        has_alpha = "A" in im.getbands()
        total_px = max(1, width * height)
        if has_alpha:
            alpha = im.getchannel("A")
            hist = alpha.histogram()
            transparent_px = hist[0]
            nonzero_px = total_px - transparent_px
            opaque_px = sum(hist[129:256])
            semi_px = nonzero_px - opaque_px
            # Border check: inspect 1px outer perimeter for solid matte leaks
            border_nonzero = 0
            border_total = 0
            px = alpha.load()
            if px is not None:
                for x in range(width):
                    border_total += 2
                    if px[x, 0] > 16:
                        border_nonzero += 1
                    if px[x, height - 1] > 16:
                        border_nonzero += 1
                for y in range(1, max(1, height - 1)):
                    border_total += 2
                    if px[0, y] > 16:
                        border_nonzero += 1
                    if px[width - 1, y] > 16:
                        border_nonzero += 1
            border_cov_pct = round(border_nonzero / max(1, border_total) * 100.0, 1)
        else:
            transparent_px = 0
            nonzero_px = total_px
            opaque_px = total_px
            semi_px = 0
            border_cov_pct = 100.0

        alpha_cov_pct = round(nonzero_px / total_px * 100.0, 1)
        opaque_pct = round(opaque_px / total_px * 100.0, 1)
        semi_pct = round(semi_px / total_px * 100.0, 1)
        transparent_pct = round(transparent_px / total_px * 100.0, 1)

        is_transparent_rgba = (
            mode == "RGBA"
            and has_alpha
            and transparent_pct >= 5.0
            and alpha_cov_pct >= 2.0
        )

    return {
        "name": path.stem,
        "filename": path.name,
        "group": group,
        "path": str(path),
        "mode": mode,
        "has_alpha": has_alpha,
        "width": width,
        "height": height,
        "size_kb": round(path.stat().st_size / 1024.0, 1),
        "alpha_cov_pct": alpha_cov_pct,
        "opaque_pct": opaque_pct,
        "semi_pct": semi_pct,
        "transparent_pct": transparent_pct,
        "border_cov_pct": border_cov_pct,
        "alpha_ok": is_transparent_rgba,
    }


def _collect_props(props_dir: Path, v10_dir: Path) -> list[tuple[str, Path]]:
    items: list[tuple[str, Path]] = []
    seen: set[Path] = set()
    if props_dir.is_dir():
        for p in sorted(props_dir.glob("*.png")):
            rp = p.resolve()
            if rp not in seen:
                seen.add(rp)
                items.append(("base", p))
    if v10_dir.is_dir():
        for p in sorted(v10_dir.glob("*.png")):
            rp = p.resolve()
            if rp not in seen:
                seen.add(rp)
                items.append(("v10", p))
    return items


def _choose_auto_layout(count: int, requested_cols: int, requested_tile: int) -> tuple[int, int]:
    """Select a crisp balanced landscape grid for 1..100+ props."""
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
    elif count <= 49:
        cols = 7  # 41 props -> clean 7x6 grid
    elif count <= 64:
        cols = 8
    else:
        cols = min(10, math.ceil(math.sqrt(count * 1.35)))

    if requested_tile > 0:
        tile = requested_tile
    elif count <= 25:
        tile = 256
    elif count <= 49:
        tile = 208
    else:
        tile = 184
    return cols, tile


def _composite_on_checker(src_path: Path, checker: Image.Image, tile_size: int) -> Image.Image:
    """Alpha-composite a prop centered onto a checkerboard tile without distortion."""
    canvas = checker.copy()
    with Image.open(src_path) as raw:
        rgba = raw.convert("RGBA")
        w, h = rgba.size
        if w != tile_size or h != tile_size:
            scale = min(tile_size / max(1, w), tile_size / max(1, h))
            new_w = max(1, int(round(w * scale)))
            new_h = max(1, int(round(h * scale)))
            rgba = rgba.resize((new_w, new_h), Image.Resampling.LANCZOS)
        ox = (tile_size - rgba.width) // 2
        oy = (tile_size - rgba.height) // 2
        overlay = Image.new("RGBA", (tile_size, tile_size), (0, 0, 0, 0))
        overlay.paste(rgba, (ox, oy))
        composited = Image.alpha_composite(canvas, overlay)
    return composited.convert("RGB")


def build_props_contact_sheet(
    props_dir: Path,
    v10_dir: Path,
    output_path: Path,
    *,
    cols: int = 0,
    tile_size: int = 0,
    checker_size: int = 12,
) -> dict[str, Any]:
    raw_items = _collect_props(props_dir, v10_dir)
    count = len(raw_items)
    if count == 0:
        return {
            "status": "EMPTY",
            "props_dir": str(props_dir),
            "v10_dir": str(v10_dir),
            "output": str(output_path),
            "count": 0,
            "width": 0,
            "height": 0,
            "entries": [],
        }

    entries: list[dict[str, Any]] = []
    for idx, (group, path) in enumerate(raw_items, start=1):
        info = _analyze_prop(path, group)
        info["index"] = idx
        entries.append(info)

    base_count = sum(1 for e in entries if e["group"] == "base")
    v10_count = sum(1 for e in entries if e["group"] == "v10")
    rgba_ok_count = sum(1 for e in entries if e["alpha_ok"])
    covs = [e["alpha_cov_pct"] for e in entries]
    mean_cov = round(sum(covs) / count, 1)
    min_cov = round(min(covs), 1)
    max_cov = round(max(covs), 1)

    eff_cols, tile_size = _choose_auto_layout(count, cols, tile_size)
    rows = math.ceil(count / eff_cols)

    pad = 16
    gutter = 14
    card_pad = 6
    footer_h = 46
    header_h = 74

    card_w = tile_size + card_pad * 2
    card_h = tile_size + card_pad * 2 + footer_h

    sheet_w = pad * 2 + eff_cols * card_w + (eff_cols - 1) * gutter
    sheet_h = header_h + pad * 2 + rows * card_h + (rows - 1) * gutter

    sheet = Image.new("RGB", (sheet_w, sheet_h), BG_COLOR)
    draw = ImageDraw.Draw(sheet)

    title_font = _load_font(CJK_FONT_CANDIDATES, 24)
    subtitle_font = _load_font(MONO_CANDIDATES, 13)
    label_font = _load_font(LATIN_BOLD_CANDIDATES, 12)
    meta_font = _load_font(MONO_CANDIDATES, 10)
    tag_font = _load_font(LATIN_BOLD_CANDIDATES, 10)

    # Header bar
    draw.rectangle((0, 0, sheet_w, header_h), fill=HEADER_BG)
    draw.line((0, header_h - 1, sheet_w, header_h - 1), fill=CARD_BORDER, width=1)
    draw.text(
        (pad, 14),
        f"《给明天留一份》 v10.0 — Transparent RGBA Props Contact Sheet ({count} Props)",
        fill=TEXT_PRIMARY,
        font=title_font,
    )
    draw.text(
        (pad, 46),
        (
            f"base={base_count}  v10={v10_count}  alpha_ok={rgba_ok_count}/{count}  "
            f"cov_mean={mean_cov:.1f}%  cov_range=[{min_cov:.1f}%..{max_cov:.1f}%]  "
            f"grid={eff_cols}x{rows}  tile={tile_size}px"
        ),
        fill=ACCENT_GOLD,
        font=subtitle_font,
    )

    checker = _make_checkerboard(tile_size, square=checker_size)

    for i, entry in enumerate(entries):
        col = i % eff_cols
        row = i // eff_cols
        cx = pad + col * (card_w + gutter)
        cy = header_h + pad + row * (card_h + gutter)

        # Card frame
        draw.rounded_rectangle(
            (cx, cy, cx + card_w - 1, cy + card_h - 1),
            radius=8,
            fill=CARD_BG,
            outline=CARD_BORDER,
            width=1,
        )

        # Checkerboard + RGBA prop composite
        tile_rgb = _composite_on_checker(Path(entry["path"]), checker, tile_size)
        sheet.paste(tile_rgb, (cx + card_pad, cy + card_pad))

        # Footer strip
        fy = cy + card_pad + tile_size
        draw.rectangle(
            (cx + 1, fy, cx + card_w - 2, cy + card_h - 2),
            fill=FOOTER_BG,
        )
        draw.line((cx + 1, fy, cx + card_w - 2, fy), fill=CARD_BORDER, width=1)

        # Group badge pill on the right of line 1
        tag_text = "V10" if entry["group"] == "v10" else "BASE"
        tag_bg = TAG_V10_BG if entry["group"] == "v10" else TAG_BASE_BG
        tag_fg = TAG_V10_FG if entry["group"] == "v10" else TAG_BASE_FG
        tag_w = int(math.ceil(draw.textlength(tag_text, font=tag_font))) + 10
        tag_h = 15
        tx1 = cx + card_w - 7
        tx0 = tx1 - tag_w
        ty0 = fy + 5
        draw.rounded_rectangle((tx0, ty0, tx1, ty0 + tag_h), radius=4, fill=tag_bg)
        draw.text((tx0 + 5, ty0 + 2), tag_text, fill=tag_fg, font=tag_font)

        # Line 1: index + prop name
        short_name = entry["name"].removeprefix("prop_")
        title_text = _truncate_text(
            draw,
            f"#{entry['index']:02d} {short_name}",
            label_font,
            (tx0 - (cx + 8)) - 4,
        )
        draw.text((cx + 8, fy + 6), title_text, fill=TEXT_PRIMARY, font=label_font)

        # Line 2: alpha coverage stats
        if entry["alpha_ok"]:
            meta_text = f"cov {entry['alpha_cov_pct']:4.1f}% | opq {entry['opaque_pct']:4.1f}% | tr {entry['transparent_pct']:4.1f}%"
            meta_color = BADGE_OK
        else:
            meta_text = f"{entry['mode']} cov {entry['alpha_cov_pct']:4.1f}% | tr {entry['transparent_pct']:4.1f}%"
            meta_color = BADGE_WARN
        meta_text = _truncate_text(draw, meta_text, meta_font, card_w - 16)
        draw.text((cx + 8, fy + 25), meta_text, fill=meta_color, font=meta_font)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output_path, optimize=True)

    return {
        "status": "OK",
        "props_dir": str(props_dir),
        "v10_dir": str(v10_dir),
        "output": str(output_path),
        "count": count,
        "base_count": base_count,
        "v10_count": v10_count,
        "alpha_ok_count": rgba_ok_count,
        "mean_alpha_cov_pct": mean_cov,
        "min_alpha_cov_pct": min_cov,
        "max_alpha_cov_pct": max_cov,
        "cols": eff_cols,
        "rows": rows,
        "tile_size": tile_size,
        "width": sheet_w,
        "height": sheet_h,
        "output_kb": round(output_path.stat().st_size / 1024.0, 1),
        "entries": entries,
    }


def run_self_test() -> int:
    with tempfile.TemporaryDirectory(prefix="v10_props_sheet_selftest_") as tmp:
        tmp_dir = Path(tmp)
        base_dir = tmp_dir / "props"
        v10_dir = base_dir / "v10"
        base_dir.mkdir()
        v10_dir.mkdir()

        # 2 base RGBA props + 1 v10 RGBA prop + 1 RGB prop (warn)
        im1 = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ImageDraw.Draw(im1).ellipse((48, 48, 208, 208), fill=(210, 120, 80, 255))
        im1.save(base_dir / "prop_alpha_base.png")

        im2 = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
        ImageDraw.Draw(im2).rectangle((80, 32, 176, 224), fill=(90, 160, 120, 220))
        im2.save(v10_dir / "prop_alpha_v10.png")

        im3 = Image.new("RGB", (256, 256), (140, 130, 120))
        im3.save(v10_dir / "prop_opaque_warn.png")

        out = tmp_dir / "props_test_sheet.png"
        report = build_props_contact_sheet(base_dir, v10_dir, out, cols=0, tile_size=128)

        ok = (
            report["status"] == "OK"
            and report["count"] == 3
            and report["base_count"] == 1
            and report["v10_count"] == 2
            and report["alpha_ok_count"] == 2
            and out.is_file()
        )
        print(
            json.dumps(
                {
                    "mode": "self_test",
                    "verdict": "PASS" if ok else "FAIL",
                    "count": report["count"],
                    "alpha_ok_count": report["alpha_ok_count"],
                    "size": f"{report['width']}x{report['height']}",
                },
                indent=2,
            )
        )
        return 0 if ok else 1


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Composite all transparent RGBA props under game/assets/props/ and game/assets/props/v10/ onto a checkerboard contact sheet."
    )
    parser.add_argument("--props-dir", type=Path, default=DEFAULT_PROPS_DIR)
    parser.add_argument("--v10-dir", type=Path, default=DEFAULT_V10_DIR)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--cols", type=int, default=0, help="Grid columns (0 = auto-grid).")
    parser.add_argument("--tile-size", type=int, default=0, help="Tile px (0 = auto-size).")
    parser.add_argument("--checker-size", type=int, default=12, help="Checkerboard square size in px.")
    parser.add_argument("--allow-empty", action="store_true")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.self_test:
        return run_self_test()

    report = build_props_contact_sheet(
        args.props_dir.resolve(),
        args.v10_dir.resolve(),
        args.output.resolve(),
        cols=args.cols,
        tile_size=args.tile_size,
        checker_size=args.checker_size,
    )
    if args.json:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    else:
        print(
            f"[build_v10_props_contact_sheet] status={report['status']} count={report['count']} "
            f"(base={report.get('base_count', 0)}, v10={report.get('v10_count', 0)}) "
            f"alpha_ok={report.get('alpha_ok_count', 0)}/{report['count']} "
            f"cov_mean={report.get('mean_alpha_cov_pct', 0.0):.1f}% "
            f"cov_range=[{report.get('min_alpha_cov_pct', 0.0):.1f}%..{report.get('max_alpha_cov_pct', 0.0):.1f}%] "
            f"size={report['width']}x{report['height']} output_kb={report.get('output_kb', 0.0):.1f} "
            f"output={report['output']}"
        )
    if report["status"] == "EMPTY" and not args.allow_empty:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
