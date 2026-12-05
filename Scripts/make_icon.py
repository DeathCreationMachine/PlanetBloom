#!/usr/bin/env python3
"""Original app icon v2: flat, friendly, one bold motif on a soft light gradient.
Motif: a big four-point spark with two smaller sparks rising from it, joined by thick rounded
links, i.e. a constellation that is growing. Ink-indigo on cool paper (brand tokens).
Output: 1024x1024 sRGB PNG, no alpha, square corners (iOS applies the mask)."""
import math, sys
from PIL import Image, ImageDraw

S, SS = 1024, 4
W = S * SS
out = sys.argv[1] if len(sys.argv) > 1 else "AppIcon.png"
TOP, BOT = (0xF7, 0xF8, 0xFC), (0xD9, 0xDE, 0xF4)
INK, SOFT = (0x2C, 0x34, 0x80), (0x8A, 0x93, 0xE0)

img = Image.new("RGB", (W, W))
px = ImageDraw.Draw(img)
for y in range(W):
    t = y / (W - 1)
    px.line([(0, y), (W, y)], fill=tuple(round(TOP[i] + (BOT[i] - TOP[i]) * t) for i in range(3)))

def spark(cx, cy, r, k=3.0, n=360):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        c, s = math.cos(t), math.sin(t)
        pts.append((cx + r * math.copysign(abs(c) ** k, c), cy + r * math.copysign(abs(s) ** k, s)))
    return pts

big = (0.37 * W, 0.64 * W, 0.27 * W)
mid = (0.70 * W, 0.39 * W, 0.12 * W)
small = (0.79 * W, 0.20 * W, 0.07 * W)

d = ImageDraw.Draw(img)
def link(a, b, width, color):
    d.line([a[:2], b[:2]], fill=color, width=int(width))
    for p in (a, b):
        d.ellipse((p[0] - width / 2, p[1] - width / 2, p[0] + width / 2, p[1] + width / 2), fill=color)

link(big, mid, 0.02 * W, SOFT)
link(mid, small, 0.02 * W, SOFT)
d.polygon(spark(*small), fill=SOFT)
d.polygon(spark(*mid), fill=INK)
d.polygon(spark(*big), fill=INK)
# a small light dot in the heart of the big spark: the "mind" lit up
r = 0.035 * W
d.ellipse((big[0] - r, big[1] - r, big[0] + r, big[1] + r), fill=(0xF7, 0xF8, 0xFC))

img = img.resize((S, S), Image.LANCZOS).convert("RGB")
img.save(out, "PNG", icc_profile=None)
print("wrote", out, img.size, img.mode)
