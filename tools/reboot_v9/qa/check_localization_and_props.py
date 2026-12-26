#!/usr/bin/env python3
"""Reboot v9 Data, Localization, Prop, Audio-Binding & Legacy-Cleanliness QA Gate.

Fast, zero-dependency Python 3 automated verifier enforcing P0 consistency checks
for 《给明天留一份》 (Save Some for Tomorrow):
  1) Story & localization JSON integrity: parses all `game/data/story/beats_*.json`,
     `game/data/story/chapters.json`, and `game/data/story/strings_zh.json`.
  2) Localization Single-Source Truth: every beat `line_key` and choice `text_key` /
     `choice_key` resolves in `strings_zh.json`, is non-empty, single-line,
     <= 22 chars target (warning if 23..28) and <= 28 chars hard cap (blocker if > 28).
  3) Prop Canonical Alignment: dynamically parses `CANONICAL_PROP_IDS`, `PROP_ALIASES`,
     and `LANDED_PROP_PNG_FILES` directly from `game/scripts/interaction/prop_visual_states.gd`
     (zero drift), validates every `prop_node_id` / `prop_id` / `canonical_prop_id` in
     `beats_*.json` resolves onto one of the 16 canonical prop IDs, and verifies all
     16 prop PNGs in `game/assets/props/*.png` and all 6 scene PNGs in `game/assets/scenes/*.png`.
  4) Audio Stream Binding: every non-empty `stream_path` in `beats_*.json` resolves to an
     existing valid `.ogg` file under `game/` (zero `.wav`, zero missing), and verifies
     `story_voice_bindings.json`, `hero_lines_manifest.json`, `voice_manifest.json`, and
     `foley_bgm_manifest.json` have zero broken paths.
  5) Zero Legacy Contamination in `game/`: scans `project.godot`, `export_presets.cfg`,
     `data/`, `scripts/`, `AI_DISCLOSURE.md`, `ASSETS_LICENSES.md`, and `LICENSE` for
     banned legacy tokens (`字不听话`, `unruly_words`, `WordBoard`, `三笔短笺`, `六关旧稿`)
     outside explicit `forbidden_words` policy lists or historical exclusion filters.

Exit codes:
  0 = blockers == 0 (or --self-test passed)
  1 = blockers > 0 (or --self-test failed)
  2 = invalid CLI usage / unreadable game directory
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import sys
import tempfile
from typing import Any


SCHEMA_VERSION = "reboot_v9.qa.localization_and_props.v1"
REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_GAME_DIR = REPO_ROOT / "game"

SUBTITLE_TARGET_MAX_CHARS = 22
SUBTITLE_HARD_MAX_CHARS = 28
EXPECTED_CANONICAL_PROP_COUNT = 16
EXPECTED_PROP_PNG_COUNT = 16
EXPECTED_SCENE_PNG_COUNT = 6

PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
OGG_MAGIC = b"OggS"

AUDIO_MANIFEST_NAMES = (
    "story_voice_bindings.json",
    "hero_lines_manifest.json",
    "voice_manifest.json",
    "foley_bgm_manifest.json",
)

LEGACY_ROOT_FILES = (
    "project.godot",
    "export_presets.cfg",
    "AI_DISCLOSURE.md",
    "ASSETS_LICENSES.md",
    "LICENSE",
)

LEGACY_SCAN_DIRS = (
    "data",
    "scripts",
)

TEXT_SCAN_SUFFIXES = {
    ".json",
    ".gd",
    ".gdshader",
    ".tscn",
    ".tres",
    ".cfg",
    ".md",
    ".txt",
    ".csv",
    ".po",
    ".pot",
    ".godot",
}

BANNED_LEGACY_TOKENS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("字不听话", re.compile(r"字不听话")),
    ("unruly_words", re.compile(r"unruly_words", re.IGNORECASE)),
    ("WordBoard", re.compile(r"WordBoard", re.IGNORECASE)),
    ("三笔短笺", re.compile(r"三笔短笺")),
    ("六关旧稿", re.compile(r"六关旧稿")),
)

POLICY_KEY_RE = re.compile(
    r"(?:forbidden_words|forbidden_substrings|blacklist|banned_legacy|"
    r"legacy_blacklist|excluded_tokens|exclusion_filter|historical_exclusion)",
    re.IGNORECASE,
)

POLICY_LINE_CONTEXT_RE = re.compile(
    r"(?:forbidden_words|forbidden_substrings|blacklist|banned_legacy|"
    r"legacy_blacklist|excluded_tokens|exclusion_filter|historical_exclusion|"
    r"anti_cringe|forbid_legacy)",
    re.IGNORECASE,
)


def atomic_write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(payload, handle, ensure_ascii=False, indent=2)
            handle.write("\n")
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def has_magic(path: Path, magic: bytes) -> bool:
    try:
        with path.open("rb") as handle:
            return handle.read(len(magic)) == magic
    except OSError:
        return False


def resolve_game_path(raw_path: str, game_dir: Path, repo_root: Path) -> Path:
    cleaned = raw_path.strip()
    if cleaned.startswith("res://"):
        return game_dir / cleaned[len("res://") :]
    if cleaned.startswith("game/"):
        candidate = repo_root / cleaned
        if candidate.exists():
            return candidate
        return game_dir / cleaned[len("game/") :]
    if os.path.isabs(cleaned):
        return Path(cleaned)
    game_candidate = game_dir / cleaned
    if game_candidate.exists():
        return game_candidate
    repo_candidate = repo_root / cleaned
    if repo_candidate.exists():
        return repo_candidate
    return game_candidate


def is_within_dir(target: Path, parent: Path) -> bool:
    try:
        target.resolve().relative_to(parent.resolve())
        return True
    except ValueError:
        return False


def load_json_file(path: Path) -> tuple[Any, str | None]:
    if not path.is_file():
        return None, f"file not found: {path}"
    try:
        return json.loads(path.read_text(encoding="utf-8")), None
    except (OSError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        return None, f"{type(exc).__name__}: {exc}"


def extract_story_beats(doc: dict[str, Any]) -> list[tuple[str, dict[str, Any]]]:
    beats: list[tuple[str, dict[str, Any]]] = []
    events = doc.get("events")
    if isinstance(events, list):
        for event_index, event in enumerate(events):
            if not isinstance(event, dict):
                continue
            event_id = str(event.get("event_id") or f"events[{event_index}]")
            event_beats = event.get("beats")
            if isinstance(event_beats, list):
                for beat_index, beat in enumerate(event_beats):
                    if isinstance(beat, dict):
                        beat_id = str(beat.get("beat_id") or f"beats[{beat_index}]")
                        beats.append((f"{event_id}/{beat_id}", beat))
    top_beats = doc.get("beats")
    if isinstance(top_beats, list):
        event_id = str(doc.get("event_id") or doc.get("act_id") or "root")
        for beat_index, beat in enumerate(top_beats):
            if isinstance(beat, dict):
                beat_id = str(beat.get("beat_id") or f"beats[{beat_index}]")
                beats.append((f"{event_id}/{beat_id}", beat))
    return beats


def parse_prop_visual_states(gd_path: Path) -> dict[str, Any]:
    result: dict[str, Any] = {
        "path": str(gd_path),
        "parsed": False,
        "canonical_prop_ids": [],
        "prop_aliases": {},
        "landed_prop_png_files": {},
        "errors": [],
    }
    if not gd_path.is_file():
        result["errors"].append(f"prop_visual_states.gd not found: {gd_path}")
        return result
    try:
        source = gd_path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        result["errors"].append(f"failed to read prop_visual_states.gd: {exc}")
        return result

    canonical_match = re.search(
        r"const\s+CANONICAL_PROP_IDS\b[^=]*=\s*\[(.*?)\]",
        source,
        re.DOTALL,
    )
    if not canonical_match:
        result["errors"].append("could not parse CANONICAL_PROP_IDS array from prop_visual_states.gd")
        return result
    canonical_ids = re.findall(r'&?"([^"]+)"', canonical_match.group(1))

    alias_match = re.search(
        r"const\s+PROP_ALIASES\b[^=]*=\s*\{(.*?)\}",
        source,
        re.DOTALL,
    )
    if not alias_match:
        result["errors"].append("could not parse PROP_ALIASES dictionary from prop_visual_states.gd")
        return result
    alias_body_lines = [
        line.split("#", 1)[0]
        for line in alias_match.group(1).splitlines()
    ]
    alias_pairs = re.findall(r'&?"([^"]+)"\s*:\s*&?"([^"]+)"', "\n".join(alias_body_lines))
    prop_aliases = {alias: target for alias, target in alias_pairs}

    landed_pngs: dict[str, str] = {}
    landed_match = re.search(
        r"const\s+LANDED_PROP_PNG_FILES\b[^=]*=\s*\{(.*?)\}",
        source,
        re.DOTALL,
    )
    if landed_match:
        landed_lines = [
            line.split("#", 1)[0]
            for line in landed_match.group(1).splitlines()
        ]
        for key, path_val in re.findall(r'&?"([^"]+)"\s*:\s*"([^"]+)"', "\n".join(landed_lines)):
            landed_pngs[key] = path_val

    result["canonical_prop_ids"] = canonical_ids
    result["prop_aliases"] = prop_aliases
    result["landed_prop_png_files"] = landed_pngs
    result["parsed"] = True
    return result


def check_story_parse(game_dir: Path, repo_root: Path) -> tuple[dict[str, Any], dict[str, Any]]:
    story_dir = game_dir / "data" / "story"
    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    parsed_bundle: dict[str, Any] = {
        "chapters": None,
        "strings_zh": None,
        "beats_docs": {},
    }

    chapters_path = story_dir / "chapters.json"
    strings_path = story_dir / "strings_zh.json"
    beat_paths = sorted(story_dir.glob("beats_*.json")) if story_dir.is_dir() else []

    chapters_doc, chapters_err = load_json_file(chapters_path)
    if chapters_err or not isinstance(chapters_doc, dict):
        blockers.append({
            "code": "story_json_parse_error",
            "file": str(chapters_path),
            "detail": chapters_err or "chapters.json root must be a JSON object",
        })
    else:
        parsed_bundle["chapters"] = chapters_doc
        for ref_field in ("string_table_ref", "voice_manifest_ref", "contract_ref"):
            ref_val = chapters_doc.get(ref_field)
            if isinstance(ref_val, str) and ref_val.strip():
                ref_target = resolve_game_path(ref_val, game_dir, repo_root)
                if not ref_target.is_file():
                    blockers.append({
                        "code": "chapters_ref_missing",
                        "file": str(chapters_path),
                        "field": ref_field,
                        "value": ref_val,
                        "detail": f"referenced file missing: {ref_target}",
                    })
        for chapter in chapters_doc.get("chapters", []):
            if not isinstance(chapter, dict):
                continue
            beats_file = chapter.get("beats_file")
            if isinstance(beats_file, str) and beats_file.strip():
                target = resolve_game_path(beats_file, game_dir, repo_root)
                if not target.is_file():
                    blockers.append({
                        "code": "chapters_beats_file_missing",
                        "file": str(chapters_path),
                        "chapter_id": chapter.get("chapter_id"),
                        "value": beats_file,
                        "detail": f"chapter beats_file missing: {target}",
                    })

    strings_doc, strings_err = load_json_file(strings_path)
    if strings_err or not isinstance(strings_doc, dict) or not isinstance(strings_doc.get("strings"), dict):
        blockers.append({
            "code": "strings_json_parse_error",
            "file": str(strings_path),
            "detail": strings_err or "strings_zh.json must be a JSON object containing a 'strings' object",
        })
    else:
        parsed_bundle["strings_zh"] = strings_doc

    if not beat_paths:
        blockers.append({
            "code": "no_beats_files_found",
            "file": str(story_dir),
            "detail": "no beats_*.json files found under data/story",
        })
    else:
        for beat_path in beat_paths:
            beat_doc, beat_err = load_json_file(beat_path)
            if beat_err or not isinstance(beat_doc, dict):
                blockers.append({
                    "code": "beats_json_parse_error",
                    "file": str(beat_path),
                    "detail": beat_err or "beats JSON root must be an object",
                })
            else:
                parsed_bundle["beats_docs"][beat_path.name] = beat_doc

    report = {
        "passed": len(blockers) == 0,
        "metrics": {
            "beats_files_found": len(beat_paths),
            "beats_files_parsed": len(parsed_bundle["beats_docs"]),
            "chapters_parsed": parsed_bundle["chapters"] is not None,
            "strings_zh_parsed": parsed_bundle["strings_zh"] is not None,
            "strings_zh_total_entries": (
                len(parsed_bundle["strings_zh"]["strings"])
                if parsed_bundle["strings_zh"] is not None
                else 0
            ),
        },
        "blockers": blockers,
        "warnings": warnings,
    }
    return report, parsed_bundle


def check_localization(parsed_bundle: dict[str, Any]) -> dict[str, Any]:
    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    strings_doc = parsed_bundle.get("strings_zh")
    chapters_doc = parsed_bundle.get("chapters")
    beats_docs: dict[str, dict[str, Any]] = parsed_bundle.get("beats_docs", {})

    if not isinstance(strings_doc, dict) or not isinstance(strings_doc.get("strings"), dict):
        blockers.append({
            "code": "strings_table_unavailable",
            "detail": "cannot verify localization without valid strings_zh.json",
        })
        return {
            "passed": False,
            "metrics": {},
            "blockers": blockers,
            "warnings": warnings,
        }

    strings_map: dict[str, Any] = strings_doc["strings"]

    total_beats = 0
    beat_line_keys_checked = 0
    choice_keys_checked = 0
    chapter_keys_checked = 0
    missing_keys = 0
    empty_values = 0
    multiline_values = 0
    over_target_22_count = 0
    over_hard_28_count = 0
    max_line_chars = 0
    unkeyed_inline_count = 0
    inline_drift_warnings = 0

    def validate_key(
        key: str,
        file_name: str,
        location: str,
        field_name: str,
        enforce_char_caps: bool = True,
        inline_text: str | None = None,
    ) -> None:
        nonlocal missing_keys, empty_values, multiline_values
        nonlocal over_target_22_count, over_hard_28_count, max_line_chars, inline_drift_warnings

        if key not in strings_map:
            missing_keys += 1
            blockers.append({
                "code": "missing_localization_key",
                "file": file_name,
                "location": location,
                "field": field_name,
                "key": key,
                "detail": f"{field_name} '{key}' not found in strings_zh.json",
            })
            return

        val = strings_map[key]
        if not isinstance(val, str) or not val.strip():
            empty_values += 1
            blockers.append({
                "code": "empty_localization_value",
                "file": file_name,
                "location": location,
                "field": field_name,
                "key": key,
                "detail": f"strings_zh['{key}'] is empty or non-string",
            })
            return

        if "\n" in val or "\r" in val:
            multiline_values += 1
            blockers.append({
                "code": "multiline_localization_value",
                "file": file_name,
                "location": location,
                "field": field_name,
                "key": key,
                "value": val,
                "detail": f"strings_zh['{key}'] must be a single line",
            })

        char_len = len(val)
        if enforce_char_caps:
            if char_len > max_line_chars:
                max_line_chars = char_len
            if char_len > SUBTITLE_HARD_MAX_CHARS:
                over_hard_28_count += 1
                blockers.append({
                    "code": "localization_exceeds_hard_cap",
                    "file": file_name,
                    "location": location,
                    "field": field_name,
                    "key": key,
                    "length": char_len,
                    "hard_cap": SUBTITLE_HARD_MAX_CHARS,
                    "value": val,
                    "detail": (
                        f"strings_zh['{key}'] length {char_len} exceeds hard cap "
                        f"{SUBTITLE_HARD_MAX_CHARS}"
                    ),
                })
            elif char_len > SUBTITLE_TARGET_MAX_CHARS:
                over_target_22_count += 1
                warnings.append({
                    "code": "localization_exceeds_target_cap",
                    "file": file_name,
                    "location": location,
                    "field": field_name,
                    "key": key,
                    "length": char_len,
                    "target_cap": SUBTITLE_TARGET_MAX_CHARS,
                    "value": val,
                    "detail": (
                        f"strings_zh['{key}'] length {char_len} exceeds target "
                        f"{SUBTITLE_TARGET_MAX_CHARS} (within {SUBTITLE_HARD_MAX_CHARS} hard cap)"
                    ),
                })

        if inline_text and inline_text.strip() and inline_text != val:
            inline_drift_warnings += 1
            warnings.append({
                "code": "inline_text_drift_from_strings_zh",
                "file": file_name,
                "location": location,
                "field": field_name,
                "key": key,
                "inline_text": inline_text,
                "strings_zh_value": val,
                "detail": f"inline text differs from strings_zh['{key}']",
            })

    for file_name, doc in sorted(beats_docs.items()):
        time_card_key = doc.get("time_card_line_key")
        if isinstance(time_card_key, str) and time_card_key.strip() and time_card_key not in strings_map:
            warnings.append({
                "code": "time_card_key_missing_from_strings_zh",
                "file": file_name,
                "location": "root",
                "field": "time_card_line_key",
                "key": time_card_key,
                "detail": f"top-level time_card_line_key '{time_card_key}' missing in strings_zh.json",
            })

        beats = extract_story_beats(doc)
        total_beats += len(beats)
        for beat_loc, beat in beats:
            raw_line_key = beat.get("line_key")
            line_key = raw_line_key.strip() if isinstance(raw_line_key, str) else ""
            raw_line_text = beat.get("line_text")
            line_text = raw_line_text.strip() if isinstance(raw_line_text, str) else ""

            if line_key:
                beat_line_keys_checked += 1
                validate_key(
                    line_key,
                    file_name,
                    beat_loc,
                    "line_key",
                    enforce_char_caps=True,
                    inline_text=line_text if line_text else None,
                )
            elif line_text:
                unkeyed_inline_count += 1
                blockers.append({
                    "code": "unkeyed_beat_line_text",
                    "file": file_name,
                    "location": beat_loc,
                    "field": "line_text",
                    "value": line_text,
                    "detail": "beat has non-empty line_text without a line_key in strings_zh.json",
                })

            choices = beat.get("choices")
            if isinstance(choices, list):
                for choice_index, choice in enumerate(choices):
                    if not isinstance(choice, dict):
                        continue
                    choice_id = str(choice.get("choice_id") or f"choices[{choice_index}]")
                    choice_loc = f"{beat_loc}/{choice_id}"
                    choice_text_key = (
                        choice["text_key"].strip()
                        if isinstance(choice.get("text_key"), str)
                        else ""
                    )
                    choice_key = (
                        choice["choice_key"].strip()
                        if isinstance(choice.get("choice_key"), str)
                        else ""
                    )
                    inline_label = (
                        choice.get("label_text")
                        if isinstance(choice.get("label_text"), str)
                        else (choice.get("text") if isinstance(choice.get("text"), str) else "")
                    )
                    checked_any = False
                    if choice_text_key:
                        choice_keys_checked += 1
                        checked_any = True
                        validate_key(
                            choice_text_key,
                            file_name,
                            choice_loc,
                            "text_key",
                            enforce_char_caps=True,
                            inline_text=inline_label if inline_label else None,
                        )
                    if choice_key and choice_key != choice_text_key:
                        choice_keys_checked += 1
                        checked_any = True
                        validate_key(
                            choice_key,
                            file_name,
                            choice_loc,
                            "choice_key",
                            enforce_char_caps=True,
                            inline_text=inline_label if inline_label else None,
                        )
                    if not checked_any and inline_label.strip():
                        unkeyed_inline_count += 1
                        blockers.append({
                            "code": "unkeyed_choice_text",
                            "file": file_name,
                            "location": choice_loc,
                            "field": "label_text",
                            "value": inline_label,
                            "detail": "choice has label text without text_key or choice_key",
                        })

    if isinstance(chapters_doc, dict):
        game_meta = chapters_doc.get("game")
        if isinstance(game_meta, dict):
            for meta_field in ("title_key", "subtitle_en_key"):
                meta_key = game_meta.get(meta_field)
                if isinstance(meta_key, str) and meta_key.strip():
                    chapter_keys_checked += 1
                    validate_key(
                        meta_key.strip(),
                        "chapters.json",
                        f"game.{meta_field}",
                        meta_field,
                        enforce_char_caps=False,
                    )
        for idx, chapter in enumerate(chapters_doc.get("chapters", [])):
            if not isinstance(chapter, dict):
                continue
            title_key = chapter.get("title_key")
            if isinstance(title_key, str) and title_key.strip():
                chapter_keys_checked += 1
                validate_key(
                    title_key.strip(),
                    "chapters.json",
                    f"chapters[{idx}]",
                    "title_key",
                    enforce_char_caps=True,
                )
        for idx, route in enumerate(chapters_doc.get("routes", [])):
            if not isinstance(route, dict):
                continue
            carryout_key = route.get("default_carryout_key")
            if isinstance(carryout_key, str) and carryout_key.strip():
                chapter_keys_checked += 1
                validate_key(
                    carryout_key.strip(),
                    "chapters.json",
                    f"routes[{idx}]",
                    "default_carryout_key",
                    enforce_char_caps=False,
                )

    return {
        "passed": len(blockers) == 0,
        "metrics": {
            "total_beats_scanned": total_beats,
            "beat_line_keys_checked": beat_line_keys_checked,
            "choice_keys_checked": choice_keys_checked,
            "chapter_keys_checked": chapter_keys_checked,
            "missing_keys": missing_keys,
            "empty_values": empty_values,
            "multiline_values": multiline_values,
            "over_22_target_warnings": over_target_22_count,
            "over_28_hard_cap_blockers": over_hard_28_count,
            "unkeyed_inline_blockers": unkeyed_inline_count,
            "inline_drift_warnings": inline_drift_warnings,
            "max_checked_line_chars": max_line_chars,
        },
        "blockers": blockers,
        "warnings": warnings,
    }


def check_props_and_assets(
    game_dir: Path,
    repo_root: Path,
    parsed_bundle: dict[str, Any],
) -> dict[str, Any]:
    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []

    gd_path = game_dir / "scripts" / "interaction" / "prop_visual_states.gd"
    registry = parse_prop_visual_states(gd_path)
    for err in registry["errors"]:
        blockers.append({
            "code": "prop_registry_parse_error",
            "file": str(gd_path),
            "detail": err,
        })

    canonical_list: list[str] = registry["canonical_prop_ids"]
    canonical_set = set(canonical_list)
    prop_aliases: dict[str, str] = registry["prop_aliases"]
    landed_pngs: dict[str, str] = registry["landed_prop_png_files"]

    if registry["parsed"]:
        if len(canonical_list) != EXPECTED_CANONICAL_PROP_COUNT or len(canonical_set) != EXPECTED_CANONICAL_PROP_COUNT:
            blockers.append({
                "code": "canonical_prop_count_mismatch",
                "file": str(gd_path),
                "expected": EXPECTED_CANONICAL_PROP_COUNT,
                "actual": len(canonical_list),
                "unique": len(canonical_set),
                "detail": (
                    f"CANONICAL_PROP_IDS must define exactly {EXPECTED_CANONICAL_PROP_COUNT} "
                    f"unique canonical props (found {len(canonical_list)}, unique {len(canonical_set)})"
                ),
            })
        for alias, target in sorted(prop_aliases.items()):
            if target not in canonical_set:
                blockers.append({
                    "code": "prop_alias_target_non_canonical",
                    "file": str(gd_path),
                    "alias": alias,
                    "target": target,
                    "detail": f"PROP_ALIASES['{alias}'] -> '{target}' is not in CANONICAL_PROP_IDS",
                })

    def canonicalize(prop_val: str) -> str | None:
        if prop_val in canonical_set:
            return prop_val
        target = prop_aliases.get(prop_val)
        if target is not None and target in canonical_set:
            return target
        return None

    beats_docs: dict[str, dict[str, Any]] = parsed_bundle.get("beats_docs", {})
    prop_refs_checked = 0
    resolved_direct = 0
    resolved_via_alias = 0
    unresolved_count = 0
    unresolved_unique: set[str] = set()
    alias_vs_canonical_conflicts = 0

    for file_name, doc in sorted(beats_docs.items()):
        def walk_props(node: Any, path_str: str) -> None:
            nonlocal prop_refs_checked, resolved_direct, resolved_via_alias
            nonlocal unresolved_count, alias_vs_canonical_conflicts

            if isinstance(node, dict):
                resolved_by_field: dict[str, str | None] = {}
                raw_by_field: dict[str, str] = {}
                for field_name in ("prop_node_id", "prop_id", "canonical_prop_id"):
                    raw_val = node.get(field_name)
                    if not isinstance(raw_val, str) or not raw_val.strip():
                        continue
                    cleaned = raw_val.strip()
                    raw_by_field[field_name] = cleaned
                    prop_refs_checked += 1
                    resolved = canonicalize(cleaned)
                    resolved_by_field[field_name] = resolved

                    if resolved is None:
                        unresolved_count += 1
                        unresolved_unique.add(cleaned)
                        blockers.append({
                            "code": "unresolved_prop_id",
                            "file": file_name,
                            "location": path_str or "root",
                            "field": field_name,
                            "value": cleaned,
                            "detail": (
                                f"{field_name}='{cleaned}' does not resolve onto any of the "
                                f"{EXPECTED_CANONICAL_PROP_COUNT} canonical prop IDs via prop_visual_states.gd"
                            ),
                        })
                    else:
                        if cleaned in canonical_set:
                            resolved_direct += 1
                        else:
                            resolved_via_alias += 1
                        if field_name == "canonical_prop_id" and cleaned not in canonical_set:
                            blockers.append({
                                "code": "non_canonical_in_canonical_prop_id",
                                "file": file_name,
                                "location": path_str or "root",
                                "field": field_name,
                                "value": cleaned,
                                "resolved_to": resolved,
                                "detail": (
                                    f"canonical_prop_id='{cleaned}' is an alias for '{resolved}', "
                                    f"not a direct canonical prop ID"
                                ),
                            })

                if (
                    resolved_by_field.get("prop_node_id") is not None
                    and resolved_by_field.get("canonical_prop_id") is not None
                    and resolved_by_field["prop_node_id"] != resolved_by_field["canonical_prop_id"]
                ):
                    alias_vs_canonical_conflicts += 1
                    warnings.append({
                        "code": "prop_node_id_vs_canonical_conflict",
                        "file": file_name,
                        "location": path_str or "root",
                        "prop_node_id": raw_by_field["prop_node_id"],
                        "prop_node_resolved": resolved_by_field["prop_node_id"],
                        "canonical_prop_id": raw_by_field["canonical_prop_id"],
                        "detail": (
                            f"prop_node_id '{raw_by_field['prop_node_id']}' resolves to "
                            f"'{resolved_by_field['prop_node_id']}', differing from "
                            f"canonical_prop_id '{raw_by_field['canonical_prop_id']}'"
                        ),
                    })

                for key, value in node.items():
                    next_loc = f"{path_str}.{key}" if path_str else key
                    walk_props(value, next_loc)
            elif isinstance(node, list):
                for idx, item in enumerate(node):
                    walk_props(item, f"{path_str}[{idx}]")

        walk_props(doc, "")

    props_dir = game_dir / "assets" / "props"
    prop_png_files = sorted(props_dir.glob("*.png")) if props_dir.is_dir() else []
    valid_prop_pngs = 0
    for png_path in prop_png_files:
        if png_path.stat().st_size > 0 and has_magic(png_path, PNG_MAGIC):
            valid_prop_pngs += 1
        else:
            blockers.append({
                "code": "invalid_prop_png",
                "file": str(png_path),
                "detail": "prop PNG is empty or lacks valid PNG signature",
            })

    if valid_prop_pngs < EXPECTED_PROP_PNG_COUNT:
        blockers.append({
            "code": "missing_prop_pngs",
            "directory": str(props_dir),
            "expected_min": EXPECTED_PROP_PNG_COUNT,
            "actual_valid": valid_prop_pngs,
            "detail": (
                f"expected at least {EXPECTED_PROP_PNG_COUNT} valid prop PNGs under "
                f"game/assets/props/, found {valid_prop_pngs}"
            ),
        })

    landed_pngs_missing = 0
    for prop_key, res_path in sorted(landed_pngs.items()):
        target = resolve_game_path(res_path, game_dir, repo_root)
        if not target.is_file() or target.stat().st_size == 0 or not has_magic(target, PNG_MAGIC):
            landed_pngs_missing += 1
            blockers.append({
                "code": "missing_landed_prop_png",
                "prop_key": prop_key,
                "res_path": res_path,
                "file": str(target),
                "detail": f"LANDED_PROP_PNG_FILES['{prop_key}'] missing or invalid PNG: {res_path}",
            })

    scenes_dir = game_dir / "assets" / "scenes"
    scene_png_files = sorted(scenes_dir.glob("*.png")) if scenes_dir.is_dir() else []
    valid_scene_pngs = 0
    for png_path in scene_png_files:
        if png_path.stat().st_size > 0 and has_magic(png_path, PNG_MAGIC):
            valid_scene_pngs += 1
        else:
            blockers.append({
                "code": "invalid_scene_png",
                "file": str(png_path),
                "detail": "scene PNG is empty or lacks valid PNG signature",
            })

    if valid_scene_pngs < EXPECTED_SCENE_PNG_COUNT:
        blockers.append({
            "code": "missing_scene_pngs",
            "directory": str(scenes_dir),
            "expected_min": EXPECTED_SCENE_PNG_COUNT,
            "actual_valid": valid_scene_pngs,
            "detail": (
                f"expected at least {EXPECTED_SCENE_PNG_COUNT} valid scene PNGs under "
                f"game/assets/scenes/, found {valid_scene_pngs}"
            ),
        })

    chapters_doc = parsed_bundle.get("chapters")
    chapter_scene_plates_checked = 0
    if isinstance(chapters_doc, dict) and isinstance(chapters_doc.get("scenes"), dict):
        for scene_key, scene_info in sorted(chapters_doc["scenes"].items()):
            if not isinstance(scene_info, dict):
                continue
            plate_path = scene_info.get("plate_path")
            if isinstance(plate_path, str) and plate_path.strip():
                chapter_scene_plates_checked += 1
                target = resolve_game_path(plate_path, game_dir, repo_root)
                if not target.is_file() or target.stat().st_size == 0 or not has_magic(target, PNG_MAGIC):
                    blockers.append({
                        "code": "missing_chapter_scene_plate",
                        "scene_key": scene_key,
                        "plate_path": plate_path,
                        "file": str(target),
                        "detail": f"chapters.json scene plate missing or invalid PNG: {plate_path}",
                    })

    return {
        "passed": len(blockers) == 0,
        "metrics": {
            "canonical_prop_ids_parsed": len(canonical_list),
            "prop_aliases_parsed": len(prop_aliases),
            "landed_prop_png_entries_parsed": len(landed_pngs),
            "prop_refs_checked_in_beats": prop_refs_checked,
            "prop_refs_resolved_direct": resolved_direct,
            "prop_refs_resolved_via_alias": resolved_via_alias,
            "prop_refs_unresolved_blockers": unresolved_count,
            "prop_refs_unresolved_unique": sorted(unresolved_unique),
            "prop_node_vs_canonical_conflicts_warnings": alias_vs_canonical_conflicts,
            "prop_pngs_valid": valid_prop_pngs,
            "landed_prop_pngs_missing": landed_pngs_missing,
            "scene_pngs_valid": valid_scene_pngs,
            "chapter_scene_plates_checked": chapter_scene_plates_checked,
        },
        "blockers": blockers,
        "warnings": warnings,
    }


def check_audio_bindings(
    game_dir: Path,
    repo_root: Path,
    parsed_bundle: dict[str, Any],
) -> dict[str, Any]:
    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []

    beats_docs: dict[str, dict[str, Any]] = parsed_bundle.get("beats_docs", {})
    beats_stream_paths_checked = 0
    beats_wav_paths = 0
    beats_non_ogg_paths = 0
    beats_missing_files = 0
    beats_invalid_ogg = 0

    for file_name, doc in sorted(beats_docs.items()):
        def walk_streams(node: Any, path_str: str) -> None:
            nonlocal beats_stream_paths_checked, beats_wav_paths
            nonlocal beats_non_ogg_paths, beats_missing_files, beats_invalid_ogg

            if isinstance(node, dict):
                raw_stream = node.get("stream_path")
                if isinstance(raw_stream, str) and raw_stream.strip():
                    cleaned = raw_stream.strip()
                    beats_stream_paths_checked += 1
                    lower = cleaned.lower()
                    if lower.endswith(".wav"):
                        beats_wav_paths += 1
                        blockers.append({
                            "code": "wav_stream_path_in_beats",
                            "file": file_name,
                            "location": path_str or "root",
                            "stream_path": cleaned,
                            "detail": "beats JSON stream_path must be .ogg, never .wav",
                        })
                    elif not lower.endswith(".ogg"):
                        beats_non_ogg_paths += 1
                        blockers.append({
                            "code": "non_ogg_stream_path_in_beats",
                            "file": file_name,
                            "location": path_str or "root",
                            "stream_path": cleaned,
                            "detail": "beats JSON stream_path must end with .ogg",
                        })

                    target = resolve_game_path(cleaned, game_dir, repo_root)
                    if not is_within_dir(target, game_dir):
                        beats_missing_files += 1
                        blockers.append({
                            "code": "stream_path_outside_game_dir",
                            "file": file_name,
                            "location": path_str or "root",
                            "stream_path": cleaned,
                            "resolved": str(target),
                            "detail": "beats JSON stream_path resolves outside game/",
                        })
                    elif not target.is_file() or target.stat().st_size == 0:
                        beats_missing_files += 1
                        blockers.append({
                            "code": "missing_stream_path_file",
                            "file": file_name,
                            "location": path_str or "root",
                            "stream_path": cleaned,
                            "resolved": str(target),
                            "detail": f"audio stream file missing or empty: {target}",
                        })
                    elif lower.endswith(".ogg") and not has_magic(target, OGG_MAGIC):
                        beats_invalid_ogg += 1
                        blockers.append({
                            "code": "invalid_ogg_header",
                            "file": file_name,
                            "location": path_str or "root",
                            "stream_path": cleaned,
                            "resolved": str(target),
                            "detail": f"stream_path lacks valid OggS header: {target}",
                        })

                for key, value in node.items():
                    next_loc = f"{path_str}.{key}" if path_str else key
                    walk_streams(value, next_loc)
            elif isinstance(node, list):
                for idx, item in enumerate(node):
                    walk_streams(item, f"{path_str}[{idx}]")

        walk_streams(doc, "")

    audio_data_dir = game_dir / "data" / "audio"
    manifests_checked = 0
    manifest_paths_checked = 0
    manifest_broken_paths = 0
    manifest_wav_runtime_paths = 0
    per_manifest_metrics: dict[str, dict[str, int]] = {}

    for manifest_name in AUDIO_MANIFEST_NAMES:
        manifest_path = audio_data_dir / manifest_name
        manifest_doc, manifest_err = load_json_file(manifest_path)
        if manifest_err or not isinstance(manifest_doc, dict):
            blockers.append({
                "code": "audio_manifest_parse_error",
                "file": str(manifest_path),
                "detail": manifest_err or "manifest root must be a JSON object",
            })
            per_manifest_metrics[manifest_name] = {"paths_checked": 0, "broken": 1}
            continue

        manifests_checked += 1
        local_checked = 0
        local_broken = 0

        def check_manifest_path(loc: str, raw_val: str, is_runtime_audio: bool) -> None:
            nonlocal manifest_paths_checked, manifest_broken_paths, manifest_wav_runtime_paths
            nonlocal local_checked, local_broken

            cleaned = raw_val.strip()
            if not cleaned:
                return
            manifest_paths_checked += 1
            local_checked += 1
            target = resolve_game_path(cleaned, game_dir, repo_root)

            if is_runtime_audio and cleaned.lower().endswith(".wav"):
                manifest_wav_runtime_paths += 1
                blockers.append({
                    "code": "wav_runtime_path_in_manifest",
                    "file": manifest_name,
                    "location": loc,
                    "value": cleaned,
                    "detail": "packaged runtime audio manifest path must not be .wav",
                })

            if not target.is_file() or target.stat().st_size == 0:
                manifest_broken_paths += 1
                local_broken += 1
                blockers.append({
                    "code": "broken_audio_manifest_path",
                    "file": manifest_name,
                    "location": loc,
                    "value": cleaned,
                    "resolved": str(target),
                    "detail": f"manifest path missing or empty: {cleaned} -> {target}",
                })

        def walk_manifest(node: Any, loc: str) -> None:
            if isinstance(node, dict):
                for key, value in node.items():
                    next_loc = f"{loc}.{key}" if loc else key
                    if key in ("res_path", "rel_path", "stream_path") and isinstance(value, str):
                        check_manifest_path(next_loc, value, is_runtime_audio=True)
                    elif key == "path" and loc.endswith("loop_params") and isinstance(value, str):
                        check_manifest_path(next_loc, value, is_runtime_audio=True)
                    elif key in ("source_wav", "source_wav_rel", "source_rel") and isinstance(value, str):
                        check_manifest_path(next_loc, value, is_runtime_audio=False)
                    elif key in (
                        "hero_lines_manifest",
                        "voice_manifest",
                        "corpus_manifest",
                        "source_corpus_manifest",
                    ) and isinstance(value, str):
                        check_manifest_path(next_loc, value, is_runtime_audio=False)
                    elif key == "story_files" and isinstance(value, list):
                        for idx, item in enumerate(value):
                            if isinstance(item, str):
                                check_manifest_path(f"{next_loc}[{idx}]", item, is_runtime_audio=False)
                    else:
                        walk_manifest(value, next_loc)
            elif isinstance(node, list):
                for idx, item in enumerate(node):
                    walk_manifest(item, f"{loc}[{idx}]")

        walk_manifest(manifest_doc, "")
        per_manifest_metrics[manifest_name] = {
            "paths_checked": local_checked,
            "broken": local_broken,
        }

    return {
        "passed": len(blockers) == 0,
        "metrics": {
            "beats_stream_paths_checked": beats_stream_paths_checked,
            "beats_wav_paths": beats_wav_paths,
            "beats_non_ogg_paths": beats_non_ogg_paths,
            "beats_missing_files": beats_missing_files,
            "beats_invalid_ogg": beats_invalid_ogg,
            "audio_manifests_checked": manifests_checked,
            "audio_manifest_paths_checked": manifest_paths_checked,
            "audio_manifest_broken_paths": manifest_broken_paths,
            "audio_manifest_wav_runtime_paths": manifest_wav_runtime_paths,
            "per_manifest": per_manifest_metrics,
        },
        "blockers": blockers,
        "warnings": warnings,
    }


def _find_banned_tokens(text: str) -> list[str]:
    hits: list[str] = []
    for token_name, pattern in BANNED_LEGACY_TOKENS:
        if pattern.search(text):
            hits.append(token_name)
    return hits


def check_legacy_contamination(game_dir: Path) -> dict[str, Any]:
    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []

    files_to_scan: list[Path] = []
    for rel_name in LEGACY_ROOT_FILES:
        candidate = game_dir / rel_name
        if candidate.is_file():
            files_to_scan.append(candidate)
        elif rel_name == "project.godot":
            blockers.append({
                "code": "missing_project_godot",
                "file": str(candidate),
                "detail": "game/project.godot not found",
            })

    for dir_name in LEGACY_SCAN_DIRS:
        scan_root = game_dir / dir_name
        if not scan_root.is_dir():
            continue
        for file_path in sorted(scan_root.rglob("*")):
            if file_path.is_file() and file_path.suffix.lower() in TEXT_SCAN_SUFFIXES:
                files_to_scan.append(file_path)

    excluded_policy_hits = 0

    for file_path in files_to_scan:
        rel_display = str(file_path.relative_to(game_dir))
        try:
            content = file_path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as exc:
            warnings.append({
                "code": "legacy_scan_unreadable_file",
                "file": rel_display,
                "detail": f"could not read file as UTF-8: {exc}",
            })
            continue

        if file_path.suffix.lower() == ".json":
            try:
                parsed = json.loads(content)
            except json.JSONDecodeError:
                parsed = None

            if parsed is not None:
                def walk_json(node: Any, path_str: str, in_policy_list: bool) -> None:
                    nonlocal excluded_policy_hits
                    if isinstance(node, dict):
                        for key, value in node.items():
                            next_path = f"{path_str}.{key}" if path_str else key
                            for token in _find_banned_tokens(key):
                                blockers.append({
                                    "code": "legacy_token_in_json_key",
                                    "file": rel_display,
                                    "location": next_path,
                                    "token": token,
                                    "detail": f"banned legacy token '{token}' found in JSON key '{key}'",
                                })
                            child_policy = in_policy_list or bool(POLICY_KEY_RE.search(key))
                            walk_json(value, next_path, child_policy)
                    elif isinstance(node, list):
                        for idx, item in enumerate(node):
                            walk_json(item, f"{path_str}[{idx}]", in_policy_list)
                    elif isinstance(node, str):
                        tokens = _find_banned_tokens(node)
                        if tokens:
                            if in_policy_list:
                                excluded_policy_hits += len(tokens)
                            else:
                                for token in tokens:
                                    blockers.append({
                                        "code": "legacy_token_contamination",
                                        "file": rel_display,
                                        "location": path_str or "root",
                                        "token": token,
                                        "excerpt": node[:80],
                                        "detail": f"banned legacy token '{token}' found in {rel_display}",
                                    })

                walk_json(parsed, "", False)
                continue

        in_policy_block = False
        bracket_depth = 0
        for line_no, line in enumerate(content.splitlines(), start=1):
            is_policy_line = bool(POLICY_LINE_CONTEXT_RE.search(line))
            if is_policy_line and ("[" in line or "{" in line):
                in_policy_block = True
                bracket_depth = line.count("[") - line.count("]") + line.count("{") - line.count("}")
                if bracket_depth <= 0:
                    in_policy_block = False
                    bracket_depth = 0
            elif in_policy_block:
                bracket_depth += line.count("[") - line.count("]") + line.count("{") - line.count("}")

            tokens = _find_banned_tokens(line)
            if tokens:
                if is_policy_line or in_policy_block:
                    excluded_policy_hits += len(tokens)
                else:
                    for token in tokens:
                        blockers.append({
                            "code": "legacy_token_contamination",
                            "file": rel_display,
                            "line": line_no,
                            "token": token,
                            "excerpt": line.strip()[:100],
                            "detail": (
                                f"banned legacy token '{token}' found in "
                                f"{rel_display}:{line_no}"
                            ),
                        })

            if in_policy_block and bracket_depth <= 0:
                in_policy_block = False
                bracket_depth = 0

    return {
        "passed": len(blockers) == 0,
        "metrics": {
            "files_scanned": len(files_to_scan),
            "banned_tokens_checked": [name for name, _ in BANNED_LEGACY_TOKENS],
            "contamination_blockers": len(blockers),
            "excluded_policy_hits": excluded_policy_hits,
        },
        "blockers": blockers,
        "warnings": warnings,
    }


def run_all_checks(game_dir: Path, repo_root: Path | None = None) -> dict[str, Any]:
    resolved_game_dir = game_dir.resolve()
    resolved_repo_root = repo_root.resolve() if repo_root is not None else resolved_game_dir.parent

    story_parse_report, parsed_bundle = check_story_parse(resolved_game_dir, resolved_repo_root)
    localization_report = check_localization(parsed_bundle)
    props_report = check_props_and_assets(resolved_game_dir, resolved_repo_root, parsed_bundle)
    audio_report = check_audio_bindings(resolved_game_dir, resolved_repo_root, parsed_bundle)
    legacy_report = check_legacy_contamination(resolved_game_dir)

    checks = {
        "story_parse": story_parse_report,
        "localization_single_source": localization_report,
        "prop_canonical_alignment": props_report,
        "audio_stream_binding": audio_report,
        "legacy_contamination": legacy_report,
    }

    total_blockers = sum(len(section["blockers"]) for section in checks.values())
    total_warnings = sum(len(section["warnings"]) for section in checks.values())
    checks_passed = sum(1 for section in checks.values() if section["passed"])

    if total_blockers > 0:
        verdict = "FAIL"
    elif total_warnings > 0:
        verdict = "PASS_WITH_WARNINGS"
    else:
        verdict = "PASS"

    return {
        "schema_version": SCHEMA_VERSION,
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "game_dir": str(resolved_game_dir),
        "verdict": verdict,
        "summary": {
            "blockers": total_blockers,
            "warnings": total_warnings,
            "checks_passed": checks_passed,
            "checks_total": len(checks),
            "per_check_blockers": {name: len(sec["blockers"]) for name, sec in checks.items()},
            "per_check_warnings": {name: len(sec["warnings"]) for name, sec in checks.items()},
        },
        "checks": checks,
    }


def format_human_report(report: dict[str, Any]) -> str:
    summary = report["summary"]
    lines = [
        f"[check_localization_and_props] verdict={report['verdict']} "
        f"blockers={summary['blockers']} warnings={summary['warnings']} "
        f"checks={summary['checks_passed']}/{summary['checks_total']}",
        f"game_dir: {report['game_dir']}",
    ]
    for name, section in report["checks"].items():
        status = "PASS" if section["passed"] else "FAIL"
        lines.append(
            f"  - {name}: {status} "
            f"(blockers={len(section['blockers'])}, warnings={len(section['warnings'])})"
        )
        for blocker in section["blockers"][:8]:
            lines.append(f"      [BLOCKER:{blocker.get('code')}] {blocker.get('detail')}")
        if len(section["blockers"]) > 8:
            lines.append(f"      ... and {len(section['blockers']) - 8} more blockers")
        for warning in section["warnings"][:5]:
            lines.append(f"      [WARN:{warning.get('code')}] {warning.get('detail')}")
        if len(section["warnings"]) > 5:
            lines.append(f"      ... and {len(section['warnings']) - 5} more warnings")
    return "\n".join(lines)


def _write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _build_green_fixture(root: Path) -> Path:
    game_dir = root / "game"
    story_dir = game_dir / "data" / "story"
    audio_data_dir = game_dir / "data" / "audio"
    props_dir = game_dir / "assets" / "props"
    scenes_dir = game_dir / "assets" / "scenes"
    voices_dir = game_dir / "assets" / "audio" / "voices" / "lines"
    music_dir = game_dir / "assets" / "audio" / "music"
    interaction_dir = game_dir / "scripts" / "interaction"

    for directory in (
        story_dir,
        audio_data_dir,
        props_dir,
        scenes_dir,
        voices_dir,
        music_dir,
        interaction_dir,
    ):
        directory.mkdir(parents=True, exist_ok=True)

    (game_dir / "project.godot").write_text(
        '[application]\nconfig/name="给明天留一份"\n',
        encoding="utf-8",
    )
    (game_dir / "export_presets.cfg").write_text(
        '[preset.0]\nname="Linux"\n',
        encoding="utf-8",
    )
    (game_dir / "AI_DISCLOSURE.md").write_text("# AI Disclosure\nClean fixture.\n", encoding="utf-8")
    (game_dir / "ASSETS_LICENSES.md").write_text("# Licenses\nClean fixture.\n", encoding="utf-8")
    (game_dir / "LICENSE").write_text("MIT License\n", encoding="utf-8")

    canonical_ids = [
        "prop_tissue_pack",
        "prop_veg_bag",
        "prop_fog_glass",
        "prop_riceball",
        "prop_phone",
        "prop_rain_window",
        "prop_voice_lamp",
        "prop_warm_bag",
        "prop_calendar_note",
        "prop_hot_cup",
        "prop_noodle_bowl",
        "prop_tangerine",
        "prop_radio",
        "prop_desk_lamp",
        "prop_thermos",
        "prop_fold_seal",
    ]

    landed_lines = []
    for prop_id in canonical_ids:
        (props_dir / f"{prop_id}.png").write_bytes(PNG_MAGIC + b"\x00\x00\x00\rIHDR")
        landed_lines.append(f'\t&"{prop_id}": "res://assets/props/{prop_id}.png",')

    gd_text = (
        "class_name PropVisualStates\n"
        "extends RefCounted\n\n"
        "const LANDED_PROP_PNG_FILES: Dictionary[StringName, String] = {\n"
        + "\n".join(landed_lines)
        + "\n}\n\n"
        "const CANONICAL_PROP_IDS: Array[StringName] = [\n"
        + "\n".join(f'\t&"{cid}",' for cid in canonical_ids)
        + "\n]\n\n"
        "const PROP_ALIASES: Dictionary[StringName, StringName] = {\n"
        '\t&"prop_hot_mug": &"prop_hot_cup",\n'
        '\t&"prop_veggie_bag": &"prop_veg_bag",\n'
        "}\n"
    )
    (interaction_dir / "prop_visual_states.gd").write_text(gd_text, encoding="utf-8")

    scenes_map: dict[str, Any] = {}
    for idx in range(EXPECTED_SCENE_PNG_COUNT):
        scene_name = f"scene_0{idx}_fixture"
        (scenes_dir / f"{scene_name}.png").write_bytes(PNG_MAGIC + b"\x00\x00\x00\rIHDR")
        scenes_map[f"scene_0{idx}"] = {
            "scene_id": scene_name,
            "plate_path": f"res://assets/scenes/{scene_name}.png",
        }

    voice_ogg = voices_dir / "p0_line_01.ogg"
    bgm_ogg = music_dir / "bgm_rain.ogg"
    voice_ogg.write_bytes(OGG_MAGIC + b"\x00\x02\x00\x00")
    bgm_ogg.write_bytes(OGG_MAGIC + b"\x00\x02\x00\x00")

    _write_json(
        story_dir / "strings_zh.json",
        {
            "schema_version": 1,
            "strings": {
                "title.game_name": "给明天留一份",
                "title.subtitle_en": "Save Some for Tomorrow",
                "chapter.prologue.title": "回到灯下",
                "P0_S01": "先喝一口热的，雨还在下。",
                "P0_C01": "放桌上",
                "P0_C02": "留给明天",
            },
        },
    )

    _write_json(
        story_dir / "chapters.json",
        {
            "schema_version": 1,
            "string_table_ref": "res://data/story/strings_zh.json",
            "voice_manifest_ref": "res://data/audio/voice_manifest.json",
            "game": {
                "title_key": "title.game_name",
                "subtitle_en_key": "title.subtitle_en",
            },
            "scenes": scenes_map,
            "chapters": [
                {
                    "chapter_id": "prologue",
                    "title_key": "chapter.prologue.title",
                    "beats_file": "res://data/story/beats_prologue.json",
                }
            ],
        },
    )

    _write_json(
        story_dir / "story_schema_contract.json",
        {
            "anti_cringe_and_clean_slate_blacklist": [
                "字不听话",
                "WordBoard",
                "unruly_words",
                "三笔短笺",
                "六关旧稿",
            ]
        },
    )

    _write_json(
        story_dir / "beats_prologue.json",
        {
            "schema_version": 1,
            "events": [
                {
                    "event_id": "P0_BUS",
                    "beats": [
                        {
                            "beat_id": "P0_1_01",
                            "line_key": "P0_S01",
                            "line_text": "先喝一口热的，雨还在下。",
                            "voice_cue": {
                                "cue_id": "VO_P0_01",
                                "stream_path": "res://assets/audio/voices/lines/p0_line_01.ogg",
                            },
                            "choices": [
                                {"choice_id": "c1", "text_key": "P0_C01", "label_text": "放桌上"},
                                {"choice_id": "c2", "choice_key": "P0_C02", "label_text": "留给明天"},
                            ],
                        }
                    ],
                    "tactile_actions": [
                        {
                            "action_id": "act_cup",
                            "prop_node_id": "prop_hot_mug",
                            "canonical_prop_id": "prop_hot_cup",
                        }
                    ],
                }
            ],
        },
    )

    _write_json(
        audio_data_dir / "story_voice_bindings.json",
        {
            "sources": {
                "story_files": ["game/data/story/beats_prologue.json"],
                "hero_lines_manifest": "game/data/audio/hero_lines_manifest.json",
                "voice_manifest": "game/data/audio/voice_manifest.json",
            },
            "bindings": [
                {
                    "cue_id": "VO_P0_01",
                    "res_path": "res://assets/audio/voices/lines/p0_line_01.ogg",
                    "rel_path": "game/assets/audio/voices/lines/p0_line_01.ogg",
                }
            ],
        },
    )
    _write_json(
        audio_data_dir / "hero_lines_manifest.json",
        {
            "voices": [
                {
                    "cue_id": "VO_P0_01",
                    "res_path": "res://assets/audio/voices/lines/p0_line_01.ogg",
                    "rel_path": "game/assets/audio/voices/lines/p0_line_01.ogg",
                }
            ]
        },
    )
    _write_json(
        audio_data_dir / "voice_manifest.json",
        {
            "voices": [
                {
                    "cue_id": "VO_P0_01",
                    "res_path": "res://assets/audio/voices/lines/p0_line_01.ogg",
                    "rel_path": "game/assets/audio/voices/lines/p0_line_01.ogg",
                }
            ]
        },
    )
    _write_json(
        audio_data_dir / "foley_bgm_manifest.json",
        {
            "music_stems": [
                {
                    "asset_id": "bgm_rain",
                    "res_path": "res://assets/audio/music/bgm_rain.ogg",
                    "rel_path": "game/assets/audio/music/bgm_rain.ogg",
                    "loop_params": {"path": str(bgm_ogg)},
                }
            ]
        },
    )

    return game_dir


def run_self_test() -> int:
    failures: list[str] = []

    def expect(condition: bool, label: str) -> None:
        if not condition:
            failures.append(label)

    # 1. Green baseline must pass with 0 blockers, 0 warnings, and policy exclusions respected.
    with tempfile.TemporaryDirectory(prefix="qa_l10n_props_green_") as tmp:
        root = Path(tmp)
        game_dir = _build_green_fixture(root)
        report = run_all_checks(game_dir, root)
        expect(report["verdict"] == "PASS", f"green fixture verdict expected PASS, got {report['verdict']}")
        expect(report["summary"]["blockers"] == 0, f"green fixture blockers expected 0, got {report['summary']['blockers']}")
        expect(report["summary"]["warnings"] == 0, f"green fixture warnings expected 0, got {report['summary']['warnings']}")
        expect(
            report["checks"]["legacy_contamination"]["metrics"]["excluded_policy_hits"] == 5,
            "green fixture should ignore all 5 legacy tokens inside blacklist policy list",
        )

    # 2. Localization red probes: missing beat key, missing choice text_key, empty, multiline, >28 blocker, 23..28 warning.
    with tempfile.TemporaryDirectory(prefix="qa_l10n_props_red_loc_") as tmp:
        root = Path(tmp)
        game_dir = _build_green_fixture(root)
        strings_path = game_dir / "data" / "story" / "strings_zh.json"
        strings_doc = json.loads(strings_path.read_text(encoding="utf-8"))
        strings_doc["strings"]["P0_EMPTY"] = "   "
        strings_doc["strings"]["P0_MULTI"] = "第一行\n第二行"
        strings_doc["strings"]["P0_WARN24"] = "一二三四五六七八九十一二三四五六七八九十一二三四"
        strings_doc["strings"]["P0_HARD29"] = "一二三四五六七八九十一二三四五六七八九十一二三四五六七八九"
        _write_json(strings_path, strings_doc)

        beats_path = game_dir / "data" / "story" / "beats_prologue.json"
        beats_doc = json.loads(beats_path.read_text(encoding="utf-8"))
        beats_doc["events"][0]["beats"].extend([
            {"beat_id": "B_MISS", "line_key": "MISSING_KEY"},
            {"beat_id": "B_EMPTY", "line_key": "P0_EMPTY"},
            {"beat_id": "B_MULTI", "line_key": "P0_MULTI"},
            {"beat_id": "B_WARN", "line_key": "P0_WARN24"},
            {
                "beat_id": "B_HARD",
                "line_key": "P0_HARD29",
                "choices": [{"choice_id": "c_miss", "text_key": "MISSING_CHOICE_KEY"}],
            },
        ])
        _write_json(beats_path, beats_doc)

        report = run_all_checks(game_dir, root)
        loc = report["checks"]["localization_single_source"]
        codes = {b["code"] for b in loc["blockers"]}
        warn_codes = {w["code"] for w in loc["warnings"]}
        expect(not loc["passed"], "localization red probe must fail")
        expect("missing_localization_key" in codes, "must flag missing line_key/text_key")
        expect("empty_localization_value" in codes, "must flag empty localization value")
        expect("multiline_localization_value" in codes, "must flag multiline localization value")
        expect("localization_exceeds_hard_cap" in codes, "must flag >28 char hard cap")
        expect("localization_exceeds_target_cap" in warn_codes, "must warn on 23..28 char target cap")
        expect(loc["metrics"]["missing_keys"] == 2, f"expected 2 missing keys, got {loc['metrics']['missing_keys']}")

    # 3. Prop canonical drift + missing prop PNG + missing scene PNG.
    with tempfile.TemporaryDirectory(prefix="qa_l10n_props_red_props_") as tmp:
        root = Path(tmp)
        game_dir = _build_green_fixture(root)
        beats_path = game_dir / "data" / "story" / "beats_prologue.json"
        beats_doc = json.loads(beats_path.read_text(encoding="utf-8"))
        beats_doc["events"][0]["tactile_actions"].append({
            "action_id": "act_ghost",
            "prop_node_id": "prop_unknown_ghost",
            "canonical_prop_id": "prop_hot_mug",
        })
        _write_json(beats_path, beats_doc)
        (game_dir / "assets" / "props" / "prop_radio.png").unlink()
        (game_dir / "assets" / "scenes" / "scene_05_fixture.png").unlink()

        report = run_all_checks(game_dir, root)
        props = report["checks"]["prop_canonical_alignment"]
        codes = {b["code"] for b in props["blockers"]}
        expect(not props["passed"], "props red probe must fail")
        expect("unresolved_prop_id" in codes, "must flag unresolved prop_node_id")
        expect("non_canonical_in_canonical_prop_id" in codes, "must flag alias used in canonical_prop_id")
        expect("missing_prop_pngs" in codes, "must flag <16 prop PNGs")
        expect("missing_scene_pngs" in codes, "must flag <6 scene PNGs")

    # 4. Audio binding red probes: .wav stream_path, missing .ogg stream_path, broken manifest path.
    with tempfile.TemporaryDirectory(prefix="qa_l10n_props_red_audio_") as tmp:
        root = Path(tmp)
        game_dir = _build_green_fixture(root)
        (game_dir / "assets" / "audio" / "voices" / "lines" / "bad.wav").write_bytes(b"RIFF0000WAVE")
        beats_path = game_dir / "data" / "story" / "beats_prologue.json"
        beats_doc = json.loads(beats_path.read_text(encoding="utf-8"))
        beats_doc["events"][0]["beats"].extend([
            {
                "beat_id": "B_WAV",
                "line_key": "P0_S01",
                "voice_cue": {"stream_path": "res://assets/audio/voices/lines/bad.wav"},
            },
            {
                "beat_id": "B_MISS_OGG",
                "line_key": "P0_S01",
                "voice_cue": {"stream_path": "res://assets/audio/voices/lines/missing.ogg"},
            },
        ])
        _write_json(beats_path, beats_doc)

        bindings_path = game_dir / "data" / "audio" / "story_voice_bindings.json"
        bindings_doc = json.loads(bindings_path.read_text(encoding="utf-8"))
        bindings_doc["bindings"].append({
            "cue_id": "VO_BROKEN",
            "res_path": "res://assets/audio/voices/lines/does_not_exist.ogg",
        })
        _write_json(bindings_path, bindings_doc)

        report = run_all_checks(game_dir, root)
        audio = report["checks"]["audio_stream_binding"]
        codes = {b["code"] for b in audio["blockers"]}
        expect(not audio["passed"], "audio red probe must fail")
        expect("wav_stream_path_in_beats" in codes, "must flag .wav stream_path in beats")
        expect("missing_stream_path_file" in codes, "must flag missing .ogg stream_path in beats")
        expect("broken_audio_manifest_path" in codes, "must flag broken audio manifest path")

    # 5. Legacy contamination red probes across root files, scripts, and data.
    with tempfile.TemporaryDirectory(prefix="qa_l10n_props_red_legacy_") as tmp:
        root = Path(tmp)
        game_dir = _build_green_fixture(root)
        (game_dir / "project.godot").write_text('config/name="字不听话"\n', encoding="utf-8")
        (game_dir / "export_presets.cfg").write_text('name="六关旧稿"\n', encoding="utf-8")
        (game_dir / "AI_DISCLOSURE.md").write_text("Derived from unruly_words prototype.\n", encoding="utf-8")
        (game_dir / "scripts" / "leaked.gd").write_text("var board := WordBoard.new()\n", encoding="utf-8")
        strings_path = game_dir / "data" / "story" / "strings_zh.json"
        strings_doc = json.loads(strings_path.read_text(encoding="utf-8"))
        strings_doc["strings"]["P0_C01"] = "三笔短笺"
        _write_json(strings_path, strings_doc)

        report = run_all_checks(game_dir, root)
        legacy = report["checks"]["legacy_contamination"]
        found_tokens = {b["token"] for b in legacy["blockers"]}
        expect(not legacy["passed"], "legacy red probe must fail")
        for expected_token, _ in BANNED_LEGACY_TOKENS:
            expect(expected_token in found_tokens, f"must catch legacy token '{expected_token}'")

    # 6. Malformed story JSON probe.
    with tempfile.TemporaryDirectory(prefix="qa_l10n_props_red_json_") as tmp:
        root = Path(tmp)
        game_dir = _build_green_fixture(root)
        (game_dir / "data" / "story" / "beats_corrupt.json").write_text("{not valid json", encoding="utf-8")
        report = run_all_checks(game_dir, root)
        parse_codes = {b["code"] for b in report["checks"]["story_parse"]["blockers"]}
        expect("beats_json_parse_error" in parse_codes, "must flag malformed beats_*.json")

    if failures:
        print(f"[SELF-TEST FAIL] {len(failures)} assertion(s) failed:", file=sys.stderr)
        for item in failures:
            print(f"  - {item}", file=sys.stderr)
        return 1

    print("[SELF-TEST PASS] All 6 green/red fixture suites verified (parse, localization, props/PNGs, audio bindings, legacy scan).")
    return 0


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Reboot v9 QA gate for localization, canonical prop alignment, audio bindings, and legacy cleanliness."
    )
    parser.add_argument(
        "--game-dir",
        type=Path,
        default=DEFAULT_GAME_DIR,
        help=f"Path to Godot game directory (default: {DEFAULT_GAME_DIR})",
    )
    parser.add_argument(
        "--repo-root",
        type=Path,
        default=None,
        help="Optional repository root for resolving repo-relative manifest provenance paths (default: parent of --game-dir).",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        dest="emit_json",
        help="Emit full structured JSON report to stdout.",
    )
    parser.add_argument(
        "--report",
        type=Path,
        default=None,
        help="Optional path to atomically write the JSON report.",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run built-in temporary fixture pass/fail self-tests and exit 0 on pass.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)

    if args.self_test:
        return run_self_test()

    if not args.game_dir.is_dir():
        print(f"[ERROR] --game-dir does not exist or is not a directory: {args.game_dir}", file=sys.stderr)
        return 2

    report = run_all_checks(args.game_dir, args.repo_root)

    if args.report is not None:
        atomic_write_json(args.report, report)

    if args.emit_json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(format_human_report(report))

    return 0 if report["summary"]["blockers"] == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
