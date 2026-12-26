#!/usr/bin/env python3
"""
Stage 2 Real-Voice & Soundscape OGG Packager + SHA-256 Binder for Reboot v9.

Packages:
  1) 14 unique hero voice anchors -> game/assets/audio/voices/anchors/<branch_id>.ogg (-18 LUFS)
  2) 35 unique multi-age diegetic ambient voice beds (5 per 01_child..07_cantonese, 5 per scene)
     -> game/assets/audio/voices/beds/<age_group>/<voice_id>.ogg (-24 LUFS + per-scene LPF)
  3) 17 curated direct-play warm moments -> game/assets/audio/voices/direct/<voice_id>.ogg (-18 LUFS)
  4) 3 verified CC0 ambient loops (seamlessly crossfaded via loop_audio.py)
     -> game/assets/audio/ambient/*.ogg
  5) 3 verified CC0 tactile Foley SFX -> game/assets/audio/sfx/*.ogg
  6) Canonical runtime manifest with verified SHA-256, res:// paths, and post-encode decoded
     acoustic measurements -> game/data/audio/voice_manifest.json

Usage:
    python3 tools/reboot_v9/package_stage2_audio.py
    python3 tools/reboot_v9/package_stage2_audio.py --verify-only
"""

from __future__ import annotations

import argparse
import collections
import concurrent.futures
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np

REPO_ROOT = Path(__file__).resolve().parents[2]
VOICES_ROOT = REPO_ROOT / "assets" / "audio" / "voices"
AMBIENT_SRC_ROOT = REPO_ROOT / "assets" / "audio" / "ambient"
CAST_INDEX_PATH = REPO_ROOT / "docs" / "reboot_v9" / "audio" / "voice_cast_index.json"
LOOP_AUDIO_SCRIPT = REPO_ROOT / ".agents" / "skills" / "asset-gen" / "scripts" / "loop_audio.py"

GAME_ROOT = REPO_ROOT / "game"
GAME_AUDIO_ROOT = GAME_ROOT / "assets" / "audio"
OUT_VOICES_ROOT = GAME_AUDIO_ROOT / "voices"
OUT_AMBIENT_ROOT = GAME_AUDIO_ROOT / "ambient"
OUT_SFX_ROOT = GAME_AUDIO_ROOT / "sfx"
OUT_MANIFEST_PATH = GAME_ROOT / "data" / "audio" / "voice_manifest.json"

# ---------------------------------------------------------------------------
# Exact locked production contract from docs/reboot_v9/audio/04_full_voice_production_sheet.md
# ---------------------------------------------------------------------------
HERO_ANCHORS: list[dict[str, Any]] = [
    {
        "speaker_branch_id": "chen_apo",
        "character_name": "陈阿婆（约72岁）",
        "voice_id": "elderly_female_002",
        "intended_bus": "Voice_Close",
        "scene_id": "balcony",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "慢半拍、句尾留人等接话；不把关心说成道理；不卖苍老。",
    },
    {
        "speaker_branch_id": "azhen",
        "character_name": "热粥铺阿珍（约45岁）",
        "voice_id": "middle_female_020",
        "intended_bus": "Voice_Close",
        "scene_id": "awning",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "灶台边的利落和熟客感；先给热饭，再给一句短话；不端庄朗读。",
    },
    {
        "speaker_branch_id": "zhoushu",
        "character_name": "隔壁周叔（约58岁）",
        "voice_id": "middle_male_038",
        "intended_bus": "Voice_Close",
        "scene_id": "hallway",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "清朗、简短、就事论事；不用父辈权威压人，不絮叨。",
    },
    {
        "speaker_branch_id": "xiaogu",
        "character_name": "同学小顾（约26岁）",
        "voice_id": "adult_male_027",
        "intended_bus": "Voice_Close",
        "scene_id": "prologue_bus",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "同龄朋友的试探和停顿；不扮演导师，不说我懂你。",
    },
    {
        "speaker_branch_id": "qiaoqiao",
        "character_name": "新手妈妈乔乔（约31岁）",
        "voice_id": "adult_female_008",
        "intended_bus": "Voice_Close",
        "scene_id": "convenience_store",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "疲惫但把事情说清楚；不苦情、不伟大母亲腔；允许轻微喘息。",
    },
    {
        "speaker_branch_id": "pengge",
        "character_name": "陪诊彭哥（约36岁）",
        "voice_id": "adult_male_011",
        "intended_bus": "Voice_Close",
        "scene_id": "breakfast_street",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "低声、事务感、可靠；不把自己说成救人英雄，不用命令句。",
    },
    {
        "speaker_branch_id": "convenience_clerk",
        "character_name": "便利店员（约22岁）",
        "voice_id": "young_male_008",
        "intended_bus": "Voice_Close",
        "scene_id": "convenience_store",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "收银台后的快速低声，利落但不机械；不假热情、不播报。",
    },
    {
        "speaker_branch_id": "night_radio_host",
        "character_name": "深夜电台主持",
        "voice_id": "adult_male_016",
        "intended_bus": "Voice_Diegetic",
        "scene_id": "balcony",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "有播音节奏但像导播间随口说；不字正腔圆，不压成深夜鸡汤。",
    },
    {
        "speaker_branch_id": "cantonese_auntie",
        "character_name": "粤语街坊长辈—阿婆",
        "voice_id": "yue_female_005",
        "intended_bus": "Voice_Close",
        "scene_id": "awning",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "自然粤语句法；慢而不拖；不把粤语做成异域音效。",
    },
    {
        "speaker_branch_id": "cantonese_uncle",
        "character_name": "粤语街坊长辈—阿叔",
        "voice_id": "yue_male_004",
        "intended_bus": "Voice_Close",
        "scene_id": "breakfast_street",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "低沉、街坊、短句；句尾收得住；不抢玩家台词。",
    },
    {
        "speaker_branch_id": "child_corridor",
        "character_name": "儿童楼道回声",
        "voice_id": "child_male_004",
        "intended_bus": "Voice_Diegetic",
        "scene_id": "hallway",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "远处楼道短句、不卖萌、不尖叫；不承担关键信息。",
    },
    {
        "speaker_branch_id": "teen_corridor",
        "character_name": "少年楼道回声",
        "voice_id": "teen_male_068",
        "intended_bus": "Voice_Diegetic",
        "scene_id": "hallway",
        "warmth_eligible": True,
        "family_boundary_excluded": False,
        "delivery_note": "轻快但压低音量；像隔门或隔层说话，不念作文。",
    },
    {
        "speaker_branch_id": "home_voice_f",
        "character_name": "家里克制语音—女声",
        "voice_id": "middle_female_013",
        "intended_bus": "Voice_Close",
        "scene_id": "balcony",
        "warmth_eligible": False,
        "family_boundary_excluded": True,
        "delivery_note": "只传达事实和边界；family_boundary_locked==true 时严禁作为 Act III/IV 暖源或劝和。",
    },
    {
        "speaker_branch_id": "home_voice_m",
        "character_name": "家里克制语音—男声",
        "voice_id": "middle_male_036",
        "intended_bus": "Voice_Close",
        "scene_id": "balcony",
        "warmth_eligible": False,
        "family_boundary_excluded": True,
        "delivery_note": "一句话交代完；family_boundary_locked==true 时严禁作为 Act III/IV 暖源或劝和。",
    },
]

# Scene acoustic LPF presets from 04_full_voice_production_sheet.md §2.3
SCENE_LPF_HZ: dict[str, int] = {
    "prologue_bus": 1400,
    "convenience_store": 3200,
    "hallway": 1450,
    "balcony": 1100,
    "awning": 2400,
    "breakfast_street": 4800,
    "morning": 2800,
}

# Exact 35 multi-age diegetic ambient beds (5 per folder 01_child..07_cantonese, 5 per scene)
DIEGETIC_BEDS: list[tuple[str, str]] = [
    # 01_child (5)
    ("child_female_001", "convenience_store"),
    ("child_female_002", "hallway"),
    ("child_male_001", "balcony"),
    ("child_male_002", "awning"),
    ("child_male_003", "breakfast_street"),
    # 02_teen (5)
    ("teen_female_015", "hallway"),
    ("teen_female_022", "balcony"),
    ("teen_female_024", "awning"),
    ("teen_male_054", "breakfast_street"),
    ("teen_male_058", "morning"),
    # 03_young_adult (5)
    ("young_female_025", "prologue_bus"),
    ("young_female_140", "balcony"),
    ("young_male_037", "awning"),
    ("young_male_047", "breakfast_street"),
    ("young_male_056", "morning"),
    # 04_adult (5)
    ("adult_female_009", "prologue_bus"),
    ("adult_female_033", "convenience_store"),
    ("adult_male_002", "awning"),
    ("adult_male_009", "breakfast_street"),
    ("adult_male_028", "morning"),
    # 05_middle_aged (5)
    ("middle_female_004", "prologue_bus"),
    ("middle_female_022", "convenience_store"),
    ("middle_male_004", "hallway"),
    ("middle_male_009", "breakfast_street"),
    ("middle_male_037", "morning"),
    # 06_elderly (5)
    ("elderly_female_001", "prologue_bus"),
    ("elderly_female_005", "convenience_store"),
    ("elderly_female_006", "hallway"),
    ("elderly_male_001", "balcony"),
    ("elderly_male_003", "morning"),
    # 07_cantonese (5)
    ("yue_female_004", "prologue_bus"),
    ("yue_female_007", "convenience_store"),
    ("yue_male_005", "hallway"),
    ("yue_male_013", "balcony"),
    ("yue_male_015", "awning"),
]

# Verified CC0 ambient loops & tactile Foley SFX (from art-lead KEEP list; zero slapstick / zero rain_forecast)
AMBIENT_LOOP_FILES: list[dict[str, Any]] = [
    {
        "asset_id": "amb_rain_night",
        "filename": "rain_night_loop.ogg",
        "intended_bus": "Ambience",
        "loop_length_sec": 7.2,
        "xfade_sec": 0.6,
        "scene_fit": ["prologue_bus", "convenience_store", "balcony"],
    },
    {
        "asset_id": "amb_room_warm",
        "filename": "room_warm_loop.ogg",
        "intended_bus": "Ambience",
        "loop_length_sec": 7.2,
        "xfade_sec": 0.6,
        "scene_fit": ["hallway", "awning", "dining_table"],
    },
    {
        "asset_id": "amb_morning_breeze",
        "filename": "morning_breeze_loop.ogg",
        "intended_bus": "Ambience",
        "loop_length_sec": 7.2,
        "xfade_sec": 0.6,
        "scene_fit": ["breakfast_street", "morning"],
    },
]

TACTILE_SFX_FILES: list[dict[str, Any]] = [
    {
        "asset_id": "sfx_ceramic_tap",
        "filename": "sfx_ceramic_tap.ogg",
        "intended_bus": "SFX",
        "usage": "温碗、端杯、放下瓷勺的轻脆触感拟音",
    },
    {
        "asset_id": "sfx_lamp_click",
        "filename": "sfx_lamp_click.ogg",
        "intended_bus": "SFX",
        "usage": "开台灯、调亮室内暖光的物理开关拟音",
    },
    {
        "asset_id": "sfx_paper_rustle",
        "filename": "sfx_paper_rustle.ogg",
        "intended_bus": "SFX",
        "usage": "翻开手账、展平便签纸的轻柔纸感拟音",
    },
]

BANNED_LEGACY_SUBSTRINGS = ("rain_forecast", "wood_tile", "tile_flee", "slapstick", "cursor_pulse")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def measure_decoded_ogg(ogg_path: Path, is_short_sfx: bool = False) -> dict[str, Any]:
    """Decode OGG via ffmpeg PCM + ebur128 and verify non-silent, zero-clip acoustic metrics."""
    if not ogg_path.is_file():
        return {"exists": False, "error": "missing_file"}
    size_bytes = ogg_path.stat().st_size
    if size_bytes <= 64:
        return {"exists": True, "size_bytes": size_bytes, "error": "truncated_ogg"}

    # Stream metadata via ffprobe
    probe = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "a:0",
            "-show_entries",
            "stream=sample_rate,channels,codec_name:format=duration",
            "-of",
            "json",
            str(ogg_path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    pdata = json.loads(probe.stdout)
    stream = pdata["streams"][0]
    sample_rate = int(stream["sample_rate"])
    channels = int(stream["channels"])
    codec = stream.get("codec_name", "")

    # Decode full float32 PCM
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(ogg_path), "-f", "f32le", "-acodec", "pcm_f32le", "-"],
        capture_output=True,
        check=True,
    ).stdout
    samples = np.frombuffer(raw, dtype=np.float32)
    if channels > 1:
        samples = samples.reshape(-1, channels).mean(axis=1)
    n_samples = len(samples)
    duration_sec = n_samples / float(sample_rate) if sample_rate > 0 else 0.0

    peak_linear = float(np.max(np.abs(samples))) if n_samples else 0.0
    rms_linear = float(np.sqrt(np.mean(samples.astype(np.float64) ** 2))) if n_samples else 0.0
    peak_dbfs = 20.0 * np.log10(max(peak_linear, 1e-12))
    rms_dbfs = 20.0 * np.log10(max(rms_linear, 1e-12))

    # Active speech/signal ratio (25ms frames, 10ms hop)
    win = max(1, int(sample_rate * 0.025))
    hop = max(1, int(sample_rate * 0.010))
    if n_samples >= win:
        nf = 1 + (n_samples - win) // hop
        idx = np.arange(win)[None, :] + (np.arange(nf) * hop)[:, None]
        fe = np.mean(samples[idx].astype(np.float64) ** 2, axis=1)
        ref_e = float(np.percentile(fe, 90))
        active_ratio = float(np.mean(fe > max(ref_e * 0.01, 1e-7)))
    else:
        active_ratio = 1.0 if rms_dbfs > -40.0 else 0.0

    # EBU R128 integrated loudness + true peak
    eb = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(ogg_path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True,
        text=True,
        check=True,
    ).stderr
    mi = re.search(r"Integrated loudness:\s*\n\s*I:\s*([-\d.]+)\s*LUFS", eb)
    mt = re.search(r"True peak:\s*\n\s*Peak:\s*([-\d.]+)\s*dBFS", eb)
    measured_lufs = float(mi.group(1)) if mi else None
    measured_tp = float(mt.group(1)) if mt else round(peak_dbfs, 2)

    min_dur = 0.08 if is_short_sfx else 0.60
    is_silent = bool((rms_dbfs < -45.0) or (peak_dbfs < -30.0) or (duration_sec < min_dur))
    is_clipped = bool((peak_linear >= 0.999) or (peak_dbfs > -0.5) or (measured_tp > -1.0))

    return {
        "exists": True,
        "error": None,
        "codec": codec,
        "size_bytes": size_bytes,
        "sample_rate": sample_rate,
        "channels": channels,
        "duration_sec": round(duration_sec, 4),
        "measured_rms_dbfs": round(rms_dbfs, 2),
        "measured_peak_dbfs": round(peak_dbfs, 2),
        "measured_lufs": round(measured_lufs, 2) if measured_lufs is not None else None,
        "measured_true_peak_dbtp": round(measured_tp, 2),
        "active_signal_ratio": round(active_ratio, 3),
        "is_silent": is_silent,
        "is_clipped": is_clipped,
    }


def encode_voice_ogg(
    src_wav: Path,
    out_ogg: Path,
    target_lufs: float,
    lpf_hz: int | None = None,
) -> dict[str, Any]:
    """2-pass loudnorm + edge dead-silence trim + optional scene LPF -> 24 kHz mono Vorbis 80k."""
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    # Trim leading/trailing dead silence only (preserve interior pauses/breaths)
    pre_chain = (
        "silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,"
        "areverse,"
        "silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,"
        "areverse"
    )
    if lpf_hz is not None:
        pre_chain += f",lowpass=f={lpf_hz}:p=2"

    # Pass 1: measure loudness parameters
    p1 = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-nostdin",
            "-i",
            str(src_wav),
            "-af",
            f"{pre_chain},loudnorm=I={target_lufs}:TP=-2.0:LRA=7:print_format=json",
            "-f",
            "null",
            "-",
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    match = re.search(r"\{[\s\S]*\}", p1.stderr)
    if not match:
        raise RuntimeError(f"loudnorm pass 1 JSON missing for {src_wav}")
    st = json.loads(match.group(0))

    # Pass 2: linear loudnorm when clip has valid LRA (>=3s); for short clips (<3s where ffmpeg 4.4
    # loudnorm emits input_lra=0.00 and bogus -26dB offset), apply exact linear gain + soft true-peak limiter.
    in_i = float(st["input_i"])
    in_lra = float(st["input_lra"])
    target_off = float(st["target_offset"])
    use_short_clip_gain = (in_lra <= 0.1) or (abs(target_off) > 6.0) or (not np.isfinite(in_i))

    if use_short_clip_gain:
        gain_db = float(np.clip(target_lufs - in_i, -12.0, 9.0)) if np.isfinite(in_i) else 0.0
        # 0.80 linear ~= -1.94 dBFS ceiling so Vorbis decoded true peak stays <= -1.0 dBTP
        norm_filter = f"volume={gain_db:.2f}dB,alimiter=limit=0.80:attack=3:release=50:level=disabled"
    else:
        norm_filter = (
            f"loudnorm=I={target_lufs}:TP=-2.0:LRA=7:"
            f"measured_I={st['input_i']}:measured_TP={st['input_tp']}:"
            f"measured_LRA={st['input_lra']}:measured_thresh={st['input_thresh']}:"
            f"offset={st['target_offset']}:linear=true"
        )
    af_pass2 = f"{pre_chain},{norm_filter},afade=t=in:st=0:d=0.01"

    subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-nostdin",
            "-y",
            "-i",
            str(src_wav),
            "-af",
            af_pass2,
            "-ar",
            "24000",
            "-ac",
            "1",
            "-c:a",
            "libvorbis",
            "-b:a",
            "80k",
            str(out_ogg),
        ],
        capture_output=True,
        text=True,
        check=True,
    )

    metrics = measure_decoded_ogg(out_ogg, is_short_sfx=False)
    # Guard: if Vorbis inter-sample peak crept above -1.0 dBTP on any clip, re-encode with stricter ceiling
    if metrics.get("measured_true_peak_dbtp", 0.0) > -1.0:
        if use_short_clip_gain:
            safe_norm = norm_filter.replace("limit=0.80", "limit=0.71")
        else:
            safe_norm = norm_filter.replace("TP=-2.0", "TP=-3.0")
        subprocess.run(
            [
                "ffmpeg",
                "-hide_banner",
                "-nostdin",
                "-y",
                "-i",
                str(src_wav),
                "-af",
                f"{pre_chain},{safe_norm},afade=t=in:st=0:d=0.01",
                "-ar",
                "24000",
                "-ac",
                "1",
                "-c:a",
                "libvorbis",
                "-b:a",
                "80k",
                str(out_ogg),
            ],
            capture_output=True,
            text=True,
            check=True,
        )
        metrics = measure_decoded_ogg(out_ogg, is_short_sfx=False)
    return metrics


def build_zero_mic_parity_contract() -> dict[str, Any]:
    """Explicit per-action parity mapping closing SUP-6 BLOCKER-03."""
    return {
        "policy": "Zero-mic and muted-audio playthroughs grant 100% identical story progression, branch eligibility, warmth ledger keepsakes, and ending dignity.",
        "mic_bus_invariant": {
            "bus": "MicCapture",
            "mute": True,
            "persisted_to_disk": False,
            "uploaded_to_network": False,
            "capture_buffer_sec": 0.25,
            "ram_discard_interval_ms": 50,
        },
        "per_action_parity": [
            {
                "interaction_id": "act1_cool_hot_soup_or_exhale",
                "optional_mic_trigger": "Soft breath / hum above -34 dBFS sustained for 0.8s on muted MicCapture bus",
                "zero_mic_equivalent": "Hold left mouse button / touch / Spacebar for 1.2s (InteractionGate.submit_hold)",
                "muted_visual_cue": "Warm steam curls soften and slow; bowl rim glow settles steadily from 0% to 100%",
                "outcome_equality": "Identical state transition, WarmthLedger moment, and next beat timing",
            },
            {
                "interaction_id": "act2_wechat_voice_bar_listen",
                "optional_mic_trigger": "None (listening interaction only)",
                "zero_mic_equivalent": "Tap/hold play on WeChatVoiceBar; pause/resume at 0:03; replay freely",
                "muted_visual_cue": "Animated waveform progress bar + single-line synced caption (<=24 CJK glyphs, <=16 at 1.25x scale)",
                "outcome_equality": "Full comprehension and branch choice parity with Master muted",
            },
            {
                "interaction_id": "act4_quiet_greeting_or_leave_note",
                "optional_mic_trigger": "Optional soft spoken greeting detected as RMS presence only (zero ASR, zero accent judgment)",
                "zero_mic_equivalent": "Select 1 of <=3 short choice pills (3-8 chars) or hold warmth gesture for 1.0s",
                "muted_visual_cue": "Note folds cleanly into place with soft amber corner glow and single-line confirmation",
                "outcome_equality": "Identical Act IV exit and Epilogue keepsake rights with force_mic_unavailable=true",
            },
        ],
    }


def package_all(verify_only: bool = False) -> int:
    with (VOICES_ROOT / "manifest.json").open("r", encoding="utf-8") as f:
        src_manifest = json.load(f)
    src_by_id = {v["id"]: v for v in src_manifest["voices"]}

    with CAST_INDEX_PATH.open("r", encoding="utf-8") as f:
        cast_index = json.load(f)
    direct_moments = cast_index["direct_playable_warm_moments"]

    # Pre-flight contract integrity checks (49 core unique WAVs = 14 anchors + 35 beds)
    anchor_ids = [a["voice_id"] for a in HERO_ANCHORS]
    bed_ids = [vid for vid, _ in DIEGETIC_BEDS]
    direct_ids = [d["id"] for d in direct_moments]

    if len(set(anchor_ids)) != 14:
        raise RuntimeError(f"Expected 14 unique anchor WAVs, got {len(set(anchor_ids))}")
    if len(set(bed_ids)) != 35:
        raise RuntimeError(f"Expected 35 unique bed WAVs, got {len(set(bed_ids))}")
    if set(anchor_ids) & set(bed_ids):
        raise RuntimeError(f"Anchor/bed overlap detected: {set(anchor_ids) & set(bed_ids)}")
    if set(bed_ids) & set(direct_ids):
        raise RuntimeError(f"Bed/direct overlap detected: {set(bed_ids) & set(direct_ids)}")

    # Verify 5 beds per age_group and 5 beds per scene
    bed_age_counts = collections.Counter(src_by_id[vid]["age_group"] for vid in bed_ids)
    bed_scene_counts = collections.Counter(scene for _, scene in DIEGETIC_BEDS)
    if len(bed_age_counts) != 7 or any(c != 5 for c in bed_age_counts.values()):
        raise RuntimeError(f"Expected 5 beds per 7 age groups, got {dict(bed_age_counts)}")
    if len(bed_scene_counts) != 7 or any(c != 5 for c in bed_scene_counts.values()):
        raise RuntimeError(f"Expected 5 beds per 7 scenes, got {dict(bed_scene_counts)}")

    anchor_by_voice_id = {a["voice_id"]: a for a in HERO_ANCHORS}

    # Build job list for all 66 voice OGGs
    voice_jobs: list[dict[str, Any]] = []

    # 1. 14 Hero Anchors (-18 LUFS)
    for a in HERO_ANCHORS:
        v = src_by_id[a["voice_id"]]
        src_wav = VOICES_ROOT / v["file"]
        out_ogg = OUT_VOICES_ROOT / "anchors" / f"{a['speaker_branch_id']}.ogg"
        voice_jobs.append(
            {
                "cue_id": f"anchor_{a['speaker_branch_id']}",
                "category": "anchor",
                "speaker_branch_id": a["speaker_branch_id"],
                "character_name": a["character_name"],
                "voice_id": v["id"],
                "src_wav": src_wav,
                "out_ogg": out_ogg,
                "target_lufs": -18.0,
                "lpf_hz": None,
                "intended_bus": a["intended_bus"],
                "scene_id": a["scene_id"],
                "warmth_eligible": a["warmth_eligible"],
                "family_boundary_excluded": a["family_boundary_excluded"],
                "note": a["delivery_note"],
                "meta": v,
            }
        )

    # 2. 35 Multi-Age Diegetic Beds (-24 LUFS + per-scene LPF)
    for vid, scene_id in DIEGETIC_BEDS:
        v = src_by_id[vid]
        src_wav = VOICES_ROOT / v["file"]
        out_ogg = OUT_VOICES_ROOT / "beds" / v["age_group"] / f"{vid}.ogg"
        voice_jobs.append(
            {
                "cue_id": f"bed_{vid}",
                "category": "bed",
                "speaker_branch_id": f"bed_{vid}",
                "character_name": f"环境人声床·{v['age_label']}",
                "voice_id": vid,
                "src_wav": src_wav,
                "out_ogg": out_ogg,
                "target_lufs": -24.0,
                "lpf_hz": SCENE_LPF_HZ[scene_id],
                "intended_bus": "Voice_Diegetic",
                "scene_id": scene_id,
                "warmth_eligible": True,
                "family_boundary_excluded": False,
                "note": f"非关键信息画外生活底噪（LPF {SCENE_LPF_HZ[scene_id]} Hz），不配字幕、不触发侧链。",
                "meta": v,
            }
        )

    # 3. 17 Direct-Play Warm Moments (-18 LUFS; reuse same speaker_branch_id if shared with an anchor -> 0 cross-character reuse)
    for dm in direct_moments:
        vid = dm["id"]
        v = src_by_id[vid]
        src_wav = VOICES_ROOT / v["file"]
        out_ogg = OUT_VOICES_ROOT / "direct" / f"{vid}.ogg"
        shared_anchor = anchor_by_voice_id.get(vid)
        if shared_anchor:
            branch_id = shared_anchor["speaker_branch_id"]
            char_name = shared_anchor["character_name"]
            fb_excl = shared_anchor["family_boundary_excluded"]
            warmth_elig = shared_anchor["warmth_eligible"]
        else:
            branch_id = f"direct_{vid}"
            char_name = f"实录暖声·{v['age_label']}"
            fb_excl = False
            warmth_elig = True

        # Radio weather / street ambient scenes default to Voice_Diegetic; intimate/neighbor direct lines to Voice_Close
        bus = "Voice_Diegetic" if any(k in dm["scene_fit"] for k in ("radio", "bus_stop", "street", "window")) else "Voice_Close"
        voice_jobs.append(
            {
                "cue_id": f"direct_{vid}",
                "category": "direct",
                "speaker_branch_id": branch_id,
                "character_name": char_name,
                "voice_id": vid,
                "src_wav": src_wav,
                "out_ogg": out_ogg,
                "target_lufs": -18.0,
                "lpf_hz": None,
                "intended_bus": bus,
                "scene_id": dm["scene_fit"],
                "emotional_pillar": dm["emotional_pillar"],
                "warmth_eligible": warmth_elig,
                "family_boundary_excluded": fb_excl,
                "also_anchor_branch": shared_anchor["speaker_branch_id"] if shared_anchor else None,
                "note": dm["usage_note"],
                "meta": v,
            }
        )

    def process_voice_job(job: dict[str, Any]) -> dict[str, Any]:
        src_wav: Path = job["src_wav"]
        out_ogg: Path = job["out_ogg"]
        if not src_wav.is_file():
            raise FileNotFoundError(f"Missing source WAV: {src_wav}")

        if verify_only:
            metrics = measure_decoded_ogg(out_ogg, is_short_sfx=False)
        else:
            metrics = encode_voice_ogg(src_wav, out_ogg, target_lufs=job["target_lufs"], lpf_hz=job["lpf_hz"])

        v = job["meta"]
        rel_path = out_ogg.relative_to(REPO_ROOT).as_posix()
        res_path = "res://" + out_ogg.relative_to(GAME_ROOT).as_posix()
        src_rel = src_wav.relative_to(REPO_ROOT).as_posix()

        entry: dict[str, Any] = {
            "cue_id": job["cue_id"],
            "category": job["category"],
            "speaker_branch_id": job["speaker_branch_id"],
            "character_name": job["character_name"],
            "voice_id": job["voice_id"],
            "res_path": res_path,
            "rel_path": rel_path,
            "source_wav_rel": src_rel,
            "source_wav_sha256": sha256_file(src_wav),
            "sha256": sha256_file(out_ogg) if out_ogg.is_file() else None,
            "age_group": v["age_group"],
            "age_label": v["age_label"],
            "gender": v["gender"],
            "region": v["region"],
            "timbre": v["timbre"],
            "transcript": v["transcript"],
            "dataset": v["dataset"],
            "license": v["license"],
            "source_type": "direct_verified",
            "intended_bus": job["intended_bus"],
            "scene_id": job["scene_id"],
            "warmth_eligible": job["warmth_eligible"],
            "family_boundary_excluded": job["family_boundary_excluded"],
            "processing": {
                "target_lufs": job["target_lufs"],
                "lpf_hz": job["lpf_hz"],
                "codec": "libvorbis",
                "bitrate_kbps": 80,
                "sample_rate": 24000,
                "channels": 1,
            },
            "note": job["note"],
            **metrics,
        }
        if job.get("emotional_pillar"):
            entry["emotional_pillar"] = job["emotional_pillar"]
        if job.get("also_anchor_branch"):
            entry["also_anchor_branch"] = job["also_anchor_branch"]
        return entry

    # Execute voice packaging / verification in parallel
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as ex:
        packaged_voices = list(ex.map(process_voice_job, voice_jobs))

    # 4. Seamless CC0 Ambient Loops (via .agents/skills/asset-gen/scripts/loop_audio.py)
    OUT_AMBIENT_ROOT.mkdir(parents=True, exist_ok=True)
    ambient_entries: list[dict[str, Any]] = []
    for item in AMBIENT_LOOP_FILES:
        src = AMBIENT_SRC_ROOT / item["filename"]
        dst = OUT_AMBIENT_ROOT / item["filename"]
        if not src.is_file():
            raise FileNotFoundError(f"Missing CC0 ambient source: {src}")
        loop_info: dict[str, Any] = {"looped_via": "loop_audio.py", "length": item["loop_length_sec"], "xfade": item["xfade_sec"]}
        if not verify_only:
            res = subprocess.run(
                [
                    sys.executable,
                    str(LOOP_AUDIO_SCRIPT),
                    str(src),
                    "--start",
                    "0.0",
                    "--length",
                    str(item["loop_length_sec"]),
                    "--xfade",
                    str(item["xfade_sec"]),
                    "-o",
                    str(dst),
                ],
                capture_output=True,
                text=True,
                check=True,
            )
            loop_info = json.loads(res.stdout.strip())
        metrics = measure_decoded_ogg(dst, is_short_sfx=False)
        ambient_entries.append(
            {
                "asset_id": item["asset_id"],
                "category": "ambient_loop",
                "res_path": "res://" + dst.relative_to(GAME_ROOT).as_posix(),
                "rel_path": dst.relative_to(REPO_ROOT).as_posix(),
                "source_rel": src.relative_to(REPO_ROOT).as_posix(),
                "source_sha256": sha256_file(src),
                "sha256": sha256_file(dst) if dst.is_file() else None,
                "intended_bus": item["intended_bus"],
                "loop_enabled": True,
                "loop_params": loop_info,
                "scene_fit": item["scene_fit"],
                "license": "CC0 / Procedural Studio Original",
                **metrics,
            }
        )

    # 5. Verified CC0 Tactile Foley SFX (clean copy + post-copy acoustic check)
    OUT_SFX_ROOT.mkdir(parents=True, exist_ok=True)
    sfx_entries: list[dict[str, Any]] = []
    for item in TACTILE_SFX_FILES:
        src = AMBIENT_SRC_ROOT / item["filename"]
        dst = OUT_SFX_ROOT / item["filename"]
        if not src.is_file():
            raise FileNotFoundError(f"Missing CC0 SFX source: {src}")
        if not verify_only:
            shutil.copy2(src, dst)
        metrics = measure_decoded_ogg(dst, is_short_sfx=True)
        sfx_entries.append(
            {
                "asset_id": item["asset_id"],
                "category": "tactile_sfx",
                "res_path": "res://" + dst.relative_to(GAME_ROOT).as_posix(),
                "rel_path": dst.relative_to(REPO_ROOT).as_posix(),
                "source_rel": src.relative_to(REPO_ROOT).as_posix(),
                "source_sha256": sha256_file(src),
                "sha256": sha256_file(dst) if dst.is_file() else None,
                "intended_bus": item["intended_bus"],
                "loop_enabled": False,
                "usage": item["usage"],
                "license": "CC0 / Procedural Studio Original",
                **metrics,
            }
        )

    # 6. Cross-check zero cross-character reuse, zero raw WAVs, zero banned legacy files
    source_to_branches: dict[str, set[str]] = collections.defaultdict(set)
    for e in packaged_voices:
        source_to_branches[e["source_wav_rel"]].add(e["speaker_branch_id"])
    cross_char_reuse = {src: sorted(branches) for src, branches in source_to_branches.items() if len(branches) > 1}

    all_entries = packaged_voices + ambient_entries + sfx_entries
    broken = [e["rel_path"] for e in all_entries if not e.get("exists") or e.get("error")]
    silent = [e["rel_path"] for e in all_entries if e.get("is_silent")]
    clipped = [e["rel_path"] for e in all_entries if e.get("is_clipped")]

    # Scan game/assets/audio for raw WAVs or banned legacy files
    raw_wavs_in_game = [p.relative_to(REPO_ROOT).as_posix() for p in GAME_AUDIO_ROOT.rglob("*.wav")]
    banned_files_in_game = [
        p.relative_to(REPO_ROOT).as_posix()
        for p in GAME_AUDIO_ROOT.rglob("*")
        if p.is_file() and any(b in p.name.lower() for b in BANNED_LEGACY_SUBSTRINGS)
    ]

    # Verify manifest SHA-256 consistency in --verify-only mode
    sha_mismatches: list[str] = []
    if verify_only:
        if not OUT_MANIFEST_PATH.is_file():
            print(f"[FAIL] Manifest missing: {OUT_MANIFEST_PATH}", file=sys.stderr)
            return 1
        with OUT_MANIFEST_PATH.open("r", encoding="utf-8") as f:
            existing = json.load(f)
        for sec in ("voices", "ambient_assets", "sfx_assets"):
            for item in existing.get(sec, []):
                fp = REPO_ROOT / item["rel_path"]
                if not fp.is_file() or sha256_file(fp) != item.get("sha256"):
                    sha_mismatches.append(item["rel_path"])

    total_voice_bytes = sum(e.get("size_bytes", 0) for e in packaged_voices)
    total_ambient_bytes = sum(e.get("size_bytes", 0) for e in ambient_entries)
    total_sfx_bytes = sum(e.get("size_bytes", 0) for e in sfx_entries)
    total_all_bytes = total_voice_bytes + total_ambient_bytes + total_sfx_bytes

    age_group_counts = dict(sorted(collections.Counter(e["age_group"] for e in packaged_voices).items()))
    category_counts = dict(sorted(collections.Counter(e["category"] for e in packaged_voices).items()))
    unique_source_wavs = len({e["source_wav_rel"] for e in packaged_voices})
    core_unique_wavs = len({e["source_wav_rel"] for e in packaged_voices if e["category"] in ("anchor", "bed")})

    verification_summary = {
        "packaged_voice_oggs": len(packaged_voices),
        "by_category": category_counts,
        "core_unique_source_wavs": core_unique_wavs,
        "total_unique_source_wavs": unique_source_wavs,
        "packaged_ambient_oggs": len(ambient_entries),
        "packaged_sfx_oggs": len(sfx_entries),
        "total_packaged_oggs": len(all_entries),
        "voice_age_groups_covered": len(age_group_counts),
        "by_age_group": age_group_counts,
        "total_voice_mb": round(total_voice_bytes / (1024 * 1024), 2),
        "total_ambient_mb": round(total_ambient_bytes / (1024 * 1024), 3),
        "total_sfx_mb": round(total_sfx_bytes / (1024 * 1024), 3),
        "total_packaged_mb": round(total_all_bytes / (1024 * 1024), 2),
        "broken_count": len(broken),
        "broken_files": broken,
        "silent_count": len(silent),
        "silent_files": silent,
        "clipped_count": len(clipped),
        "clipped_files": clipped,
        "cross_character_reuse_count": len(cross_char_reuse),
        "cross_character_reuse": cross_char_reuse,
        "raw_wavs_in_game_count": len(raw_wavs_in_game),
        "banned_legacy_files_count": len(banned_files_in_game),
        "sha256_mismatch_count": len(sha_mismatches),
        "voice_lufs_anchors_direct_range": [
            min(e["measured_lufs"] for e in packaged_voices if e["category"] in ("anchor", "direct") and e["measured_lufs"] is not None),
            max(e["measured_lufs"] for e in packaged_voices if e["category"] in ("anchor", "direct") and e["measured_lufs"] is not None),
        ],
        "voice_lufs_beds_range": [
            min(e["measured_lufs"] for e in packaged_voices if e["category"] == "bed" and e["measured_lufs"] is not None),
            max(e["measured_lufs"] for e in packaged_voices if e["category"] == "bed" and e["measured_lufs"] is not None),
        ],
        "voice_max_true_peak_dbtp": max(e["measured_true_peak_dbtp"] for e in packaged_voices),
        "voice_min_rms_dbfs": min(e["measured_rms_dbfs"] for e in packaged_voices),
        "voice_max_peak_dbfs": max(e["measured_peak_dbfs"] for e in packaged_voices),
    }

    manifest_out = {
        "schema_version": "reboot_v9.stage2_voice_manifest.v1",
        "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "source_corpus_manifest": "assets/audio/voices/manifest.json",
        "production_sheet": "docs/reboot_v9/audio/04_full_voice_production_sheet.md",
        "canonical_buses": [
            "Master",
            "Music",
            "MusicDuck",
            "Ambience",
            "SFX",
            "Voice_Close",
            "Voice_Diegetic",
            "UI",
            "MicCapture",
        ],
        "verification_summary": verification_summary,
        "zero_mic_parity_contract": build_zero_mic_parity_contract(),
        "voices": packaged_voices,
        "ambient_assets": ambient_entries,
        "sfx_assets": sfx_entries,
    }

    if not verify_only:
        OUT_MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
        with OUT_MANIFEST_PATH.open("w", encoding="utf-8") as f:
            json.dump(manifest_out, f, ensure_ascii=False, indent=2)
            f.write("\n")

    print("=== Stage 2 Audio OGG Packaging & SHA-256 Verification ===")
    print(
        f"Voice OGGs      : {verification_summary['packaged_voice_oggs']} "
        f"(anchors={category_counts.get('anchor', 0)}, beds={category_counts.get('bed', 0)}, direct={category_counts.get('direct', 0)}) | "
        f"core_unique_wavs={core_unique_wavs}, total_unique_wavs={unique_source_wavs}"
    )
    print(
        f"Ambient + SFX   : ambient={verification_summary['packaged_ambient_oggs']} (loop_audio.py seamless), "
        f"sfx={verification_summary['packaged_sfx_oggs']} | total_oggs={verification_summary['total_packaged_oggs']}"
    )
    print(
        f"Packaged size   : {verification_summary['total_packaged_mb']} MB "
        f"(voices={verification_summary['total_voice_mb']} MB, ambient={verification_summary['total_ambient_mb']} MB, sfx={verification_summary['total_sfx_mb']} MB)"
    )
    print(f"Age groups      : {verification_summary['voice_age_groups_covered']}/7 -> {age_group_counts}")
    print(
        f"Loudness / Peak : anchors+direct={verification_summary['voice_lufs_anchors_direct_range']} LUFS | "
        f"beds={verification_summary['voice_lufs_beds_range']} LUFS | "
        f"max_TP={verification_summary['voice_max_true_peak_dbtp']} dBTP | max_peak={verification_summary['voice_max_peak_dbfs']} dBFS | min_rms={verification_summary['voice_min_rms_dbfs']} dBFS"
    )
    print(
        f"Integrity gates : broken={verification_summary['broken_count']}, silent={verification_summary['silent_count']}, "
        f"clipped={verification_summary['clipped_count']}, cross_char_reuse={verification_summary['cross_character_reuse_count']}, "
        f"raw_wavs_in_game={verification_summary['raw_wavs_in_game_count']}, banned_legacy={verification_summary['banned_legacy_files_count']}, "
        f"sha_mismatch={verification_summary['sha256_mismatch_count']}"
    )
    if not verify_only:
        print(f"Wrote manifest  : {OUT_MANIFEST_PATH}")

    failed = any(
        [
            verification_summary["broken_count"] > 0,
            verification_summary["silent_count"] > 0,
            verification_summary["clipped_count"] > 0,
            verification_summary["cross_character_reuse_count"] > 0,
            verification_summary["raw_wavs_in_game_count"] > 0,
            verification_summary["banned_legacy_files_count"] > 0,
            verification_summary["sha256_mismatch_count"] > 0,
            core_unique_wavs != 49,
            verification_summary["voice_age_groups_covered"] != 7,
        ]
    )
    if failed:
        print("[FAIL] Stage 2 audio packaging/verification failed.", file=sys.stderr)
        if broken:
            print("  broken:", broken, file=sys.stderr)
        if silent:
            print("  silent:", silent, file=sys.stderr)
        if clipped:
            print("  clipped:", clipped, file=sys.stderr)
        if cross_char_reuse:
            print("  cross_char_reuse:", cross_char_reuse, file=sys.stderr)
        return 1

    print("[PASS] 0 broken, 0 silent, 0 clipped, 0 cross-character reuse, 100% SHA-256 verified.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Package Stage 2 normalized OGG voice & ambient assets + SHA-256 manifest.")
    parser.add_argument("--verify-only", action="store_true", help="Verify existing OGGs and manifest SHA-256 without re-encoding.")
    args = parser.parse_args()
    return package_all(verify_only=args.verify_only)


if __name__ == "__main__":
    sys.exit(main())
