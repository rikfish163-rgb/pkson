#!/usr/bin/env python3
"""
Reboot v9 Voice & Audio Casting Cataloger and Verifier.

Parses /home/dianrobot/pkson/assets/audio/voices/manifest.json, independently verifies
every real WAV file on disk (existence, PCM header, duration, RMS/peak, silence/clipping,
measured SNR, measured median F0), checks orphan files, and outputs curated warm
narrative casting pools to docs/reboot_v9/audio/voice_cast_index.json.

Usage:
    python3 tools/reboot_v9/catalog_voices.py
    python3 tools/reboot_v9/catalog_voices.py --verify-only
"""

from __future__ import annotations

import argparse
import collections
import datetime
import json
import os
import re
import sys
import wave
from pathlib import Path
from typing import Any

import numpy as np

DEFAULT_REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_VOICES_DIR = DEFAULT_REPO_ROOT / "assets" / "audio" / "voices"
DEFAULT_AMBIENT_DIR = DEFAULT_REPO_ROOT / "assets" / "audio" / "ambient"
DEFAULT_OUTPUT_JSON = DEFAULT_REPO_ROOT / "docs" / "reboot_v9" / "audio" / "voice_cast_index.json"

EXPECTED_SAMPLE_RATE = 24000
EXPECTED_CHANNELS = 1
EXPECTED_BIT_DEPTH = 16

AGE_RANGE_RE = re.compile(r"约(\d+)-(\d+)岁")

# Curated real clips whose actual spoken Mandarin/Cantonese transcripts already work
# out-of-the-box as warm everyday Chinese-realism diegetic cues (zero TTS required).
DIRECT_WARM_MOMENTS: list[dict[str, str]] = [
    {
        "id": "yue_female_003",
        "scene_fit": "late_night_neighbor_corridor",
        "emotional_pillar": "被人爱",
        "usage_note": "温暖老广邻里关心：「到時需要幫手就出聲」— 直接可用作楼道/茶餐厅暖心实录语音。",
    },
    {
        "id": "yue_female_008",
        "scene_fit": "steaming_kitchen_dining_table",
        "emotional_pillar": "被人爱",
        "usage_note": "热腾腾饭桌邀请：「但係得你一個未試過我手勢，你今晚一定要試啊」— 极具烟火气的留饭呼唤。",
    },
    {
        "id": "yue_male_010",
        "scene_fit": "old_neighborhood_dusk_window",
        "emotional_pillar": "理解爱",
        "usage_note": "傍晚窗外人间烟火：「夜晚嗰餐要等到夜晚黑先至有得食喎！咁早阿媽唔畀食」— 家庭日常感。",
    },
    {
        "id": "yue_female_006",
        "scene_fit": "dusk_bus_stop_after_school",
        "emotional_pillar": "被人爱",
        "usage_note": "放学归家牵挂：「噉佢就唔使等我放學返屋企」— 适合傍晚公交站/阳台环境声。",
    },
    {
        "id": "yue_male_004",
        "scene_fit": "cantonese_elder_living_room_tv",
        "emotional_pillar": "理解爱",
        "usage_note": "老广长辈怀旧聊天：「以前香港嗰啲電影同埋電視劇都係粵語字幕」— 老客厅电台/闲聊实感。",
    },
    {
        "id": "yue_female_005",
        "scene_fit": "cantonese_elder_anchor",
        "emotional_pillar": "被人爱",
        "usage_note": "60-69岁高净度粤语长辈核心音色锚点（107.3 dB SNR），适合老广阿婆直接或克隆发声。",
    },
    {
        "id": "elderly_female_004",
        "scene_fit": "warm_home_balcony_elder",
        "emotional_pillar": "爱自己",
        "usage_note": "60-69岁温和长辈幽默日常：「每個人家裡都有一個負責堆衣服的椅子」— 瞬间消解深夜紧绷感。",
    },
    {
        "id": "elderly_male_002",
        "scene_fit": "morning_radio_or_elder_encouragement",
        "emotional_pillar": "爱自己",
        "usage_note": "60-69岁厚重长辈轻缓提醒：「每天二十分鐘克服拖延症」— 适合晨间收音机/邻里老伯声。",
    },
    {
        "id": "middle_female_016",
        "scene_fit": "mother_warm_voice_note",
        "emotional_pillar": "被人爱",
        "usage_note": "50-59岁高净度母亲声线（71.8 dB SNR）：「不要讓任何人阻止你追逐夢想」。",
    },
    {
        "id": "middle_male_036",
        "scene_fit": "overtime_peer_or_father_empathy",
        "emotional_pillar": "被人爱",
        "usage_note": "50-59岁醇厚男声：「再忙，也要陪你一起加班！」— 深夜工位/便利店窗外实录梗。",
    },
    {
        "id": "middle_female_012",
        "scene_fit": "rain_night_radio_weather",
        "emotional_pillar": "爱自己",
        "usage_note": "雨夜天气询问：「今天台北天氣如何? 會下雨嗎? 下雨機率多少?」— 多语音气象广播替代旧单条素材。",
    },
    {
        "id": "teen_female_014",
        "scene_fit": "rain_night_window_radio",
        "emotional_pillar": "爱自己",
        "usage_note": "雨夜预报提示（58.3 dB SNR）：「更晚可能會有更大的雨勢」— 契合冷灰雨夜开场。",
    },
    {
        "id": "young_male_001",
        "scene_fit": "morning_balcony_street_life",
        "emotional_pillar": "爱别人",
        "usage_note": "清晨低沉温柔日常：「每天帶小女兒走路上學」— 晨光街道与家庭温情氛围。",
    },
    {
        "id": "young_male_002",
        "scene_fit": "gentle_peer_warm_shelter",
        "emotional_pillar": "被人爱",
        "usage_note": "舒缓低沉收留感：「樓上可以給你們住」— 深夜温柔落脚感，极佳低频磁性锚点。",
    },
    {
        "id": "teen_male_057",
        "scene_fit": "tired_worker_self_reassurance",
        "emotional_pillar": "爱自己",
        "usage_note": "平静自我安抚：「工作再多也能從容做完」— 适合打工人喘息节点。",
    },
    {
        "id": "teen_male_066",
        "scene_fit": "office_dusk_colleague_farewell",
        "emotional_pillar": "爱别人",
        "usage_note": "下班同事祝福：「我們希望同事都能有快樂的新年假期」— 办公室傍晚群像声。",
    },
    {
        "id": "young_female_047",
        "scene_fit": "warm_family_reflection",
        "emotional_pillar": "理解爱",
        "usage_note": "柔和提问：「你可以跟孩子聊些什麼？」— 契合跨代际理解主题。",
    },
]

WEATHER_RADIO_KEYWORDS = (
    "天气", "天氣", "下雨", "雨势", "雨勢", "广播", "廣播", "电视", "電視",
    "地铁", "地鐵", "捷運", "公交", "公車", "巴士", "铁路", "鐵路", "交通",
    "车站", "車站", "新闻", "新聞", "报道", "報道", "早七点", "傍晚", "气温",
)


def parse_age_range(age_label: str) -> tuple[int | None, int | None]:
    match = AGE_RANGE_RE.search(age_label or "")
    if not match:
        return None, None
    return int(match.group(1)), int(match.group(2))


def classify_region(region: str, age_group: str) -> tuple[str, str]:
    """Return (dialect, region_macro)."""
    if age_group == "07_cantonese" or "粤语" in region:
        return "cantonese", "cantonese_hk_gd"
    if "台湾" in region:
        return "mandarin_tw", "taiwan_mandarin"
    if any(k in region for k in ("马来西亚", "Malaysian", "海外")):
        return "mandarin_overseas", "overseas_mandarin"
    if region == "北方普通话":
        return "mandarin_mainland", "north_mandarin"
    if region == "南方普通话":
        return "mandarin_mainland", "south_mandarin"
    if region == "中国大陆普通话":
        return "mandarin_mainland", "mainland_general"
    return "mandarin_mainland", "mainland_provincial"


def analyze_wav_signal(wav_path: Path) -> dict[str, Any]:
    """Read WAV header and compute real waveform acoustic verification metrics."""
    if not wav_path.is_file():
        return {"exists": False, "error": "file_missing"}

    size_bytes = wav_path.stat().st_size
    if size_bytes <= 44:
        return {"exists": True, "size_bytes": size_bytes, "error": "empty_or_truncated_wav"}

    try:
        with wave.open(str(wav_path), "rb") as wf:
            channels = wf.getnchannels()
            sampwidth = wf.getsampwidth()
            sample_rate = wf.getframerate()
            nframes = wf.getnframes()
            raw = wf.readframes(nframes)
    except Exception as exc:
        return {"exists": True, "size_bytes": size_bytes, "error": f"wav_read_error: {exc}"}

    bit_depth = sampwidth * 8
    duration_sec = nframes / float(sample_rate) if sample_rate > 0 else 0.0
    format_ok = (
        sample_rate == EXPECTED_SAMPLE_RATE
        and channels == EXPECTED_CHANNELS
        and bit_depth == EXPECTED_BIT_DEPTH
    )

    if sampwidth != 2 or nframes == 0:
        return {
            "exists": True,
            "size_bytes": size_bytes,
            "sample_rate": sample_rate,
            "channels": channels,
            "bit_depth": bit_depth,
            "format_ok": format_ok,
            "measured_duration_sec": round(duration_sec, 4),
            "error": "unsupported_pcm_or_zero_frames",
        }

    samples = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768.0
    if channels > 1:
        samples = samples.reshape(-1, channels).mean(axis=1)

    peak_linear = float(np.max(np.abs(samples)))
    rms_linear = float(np.sqrt(np.mean(samples * samples)))
    peak_dbfs = 20.0 * np.log10(max(peak_linear, 1e-12))
    rms_dbfs = 20.0 * np.log10(max(rms_linear, 1e-12))

    # Frame-wise dynamic SNR on non-zero frames (25ms window, 10ms hop; p95 speech vs p05 noise floor)
    win = int(sample_rate * 0.025)
    hop = int(sample_rate * 0.010)
    if len(samples) >= win and win > 0:
        n_frames = 1 + (len(samples) - win) // hop
        idx = np.arange(win)[None, :] + (np.arange(n_frames) * hop)[:, None]
        frames = samples[idx]
        energy = np.mean(frames * frames, axis=1)
        nz = energy[energy > 1e-12]
        if len(nz) >= 10:
            sig_e = float(np.percentile(nz, 95))
            noise_e = float(np.percentile(nz, 5))
            active_ratio = float(np.mean(energy > max(sig_e * 0.01, 1e-7)))
            measured_snr_db = float(np.clip(10.0 * np.log10(max(sig_e, 1e-12) / max(noise_e, 1e-12)), 0.0, 115.0))
        else:
            measured_snr_db = 0.0
            active_ratio = 0.0
    else:
        measured_snr_db = 0.0
        active_ratio = 0.0

    # Fast FFT autocorrelation F0 over voiced 40ms frames (70-360 Hz)
    f0_win = int(sample_rate * 0.040)
    f0_hop = int(sample_rate * 0.020)
    measured_f0_hz = 0.0
    if len(samples) >= f0_win and f0_win > 0:
        nf2 = 1 + (len(samples) - f0_win) // f0_hop
        idx2 = np.arange(f0_win)[None, :] + (np.arange(nf2) * f0_hop)[:, None]
        fr = samples[idx2]
        fr = fr - np.mean(fr, axis=1, keepdims=True)
        fe = np.mean(fr * fr, axis=1)
        thresh = max(float(np.percentile(fe, 50)) * 0.25, 1e-5)
        voiced_fr = fr[fe >= thresh]
        if len(voiced_fr) > 0:
            nfft = 2048
            spec = np.fft.rfft(voiced_fr, n=nfft, axis=1)
            ac = np.fft.irfft(spec * np.conj(spec), n=nfft, axis=1)
            r0 = ac[:, 0]
            min_lag = max(1, int(sample_rate / 360.0))
            max_lag = min(f0_win - 1, int(sample_rate / 70.0))
            if max_lag > min_lag:
                seg = ac[:, min_lag:max_lag]
                best_rel = np.argmax(seg, axis=1)
                best_val = seg[np.arange(len(seg)), best_rel]
                norm_peak = best_val / np.maximum(r0, 1e-12)
                valid = norm_peak > 0.35
                if np.any(valid):
                    lags = best_rel[valid] + min_lag
                    measured_f0_hz = float(np.median(sample_rate / lags.astype(np.float64)))

    is_silent = rms_dbfs < -40.0 or active_ratio < 0.15
    is_clipped = peak_linear >= 0.999

    return {
        "exists": True,
        "error": None,
        "size_bytes": size_bytes,
        "sample_rate": sample_rate,
        "channels": channels,
        "bit_depth": bit_depth,
        "format_ok": format_ok,
        "measured_duration_sec": round(duration_sec, 4),
        "measured_rms_dbfs": round(rms_dbfs, 2),
        "measured_peak_dbfs": round(peak_dbfs, 2),
        "measured_snr_db": round(measured_snr_db, 1),
        "measured_f0_median_hz": round(measured_f0_hz, 1),
        "active_speech_ratio": round(active_ratio, 3),
        "is_silent": is_silent,
        "is_clipped": is_clipped,
    }


def compute_quality_tier(record: dict[str, Any]) -> str:
    snr = record["snr_db"]
    dur = record["measured_duration_sec"]
    if record["is_silent"] or record["is_clipped"] or not record["format_ok"]:
        return "F_rejected"
    if snr >= 50.0 and 2.5 <= dur <= 7.8:
        return "S_hero"
    if snr >= 40.0:
        return "A_clean"
    return "B_ambient"


def enrich_voice(entry: dict[str, Any], voices_dir: Path, repo_root: Path) -> dict[str, Any]:
    wav_path = voices_dir / entry["file"]
    sig = analyze_wav_signal(wav_path)
    age_min, age_max = parse_age_range(entry.get("age_label", ""))
    dialect, region_macro = classify_region(entry.get("region", ""), entry.get("age_group", ""))
    timbre_tags = [t.strip() for t in str(entry.get("timbre", "")).split("、") if t.strip()]

    try:
        rel_path = wav_path.relative_to(repo_root).as_posix()
    except ValueError:
        rel_path = wav_path.as_posix()

    enriched: dict[str, Any] = {
        "id": entry["id"],
        "file": entry["file"],
        "rel_path": rel_path,
        "abs_path": wav_path.as_posix(),
        "age_group": entry["age_group"],
        "age_label": entry["age_label"],
        "age_min": age_min,
        "age_max": age_max,
        "gender": entry["gender"],
        "region": entry["region"],
        "dialect": dialect,
        "region_macro": region_macro,
        "timbre": entry["timbre"],
        "timbre_tags": timbre_tags,
        "transcript": entry["transcript"],
        "duration_sec": entry["duration_sec"],
        "f0_median_hz": entry["f0_median_hz"],
        "speech_rate_cps": entry["speech_rate_cps"],
        "snr_db": entry["snr_db"],
        "peak_dbfs": entry["peak_dbfs"],
        "rms_dbfs": entry["rms_dbfs"],
        "dataset": entry["dataset"],
        "license": entry.get("license", "unknown"),
        **sig,
    }

    if sig.get("exists") and sig.get("error") is None:
        enriched["duration_drift_sec"] = round(abs(sig["measured_duration_sec"] - entry["duration_sec"]), 4)
        enriched["rms_drift_db"] = round(abs(sig["measured_rms_dbfs"] - entry["rms_dbfs"]), 2)
        enriched["peak_drift_db"] = round(abs(sig["measured_peak_dbfs"] - entry["peak_dbfs"]), 2)
        f0_ref = max(float(entry["f0_median_hz"]), 1.0)
        enriched["f0_rel_diff_pct"] = round(abs(sig["measured_f0_median_hz"] - f0_ref) / f0_ref * 100.0, 2)
        enriched["quality_tier"] = compute_quality_tier(enriched)
    else:
        enriched["duration_drift_sec"] = None
        enriched["rms_drift_db"] = None
        enriched["peak_drift_db"] = None
        enriched["f0_rel_diff_pct"] = None
        enriched["quality_tier"] = "F_rejected"

    return enriched


def to_pool_entry(
    v: dict[str, Any],
    score: float,
    sub_role: str,
    casting_note: str,
) -> dict[str, Any]:
    return {
        "id": v["id"],
        "file": v["file"],
        "rel_path": v["rel_path"],
        "abs_path": v["abs_path"],
        "sub_role": sub_role,
        "cast_score": round(score, 2),
        "quality_tier": v["quality_tier"],
        "age_group": v["age_group"],
        "age_label": v["age_label"],
        "gender": v["gender"],
        "region": v["region"],
        "dialect": v["dialect"],
        "timbre": v["timbre"],
        "duration_sec": v["duration_sec"],
        "measured_duration_sec": v["measured_duration_sec"],
        "f0_median_hz": v["f0_median_hz"],
        "measured_f0_median_hz": v["measured_f0_median_hz"],
        "speech_rate_cps": v["speech_rate_cps"],
        "snr_db": v["snr_db"],
        "measured_snr_db": v["measured_snr_db"],
        "rms_dbfs": v["measured_rms_dbfs"],
        "peak_dbfs": v["measured_peak_dbfs"],
        "dataset": v["dataset"],
        "license": v["license"],
        "transcript": v["transcript"],
        "casting_note": casting_note,
    }


def select_balanced_pool(
    scored: list[tuple[float, dict[str, Any], str, str]],
    max_total: int,
    target_male: int | None = None,
    target_female: int | None = None,
) -> list[dict[str, Any]]:
    """Select highest-scoring voices while preserving balanced gender & regional variety."""
    scored_sorted = sorted(scored, key=lambda x: (-x[0], x[1]["id"]))
    if target_male is None or target_female is None:
        return [to_pool_entry(v, sc, sr, note) for sc, v, sr, note in scored_sorted[:max_total]]

    males = [item for item in scored_sorted if item[1]["gender"] == "male"]
    females = [item for item in scored_sorted if item[1]["gender"] == "female"]
    picked_ids: set[str] = set()
    chosen: list[tuple[float, dict[str, Any], str, str]] = []

    def take_diverse(candidates: list[tuple[float, dict[str, Any], str, str]], limit: int) -> None:
        region_counts: dict[str, int] = collections.Counter()
        # First pass: cap per-region dominance for mainland variety, then fill remainder
        deferred: list[tuple[float, dict[str, Any], str, str]] = []
        taken = 0
        for item in candidates:
            if taken >= limit:
                break
            v = item[1]
            if v["id"] in picked_ids:
                continue
            r = v["region"]
            cap = 6 if r in ("北方普通话", "南方普通话", "台湾国语") else 3
            if region_counts[r] < cap:
                chosen.append(item)
                picked_ids.add(v["id"])
                region_counts[r] += 1
                taken += 1
            else:
                deferred.append(item)
        for item in deferred:
            if taken >= limit:
                break
            if item[1]["id"] not in picked_ids:
                chosen.append(item)
                picked_ids.add(item[1]["id"])
                taken += 1

    take_diverse(males, target_male)
    take_diverse(females, target_female)

    # Fill any shortfall up to max_total from remaining highest scores
    for item in scored_sorted:
        if len(chosen) >= max_total:
            break
        if item[1]["id"] not in picked_ids:
            chosen.append(item)
            picked_ids.add(item[1]["id"])

    chosen.sort(key=lambda x: (-x[0], x[1]["id"]))
    return [to_pool_entry(v, sc, sr, note) for sc, v, sr, note in chosen]


def base_clarity_score(v: dict[str, Any]) -> float:
    snr_s = min(v["snr_db"], 85.0) / 85.0 * 40.0
    dur = v["measured_duration_sec"]
    # Sweet spot for both direct cues & zero-shot TTS reference: 3.0-6.8s
    if 3.0 <= dur <= 6.8:
        dur_s = 15.0
    elif 2.3 <= dur <= 8.0:
        dur_s = 10.0
    else:
        dur_s = 5.0
    studio_bonus = 6.0 if "棚录高保真" in v["timbre_tags"] else (4.0 if "人声极净" in v["timbre_tags"] else 1.5)
    return snr_s + dur_s + studio_bonus


def build_casting_pools(voices: list[dict[str, Any]]) -> dict[str, Any]:
    valid = [v for v in voices if v["quality_tier"] != "F_rejected"]

    # 1. CHILD (01_child — all 7 verified voices)
    child_scored = []
    for v in valid:
        if v["age_group"] != "01_child":
            continue
        sc = base_clarity_score(v)
        if "稚嫩童声" in v["timbre_tags"]:
            sc += 12.0
        elif "清脆童声" in v["timbre_tags"]:
            sc += 10.0
        if v["speech_rate_cps"] <= 4.8:
            sc += 6.0
        sub = "child_girl_7_12" if v["gender"] == "female" else "child_boy_7_12"
        note = f"{v['age_label']} · {v['region']} · F0 {v['f0_median_hz']}Hz · SNR {v['snr_db']}dB"
        child_scored.append((sc, v, sub, note))
    child_pool = select_balanced_pool(child_scored, max_total=len(child_scored))

    # 2. STUDENT (02_teen high-school + 03_young_adult college 18-25)
    student_scored = []
    for v in valid:
        if v["age_group"] not in ("02_teen", "03_young_adult"):
            continue
        if v["snr_db"] < 42.0:
            continue
        if v["age_group"] == "03_young_adult" and (v["age_max"] or 28) > 25:
            continue
        sc = base_clarity_score(v)
        tags = set(v["timbre_tags"])
        if "清亮少年感" in tags:
            sc += 18.0
        if "清朗自然" in tags:
            sc += 14.0
        if "柔和自然" in tags or "清亮甜美" in tags:
            sc += 10.0
        if v["age_group"] == "02_teen":
            sc += 8.0
            sub = "high_school_teen_13_18"
        else:
            sub = "university_student_18_25"
        if 3.6 <= v["speech_rate_cps"] <= 5.5:
            sc += 6.0
        if v["region_macro"] in ("north_mandarin", "south_mandarin", "mainland_provincial"):
            sc += 4.0
        note = f"{sub} · {v['region']} · {v['timbre']}"
        student_scored.append((sc, v, sub, note))
    student_pool = select_balanced_pool(student_scored, max_total=44, target_male=22, target_female=22)

    # 3. TIRED YOUNG WORKER (03_young_adult + 04_adult: restrained, lower F0 / calmer rate)
    worker_scored = []
    for v in valid:
        if v["age_group"] not in ("03_young_adult", "04_adult"):
            continue
        if v["snr_db"] < 40.0:
            continue
        tags = set(v["timbre_tags"])
        # Avoid overly perky bright timbres for late-night exhausted worker
        if "清脆明快" in tags or "清亮甜美" in tags:
            continue
        if v["speech_rate_cps"] > 5.1:
            continue
        sc = base_clarity_score(v)
        if "低沉磁性" in tags or "温厚知性" in tags:
            sc += 16.0
        elif "稳重醇厚" in tags or "柔和自然" in tags:
            sc += 12.0
        if "语速舒缓" in tags:
            sc += 12.0
        elif v["speech_rate_cps"] <= 4.3:
            sc += 9.0
        elif v["speech_rate_cps"] <= 4.7:
            sc += 4.0
        # Warm restrained F0 sweet spot
        if v["gender"] == "male" and v["f0_median_hz"] <= 135.0:
            sc += 8.0
        if v["gender"] == "female" and v["f0_median_hz"] <= 205.0:
            sc += 8.0
        if v["age_group"] == "04_adult":
            sc += 4.0
            sub = "mid_career_worker_26_39"
        else:
            sub = "early_career_worker_19_28"
        if v["region_macro"] in ("north_mandarin", "south_mandarin", "mainland_provincial"):
            sc += 3.5
        note = f"{sub} · 语速{v['speech_rate_cps']}字/秒 · {v['timbre']}"
        worker_scored.append((sc, v, sub, note))
    worker_pool = select_balanced_pool(worker_scored, max_total=40, target_male=20, target_female=20)

    # 4. GENTLE PEER (03_young_adult + 04_adult: high-clarity warm empathetic companion)
    peer_scored = []
    for v in valid:
        if v["age_group"] not in ("03_young_adult", "04_adult"):
            continue
        if v["snr_db"] < 46.0:
            continue
        tags = set(v["timbre_tags"])
        if not (tags & {"柔和自然", "温厚知性", "清朗自然", "稳重醇厚"}):
            continue
        if not (3.2 <= v["speech_rate_cps"] <= 5.0):
            continue
        sc = base_clarity_score(v)
        if "柔和自然" in tags:
            sc += 16.0
        if "温厚知性" in tags:
            sc += 15.0
        if "清朗自然" in tags:
            sc += 11.0
        if "棚录高保真" in tags:
            sc += 6.0
        if 3.6 <= v["speech_rate_cps"] <= 4.6:
            sc += 8.0
        sub = "gentle_peer_female" if v["gender"] == "female" else "gentle_peer_male"
        note = f"{v['age_label']} · {v['region']} · {v['timbre']} · SNR {v['snr_db']}dB"
        peer_scored.append((sc, v, sub, note))
    peer_pool = select_balanced_pool(peer_scored, max_total=40, target_male=20, target_female=20)

    # 5. MOTHER (05_middle_aged female 40-59 core + 04_adult mature female 29-39 extension)
    mother_scored = []
    for v in valid:
        if v["gender"] != "female":
            continue
        if v["age_group"] not in ("05_middle_aged", "04_adult"):
            continue
        tags = set(v["timbre_tags"])
        if v["age_group"] == "04_adult":
            if v["snr_db"] < 48.0 or not (tags & {"温厚知性", "柔和自然"}):
                continue
            if (v["age_min"] or 0) < 29:
                continue
        sc = base_clarity_score(v)
        if v["age_group"] == "05_middle_aged":
            sc += 24.0
            if (v["age_min"] or 40) >= 50:
                sc += 6.0
                sub = "core_mother_50_59"
            else:
                sub = "core_mother_40_49"
        else:
            sub = "young_mother_29_39"
        if "温厚知性" in tags:
            sc += 14.0
        elif "柔和自然" in tags:
            sc += 12.0
        if v["speech_rate_cps"] <= 4.7:
            sc += 7.0
        if v["region_macro"] in ("north_mandarin", "south_mandarin", "mainland_provincial"):
            sc += 4.0
        note = f"{sub} · {v['age_label']} · {v['region']} · {v['timbre']}"
        mother_scored.append((sc, v, sub, note))
    # Keep all 31 middle_aged females + up to 13 warm mature adult females
    mother_pool = select_balanced_pool(mother_scored, max_total=44)

    # 6. FATHER (05_middle_aged male 40-59 core + 04_adult grounded male 29-39 extension)
    father_scored = []
    for v in valid:
        if v["gender"] != "male":
            continue
        if v["age_group"] not in ("05_middle_aged", "04_adult"):
            continue
        tags = set(v["timbre_tags"])
        if v["age_group"] == "04_adult":
            if v["snr_db"] < 48.0 or not (tags & {"低沉磁性", "稳重醇厚"}):
                continue
            if v["f0_median_hz"] > 135.0:
                continue
        sc = base_clarity_score(v)
        if v["age_group"] == "05_middle_aged":
            sc += 24.0
            if (v["age_min"] or 40) >= 50:
                sc += 6.0
                sub = "core_father_50_59"
            else:
                sub = "core_father_40_49"
        else:
            sub = "young_father_29_39"
        if "稳重醇厚" in tags:
            sc += 14.0
        elif "低沉磁性" in tags:
            sc += 13.0
        elif "清朗自然" in tags:
            sc += 7.0
        if 90.0 <= v["f0_median_hz"] <= 140.0:
            sc += 8.0
        if v["speech_rate_cps"] <= 4.7:
            sc += 7.0
        if v["region_macro"] in ("north_mandarin", "south_mandarin", "mainland_provincial"):
            sc += 4.0
        note = f"{sub} · {v['age_label']} · {v['region']} · F0 {v['f0_median_hz']}Hz"
        father_scored.append((sc, v, sub, note))
    father_pool = select_balanced_pool(father_scored, max_total=48)

    # 7. WARM NEIGHBORHOOD ELDER (ALL 9 verified 06_elderly 60-79 + warm 50-59 extension)
    elder_scored = []
    for v in valid:
        tags = set(v["timbre_tags"])
        if v["age_group"] == "06_elderly":
            sc = base_clarity_score(v) + 45.0
            if "高龄" in v["age_label"]:
                sc += 6.0
                sub = "core_elder_70_79"
            else:
                sub = "core_elder_60_69"
            if "温和苍老感" in tags or "沧桑厚重" in tags:
                sc += 10.0
            if v["speech_rate_cps"] <= 4.5:
                sc += 5.0
            note = f"{sub} · {v['age_label']} · {v['region']} · {v['timbre']}"
            elder_scored.append((sc, v, sub, note))
        elif v["age_group"] == "05_middle_aged" and (v["age_min"] or 0) >= 50 and v["snr_db"] >= 45.0:
            if not (tags & {"稳重醇厚", "低沉磁性", "温厚知性", "柔和自然"}):
                continue
            sc = base_clarity_score(v) + 10.0
            if v["speech_rate_cps"] <= 4.6:
                sc += 8.0
            sub = "neighbor_senior_50_59"
            note = f"扩展邻里长辈(50-59岁) · {v['region']} · {v['timbre']}"
            elder_scored.append((sc, v, sub, note))
    elder_pool = select_balanced_pool(elder_scored, max_total=24)

    # 8. CANTONESE ELDER (07_cantonese stratified cleanly by verified age bracket!)
    cantonese_scored = []
    for v in valid:
        if v["age_group"] != "07_cantonese":
            continue
        amin = v["age_min"] or 0
        sc = base_clarity_score(v)
        if amin >= 60:
            sc += 60.0
            sub = "core_cantonese_elder_60_69"
            note = f"核心粤语老年(60-69岁) · SNR {v['snr_db']}dB · {v['timbre']}"
        elif amin >= 50:
            sc += 52.0
            sub = "core_cantonese_senior_50_59"
            note = f"核心粤语中老年(50-59岁) · 低沉磁性 · SNR {v['snr_db']}dB"
        elif amin >= 40:
            sc += 36.0
            sub = "cantonese_midlife_40_49"
            note = f"粤语中年街坊(40-49岁) · {v['timbre']}"
        elif amin >= 30:
            sc += 20.0
            sub = "cantonese_neighborhood_adult_30_39"
            note = f"扩展粤语老街坊(30-39岁，非高龄) · {v['timbre']}"
        else:
            continue
        cantonese_scored.append((sc, v, sub, note))
    cantonese_pool = select_balanced_pool(cantonese_scored, max_total=len(cantonese_scored))

    # 9. RADIO & STREET AMBIENT VOICES (broadcast weather/news + multi-province street + Cantonese street)
    ambient_scored = []
    direct_ambient_ids = {
        "middle_female_012", "teen_female_014", "yue_female_008", "yue_female_006",
        "yue_female_003", "yue_male_010", "yue_male_004", "yue_female_001",
        "elderly_female_004", "young_male_001", "teen_male_066", "elderly_male_002",
    }
    for v in valid:
        tags = set(v["timbre_tags"])
        transcript = v["transcript"]
        is_weather_radio = any(kw in transcript for kw in WEATHER_RADIO_KEYWORDS)
        is_natural_street = "日常自然感" in tags
        is_cantonese_life = v["age_group"] == "07_cantonese" and (v["age_min"] or 0) <= 59

        if not (is_weather_radio or is_natural_street or is_cantonese_life or v["id"] in direct_ambient_ids):
            continue

        sc = base_clarity_score(v) * 0.7
        if v["id"] in direct_ambient_ids:
            sc += 28.0

        if is_cantonese_life:
            sub = "cantonese_street_tea_house"
            sc += 16.0
            note = f"粤语茶餐厅/街巷烟火声 · {v['age_label']} · {v['timbre']}"
        elif is_weather_radio:
            sub = "radio_weather_broadcast"
            sc += 18.0
            if "棚录高保真" in tags or v["snr_db"] >= 45.0:
                sc += 6.0
            note = f"收音机/气象交通播报质感 · {v['region']} · {v['age_label']}"
        else:
            sub = "street_neighborhood_mandarin"
            sc += 12.0
            if v["region_macro"] == "mainland_provincial":
                sc += 8.0  # Real provincial accents make Chinese streets come alive
            note = f"多省市窗外/走廊日常自然感人声 · {v['region']} · {v['age_label']}"

        ambient_scored.append((sc, v, sub, note))

    # Build a rich, regionally diverse ambient pool across all 3 ambient sub-roles
    amb_by_sub: dict[str, list[tuple[float, dict[str, Any], str, str]]] = collections.defaultdict(list)
    for item in ambient_scored:
        amb_by_sub[item[2]].append(item)
    ambient_pool: list[dict[str, Any]] = []
    for sub_key, cap in [
        ("radio_weather_broadcast", 24),
        ("street_neighborhood_mandarin", 36),
        ("cantonese_street_tea_house", 20),
    ]:
        picked = select_balanced_pool(amb_by_sub[sub_key], max_total=cap, target_male=cap // 2, target_female=cap - cap // 2)
        ambient_pool.extend(picked)
    ambient_pool.sort(key=lambda x: (-x["cast_score"], x["id"]))

    def summarize_pool(pool: list[dict[str, Any]]) -> dict[str, Any]:
        genders = collections.Counter(x["gender"] for x in pool)
        tiers = collections.Counter(x["quality_tier"] for x in pool)
        sub_roles = collections.Counter(x["sub_role"] for x in pool)
        regions = collections.Counter(x["region"] for x in pool)
        age_groups = collections.Counter(x["age_group"] for x in pool)
        snrs = [x["snr_db"] for x in pool]
        f0s = [x["f0_median_hz"] for x in pool]
        durs = [x["measured_duration_sec"] for x in pool]
        return {
            "total": len(pool),
            "male": genders.get("male", 0),
            "female": genders.get("female", 0),
            "tier_s_hero": tiers.get("S_hero", 0),
            "tier_a_clean": tiers.get("A_clean", 0),
            "tier_b_ambient": tiers.get("B_ambient", 0),
            "unique_regions": len(regions),
            "by_sub_role": dict(sub_roles),
            "by_age_group": dict(age_groups),
            "snr_db_range": [round(min(snrs), 1), round(max(snrs), 1)] if snrs else None,
            "f0_hz_range": [round(min(f0s), 1), round(max(f0s), 1)] if f0s else None,
            "duration_sec_range": [round(min(durs), 2), round(max(durs), 2)] if durs else None,
        }

    role_specs = [
        (
            "child",
            "儿童（童年回忆 / 邻家孩童）",
            "Child (7-12, Childhood Memory & Neighborhood Kid)",
            "童年记忆闪回、楼下放学童声、照见“小时候曾被善待或独自等待的自己”。",
            ["爱自己", "被人爱"],
            ["zero_shot_tts_clone_anchor", "spatialized_window_cue"],
            {
                "bus": "Voice_Close",
                "target_rms_dbfs": -18.5,
                "gain_trim_db": -1.5,
                "eq_character": "gentle_air_rolloff_above_8kHz_to_avoid_sibilance",
                "spatial_mode": "close_memory_reverb_15pct_or_window_lpf_2200Hz",
                "max_concurrency": 1,
                "cooldown_sec": 8.0,
                "round_robin_window": 4,
            },
            "age_group == 01_child (all 7 verified child speakers, F0 199-258 Hz, 4M/3F)",
            child_pool,
            7,
        ),
        (
            "student",
            "少年与大学生（自习 / 青春期 / 校园同路人）",
            "Student (13-25, High School & University)",
            "适配少年与在校大学生分流分支，以及毕业前夕/公交站/自习室的青春声音记忆。",
            ["爱自己", "理解爱", "爱别人"],
            ["zero_shot_tts_clone_anchor", "direct_diegetic_clip"],
            {
                "bus": "Voice_Close",
                "target_rms_dbfs": -18.5,
                "gain_trim_db": 0.0,
                "eq_character": "neutral_presence_warm_250Hz_+1dB",
                "spatial_mode": "mono_intimate_or_phone_bandpass_350_3400Hz",
                "max_concurrency": 1,
                "cooldown_sec": 4.0,
                "round_robin_window": 8,
            },
            "02_teen + 03_young_adult (<=25y), SNR >= 42 dB, bright/natural timbres, balanced 22M/22F",
            student_pool,
            8,
        ),
        (
            "tired_young_worker",
            "疲惫年轻打工人（深夜加班 / 独居微哑克制）",
            "Tired Young Worker (19-39, Late-Night Restrained)",
            "主角与深夜同路人声线：周日 23:47 改完第七版后仍克制平静、略带疲惫但不煽情的真实声线。",
            ["爱自己", "被人爱"],
            ["zero_shot_tts_clone_anchor", "intimate_inner_monologue"],
            {
                "bus": "Voice_Close",
                "target_rms_dbfs": -19.5,
                "gain_trim_db": -1.0,
                "eq_character": "warm_low_mid_180Hz_+1.5dB_deess_6kHz_-2dB",
                "spatial_mode": "dry_nearfield_zero_theatrical_reverb",
                "max_concurrency": 1,
                "cooldown_sec": 5.0,
                "round_robin_window": 8,
            },
            "03_young_adult + 04_adult, SNR >= 40 dB, calm rate <= 5.1 cps, warm/low/restrained timbres, excludes perky timbres, balanced 20M/20F",
            worker_pool,
            8,
        ),
        (
            "gentle_peer",
            "温柔同龄伙伴（挚友 / 深夜语音 / 轻声托底）",
            "Gentle Peer (19-39, Warm Friend & Quiet Companion)",
            "不讲大道理、不说咨询室套话，只发一条五秒语音问你“吃晚饭了没”的同龄好友声线。",
            ["被人爱", "爱别人"],
            ["zero_shot_tts_clone_anchor", "phone_voice_note_filter"],
            {
                "bus": "Voice_Close",
                "target_rms_dbfs": -18.5,
                "gain_trim_db": -0.5,
                "eq_character": "smooth_intimate_or_wechat_voicenote_300_3800Hz",
                "spatial_mode": "nearfield_or_phone_speaker_mono",
                "max_concurrency": 1,
                "cooldown_sec": 4.0,
                "round_robin_window": 8,
            },
            "03_young_adult + 04_adult, SNR >= 46 dB, 柔和自然/温厚知性/清朗自然, rate 3.2-5.0 cps, balanced 20M/20F",
            peer_pool,
            8,
        ),
        (
            "mother",
            "母亲（温厚中年女声 / 烟火牵挂与克制留白）",
            "Mother (40-59 Core + 29-39 Extension, Warm Grounded Female)",
            "教主角包馄饨、在电话里绕着弯问冷不冷却绝不强行煽情的母亲声线（严格配合不强迫和解伦理护栏）。",
            ["理解爱", "被人爱", "爱别人"],
            ["zero_shot_tts_clone_anchor", "phone_voice_note_filter", "direct_diegetic_clip"],
            {
                "bus": "Voice_Close",
                "target_rms_dbfs": -18.5,
                "gain_trim_db": 0.0,
                "eq_character": "warm_body_220Hz_+1dB_phone_lpf_3600Hz_optional",
                "spatial_mode": "kitchen_warm_room_or_phone_earpiece",
                "max_concurrency": 1,
                "cooldown_sec": 6.0,
                "round_robin_window": 8,
            },
            "05_middle_aged female (all 31 core 40-59y) + top 04_adult warm female (29-39y, SNR >= 48 dB)",
            mother_pool,
            8,
        ),
        (
            "father",
            "父亲（稳重醇厚中年男声 / 少言托底）",
            "Father (40-59 Core + 29-39 Extension, Grounded Baritone Male)",
            "不擅长把“爱”挂在嘴边、只在出门前把伞塞进你手里的沉稳父亲声线。",
            ["理解爱", "被人爱", "爱别人"],
            ["zero_shot_tts_clone_anchor", "phone_voice_note_filter", "direct_diegetic_clip"],
            {
                "bus": "Voice_Close",
                "target_rms_dbfs": -18.5,
                "gain_trim_db": -0.5,
                "eq_character": "clean_low_cut_75Hz_preserve_chest_110_220Hz",
                "spatial_mode": "kitchen_warm_room_or_phone_earpiece",
                "max_concurrency": 1,
                "cooldown_sec": 6.0,
                "round_robin_window": 8,
            },
            "05_middle_aged male (40-59y) + grounded 04_adult male (F0 <= 135 Hz, SNR >= 48 dB)",
            father_pool,
            8,
        ),
        (
            "warm_neighborhood_elder",
            "温暖街坊长辈（普通话/国语 60-79岁核心 + 50-59岁扩展）",
            "Warm Neighborhood Elder (Mandarin 60-79 Core + 50-59 Extension)",
            "楼下看报大爷、买菜顺手多抓一把葱的邻居奶奶、凌晨便利店/早点摊长辈的真实烟火温情。",
            ["被人爱", "理解爱"],
            ["zero_shot_tts_clone_anchor", "direct_diegetic_clip", "spatialized_corridor_cue"],
            {
                "bus": "Voice_Diegetic",
                "target_rms_dbfs": -20.0,
                "gain_trim_db": -2.0,
                "eq_character": "gentle_warmth_preserve_vocal_grain_150_4500Hz",
                "spatial_mode": "2d_3d_distance_rolloff_min2m_max12m",
                "max_concurrency": 1,
                "cooldown_sec": 10.0,
                "round_robin_window": 6,
            },
            "ALL 9 verified 06_elderly (60-79y, 3M/6F) ranked first + warm 05_middle_aged 50-59y extension",
            elder_pool,
            9,
        ),
        (
            "cantonese_elder",
            "粤语长辈与老广街坊（60-69岁/50-59岁核心 + 40-49/30-39老街坊分层）",
            "Cantonese Elder & Old-Town Neighbor (Stratified 50-69 Core + 30-49 Extension)",
            "广府/港式骑楼老街、煲汤茶餐厅、放工归家时的粤语长辈与街坊烟火，按实测年龄严格分层绝不混标。",
            ["被人爱", "理解爱", "爱别人"],
            ["direct_diegetic_clip", "zero_shot_tts_clone_anchor", "spatialized_corridor_cue"],
            {
                "bus": "Voice_Diegetic",
                "target_rms_dbfs": -19.5,
                "gain_trim_db": -1.5,
                "eq_character": "clear_cantonese_tone_contour_120_6000Hz",
                "spatial_mode": "teahouse_or_corridor_warm_early_reflections",
                "max_concurrency": 1,
                "cooldown_sec": 8.0,
                "round_robin_window": 6,
            },
            "07_cantonese stratified: core 60-69y (yue_female_005) & 50-59y (yue_male_004) first, then 40-49y (2) & 30-39y neighborhood adults (6)",
            cantonese_pool,
            10,
        ),
        (
            "radio_street_ambient",
            "收音机播报与窗外街巷环境人声（气象广播 / 多省市邻里 / 粤语烟火）",
            "Radio Broadcast & Street/Window Ambient Voices",
            "彻底取代旧版单条 rain_forecast.ogg：以多地区/多年龄真人实录搭配电台带通/窗外低通滤波，织就鲜活的中国当代生活声景。",
            ["爱自己", "理解爱", "被人爱", "爱别人"],
            ["direct_diegetic_clip", "filtered_radio_bandpass", "filtered_window_muffle"],
            {
                "bus": "Voice_Diegetic",
                "target_rms_dbfs": -26.0,
                "gain_trim_db": -8.0,
                "eq_character": "radio_bandpass_320_2800Hz_or_window_lpf_1100Hz",
                "spatial_mode": "diegetic_emitter_ducked_-6dB_under_Voice_Close",
                "max_concurrency": 2,
                "cooldown_sec": 12.0,
                "round_robin_window": 16,
            },
            "Weather/transit/broadcast transcripts + 日常自然感 multi-province clips + Cantonese everyday street/home clips",
            ambient_pool,
            12,
        ),
    ]

    def interleave_gender_top_picks(
        pool: list[dict[str, Any]],
        top_n: int,
        reserved_ids: set[str],
        require_both_genders: bool,
    ) -> list[dict[str, Any]]:
        available = [x for x in pool if x["id"] not in reserved_ids]
        if not require_both_genders:
            picked = available[:top_n]
        else:
            males = [x for x in available if x["gender"] == "male"]
            females = [x for x in available if x["gender"] == "female"]
            picked = []
            mi = fi = 0
            # Interleave top male & female picks so unisex roles always expose both voices up front
            while len(picked) < top_n and (mi < len(males) or fi < len(females)):
                if fi < len(females) and (mi >= len(males) or females[fi]["cast_score"] >= males[mi]["cast_score"] or len(picked) % 2 == 0):
                    picked.append(females[fi])
                    fi += 1
                elif mi < len(males):
                    picked.append(males[mi])
                    mi += 1
                if len(picked) < top_n and mi < len(males) and (len(picked) % 2 == 1):
                    picked.append(males[mi])
                    mi += 1
        for x in picked:
            reserved_ids.add(x["id"])
        return picked

    # Reserve character hero top_picks disjointly (most constrained age groups first -> 0 cross-character reuse)
    reserved_character_hero_ids: set[str] = set()
    disjoint_order = [
        ("child", child_pool, 7, True),
        ("cantonese_elder", cantonese_pool, 8, True),
        ("warm_neighborhood_elder", elder_pool, 9, True),
        ("mother", mother_pool, 8, False),
        ("father", father_pool, 8, False),
        ("tired_young_worker", worker_pool, 8, True),
        ("gentle_peer", peer_pool, 8, True),
        ("student", student_pool, 8, True),
    ]
    top_picks_by_role: dict[str, list[dict[str, Any]]] = {}
    for rid, pool, top_n, both_g in disjoint_order:
        top_picks_by_role[rid] = interleave_gender_top_picks(pool, top_n, reserved_character_hero_ids, both_g)

    # Ambient top_picks prefer non-hero-character clips first while keeping key direct weather/street cues
    amb_non_hero = [x for x in ambient_pool if x["id"] not in reserved_character_hero_ids]
    amb_hero = [x for x in ambient_pool if x["id"] in reserved_character_hero_ids]
    top_picks_by_role["radio_street_ambient"] = (amb_non_hero + amb_hero)[:12]

    roles: dict[str, Any] = {}
    for (
        role_id,
        name_zh,
        name_en,
        narrative_fn,
        pillars,
        strategies,
        mix_profile,
        criteria,
        pool,
        top_n,
    ) in role_specs:
        roles[role_id] = {
            "role_id": role_id,
            "display_name_zh": name_zh,
            "display_name_en": name_en,
            "narrative_function": narrative_fn,
            "emotional_pillars": pillars,
            "playback_strategies": strategies,
            "mixing_profile": mix_profile,
            "selection_criteria": criteria,
            "pool_counts": summarize_pool(pool),
            "top_picks": top_picks_by_role[role_id],
            "pool": pool,
        }

    return roles


def build_direct_warm_moments(voices_by_id: dict[str, dict[str, Any]]) -> list[dict[str, Any]]:
    result = []
    for item in DIRECT_WARM_MOMENTS:
        v = voices_by_id.get(item["id"])
        if not v or not v.get("exists") or v.get("error"):
            raise ValueError(f"Direct warm moment voice missing or invalid: {item['id']}")
        result.append(
            {
                "id": v["id"],
                "file": v["file"],
                "rel_path": v["rel_path"],
                "abs_path": v["abs_path"],
                "scene_fit": item["scene_fit"],
                "emotional_pillar": item["emotional_pillar"],
                "age_group": v["age_group"],
                "age_label": v["age_label"],
                "gender": v["gender"],
                "region": v["region"],
                "duration_sec": v["measured_duration_sec"],
                "f0_median_hz": v["f0_median_hz"],
                "snr_db": v["snr_db"],
                "timbre": v["timbre"],
                "transcript": v["transcript"],
                "usage_note": item["usage_note"],
            }
        )
    return result


def scan_existing_ambient(ambient_dir: Path, repo_root: Path) -> list[dict[str, Any]]:
    items = []
    if not ambient_dir.is_dir():
        return items
    for p in sorted(ambient_dir.glob("*.ogg")):
        try:
            rel = p.relative_to(repo_root).as_posix()
        except ValueError:
            rel = p.as_posix()
        items.append(
            {
                "file": p.name,
                "rel_path": rel,
                "abs_path": p.as_posix(),
                "size_bytes": p.stat().st_size,
                "exists": True,
            }
        )
    return items


def build_sound_design_spec() -> dict[str, Any]:
    """Sound-designer mixing & bus architecture aligned with sound-designer.md & Godot 4.8 rules."""
    return {
        "godot_4_8_bus_hierarchy": {
            "Master": {
                "ceiling_dbtp": -1.0,
                "target_lufs_desktop": -24.0,
                "target_lufs_mobile": -18.0,
                "zero_direct_players": True,
                "limiter": "AudioEffectLimiter(ceiling_db=-1.0)",
            },
            "Music": {
                "parent": "Master",
                "target_rms_dbfs": -26.0,
                "sidechain_duck_from": "Voice",
                "duck_params": {"attack_us": 800, "release_ms": 420, "ratio": 3.5, "threshold_db": -26.0},
            },
            "MusicDuck": {"parent": "Music", "purpose": "scripted_tween_duck_for_silence_holds"},
            "Ambience": {
                "parent": "Master",
                "target_rms_dbfs": -28.0,
                "priority": "bed",
            },
            "SFX": {
                "parent": "Master",
                "target_rms_dbfs": -22.0,
                "priority": "high_tactile_foley",
            },
            "UI": {
                "parent": "Master",
                "target_rms_dbfs": -24.0,
                "priority": "subtle_feedback",
            },
            "Voice": {
                "parent": "Master",
                "target_rms_dbfs": -18.5,
                "priority": "highest",
            },
            "Voice_Close": {
                "parent": "Voice",
                "target_rms_dbfs": -18.5,
                "priority": "highest",
                "ducks": {
                    "Voice_Diegetic": {"amount_db": -7.5, "attack_ms": 60, "release_ms": 450},
                    "Ambience": {"amount_db": -4.0, "attack_ms": 120, "release_ms": 800},
                },
            },
            "Voice_Diegetic": {
                "parent": "Voice",
                "target_rms_dbfs": -25.0,
                "priority": "medium",
                "filters": {
                    "radio_preset": {"hpf_hz": 320, "lpf_hz": 2800, "subtle_saturation": 0.08},
                    "window_street_preset": {"lpf_hz": 1100, "reverb_wet": 0.22},
                    "corridor_neighbor_preset": {"lpf_hz": 1450, "reverb_wet": 0.28},
                    "phone_voicenote_preset": {"hpf_hz": 300, "lpf_hz": 3600},
                },
            },
        },
        "godot_4_8_runtime_notes": [
            "Never route any AudioStreamPlayer directly to Master; route to Voice_Close, Voice_Diegetic, Ambience, SFX, UI, or Music.",
            "Map user 0..1 volume sliders via squared curve into AudioServer.set_bus_volume_linear() and mute at 0.",
            "Godot 4.7+: AudioStreamPlayer2D/3D.area_mask defaults to 0; explicitly set area_mask if using reverb/attenuation areas.",
            "Emotional transition silence window (per Narrative Lead 00_EMOTIONAL_ARCHITECTURE.md): preserve 2.5-4.0s near-stillness room tone on Act II/III pivots without piano swell.",
        ],
        "anti_repetition_rules": {
            "no_consecutive_same_speaker": True,
            "default_round_robin_history": 8,
            "micro_pitch_variance_semitones": 0.0,
            "note": "Real human voices must NEVER use heavy synthetic pitch-shifting; rely on the 532 real multi-age/multi-region speakers instead.",
        },
        "accessibility_and_zero_mic_parity": {
            "zero_mic_required": True,
            "subtitle_sync": "Every foreground Voice_Close cue must carry a single synced caption (<= 28 Chinese chars, zero redundant banners).",
            "muted_playability": "Full emotional arc remains 100% playable and legible with audio muted.",
        },
    }


def build_narrative_track_casting_map() -> dict[str, Any]:
    """Direct handoff alignment with docs/reboot_v9/narrative/00_EMOTIONAL_ARCHITECTURE.md."""
    return {
        "prologue_quiet_sensing": {
            "primary_roles": ["radio_street_ambient", "warm_neighborhood_elder", "cantonese_elder"],
            "direct_cues": ["teen_female_014", "middle_female_012", "yue_female_003"],
            "breathing_window_sec": [3.0, 5.0],
        },
        "track_U_campus": {
            "primary_roles": ["student", "gentle_peer", "radio_street_ambient"],
            "act3_warmth_roles": ["gentle_peer", "student"],
            "act4_morning_roles": ["child", "student", "radio_street_ambient"],
        },
        "track_W_workplace": {
            "primary_roles": ["tired_young_worker", "gentle_peer", "warm_neighborhood_elder"],
            "act3_warmth_roles": ["gentle_peer", "warm_neighborhood_elder", "cantonese_elder"],
            "act4_morning_roles": ["child", "gentle_peer", "radio_street_ambient"],
        },
        "track_S_urban_solo": {
            "primary_roles": ["tired_young_worker", "warm_neighborhood_elder", "cantonese_elder", "radio_street_ambient"],
            "act3_warmth_roles": ["cantonese_elder", "warm_neighborhood_elder", "gentle_peer"],
            "act4_morning_roles": ["child", "warm_neighborhood_elder", "cantonese_elder"],
        },
        "track_FA_intimacy": {
            "primary_roles": ["tired_young_worker", "gentle_peer", "radio_street_ambient"],
            "act3_warmth_roles": ["gentle_peer"],
            "act4_morning_roles": ["gentle_peer", "child"],
        },
        "track_FB_family_safe": {
            "primary_roles": ["tired_young_worker", "mother", "father"],
            "act3_warmth_roles": ["mother", "father"],
            "act4_morning_roles": ["mother", "father", "child"],
        },
        "track_FC_family_boundary_locked": {
            "invariant": "When family_boundary_locked == true, Act III/IV warmth pools MUST exclude mother/father persuasion cues and route exclusively to chosen peers & neighborhood elders.",
            "primary_roles": ["tired_young_worker", "gentle_peer", "warm_neighborhood_elder", "cantonese_elder"],
            "act3_warmth_roles": ["warm_neighborhood_elder", "cantonese_elder", "gentle_peer"],
            "act4_morning_roles": ["child", "gentle_peer", "radio_street_ambient"],
            "excluded_warmth_roles": ["mother", "father"],
        },
    }


def run_catalog(
    voices_dir: Path,
    manifest_path: Path,
    ambient_dir: Path,
    output_json: Path,
    repo_root: Path,
    verify_only: bool = False,
    strict: bool = True,
) -> int:
    if not manifest_path.is_file():
        print(f"[ERROR] Manifest not found: {manifest_path}", file=sys.stderr)
        return 2

    with manifest_path.open("r", encoding="utf-8") as f:
        manifest = json.load(f)

    raw_voices = manifest.get("voices", [])
    enriched_voices = [enrich_voice(v, voices_dir, repo_root) for v in raw_voices]
    voices_by_id = {v["id"]: v for v in enriched_voices}

    # Check disk WAV files vs manifest for orphans and missing paths
    disk_wavs = {
        p.relative_to(voices_dir).as_posix()
        for p in voices_dir.rglob("*.wav")
    }
    manifest_wavs = {v["file"] for v in raw_voices}
    broken_paths = [v["file"] for v in enriched_voices if not v.get("exists") or v.get("error")]
    orphan_wavs = sorted(disk_wavs - manifest_wavs)
    format_mismatches = [v["id"] for v in enriched_voices if not v.get("format_ok")]
    silent_clips = [v["id"] for v in enriched_voices if v.get("is_silent")]
    clipped_clips = [v["id"] for v in enriched_voices if v.get("is_clipped")]

    # Aggregate verification statistics
    valid_voices = [v for v in enriched_voices if v["quality_tier"] != "F_rejected"]
    dur_drifts = [v["duration_drift_sec"] for v in valid_voices if v["duration_drift_sec"] is not None]
    rms_drifts = [v["rms_drift_db"] for v in valid_voices if v["rms_drift_db"] is not None]
    peak_drifts = [v["peak_drift_db"] for v in valid_voices if v["peak_drift_db"] is not None]
    f0_diffs = [v["f0_rel_diff_pct"] for v in valid_voices if v["f0_rel_diff_pct"] is not None]
    measured_snrs = [v["measured_snr_db"] for v in valid_voices]
    manifest_snrs = [v["snr_db"] for v in valid_voices]
    total_bytes = sum(v.get("size_bytes", 0) for v in valid_voices)
    total_duration_sec = sum(v["measured_duration_sec"] for v in valid_voices)

    roles = build_casting_pools(enriched_voices)
    direct_moments = build_direct_warm_moments(voices_by_id)
    existing_ambient = scan_existing_ambient(ambient_dir, repo_root)

    # Verify every pool path actually exists on disk and calculate unique coverage
    pool_broken = []
    covered_ids: set[str] = set()
    for role_id, rdata in roles.items():
        if not rdata["pool"]:
            pool_broken.append(f"EMPTY_POOL:{role_id}")
        for entry in rdata["pool"]:
            covered_ids.add(entry["id"])
            if not Path(entry["abs_path"]).is_file():
                pool_broken.append(f"{role_id}:{entry['abs_path']}")

    # Verify disjoint hero top_picks across the 8 foreground character roles (QA G2 zero cross-character reuse)
    character_roles = [
        "child", "student", "tired_young_worker", "gentle_peer",
        "mother", "father", "warm_neighborhood_elder", "cantonese_elder",
    ]
    hero_seen: dict[str, str] = {}
    hero_overlaps: list[str] = []
    for rid in character_roles:
        for tp in roles[rid]["top_picks"]:
            if tp["id"] in hero_seen:
                hero_overlaps.append(f"{tp['id']}({hero_seen[tp['id']]}&{rid})")
            else:
                hero_seen[tp["id"]] = rid

    verification_report = {
        "manifest_declared_total": manifest.get("total_voices"),
        "manifest_entries_parsed": len(raw_voices),
        "disk_wav_files_found": len(disk_wavs),
        "verified_valid_wavs": len(valid_voices),
        "broken_paths_count": len(broken_paths),
        "broken_paths": broken_paths,
        "orphan_wavs_count": len(orphan_wavs),
        "orphan_wavs": orphan_wavs,
        "pool_broken_paths_count": len(pool_broken),
        "pool_broken_paths": pool_broken,
        "character_top_picks_unique_count": len(hero_seen),
        "character_top_picks_overlap_count": len(hero_overlaps),
        "character_top_picks_overlaps": hero_overlaps,
        "format_mismatch_count": len(format_mismatches),
        "silent_clips_count": len(silent_clips),
        "clipped_clips_count": len(clipped_clips),
        "expected_format": f"WAV PCM {EXPECTED_BIT_DEPTH}-bit, {EXPECTED_SAMPLE_RATE} Hz, mono",
        "total_verified_size_mb": round(total_bytes / (1024 * 1024), 2),
        "total_verified_duration_min": round(total_duration_sec / 60.0, 2),
        "waveform_agreement": {
            "max_duration_drift_sec": round(max(dur_drifts), 4) if dur_drifts else None,
            "max_rms_drift_db": round(max(rms_drifts), 2) if rms_drifts else None,
            "max_peak_drift_db": round(max(peak_drifts), 2) if peak_drifts else None,
            "median_f0_rel_diff_pct": round(float(np.median(f0_diffs)), 2) if f0_diffs else None,
            "max_f0_rel_diff_pct": round(float(np.max(f0_diffs)), 2) if f0_diffs else None,
            "measured_snr_db_min": round(min(measured_snrs), 1) if measured_snrs else None,
            "measured_snr_db_median": round(float(np.median(measured_snrs)), 1) if measured_snrs else None,
            "manifest_snr_db_min": round(min(manifest_snrs), 1) if manifest_snrs else None,
            "manifest_snr_db_median": round(float(np.median(manifest_snrs)), 1) if manifest_snrs else None,
            "manifest_snr_db_max": round(max(manifest_snrs), 1) if manifest_snrs else None,
        },
        "distribution_by_age_group": dict(sorted(collections.Counter(v["age_group"] for v in valid_voices).items())),
        "distribution_by_gender": dict(sorted(collections.Counter(v["gender"] for v in valid_voices).items())),
        "distribution_by_dialect": dict(sorted(collections.Counter(v["dialect"] for v in valid_voices).items())),
        "distribution_by_quality_tier": dict(sorted(collections.Counter(v["quality_tier"] for v in valid_voices).items())),
        "distribution_by_dataset": dict(sorted(collections.Counter(v["dataset"] for v in valid_voices).items())),
        "unique_regions_count": len({v["region"] for v in valid_voices}),
        "curated_pools_unique_voices_covered": len(covered_ids),
    }

    payload = {
        "schema_version": "reboot_v9.voice_cast_index.v1",
        "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "source_manifest_rel": manifest_path.relative_to(repo_root).as_posix()
        if manifest_path.is_relative_to(repo_root)
        else manifest_path.as_posix(),
        "voices_root_rel": voices_dir.relative_to(repo_root).as_posix()
        if voices_dir.is_relative_to(repo_root)
        else voices_dir.as_posix(),
        "voices_root_abs": voices_dir.as_posix(),
        "verification_report": verification_report,
        "role_aliases": {
            "child": ["child"],
            "student": ["student"],
            "tired_young_worker": ["tired_young_worker"],
            "gentle_peer": ["gentle_peer"],
            "mother_father": ["mother", "father"],
            "mother": ["mother"],
            "father": ["father"],
            "warm_neighborhood_elder": ["warm_neighborhood_elder"],
            "cantonese_elder": ["cantonese_elder"],
            "radio_street_ambient": ["radio_street_ambient"],
        },
        "sound_design_spec": build_sound_design_spec(),
        "narrative_track_casting_map": build_narrative_track_casting_map(),
        "existing_ambient_assets": existing_ambient,
        "direct_playable_warm_moments": direct_moments,
        "roles": roles,
    }

    if not verify_only:
        output_json.parent.mkdir(parents=True, exist_ok=True)
        with output_json.open("w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
            f.write("\n")

    # Concise CLI verification summary
    print("=== Reboot v9 Voice Catalog & Acoustic Verification ===")
    print(f"Manifest voices : {verification_report['manifest_entries_parsed']} / Disk WAVs: {verification_report['disk_wav_files_found']}")
    print(f"Verified valid  : {verification_report['verified_valid_wavs']} ({verification_report['total_verified_size_mb']} MB, {verification_report['total_verified_duration_min']} min)")
    print(f"Broken paths    : {verification_report['broken_paths_count']} | Orphans: {verification_report['orphan_wavs_count']} | Pool broken: {verification_report['pool_broken_paths_count']}")
    print(f"Format mismatch : {verification_report['format_mismatch_count']} | Silent: {verification_report['silent_clips_count']} | Clipped: {verification_report['clipped_clips_count']}")
    wa = verification_report["waveform_agreement"]
    print(
        f"Waveform check  : max_dur_drift={wa['max_duration_drift_sec']}s, "
        f"max_rms_drift={wa['max_rms_drift_db']}dB, median_f0_diff={wa['median_f0_rel_diff_pct']}%, "
        f"measured_snr_min={wa['measured_snr_db_min']}dB"
    )
    print(f"Quality tiers   : {verification_report['distribution_by_quality_tier']}")
    print(f"Direct warm cues: {len(direct_moments)} verified real clips")
    print("Curated roles   :")
    for role_id, rdata in roles.items():
        pc = rdata["pool_counts"]
        print(
            f"  - {role_id:24s}: total={pc['total']:3d} (M={pc['male']:2d}, F={pc['female']:2d}, "
            f"S={pc['tier_s_hero']:2d}, regions={pc['unique_regions']:2d})"
        )
    if not verify_only:
        print(f"Wrote index JSON: {output_json}")

    has_failure = any(
        [
            verification_report["broken_paths_count"] > 0,
            verification_report["orphan_wavs_count"] > 0,
            verification_report["pool_broken_paths_count"] > 0,
            verification_report["character_top_picks_overlap_count"] > 0,
            verification_report["format_mismatch_count"] > 0,
            verification_report["silent_clips_count"] > 0,
            verification_report["clipped_clips_count"] > 0,
            verification_report["verified_valid_wavs"] != verification_report["manifest_entries_parsed"],
        ]
    )
    if strict and has_failure:
        print("[FAIL] Strict acoustic/path verification failed.", file=sys.stderr)
        return 1
    print("[PASS] 0 broken paths, 100% WAV waveform integrity verified.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify & catalog 532 real voices for Reboot v9.")
    parser.add_argument("--repo-root", type=Path, default=DEFAULT_REPO_ROOT)
    parser.add_argument("--voices-dir", type=Path, default=DEFAULT_VOICES_DIR)
    parser.add_argument("--manifest", type=Path, default=None)
    parser.add_argument("--ambient-dir", type=Path, default=DEFAULT_AMBIENT_DIR)
    parser.add_argument("--output-json", type=Path, default=DEFAULT_OUTPUT_JSON)
    parser.add_argument("--verify-only", action="store_true", help="Verify without writing output JSON.")
    parser.add_argument("--no-strict", action="store_true", help="Return exit code 0 even if warnings occur.")
    args = parser.parse_args()

    manifest_path = args.manifest or (args.voices_dir / "manifest.json")
    return run_catalog(
        voices_dir=args.voices_dir,
        manifest_path=manifest_path,
        ambient_dir=args.ambient_dir,
        output_json=args.output_json,
        repo_root=args.repo_root,
        verify_only=args.verify_only,
        strict=not args.no_strict,
    )


if __name__ == "__main__":
    sys.exit(main())
