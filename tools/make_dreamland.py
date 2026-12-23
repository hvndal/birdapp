#!/usr/bin/env python3
"""Synthesize the ten made-up Dreamland creature voices and their catalog entries.

Every sample is computed here from sine waves, noise and filters. No recordings or
sample libraries are used. The results are dedicated to the public domain (CC0).

Writes:
    App/Resources/Audio/dreamland_<slug>.m4a   mono AAC
    App/Resources/dreamland.json               catalog entries (catalog.json schema)

Needs numpy and ffmpeg. Each creature has a fixed random seed, so the same numpy and
ffmpeg versions produce the same files.

Usage:
    python3 tools/make_dreamland.py                  # all creatures + json
    python3 tools/make_dreamland.py mossdragon ...   # only these audio files + json
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "App" / "Resources" / "Audio"
JSON_OUT = ROOT / "App" / "Resources" / "dreamland.json"

SR = 44100
TAU = 2 * np.pi
PEAK_DBFS = -1.5          # target sample peak of the synthesized signal
CEILING_DBFS = -0.8       # the decoded AAC must not exceed this
BITRATE = "96k"


# --------------------------------------------------------------------------- basics

def seconds(dur):
    """Time axis for a segment of `dur` seconds."""
    return np.arange(int(round(dur * SR))) / SR


def curve(t, *points):
    """Piecewise linear envelope through (time, value) points."""
    xs, ys = zip(*points)
    return np.interp(t, xs, ys)


def phase_of(freq):
    """Running phase for a time-varying frequency in Hz."""
    return TAU * np.cumsum(freq) / SR


def adsr(n, attack=0.01, release=0.05):
    """Flat envelope with raised-cosine attack and release."""
    env = np.ones(n)
    a = min(n, max(1, int(attack * SR)))
    r = min(n, max(1, int(release * SR)))
    env[:a] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    env[-r:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    return env


def place(buf, sound, start, gain=1.0):
    """Mix `sound` into `buf` starting at `start` seconds (clipped to the buffer)."""
    i = int(round(start * SR))
    if i >= len(buf):
        return
    end = min(len(buf), i + len(sound))
    buf[i:end] += gain * sound[: end - i]


def unit(x):
    """Scale to a peak of 1."""
    peak = np.max(np.abs(x))
    return x / peak if peak > 0 else x


# --------------------------------------------------------------------------- filters

def spectral_filter(x, lo=None, hi=None, width=0.25):
    """Zero-phase band filter with smooth edges, applied in the frequency domain."""
    pad = 2048
    n = 1
    while n < len(x) + 2 * pad:
        n *= 2
    spec = np.fft.rfft(np.pad(x, (pad, n - len(x) - pad)))
    f = np.fft.rfftfreq(n, 1 / SR)
    gain = np.ones_like(f)
    octaves = np.log2(np.maximum(f, 1.0))
    if lo:
        gain *= 0.5 + 0.5 * np.tanh((octaves - np.log2(lo)) / width * 2)
    if hi:
        gain *= 0.5 - 0.5 * np.tanh((octaves - np.log2(hi)) / width * 2)
    return np.fft.irfft(spec * gain, n)[pad: pad + len(x)]


def noise(rng, dur, lo=None, hi=None):
    """Band-limited white noise, peak 1."""
    return unit(spectral_filter(rng.standard_normal(int(round(dur * SR))), lo, hi))


def sweep_bandpass(x, centre, q):
    """Resonant band-pass whose centre frequency follows the array `centre`."""
    g = np.tan(np.pi * np.clip(centre, 20, SR * 0.45) / SR)
    k = 1.0 / q
    a1 = 1.0 / (1.0 + g * (g + k))
    a2 = g * a1
    a3 = g * a2
    out = np.empty(len(x))
    s1 = s2 = 0.0
    for i, (v0, c1, c2, c3) in enumerate(zip(x.tolist(), a1.tolist(), a2.tolist(), a3.tolist())):
        v3 = v0 - s2
        v1 = c1 * s1 + c2 * v3
        v2 = s2 + c2 * s1 + c3 * v3
        s1 = 2 * v1 - s1
        s2 = 2 * v2 - s2
        out[i] = v1 * k
    return out


def reverb(x, rng, decay=1.0, mix=0.2, bright=5000, predelay=0.012):
    """Convolve with a decaying noise tail. Output is as long as the input."""
    n_ir = int(decay * SR)
    ir = rng.standard_normal(n_ir) * np.exp(-6.9 * np.arange(n_ir) / n_ir)
    ir = spectral_filter(ir, 120, bright, width=0.8)
    ir[: int(predelay * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    n = 1
    while n < len(x) + n_ir:
        n *= 2
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[: len(x)]
    return (1 - mix) * x + mix * wet


# --------------------------------------------------------------------------- voices

def voiced(f0, formants, tilt=1.0, floor=0.04, top=9000):
    """Additive "animal throat": harmonics of f0 shaped by moving formants.

    `formants` is a list of (centre Hz, bandwidth Hz, gain); each value may be a
    scalar or an array as long as f0.
    """
    f0 = np.asarray(f0, dtype=float)
    phase = phase_of(f0)
    out = np.zeros(len(f0))
    for k in range(1, int(top / max(f0.min(), 40.0)) + 1):
        fk = k * f0
        audible = np.clip((top - fk) / (0.15 * top), 0, 1)
        if not audible.any():
            break
        shape = floor
        for centre, bandwidth, gain in formants:
            shape = shape + gain / (1 + ((fk - centre) / (bandwidth / 2)) ** 2)
        out += audible * shape * k ** -tilt * np.sin(k * phase)
    return out


def fm(freq, ratio, index):
    """Two-operator FM. `freq` and `index` are arrays of equal length."""
    carrier = phase_of(freq)
    return np.sin(carrier + index * np.sin(ratio * carrier))


def bell(freq, dur, ratio=3.53, index=2.2, decay=0.5):
    """Struck glass/bell note."""
    t = seconds(dur)
    env = np.exp(-t / decay)
    f = np.full(len(t), float(freq))
    tone = fm(f, ratio, index * np.exp(-t / (decay * 0.35)))
    shimmer = 0.35 * np.sin(TAU * freq * 2.01 * t) * np.exp(-t / (decay * 0.5))
    return (tone + shimmer) * env * adsr(len(t), 0.003, 0.05)


def bubble(freq, dur=0.11, rise=1.6):
    """A single water bubble: a decaying sine whose pitch climbs."""
    t = seconds(dur)
    f = freq * (1 + rise * t / dur)
    ph = phase_of(f)
    return (np.sin(ph) + 0.18 * np.sin(2 * ph)) * np.exp(-t / (dur * 0.3)) * adsr(len(t), 0.004, 0.01)


def knock(rng, modes, dur=0.12, click=0.5):
    """Modal impact (stone, gear tooth): a few damped partials plus a noise click."""
    t = seconds(dur)
    out = np.zeros(len(t))
    for freq, tau, gain in modes:
        f = freq * rng.uniform(0.96, 1.04)
        out += gain * np.sin(TAU * f * t + rng.uniform(0, TAU)) * np.exp(-t / tau)
    out += click * noise(rng, dur, 1200, 9000) * np.exp(-t / 0.0025)
    return out * adsr(len(t), 0.001, 0.02)


# --------------------------------------------------------------------------- creatures

def moss_dragon(rng):
    """A palm-sized dragon: purr, a small roar that cracks, a smoke huff, purr again."""
    buf = np.zeros(int(6.4 * SR))

    def purr(dur, rate, pitch, loud):
        t = seconds(dur)
        n = len(t)
        breath = np.sin(np.pi * t / dur) ** 0.6
        f0 = pitch * (1 + 0.06 * np.sin(np.pi * t / dur))
        throat = voiced(f0, [(310, 180, 1.0), (820, 320, 0.55), (2100, 700, 0.12)], tilt=0.7)
        flutter = rate * (1 + 0.05 * np.sin(TAU * 1.3 * t))
        pulses = (0.5 + 0.5 * np.cos(phase_of(flutter))) ** 3
        air = noise(rng, dur, 250, 1800)[:n] * 0.16
        return unit(throat) * pulses * breath * loud + air * pulses * breath * loud

    place(buf, purr(1.05, 25, 92, 0.7), 0.05)
    place(buf, purr(1.15, 29, 104, 0.85), 1.10)

    # the tiny roar, with a voice crack near the top
    dur = 1.65
    t = seconds(dur)
    f0 = curve(t, (0, 165), (0.25, 260), (0.75, 395), (0.95, 385), (1.0, 640), (1.12, 590), (1.17, 360), (dur, 190))
    f0 = f0 * (1 + 0.025 * spectral_filter(rng.standard_normal(len(t)), 8, 40) * 4)
    f1 = curve(t, (0, 420), (0.6, 980), (1.2, 850), (dur, 430))
    f2 = curve(t, (0, 1100), (0.6, 1750), (1.2, 1600), (dur, 1050))
    roar = unit(voiced(f0, [(f1, 220, 1.0), (f2, 320, 0.7), (3200, 600, 0.3)], tilt=0.6))
    rough = 1 - curve(t, (0, 0.55), (0.9, 0.45), (1.0, 0.1), (1.2, 0.5), (dur, 0.7)) * (0.5 + 0.5 * np.sin(phase_of(f0 / 3.0)))
    hiss = sweep_bandpass(rng.standard_normal(len(t)), f1 * 1.8, 1.4)
    env = curve(t, (0, 0), (0.12, 0.55), (0.6, 1.0), (1.25, 0.8), (dur, 0))
    place(buf, (roar * rough + 0.28 * unit(hiss)) * env, 2.35)

    # a huff of smoke
    t = seconds(0.42)
    huff = sweep_bandpass(rng.standard_normal(len(t)), curve(t, (0, 2600), (0.42, 700)), 1.1)
    place(buf, unit(huff) * curve(t, (0, 0), (0.02, 1), (0.14, 0.35), (0.42, 0)), 4.15, 0.5)

    place(buf, purr(1.1, 23, 88, 0.55), 4.55)

    # a contented little "mrrp?"
    t = seconds(0.3)
    f0 = curve(t, (0, 290), (0.18, 430), (0.3, 540))
    chirp = unit(voiced(f0, [(700, 250, 1.0), (1700, 400, 0.5)], tilt=0.9))
    chirp *= (1 - 0.6 * (0.5 + 0.5 * np.cos(TAU * 30 * t)) * curve(t, (0, 1), (0.15, 0)))
    place(buf, chirp * adsr(len(t), 0.03, 0.08), 5.6, 0.6)

    return reverb(buf, rng, decay=0.7, mix=0.12, bright=4000)


def glimmer_wisp(rng):
    """A floating spark that talks in glass chimes and sheds sparkle dust."""
    buf = np.zeros(int(6.0 * SR))
    note = {"A5": 880.0, "B5": 987.8, "C#6": 1108.7, "E6": 1318.5, "F#6": 1480.0,
            "A6": 1760.0, "B6": 1975.5, "C#7": 2217.5, "E7": 2637.0}

    for i, name in enumerate(["A5", "C#6", "E6", "A6"]):
        place(buf, bell(note[name], 1.6, decay=0.55), 0.10 + 0.19 * i, 0.75)
    # a question ...
    for when, name in [(1.35, "F#6"), (1.58, "E6"), (1.80, "B6")]:
        place(buf, bell(note[name], 1.4, decay=0.40), when, 0.65)
    # ... and a giggling answer
    for i, name in enumerate(["C#7", "A6", "C#7", "A6", "E7"]):
        place(buf, bell(note[name], 0.6, ratio=2.0, index=1.2, decay=0.09), 2.75 + 0.095 * i, 0.5)

    # sparkle dust
    scale = [note[n] * 2 for n in ("A5", "B5", "C#6", "E6", "F#6", "A6")]
    for when in np.sort(rng.uniform(3.25, 4.6, 26)):
        place(buf, bell(rng.choice(scale), 0.35, ratio=1.41, index=0.8, decay=0.06), when,
              rng.uniform(0.08, 0.24))

    # rising glide and a last soft chime
    t = seconds(0.8)
    f = curve(t, (0, 700), (0.8, 2640))
    glide = fm(f * (1 + 0.02 * np.sin(TAU * 11 * t)), 2.0, np.full(len(t), 0.6))
    place(buf, glide * np.sin(np.pi * t / 0.8) ** 2, 3.9, 0.22)
    for name, gain in (("A5", 0.55), ("E6", 0.4), ("C#7", 0.25)):
        place(buf, bell(note[name], 1.4, decay=0.6), 4.65, gain)

    # faint breathing halo
    t = seconds(6.0)
    halo = np.sin(TAU * 440 * t) + 0.6 * np.sin(TAU * 663 * t)
    buf += 0.035 * halo * (0.6 + 0.4 * np.sin(TAU * 5.3 * t)) * curve(t, (0, 0), (1.0, 1), (4.5, 1), (6.0, 0))

    return reverb(buf, rng, decay=1.6, mix=0.3, bright=11000, predelay=0.02)


def cloud_whale(rng):
    """A whale that swims through the sky: three long, slow phrases."""
    buf = np.zeros(int(7.9 * SR))

    def phrase(dur, pitch_points, f1_points, f2_points, vib=0.0, vib_rate=4.5):
        t = seconds(dur)
        f0 = curve(t, *pitch_points)
        f0 = f0 * (1 + vib * np.sin(TAU * vib_rate * t) * np.clip((t - 0.4) / 0.6, 0, 1))
        f1 = curve(t, *f1_points)
        f2 = curve(t, *f2_points)
        song = voiced(f0, [(f1, 140, 1.0), (f2, 220, 0.6), (2600, 500, 0.1)], tilt=0.9, top=5000)
        env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
        return unit(song) * env

    place(buf, phrase(2.3, [(0, 118), (0.9, 196), (1.6, 188), (2.3, 147)],
                      [(0, 320), (1.0, 620), (2.3, 380)], [(0, 700), (1.0, 1100), (2.3, 800)],
                      vib=0.008), 0.05, 0.85)
    place(buf, phrase(2.1, [(0, 262), (0.5, 392), (1.3, 440), (2.1, 349)],
                      [(0, 420), (1.0, 780), (2.1, 500)], [(0, 900), (1.0, 1350), (2.1, 950)],
                      vib=0.022), 2.05, 0.8)
    place(buf, phrase(2.5, [(0, 131), (0.8, 98), (1.5, 104), (2.0, 247), (2.5, 330)],
                      [(0, 300), (1.5, 340), (2.5, 700)], [(0, 620), (1.5, 700), (2.5, 1500)],
                      vib=0.012, vib_rate=6.0), 4.1, 0.95)

    # high wind around the singer
    t = seconds(7.9)
    wind = sweep_bandpass(rng.standard_normal(len(t)), 900 + 500 * np.sin(TAU * 0.16 * t), 0.9)
    buf += 0.035 * unit(wind) * curve(t, (0, 0), (1.5, 1), (6.4, 1), (7.9, 0))

    return reverb(buf, rng, decay=2.8, mix=0.42, bright=3500, predelay=0.05)


def lantern_moth(rng):
    """Soft fat wingbeats, a warm glow hum and four rising blinks of light."""
    dur = 5.4
    t = seconds(dur)
    n = len(t)

    rate = curve(t, (0, 17), (0.8, 24), (1.6, 19), (2.4, 30), (3.0, 16), (4.0, 27), (dur, 15))
    cycle = (phase_of(rate) / TAU) % 1.0
    down = np.exp(-((cycle - 0.18) / 0.07) ** 2)          # down-stroke
    up = 0.5 * np.exp(-((cycle - 0.62) / 0.11) ** 2)      # softer up-stroke
    near = curve(t, (0, 0), (0.25, 0.55), (0.9, 1.0), (1.5, 0.3), (1.75, 0.0), (2.1, 0.85),
                 (2.9, 0.65), (3.25, 0.1), (3.55, 0.9), (4.6, 0.55), (dur, 0))
    thump = noise(rng, dur, 110, 520)
    rustle = noise(rng, dur, 1400, 4800)
    wings = (thump * down + 0.55 * rustle * (down * 0.6 + up)) * near

    glow = np.sin(TAU * 587.3 * t) + 0.5 * np.sin(TAU * 880.0 * t) + 0.2 * np.sin(TAU * 1174.7 * t + 1.0)
    glow *= (0.65 + 0.35 * np.sin(TAU * 2.6 * t)) * curve(t, (0, 0), (0.7, 1), (4.6, 1), (dur, 0))

    buf = wings + 0.075 * glow
    for when, base in ((1.55, 1047), (1.82, 1319), (3.18, 1175), (4.55, 1568)):
        bt = seconds(0.22)
        f = base * (1 + 0.5 * (bt / 0.22) ** 2)
        blink = fm(f, 1.5, curve(bt, (0, 1.8), (0.22, 0.2))) * curve(bt, (0, 0), (0.03, 1), (0.22, 0))
        place(buf, blink, when, 0.36)
        place(buf, bell(base * 2, 0.5, ratio=2.76, index=0.7, decay=0.12), when + 0.16, 0.16)

    return reverb(buf[:n], rng, decay=0.6, mix=0.13, bright=7000)


def bubble_newt(rng):
    """Talks in bubbles: blip rhythms, a gulpy croak and a burp of tiny ones."""
    buf = np.zeros(int(5.4 * SR))

    # "bloop bloop BLIP"
    for start in (0.15, 1.95):
        place(buf, bubble(300, 0.20, 1.1), start, 0.8)
        place(buf, bubble(360, 0.20, 1.2), start + 0.27, 0.8)
        place(buf, bubble(820, 0.14, 2.0), start + 0.58, 1.0)

    # gulpy croak
    t = seconds(0.55)
    f0 = curve(t, (0, 150), (0.2, 115), (0.45, 130), (0.55, 230))
    f1 = curve(t, (0, 350), (0.3, 900), (0.55, 300))
    croak = unit(voiced(f0, [(f1, 160, 1.0), (f1 * 2.4, 300, 0.45)], tilt=0.6, top=5000))
    gargle = 0.55 + 0.45 * np.sin(TAU * 21 * t)
    place(buf, croak * gargle * adsr(len(t), 0.03, 0.08), 1.05, 0.75)

    # stream of tiny bubbles, climbing
    when = 2.85
    step = 0
    while when < 3.85:
        place(buf, bubble(rng.uniform(550, 750) + 65 * step, rng.uniform(0.05, 0.09), 1.5), when,
              rng.uniform(0.3, 0.65))
        when += rng.uniform(0.05, 0.085)
        step += 1

    place(buf, bubble(180, 0.32, 2.4), 4.05, 1.0)            # one big "blorp"
    place(buf, bubble(1250, 0.09, 1.8), 4.55, 0.55)          # "pip"
    place(buf, bubble(1600, 0.09, 1.8), 4.72, 0.45)

    water = noise(rng, 5.4, 500, 2500)
    wob = 0.5 + 0.5 * noise(rng, 5.4, None, 7)
    buf += 0.018 * water * wob[: len(buf)] * adsr(len(buf), 0.4, 0.6)

    return reverb(buf, rng, decay=0.55, mix=0.16, bright=5000)


def pebble_pup(rng):
    """A puppy made of river stones: clatters, gravel pants and two small arfs."""
    buf = np.zeros(int(5.2 * SR))
    stone = [(1150, 0.016, 1.0), (2380, 0.011, 0.7), (3900, 0.006, 0.45), (610, 0.022, 0.6)]

    def clack(when, size=1.0, gain=1.0):
        modes = [(f * size, tau / size ** 0.5, g) for f, tau, g in stone]
        place(buf, knock(rng, modes, 0.14, click=0.45), when, gain)

    # shakes itself awake: clatter that speeds up
    when, gap = 0.08, 0.19
    while when < 1.15:
        clack(when, rng.uniform(0.7, 1.5), rng.uniform(0.3, 0.6))
        when += gap * rng.uniform(0.8, 1.2)
        gap *= 0.83

    def arf(when, high, gain):
        t = seconds(0.24)
        f0 = curve(t, (0, high * 0.7), (0.06, high), (0.24, high * 0.55))
        f1 = curve(t, (0, 500), (0.07, 900), (0.24, 520))
        f2 = curve(t, (0, 1100), (0.07, 1600), (0.24, 1000))
        yip = unit(voiced(f0, [(f1, 200, 1.0), (f2, 280, 0.65), (3000, 600, 0.2)], tilt=0.8))
        grit = noise(rng, 0.24, 700, 3500)[: len(t)]
        place(buf, (yip + 0.22 * grit) * curve(t, (0, 0), (0.025, 1), (0.14, 0.7), (0.24, 0)), when, gain)
        clack(when - 0.04, 0.65, 0.35)

    arf(1.45, 430, 0.95)
    arf(1.85, 520, 1.0)

    # happy gravel panting with a paw-step per breath
    for i in range(5):
        t = seconds(0.2)
        pant = noise(rng, 0.2, 380, 2600)[: len(t)]
        grain = 0.4 + 0.6 * (0.5 + 0.5 * np.sin(TAU * 62 * t)) ** 2
        place(buf, pant * grain * np.sin(np.pi * t / 0.2) ** 1.5, 2.45 + 0.27 * i, 0.34)
        clack(2.45 + 0.27 * i + 0.2, rng.uniform(1.3, 1.8), 0.22)

    arf(3.95, 640, 0.9)
    for when, size, gain in ((4.35, 0.55, 0.8), (4.50, 0.9, 0.45), (4.59, 1.2, 0.3), (4.65, 1.6, 0.2)):
        clack(when, size, gain)

    return reverb(buf, rng, decay=0.5, mix=0.11, bright=7000, predelay=0.008)


def thistle_imp(rng):
    """A hedge gremlin: quick made-up chatter, a descending giggle and a raspberry."""
    buf = np.zeros(int(5.0 * SR))
    vowels = {"a": (850, 1450), "i": (380, 2500), "e": (520, 2100), "o": (520, 950), "u": (400, 850)}

    def syllable(when, dur, p0, p1, vowel, gain=1.0, consonant=True):
        t = seconds(dur)
        f0 = curve(t, (0, p0), (dur * 0.5, (p0 + p1) / 2 * 1.12), (dur, p1))
        f1, f2 = vowels[vowel]
        glide1 = curve(t, (0, f1 * 0.7), (dur * 0.35, f1), (dur, f1 * 0.9))
        glide2 = curve(t, (0, f2 * 1.25), (dur * 0.35, f2), (dur, f2))
        tone = unit(voiced(f0, [(glide1, 170, 1.0), (glide2, 260, 0.9), (3500, 500, 0.35)], tilt=0.5))
        place(buf, tone * adsr(len(t), 0.012, 0.035), when, gain)
        if consonant:
            lo = rng.uniform(2200, 4200)
            tick = noise(rng, 0.028, lo, lo * 1.8)
            place(buf, tick * np.hanning(len(tick)), when - 0.022, 0.3 * gain)

    # chatter in two sentences
    when = 0.12
    for sentence, base in ((7, 470), (6, 560)):
        for i in range(sentence):
            dur = rng.uniform(0.085, 0.16)
            p0 = base * rng.uniform(0.82, 1.3)
            syllable(when, dur, p0, p0 * rng.uniform(0.82, 1.22), str(rng.choice(list(vowels))),
                     rng.uniform(0.7, 1.0))
            when += dur + rng.uniform(0.012, 0.05)
        when += 0.28

    # hee-hee-hee-hee
    for i in range(6):
        syllable(2.72 + 0.155 * i, 0.095, 850 - 60 * i, 740 - 60 * i, "i", 0.95 - 0.07 * i)

    # raspberry
    t = seconds(0.45)
    rate = curve(t, (0, 38), (0.45, 24))
    flap = (0.5 + 0.5 * np.cos(phase_of(rate))) ** 4
    buzz = unit(voiced(curve(t, (0, 190), (0.45, 140)), [(600, 500, 0.8), (1800, 900, 0.6)], tilt=0.5))
    wet = noise(rng, 0.45, 600, 4500)[: len(t)]
    place(buf, (buzz + 0.5 * wet) * flap * adsr(len(t), 0.02, 0.1), 3.95, 0.8)

    syllable(4.52, 0.17, 520, 980, "e", 0.75)

    return reverb(buf, rng, decay=0.45, mix=0.12, bright=8000, predelay=0.008)


def frost_kit(rng):
    """A snow-spirit cub: icicle tinkles, two yips and a small howl with mountain echo."""
    dur = 6.6
    buf = np.zeros(int(dur * SR))

    def tinkle(start, count, span, gain):
        for when in np.sort(rng.uniform(start, start + span, count)):
            place(buf, bell(rng.uniform(4800, 8200), 0.25, ratio=2.76, index=0.5, decay=0.045), when,
                  gain * rng.uniform(0.4, 1.0))

    voice = np.zeros(len(buf))

    def yip(when, peak, gain):
        t = seconds(0.17)
        f = curve(t, (0, peak * 0.55), (0.055, peak), (0.17, peak * 0.72))
        tone = fm(f, 2.0, curve(t, (0, 0.9), (0.17, 0.3))) + 0.25 * np.sin(phase_of(f * 3))
        breath = sweep_bandpass(rng.standard_normal(len(t)), f * 2.0, 2.5)
        place(voice, (tone + 0.35 * unit(breath)) * curve(t, (0, 0), (0.015, 1), (0.1, 0.65), (0.17, 0)),
              when, gain)

    yip(0.75, 1250, 0.85)
    yip(1.05, 1480, 0.95)

    t = seconds(2.1)
    f0 = curve(t, (0, 520), (0.22, 700), (0.55, 1020), (1.3, 960), (2.1, 610))
    f0 = f0 * (1 + 0.018 * np.sin(TAU * 6.2 * t) * np.clip((t - 0.7) / 0.5, 0, 1))
    howl = unit(voiced(f0, [(curve(t, (0, 600), (0.55, 1150), (2.1, 700)), 300, 1.0),
                            (2300, 500, 0.25)], tilt=1.5, top=8000))
    breath = sweep_bandpass(rng.standard_normal(len(t)), f0 * 2.0, 6)
    env = curve(t, (0, 0), (0.12, 0.6), (0.6, 1.0), (1.4, 0.8), (2.1, 0))
    place(voice, (howl + 0.18 * unit(breath)) * env, 2.0, 0.9)

    yip(4.95, 1650, 0.6)

    # echoes off the snowfield
    buf += voice
    for delay, gain, cutoff in ((0.43, 0.26, 3000), (0.86, 0.11, 1800)):
        place(buf, spectral_filter(voice, 300, cutoff), delay, gain)

    tinkle(0.05, 9, 0.6, 0.24)
    tinkle(1.35, 6, 0.5, 0.18)
    tinkle(4.2, 8, 0.6, 0.2)
    tinkle(5.35, 12, 0.7, 0.22)

    tt = seconds(dur)
    wind = sweep_bandpass(rng.standard_normal(len(tt)),
                          1500 + 700 * np.sin(TAU * 0.37 * tt) + 250 * np.sin(TAU * 1.1 * tt), 2.2)
    buf += 0.085 * unit(wind) * curve(tt, (0, 0), (0.6, 1.0), (1.8, 0.5), (4.4, 0.55), (5.3, 0.9), (dur, 0))

    return reverb(buf, rng, decay=1.3, mix=0.2, bright=9000, predelay=0.03)


def teapot_snail(rng):
    """Squeaks along, comes to the boil, whistles, sighs and goes plop."""
    buf = np.zeros(int(6.8 * SR))

    # slow squelchy slide with two rubbery squeaks
    t = seconds(1.3)
    centre = 420 + 260 * np.sin(TAU * 1.6 * t - 1.0)
    slide = sweep_bandpass(rng.standard_normal(len(t)), centre, 5)
    place(buf, unit(slide) * (0.5 + 0.5 * np.sin(TAU * 1.6 * t - 1.0)) ** 2 * adsr(len(t), 0.1, 0.2), 0.05, 0.55)
    for when, a, b in ((0.42, 620, 1050), (1.02, 700, 1180)):
        st = seconds(0.2)
        f = curve(st, (0, a), (0.2, b)) * (1 + 0.03 * np.sin(TAU * 34 * st))
        place(buf, fm(f, 1.0, np.full(len(st), 1.3)) * np.sin(np.pi * st / 0.2), when, 0.35)

    # water coming to the boil
    when = 1.35
    while when < 2.95:
        heat = (when - 1.35) / 1.6
        place(buf, bubble(rng.uniform(170, 330) * (1 + 0.8 * heat), rng.uniform(0.05, 0.1), 1.2), when,
              rng.uniform(0.25, 0.5) * (0.5 + heat))
        when += rng.uniform(0.03, 0.11) * (1.3 - 0.8 * heat)

    # the whistle
    dur = 2.35
    t = seconds(dur)
    f = curve(t, (0, 780), (0.55, 1760), (1.0, 2090), (2.0, 2120), (dur, 1900))
    warble = curve(t, (0, 0.004), (1.1, 0.008), (1.6, 0.03), (dur, 0.045))
    f = f * (1 + warble * np.sin(TAU * 7.5 * t))
    ph = phase_of(f)
    whistle = np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.07 * np.sin(3 * ph)
    steam = sweep_bandpass(rng.standard_normal(len(t)), f, 9)
    env = curve(t, (0, 0), (0.35, 0.5), (0.9, 1.0), (2.05, 0.9), (dur, 0))
    place(buf, (whistle + 0.45 * unit(steam)) * env, 2.5, 0.3)

    # a relieved sigh and a plop
    st = seconds(0.75)
    f = curve(st, (0, 1350), (0.75, 430))
    sigh = np.sin(phase_of(f)) + 0.5 * unit(sweep_bandpass(rng.standard_normal(len(st)), f * 1.5, 2.0))
    place(buf, sigh * curve(st, (0, 0), (0.08, 1), (0.75, 0)), 5.05, 0.42)
    place(buf, bubble(240, 0.26, 2.6), 6.05, 0.95)
    place(buf, bubble(900, 0.08, 1.5), 6.3, 0.3)

    return reverb(buf, rng, decay=0.7, mix=0.14, bright=6000)


def clockwork_cricket(rng):
    """Winds itself up, chirps in brassy pulses, boings a spring and runs down."""
    buf = np.zeros(int(6.2 * SR))
    gear = [(2100, 0.008, 1.0), (3350, 0.006, 0.6), (5200, 0.004, 0.4)]

    def tick(when, pitch=1.0, gain=0.4):
        modes = [(f * pitch, tau, g) for f, tau, g in gear]
        place(buf, knock(rng, modes, 0.05, click=0.6), when, gain)

    # wind-up ratchet
    when, gap = 0.08, 0.13
    pitch = 0.6
    while when < 1.3:
        tick(when, pitch, 0.45)
        when += gap
        gap = max(0.055, gap * 0.93)
        pitch *= 1.038

    def chirp(when, carrier, gain):
        for i in range(4):
            t = seconds(0.042)
            f = np.full(len(t), float(carrier))
            pulse = fm(f, 0.5, np.full(len(t), 1.1)) + 0.3 * np.sin(TAU * carrier * 1.34 * t)
            place(buf, pulse * np.hanning(len(t)), when + 0.052 * i, gain)

    for i, carrier in enumerate((3950, 3950, 4450, 3950, 3950, 4950)):
        chirp(1.55 + 0.42 * i, carrier, 0.6)
    for i in range(12):                                   # tick-tock underneath
        tick(1.46 + 0.21 * i, 0.55 if i % 2 else 0.42, 0.3)

    # the spring goes boing
    t = seconds(0.95)
    wob = np.sin(phase_of(curve(t, (0, 17), (0.95, 9)))) * np.exp(-t / 0.35)
    f = curve(t, (0, 260), (0.95, 330)) * (1 + 0.38 * wob)
    boing = fm(f, 2.41, 2.2 * np.exp(-t / 0.3) + 0.2)
    place(buf, boing * np.exp(-t / 0.33) * adsr(len(t), 0.004, 0.08), 4.1, 0.75)

    # running down
    when, gap = 5.0, 0.1
    pitch = 0.9
    for i in range(6):
        tick(when, pitch, 0.42 - 0.04 * i)
        when += gap
        gap *= 1.33
        pitch *= 0.9

    return reverb(buf, rng, decay=0.4, mix=0.09, bright=9000, predelay=0.006)


# slug, English name, synth, seed, soft-limiter drive, timeOfDay, lat, lon
CREATURES = [
    ("mossdragon", "Moss Dragon", moss_dragon, 1101, 1.4, "day", -39.42, -130.85),
    ("glimmerwisp", "Glimmer Wisp", glimmer_wisp, 1102, 1.2, "night", -39.18, -129.60),
    ("cloudwhale", "Cloud Whale", cloud_whale, 1103, 1.2, "dawn", -41.35, -131.70),
    ("lanternmoth", "Lantern Moth", lantern_moth, 1104, 2.0, "night", -39.96, -129.05),
    ("bubblenewt", "Bubble Newt", bubble_newt, 1105, 1.5, "dawn", -40.64, -130.42),
    ("pebblepup", "Pebble Pup", pebble_pup, 1106, 2.2, "day", -40.22, -131.18),
    ("thistleimp", "Thistle Imp", thistle_imp, 1107, 1.3, "day", -39.71, -130.14),
    ("frostkit", "Frost Kit", frost_kit, 1108, 1.4, "night", -38.85, -130.33),
    ("teapotsnail", "Teapot Snail", teapot_snail, 1109, 1.3, "dawn", -40.55, -129.38),
    ("clockcricket", "Clockwork Cricket", clockwork_cricket, 1110, 1.6, "night", -40.93, -129.92),
]


# --------------------------------------------------------------------------- output

def master(x, drive):
    """Remove rumble, soften stray peaks, fade the edges and peak-normalise."""
    x = spectral_filter(x, lo=45, width=0.5)
    x = unit(x)
    x = np.tanh(drive * x) / np.tanh(drive)
    x = x * adsr(len(x), 0.008, 0.12)
    return unit(x) * 10 ** (PEAK_DBFS / 20)


def ffmpeg(args, data):
    return subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", *args],
                          input=data, capture_output=True, check=True).stdout


def encode(x, path):
    """Write mono AAC, lowering the gain if the decoded file would exceed the ceiling."""
    gain = 1.0
    for _ in range(6):
        subprocess.run(
            ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
             "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "pipe:0",
             "-c:a", "aac", "-b:a", BITRATE, "-map_metadata", "-1",
             "-fflags", "+bitexact", "-flags:a", "+bitexact", "-movflags", "+faststart", str(path)],
            input=(x * gain).astype("<f4").tobytes(), check=True)
        decoded = np.frombuffer(
            ffmpeg(["-i", str(path), "-f", "f32le", "-ac", "1", "pipe:1"], None), dtype="<f4")
        peak = 20 * np.log10(max(float(np.max(np.abs(decoded))), 1e-9))
        if peak <= CEILING_DBFS:
            return decoded, peak
        gain *= 10 ** ((PEAK_DBFS - peak) / 20)
    raise RuntimeError(f"{path.name}: decoded peak stays above {CEILING_DBFS} dBFS")


def catalog_entry(slug, name, time_of_day, lat, lon):
    return {
        "id": f"dream-{slug}",
        "taxonId": None,
        "name": name,
        "scientificName": None,
        "category": "fantasy",
        "continent": "dreamland",
        "country": None,
        "lat": lat,
        "lon": lon,
        "timeOfDay": time_of_day,
        "tier": "free",
        "audioURL": f"bundle:dreamland_{slug}.m4a",
        "license": "CC0",
        "author": "WildEar",
        "sourceURL": "https://github.com/hvndal/birdapp/blob/main/tools/make_dreamland.py",
        "licenseURL": "https://creativecommons.org/publicdomain/zero/1.0/",
        "originalTitle": None,
        "photo": None,
    }


def main(argv):
    wanted = set(argv)
    unknown = wanted - {c[0] for c in CREATURES}
    if unknown:
        sys.exit(f"unknown creature: {', '.join(sorted(unknown))}")
    AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    for slug, _name, synth, seed, drive, *_ in CREATURES:
        if wanted and slug not in wanted:
            continue
        samples = master(synth(np.random.default_rng(seed)), drive)
        path = AUDIO_DIR / f"dreamland_{slug}.m4a"
        decoded, peak = encode(samples, path)
        rms = 20 * np.log10(np.sqrt(np.mean(decoded.astype(float) ** 2)))
        print(f"{path.name:32s} {len(decoded) / SR:5.2f} s  peak {peak:6.2f} dBFS  "
              f"rms {rms:6.1f} dBFS  {path.stat().st_size / 1024:5.0f} KB")
    sounds = [catalog_entry(slug, name, tod, lat, lon)
              for slug, name, _s, _seed, _d, tod, lat, lon in CREATURES]
    # Translated names are added by hand after generation, so carry them over.
    if JSON_OUT.exists():
        kept = {e["id"]: e["names"] for e in json.loads(JSON_OUT.read_text(encoding="utf-8"))["sounds"] if "names" in e}
        for entry in sounds:
            if entry["id"] in kept:
                entry["names"] = kept[entry["id"]]
    JSON_OUT.write_text(json.dumps({"version": 2, "sounds": sounds}, indent=1, ensure_ascii=False) + "\n",
                        encoding="utf-8")
    print(f"{JSON_OUT.relative_to(ROOT)}: {len(sounds)} entries")


if __name__ == "__main__":
    main(sys.argv[1:])
