# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What a sound measures like, for a maker who cannot hear it: where its energy sits, how fast it
starts, how it dies, how wide it is, how well it loops, and its picture (tools/sound.py measure)."""

from __future__ import annotations

import math
import struct
import subprocess
import zlib
from pathlib import Path

import numpy as np

from acoustic import dsp, meter
from acoustic.dsp import RATE, Buffer

BANDS = ((0, 60), (60, 120), (120, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 22050))
# "Sharper and lighter" (docs/STYLE.md, "Sound"): the least and the most of each of `sharpness`'s numbers that any
# effect may have, and what a big thing may have instead (families `big` and `boss`): it keeps some weight. What a kind
# of sound aims at within them is that table's.
SHARP: dict[str, tuple[float, float]] = {"heard_ms": (0.0, 10.0), "over2k": (12.0, 100.0), "over5k": (0.0, 20.0), "under120": (0.0, 5.0)}
SHARP_BIG: dict[str, tuple[float, float]] = {**SHARP, "over2k": (10.0, 100.0), "under120": (0.0, 25.0)}


def read(path: Path) -> Buffer:
    """An audio file as samples, decoded by ffmpeg."""
    channels = int(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", str(path)],
                                  check=True, capture_output=True, text=True).stdout.split()[0])
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ar", str(RATE), "-"], check=True,
                         capture_output=True).stdout
    x = np.frombuffer(raw, dtype="<f4").astype(np.float64)
    return x if channels == 1 else x.reshape(-1, channels)


def spectrum(x: Buffer, size: int = 8192) -> tuple[np.ndarray, np.ndarray]:
    """The mean power of the mono sum in each frequency."""
    x = x if x.ndim == 1 else np.mean(x, axis=1)
    x = np.concatenate([np.zeros(size // 2), x, np.zeros(size)])  # room before it, or the window hides its front
    frames = np.lib.stride_tricks.sliding_window_view(x, size)[::size // 2] * np.hanning(size)
    power = np.zeros(size // 2 + 1)
    for i in range(0, len(frames), 256):
        power += np.sum(np.abs(np.fft.rfft(frames[i:i + 256], axis=1)) ** 2, axis=0)
    return np.fft.rfftfreq(size, 1.0 / RATE), power


def level_curve(x: Buffer, hop: int = 44) -> np.ndarray:
    """Its level each millisecond, through a 5 ms window."""
    mono = x if x.ndim == 1 else np.sqrt(np.mean(x * x, axis=1))
    smooth = np.convolve(mono * mono, np.ones(220) / 220, mode="same")
    return np.sqrt(smooth[::hop])


def measure(x: Buffer, loop: bool = False) -> dict[str, float]:
    f, power = spectrum(x)
    total = float(np.sum(power)) or 1.0
    found: dict[str, float] = {"seconds": len(x) / RATE, "centroid": float(np.sum(f * power)) / total}
    half = np.cumsum(power) / total
    found["median"] = float(f[int(np.searchsorted(half, 0.5))])
    for low, high in BANDS:
        share = float(np.sum(power[(f >= low) & (f < high)])) / total
        found[f"{low}-{high}"] = 10.0 * math.log10(max(share, 1e-9))
    whole = meter.integrated(np.concatenate([x, x[: RATE]]) if loop else x) if len(x) > 2 * RATE else meter.momentary_max(x)
    peak = meter.true_peak(x)
    found.update({"lufs": whole, "peak": peak, "crest": peak - 10.0 * math.log10(float(np.mean(x * x)) + 1e-15),
                  "top": (meter.integrated if len(x) > 2 * RATE else meter.momentary_max)(meter.above(x, RATE, 2000.0)) - whole})
    curve = level_curve(x)
    at = int(np.argmax(curve))
    begin = np.nonzero(curve[: at + 1] > 0.1 * curve[at])[0]
    found["attack_ms"] = float(at - begin[0]) if len(begin) else 0.0
    under = np.nonzero(curve[at:] < 0.1 * curve[at])[0]
    found["fall20_ms"] = float(under[0]) if len(under) else float(len(curve) - at)
    if x.ndim == 2:
        mid, side = np.mean(x, axis=1), (x[:, 0] - x[:, 1]) / 2.0
        found["side"] = 10.0 * math.log10((float(np.mean(side ** 2)) + 1e-15) / (float(np.mean(mid ** 2)) + 1e-15))
    if loop:  # how far its first sample is from where its last ones were heading, by its level: a click over about -15
        mono = x if x.ndim == 1 else np.mean(x, axis=1)
        step = abs(float(mono[0] - 2.0 * mono[-1] + mono[-2]))
        found["seam_db"] = 20.0 * math.log10(step / math.sqrt(float(np.mean(mono ** 2)) + 1e-15) + 1e-9)
    return found


def _ear(hz: np.ndarray) -> np.ndarray:
    """How well the ear hears each frequency, as a share (the A curve, IEC 61672)."""
    f = np.maximum(hz, 1.0) ** 2
    return 1.2589 * 12194.0 ** 2 * f * f / ((f + 20.6 ** 2) * np.sqrt((f + 107.7 ** 2) * (f + 737.9 ** 2)) * (f + 12194.0 ** 2))


def not_sharp(found: dict[str, float], family: str) -> list[str]:
    """Which of `sharpness`'s numbers are outside what an effect of that family may have; none for a place's own sounds."""
    limits = {} if family == "ambience" else SHARP_BIG if family in ("big", "boss") else SHARP
    return [key for key, (least, most) in limits.items() if key in found and not least <= found[key] <= most]


def sharpness(x: Buffer, loop: bool = False) -> dict[str, float]:
    """The numbers "sharper and lighter" is held to: milliseconds until it is within 6 dB of its loudest as the ear
    hears it, the shares (%) of its energy above 2 and 5 kHz and below 120 Hz, and milliseconds until 95% of it is in.
    A loop has only the shares: it has no front."""
    x = x if x.ndim == 1 else np.mean(x, axis=1)
    # A one-shot whole: windows laid over it would count each moment by where it falls in them.
    hz, power = spectrum(x) if loop else (np.fft.rfftfreq(len(x), 1.0 / RATE), np.abs(np.fft.rfft(x)) ** 2)
    total = float(np.sum(power)) or 1.0
    shares = {"over2k": 100.0 * float(np.sum(power[hz >= 2000.0])) / total, "over5k": 100.0 * float(np.sum(power[hz >= 5000.0])) / total,
              "under120": 100.0 * float(np.sum(power[hz < 120.0])) / total}
    if loop:
        return shares
    size = dsp.fast_size(len(x) + RATE // 10)
    weighed = np.fft.irfft(np.fft.rfft(x, size) * _ear(np.fft.rfftfreq(size, 1.0 / RATE)), size)[:len(x)]
    heard = np.convolve(weighed ** 2, np.ones(220))[:len(x)]  # the 5 ms just past: never before it sounds
    energy = np.cumsum(x * x)
    return {"heard_ms": 1000.0 * float(np.argmax(heard > 0.25 * np.max(heard))) / RATE, **shares,
            "in95_ms": 1000.0 * float(np.searchsorted(energy, 0.95 * energy[-1])) / RATE}


def picture(x: Buffer, path: Path, width: int = 1200, height: int = 420) -> None:
    """Its spectrogram, 30 Hz to 16 kHz on a log scale, 80 dB from dark to light, as a PNG."""
    x = x if x.ndim == 1 else np.mean(x, axis=1)
    size = 4096
    padded = np.concatenate([np.zeros(size // 2), x, np.zeros(size)])
    starts = np.linspace(0, len(x) - 1, width).astype(int)
    window = np.hanning(size)
    f = np.geomspace(30.0, 16000.0, height)[::-1] / (RATE / size)
    image = np.empty((height, width))
    for i, s in enumerate(starts):
        image[:, i] = np.interp(f, np.arange(size // 2 + 1), np.abs(np.fft.rfft(padded[s:s + size] * window)))
    shade = np.clip((20.0 * np.log10(image / (np.max(image) or 1.0) + 1e-9) + 80.0) / 80.0, 0.0, 1.0)
    rgb = np.stack([np.clip(shade * 1.8 - 0.35, 0, 1), np.clip(shade * 1.7 - 0.85, 0, 1), np.clip(0.25 + shade * 0.9 - 0.9 * shade ** 3, 0, 1)], 2)
    for hz in (100, 1000, 2000, 10000):
        rgb[int((1 - math.log(hz / 30.0) / math.log(16000.0 / 30.0)) * (height - 1)), ::6] = 0.6
    rows = b"".join(b"\0" + row.tobytes() for row in (rgb * 255).astype(np.uint8))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b""))
