#!/usr/bin/env python3
"""Synthesize the 44 non-reused Foley/UI/Voice OGG cues for 《字不听话》 v8.0.

Aesthetic: warm, restrained, Florence x Unpacking-grade tactile Foley.
Constraints (AUDIO_CONTRACT_V8.md §1):
- 44 mono OGG Vorbis files (-q:a 4) at 44100 Hz in assets/audio/sfx_ogg/
- No intermediate .wav files written to disk (float32 PCM piped to ffmpeg)
- Duration <= 4.0s, peak <= -1.0 dBFS, no cartoon boing/confetti, no ticking
"""

from __future__ import annotations

import pathlib
import subprocess
import sys
from typing import Callable

import numpy as np
from scipy import signal

SR = 44100
REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "audio" / "sfx_ogg"


# ---------------------------------------------------------------------------
# DSP Primitives
# ---------------------------------------------------------------------------


def make_rng(name: str) -> np.random.Generator:
    seed = sum((i + 1) * ord(ch) for i, ch in enumerate(name)) & 0xFFFFFFFF
    return np.random.default_rng(seed)


def white_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    return rng.standard_normal(n).astype(np.float64)


def pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    w = white_noise(n, rng)
    # Paul Kellet's refined pinking filter coefficients
    b = np.array([0.049922035, -0.095993537, 0.050612699, -0.004408786])
    a = np.array([1.0, -2.494956002, 2.017265875, -0.522189400])
    y = signal.lfilter(b, a, w)
    mx = np.max(np.abs(y))
    return y / mx if mx > 1e-9 else y


def brown_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    w = white_noise(n, rng)
    y = signal.lfilter([1.0], [1.0, -0.992], w)
    mx = np.max(np.abs(y))
    return y / mx if mx > 1e-9 else y


def butter_lp(x: np.ndarray, cutoff_hz: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    wn = min(max(cutoff_hz / nyq, 1e-4), 0.99)
    sos = signal.butter(order, wn, btype="low", output="sos")
    return signal.sosfilt(sos, x)


def butter_hp(x: np.ndarray, cutoff_hz: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    wn = min(max(cutoff_hz / nyq, 1e-4), 0.99)
    sos = signal.butter(order, wn, btype="high", output="sos")
    return signal.sosfilt(sos, x)


def butter_bp(x: np.ndarray, low_hz: float, high_hz: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    lo = min(max(low_hz / nyq, 1e-4), 0.98)
    hi = min(max(high_hz / nyq, lo + 1e-4), 0.99)
    sos = signal.butter(order, [lo, hi], btype="band", output="sos")
    return signal.sosfilt(sos, x)


def fade_io(x: np.ndarray, in_s: float = 0.004, out_s: float = 0.015) -> np.ndarray:
    y = x.copy()
    n = len(y)
    ni = min(int(in_s * SR), n // 2)
    no = min(int(out_s * SR), n // 2)
    if ni > 0:
        y[:ni] *= np.sin(np.linspace(0.0, np.pi * 0.5, ni)) ** 2
    if no > 0:
        y[-no:] *= np.sin(np.linspace(np.pi * 0.5, 0.0, no)) ** 2
    return y


def modal_hit(
    n: int,
    freqs: list[float],
    decays_s: list[float],
    amps: list[float],
    phase_jit: float = 0.0,
    rng: np.random.Generator | None = None,
) -> np.ndarray:
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros(n, dtype=np.float64)
    for f, dec, a in zip(freqs, decays_s, amps):
        ph = rng.uniform(0, 2 * np.pi) * phase_jit if rng is not None else 0.0
        out += a * np.exp(-t / max(dec, 1e-4)) * np.sin(2.0 * np.pi * f * t + ph)
    return out


def env_ar(n: int, attack_s: float, release_s: float) -> np.ndarray:
    na = max(1, min(int(attack_s * SR), n))
    t = np.arange(n, dtype=np.float64) / SR
    env = np.exp(-np.maximum(t - attack_s, 0.0) / max(release_s, 1e-4))
    env[:na] *= np.linspace(0.0, 1.0, na)
    return env


def place_burst(buf: np.ndarray, burst: np.ndarray, start_s: float, gain: float = 1.0) -> None:
    idx = int(start_s * SR)
    if idx >= len(buf) or idx + len(burst) <= 0:
        return
    src_start = max(0, -idx)
    dst_start = max(0, idx)
    length = min(len(burst) - src_start, len(buf) - dst_start)
    if length > 0:
        buf[dst_start : dst_start + length] += burst[src_start : src_start + length] * gain


def normalize_peak(x: np.ndarray, target_db: float = -3.0) -> np.ndarray:
    y = butter_hp(x, 22.0, order=2)  # remove sub-sonic DC
    y = fade_io(y, in_s=0.003, out_s=min(0.02, len(y) / (4.0 * SR)))
    capped_db = min(target_db, -1.5)  # hard safety margin below -1.0 dBFS
    peak = float(np.max(np.abs(y)))
    if peak > 1e-9:
        y = y * ((10.0 ** (capped_db / 20.0)) / peak)
    return np.clip(y, -0.95, 0.95).astype(np.float32)


# ---------------------------------------------------------------------------
# 1. Pen, Ink & Paper (8 cues)
# ---------------------------------------------------------------------------


def gen_foley_pen_strike_hold() -> np.ndarray:
    rng = make_rng("foley_pen_strike_hold")
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    tex = butter_bp(pink_noise(n, rng), 900.0, 4200.0, order=2)
    grain = butter_bp(white_noise(n, rng), 2400.0, 6200.0, order=2)
    # Gentle rhythmic hand stroke modulation
    mod = 0.65 + 0.35 * np.sin(2 * np.pi * 2.2 * t)
    y = (tex * 0.75 + grain * 0.25) * mod
    y = butter_lp(y, 4800.0)
    return normalize_peak(fade_io(y, 0.06, 0.10), -6.0)


def gen_foley_pen_strike_retreat() -> np.ndarray:
    rng = make_rng("foley_pen_strike_retreat")
    n = int(0.55 * SR)
    t = np.arange(n) / SR
    # Soft rubber/brush retreat with subtle rising pitch sweep
    f_sweep = 450.0 + 950.0 * (t / 0.55) ** 1.3
    sweep = np.sin(2 * np.pi * np.cumsum(f_sweep) / SR) * 0.12
    rub = butter_bp(pink_noise(n, rng), 600.0, 2600.0, order=2)
    env = np.sin(np.pi * t / 0.55) ** 0.8 * np.exp(-t * 1.4)
    y = (rub * 0.85 + sweep) * env
    return normalize_peak(y, -5.0)


def gen_foley_pen_strike_commit() -> np.ndarray:
    rng = make_rng("foley_pen_strike_commit")
    n = int(0.28 * SR)
    nib = modal_hit(n, [420, 1180, 2600], [0.018, 0.012, 0.008], [0.5, 0.6, 0.35], 0.3, rng)
    fiber = butter_bp(white_noise(n, rng), 1800.0, 5200.0) * env_ar(n, 0.003, 0.045)
    y = nib * 0.55 + fiber * 0.65
    return normalize_peak(y, -3.5)


def gen_foley_paper_unfold() -> np.ndarray:
    rng = make_rng("foley_paper_unfold")
    n = int(0.85 * SR)
    y = np.zeros(n, dtype=np.float64)
    for t0, dur, fc_lo, fc_hi, g in [
        (0.02, 0.28, 700, 3200, 0.6),
        (0.24, 0.35, 900, 4200, 0.9),
        (0.50, 0.26, 1200, 4800, 0.5),
    ]:
        m = int(dur * SR)
        seg = butter_bp(pink_noise(m, rng), fc_lo, fc_hi) * env_ar(m, 0.04, dur * 0.45)
        place_burst(y, seg, t0, g)
    return normalize_peak(y, -4.5)


def gen_foley_page_turn_journal() -> np.ndarray:
    rng = make_rng("foley_page_turn_journal")
    n = int(0.68 * SR)
    t = np.arange(n) / SR
    air = butter_bp(pink_noise(n, rng), 320.0, 2400.0)
    crisp = butter_bp(white_noise(n, rng), 1600.0, 4200.0) * 0.35
    env = np.sin(np.pi * t / 0.68) ** 1.2
    thump = modal_hit(n, [115, 210], [0.06, 0.04], [0.35, 0.2]) * np.roll(env, int(0.22 * SR))
    y = (air + crisp) * env + thump * 0.3
    return normalize_peak(y, -4.5)


def gen_foley_polaroid_slide() -> np.ndarray:
    rng = make_rng("foley_polaroid_slide")
    n = int(0.46 * SR)
    t = np.arange(n) / SR
    silk = butter_bp(white_noise(n, rng), 2200.0, 6800.0, order=2)
    body = butter_bp(pink_noise(n, rng), 900.0, 2600.0, order=2)
    env = np.sin(np.pi * t / 0.46) ** 0.7 * np.exp(-t * 1.1)
    y = (silk * 0.5 + body * 0.6) * env
    return normalize_peak(y, -5.5)


def gen_foley_printer_receipt() -> np.ndarray:
    rng = make_rng("foley_printer_receipt")
    n = int(1.35 * SR)
    y = np.zeros(n, dtype=np.float64)
    # Rhythmic thermal stepper ticks + paper feed
    for k in range(18):
        t0 = 0.04 + k * 0.062
        m = int(0.035 * SR)
        step = modal_hit(m, [340, 880, 1950], [0.008, 0.006, 0.004], [0.5, 0.6, 0.3], 0.5, rng)
        click = butter_bp(white_noise(m, rng), 1500, 4800) * env_ar(m, 0.001, 0.01)
        place_burst(y, step * 0.5 + click * 0.6, t0, 0.7 + 0.2 * (k % 2))
    feed = butter_bp(pink_noise(n, rng), 800, 3200) * env_ar(n, 0.05, 0.8) * 0.2
    y += feed
    return normalize_peak(y, -4.0)


def gen_foley_tile_flee_scuttle() -> np.ndarray:
    rng = make_rng("foley_tile_flee_scuttle")
    n = int(0.55 * SR)
    y = np.zeros(n, dtype=np.float64)
    # Rapid soft linen-brush skitter steps (no cartoon boing)
    for k, t0 in enumerate([0.02, 0.10, 0.17, 0.24, 0.32, 0.40]):
        m = int(0.07 * SR)
        tap = modal_hit(m, [240 + k * 18, 520], [0.016, 0.01], [0.5, 0.3])
        brush = butter_bp(pink_noise(m, rng), 900, 3400) * env_ar(m, 0.003, 0.025)
        place_burst(y, tap * 0.4 + brush * 0.7, t0, 0.85 * (0.9 ** k))
    return normalize_peak(y, -4.5)


# ---------------------------------------------------------------------------
# 2. Wood & Desk (8 cues)
# ---------------------------------------------------------------------------


def gen_foley_wood_tile_pick() -> np.ndarray:
    rng = make_rng("foley_wood_tile_pick")
    n = int(0.14 * SR)
    wood = modal_hit(n, [310, 680, 1340], [0.024, 0.014, 0.007], [0.7, 0.55, 0.25], 0.2, rng)
    felt = butter_bp(pink_noise(n, rng), 400, 1600) * env_ar(n, 0.002, 0.018)
    return normalize_peak(wood + felt * 0.3, -4.0)


def gen_foley_wood_tile_drop() -> np.ndarray:
    rng = make_rng("foley_wood_tile_drop")
    n = int(0.22 * SR)
    wood = modal_hit(n, [145, 295, 580], [0.048, 0.026, 0.012], [0.9, 0.55, 0.2], 0.1, rng)
    thump = butter_lp(brown_noise(n, rng), 450) * env_ar(n, 0.002, 0.03)
    return normalize_peak(wood + thump * 0.4, -3.0)


def gen_foley_wood_collide_soft() -> np.ndarray:
    rng = make_rng("foley_wood_collide_soft")
    n = int(0.16 * SR)
    wood = modal_hit(n, [260, 560, 1120], [0.028, 0.015, 0.008], [0.8, 0.6, 0.25], 0.2, rng)
    return normalize_peak(wood, -3.5)


def gen_foley_wood_spring_back() -> np.ndarray:
    rng = make_rng("foley_wood_spring_back")
    n = int(0.28 * SR)
    y = np.zeros(n, dtype=np.float64)
    # Damped cork/softwood double-tap rebound (no cartoon boing)
    b1 = modal_hit(int(0.14 * SR), [175, 360, 690], [0.035, 0.02, 0.01], [0.85, 0.5, 0.2])
    b2 = modal_hit(int(0.12 * SR), [190, 390], [0.025, 0.015], [0.45, 0.25])
    place_burst(y, b1, 0.0, 1.0)
    place_burst(y, b2, 0.085, 0.55)
    return normalize_peak(y, -3.5)


def gen_foley_wedge_creak_stretch() -> np.ndarray:
    rng = make_rng("foley_wedge_creak_stretch")
    n = int(1.15 * SR)
    t = np.arange(n) / SR
    # Subtle rising wood grain creak pulses
    f_base = 160.0 + 130.0 * (t / 1.15)
    creak_pulses = np.sin(2 * np.pi * np.cumsum(f_base) / SR)
    # Stick-slip AM modulation
    slip = np.maximum(0.0, np.sin(2 * np.pi * (9.0 + 6.0 * t) * t)) ** 2
    grain = butter_bp(pink_noise(n, rng), 350, 1800) * slip * 0.45
    env = np.sin(np.pi * t / 1.15) ** 0.6
    y = (creak_pulses * slip * 0.35 + grain) * env
    return normalize_peak(butter_lp(y, 2400.0), -5.0)


def gen_foley_wedge_period_lock() -> np.ndarray:
    rng = make_rng("foley_wedge_period_lock")
    n = int(0.24 * SR)
    # Crisp mortise-tenon wooden lock click
    y = np.zeros(n, dtype=np.float64)
    c1 = modal_hit(int(0.12 * SR), [280, 740, 1620], [0.024, 0.014, 0.007], [0.7, 0.6, 0.3])
    c2 = modal_hit(int(0.14 * SR), [210, 510, 1180], [0.032, 0.018, 0.009], [0.85, 0.5, 0.25])
    place_burst(y, c1, 0.0, 0.7)
    place_burst(y, c2, 0.042, 1.0)
    return normalize_peak(y, -3.0)


def gen_foley_desk_drawer_open() -> np.ndarray:
    rng = make_rng("foley_desk_drawer_open")
    n = int(0.95 * SR)
    t = np.arange(n) / SR
    rumble = butter_bp(brown_noise(n, rng), 60, 320)
    slide = butter_bp(pink_noise(n, rng), 300, 1400) * 0.45
    env = np.sin(np.pi * t / 0.95) ** 0.7
    y = (rumble + slide) * env
    return normalize_peak(y, -5.0)


def gen_foley_desk_drawer_close() -> np.ndarray:
    rng = make_rng("foley_desk_drawer_close")
    n = int(0.55 * SR)
    y = np.zeros(n, dtype=np.float64)
    slide = butter_bp(brown_noise(int(0.32 * SR), rng), 80, 420) * env_ar(int(0.32 * SR), 0.04, 0.18)
    thud = modal_hit(int(0.26 * SR), [78, 155, 290], [0.065, 0.038, 0.018], [0.95, 0.5, 0.2])
    place_burst(y, slide, 0.0, 0.6)
    place_burst(y, thud, 0.24, 1.0)
    return normalize_peak(y, -3.0)


# ---------------------------------------------------------------------------
# 3. Metal & Bolts (5 cues)
# ---------------------------------------------------------------------------


def gen_foley_bolt_clank_hit() -> np.ndarray:
    rng = make_rng("foley_bolt_clank_hit")
    n = int(0.30 * SR)
    # Inharmonic iron bolt modes, damped & warm
    metal = modal_hit(
        n,
        [780, 1490, 2340, 3410],
        [0.065, 0.045, 0.025, 0.014],
        [0.6, 0.75, 0.45, 0.2],
        0.3,
        rng,
    )
    impact = butter_bp(white_noise(n, rng), 1200, 4500) * env_ar(n, 0.001, 0.012)
    return normalize_peak(metal + impact * 0.35, -3.5)


def gen_foley_bolt_pry_loose() -> np.ndarray:
    rng = make_rng("foley_bolt_pry_loose")
    n = int(0.62 * SR)
    y = np.zeros(n, dtype=np.float64)
    scrape = butter_bp(pink_noise(int(0.4 * SR), rng), 900, 3400) * env_ar(int(0.4 * SR), 0.05, 0.22)
    pop = modal_hit(int(0.2 * SR), [640, 1320, 2450], [0.035, 0.02, 0.01], [0.6, 0.5, 0.25])
    place_burst(y, scrape, 0.02, 0.6)
    place_burst(y, pop, 0.34, 0.9)
    return normalize_peak(y, -4.0)


def gen_foley_fridge_magnet_snap() -> np.ndarray:
    rng = make_rng("foley_fridge_magnet_snap")
    n = int(0.18 * SR)
    # Crisp magnet-on-painted-steel snap
    snap = modal_hit(n, [480, 1350, 2850], [0.022, 0.014, 0.007], [0.7, 0.8, 0.4])
    click = butter_bp(white_noise(n, rng), 1800, 5800) * env_ar(n, 0.001, 0.008)
    return normalize_peak(snap + click * 0.4, -3.5)


def gen_foley_corral_net_latch() -> np.ndarray:
    rng = make_rng("foley_corral_net_latch")
    n = int(0.32 * SR)
    y = np.zeros(n, dtype=np.float64)
    w1 = modal_hit(int(0.16 * SR), [1180, 2450, 3900], [0.03, 0.018, 0.01], [0.5, 0.6, 0.3])
    w2 = modal_hit(int(0.18 * SR), [920, 1880, 3100], [0.04, 0.022, 0.012], [0.65, 0.5, 0.25])
    place_burst(y, w1, 0.0, 0.7)
    place_burst(y, w2, 0.06, 0.95)
    return normalize_peak(y, -4.0)


def gen_foley_key_ring_jingle() -> np.ndarray:
    rng = make_rng("foley_key_ring_jingle")
    n = int(0.60 * SR)
    y = np.zeros(n, dtype=np.float64)
    # Soft distant key clinks (LPF'd so not harsh)
    for t0, f_base, g in [(0.02, 2400, 0.6), (0.09, 3100, 0.8), (0.19, 2750, 0.5), (0.29, 3400, 0.35)]:
        m = int(0.22 * SR)
        k = modal_hit(m, [f_base, f_base * 1.48, f_base * 2.1], [0.055, 0.035, 0.02], [0.5, 0.4, 0.2], 0.4, rng)
        place_burst(y, k, t0, g)
    return normalize_peak(butter_lp(y, 5200.0), -6.5)


# ---------------------------------------------------------------------------
# 4. Magnetics & Cables (4 cues)
# ---------------------------------------------------------------------------


def gen_foley_marquee_hum() -> np.ndarray:
    rng = make_rng("foley_marquee_hum")
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    hum = 0.5 * np.sin(2 * np.pi * 110 * t) + 0.25 * np.sin(2 * np.pi * 220 * t)
    static = butter_bp(pink_noise(n, rng), 700, 2600) * 0.25
    y = (hum + static) * fade_io(np.ones(n), 0.12, 0.18)
    return normalize_peak(y, -11.0)


def gen_foley_thread_tension() -> np.ndarray:
    rng = make_rng("foley_thread_tension")
    n = int(1.05 * SR)
    t = np.arange(n) / SR
    # Fine taut silk/wire string resonance with gentle vibrato, zero harshness
    f = 290.0 + 45.0 * (t / 1.05) + 2.5 * np.sin(2 * np.pi * 5.0 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = 0.65 * np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph)
    air = butter_bp(pink_noise(n, rng), 500, 1800) * 0.15
    env = np.sin(np.pi * t / 1.05) ** 0.5
    return normalize_peak(butter_lp((s + air) * env, 2400.0), -7.0)


def gen_foley_thread_snap() -> np.ndarray:
    rng = make_rng("foley_thread_snap")
    n = int(0.22 * SR)
    # Crisp thread snip + downward pitch recoil
    t = np.arange(n) / SR
    f = 620.0 * np.exp(-t * 18.0) + 120.0
    recoil = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 20.0)
    snip = butter_bp(white_noise(n, rng), 1600, 5600) * env_ar(n, 0.001, 0.015)
    return normalize_peak(recoil * 0.6 + snip * 0.7, -3.5)


def gen_foley_phone_vibrate_muted() -> np.ndarray:
    rng = make_rng("foley_phone_vibrate_muted")
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    # Muted half-buzz on wooden desk (135Hz fundamental + sub rumble)
    vib = (0.7 * np.sin(2 * np.pi * 135 * t) + 0.35 * np.sin(2 * np.pi * 270 * t)) * np.sin(
        2 * np.pi * 28 * t
    )
    desk = butter_lp(pink_noise(n, rng), 400) * 0.2
    env = fade_io(np.ones(n), 0.025, 0.06)
    return normalize_peak((vib + desk) * env, -7.5)


# ---------------------------------------------------------------------------
# 5. Ceramic & Food (5 cues)
# ---------------------------------------------------------------------------


def gen_foley_chopsticks_split() -> np.ndarray:
    rng = make_rng("foley_chopsticks_split")
    n = int(0.28 * SR)
    # Crisp bamboo fiber split
    crack = modal_hit(n, [680, 1520, 3100], [0.016, 0.010, 0.006], [0.6, 0.75, 0.45], 0.4, rng)
    fiber = butter_bp(white_noise(n, rng), 1800, 6200) * env_ar(n, 0.002, 0.032)
    return normalize_peak(crack * 0.55 + fiber * 0.7, -3.0)


def gen_foley_soup_steam_simmer() -> np.ndarray:
    rng = make_rng("foley_soup_steam_simmer")
    n = int(2.4 * SR)
    steam = butter_bp(pink_noise(n, rng), 1200, 4800) * 0.45
    # Occasional tiny bubble/spoon ceramic clink
    y = steam.copy()
    for t0 in [0.45, 1.35]:
        m = int(0.18 * SR)
        clink = modal_hit(m, [1850, 3420], [0.04, 0.022], [0.25, 0.15])
        place_burst(y, clink, t0, 0.5)
    return normalize_peak(fade_io(y, 0.2, 0.35), -9.0)


def gen_foley_microwave_hum() -> np.ndarray:
    rng = make_rng("foley_microwave_hum")
    n = int(2.2 * SR)
    t = np.arange(n) / SR
    hum = 0.65 * np.sin(2 * np.pi * 100 * t) + 0.35 * np.sin(2 * np.pi * 200 * t) + 0.12 * np.sin(2 * np.pi * 300 * t)
    fan = butter_bp(brown_noise(n, rng), 120, 520) * 0.3
    y = (hum + fan) * fade_io(np.ones(n), 0.22, 0.28)
    return normalize_peak(y, -9.5)


def gen_foley_microwave_ding() -> np.ndarray:
    rng = make_rng("foley_microwave_ding")
    n = int(1.15 * SR)
    # Warm vintage mechanical bell ding (clean harmonic/near-harmonic partials)
    bell = modal_hit(
        n,
        [1568.0, 3136.0, 4690.0],
        [0.42, 0.22, 0.10],
        [0.85, 0.35, 0.12],
    )
    striker = modal_hit(n, [2400], [0.008], [0.3])
    return normalize_peak(bell + striker, -4.0)


def gen_foley_tea_pour_warm() -> np.ndarray:
    rng = make_rng("foley_tea_pour_warm")
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    # Filtered water stream + rising ceramic cup resonance
    stream = butter_bp(pink_noise(n, rng), 600, 3600)
    # Time-varying resonant tone as cup fills (420Hz -> 780Hz)
    f_res = 420.0 + 360.0 * (t / 1.6) ** 1.1
    res_noise = butter_bp(white_noise(n, rng), 400, 1200)
    res_tone = np.sin(2 * np.pi * np.cumsum(f_res) / SR) * 0.18 * (0.5 + 0.5 * np.abs(res_noise))
    bubbles = butter_bp(white_noise(n, rng), 1800, 4200) * (rng.random(n) > 0.996) * 0.6
    y = (stream * 0.65 + res_tone + butter_lp(bubbles, 3800)) * fade_io(np.ones(n), 0.1, 0.22)
    return normalize_peak(y, -5.5)


# ---------------------------------------------------------------------------
# 6. Glass & Moisture (4 cues)
# ---------------------------------------------------------------------------


def gen_foley_window_fog_wipe() -> np.ndarray:
    rng = make_rng("foley_window_fog_wipe")
    n = int(0.88 * SR)
    t = np.arange(n) / SR
    cloth = butter_bp(pink_noise(n, rng), 450, 2200)
    # Subtle damp glass squeak formant
    squeak = butter_bp(white_noise(n, rng), 1300, 1750) * 0.25
    env = np.sin(np.pi * t / 0.88) ** 0.8
    return normalize_peak((cloth + squeak) * env, -5.5)


def gen_foley_rain_drop_tinkle() -> np.ndarray:
    rng = make_rng("foley_rain_drop_tinkle")
    n = int(0.65 * SR)
    y = np.zeros(n, dtype=np.float64)
    for t0, f, g in [(0.04, 1480, 0.9), (0.24, 1720, 0.65), (0.42, 1340, 0.5)]:
        m = int(0.18 * SR)
        drop = modal_hit(m, [f, f * 1.9, f * 2.8], [0.045, 0.025, 0.012], [0.7, 0.4, 0.15])
        place_burst(y, drop, t0, g)
    return normalize_peak(y, -5.5)


def gen_foley_mirror_condense() -> np.ndarray:
    rng = make_rng("foley_mirror_condense")
    n = int(1.45 * SR)
    t = np.arange(n) / SR
    breath = butter_bp(pink_noise(n, rng), 300, 1800)
    env = np.sin(np.pi * t / 1.45) ** 1.1
    return normalize_peak(breath * env, -9.5)


def gen_foley_plant_mist_rustle() -> np.ndarray:
    rng = make_rng("foley_plant_mist_rustle")
    n = int(0.92 * SR)
    t = np.arange(n) / SR
    mist = butter_bp(white_noise(n, rng), 2600, 7200) * env_ar(n, 0.02, 0.18) * 0.45
    leaves = butter_bp(pink_noise(n, rng), 900, 3800) * np.sin(np.pi * t / 0.92) * 0.75
    return normalize_peak(mist + leaves, -6.5)


# ---------------------------------------------------------------------------
# 7. Mechanical, Seal & Wax (6 cues)
# ---------------------------------------------------------------------------


def gen_foley_cursor_pulse_lv() -> np.ndarray:
    rng = make_rng("foley_cursor_pulse_lv")
    n = int(0.34 * SR)
    # Warm resonant tactile pulse, zero harsh high frequencies
    body = modal_hit(n, [130, 260, 440], [0.09, 0.055, 0.025], [0.85, 0.45, 0.18])
    click = butter_lp(pink_noise(n, rng), 1100) * env_ar(n, 0.002, 0.015) * 0.25
    return normalize_peak(body + click, -3.5)


def gen_foley_enter_key_slam() -> np.ndarray:
    rng = make_rng("foley_enter_key_slam")
    n = int(0.28 * SR)
    # Tactile mechanical key thock + subtle spring body
    thock = modal_hit(n, [115, 290, 680, 1450], [0.042, 0.026, 0.014, 0.007], [0.95, 0.65, 0.4, 0.2])
    snap = butter_bp(white_noise(n, rng), 1200, 3800) * env_ar(n, 0.001, 0.014) * 0.35
    return normalize_peak(thock + snap, -2.5)


def gen_foley_imprint_stamp_resonance() -> np.ndarray:
    rng = make_rng("foley_imprint_stamp_resonance")
    n = int(0.95 * SR)
    # Heavy brass seal press onto paper/desk + warm air brush (NO confetti)
    thud = modal_hit(n, [68, 138, 285, 540], [0.16, 0.09, 0.045, 0.02], [1.0, 0.55, 0.25, 0.1])
    paper = butter_bp(pink_noise(n, rng), 350, 1900) * env_ar(n, 0.006, 0.18) * 0.3
    return normalize_peak(thud + paper, -2.2)


def gen_foley_wax_melt_sizzle() -> np.ndarray:
    rng = make_rng("foley_wax_melt_sizzle")
    n = int(0.90 * SR)
    t = np.arange(n) / SR
    # Intimate soft warm wax sizzle + gentle press
    sizzle = butter_bp(white_noise(n, rng), 2200, 6400)
    crackles = (rng.random(n) > 0.994).astype(np.float64) * rng.uniform(0.3, 1.0, n)
    crackles = butter_bp(crackles, 1800, 5200) * 0.8
    press = butter_lp(brown_noise(n, rng), 320) * env_ar(n, 0.02, 0.12) * 0.5
    env = np.sin(np.pi * t / 0.90) ** 0.7
    return normalize_peak((sizzle * 0.35 + crackles + press) * env, -6.0)


def gen_foley_phone_face_down_thud() -> np.ndarray:
    rng = make_rng("foley_phone_face_down_thud")
    n = int(0.25 * SR)
    # Damped thud on linen desk mat
    thud = modal_hit(n, [95, 195, 380], [0.048, 0.025, 0.012], [0.95, 0.45, 0.18])
    linen = butter_bp(pink_noise(n, rng), 300, 1200) * env_ar(n, 0.003, 0.025) * 0.35
    return normalize_peak(thud + linen, -3.5)


def gen_foley_room_breath_soft() -> np.ndarray:
    rng = make_rng("foley_room_breath_soft")
    n = int(3.0 * SR)  # <= 3.5s per contract, NO ticking
    t = np.arange(n) / SR
    air = butter_lp(brown_noise(n, rng), 420.0) * 0.55
    filament = 0.12 * np.sin(2 * np.pi * 100 * t) + 0.06 * np.sin(2 * np.pi * 200 * t)
    breath = 0.75 + 0.25 * np.sin(2 * np.pi * 0.35 * t)
    y = (air + filament) * breath * fade_io(np.ones(n), 0.35, 0.45)
    return normalize_peak(y, -15.0)


# ---------------------------------------------------------------------------
# 8. UI & Ambient Voice (4 cues)
# ---------------------------------------------------------------------------


def gen_ui_button_wood_click() -> np.ndarray:
    rng = make_rng("ui_button_wood_click")
    n = int(0.10 * SR)
    # Soft high-cut wood UI click
    click = modal_hit(n, [360, 820, 1520], [0.016, 0.009, 0.004], [0.7, 0.55, 0.2])
    return normalize_peak(butter_lp(click, 2400.0), -5.0)


def gen_ui_journal_open() -> np.ndarray:
    rng = make_rng("ui_journal_open")
    n = int(0.65 * SR)
    t = np.arange(n) / SR
    cloth = butter_bp(pink_noise(n, rng), 260, 1500) * np.sin(np.pi * t / 0.65)
    spine = modal_hit(n, [110, 230], [0.07, 0.04], [0.4, 0.25]) * env_ar(n, 0.04, 0.15)
    return normalize_peak(cloth * 0.75 + spine * 0.45, -5.0)


def gen_ui_erase_hard_sweep() -> np.ndarray:
    rng = make_rng("ui_erase_hard_sweep")
    n = int(1.10 * SR)
    t = np.arange(n) / SR
    # Clean paper-ash air sweep (calm, not scary)
    sweep = butter_bp(pink_noise(n, rng), 420, 2800) * np.sin(np.pi * t / 1.10) ** 0.9
    ash = butter_bp(white_noise(n, rng), 2400, 5400) * env_ar(n, 0.18, 0.38) * 0.25
    return normalize_peak(sweep + ash, -5.0)


def gen_voice_neighbor_murmur() -> np.ndarray:
    rng = make_rng("voice_neighbor_murmur")
    n = int(2.20 * SR)
    t = np.arange(n) / SR
    # Warm muffled through-wall vocal murmur (heavy LPF <= 450Hz, no semantic words)
    f0 = 135.0 + 18.0 * np.sin(2 * np.pi * 1.1 * t) + 8.0 * np.sin(2 * np.pi * 2.7 * t)
    ph = 2 * np.pi * np.cumsum(f0) / SR
    glottal = 0.6 * np.sin(ph) + 0.4 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    # Syllabic cadence envelope
    cadence = (
        0.5
        + 0.5 * np.sin(2 * np.pi * 2.6 * t)
        * (0.6 + 0.4 * np.sin(2 * np.pi * 0.7 * t))
    )
    cadence = np.clip(cadence, 0.05, 1.0)
    murmur = butter_lp(glottal * cadence, 420.0, order=3)
    room = butter_lp(pink_noise(n, rng), 380.0) * 0.15
    y = (murmur + room) * fade_io(np.ones(n), 0.18, 0.25)
    return normalize_peak(y, -8.5)


CUES: dict[str, Callable[[], np.ndarray]] = {
    # 1. Pen, Ink & Paper (8)
    "foley_pen_strike_hold": gen_foley_pen_strike_hold,
    "foley_pen_strike_retreat": gen_foley_pen_strike_retreat,
    "foley_pen_strike_commit": gen_foley_pen_strike_commit,
    "foley_paper_unfold": gen_foley_paper_unfold,
    "foley_page_turn_journal": gen_foley_page_turn_journal,
    "foley_polaroid_slide": gen_foley_polaroid_slide,
    "foley_printer_receipt": gen_foley_printer_receipt,
    "foley_tile_flee_scuttle": gen_foley_tile_flee_scuttle,
    # 2. Wood & Desk (8)
    "foley_wood_tile_pick": gen_foley_wood_tile_pick,
    "foley_wood_tile_drop": gen_foley_wood_tile_drop,
    "foley_wood_collide_soft": gen_foley_wood_collide_soft,
    "foley_wood_spring_back": gen_foley_wood_spring_back,
    "foley_wedge_creak_stretch": gen_foley_wedge_creak_stretch,
    "foley_wedge_period_lock": gen_foley_wedge_period_lock,
    "foley_desk_drawer_open": gen_foley_desk_drawer_open,
    "foley_desk_drawer_close": gen_foley_desk_drawer_close,
    # 3. Metal & Bolts (5)
    "foley_bolt_clank_hit": gen_foley_bolt_clank_hit,
    "foley_bolt_pry_loose": gen_foley_bolt_pry_loose,
    "foley_fridge_magnet_snap": gen_foley_fridge_magnet_snap,
    "foley_corral_net_latch": gen_foley_corral_net_latch,
    "foley_key_ring_jingle": gen_foley_key_ring_jingle,
    # 4. Magnetics & Cables (4)
    "foley_marquee_hum": gen_foley_marquee_hum,
    "foley_thread_tension": gen_foley_thread_tension,
    "foley_thread_snap": gen_foley_thread_snap,
    "foley_phone_vibrate_muted": gen_foley_phone_vibrate_muted,
    # 5. Ceramic & Food (5)
    "foley_chopsticks_split": gen_foley_chopsticks_split,
    "foley_soup_steam_simmer": gen_foley_soup_steam_simmer,
    "foley_microwave_hum": gen_foley_microwave_hum,
    "foley_microwave_ding": gen_foley_microwave_ding,
    "foley_tea_pour_warm": gen_foley_tea_pour_warm,
    # 6. Glass & Moisture (4)
    "foley_window_fog_wipe": gen_foley_window_fog_wipe,
    "foley_rain_drop_tinkle": gen_foley_rain_drop_tinkle,
    "foley_mirror_condense": gen_foley_mirror_condense,
    "foley_plant_mist_rustle": gen_foley_plant_mist_rustle,
    # 7. Mechanical, Seal & Wax (6)
    "foley_cursor_pulse_lv": gen_foley_cursor_pulse_lv,
    "foley_enter_key_slam": gen_foley_enter_key_slam,
    "foley_imprint_stamp_resonance": gen_foley_imprint_stamp_resonance,
    "foley_wax_melt_sizzle": gen_foley_wax_melt_sizzle,
    "foley_phone_face_down_thud": gen_foley_phone_face_down_thud,
    "foley_room_breath_soft": gen_foley_room_breath_soft,
    # 8. UI & Ambient Voice (4)
    "ui_button_wood_click": gen_ui_button_wood_click,
    "ui_journal_open": gen_ui_journal_open,
    "ui_erase_hard_sweep": gen_ui_erase_hard_sweep,
    "voice_neighbor_murmur": gen_voice_neighbor_murmur,
}


def encode_ogg(pcm_f32: np.ndarray, out_path: pathlib.Path) -> None:
    cmd = [
        "ffmpeg",
        "-hide_banner",
        "-loglevel",
        "error",
        "-f",
        "f32le",
        "-ar",
        str(SR),
        "-ac",
        "1",
        "-i",
        "pipe:0",
        "-c:a",
        "libvorbis",
        "-q:a",
        "4",
        "-y",
        str(out_path),
    ]
    res = subprocess.run(cmd, input=pcm_f32.astype("<f4").tobytes(), capture_output=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed for {out_path.name}: {res.stderr.decode('utf-8', 'replace')}")


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    assert len(CUES) == 44, f"Expected 44 cues, got {len(CUES)}"
    for name, fn in CUES.items():
        pcm = fn()
        out_path = OUT_DIR / f"{name}.ogg"
        encode_ogg(pcm, out_path)
    print(f"Generated {len(CUES)} OGG cues in {OUT_DIR}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
