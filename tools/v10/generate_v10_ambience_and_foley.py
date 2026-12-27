#!/usr/bin/env python3
"""Procedural CC0 v10 Atmospheric Loops & Tactile Domestic Foley Generator.

Generates 12 grounded, zero-clipping Chinese domestic audio assets at 24 kHz
Vorbis OGG for 《给明天留一份》 v10.0:
  - 4 seamless stereo ambient loops (10-14s, -24.0 LUFS, true peak <= -1.5 dBTP)
  - 8 mono tactile domestic Foley SFX (0.35-2.2s, -18.0 LUFS, true peak <= -1.5 dBTP)

Writes verified metrics and SHA-256 checksums to:
  game/data/audio/v10_foley_manifest.json

Usage:
  python3 tools/v10/generate_v10_ambience_and_foley.py
  python3 tools/v10/generate_v10_ambience_and_foley.py --verify-only
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import math
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any, Callable

import numpy as np
from scipy import signal

REPO_ROOT = Path(__file__).resolve().parents[2]
AMBIENT_DIR = REPO_ROOT / "game" / "assets" / "audio" / "ambient"
SFX_DIR = REPO_ROOT / "game" / "assets" / "audio" / "sfx"
MANIFEST_PATH = REPO_ROOT / "game" / "data" / "audio" / "v10_foley_manifest.json"
LOOP_AUDIO_SCRIPT = REPO_ROOT / ".agents" / "skills" / "asset-gen" / "scripts" / "loop_audio.py"

SR = 24000
AMBIENT_TARGET_LUFS = -24.0
FOLEY_TARGET_LUFS = -18.0
TRUE_PEAK_CEILING_DBTP = -1.5
PRE_ENCODE_CEILING_AMBIENT_DBFS = -2.4
PRE_ENCODE_CEILING_FOLEY_DBFS = -2.6

CANONICAL_BUSES = [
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


# ---------------------------------------------------------------------------
# Core DSP & Acoustic Helpers (24 kHz safe)
# ---------------------------------------------------------------------------


def clamp_float(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def _safe_freq(freq_hz: float, sr: int = SR) -> float:
    return clamp_float(freq_hz, 12.0, sr * 0.45)


def sos_lowpass(audio: np.ndarray, cutoff_hz: float, sr: int = SR, order: int = 4) -> np.ndarray:
    sos = signal.butter(order, _safe_freq(cutoff_hz, sr) / (sr * 0.5), btype="low", output="sos")
    return signal.sosfilt(sos, audio, axis=0)


def sos_highpass(audio: np.ndarray, cutoff_hz: float, sr: int = SR, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, _safe_freq(cutoff_hz, sr) / (sr * 0.5), btype="high", output="sos")
    return signal.sosfilt(sos, audio, axis=0)


def sos_bandpass(
    audio: np.ndarray, low_hz: float, high_hz: float, sr: int = SR, order: int = 3
) -> np.ndarray:
    lo = _safe_freq(low_hz, sr)
    hi = _safe_freq(max(high_hz, lo + 25.0), sr)
    sos = signal.butter(order, [lo / (sr * 0.5), hi / (sr * 0.5)], btype="band", output="sos")
    return signal.sosfilt(sos, audio, axis=0)


def peaking_resonator(
    audio: np.ndarray, center_hz: float, q_factor: float, sr: int = SR
) -> np.ndarray:
    w0 = _safe_freq(center_hz, sr) / (sr * 0.5)
    b_coef, a_coef = signal.iirpeak(w0, max(0.7, q_factor))
    return signal.lfilter(b_coef, a_coef, audio, axis=0)


def pink_noise(num_samples: int, rng: np.random.Generator) -> np.ndarray:
    white = rng.standard_normal(num_samples)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(num_samples, d=1.0 / SR)
    scale = 1.0 / np.maximum(freqs, 18.0) ** 0.5
    scale[0] = 0.0
    pink = np.fft.irfft(spec * scale, n=num_samples)
    std = float(np.std(pink)) + 1e-12
    return pink / std


def brown_noise(num_samples: int, rng: np.random.Generator) -> np.ndarray:
    white = rng.standard_normal(num_samples)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(num_samples, d=1.0 / SR)
    scale = 1.0 / np.maximum(freqs, 12.0) ** 0.95
    scale[0] = 0.0
    brown = np.fft.irfft(spec * scale, n=num_samples)
    std = float(np.std(brown)) + 1e-12
    return brown / std


def apply_fade(audio: np.ndarray, fade_in_sec: float = 0.008, fade_out_sec: float = 0.015) -> np.ndarray:
    out = np.array(audio, dtype=np.float64, copy=True)
    n_samples = out.shape[0]
    n_in = min(int(fade_in_sec * SR), n_samples // 3)
    n_out = min(int(fade_out_sec * SR), n_samples // 3)
    if n_in > 1:
        ramp_in = 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, n_in))
        if out.ndim == 2:
            out[:n_in] *= ramp_in[:, None]
        else:
            out[:n_in] *= ramp_in
    if n_out > 1:
        ramp_out = 0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, n_out))
        if out.ndim == 2:
            out[-n_out:] *= ramp_out[:, None]
        else:
            out[-n_out:] *= ramp_out
    return out


def place_mono(buf: np.ndarray, grain: np.ndarray, start_sec: float, gain: float = 1.0) -> None:
    idx = int(round(start_sec * SR))
    if idx >= len(buf) or idx + len(grain) <= 0:
        return
    src_start = max(0, -idx)
    dst_start = max(0, idx)
    length = min(len(grain) - src_start, len(buf) - dst_start)
    if length > 0:
        buf[dst_start : dst_start + length] += grain[src_start : src_start + length] * gain


def place_stereo(
    buf: np.ndarray, mono_grain: np.ndarray, start_sec: float, pan: float = 0.0, gain: float = 1.0
) -> None:
    idx = int(round(start_sec * SR))
    if idx >= buf.shape[0] or idx + len(mono_grain) <= 0:
        return
    src_start = max(0, -idx)
    dst_start = max(0, idx)
    length = min(len(mono_grain) - src_start, buf.shape[0] - dst_start)
    if length <= 0:
        return
    pan_clamped = clamp_float(pan, -1.0, 1.0)
    angle = (pan_clamped + 1.0) * 0.25 * math.pi
    seg = mono_grain[src_start : src_start + length] * gain
    buf[dst_start : dst_start + length, 0] += seg * math.cos(angle)
    buf[dst_start : dst_start + length, 1] += seg * math.sin(angle)


def warm_domestic_room_stereo(
    stereo: np.ndarray, decay_sec: float = 0.65, wet: float = 0.18, seed: int = 101
) -> np.ndarray:
    rng = np.random.default_rng(seed)
    ir_len = int(decay_sec * SR)
    t_axis = np.arange(ir_len, dtype=np.float64) / SR
    env = np.exp(-t_axis / (decay_sec * 0.28))

    out = np.zeros_like(stereo, dtype=np.float64)
    for ch_idx in range(2):
        ir = rng.standard_normal(ir_len) * env
        taps = [0.008, 0.015, 0.023, 0.036, 0.052]
        for tap_idx, tap_sec in enumerate(taps):
            sample_pos = int((tap_sec + ch_idx * 0.0027) * SR)
            if sample_pos < ir_len:
                ir[sample_pos] += (0.55 ** tap_idx) * (1.0 if tap_idx % 2 == 0 else -0.8)
        ir = sos_lowpass(ir, 3200.0, order=2)
        ir /= math.sqrt(float(np.sum(ir * ir)) + 1e-12)
        wet_sig = signal.fftconvolve(stereo[:, ch_idx], ir, mode="full")[: stereo.shape[0]]
        out[:, ch_idx] = stereo[:, ch_idx] * (1.0 - wet) + wet_sig * wet
    return out


def tiny_room_mono(mono: np.ndarray, decay_sec: float = 0.28, wet: float = 0.14, seed: int = 202) -> np.ndarray:
    rng = np.random.default_rng(seed)
    ir_len = int(decay_sec * SR)
    t_axis = np.arange(ir_len, dtype=np.float64) / SR
    ir = rng.standard_normal(ir_len) * np.exp(-t_axis / (decay_sec * 0.24))
    for tap_idx, tap_sec in enumerate([0.0045, 0.009, 0.016, 0.024]):
        pos = int(tap_sec * SR)
        if pos < ir_len:
            ir[pos] += 0.65 * (0.52 ** tap_idx)
    ir = sos_lowpass(ir, 4200.0, order=2)
    ir /= math.sqrt(float(np.sum(ir * ir)) + 1e-12)
    wet_sig = signal.fftconvolve(mono, ir, mode="full")[: len(mono)]
    return mono * (1.0 - wet) + wet_sig * wet


def soft_limit(audio: np.ndarray, ceiling_db: float) -> np.ndarray:
    arr = np.asarray(audio, dtype=np.float64)
    ceiling = 10.0 ** (ceiling_db / 20.0)
    knee = ceiling * 0.72
    abs_val = np.abs(arr)
    over = np.maximum(0.0, abs_val - knee)
    headroom = max(1e-6, ceiling - knee)
    shaped = np.where(abs_val <= knee, abs_val, knee + headroom * np.tanh(over / headroom))
    return np.sign(arr) * np.minimum(shaped, ceiling * 0.999)


def minnaert_bubble(
    freq_hz: float, dur_sec: float, chirp_ratio: float = 1.18, decay_ratio: float = 0.24
) -> np.ndarray:
    n_samples = max(16, int(dur_sec * SR))
    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    inst_freq = freq_hz * (1.0 + (chirp_ratio - 1.0) * (t_axis / max(dur_sec, 1e-4)) ** 0.85)
    phase = 2.0 * math.pi * np.cumsum(inst_freq) / SR
    attack = 1.0 - np.exp(-t_axis / 0.0012)
    decay = np.exp(-t_axis / max(0.0025, dur_sec * decay_ratio))
    return np.sin(phase) * attack * decay


# ---------------------------------------------------------------------------
# 4 Seamless Stereo Ambient Loops (10-14s target loop length)
# ---------------------------------------------------------------------------


def synth_amb_balcony_rain_chime() -> np.ndarray:
    """Soft rain on an aluminum awning + occasional muted ceramic wind-chime."""
    rng = np.random.default_rng(1001)
    total_sec = 16.0
    n_samples = int(total_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    swell_l = 0.88 + 0.12 * np.sin(2.0 * math.pi * (t_axis / 12.0) + 0.3)
    swell_r = 0.88 + 0.12 * np.sin(2.0 * math.pi * (t_axis / 12.0) + 1.1)
    rain_bed_l = sos_bandpass(pink_noise(n_samples, rng), 320.0, 6200.0, order=3) * swell_l
    rain_bed_r = sos_bandpass(pink_noise(n_samples, rng), 340.0, 6000.0, order=3) * swell_r
    low_city_l = sos_bandpass(brown_noise(n_samples, rng), 45.0, 210.0, order=2)
    low_city_r = sos_bandpass(brown_noise(n_samples, rng), 45.0, 210.0, order=2)

    stereo[:, 0] += rain_bed_l * 0.24 + low_city_l * 0.15
    stereo[:, 1] += rain_bed_r * 0.24 + low_city_r * 0.15

    drop_time = 0.02
    while drop_time < total_sec - 0.1:
        drop_time += rng.exponential(1.0 / 68.0)
        is_heavy = rng.random() < 0.16
        dur = rng.uniform(0.024, 0.052) if is_heavy else rng.uniform(0.011, 0.024)
        n_d = int(dur * SR)
        td = np.arange(n_d, dtype=np.float64) / SR
        if is_heavy:
            base_f = rng.uniform(540.0, 1180.0)
            metal_f = base_f * rng.uniform(2.35, 2.95)
            grain = (
                0.75 * np.sin(2.0 * math.pi * base_f * td) * np.exp(-td / 0.012)
                + 0.35 * np.sin(2.0 * math.pi * metal_f * td) * np.exp(-td / 0.008)
                + 0.28 * sos_bandpass(rng.standard_normal(n_d), 900.0, 4800.0, order=2) * np.exp(-td / 0.004)
            )
            gain = rng.uniform(0.08, 0.16)
        else:
            f1 = rng.uniform(1650.0, 4400.0)
            f2 = f1 * rng.uniform(1.62, 1.98)
            grain = (
                0.55 * np.sin(2.0 * math.pi * f1 * td) * np.exp(-td / 0.0065)
                + 0.28 * np.sin(2.0 * math.pi * f2 * td) * np.exp(-td / 0.004)
                + 0.35 * sos_highpass(rng.standard_normal(n_d), 2200.0, order=2) * np.exp(-td / 0.0025)
            )
            gain = rng.uniform(0.035, 0.095)
        grain *= 1.0 - np.exp(-td / 0.0005)
        place_stereo(stereo, grain, drop_time, pan=rng.uniform(-0.85, 0.85), gain=gain)

    chime_events = [
        (3.45, 659.25, 0.11, 0.42),
        (3.82, 783.99, 0.085, 0.48),
        (8.90, 587.33, 0.095, 0.38),
        (9.35, 880.00, 0.075, 0.45),
        (11.65, 659.25, 0.07, 0.40),
    ]
    for start_t, f0, amp, pan in chime_events:
        dur = 1.65
        n_c = int(dur * SR)
        tc = np.arange(n_c, dtype=np.float64) / SR
        attack = 1.0 - np.exp(-tc / 0.0035)
        partials = [
            (1.00, 1.00, 0.46),
            (2.26, 0.34, 0.22),
            (3.71, 0.11, 0.11),
        ]
        note = np.zeros(n_c, dtype=np.float64)
        for ratio, weight, tau in partials:
            note += weight * np.sin(2.0 * math.pi * f0 * ratio * tc) * np.exp(-tc / tau)
        tap = sos_bandpass(rng.standard_normal(n_c), 1200.0, 2900.0, order=2) * np.exp(-tc / 0.006) * 0.14
        note = sos_lowpass((note + tap) * attack, 3100.0, order=2)
        place_stereo(stereo, note, start_t, pan=pan, gain=amp)

    stereo = warm_domestic_room_stereo(stereo, decay_sec=0.72, wet=0.20, seed=1011)
    stereo = sos_highpass(stereo, 32.0, order=2)
    return stereo


def synth_amb_convenience_fridge() -> np.ndarray:
    """Gentle warm 24h store low hum (50 Hz mains) + muffled rain outside glass."""
    rng = np.random.default_rng(1002)
    total_sec = 16.0
    n_samples = int(total_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    harmonics = [
        (50.0, 0.34, 0.0),
        (100.0, 0.46, 0.4),
        (150.0, 0.22, 1.1),
        (200.0, 0.14, 2.0),
        (250.0, 0.065, 0.7),
        (300.0, 0.04, 1.6),
    ]
    hum_l = np.zeros(n_samples, dtype=np.float64)
    hum_r = np.zeros(n_samples, dtype=np.float64)
    breathe = 0.94 + 0.06 * np.sin(2.0 * math.pi * (t_axis / 12.0))
    for freq, amp, ph in harmonics:
        hum_l += amp * np.sin(2.0 * math.pi * freq * t_axis + ph)
        hum_r += amp * np.sin(2.0 * math.pi * freq * t_axis + ph + 0.18)

    fan_air = sos_bandpass(pink_noise(n_samples, rng), 110.0, 920.0, order=3)
    cabinet_res = peaking_resonator(fan_air, 118.0, 4.5) * 0.14 + peaking_resonator(fan_air, 236.0, 5.0) * 0.09
    fridge_mono = (fan_air * 0.22 + cabinet_res) * breathe
    stereo[:, 0] += hum_l * breathe * 0.28 + fridge_mono * 0.42
    stereo[:, 1] += hum_r * breathe * 0.34 + fridge_mono * 0.56

    rain_out_l = sos_lowpass(sos_highpass(pink_noise(n_samples, rng), 160.0, order=2), 980.0, order=4)
    rain_out_r = sos_lowpass(sos_highpass(pink_noise(n_samples, rng), 160.0, order=2), 860.0, order=4)
    rain_mod = 0.86 + 0.14 * np.sin(2.0 * math.pi * (t_axis / 12.0) + 2.1)
    stereo[:, 0] += rain_out_l * rain_mod * 0.27
    stereo[:, 1] += rain_out_r * rain_mod * 0.16

    drop_t = 0.15
    while drop_t < total_sec - 0.12:
        drop_t += rng.exponential(1.0 / 14.0)
        dur = rng.uniform(0.018, 0.036)
        n_d = int(dur * SR)
        td = np.arange(n_d, dtype=np.float64) / SR
        f0 = rng.uniform(420.0, 880.0)
        tap = (
            np.sin(2.0 * math.pi * f0 * td) * np.exp(-td / 0.008) * 0.65
            + sos_bandpass(rng.standard_normal(n_d), 300.0, 1100.0, order=2) * np.exp(-td / 0.005) * 0.45
        )
        place_stereo(stereo, tap, drop_t, pan=rng.uniform(-0.75, -0.15), gain=rng.uniform(0.04, 0.10))

    car_dur = 4.2
    n_car = int(car_dur * SR)
    tc = np.arange(n_car, dtype=np.float64) / SR
    car_env = np.sin(math.pi * tc / car_dur) ** 2.2
    car_noise = sos_bandpass(pink_noise(n_car, rng), 140.0, 620.0, order=3) * car_env * 0.16
    pan_sweep = np.linspace(-0.75, 0.55, n_car)
    idx0 = int(5.4 * SR)
    ang = (pan_sweep + 1.0) * 0.25 * math.pi
    stereo[idx0 : idx0 + n_car, 0] += car_noise * np.cos(ang)
    stereo[idx0 : idx0 + n_car, 1] += car_noise * np.sin(ang)

    stereo = warm_domestic_room_stereo(stereo, decay_sec=0.48, wet=0.14, seed=1022)
    stereo = sos_highpass(stereo, 28.0, order=2)
    return stereo


def synth_amb_alley_evening() -> np.ndarray:
    """Post-rain evening courtyard crickets + distant muffled neighborhood warmth."""
    rng = np.random.default_rng(1003)
    total_sec = 17.0
    n_samples = int(total_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    air_l = sos_bandpass(pink_noise(n_samples, rng), 90.0, 760.0, order=3)
    air_r = sos_bandpass(pink_noise(n_samples, rng), 95.0, 740.0, order=3)
    warmth_mod = 0.85 + 0.15 * np.sin(2.0 * math.pi * (t_axis / 13.0) + 0.7)
    stereo[:, 0] += air_l * warmth_mod * 0.22
    stereo[:, 1] += air_r * warmth_mod * 0.22

    leaf_env = np.clip(np.sin(2.0 * math.pi * (t_axis / 13.0) * 2.0 + 0.4), 0.0, 1.0) ** 1.6
    leaf_l = sos_bandpass(pink_noise(n_samples, rng), 1100.0, 3400.0, order=3) * (0.25 + 0.75 * leaf_env)
    leaf_r = sos_bandpass(pink_noise(n_samples, rng), 1150.0, 3300.0, order=3) * (0.25 + 0.75 * leaf_env)
    stereo[:, 0] += leaf_l * 0.045
    stereo[:, 1] += leaf_r * 0.045

    cricket_profiles = [
        (4280.0, 31.0, -0.52, 0.12, 0.45, 1.18, 0.34),
        (4560.0, 35.5, 0.46, 0.085, 0.92, 1.42, 0.28),
        (3980.0, 27.5, -0.12, 0.06, 1.35, 1.85, 0.42),
    ]
    for carrier_hz, pulse_hz, pan, gain, offset, period, base_dur in cricket_profiles:
        cur_t = offset
        while cur_t < total_sec - 0.5:
            dur = base_dur * rng.uniform(0.85, 1.18)
            n_c = int(dur * SR)
            tc = np.arange(n_c, dtype=np.float64) / SR
            pulse_wave = np.maximum(0.0, np.sin(2.0 * math.pi * pulse_hz * tc)) ** 1.8
            macro_env = np.sin(math.pi * tc / dur) ** 0.75
            f_jitter = carrier_hz * (1.0 + 0.004 * np.sin(2.0 * math.pi * 6.0 * tc))
            phase = 2.0 * math.pi * np.cumsum(f_jitter) / SR
            chirp = (np.sin(phase) + 0.16 * np.sin(2.0 * phase)) * pulse_wave * macro_env
            chirp = sos_bandpass(chirp, carrier_hz * 0.75, min(9800.0, carrier_hz * 2.1), order=2)
            place_stereo(stereo, chirp, cur_t, pan=pan + rng.uniform(-0.04, 0.04), gain=gain * rng.uniform(0.82, 1.12))
            cur_t += period * rng.uniform(0.85, 1.22)

    drip_times = [2.6, 5.8, 9.1, 11.9, 14.7]
    for drip_t in drip_times:
        bubble = minnaert_bubble(rng.uniform(760.0, 1220.0), dur_sec=0.038, chirp_ratio=1.52, decay_ratio=0.22)
        splash = sos_bandpass(rng.standard_normal(int(0.025 * SR)), 1200.0, 3600.0, order=2)
        splash *= np.exp(-np.arange(len(splash)) / (0.006 * SR)) * 0.25
        grain = bubble.copy()
        grain[: len(splash)] += splash
        place_stereo(stereo, grain, drip_t, pan=rng.uniform(-0.6, 0.6), gain=rng.uniform(0.07, 0.12))

    murmur_noise = sos_bandpass(brown_noise(n_samples, rng), 130.0, 440.0, order=3)
    cadence = 0.55 + 0.45 * np.sin(2.0 * math.pi * 0.42 * t_axis) * np.sin(2.0 * math.pi * 1.15 * t_axis + 0.9)
    stereo[:, 0] += murmur_noise * cadence * 0.08
    stereo[:, 1] += murmur_noise * cadence * 0.11

    stereo = warm_domestic_room_stereo(stereo, decay_sec=0.82, wet=0.22, seed=1033)
    stereo = sos_highpass(stereo, 30.0, order=2)
    return stereo


def synth_amb_morning_market_breeze() -> np.ndarray:
    """Sunlit open-window breeze + distant soft morning birds & faint bicycle bell."""
    rng = np.random.default_rng(1004)
    total_sec = 16.0
    n_samples = int(total_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    stereo = np.zeros((n_samples, 2), dtype=np.float64)

    gust_l = 0.72 + 0.28 * np.sin(2.0 * math.pi * (t_axis / 12.0) + 0.2) + 0.10 * np.sin(2.0 * math.pi * (2.0 * t_axis / 12.0))
    gust_r = 0.72 + 0.28 * np.sin(2.0 * math.pi * (t_axis / 12.0) + 0.95) + 0.10 * np.sin(2.0 * math.pi * (2.0 * t_axis / 12.0) + 0.5)
    breeze_l = sos_bandpass(pink_noise(n_samples, rng), 180.0, 2100.0, order=3) * gust_l
    breeze_r = sos_bandpass(pink_noise(n_samples, rng), 190.0, 2000.0, order=3) * gust_r
    curtain_l = sos_bandpass(pink_noise(n_samples, rng), 90.0, 380.0, order=2) * (0.5 + 0.5 * gust_l)
    curtain_r = sos_bandpass(pink_noise(n_samples, rng), 90.0, 380.0, order=2) * (0.5 + 0.5 * gust_r)
    stereo[:, 0] += breeze_l * 0.22 + curtain_l * 0.14
    stereo[:, 1] += breeze_r * 0.22 + curtain_r * 0.14

    lane_bed = sos_bandpass(pink_noise(n_samples, rng), 200.0, 720.0, order=3)
    lane_mod = 0.84 + 0.16 * np.sin(2.0 * math.pi * (t_axis / 12.0) + 1.7)
    stereo[:, 0] += lane_bed * lane_mod * 0.12
    stereo[:, 1] += lane_bed * lane_mod * 0.13

    bird_phrases = [
        (2.30, [(0.0, 2850.0, 3650.0, 3100.0, 0.13), (0.17, 3200.0, 4100.0, 3550.0, 0.11)], -0.45, 0.11),
        (5.15, [(0.0, 2500.0, 3250.0, 2900.0, 0.14), (0.19, 2950.0, 3450.0, 2600.0, 0.16), (0.41, 3100.0, 3850.0, 3400.0, 0.11)], 0.52, 0.095),
        (8.85, [(0.0, 3300.0, 4050.0, 3200.0, 0.10), (0.14, 3450.0, 4250.0, 3600.0, 0.12)], -0.25, 0.09),
        (11.40, [(0.0, 2650.0, 3400.0, 2850.0, 0.13), (0.18, 2900.0, 3750.0, 3100.0, 0.14)], 0.38, 0.085),
    ]
    for phrase_t, notes, pan, gain in bird_phrases:
        for note_off, f_a, f_b, f_c, dur in notes:
            n_b = int(dur * SR)
            tb = np.arange(n_b, dtype=np.float64) / SR
            u_axis = tb / max(dur, 1e-4)
            freq_curve = (1 - u_axis) ** 2 * f_a + 2 * (1 - u_axis) * u_axis * f_b + u_axis ** 2 * f_c
            freq_curve *= 1.0 + 0.012 * np.sin(2.0 * math.pi * 34.0 * tb)
            phase = 2.0 * math.pi * np.cumsum(freq_curve) / SR
            env = np.sin(math.pi * u_axis) ** 1.15
            chirp = (np.sin(phase) + 0.18 * np.sin(2.0 * phase)) * env
            chirp = sos_lowpass(chirp, 5200.0, order=2)
            place_stereo(stereo, chirp, phrase_t + note_off, pan=pan, gain=gain)

    for ring_idx, ring_off in enumerate([0.0, 0.145]):
        dur = 0.85
        n_bell = int(dur * SR)
        tb = np.arange(n_bell, dtype=np.float64) / SR
        bell_partials = [
            (2180.0, 1.00, 0.24),
            (4395.0, 0.38, 0.13),
            (6140.0, 0.16, 0.07),
        ]
        bell = np.zeros(n_bell, dtype=np.float64)
        for freq, wt, tau in bell_partials:
            bell += wt * np.sin(2.0 * math.pi * freq * tb) * np.exp(-tb / tau)
        bell *= 1.0 - np.exp(-tb / 0.0018)
        bell = sos_lowpass(bell, 4600.0, order=2)
        place_stereo(stereo, bell, 7.20 + ring_off, pan=0.42 if ring_idx == 0 else 0.38, gain=0.072 if ring_idx == 0 else 0.088)

    stereo = warm_domestic_room_stereo(stereo, decay_sec=0.75, wet=0.22, seed=1044)
    stereo = sos_highpass(stereo, 30.0, order=2)
    return stereo


# ---------------------------------------------------------------------------
# 8 Tactile Domestic Foley SFX (0.35-2.2s mono, 24 kHz, -18 LUFS)
# ---------------------------------------------------------------------------


def synth_sfx_kettle_boil_pour() -> np.ndarray:
    """Warm electric kettle click & gentle hot water pour into ceramic cup."""
    rng = np.random.default_rng(2001)
    dur_sec = 2.05
    n_samples = int(dur_sec * SR)
    buf = np.zeros(n_samples, dtype=np.float64)

    for off, freq, amp in [(0.030, 1450.0, 0.42), (0.044, 2180.0, 0.58), (0.047, 360.0, 0.36)]:
        n_c = int(0.045 * SR)
        tc = np.arange(n_c, dtype=np.float64) / SR
        click = (
            np.sin(2.0 * math.pi * freq * tc) * np.exp(-tc / 0.0045)
            + 0.45 * sos_bandpass(rng.standard_normal(n_c), 700.0, 4200.0, order=2) * np.exp(-tc / 0.003)
        )
        place_mono(buf, click, off, gain=amp)

    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    simmer_env = np.clip((t_axis - 0.05) / 0.14, 0.0, 1.0) * np.clip((1.88 - t_axis) / 0.35, 0.0, 1.0)
    simmer = sos_bandpass(pink_noise(n_samples, rng), 260.0, 1900.0, order=3) * simmer_env * 0.12
    buf += simmer

    pour_start, pour_end = 0.18, 1.88
    pour_dur = pour_end - pour_start
    n_pour = int(pour_dur * SR)
    tp = np.arange(n_pour, dtype=np.float64) / SR
    pour_env = np.clip(tp / 0.11, 0.0, 1.0) * np.clip((pour_dur - tp) / 0.22, 0.0, 1.0)
    pour_env *= 0.88 + 0.12 * np.sin(2.0 * math.pi * 2.4 * tp)

    stream = sos_bandpass(pink_noise(n_pour, rng), 420.0, 4600.0, order=3) * pour_env * 0.34
    steam = sos_bandpass(rng.standard_normal(n_pour), 3200.0, 8400.0, order=3) * pour_env * 0.085

    bubbles = np.zeros(n_pour, dtype=np.float64)
    bt = 0.015
    while bt < pour_dur - 0.06:
        bt += rng.exponential(1.0 / 115.0)
        progress = clamp_float(bt / pour_dur, 0.0, 1.0)
        cavity_f = 460.0 + 780.0 * (progress ** 1.25)
        f_bub = cavity_f * rng.uniform(0.74, 1.48)
        b_grain = minnaert_bubble(f_bub, dur_sec=rng.uniform(0.014, 0.032), chirp_ratio=rng.uniform(1.12, 1.32))
        place_mono(bubbles, b_grain, bt, gain=rng.uniform(0.06, 0.18))

    pour_raw = stream + bubbles * 0.95
    n_bands = 6
    cavity_shaped = np.zeros(n_pour, dtype=np.float64)
    progress_arr = tp / pour_dur
    for b_idx in range(n_bands):
        center_p = b_idx / (n_bands - 1)
        center_hz = 460.0 + 820.0 * (center_p ** 1.25)
        weight = np.exp(-0.5 * ((progress_arr - center_p) / 0.22) ** 2)
        band_sig = peaking_resonator(pour_raw, center_hz, q_factor=3.6)
        cavity_shaped += band_sig * weight
    cavity_shaped = cavity_shaped / 1.65 + steam

    place_mono(buf, cavity_shaped, pour_start, gain=0.95)
    buf = tiny_room_mono(buf, decay_sec=0.26, wet=0.14, seed=2101)
    buf = sos_highpass(buf, 42.0, order=2)
    return apply_fade(buf, fade_in_sec=0.008, fade_out_sec=0.045)


def synth_sfx_stray_cat_purr() -> np.ndarray:
    """Soft gentle kitten/cat purr & tiny warm vocal chirp."""
    rng = np.random.default_rng(2002)
    dur_sec = 1.95
    n_samples = int(dur_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR

    breath_cycle = 0.56 + 0.44 * np.sin(2.0 * math.pi * (t_axis / 0.94) - 0.5)
    purr_rate = 25.5 + 1.4 * np.sin(2.0 * math.pi * (t_axis / 0.94))
    purr_phase = 2.0 * math.pi * np.cumsum(purr_rate) / SR
    purr_pulse = (0.5 + 0.5 * np.sin(purr_phase)) ** 1.55

    larynx_tone = (
        0.65 * np.sin(purr_phase)
        + 0.45 * np.sin(2.0 * purr_phase + 0.4)
        + 0.28 * np.sin(3.0 * purr_phase + 0.9)
        + 0.14 * np.sin(4.0 * purr_phase + 1.2)
    )
    rumble_noise = sos_bandpass(brown_noise(n_samples, rng), 55.0, 290.0, order=3)
    nasal_air = sos_bandpass(pink_noise(n_samples, rng), 360.0, 1450.0, order=3)

    overall_env = np.clip(t_axis / 0.14, 0.0, 1.0) * np.clip((dur_sec - t_axis) / 0.24, 0.0, 1.0)
    purr = (
        (larynx_tone * 0.48 + rumble_noise * 0.72) * (0.35 + 0.65 * purr_pulse) * breath_cycle
        + nasal_air * purr_pulse * breath_cycle * 0.18
    ) * overall_env
    purr = sos_lowpass(purr, 1850.0, order=3)

    chirp_start = 0.76
    chirp_dur = 0.40
    n_ch = int(chirp_dur * SR)
    tc = np.arange(n_ch, dtype=np.float64) / SR
    u_axis = tc / chirp_dur
    f0_curve = 330.0 + 275.0 * np.sin(math.pi * (u_axis ** 0.78)) * 0.95 + 115.0 * u_axis
    glottal_phase = 2.0 * math.pi * np.cumsum(f0_curve) / SR
    glottal = (
        1.00 * np.sin(glottal_phase)
        + 0.58 * np.sin(2.0 * glottal_phase + 0.2)
        + 0.30 * np.sin(3.0 * glottal_phase + 0.5)
        + 0.14 * np.sin(4.0 * glottal_phase + 0.8)
    )
    trill_depth = 0.42 * np.exp(-tc / 0.16)
    trill_mod = 1.0 - trill_depth * (0.5 - 0.5 * np.cos(2.0 * math.pi * 27.0 * tc))
    chirp_env = np.sin(math.pi * (u_axis ** 0.85)) ** 1.1
    formant_1 = peaking_resonator(glottal, 690.0, q_factor=3.2)
    formant_2 = peaking_resonator(glottal, 1580.0, q_factor=4.0)
    chirp = sos_lowpass((formant_1 * 0.62 + formant_2 * 0.38) * trill_mod * chirp_env, 2900.0, order=3)

    buf = purr.copy()
    place_mono(buf, chirp, chirp_start, gain=0.68)
    buf = tiny_room_mono(buf, decay_sec=0.22, wet=0.10, seed=2102)
    buf = sos_highpass(buf, 38.0, order=2)
    return apply_fade(buf, fade_in_sec=0.015, fade_out_sec=0.05)


def synth_sfx_parcel_locker_beep() -> np.ndarray:
    """Clean soft parcel locker keypad chime & metal door latch pop."""
    rng = np.random.default_rng(2003)
    dur_sec = 1.38
    n_samples = int(dur_sec * SR)
    buf = np.zeros(n_samples, dtype=np.float64)

    n_k = int(0.03 * SR)
    tk = np.arange(n_k, dtype=np.float64) / SR
    key_click = (
        np.sin(2.0 * math.pi * 920.0 * tk) * np.exp(-tk / 0.0035) * 0.5
        + sos_bandpass(rng.standard_normal(n_k), 1200.0, 4200.0, order=2) * np.exp(-tk / 0.0028) * 0.4
    )
    place_mono(buf, key_click, 0.035, gain=0.45)

    chime_notes = [
        (0.11, 987.77, 0.135, 0.55),
        (0.255, 1318.51, 0.21, 0.62),
    ]
    for start_t, freq, ndur, amp in chime_notes:
        n_b = int(ndur * SR)
        tb = np.arange(n_b, dtype=np.float64) / SR
        env = (1.0 - np.exp(-tb / 0.004)) * np.exp(-tb / (ndur * 0.42))
        env *= np.clip((ndur - tb) / 0.018, 0.0, 1.0)
        tone = (
            1.00 * np.sin(2.0 * math.pi * freq * tb)
            + 0.14 * np.sin(2.0 * math.pi * (freq * 2.0) * tb)
            + 0.04 * np.sin(2.0 * math.pi * (freq * 3.0) * tb)
        ) * env
        tone = peaking_resonator(tone, 1450.0, q_factor=1.6)
        place_mono(buf, tone, start_t, gain=amp)

    n_sol = int(0.045 * SR)
    ts = np.arange(n_sol, dtype=np.float64) / SR
    solenoid = (
        np.sin(2.0 * math.pi * 540.0 * ts) * np.exp(-ts / 0.005) * 0.7
        + np.sin(2.0 * math.pi * 1680.0 * ts) * np.exp(-ts / 0.003) * 0.5
        + sos_bandpass(rng.standard_normal(n_sol), 900.0, 5400.0, order=2) * np.exp(-ts / 0.004) * 0.6
    )
    place_mono(buf, solenoid, 0.58, gain=0.65)

    n_pop = int(0.55 * SR)
    tp = np.arange(n_pop, dtype=np.float64) / SR
    panel_modes = [
        (178.0, 0.85, 0.068),
        (392.0, 0.52, 0.045),
        (835.0, 0.34, 0.030),
        (1790.0, 0.18, 0.016),
    ]
    pop = np.zeros(n_pop, dtype=np.float64)
    for freq, wt, tau in panel_modes:
        pop += wt * np.sin(2.0 * math.pi * freq * tp) * np.exp(-tp / tau)
    pop *= 1.0 - np.exp(-tp / 0.0012)
    latch_noise = sos_bandpass(rng.standard_normal(n_pop), 650.0, 4800.0, order=2) * np.exp(-tp / 0.012) * 0.45
    rattle_t = np.maximum(0.0, tp - 0.095)
    rattle_mask = tp >= 0.095
    rattle = np.where(
        rattle_mask,
        (np.sin(2.0 * math.pi * 430.0 * rattle_t) * 0.22 + np.sin(2.0 * math.pi * 1120.0 * rattle_t) * 0.12)
        * np.exp(-rattle_t / 0.022),
        0.0,
    )
    place_mono(buf, pop + latch_noise + rattle, 0.635, gain=0.82)

    buf = tiny_room_mono(buf, decay_sec=0.28, wet=0.14, seed=2103)
    buf = sos_highpass(buf, 45.0, order=2)
    return apply_fade(buf, fade_in_sec=0.006, fade_out_sec=0.04)


def synth_sfx_radio_dial_static() -> np.ndarray:
    """Authentic warm analog FM tuning sweep & brief gentle static burst."""
    rng = np.random.default_rng(2004)
    dur_sec = 1.65
    n_samples = int(dur_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR

    static_raw = sos_bandpass(pink_noise(n_samples, rng), 320.0, 4900.0, order=3)
    crackle_impulses = (rng.random(n_samples) < 0.006).astype(np.float64) * rng.standard_normal(n_samples)
    crackle = sos_bandpass(crackle_impulses, 900.0, 5600.0, order=2) * 1.4

    dip_1 = 1.0 - 0.55 * np.exp(-0.5 * ((t_axis - 0.62) / 0.10) ** 2)
    dip_2 = 1.0 - 0.62 * np.exp(-0.5 * ((t_axis - 1.32) / 0.18) ** 2)
    macro_env = np.clip(t_axis / 0.055, 0.0, 1.0) * np.clip((dur_sec - t_axis) / 0.18, 0.0, 1.0)
    static_bed = (static_raw * 0.68 + crackle * 0.22) * dip_1 * dip_2 * macro_env

    het_freq = (
        1850.0 * np.exp(-t_axis / 0.26)
        + 420.0
        + 780.0 * np.exp(-0.5 * ((t_axis - 0.92) / 0.16) ** 2)
    )
    het_phase = 2.0 * math.pi * np.cumsum(het_freq) / SR
    het_env = (
        0.48 * np.exp(-0.5 * ((t_axis - 0.34) / 0.14) ** 2)
        + 0.36 * np.exp(-0.5 * ((t_axis - 0.92) / 0.13) ** 2)
    )
    heterodyne = np.sin(het_phase) * het_env * 0.24

    station_env_1 = np.exp(-0.5 * ((t_axis - 0.62) / 0.095) ** 2)
    station_env_2 = np.exp(-0.5 * ((t_axis - 1.30) / 0.21) ** 2) * np.clip((dur_sec - t_axis) / 0.18, 0.0, 1.0)
    warm_chord_1 = (
        0.5 * np.sin(2.0 * math.pi * 293.66 * t_axis)
        + 0.4 * np.sin(2.0 * math.pi * 440.00 * t_axis)
        + 0.3 * np.sin(2.0 * math.pi * 554.37 * t_axis)
    ) * station_env_1 * 0.34
    warm_chord_2 = (
        0.55 * np.sin(2.0 * math.pi * 261.63 * t_axis)
        + 0.45 * np.sin(2.0 * math.pi * 329.63 * t_axis)
        + 0.35 * np.sin(2.0 * math.pi * 392.00 * t_axis)
        + 0.22 * np.sin(2.0 * math.pi * 493.88 * t_axis)
    ) * station_env_2 * 0.42

    buf = static_bed + heterodyne + warm_chord_1 + warm_chord_2
    for click_t, amp in [(0.025, 0.28), (0.48, 0.14), (1.16, 0.22)]:
        n_c = int(0.02 * SR)
        tc = np.arange(n_c, dtype=np.float64) / SR
        detent = sos_bandpass(rng.standard_normal(n_c), 1100.0, 3800.0, order=2) * np.exp(-tc / 0.0028)
        place_mono(buf, detent, click_t, gain=amp)

    buf = sos_bandpass(buf, 190.0, 4200.0, order=3)
    buf = peaking_resonator(buf, 880.0, q_factor=1.3) * 0.35 + buf * 0.65
    buf = tiny_room_mono(buf, decay_sec=0.22, wet=0.12, seed=2104)
    return apply_fade(buf, fade_in_sec=0.008, fade_out_sec=0.045)


def synth_sfx_wechat_chime_soft() -> np.ndarray:
    """Subtle warm muted phone vibration + soft notification tap."""
    rng = np.random.default_rng(2005)
    dur_sec = 0.88
    n_samples = int(dur_sec * SR)
    buf = np.zeros(n_samples, dtype=np.float64)

    for vib_start, vib_dur, gain in [(0.040, 0.115, 0.58), (0.195, 0.105, 0.52)]:
        n_v = int(vib_dur * SR)
        tv = np.arange(n_v, dtype=np.float64) / SR
        env = np.sin(math.pi * tv / vib_dur) ** 0.65
        motor = (
            1.00 * np.sin(2.0 * math.pi * 158.0 * tv)
            + 0.42 * np.sin(2.0 * math.pi * 316.0 * tv + 0.3)
            + 0.18 * np.sin(2.0 * math.pi * 474.0 * tv + 0.8)
        )
        wood_couple = sos_bandpass(brown_noise(n_v, rng), 95.0, 380.0, order=2) * 0.25
        vib = sos_lowpass((motor + wood_couple) * env, 620.0, order=3)
        place_mono(buf, vib, vib_start, gain=gain)

    chime_notes = [
        (0.365, 783.99, 0.22, 0.58),
        (0.475, 1046.50, 0.36, 0.72),
    ]
    for start_t, freq, ndur, amp in chime_notes:
        n_n = int(ndur * SR)
        tn = np.arange(n_n, dtype=np.float64) / SR
        env = (1.0 - np.exp(-tn / 0.005)) * np.exp(-tn / (ndur * 0.34))
        tone = (
            1.00 * np.sin(2.0 * math.pi * freq * tn)
            + 0.16 * np.sin(2.0 * math.pi * (freq * 2.0) * tn) * np.exp(-tn / 0.045)
            + 0.05 * np.sin(2.0 * math.pi * (freq * 3.98) * tn) * np.exp(-tn / 0.018)
        ) * env
        mallet = sos_bandpass(rng.standard_normal(n_n), 600.0, 2200.0, order=2) * np.exp(-tn / 0.004) * 0.09
        place_mono(buf, sos_lowpass(tone + mallet, 3400.0, order=2), start_t, gain=amp)

    buf = tiny_room_mono(buf, decay_sec=0.22, wet=0.14, seed=2105)
    buf = sos_highpass(buf, 42.0, order=2)
    return apply_fade(buf, fade_in_sec=0.006, fade_out_sec=0.035)


def synth_sfx_wax_seal_press() -> np.ndarray:
    """Warm heavy brass stamp pressing softly into warm wax on cotton paper."""
    rng = np.random.default_rng(2006)
    dur_sec = 1.24
    n_samples = int(dur_sec * SR)
    buf = np.zeros(n_samples, dtype=np.float64)

    n_td = int(0.28 * SR)
    tt = np.arange(n_td, dtype=np.float64) / SR
    thud_f = 165.0 * np.exp(-tt / 0.045) + 78.0
    thud = np.sin(2.0 * math.pi * np.cumsum(thud_f) / SR) * (1.0 - np.exp(-tt / 0.003)) * np.exp(-tt / 0.032)
    brass = (
        0.24 * np.sin(2.0 * math.pi * 1160.0 * tt) * np.exp(-tt / 0.014)
        + 0.10 * np.sin(2.0 * math.pi * 2380.0 * tt) * np.exp(-tt / 0.008)
    )
    paper_touch = sos_bandpass(pink_noise(n_td, rng), 500.0, 2800.0, order=2) * np.exp(-tt / 0.022) * 0.22
    place_mono(buf, thud * 0.90 + brass + paper_touch, 0.05, gain=0.88)

    n_wax = int(0.60 * SR)
    tw = np.arange(n_wax, dtype=np.float64) / SR
    wax_env = np.sin(math.pi * (tw / 0.60) ** 0.72) ** 1.3
    wax_fric = sos_bandpass(brown_noise(n_wax, rng), 140.0, 1250.0, order=3) * wax_env
    creaks = np.zeros(n_wax, dtype=np.float64)
    for c_t in [0.08, 0.16, 0.25, 0.36, 0.45]:
        g_dur = rng.uniform(0.028, 0.055)
        n_g = int(g_dur * SR)
        tg = np.arange(n_g, dtype=np.float64) / SR
        cf = rng.uniform(340.0, 820.0)
        creak = (
            np.sin(2.0 * math.pi * cf * tg * (1.0 - 0.25 * tg / g_dur))
            * np.sin(math.pi * tg / g_dur)
            * 0.35
        )
        place_mono(creaks, creak, c_t, gain=rng.uniform(0.28, 0.55))
    wax_body = sos_lowpass(wax_fric * 0.75 + creaks * 0.55, 1650.0, order=3)
    place_mono(buf, wax_body, 0.16, gain=0.72)

    n_lift = int(0.32 * SR)
    tl = np.arange(n_lift, dtype=np.float64) / SR
    suction = minnaert_bubble(440.0, dur_sec=0.042, chirp_ratio=1.65, decay_ratio=0.22) * 0.55
    release_pad = np.zeros(n_lift, dtype=np.float64)
    place_mono(release_pad, suction, 0.015, gain=0.85)
    paper_settle = sos_bandpass(pink_noise(n_lift, rng), 320.0, 2100.0, order=2) * np.exp(-tl / 0.045) * 0.20
    brass_lift = np.sin(2.0 * math.pi * 1240.0 * tl) * np.exp(-tl / 0.011) * 0.14
    place_mono(buf, release_pad + paper_settle + brass_lift, 0.86, gain=0.72)

    buf = tiny_room_mono(buf, decay_sec=0.24, wet=0.14, seed=2106)
    buf = sos_highpass(buf, 38.0, order=2)
    return apply_fade(buf, fade_in_sec=0.008, fade_out_sec=0.04)


def synth_sfx_pothos_water_pour() -> np.ndarray:
    """Gentle water trickle into potted plant soil."""
    rng = np.random.default_rng(2007)
    dur_sec = 1.76
    n_samples = int(dur_sec * SR)
    t_axis = np.arange(n_samples, dtype=np.float64) / SR
    buf = np.zeros(n_samples, dtype=np.float64)

    flow_env = np.clip((t_axis - 0.06) / 0.14, 0.0, 1.0) * np.clip((1.56 - t_axis) / 0.26, 0.0, 1.0)
    flow_env *= 0.84 + 0.16 * np.sin(2.0 * math.pi * 3.1 * t_axis + 0.4)
    trickle_stream = sos_bandpass(pink_noise(n_samples, rng), 620.0, 4800.0, order=3) * flow_env * 0.34
    soil_body = sos_bandpass(brown_noise(n_samples, rng), 180.0, 820.0, order=3) * flow_env * 0.32
    buf += trickle_stream + soil_body

    drop_t = 0.09
    while drop_t < 1.54:
        drop_t += rng.exponential(1.0 / 62.0)
        f_drop = rng.uniform(380.0, 1280.0)
        b_grain = minnaert_bubble(f_drop, dur_sec=rng.uniform(0.012, 0.026), chirp_ratio=rng.uniform(1.08, 1.24), decay_ratio=0.19)
        env_w = float(np.interp(drop_t, t_axis, flow_env))
        place_mono(buf, b_grain, drop_t, gain=rng.uniform(0.05, 0.14) * (0.35 + 0.65 * env_w))

    soak_env = np.clip((t_axis - 0.28) / 0.25, 0.0, 1.0) * np.clip((dur_sec - t_axis) / 0.32, 0.0, 1.0)
    crackle_spikes = (rng.random(n_samples) < 0.022).astype(np.float64) * rng.standard_normal(n_samples)
    soak_fizz = sos_bandpass(crackle_spikes, 2200.0, 7400.0, order=3) * soak_env * 0.38
    buf += soak_fizz

    n_leaf = int(0.055 * SR)
    tl = np.arange(n_leaf, dtype=np.float64) / SR
    leaf_pat = (
        np.sin(2.0 * math.pi * 620.0 * tl) * np.exp(-tl / 0.009) * 0.45
        + sos_bandpass(rng.standard_normal(n_leaf), 800.0, 3200.0, order=2) * np.exp(-tl / 0.006) * 0.35
    )
    place_mono(buf, leaf_pat, 1.48, gain=0.45)

    buf = tiny_room_mono(buf, decay_sec=0.25, wet=0.12, seed=2107)
    buf = sos_highpass(buf, 42.0, order=2)
    return apply_fade(buf, fade_in_sec=0.010, fade_out_sec=0.05)


def synth_sfx_linen_page_turn() -> np.ndarray:
    """Warm thick cotton-paper journal page turn."""
    rng = np.random.default_rng(2008)
    dur_sec = 0.76
    n_samples = int(dur_sec * SR)
    buf = np.zeros(n_samples, dtype=np.float64)

    n_catch = int(0.14 * SR)
    tc = np.arange(n_catch, dtype=np.float64) / SR
    catch_env = np.sin(math.pi * tc / 0.14) ** 1.15
    catch = sos_bandpass(pink_noise(n_catch, rng), 1350.0, 5400.0, order=3) * catch_env
    place_mono(buf, catch, 0.03, gain=0.44)

    n_turn = int(0.46 * SR)
    tt = np.arange(n_turn, dtype=np.float64) / SR
    u_axis = tt / 0.46
    turn_env = np.sin(math.pi * (u_axis ** 0.85)) ** 1.05
    base_noise = pink_noise(n_turn, rng)

    band_hi = sos_bandpass(base_noise, 1400.0, 4800.0, order=3) * np.exp(-0.5 * ((u_axis - 0.25) / 0.24) ** 2)
    band_mid = sos_bandpass(base_noise, 460.0, 1750.0, order=3) * np.exp(-0.5 * ((u_axis - 0.52) / 0.28) ** 2)
    band_body = sos_bandpass(brown_noise(n_turn, rng), 140.0, 520.0, order=3) * np.exp(-0.5 * ((u_axis - 0.58) / 0.30) ** 2)
    flutter = 0.86 + 0.14 * np.sin(2.0 * math.pi * 19.0 * tt + 0.4)
    page_sweep = (band_hi * 0.42 + band_mid * 0.68 + band_body * 0.55) * turn_env * flutter
    place_mono(buf, page_sweep, 0.11, gain=0.92)

    n_set = int(0.24 * SR)
    ts = np.arange(n_set, dtype=np.float64) / SR
    set_env = (1.0 - np.exp(-ts / 0.008)) * np.exp(-ts / 0.055)
    pat = sos_bandpass(brown_noise(n_set, rng), 120.0, 640.0, order=3) * set_env * 0.68
    whisper = sos_bandpass(pink_noise(n_set, rng), 900.0, 3200.0, order=2) * np.exp(-ts / 0.042) * 0.24
    place_mono(buf, pat + whisper, 0.49, gain=0.80)

    buf = tiny_room_mono(buf, decay_sec=0.22, wet=0.11, seed=2108)
    buf = sos_highpass(buf, 48.0, order=2)
    return apply_fade(buf, fade_in_sec=0.006, fade_out_sec=0.03)


# ---------------------------------------------------------------------------
# Encoding, LUFS Calibration, Seam & Integrity Verification
# ---------------------------------------------------------------------------


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_wav_f32_to_s16(path: Path, audio: np.ndarray, sr: int = SR) -> None:
    arr = np.asarray(audio, dtype=np.float64)
    channels = 1 if arr.ndim == 1 else arr.shape[1]
    clipped = np.clip(arr, -0.999, 0.999)
    raw = (clipped * 32767.0).astype("<i2").tobytes()
    cmd = [
        "ffmpeg", "-hide_banner", "-v", "error", "-y",
        "-f", "s16le", "-ar", str(sr), "-ac", str(channels), "-i", "-",
        "-c:a", "pcm_s16le", str(path),
    ]
    subprocess.run(cmd, input=raw, check=True)


def measure_ebur128(path: Path) -> tuple[float | None, float | None]:
    """Run ffmpeg ebur128=peak=true to extract Integrated LUFS and True Peak dBTP."""
    res = subprocess.run(
        [
            "ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-vn",
            "-af", "ebur128=peak=true", "-f", "null", "-",
        ],
        capture_output=True, text=True, check=True,
    )
    txt = res.stderr
    summary_idx = txt.rfind("Summary:")
    summary = txt[summary_idx:] if summary_idx != -1 else txt
    m_i = re.search(r"I:\s*(-?[0-9]+(?:\.[0-9]+)?)\s*LUFS", summary)
    m_tp = re.search(r"Peak:\s*(-?[0-9]+(?:\.[0-9]+)?)\s*dBFS", summary)
    lufs = float(m_i.group(1)) if m_i else None
    tp_dbtp = float(m_tp.group(1)) if m_tp else None
    return lufs, tp_dbtp


def calibrate_to_lufs(
    audio: np.ndarray, target_lufs: float, peak_ceiling_dbfs: float, tmp_dir: Path, tag: str
) -> np.ndarray:
    arr = np.asarray(audio, dtype=np.float64)
    arr = arr - np.mean(arr, axis=0, keepdims=True)
    rms = float(np.sqrt(np.mean(arr * arr))) + 1e-12
    arr = arr * ((10.0 ** (target_lufs / 20.0)) / rms)
    arr = soft_limit(arr, peak_ceiling_dbfs)

    probe_wav = tmp_dir / f"{tag}_probe.wav"
    for _ in range(3):
        write_wav_f32_to_s16(probe_wav, arr, SR)
        lufs, tp_dbtp = measure_ebur128(probe_wav)
        if lufs is None or lufs <= -65.0:
            abs_a = np.abs(arr)
            active = abs_a > (0.04 * float(np.max(abs_a) + 1e-12))
            act_rms = float(np.sqrt(np.mean(arr[active] ** 2))) if np.any(active) else rms
            gain = (10.0 ** (target_lufs / 20.0)) / (act_rms + 1e-12)
            arr = soft_limit(arr * gain, peak_ceiling_dbfs)
            break
        err_lufs = target_lufs - lufs
        tp_over = (tp_dbtp - (TRUE_PEAK_CEILING_DBTP - 0.35)) if tp_dbtp is not None else 0.0
        if abs(err_lufs) <= 0.25 and tp_over <= 0.0:
            break
        gain_db = clamp_float(err_lufs, -16.0, 16.0)
        ceil_db = peak_ceiling_dbfs - max(0.0, tp_over + 0.2)
        arr = soft_limit(arr * (10.0 ** (gain_db / 20.0)), ceil_db)
    return arr


def encode_ambient_loop(
    asset_id: str,
    raw_stereo: np.ndarray,
    loop_length_sec: float,
    out_ogg: Path,
    tmp_dir: Path,
) -> dict[str, Any]:
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    cal = calibrate_to_lufs(
        raw_stereo, AMBIENT_TARGET_LUFS, PRE_ENCODE_CEILING_AMBIENT_DBFS, tmp_dir, asset_id
    )
    src_wav = tmp_dir / f"{asset_id}_master.wav"
    xfade_sec = 1.5
    n_len = int(round(loop_length_sec * SR))
    # Search +/-60 ms around 1.50s for a stereo near-zero crossing at the cut boundary
    # so the seam is click-free both at the exact OGG granule end and on non-trimming decoders.
    search_lo = int(1.44 * SR)
    search_hi = int(1.56 * SR)
    cut_window = cal[search_lo + n_len : search_hi + n_len]
    boundary_energy = np.max(np.abs(cut_window), axis=1) + 0.5 * np.max(
        np.abs(cal[search_lo + n_len - 1 : search_hi + n_len - 1]), axis=1
    )
    best_offset = int(np.argmin(boundary_energy))
    start_sec = round((search_lo + best_offset) / float(SR), 6)

    def _run_loop(audio_arr: np.ndarray) -> dict[str, Any]:
        write_wav_f32_to_s16(src_wav, audio_arr, SR)
        res = subprocess.run(
            [
                sys.executable, str(LOOP_AUDIO_SCRIPT),
                str(src_wav),
                "--start", f"{start_sec:.6f}",
                "--length", str(loop_length_sec),
                "--xfade", str(xfade_sec),
                "-o", str(out_ogg),
            ],
            capture_output=True, text=True, check=True,
        )
        return json.loads(res.stdout.strip())

    loop_meta = _run_loop(cal)
    for _ in range(3):
        lufs_post, tp_post = measure_ebur128(out_ogg)
        if lufs_post is None or lufs_post <= -65.0:
            break
        err_lufs = AMBIENT_TARGET_LUFS - lufs_post
        tp_bad = tp_post is not None and tp_post > (TRUE_PEAK_CEILING_DBTP - 0.15)
        if abs(err_lufs) <= 0.35 and not tp_bad:
            break
        gain_db = clamp_float(err_lufs, -6.0, 6.0)
        ceil_db = PRE_ENCODE_CEILING_AMBIENT_DBFS
        if tp_bad and tp_post is not None:
            ceil_db -= (tp_post - (TRUE_PEAK_CEILING_DBTP - 0.45))
        cal = soft_limit(cal * (10.0 ** (gain_db / 20.0)), ceil_db)
        loop_meta = _run_loop(cal)
    return loop_meta


def encode_foley_ogg(
    asset_id: str,
    raw_mono: np.ndarray,
    out_ogg: Path,
    tmp_dir: Path,
) -> None:
    out_ogg.parent.mkdir(parents=True, exist_ok=True)
    cal = calibrate_to_lufs(
        raw_mono, FOLEY_TARGET_LUFS, PRE_ENCODE_CEILING_FOLEY_DBFS, tmp_dir, asset_id
    )
    src_wav = tmp_dir / f"{asset_id}_master.wav"

    def _run_encode(audio_arr: np.ndarray) -> None:
        write_wav_f32_to_s16(src_wav, audio_arr, SR)
        subprocess.run(
            [
                "ffmpeg", "-hide_banner", "-v", "error", "-y",
                "-i", str(src_wav),
                "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "5",
                str(out_ogg),
            ],
            check=True,
        )

    _run_encode(cal)
    for _ in range(3):
        lufs_post, tp_post = measure_ebur128(out_ogg)
        if lufs_post is None or lufs_post <= -65.0:
            break
        err_lufs = FOLEY_TARGET_LUFS - lufs_post
        tp_bad = tp_post is not None and tp_post > (TRUE_PEAK_CEILING_DBTP - 0.15)
        if abs(err_lufs) <= 0.40 and not tp_bad:
            break
        gain_db = clamp_float(err_lufs, -6.0, 6.0)
        ceil_db = PRE_ENCODE_CEILING_FOLEY_DBFS
        if tp_bad and tp_post is not None:
            ceil_db -= (tp_post - (TRUE_PEAK_CEILING_DBTP - 0.45))
        cal = soft_limit(cal * (10.0 ** (gain_db / 20.0)), ceil_db)
        _run_encode(cal)


def decode_and_verify_ogg(path: Path, check_loop_seam: bool = False) -> dict[str, Any]:
    """Decode OGG back via ffprobe/ffmpeg and verify PCM metrics, ebur128, and loop seam."""
    if not path.exists():
        return {"exists": False, "error": "missing file", "is_silent": True, "is_clipped": False}

    probe = subprocess.run(
        [
            "ffprobe", "-v", "error", "-select_streams", "a:0",
            "-show_entries", "stream=codec_name,sample_rate,channels,duration,duration_ts",
            "-of", "json", str(path),
        ],
        capture_output=True, text=True, check=True,
    )
    streams = json.loads(probe.stdout).get("streams", [])
    if not streams:
        return {"exists": True, "error": "no audio stream", "is_silent": True, "is_clipped": False}
    st = streams[0]
    sr = int(st["sample_rate"])
    ch = int(st["channels"])
    codec = str(st["codec_name"])
    duration_ts = int(st["duration_ts"]) if st.get("duration_ts") is not None else None

    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-acodec", "pcm_f32le", "-"],
        capture_output=True, check=True,
    ).stdout
    pcm = np.frombuffer(raw, dtype=np.float32)
    if pcm.size == 0:
        return {"exists": True, "error": "empty decoded PCM", "is_silent": True, "is_clipped": False}

    n_frames = pcm.size // ch
    frames = pcm[: n_frames * ch].reshape(n_frames, ch).astype(np.float64)
    logical_frames = min(n_frames, duration_ts) if duration_ts and duration_ts > 0 else n_frames
    duration_sec = round(logical_frames / float(sr), 4)
    peak = float(np.max(np.abs(frames)))
    rms = float(np.sqrt(np.mean(frames ** 2)))
    peak_dbfs = round(20.0 * math.log10(max(peak, 1e-12)), 2)
    rms_dbfs = round(20.0 * math.log10(max(rms, 1e-12)), 2)

    win_len = max(1, int(0.02 * sr))
    n_win = max(1, n_frames // win_len)
    win_rms = np.sqrt(np.mean(frames[: n_win * win_len].reshape(n_win, win_len, ch) ** 2, axis=(1, 2)))
    active_mask = win_rms > (10.0 ** (-48.0 / 20.0))
    active_ratio = round(float(np.mean(active_mask)), 3)
    active_rms = float(np.sqrt(np.mean(win_rms[active_mask] ** 2))) if np.any(active_mask) else rms
    active_rms_dbfs = round(20.0 * math.log10(max(active_rms, 1e-12)), 2)

    lufs, tp_dbtp = measure_ebur128(path)
    is_silent = (rms_dbfs < -48.0) or (peak_dbfs < -30.0) or (active_ratio < 0.05)
    is_clipped = (peak_dbfs > -0.5) or (tp_dbtp is not None and tp_dbtp > TRUE_PEAK_CEILING_DBTP)

    metrics: dict[str, Any] = {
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

    if check_loop_seam:
        active_frames = frames[:logical_frames]
        granule_jump = float(np.max(np.abs(active_frames[0] - active_frames[-1])))
        tail_jump = float(np.max(np.abs(frames[0] - frames[-1])))
        seam_jump = max(granule_jump, tail_jump)
        seam_jump_dbfs = round(20.0 * math.log10(max(seam_jump, 1e-12)), 2)
        granule_jump_dbfs = round(20.0 * math.log10(max(granule_jump, 1e-12)), 2)
        step_p99 = float(np.percentile(np.abs(np.diff(active_frames, axis=0)), 99.0)) + 1e-12
        edge_win = min(int(0.25 * sr), logical_frames // 4)
        head_rms = float(np.sqrt(np.mean(active_frames[:edge_win] ** 2))) + 1e-12
        tail_rms = float(np.sqrt(np.mean(active_frames[-edge_win:] ** 2))) + 1e-12
        edge_rms_delta_db = round(abs(20.0 * math.log10(head_rms / tail_rms)), 2)
        seam_ok = (
            granule_jump <= max(step_p99 * 2.5, 0.04)
            and tail_jump <= max(step_p99 * 2.5, 0.04)
            and edge_rms_delta_db <= 2.5
        )
        metrics["loop_seam_metrics"] = {
            "granule_jump_dbfs": granule_jump_dbfs,
            "seam_jump_dbfs": seam_jump_dbfs,
            "seam_to_p99_step_ratio": round(seam_jump / step_p99, 2),
            "edge_rms_delta_db": edge_rms_delta_db,
            "seam_verified": seam_ok,
        }
    return metrics


# ---------------------------------------------------------------------------
# Asset Registry
# ---------------------------------------------------------------------------


AMBIENT_SPECS: list[dict[str, Any]] = [
    {
        "asset_id": "v10_amb_balcony_rain_chime",
        "filename": "v10_amb_balcony_rain_chime.ogg",
        "loop_length_sec": 12.0,
        "mood": "rainy_balcony_shelter",
        "description": "Soft evening rain pattering on an aluminum awning with occasional muted ceramic wind-chime.",
        "synth": synth_amb_balcony_rain_chime,
    },
    {
        "asset_id": "v10_amb_convenience_fridge",
        "filename": "v10_amb_convenience_fridge.ogg",
        "loop_length_sec": 12.0,
        "mood": "late_night_24h_store",
        "description": "Gentle warm 24h convenience store 50 Hz fridge hum with muffled rain outside storefront glass.",
        "synth": synth_amb_convenience_fridge,
    },
    {
        "asset_id": "v10_amb_alley_evening",
        "filename": "v10_amb_alley_evening.ogg",
        "loop_length_sec": 13.0,
        "mood": "post_rain_courtyard_night",
        "description": "Post-rain evening Chinese courtyard crickets, subtle eaves drips, and distant muffled neighborhood warmth.",
        "synth": synth_amb_alley_evening,
    },
    {
        "asset_id": "v10_amb_morning_market_breeze",
        "filename": "v10_amb_morning_market_breeze.ogg",
        "loop_length_sec": 12.0,
        "mood": "sunlit_open_window_morning",
        "description": "Sunlit open-window morning breeze with distant soft morning birds and a faint bicycle bell.",
        "synth": synth_amb_morning_market_breeze,
    },
]

FOLEY_SPECS: list[dict[str, Any]] = [
    {
        "asset_id": "v10_sfx_kettle_boil_pour",
        "filename": "v10_sfx_kettle_boil_pour.ogg",
        "description": "Warm electric kettle switch click followed by a gentle hot water pour into a ceramic cup.",
        "synth": synth_sfx_kettle_boil_pour,
    },
    {
        "asset_id": "v10_sfx_stray_cat_purr",
        "filename": "v10_sfx_stray_cat_purr.ogg",
        "description": "Soft gentle cat purr blended with a tiny warm affectionate greeting chirp.",
        "synth": synth_sfx_stray_cat_purr,
    },
    {
        "asset_id": "v10_sfx_parcel_locker_beep",
        "filename": "v10_sfx_parcel_locker_beep.ogg",
        "description": "Clean soft parcel locker keypad confirmation chime and spring-loaded metal door latch pop.",
        "synth": synth_sfx_parcel_locker_beep,
    },
    {
        "asset_id": "v10_sfx_radio_dial_static",
        "filename": "v10_sfx_radio_dial_static.ogg",
        "description": "Warm analog tabletop FM radio dial tuning sweep across brief gentle static onto soft reception.",
        "synth": synth_sfx_radio_dial_static,
    },
    {
        "asset_id": "v10_sfx_wechat_chime_soft",
        "filename": "v10_sfx_wechat_chime_soft.ogg",
        "description": "Subtle muted phone vibration on a wooden tabletop followed by a soft warm notification tap chime.",
        "synth": synth_sfx_wechat_chime_soft,
    },
    {
        "asset_id": "v10_sfx_wax_seal_press",
        "filename": "v10_sfx_wax_seal_press.ogg",
        "description": "Heavy brass stamp pressing softly into warm molten wax on thick cotton paper with a gentle lift-off.",
        "synth": synth_sfx_wax_seal_press,
    },
    {
        "asset_id": "v10_sfx_pothos_water_pour",
        "filename": "v10_sfx_pothos_water_pour.ogg",
        "description": "Gentle watering-can trickle soaking into potted pothos plant soil with soft earth percolation.",
        "synth": synth_sfx_pothos_water_pour,
    },
    {
        "asset_id": "v10_sfx_linen_page_turn",
        "filename": "v10_sfx_linen_page_turn.ogg",
        "description": "Warm thick cotton-paper journal page lift, smooth arch sweep, and cushioned settle.",
        "synth": synth_sfx_linen_page_turn,
    },
]


def run_pipeline(verify_only: bool) -> int:
    ambient_entries: list[dict[str, Any]] = []
    foley_entries: list[dict[str, Any]] = []

    with tempfile.TemporaryDirectory(prefix="v10_audio_") as tmp_str:
        tmp_dir = Path(tmp_str)

        for spec in AMBIENT_SPECS:
            out_path = AMBIENT_DIR / spec["filename"]
            loop_meta: dict[str, Any] | None = None
            if not verify_only:
                synth_fn: Callable[[], np.ndarray] = spec["synth"]
                raw_stereo = synth_fn()
                loop_meta = encode_ambient_loop(
                    spec["asset_id"], raw_stereo, spec["loop_length_sec"], out_path, tmp_dir
                )
            metrics = decode_and_verify_ogg(out_path, check_loop_seam=True)
            entry = {
                "asset_id": spec["asset_id"],
                "category": "ambient_loop",
                "res_path": f"res://assets/audio/ambient/{spec['filename']}",
                "rel_path": f"game/assets/audio/ambient/{spec['filename']}",
                "intended_bus": "Ambience",
                "target_lufs": AMBIENT_TARGET_LUFS,
                "loop_enabled": True,
                "loop_params": loop_meta,
                "mood": spec["mood"],
                "description": spec["description"],
                "license": "CC0 / Original Studio Procedural Synthesis",
                **metrics,
            }
            ambient_entries.append(entry)

        for spec in FOLEY_SPECS:
            out_path = SFX_DIR / spec["filename"]
            if not verify_only:
                synth_fn = spec["synth"]
                raw_mono = synth_fn()
                encode_foley_ogg(spec["asset_id"], raw_mono, out_path, tmp_dir)
            metrics = decode_and_verify_ogg(out_path, check_loop_seam=False)
            entry = {
                "asset_id": spec["asset_id"],
                "category": "tactile_foley",
                "res_path": f"res://assets/audio/sfx/{spec['filename']}",
                "rel_path": f"game/assets/audio/sfx/{spec['filename']}",
                "intended_bus": "SFX",
                "target_lufs": FOLEY_TARGET_LUFS,
                "loop_enabled": False,
                "description": spec["description"],
                "license": "CC0 / Original Studio Procedural Synthesis",
                **metrics,
            }
            foley_entries.append(entry)

    all_entries = ambient_entries + foley_entries
    broken = [
        e["rel_path"]
        for e in all_entries
        if not e.get("exists") or e.get("error") or e.get("codec") != "vorbis" or e.get("sample_rate") != SR
    ]
    silent = [e["rel_path"] for e in all_entries if e.get("is_silent")]
    clipped = [e["rel_path"] for e in all_entries if e.get("is_clipped")]
    seam_glitches = [
        e["rel_path"]
        for e in ambient_entries
        if not e.get("loop_seam_metrics", {}).get("seam_verified", False)
    ]

    amb_lufs = [e["measured_lufs"] for e in ambient_entries if e.get("measured_lufs") is not None]
    foley_lufs = [e["measured_lufs"] for e in foley_entries if e.get("measured_lufs") is not None]
    all_tp = [e["measured_true_peak_dbtp"] for e in all_entries if e.get("measured_true_peak_dbtp") is not None]

    total_amb_bytes = sum(e.get("size_bytes", 0) for e in ambient_entries)
    total_foley_bytes = sum(e.get("size_bytes", 0) for e in foley_entries)

    sha_mismatches: list[str] = []
    if verify_only and MANIFEST_PATH.exists():
        existing = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        prev_map = {
            item["asset_id"]: item.get("sha256")
            for item in existing.get("ambient_loops", []) + existing.get("foley_sfx", [])
        }
        for e in all_entries:
            if prev_map.get(e["asset_id"]) != e.get("sha256"):
                sha_mismatches.append(e["rel_path"])

    summary = {
        "ambient_loops_count": len(ambient_entries),
        "foley_sfx_count": len(foley_entries),
        "total_generated_oggs": len(all_entries),
        "total_ambient_mb": round(total_amb_bytes / (1024 * 1024), 3),
        "total_foley_mb": round(total_foley_bytes / (1024 * 1024), 3),
        "total_mb": round((total_amb_bytes + total_foley_bytes) / (1024 * 1024), 3),
        "ambient_lufs_range": [min(amb_lufs), max(amb_lufs)] if amb_lufs else None,
        "foley_lufs_range": [min(foley_lufs), max(foley_lufs)] if foley_lufs else None,
        "max_true_peak_dbtp": max(all_tp) if all_tp else None,
        "broken_count": len(broken),
        "broken_files": broken,
        "silent_count": len(silent),
        "silent_files": silent,
        "clipped_count": len(clipped),
        "clipped_files": clipped,
        "seam_glitch_count": len(seam_glitches),
        "seam_glitch_files": seam_glitches,
        "sha256_mismatch_count": len(sha_mismatches),
        "sha256_mismatches": sha_mismatches,
    }

    manifest = {
        "schema_version": "v10.ambience_foley_manifest.v1",
        "generated_at_utc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "generator_script": "tools/v10/generate_v10_ambience_and_foley.py",
        "audio_spec": {
            "codec": "vorbis",
            "sample_rate_hz": SR,
            "ambient_target_lufs": AMBIENT_TARGET_LUFS,
            "foley_target_lufs": FOLEY_TARGET_LUFS,
            "true_peak_ceiling_dbtp": TRUE_PEAK_CEILING_DBTP,
        },
        "canonical_buses": CANONICAL_BUSES,
        "routing_invariants": {
            "ambient_bus": "Ambience",
            "foley_bus": "SFX",
            "players_on_master": 0,
        },
        "verification_summary": summary,
        "ambient_loops": ambient_entries,
        "foley_sfx": foley_entries,
    }

    if not verify_only:
        MANIFEST_PATH.parent.mkdir(parents=True, exist_ok=True)
        MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(json.dumps(summary, indent=2, ensure_ascii=False))
    for entry in all_entries:
        seam_str = ""
        if "loop_seam_metrics" in entry:
            sm = entry["loop_seam_metrics"]
            seam_str = f" | seam_jump={sm['seam_jump_dbfs']}dBFS rms_delta={sm['edge_rms_delta_db']}dB ok={sm['seam_verified']}"
        print(
            f"  {entry['asset_id']:32s} {entry['channels']}ch {entry['sample_rate']}Hz "
            f"{entry['duration_sec']:6.2f}s | LUFS={entry['measured_lufs']} "
            f"TP={entry['measured_true_peak_dbtp']}dBTP | {entry['size_bytes']:7d}B{seam_str}"
        )

    ok = (
        summary["broken_count"] == 0
        and summary["silent_count"] == 0
        and summary["clipped_count"] == 0
        and summary["seam_glitch_count"] == 0
        and summary["sha256_mismatch_count"] == 0
    )
    return 0 if ok else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--verify-only",
        action="store_true",
        help="Verify existing OGGs and manifest SHA-256 without regenerating.",
    )
    args = parser.parse_args()
    return run_pipeline(verify_only=args.verify_only)


if __name__ == "__main__":
    raise SystemExit(main())
