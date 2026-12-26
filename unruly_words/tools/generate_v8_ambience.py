#!/usr/bin/env python3
"""Generate v8.0 seamless 8.000s ambient loops (overcast_loop.ogg, dusk_loop.ogg).

Matches the format of existing ambient loops in assets/audio/ambient/:
- 24000 Hz, mono, 8.000s exact duration, OGG Vorbis (libvorbis)
- Equal-power crossfade of tail into head for click-free seamless looping
- Warm, restrained Florence x Unpacking-grade soundscape; no ticking.
"""

from __future__ import annotations

import os
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy import signal

SAMPLE_RATE = 24000
DURATION_SEC = 8.0
CROSSFADE_SEC = 1.5
N_SAMPLES = int(round(SAMPLE_RATE * DURATION_SEC))  # 192000
N_XFADE = int(round(SAMPLE_RATE * CROSSFADE_SEC))   # 36000
TOTAL_SAMPLES = N_SAMPLES + N_XFADE                 # 228000

REPO_ROOT = Path(__file__).resolve().parent.parent
AMBIENT_DIR = REPO_ROOT / "assets" / "audio" / "ambient"


def _butter_filter(
    data: np.ndarray,
    cutoff_hz: float | tuple[float, float],
    btype: str,
    order: int = 2,
) -> np.ndarray:
    """Zero-phase or causal Butterworth filter at SAMPLE_RATE."""
    nyq = 0.5 * SAMPLE_RATE
    if isinstance(cutoff_hz, tuple):
        wn = [c / nyq for c in cutoff_hz]
    else:
        wn = cutoff_hz / nyq
    sos = signal.butter(order, wn, btype=btype, output="sos")
    return signal.sosfilt(sos, data)


def _pink_noise(rng: np.random.Generator, n: int) -> np.ndarray:
    """Generate approximate pink noise via Voss-McCartney / 1/f spectral shaping."""
    white = rng.standard_normal(n)
    freqs = np.fft.rfftfreq(n, d=1.0 / SAMPLE_RATE)
    scale = np.ones_like(freqs)
    nonzero = freqs > 0
    scale[nonzero] = 1.0 / np.sqrt(freqs[nonzero])
    scale[0] = 0.0
    pink = np.fft.irfft(np.fft.rfft(white) * scale, n=n)
    std = np.std(pink)
    return pink / (std if std > 1e-12 else 1.0)


def _equal_power_loop(buf: np.ndarray) -> np.ndarray:
    """Crossfade tail [N_SAMPLES:] into head [:N_XFADE] with equal-power curve.

    At i=0, cos(0)=1, sin(0)=0 -> out[0] == buf[N_SAMPLES], which is sample-adjacent
    to out[N_SAMPLES-1] == buf[N_SAMPLES-1].
    At i=N_XFADE-1, cos(pi/2)=0, sin(pi/2)=1 -> out[N_XFADE-1] == buf[N_XFADE-1],
    which is sample-adjacent to out[N_XFADE] == buf[N_XFADE].
    """
    assert len(buf) == TOTAL_SAMPLES
    out = buf[:N_SAMPLES].copy()
    theta = np.linspace(0.0, 0.5 * np.pi, N_XFADE, endpoint=True)
    fade_out = np.cos(theta)
    fade_in = np.sin(theta)
    head = buf[:N_XFADE]
    tail = buf[N_SAMPLES:TOTAL_SAMPLES]
    out[:N_XFADE] = tail * fade_out + head * fade_in
    return out


def _soft_drip(
    rng: np.random.Generator,
    base_freq: float,
    dur_sec: float = 0.055,
) -> np.ndarray:
    """Create a restrained, muffled outdoor water drip with tiny room reflections."""
    n = int(round(dur_sec * SAMPLE_RATE))
    t = np.arange(n) / SAMPLE_RATE
    # Gentle upward pitch glide characteristic of a water drop cavity
    f_end = base_freq * 1.48
    phase = 2.0 * np.pi * (base_freq * t + 0.5 * (f_end - base_freq) * (t ** 2) / dur_sec)
    attack = 1.0 - np.exp(-t / 0.0025)
    decay = np.exp(-t / 0.011)
    body = np.sin(phase) * attack * decay

    # Subtle filtered impact transient
    imp = rng.standard_normal(n) * np.exp(-t / 0.002)
    imp = _butter_filter(imp, (500.0, 1800.0), "bandpass", order=2) * 0.25

    drip = body + imp
    # Muffle as if heard through a closed/damp window
    drip = _butter_filter(drip, 1900.0, "lowpass", order=2)

    # Add 3 soft early reflections (damp eaves / window sill)
    tail_len = n + int(0.09 * SAMPLE_RATE)
    out = np.zeros(tail_len, dtype=np.float64)
    out[:n] += drip
    for delay_s, gain in ((0.019, 0.28), (0.041, 0.14), (0.068, 0.06)):
        d = int(round(delay_s * SAMPLE_RATE))
        ref = _butter_filter(drip, 1300.0, "lowpass", order=1) * gain
        out[d : d + n] += ref
    peak = np.max(np.abs(out))
    return out / (peak if peak > 1e-12 else 1.0)


def generate_overcast(seed: int = 8031) -> np.ndarray:
    """Light rain just stopped, damp indoor air, occasional soft drip."""
    rng = np.random.default_rng(seed)
    t = np.arange(TOTAL_SAMPLES) / SAMPLE_RATE

    # 1. Damp indoor air / warm room floor (low-passed pink noise + gentle breath)
    air = _pink_noise(rng, TOTAL_SAMPLES)
    air = _butter_filter(air, (45.0, 720.0), "bandpass", order=2)
    air_lfo = 1.0 + 0.08 * np.sin(2.0 * np.pi * (1.0 / DURATION_SEC) * t + 0.4)
    air = air * air_lfo * 0.055

    # 2. Post-rain damp outdoor atmosphere (soft matte mid-high air)
    damp_out = _pink_noise(rng, TOTAL_SAMPLES)
    damp_out = _butter_filter(damp_out, (320.0, 1650.0), "bandpass", order=2)
    damp_lfo = 1.0 + 0.12 * np.sin(2.0 * np.pi * (2.0 / DURATION_SEC) * t + 1.7)
    damp_out = damp_out * damp_lfo * 0.022

    # 3. Occasional soft drips placed safely away from the crossfade zone [0..1.5s, 8.0..9.5s]
    drips_layer = np.zeros(TOTAL_SAMPLES, dtype=np.float64)
    drip_events = [
        (2.05, 620.0, 0.075),
        (3.62, 740.0, 0.052),
        (5.18, 560.0, 0.082),
        (6.85, 680.0, 0.048),
    ]
    for time_s, freq_hz, amp in drip_events:
        drip = _soft_drip(rng, freq_hz) * amp
        idx = int(round(time_s * SAMPLE_RATE))
        end_idx = min(idx + len(drip), TOTAL_SAMPLES)
        drips_layer[idx:end_idx] += drip[: end_idx - idx]

    mix = air + damp_out + drips_layer
    loop = _equal_power_loop(mix)
    return _normalize_loudness(loop, target_rms_db=-24.5, peak_ceiling_db=-10.0)


def generate_dusk(seed: int = 8032) -> np.ndarray:
    """Warm dusk window wind + warm room tone, distant faint city, no ticking."""
    rng = np.random.default_rng(seed)
    t = np.arange(TOTAL_SAMPLES) / SAMPLE_RATE

    # 1. Warm room tone (cozy low-mid indoor bed)
    room = _pink_noise(rng, TOTAL_SAMPLES)
    room = _butter_filter(room, (45.0, 420.0), "bandpass", order=2) * 0.050

    # Very subtle warm hum (60 Hz + 120 Hz, deeply restrained)
    hum = (
        0.0022 * np.sin(2.0 * np.pi * 60.0 * t)
        + 0.0011 * np.sin(2.0 * np.pi * 120.0 * t + 0.5)
    )

    # 2. Warm dusk window wind (slowly breathing mid-low air, no harsh whistle)
    wind_raw = _pink_noise(rng, TOTAL_SAMPLES)
    wind = _butter_filter(wind_raw, (170.0, 680.0), "bandpass", order=2)
    wind_env = (
        0.72
        + 0.18 * np.sin(2.0 * np.pi * (1.0 / DURATION_SEC) * t + 0.2)
        + 0.10 * np.sin(2.0 * np.pi * (2.0 / DURATION_SEC) * t + 2.1)
    )
    wind = wind * wind_env * 0.036

    # 3. Distant faint city wash (deeply muffled low-frequency evening traffic bed)
    city = _pink_noise(rng, TOTAL_SAMPLES)
    city = _butter_filter(city, (65.0, 240.0), "bandpass", order=2)
    city_env = 0.80 + 0.20 * np.sin(2.0 * np.pi * (1.0 / DURATION_SEC) * t + 3.4)
    city = city * city_env * 0.042

    mix = room + hum + wind + city
    loop = _equal_power_loop(mix)
    return _normalize_loudness(loop, target_rms_db=-24.5, peak_ceiling_db=-10.5)


def _normalize_loudness(
    audio: np.ndarray,
    target_rms_db: float,
    peak_ceiling_db: float,
) -> np.ndarray:
    """Scale signal to target RMS dBFS while respecting peak ceiling."""
    audio = audio - np.mean(audio)
    rms = np.sqrt(np.mean(audio ** 2))
    if rms < 1e-12:
        return audio
    target_rms = 10.0 ** (target_rms_db / 20.0)
    scaled = audio * (target_rms / rms)
    peak = np.max(np.abs(scaled))
    ceiling = 10.0 ** (peak_ceiling_db / 20.0)
    if peak > ceiling:
        scaled = scaled * (ceiling / peak)
    return scaled


def verify_seam(name: str, audio: np.ndarray) -> None:
    """Verify loop seam continuity between last sample and first sample."""
    assert len(audio) == N_SAMPLES, f"{name}: expected {N_SAMPLES} samples, got {len(audio)}"
    seam_delta = float(abs(audio[-1] - audio[0]))
    adj_deltas = np.abs(np.diff(audio))
    p99_delta = float(np.percentile(adj_deltas, 99.0))
    rms = float(np.sqrt(np.mean(audio ** 2)))
    rms_db = 20.0 * np.log10(max(rms, 1e-12))
    peak_db = 20.0 * np.log10(max(float(np.max(np.abs(audio))), 1e-12))
    print(
        f"[verify] {name}: samples={len(audio)} ({len(audio)/SAMPLE_RATE:.3f}s) "
        f"rms={rms_db:.2f} dBFS peak={peak_db:.2f} dBFS "
        f"seam_delta={seam_delta:.6f} (p99_adj={p99_delta:.6f})"
    )
    if seam_delta > max(p99_delta * 1.5, 0.05):
        raise RuntimeError(
            f"{name}: seam discontinuity too large: {seam_delta:.6f} > p99*1.5 ({p99_delta*1.5:.6f})"
        )


def write_ogg(audio: np.ndarray, out_path: Path) -> None:
    """Encode float64 [-1, 1] mono audio to OGG Vorbis via temporary WAV + ffmpeg."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    pcm16 = np.clip(np.round(audio * 32767.0), -32768, 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmpdir:
        wav_path = Path(tmpdir) / "tmp.wav"
        with wave.open(str(wav_path), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(SAMPLE_RATE)
            wf.writeframes(pcm16.tobytes())
        cmd = [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-i",
            str(wav_path),
            "-c:a",
            "libvorbis",
            "-q:a",
            "4",
            str(out_path),
        ]
        subprocess.run(cmd, check=True)


def main() -> None:
    specs = [
        ("overcast_loop.ogg", generate_overcast()),
        ("dusk_loop.ogg", generate_dusk()),
    ]
    for filename, audio in specs:
        verify_seam(filename, audio)
        out_path = AMBIENT_DIR / filename
        write_ogg(audio, out_path)
        print(f"[wrote] {out_path} ({os.path.getsize(out_path)} bytes)")


if __name__ == "__main__":
    main()
