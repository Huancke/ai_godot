#!/usr/bin/env python3
"""Generate 8-bit style sound effects as Godot-friendly raw PCM WAV, then also output .import files.
The raw PCM approach is needed because Godot console mode doesn't auto-import new assets."""
import struct
import math
import os
import hashlib

OUT_DIR = r"E:\godot正式练习资源\ai-test-1-chrome离线小恐龙\assets\sounds"
os.makedirs(OUT_DIR, exist_ok=True)

SAMPLE_RATE = 44100

def gen_samples(duration_sec: float, sample_func) -> list[float]:
    num = int(SAMPLE_RATE * duration_sec)
    return [sample_func(i / SAMPLE_RATE) for i in range(num)]

def sqr(phase: float) -> float:
    return 1.0 if phase % 1.0 < 0.5 else -1.0

def tri(phase: float) -> float:
    p = phase % 1.0
    return 4.0 * abs(p - 0.5) - 1.0

def adsr(t: float, attack: float, decay: float, sustain: float, release: float, duration: float) -> float:
    if t < attack:
        return t / attack
    elif t < attack + decay:
        return 1.0 - (1.0 - sustain) * ((t - attack) / decay)
    elif t < duration - release:
        return sustain
    elif t < duration:
        return sustain * (1.0 - (t - (duration - release)) / release)
    return 0.0

import random
random.seed(42)

def gen_jump():
    dur = 0.15
    def f(t):
        freq = 250 + 600 * (t / dur) ** 0.6
        env = adsr(t, 0.002, 0.03, 0.4, 0.08, dur)
        return (tri(t * freq) * 0.7 + sqr(t * freq) * 0.3) * env * 0.5
    return gen_samples(dur, f)

def gen_score():
    dur = 0.12
    def f(t):
        if t < 0.06:
            env = adsr(t, 0.001, 0.02, 0.3, 0.04, 0.06)
            return sqr(t * 800) * env * 0.4
        else:
            env = adsr(t - 0.06, 0.001, 0.02, 0.3, 0.04, 0.06)
            return sqr(t * 1200) * env * 0.4
    return gen_samples(dur, f)

def gen_death():
    dur = 0.45
    def f(t):
        freq = max(150 - 100 * (t / dur), 30)
        env = adsr(t, 0.003, 0.05, 0.7, 0.35, dur)
        n = random.uniform(-1, 1)
        return (sqr(t * freq) * 0.6 + n * 0.4) * env * 0.6
    return gen_samples(dur, f)

def gen_milestone():
    dur = 0.18
    def f(t):
        if t < 0.06:
            freq, env = 600, adsr(t, 0.001, 0.015, 0.3, 0.03, 0.06)
        elif t < 0.12:
            freq, env = 900, adsr(t - 0.06, 0.001, 0.015, 0.3, 0.03, 0.06)
        else:
            freq, env = 1350, adsr(t - 0.12, 0.001, 0.015, 0.3, 0.03, 0.06)
        return (tri(t * freq) * 0.8 + sqr(t * freq * 2) * 0.2) * env * 0.4
    return gen_samples(dur, f)

def write_wav(path, samples):
    num = len(samples)
    # WAV header
    data = b""
    for s in samples:
        data += struct.pack("<h", max(-32767, min(32767, int(s * 32767))))
    with open(path, "wb") as f:
        f.write(b"RIFF")
        f.write(struct.pack("<I", 36 + len(data)))
        f.write(b"WAVE")
        f.write(b"fmt ")
        f.write(struct.pack("<I", 16))  # fmt chunk size
        f.write(struct.pack("<H", 1))   # PCM
        f.write(struct.pack("<H", 1))   # mono
        f.write(struct.pack("<I", SAMPLE_RATE))
        f.write(struct.pack("<I", SAMPLE_RATE * 2))  # byte rate
        f.write(struct.pack("<H", 2))   # block align
        f.write(struct.pack("<H", 16))  # bits per sample
        f.write(b"data")
        f.write(struct.pack("<I", len(data)))
        f.write(data)

sounds = {
    "jump.wav": gen_jump,
    "score.wav": gen_score,
    "death.wav": gen_death,
    "milestone.wav": gen_milestone,
}

# Remove old .import files
for f in os.listdir(OUT_DIR):
    if f.endswith(".import"):
        os.remove(os.path.join(OUT_DIR, f))

print("Generating WAV files...")
for name, gen in sounds.items():
    path = os.path.join(OUT_DIR, name)
    samples = gen()
    write_wav(path, samples)
    size_kb = os.path.getsize(path) / 1024
    dur = len(samples) / SAMPLE_RATE
    print(f"  [OK] {name} ({dur:.3f}s, {size_kb:.1f} KB)")

print("Done!")
