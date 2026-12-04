#!/usr/bin/env python3
"""Procedurally generated focus sounds (our own work, released CC0 with this app).
Each is a 30 s seamless loop: the tail is cross-faded into the head.
Needs numpy and ffmpeg. Output: AnmiAqlak/Resources/Sounds/focus-*.caf (IMA4, mono, 22.05 kHz)."""
import os, subprocess, wave
import numpy as np

SR, DUR, FADE = 22050, 30, 2
rng = np.random.default_rng(20261204)
out_dir = os.path.join(os.path.dirname(__file__), "..", "AnmiAqlak", "Resources", "Sounds")
os.makedirs(out_dir, exist_ok=True)
n = SR * (DUR + FADE)

def onepole(x, a):
    y = np.empty_like(x); acc = 0.0
    for i in range(len(x)):
        acc = a * acc + (1 - a) * x[i]; y[i] = acc
    return y

def brown(n):
    b = np.cumsum(rng.standard_normal(n)); b -= onepole(b, 0.9995); return b / np.max(np.abs(b))

def pink(n):
    w = rng.standard_normal(n); f = np.fft.rfft(w); k = np.arange(len(f)); k[0] = 1
    p = np.fft.irfft(f / np.sqrt(k), n); return p / np.max(np.abs(p))

def loop(x):
    L, F = SR * DUR, SR * FADE
    head, tail = x[:F], x[L:L + F]
    ramp = np.linspace(0, 1, F)
    y = x[:L].copy(); y[:F] = tail * (1 - ramp) + head * ramp
    return y

t = np.arange(n) / SR
deep = brown(n) * 0.8
rain = pink(n) * 0.35
drops = np.zeros(n)
for pos in rng.integers(0, n - 400, 2600):
    l = int(rng.integers(60, 300)); env = np.exp(-np.linspace(0, 8, l))
    drops[pos:pos + l] += rng.standard_normal(l) * env * rng.uniform(0.05, 0.25)
rain = rain + onepole(drops, 0.3)
swell = 0.55 + 0.45 * np.sin(2 * np.pi * t / (DUR / 3))  # 3 swells per loop → seamless
waves = brown(n) * 0.6 * swell + pink(n) * 0.12 * swell ** 2

for name, sig in [("deep", deep), ("rain", rain), ("waves", waves)]:
    y = loop(sig); y = y / np.max(np.abs(y)) * 0.7
    wav = os.path.join(out_dir, f"focus-{name}.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype("<i2").tobytes())
    caf = wav.replace(".wav", ".caf")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "adpcm_ima_qt", caf], check=True)
    os.remove(wav)
    print("wrote", caf, os.path.getsize(caf))
