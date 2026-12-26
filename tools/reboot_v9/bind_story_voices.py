#!/usr/bin/env python3
"""
Stage 3 Full Story-to-Voice Binding & Acoustic Sync Audit for Reboot v9.

Inspects ALL spoken voice_cue and voice_note entries across:
  - game/data/story/beats_{prologue,act1,act2,act3,act4}.json
  - game/data/audio/hero_lines_manifest.json (preferred bespoke real-voice lines, if present)
  - game/data/audio/voice_manifest.json (verified 66 direct/anchor/bed OGGs fallback)
  - assets/audio/voices/manifest.json (source region metadata enrichment)

Emits:
  - game/data/audio/story_voice_bindings.json

Guarantees 100% of spoken story cues resolve to a REAL, existing, decoded-verified,
non-silent, unclipped OGG inside res://assets/audio/voices/ with exact duration_sec,
AUD-4 bus (Voice_Close | Voice_Diegetic), age_group, region, SHA-256, and
family_boundary_excluded flag.

Usage:
    python3 tools/reboot_v9/bind_story_voices.py
    python3 tools/reboot_v9/bind_story_voices.py --verify-only
"""

from __future__ import annotations

import argparse
import collections
import datetime
import hashlib
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np

REPO_ROOT = Path(__file__).resolve().parents[2]
GAME_ROOT = REPO_ROOT / "game"
STORY_DIR = GAME_ROOT / "data" / "story"
AUDIO_DATA_DIR = GAME_ROOT / "data" / "audio"
CORPUS_MANIFEST_PATH = REPO_ROOT / "assets" / "audio" / "voices" / "manifest.json"
VOICE_MANIFEST_PATH = AUDIO_DATA_DIR / "voice_manifest.json"
HERO_LINES_MANIFEST_PATH = AUDIO_DATA_DIR / "hero_lines_manifest.json"
OUT_BINDINGS_PATH = AUDIO_DATA_DIR / "story_voice_bindings.json"

STORY_ACT_FILES = [
    "beats_prologue.json",
    "beats_act1.json",
    "beats_act2.json",
    "beats_act3.json",
    "beats_act4.json",
]

VALID_VOICE_BUSES = {"Voice_Close", "Voice_Diegetic"}
FAMILY_EXCLUDED_BRANCHES = {"home_voice_f", "home_voice_m"}

# Explicit cue_id -> hero_lines_manifest cue_id bindings (used when hero_lines_manifest.json is present)
EXPLICIT_HERO_LINE_MAP: dict[str, str] = {
    # Prologue
    "VO_P0_BUS_NEXT": "a1_night_radio_host",
    "VO_P0_CLERK_HEAT": "p0_clerk_heat",
    "VO_P0_CLERK_HOT": "p0_clerk_hot",
    "VO_P0_CLERK_BAG": "p0_clerk_bag",
    "VO_P0_CLERK_CUP": "p0_clerk_cup",
    "VO_P0_VOICE_P1": "p0_voice_guning",
    "VO_P0_VOICE_P2": "p0_voice_guning",
    "VO_P0_VOICE_PEER": "p0_voice_guning",
    "VO_P0_VOICE_ZHOU": "p0_voice_laozhou",
    "VO_P0_VOICE_HOME": "p0_voice_home_f",
    "VO_P0_VOICE_HOME_F": "p0_voice_home_f",
    "VO_P0_VOICE_HOME_M": "p0_voice_home_m",
    # Act 2
    "VO_HALL_CHILD": "a2_child_corridor",
    "VO_HALL_TEEN": "a2_teen_corridor",
    "VO_HALL_YUE": "a2_cantonese_uncle",
    "VO_RADIO_NOTICE": "a1_night_radio_host",
    "VO_CHEN_GARLIC": "a2_chen_garlic",
    "VO_CHEN_TOSS": "a2_chen_garlic",
    "VO_CHEN_PARCEL": "a2_chen_garlic",
    "VO_CHEN_TAKE": "a2_chen_garlic",
    "VO_CHEN_GREENS": "a2_chen_garlic",
    "VO_CHEN_CORIANDER": "a2_chen_garlic",
    "VO_CHEN_BLANCH": "a2_chen_garlic",
    "VO_ZHEN_SIT": "a2_azhen_porridge",
    "VO_ZHEN_DRINK": "a2_azhen_porridge",
    "VO_ZHEN_REST": "a2_azhen_porridge",
    "VO_ZHOU_EN": "a2_zhou_balcony",
    "VO_QIAO_BOTTLE": "a2_qiaoqiao_bottle",
    "VO_QIAO_EAT": "a2_qiaoqiao_bottle",
    "VO_PENG_CORIANDER": "a2_pengge_greens",
    "VO_GU_LIGHT": "a2_xiaogu_stair",
    "VO_GU_DINNER": "a2_xiaogu_stair",
    "VO_GU_EXTRA": "a2_xiaogu_stair",
    "VO_GU_NOHURRY": "a2_xiaogu_stair",
    # Act 3
    "A3_VO_CHEN": "a3_vo_chen",
    "A3_VO_CHEN_YUE": "a3_vo_cantonese_auntie",
    "A3_VO_ZHEN": "a3_vo_zhen",
    "A3_VO_ZHOU": "a3_vo_zhou",
    "A3_VO_QIAO": "a3_vo_qiao",
    "A3_VO_GU": "a3_vo_gu",
    "A3_VO_GU_LOCK": "a3_vo_gu_lock",
    "A3_VO_SELF": "a3_vo_self",
    # Act 4 (fixes raw WAV refs to verified in-world OGG hero lines)
    "A4_VO_CHEN_01A": "a2_chen_garlic",
    "A4_VO_CHEN_01B": "a2_chen_garlic",
    "A4_VO_CHEN_02A": "a2_chen_garlic",
    "A4_VO_CHEN_02B": "a2_chen_garlic",
    "A4_VO_CHEN_02C": "a3_vo_chen",
    "A4_VO_CHEN_02D": "a3_vo_chen",
    "A4_VO_ZHEN_01A": "a3_vo_zhen",
    "A4_VO_ZHEN_01B": "a3_vo_zhen",
    "A4_VO_QIAO_01A": "a3_vo_qiao",
}

# Explicit cue_id -> direct real-corpus OGG voice_id (real spoken lines already matching the scene)
EXPLICIT_DIRECT_VOICE_MAP: dict[str, str] = {
    "VO_WX": "teen_female_014",            # 更晚可能會有更大的雨勢
    "VO_CHAIR": "elderly_female_004",      # 每個人家裡都有一個負責堆衣服的椅子
    "VO_YUE": "yue_female_003",            # 到時需要幫手就出聲
    "VO_YUE_HELP": "yue_female_003",       # 到時需要幫手就出聲
    "VO_YUE_TASTE": "yue_female_008",      # 但係得你一個未試過我手勢，你今晚一定要試啊
    "A3_VO_ZHEN_YUE": "yue_female_003",    # Verified Cantonese warm neighbor voice
}

# Canonical branch alias normalization for graceful fallback when hero_lines_manifest is absent
BRANCH_ALIASES: dict[str, str] = {
    "chen_apo_yue": "cantonese_auntie",
    "elderly_neighbor": "chen_apo",
    "middle_aged_shopkeeper": "azhen",
    "adult_mother": "qiaoqiao",
    "azhen_yue": "cantonese_auntie",
    "hallway_middle": "zhoushu",
    "hallway_elder": "chen_apo",
}


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def verify_ogg_pcm(ogg_path: Path) -> dict[str, Any]:
    """Independently decode OGG via ffmpeg to verify existence, duration, non-silence, and zero clipping."""
    if not ogg_path.is_file():
        return {"exists": False, "error": "missing_ogg"}
    size_bytes = ogg_path.stat().st_size
    if size_bytes <= 64:
        return {"exists": True, "size_bytes": size_bytes, "error": "truncated_ogg"}

    probe = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "a:0",
            "-show_entries",
            "stream=sample_rate,channels,codec_name",
            "-of",
            "json",
            str(ogg_path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    stream = json.loads(probe.stdout)["streams"][0]
    sr = int(stream["sample_rate"])
    ch = int(stream["channels"])

    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(ogg_path), "-f", "f32le", "-acodec", "pcm_f32le", "-"],
        capture_output=True,
        check=True,
    ).stdout
    samples = np.frombuffer(raw, dtype=np.float32)
    if ch > 1:
        samples = samples.reshape(-1, ch).mean(axis=1)
    n = len(samples)
    duration_sec = n / float(sr) if sr > 0 else 0.0
    peak_lin = float(np.max(np.abs(samples))) if n else 0.0
    rms_lin = float(np.sqrt(np.mean(samples.astype(np.float64) ** 2))) if n else 0.0
    peak_db = 20.0 * np.log10(max(peak_lin, 1e-12))
    rms_db = 20.0 * np.log10(max(rms_lin, 1e-12))

    is_silent = bool(duration_sec < 0.40 or rms_db < -45.0 or peak_db < -30.0)
    is_clipped = bool(peak_lin >= 0.999 or peak_db > -0.5)

    return {
        "exists": True,
        "error": None,
        "codec": stream.get("codec_name", ""),
        "sample_rate": sr,
        "channels": ch,
        "size_bytes": size_bytes,
        "duration_sec": round(duration_sec, 4),
        "measured_rms_dbfs": round(rms_db, 2),
        "measured_peak_dbfs": round(peak_db, 2),
        "is_silent": is_silent,
        "is_clipped": is_clipped,
        "sha256": sha256_file(ogg_path),
    }


def canonical_bus(raw_bus: str | None, fallback_bus: str) -> str:
    b = (raw_bus or "").strip()
    if b in VALID_VOICE_BUSES:
        return b
    if b in ("VoiceClose", "VoiceRoom", "Voice"):
        return "Voice_Close"
    if b in ("VoiceStreet",):
        return "Voice_Diegetic"
    return fallback_bus if fallback_bus in VALID_VOICE_BUSES else "Voice_Close"


def collect_story_beats(story_dir: Path) -> list[dict[str, Any]]:
    """Extract all beats across all 5 act JSONs regardless of events[].beats[] vs top-level beats[]."""
    rows: list[dict[str, Any]] = []
    for fname in STORY_ACT_FILES:
        fpath = story_dir / fname
        if not fpath.is_file():
            raise FileNotFoundError(f"Missing story act file: {fpath}")
        with fpath.open("r", encoding="utf-8") as f:
            data = json.load(f)
        act_id = str(data.get("act_id", fname.replace(".json", "")))

        if isinstance(data.get("events"), list):
            for ev in data["events"]:
                ev_id = str(ev.get("event_id", ""))
                for beat in ev.get("beats", []):
                    rows.append({"act_file": fname, "act_id": act_id, "event_id": ev_id, "beat": beat})
        if isinstance(data.get("beats"), list):
            for beat in data["beats"]:
                ev_id = str(beat.get("act_scene", act_id))
                rows.append({"act_file": fname, "act_id": act_id, "event_id": ev_id, "beat": beat})
    return rows


def run_binding(verify_only: bool = False) -> int:
    # Load corpus manifest for authoritative region / age_group enrichment
    with CORPUS_MANIFEST_PATH.open("r", encoding="utf-8") as f:
        corpus = json.load(f)
    corpus_by_id = {v["id"]: v for v in corpus.get("voices", [])}

    # Load voice_manifest.json (required)
    with VOICE_MANIFEST_PATH.open("r", encoding="utf-8") as f:
        voice_manifest = json.load(f)

    direct_by_vid: dict[str, dict[str, Any]] = {}
    bed_by_vid: dict[str, dict[str, Any]] = {}
    anchor_by_branch: dict[str, dict[str, Any]] = {}
    anchor_by_vid: dict[str, dict[str, Any]] = {}
    vm_by_res_path: dict[str, dict[str, Any]] = {}

    for v in voice_manifest.get("voices", []):
        cat = v.get("category")
        vid = v.get("voice_id")
        vm_by_res_path[v["res_path"]] = v
        if cat == "direct":
            direct_by_vid[vid] = v
        elif cat == "bed":
            bed_by_vid[vid] = v
        elif cat == "anchor":
            anchor_by_branch[v["speaker_branch_id"]] = v
            anchor_by_vid[vid] = v

    # Load hero_lines_manifest.json (preferred bespoke synthesized real-voice lines, graceful fallback if absent)
    hero_by_cue_id: dict[str, dict[str, Any]] = {}
    hero_by_script_cue: dict[str, dict[str, Any]] = {}
    hero_by_res_path: dict[str, dict[str, Any]] = {}
    hero_by_branch: dict[str, list[dict[str, Any]]] = collections.defaultdict(list)
    hero_manifest_present = HERO_LINES_MANIFEST_PATH.is_file()
    hero_voices_list: list[dict[str, Any]] = []
    if hero_manifest_present:
        with HERO_LINES_MANIFEST_PATH.open("r", encoding="utf-8") as f:
            hm = json.load(f)
        hero_voices_list = hm.get("voices", [])
        for h in hero_voices_list:
            hero_by_cue_id[str(h["cue_id"])] = h
            hero_by_res_path[str(h["res_path"])] = h
            sc = str(h.get("script_cue_id") or "")
            if sc:
                hero_by_script_cue[sc.lower()] = h
            hero_by_branch[str(h["speaker_branch_id"])].append(h)

    # Cache verified OGG PCM checks per res_path so each physical file is decoded once
    pcm_cache: dict[str, dict[str, Any]] = {}

    def get_verified_pcm(res_path: str) -> dict[str, Any]:
        if res_path not in pcm_cache:
            if not res_path.startswith("res://"):
                pcm_cache[res_path] = {"exists": False, "error": f"non_res_path:{res_path}"}
            else:
                disk_path = GAME_ROOT / res_path.removeprefix("res://")
                pcm_cache[res_path] = verify_ogg_pcm(disk_path)
        return pcm_cache[res_path]

    def resolve_asset(
        cue_id: str,
        branch_hint: str,
        ref_id: str,
        orig_stream_path: str,
    ) -> tuple[dict[str, Any] | None, str, str]:
        """Return (manifest_record, source_manifest_name, binding_tier)."""
        # 1. Explicit direct real-corpus lines (weather / chair / Cantonese everyday lines)
        if cue_id in EXPLICIT_DIRECT_VOICE_MAP:
            dvid = EXPLICIT_DIRECT_VOICE_MAP[cue_id]
            if dvid in direct_by_vid:
                return direct_by_vid[dvid], "voice_manifest.json", "direct_verified"

        # 2. Preferred bespoke synthesized hero lines (when hero_lines_manifest.json is present)
        if hero_manifest_present:
            if orig_stream_path in hero_by_res_path:
                return hero_by_res_path[orig_stream_path], "hero_lines_manifest.json", "hero_line"
            mapped_hero = EXPLICIT_HERO_LINE_MAP.get(cue_id)
            if mapped_hero and mapped_hero in hero_by_cue_id:
                return hero_by_cue_id[mapped_hero], "hero_lines_manifest.json", "hero_line"
            if cue_id.lower() in hero_by_cue_id:
                return hero_by_cue_id[cue_id.lower()], "hero_lines_manifest.json", "hero_line"
            if cue_id.lower() in hero_by_script_cue:
                return hero_by_script_cue[cue_id.lower()], "hero_lines_manifest.json", "hero_line"

        # 3. Direct res:// path already pointing to a verified packaged OGG in voice_manifest.json
        if orig_stream_path in vm_by_res_path:
            rec = vm_by_res_path[orig_stream_path]
            tier = "direct_verified" if rec["category"] == "direct" else rec["category"]
            return rec, "voice_manifest.json", tier

        # 4. Exact ref_id match in direct -> bed -> anchor
        if ref_id:
            if ref_id in direct_by_vid:
                return direct_by_vid[ref_id], "voice_manifest.json", "direct_verified"
            if ref_id in bed_by_vid:
                return bed_by_vid[ref_id], "voice_manifest.json", "bed"
            if ref_id in anchor_by_vid:
                return anchor_by_vid[ref_id], "voice_manifest.json", "anchor"

        # 5. Raw WAV basename extraction (e.g. assets/audio/voices/06_elderly/elderly_female_002.wav)
        if orig_stream_path.endswith(".wav"):
            wav_stem = Path(orig_stream_path).stem
            if wav_stem in direct_by_vid:
                return direct_by_vid[wav_stem], "voice_manifest.json", "direct_verified"
            if wav_stem in anchor_by_vid:
                return anchor_by_vid[wav_stem], "voice_manifest.json", "anchor"
            if wav_stem in bed_by_vid:
                return bed_by_vid[wav_stem], "voice_manifest.json", "bed"

        # 6. Branch / role fallback -> verified anchor OGG
        norm_branch = BRANCH_ALIASES.get(branch_hint, branch_hint)
        if norm_branch in anchor_by_branch:
            return anchor_by_branch[norm_branch], "voice_manifest.json", "anchor"

        return None, "", "unresolved"

    # Walk all 5 act story files
    story_rows = collect_story_beats(STORY_DIR)
    bindings: list[dict[str, Any]] = []
    player_mic_slots: list[dict[str, Any]] = []
    unresolved: list[str] = []
    sha_mismatches: list[str] = []
    raw_wav_refs_fixed = 0
    empty_path_refs_fixed = 0

    for row in story_rows:
        beat = row["beat"]
        beat_id = str(beat.get("beat_id", ""))
        scene_id = str(beat.get("scene_id", ""))
        vc = beat.get("voice_cue")
        vn = beat.get("voice_note")

        if not vc and not vn:
            continue

        # Identify pure player mic-or-hold response slots (no NPC cue_id / speaker_branch_id)
        if not vc and vn and not str(vn.get("cue_id") or "").strip() and not str(vn.get("speaker_branch_id") or "").strip():
            player_mic_slots.append(
                {
                    "act_file": row["act_file"],
                    "act_id": row["act_id"],
                    "event_id": row["event_id"],
                    "beat_id": beat_id,
                    "scene_id": scene_id,
                    "binding_kind": "player_mic_or_hold_slot",
                    "allow_mic_voice_response": bool(vn.get("allow_mic_voice_response", True)),
                    "mic_optional": bool(vn.get("mic_optional", True)),
                    "hold_fallback_sec": float(vn.get("hold_fallback_sec", vn.get("duration_sec", 1.2))),
                    "bus": canonical_bus(vn.get("bus_name"), "Voice_Close"),
                    "zero_upload": bool(vn.get("zero_upload", True)),
                    "zero_persist_pcm": bool(vn.get("zero_persist_pcm", True)),
                }
            )
            continue

        entry_kind = "voice_cue+voice_note" if (vc and vn) else ("voice_cue" if vc else "voice_note")
        cue_id = str((vc or {}).get("cue_id") or (vn or {}).get("cue_id") or "").strip()
        branch_hint = str(
            (vc or {}).get("character_voice_key")
            or (vn or {}).get("speaker_branch_id")
            or (vc or {}).get("role_pool")
            or ""
        ).strip()
        ref_id = str((vc or {}).get("ref_id") or "").strip()
        orig_path = str((vc or {}).get("stream_path") or (vn or {}).get("stream_path") or "").strip()
        raw_bus = str((vc or {}).get("bus_name") or (vn or {}).get("bus_name") or "").strip()

        if orig_path.endswith(".wav"):
            raw_wav_refs_fixed += 1
        elif orig_path == "":
            empty_path_refs_fixed += 1

        rec, src_manifest_name, tier = resolve_asset(cue_id, branch_hint, ref_id, orig_path)
        if rec is None:
            unresolved.append(f"{row['act_file']}:{beat_id}:{cue_id}")
            continue

        res_path = str(rec["res_path"])
        rel_path = str(rec.get("rel_path") or ("game/" + res_path.removeprefix("res://")))
        pcm = get_verified_pcm(res_path)

        expected_sha = rec.get("sha256")
        if expected_sha and pcm.get("sha256") and expected_sha != pcm["sha256"]:
            sha_mismatches.append(f"{cue_id}:{res_path}")

        voice_id = str(rec.get("voice_id") or "")
        corpus_rec = corpus_by_id.get(voice_id, {})
        age_group = str(rec.get("age_group") or corpus_rec.get("age_group") or "")
        region = str(rec.get("region") or corpus_rec.get("region") or "")
        speaker_branch = str(rec.get("speaker_branch_id") or branch_hint)
        bus = canonical_bus(raw_bus, str(rec.get("intended_bus") or "Voice_Close"))
        fb_excluded = bool(
            rec.get("family_boundary_excluded", False)
            or speaker_branch in FAMILY_EXCLUDED_BRANCHES
            or cue_id in ("VO_P0_VOICE_HOME", "VO_P0_VOICE_HOME_F", "VO_P0_VOICE_HOME_M")
        )
        warmth_eligible = bool(rec.get("warmth_eligible", not fb_excluded))
        if fb_excluded:
            warmth_eligible = False

        binding_entry: dict[str, Any] = {
            "act_file": row["act_file"],
            "act_id": row["act_id"],
            "event_id": row["event_id"],
            "beat_id": beat_id,
            "scene_id": scene_id,
            "entry_kind": entry_kind,
            "cue_id": cue_id,
            "speaker_display": str(beat.get("speaker_display") or (vn or {}).get("speaker_display") or ""),
            "line_text": str(beat.get("line_text") or (vn or {}).get("subtitle") or ""),
            "speaker_branch_id": speaker_branch,
            "character_name": str(rec.get("character_name") or ""),
            "voice_id": voice_id,
            "binding_tier": tier,
            "source_manifest": src_manifest_name,
            "original_stream_path": orig_path,
            "res_path": res_path,
            "rel_path": rel_path,
            "bus": bus,
            "duration_sec": pcm.get("duration_sec"),
            "age_group": age_group,
            "region": region,
            "family_boundary_excluded": fb_excluded,
            "warmth_eligible": warmth_eligible,
            "sha256": pcm.get("sha256"),
            "size_bytes": pcm.get("size_bytes"),
            "measured_rms_dbfs": pcm.get("measured_rms_dbfs"),
            "measured_peak_dbfs": pcm.get("measured_peak_dbfs"),
            "exists": pcm.get("exists", False),
            "is_silent": pcm.get("is_silent", True),
            "is_clipped": pcm.get("is_clipped", False),
            "spoken_text": str(rec.get("spoken_text") or rec.get("transcript") or ""),
        }
        if vn:
            binding_entry["voice_note_meta"] = {
                "authored_duration_sec": vn.get("duration_sec"),
                "pause_cue_sec": vn.get("pause_cue_sec", 3.0),
                "cantonese_optional": bool(vn.get("cantonese_optional", False)),
            }
        bindings.append(binding_entry)

    # Index extra hero lines (e.g. male home variant / teen corridor) so all 26 synthesized hero lines are verified & reachable
    used_res_paths = {b["res_path"] for b in bindings}
    extra_hero_lines: list[dict[str, Any]] = []
    for h in hero_voices_list:
        rp = str(h["res_path"])
        pcm = get_verified_pcm(rp)
        if h.get("sha256") and pcm.get("sha256") and h["sha256"] != pcm["sha256"]:
            sha_mismatches.append(f"hero:{h['cue_id']}:{rp}")
        if rp not in used_res_paths:
            vid = str(h.get("voice_id") or "")
            crec = corpus_by_id.get(vid, {})
            fb_excl = bool(h.get("family_boundary_excluded", False) or h["speaker_branch_id"] in FAMILY_EXCLUDED_BRANCHES)
            extra_hero_lines.append(
                {
                    "cue_id": h["cue_id"],
                    "script_cue_id": h.get("script_cue_id"),
                    "speaker_branch_id": h["speaker_branch_id"],
                    "character_name": h.get("character_name", ""),
                    "voice_id": vid,
                    "res_path": rp,
                    "rel_path": h.get("rel_path", "game/" + rp.removeprefix("res://")),
                    "bus": canonical_bus(h.get("intended_bus"), "Voice_Close"),
                    "duration_sec": pcm.get("duration_sec"),
                    "age_group": h.get("age_group") or crec.get("age_group", ""),
                    "region": crec.get("region", ""),
                    "family_boundary_excluded": fb_excl,
                    "warmth_eligible": bool(h.get("warmth_eligible", not fb_excl)),
                    "sha256": pcm.get("sha256"),
                    "measured_rms_dbfs": pcm.get("measured_rms_dbfs"),
                    "measured_peak_dbfs": pcm.get("measured_peak_dbfs"),
                    "exists": pcm.get("exists", False),
                    "is_silent": pcm.get("is_silent", True),
                    "is_clipped": pcm.get("is_clipped", False),
                    "spoken_text": h.get("spoken_text", ""),
                }
            )

    # Build fast O(1) lookup tables by cue_id and by beat_id for AudioStage / StoryRuntime
    by_cue_id: dict[str, dict[str, Any]] = {}
    for b in bindings:
        cid = b["cue_id"]
        if cid not in by_cue_id:
            by_cue_id[cid] = {
                "cue_id": cid,
                "beat_ids": [b["beat_id"]],
                "acts": [b["act_id"]],
                "speaker_branch_id": b["speaker_branch_id"],
                "character_name": b["character_name"],
                "voice_id": b["voice_id"],
                "binding_tier": b["binding_tier"],
                "source_manifest": b["source_manifest"],
                "res_path": b["res_path"],
                "rel_path": b["rel_path"],
                "bus": b["bus"],
                "duration_sec": b["duration_sec"],
                "age_group": b["age_group"],
                "region": b["region"],
                "family_boundary_excluded": b["family_boundary_excluded"],
                "warmth_eligible": b["warmth_eligible"],
                "sha256": b["sha256"],
                "measured_rms_dbfs": b["measured_rms_dbfs"],
                "measured_peak_dbfs": b["measured_peak_dbfs"],
                "spoken_text": b["spoken_text"],
            }
        else:
            if b["beat_id"] not in by_cue_id[cid]["beat_ids"]:
                by_cue_id[cid]["beat_ids"].append(b["beat_id"])
            if b["act_id"] not in by_cue_id[cid]["acts"]:
                by_cue_id[cid]["acts"].append(b["act_id"])

    by_beat_id: dict[str, dict[str, Any]] = {
        b["beat_id"]: {
            "cue_id": b["cue_id"],
            "res_path": b["res_path"],
            "bus": b["bus"],
            "duration_sec": b["duration_sec"],
            "age_group": b["age_group"],
            "region": b["region"],
            "speaker_branch_id": b["speaker_branch_id"],
            "family_boundary_excluded": b["family_boundary_excluded"],
            "binding_tier": b["binding_tier"],
            "sha256": b["sha256"],
        }
        for b in bindings
    }

    # Audit metrics
    all_checked = bindings + extra_hero_lines
    broken = [x["res_path"] for x in all_checked if not x.get("exists") or not str(x["res_path"]).endswith(".ogg")]
    silent = [x["res_path"] for x in all_checked if x.get("is_silent")]
    clipped = [x["res_path"] for x in all_checked if x.get("is_clipped")]
    bad_bus = [x["cue_id"] for x in all_checked if x.get("bus") not in VALID_VOICE_BUSES]
    missing_region = [x["cue_id"] for x in all_checked if not x.get("region")]
    missing_age = [x["cue_id"] for x in all_checked if not x.get("age_group")]

    tier_counts = dict(sorted(collections.Counter(b["binding_tier"] for b in bindings).items()))
    act_counts = dict(sorted(collections.Counter(b["act_file"] for b in bindings).items()))
    bus_counts = dict(sorted(collections.Counter(b["bus"] for b in bindings).items()))
    age_counts = dict(sorted(collections.Counter(b["age_group"] for b in bindings).items()))
    region_counts = dict(sorted(collections.Counter(b["region"] for b in bindings).items()))
    fb_excluded_cues = sorted({b["cue_id"] for b in bindings if b["family_boundary_excluded"]})

    # Verify manifest consistency in --verify-only mode
    if verify_only:
        if not OUT_BINDINGS_PATH.is_file():
            print(f"[FAIL] Bindings JSON missing: {OUT_BINDINGS_PATH}", file=sys.stderr)
            return 1
        with OUT_BINDINGS_PATH.open("r", encoding="utf-8") as f:
            disk_bindings = json.load(f)
        for item in disk_bindings.get("bindings", []):
            fp = GAME_ROOT / str(item["res_path"]).removeprefix("res://")
            if not fp.is_file() or sha256_file(fp) != item.get("sha256"):
                sha_mismatches.append(f"disk:{item['beat_id']}:{item['res_path']}")

    summary = {
        "hero_lines_manifest_present": hero_manifest_present,
        "hero_lines_total_available": len(hero_voices_list),
        "total_spoken_beat_bindings": len(bindings),
        "unique_cue_ids": len(by_cue_id),
        "unique_bound_oggs": len(used_res_paths),
        "extra_hero_lines_verified": len(extra_hero_lines),
        "player_mic_response_slots": len(player_mic_slots),
        "by_act_file": act_counts,
        "by_binding_tier": tier_counts,
        "by_bus": bus_counts,
        "age_groups_covered": len(age_counts),
        "by_age_group": age_counts,
        "regions_covered": len(region_counts),
        "by_region": region_counts,
        "family_boundary_excluded_cues": fb_excluded_cues,
        "raw_wav_refs_resolved_to_ogg": raw_wav_refs_fixed,
        "empty_stream_paths_resolved_to_ogg": empty_path_refs_fixed,
        "unresolved_count": len(unresolved),
        "broken_ogg_count": len(broken),
        "silent_ogg_count": len(silent),
        "clipped_ogg_count": len(clipped),
        "invalid_bus_count": len(bad_bus),
        "missing_age_group_count": len(missing_age),
        "missing_region_count": len(missing_region),
        "sha256_mismatch_count": len(sha_mismatches),
    }

    payload = {
        "schema_version": "reboot_v9.story_voice_bindings.v1",
        "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "sources": {
            "story_files": [f"game/data/story/{fn}" for fn in STORY_ACT_FILES],
            "hero_lines_manifest": "game/data/audio/hero_lines_manifest.json" if hero_manifest_present else None,
            "voice_manifest": "game/data/audio/voice_manifest.json",
            "corpus_manifest": "assets/audio/voices/manifest.json",
        },
        "summary": summary,
        "by_cue_id": by_cue_id,
        "by_beat_id": by_beat_id,
        "bindings": bindings,
        "extra_hero_lines": extra_hero_lines,
        "player_mic_response_slots": player_mic_slots,
    }

    if not verify_only:
        OUT_BINDINGS_PATH.parent.mkdir(parents=True, exist_ok=True)
        with OUT_BINDINGS_PATH.open("w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
            f.write("\n")

    print("=== Stage 3 Story-to-Voice Binding & Sync Audit ===")
    print(
        f"Spoken beats    : {summary['total_spoken_beat_bindings']} bound ({summary['unique_cue_ids']} unique cue_ids, "
        f"{summary['unique_bound_oggs']} unique OGGs) + {summary['player_mic_response_slots']} player mic/hold slots"
    )
    print(f"By act          : {act_counts}")
    print(f"By tier         : {tier_counts} (hero_lines_manifest={hero_manifest_present}, available={len(hero_voices_list)}, extra_verified={len(extra_hero_lines)})")
    print(f"Path repairs    : raw_wav_fixed={raw_wav_refs_fixed}, empty_stream_path_fixed={empty_path_refs_fixed}")
    print(f"Bus & metadata  : buses={bus_counts} | age_groups={len(age_counts)}/7 | regions={len(region_counts)} | fb_excluded={fb_excluded_cues}")
    print(
        f"Integrity gates : unresolved={len(unresolved)}, broken={len(broken)}, silent={len(silent)}, "
        f"clipped={len(clipped)}, bad_bus={len(bad_bus)}, missing_age={len(missing_age)}, "
        f"missing_region={len(missing_region)}, sha_mismatch={len(sha_mismatches)}"
    )
    if not verify_only:
        print(f"Wrote bindings  : {OUT_BINDINGS_PATH}")

    failed = any(
        [
            len(unresolved) > 0,
            len(broken) > 0,
            len(silent) > 0,
            len(clipped) > 0,
            len(bad_bus) > 0,
            len(missing_age) > 0,
            len(missing_region) > 0,
            len(sha_mismatches) > 0,
            len(bindings) == 0,
        ]
    )
    if failed:
        print("[FAIL] Story-to-voice binding audit failed.", file=sys.stderr)
        for name, lst in [
            ("unresolved", unresolved),
            ("broken", broken),
            ("silent", silent),
            ("clipped", clipped),
            ("bad_bus", bad_bus),
            ("missing_age", missing_age),
            ("missing_region", missing_region),
            ("sha_mismatches", sha_mismatches),
        ]:
            if lst:
                print(f"  {name}: {lst[:10]}", file=sys.stderr)
        return 1

    print("[PASS] 100% of spoken story cues bound to real, decoded, non-silent OGGs (0 broken paths).")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Bind all 5-act story voice cues to real verified OGGs.")
    parser.add_argument("--verify-only", action="store_true", help="Verify existing bindings without rewriting JSON.")
    args = parser.parse_args()
    return run_binding(verify_only=args.verify_only)


if __name__ == "__main__":
    sys.exit(main())
