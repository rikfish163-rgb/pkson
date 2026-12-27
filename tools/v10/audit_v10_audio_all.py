#!/usr/bin/env python3
"""v10 Comprehensive Audio Provenance, Acoustic Quality & Disclosure Compliance Auditor.

Zero-dependency Python 3 (stdlib + ffmpeg) verifier for 《给明天留一份》 v9 + v10 audio.

Checks:
  1) Audits all 6 v9 + v10 audio manifests together:
       - v9:  voice_manifest.json, hero_lines_manifest.json, foley_bgm_manifest.json
       - v10: v10_radio_voice_manifest.json, v10_hero_lines_manifest.json, v10_foley_manifest.json
     Missing v10 manifests are gracefully recorded as in-flight unless --require-all-v10 is passed.
  2) Verifies 100% disk coverage across game/assets/audio/ (0 unaudited OGGs, 0 unsupported audio files)
     and 0 raw WAV files anywhere under game/.
  3) Decodes every OGG from disk via ffmpeg PCM + EBU R128 true-peak analysis:
       - 0 silent files, 0 clipped files, true peak <= -1.0 dBTP (and sample peak <= -1.0 dBFS)
       - Active signal ratio, minimum duration, and DC offset checks.
  4) Verifies packaged OGG SHA-256, upstream WAV existence & SHA-256, and strict license provenance
     (CC0 1.0 / Apache-2.0 for voices, CC0/Apache-2.0 or studio-original CC0 for foley/ambient/BGM),
     plus cross-check against assets/audio/voices/manifest.json when present.
  5) Verifies all 7 canonical age/Cantonese groups (01_child..07_cantonese) are richly represented.
  6) Supports --self-test, --require-all-v10, and --json [PATH|-].
     Exits 0 iff blockers == 0, else 1.
"""

from __future__ import annotations

import argparse
from array import array
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import hashlib
import json
import math
import operator
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from typing import Any
import wave


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_GAME_DIR = REPO_ROOT / "game"
DEFAULT_AUDIO_DATA_DIR = DEFAULT_GAME_DIR / "data" / "audio"
DEFAULT_AUDIO_DIR = DEFAULT_GAME_DIR / "assets" / "audio"
DEFAULT_CORPUS_MANIFEST = REPO_ROOT / "assets" / "audio" / "voices" / "manifest.json"

V9_MANIFEST_NAMES: tuple[str, ...] = (
    "voice_manifest.json",
    "hero_lines_manifest.json",
    "foley_bgm_manifest.json",
)
V10_MANIFEST_NAMES: tuple[str, ...] = (
    "v10_radio_voice_manifest.json",
    "v10_hero_lines_manifest.json",
    "v10_foley_manifest.json",
)

CANONICAL_AGE_GROUPS: tuple[str, ...] = (
    "01_child",
    "02_teen",
    "03_young_adult",
    "04_adult",
    "05_middle_aged",
    "06_elderly",
    "07_cantonese",
)

MAX_TRUE_PEAK_DBTP = -1.0
VOICE_RMS_MIN_DBFS = -38.0
BED_RMS_MIN_DBFS = -44.0
SFX_RMS_MIN_DBFS = -44.0
ACTIVE_FRAME_FLOOR_DBFS = -50.0
MIN_ACTIVE_RATIO = 0.20
SFX_MIN_ACTIVE_RATIO = 0.08
MIN_DURATION_SEC = 0.25
SFX_MIN_DURATION_SEC = 0.04
MAX_DC_OFFSET = 0.015
CLIP_SAMPLE_THRESHOLD = 32735  # |x| >= 0.999 of 32768
CLIP_MIN_CONSECUTIVE = 4
MIN_FILE_BYTES = 512
DEFAULT_MIN_PER_AGE_GROUP = 5
DECODE_SAMPLE_RATE = 24000

UNSUPPORTED_GAME_AUDIO_EXTS = frozenset({".mp3", ".flac", ".m4a", ".aac", ".opus", ".aiff", ".aif", ".wma"})

ALLOWED_VOICE_LICENSES = frozenset({"cc0 1.0", "cc0-1.0", "apache-2.0"})
STUDIO_CC0_RE = re.compile(
    r"^(?:cc0(?:[\s\-]+1\.0)?(?:\s*/\s*(?:procedural|original)\s+studio.*)?|apache-2\.0)$",
    re.IGNORECASE,
)

SECTION_SPECS: tuple[tuple[str, str | None], ...] = (
    ("voices", None),
    ("lines", "hero_line"),
    ("hero_lines", "hero_line"),
    ("radio_voices", "radio_voice"),
    ("radio_clips", "radio_voice"),
    ("life_voices", "radio_voice"),
    ("entries", None),
    ("items", None),
    ("cues", None),
    ("clips", None),
    ("assets", None),
    ("ambient_assets", "ambient_loop"),
    ("sfx_assets", "tactile_sfx"),
    ("music_stems", "music_stem"),
    ("bgm", "music_stem"),
    ("stems", "music_stem"),
    ("foley_sfx", "tactile_foley"),
    ("foley", "tactile_foley"),
    ("sfx", "tactile_sfx"),
    ("anchors", "anchor"),
    ("hero_anchors", "anchor"),
    ("beds", "bed"),
    ("ambient_beds", "bed"),
    ("direct", "direct"),
    ("direct_warm", "direct"),
    ("direct_clips", "direct"),
)

PATH_KEYS = ("res_path", "ogg_path", "rel_path", "path", "file")
TRUE_PEAK_SUMMARY_RE = re.compile(r"True peak:\s+Peak:\s*([+-]?\d+(?:\.\d+)?)\s*dBFS", re.MULTILINE)
TRUE_PEAK_FRAME_RE = re.compile(r"\bTPK:\s*([+-]?\d+(?:\.\d+)?)\s*dBFS")
INTEGRATED_LUFS_RE = re.compile(r"Integrated loudness:\s+I:\s*([+-]?\d+(?:\.\d+)?)\s*LUFS", re.MULTILINE)


def git_identity(repo_root: Path) -> tuple[str, bool]:
    sha = "unknown"
    dirty = True
    try:
        sha = subprocess.check_output(
            ["git", "-C", str(repo_root), "rev-parse", "HEAD"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        status = subprocess.check_output(
            ["git", "-C", str(repo_root), "status", "--porcelain"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        dirty = bool(status)
    except Exception:
        pass
    return sha, dirty


def atomic_write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def find_ffmpeg() -> str:
    local_bin = Path.home() / ".local" / "bin" / "ffmpeg"
    if local_bin.is_file():
        return str(local_bin)
    found = shutil.which("ffmpeg")
    if found:
        return found
    raise RuntimeError("ffmpeg binary not found in ~/.local/bin/ffmpeg or PATH")


def normalize_license(raw: str) -> str:
    return " ".join(raw.strip().lower().split())


def is_valid_voice_license(raw: str) -> bool:
    return normalize_license(raw) in ALLOWED_VOICE_LICENSES


def is_valid_non_voice_license(raw: str) -> bool:
    norm = normalize_license(raw)
    if not norm:
        return False
    return bool(STUDIO_CC0_RE.match(norm))


def decode_and_measure_ogg(path: Path, ffmpeg_bin: str) -> dict[str, Any]:
    """Decode audio via ffmpeg to mono s16le PCM and measure EBU R128 true peak + waveform metrics."""
    proc = subprocess.run(
        [
            ffmpeg_bin,
            "-hide_banner",
            "-nostats",
            "-i",
            str(path),
            "-af",
            "ebur128=peak=true",
            "-f",
            "s16le",
            "-acodec",
            "pcm_s16le",
            "-ac",
            "1",
            "-ar",
            str(DECODE_SAMPLE_RATE),
            "-",
        ],
        capture_output=True,
        check=False,
    )
    stderr_text = proc.stderr.decode("utf-8", errors="replace")
    if proc.returncode != 0 or not proc.stdout:
        tail = stderr_text.strip().splitlines()[-1] if stderr_text.strip() else "no stderr"
        raise RuntimeError(f"ffmpeg decode failed (rc={proc.returncode}): {tail}")

    pcm_bytes = proc.stdout
    usable_len = len(pcm_bytes) - (len(pcm_bytes) % 2)
    if usable_len <= 0:
        raise RuntimeError("ffmpeg produced 0 PCM samples")

    samples = array("h")
    samples.frombytes(pcm_bytes[:usable_len])
    if sys.byteorder != "little":
        samples.byteswap()

    metrics = measure_pcm_samples(samples, DECODE_SAMPLE_RATE)

    tp_match = TRUE_PEAK_SUMMARY_RE.search(stderr_text)
    if tp_match:
        true_peak_dbtp = float(tp_match.group(1))
    else:
        frame_matches = TRUE_PEAK_FRAME_RE.findall(stderr_text)
        true_peak_dbtp = float(frame_matches[-1]) if frame_matches else metrics["peak_dbfs"]

    lufs_match = INTEGRATED_LUFS_RE.search(stderr_text)
    integrated_lufs = float(lufs_match.group(1)) if lufs_match else None

    metrics["true_peak_dbtp"] = round(true_peak_dbtp, 2)
    metrics["integrated_lufs"] = round(integrated_lufs, 2) if integrated_lufs is not None else None
    return metrics


def measure_pcm_samples(samples: array, sample_rate: int) -> dict[str, Any]:
    total = len(samples)
    if total == 0 or sample_rate <= 0:
        return {
            "duration_sec": 0.0,
            "rms_dbfs": -120.0,
            "peak_dbfs": -120.0,
            "active_ratio": 0.0,
            "dc_offset": 0.0,
            "clip_runs": 0,
            "clipped_samples": 0,
        }

    scale = 32768.0
    scale_sq = scale * scale
    dur = total / float(sample_rate)

    min_val = min(samples)
    max_val = max(samples)
    peak_abs = max(abs(min_val), abs(max_val))
    peak_norm = peak_abs / scale
    peak_dbfs = 20.0 * math.log10(max(peak_norm, 1e-9))

    sum_sq = sum(map(operator.mul, samples, samples))
    rms_norm = math.sqrt(sum_sq / (total * scale_sq))
    rms_dbfs = 20.0 * math.log10(max(rms_norm, 1e-9))

    dc_offset = abs(sum(samples) / (total * scale))

    # 20ms frame active signal ratio against ACTIVE_FRAME_FLOOR_DBFS (-50 dBFS)
    win = max(1, int(sample_rate * 0.02))
    n_win = total // win
    floor_rms_norm = 10.0 ** (ACTIVE_FRAME_FLOOR_DBFS / 20.0)
    if n_win <= 0:
        active_ratio = 1.0 if rms_norm > floor_rms_norm else 0.0
    else:
        win_sq_threshold = (floor_rms_norm * floor_rms_norm) * win * scale_sq
        active_windows = 0
        for start in range(0, n_win * win, win):
            chunk = samples[start : start + win]
            if sum(map(operator.mul, chunk, chunk)) > win_sq_threshold:
                active_windows += 1
        active_ratio = active_windows / float(n_win)

    # Fast-path clipping check: only iterate per sample if peak touches clip threshold
    clip_runs = 0
    clipped_samples = 0
    if peak_abs >= CLIP_SAMPLE_THRESHOLD:
        run_len = 0
        for sample in samples:
            if sample >= CLIP_SAMPLE_THRESHOLD or sample <= -CLIP_SAMPLE_THRESHOLD:
                clipped_samples += 1
                run_len += 1
            else:
                if run_len >= CLIP_MIN_CONSECUTIVE:
                    clip_runs += 1
                run_len = 0
        if run_len >= CLIP_MIN_CONSECUTIVE:
            clip_runs += 1

    return {
        "duration_sec": round(dur, 4),
        "rms_dbfs": round(rms_dbfs, 2),
        "peak_dbfs": round(peak_dbfs, 2),
        "active_ratio": round(active_ratio, 4),
        "dc_offset": round(dc_offset, 5),
        "clip_runs": clip_runs,
        "clipped_samples": clipped_samples,
    }


def resolve_audio_path(raw_path: str, game_dir: Path, repo_root: Path) -> Path:
    if raw_path.startswith("res://"):
        return (game_dir / raw_path[len("res://") :]).resolve()
    candidate = Path(raw_path)
    if candidate.is_absolute():
        return candidate.resolve()
    in_game = (game_dir / candidate).resolve()
    if in_game.exists():
        return in_game
    in_repo = (repo_root / candidate).resolve()
    if in_repo.exists():
        return in_repo
    return in_game


def resolve_source_path(raw_path: str, game_dir: Path, repo_root: Path) -> Path:
    if raw_path.startswith("res://"):
        return (game_dir / raw_path[len("res://") :]).resolve()
    candidate = Path(raw_path)
    if candidate.is_absolute():
        return candidate.resolve()
    in_repo = (repo_root / candidate).resolve()
    if in_repo.exists():
        return in_repo
    in_game = (game_dir / candidate).resolve()
    if in_game.exists():
        return in_game
    return in_repo


def extract_manifest_entries(manifest: Any, manifest_name: str, tier: str) -> list[dict[str, Any]]:
    """Extract all audio asset entries from v9 or v10 manifest JSON structures."""
    entries: list[dict[str, Any]] = []
    if isinstance(manifest, list):
        for row in manifest:
            if isinstance(row, dict):
                item = dict(row)
                item["_manifest"] = manifest_name
                item["_section"] = "root_list"
                item["_tier"] = tier
                entries.append(item)
        return entries
    if not isinstance(manifest, dict):
        return entries

    consumed_keys: set[str] = set()
    for sec_key, default_cat in SECTION_SPECS:
        val = manifest.get(sec_key)
        if val is None:
            continue
        consumed_keys.add(sec_key)
        if isinstance(val, list):
            for row in val:
                if isinstance(row, dict):
                    item = dict(row)
                    if default_cat and not item.get("category"):
                        item["category"] = default_cat
                    item["_manifest"] = manifest_name
                    item["_section"] = sec_key
                    item["_tier"] = tier
                    entries.append(item)
        elif isinstance(val, dict):
            for k, row in val.items():
                if isinstance(row, dict):
                    item = dict(row)
                    item.setdefault("id", k)
                    if default_cat and not item.get("category"):
                        item["category"] = default_cat
                    item["_manifest"] = manifest_name
                    item["_section"] = sec_key
                    item["_tier"] = tier
                    entries.append(item)

    # Forward-compatible fallback for any additional top-level list of audio-entry dicts in v10 manifests
    for key, val in manifest.items():
        if key in consumed_keys or not isinstance(val, list) or not val:
            continue
        if all(isinstance(row, dict) and any(pk in row for pk in PATH_KEYS) for row in val):
            for row in val:
                item = dict(row)
                item["_manifest"] = manifest_name
                item["_section"] = key
                item["_tier"] = tier
                entries.append(item)

    return entries


def load_corpus_license_index(corpus_manifest_path: Path, repo_root: Path) -> dict[Path, dict[str, str]]:
    """Load assets/audio/voices/manifest.json into resolved_wav_path -> {license, dataset, age_group}."""
    index: dict[Path, dict[str, str]] = {}
    if not corpus_manifest_path.is_file():
        return index
    try:
        raw = json.loads(corpus_manifest_path.read_text(encoding="utf-8"))
    except Exception:
        return index
    corpus_dir = corpus_manifest_path.parent
    voices = raw.get("voices") if isinstance(raw, dict) else None
    if not isinstance(voices, list):
        return index
    for row in voices:
        if not isinstance(row, dict):
            continue
        rel = str(row.get("file") or "").strip()
        if not rel:
            continue
        wav_path = (corpus_dir / rel).resolve()
        index[wav_path] = {
            "id": str(row.get("id") or ""),
            "license": str(row.get("license") or ""),
            "dataset": str(row.get("dataset") or ""),
            "age_group": str(row.get("age_group") or ""),
        }
    return index


def classify_entry(entry: dict[str, Any], res_path: str) -> tuple[str, bool, bool, bool, bool, bool]:
    """Return (category, is_sfx, is_music_or_amb, is_bed, is_radio, is_voice)."""
    raw_cat = str(
        entry.get("category")
        or entry.get("tier")
        or entry.get("asset_type")
        or ""
    ).strip().lower()
    norm_path = res_path.lower()
    has_radio_meta = bool(entry.get("radio_channels") or entry.get("selection_bucket"))
    is_radio = (
        any(tok in raw_cat for tok in ("radio_voice", "radio_clip", "radio"))
        or "/radio_and_life/" in norm_path
        or has_radio_meta
    )
    if raw_cat:
        cat = raw_cat
    elif is_radio:
        cat = "radio_voice"
    else:
        cat = str(entry.get("_section") or "voice").lower()
    is_sfx = any(tok in cat for tok in ("sfx", "foley")) or "/sfx/" in norm_path or "/foley/" in norm_path
    is_music_or_amb = (
        (any(tok in cat for tok in ("music", "bgm", "ambient")) and "bed" not in cat and "voice" not in cat)
        or "/music/" in norm_path
        or "/ambient/" in norm_path
    )
    is_bed = (any(tok in cat for tok in ("bed", "crowd")) or "/beds/" in norm_path) and not is_radio
    is_voice = not (is_sfx or is_music_or_amb)
    return cat, is_sfx, is_music_or_amb, is_bed, is_radio, is_voice


def infer_age_group(entry: dict[str, Any], res_path: str, src_path: str) -> str:
    explicit = str(entry.get("age_group") or "").strip()
    if explicit:
        return explicit
    for candidate in (src_path, res_path):
        for ag in CANONICAL_AGE_GROUPS:
            if f"/{ag}/" in candidate or candidate.startswith(f"{ag}/"):
                return ag
    return ""


def audit_disclosure_files(game_dir: Path) -> dict[str, Any]:
    disclosure_path = game_dir / "AI_DISCLOSURE.md"
    licenses_path = game_dir / "ASSETS_LICENSES.md"
    disclosure_exists = disclosure_path.is_file()
    licenses_exists = licenses_path.is_file()
    markers = {
        "mentions_cc0": False,
        "mentions_apache_2": False,
        "mentions_f5_tts": False,
        "mentions_zero_mic": False,
        "mentions_v10": False,
    }
    if disclosure_exists:
        text = disclosure_path.read_text(encoding="utf-8", errors="replace")
        lower = text.lower()
        markers["mentions_cc0"] = "cc0" in lower
        markers["mentions_apache_2"] = "apache-2.0" in lower
        markers["mentions_f5_tts"] = "f5-tts" in lower or "f5_tts" in lower
        markers["mentions_zero_mic"] = "zero-mic" in lower or "record_audio" in lower
        markers["mentions_v10"] = "v10" in lower
    return {
        "ai_disclosure_path": str(disclosure_path),
        "ai_disclosure_exists": disclosure_exists,
        "assets_licenses_path": str(licenses_path),
        "assets_licenses_exists": licenses_exists,
        "markers": markers,
    }


def scan_disk_audio(game_dir: Path, audio_dir: Path) -> tuple[set[Path], list[Path], list[Path]]:
    """Return (disk_oggs_in_audio_dir, unsupported_audio_in_audio_dir, raw_wavs_in_game)."""
    disk_oggs: set[Path] = set()
    unsupported: list[Path] = []
    if audio_dir.is_dir():
        for root, dirs, files in os.walk(audio_dir):
            dirs[:] = sorted(d for d in dirs if d != ".godot")
            for fname in sorted(files):
                fpath = (Path(root) / fname).resolve()
                ext = fpath.suffix.lower()
                if ext == ".ogg":
                    disk_oggs.add(fpath)
                elif ext in UNSUPPORTED_GAME_AUDIO_EXTS:
                    unsupported.append(fpath)

    raw_wavs: list[Path] = []
    if game_dir.is_dir():
        for root, dirs, files in os.walk(game_dir):
            dirs[:] = sorted(d for d in dirs if d != ".godot")
            for fname in sorted(files):
                if fname.lower().endswith(".wav"):
                    raw_wavs.append((Path(root) / fname).resolve())

    return disk_oggs, unsupported, raw_wavs


def audit_all(
    *,
    game_dir: Path,
    repo_root: Path,
    audio_dir: Path | None = None,
    audio_data_dir: Path | None = None,
    custom_manifests: list[Path] | None = None,
    corpus_manifest_path: Path | None = None,
    require_all_v10: bool = False,
    check_disk_coverage: bool = True,
    max_true_peak_dbtp: float = MAX_TRUE_PEAK_DBTP,
    min_per_age_group: int = DEFAULT_MIN_PER_AGE_GROUP,
    workers: int = 8,
) -> dict[str, Any]:
    game_dir = game_dir.resolve()
    repo_root = repo_root.resolve()
    resolved_audio_dir = (audio_dir or (game_dir / "assets" / "audio")).resolve()
    resolved_data_dir = (audio_data_dir or (game_dir / "data" / "audio")).resolve()
    resolved_corpus_manifest = (corpus_manifest_path or (repo_root / "assets" / "audio" / "voices" / "manifest.json")).resolve()

    ffmpeg_bin = find_ffmpeg()
    corpus_index = load_corpus_license_index(resolved_corpus_manifest, repo_root)

    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    manifest_statuses: list[dict[str, Any]] = []
    in_flight_manifests: list[str] = []
    entries: list[dict[str, Any]] = []

    if custom_manifests:
        targets: list[tuple[Path, str]] = [
            (mp.resolve(), "v10" if mp.name.startswith("v10_") else "v9")
            for mp in custom_manifests
        ]
        custom_mode = True
    else:
        targets = [(resolved_data_dir / name, "v9") for name in V9_MANIFEST_NAMES] + [
            (resolved_data_dir / name, "v10") for name in V10_MANIFEST_NAMES
        ]
        custom_mode = False

    for mp, tier in targets:
        if not mp.is_file():
            if tier == "v10" and not custom_mode and not require_all_v10:
                in_flight_manifests.append(mp.name)
                manifest_statuses.append({
                    "manifest": mp.name,
                    "path": str(mp),
                    "tier": tier,
                    "status": "in_flight",
                    "entries": 0,
                })
            else:
                rule = "V10_MISSING_V10_MANIFEST" if tier == "v10" else "V10_MISSING_V9_MANIFEST"
                blockers.append({
                    "rule": rule,
                    "location": str(mp),
                    "detail": f"Required {tier} audio manifest not found: {mp}",
                })
                manifest_statuses.append({
                    "manifest": mp.name,
                    "path": str(mp),
                    "tier": tier,
                    "status": "missing",
                    "entries": 0,
                })
            continue

        try:
            raw_data = json.loads(mp.read_text(encoding="utf-8"))
        except Exception as exc:
            blockers.append({
                "rule": "V10_INVALID_MANIFEST_JSON",
                "location": str(mp),
                "detail": f"Failed to parse JSON in '{mp.name}': {exc}",
            })
            manifest_statuses.append({
                "manifest": mp.name,
                "path": str(mp),
                "tier": tier,
                "status": "invalid_json",
                "entries": 0,
            })
            continue

        m_entries = extract_manifest_entries(raw_data, mp.name, tier)
        if not m_entries:
            blockers.append({
                "rule": "V10_EMPTY_MANIFEST",
                "location": str(mp),
                "detail": f"Manifest '{mp.name}' contains 0 audio entries.",
            })
            manifest_statuses.append({
                "manifest": mp.name,
                "path": str(mp),
                "tier": tier,
                "status": "empty",
                "entries": 0,
            })
            continue

        manifest_statuses.append({
            "manifest": mp.name,
            "path": str(mp),
            "tier": tier,
            "status": "audited",
            "entries": len(m_entries),
        })
        entries.extend(m_entries)

    # Prepare entry contexts & gather unique disk OGGs / source files to hash & decode once
    parsed_entries: list[dict[str, Any]] = []
    unique_ogg_paths: set[Path] = set()
    unique_source_paths: set[Path] = set()
    audited_disk_paths: set[Path] = set()

    for idx, entry in enumerate(entries):
        eid = str(
            entry.get("id")
            or entry.get("cue_id")
            or entry.get("asset_id")
            or entry.get("voice_id")
            or f"entry_{idx}"
        )
        manifest_name = str(entry.get("_manifest") or "")
        res_path = str(
            entry.get("res_path")
            or entry.get("ogg_path")
            or entry.get("rel_path")
            or entry.get("path")
            or entry.get("file")
            or ""
        ).strip()
        src_path = str(
            entry.get("source_wav")
            or entry.get("source_wav_rel")
            or entry.get("source_path")
            or entry.get("source_rel")
            or ""
        ).strip()

        if not res_path:
            blockers.append({
                "rule": "V10_MISSING_PATH",
                "id": eid,
                "manifest": manifest_name,
                "detail": "Manifest entry is missing res_path/ogg_path/rel_path/path field.",
            })
            continue

        disk_path = resolve_audio_path(res_path, game_dir, repo_root)
        cat, is_sfx, is_music_or_amb, is_bed, is_radio, is_voice = classify_entry(entry, res_path)
        age_group = infer_age_group(entry, res_path, src_path) if is_voice else ""
        char_id = str(
            entry.get("speaker_branch_id")
            or entry.get("character_id")
            or entry.get("branch_id")
            or ""
        ).strip()

        if not disk_path.is_file():
            blockers.append({
                "rule": "V10_FILE_NOT_FOUND",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "resolved": str(disk_path),
                "detail": f"Audio file does not exist on disk: {disk_path}",
            })
            continue

        audited_disk_paths.add(disk_path)
        fsize = disk_path.stat().st_size
        if fsize < MIN_FILE_BYTES:
            blockers.append({
                "rule": "V10_FILE_TOO_SMALL",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "bytes": fsize,
                "detail": f"Audio file suspiciously tiny ({fsize} bytes < {MIN_FILE_BYTES}).",
            })
            continue

        unique_ogg_paths.add(disk_path)
        src_disk: Path | None = None
        if src_path:
            src_disk = resolve_source_path(src_path, game_dir, repo_root)
            if src_disk.is_file():
                unique_source_paths.add(src_disk)

        parsed_entries.append({
            "id": eid,
            "manifest": manifest_name,
            "tier": str(entry.get("_tier") or ""),
            "section": str(entry.get("_section") or ""),
            "entry": entry,
            "res_path": res_path,
            "disk_path": disk_path,
            "size_bytes": fsize,
            "src_path": src_path,
            "src_disk": src_disk,
            "category": cat,
            "is_sfx": is_sfx,
            "is_music_or_amb": is_music_or_amb,
            "is_bed": is_bed,
            "is_radio": is_radio,
            "is_voice": is_voice,
            "age_group": age_group,
            "char_id": char_id,
        })

    # Decode & hash each unique OGG in parallel
    ogg_analysis: dict[Path, dict[str, Any]] = {}
    max_workers = max(1, min(workers, os.cpu_count() or 4, max(1, len(unique_ogg_paths))))

    def _analyze_ogg(p: Path) -> tuple[Path, dict[str, Any]]:
        actual_sha = sha256_file(p)
        try:
            metrics = decode_and_measure_ogg(p, ffmpeg_bin)
            return p, {"ok": True, "sha256": actual_sha, "metrics": metrics}
        except Exception as exc:
            return p, {"ok": False, "sha256": actual_sha, "error": str(exc)}

    with ThreadPoolExecutor(max_workers=max_workers) as pool:
        for p, info in pool.map(_analyze_ogg, sorted(unique_ogg_paths)):
            ogg_analysis[p] = info

    source_sha_cache: dict[Path, str] = {}
    if unique_source_paths:
        src_workers = max(1, min(workers, os.cpu_count() or 4, len(unique_source_paths)))
        with ThreadPoolExecutor(max_workers=src_workers) as pool:
            for p, digest in pool.map(lambda sp: (sp, sha256_file(sp)), sorted(unique_source_paths)):
                source_sha_cache[p] = digest

    # Evaluate every entry against provenance, acoustic, license, and cross-character rules
    results: list[dict[str, Any]] = []
    counts_by_category: dict[str, int] = {}
    license_counts: dict[str, int] = {}
    source_type_counts: dict[str, int] = {}
    age_group_stats: dict[str, dict[str, Any]] = {
        ag: {"entries": 0, "unique_oggs": set(), "unique_source_wavs": set(), "manifests": set()}
        for ag in CANONICAL_AGE_GROUPS
    }
    extra_age_groups: set[str] = set()
    char_by_asset: dict[str, set[str]] = {}
    char_by_source: dict[str, set[str]] = {}
    anchor_files: set[str] = set()
    bed_files: set[str] = set()

    silent_count = 0
    clipped_count = 0
    true_peak_violations = 0
    upstream_wav_verified = 0
    decoded_ok_entries = 0
    max_observed_true_peak_dbtp: float | None = None
    min_observed_rms_dbfs: float | None = None

    for ctx in parsed_entries:
        eid = ctx["id"]
        manifest_name = ctx["manifest"]
        entry = ctx["entry"]
        res_path = ctx["res_path"]
        disk_path: Path = ctx["disk_path"]
        src_path = ctx["src_path"]
        src_disk: Path | None = ctx["src_disk"]
        cat = ctx["category"]
        is_sfx = ctx["is_sfx"]
        is_music_or_amb = ctx["is_music_or_amb"]
        is_bed = ctx["is_bed"]
        is_radio = ctx["is_radio"]
        is_voice = ctx["is_voice"]
        age_group = ctx["age_group"]
        char_id = ctx["char_id"]

        counts_by_category[cat] = counts_by_category.get(cat, 0) + 1
        src_type = str(entry.get("source_type") or "").strip()
        if src_type:
            source_type_counts[src_type] = source_type_counts.get(src_type, 0) + 1

        # Track age/Cantonese groups for voice entries
        if is_voice:
            if age_group in age_group_stats:
                grp = age_group_stats[age_group]
                grp["entries"] += 1
                grp["unique_oggs"].add(str(disk_path))
                if src_path:
                    grp["unique_source_wavs"].add(src_path)
                grp["manifests"].add(manifest_name)
            elif age_group:
                extra_age_groups.add(age_group)
            else:
                blockers.append({
                    "rule": "V10_MISSING_AGE_GROUP_FIELD",
                    "id": eid,
                    "manifest": manifest_name,
                    "path": res_path,
                    "detail": "Voice entry lacks canonical age_group (01_child..07_cantonese).",
                })

            # Cross-character / anchor-vs-bed isolation
            norm_asset = str(disk_path)
            if is_bed:
                bed_files.add(norm_asset)
                if src_path:
                    bed_files.add(src_path)
            elif "anchor" in cat:
                anchor_files.add(norm_asset)
                if src_path:
                    anchor_files.add(src_path)

            if char_id and not is_bed and not is_radio:
                char_by_asset.setdefault(norm_asset, set()).add(char_id)
                is_direct_placeholder = cat == "direct" and char_id.startswith("direct_")
                if src_path and not is_direct_placeholder:
                    char_by_source.setdefault(src_path, set()).add(char_id)

        # Packaged OGG SHA-256 verification
        ogg_info = ogg_analysis[disk_path]
        actual_sha = ogg_info["sha256"]
        expected_sha = str(entry.get("sha256") or entry.get("ogg_sha256") or "").strip().lower()
        if not expected_sha:
            blockers.append({
                "rule": "V10_MISSING_SHA256",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "detail": "Manifest entry lacks mandatory packaged OGG sha256 digest.",
            })
        elif actual_sha != expected_sha:
            blockers.append({
                "rule": "V10_SHA256_MISMATCH",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "expected": expected_sha,
                "actual": actual_sha,
                "detail": "Packaged OGG SHA-256 does not match manifest digest.",
            })

        # License provenance verification
        lic_primary = str(entry.get("license") or "").strip()
        lic_source = str(entry.get("source_license") or "").strip()
        effective_license = lic_source or lic_primary
        if not effective_license:
            blockers.append({
                "rule": "V10_MISSING_LICENSE",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "detail": "Manifest entry lacks mandatory license / source_license provenance field.",
            })
        else:
            license_counts[effective_license] = license_counts.get(effective_license, 0) + 1
            if lic_primary and lic_source and normalize_license(lic_primary) != normalize_license(lic_source):
                blockers.append({
                    "rule": "V10_LICENSE_FIELD_CONFLICT",
                    "id": eid,
                    "manifest": manifest_name,
                    "path": res_path,
                    "license": lic_primary,
                    "source_license": lic_source,
                    "detail": f"Conflicting license ('{lic_primary}') vs source_license ('{lic_source}').",
                })
            if is_voice:
                if not is_valid_voice_license(effective_license):
                    blockers.append({
                        "rule": "V10_INVALID_VOICE_LICENSE",
                        "id": eid,
                        "manifest": manifest_name,
                        "path": res_path,
                        "license": effective_license,
                        "detail": f"Voice license '{effective_license}' is not in allowed set (CC0 1.0, Apache-2.0).",
                    })
            else:
                if not is_valid_non_voice_license(effective_license):
                    blockers.append({
                        "rule": "V10_INVALID_LICENSE",
                        "id": eid,
                        "manifest": manifest_name,
                        "path": res_path,
                        "license": effective_license,
                        "detail": f"Non-voice asset license '{effective_license}' is not CC0/Apache-2.0 or studio-original CC0.",
                    })

        # Upstream WAV & SHA-256 verification
        expected_src_sha = str(entry.get("source_wav_sha256") or entry.get("source_sha256") or "").strip().lower()
        if is_voice:
            if not src_path:
                blockers.append({
                    "rule": "V10_MISSING_SOURCE_WAV",
                    "id": eid,
                    "manifest": manifest_name,
                    "path": res_path,
                    "detail": "Voice entry lacks upstream source_wav / source_wav_rel reference.",
                })
            elif src_disk is None or not src_disk.is_file():
                blockers.append({
                    "rule": "V10_SOURCE_WAV_NOT_FOUND",
                    "id": eid,
                    "manifest": manifest_name,
                    "source_path": src_path,
                    "resolved": str(src_disk) if src_disk else "",
                    "detail": f"Referenced upstream source WAV missing on disk: {src_path}",
                })
            else:
                if src_disk.suffix.lower() != ".wav":
                    blockers.append({
                        "rule": "V10_SOURCE_NOT_WAV",
                        "id": eid,
                        "manifest": manifest_name,
                        "source_path": src_path,
                        "detail": f"Voice upstream source must be a WAV file, got '{src_disk.suffix}'.",
                    })
                if not expected_src_sha:
                    blockers.append({
                        "rule": "V10_MISSING_SOURCE_SHA256",
                        "id": eid,
                        "manifest": manifest_name,
                        "source_path": src_path,
                        "detail": "Voice entry lacks mandatory source_wav_sha256 / source_sha256 digest.",
                    })
                else:
                    actual_src_sha = source_sha_cache[src_disk]
                    if actual_src_sha != expected_src_sha:
                        blockers.append({
                            "rule": "V10_SOURCE_SHA256_MISMATCH",
                            "id": eid,
                            "manifest": manifest_name,
                            "source_path": src_path,
                            "expected": expected_src_sha,
                            "actual": actual_src_sha,
                            "detail": "Upstream WAV SHA-256 does not match manifest digest.",
                        })
                    else:
                        upstream_wav_verified += 1

                # Cross-check against master 532-voice corpus manifest when indexed
                corpus_row = corpus_index.get(src_disk)
                if corpus_row and effective_license:
                    corpus_lic = corpus_row.get("license", "")
                    if corpus_lic and normalize_license(corpus_lic) != normalize_license(effective_license):
                        blockers.append({
                            "rule": "V10_CORPUS_LICENSE_MISMATCH",
                            "id": eid,
                            "manifest": manifest_name,
                            "source_path": src_path,
                            "manifest_license": effective_license,
                            "corpus_license": corpus_lic,
                            "detail": f"Declared license '{effective_license}' conflicts with corpus license '{corpus_lic}'.",
                        })
        elif src_path and expected_src_sha:
            if src_disk is None or not src_disk.is_file():
                blockers.append({
                    "rule": "V10_SOURCE_ASSET_NOT_FOUND",
                    "id": eid,
                    "manifest": manifest_name,
                    "source_path": src_path,
                    "detail": f"Referenced source audio missing on disk: {src_path}",
                })
            else:
                actual_src_sha = source_sha_cache[src_disk]
                if actual_src_sha != expected_src_sha:
                    blockers.append({
                        "rule": "V10_SOURCE_SHA256_MISMATCH",
                        "id": eid,
                        "manifest": manifest_name,
                        "source_path": src_path,
                        "expected": expected_src_sha,
                        "actual": actual_src_sha,
                        "detail": "Source audio SHA-256 does not match manifest digest.",
                    })

        # Acoustic check from real ffmpeg PCM + EBU R128 true peak decode
        if not ogg_info["ok"]:
            blockers.append({
                "rule": "V10_DECODE_ERROR",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "detail": f"Failed to decode OGG via ffmpeg: {ogg_info['error']}",
            })
            continue

        metrics = ogg_info["metrics"]
        decoded_ok_entries += 1
        tp_val = metrics["true_peak_dbtp"]
        rms_val = metrics["rms_dbfs"]
        if max_observed_true_peak_dbtp is None or tp_val > max_observed_true_peak_dbtp:
            max_observed_true_peak_dbtp = tp_val
        if min_observed_rms_dbfs is None or rms_val < min_observed_rms_dbfs:
            min_observed_rms_dbfs = rms_val

        min_dur = SFX_MIN_DURATION_SEC if is_sfx else MIN_DURATION_SEC
        rms_floor = SFX_RMS_MIN_DBFS if is_sfx else (
            BED_RMS_MIN_DBFS if (is_bed or is_radio or is_music_or_amb) else VOICE_RMS_MIN_DBFS
        )
        min_active = SFX_MIN_ACTIVE_RATIO if is_sfx else MIN_ACTIVE_RATIO

        if metrics["duration_sec"] < min_dur:
            blockers.append({
                "rule": "V10_DURATION_TOO_SHORT",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "duration_sec": metrics["duration_sec"],
                "min_duration_sec": min_dur,
                "detail": f"Audio duration {metrics['duration_sec']}s < {min_dur}s.",
            })
        if rms_val < rms_floor:
            silent_count += 1
            blockers.append({
                "rule": "V10_SILENT_AUDIO",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "rms_dbfs": rms_val,
                "floor_dbfs": rms_floor,
                "detail": f"Audio is silent/near-silent ({rms_val} dBFS < {rms_floor} dBFS).",
            })
        if metrics["active_ratio"] < min_active:
            blockers.append({
                "rule": "V10_LOW_ACTIVE_SIGNAL",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "active_ratio": metrics["active_ratio"],
                "min_active_ratio": min_active,
                "detail": f"Active signal ratio {metrics['active_ratio']:.1%} < {min_active:.0%}.",
            })
        if metrics["clip_runs"] > 0:
            clipped_count += 1
            blockers.append({
                "rule": "V10_CLIPPED_AUDIO",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "clip_runs": metrics["clip_runs"],
                "clipped_samples": metrics["clipped_samples"],
                "peak_dbfs": metrics["peak_dbfs"],
                "detail": f"Detected {metrics['clip_runs']} consecutive clipping run(s) ({metrics['clipped_samples']} full-scale samples).",
            })
        if tp_val > max_true_peak_dbtp or metrics["peak_dbfs"] > max_true_peak_dbtp:
            true_peak_violations += 1
            blockers.append({
                "rule": "V10_TRUE_PEAK_EXCEEDED",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "true_peak_dbtp": tp_val,
                "peak_dbfs": metrics["peak_dbfs"],
                "limit_dbtp": max_true_peak_dbtp,
                "detail": f"Peak exceeds {max_true_peak_dbtp} dBTP limit (true_peak={tp_val} dBTP, sample_peak={metrics['peak_dbfs']} dBFS).",
            })
        if metrics["dc_offset"] > MAX_DC_OFFSET:
            warnings.append({
                "rule": "V10_DC_OFFSET",
                "id": eid,
                "manifest": manifest_name,
                "path": res_path,
                "dc_offset": metrics["dc_offset"],
                "detail": f"DC offset {metrics['dc_offset']} > {MAX_DC_OFFSET}.",
            })

        results.append({
            "id": eid,
            "manifest": manifest_name,
            "tier": ctx["tier"],
            "path": res_path,
            "category": cat,
            "is_voice": is_voice,
            "age_group": age_group,
            "speaker_branch_id": char_id,
            "license": effective_license,
            "source_type": src_type,
            "source_path": src_path,
            "bytes": ctx["size_bytes"],
            "sha256": actual_sha,
            **metrics,
        })

    # Cross-character voice reuse & anchor/bed isolation checks
    for asset, chars in sorted(char_by_asset.items()):
        if len(chars) > 1:
            blockers.append({
                "rule": "V10_CROSS_CHARACTER_VOICE_REUSE",
                "asset": asset,
                "characters": sorted(chars),
                "detail": f"Same OGG reused across multiple foreground character branches: {sorted(chars)}",
            })
    for src, chars in sorted(char_by_source.items()):
        if len(chars) > 1:
            blockers.append({
                "rule": "V10_CROSS_CHARACTER_SOURCE_REUSE",
                "source": src,
                "characters": sorted(chars),
                "detail": f"Same source WAV reused across multiple foreground character branches: {sorted(chars)}",
            })
    overlap = sorted(anchor_files & bed_files)
    if overlap:
        blockers.append({
            "rule": "V10_ANCHOR_BED_OVERLAP",
            "assets": overlap,
            "detail": f"Hero character anchor voices overlap with ambient/radio beds: {overlap[:5]}",
        })

    # All 7 age/Cantonese groups richly represented check
    age_group_report: dict[str, dict[str, Any]] = {}
    covered_canonical_groups: list[str] = []
    missing_canonical_groups: list[str] = []
    underrepresented_groups: list[str] = []
    for ag in CANONICAL_AGE_GROUPS:
        st = age_group_stats[ag]
        n_entries = st["entries"]
        n_oggs = len(st["unique_oggs"])
        n_src = len(st["unique_source_wavs"])
        age_group_report[ag] = {
            "entries": n_entries,
            "unique_oggs": n_oggs,
            "unique_source_wavs": n_src,
            "manifests": sorted(st["manifests"]),
        }
        if n_entries == 0:
            missing_canonical_groups.append(ag)
            blockers.append({
                "rule": "V10_MISSING_AGE_GROUP",
                "age_group": ag,
                "detail": f"Canonical age/Cantonese group '{ag}' has 0 voice entries.",
            })
        else:
            covered_canonical_groups.append(ag)
            if n_entries < min_per_age_group:
                underrepresented_groups.append(ag)
                blockers.append({
                    "rule": "V10_UNDERREPRESENTED_AGE_GROUP",
                    "age_group": ag,
                    "entries": n_entries,
                    "min_required": min_per_age_group,
                    "detail": f"Age/Cantonese group '{ag}' has only {n_entries} voice entries (< {min_per_age_group}).",
                })

    # 100% disk coverage & 0 raw WAVs in game/ check
    disk_oggs: set[Path] = set()
    unsupported_audio: list[Path] = []
    raw_wavs_in_game: list[Path] = []
    unaudited_oggs: list[Path] = []
    if check_disk_coverage:
        disk_oggs, unsupported_audio, raw_wavs_in_game = scan_disk_audio(game_dir, resolved_audio_dir)
        unaudited_oggs = sorted(disk_oggs - audited_disk_paths)
        for orphan in unaudited_oggs:
            try:
                rel = str(orphan.relative_to(game_dir))
            except ValueError:
                rel = str(orphan)
            blockers.append({
                "rule": "V10_UNAUDITED_AUDIO_ON_DISK",
                "path": rel,
                "detail": f"OGG file on disk under game/assets/audio/ is not covered by any audited manifest: {rel}",
            })
        for bad_audio in unsupported_audio:
            try:
                rel = str(bad_audio.relative_to(game_dir))
            except ValueError:
                rel = str(bad_audio)
            blockers.append({
                "rule": "V10_UNSUPPORTED_AUDIO_FORMAT",
                "path": rel,
                "detail": f"Unsupported non-OGG audio file inside game/assets/audio/: {rel}",
            })
        for wav_file in raw_wavs_in_game:
            try:
                rel = str(wav_file.relative_to(game_dir))
            except ValueError:
                rel = str(wav_file)
            blockers.append({
                "rule": "V10_RAW_WAV_IN_GAME",
                "path": rel,
                "detail": f"Raw WAV file found inside game/ (must stay in upstream assets/ and ship as OGG): {rel}",
            })

    disclosure_compliance = audit_disclosure_files(game_dir)
    if not disclosure_compliance["ai_disclosure_exists"]:
        warnings.append({
            "rule": "V10_MISSING_AI_DISCLOSURE",
            "path": disclosure_compliance["ai_disclosure_path"],
            "detail": "game/AI_DISCLOSURE.md not found.",
        })

    git_sha, git_dirty = git_identity(repo_root)
    verdict = "PASS" if len(blockers) == 0 else "REJECT"
    unique_audited_count = len(audited_disk_paths)
    disk_ogg_total = len(disk_oggs)
    coverage_pct = (
        round((unique_audited_count / disk_ogg_total) * 100.0, 2)
        if (check_disk_coverage and disk_ogg_total > 0)
        else (100.0 if check_disk_coverage and unique_audited_count == 0 else None)
    )

    return {
        "tool": "tools/v10/audit_v10_audio_all.py",
        "schema_version": "v10.audio_compliance_audit.v1",
        "timestamp_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "git_sha": git_sha,
        "git_dirty": git_dirty,
        "require_all_v10": require_all_v10,
        "verdict": verdict,
        "thresholds": {
            "max_true_peak_dbtp": max_true_peak_dbtp,
            "voice_rms_min_dbfs": VOICE_RMS_MIN_DBFS,
            "bed_rms_min_dbfs": BED_RMS_MIN_DBFS,
            "sfx_rms_min_dbfs": SFX_RMS_MIN_DBFS,
            "min_per_age_group": min_per_age_group,
            "canonical_age_groups": list(CANONICAL_AGE_GROUPS),
            "allowed_voice_licenses": ["CC0 1.0", "Apache-2.0"],
        },
        "manifests": manifest_statuses,
        "in_flight_manifests": in_flight_manifests,
        "summary": {
            "manifests_audited": sum(1 for m in manifest_statuses if m["status"] == "audited"),
            "manifests_in_flight": len(in_flight_manifests),
            "manifests_total_expected": len(targets),
            "total_entries": len(entries),
            "decoded_ok": decoded_ok_entries,
            "unique_oggs_audited": unique_audited_count,
            "disk_ogg_total": disk_ogg_total,
            "disk_coverage_pct": coverage_pct,
            "unaudited_oggs_on_disk": len(unaudited_oggs),
            "unsupported_audio_on_disk": len(unsupported_audio),
            "raw_wavs_in_game": len(raw_wavs_in_game),
            "silent_files": silent_count,
            "clipped_files": clipped_count,
            "true_peak_violations": true_peak_violations,
            "max_observed_true_peak_dbtp": max_observed_true_peak_dbtp,
            "min_observed_rms_dbfs": min_observed_rms_dbfs,
            "upstream_wavs_verified": upstream_wav_verified,
            "corpus_index_entries": len(corpus_index),
            "age_groups_covered_count": len(covered_canonical_groups),
            "age_groups_covered": covered_canonical_groups,
            "age_groups_missing": missing_canonical_groups,
            "age_groups_underrepresented": underrepresented_groups,
            "extra_age_groups": sorted(extra_age_groups),
            "counts_by_category": counts_by_category,
            "license_counts": license_counts,
            "source_type_counts": source_type_counts,
            "blockers": len(blockers),
            "warnings": len(warnings),
        },
        "age_groups": age_group_report,
        "disclosure_compliance": disclosure_compliance,
        "blockers": blockers,
        "warnings": warnings,
        "assets": results,
    }


# ---------------------------------------------------------------------------
# Self-test suite (red-before-green negative probes + full 6-manifest pass)
# ---------------------------------------------------------------------------

def _write_test_wav(path: Path, freq_hz: float, amplitude: float, duration_sec: float = 0.6, sr: int = 24000) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    n_samples = int(sr * duration_sec)
    buf = bytearray(n_samples * 2)
    two_pi_f = 2.0 * math.pi * freq_hz / sr
    for i in range(n_samples):
        val = amplitude * math.sin(two_pi_f * i)
        val = max(-1.0, min(1.0, val))
        sample_i16 = int(round(val * 32767.0))
        struct.pack_into("<h", buf, i * 2, sample_i16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(bytes(buf))


def _encode_wav_to_ogg(ffmpeg_bin: str, wav_path: Path, ogg_path: Path) -> None:
    ogg_path.parent.mkdir(parents=True, exist_ok=True)
    proc = subprocess.run(
        [
            ffmpeg_bin,
            "-y",
            "-v",
            "error",
            "-i",
            str(wav_path),
            "-c:a",
            "libvorbis",
            "-b:a",
            "80k",
            str(ogg_path),
        ],
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"ffmpeg encode failed: {proc.stderr.decode('utf-8', errors='replace')}")


def run_self_test() -> int:
    ffmpeg_bin = find_ffmpeg()
    failures: list[str] = []

    with tempfile.TemporaryDirectory(prefix="v10_audio_audit_selftest_") as td:
        root = Path(td)
        game_dir = root / "game"
        audio_dir = game_dir / "assets" / "audio"
        data_dir = game_dir / "data" / "audio"
        upstream_dir = root / "assets" / "audio" / "voices"
        data_dir.mkdir(parents=True, exist_ok=True)
        (game_dir / "AI_DISCLOSURE.md").write_text(
            "# AI Disclosure\nCC0 1.0, Apache-2.0, F5-TTS, Zero-Mic Parity, v10.\n",
            encoding="utf-8",
        )

        # 1) Negative probe suite: deliberate faults across acoustics, hashes, licenses, disk hygiene, age groups
        neg_game = root / "neg_game"
        neg_audio = neg_game / "assets" / "audio"
        neg_data = neg_game / "data" / "audio"
        neg_up = root / "neg_upstream"
        neg_data.mkdir(parents=True, exist_ok=True)

        wav_silent = neg_up / "silent.wav"
        wav_clipped = neg_up / "clipped.wav"
        wav_hot = neg_up / "hot_tp.wav"
        wav_clean = neg_up / "clean.wav"
        _write_test_wav(wav_silent, 330.0, 0.0001)
        _write_test_wav(wav_clipped, 330.0, 1.5)  # hard clipped flat-top sine
        _write_test_wav(wav_hot, 440.0, 0.955)  # ~ -0.4 dBFS/dBTP (exceeds -1.0 dBTP without hard clipping)
        _write_test_wav(wav_clean, 440.0, 0.45)  # ~ -6.9 dBTP clean

        ogg_silent = neg_audio / "voices" / "silent.ogg"
        ogg_clipped = neg_audio / "voices" / "clipped.ogg"
        ogg_hot = neg_audio / "voices" / "hot.ogg"
        ogg_clean = neg_audio / "voices" / "clean.ogg"
        _encode_wav_to_ogg(ffmpeg_bin, wav_silent, ogg_silent)
        _encode_wav_to_ogg(ffmpeg_bin, wav_clipped, ogg_clipped)
        _encode_wav_to_ogg(ffmpeg_bin, wav_hot, ogg_hot)
        _encode_wav_to_ogg(ffmpeg_bin, wav_clean, ogg_clean)

        # Plant unaudited orphan OGG and raw WAV inside neg_game/
        shutil.copyfile(ogg_clean, neg_audio / "orphan_unaudited.ogg")
        shutil.copyfile(wav_clean, neg_game / "assets" / "audio" / "leaked_raw.wav")

        neg_voice_mf = neg_data / "voice_manifest.json"
        neg_voice_mf.write_text(
            json.dumps(
                {
                    "voices": [
                        {
                            "id": "bad_silent",
                            "res_path": "res://assets/audio/voices/silent.ogg",
                            "sha256": sha256_file(ogg_silent),
                            "source_wav_rel": str(wav_silent.relative_to(root)),
                            "source_wav_sha256": sha256_file(wav_silent),
                            "age_group": "01_child",
                            "speaker_branch_id": "branch_a",
                            "license": "CC0 1.0",
                        },
                        {
                            "id": "bad_clipped_and_license",
                            "res_path": "res://assets/audio/voices/clipped.ogg",
                            "sha256": "0" * 64,  # deliberate OGG sha256 mismatch
                            "source_wav_rel": str(wav_clipped.relative_to(root)),
                            "source_wav_sha256": "1" * 64,  # deliberate source WAV sha256 mismatch
                            "age_group": "02_teen",
                            "speaker_branch_id": "branch_b",
                            "license": "CC-BY-NC-4.0",  # forbidden non-commercial license
                        },
                        {
                            "id": "bad_hot_true_peak",
                            "res_path": "res://assets/audio/voices/hot.ogg",
                            "sha256": sha256_file(ogg_hot),
                            "source_wav_rel": str(wav_hot.relative_to(root)),
                            "source_wav_sha256": sha256_file(wav_hot),
                            "age_group": "03_young_adult",
                            "speaker_branch_id": "branch_c",
                            "license": "Apache-2.0",
                        },
                        {
                            "id": "reuse_char_1",
                            "res_path": "res://assets/audio/voices/clean.ogg",
                            "sha256": sha256_file(ogg_clean),
                            "source_wav_rel": str(wav_clean.relative_to(root)),
                            "source_wav_sha256": sha256_file(wav_clean),
                            "age_group": "04_adult",
                            "speaker_branch_id": "branch_d",
                            "license": "CC0 1.0",
                        },
                        {
                            "id": "reuse_char_2",
                            "res_path": "res://assets/audio/voices/clean.ogg",
                            "sha256": sha256_file(ogg_clean),
                            "source_wav_rel": str(wav_clean.relative_to(root)),
                            "source_wav_sha256": sha256_file(wav_clean),
                            "age_group": "04_adult",
                            "speaker_branch_id": "branch_e",
                            "license": "CC0 1.0",
                        },
                        {
                            "id": "missing_source_wav",
                            "res_path": "res://assets/audio/voices/clean.ogg",
                            "sha256": sha256_file(ogg_clean),
                            "source_wav_rel": "neg_upstream/does_not_exist.wav",
                            "source_wav_sha256": "2" * 64,
                            "age_group": "05_middle_aged",
                            "speaker_branch_id": "branch_d",
                            "license": "CC0 1.0",
                        },
                        {
                            "id": "bed_anchor_overlap_probe",
                            "category": "bed",
                            "res_path": "res://assets/audio/voices/clean.ogg",
                            "sha256": sha256_file(ogg_clean),
                            "source_wav_rel": str(wav_clean.relative_to(root)),
                            "source_wav_sha256": sha256_file(wav_clean),
                            "age_group": "04_adult",
                            "license": "CC0 1.0",
                        },
                        {
                            "id": "anchor_overlap_probe",
                            "category": "anchor",
                            "res_path": "res://assets/audio/voices/clean.ogg",
                            "sha256": sha256_file(ogg_clean),
                            "source_wav_rel": str(wav_clean.relative_to(root)),
                            "source_wav_sha256": sha256_file(wav_clean),
                            "age_group": "04_adult",
                            "speaker_branch_id": "branch_d",
                            "license": "CC0 1.0",
                        },
                    ]
                }
            ),
            encoding="utf-8",
        )
        # Also leave hero_lines_manifest.json and foley_bgm_manifest.json + v10 manifests missing
        rep_neg = audit_all(
            game_dir=neg_game,
            repo_root=root,
            require_all_v10=True,
            min_per_age_group=2,
        )
        seen_rules = {b["rule"] for b in rep_neg["blockers"]}
        expected_neg_rules = {
            "V10_MISSING_V9_MANIFEST",
            "V10_MISSING_V10_MANIFEST",
            "V10_SILENT_AUDIO",
            "V10_CLIPPED_AUDIO",
            "V10_TRUE_PEAK_EXCEEDED",
            "V10_SHA256_MISMATCH",
            "V10_SOURCE_SHA256_MISMATCH",
            "V10_SOURCE_WAV_NOT_FOUND",
            "V10_INVALID_VOICE_LICENSE",
            "V10_CROSS_CHARACTER_VOICE_REUSE",
            "V10_ANCHOR_BED_OVERLAP",
            "V10_MISSING_AGE_GROUP",
            "V10_UNDERREPRESENTED_AGE_GROUP",
            "V10_UNAUDITED_AUDIO_ON_DISK",
            "V10_RAW_WAV_IN_GAME",
        }
        missing_rules = sorted(expected_neg_rules - seen_rules)
        if missing_rules:
            failures.append(f"Negative probe missed expected rules: {missing_rules} (saw {sorted(seen_rules)})")
        if rep_neg["verdict"] != "REJECT":
            failures.append(f"Negative probe verdict should be REJECT, got {rep_neg['verdict']}")

        # 2) Positive fixture: clean v9-only (v10 in-flight) AND full 6-manifest v9+v10 pass
        corpus_voices: list[dict[str, Any]] = []
        v9_voice_entries: list[dict[str, Any]] = []
        v9_hero_entries: list[dict[str, Any]] = []
        v10_radio_entries: list[dict[str, Any]] = []
        v10_hero_entries: list[dict[str, Any]] = []

        for idx, ag in enumerate(CANONICAL_AGE_GROUPS):
            lic = "Apache-2.0" if idx % 2 == 0 else "CC0 1.0"
            for sub in range(2):
                freq = 220.0 + idx * 45.0 + sub * 17.0
                wav_rel = f"{ag}/sample_{idx}_{sub}.wav"
                wav_p = upstream_dir / wav_rel
                _write_test_wav(wav_p, freq, 0.55)  # ~ -5.2 dBTP
                wav_sha = sha256_file(wav_p)
                corpus_voices.append({
                    "id": f"src_{ag}_{sub}",
                    "file": wav_rel,
                    "age_group": ag,
                    "license": lic,
                    "dataset": "AISHELL-3" if lic == "Apache-2.0" else "Mozilla Common Voice 21.0",
                })

                if sub == 0:
                    ogg_rel = f"assets/audio/voices/anchors/{ag}_anchor.ogg"
                    ogg_p = game_dir / ogg_rel
                    _encode_wav_to_ogg(ffmpeg_bin, wav_p, ogg_p)
                    v9_voice_entries.append({
                        "id": f"v9_anchor_{ag}",
                        "category": "anchor",
                        "res_path": f"res://{ogg_rel}",
                        "sha256": sha256_file(ogg_p),
                        "source_wav_rel": f"assets/audio/voices/{wav_rel}",
                        "source_wav_sha256": wav_sha,
                        "age_group": ag,
                        "speaker_branch_id": f"char_{ag}",
                        "license": lic,
                        "source_type": "direct_verified",
                    })

                    hero_rel = f"assets/audio/voices/lines/{ag}_hero.ogg"
                    hero_p = game_dir / hero_rel
                    _encode_wav_to_ogg(ffmpeg_bin, wav_p, hero_p)
                    v9_hero_entries.append({
                        "id": f"v9_hero_{ag}",
                        "category": "hero_line",
                        "res_path": f"res://{hero_rel}",
                        "sha256": sha256_file(hero_p),
                        "source_wav": f"assets/audio/voices/{wav_rel}",
                        "source_sha256": wav_sha,
                        "age_group": ag,
                        "speaker_branch_id": f"char_{ag}",
                        "source_license": lic,
                        "license": lic,
                        "source_type": "f5_tts_zero_shot_clone",
                    })
                else:
                    radio_rel = f"assets/audio/voices/radio_and_life/{ag}_radio.ogg"
                    radio_p = game_dir / radio_rel
                    _encode_wav_to_ogg(ffmpeg_bin, wav_p, radio_p)
                    v10_radio_entries.append({
                        "id": f"v10_radio_{ag}",
                        "category": "radio_voice",
                        "res_path": f"res://{radio_rel}",
                        "sha256": sha256_file(radio_p),
                        "source_wav_rel": f"assets/audio/voices/{wav_rel}",
                        "source_wav_sha256": wav_sha,
                        "age_group": ag,
                        "license": lic,
                        "source_type": "direct_verified",
                    })

                    v10_hero_rel = f"assets/audio/voices/v10_lines/{ag}_v10_hero.ogg"
                    v10_hero_p = game_dir / v10_hero_rel
                    _encode_wav_to_ogg(ffmpeg_bin, wav_p, v10_hero_p)
                    v10_hero_entries.append({
                        "id": f"v10_hero_{ag}",
                        "category": "hero_line",
                        "res_path": f"res://{v10_hero_rel}",
                        "sha256": sha256_file(v10_hero_p),
                        "source_wav": f"assets/audio/voices/{wav_rel}",
                        "source_sha256": wav_sha,
                        "age_group": ag,
                        "speaker_branch_id": f"v10_char_{ag}",
                        "source_license": lic,
                        "license": lic,
                        "source_type": "f5_tts_zero_shot_clone",
                    })

        corpus_mf = upstream_dir / "manifest.json"
        corpus_mf.write_text(json.dumps({"voices": corpus_voices}), encoding="utf-8")

        # Foley/BGM assets
        foley_wav = root / "tmp_foley.wav"
        _write_test_wav(foley_wav, 660.0, 0.40, duration_sec=0.35)
        v9_foley_ogg = game_dir / "assets" / "audio" / "sfx" / "v9_tap.ogg"
        _encode_wav_to_ogg(ffmpeg_bin, foley_wav, v9_foley_ogg)

        # Write v9 manifests only first (test graceful v10 in-flight handling!)
        (data_dir / "voice_manifest.json").write_text(
            json.dumps({"voices": v9_voice_entries}), encoding="utf-8"
        )
        (data_dir / "hero_lines_manifest.json").write_text(
            json.dumps({"voices": v9_hero_entries}), encoding="utf-8"
        )
        (data_dir / "foley_bgm_manifest.json").write_text(
            json.dumps(
                {
                    "foley_sfx": [
                        {
                            "asset_id": "v9_tap",
                            "category": "tactile_foley",
                            "res_path": "res://assets/audio/sfx/v9_tap.ogg",
                            "sha256": sha256_file(v9_foley_ogg),
                            "license": "CC0 / Original Studio Acoustic Synthesis",
                        }
                    ]
                }
            ),
            encoding="utf-8",
        )

        # Temporarily stash v10 OGGs outside audio_dir to verify clean v9-only + v10-in-flight pass
        v10_radio_dir = audio_dir / "voices" / "radio_and_life"
        v10_lines_dir = audio_dir / "voices" / "v10_lines"
        stash_dir = root / "stash_v10"
        stash_dir.mkdir(parents=True, exist_ok=True)
        shutil.move(str(v10_radio_dir), str(stash_dir / "radio_and_life"))
        shutil.move(str(v10_lines_dir), str(stash_dir / "v10_lines"))

        rep_inflight = audit_all(
            game_dir=game_dir,
            repo_root=root,
            corpus_manifest_path=corpus_mf,
            require_all_v10=False,
            min_per_age_group=2,
        )
        if rep_inflight["verdict"] != "PASS" or rep_inflight["summary"]["manifests_in_flight"] != 3:
            failures.append(
                f"Graceful in-flight v10 check failed: verdict={rep_inflight['verdict']} "
                f"in_flight={rep_inflight['in_flight_manifests']} blockers={rep_inflight['blockers']}"
            )

        rep_strict_missing = audit_all(
            game_dir=game_dir,
            repo_root=root,
            corpus_manifest_path=corpus_mf,
            require_all_v10=True,
            min_per_age_group=2,
        )
        if rep_strict_missing["verdict"] != "REJECT":
            failures.append("Expected REJECT when --require-all-v10 is set with missing v10 manifests.")

        # Restore v10 OGGs and write all 3 v10 manifests -> full 6-manifest PASS
        shutil.move(str(stash_dir / "radio_and_life"), str(v10_radio_dir))
        shutil.move(str(stash_dir / "v10_lines"), str(v10_lines_dir))
        v10_foley_ogg = game_dir / "assets" / "audio" / "sfx" / "v10_kettle.ogg"
        _encode_wav_to_ogg(ffmpeg_bin, foley_wav, v10_foley_ogg)

        (data_dir / "v10_radio_voice_manifest.json").write_text(
            json.dumps({"radio_voices": v10_radio_entries}), encoding="utf-8"
        )
        (data_dir / "v10_hero_lines_manifest.json").write_text(
            json.dumps({"hero_lines": v10_hero_entries}), encoding="utf-8"
        )
        (data_dir / "v10_foley_manifest.json").write_text(
            json.dumps(
                {
                    "foley_sfx": [
                        {
                            "asset_id": "v10_kettle",
                            "category": "tactile_foley",
                            "res_path": "res://assets/audio/sfx/v10_kettle.ogg",
                            "sha256": sha256_file(v10_foley_ogg),
                            "license": "CC0 1.0",
                        }
                    ]
                }
            ),
            encoding="utf-8",
        )

        rep_full = audit_all(
            game_dir=game_dir,
            repo_root=root,
            corpus_manifest_path=corpus_mf,
            require_all_v10=True,
            min_per_age_group=4,
        )
        if rep_full["verdict"] != "PASS" or rep_full["summary"]["blockers"] != 0:
            failures.append(f"Full 6-manifest v9+v10 fixture failed: blockers={rep_full['blockers']}")
        if rep_full["summary"]["manifests_audited"] != 6:
            failures.append(f"Expected 6 audited manifests, got {rep_full['summary']['manifests_audited']}")
        if rep_full["summary"]["unaudited_oggs_on_disk"] != 0 or rep_full["summary"]["raw_wavs_in_game"] != 0:
            failures.append(f"Disk coverage mismatch in full fixture: {rep_full['summary']}")

    if failures:
        for msg in failures:
            print(f"[SELF-TEST FAIL] {msg}", file=sys.stderr)
        return 1

    print(
        "[SELF-TEST PASS] Caught all 15 negative compliance/acoustic/provenance faults "
        "(silent, clipped, > -1.0 dBTP true peak, OGG/WAV SHA-256 mismatch, missing source WAV, "
        "invalid license, cross-character reuse, missing/underrepresented age group, unaudited OGG, "
        "raw WAV in game/, missing v9/v10 manifests); verified graceful v10 in-flight mode AND "
        "full 6-manifest 7-age-group --require-all-v10 PASS."
    )
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Zero-dependency v9 + v10 Audio Provenance, Acoustic & Disclosure Compliance Auditor."
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        action="append",
        default=None,
        help="Custom manifest JSON path(s) to audit (repeatable; overrides default 6 v9+v10 manifest set).",
    )
    parser.add_argument(
        "--game-dir",
        type=Path,
        default=DEFAULT_GAME_DIR,
        help=f"Godot game project root (default: {DEFAULT_GAME_DIR})",
    )
    parser.add_argument(
        "--audio-dir",
        type=Path,
        default=None,
        help="Directory for 100%% OGG disk coverage scan (default: <game-dir>/assets/audio)",
    )
    parser.add_argument(
        "--audio-data-dir",
        type=Path,
        default=None,
        help="Directory containing audio manifest JSONs (default: <game-dir>/data/audio)",
    )
    parser.add_argument(
        "--corpus-manifest",
        type=Path,
        default=DEFAULT_CORPUS_MANIFEST,
        help=f"Upstream 532-voice corpus manifest for license cross-check (default: {DEFAULT_CORPUS_MANIFEST})",
    )
    parser.add_argument(
        "--require-all-v10",
        action="store_true",
        help="Fail with blockers if any of the 3 v10 manifests are not yet landed.",
    )
    parser.add_argument(
        "--no-disk-coverage",
        action="store_true",
        help="Skip game/assets/audio/ 100%% OGG coverage and game/ raw-WAV scan.",
    )
    parser.add_argument(
        "--max-true-peak-dbtp",
        type=float,
        default=MAX_TRUE_PEAK_DBTP,
        help=f"Maximum allowed true peak in dBTP (default: {MAX_TRUE_PEAK_DBTP})",
    )
    parser.add_argument(
        "--min-per-age-group",
        type=int,
        default=DEFAULT_MIN_PER_AGE_GROUP,
        help=f"Minimum audited voice entries per canonical age/Cantonese group (default: {DEFAULT_MIN_PER_AGE_GROUP})",
    )
    parser.add_argument(
        "--workers",
        type=int,
        default=8,
        help="Parallel worker threads for ffmpeg decoding & SHA-256 hashing (default: 8)",
    )
    parser.add_argument(
        "--json",
        nargs="?",
        const="-",
        default=None,
        metavar="PATH",
        help="Emit JSON report to stdout (when passed without PATH or '-') or write atomically to PATH.",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run red-before-green negative & positive self-test suite.",
    )
    return parser


def print_human_summary(report: dict[str, Any]) -> None:
    s = report["summary"]
    in_flight = report["in_flight_manifests"]
    cov_str = (
        f"disk_coverage={s['unique_oggs_audited']}/{s['disk_ogg_total']} "
        f"({s['disk_coverage_pct']}%) unaudited={s['unaudited_oggs_on_disk']} "
        f"raw_wavs_in_game={s['raw_wavs_in_game']}"
    )
    print(
        f"[V10-AUDIO {report['verdict']}] "
        f"manifests={s['manifests_audited']}/{s['manifests_total_expected']} "
        f"in_flight={s['manifests_in_flight']} "
        f"entries={s['total_entries']} decoded={s['decoded_ok']} "
        f"{cov_str} "
        f"silent={s['silent_files']} clipped={s['clipped_files']} "
        f"max_tp={s['max_observed_true_peak_dbtp']}dBTP "
        f"upstream_wavs_ok={s['upstream_wavs_verified']} "
        f"age_groups={s['age_groups_covered_count']}/7 "
        f"blockers={s['blockers']} warnings={s['warnings']}"
    )
    if in_flight:
        print(f"  [IN-FLIGHT] Waiting on v10 manifest(s): {', '.join(in_flight)} (pass --require-all-v10 to enforce)")
    age_parts = [
        f"{ag}={report['age_groups'][ag]['entries']}" for ag in CANONICAL_AGE_GROUPS
    ]
    print(f"  [AGE-GROUPS] {' '.join(age_parts)}")
    lic_parts = [f"{k}={v}" for k, v in sorted(s["license_counts"].items())]
    print(f"  [LICENSES]   {', '.join(lic_parts) if lic_parts else 'none'}")
    for b in report["blockers"][:30]:
        print(f"  [BLOCKER] {b['rule']}: {b['detail']}")
    if len(report["blockers"]) > 30:
        print(f"  [BLOCKER] ... and {len(report['blockers']) - 30} more blockers")
    for w in report["warnings"][:15]:
        print(f"  [WARN]    {w['rule']}: {w['detail']}")


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.self_test:
        return run_self_test()

    report = audit_all(
        game_dir=args.game_dir.expanduser(),
        repo_root=REPO_ROOT,
        audio_dir=args.audio_dir.expanduser() if args.audio_dir else None,
        audio_data_dir=args.audio_data_dir.expanduser() if args.audio_data_dir else None,
        custom_manifests=[m.expanduser() for m in args.manifest] if args.manifest else None,
        corpus_manifest_path=args.corpus_manifest.expanduser() if args.corpus_manifest else None,
        require_all_v10=args.require_all_v10,
        check_disk_coverage=not args.no_disk_coverage,
        max_true_peak_dbtp=args.max_true_peak_dbtp,
        min_per_age_group=args.min_per_age_group,
        workers=args.workers,
    )

    if args.json == "-":
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        if args.json:
            atomic_write_json(Path(args.json).expanduser().resolve(), report)
        print_human_summary(report)

    return 0 if report["summary"]["blockers"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
