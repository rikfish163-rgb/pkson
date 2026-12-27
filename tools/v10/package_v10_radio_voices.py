#!/usr/bin/env python3
"""
v10.0 Radio & Life Real-Voice OGG Expansion Packager + Verifier (AUD-V10-1).

Selects 128 additional verified real-human WAVs from assets/audio/voices/manifest.json
not already packaged in game/data/audio/voice_manifest.json (maximizing 01_child,
06_elderly, and 07_cantonese, and balancing 02_teen..05_middle_aged), plus any
WAVs referenced in game/data/v10/radio/*.json so every radio segment resolves to
game/assets/audio/voices/radio_and_life/<voice_id>.ogg.

Encodes to 24 kHz mono Vorbis OGG (80 kbps), -20 LUFS, true peak <= -1.5 dBTP,
writes game/data/audio/v10_radio_voice_manifest.json, and verifies 100% clean
decoding with 0 silent, 0 clipped, and 0 raw WAVs under game/.

Usage:
    python3 tools/v10/package_v10_radio_voices.py
    python3 tools/v10/package_v10_radio_voices.py --verify-only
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
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np

REPO_ROOT = Path(__file__).resolve().parents[2]
CORPUS_ROOT = REPO_ROOT / "assets" / "audio" / "voices"
CORPUS_MANIFEST_PATH = CORPUS_ROOT / "manifest.json"

GAME_ROOT = REPO_ROOT / "game"
EXISTING_VOICE_MANIFEST_PATH = GAME_ROOT / "data" / "audio" / "voice_manifest.json"
RADIO_DATA_DIR = GAME_ROOT / "data" / "v10" / "radio"
OUT_OGG_DIR = GAME_ROOT / "assets" / "audio" / "voices" / "radio_and_life"
OUT_MANIFEST_PATH = GAME_ROOT / "data" / "audio" / "v10_radio_voice_manifest.json"

TARGET_ADDITIONAL_NEW = 128
TARGET_LUFS = -20.0
MAX_TRUE_PEAK_DBTP = -1.5
TARGET_SAMPLE_RATE = 24000
TARGET_CHANNELS = 1
TARGET_BITRATE_KBPS = 80
ALLOWED_LICENSES = {"CC0 1.0", "Apache-2.0"}
ALL_AGE_GROUPS = (
    "01_child",
    "02_teen",
    "03_young_adult",
    "04_adult",
    "05_middle_aged",
    "06_elderly",
    "07_cantonese",
)
PRIORITY_MAXIMIZE_GROUPS = ("01_child", "06_elderly", "07_cantonese")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_existing_packaged_ids() -> tuple[set[str], set[str]]:
    with EXISTING_VOICE_MANIFEST_PATH.open("r", encoding="utf-8") as handle:
        existing = json.load(handle)
    used_ids: set[str] = set()
    used_wav_rels: set[str] = set()
    for entry in existing.get("voices", []):
        voice_id = entry.get("voice_id")
        if voice_id:
            used_ids.add(str(voice_id))
        source_rel = entry.get("source_wav_rel")
        if source_rel:
            used_wav_rels.add(str(source_rel))
    return used_ids, used_wav_rels


def collect_radio_references(
    corpus_by_id: dict[str, dict[str, Any]],
    corpus_by_file: dict[str, dict[str, Any]],
) -> dict[str, list[str]]:
    radio_refs: dict[str, list[str]] = collections.defaultdict(list)
    if not RADIO_DATA_DIR.is_dir():
        return {}
    for json_path in sorted(RADIO_DATA_DIR.glob("*.json")):
        with json_path.open("r", encoding="utf-8") as handle:
            payload = json.load(handle)
        channel_id = str(payload.get("channel_id") or json_path.stem)
        for segment in payload.get("segments", []):
            voice_id = segment.get("voice_id")
            rel_str = str(segment.get("source_wav_rel") or "")
            if not voice_id and rel_str:
                cleaned = rel_str.removeprefix("assets/audio/voices/")
                if cleaned in corpus_by_file:
                    voice_id = corpus_by_file[cleaned]["id"]
                else:
                    voice_id = Path(rel_str).stem
            if voice_id:
                if voice_id not in corpus_by_id:
                    raise RuntimeError(
                        f"Radio JSON {json_path.name} references unknown voice_id={voice_id} (source_wav_rel={rel_str})"
                    )
                if channel_id not in radio_refs[voice_id]:
                    radio_refs[voice_id].append(channel_id)
    return dict(radio_refs)


def quality_sort_key(voice: dict[str, Any]) -> tuple[Any, ...]:
    duration = float(voice.get("duration_sec", 0.0))
    in_sweet_spot = 1 if 2.5 <= duration <= 7.5 else 0
    snr = float(voice.get("snr_db", 0.0))
    has_transcript = 1 if str(voice.get("transcript", "")).strip() else 0
    return (
        -has_transcript,
        -in_sweet_spot,
        -round(snr, 2),
        abs(duration - 4.5),
        voice["id"],
    )


def pick_balanced_from_group(
    candidates: list[dict[str, Any]],
    already_chosen: list[dict[str, Any]],
    quota: int,
) -> list[dict[str, Any]]:
    chosen = list(already_chosen)
    chosen_ids = {item["id"] for item in chosen}
    if len(chosen) >= quota:
        return chosen

    pool = [item for item in candidates if item["id"] not in chosen_ids]
    by_gender: dict[str, list[dict[str, Any]]] = {"female": [], "male": [], "other": []}
    for item in sorted(pool, key=quality_sort_key):
        gender = str(item.get("gender", "other")).lower()
        bucket = gender if gender in ("female", "male") else "other"
        by_gender[bucket].append(item)

    gender_counts = collections.Counter(str(item.get("gender", "other")).lower() for item in chosen)
    region_counts = collections.Counter(str(item.get("region", "")) for item in chosen)

    while len(chosen) < quota:
        available_genders = [g for g in ("female", "male", "other") if by_gender[g]]
        if not available_genders:
            break
        target_gender = min(available_genders, key=lambda g: (gender_counts[g], g))
        bucket = by_gender[target_gender]
        # Among top quality candidates in this gender, prefer underrepresented regions
        window = bucket[: min(12, len(bucket))]
        best_idx = min(
            range(len(window)),
            key=lambda idx: (region_counts[str(window[idx].get("region", ""))], idx),
        )
        picked = bucket.pop(best_idx)
        chosen.append(picked)
        chosen_ids.add(picked["id"])
        gender_counts[target_gender] += 1
        region_counts[str(picked.get("region", ""))] += 1

    return chosen


def select_voices(
    corpus_voices: list[dict[str, Any]],
    used_ids: set[str],
    used_wav_rels: set[str],
    radio_refs: dict[str, list[str]],
) -> list[tuple[dict[str, Any], str]]:
    """Return ordered list of (corpus_voice, selection_bucket).

    Ensures exactly TARGET_ADDITIONAL_NEW (128) voices not in voice_manifest.json,
    maximizing 01_child, 06_elderly, and 07_cantonese, plus all radio-referenced
    overlap voices so game/data/v10/radio/*.json target_ogg_path entries all exist.
    """
    corpus_by_id = {voice["id"]: voice for voice in corpus_voices}

    available_by_group: dict[str, list[dict[str, Any]]] = {ag: [] for ag in ALL_AGE_GROUPS}
    for voice in corpus_voices:
        if voice.get("license") not in ALLOWED_LICENSES:
            continue
        source_rel = f"assets/audio/voices/{voice['file']}"
        if voice["id"] in used_ids or source_rel in used_wav_rels:
            continue
        available_by_group[voice["age_group"]].append(voice)

    selected_new_by_group: dict[str, list[dict[str, Any]]] = {ag: [] for ag in ALL_AGE_GROUPS}
    selected_new_ids: set[str] = set()

    # 1. Include all non-v9 radio-referenced voices first
    for voice_id in sorted(radio_refs):
        voice = corpus_by_id[voice_id]
        source_rel = f"assets/audio/voices/{voice['file']}"
        if voice_id not in used_ids and source_rel not in used_wav_rels:
            selected_new_by_group[voice["age_group"]].append(voice)
            selected_new_ids.add(voice_id)

    # 2. Maximize 01_child, 06_elderly, and 07_cantonese (take 100% of available)
    for group in PRIORITY_MAXIMIZE_GROUPS:
        for voice in sorted(available_by_group[group], key=quality_sort_key):
            if voice["id"] not in selected_new_ids:
                selected_new_by_group[group].append(voice)
                selected_new_ids.add(voice["id"])

    # 3. Evenly distribute remaining budget across 02_teen, 03_young_adult, 04_adult, 05_middle_aged
    remaining_groups = [ag for ag in ALL_AGE_GROUPS if ag not in PRIORITY_MAXIMIZE_GROUPS]
    priority_count = sum(len(selected_new_by_group[ag]) for ag in PRIORITY_MAXIMIZE_GROUPS)
    remaining_budget = TARGET_ADDITIONAL_NEW - priority_count
    if remaining_budget < 0:
        raise RuntimeError(
            f"Priority groups alone exceed TARGET_ADDITIONAL_NEW={TARGET_ADDITIONAL_NEW}: {priority_count}"
        )

    base_quota, extra = divmod(remaining_budget, len(remaining_groups))
    quotas: dict[str, int] = {}
    for idx, group in enumerate(remaining_groups):
        quotas[group] = max(base_quota + (1 if idx < extra else 0), len(selected_new_by_group[group]))

    for group in remaining_groups:
        selected_new_by_group[group] = pick_balanced_from_group(
            available_by_group[group],
            selected_new_by_group[group],
            quotas[group],
        )

    selected_new: list[tuple[dict[str, Any], str]] = []
    for group in ALL_AGE_GROUPS:
        for voice in sorted(selected_new_by_group[group], key=lambda item: item["id"]):
            selected_new.append((voice, "additional_new"))

    if len(selected_new) != TARGET_ADDITIONAL_NEW:
        raise RuntimeError(
            f"Expected exactly {TARGET_ADDITIONAL_NEW} additional new voices, got {len(selected_new)}"
        )

    # 4. Append radio-referenced voices that already exist in v9 anchors/beds/direct
    selected_overlap: list[tuple[dict[str, Any], str]] = []
    new_id_set = {voice["id"] for voice, _ in selected_new}
    for voice_id in sorted(radio_refs):
        if voice_id not in new_id_set:
            selected_overlap.append((corpus_by_id[voice_id], "radio_referenced_v9_overlap"))

    combined = selected_new + selected_overlap
    combined.sort(key=lambda pair: (pair[0]["age_group"], pair[0]["id"]))
    return combined


def measure_decoded_ogg(ogg_path: Path) -> dict[str, Any]:
    """Decode OGG via ffprobe + ffmpeg PCM + ebur128 and check strict acoustic gates."""
    if not ogg_path.is_file():
        return {"exists": False, "error": "missing_file"}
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
    if not pdata.get("streams"):
        return {"exists": True, "size_bytes": size_bytes, "error": "no_audio_stream"}
    stream = pdata["streams"][0]
    sample_rate = int(stream["sample_rate"])
    channels = int(stream["channels"])
    codec = str(stream.get("codec_name", ""))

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

    win = max(1, int(sample_rate * 0.025))
    hop = max(1, int(sample_rate * 0.010))
    if n_samples >= win:
        n_frames = 1 + (n_samples - win) // hop
        idx = np.arange(win)[None, :] + (np.arange(n_frames) * hop)[:, None]
        frame_energy = np.mean(samples[idx].astype(np.float64) ** 2, axis=1)
        ref_energy = float(np.percentile(frame_energy, 90))
        active_ratio = float(np.mean(frame_energy > max(ref_energy * 0.01, 1e-7)))
    else:
        active_ratio = 1.0 if rms_dbfs > -40.0 else 0.0

    eb = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(ogg_path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True,
        text=True,
        check=True,
    ).stderr
    match_i = re.search(r"Integrated loudness:\s*\n\s*I:\s*([-\d.]+)\s*LUFS", eb)
    match_tp = re.search(r"True peak:\s*\n\s*Peak:\s*([-\d.]+)\s*dBFS", eb)
    measured_lufs = float(match_i.group(1)) if match_i else None
    measured_tp = float(match_tp.group(1)) if match_tp else round(peak_dbfs, 2)

    is_silent = bool((rms_dbfs < -45.0) or (peak_dbfs < -30.0) or (duration_sec < 0.60))
    is_clipped = bool(
        (peak_linear >= 0.999)
        or (peak_dbfs > MAX_TRUE_PEAK_DBTP)
        or (measured_tp > MAX_TRUE_PEAK_DBTP)
    )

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


def encode_voice_ogg(src_wav: Path, out_ogg: Path) -> dict[str, Any]:
    """2-pass loudnorm (-20 LUFS, TP <= -1.5 dBTP) -> 24 kHz mono Vorbis OGG 80 kbps."""
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    pre_chain = (
        "silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,"
        "areverse,"
        "silenceremove=start_periods=1:start_duration=0:start_threshold=-50dB:detection=peak,"
        "areverse"
    )

    pass1 = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-nostdin",
            "-i",
            str(src_wav),
            "-af",
            f"{pre_chain},loudnorm=I={TARGET_LUFS}:TP=-2.5:LRA=7:print_format=json",
            "-f",
            "null",
            "-",
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    match = re.search(r"\{[\s\S]*\}", pass1.stderr)
    if not match:
        raise RuntimeError(f"loudnorm pass 1 JSON missing for {src_wav}")
    stats = json.loads(match.group(0))

    in_i = float(stats["input_i"])
    in_lra = float(stats["input_lra"])
    target_off = float(stats["target_offset"])
    use_short_clip_gain = (in_lra <= 0.1) or (abs(target_off) > 6.0) or (not np.isfinite(in_i))

    if use_short_clip_gain:
        gain_db = float(np.clip(TARGET_LUFS - in_i, -12.0, 9.0)) if np.isfinite(in_i) else 0.0
        norm_filter = f"volume={gain_db:.2f}dB,alimiter=limit=0.75:attack=3:release=50:level=disabled"
    else:
        norm_filter = (
            f"loudnorm=I={TARGET_LUFS}:TP=-2.5:LRA=7:"
            f"measured_I={stats['input_i']}:measured_TP={stats['input_tp']}:"
            f"measured_LRA={stats['input_lra']}:measured_thresh={stats['input_thresh']}:"
            f"offset={stats['target_offset']}:linear=true"
        )

    def run_encode(filter_chain: str) -> dict[str, Any]:
        subprocess.run(
            [
                "ffmpeg",
                "-hide_banner",
                "-nostdin",
                "-y",
                "-i",
                str(src_wav),
                "-af",
                f"{filter_chain},afade=t=in:st=0:d=0.01",
                "-ar",
                str(TARGET_SAMPLE_RATE),
                "-ac",
                str(TARGET_CHANNELS),
                "-c:a",
                "libvorbis",
                "-b:a",
                f"{TARGET_BITRATE_KBPS}k",
                str(out_ogg),
            ],
            capture_output=True,
            text=True,
            check=True,
        )
        return measure_decoded_ogg(out_ogg)

    metrics = run_encode(f"{pre_chain},{norm_filter}")
    if metrics.get("is_clipped"):
        if use_short_clip_gain:
            safe_norm = norm_filter.replace("limit=0.75", "limit=0.63")
        else:
            safe_norm = norm_filter.replace("TP=-2.5", "TP=-3.5")
        metrics = run_encode(f"{pre_chain},{safe_norm}")
    if metrics.get("is_clipped"):
        overshoot = max(
            metrics.get("measured_true_peak_dbtp", 0.0),
            metrics.get("measured_peak_dbfs", 0.0),
        ) - MAX_TRUE_PEAK_DBTP
        trim_db = -(overshoot + 0.8)
        metrics = run_encode(f"{pre_chain},{norm_filter},volume={trim_db:.2f}dB")
    return metrics


def package_all(verify_only: bool = False) -> int:
    with CORPUS_MANIFEST_PATH.open("r", encoding="utf-8") as handle:
        corpus_manifest = json.load(handle)
    corpus_voices: list[dict[str, Any]] = corpus_manifest["voices"]
    corpus_by_id = {voice["id"]: voice for voice in corpus_voices}
    corpus_by_file = {voice["file"]: voice for voice in corpus_voices}

    used_ids, used_wav_rels = load_existing_packaged_ids()
    radio_refs = collect_radio_references(corpus_by_id, corpus_by_file)
    selected_pairs = select_voices(corpus_voices, used_ids, used_wav_rels, radio_refs)

    if not verify_only:
        OUT_OGG_DIR.mkdir(parents=True, exist_ok=True)
        expected_names = {f"{voice['id']}.ogg" for voice, _ in selected_pairs}
        for stale_file in OUT_OGG_DIR.glob("*.ogg"):
            if stale_file.name not in expected_names:
                stale_file.unlink()

    def process_item(pair: tuple[dict[str, Any], str]) -> dict[str, Any]:
        voice, selection_bucket = pair
        voice_id = voice["id"]
        src_wav = CORPUS_ROOT / voice["file"]
        if not src_wav.is_file():
            raise FileNotFoundError(f"Missing source WAV: {src_wav}")
        out_ogg = OUT_OGG_DIR / f"{voice_id}.ogg"

        metrics = measure_decoded_ogg(out_ogg) if verify_only else encode_voice_ogg(src_wav, out_ogg)

        res_path = "res://" + out_ogg.relative_to(GAME_ROOT).as_posix()
        rel_path = out_ogg.relative_to(REPO_ROOT).as_posix()
        source_wav_rel = src_wav.relative_to(REPO_ROOT).as_posix()

        return {
            "voice_id": voice_id,
            "res_path": res_path,
            "rel_path": rel_path,
            "source_wav_rel": source_wav_rel,
            "source_sha256": sha256_file(src_wav),
            "ogg_sha256": sha256_file(out_ogg) if out_ogg.is_file() else None,
            "age_group": voice["age_group"],
            "age_label": voice.get("age_label", ""),
            "region": voice["region"],
            "gender": voice["gender"],
            "duration_sec": metrics.get("duration_sec", voice["duration_sec"]),
            "source_duration_sec": voice["duration_sec"],
            "transcript": voice["transcript"],
            "source_type": "direct_verified",
            "dataset": voice["dataset"],
            "license": voice["license"],
            "selection_bucket": selection_bucket,
            "radio_channels": radio_refs.get(voice_id, []),
            "processing": {
                "target_lufs": TARGET_LUFS,
                "max_true_peak_dbtp": MAX_TRUE_PEAK_DBTP,
                "codec": "libvorbis",
                "bitrate_kbps": TARGET_BITRATE_KBPS,
                "sample_rate": TARGET_SAMPLE_RATE,
                "channels": TARGET_CHANNELS,
            },
            **metrics,
        }

    max_workers = min(8, os.cpu_count() or 4)
    with concurrent.futures.ThreadPoolExecutor(max_workers=max_workers) as pool:
        entries = list(pool.map(process_item, selected_pairs))

    broken = [e["rel_path"] for e in entries if not e.get("exists") or e.get("error")]
    silent = [e["rel_path"] for e in entries if e.get("is_silent")]
    clipped = [e["rel_path"] for e in entries if e.get("is_clipped")]
    wrong_format = [
        e["rel_path"]
        for e in entries
        if e.get("codec") != "vorbis"
        or e.get("sample_rate") != TARGET_SAMPLE_RATE
        or e.get("channels") != TARGET_CHANNELS
    ]
    bad_license = [e["voice_id"] for e in entries if e.get("license") not in ALLOWED_LICENSES]

    raw_wavs_in_game = [p.relative_to(REPO_ROOT).as_posix() for p in GAME_ROOT.rglob("*.wav")]

    sha_mismatches: list[str] = []
    if verify_only:
        if not OUT_MANIFEST_PATH.is_file():
            print(f"[FAIL] Manifest missing: {OUT_MANIFEST_PATH}", file=sys.stderr)
            return 1
        with OUT_MANIFEST_PATH.open("r", encoding="utf-8") as handle:
            existing_manifest = json.load(handle)
        for item in existing_manifest.get("voices", []):
            fp = REPO_ROOT / item["rel_path"]
            if not fp.is_file() or sha256_file(fp) != item.get("ogg_sha256"):
                sha_mismatches.append(item["rel_path"])

    additional_entries = [e for e in entries if e["selection_bucket"] == "additional_new"]
    overlap_entries = [e for e in entries if e["selection_bucket"] == "radio_referenced_v9_overlap"]
    radio_covered = [e for e in entries if e["radio_channels"]]

    total_bytes = sum(e.get("size_bytes", 0) for e in entries)
    lufs_values = [e["measured_lufs"] for e in entries if e.get("measured_lufs") is not None]

    verification_summary = {
        "total_packaged_oggs": len(entries),
        "additional_new_voices": len(additional_entries),
        "radio_referenced_v9_overlap_voices": len(overlap_entries),
        "radio_referenced_total_covered": len(radio_covered),
        "radio_referenced_expected": len(radio_refs),
        "age_groups_covered": len({e["age_group"] for e in entries}),
        "by_age_group_total": dict(sorted(collections.Counter(e["age_group"] for e in entries).items())),
        "by_age_group_additional_new": dict(
            sorted(collections.Counter(e["age_group"] for e in additional_entries).items())
        ),
        "by_gender_total": dict(sorted(collections.Counter(e["gender"] for e in entries).items())),
        "by_license_total": dict(sorted(collections.Counter(e["license"] for e in entries).items())),
        "total_size_mb": round(total_bytes / (1024 * 1024), 2),
        "lufs_range": [min(lufs_values), max(lufs_values)] if lufs_values else None,
        "max_true_peak_dbtp": max(e["measured_true_peak_dbtp"] for e in entries),
        "max_peak_dbfs": max(e["measured_peak_dbfs"] for e in entries),
        "min_rms_dbfs": min(e["measured_rms_dbfs"] for e in entries),
        "broken_count": len(broken),
        "broken_files": broken,
        "silent_count": len(silent),
        "silent_files": silent,
        "clipped_count": len(clipped),
        "clipped_files": clipped,
        "wrong_format_count": len(wrong_format),
        "wrong_format_files": wrong_format,
        "bad_license_count": len(bad_license),
        "raw_wavs_in_game_count": len(raw_wavs_in_game),
        "raw_wavs_in_game": raw_wavs_in_game,
        "sha256_mismatch_count": len(sha_mismatches),
    }

    manifest_payload = {
        "schema_version": "v10.radio_and_life_voice_manifest.v1",
        "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "source_corpus_manifest": "assets/audio/voices/manifest.json",
        "existing_v9_manifest": "game/data/audio/voice_manifest.json",
        "output_dir": "res://assets/audio/voices/radio_and_life",
        "encoding_spec": {
            "codec": "vorbis",
            "bitrate_kbps": TARGET_BITRATE_KBPS,
            "sample_rate": TARGET_SAMPLE_RATE,
            "channels": TARGET_CHANNELS,
            "target_lufs": TARGET_LUFS,
            "max_true_peak_dbtp": MAX_TRUE_PEAK_DBTP,
        },
        "verification_summary": verification_summary,
        "voices": entries,
    }

    if not verify_only:
        OUT_MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
        with OUT_MANIFEST_PATH.open("w", encoding="utf-8") as handle:
            json.dump(manifest_payload, handle, ensure_ascii=False, indent=2)
            handle.write("\n")

    print("=== v10.0 Radio & Life Voice OGG Packager ===")
    print(
        f"Packaged OGGs   : total={verification_summary['total_packaged_oggs']} "
        f"(additional_new={verification_summary['additional_new_voices']}, "
        f"radio_v9_overlap={verification_summary['radio_referenced_v9_overlap_voices']})"
    )
    print(
        f"Radio coverage  : {verification_summary['radio_referenced_total_covered']}/"
        f"{verification_summary['radio_referenced_expected']} referenced segments"
    )
    print(f"Age (new 128)   : {verification_summary['by_age_group_additional_new']}")
    print(f"Age (total)     : {verification_summary['by_age_group_total']}")
    print(f"Gender / License: {verification_summary['by_gender_total']} | {verification_summary['by_license_total']}")
    print(
        f"Size / Loudness : {verification_summary['total_size_mb']} MB | "
        f"LUFS={verification_summary['lufs_range']} | "
        f"max_TP={verification_summary['max_true_peak_dbtp']} dBTP | "
        f"max_peak={verification_summary['max_peak_dbfs']} dBFS | "
        f"min_rms={verification_summary['min_rms_dbfs']} dBFS"
    )
    print(
        f"Gates           : broken={verification_summary['broken_count']}, "
        f"silent={verification_summary['silent_count']}, "
        f"clipped={verification_summary['clipped_count']}, "
        f"wrong_fmt={verification_summary['wrong_format_count']}, "
        f"raw_wavs_in_game={verification_summary['raw_wavs_in_game_count']}, "
        f"sha_mismatch={verification_summary['sha256_mismatch_count']}"
    )
    if not verify_only:
        print(f"Wrote manifest  : {OUT_MANIFEST_PATH}")

    failed = any(
        [
            verification_summary["additional_new_voices"] != TARGET_ADDITIONAL_NEW,
            verification_summary["radio_referenced_total_covered"] != verification_summary["radio_referenced_expected"],
            verification_summary["age_groups_covered"] != len(ALL_AGE_GROUPS),
            verification_summary["broken_count"] > 0,
            verification_summary["silent_count"] > 0,
            verification_summary["clipped_count"] > 0,
            verification_summary["wrong_format_count"] > 0,
            verification_summary["bad_license_count"] > 0,
            verification_summary["raw_wavs_in_game_count"] > 0,
            verification_summary["sha256_mismatch_count"] > 0,
        ]
    )
    if failed:
        print("[FAIL] v10 radio voice packaging/verification failed.", file=sys.stderr)
        return 1

    print("[PASS] 100% clean decode, 0 silent, 0 clipped, 0 raw WAVs in game/, SHA-256 verified.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Package v10.0 radio & life normalized OGG voices and manifest."
    )
    parser.add_argument(
        "--verify-only",
        action="store_true",
        help="Verify existing OGGs and manifest SHA-256 without re-encoding.",
    )
    args = parser.parse_args()
    return package_all(verify_only=args.verify_only)


if __name__ == "__main__":
    sys.exit(main())
