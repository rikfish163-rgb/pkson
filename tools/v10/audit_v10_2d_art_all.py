#!/usr/bin/env python3
"""Comprehensive v10 2D Art Auditor & Keepsakes Gallery Contact Sheet Builder.

Audits all PNG assets across:
  - game/assets/scenes/       (10/10 canonical 16:9 scenes, lum/dark/oversat gates)
  - game/assets/props/ (+v10) (256x256/512x512 straight-alpha RGBA props)
  - game/assets/keepsakes/    (512x320 Act vignettes + 1024x768 v10 keepsake cards)
  - game/assets/ui/v10/       (9/9 64x64 transparent RGBA pocket UI icons)
  - game/assets/icon.png      (512x512 launcher icon)

Also invokes the bundled create-game-assets/scripts/asset_report.py and
build_preview_sheet.py for keepsakes_gallery_contact_sheet.png.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image


REPO_ROOT = Path("/home/dianrobot/pkson")
GAME_ASSETS = REPO_ROOT / "game" / "assets"
ASSET_REPORT_PY = REPO_ROOT / ".agents" / "skills" / "create-game-assets" / "scripts" / "asset_report.py"
PREVIEW_SHEET_PY = REPO_ROOT / ".agents" / "skills" / "create-game-assets" / "scripts" / "build_preview_sheet.py"

CANONICAL_10_SCENES = [
    "scene_00_title_warm_window.png",
    "scene_01_rain_commute_store.png",
    "scene_02_apt_night_desk.png",
    "scene_03_hallway_outage_awning.png",
    "scene_04_dusk_doorway_kitchen.png",
    "scene_05_morning_open_window.png",
    "scene_06_rainy_balcony_pothos.png",
    "scene_07_alley_parcel_bench.png",
    "scene_08_midnight_kitchen_corner.png",
    "scene_09_keepsake_desk_workbench.png",
]

CANONICAL_9_UI_ICONS = [
    "icon_phone.png",
    "icon_radio.png",
    "icon_3d_desk.png",
    "icon_journal.png",
    "icon_map.png",
    "icon_wax_seal.png",
    "icon_cat_paw.png",
    "icon_tea_steam.png",
    "icon_rain_drop.png",
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def measure_rgb_metrics(rgb_u8: np.ndarray) -> dict[str, float]:
    srgb = rgb_u8.astype(np.float32) / 255.0
    lin = np.where(srgb <= 0.04045, srgb / 12.92, ((srgb + 0.055) / 1.055) ** 2.4)
    lum = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
    maxc = np.max(srgb, axis=-1)
    minc = np.min(srgb, axis=-1)
    sat = np.where(maxc > 1e-6, (maxc - minc) / np.maximum(maxc, 1e-6), 0.0)
    lit = maxc >= 0.25
    oversat = (sat > 0.85) & lit
    return {
        "lum_mean": round(float(np.mean(lum)), 4),
        "lum_p50": round(float(np.percentile(lum, 50)), 4),
        "dark_pixel_ratio": round(float(np.mean(lum < 0.005)), 4),
        "oversat_pixel_ratio": round(float(np.mean(oversat)), 4),
        "lit_sat_mean": round(float(np.mean(sat[lit])) if np.any(lit) else 0.0, 4),
        "warmth_rb": round(float(np.mean(srgb[..., 0] - srgb[..., 2])), 4),
    }


def run_asset_report(paths: list[Path], expect_size: str | None = None, require_alpha: bool = False) -> tuple[bool, dict[str, Any]]:
    if not paths or not ASSET_REPORT_PY.exists():
        return True, {"ok": True, "skipped": True}
    cmd = [sys.executable, str(ASSET_REPORT_PY)] + [str(p) for p in paths] + ["--json"]
    if expect_size:
        cmd += ["--expect-size", expect_size]
    if require_alpha:
        cmd += ["--require-alpha"]
    res = subprocess.run(cmd, capture_output=True, text=True)
    try:
        data = json.loads(res.stdout)
    except Exception:
        data = {"ok": False, "stdout": res.stdout[-300:], "stderr": res.stderr[-300:]}
    return (res.returncode == 0 and bool(data.get("ok"))), data


def audit_all(assets_root: Path, contact_sheet_out: Path | None) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []
    categories: dict[str, Any] = {}

    # 1. Scenes (10/10)
    scenes_dir = assets_root / "scenes"
    scene_files = sorted(scenes_dir.glob("*.png")) if scenes_dir.is_dir() else []
    scene_names = {p.name for p in scene_files}
    missing_scenes = [n for n in CANONICAL_10_SCENES if n not in scene_names]
    for m in missing_scenes:
        blockers.append(f"MISSING_SCENE: {m}")

    scene_records = []
    for p in scene_files:
        with Image.open(p) as im:
            w, h = im.size
            mode = im.mode
            rgb = np.asarray(im.convert("RGB"), dtype=np.uint8)
        m = measure_rgb_metrics(rgb)
        probs = []
        if (w, h) not in ((1280, 720), (1920, 1080)):
            probs.append(f"unexpected_size:{w}x{h}")
        if m["lum_mean"] < 0.18 or m["lum_mean"] > 0.70:
            probs.append(f"lum_mean_out_of_range:{m['lum_mean']}")
        if m["dark_pixel_ratio"] > 0.15:
            probs.append(f"dark_pixel_ratio_high:{m['dark_pixel_ratio']}")
        if m["oversat_pixel_ratio"] > 0.03:
            probs.append(f"oversat_high:{m['oversat_pixel_ratio']}")
        for pr in probs:
            blockers.append(f"SCENE:{p.name}:{pr}")
        scene_records.append({
            "file": p.name, "size": f"{w}x{h}", "mode": mode, "bytes": p.stat().st_size,
            "sha256": sha256_file(p), **m, "problems": probs,
        })
    ar_sc_ok, _ = run_asset_report(scene_files, expect_size="1280x720")
    if not ar_sc_ok:
        blockers.append("ASSET_REPORT_FAIL:scenes")
    categories["scenes"] = {
        "count": len(scene_files), "expected_min": len(CANONICAL_10_SCENES),
        "missing": missing_scenes, "asset_report_ok": ar_sc_ok, "items": scene_records,
    }

    # 2. Props (game/assets/props/ + game/assets/props/v10/)
    props_dir = assets_root / "props"
    prop_files = sorted(props_dir.rglob("*.png")) if props_dir.is_dir() else []
    prop_records = []
    for p in prop_files:
        rel = str(p.relative_to(props_dir))
        with Image.open(p) as im:
            w, h = im.size
            mode = im.mode
            rgba = np.asarray(im.convert("RGBA"), dtype=np.uint8)
        alpha = rgba[..., 3]
        transp = float(np.mean(alpha == 0))
        opaque = float(np.mean(alpha > 128))
        probs = []
        if (w, h) not in ((256, 256), (512, 512)):
            probs.append(f"unexpected_size:{w}x{h}")
        if mode != "RGBA" or int(alpha.min()) > 0 or transp <= 0.0:
            probs.append("missing_transparency")
        if opaque < 0.04 or opaque > 0.96:
            warnings.append(f"PROP:{rel}:unusual_opaque_ratio:{opaque:.3f}")
        for pr in probs:
            blockers.append(f"PROP:{rel}:{pr}")
        prop_records.append({
            "file": rel, "size": f"{w}x{h}", "mode": mode, "bytes": p.stat().st_size,
            "opaque_ratio": round(opaque, 4), "transparent_ratio": round(transp, 4),
            "sha256": sha256_file(p), "problems": probs,
        })
    ar_pr_ok, _ = run_asset_report(prop_files, expect_size="256x256", require_alpha=True)
    if not ar_pr_ok:
        blockers.append("ASSET_REPORT_FAIL:props")
    v9_props_count = sum(1 for p in prop_files if p.parent == props_dir)
    v10_props_count = len(prop_files) - v9_props_count
    categories["props"] = {
        "total": len(prop_files), "core_v9": v9_props_count, "v10": v10_props_count,
        "asset_report_ok": ar_pr_ok, "items": prop_records,
    }

    # 3. Keepsakes (game/assets/keepsakes/)
    ks_dir = assets_root / "keepsakes"
    ks_files = sorted(ks_dir.glob("*.png")) if ks_dir.is_dir() else []
    ks_records = []
    for p in ks_files:
        with Image.open(p) as im:
            w, h = im.size
            mode = im.mode
            rgb = np.asarray(im.convert("RGB"), dtype=np.uint8)
        m = measure_rgb_metrics(rgb)
        probs = []
        if (w, h) not in ((512, 320), (1024, 768)):
            probs.append(f"unexpected_size:{w}x{h}")
        if m["lum_mean"] < 0.18 or m["lum_mean"] > 0.72:
            probs.append(f"lum_mean_out_of_range:{m['lum_mean']}")
        if m["dark_pixel_ratio"] > 0.15:
            probs.append(f"dark_pixel_ratio_high:{m['dark_pixel_ratio']}")
        if m["oversat_pixel_ratio"] > 0.03:
            probs.append(f"oversat_high:{m['oversat_pixel_ratio']}")
        for pr in probs:
            blockers.append(f"KEEPSAKE:{p.name}:{pr}")
        ks_records.append({
            "file": p.name, "size": f"{w}x{h}", "mode": mode, "bytes": p.stat().st_size,
            "sha256": sha256_file(p), **m, "problems": probs,
        })
    ar_ks_ok, _ = run_asset_report(ks_files)
    if not ar_ks_ok:
        blockers.append("ASSET_REPORT_FAIL:keepsakes")
    categories["keepsakes"] = {
        "count": len(ks_files), "asset_report_ok": ar_ks_ok, "items": ks_records,
    }

    # 4. UI Icons (game/assets/ui/v10/, 9/9)
    ui_dir = assets_root / "ui" / "v10"
    ui_files = sorted(ui_dir.glob("*.png")) if ui_dir.is_dir() else []
    ui_names = {p.name for p in ui_files}
    missing_icons = [n for n in CANONICAL_9_UI_ICONS if n not in ui_names]
    for m in missing_icons:
        blockers.append(f"MISSING_UI_ICON: {m}")
    ui_records = []
    for p in ui_files:
        with Image.open(p) as im:
            w, h = im.size
            mode = im.mode
            rgba = np.asarray(im.convert("RGBA"), dtype=np.uint8)
        alpha = rgba[..., 3]
        probs = []
        if (w, h) != (64, 64):
            probs.append(f"unexpected_size:{w}x{h}")
        if mode != "RGBA" or int(alpha.min()) > 0:
            probs.append("missing_transparency")
        for pr in probs:
            blockers.append(f"UI_ICON:{p.name}:{pr}")
        ui_records.append({
            "file": p.name, "size": f"{w}x{h}", "mode": mode, "bytes": p.stat().st_size,
            "sha256": sha256_file(p), "problems": probs,
        })
    ar_ui_ok, _ = run_asset_report(ui_files, expect_size="64x64", require_alpha=True)
    if not ar_ui_ok:
        blockers.append("ASSET_REPORT_FAIL:ui_icons")
    categories["ui_icons"] = {
        "count": len(ui_files), "expected_min": len(CANONICAL_9_UI_ICONS),
        "missing": missing_icons, "asset_report_ok": ar_ui_ok, "items": ui_records,
    }

    # 5. Launcher Icon (game/assets/icon.png)
    icon_p = assets_root / "icon.png"
    icon_rec: dict[str, Any] = {"present": icon_p.exists()}
    if icon_p.exists():
        with Image.open(icon_p) as im:
            w, h = im.size
            rgb = np.asarray(im.convert("RGB"), dtype=np.uint8)
        m = measure_rgb_metrics(rgb)
        ar_ic_ok, _ = run_asset_report([icon_p], expect_size="512x512")
        if not ar_ic_ok:
            blockers.append("ASSET_REPORT_FAIL:icon.png")
        icon_rec.update({"size": f"{w}x{h}", "bytes": icon_p.stat().st_size, "sha256": sha256_file(icon_p), "asset_report_ok": ar_ic_ok, **m})
    else:
        blockers.append("MISSING_ICON:icon.png")
    categories["launcher_icon"] = icon_rec

    # 6. Build Keepsakes Gallery Contact Sheet
    sheet_written = None
    if contact_sheet_out and ks_files and PREVIEW_SHEET_PY.exists():
        contact_sheet_out.parent.mkdir(parents=True, exist_ok=True)
        cols = 4 if len(ks_files) >= 4 else max(1, len(ks_files))
        cmd = [
            sys.executable, str(PREVIEW_SHEET_PY),
            *[str(p) for p in ks_files],
            "--out", str(contact_sheet_out),
            "--columns", str(cols),
            "--cell-size", "384",
            "--padding", "16",
        ]
        res = subprocess.run(cmd, capture_output=True, text=True)
        if res.returncode == 0 and contact_sheet_out.exists():
            sheet_written = str(contact_sheet_out)
        else:
            blockers.append(f"CONTACT_SHEET_BUILD_FAILED:{res.stderr.strip()}")

    total_pngs = len(scene_files) + len(prop_files) + len(ks_files) + len(ui_files) + (1 if icon_p.exists() else 0)
    verdict = "PASS" if len(blockers) == 0 else "FAIL"
    return {
        "schema": "pkson.v10.2d_art_audit.v1",
        "verdict": verdict,
        "total_pngs_audited": total_pngs,
        "summary": {
            "scenes": len(scene_files),
            "props_total": len(prop_files),
            "props_core_v9": v9_props_count,
            "props_v10": v10_props_count,
            "keepsakes": len(ks_files),
            "ui_icons": len(ui_files),
            "launcher_icon": 1 if icon_p.exists() else 0,
            "blockers": len(blockers),
            "warnings": len(warnings),
        },
        "keepsakes_contact_sheet": sheet_written,
        "blockers": blockers,
        "warnings": warnings,
        "categories": categories,
    }


def run_self_test() -> int:
    """Red-before-green self-test verifying dark-void and missing-alpha rejection."""
    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        (root / "scenes").mkdir()
        (root / "props").mkdir()
        (root / "keepsakes").mkdir()
        (root / "ui" / "v10").mkdir(parents=True)
        # Deliberate dark-void scene + opaque prop -> must FAIL
        Image.new("RGB", (1280, 720), (2, 2, 2)).save(root / "scenes" / "scene_00_title_warm_window.png")
        Image.new("RGB", (256, 256), (120, 100, 90)).save(root / "props" / "prop_bad.png")
        bad = audit_all(root, None)
        assert bad["verdict"] == "FAIL", "Expected FAIL on dark-void + missing assets"
        assert any("dark_pixel_ratio_high" in b for b in bad["blockers"]), "Expected dark-void catch"
        assert any("missing_transparency" in b for b in bad["blockers"]), "Expected missing-alpha catch"
    print("SELF_TEST PASS: caught dark-void, missing-alpha, and missing canonical assets.")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Audit all v9+v10 2D PNG art assets and build keepsakes contact sheet.")
    ap.add_argument("--assets-root", type=Path, default=GAME_ASSETS)
    ap.add_argument("--json", type=Path, default=REPO_ROOT / "build" / "v10" / "audit_v10_2d_art_report.json")
    ap.add_argument("--contact-sheet", type=Path, default=REPO_ROOT / "build" / "v10" / "keepsakes_gallery_contact_sheet.png")
    ap.add_argument("--self-test", action="store_true")
    args = ap.parse_args()

    if args.self_test:
        return run_self_test()

    rep = audit_all(args.assets_root, args.contact_sheet)
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(rep, indent=2, ensure_ascii=False), encoding="utf-8")

    s = rep["summary"]
    print(
        f"[2D_ART_AUDIT {rep['verdict']}] total={rep['total_pngs_audited']} "
        f"scenes={s['scenes']}/10 props={s['props_total']} (v9={s['props_core_v9']}, v10={s['props_v10']}) "
        f"keepsakes={s['keepsakes']} ui_icons={s['ui_icons']}/9 icon={s['launcher_icon']}/1 "
        f"blockers={s['blockers']} warnings={s['warnings']}"
    )
    if rep["blockers"]:
        for b in rep["blockers"]:
            print("  BLOCKER:", b)
    if rep["keepsakes_contact_sheet"]:
        print("  CONTACT_SHEET:", rep["keepsakes_contact_sheet"])
    return 0 if rep["verdict"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
