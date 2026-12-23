#!/usr/bin/env python3
"""Cut a horizontal pixel-art sprite sheet into aligned frames for hellfire-fetch.

Usage: logo/make-frames.py [SHEET] [--frames 4] [--height 128] [--out logo/frames]

Writes logo/frames/frameN.ppm: every frame aligned to the first and cropped to one
shared box. hellfire-fetch scales them at runtime to match fastfetch's height.
Needs Pillow (python3-pillow), only for regenerating; the frames are committed.
"""
import argparse
import os

from PIL import Image, ImageChops, ImageStat

here = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
ap.add_argument("sheet", nargs="?", default=os.path.join(here, "sprite-sheet.jpeg"))
ap.add_argument("--frames", type=int, default=4)
ap.add_argument("--height", type=int, default=128, help="stored frame height in pixels")
ap.add_argument("--out", default=os.path.join(here, "frames"))
ap.add_argument("--bg-threshold", type=int, default=34,
                help="max distance from the sheet background that counts as transparent")
a = ap.parse_args()

sheet = Image.open(a.sheet).convert("RGB")
fw = sheet.width // a.frames
cells = [sheet.crop((i * fw, 0, (i + 1) * fw, sheet.height)) for i in range(a.frames)]
bg = sheet.getpixel((5, 5))


def mask(im):
    """Grayscale image: bright where the pixel differs from the background."""
    diff = ImageChops.difference(im, Image.new("RGB", im.size, bg)).convert("L")
    return diff.point(lambda v: 255 if v > a.bg_threshold else 0)


# AI sprite sheets drift a few pixels between frames: align every frame to the first
# by brute-force searching the shift that best matches the stone/hat silhouette.
small = 4
ref = mask(cells[0]).reduce(small)
shifts = [(0, 0)]
for cell in cells[1:]:
    m = mask(cell).reduce(small)
    best = None
    for dy in range(-12, 13):
        for dx in range(-12, 13):
            moved = ImageChops.offset(m, dx, dy)
            score = ImageStat.Stat(ImageChops.difference(ref, moved)).sum[0]
            if best is None or score < best[0]:
                best = (score, dx * small, dy * small)
    shifts.append(best[1:])
cells = [ImageChops.offset(c, dx, dy) for c, (dx, dy) in zip(cells, shifts)]

# One crop box covering the content of every (aligned) frame, so the frames line up.
boxes = [mask(c).getbbox() for c in cells]
pad = 8
box = (max(min(b[0] for b in boxes) - pad, 0), max(min(b[1] for b in boxes) - pad, 0),
       min(max(b[2] for b in boxes) + pad, fw), min(max(b[3] for b in boxes) + pad, sheet.height))
h_px = a.height
w_px = round((box[2] - box[0]) * h_px / (box[3] - box[1]))

# Stored as plain binary PPM so hellfire-fetch can scale them with only the stdlib.
os.makedirs(a.out, exist_ok=True)
for old in os.listdir(a.out):
    os.remove(os.path.join(a.out, old))
for n, cell in enumerate(cells):
    im = cell.crop(box).resize((w_px, h_px), Image.Resampling.BOX)
    with open(os.path.join(a.out, f"frame{n}.ppm"), "wb") as f:
        f.write(b"P6 %d %d 255\n" % (w_px, h_px) + im.tobytes())
print(f"{a.frames} frames, {w_px}x{h_px}px, shifts {shifts} -> {a.out}")
