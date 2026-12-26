#!/usr/bin/env python3
"""subset_wordshop_font.py - CJK glyph coverage gate / subsetter for assets/fonts/PaperDesk.ttf.

Scans non-ASCII chars in data/*.json, scripts/**/*.gd, scenes/**/*.tscn.
  --check               exit 1 if any scanned char is absent from the font cmap (zero-missing gate)
  --subset OUT.ttf      write a subset font containing exactly the used chars (+ASCII) to OUT
  --in-place            with --subset: allowed to overwrite PaperDesk.ttf (otherwise refused)
  --report              list chars and where first seen
Never modifies PaperDesk.ttf unless --subset <font path> --in-place are both given.
"""
import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "assets" / "fonts" / "PaperDesk.ttf"
SCAN = [("data", "*.json"), ("scripts", "*.gd"), ("scenes", "*.tscn"), ("tools", "*.gd")]


def is_text_char(ch):
    o = ord(ch)
    if o == 0x3000:
        return True
    return o > 0x7F and not ch.isspace() and o not in (0xFEFF,)


def scan(root):
    used = {}
    for sub, pat in SCAN:
        base = root / sub
        if not base.exists():
            continue
        for f in sorted(base.rglob(pat)):
            try:
                text = f.read_text(encoding="utf-8")
            except UnicodeDecodeError:
                continue
            for ch in text:
                if is_text_char(ch) and ch not in used:
                    used[ch] = str(f.relative_to(root))
    return used


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", default=str(ROOT))
    ap.add_argument("--font", default=None)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--subset", metavar="OUT")
    ap.add_argument("--in-place", action="store_true")
    ap.add_argument("--report", action="store_true")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    root = Path(a.project)
    font = Path(a.font) if a.font else root / "assets" / "fonts" / "PaperDesk.ttf"
    try:
        from fontTools.ttLib import TTFont
    except ImportError:
        print("fontTools missing: pip install fonttools", file=sys.stderr)
        return 2
    if not font.exists():
        print(f"font not found: {font}", file=sys.stderr)
        return 2
    used = scan(root)
    cmap = set(TTFont(str(font)).getBestCmap())
    missing = {c: w for c, w in used.items() if ord(c) not in cmap}
    rc = 0
    if a.json:
        print(json.dumps({"scanned_chars": len(used), "missing": [
            {"char": c, "code": f"U+{ord(c):04X}", "first_seen": w} for c, w in sorted(missing.items())]},
            ensure_ascii=False, indent=2))
    else:
        print(f"scanned {len(used)} distinct non-ASCII chars; {len(missing)} missing from {font.name}")
        if a.report:
            for c, w in sorted(used.items()):
                print(f"  {c} U+{ord(c):04X} {w}")
        for c, w in sorted(missing.items()):
            print(f"  MISSING {c} U+{ord(c):04X} (first seen {w})")
    if a.check and missing:
        rc = 1
    if a.subset:
        out = Path(a.subset).resolve()
        if out == font.resolve() and not a.in_place:
            print("refusing to overwrite source font without --in-place", file=sys.stderr)
            return 2
        from fontTools import subset
        opts = subset.Options()
        opts.layout_features = ["*"]
        opts.notdef_outline = True
        opts.name_IDs = ["*"]
        opts.glyph_names = False
        f = subset.load_font(str(font), opts)
        s = subset.Subsetter(opts)
        s.populate(text="".join(sorted(c for c in used if ord(c) in cmap)) +
                   "".join(chr(i) for i in range(0x20, 0x7F)))
        s.subset(f)
        out.parent.mkdir(parents=True, exist_ok=True)
        subset.save_font(f, str(out), opts)
        print(f"wrote subset font {out} ({out.stat().st_size} bytes, {len(used) - len(missing)} CJK/non-ASCII glyphs)")
    return rc


if __name__ == "__main__":
    sys.exit(main())
