#!/usr/bin/env python3
"""Café and night ambiences for PlanetBloom (ثمراتي), mixed from CC0 (public-domain) field recordings.

Sources are listed in Scripts/audio_sources.json (Freesound page, author, licence: all CC0 1.0,
checked on each page). This script downloads the public previews into a cache, cuts the parts
we use, layers them, places one-shot events (espresso grinder, pump, steam, cup and glass
clinks; distant frogs and owls) on a circular timeline so nothing breaks at the loop point,
cross-fades the bed seam, and matches loudness to the other focus sounds.

Output: PlanetBloom/Resources/Sounds/focus-cafe.caf (80 s) and focus-night.caf (60 s),
mono 32 kHz IMA4 ADPCM in CAF. Needs numpy, scipy, ffmpeg.
Usage: python3 Scripts/make_recorded_sounds.py [--cache DIR] [--wav DIR]"""
import json, os, subprocess, sys, wave
import numpy as np
from scipy import signal

SR = 32000
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "PlanetBloom", "Resources", "Sounds")
CACHE = sys.argv[sys.argv.index("--cache") + 1] if "--cache" in sys.argv else os.path.expanduser("~/.cache/anmi-audio")
WAV_DIR = sys.argv[sys.argv.index("--wav") + 1] if "--wav" in sys.argv else None
SOURCES = {s["id"]: s for s in json.load(open(os.path.join(HERE, "audio_sources.json")))}
rng = np.random.default_rng(20261206)

def src(sid, start, end):
    """Seconds [start, end) of a source, mono float at SR."""
    s = SOURCES[sid]
    assert s["license"] == "CC0 1.0"
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, f"{sid}.mp3")
    if not os.path.exists(path):
        subprocess.run(["curl", "-sfL", "--retry", "3", "-o", path, s["preview"]], check=True)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(start), "-t", str(end - start), "-i", path,
                          "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)

def sos(kind, hz, order=4): return signal.butter(order, hz, kind, fs=SR, output="sos")
def hp(x, hz, o=4): return signal.sosfiltfilt(sos("high", hz, o), x)
def lp(x, hz, o=4): return signal.sosfiltfilt(sos("low", hz, o), x)
def bp(x, lo, hi, o=4): return signal.sosfiltfilt(sos("band", [lo, hi], o), x)
def rms_db(x): return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
def to_rms(x, db): return x * 10 ** ((db - rms_db(x)) / 20)
def to_peak(x, db): return x * 10 ** (db / 20) / (np.max(np.abs(x)) + 1e-12)
def fades(x, fin, fout):
    x = x.copy(); a, b = int(fin * SR), int(fout * SR)
    if a: x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    if b: x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x

def room(x, seconds=0.6, wet=0.2, tone=5000):
    """A small soft room: exponentially decaying, low-passed noise impulse response."""
    n = int(seconds * SR)
    ir = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n)); ir = lp(ir, tone, 2); ir /= np.sqrt(np.sum(ir ** 2))
    w = signal.fftconvolve(x, ir)[:len(x)]
    return (1 - wet) * x + wet * w * (np.sqrt(np.mean(x ** 2)) / (np.sqrt(np.mean(w ** 2)) + 1e-12))

def loop_bed(x, L, X):
    """x has L+X samples; the tail X is equal-power cross-faded into the head."""
    r = np.linspace(0, np.pi / 2, X)
    y = x[:L].copy(); y[:X] = x[:X] * np.sin(r) + x[L:L + X] * np.cos(r)
    return y

def place(dst, ev, t):
    """Add an event at t seconds on a circular timeline (wraps past the loop end)."""
    i = int(t * SR) % len(dst)
    idx = (np.arange(len(ev)) + i) % len(dst)
    np.add.at(dst, idx, ev)

def grains(sid, start, end, n, length=0.45):
    """Cut individual clinks out of a recording by high-band onset detection."""
    x = src(sid, start, end)
    h = hp(x, 2000); hop = SR // 200
    e = 20 * np.log10(np.array([np.sqrt(np.mean(h[i:i + hop] ** 2)) for i in range(0, len(h) - hop, hop)]) + 1e-9)
    base = signal.medfilt(e, 101); out = []; i = 1
    while i < len(e) and len(out) < n:
        if e[i] - base[i] > 14 and e[i] - e[i - 1] > 6:
            a = max(0, i * hop - int(0.01 * SR)); g = x[a:a + int(length * SR)].copy()
            g *= np.exp(-np.linspace(0, 5, len(g))); g[:32] *= np.linspace(0, 1, 32)
            out.append(hp(g, 300)); i += 40
        else: i += 1
    return out

def pitch(x, factor):
    return signal.resample(x, int(len(x) / factor))

# ---- loudness (ITU-R BS.1770 style, matches Scripts/make_sounds.py) ----
def lufs(y):
    k = signal.sosfilt(signal.butter(2, 38, "high", fs=SR, output="sos"), y)
    k = k + 0.585 * signal.sosfilt(signal.butter(1, 1500, "high", fs=SR, output="sos"), k)
    blk, hop = int(0.4 * SR), int(0.1 * SR)
    ms = np.array([np.mean(k[i:i + blk] ** 2) for i in range(0, len(k) - blk, hop)])
    ms = ms[-0.691 + 10 * np.log10(ms + 1e-12) > -70]
    rel = -0.691 + 10 * np.log10(np.mean(ms)) - 10
    ms = ms[(-0.691 + 10 * np.log10(ms + 1e-12)) > rel]
    return -0.691 + 10 * np.log10(np.mean(ms))

def master(y, target):
    y = y - np.mean(y); ceil = 10 ** (-2 / 20)
    for _ in range(5):
        out = np.tanh(y / ceil) * ceil
        y = y * 10 ** ((target - lufs(out)) / 20)
    out = np.tanh(y / ceil) * ceil
    tp = np.max(np.abs(signal.resample_poly(out, 4, 1)))
    if tp > 10 ** (-1.5 / 20): out *= 10 ** (-1.5 / 20) / tp
    return out

# ---------- café: a busy, friendly coffee shop ----------
def cafe():
    L, X = 80 * SR, 3 * SR
    D = (L + X) / SR
    # Two crowds at different distances so no single voice stands out (walla, not words).
    a = lp(hp(src("233281", 350, 350 + D), 90), 9000)
    b = lp(hp(src("244915", 20, 20 + D), 120), 5500)
    bed = loop_bed(to_rms(a, -26) + to_rms(b, -31), L, X)
    ev = np.zeros(L)
    # Espresso bar, a few metres away.
    bar = lambda x, db, tone=7000, wet=0.25: to_rms(room(lp(x, tone), wet=wet), db)
    place(ev, bar(fades(src("201600", 12.0, 15.6), 0.12, 0.5), -27), 6.5)            # grinder
    place(ev, bar(fades(src("624512", 17.33, 17.9), 0.0, 0.2), -31), 10.6)           # portafilter knock
    place(ev, bar(fades(src("402845", 21.0, 33.0), 1.0, 1.5), -31, 6000), 12.5)      # pump and pour
    place(ev, bar(fades(src("718196", 2.0, 11.0), 0.6, 1.4), -29), 40.0)             # steam wand
    place(ev, bar(fades(src("718196", 44.0, 45.6), 0.05, 0.4), -31), 52.5)           # wand purge
    place(ev, bar(fades(src("201600", 40.0, 42.4), 0.1, 0.4), -33, 4500, 0.35), 63.0)  # far grinder
    # Cups, spoons and glasses around the room.
    pool = grains("366205", 0, 11.5, 12) + grains("533789", 0, 10, 12) + grains("748571", 0, 20, 10)
    stir = fades(src("433539", 1.9, 3.6), 0.05, 0.3)
    times = []
    while len(times) < 22:
        t = rng.uniform(0, 80)
        if all(min(abs(t - u), 80 - abs(t - u)) > 1.2 for u in times): times.append(t)
    for t in times:
        g = pitch(pool[rng.integers(len(pool))], rng.uniform(0.94, 1.06))
        far = rng.random() < 0.5
        g = room(lp(g, 6000 if far else 11000), wet=0.35 if far else 0.15)
        place(ev, to_peak(g, rng.uniform(-24, -17) - (4 if far else 0)), t)
    for t in (27.0, 70.5):
        place(ev, to_peak(room(stir, wet=0.2), -22), t)
    return master(bed + ev, -20.0)

# ---------- night: crickets near and far, warm air, distant frogs and an owl ----------
def night():
    L, X = 60 * SR, 3 * SR
    D = (L + X) / SR
    chorus = hp(src("333221", 60, 60 + D), 300)                 # several species, steady, mid-distance
    near = bp(src("522299", 80, 80 + D), 3800, 7000)            # one closer cricket
    bed = loop_bed(to_rms(chorus, -27) + to_rms(near, -32), L, X)
    t = np.arange(L) / SR
    n = rng.standard_normal(L); f = np.fft.rfft(n); k = np.arange(len(f)); k[0] = 1
    air = lp(np.fft.irfft(f / np.sqrt(k), L), 700)
    air = to_rms(air, -41) * (0.75 + 0.25 * np.sin(2 * np.pi * t / 20))   # period divides 60 s
    ev = np.zeros(L)
    frogs = room(lp(hp(src("135561", 5, 27), 250), 2600), wet=0.4, tone=2500)
    place(ev, to_rms(fades(frogs, 5.0, 6.0), -38), 24.0)
    for sid, a, b, at, db in (("558396", 0, 3.5, 9.0, -27), ("398734", 0, 4.0, 46.0, -29)):
        owl = room(lp(hp(src(sid, a, b), 200), 2200), seconds=1.2, wet=0.45, tone=2200)
        place(ev, to_peak(fades(owl, 0.05, 0.6), db), at)
    return master(bed + air + ev, -22.0)

def write(name, y):
    pcm = (np.clip(y, -1, 1) * 32767).astype("<i2").tobytes()
    target = WAV_DIR or OUT
    os.makedirs(target, exist_ok=True)
    wav = os.path.join(target, f"{name}.wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm)
    if WAV_DIR: print("wrote", wav); return wav
    caf = os.path.join(OUT, f"{name}.caf")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "adpcm_ima_qt", caf], check=True)
    os.remove(wav)
    print("wrote", os.path.basename(caf), os.path.getsize(caf), f"{lufs(y):.1f} LUFS")
    return caf

if __name__ == "__main__":
    write("focus-cafe", cafe())
    write("focus-night", night())
