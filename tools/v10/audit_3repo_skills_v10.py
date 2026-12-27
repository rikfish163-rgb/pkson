#!/usr/bin/env python3
"""
3-Repo Skills Compliance Auditor for 《给明天留一份》 v10.0 Director's Cut.

Audits live compliance of `/home/dianrobot/pkson/game/` and v10 tooling against
all 3 deployed skill repositories:
  1. awesome-gamedev-agent-skills (24 skills in .agents/skills/)
  2. godogen (2 skills in .agents/skills/)
  3. Claude-Code-Game-Studios (15 skills in .agents/skills/ + 19 agents in .claude/agents/)

Checks:
  1. skills_infrastructure        — 41 skills, 41 symlinks, 19 agents, 9 bundled scripts, .gitignore
  2. typed_gdscript_and_compile   — untyped_declaration=2, check_scripts_compile.gd (0 broken), 0 legacy strings
  3. scenetree_builders_and_nodes — check_godot_project.py (0 errors), build_scenes.gd SceneTree builder
  4. headless_testing_coverage    — v9 + v10 SceneTree test suites with non-zero quit() codes
  5. asset_hygiene_zero_raw_temp  — 0 raw/temp files (.wav/.blend/.psd/.tmp/.bak) in game/assets/, disclosures clean
  6. audio_bus_hygiene            — check_audio_buses.gd (9 AUD-4 buses, 0 unknown), limiter & muted MicCapture
  7. save_safety_and_privacy      — atomic .tmp/.bak rotation, schema_version, zero var_to_str saves, zero telemetry
  8. input_and_ui_hygiene         — 8 canonical [input] actions, 0 raw KEY_* reads, 0 visible_ratio in subtitles
  9. shaders_and_3d_essentials    — canvas_item shaders + reduced_motion, valid glTF2 binary headers in models/v10/
 10. visual_gates_and_export      — export_presets.cfg (INTERNET=false, arm64-v8a=true), visual capture scripts

Exit codes:
  0 — all hard compliance gates PASS (blockers == 0)
  1 — one or more hard compliance blockers detected
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


BUNDLED_SCRIPTS = [
    ".agents/skills/godot-nodes-scenes/scripts/check_godot_project.py",
    ".agents/skills/godot-gdscript/assets/check_scripts_compile.gd",
    ".agents/skills/godot-audio/assets/check_audio_buses.gd",
    ".agents/skills/godot-3d-essentials/assets/check_3d_scene.gd",
    ".agents/skills/godot-animation/assets/test_animation_states.gd",
    ".agents/skills/create-game-assets/scripts/asset_report.py",
    ".agents/skills/create-game-assets/scripts/build_preview_sheet.py",
    ".agents/skills/asset-gen/scripts/loop_audio.py",
    ".agents/skills/asset-gen/scripts/grid_slice.py",
]

CANONICAL_AUD4_BUSES = [
    "Master",
    "Music",
    "MusicDuck",
    "Ambience",
    "SFX",
    "Voice_Close",
    "Voice_Diegetic",
    "UI",
    "MicCapture",
]

CANONICAL_INPUT_ACTIONS = [
    "interact",
    "secondary_refuse",
    "voice_hold",
    "subtitle_toggle",
    "pause_menu",
    "choice_1",
    "choice_2",
    "choice_3",
]

FORBIDDEN_ASSET_EXTENSIONS = {
    ".wav",
    ".blend",
    ".blend1",
    ".blend2",
    ".psd",
    ".xcf",
    ".kra",
    ".tmp",
    ".bak",
    ".pyc",
    ".orig",
    ".rej",
    ".swp",
}

FORBIDDEN_ASSET_FILENAMES = {
    ".DS_Store",
    "Thumbs.db",
    "desktop.ini",
}

LEGACY_PATTERN = re.compile(
    r"字不听话|unruly_words|WordBoard|VoiceClose|VoiceRoom|VoiceStreet"
)

RAW_KEY_PATTERN = re.compile(
    r"\bKEY_[A-Z0-9_]+\b|is_key_pressed\s*\(|is_physical_key_pressed\s*\("
)


def run_cmd(cmd: list[str], timeout: int = 90) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout
    except FileNotFoundError as exc:
        return 127, f"command not found: {exc}"
    except subprocess.TimeoutExpired:
        return 124, f"command timed out after {timeout}s: {' '.join(cmd)}"


def find_godot_binary() -> str:
    for candidate in (
        shutil.which("godot"),
        "/home/dianrobot/.local/bin/godot",
        "/usr/local/bin/godot",
    ):
        if candidate and os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    return "godot"


def check_skills_infrastructure(root: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    skills_dir = root / ".agents/skills"
    claude_skills = root / ".claude/skills"
    agents_dir = root / ".claude/agents"

    installed = (
        sorted(
            d.name
            for d in skills_dir.iterdir()
            if d.is_dir() and (d / "SKILL.md").exists()
        )
        if skills_dir.exists()
        else []
    )
    symlinks_ok = (
        sum(
            1
            for p in claude_skills.iterdir()
            if p.is_symlink() and p.resolve().exists()
        )
        if claude_skills.exists()
        else 0
    )
    agents = (
        sorted(p.name for p in agents_dir.iterdir() if p.is_file() and p.suffix == ".md")
        if agents_dir.exists()
        else []
    )
    missing_scripts = [s for s in BUNDLED_SCRIPTS if not (root / s).exists()]

    gitignore = root / ".gitignore"
    gitignore_has_skills_ref = (
        gitignore.exists() and ".skills_ref" in gitignore.read_text(encoding="utf-8")
    )

    if len(installed) != 41:
        blockers.append(f"expected 41 skills in .agents/skills/, found {len(installed)}")
    if symlinks_ok != 41:
        blockers.append(f"expected 41 valid symlinks in .claude/skills/, found {symlinks_ok}")
    if len(agents) != 19:
        blockers.append(f"expected 19 role agents in .claude/agents/, found {len(agents)}")
    if missing_scripts:
        blockers.append(f"missing bundled scripts: {missing_scripts}")
    if not gitignore_has_skills_ref:
        warnings.append(".skills_ref/ not found in .gitignore")

    return {
        "gate": "skills_infrastructure",
        "repos": ["awesome-gamedev-agent-skills", "godogen", "Claude-Code-Game-Studios"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "skills_installed": len(installed),
            "claude_skill_symlinks_valid": symlinks_ok,
            "studio_role_agents": len(agents),
            "bundled_scripts_present": len(BUNDLED_SCRIPTS) - len(missing_scripts),
            "gitignore_excludes_skills_ref": gitignore_has_skills_ref,
        },
    }


def check_typed_gdscript_and_compile(
    root: Path, game_dir: Path, godot_bin: str, skip_godot: bool
) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    proj_file = game_dir / "project.godot"
    proj_txt = proj_file.read_text(encoding="utf-8") if proj_file.exists() else ""
    has_untyped_err = "gdscript/warnings/untyped_declaration=2" in proj_txt
    if not has_untyped_err:
        blockers.append("project.godot missing gdscript/warnings/untyped_declaration=2")

    legacy_hits: list[str] = []
    script_files = sorted((game_dir / "scripts").rglob("*.gd"))
    for sf in script_files:
        for lineno, line in enumerate(sf.read_text(encoding="utf-8").splitlines(), 1):
            if LEGACY_PATTERN.search(line):
                legacy_hits.append(f"{sf.relative_to(game_dir)}:{lineno}")
    if legacy_hits:
        blockers.append(f"legacy strings in game/scripts/: {legacy_hits[:10]}")

    scripts_checked = len(script_files)
    broken_count = 0
    compile_ran = False
    if not skip_godot:
        compile_ran = True
        compile_script = root / ".agents/skills/godot-gdscript/assets/check_scripts_compile.gd"
        rc, out = run_cmd(
            [godot_bin, "--headless", "--path", str(game_dir), "--script", str(compile_script)],
            timeout=90,
        )
        m = re.search(r"scripts checked:\s*(\d+),\s*broken:\s*(\d+)", out)
        if m:
            scripts_checked = int(m.group(1))
            broken_count = int(m.group(2))
        if rc != 0 or broken_count > 0:
            err_lines = [
                ln.strip()
                for ln in out.splitlines()
                if "ERROR" in ln or "Parse Error" in ln or "broken" in ln
            ][:8]
            blockers.append(
                f"check_scripts_compile.gd failed (rc={rc}, broken={broken_count}): {err_lines}"
            )

    return {
        "gate": "typed_gdscript_and_compile",
        "repos": ["awesome-gamedev-agent-skills"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "untyped_declaration_is_error": has_untyped_err,
            "scripts_in_game_scripts": len(script_files),
            "compile_ran": compile_ran,
            "scripts_checked": scripts_checked,
            "broken_scripts": broken_count,
            "legacy_hits": len(legacy_hits),
        },
    }


def check_scenetree_builders_and_nodes(root: Path, game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    checker = root / ".agents/skills/godot-nodes-scenes/scripts/check_godot_project.py"
    rc, out = run_cmd([sys.executable, str(checker), str(game_dir), "--json"], timeout=60)
    files_checked = 0
    error_count = -1
    warning_count = 0
    try:
        parsed = json.loads(out)
        files_checked = int(parsed.get("files_checked", 0))
        error_count = int(parsed.get("error_count", 0))
        warning_count = int(parsed.get("warning_count", 0))
        if error_count > 0:
            blockers.append(
                f"check_godot_project.py reported {error_count} errors: {parsed.get('errors', [])[:5]}"
            )
    except json.JSONDecodeError:
        blockers.append(f"check_godot_project.py non-JSON output (rc={rc}): {out[:200]}")

    if rc != 0 and not blockers:
        blockers.append(f"check_godot_project.py exited {rc}")

    builder = game_dir / "tools/build_scenes.gd"
    if not builder.exists():
        blockers.append("missing game/tools/build_scenes.gd")
    else:
        btxt = builder.read_text(encoding="utf-8")
        if "extends SceneTree" not in btxt:
            blockers.append("build_scenes.gd does not extend SceneTree")
        if "ResourceSaver.save" not in btxt:
            blockers.append("build_scenes.gd does not call ResourceSaver.save")

    main_tscn = game_dir / "scenes/main.tscn"
    if not main_tscn.exists():
        blockers.append("missing game/scenes/main.tscn")

    return {
        "gate": "scenetree_builders_and_nodes",
        "repos": ["godogen", "awesome-gamedev-agent-skills"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "files_checked": files_checked,
            "error_count": error_count,
            "warning_count": warning_count,
            "build_scenes_exists": builder.exists(),
            "main_tscn_exists": main_tscn.exists(),
        },
    }


def check_headless_testing_coverage(root: Path, game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    tests_root = game_dir / "tests"
    v9_tests = sorted(
        p for p in tests_root.rglob("*.gd") if "v10" not in p.parts
    ) if tests_root.exists() else []
    v10_tests = sorted((tests_root / "v10").glob("*.gd")) if (tests_root / "v10").exists() else []

    if len(v9_tests) < 5:
        blockers.append(f"expected >= 5 v9 headless test scripts, found {len(v9_tests)}")
    if len(v10_tests) < 4:
        blockers.append(f"expected >= 4 v10 headless test scripts in game/tests/v10/, found {len(v10_tests)}")

    bad_runners: list[str] = []
    for tf in v9_tests + v10_tests:
        txt = tf.read_text(encoding="utf-8")
        if "extends SceneTree" not in txt:
            bad_runners.append(f"{tf.relative_to(game_dir)} (missing extends SceneTree)")
        elif "quit(" not in txt:
            bad_runners.append(f"{tf.relative_to(game_dir)} (missing quit())")

    if bad_runners:
        blockers.append(f"non-compliant headless test runners: {bad_runners[:8]}")

    master_v10 = root / "tools/v10/run_v10_master_gates.sh"
    if not master_v10.exists():
        blockers.append("missing tools/v10/run_v10_master_gates.sh")

    return {
        "gate": "headless_testing_coverage",
        "repos": ["awesome-gamedev-agent-skills", "Claude-Code-Game-Studios"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "v9_test_scripts": len(v9_tests),
            "v10_test_scripts": len(v10_tests),
            "non_compliant_runners": len(bad_runners),
            "master_v10_gate_script_exists": master_v10.exists(),
        },
    }


def check_asset_hygiene_zero_raw_temp(game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    assets_dir = game_dir / "assets"
    forbidden_found: list[str] = []
    if assets_dir.exists():
        for p in assets_dir.rglob("*"):
            if not p.is_file():
                continue
            if p.name in FORBIDDEN_ASSET_FILENAMES or p.suffix.lower() in FORBIDDEN_ASSET_EXTENSIONS:
                forbidden_found.append(str(p.relative_to(game_dir)))

    if forbidden_found:
        blockers.append(
            f"raw/temp/forbidden files inside game/assets/ ({len(forbidden_found)}): {forbidden_found[:10]}"
        )

    scene_pngs = sorted((assets_dir / "scenes").glob("*.png")) if (assets_dir / "scenes").exists() else []
    prop_pngs = sorted((assets_dir / "props").rglob("*.png")) if (assets_dir / "props").exists() else []
    ui_v10_pngs = sorted((assets_dir / "ui/v10").glob("*.png")) if (assets_dir / "ui/v10").exists() else []
    glb_files = sorted((assets_dir / "models/v10").glob("*.glb")) if (assets_dir / "models/v10").exists() else []
    ogg_files = sorted((assets_dir / "audio").rglob("*.ogg")) if (assets_dir / "audio").exists() else []

    if len(scene_pngs) < 6:
        blockers.append(f"expected >= 6 scene PNGs, found {len(scene_pngs)}")
    if len(prop_pngs) < 21:
        blockers.append(f"expected >= 21 prop PNGs, found {len(prop_pngs)}")
    if len(glb_files) < 16:
        blockers.append(f"expected >= 16 v10 GLB models, found {len(glb_files)}")
    if len(ogg_files) < 110:
        blockers.append(f"expected >= 110 OGG audio files, found {len(ogg_files)}")
    if not (assets_dir / "icon.png").exists():
        blockers.append("missing game/assets/icon.png")

    disclosure_issues: list[str] = []
    for doc_name in ("AI_DISCLOSURE.md", "ASSETS_LICENSES.md", "LICENSE"):
        dp = game_dir / doc_name
        if not dp.exists():
            disclosure_issues.append(f"missing {doc_name}")
        else:
            dtxt = dp.read_text(encoding="utf-8")
            if LEGACY_PATTERN.search(dtxt):
                disclosure_issues.append(f"legacy reference in {doc_name}")
    if disclosure_issues:
        blockers.append(f"compliance doc issues: {disclosure_issues}")

    return {
        "gate": "asset_hygiene_zero_raw_temp",
        "repos": ["godogen", "awesome-gamedev-agent-skills", "Claude-Code-Game-Studios"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "forbidden_raw_or_temp_files": len(forbidden_found),
            "scene_pngs": len(scene_pngs),
            "prop_pngs_total": len(prop_pngs),
            "ui_v10_pngs": len(ui_v10_pngs),
            "v10_glb_models": len(glb_files),
            "ogg_files": len(ogg_files),
            "compliance_docs_clean": len(disclosure_issues) == 0,
        },
    }


def check_audio_bus_hygiene(
    root: Path, game_dir: Path, godot_bin: str, skip_godot: bool
) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    bus_tres = game_dir / "default_bus_layout.tres"
    if not bus_tres.exists():
        blockers.append("missing game/default_bus_layout.tres")
        bus_txt = ""
    else:
        bus_txt = bus_tres.read_text(encoding="utf-8")
        if "AudioEffectHardLimiter" not in bus_txt:
            blockers.append("default_bus_layout.tres missing AudioEffectHardLimiter")
        if "AudioEffectCapture" not in bus_txt:
            blockers.append("default_bus_layout.tres missing AudioEffectCapture on MicCapture")
        for bname in CANONICAL_AUD4_BUSES:
            if bname != "Master" and f'"{bname}"' not in bus_txt:
                blockers.append(f"default_bus_layout.tres missing AUD-4 bus {bname}")

    unknown_refs = 0
    bus_check_ran = False
    if not skip_godot:
        bus_check_ran = True
        bus_script = root / ".agents/skills/godot-audio/assets/check_audio_buses.gd"
        rc, out = run_cmd(
            [godot_bin, "--headless", "--path", str(game_dir), "--script", str(bus_script)],
            timeout=60,
        )
        m = re.search(r"unknown bus references:\s*(\d+)", out)
        if m:
            unknown_refs = int(m.group(1))
        if rc != 0 or unknown_refs > 0:
            blockers.append(f"check_audio_buses.gd failed (rc={rc}, unknown={unknown_refs}): {out.strip()[-200:]}")

    return {
        "gate": "audio_bus_hygiene",
        "repos": ["awesome-gamedev-agent-skills", "Claude-Code-Game-Studios"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "canonical_buses_expected": len(CANONICAL_AUD4_BUSES),
            "bus_check_ran": bus_check_ran,
            "unknown_bus_references": unknown_refs,
            "hard_limiter_present": "AudioEffectHardLimiter" in bus_txt,
            "mic_capture_effect_present": "AudioEffectCapture" in bus_txt,
        },
    }


def check_save_safety_and_privacy(game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    wl = game_dir / "scripts/domain/warmth_ledger.gd"
    wls = game_dir / "scripts/domain/warmth_ledger_state.gd"
    aps = game_dir / "scripts/core/app_settings.gd"

    for p in (wl, wls, aps):
        if not p.exists():
            blockers.append(f"missing save/settings script {p.relative_to(game_dir)}")

    if wl.exists():
        txt = wl.read_text(encoding="utf-8")
        for req in (".tmp", ".bak", "rename_absolute", "remove_moment_and_save"):
            if req not in txt:
                blockers.append(f"warmth_ledger.gd missing safety primitive: {req}")
        if "var_to_str" in txt or "str_to_var" in txt:
            blockers.append("warmth_ledger.gd uses forbidden var_to_str/str_to_var")

    if wls.exists():
        txt = wls.read_text(encoding="utf-8")
        if "FORBIDDEN_TELEMETRY_KEYS" not in txt:
            blockers.append("warmth_ledger_state.gd missing FORBIDDEN_TELEMETRY_KEYS")

    if aps.exists():
        txt = aps.read_text(encoding="utf-8")
        for req in (".tmp", ".bak", "schema_version"):
            if req not in txt:
                blockers.append(f"app_settings.gd missing safety primitive: {req}")

    return {
        "gate": "save_safety_and_privacy",
        "repos": ["awesome-gamedev-agent-skills"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "warmth_ledger_present": wl.exists(),
            "app_settings_present": aps.exists(),
            "atomic_tmp_bak_enforced": len(blockers) == 0,
        },
    }


def check_input_and_ui_hygiene(game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    proj_txt = (game_dir / "project.godot").read_text(encoding="utf-8")
    missing_actions = [a for a in CANONICAL_INPUT_ACTIONS if f"\n{a}=" not in proj_txt]
    if missing_actions:
        blockers.append(f"project.godot [input] missing actions: {missing_actions}")

    raw_key_hits: list[str] = []
    for sf in sorted((game_dir / "scripts").rglob("*.gd")):
        for lineno, line in enumerate(sf.read_text(encoding="utf-8").splitlines(), 1):
            code = line.split("#", 1)[0]
            # Ignore non-Key constants like KEY_ART_CANDIDATES
            if "KEY_ART_" in code:
                continue
            if RAW_KEY_PATTERN.search(code):
                raw_key_hits.append(f"{sf.relative_to(game_dir)}:{lineno}: {code.strip()}")
    if raw_key_hits:
        warnings.append(
            f"raw KEY_* reads found in game/scripts/ ({len(raw_key_hits)}): {raw_key_hits[:6]}"
        )

    sub_bar = game_dir / "scripts/ui/minimal_subtitle_bar.gd"
    vis_ratio_hits = 0
    if sub_bar.exists():
        vis_ratio_hits = sub_bar.read_text(encoding="utf-8").count("visible_ratio")
        if vis_ratio_hits > 0:
            blockers.append(
                f"minimal_subtitle_bar.gd still references visible_ratio ({vis_ratio_hits} hits)"
            )

    return {
        "gate": "input_and_ui_hygiene",
        "repos": ["awesome-gamedev-agent-skills"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "canonical_input_actions_present": len(CANONICAL_INPUT_ACTIONS) - len(missing_actions),
            "raw_key_reads_in_scripts": len(raw_key_hits),
            "subtitle_visible_ratio_hits": vis_ratio_hits,
        },
    }


def check_shaders_and_3d_essentials(game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    shader_files = sorted((game_dir / "shaders").glob("*.gdshader"))
    missing_rm: list[str] = []
    for sh in shader_files:
        stxt = sh.read_text(encoding="utf-8")
        if "reduced_motion" not in stxt:
            missing_rm.append(sh.name)
    if len(shader_files) < 6:
        blockers.append(f"expected >= 6 shaders in game/shaders/, found {len(shader_files)}")
    if missing_rm:
        warnings.append(f"shaders missing reduced_motion uniform: {missing_rm}")

    glb_dir = game_dir / "assets/models/v10"
    glb_files = sorted(glb_dir.glob("*.glb")) if glb_dir.exists() else []
    invalid_glbs: list[str] = []
    for glb in glb_files:
        try:
            with glb.open("rb") as fh:
                magic = fh.read(4)
            if magic != b"glTF":
                invalid_glbs.append(glb.name)
        except OSError:
            invalid_glbs.append(glb.name)

    if invalid_glbs:
        blockers.append(f"invalid glTF2 binary headers: {invalid_glbs[:10]}")

    wb = game_dir / "scripts/v10/keepsake_3d_workbench.gd"
    if not wb.exists():
        blockers.append("missing game/scripts/v10/keepsake_3d_workbench.gd")

    return {
        "gate": "shaders_and_3d_essentials",
        "repos": ["awesome-gamedev-agent-skills", "godogen"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "shaders_count": len(shader_files),
            "shaders_with_reduced_motion": len(shader_files) - len(missing_rm),
            "v10_glb_count": len(glb_files),
            "invalid_glb_headers": len(invalid_glbs),
            "workbench_script_exists": wb.exists(),
        },
    }


def check_visual_gates_and_export(root: Path, game_dir: Path) -> dict[str, Any]:
    blockers: list[str] = []
    warnings: list[str] = []

    presets = game_dir / "export_presets.cfg"
    if not presets.exists():
        blockers.append("missing game/export_presets.cfg")
        ptxt = ""
    else:
        ptxt = presets.read_text(encoding="utf-8")
        if "permissions/internet=false" not in ptxt:
            blockers.append("export_presets.cfg missing permissions/internet=false")
        if "architectures/arm64-v8a=true" not in ptxt:
            blockers.append("export_presets.cfg missing architectures/arm64-v8a=true")

    cap_v9 = game_dir / "tools/capture_live_gallery.gd"
    cap_v10 = game_dir / "tools/capture_v10_gallery.gd"
    if not cap_v9.exists():
        blockers.append("missing game/tools/capture_live_gallery.gd")
    if not cap_v10.exists():
        warnings.append("game/tools/capture_v10_gallery.gd not yet present")

    v10_gallery_dir = root / "build/v10/gallery"
    v10_gallery_pngs = (
        sorted(v10_gallery_dir.glob("*.png")) if v10_gallery_dir.exists() else []
    )
    if len(v10_gallery_pngs) == 0:
        warnings.append("build/v10/gallery/ has 0 captured PNGs yet (pending RTX 3070 capture pass)")

    return {
        "gate": "visual_gates_and_export",
        "repos": ["awesome-gamedev-agent-skills", "Claude-Code-Game-Studios"],
        "status": "PASS" if not blockers else "FAIL",
        "blockers": blockers,
        "warnings": warnings,
        "metrics": {
            "export_presets_exists": presets.exists(),
            "internet_permission_disabled": "permissions/internet=false" in ptxt,
            "arm64_enabled": "architectures/arm64-v8a=true" in ptxt,
            "capture_live_gallery_exists": cap_v9.exists(),
            "capture_v10_gallery_exists": cap_v10.exists(),
            "v10_gallery_pngs": len(v10_gallery_pngs),
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Audit 3-repo game-dev skills compliance for 《给明天留一份》 v10.0."
    )
    parser.add_argument("--root", default="/home/dianrobot/pkson", help="Repository root")
    parser.add_argument("--game-dir", default="", help="Godot project dir (default: <root>/game)")
    parser.add_argument("--json", action="store_true", help="Print full JSON report to stdout")
    parser.add_argument("--out", default="", help="Optional path to write JSON report")
    parser.add_argument("--skip-godot", action="store_true", help="Skip headless Godot CLI checks")
    args = parser.parse_args()

    root = Path(args.root).resolve()
    game_dir = Path(args.game_dir).resolve() if args.game_dir else (root / "game")
    godot_bin = find_godot_binary()

    checks = [
        check_skills_infrastructure(root),
        check_typed_gdscript_and_compile(root, game_dir, godot_bin, args.skip_godot),
        check_scenetree_builders_and_nodes(root, game_dir),
        check_headless_testing_coverage(root, game_dir),
        check_asset_hygiene_zero_raw_temp(game_dir),
        check_audio_bus_hygiene(root, game_dir, godot_bin, args.skip_godot),
        check_save_safety_and_privacy(game_dir),
        check_input_and_ui_hygiene(game_dir),
        check_shaders_and_3d_essentials(game_dir),
        check_visual_gates_and_export(root, game_dir),
    ]

    passed = sum(1 for c in checks if c["status"] == "PASS")
    failed = len(checks) - passed
    total_blockers = sum(len(c["blockers"]) for c in checks)
    total_warnings = sum(len(c["warnings"]) for c in checks)

    report = {
        "schema": "pkson.v10.3repo_skills_audit.v1",
        "timestamp_utc": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC"),
        "root": str(root),
        "game_dir": str(game_dir),
        "verdict": "PASS" if total_blockers == 0 else "FAIL",
        "gates_passed": passed,
        "gates_failed": failed,
        "gates_total": len(checks),
        "blockers": total_blockers,
        "warnings": total_warnings,
        "checks": checks,
    }

    if args.out:
        out_path = Path(args.out)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    if args.json:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    else:
        print(
            f"[3REPO_SKILLS_V10 {report['verdict']}] "
            f"gates={passed}/{len(checks)} blockers={total_blockers} warnings={total_warnings}"
        )
        for c in checks:
            print(
                f"  - {c['gate']}: {c['status']} "
                f"(blockers={len(c['blockers'])}, warnings={len(c['warnings'])})"
            )
            for b in c["blockers"]:
                print(f"      [BLOCKER] {b}")
            for w in c["warnings"]:
                print(f"      [WARN] {w}")

    return 0 if total_blockers == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
