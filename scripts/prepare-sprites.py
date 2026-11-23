"""Turn effect art drawn on black into particle textures with real alpha.

Usage: python scripts/prepare-sprites.py <source>=<target>:<mode>:<grid>:<size> ...

Modes:
  cloud  dense smoke or dust: opaque shaded body, bright thin edges
  wisp   thin smoke: alpha follows brightness, colour stays light
  glow   fire, sparks, flashes: alpha follows brightness
  solid  hard objects: everything not connected to the black border is opaque
  mask   white with alpha from brightness, for overlays
Grid is the number of cells per side; each cell fades out at its border so frames never bleed.
Size is the output width; add x<height> to crop a centred band first, as in 512x128.
"""

import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def blur(values, radius):
    image = Image.fromarray(np.clip(values * 255, 0, 255).astype(np.uint8))
    return np.asarray(image.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255


def outline(light, level):
    seed = Image.fromarray(np.where(light < level, 0, 255).astype(np.uint8)).copy()
    ImageDraw.floodfill(seed, (0, 0), 128)
    return np.where(np.asarray(seed) == 128, 0.0, 1.0).astype(np.float32)


def brighten(rgb, light):
    gain = 0.96 / max(float(np.percentile(light[light > 0.1], 96)), 0.2)
    grey = rgb.mean(axis=-1, keepdims=True)
    return np.clip((rgb * 0.25 + grey * 0.75) * gain, 0, 1), np.clip(light * gain, 0, 1)


def cloud(rgb, light):
    rgb, light = brighten(rgb, light)
    inside = np.clip((blur(outline(light, 0.06), 12) - 0.6) / 0.35, 0, 1)
    body = 0.85 * (1 - inside) + light * inside
    alpha = np.clip(light / np.maximum(body, 1e-3), 0, 1)
    return rgb / np.maximum(alpha, 1e-3)[..., None], alpha


def wisp(rgb, light):
    rgb, light = brighten(rgb, light)
    alpha = np.clip(light / 0.9, 0, 1)
    return rgb / np.maximum(alpha, 1e-3)[..., None], alpha


def glow(rgb, light):
    alpha = np.clip(light * 1.15, 0, 1)
    return rgb / np.maximum(alpha, 1e-3)[..., None], alpha


def solid(rgb, light):
    alpha = np.clip((blur(outline(light, 0.05), 0.8) - 0.35) / 0.5, 0, 1)
    weight = blur(alpha, 3)
    spread = np.stack([blur(rgb[..., channel] * alpha, 3) for channel in range(3)], axis=-1)
    spread = spread / np.maximum(weight, 1e-3)[..., None]
    return np.where(alpha[..., None] > 0.98, rgb, spread), alpha


def mask(rgb, light):
    return np.ones_like(rgb), np.clip(light * 2.6, 0, 1)


MODES = {"cloud": cloud, "wisp": wisp, "glow": glow, "solid": solid, "mask": mask}


def window(size, grid):
    cell = size // grid
    ramp = np.clip(np.minimum(np.arange(cell), np.arange(cell)[::-1]) / (cell * 0.05), 0, 1)
    return np.tile(np.outer(ramp, ramp), (grid, grid)).astype(np.float32)


def convert(job):
    paths, mode, grid, size = job.split(":")
    source, target = paths.split("=")
    width, _, height = size.partition("x")
    image = Image.open(source).convert("RGB")
    if height:
        band = image.height * int(height) // int(width)
        top = (image.height - band) // 2
        image = image.crop((0, top, image.width, top + band))
    rgb = np.asarray(image, dtype=np.float32) / 255
    color, alpha = MODES[mode](rgb, rgb.max(axis=-1))
    if not height:
        alpha = alpha * window(image.width, int(grid))
    ready = np.concatenate([np.clip(color, 0, 1) * alpha[..., None], alpha[..., None]], axis=-1)
    scaled = Image.fromarray((ready * 255).astype(np.uint8), "RGBa").resize(
        (int(width), int(height or width)), Image.LANCZOS
    )
    Path(target).parent.mkdir(parents=True, exist_ok=True)
    scaled.convert("RGBA").save(target, optimize=True)
    return target


if __name__ == "__main__":
    with ThreadPoolExecutor() as pool:
        for written in pool.map(convert, sys.argv[1:]):
            print(written)
