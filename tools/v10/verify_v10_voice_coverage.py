#!/usr/bin/env python3
"""Audit every OGG path, WAV hygiene, AUD-4 bus name, and 7-group voice coverage across v10.

Scans:
  - game/data/audio/*.json
  - game/data/v10/**/*.json
  - game/assets/audio/**/*.ogg (and checks all of game/ for any raw .wav files)

Exit codes:
  0 - PASS (0 broken OGG paths, 0 zero-byte OGGs, 0 raw WAVs in game/,
            0 non-canonical/legacy audio buses, 7/7 age/Cantonese groups covered)
  1 - FAIL (one or more hard gate violations found)
"""

from __future__ import annotations

import argparse
import collections
import json
import pathlib
import sys
from typing import Any

CANONICAL_BUSES = frozenset(
    {
        "Master",
        "Music",
        "MusicDuck",
        "Ambience",
        "SFX",
        "Voice_Close",
        "Voice_Diegetic",
        "UI",
        "MicCapture",
    }
)

LEGACY_BUS_ALIASES = frozenset(
    {
        "BGM",
        "Foley",
        "Voice",
        "VoiceClose",
        "VoiceRoom",
        "VoiceStreet",
        "VoiceDiegetic",
    }
)

REQUIRED_AGE_GROUPS = (
    "01_child",
    "02_teen",
    "03_young_adult",
    "04_adult",
    "05_middle_aged",
    "06_elderly",
    "07_cantonese",
)

BUS_KEY_NAMES = frozenset({"bus", "intended_bus", "bus_name", "audio_bus", "target_bus"})
AGE_KEY_NAMES = frozenset({"age_group", "age_pool", "voice_group"})
PROVENANCE_WAV_KEYS = frozenset({"source_wav", "source_wav_rel", "source_wav_path"})


def resolve_ogg_path(
    key: str, raw: str, repo_root: pathlib.Path, game_dir: pathlib.Path
) -> pathlib.Path | None:
    """Resolve a JSON OGG reference string to an absolute filesystem path."""
    s = raw.strip()
    if not s or not s.lower().endswith(".ogg"):
        return None
    if s.startswith("res://"):
        return game_dir / s[len("res://") :]
    if s.startswith("game/"):
        return repo_root / s
    if s.startswith("assets/"):
        if key.lower() == "source_rel":
            return repo_root / s
        return game_dir / s
    p = pathlib.Path(s)
    if p.is_absolute():
        return p
    return game_dir / s


def is_runtime_wav_ref(key: str, raw: str, repo_root: pathlib.Path, game_dir: pathlib.Path) -> bool:
    """Return True if a .wav string points into res:// or game/ (forbidden at runtime)."""
    s = raw.strip()
    if not s.lower().endswith(".wav"):
        return False
    if s.startswith("res://"):
        return True
    if s.startswith("game/"):
        return True
    if key.lower() in PROVENANCE_WAV_KEYS:
        p = pathlib.Path(s)
        if p.is_absolute():
            try:
                p.resolve().relative_to(game_dir.resolve())
                return True
            except ValueError:
                return False
        return False
    p = pathlib.Path(s)
    if p.is_absolute():
        try:
            p.resolve().relative_to(game_dir.resolve())
            return True
        except ValueError:
            return False
    return True


def audit_v10_voice_coverage(repo_root: pathlib.Path) -> dict[str, Any]:
    game_dir = repo_root / "game"
    audio_assets_dir = game_dir / "assets" / "audio"
    audio_manifests_dir = game_dir / "data" / "audio"
    v10_data_dir = game_dir / "data" / "v10"

    # 1. Disk audit under game/
    disk_oggs = sorted(p.resolve() for p in audio_assets_dir.rglob("*.ogg")) if audio_assets_dir.exists() else []
    disk_ogg_set = set(disk_oggs)
    zero_byte_oggs = [
        str(p.relative_to(repo_root)) for p in disk_oggs if p.stat().st_size == 0
    ]
    disk_wavs_in_game = sorted(
        str(p.relative_to(repo_root)) for p in game_dir.rglob("*.wav")
    ) if game_dir.exists() else []

    # 2. Gather JSON files
    audio_json_files = sorted(audio_manifests_dir.glob("*.json")) if audio_manifests_dir.exists() else []
    v10_json_files = sorted(v10_data_dir.rglob("*.json")) if v10_data_dir.exists() else []
    all_json_files = audio_json_files + v10_json_files

    parse_errors: list[dict[str, str]] = []
    broken_ogg_refs: list[dict[str, str]] = []
    runtime_wav_refs: list[dict[str, str]] = []
    invalid_buses: list[dict[str, str]] = []
    legacy_buses: list[dict[str, str]] = []

    referenced_disk_oggs: set[pathlib.Path] = set()
    ogg_ref_count = 0
    ogg_refs_by_key: collections.Counter[str] = collections.Counter()
    bus_counts: collections.Counter[str] = collections.Counter()
    age_group_counts: collections.Counter[str] = collections.Counter()
    provenance_wav_count = 0

    def walk(obj: Any, json_path: str, rel_file: str) -> None:
        nonlocal ogg_ref_count, provenance_wav_count
        if isinstance(obj, dict):
            for k, v in obj.items():
                kl = k.lower()
                child_path = f"{json_path}.{k}" if json_path else k
                if isinstance(v, str):
                    sv = v.strip()
                    if sv.lower().endswith(".ogg"):
                        ogg_ref_count += 1
                        ogg_refs_by_key[k] += 1
                        resolved = resolve_ogg_path(k, sv, repo_root, game_dir)
                        if resolved is None or not resolved.exists() or not resolved.is_file():
                            broken_ogg_refs.append(
                                {
                                    "file": rel_file,
                                    "json_path": child_path,
                                    "value": sv,
                                    "resolved": str(resolved) if resolved else "",
                                }
                            )
                        else:
                            referenced_disk_oggs.add(resolved.resolve())
                    elif sv.lower().endswith(".wav"):
                        if is_runtime_wav_ref(k, sv, repo_root, game_dir):
                            runtime_wav_refs.append(
                                {
                                    "file": rel_file,
                                    "json_path": child_path,
                                    "value": sv,
                                }
                            )
                        else:
                            provenance_wav_count += 1

                    if kl in BUS_KEY_NAMES and sv:
                        bus_counts[sv] += 1
                        if sv not in CANONICAL_BUSES:
                            entry = {
                                "file": rel_file,
                                "json_path": child_path,
                                "value": sv,
                            }
                            invalid_buses.append(entry)
                            if sv in LEGACY_BUS_ALIASES:
                                legacy_buses.append(entry)

                    if kl in AGE_KEY_NAMES and sv:
                        age_group_counts[sv] += 1
                else:
                    walk(v, child_path, rel_file)
        elif isinstance(obj, list):
            for idx, item in enumerate(obj):
                child_path = f"{json_path}[{idx}]"
                if isinstance(item, str):
                    sv = item.strip()
                    if sv.lower().endswith(".ogg"):
                        ogg_ref_count += 1
                        ogg_refs_by_key["<list_item>"] += 1
                        resolved = resolve_ogg_path("<list_item>", sv, repo_root, game_dir)
                        if resolved is None or not resolved.exists() or not resolved.is_file():
                            broken_ogg_refs.append(
                                {
                                    "file": rel_file,
                                    "json_path": child_path,
                                    "value": sv,
                                    "resolved": str(resolved) if resolved else "",
                                }
                            )
                        else:
                            referenced_disk_oggs.add(resolved.resolve())
                    elif sv.lower().endswith(".wav"):
                        if is_runtime_wav_ref("<list_item>", sv, repo_root, game_dir):
                            runtime_wav_refs.append(
                                {
                                    "file": rel_file,
                                    "json_path": child_path,
                                    "value": sv,
                                }
                            )
                else:
                    walk(item, child_path, rel_file)

    for fp in all_json_files:
        rel_file = str(fp.relative_to(repo_root))
        try:
            data = json.loads(fp.read_text(encoding="utf-8"))
        except Exception as exc:
            parse_errors.append({"file": rel_file, "error": str(exc)})
            continue
        walk(data, "", rel_file)

    missing_age_groups = [g for g in REQUIRED_AGE_GROUPS if age_group_counts.get(g, 0) == 0]
    unreferenced_disk_oggs = sorted(
        str(p.relative_to(repo_root)) for p in (disk_ogg_set - referenced_disk_oggs)
    )

    ok = (
        len(parse_errors) == 0
        and len(broken_ogg_refs) == 0
        and len(zero_byte_oggs) == 0
        and len(disk_wavs_in_game) == 0
        and len(runtime_wav_refs) == 0
        and len(invalid_buses) == 0
        and len(missing_age_groups) == 0
    )

    return {
        "ok": ok,
        "summary": {
            "audio_manifest_json_files": len(audio_json_files),
            "v10_json_files": len(v10_json_files),
            "total_json_files_scanned": len(all_json_files),
            "disk_ogg_files_in_game_audio": len(disk_oggs),
            "unique_disk_oggs_referenced": len(referenced_disk_oggs & disk_ogg_set),
            "unreferenced_disk_oggs_count": len(unreferenced_disk_oggs),
            "total_ogg_references": ogg_ref_count,
            "broken_ogg_references": len(broken_ogg_refs),
            "zero_byte_oggs": len(zero_byte_oggs),
            "raw_wav_files_in_game": len(disk_wavs_in_game),
            "runtime_wav_references": len(runtime_wav_refs),
            "provenance_wav_metadata_refs": provenance_wav_count,
            "invalid_bus_references": len(invalid_buses),
            "legacy_bus_references": len(legacy_buses),
            "age_groups_covered": len(REQUIRED_AGE_GROUPS) - len(missing_age_groups),
            "age_groups_required": len(REQUIRED_AGE_GROUPS),
            "json_parse_errors": len(parse_errors),
        },
        "bus_counts": dict(sorted(bus_counts.items())),
        "age_group_counts": {g: age_group_counts.get(g, 0) for g in REQUIRED_AGE_GROUPS},
        "extra_age_group_values": {
            k: v for k, v in sorted(age_group_counts.items()) if k not in REQUIRED_AGE_GROUPS
        },
        "ogg_refs_by_key": dict(sorted(ogg_refs_by_key.items())),
        "missing_age_groups": missing_age_groups,
        "parse_errors": parse_errors,
        "broken_ogg_refs": broken_ogg_refs,
        "zero_byte_oggs": zero_byte_oggs,
        "raw_wav_files_in_game": disk_wavs_in_game,
        "runtime_wav_refs": runtime_wav_refs,
        "invalid_buses": invalid_buses,
        "unreferenced_disk_oggs": unreferenced_disk_oggs,
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Verify v10 OGG path coverage, WAV hygiene, AUD-4 buses, and 7-group voice coverage."
    )
    parser.add_argument(
        "--root",
        type=pathlib.Path,
        default=pathlib.Path(__file__).resolve().parents[2],
        help="Repository root path (default: auto-detected from script location).",
    )
    parser.add_argument(
        "--json",
        dest="json_out",
        type=pathlib.Path,
        default=None,
        help="Optional path to write full JSON audit report.",
    )
    args = parser.parse_args()

    report = audit_v10_voice_coverage(args.root.resolve())
    s = report["summary"]

    if args.json_out is not None:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )

    status = "PASS" if report["ok"] else "FAIL"
    print(f"[v10-voice-coverage] {status}")
    print(
        f"  JSON scanned : {s['total_json_files_scanned']} "
        f"(data/audio={s['audio_manifest_json_files']}, data/v10={s['v10_json_files']}, "
        f"parse_errors={s['json_parse_errors']})"
    )
    print(
        f"  OGG coverage : {s['total_ogg_references']} refs -> "
        f"{s['broken_ogg_references']} broken | "
        f"{s['unique_disk_oggs_referenced']}/{s['disk_ogg_files_in_game_audio']} disk OGGs referenced "
        f"(zero_byte={s['zero_byte_oggs']})"
    )
    print(
        f"  WAV hygiene  : {s['raw_wav_files_in_game']} raw .wav in game/, "
        f"{s['runtime_wav_references']} runtime .wav refs "
        f"(provenance_wav_meta={s['provenance_wav_metadata_refs']})"
    )
    print(
        f"  AUD-4 buses  : {len(report['bus_counts'])} canonical buses used "
        f"({s['invalid_bus_references']} invalid, {s['legacy_bus_references']} legacy) -> "
        f"{report['bus_counts']}"
    )
    print(
        f"  Age groups   : {s['age_groups_covered']}/{s['age_groups_required']} covered -> "
        f"{report['age_group_counts']}"
    )

    if report["broken_ogg_refs"]:
        print(f"\n  BROKEN OGG REFS ({len(report['broken_ogg_refs'])}):")
        for item in report["broken_ogg_refs"][:20]:
            print(f"    - {item['file']} :: {item['json_path']} = {item['value']}")
    if report["zero_byte_oggs"]:
        print(f"\n  ZERO-BYTE OGGS ({len(report['zero_byte_oggs'])}):")
        for p in report["zero_byte_oggs"][:20]:
            print(f"    - {p}")
    if report["raw_wav_files_in_game"]:
        print(f"\n  RAW WAV FILES IN game/ ({len(report['raw_wav_files_in_game'])}):")
        for p in report["raw_wav_files_in_game"][:20]:
            print(f"    - {p}")
    if report["runtime_wav_refs"]:
        print(f"\n  RUNTIME WAV REFS ({len(report['runtime_wav_refs'])}):")
        for item in report["runtime_wav_refs"][:20]:
            print(f"    - {item['file']} :: {item['json_path']} = {item['value']}")
    if report["invalid_buses"]:
        print(f"\n  INVALID AUDIO BUSES ({len(report['invalid_buses'])}):")
        for item in report["invalid_buses"][:20]:
            print(f"    - {item['file']} :: {item['json_path']} = {item['value']}")
    if report["missing_age_groups"]:
        print(f"\n  MISSING AGE GROUPS: {report['missing_age_groups']}")
    if report["parse_errors"]:
        print(f"\n  JSON PARSE ERRORS ({len(report['parse_errors'])}):")
        for item in report["parse_errors"][:20]:
            print(f"    - {item['file']}: {item['error']}")

    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
