#!/usr/bin/env python3
"""Reboot v9 Gate G2 Static & Decoded Audio Asset Verifier.

Validates `/home/dianrobot/pkson/game/data/audio/voice_manifest.json` (or custom --manifest)
by decoding EVERY referenced OGG/WAV audio asset directly from disk (never trusting metadata alone):
  1) Existence & non-empty file check
  2) Exact SHA-256 hash verification (packaged OGG and/or source WAV)
  3) Real PCM waveform decoding (wave+numpy for WAV; ffmpeg+numpy for OGG/MP3/FLAC):
     - Non-silent RMS dBFS >= -38.0 (voice) / -44.0 (ambient/bed)
     - Active signal ratio (20ms frames > -50 dBFS) >= 20%
     - Anti-clipping true peak <= -0.5 dBFS and 0 consecutive clipped runs (>=4 samples at |x|>=0.999)
     - DC offset |mean| < 0.015, finite samples, valid duration
  4) Multi-age diversity check: >= 4 distinct age groups covered (`01_child`..`07_cantonese`)
  5) Zero cross-character voice reuse (foreground character branches must use disjoint files)
  6) Built-in `--self-test` red-before-green negative probe.

Exit codes:
  0 = PASS (or PASS_WITH_FIXES unless --strict)
  1 = REJECT
  2 = Missing manifest / CLI usage error
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from typing import Any
import wave

import numpy as np


REPO_ROOT = Path(__file__).resolve().parents[3]
DEFAULT_GAME_DIR = REPO_ROOT / "game"
DEFAULT_AUDIO_DIR = DEFAULT_GAME_DIR / "assets" / "audio"
DEFAULT_MANIFEST = DEFAULT_GAME_DIR / "data" / "audio" / "voice_manifest.json"
DEFAULT_EXTRA_MANIFESTS = [
    DEFAULT_GAME_DIR / "data" / "audio" / "hero_lines_manifest.json",
    DEFAULT_GAME_DIR / "data" / "audio" / "foley_bgm_manifest.json",
]

PEAK_MAX_DBFS = -0.5
SFX_PEAK_MAX_DBFS = -0.3
VOICE_RMS_MIN_DBFS = -38.0
BED_RMS_MIN_DBFS = -44.0
SFX_RMS_MIN_DBFS = -44.0
ACTIVE_FRAME_FLOOR_DBFS = -50.0
MIN_ACTIVE_RATIO = 0.20
SFX_MIN_ACTIVE_RATIO = 0.08
MIN_DURATION_SEC = 0.25
SFX_MIN_DURATION_SEC = 0.04
MAX_DC_OFFSET = 0.015
MIN_AGE_GROUPS = 4


def git_identity() -> tuple[str, bool]:
    sha = "unknown"
    dirty = True
    try:
        sha = subprocess.check_output(
            ["git", "-C", str(REPO_ROOT), "rev-parse", "HEAD"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        status = subprocess.check_output(
            ["git", "-C", str(REPO_ROOT), "status", "--porcelain"],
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
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def find_ffmpeg() -> str:
    local = Path.home() / ".local" / "bin" / "ffmpeg"
    if local.is_file():
        return str(local)
    found = shutil.which("ffmpeg")
    if found:
        return found
    raise RuntimeError("ffmpeg binary not found in ~/.local/bin/ffmpeg or PATH")


def decode_audio_mono_float(path: Path) -> tuple[np.ndarray, int]:
    """Decode WAV or OGG/MP3/FLAC to mono float32 array in [-1.0, 1.0] and sample rate."""
    ext = path.suffix.lower()
    if ext == ".wav":
        with wave.open(str(path), "rb") as wf:
            n_ch = wf.getnchannels()
            sampwidth = wf.getsampwidth()
            sr = wf.getframerate()
            n_frames = wf.getnframes()
            raw = wf.readframes(n_frames)
        if sampwidth == 2:
            arr = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
        elif sampwidth == 4:
            arr = np.frombuffer(raw, dtype="<i4").astype(np.float32) / 2147483648.0
        elif sampwidth == 1:
            arr = (np.frombuffer(raw, dtype=np.uint8).astype(np.float32) - 128.0) / 128.0
        else:
            raise ValueError(f"Unsupported WAV sample width: {sampwidth} bytes")
        if n_ch > 1:
            arr = arr.reshape(-1, n_ch).mean(axis=1)
        return arr, sr

    ffmpeg_bin = find_ffmpeg()
    target_sr = 24000
    proc = subprocess.run(
        [
            ffmpeg_bin,
            "-v",
            "error",
            "-i",
            str(path),
            "-f",
            "s16le",
            "-acodec",
            "pcm_s16le",
            "-ac",
            "1",
            "-ar",
            str(target_sr),
            "-",
        ],
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0 or not proc.stdout:
        err = proc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"ffmpeg decode failed (rc={proc.returncode}): {err}")
    arr = np.frombuffer(proc.stdout, dtype="<i2").astype(np.float32) / 32768.0
    return arr, target_sr


def measure_waveform(samples: np.ndarray, sr: int) -> dict[str, Any]:
    if samples.size == 0 or sr <= 0:
        return {
            "duration_sec": 0.0,
            "rms_dbfs": -120.0,
            "peak_dbfs": -120.0,
            "active_ratio": 0.0,
            "dc_offset": 0.0,
            "clip_runs": 0,
            "has_nonfinite": False,
        }
    has_nonfinite = bool(not np.all(np.isfinite(samples)))
    if has_nonfinite:
        return {
            "duration_sec": float(samples.size / sr),
            "rms_dbfs": -120.0,
            "peak_dbfs": 0.0,
            "active_ratio": 0.0,
            "dc_offset": 0.0,
            "clip_runs": 999,
            "has_nonfinite": True,
        }

    dur = float(samples.size / sr)
    rms = float(np.sqrt(np.mean(samples.astype(np.float64) ** 2)))
    peak = float(np.max(np.abs(samples)))
    dc = float(np.mean(samples))

    rms_dbfs = 20.0 * math.log10(max(rms, 1e-9))
    peak_dbfs = 20.0 * math.log10(max(peak, 1e-9))

    # 20ms frame active ratio
    win = max(1, int(sr * 0.02))
    n_win = max(1, samples.size // win)
    trimmed = samples[: n_win * win].reshape(n_win, win)
    win_rms = np.sqrt(np.mean(trimmed.astype(np.float64) ** 2, axis=1))
    win_db = 20.0 * np.log10(np.maximum(win_rms, 1e-9))
    active_ratio = float(np.mean(win_db > ACTIVE_FRAME_FLOOR_DBFS))

    # Consecutive full-scale clipping runs (>=4 samples at |x| >= 0.999)
    clipped = np.abs(samples) >= 0.999
    clip_runs = 0
    if np.any(clipped):
        padded = np.concatenate(([False], clipped, [False]))
        diffs = np.diff(padded.astype(np.int8))
        starts = np.where(diffs == 1)[0]
        ends = np.where(diffs == -1)[0]
        clip_runs = int(np.sum((ends - starts) >= 4))

    return {
        "duration_sec": round(dur, 4),
        "rms_dbfs": round(rms_dbfs, 2),
        "peak_dbfs": round(peak_dbfs, 2),
        "active_ratio": round(active_ratio, 4),
        "dc_offset": round(abs(dc), 5),
        "clip_runs": clip_runs,
        "has_nonfinite": False,
    }


def resolve_audio_path(raw_path: str, game_dir: Path, repo_root: Path) -> Path:
    if raw_path.startswith("res://"):
        return (game_dir / raw_path[len("res://") :]).resolve()
    p = Path(raw_path)
    if p.is_absolute():
        return p.resolve()
    cand_game = (game_dir / p).resolve()
    if cand_game.exists():
        return cand_game
    return (repo_root / p).resolve()


def extract_manifest_entries(manifest: Any, manifest_name: str = "") -> list[dict[str, Any]]:
    """Extract all audio asset entries across voices, ambient_assets, sfx_assets, music_stems, foley_sfx."""
    entries: list[dict[str, Any]] = []
    if isinstance(manifest, list):
        return [e for e in manifest if isinstance(e, dict)]
    if not isinstance(manifest, dict):
        return entries

    section_keys = (
        ("voices", None),
        ("entries", None),
        ("items", None),
        ("cues", None),
        ("ambient_assets", "ambient"),
        ("ambient_loops", "ambient"),
        ("sfx_assets", "sfx"),
        ("music_stems", "music_stem"),
        ("foley_sfx", "foley"),
        ("anchors", "anchor"),
        ("hero_anchors", "anchor"),
        ("beds", "bed"),
        ("ambient_beds", "bed"),
        ("direct", "direct"),
        ("direct_warm", "direct"),
        ("direct_clips", "direct"),
    )
    for sec, default_cat in section_keys:
        val = manifest.get(sec)
        if isinstance(val, list):
            for e in val:
                if isinstance(e, dict):
                    item = dict(e)
                    if default_cat and not item.get("category"):
                        item["category"] = default_cat
                    if manifest_name:
                        item.setdefault("_manifest", manifest_name)
                    entries.append(item)
        elif isinstance(val, dict):
            for k, e in val.items():
                if isinstance(e, dict):
                    item = dict(e)
                    item.setdefault("id", k)
                    if default_cat and not item.get("category"):
                        item["category"] = default_cat
                    if manifest_name:
                        item.setdefault("_manifest", manifest_name)
                    entries.append(item)
    return entries


def audit_manifests(
    manifest_paths: list[Path],
    game_dir: Path,
    repo_root: Path,
    *,
    min_age_groups: int = MIN_AGE_GROUPS,
    require_sha256: bool = True,
    check_disk_coverage: bool = False,
    audio_dir: Path | None = None,
) -> dict[str, Any]:
    blockers: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    results: list[dict[str, Any]] = []
    entries: list[dict[str, Any]] = []

    for mp in manifest_paths:
        if not mp.is_file():
            blockers.append({
                "rule": "G2_MISSING_MANIFEST",
                "location": str(mp),
                "detail": f"Audio manifest not found: {mp}",
            })
            continue
        raw_data = json.loads(mp.read_text(encoding="utf-8"))
        m_entries = extract_manifest_entries(raw_data, mp.name)
        if not m_entries:
            blockers.append({
                "rule": "G2_EMPTY_MANIFEST",
                "location": str(mp),
                "detail": f"Manifest '{mp.name}' contains 0 audio entries.",
            })
        entries.extend(m_entries)

    age_groups_seen: set[str] = set()
    # Track cross-character reuse: asset_key -> set of character IDs
    char_by_asset: dict[str, set[str]] = {}
    char_by_source: dict[str, set[str]] = {}
    anchor_files: set[str] = set()
    bed_files: set[str] = set()
    audited_disk_paths: set[Path] = set()
    counts_by_category: dict[str, int] = {}

    for idx, entry in enumerate(entries):
        eid = str(
            entry.get("id")
            or entry.get("cue_id")
            or entry.get("asset_id")
            or entry.get("voice_id")
            or f"entry_{idx}"
        )
        cat = str(entry.get("category") or entry.get("tier") or entry.get("usage") or "voice").lower()
        counts_by_category[cat] = counts_by_category.get(cat, 0) + 1
        is_sfx = any(k in cat for k in ("sfx", "foley"))
        is_music_or_amb = any(k in cat for k in ("music", "ambient")) and "bed" not in cat
        is_bed = any(k in cat for k in ("bed", "crowd", "radio"))
        is_non_voice = is_sfx or is_music_or_amb

        res_path = str(
            entry.get("res_path")
            or entry.get("ogg_path")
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
        age_group = str(entry.get("age_group") or "").strip()
        if age_group:
            age_groups_seen.add(age_group)

        char_id = str(
            entry.get("speaker_branch_id")
            or entry.get("character_id")
            or entry.get("branch_id")
            or ""
        ).strip()

        if not res_path:
            blockers.append({
                "rule": "G2_MISSING_PATH",
                "id": eid,
                "detail": "Entry is missing res_path/ogg_path/path field.",
            })
            continue

        disk_path = resolve_audio_path(res_path, game_dir, repo_root)
        if not disk_path.is_file():
            blockers.append({
                "rule": "G2_FILE_NOT_FOUND",
                "id": eid,
                "path": res_path,
                "resolved": str(disk_path),
                "detail": f"Audio file does not exist on disk: {disk_path}",
            })
            continue

        audited_disk_paths.add(disk_path)
        fsize = disk_path.stat().st_size
        if fsize < 512:
            blockers.append({
                "rule": "G2_FILE_TOO_SMALL",
                "id": eid,
                "path": res_path,
                "bytes": fsize,
                "detail": f"Audio file suspiciously tiny ({fsize} bytes).",
            })
            continue

        # Cross-character / anchor-vs-bed isolation tracking (voices only)
        norm_asset = str(disk_path)
        if not is_non_voice:
            if is_bed:
                bed_files.add(norm_asset)
                if src_path:
                    bed_files.add(src_path)
            elif "anchor" in cat:
                anchor_files.add(norm_asset)
                if src_path:
                    anchor_files.add(src_path)

            if char_id and not is_bed:
                char_by_asset.setdefault(norm_asset, set()).add(char_id)
                if src_path:
                    char_by_source.setdefault(src_path, set()).add(char_id)

        # SHA-256 verification
        actual_sha = sha256_file(disk_path)
        expected_sha = str(entry.get("sha256") or entry.get("ogg_sha256") or "").strip().lower()
        if require_sha256 and not expected_sha:
            blockers.append({
                "rule": "G2_MISSING_SHA256",
                "id": eid,
                "path": res_path,
                "detail": "Manifest entry lacks mandatory sha256 digest.",
            })
        elif expected_sha and actual_sha != expected_sha:
            blockers.append({
                "rule": "G2_SHA256_MISMATCH",
                "id": eid,
                "path": res_path,
                "expected": expected_sha,
                "actual": actual_sha,
                "detail": "Audio file SHA-256 does not match manifest digest.",
            })

        # Optional source WAV/OGG sha256 check when present (source paths are repo-root relative)
        expected_src_sha = str(entry.get("source_wav_sha256") or entry.get("source_sha256") or "").strip().lower()
        if expected_src_sha and src_path:
            if src_path.startswith("res://"):
                src_disk = resolve_audio_path(src_path, game_dir, repo_root)
            else:
                src_p = Path(src_path)
                src_disk = src_p.resolve() if src_p.is_absolute() else (repo_root / src_p).resolve()
                if not src_disk.is_file():
                    src_disk = (game_dir / src_p).resolve()
            if not src_disk.is_file():
                blockers.append({
                    "rule": "G2_SOURCE_WAV_MISSING",
                    "id": eid,
                    "source_path": src_path,
                    "detail": f"Referenced source audio missing: {src_disk}",
                })
            else:
                actual_src_sha = sha256_file(src_disk)
                if actual_src_sha != expected_src_sha:
                    blockers.append({
                        "rule": "G2_SOURCE_SHA256_MISMATCH",
                        "id": eid,
                        "source_path": src_path,
                        "expected": expected_src_sha,
                        "actual": actual_src_sha,
                        "detail": "Source audio SHA-256 does not match manifest digest.",
                    })

        # Real PCM decode & acoustic check
        try:
            samples, sr = decode_audio_mono_float(disk_path)
            metrics = measure_waveform(samples, sr)
        except Exception as exc:
            blockers.append({
                "rule": "G2_DECODE_ERROR",
                "id": eid,
                "path": res_path,
                "detail": f"Failed to decode audio file: {exc}",
            })
            continue

        min_dur = SFX_MIN_DURATION_SEC if is_sfx else MIN_DURATION_SEC
        rms_floor = SFX_RMS_MIN_DBFS if is_sfx else (BED_RMS_MIN_DBFS if (is_bed or is_music_or_amb) else VOICE_RMS_MIN_DBFS)
        min_active = SFX_MIN_ACTIVE_RATIO if is_sfx else MIN_ACTIVE_RATIO
        peak_max = SFX_PEAK_MAX_DBFS if is_sfx else PEAK_MAX_DBFS

        if metrics["has_nonfinite"]:
            blockers.append({
                "rule": "G2_NONFINITE_SAMPLES",
                "id": eid,
                "path": res_path,
                "detail": "Decoded audio contains NaN/Inf samples.",
            })
        if metrics["duration_sec"] < min_dur:
            blockers.append({
                "rule": "G2_DURATION_TOO_SHORT",
                "id": eid,
                "path": res_path,
                "duration_sec": metrics["duration_sec"],
                "detail": f"Audio duration {metrics['duration_sec']}s < {min_dur}s.",
            })
        if metrics["rms_dbfs"] < rms_floor:
            blockers.append({
                "rule": "G2_SILENT_AUDIO",
                "id": eid,
                "path": res_path,
                "rms_dbfs": metrics["rms_dbfs"],
                "floor_dbfs": rms_floor,
                "detail": f"Audio is silent/near-silent ({metrics['rms_dbfs']} dBFS < {rms_floor} dBFS).",
            })
        if metrics["active_ratio"] < min_active:
            blockers.append({
                "rule": "G2_LOW_ACTIVE_SIGNAL",
                "id": eid,
                "path": res_path,
                "active_ratio": metrics["active_ratio"],
                "detail": f"Active signal ratio {metrics['active_ratio']:.1%} < {min_active:.0%}.",
            })
        if metrics["peak_dbfs"] > peak_max or metrics["clip_runs"] > 0:
            blockers.append({
                "rule": "G2_CLIPPED_AUDIO",
                "id": eid,
                "path": res_path,
                "peak_dbfs": metrics["peak_dbfs"],
                "clip_runs": metrics["clip_runs"],
                "detail": f"Audio peak {metrics['peak_dbfs']} dBFS > {peak_max} dBFS or clip_runs={metrics['clip_runs']}.",
            })
        if metrics["dc_offset"] > MAX_DC_OFFSET:
            warnings.append({
                "rule": "G2_DC_OFFSET",
                "id": eid,
                "path": res_path,
                "dc_offset": metrics["dc_offset"],
                "detail": f"DC offset {metrics['dc_offset']} > {MAX_DC_OFFSET}.",
            })

        results.append({
            "id": eid,
            "manifest": entry.get("_manifest", ""),
            "path": res_path,
            "category": cat,
            "age_group": age_group,
            "sha256": actual_sha,
            "bytes": fsize,
            **metrics,
        })

    # Multi-age breadth check
    if len(age_groups_seen) < min_age_groups:
        blockers.append({
            "rule": "G2_INSUFFICIENT_AGE_GROUPS",
            "found": sorted(age_groups_seen),
            "count": len(age_groups_seen),
            "required": min_age_groups,
            "detail": f"Only {len(age_groups_seen)} age group(s) represented; minimum required is {min_age_groups}.",
        })

    # Cross-character reuse check
    for asset_k, chars in char_by_asset.items():
        if len(chars) > 1:
            blockers.append({
                "rule": "G2_CROSS_CHARACTER_REUSE",
                "asset": asset_k,
                "characters": sorted(chars),
                "detail": f"Multiple foreground characters reuse the same audio file: {sorted(chars)}.",
            })
    for src_k, chars in char_by_source.items():
        if len(chars) > 1:
            blockers.append({
                "rule": "G2_CROSS_CHARACTER_SOURCE_REUSE",
                "source": src_k,
                "characters": sorted(chars),
                "detail": f"Multiple foreground characters reuse the same source WAV: {sorted(chars)}.",
            })

    overlap = sorted(anchor_files & bed_files)
    if overlap:
        blockers.append({
            "rule": "G2_ANCHOR_BED_OVERLAP",
            "files": overlap,
            "detail": f"{len(overlap)} foreground anchor voice(s) overlap with ambient voice beds.",
        })

    # 100% disk coverage & zero-raw-WAV check in game/assets/audio/
    disk_files_total = 0
    unaudited_on_disk: list[str] = []
    raw_wavs_in_game: list[str] = []
    if check_disk_coverage:
        target_audio_dir = (audio_dir or (game_dir / "assets" / "audio")).resolve()
        if target_audio_dir.is_dir():
            for fp in sorted(target_audio_dir.rglob("*")):
                if not fp.is_file():
                    continue
                ext = fp.suffix.lower()
                if ext == ".wav":
                    raw_wavs_in_game.append(str(fp))
                if ext in (".ogg", ".wav", ".mp3"):
                    disk_files_total += 1
                    if fp.resolve() not in audited_disk_paths:
                        unaudited_on_disk.append(str(fp))
        if raw_wavs_in_game:
            blockers.append({
                "rule": "G2_RAW_WAV_IN_GAME",
                "files": raw_wavs_in_game,
                "detail": f"{len(raw_wavs_in_game)} raw WAV file(s) found inside {target_audio_dir} (runtime must ship OGG only).",
            })
        if unaudited_on_disk:
            blockers.append({
                "rule": "G2_UNAUDITED_AUDIO_ON_DISK",
                "files": unaudited_on_disk,
                "detail": f"{len(unaudited_on_disk)} audio file(s) on disk are not covered by any audited manifest.",
            })

    verdict = "REJECT" if blockers else ("PASS_WITH_FIXES" if warnings else "PASS")
    sha, dirty = git_identity()
    return {
        "schema": "pkson.reboot_v9.qa_gate_report.v1",
        "gate_id": "G2_AUDIO_ASSETS",
        "verdict": verdict,
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "git_head_sha": sha,
        "git_dirty": dirty,
        "manifests": [str(mp) for mp in manifest_paths],
        "summary": {
            "manifests_audited": len(manifest_paths),
            "total_entries": len(entries),
            "decoded_ok": len(results),
            "unique_files_audited": len(audited_disk_paths),
            "disk_audio_files_total": disk_files_total if check_disk_coverage else None,
            "unaudited_on_disk": len(unaudited_on_disk),
            "raw_wavs_in_game": len(raw_wavs_in_game),
            "by_category": counts_by_category,
            "age_groups": sorted(age_groups_seen),
            "age_group_count": len(age_groups_seen),
            "blockers": len(blockers),
            "warnings": len(warnings),
        },
        "blockers": blockers,
        "warnings": warnings,
        "entries": results,
    }


def audit_manifest(
    manifest_path: Path,
    game_dir: Path,
    repo_root: Path,
    *,
    min_age_groups: int = MIN_AGE_GROUPS,
    require_sha256: bool = True,
) -> dict[str, Any]:
    return audit_manifests(
        [manifest_path],
        game_dir,
        repo_root,
        min_age_groups=min_age_groups,
        require_sha256=require_sha256,
    )


def _write_test_wav(path: Path, samples: np.ndarray, sr: int = 24000) -> str:
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())
    return sha256_file(path)


def run_self_test() -> int:
    """Red-before-green negative probe for G2 audio integrity checks."""
    print("=== [SELF-TEST] check_audio_assets.py (Red-Before-Green) ===")
    sr = 24000
    t = np.linspace(0.0, 1.0, sr, endpoint=False, dtype=np.float32)
    clean_tone = 0.25 * np.sin(2.0 * math.pi * 220.0 * t)  # ~ -15 dBFS RMS, peak ~ -12 dBFS

    with tempfile.TemporaryDirectory(prefix="qa_g2_selftest_") as td:
        tmp = Path(td)
        audio_dir = tmp / "assets" / "audio"
        audio_dir.mkdir(parents=True)

        # Negative cases: silent, clipped, tampered sha256, cross-character reuse, only 2 age groups
        p_silent = audio_dir / "silent.wav"
        sha_silent = _write_test_wav(p_silent, np.zeros_like(t), sr)

        p_clipped = audio_dir / "clipped.wav"
        sha_clipped = _write_test_wav(p_clipped, np.clip(2.0 * np.sin(2.0 * math.pi * 220.0 * t), -1.0, 1.0), sr)

        p_tamper = audio_dir / "tamper.wav"
        _write_test_wav(p_tamper, clean_tone, sr)

        bad_manifest = {
            "voices": [
                {
                    "id": "v_silent",
                    "res_path": "res://assets/audio/silent.wav",
                    "age_group": "01_child",
                    "speaker_branch_id": "char_a",
                    "sha256": sha_silent,
                },
                {
                    "id": "v_clipped",
                    "res_path": "res://assets/audio/clipped.wav",
                    "age_group": "02_teen",
                    "speaker_branch_id": "char_b",
                    "sha256": sha_clipped,
                },
                {
                    "id": "v_tamper_1",
                    "res_path": "res://assets/audio/tamper.wav",
                    "age_group": "02_teen",
                    "speaker_branch_id": "char_c",
                    "sha256": "0" * 64,
                },
                {
                    "id": "v_tamper_2",
                    "res_path": "res://assets/audio/tamper.wav",
                    "age_group": "02_teen",
                    "speaker_branch_id": "char_d",
                    "sha256": sha256_file(p_tamper),
                },
            ]
        }
        bad_mf = tmp / "bad_manifest.json"
        bad_mf.write_text(json.dumps(bad_manifest), encoding="utf-8")
        rep_bad = audit_manifest(bad_mf, tmp, tmp)
        hit = {b["rule"] for b in rep_bad["blockers"]}
        expected = {
            "G2_SILENT_AUDIO",
            "G2_CLIPPED_AUDIO",
            "G2_SHA256_MISMATCH",
            "G2_CROSS_CHARACTER_REUSE",
            "G2_INSUFFICIENT_AGE_GROUPS",
        }
        missing = expected - hit
        if rep_bad["verdict"] != "REJECT" or missing:
            print(f"[SELF-TEST FAIL] Negative audio probe missed: {sorted(missing)}", file=sys.stderr)
            return 1

        # Positive case: 4 distinct clean OGG/WAV voices across 4 age groups (encode 1 to real OGG via ffmpeg!)
        good_entries = []
        ffmpeg_bin = find_ffmpeg()
        for idx, ag in enumerate(["01_child", "03_young_adult", "05_middle_aged", "06_elderly"]):
            wav_p = audio_dir / f"good_{ag}.wav"
            _write_test_wav(wav_p, 0.22 * np.sin(2.0 * math.pi * (180.0 + idx * 45.0) * t), sr)
            ogg_p = audio_dir / f"good_{ag}.ogg"
            subprocess.run(
                [ffmpeg_bin, "-v", "error", "-y", "-i", str(wav_p), "-c:a", "libvorbis", "-q:a", "4", str(ogg_p)],
                check=True,
            )
            good_entries.append({
                "id": f"voice_{ag}",
                "res_path": f"res://assets/audio/good_{ag}.ogg",
                "age_group": ag,
                "speaker_branch_id": f"char_{ag}",
                "sha256": sha256_file(ogg_p),
            })
        good_mf = tmp / "good_manifest.json"
        good_mf.write_text(json.dumps({"voices": good_entries}), encoding="utf-8")
        # Remove temporary .wav inputs before checking 100% OGG disk coverage
        for wf in audio_dir.glob("*.wav"):
            wf.unlink()
        rep_good = audit_manifests([good_mf], tmp, tmp, check_disk_coverage=True, audio_dir=audio_dir)
        if rep_good["verdict"] != "PASS":
            print(f"[SELF-TEST FAIL] Clean 4-age OGG manifest failed: {rep_good['blockers']}", file=sys.stderr)
            return 1

        # Verify orphan unaudited OGG detector catches an unlisted OGG on disk
        shutil.copyfile(audio_dir / "good_01_child.ogg", audio_dir / "orphan_unaudited.ogg")
        rep_orphan = audit_manifests([good_mf], tmp, tmp, check_disk_coverage=True, audio_dir=audio_dir)
        orphan_rules = {b["rule"] for b in rep_orphan["blockers"]}
        if "G2_UNAUDITED_AUDIO_ON_DISK" not in orphan_rules:
            print("[SELF-TEST FAIL] Missed G2_UNAUDITED_AUDIO_ON_DISK on orphan OGG.", file=sys.stderr)
            return 1

    print(f"[SELF-TEST PASS] Caught all {len(expected) + 1} deliberate negative audio faults (incl. unaudited orphan OGG); clean 4-age decoded OGG manifest PASSED.")
    return 0


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Reboot v9 Audio Asset & Multi-Age Integrity Verifier.")
    p.add_argument(
        "--manifest",
        type=Path,
        action="append",
        default=None,
        help="Path to audio manifest JSON (repeatable; defaults to voice_manifest + hero_lines_manifest + foley_bgm_manifest)",
    )
    p.add_argument("--game-dir", type=Path, default=DEFAULT_GAME_DIR, help=f"Godot game project root for res:// resolution (default: {DEFAULT_GAME_DIR})")
    p.add_argument("--audio-dir", type=Path, default=None, help="Directory to check for 100% OGG coverage (default: <game-dir>/assets/audio)")
    p.add_argument("--no-disk-coverage", action="store_true", help="Disable zero-unaudited-OGG disk coverage scan")
    p.add_argument("--json", type=Path, default=None, help="Output path for JSON gate report")
    p.add_argument("--min-age-groups", type=int, default=MIN_AGE_GROUPS)
    p.add_argument("--strict", action="store_true", help="Treat warnings as REJECT")
    p.add_argument("--self-test", action="store_true", help="Run red-before-green negative/positive self-test")
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.self_test:
        return run_self_test()

    game_dir = args.game_dir.expanduser().resolve()
    if args.manifest:
        manifests = [m.expanduser().resolve() for m in args.manifest]
    else:
        manifests = [game_dir / "data" / "audio" / "voice_manifest.json"]
        for extra_name in ("hero_lines_manifest.json", "foley_bgm_manifest.json"):
            extra_p = game_dir / "data" / "audio" / extra_name
            if extra_p.is_file():
                manifests.append(extra_p)

    missing = [m for m in manifests if not m.is_file()]
    if missing:
        print(f"[G2 REJECT] Audio manifest(s) not found: {[str(x) for x in missing]}", file=sys.stderr)
        return 2

    check_cov = not args.no_disk_coverage
    report = audit_manifests(
        manifests,
        game_dir,
        REPO_ROOT,
        min_age_groups=args.min_age_groups,
        check_disk_coverage=check_cov,
        audio_dir=args.audio_dir.expanduser().resolve() if args.audio_dir else None,
    )
    if args.strict and report["warnings"]:
        report["verdict"] = "REJECT"

    if args.json:
        atomic_write_json(args.json.expanduser().resolve(), report)

    s = report["summary"]
    cov_str = f"disk_coverage={s['unique_files_audited']}/{s['disk_audio_files_total']} unaudited={s['unaudited_on_disk']}" if check_cov else "disk_coverage=disabled"
    print(
        f"[G2 {report['verdict']}] manifests={s['manifests_audited']} entries={s['total_entries']} decoded={s['decoded_ok']} "
        f"{cov_str} age_groups={s['age_group_count']} ({','.join(s['age_groups'])}) "
        f"blockers={s['blockers']} warnings={s['warnings']}"
    )
    for b in report["blockers"][:25]:
        print(f"  [BLOCKER] {b['rule']}: {b['detail']}")
    for w in report["warnings"][:15]:
        print(f"  [WARN]    {w['rule']}: {w['detail']}")

    return 0 if report["verdict"] != "REJECT" else 1


if __name__ == "__main__":
    sys.exit(main())
