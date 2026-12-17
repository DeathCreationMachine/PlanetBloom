#!/usr/bin/env python3
"""App icon v3: a bright clay planet with a blossoming tree on a violet-to-pink sky with sparkles.
The artwork (Scripts/art/icon-source.jpg) is original, made for this app with an image tool;
no logos, text or third-party art. This script only prepares it for the asset catalog:
square crop, 1024x1024, sRGB, no alpha, square corners (iOS applies the mask)."""
import sys
from PIL import Image, ImageOps

src = sys.argv[1] if len(sys.argv) > 1 else "Scripts/art/icon-source.jpg"
out = sys.argv[2] if len(sys.argv) > 2 else "PlanetBloom/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

img = Image.open(src).convert("RGB")
img = ImageOps.fit(img, (1024, 1024), Image.LANCZOS, centering=(0.5, 0.5))
img.save(out, "PNG", optimize=True)
print(out, img.size, img.mode)
