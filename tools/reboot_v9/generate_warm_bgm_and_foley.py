#!/usr/bin/env python3
"""Stage 3 Original Warm Acoustic Music Stems & Chinese Everyday Tactile Foley Generator.

Synthesizes organic, warm, understated acoustic audio for 《给明天留一份》 (zero harsh synths,
zero cartoon slapstick):
  - 4 seamless looping warm BGM stems under game/assets/audio/music/
      * bgm_rain_night_felt.ogg
      * bgm_outage_warm_hum.ogg
      * bgm_dusk_honey_chord.ogg
      * bgm_morning_sunlight_piano.ogg
    Each crossfaded seamlessly via .agents/skills/asset-gen/scripts/loop_audio.py and
    calibrated to -24 LUFS (true peak <= -1.5 dBTP).
  - 8 realistic Chinese everyday tactile Foley OGGs under game/assets/audio/sfx/
      * sfx_water_pour.ogg
      * sfx_glass_wipe.ogg
      * sfx_tangerine_peel.ogg
      * sfx_phone_flip_wood.ogg
      * sfx_bag_crinkle.ogg
      * sfx_switch_click.ogg
      * sfx_radio_tune.ogg
      * sfx_paper_fold_stamp.ogg
    Each normalized to -18 LUFS / active-loudness target with true peak <= -1.5 dBTP.
  - Writes game/data/audio/foley_bgm_manifest.json with SHA-256 and post-encode decoded
    RMS / peak / LUFS / true-peak measurements.

Usage:
    python3 tools/reboot_v9/generate_warm_bgm_and_foley.py
    python3 tools/reboot_v9/generate_warm_bgm_and_foley.py --verify-only
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import math
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import numpy as np
from scipy import signal

REPO_ROOT = Path(__file__).resolve().parents[2]
LOOP_AUDIO_SCRIPT = REPO_ROOT / ".agents" / "skills" / "asset-gen" / "scripts" / "loop_audio.py"
GAME_ROOT = REPO_ROOT / "game"
OUT_MUSIC_DIR = GAME_ROOT / "assets" / "audio" / "music"
OUT_SFX_DIR = GAME_ROOT / "assets" / "audio" / "sfx"
OUT_MANIFEST_PATH = GAME_ROOT / "data" / "audio" / "foley_bgm_manifest.json"

SR = 48000
BGM_TARGET_LUFS = -24.0
FOLEY_TARGET_LUFS = -18.0
TRUE_PEAK_CEILING_DBTP = -1.0
PRE_ENCODE_PEAK_CEILING_DBFS = -2.8


# ---------------------------------------------------------------------------
# DSP Building Blocks (organic acoustic physical modeling, zero harsh synths)
# ---------------------------------------------------------------------------


def midi_to_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def sos_lowpass(x: np.ndarray, cutoff_hz: float, sr: int = SR, order: int = 4) -> np.ndarray:
    wn = min(max(cutoff_hz / (0.5 * sr), 1e-4), 0.99)
    sos = signal.butter(order, wn, btype="low", output="sos")
    return signal.sosfilt(sos, x, axis=0)


def sos_highpass(x: np.ndarray, cutoff_hz: float, sr: int = SR, order: int = 2) -> np.ndarray:
    wn = min(max(cutoff_hz / (0.5 * sr), 1e-4), 0.99)
    sos = signal.butter(order, wn, btype="high", output="sos")
    return signal.sosfilt(sos, x, axis=0)


def sos_bandpass(x: np.ndarray, low_hz: float, high_hz: float, sr: int = SR, order: int = 3) -> np.ndarray:
    lo = min(max(low_hz / (0.5 * sr), 1e-4), 0.98)
    hi = min(max(high_hz / (0.5 * sr), lo + 1e-4), 0.99)
    sos = signal.butter(order, [lo, hi], btype="band", output="sos")
    return signal.sosfilt(sos, x, axis=0)


def pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    white = rng.standard_normal(n).astype(np.float64)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    spec = np.fft.rfft(white)
    scale = 1.0 / np.maximum(freqs, 20.0) ** 0.5
    scale[0] = 0.0
    out = np.fft.irfft(spec * scale, n=n)
    rms = np.sqrt(np.mean(out * out)) + 1e-12
    return out / rms


def warm_room_reverb(stereo: np.ndarray, decay_sec: float = 1.15, wet: float = 0.24) -> np.ndarray:
    """Gentle warm wooden-room early reflections + exponentially damped velvet tail."""
    n = stereo.shape[0]
    rng = np.random.default_rng(7701)
    ir_len = int(decay_sec * SR)
    t = np.arange(ir_len, dtype=np.float64) / SR
    ir = np.zeros((ir_len, 2), dtype=np.float64)

    # Early domestic reflections (small apartment room: 8–42 ms)
    early_taps = [
        (0.009, 0.36, 0.22),
        (0.014, 0.20, 0.33),
        (0.021, 0.25, 0.18),
        (0.029, 0.16, 0.24),
        (0.039, 0.14, 0.15),
    ]
    for delay_s, gl, gr in early_taps:
        idx = int(delay_s * SR)
        if idx < ir_len:
            ir[idx, 0] += gl
            ir[idx, 1] += gr

    # Warm diffuse tail rolled off gently above 2.6 kHz
    env = np.exp(-t * (5.2 / decay_sec)) * (1.0 - np.exp(-t / 0.025))
    tail_l = sos_lowpass(rng.standard_normal(ir_len) * env, 2600.0, order=2)
    tail_r = sos_lowpass(rng.standard_normal(ir_len) * env, 2450.0, order=2)
    ir[:, 0] += 0.085 * tail_l
    ir[:, 1] += 0.085 * tail_r

    wet_l = signal.fftconvolve(stereo[:, 0], ir[:, 0], mode="full")[:n]
    wet_r = signal.fftconvolve(stereo[:, 1], ir[:, 1], mode="full")[:n]
    wet_sig = np.stack([wet_l, wet_r], axis=1)
    return (1.0 - wet) * stereo + wet * wet_sig


def soft_limit(audio: np.ndarray, ceiling_db: float = PRE_ENCODE_PEAK_CEILING_DBFS) -> np.ndarray:
    """Transparent soft-knee peak limiter guaranteeing zero clipping."""
    ceiling = 10.0 ** (ceiling_db / 20.0)
    peak = float(np.max(np.abs(audio))) + 1e-12
    if peak <= ceiling:
        return audio
    # Smooth tanh knee above 0.78 * ceiling
    knee = 0.78 * ceiling
    span = ceiling - knee
    mag = np.abs(audio)
    sign = np.sign(audio)
    over = np.maximum(mag - knee, 0.0)
    shaped = np.where(mag > knee, knee + span * np.tanh(over / span), mag)
    return sign * shaped


def felt_piano_note(
    midi: float,
    dur_sec: float,
    vel: float,
    rng: np.random.Generator,
    open_lid: bool = False,
) -> np.ndarray:
    """Organic felt-hammer (or open-lid warm) acoustic piano voice with wooden hammer thump."""
    n = int(dur_sec * SR)
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi)
    inharm = 0.00018 if f0 < 260.0 else 0.00032
    y = np.zeros(n, dtype=np.float64)

    max_harm = 9 if open_lid else 6
    bright = 1.0 if open_lid else 0.62
    for k in range(1, max_harm + 1):
        fk = f0 * k * math.sqrt(1.0 + inharm * k * k)
        if fk > 7200.0:
            break
        detune = rng.uniform(-0.18, 0.18)
        amp = (1.0 / (k ** (1.35 if open_lid else 1.75))) * (bright if k > 2 else 1.0)
        decay_rate = (0.48 + 0.38 * (k - 1)) * (1.0 + max(0.0, (f0 - 220.0) / 800.0))
        phase = rng.uniform(0.0, 2.0 * math.pi)
        # Dual unison strings for subtle warm chorus
        s1 = np.sin(2.0 * math.pi * fk * t + phase)
        s2 = np.sin(2.0 * math.pi * (fk + detune) * t + phase + 0.4)
        y += amp * 0.5 * (s1 + s2) * np.exp(-decay_rate * t)

    # Soft felt hammer attack envelope (12–22 ms warm swell, zero click)
    atk_s = 0.011 if open_lid else 0.022
    env = (1.0 - np.exp(-t / atk_s)) * np.exp(-t / max(dur_sec * 0.55, 0.8))
    y *= env

    # Subtle woody felt-hammer key-bed thump (low-passed filtered burst)
    thump_n = min(n, int(0.055 * SR))
    thump = sos_bandpass(rng.standard_normal(thump_n), 75.0, 260.0, order=2)
    thump *= np.exp(-np.arange(thump_n, dtype=np.float64) / (0.014 * SR))
    y[:thump_n] += (0.09 if not open_lid else 0.045) * thump

    y = sos_lowpass(y, 4400.0 if open_lid else 2100.0, order=2)
    return vel * y


def nylon_guitar_note(midi: float, dur_sec: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """Warm fingerpicked nylon guitar via damped Karplus-Strong + rosewood body filter."""
    n = int(dur_sec * SR)
    f0 = midi_to_hz(midi)
    period = max(2, int(round(SR / f0)))
    # Smooth warm finger-pluck initial excitation (low-passed noise + fundamental)
    exc = rng.standard_normal(period).astype(np.float64)
    exc = sos_lowpass(exc, min(2200.0, f0 * 4.5), order=2)
    exc -= np.mean(exc)
    exc /= float(np.max(np.abs(exc))) + 1e-9

    buf = np.zeros(n, dtype=np.float64)
    buf[:period] = exc
    decay = 0.9968 if f0 < 280.0 else 0.9952
    # Vectorizable block loop per period (fast in Python since period ~120..450 samples)
    pos = period
    while pos < n:
        end = min(pos + period, n)
        seg_len = end - pos
        prev = buf[pos - period : pos - period + seg_len]
        prev_shift = np.empty_like(prev)
        prev_shift[0] = buf[pos - period - 1] if pos > period else prev[0]
        if seg_len > 1:
            prev_shift[1:] = prev[:-1]
        buf[pos:end] = decay * (0.58 * prev + 0.42 * prev_shift)
        pos = end

    t = np.arange(n, dtype=np.float64) / SR
    fade_in = 1.0 - np.exp(-t / 0.008)
    fade_out = np.exp(-t / max(dur_sec * 0.65, 1.0))
    out = buf * fade_in * fade_out
    out = sos_highpass(out, 75.0, order=2)
    out = sos_lowpass(out, 3000.0, order=2)
    return vel * 0.75 * out


def warm_cello_pad(midi: float, dur_sec: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    """Warm bowed cello/wood-bass note with gentle breath vibrato and bow warmth."""
    n = int(dur_sec * SR)
    t = np.arange(n, dtype=np.float64) / SR
    f0 = midi_to_hz(midi)
    vib_rate = rng.uniform(4.1, 4.9)
    vib_depth = 0.0028 * np.minimum(t / 1.2, 1.0)
    inst_phase = 2.0 * math.pi * f0 * (t + vib_depth * np.sin(2.0 * math.pi * vib_rate * t) / (2.0 * math.pi * vib_rate))

    y = np.zeros(n, dtype=np.float64)
    harm_weights = [1.0, 0.56, 0.28, 0.14, 0.07, 0.03]
    for idx, w in enumerate(harm_weights):
        k = idx + 1
        y += w * np.sin(k * inst_phase + rng.uniform(0.0, 0.4))

    # Subtle bow-rosin breath texture
    rosin = sos_bandpass(rng.standard_normal(n), f0 * 1.5, min(1800.0, f0 * 5.0), order=2)
    y += 0.025 * rosin

    # Slow swell-in and release
    atk = np.minimum(t / 0.9, 1.0)
    rel = np.minimum((dur_sec - t) / 1.1, 1.0)
    env = np.sin(0.5 * math.pi * np.clip(atk, 0.0, 1.0)) * np.sin(0.5 * math.pi * np.clip(rel, 0.0, 1.0))
    y = sos_lowpass(y * env, 1350.0, order=2)
    return vel * 0.42 * y


def place_stereo(buf: np.ndarray, mono_note: np.ndarray, start_sec: float, pan: float = 0.0) -> None:
    """Mix a mono voice into stereo buffer with equal-power pan [-1..1]."""
    start = int(start_sec * SR)
    if start >= buf.shape[0]:
        return
    end = min(start + len(mono_note), buf.shape[0])
    seg = mono_note[: end - start]
    angle = (clamp_f(pan, -1.0, 1.0) + 1.0) * 0.25 * math.pi
    buf[start:end, 0] += seg * math.cos(angle)
    buf[start:end, 1] += seg * math.sin(angle)


def clamp_f(val: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, val))


# ---------------------------------------------------------------------------
# 4 Original Warm Acoustic BGM Stems (20s raw -> 16s seamless loop via loop_audio.py)
# ---------------------------------------------------------------------------


def synth_bgm_rain_night_felt() -> np.ndarray:
    """Sparse warm felt-hammer upright piano in Dmaj9 (60 BPM, 20.0s raw for 16.0s loop)."""
    rng = np.random.default_rng(10101)
    total_sec = 20.0
    buf = np.zeros((int(total_sec * SR), 2), dtype=np.float64)

    # 4 bars @ 4.0s/bar = 16.0s cycle, extended to 20.0s so loop_audio.py crossfades seamlessly
    bar_chords = [
        # (bar_start_sec, bass_midi, inner_notes_with_offsets)
        (0.0, 50, [(0.05, 57, 0.45), (0.85, 66, 0.42), (2.10, 64, 0.36)]),  # Dmaj9
        (4.0, 43, [(0.06, 50, 0.44), (1.05, 59, 0.40), (2.55, 62, 0.35)]),  # Gmaj7
        (8.0, 47, [(0.04, 54, 0.42), (0.95, 62, 0.38), (2.30, 66, 0.34)]),  # Bm7
        (12.0, 45, [(0.05, 52, 0.42), (1.15, 61, 0.36), (2.60, 64, 0.32)]),  # Asus4/A
        (16.0, 50, [(0.05, 57, 0.45), (0.85, 66, 0.42), (2.10, 64, 0.36)]),  # Repeat bar 1 for xfade tail
    ]
    for bar_t, bass, notes in bar_chords:
        bass_sig = felt_piano_note(bass, 4.4, 0.52, rng, open_lid=False)
        place_stereo(buf, bass_sig, bar_t, pan=-0.12)
        for off, midi_n, vel in notes:
            pan = rng.uniform(-0.28, 0.28)
            sig = felt_piano_note(midi_n, 3.6, vel, rng, open_lid=False)
            place_stereo(buf, sig, bar_t + off, pan=pan)

    # Whisper-soft warm wooden resonance bed (very subtle D3 sympathetic hum)
    warm_bed = warm_cello_pad(50, total_sec, 0.14, rng)
    buf[:, 0] += warm_bed * 0.7
    buf[:, 1] += warm_bed * 0.7

    buf = warm_room_reverb(buf, decay_sec=1.35, wet=0.28)
    buf = sos_highpass(buf, 45.0, order=2)
    return buf


def synth_bgm_outage_warm_hum() -> np.ndarray:
    """Warm bowed cello/wood-bass + sparse acoustic guitar harmonics in G/Em7 (20.0s raw)."""
    rng = np.random.default_rng(20202)
    total_sec = 20.0
    buf = np.zeros((int(total_sec * SR), 2), dtype=np.float64)

    # Slow breathing cello chords across 16s loop + 4s tail
    drones = [
        (0.0, 43, 50, 5.2),   # G2 + D3
        (4.0, 40, 47, 5.2),   # E2 + B2
        (8.0, 48, 55, 5.2),   # C3 + G3
        (12.0, 45, 50, 5.2),  # A2 + D3
        (16.0, 43, 50, 4.0),  # G2 + D3 repeat
    ]
    for start_t, low_m, fifth_m, dur in drones:
        c1 = warm_cello_pad(low_m, dur, 0.42, rng)
        c2 = warm_cello_pad(fifth_m, dur, 0.28, rng)
        place_stereo(buf, c1, start_t, pan=-0.18)
        place_stereo(buf, c2, start_t + 0.18, pan=0.20)

    # Delicate sparse nylon guitar plucks like warm flashlight dust
    plucks = [
        (0.9, 59, 0.30, 0.18),
        (2.4, 62, 0.28, -0.22),
        (5.1, 64, 0.29, 0.24),
        (6.8, 59, 0.26, -0.15),
        (9.2, 64, 0.30, 0.16),
        (10.8, 67, 0.27, -0.25),
        (13.2, 66, 0.28, 0.20),
        (14.7, 62, 0.26, -0.18),
        (16.9, 59, 0.30, 0.18),
        (18.4, 62, 0.28, -0.22),
    ]
    for t0, midi_n, vel, pan in plucks:
        g = nylon_guitar_note(midi_n, 2.8, vel, rng)
        place_stereo(buf, g, t0, pan=pan)

    buf = warm_room_reverb(buf, decay_sec=1.45, wet=0.30)
    buf = sos_highpass(buf, 42.0, order=2)
    return buf


def synth_bgm_dusk_honey_chord() -> np.ndarray:
    """Honey-orange sunset nylon guitar arpeggio + felt piano warmth in Fmaj7 (20.0s raw)."""
    rng = np.random.default_rng(30303)
    total_sec = 20.0
    buf = np.zeros((int(total_sec * SR), 2), dtype=np.float64)

    bars = [
        (0.0, [53, 60, 64, 69, 60, 64], 41),   # Fmaj7
        (4.0, [50, 57, 60, 64, 57, 60], 38),   # Dm9
        (8.0, [46, 53, 57, 62, 53, 57], 46),   # Bbmaj7
        (12.0, [48, 55, 60, 62, 55, 60], 48),  # Cadd9
        (16.0, [53, 60, 64, 69, 60, 64], 41),  # Fmaj7 tail
    ]
    offsets = [0.0, 0.65, 1.32, 2.00, 2.70, 3.35]
    for bar_t, arp, bass_m in bars:
        # Warm felt piano root + gentle fifth anchor
        p_root = felt_piano_note(bass_m + 12, 4.3, 0.36, rng, open_lid=False)
        place_stereo(buf, p_root, bar_t, pan=-0.16)
        p_warm = warm_cello_pad(bass_m + 12, 4.4, 0.20, rng)
        place_stereo(buf, p_warm, bar_t, pan=0.14)
        for idx, midi_n in enumerate(arp):
            note_t = bar_t + offsets[idx] + rng.uniform(-0.015, 0.015)
            vel = 0.36 if idx == 0 else rng.uniform(0.24, 0.32)
            pan = -0.25 + 0.10 * idx
            g = nylon_guitar_note(midi_n, 2.4, vel, rng)
            place_stereo(buf, g, max(0.0, note_t), pan=pan)

    buf = warm_room_reverb(buf, decay_sec=1.25, wet=0.26)
    buf = sos_highpass(buf, 45.0, order=2)
    return buf


def synth_bgm_morning_sunlight_piano() -> np.ndarray:
    """Clear golden morning open-lid piano + airy acoustic harmonic shimmer in Cmaj9 (20.0s raw)."""
    rng = np.random.default_rng(40404)
    total_sec = 20.0
    buf = np.zeros((int(total_sec * SR), 2), dtype=np.float64)

    phrases = [
        # (bar_start, root, melody_events)
        (0.0, 48, [(0.0, 60, 0.42), (0.65, 64, 0.36), (1.35, 67, 0.38), (2.25, 74, 0.34), (3.10, 71, 0.30)]),  # Cmaj9
        (4.0, 45, [(0.0, 57, 0.40), (0.70, 64, 0.35), (1.45, 67, 0.36), (2.35, 72, 0.33), (3.15, 69, 0.29)]),  # Am11
        (8.0, 41, [(0.0, 53, 0.40), (0.68, 60, 0.35), (1.40, 64, 0.37), (2.30, 69, 0.34), (3.12, 67, 0.30)]),  # Fmaj9
        (12.0, 43, [(0.0, 55, 0.40), (0.70, 62, 0.35), (1.45, 67, 0.36), (2.40, 71, 0.32), (3.20, 69, 0.28)]),  # G6
        (16.0, 48, [(0.0, 60, 0.42), (0.65, 64, 0.36), (1.35, 67, 0.38), (2.25, 74, 0.34), (3.10, 71, 0.30)]),  # Cmaj9 tail
    ]
    for bar_t, bass_m, evs in phrases:
        bass_sig = felt_piano_note(bass_m, 4.2, 0.46, rng, open_lid=True)
        place_stereo(buf, bass_sig, bar_t, pan=-0.10)
        for off, midi_n, vel in evs:
            pan = clamp_f((midi_n - 64.0) * 0.035, -0.35, 0.35)
            p = felt_piano_note(midi_n, 3.2, vel, rng, open_lid=True)
            place_stereo(buf, p, bar_t + off, pan=pan)
        # Soft sunlit nylon harmonic on beat 3
        shimmer = nylon_guitar_note(evs[2][1] + 12, 2.2, 0.16, rng)
        place_stereo(buf, shimmer, bar_t + 2.0, pan=0.28)

    buf = warm_room_reverb(buf, decay_sec=1.18, wet=0.24)
    buf = sos_highpass(buf, 48.0, order=2)
    return buf


# ---------------------------------------------------------------------------
# 8 Realistic Chinese Everyday Tactile Foley Generators (mono 48 kHz)
# ---------------------------------------------------------------------------


def _apply_tiny_room_mono(x: np.ndarray, wet: float = 0.12) -> np.ndarray:
    """Short domestic apartment early reflection so foley sits naturally in a real room."""
    st = np.stack([x, x], axis=1)
    rv = warm_room_reverb(st, decay_sec=0.32, wet=wet)
    return 0.5 * (rv[:, 0] + rv[:, 1])


def synth_sfx_water_pour() -> np.ndarray:
    """Hot water/broth pouring from thermos into a ceramic cup with rising cavity pitch."""
    rng = np.random.default_rng(501)
    dur = 1.65
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    env = np.clip(t / 0.14, 0.0, 1.0) * np.clip((dur - t) / 0.24, 0.0, 1.0)

    # Continuous liquid stream: steam/splash filtered noise + rising ceramic cavity formant
    noise = pink_noise(n, rng)
    stream_hi = sos_bandpass(noise, 1800.0, 6200.0, order=3) * 0.30
    stream_mid = sos_bandpass(rng.standard_normal(n), 420.0, 1600.0, order=3) * 0.35

    # Rising cup-fill resonance via time-varying narrow formant sweep (290 Hz -> 680 Hz)
    f_fill = 290.0 + 390.0 * (t / dur) ** 1.35
    phase_fill = 2.0 * math.pi * np.cumsum(f_fill) / SR
    fill_mod = sos_bandpass(rng.standard_normal(n), 18.0, 95.0, order=2)
    cavity = (0.35 + 0.65 * np.abs(fill_mod)) * np.sin(phase_fill) * 0.22

    # Stochastic organic micro-bubbles (damped pitch-gliding droplets)
    bubbles = np.zeros(n, dtype=np.float64)
    n_drops = 68
    for _ in range(n_drops):
        t0 = rng.uniform(0.06, dur - 0.18)
        idx = int(t0 * SR)
        d_len = int(rng.uniform(0.018, 0.048) * SR)
        if idx + d_len >= n:
            continue
        dt = np.arange(d_len, dtype=np.float64) / SR
        progress = t0 / dur
        f_base = rng.uniform(460.0 + 340.0 * progress, 1150.0 + 520.0 * progress)
        f_inst = f_base * (1.0 + 0.38 * dt / (d_len / SR))
        ph = 2.0 * math.pi * np.cumsum(f_inst) / SR
        drop = np.sin(ph) * np.exp(-dt / rng.uniform(0.006, 0.014)) * rng.uniform(0.08, 0.24)
        bubbles[idx : idx + d_len] += drop

    y = (stream_hi + stream_mid + cavity + bubbles) * env
    y = sos_highpass(y, 120.0, order=2)
    return _apply_tiny_room_mono(y, wet=0.14)


def synth_sfx_glass_wipe() -> np.ndarray:
    """Warm palm/cloth gently wiping condensation off a rainy window pane."""
    rng = np.random.default_rng(502)
    dur = 1.20
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR

    # Two smooth human palm-arc sweeps (wipe right, softer return)
    sweep1 = np.exp(-((t - 0.34) / 0.20) ** 2)
    sweep2 = 0.72 * np.exp(-((t - 0.82) / 0.19) ** 2)
    vel_env = sweep1 + sweep2

    base_n = pink_noise(n, rng)
    velvet_friction = sos_bandpass(base_n, 380.0, 2100.0, order=3)
    mist_air = sos_bandpass(rng.standard_normal(n), 2100.0, 4800.0, order=2) * 0.26
    # Subtle glass resonant sheen (gentle, never squeaky)
    sheen_mod = sos_lowpass(np.abs(rng.standard_normal(n)), 24.0, order=2)
    sheen = np.sin(2.0 * math.pi * (1480.0 + 180.0 * np.sin(2.0 * math.pi * 1.6 * t)) * t) * sheen_mod * 0.06

    y = (velvet_friction * 0.72 + mist_air + sheen) * vel_env
    y *= np.clip(t / 0.04, 0.0, 1.0) * np.clip((dur - t) / 0.08, 0.0, 1.0)
    y = sos_highpass(y, 160.0, order=2)
    return _apply_tiny_room_mono(y, wet=0.10)


def synth_sfx_tangerine_peel() -> np.ndarray:
    """Crisp fibrous thumb-peel of a fresh tangerine with tiny citrus-pith tears."""
    rng = np.random.default_rng(503)
    dur = 1.10
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)

    # Three natural thumb-pull fibrous bursts
    bursts = [(0.08, 0.24, 1.0), (0.42, 0.28, 0.88), (0.76, 0.22, 0.72)]
    for start_s, width_s, gain in bursts:
        idx0 = int(start_s * SR)
        m = int(width_s * SR)
        if idx0 + m >= n:
            continue
        bt = np.arange(m, dtype=np.float64) / SR
        # Granular pith fiber rips (clusters of 1–4 ms crisp micro-tears)
        fibers = np.zeros(m, dtype=np.float64)
        for _ in range(28):
            pos = int(rng.uniform(0.0, width_s - 0.012) * SR)
            flen = int(rng.uniform(0.004, 0.014) * SR)
            if pos + flen >= m:
                continue
            ft = np.arange(flen, dtype=np.float64) / SR
            grain = rng.standard_normal(flen) * np.exp(-ft / rng.uniform(0.0018, 0.005))
            fibers[pos : pos + flen] += grain * rng.uniform(0.3, 1.0)
        fibers = sos_bandpass(fibers, 950.0, 5400.0, order=3)
        # Subtle fleshy citrus thumb press low-mid body
        body = sos_bandpass(rng.standard_normal(m), 240.0, 680.0, order=2) * 0.28
        b_env = np.sin(math.pi * bt / width_s) ** 0.7
        y[idx0 : idx0 + m] += gain * (fibers + body) * b_env

    y *= np.clip((dur - t) / 0.06, 0.0, 1.0)
    return _apply_tiny_room_mono(y, wet=0.08)


def synth_sfx_phone_flip_wood() -> np.ndarray:
    """Turning a smartphone face-down onto a warm wooden apartment desk."""
    rng = np.random.default_rng(504)
    dur = 0.65
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)

    # 1. Soft finger lift/turn air brush (0.02..0.14s)
    brush = sos_bandpass(pink_noise(n, rng), 500.0, 2200.0, order=2)
    y += 0.14 * brush * np.exp(-((t - 0.08) / 0.045) ** 2)

    # 2. Primary wooden desk impact at 0.18s + tiny second edge settle at 0.235s
    impacts = [(0.18, 1.0, 118.0, 255.0), (0.238, 0.46, 132.0, 290.0)]
    for t0, amp, f_wood1, f_wood2 in impacts:
        idx = int(t0 * SR)
        m = n - idx
        dt = np.arange(m, dtype=np.float64) / SR
        wood = (
            0.65 * np.sin(2.0 * math.pi * f_wood1 * dt) * np.exp(-dt / 0.026)
            + 0.42 * np.sin(2.0 * math.pi * f_wood2 * dt + 0.4) * np.exp(-dt / 0.015)
            + 0.22 * np.sin(2.0 * math.pi * 640.0 * dt) * np.exp(-dt / 0.008)
        )
        matte_tap = sos_bandpass(rng.standard_normal(m), 600.0, 2800.0, order=2) * np.exp(-dt / 0.0055) * 0.35
        y[idx:] += amp * (wood + matte_tap)

    y = sos_highpass(y, 55.0, order=2)
    return _apply_tiny_room_mono(y, wet=0.14)


def synth_sfx_bag_crinkle() -> np.ndarray:
    """Warm porridge/grocery plastic bag lifted gently off a door handle."""
    rng = np.random.default_rng(505)
    dur = 1.15
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR

    # Sparse polymer-film micro-buckling impulses across two gentle hand motions
    macro = np.exp(-((t - 0.30) / 0.22) ** 2) + 0.85 * np.exp(-((t - 0.78) / 0.24) ** 2)
    impulses = np.zeros(n, dtype=np.float64)
    for _ in range(135):
        pos = int(rng.uniform(0.03, dur - 0.05) * SR)
        impulses[pos] += rng.choice([-1.0, 1.0]) * rng.uniform(0.25, 1.0) * macro[pos]

    # Convolve impulse train with short crisp multi-mode polymer snap IR
    ir_m = int(0.016 * SR)
    it = np.arange(ir_m, dtype=np.float64) / SR
    ir = (
        0.55 * np.sin(2.0 * math.pi * 2150.0 * it) * np.exp(-it / 0.0028)
        + 0.45 * np.sin(2.0 * math.pi * 3850.0 * it + 0.7) * np.exp(-it / 0.0021)
        + 0.30 * np.sin(2.0 * math.pi * 5900.0 * it + 1.3) * np.exp(-it / 0.0014)
        + 0.35 * sos_bandpass(rng.standard_normal(ir_m), 1800.0, 7200.0, order=2) * np.exp(-it / 0.0032)
    )
    crinkle = signal.fftconvolve(impulses, ir, mode="full")[:n]
    rustle = sos_bandpass(pink_noise(n, rng), 1100.0, 4600.0, order=3) * macro * 0.22
    y = crinkle + rustle
    y = sos_lowpass(sos_highpass(y, 450.0, order=2), 7800.0, order=2)
    y *= np.clip(t / 0.025, 0.0, 1.0) * np.clip((dur - t) / 0.07, 0.0, 1.0)
    return _apply_tiny_room_mono(y, wet=0.10)


def synth_sfx_switch_click() -> np.ndarray:
    """Old Chinese hallway wall rocker light switch mechanical click."""
    rng = np.random.default_rng(506)
    dur = 0.45
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)

    # Pre-travel spring release (0.045s) + primary bakelite toggle snap (0.078s)
    events = [
        (0.045, 0.42, [920.0, 2400.0], 0.0035),
        (0.078, 1.00, [340.0, 1180.0, 2650.0, 4150.0], 0.0065),
    ]
    for t0, amp, freqs, decay_s in events:
        idx = int(t0 * SR)
        m = n - idx
        dt = np.arange(m, dtype=np.float64) / SR
        snap = np.zeros(m, dtype=np.float64)
        for fi, f in enumerate(freqs):
            snap += (1.0 / (1.0 + 0.45 * fi)) * np.sin(2.0 * math.pi * f * dt + fi * 0.6) * np.exp(-dt / (decay_s / (1.0 + 0.35 * fi)))
        burst = sos_bandpass(rng.standard_normal(m), 900.0, 5200.0, order=2) * np.exp(-dt / 0.0032) * 0.55
        y[idx:] += amp * (snap + burst)

    # Hollow wall-box short decay
    box_idx = int(0.078 * SR)
    bt = np.arange(n - box_idx, dtype=np.float64) / SR
    y[box_idx:] += 0.32 * np.sin(2.0 * math.pi * 175.0 * bt) * np.exp(-bt / 0.022)

    y = sos_highpass(y, 70.0, order=2)
    y *= np.clip((dur - t) / 0.05, 0.0, 1.0)
    return _apply_tiny_room_mono(y, wet=0.16)


def synth_sfx_radio_tune() -> np.ndarray:
    """Tabletop analog radio dial gently tuning across warm band-limited static onto clarity."""
    rng = np.random.default_rng(507)
    dur = 1.45
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR

    # Analog AM/FM warm static bed fading down as station locks at 1.15s
    static_env = np.clip(t / 0.08, 0.0, 1.0) * (1.0 - 0.72 * np.clip((t - 0.92) / 0.38, 0.0, 1.0)) * np.clip((dur - t) / 0.14, 0.0, 1.0)
    warm_static = sos_bandpass(pink_noise(n, rng), 380.0, 3100.0, order=3) * 0.55

    # Gentle swept heterodyne carrier passing through center at 0.52s & 0.88s (soft, warm)
    f_het1 = 1450.0 - 900.0 * np.clip(t / 0.65, 0.0, 1.0)
    het1 = np.sin(2.0 * math.pi * np.cumsum(f_het1) / SR) * np.exp(-((t - 0.42) / 0.12) ** 2) * 0.14
    f_het2 = 620.0 + 520.0 * np.clip((t - 0.65) / 0.5, 0.0, 1.0)
    het2 = np.sin(2.0 * math.pi * np.cumsum(f_het2) / SR) * np.exp(-((t - 0.84) / 0.11) ** 2) * 0.11

    # Tactile plastic rotary dial soft detent ticks
    detents = np.zeros(n, dtype=np.float64)
    for dt_sec in [0.12, 0.28, 0.45, 0.64, 0.83, 1.02]:
        idx = int(dt_sec * SR)
        m = min(int(0.03 * SR), n - idx)
        tt = np.arange(m, dtype=np.float64) / SR
        tick = (
            0.35 * np.sin(2.0 * math.pi * 240.0 * tt) * np.exp(-tt / 0.005)
            + 0.20 * sos_bandpass(rng.standard_normal(m), 900.0, 2600.0, order=2) * np.exp(-tt / 0.0025)
        )
        detents[idx : idx + m] += tick

    # Subtle warm radio cabinet hum settling at end
    hum = 0.08 * np.sin(2.0 * math.pi * 100.0 * t) * np.clip((t - 0.85) / 0.25, 0.0, 1.0) * np.clip((dur - t) / 0.18, 0.0, 1.0)
    y = warm_static * static_env + het1 + het2 + detents + hum
    return _apply_tiny_room_mono(y, wet=0.12)


def synth_sfx_paper_fold_stamp() -> np.ndarray:
    """Folding a warm linen keepsake card followed by pressing a wooden ink/wax stamp."""
    rng = np.random.default_rng(508)
    dur = 1.35
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR

    # Phase 1: Soft directional paper crease slide (0.06..0.64s)
    fold_env = np.exp(-((t - 0.28) / 0.16) ** 2) + 0.65 * np.exp(-((t - 0.50) / 0.10) ** 2)
    paper_base = sos_bandpass(pink_noise(n, rng), 680.0, 3600.0, order=3) * 0.68
    paper_crisp = sos_bandpass(rng.standard_normal(n), 2800.0, 6200.0, order=2) * 0.22
    fold = (paper_base + paper_crisp) * fold_env

    # Phase 2: Wooden stamp firm warm press (0.82s) + gentle lift (1.02s)
    stamp = np.zeros(n, dtype=np.float64)
    idx_press = int(0.82 * SR)
    m_p = n - idx_press
    dt_p = np.arange(m_p, dtype=np.float64) / SR
    press = (
        0.85 * np.sin(2.0 * math.pi * 135.0 * dt_p) * np.exp(-dt_p / 0.024)
        + 0.45 * np.sin(2.0 * math.pi * 340.0 * dt_p + 0.5) * np.exp(-dt_p / 0.013)
        + 0.30 * sos_bandpass(rng.standard_normal(m_p), 500.0, 2200.0, order=2) * np.exp(-dt_p / 0.008)
    )
    stamp[idx_press:] += press

    idx_lift = int(1.04 * SR)
    m_l = n - idx_lift
    dt_l = np.arange(m_l, dtype=np.float64) / SR
    lift = sos_bandpass(pink_noise(m_l, rng), 900.0, 3400.0, order=2) * np.exp(-dt_l / 0.032) * 0.28
    stamp[idx_lift:] += lift

    y = fold + stamp
    y = sos_highpass(y, 60.0, order=2)
    y *= np.clip(t / 0.02, 0.0, 1.0) * np.clip((dur - t) / 0.08, 0.0, 1.0)
    return _apply_tiny_room_mono(y, wet=0.14)


# ---------------------------------------------------------------------------
# Loudness Measurement, Encoding & Verification
# ---------------------------------------------------------------------------


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def write_wav_f32_to_s16(path: Path, audio: np.ndarray, sr: int = SR) -> None:
    arr = np.asarray(audio, dtype=np.float64)
    if arr.ndim == 1:
        channels = 1
        pcm = arr
    else:
        channels = arr.shape[1]
        pcm = arr
    pcm_clipped = np.clip(pcm, -0.999, 0.999)
    raw = (pcm_clipped * 32767.0).astype("<i2").tobytes()
    cmd = [
        "ffmpeg", "-hide_banner", "-v", "error", "-y",
        "-f", "s16le", "-ar", str(sr), "-ac", str(channels), "-i", "-",
        "-c:a", "pcm_s16le", str(path),
    ]
    subprocess.run(cmd, input=raw, check=True)


def measure_ebur128(path: Path) -> tuple[float | None, float | None]:
    """Run ffmpeg ebur128=peak=true to extract Integrated LUFS and True Peak dBTP."""
    res = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-vn",
         "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, check=True,
    )
    txt = res.stderr
    summary_idx = txt.rfind("Summary:")
    summary = txt[summary_idx:] if summary_idx != -1 else txt
    m_i = re.search(r"I:\s*(-?[0-9]+(?:\.[0-9]+)?)\s*LUFS", summary)
    m_tp = re.search(r"Peak:\s*(-?[0-9]+(?:\.[0-9]+)?)\s*dBFS", summary)
    lufs = float(m_i.group(1)) if m_i else None
    tp = float(m_tp.group(1)) if m_tp else None
    return lufs, tp


def decode_and_verify_ogg(path: Path) -> dict[str, Any]:
    """Decode OGG back through ffmpeg and measure true decoded PCM metrics + ebur128."""
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "a:0",
         "-show_entries", "stream=codec_name,sample_rate,channels,duration",
         "-of", "json", str(path)],
        capture_output=True, text=True, check=True,
    )
    st = json.loads(probe.stdout)["streams"][0]
    sr = int(st["sample_rate"])
    ch = int(st["channels"])
    codec = str(st["codec_name"])

    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-acodec", "pcm_f32le", "-"],
        capture_output=True, check=True,
    ).stdout
    pcm = np.frombuffer(raw, dtype=np.float32)
    if pcm.size == 0:
        return {"exists": True, "error": "empty decoded PCM", "is_silent": True, "is_clipped": False}

    n_frames = pcm.size // ch
    duration_sec = round(n_frames / float(sr), 4)
    abs_pcm = np.abs(pcm)
    peak = float(np.max(abs_pcm))
    rms = float(np.sqrt(np.mean(pcm.astype(np.float64) ** 2)))
    peak_dbfs = round(20.0 * math.log10(max(peak, 1e-12)), 2)
    rms_dbfs = round(20.0 * math.log10(max(rms, 1e-12)), 2)

    # Active-window RMS (above -48 dBFS frames) for short Foley clips
    frame_len = max(1, int(0.02 * sr) * ch)
    n_win = max(1, pcm.size // frame_len)
    win_rms = np.sqrt(np.mean(pcm[: n_win * frame_len].reshape(n_win, frame_len).astype(np.float64) ** 2, axis=1))
    active_mask = win_rms > (10.0 ** (-48.0 / 20.0))
    active_ratio = round(float(np.mean(active_mask)), 3)
    active_rms = float(np.sqrt(np.mean(win_rms[active_mask] ** 2))) if np.any(active_mask) else rms
    active_rms_dbfs = round(20.0 * math.log10(max(active_rms, 1e-12)), 2)

    lufs, tp_dbtp = measure_ebur128(path)
    is_silent = (rms_dbfs < -48.0) or (peak_dbfs < -30.0) or (active_ratio < 0.05)
    is_clipped = (peak_dbfs > -0.5) or (tp_dbtp is not None and tp_dbtp > TRUE_PEAK_CEILING_DBTP)

    return {
        "exists": True,
        "error": None,
        "codec": codec,
        "size_bytes": path.stat().st_size,
        "sample_rate": sr,
        "channels": ch,
        "duration_sec": duration_sec,
        "measured_rms_dbfs": rms_dbfs,
        "measured_active_rms_dbfs": active_rms_dbfs,
        "measured_peak_dbfs": peak_dbfs,
        "measured_lufs": round(lufs, 2) if lufs is not None else None,
        "measured_true_peak_dbtp": round(tp_dbtp, 2) if tp_dbtp is not None else None,
        "active_signal_ratio": active_ratio,
        "is_silent": is_silent,
        "is_clipped": is_clipped,
        "sha256": sha256_file(path),
    }


def calibrate_to_lufs_in_ram(audio: np.ndarray, target_lufs: float, tmp_dir: Path, tag: str) -> np.ndarray:
    """Measure exact ITU-R BS.1770 LUFS via ffmpeg ebur128 and apply linear gain + transparent soft limiter."""
    # Pre-scale to comfortable level so ebur128 never hits -70 LUFS gate floor
    arr = np.asarray(audio, dtype=np.float64)
    rms = float(np.sqrt(np.mean(arr * arr))) + 1e-12
    arr = arr * ((10.0 ** (target_lufs / 20.0)) / rms)
    arr = soft_limit(arr, PRE_ENCODE_PEAK_CEILING_DBFS)

    probe_wav = tmp_dir / f"{tag}_probe.wav"
    write_wav_f32_to_s16(probe_wav, arr, SR)
    lufs, _ = measure_ebur128(probe_wav)

    if lufs is not None and lufs > -60.0:
        gain_db = clamp_f(target_lufs - lufs, -18.0, 18.0)
        arr = arr * (10.0 ** (gain_db / 20.0))
        arr = soft_limit(arr, PRE_ENCODE_PEAK_CEILING_DBFS)
        # Second refinement pass if soft-limiter trimmed energy
        write_wav_f32_to_s16(probe_wav, arr, SR)
        lufs2, _ = measure_ebur128(probe_wav)
        if lufs2 is not None and lufs2 > -60.0 and abs(target_lufs - lufs2) > 0.35:
            gain2_db = clamp_f(target_lufs - lufs2, -6.0, 6.0)
            arr = soft_limit(arr * (10.0 ** (gain2_db / 20.0)), PRE_ENCODE_PEAK_CEILING_DBFS)
    else:
        # Very short transient clip (<0.5s) where 400ms ebur128 gate under-registers:
        # calibrate active-window RMS to target_lufs with peak headroom <= -1.8 dBFS.
        abs_a = np.abs(arr)
        active = abs_a > (0.04 * float(np.max(abs_a) + 1e-12))
        act_rms = float(np.sqrt(np.mean(arr[active] ** 2))) if np.any(active) else rms
        gain = (10.0 ** (target_lufs / 20.0)) / (act_rms + 1e-12)
        arr = soft_limit(arr * gain, PRE_ENCODE_PEAK_CEILING_DBFS)
    return arr


def encode_bgm_loop(
    asset_id: str,
    raw_stereo: np.ndarray,
    out_ogg: Path,
    tmp_dir: Path,
) -> dict[str, Any]:
    """Normalize stereo acoustic stem to -24 LUFS, then cut seamless 16.0s loop via loop_audio.py."""
    cal = calibrate_to_lufs_in_ram(raw_stereo, BGM_TARGET_LUFS, tmp_dir, asset_id)
    src_wav = tmp_dir / f"{asset_id}_master.wav"
    write_wav_f32_to_s16(src_wav, cal, SR)

    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    res = subprocess.run(
        [
            sys.executable, str(LOOP_AUDIO_SCRIPT),
            str(src_wav),
            "--start", "1.2",
            "--length", "16.0",
            "--xfade", "1.2",
            "-o", str(out_ogg),
        ],
        capture_output=True, text=True, check=True,
    )
    loop_meta = json.loads(res.stdout.strip())

    # Final post-loop loudness trim if equal-power xfade shifted LUFS by > 0.6 LU
    lufs_post, tp_post = measure_ebur128(out_ogg)
    if lufs_post is not None and lufs_post > -60.0 and (abs(lufs_post - BGM_TARGET_LUFS) > 0.6 or (tp_post is not None and tp_post > -1.2)):
        gain_db = clamp_f(BGM_TARGET_LUFS - lufs_post, -6.0, 6.0)
        re_cal = soft_limit(cal * (10.0 ** (gain_db / 20.0)), PRE_ENCODE_PEAK_CEILING_DBFS)
        write_wav_f32_to_s16(src_wav, re_cal, SR)
        res = subprocess.run(
            [
                sys.executable, str(LOOP_AUDIO_SCRIPT),
                str(src_wav),
                "--start", "1.2",
                "--length", "16.0",
                "--xfade", "1.2",
                "-o", str(out_ogg),
            ],
            capture_output=True, text=True, check=True,
        )
        loop_meta = json.loads(res.stdout.strip())
    return loop_meta


def encode_foley_ogg(
    asset_id: str,
    raw_mono: np.ndarray,
    out_ogg: Path,
    tmp_dir: Path,
) -> None:
    """Calibrate tactile Foley to -18 LUFS target (active loudness) and encode clean OGG Vorbis."""
    cal = calibrate_to_lufs_in_ram(raw_mono, FOLEY_TARGET_LUFS, tmp_dir, asset_id)
    src_wav = tmp_dir / f"{asset_id}_master.wav"
    write_wav_f32_to_s16(src_wav, cal, SR)
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-v", "error", "-y",
            "-i", str(src_wav),
            "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "5",
            str(out_ogg),
        ],
        check=True,
    )


# ---------------------------------------------------------------------------
# Asset Specs
# ---------------------------------------------------------------------------

BGM_SPECS: list[dict[str, Any]] = [
    {
        "asset_id": "bgm_rain_night_felt",
        "filename": "bgm_rain_night_felt.ogg",
        "scene_ids": ["scene_00", "scene_00_title_warm_window", "scene_01", "scene_01_rain_commute_store", "scene_02", "scene_02_apt_night_desk", "prologue_bus", "convenience_store", "balcony"],
        "mood": "rain_night_warm_lamp",
        "description": "Sparse felt-hammer upright piano in Dmaj9 over subtle warm wooden resonance.",
        "synth": synth_bgm_rain_night_felt,
    },
    {
        "asset_id": "bgm_outage_warm_hum",
        "filename": "bgm_outage_warm_hum.ogg",
        "scene_ids": ["scene_03", "scene_03_hallway_outage_awning", "hallway", "awning"],
        "mood": "outage_flashlight_warmth",
        "description": "Intimate warm bowed cello/wood-bass drone with sparse acoustic nylon guitar harmonics in G/Em7.",
        "synth": synth_bgm_outage_warm_hum,
    },
    {
        "asset_id": "bgm_dusk_honey_chord",
        "filename": "bgm_dusk_honey_chord.ogg",
        "scene_ids": ["scene_04", "scene_04_dusk_doorway_kitchen", "dining_table"],
        "mood": "steam_dusk_honey",
        "description": "Fingerpicked nylon guitar arpeggios and muted felt-piano fifths in Fmaj7.",
        "synth": synth_bgm_dusk_honey_chord,
    },
    {
        "asset_id": "bgm_morning_sunlight_piano",
        "filename": "bgm_morning_sunlight_piano.ogg",
        "scene_ids": ["scene_05", "scene_05_morning_open_window", "breakfast_street", "morning"],
        "mood": "morning_sunlight",
        "description": "Clear open-lid acoustic piano and airy nylon harmonic shimmer in Cmaj9.",
        "synth": synth_bgm_morning_sunlight_piano,
    },
]

FOLEY_SPECS: list[dict[str, Any]] = [
    {
        "asset_id": "sfx_water_pour",
        "filename": "sfx_water_pour.ogg",
        "props": ["prop_hot_cup", "prop_hot_bowl", "prop_thermos"],
        "gestures": ["POUR", "HOLD_WARMTH"],
        "description": "Hot water/broth pouring into a ceramic cup with rising cavity pitch and soft steam.",
        "synth": synth_sfx_water_pour,
    },
    {
        "asset_id": "sfx_glass_wipe",
        "filename": "sfx_glass_wipe.ogg",
        "props": ["prop_store_glass", "prop_rain_window"],
        "gestures": ["WIPE", "DRAG_WIPE"],
        "description": "Warm palm gently wiping condensation mist off a rainy window.",
        "synth": synth_sfx_glass_wipe,
    },
    {
        "asset_id": "sfx_tangerine_peel",
        "filename": "sfx_tangerine_peel.ogg",
        "props": ["prop_tangerine"],
        "gestures": ["PEEL", "SLIDE_OPEN"],
        "description": "Crisp fibrous thumb-peel of a fresh tangerine.",
        "synth": synth_sfx_tangerine_peel,
    },
    {
        "asset_id": "sfx_phone_flip_wood",
        "filename": "sfx_phone_flip_wood.ogg",
        "props": ["prop_phone"],
        "gestures": ["FLIP", "TAP_TOUCH"],
        "description": "Turning a phone face-down gently onto a warm wooden apartment desk.",
        "synth": synth_sfx_phone_flip_wood,
    },
    {
        "asset_id": "sfx_bag_crinkle",
        "filename": "sfx_bag_crinkle.ogg",
        "props": ["prop_veggie_bag", "prop_porridge_bag", "prop_riceball", "prop_tissue_pack"],
        "gestures": ["SLIDE_OPEN", "PLACE"],
        "description": "Warm porridge or grocery plastic bag lifted from a door handle.",
        "synth": synth_sfx_bag_crinkle,
    },
    {
        "asset_id": "sfx_switch_click",
        "filename": "sfx_switch_click.ogg",
        "props": ["prop_hall_switch", "prop_desk_lamp"],
        "gestures": ["TAP_TOUCH", "PLACE"],
        "description": "Old Chinese apartment wall rocker light switch mechanical click.",
        "synth": synth_sfx_switch_click,
    },
    {
        "asset_id": "sfx_radio_tune",
        "filename": "sfx_radio_tune.ogg",
        "props": ["prop_radio"],
        "gestures": ["PEEL", "SLIDE_OPEN"],
        "description": "Tabletop analog radio dial gently tuning across warm static onto clear reception.",
        "synth": synth_sfx_radio_tune,
    },
    {
        "asset_id": "sfx_paper_fold_stamp",
        "filename": "sfx_paper_fold_stamp.ogg",
        "props": ["prop_envelope_stamp", "prop_calendar_note"],
        "gestures": ["PLACE", "TAP_TOUCH"],
        "description": "Folding a warm linen keepsake card followed by pressing a wooden ink/wax stamp.",
        "synth": synth_sfx_paper_fold_stamp,
    },
]


def run_pipeline(verify_only: bool) -> int:
    bgm_entries: list[dict[str, Any]] = []
    foley_entries: list[dict[str, Any]] = []
    broken: list[str] = []
    silent: list[str] = []
    clipped: list[str] = []
    sha_mismatches: list[str] = []

    existing_manifest: dict[str, Any] = {}
    if verify_only and OUT_MANIFEST_PATH.exists():
        existing_manifest = json.loads(OUT_MANIFEST_PATH.read_text(encoding="utf-8"))
    expected_shas: dict[str, str] = {}
    for sec in ("music_stems", "foley_sfx"):
        for item in existing_manifest.get(sec, []):
            if "asset_id" in item and "sha256" in item:
                expected_shas[str(item["asset_id"])] = str(item["sha256"])

    with tempfile.TemporaryDirectory(prefix="pkson_s3_audio_") as td:
        tmp_dir = Path(td)

        for spec in BGM_SPECS:
            out_ogg = OUT_MUSIC_DIR / spec["filename"]
            loop_meta: dict[str, Any] = {}
            if not verify_only:
                raw_audio = spec["synth"]()
                loop_meta = encode_bgm_loop(spec["asset_id"], raw_audio, out_ogg, tmp_dir)
            if not out_ogg.exists():
                broken.append(str(out_ogg.relative_to(REPO_ROOT)))
                continue
            metrics = decode_and_verify_ogg(out_ogg)
            if metrics.get("error"):
                broken.append(str(out_ogg.relative_to(REPO_ROOT)))
            if metrics.get("is_silent"):
                silent.append(str(out_ogg.relative_to(REPO_ROOT)))
            if metrics.get("is_clipped"):
                clipped.append(str(out_ogg.relative_to(REPO_ROOT)))
            if verify_only and spec["asset_id"] in expected_shas:
                if metrics["sha256"] != expected_shas[spec["asset_id"]]:
                    sha_mismatches.append(spec["asset_id"])
            bgm_entries.append({
                "asset_id": spec["asset_id"],
                "category": "music_stem",
                "res_path": f"res://assets/audio/music/{spec['filename']}",
                "rel_path": f"game/assets/audio/music/{spec['filename']}",
                "intended_bus": "MusicDuck",
                "target_lufs": BGM_TARGET_LUFS,
                "loop_enabled": True,
                "loop_params": loop_meta,
                "scene_ids": spec["scene_ids"],
                "mood": spec["mood"],
                "description": spec["description"],
                "license": "CC0 / Original Studio Acoustic Synthesis",
                **metrics,
            })

        for spec in FOLEY_SPECS:
            out_ogg = OUT_SFX_DIR / spec["filename"]
            if not verify_only:
                raw_audio = spec["synth"]()
                encode_foley_ogg(spec["asset_id"], raw_audio, out_ogg, tmp_dir)
            if not out_ogg.exists():
                broken.append(str(out_ogg.relative_to(REPO_ROOT)))
                continue
            metrics = decode_and_verify_ogg(out_ogg)
            if metrics.get("error"):
                broken.append(str(out_ogg.relative_to(REPO_ROOT)))
            if metrics.get("is_silent"):
                silent.append(str(out_ogg.relative_to(REPO_ROOT)))
            if metrics.get("is_clipped"):
                clipped.append(str(out_ogg.relative_to(REPO_ROOT)))
            if verify_only and spec["asset_id"] in expected_shas:
                if metrics["sha256"] != expected_shas[spec["asset_id"]]:
                    sha_mismatches.append(spec["asset_id"])
            foley_entries.append({
                "asset_id": spec["asset_id"],
                "category": "tactile_foley",
                "res_path": f"res://assets/audio/sfx/{spec['filename']}",
                "rel_path": f"game/assets/audio/sfx/{spec['filename']}",
                "intended_bus": "SFX",
                "target_lufs": FOLEY_TARGET_LUFS,
                "loop_enabled": False,
                "props": spec["props"],
                "gestures": spec["gestures"],
                "description": spec["description"],
                "license": "CC0 / Original Studio Acoustic Synthesis",
                **metrics,
            })

    total_music_bytes = sum(int(e.get("size_bytes", 0)) for e in bgm_entries)
    total_foley_bytes = sum(int(e.get("size_bytes", 0)) for e in foley_entries)
    bgm_lufs_vals = [float(e["measured_lufs"]) for e in bgm_entries if e.get("measured_lufs") is not None]
    all_tp_vals = [
        float(e["measured_true_peak_dbtp"])
        for e in (bgm_entries + foley_entries)
        if e.get("measured_true_peak_dbtp") is not None
    ]

    verification_summary = {
        "music_stems_count": len(bgm_entries),
        "foley_sfx_count": len(foley_entries),
        "total_generated_oggs": len(bgm_entries) + len(foley_entries),
        "total_music_mb": round(total_music_bytes / (1024 * 1024), 3),
        "total_foley_mb": round(total_foley_bytes / (1024 * 1024), 3),
        "total_mb": round((total_music_bytes + total_foley_bytes) / (1024 * 1024), 3),
        "music_lufs_range": [min(bgm_lufs_vals), max(bgm_lufs_vals)] if bgm_lufs_vals else [],
        "max_true_peak_dbtp": max(all_tp_vals) if all_tp_vals else None,
        "broken_count": len(broken),
        "broken_files": broken,
        "silent_count": len(silent),
        "silent_files": silent,
        "clipped_count": len(clipped),
        "clipped_files": clipped,
        "sha256_mismatch_count": len(sha_mismatches),
        "sha256_mismatches": sha_mismatches,
    }

    manifest_out = {
        "schema_version": "reboot_v9.stage3_foley_bgm_manifest.v1",
        "generated_at_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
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
        "routing_invariants": {
            "music_bus": "MusicDuck",
            "foley_bus": "SFX",
            "players_on_master": 0,
        },
        "verification_summary": verification_summary,
        "music_stems": bgm_entries,
        "foley_sfx": foley_entries,
    }

    if not verify_only:
        OUT_MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
        OUT_MANIFEST_PATH.write_text(json.dumps(manifest_out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print("=== Stage 3 Warm Acoustic Music & Tactile Foley Summary ===")
    print(
        f"Generated OGGs : music={len(bgm_entries)} ({verification_summary['total_music_mb']} MB), "
        f"foley={len(foley_entries)} ({verification_summary['total_foley_mb']} MB), "
        f"total={verification_summary['total_generated_oggs']} ({verification_summary['total_mb']} MB)"
    )
    for e in bgm_entries:
        print(
            f"  [MUSIC] {e['asset_id']:28s} dur={e['duration_sec']:5.2f}s  "
            f"LUFS={str(e['measured_lufs']):>6s}  TP={str(e['measured_true_peak_dbtp']):>5s} dBTP  "
            f"RMS={e['measured_rms_dbfs']:6.2f} dBFS  sha={e['sha256'][:12]}"
        )
    for e in foley_entries:
        print(
            f"  [FOLEY] {e['asset_id']:28s} dur={e['duration_sec']:5.2f}s  "
            f"LUFS={str(e['measured_lufs']):>6s}  actRMS={e['measured_active_rms_dbfs']:6.2f}  "
            f"TP={str(e['measured_true_peak_dbtp']):>5s} dBTP  sha={e['sha256'][:12]}"
        )
    print(
        f"Integrity      : broken={len(broken)}, silent={len(silent)}, "
        f"clipped={len(clipped)}, sha_mismatch={len(sha_mismatches)}"
    )
    if not verify_only:
        print(f"Manifest       : {OUT_MANIFEST_PATH}")

    failed = (
        len(broken) > 0
        or len(silent) > 0
        or len(clipped) > 0
        or len(sha_mismatches) > 0
        or len(bgm_entries) != 4
        or len(foley_entries) != 8
    )
    if failed:
        print("[FAIL] Stage 3 BGM/Foley verification failed.", file=sys.stderr)
        return 1
    print("[PASS] 4 seamless warm music stems + 8 realistic Foley OGGs verified (0 broken, 0 silent, 0 clipped).")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate and verify Stage 3 warm acoustic music stems and everyday Foley.")
    ap.add_argument("--verify-only", action="store_true", help="Verify existing OGGs and manifest SHA-256 without regenerating.")
    args = ap.parse_args()
    return run_pipeline(verify_only=args.verify_only)


if __name__ == "__main__":
    sys.exit(main())
