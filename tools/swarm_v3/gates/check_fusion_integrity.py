#!/usr/bin/env python3
"""Gate G7_FLOW_AND_ART_INTEGRITY checker for Swarm v3.

Hard-checks invariants on `game/`:
1. All 6 watercolor plates exist on disk (`game/assets/scenes/scene_00..05*.png`)
   and are valid PNGs > 100 KB.
2. Zero voice/mic violations:
   - `driver/enable_input=false` in `game/project.godot`
   - zero `record_audio=true` in `game/data/`, `game/scripts/`, and `game/export_presets.cfg`
   - `story_voice_bindings.json` has `ambient_beds_only` (and zero `voices/lines/` bindings)
3. Zero `??` mojibake or forbidden missing glyphs (U+26A1, U+2504, U+26A0, U+2702, U+2713)
   in `game/scripts/fusion/`, `game/scripts/prototype_d/`, `game/data/story/`, and
   `game/tools/playtest_driver_fusion.gd` (when present).
4. `game/default_bus_layout.tres` exists.
5. When `--telemetry <playtest_telemetry.json>` is provided AND `--mode fusion`:
   - `acts_visited >= --min-acts` (default 5)
   - `meaningful_interactions >= --min-interactions` (default 8)
   - `distinct_verbs >= --min-verbs` (default 4)
   - `watercolor_plates_rendered >= --min-plates` (default 5)
   - `cursor_hearts_end > cursor_hearts_start` (if `--require-heart-growth`)
   - `personas_passed`: `thoughtful == True` and `random_clicker_did_not_win == True`
   - `audio_peak_db > -70.0` (if `--require-audio-signal` and not `--audio-dummy-ok`)

Emits `fusion_integrity.json` with strict `PASS|REJECT` verdict.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

from PIL import Image


PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
MIN_PLATE_BYTES = 100 * 1024  # 100 KB
SCENE_PREFIXES = ("scene_00", "scene_01", "scene_02", "scene_03", "scene_04", "scene_05")
FORBIDDEN_GLYPHS = ("⚡", "┄", "⚠", "✂", "✓")
TEXT_EXTS = {".gd", ".json", ".tres", ".tscn", ".cfg", ".txt", ".md"}


def _configure_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="backslashreplace")


def _record(checks: list[dict[str, Any]], check_id: str, ok: bool, detail: str) -> None:
    checks.append({"id": check_id, "status": "PASS" if ok else "REJECT", "detail": detail})


EXACT_SCENE_PLATES = (
    "scene_00_title_warm_window.png",
    "scene_01_rain_commute_store.png",
    "scene_02_apt_night_desk.png",
    "scene_03_hallway_outage_awning.png",
    "scene_04_dusk_doorway_kitchen.png",
    "scene_05_morning_open_window.png",
)


def _check_watercolor_plates(project_dir: Path, checks: list[dict[str, Any]]) -> None:
    scenes_dir = project_dir / "assets" / "scenes"
    if not scenes_dir.is_dir():
        _record(checks, "plates_dir_exists", False, f"Missing directory: {scenes_dir.as_posix()}")
        return

    for idx, fname in enumerate(EXACT_SCENE_PLATES):
        prefix = f"scene_{idx:02d}"
        p = scenes_dir / fname
        if not p.is_file():
            _record(checks, f"plate_{prefix}", False, f"Missing exact canonical plate {fname} in {scenes_dir.as_posix()}")
            continue
        size = p.stat().st_size
        if size <= MIN_PLATE_BYTES:
            _record(checks, f"plate_{prefix}", False, f"{p.name} too small ({size} bytes <= {MIN_PLATE_BYTES})")
            continue
        head = p.read_bytes()[:8]
        if head != PNG_MAGIC:
            _record(checks, f"plate_{prefix}", False, f"{p.name} has invalid PNG magic bytes")
            continue
        try:
            with Image.open(p) as im:
                im.load()
                w, h = im.size
        except Exception as exc:
            _record(checks, f"plate_{prefix}", False, f"{p.name} failed Pillow decode: {exc}")
            continue
        _record(checks, f"plate_{prefix}", True, f"{p.name} valid PNG {w}x{h} ({size} bytes)")


def _check_zero_mic_and_voice(project_dir: Path, checks: list[dict[str, Any]]) -> None:
    pg_path = project_dir / "project.godot"
    if not pg_path.is_file():
        _record(checks, "project_godot_disable_mic", False, f"Missing {pg_path.as_posix()}")
    else:
        pg_text = pg_path.read_text(encoding="utf-8", errors="replace")
        has_disable = bool(re.search(r"^\s*driver/enable_input\s*=\s*false\s*$", pg_text, re.MULTILINE))
        _record(
            checks,
            "project_godot_disable_mic",
            has_disable,
            "driver/enable_input=false found" if has_disable else "Missing driver/enable_input=false in project.godot",
        )

    rec_hits: list[str] = []
    scan_targets = [project_dir / "data", project_dir / "scripts"]
    for root in scan_targets:
        if not root.is_dir():
            continue
        for fp in root.rglob("*"):
            if not fp.is_file() or fp.suffix.lower() not in TEXT_EXTS:
                continue
            text = fp.read_text(encoding="utf-8", errors="replace")
            for lineno, line in enumerate(text.splitlines(), start=1):
                if re.search(r"record_audio\s*=\s*true", line, re.IGNORECASE):
                    rec_hits.append(f"{fp.relative_to(project_dir).as_posix()}:{lineno}")
    ep = project_dir / "export_presets.cfg"
    if ep.is_file():
        for lineno, line in enumerate(ep.read_text(encoding="utf-8", errors="replace").splitlines(), start=1):
            if re.search(r"record_audio\s*=\s*true", line, re.IGNORECASE):
                rec_hits.append(f"export_presets.cfg:{lineno}")
    _record(
        checks,
        "zero_record_audio_true",
        len(rec_hits) == 0,
        "0 hits" if not rec_hits else f"record_audio=true found at: {', '.join(rec_hits[:8])}",
    )

    vb_path = project_dir / "data" / "audio" / "story_voice_bindings.json"
    if not vb_path.is_file():
        _record(checks, "voice_bindings_ambient_only", False, f"Missing {vb_path.as_posix()}")
    else:
        vb_text = vb_path.read_text(encoding="utf-8", errors="replace")
        has_ambient = "ambient_beds_only" in vb_text
        has_legacy_lines = "voices/lines/" in vb_text
        ok = has_ambient and not has_legacy_lines
        detail = "ambient_beds_only=true, voices/lines/=0" if ok else f"ambient_beds_only={has_ambient}, voices/lines/_present={has_legacy_lines}"
        _record(checks, "voice_bindings_ambient_only", ok, detail)


def _check_glyphs_and_mojibake(project_dir: Path, checks: list[dict[str, Any]]) -> None:
    targets: list[Path] = []
    for rel in ("scripts/fusion", "scripts/prototype_d", "data/story"):
        d = project_dir / rel
        if d.is_dir():
            targets.extend(sorted(p for p in d.rglob("*") if p.is_file() and p.suffix.lower() in TEXT_EXTS))
    driver = project_dir / "tools" / "playtest_driver_fusion.gd"
    if driver.is_file():
        targets.append(driver)

    mojibake_hits: list[str] = []
    glyph_hits: list[str] = []
    for fp in targets:
        rel = fp.relative_to(project_dir).as_posix()
        text = fp.read_text(encoding="utf-8", errors="replace")
        for lineno, line in enumerate(text.splitlines(), start=1):
            if "??" in line:
                mojibake_hits.append(f"{rel}:{lineno}")
            for g in FORBIDDEN_GLYPHS:
                if g in line:
                    glyph_hits.append(f"{rel}:{lineno}({repr(g)})")

    _record(
        checks,
        "zero_mojibake_qq",
        len(mojibake_hits) == 0,
        f"0 hits across {len(targets)} files" if not mojibake_hits else f"Found '??' at: {', '.join(mojibake_hits[:10])}",
    )
    _record(
        checks,
        "zero_forbidden_glyphs",
        len(glyph_hits) == 0,
        f"0 hits across {len(targets)} files" if not glyph_hits else f"Found forbidden glyphs at: {', '.join(glyph_hits[:10])}",
    )


def _check_bus_layout(project_dir: Path, checks: list[dict[str, Any]]) -> None:
    bus_path = project_dir / "default_bus_layout.tres"
    _record(
        checks,
        "default_bus_layout_exists",
        bus_path.is_file() and bus_path.stat().st_size > 0,
        bus_path.as_posix() if bus_path.is_file() else f"Missing {bus_path.as_posix()}",
    )


def _check_telemetry(
    telemetry_path: Path,
    args: argparse.Namespace,
    checks: list[dict[str, Any]],
) -> None:
    if not telemetry_path.is_file():
        _record(checks, "telemetry_exists", False, f"Missing telemetry JSON: {telemetry_path.as_posix()}")
        return
    try:
        data = json.loads(telemetry_path.read_text(encoding="utf-8"))
    except Exception as exc:
        _record(checks, "telemetry_parse", False, f"Invalid JSON: {exc}")
        return

    if "acts_visited_count" in data:
        acts = int(data.get("acts_visited_count", 0))
    else:
        acts_raw = data.get("acts_visited", 0)
        if isinstance(acts_raw, list):
            acts = len([a for a in acts_raw if str(a) != "act0"])
        else:
            acts = int(acts_raw or 0)
    _record(checks, "telemetry_acts_visited", acts >= args.min_acts, f"acts_visited={acts} (min {args.min_acts})")

    interactions = int(data.get("meaningful_interactions", 0))
    _record(
        checks,
        "telemetry_meaningful_interactions",
        interactions >= args.min_interactions,
        f"meaningful_interactions={interactions} (min {args.min_interactions})",
    )

    verbs = int(data.get("distinct_verbs", 0))
    _record(checks, "telemetry_distinct_verbs", verbs >= args.min_verbs, f"distinct_verbs={verbs} (min {args.min_verbs})")

    plates = int(data.get("watercolor_plates_rendered", 0))
    _record(
        checks,
        "telemetry_watercolor_plates",
        plates >= args.min_plates,
        f"watercolor_plates_rendered={plates} (min {args.min_plates})",
    )

    if args.require_heart_growth:
        hs = float(data.get("cursor_hearts_start", 0))
        he = float(data.get("cursor_hearts_end", 0))
        _record(checks, "telemetry_heart_growth", he > hs, f"cursor_hearts: start={hs} -> end={he}")

    personas = data.get("personas_passed")
    if isinstance(personas, dict):
        thoughtful = personas.get("thoughtful") is True
        rnd_no_win = personas.get("random_clicker_did_not_win") is True
        _record(
            checks,
            "telemetry_personas_passed",
            thoughtful and rnd_no_win,
            f"thoughtful={thoughtful}, random_clicker_did_not_win={rnd_no_win}",
        )
    else:
        _record(checks, "telemetry_personas_passed", False, "Missing personas_passed object in telemetry")

    if args.require_audio_signal and not args.audio_dummy_ok:
        peak = float(data.get("audio_peak_db", -999.0))
        _record(checks, "telemetry_audio_peak_db", peak > -70.0, f"audio_peak_db={peak} (must be > -70.0)")
    elif args.require_audio_signal and args.audio_dummy_ok:
        peak = data.get("audio_peak_db", None)
        _record(checks, "telemetry_audio_peak_db", True, f"Skipped under --audio-dummy-ok (audio_peak_db={peak})")


def main(argv: list[str] | None = None) -> int:
    _configure_stdio()
    parser = argparse.ArgumentParser(description="Gate G7_FLOW_AND_ART_INTEGRITY checker.")
    parser.add_argument("--project-dir", type=Path, default=Path("game"), help="Godot project directory.")
    parser.add_argument("--mode", choices=("baseline", "fusion"), default="baseline")
    parser.add_argument("--telemetry", type=Path, default=None, help="Path to playtest_telemetry.json.")
    parser.add_argument("--min-acts", type=int, default=5)
    parser.add_argument("--min-interactions", type=int, default=8)
    parser.add_argument("--min-verbs", type=int, default=4)
    parser.add_argument("--min-plates", type=int, default=5)
    parser.add_argument("--require-heart-growth", action="store_true")
    parser.add_argument("--require-audio-signal", action="store_true")
    parser.add_argument("--audio-dummy-ok", action="store_true")
    parser.add_argument("--out", type=Path, default=None, help="Output path for fusion_integrity.json.")
    args = parser.parse_args(argv)

    project_dir = args.project_dir.resolve()
    checks: list[dict[str, Any]] = []

    _check_watercolor_plates(project_dir, checks)
    _check_zero_mic_and_voice(project_dir, checks)
    _check_glyphs_and_mojibake(project_dir, checks)
    _check_bus_layout(project_dir, checks)

    if args.telemetry is not None and args.mode == "fusion":
        _check_telemetry(args.telemetry.resolve(), args, checks)

    failing = [c for c in checks if c["status"] == "REJECT"]
    verdict = "PASS" if not failing else "REJECT"
    report = {
        "gate": "G7_FLOW_AND_ART_INTEGRITY",
        "mode": args.mode,
        "project_dir": project_dir.as_posix(),
        "verdict": verdict,
        "ok": verdict == "PASS",
        "total_checks": len(checks),
        "failed_checks": len(failing),
        "failing_ids": [c["id"] for c in failing],
        "checks": checks,
    }
    payload = json.dumps(report, ensure_ascii=False, indent=2)
    if args.out is not None:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(payload + "\n", encoding="utf-8")
    print(payload)
    return 0 if verdict == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
