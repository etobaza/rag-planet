from pathlib import Path

import bpy
import numpy as np


NAME = "CrusherPressAlbedo"
COLORS = (
    ("Ochre", (189, 137, 42)),
    ("Graphite", (61, 63, 65)),
    ("Steel", (135, 137, 134)),
    ("Deck", (80, 81, 78)),
    ("Hazard", (59, 61, 61)),
    ("Panel", (185, 133, 39)),
    ("Shoe", (61, 63, 65)),
)


def uv(mesh, key, height, span=46.4, center=(0, 0)):
    index = next(i for i, (name, _) in enumerate(COLORS) if name == key)
    layer = mesh.loops.layers.uv.verify()
    mesh.normal_update()
    low, high = height
    for face in mesh.faces:
        nx, ny, nz = face.normal
        for loop in face.loops:
            x, y, z = loop.vert.co
            if abs(ny) > .65 and key == "Deck":
                s, t = .5 + x / span, .5 + z / span
            elif key == "Hazard":
                if abs(nz) >= abs(nx) and nz <= 0:
                    s = .5 + x / 37
                elif abs(nx) > abs(nz) and nx > 0:
                    s = .5 + z / 36
                elif abs(nz) >= abs(nx):
                    s = .5 - x / 37
                else:
                    s = .5 - z / 36
                t = (y - low) / (high - low)
            elif key in {"Panel", "Shoe"}:
                across = z - center[1] if abs(nx) > abs(nz) else x - center[0]
                s = .5 + across / span
                t = (y - low) / (high - low) if abs(ny) < .7 else .50
            else:
                s = .5 + (z if abs(nx) > abs(nz) else x) / span
                t = (y - low) / (high - low)
            loop[layer].uv = (
                .016 + .968 * min(1, max(0, s)),
                (index + .07 + .86 * min(1, max(0, t))) / len(COLORS),
            )
    return mesh


def atlas():
    existing = bpy.data.images.get(NAME)
    if existing is not None:
        return existing
    size = 512
    pixels = np.ones((size, size, 4), dtype=np.float32)
    for index, (name, base) in enumerate(COLORS):
        start, stop = round(index * size / len(COLORS)), round((index + 1) * size / len(COLORS))
        u, v = np.meshgrid(
            np.clip(((np.arange(size) + .5) / size - .016) / .968, 0, 1),
            np.clip(((np.arange(start, stop) + .5) * len(COLORS) / size - index - .07) / .86, 0, 1),
        )
        patina = .020 * np.sin(103 * u + 79 * v) * np.cos(136 * u - 86 * v)
        patina += .013 * np.cos(239 * u + 128 * v) + .016 * np.sin(22 * u + 13 * v)
        fade = .88 + .15 * v + patina
        if name == "Hazard":
            phase = np.abs(np.mod(u * 8 - v * .46 + .265, 1) - .5)
            band = np.clip((.24 - np.abs(v - .5)) * 60 + .5, 0, 1)
            stripe = np.clip((.235 - phase) * 60 + .5, 0, 1) * band
            trim = np.exp(-((np.abs(v - .5) - .242) / .011) ** 2)
            rgb = np.array(base) + (np.array((186, 137, 42)) - base) * stripe[..., None]
            rgb += 25 * trim[..., None]
        else:
            rgb = np.array(base)
            if name == "Deck":
                seams = np.minimum(np.abs(u - .5), np.abs(v - .5))
                fade -= .18 * np.exp(-((seams / .0027) ** 2))
                fade -= .17 * np.exp(-(((u - .5) ** 2 + (v - .5) ** 2) / .073))
            elif name in {"Panel", "Shoe"}:
                x_ratio = 3.6 if name == "Panel" else 2.4
                radius = np.hypot((np.abs(u - .5) - .347) * x_ratio, np.abs(v - .5) - .314)
                shadow = np.exp(-((radius - .061) / .016) ** 2)
                center = np.clip((.058 - radius) / .012, 0, 1)
                highlight = np.exp(-((radius - .044) / .010) ** 2)
                fade -= .21 * shadow
                rgb = base * (1 - center[..., None]) + np.array((98, 98, 91)) * center[..., None]
                rgb += 40 * highlight[..., None]
        pixels[start:stop, :, :3] = np.clip(fade[..., None] * rgb / 255, 0, 1)
    image = bpy.data.images.new(NAME, width=size, height=size, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    output = Path(__file__).resolve().parents[3] / "assets" / "images" / "Playground" / f"{NAME}.png"
    image.filepath_raw = str(output)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image
