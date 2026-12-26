#!/usr/bin/env python3
"""Generate 4 seamless 32.000s vertical music stems for Unruly Words v8.

Stems (D major pentatonic: D E F# A B, 75 BPM, 4/4, 10 bars = 32.000s, 44100Hz stereo):
  - L0_breath.ogg: soft air/room pad with very low harmonic hum
  - L1_felt_piano.ogg: sparse single notes/fifths with soft hammer + long decay (~60% rests)
  - L2_warm_cello.ogg: long sustained bowed notes (detuned saw + filtered, vibrato)
  - L3_morning_strings.ogg: high soft harmonics / quartet swell
"""

from __future__ import annotations

import json
import math
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SR = 44100
BPM = 75.0
BEATS_PER_BAR = 4
BARS = 10
BEAT_SEC = 60.0 / BPM  # 0.800s
BAR_SEC = BEAT_SEC * BEATS_PER_BAR  # 3.200s
DURATION_SEC = BAR_SEC * BARS  # 32.000s
N_SAMPLES = int(round(SR * DURATION_SEC))  # 1,411,200 samples

MAX_PEAK_DBFS = -6.0
TARGET_PEAK_DBFS = -6.8
MAX_FILE_BYTES = int(2.5 * 1024 * 1024)

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "audio" / "music"

# D major pentatonic pitch table (Hz, A4 = 440)
NOTE_SEMITONES = {
    "D2": -31, "E2": -29, "F#2": -27, "A2": -24, "B2": -22,
    "D3": -19, "E3": -17, "F#3": -15, "A3": -12, "B3": -10,
    "D4": -7,  "E4": -5,  "F#4": -3,  "A4": 0,   "B4": 2,
    "D5": 5,   "E5": 7,   "F#5": 9,   "A5": 12,  "B5": 14,
    "D6": 17,  "E6": 19,  "F#6": 21,
}


def note_hz(name: str) -> float:
    return 440.0 * (2.0 ** (NOTE_SEMITONES[name] / 12.0))


def db_to_lin(db: float) -> float:
    return 10.0 ** (db / 20.0)


def lin_to_db(lin: float) -> float:
    return 20.0 * math.log10(max(lin, 1e-12))


def lowpass(sig: np.ndarray, cutoff_hz: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    wn = min(max(cutoff_hz / nyq, 1e-4), 0.99)
    sos = butter(order, wn, btype="low", output="sos")
    return sosfilt(sos, sig, axis=0)


def bandpass(sig: np.ndarray, low_hz: float, high_hz: float, order: int = 2) -> np.ndarray:
    nyq = 0.5 * SR
    lo = min(max(low_hz / nyq, 1e-4), 0.98)
    hi = min(max(high_hz / nyq, lo + 1e-4), 0.99)
    sos = butter(order, [lo, hi], btype="band", output="sos")
    return sosfilt(sos, sig, axis=0)


def add_circular(buf: np.ndarray, start_sample: int, chunk: np.ndarray) -> None:
    """Add stereo (L, 2) chunk into (N_SAMPLES, 2) buf wrapping modulo N_SAMPLES."""
    n = buf.shape[0]
    length = chunk.shape[0]
    pos = start_sample % n
    offset = 0
    while offset < length:
        take = min(length - offset, n - pos)
        buf[pos : pos + take] += chunk[offset : offset + take]
        offset += take
        pos = 0


def circular_reverb(
    stereo: np.ndarray,
    rt60: float = 2.2,
    wet: float = 0.24,
    cutoff_hz: float = 2600.0,
    predelay_ms: float = 18.0,
    seed: int = 101,
) -> np.ndarray:
    """Exact modulo-N circular convolution reverb so loop boundaries stay seamless."""
    rng = np.random.default_rng(seed)
    ir_len = min(N_SAMPLES, int(SR * min(rt60 * 1.4, 4.5)))
    t = np.arange(ir_len, dtype=np.float64) / SR
    decay = np.exp(-6.9078 * t / rt60)

    ir = rng.standard_normal((ir_len, 2)) * decay[:, None]
    # Smooth onset to avoid metallic slap
    fade_in = min(ir_len, int(0.015 * SR))
    ir[:fade_in] *= np.linspace(0.0, 1.0, fade_in)[:, None]
    ir = lowpass(ir, cutoff_hz, order=2)

    # Normalize IR energy
    ir /= max(np.sqrt(np.mean(np.sum(ir ** 2, axis=0))) * np.sqrt(ir_len) * 0.25, 1e-9)

    predelay = int(SR * predelay_ms / 1000.0)
    ir_full = np.zeros((N_SAMPLES, 2), dtype=np.float64)
    add_circular(ir_full, predelay, ir)

    wet_sig = np.empty_like(stereo)
    for ch in range(2):
        X = np.fft.rfft(stereo[:, ch])
        H = np.fft.rfft(ir_full[:, ch])
        wet_sig[:, ch] = np.fft.irfft(X * H, n=N_SAMPLES)

    return (1.0 - wet) * stereo + wet * wet_sig


def pan_stereo(mono: np.ndarray, pan: float) -> np.ndarray:
    """Equal-power pan in [-1, 1] -> (L, 2)."""
    angle = (np.clip(pan, -1.0, 1.0) + 1.0) * 0.25 * math.pi
    return np.column_stack((mono * math.cos(angle), mono * math.sin(angle)))


def finalize_stem(buf: np.ndarray, target_peak_db: float = TARGET_PEAK_DBFS) -> np.ndarray:
    """Remove DC offset, scale peak to target_peak_db (<= -6 dBFS)."""
    buf = buf - np.mean(buf, axis=0, keepdims=True)
    peak = float(np.max(np.abs(buf)))
    if peak > 1e-9:
        buf *= db_to_lin(target_peak_db) / peak
    return buf


# ---------------------------------------------------------------------------
# L0: Breath — soft air/room pad with very low harmonic hum
# ---------------------------------------------------------------------------
def generate_l0_breath() -> np.ndarray:
    rng = np.random.default_rng(7)
    # Periodic pink-ish room air via frequency-domain shaping at exact N_SAMPLES bins
    freqs = np.fft.rfftfreq(N_SAMPLES, d=1.0 / SR)
    white_l = rng.standard_normal(N_SAMPLES)
    white_r = rng.standard_normal(N_SAMPLES)

    # Smooth air spectral envelope: warm low-mid body + gentle air rolloff
    mag = np.zeros_like(freqs)
    nonzero = freqs > 0.0
    f_nz = freqs[nonzero]
    mag[nonzero] = (1.0 / np.sqrt(f_nz)) * (1.0 / (1.0 + (f_nz / 650.0) ** 2)) * (
        1.0 / (1.0 + (32.0 / f_nz) ** 2)
    )

    air_l = np.fft.irfft(np.fft.rfft(white_l) * mag, n=N_SAMPLES)
    air_r = np.fft.irfft(np.fft.rfft(white_r) * mag, n=N_SAMPLES)
    # Slight cross-feed for natural room cohesion
    air = np.column_stack((0.82 * air_l + 0.18 * air_r, 0.82 * air_r + 0.18 * air_l))
    air /= max(np.std(air), 1e-9)

    # Integer-cycle breathing LFOs over 32.000s -> guaranteed zero-seam
    t = np.arange(N_SAMPLES, dtype=np.float64) / SR
    phase = 2.0 * math.pi * t / DURATION_SEC
    lfo_l = 0.72 + 0.20 * np.sin(2.0 * phase) + 0.08 * np.cos(5.0 * phase + 0.4)
    lfo_r = 0.72 + 0.20 * np.sin(2.0 * phase + 0.35) + 0.08 * np.cos(5.0 * phase + 1.1)
    air[:, 0] *= lfo_l
    air[:, 1] *= lfo_r

    # Very low harmonic hum: quantized to exact integer cycles over 32s for seamless loop
    def quant_freq(hz: float) -> float:
        return round(hz * DURATION_SEC) / DURATION_SEC

    hum_freqs = [
        (quant_freq(note_hz("D2")), 0.55, 0.0),
        (quant_freq(note_hz("A2")), 0.28, 0.5),
        (quant_freq(note_hz("D3")), 0.16, 1.2),
        (quant_freq(note_hz("F#3")), 0.07, 2.1),
    ]
    hum = np.zeros((N_SAMPLES, 2), dtype=np.float64)
    pad_lfo = 0.65 + 0.35 * np.sin(1.0 * phase - 0.5 * math.pi)
    for hz, amp, ph0 in hum_freqs:
        w = 2.0 * math.pi * hz * t + ph0
        sig_l = amp * np.sin(w)
        sig_r = amp * np.sin(w + 0.18)
        hum[:, 0] += sig_l
        hum[:, 1] += sig_r
    hum *= (0.45 + 0.55 * pad_lfo)[:, None]

    mix = 0.22 * air + 0.32 * hum
    mix = circular_reverb(mix, rt60=2.8, wet=0.25, cutoff_hz=1200.0, seed=11)
    return finalize_stem(mix, target_peak_db=-7.8)


# ---------------------------------------------------------------------------
# L1: Felt Piano — sparse single notes/fifths, soft hammer + long decay (~60% rests)
# ---------------------------------------------------------------------------
def synth_felt_piano_note(freq: float, dur_sec: float, vel: float, rng: np.random.Generator) -> np.ndarray:
    n = int(SR * dur_sec)
    t = np.arange(n, dtype=np.float64) / SR

    # Soft felt hammer attack (18ms) + long warm exponential decay
    atk = min(n, int(0.018 * SR))
    env_atk = np.ones(n, dtype=np.float64)
    env_atk[:atk] = 0.5 * (1.0 - np.cos(math.pi * np.arange(atk) / atk))

    # Fundamental + muted felt harmonics (higher partials decay much faster)
    partials = [
        (1.000, 1.00, 3.8),
        (2.001, 0.28, 1.9),
        (3.003, 0.08, 0.9),
        (4.008, 0.025, 0.45),
    ]
    body = np.zeros(n, dtype=np.float64)
    for mult, amp, tau in partials:
        ph = rng.uniform(0.0, 2.0 * math.pi)
        # Subtle unison string detune on fundamental
        if mult == 1.0:
            s = 0.55 * np.sin(2.0 * math.pi * freq * t + ph) + 0.45 * np.sin(
                2.0 * math.pi * (freq * 1.0009) * t + ph + 0.4
            )
        else:
            s = np.sin(2.0 * math.pi * (freq * mult) * t + ph)
        body += amp * s * np.exp(-t / tau)

    # Soft felt hammer thump (low-passed noise burst)
    thump_len = min(n, int(0.035 * SR))
    thump = rng.standard_normal(thump_len) * np.exp(-np.arange(thump_len) / (0.008 * SR))
    thump = lowpass(thump[:, None], 420.0, order=2)[:, 0]
    body[:thump_len] += 0.14 * thump

    # Smooth release tail to zero so wrapping never clicks
    rel = min(n, int(0.25 * SR))
    env_rel = np.ones(n, dtype=np.float64)
    env_rel[-rel:] = 0.5 * (1.0 + np.cos(math.pi * np.arange(rel) / rel))

    return vel * body * env_atk * env_rel


def generate_l1_felt_piano() -> np.ndarray:
    rng = np.random.default_rng(23)
    buf = np.zeros((N_SAMPLES, 2), dtype=np.float64)

    # Sparse phrasing across 40 beats (10 bars), ~60% rests
    # (beat_start, note_name, duration_sec, velocity, pan)
    events = [
        # Bar 1-2: gentle opening motif
        (0.0,  "D4",  4.2, 0.72, -0.15),
        (0.0,  "A4",  4.0, 0.55,  0.12),
        (3.0,  "F#4", 3.6, 0.62,  0.08),
        # Bar 3: breath / rest
        # Bar 4: delicate answer
        (12.5, "E4",  3.8, 0.58, -0.10),
        (14.5, "B4",  3.6, 0.52,  0.18),
        # Bar 5: rest
        # Bar 6: warm fifth
        (20.0, "A3",  4.6, 0.66, -0.18),
        (20.0, "E4",  4.4, 0.56,  0.10),
        (23.0, "D5",  3.8, 0.54,  0.22),
        # Bar 7: rest
        # Bar 8: tender descent
        (28.0, "F#4", 4.0, 0.60, -0.08),
        (30.5, "E4",  3.5, 0.50,  0.12),
        # Bar 9-10: open resolve + space before loop
        (33.0, "D4",  4.8, 0.68, -0.12),
        (34.5, "A4",  4.5, 0.52,  0.15),
    ]

    for beat, name, dur, vel, pan in events:
        start = int(round(beat * BEAT_SEC * SR))
        mono = synth_felt_piano_note(note_hz(name), dur, vel, rng)
        add_circular(buf, start, pan_stereo(mono, pan))

    buf = lowpass(buf, 3800.0, order=2)
    buf = circular_reverb(buf, rt60=2.6, wet=0.28, cutoff_hz=2400.0, seed=29)
    return finalize_stem(buf, target_peak_db=-6.6)


# ---------------------------------------------------------------------------
# L2: Warm Cello — long sustained bowed notes (detuned saw + filtered, vibrato)
# ---------------------------------------------------------------------------
def synth_bowed_cello_note(
    freq: float,
    dur_sec: float,
    vel: float,
    pan: float,
    rng: np.random.Generator,
) -> np.ndarray:
    n = int(SR * dur_sec)
    t = np.arange(n, dtype=np.float64) / SR

    # Delayed expressive vibrato (ramps in over 0.7s)
    vib_depth = 0.0042 * np.clip((t - 0.35) / 0.75, 0.0, 1.0)
    vib_rate = 4.7
    vib = 1.0 + vib_depth * np.sin(2.0 * math.pi * vib_rate * t)

    # 3 detuned band-limited sawtooths (additive up to 14th harmonic for zero aliasing)
    detunes = [0.9978, 1.0, 1.0024]
    amps = [0.30, 0.44, 0.30]
    saw = np.zeros(n, dtype=np.float64)
    for det, a in zip(detunes, amps):
        inst_f = freq * det * vib
        phase = 2.0 * math.pi * np.cumsum(inst_f) / SR + rng.uniform(0.0, 2.0 * math.pi)
        voice = np.zeros(n, dtype=np.float64)
        max_k = min(14, int(0.45 * SR / max(freq, 40.0)))
        for k in range(1, max_k + 1):
            # 1/k sawtooth with gentle high-harmonic rolloff
            voice += ((-1.0) ** (k + 1)) * (1.0 / (k ** 1.15)) * np.sin(k * phase)
        saw += a * voice

    # Subtle bow-hairrosin friction noise
    bow_noise = rng.standard_normal(n) * 0.025
    bow_noise = bandpass(bow_noise[:, None], 900.0, 2600.0, order=2)[:, 0]
    raw = saw + bow_noise

    # Warm cello body filtering
    filtered = lowpass(raw[:, None], 950.0, order=2)[:, 0]
    # Add subtle woody chest resonance around 220Hz
    chest = bandpass(raw[:, None], 160.0, 320.0, order=2)[:, 0]
    cello = 0.85 * filtered + 0.35 * chest

    # Smooth bow envelope
    atk = min(n // 3, int(0.55 * SR))
    rel = min(n // 3, int(0.85 * SR))
    env = np.ones(n, dtype=np.float64)
    env[:atk] = 0.5 * (1.0 - np.cos(math.pi * np.arange(atk) / atk))
    env[-rel:] = 0.5 * (1.0 + np.cos(math.pi * np.arange(rel) / rel))

    # Gentle bow swell across sustain
    swell = 0.88 + 0.12 * np.sin(math.pi * t / max(dur_sec, 0.1))
    return pan_stereo(vel * cello * env * swell, pan)


def generate_l2_warm_cello() -> np.ndarray:
    rng = np.random.default_rng(41)
    buf = np.zeros((N_SAMPLES, 2), dtype=np.float64)

    # Long sustained D major pentatonic cello lines across 10 bars
    events = [
        (0.0,  "D3",  7.6, 0.78, -0.18),
        (7.2,  "A3",  6.8, 0.72, -0.12),
        (15.2, "F#3", 7.4, 0.74, -0.16),
        (22.4, "E3",  5.2, 0.68, -0.14),
        (27.2, "B3",  4.8, 0.70, -0.10),
        (31.6, "D3",  7.2, 0.76, -0.18),  # wraps smoothly into bar 1
    ]

    for beat, name, dur, vel, pan in events:
        start = int(round(beat * BEAT_SEC * SR))
        add_circular(buf, start, synth_bowed_cello_note(note_hz(name), dur, vel, pan, rng))

    buf = circular_reverb(buf, rt60=2.4, wet=0.26, cutoff_hz=1800.0, seed=43)
    return finalize_stem(buf, target_peak_db=-7.0)


# ---------------------------------------------------------------------------
# L3: Morning Strings — high soft harmonics / quartet swell
# ---------------------------------------------------------------------------
def synth_string_swell(
    freq: float,
    dur_sec: float,
    vel: float,
    pan: float,
    rng: np.random.Generator,
) -> np.ndarray:
    n = int(SR * dur_sec)
    t = np.arange(n, dtype=np.float64) / SR

    # Gentle ensemble vibrato
    vib = 1.0 + 0.0028 * np.sin(2.0 * math.pi * 4.9 * t + rng.uniform(0.0, 2.0 * math.pi))

    # Silky high string harmonics (richer sine/triangle + soft odd/even blend)
    detunes = [0.9983, 1.0, 1.0019]
    amps = [0.32, 0.42, 0.32]
    sig = np.zeros(n, dtype=np.float64)
    for det, a in zip(detunes, amps):
        ph = 2.0 * math.pi * np.cumsum(freq * det * vib) / SR + rng.uniform(0.0, 2.0 * math.pi)
        # Soft harmonic profile: fundamental + 2nd + faint 3rd
        voice = 0.75 * np.sin(ph) + 0.20 * np.sin(2.0 * ph) + 0.06 * np.sin(3.0 * ph)
        sig += a * voice

    # Raised-cosine quartet swell (slow bloom and fade)
    env = 0.5 * (1.0 - np.cos(2.0 * math.pi * t / max(dur_sec, 0.1)))
    env = env ** 1.15
    return pan_stereo(vel * sig * env, pan)


def generate_l3_morning_strings() -> np.ndarray:
    rng = np.random.default_rng(67)
    buf = np.zeros((N_SAMPLES, 2), dtype=np.float64)

    # High quartet swells & soft harmonics in D major pentatonic
    events = [
        # Swell 1 (Bars 1-3): open D5 + A5 fifth
        (0.5,  "D5",  8.5, 0.58, -0.25),
        (1.0,  "A5",  8.0, 0.48,  0.28),
        # Swell 2 (Bars 4-6): F#5 + D6 harmonic shimmer
        (11.5, "F#5", 8.0, 0.54,  0.20),
        (12.5, "D6",  7.0, 0.34, -0.22),
        # Swell 3 (Bars 7-8): E5 + B5 warm suspension
        (21.0, "E5",  7.5, 0.52, -0.28),
        (21.5, "B5",  7.0, 0.42,  0.24),
        # Swell 4 (Bars 9-10): A5 + E6/D5 gentle morning resolve wrapping into bar 1
        (30.0, "A5",  8.5, 0.54,  0.18),
        (31.0, "D5",  8.0, 0.50, -0.18),
    ]

    for beat, name, dur, vel, pan in events:
        start = int(round(beat * BEAT_SEC * SR))
        add_circular(buf, start, synth_string_swell(note_hz(name), dur, vel, pan, rng))

    buf = lowpass(buf, 3400.0, order=2)
    buf = circular_reverb(buf, rt60=3.1, wet=0.34, cutoff_hz=2800.0, seed=71)
    return finalize_stem(buf, target_peak_db=-7.2)


# ---------------------------------------------------------------------------
# Encoding & Verification
# ---------------------------------------------------------------------------
def encode_ogg(audio: np.ndarray, out_path: Path, tmp_dir: Path) -> None:
    wav_path = tmp_dir / f"{out_path.stem}.wav"
    pcm = np.clip(audio, -1.0, 1.0)
    wavfile.write(wav_path, SR, (pcm * 32767.0).astype(np.int16))

    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(wav_path),
        "-c:a", "libvorbis", "-q:a", "4",
        "-ar", str(SR), "-ac", "2",
        "-t", f"{DURATION_SEC:.3f}",
        str(out_path),
    ]
    subprocess.run(cmd, check=True)


def verify_ogg(ogg_path: Path, tmp_dir: Path) -> dict:
    size_bytes = ogg_path.stat().st_size
    probe = subprocess.run(
        [
            "ffprobe", "-v", "error",
            "-show_entries", "format=duration:stream=codec_name,sample_rate,channels",
            "-of", "json", str(ogg_path),
        ],
        check=True,
        capture_output=True,
        text=True,
    )
    info = json.loads(probe.stdout)
    duration = float(info["format"]["duration"])
    stream = info["streams"][0]

    # Decode back to verify exact sample count, peak dBFS, and loop seam at N_SAMPLES
    dec_wav = tmp_dir / f"{ogg_path.stem}_dec.wav"
    subprocess.run(
        [
            "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(ogg_path), "-t", f"{DURATION_SEC:.3f}",
            "-ar", str(SR), "-ac", "2", str(dec_wav),
        ],
        check=True,
    )
    sr_dec, data = wavfile.read(dec_wav)
    fdata = data.astype(np.float64) / 32768.0
    peak_db = lin_to_db(float(np.max(np.abs(fdata))))
    seam_diff = float(np.max(np.abs(fdata[0] - fdata[min(N_SAMPLES, fdata.shape[0]) - 1])))

    assert sr_dec == SR, f"{ogg_path.name}: sample rate {sr_dec} != {SR}"
    assert fdata.shape[0] == N_SAMPLES, f"{ogg_path.name}: samples {fdata.shape[0]} != {N_SAMPLES}"
    assert stream["codec_name"] == "vorbis", f"{ogg_path.name}: codec {stream['codec_name']}"
    assert int(stream["channels"]) == 2, f"{ogg_path.name}: channels {stream['channels']}"
    assert abs(duration - DURATION_SEC) <= 0.005, f"{ogg_path.name}: duration {duration}"
    assert size_bytes < MAX_FILE_BYTES, f"{ogg_path.name}: size {size_bytes} >= {MAX_FILE_BYTES}"
    assert peak_db <= MAX_PEAK_DBFS, f"{ogg_path.name}: peak {peak_db:.2f} > {MAX_PEAK_DBFS}"

    return {
        "file": ogg_path.name,
        "duration": duration,
        "samples": fdata.shape[0],
        "size_kb": round(size_bytes / 1024.0, 1),
        "peak_dbfs": round(peak_db, 2),
        "seam_diff": round(seam_diff, 5),
        "decoded": fdata,
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    generators = [
        ("L0_breath.ogg", generate_l0_breath),
        ("L1_felt_piano.ogg", generate_l1_felt_piano),
        ("L2_warm_cello.ogg", generate_l2_warm_cello),
        ("L3_morning_strings.ogg", generate_l3_morning_strings),
    ]

    results = []
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for filename, gen_fn in generators:
            out_path = OUT_DIR / filename
            audio = gen_fn()
            encode_ogg(audio, out_path, tmp_dir)
            res = verify_ogg(out_path, tmp_dir)
            results.append(res)

        min_len = min(r["decoded"].shape[0] for r in results)
        summed = sum(r["decoded"][:min_len] for r in results)
        sum_peak_db = lin_to_db(float(np.max(np.abs(summed))))
        assert sum_peak_db <= 0.0, f"Summed stems clip: {sum_peak_db:.2f} dBFS"

        for r in results:
            print(
                f"{r['file']}: dur={r['duration']:.6f}s samples={r['samples']} "
                f"size={r['size_kb']}KB peak={r['peak_dbfs']}dBFS seam={r['seam_diff']}"
            )
        print(f"SUM(L0+L1+L2+L3) peak={sum_peak_db:.2f} dBFS (no clipping)")


if __name__ == "__main__":
    main()
