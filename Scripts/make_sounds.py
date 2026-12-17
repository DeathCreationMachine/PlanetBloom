#!/usr/bin/env python3
"""Procedurally generated focus ambiences and UI sounds for PlanetBloom (ثمراتي).

Everything here is synthesised from random noise and sine waves by this script: no recordings,
no samples, no third-party audio. Released CC0 together with the app (see brand/audio-licenses.md).
The café and night ambiences are the exception: they are mixed from CC0 field recordings by
Scripts/make_recorded_sounds.py (cafe() and night() below are the old synthetic versions, unused).

Ambiences: 30 s seamless loops (the 2 s tail is cross-faded into the head), mono 22.05 kHz,
IMA4 ADPCM in CAF (gapless looping with AVAudioPlayer, ~350 KB each).
UI sounds: short one-shots, same format.
Needs numpy, scipy and ffmpeg.  Usage: python3 Scripts/make_sounds.py [--wav DIR]"""
import os, subprocess, sys, wave
import numpy as np
from scipy import signal

SR, DUR, FADE = 22050, 30, 2
N = SR * (DUR + FADE)
rng = np.random.default_rng(20261206)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "PlanetBloom", "Resources", "Sounds")
WAV_DIR = sys.argv[sys.argv.index("--wav") + 1] if "--wav" in sys.argv else None
t = np.arange(N) / SR

def norm(x): return x / (np.max(np.abs(x)) + 1e-9)
def lp(x, hz, order=2): return signal.sosfilt(signal.butter(order, hz, "low", fs=SR, output="sos"), x)
def hp(x, hz, order=2): return signal.sosfilt(signal.butter(order, hz, "high", fs=SR, output="sos"), x)
def bp(x, lo, hi, order=2): return signal.sosfilt(signal.butter(order, [lo, hi], "band", fs=SR, output="sos"), x)
def white(n=N): return rng.standard_normal(n)
def pink(n=N):
    f = np.fft.rfft(white(n)); k = np.arange(len(f)); k[0] = 1
    return norm(np.fft.irfft(f / np.sqrt(k), n))
def brown(n=N):
    b = np.cumsum(white(n)); b = hp(b, 20, 1); return norm(b)
def lfo(period, phase=0.0):  # periods divide DUR so the loop stays seamless
    return 0.5 + 0.5 * np.sin(2 * np.pi * t / period + phase)
def env_exp(l, k): return np.exp(-np.linspace(0, k, l))
def place(dst, src, pos):
    end = min(len(dst), pos + len(src)); dst[pos:end] += src[:end - pos]

def loop(x):
    L, F = SR * DUR, SR * FADE
    ramp = np.sin(np.linspace(0, np.pi / 2, F)) ** 2
    y = x[:L].copy(); y[:F] = x[L:L + F] * (1 - ramp) + x[:F] * ramp
    return y

def lufs(y):
    """Integrated loudness, ITU-R BS.1770 style: K-weighting (approximated at 22.05 kHz) + gating."""
    k = hp(y, 38, 2); k = k + 0.585 * hp(k, 1500, 1)  # ~+4 dB high shelf
    blk, hop = int(0.4 * SR), int(0.1 * SR)
    ms = np.array([np.mean(k[i:i + blk] ** 2) for i in range(0, len(k) - blk, hop)])
    ld = -0.691 + 10 * np.log10(ms + 1e-12)
    ms = ms[ld > -70]
    rel = -0.691 + 10 * np.log10(np.mean(ms)) - 10
    ms = ms[(-0.691 + 10 * np.log10(ms + 1e-12)) > rel]
    return -0.691 + 10 * np.log10(np.mean(ms))

def master(y, target=-20.0, peak_db=-2.0):
    """Match loudness to `target` LUFS (mobile beds sit a little under -18) under a soft -2 dBFS ceiling."""
    y = y - np.mean(y)
    ceil = 10 ** (peak_db / 20)
    out = y
    for _ in range(4):
        out = np.tanh(y / ceil) * ceil
        y = y * 10 ** ((target - lufs(out)) / 20)
    out = np.tanh(y / ceil) * ceil
    tp = np.max(np.abs(signal.resample_poly(out, 4, 1)))  # true peak (4x oversampled)
    if tp > 10 ** (-1.5 / 20):
        out = out * 10 ** (-1.5 / 20) / tp
    return out

# ---------- ambiences ----------
def rain():
    bed = bp(pink(), 400, 7000) * 0.5
    drops = np.zeros(N)
    for pos in rng.integers(0, N - 400, 5200):
        l = int(rng.integers(40, 220))
        place(drops, white(l) * env_exp(l, 9) * rng.uniform(0.05, 0.4) ** 1.5, pos)
    drops = hp(drops, 1800)
    roof = lp(brown(), 300) * 0.25
    return bed + drops * 1.4 + roof

def waves():
    swell = lfo(10, -np.pi / 2)  # 3 waves per loop
    body = lp(brown(), 500) * (0.25 + 0.75 * swell)
    foam = bp(white(), 1200, 6000) * (swell ** 3) * 0.35
    hiss = lp(pink(), 2500) * 0.12
    return body + foam + hiss

def deep():  # brown noise, warm and low
    return lp(brown(), 900)

def white_noise():  # softened white noise (gentle top end)
    return lp(white(), 8000, 1)

def wind():
    gust = 0.25 + 0.75 * (0.5 * lfo(15) + 0.3 * lfo(7.5, 1.3) + 0.2 * lfo(5, 2.1))
    base = pink()
    # sweep a band slowly between ~250 and ~900 Hz by mixing three bands with moving weights
    lo, mid, hi = bp(base, 150, 400), bp(base, 350, 900), bp(base, 800, 2200)
    w1, w2 = lfo(10), lfo(6, 0.7)
    whistle = lo * (1 - w1) + mid * w1 * 0.9 + hi * w2 * 0.35
    return whistle * gust + lp(brown(), 200) * 0.3

def chirp(f0, f1, ms, amp, harm=0.15):
    l = int(SR * ms / 1000); tt = np.arange(l) / SR
    f = np.linspace(f0, f1, l); ph = 2 * np.pi * np.cumsum(f) / SR
    e = np.sin(np.linspace(0, np.pi, l)) ** 2
    return amp * e * (np.sin(ph) + harm * np.sin(2 * ph))

def birds():
    bed = lp(pink(), 1500) * 0.10 + bp(white(), 2000, 6000) * 0.012  # leaves and air
    song = np.zeros(N)
    s = 0
    while s < N - SR:
        kind = rng.integers(0, 4); a = rng.uniform(0.15, 0.45)
        pos = s
        if kind == 0:   # rising whistle
            place(song, chirp(2200, 3600, rng.uniform(120, 220), a), pos)
        elif kind == 1:  # trill
            base = rng.uniform(3000, 4200)
            for k in range(int(rng.integers(4, 8))):
                place(song, chirp(base, base * 0.85, 45, a * 0.8), pos + k * int(SR * 0.065))
        elif kind == 2:  # two-note "tee-oo"
            place(song, chirp(3400, 3300, 160, a), pos)
            place(song, chirp(2600, 2300, 200, a * 0.85), pos + int(SR * 0.2))
        else:  # quick warble
            for k in range(3):
                place(song, chirp(2800 + 400 * (k % 2), 3500 - 300 * (k % 2), 70, a * 0.7), pos + k * int(SR * 0.09))
        s += int(SR * rng.uniform(0.6, 2.4))
    # distance: soften the song a little and add a faint echo
    song = lp(song, 6000)
    echo = np.zeros(N); d = int(SR * 0.11); echo[d:] = song[:-d] * 0.25
    return bed + song + echo

def fire():
    roar = lp(brown(), 350) * (0.8 + 0.2 * lfo(6)) * 0.6
    hiss = bp(pink(), 1500, 5000) * 0.05
    crack = np.zeros(N)
    for pos in rng.integers(0, N - 600, 900):
        l = int(rng.integers(20, 160))
        amp = rng.pareto(2.5) * 0.12
        place(crack, white(l) * env_exp(l, 7) * min(amp, 1.0), pos)
    for pos in rng.integers(0, N - 2000, 22):  # a few soft pops
        l = int(SR * 0.04)
        place(crack, lp(white(l), 1200) * env_exp(l, 5) * rng.uniform(0.6, 1.2), pos)
    return roar + hiss + lp(hp(crack, 900), 7000)

def cafe():
    room = lp(pink(), 1800) * 0.25
    murmur = np.zeros(N)
    for v in range(9):  # unintelligible voices: band-passed noise shaped into syllables
        syl = np.zeros(N); s = int(rng.integers(0, SR))
        while s < N:
            if rng.random() < 0.18:
                s += int(SR * rng.uniform(0.4, 1.6)); continue  # pause between phrases
            l = int(SR * rng.uniform(0.12, 0.26))
            place(syl, np.sin(np.linspace(0, np.pi, l)) ** 1.5 * rng.uniform(0.4, 1.0), s)
            s += l + int(SR * rng.uniform(0.0, 0.06))
        f = rng.uniform(250, 600)
        voice = bp(white(), f, f * rng.uniform(2.2, 3.5)) * syl
        murmur += voice * rng.uniform(0.3, 1.0)
    murmur = lp(murmur, 2200)  # far away, so no words come through
    clinks = np.zeros(N)
    for pos in rng.integers(0, N - SR, 9):
        l = int(SR * 0.35); tt = np.arange(l) / SR; f = rng.uniform(2200, 3400)
        c = sum(np.sin(2 * np.pi * f * r * tt) / (i + 1) for i, r in enumerate([1, 2.32, 4.25]))
        place(clinks, c * env_exp(l, 14) * rng.uniform(0.05, 0.12), pos)
    return room + murmur * 0.9 + clinks

def night():
    bed = lp(pink(), 900) * 0.25
    crick = np.zeros(N)
    for carrier, every, offset, amp in [(4600, 0.75, 0.0, 0.25), (4200, 1.0, 0.37, 0.18), (5000, 1.25, 0.6, 0.12)]:
        k = offset
        while k < DUR + FADE - 0.2:
            for p in range(3):
                l = int(SR * 0.018); tt = np.arange(l) / SR
                pulse = np.sin(2 * np.pi * carrier * tt) * np.sin(np.linspace(0, np.pi, l)) ** 2
                place(crick, pulse * amp, int((k + p * 0.032) * SR))
            k += every
    return bed + crick

def sleepy():
    """Soft sleepy breathing with a tiny gentle snore on the in-breath: 5 s cycles (6 per loop)."""
    period = 5.0
    ph = (t % period) / period
    inhale = np.where(ph < 0.38, np.sin(np.pi * ph / 0.38) ** 2, 0.0)
    exhale = np.where((ph >= 0.42) & (ph < 0.9), np.sin(np.pi * (ph - 0.42) / 0.48) ** 2, 0.0)
    breath_in = bp(white(), 500, 1800) * inhale * 0.45
    breath_out = lp(white(), 900) * exhale * 0.55
    # the "snore": a soft low buzz (~85 Hz pulse train, heavily low-passed) riding the in-breath
    buzz = signal.sawtooth(2 * np.pi * 85 * t + 0.4 * np.sin(2 * np.pi * 0.7 * t))
    snore = lp(lp(buzz, 380), 380) * (inhale ** 1.6) * 0.5
    room = lp(brown(), 400) * 0.12
    return breath_in + breath_out + snore + room

# ---------- one-shots ----------
def sfx(length):
    return np.zeros(int(SR * length))

def sfx_plant():  # soft "plip" + a little earthy thump
    y = sfx(0.45); l = int(SR * 0.16); tt = np.arange(l) / SR
    f = np.linspace(720, 320, l); tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(l, 6)
    place(y, tone * 0.8, 0)
    th = lp(white(int(SR * 0.12)), 400) * env_exp(int(SR * 0.12), 6) * 0.6
    place(y, th, int(SR * 0.02))
    return y

def sfx_coin():
    y = sfx(0.5)
    for i, f in enumerate([1318.5, 1760.0]):
        l = int(SR * 0.32); tt = np.arange(l) / SR
        place(y, (np.sin(2 * np.pi * f * tt) + 0.2 * np.sin(4 * np.pi * f * tt)) * env_exp(l, 9) * 0.6, int(SR * 0.075 * i))
    return y

def sfx_chime():
    y = sfx(1.8)
    for start, f in [(0.0, 880.0), (0.14, 1174.7), (0.28, 1318.5)]:
        l = int(SR * 1.4); tt = np.arange(l) / SR
        bell = sum(np.sin(2 * np.pi * f * r * tt) * a for r, a in [(1, 1), (2.0, 0.4), (2.76, 0.25), (5.4, 0.1)])
        place(y, bell * env_exp(l, 6) * 0.35, int(SR * start))
    return y

def write(name, y):
    pcm = (y * 32767).astype("<i2").tobytes()
    target = WAV_DIR or OUT
    os.makedirs(target, exist_ok=True)
    wav = os.path.join(target, f"{name}.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm)
    if WAV_DIR: return wav
    caf = os.path.join(OUT, f"{name}.caf")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "adpcm_ima_qt", caf], check=True)
    os.remove(wav)
    print("wrote", os.path.basename(caf), os.path.getsize(caf))
    return caf

if __name__ == "__main__":
    ambiences = {"rain": rain, "waves": waves, "deep": deep, "white": white_noise, "wind": wind,
                 "birds": birds, "fire": fire, "sleepy": sleepy}
    # focus-cafe and focus-night are mixed from CC0 recordings by Scripts/make_recorded_sounds.py.
    levels = {"white": -23.0, "sleepy": -23.0, "deep": -21.0}
    for name, fn in ambiences.items():
        write(f"focus-{name}", master(loop(fn()), target=levels.get(name, -20.0)))
    for name, fn in {"plant": sfx_plant, "coin": sfx_coin, "chime": sfx_chime}.items():
        y = fn(); y = y / (np.max(np.abs(y)) + 1e-9) * 0.6
        write(f"sfx-{name}", y)
