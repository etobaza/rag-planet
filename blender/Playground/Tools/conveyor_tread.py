import math
from pathlib import Path

import bpy
import numpy as np


NAME = "ConveyorTread"
PITCH = 2.15


def wrap(mesh, width):
    uv = mesh.loops.layers.uv.verify()
    mesh.normal_update()
    for face in mesh.faces:
        for loop in face.loops:
            x, y, z = loop.vert.co
            u = .5 + x / width
            v = z / PITCH
            if abs(face.normal.x) > .85:
                u = .02 if x < 0 else .98
            elif abs(face.normal.z) > .18:
                v += (3.58 - y) * .65
            loop[uv].uv = (u, v)
    return mesh


def albedo():
    existing = bpy.data.images.get(NAME)
    if existing:
        return existing
    width, height = 256, 128
    u, v = np.meshgrid((np.arange(width) + .5) / width, (np.arange(height) + .5) / height)
    shoulders = np.abs(u - .5)
    phase = np.mod(v + shoulders * .42, 1)
    edge = 1 - .22 * np.clip((shoulders - .38) / .12, 0, 1)
    grain = (np.sin(2 * math.pi * (31 * u + 47 * v)) + np.cos(2 * math.pi * (43 * u - 39 * v))) * 1.4
    ridge = 11 * np.exp(-((phase - .42) / .041) ** 2)
    shadow = -6 * np.exp(-((phase - .51) / .038) ** 2)
    tone = edge * (57 + grain + ridge + shadow)
    pixels = np.ones((height, width, 4), dtype=np.float32)
    pixels[..., :3] = (tone[..., None] + np.array((0, 2, 3))) / 255
    image = bpy.data.images.new(NAME, width=width, height=height, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(Path(__file__).resolve().parents[3] / "assets" / "images" / "Playground" / f"{NAME}.png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image
