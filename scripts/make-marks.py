"""Draw the mark atlas that code tints: a 2 x 2 sheet of Hole, Blot, Slash and Exit.

Usage: python scripts/make-marks.py
Writes assets/images/Goo/Marks.png. Brightness is how much of the tint shows (dark core, bright rim),
alpha is coverage (soft halo); every cell fades to nothing at its border so cells never bleed.
"""

from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets" / "images" / "Goo"


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def wobble(angle, seed, strength):
    rng = np.random.default_rng(seed)
    total = np.zeros_like(angle)
    for wave in range(2, 9):
        total += np.sin(angle * wave + rng.uniform(0, 6.283)) * rng.uniform(0.3, 1.0) / wave
    return 1 + strength * total


def grid(width, height):
    y, x = np.mgrid[0:height, 0:width].astype(np.float32)
    return (x + 0.5) / width * 2 - 1, (y + 0.5) / height * 2 - 1


def cell(light, alpha):
    return np.dstack([np.clip(light, 0, 1)] * 3 + [np.clip(alpha, 0, 1)])


def hole(seed, ragged):
    x, y = grid(CELL, CELL)
    angle = np.arctan2(y, x)
    radius = np.sqrt(x * x + y * y) / wobble(angle, seed, ragged)
    core = smooth(0.05, 0.3, radius)
    rim = smooth(0.24, 0.44, radius)
    light = 0.05 + 0.1 * core + 0.85 * rim
    solid = 1 - smooth(0.4, 0.5, radius)
    halo = 0.5 * (1 - smooth(0.42, 0.94, radius)) ** 1.5
    return cell(light, np.maximum(solid, halo))


def slash():
    x, y = grid(CELL, CELL)
    taper = np.clip(1 - np.abs(y / 0.94) ** 2.2, 0, 1) * 0.3
    across = np.abs(x) / np.maximum(taper, 1e-3)
    core = smooth(0.04, 0.2, across)
    rim = smooth(0.16, 0.4, across)
    light = 0.05 + 0.1 * core + 0.85 * rim
    solid = 1 - smooth(0.36, 0.5, across)
    halo = 0.45 * (1 - smooth(0.4, 0.98, across)) ** 1.4
    ends = 1 - smooth(0.86, 0.94, np.abs(y))
    return cell(light, np.maximum(solid, halo) * ends)


def blot():
    x, y = grid(CELL, CELL)
    angle = np.arctan2(y, x)
    radius = np.sqrt(x * x + y * y) / wobble(angle, 37, 0.16)
    return cell(np.ones_like(radius), 0.85 * (1 - smooth(0.15, 0.92, radius)) ** 1.3)


CELL = 256
OUT.mkdir(parents=True, exist_ok=True)
sheet = np.zeros((CELL * 2, CELL * 2, 4), dtype=np.float32)
sheet[:CELL, :CELL] = hole(11, 0.07)
sheet[:CELL, CELL:] = blot()
sheet[CELL:, :CELL] = slash()
sheet[CELL:, CELL:] = hole(53, 0.2)
Image.fromarray((sheet * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "Marks.png", optimize=True)
print("wrote", OUT / "Marks.png")
