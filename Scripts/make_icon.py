#!/usr/bin/env python3
"""Original placeholder app icon: a small constellation (seven lit nodes joined by fine lines,
rising to the upper right) on an ink-indigo night square. No text, no plant, no flame.
Colours come from brand tokens. Output: 1024x1024 PNG, no alpha (App Store requirement)."""
import math, sys
from PIL import Image, ImageDraw, ImageFilter

S = 1024
out = sys.argv[1] if len(sys.argv) > 1 else "AppIcon.png"
SKY, SKY_HIGH, ACCENT, LINK, STAR = (0x12, 0x14, 0x1C), (0x2C, 0x34, 0x80), (0x2C, 0x34, 0x80), (0xA7, 0xAE, 0xF0), (0xF4, 0xF5, 0xF8)

img = Image.new("RGB", (S, S), SKY)
# radial glow from lower-left toward centre
glow = Image.new("RGB", (S, S), SKY)
gd = ImageDraw.Draw(glow)
for r in range(900, 0, -6):
    t = r / 900
    c = tuple(int(SKY[i] + (SKY_HIGH[i] - SKY[i]) * (1 - t) ** 1.6) for i in range(3))
    gd.ellipse((S * 0.42 - r, S * 0.58 - r, S * 0.42 + r, S * 0.58 + r), fill=c)
img = glow

# faint dust
d = ImageDraw.Draw(img)
for i in range(90):
    x = (i * 7919) % S
    y = (i * 104729 + 333) % S
    rr = 1 + (i % 3)
    d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=(60, 64, 90))

nodes = [(0.20, 0.74), (0.33, 0.62), (0.30, 0.45), (0.47, 0.50), (0.58, 0.36), (0.70, 0.42), (0.80, 0.22)]
pts = [(x * S, y * S) for x, y in nodes]
links = [(0, 1), (1, 2), (1, 3), (2, 3), (3, 4), (4, 5), (5, 6), (4, 6)]

lines = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ld = ImageDraw.Draw(lines)
for a, b in links:
    ld.line([pts[a], pts[b]], fill=LINK + (150,), width=9)
img.paste(lines, (0, 0), lines)

halo = Image.new("RGBA", (S, S), (0, 0, 0, 0))
hd = ImageDraw.Draw(halo)
sizes = [26, 30, 26, 38, 32, 30, 46]
for (x, y), r in zip(pts, sizes):
    hd.ellipse((x - r * 2.6, y - r * 2.6, x + r * 2.6, y + r * 2.6), fill=LINK + (90,))
halo = halo.filter(ImageFilter.GaussianBlur(28))
img.paste(halo, (0, 0), halo)

d = ImageDraw.Draw(img)
for (x, y), r in zip(pts, sizes):
    d.ellipse((x - r, y - r, x + r, y + r), fill=LINK)
    d.ellipse((x - r * 0.5, y - r * 0.5, x + r * 0.5, y + r * 0.5), fill=STAR)

img.save(out, "PNG")
print("wrote", out, img.size, img.mode)
