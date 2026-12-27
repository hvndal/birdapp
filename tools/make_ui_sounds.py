#!/usr/bin/env python3
"""Make the app's interface sounds: taps, tabs, flips, chimes. Not animal voices.

Every sample is computed here from sine waves and noise, so nothing needs a licence or a credit.
Writes App/Resources/Audio/ui_<name>.wav (16-bit mono). Standard library only.

    python3 tools/make_ui_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "App" / "Resources" / "Audio"
RATE = 22050


def tone(freq, length, level=0.5, decay=18.0, bend=0.0, wood=0.25):
    """A soft struck note: a sine with a faster-fading overtone, like a small marimba."""
    out, phase = [], 0.0
    for i in range(int(RATE * length)):
        t = i / RATE
        phase += 2 * math.pi * freq * (1 + bend * t / length) / RATE
        env = min(1.0, t / 0.004) * math.exp(-decay * t)
        out.append(level * env * (math.sin(phase) + wood * math.exp(-40 * t) * math.sin(3.9 * phase)))
    return out


def swish(length, level, start, end, seed):
    """Filtered noise that rises or falls: a page turning, or a flight past."""
    rng, out, low = random.Random(seed), [], 0.0
    for i in range(int(RATE * length)):
        x = i / (RATE * length)
        cut = start + (end - start) * x
        low += min(1.0, 2 * math.pi * cut / RATE) * (rng.uniform(-1, 1) - low)
        out.append(level * math.sin(math.pi * x) ** 2 * low)
    return out


def mix(*parts):
    """Lays (delay in seconds, samples) pairs over each other."""
    total = max(int(d * RATE) + len(s) for d, s in parts)
    out = [0.0] * total
    for delay, samples in parts:
        for i, v in enumerate(samples):
            out[int(delay * RATE) + i] += v
    return out


SOUNDS = {
    "tap": mix((0, tone(620, 0.07, 0.30, 70))),
    "tab": mix((0, tone(660, 0.09, 0.26, 45)), (0.035, tone(990, 0.10, 0.22, 45))),
    "flip": mix((0, swish(0.16, 0.55, 700, 3200, 1)), (0.11, tone(520, 0.08, 0.18, 55))),
    "collect": mix((0, tone(523, 0.35, 0.34, 9)), (0.09, tone(659, 0.35, 0.34, 9)),
                   (0.18, tone(784, 0.35, 0.34, 9)), (0.28, tone(1047, 0.55, 0.36, 6))),
    "right": mix((0, tone(784, 0.16, 0.34, 20)), (0.10, tone(1175, 0.28, 0.34, 12))),
    "wrong": mix((0, tone(392, 0.16, 0.30, 20, wood=0.1)), (0.11, tone(330, 0.26, 0.28, 12, wood=0.1))),
    "remove": mix((0, tone(520, 0.14, 0.30, 24, bend=-0.45))),
    "undo": mix((0, tone(380, 0.14, 0.30, 24, bend=0.6))),
    "travel": mix((0, swish(0.7, 0.75, 250, 1800, 2))),
    "drop": mix((0, tone(240, 0.11, 0.45, 40))),
}


def write(name, samples):
    with wave.open(str(OUT / f"ui_{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-0.95, min(0.95, v)) * 32767)) for v in samples))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, samples in SOUNDS.items():
        write(name, samples)
        peak = max(abs(v) for v in samples)
        print(f"ui_{name}.wav  {len(samples) / RATE:.2f} s  peak {peak:.2f}")


if __name__ == "__main__":
    main()
