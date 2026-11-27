#!/usr/bin/env python3
"""Generate Blades' UI sounds (original, synthesised). Run once: python3 tools/make_sounds.py"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def write(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s / peak * 0.8 * 32767)) for s in samples))


def env(i, n, attack=0.005, release=None):
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    r = 1.0 - i / n if release is None else math.exp(-t / release)
    return a * r


def tone(freq, dur, release, harmonics=((1, 1.0),), sweep=0.0):
    n = int(RATE * dur)
    out = []
    phase = 0.0
    for i in range(n):
        f = freq * (1 + sweep * i / n)
        phase += 2 * math.pi * f / RATE
        s = sum(a * math.sin(phase * h) for h, a in harmonics)
        out.append(s * env(i, n, release=release))
    return out


def whoosh(dur=0.32):
    random.seed(7)
    n = int(RATE * dur)
    out, lp = [], 0.0
    for i in range(n):
        x = i / n
        cutoff = 0.02 + 0.25 * math.sin(math.pi * x)  # filter opens then closes
        lp += cutoff * (random.uniform(-1, 1) - lp)
        out.append(lp * math.sin(math.pi * x) ** 1.5)
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    return [sum(p[i] for p in parts if i < len(p)) for i in range(n)]


write("move.wav", tone(1800, 0.05, 0.012, ((1, 1.0), (2, 0.3))))
write("back.wav", tone(520, 0.08, 0.02, ((1, 1.0), (3, 0.2)), sweep=-0.2))
write("swing.wav", mix(whoosh(), [0.3 * s for s in tone(220, 0.32, 0.12, sweep=0.5)]))
write("launch.wav", mix(
    tone(523.25, 0.6, 0.25, ((1, 1.0), (2, 0.25))),
    [0.0] * int(RATE * 0.08) + tone(659.25, 0.55, 0.25, ((1, 1.0), (2, 0.25))),
    [0.0] * int(RATE * 0.16) + tone(783.99, 0.5, 0.3, ((1, 1.0), (2, 0.25))),
))
print("wrote", sorted(p.name for p in OUT.glob("*.wav")))
