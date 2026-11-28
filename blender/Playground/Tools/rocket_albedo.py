import math
from pathlib import Path

import bpy
import numpy as np


NAME = "RocketRideAlbedo"
HEIGHT = 27.3
TILES = {
    "Shell": (.012, .012, .612, .988),
    "Deck": (.636, .014, .986, .369),
    "Red": (.635, .398, .985, .475),
    "Graphite": (.635, .503, .985, .580),
    "Steel": (.635, .608, .985, .685),
    "Ochre": (.635, .713, .985, .790),
    "Seat": (.635, .818, .985, .895),
    "Window": (.635, .923, .985, .985),
}


def uv(mesh, tile, extent=None):
    layer = mesh.loops.layers.uv.verify()
    mesh.normal_update()
    for face in mesh.faces:
        normal = face.normal
        belly = tile == "Shell" and normal.y < -.8 and max(vert.co.y for vert in face.verts) < 1.78
        left, lower, right, upper = TILES["Graphite" if belly else tile]
        turns = [(math.atan2(loop.vert.co.x, -loop.vert.co.z) / math.tau + .5) % 1 for loop in face.loops]
        crossing = max(turns) - min(turns) > .5
        for loop, turn in zip(face.loops, turns):
            x, y, z = loop.vert.co
            if belly:
                u, v = .5 + x / 5.6, .5 + z / 5.6
            elif tile == "Shell":
                if crossing and turn < .5:
                    turn += 1
                u, v = min(1, turn), min(.978, y / HEIGHT)
            elif tile == "Deck":
                u, v = .5 + x / 24, .5 + z / 24
            else:
                u = .5 + (z if abs(normal.x) > abs(normal.z) else x) / 18
                start, finish = extent
                v = (y - start) / (finish - start)
                if normal.y < -.5:
                    v = v * .76
            loop[layer].uv = (
                left + (right - left) * min(1, max(0, u)),
                lower + (upper - lower) * min(1, max(0, v)),
            )
    return mesh


def _surface(x, y, base, phase):
    waves = np.sin(x * 39 + y * 22 + phase) * np.cos(y * 33)
    patina = .018 * waves + .012 * np.sin(x * 152 + y * 97) + .008 * np.cos(x * 287 - y * 177)
    fade = .89 + .14 * np.clip(y, 0, 1) + patina
    return fade[..., None] * np.array(base)


def _shell(u, v):
    height = v * HEIGHT
    rgb = _surface(u, v, (218, 213, 195), 1.0)
    red = _surface(u, v, (153, 67, 52), 2.0)
    rgb = np.where((height > 22.4)[..., None], red, rgb)
    band = _surface(u, v, (77, 74, 66), 3.6)
    rgb = np.where(((height > 21.78) & (height <= 22.4))[..., None], band, rgb)
    seams = sum(np.exp(-((height - ring) / .043) ** 2) for ring in (2.64, 7.93, 11.75, 15.88, 19.13, 22.42))
    vertical = np.exp(-((np.mod(u + .1, .2) - .1) / .0026) ** 2) * (height < 22.4)
    stain = sum(.037 * np.exp(-((height - ring) / .32) ** 2) for ring in (2.64, 7.93, 11.75, 15.88, 19.13, 22.42))
    radial = np.abs(np.mod(u - .5 + .5, 1) - .5) * 17
    for opening in (9.56, 13.43, 17.30):
        radius = np.hypot(height - opening, radial)
        stain += .13 * np.exp(-((radius - .65) / .21) ** 2)
    rgb *= (1 - np.minimum(.27, .12 * seams + .09 * vertical + stain))[..., None]
    at_rivet = np.minimum.reduce([np.abs(height - y) for y in (2.81, 8.10, 11.91, 16.05, 19.29, 22.57)])
    around_rivet = np.abs(np.mod(u + .0125, .025) - .0125) * 17
    rivet = np.clip(1 - (np.hypot(at_rivet, around_rivet) - .038) * 48, 0, 1)
    rgb *= (1 - .18 * rivet)[..., None]
    return rgb


def _deck(u, v):
    x, z = (u - .5) * 24, (v - .5) * 24
    rgb = _surface(u, v, (97, 98, 96), 4.5)
    plate_seams = np.minimum(
        np.abs(np.mod(x + 2.0, 4.0) - 2.0),
        np.abs(np.mod(z + 2.0, 4.0) - 2.0),
    )
    rim = np.maximum(np.abs(x), np.abs(z))
    stripes = (rim > 10.2) & (rim < 11.4) & (np.mod(x + z, 1.65) < .76)
    soot = .21 * np.exp(-(.20 * (x*x + z*z))) + .061 * np.exp(-((x - 8.55) / 2.2) ** 2 - (z / 2.45) ** 2)
    rgb *= (1 - .22 * np.exp(-(plate_seams / .045) ** 2) - soot)[..., None]
    yellow = _surface(u, v, (160, 130, 67), 1.8)
    return np.where(stripes[..., None], yellow, rgb)


def atlas():
    existing = bpy.data.images.get(NAME)
    if existing is not None:
        return existing
    palettes = {
        "Red": (154, 66, 49), "Graphite": (73, 76, 77), "Steel": (134, 132, 121),
        "Ochre": (159, 126, 58), "Seat": (60, 66, 67), "Window": (49, 59, 62),
    }
    size = 1024
    pixels = np.full((size, size, 4), 1.0, dtype=np.float32)
    for name, (left, bottom, right, top) in TILES.items():
        x0, y0, x1, y1 = [round(i * size) for i in (left, bottom, right, top)]
        pad = 5
        u, v = np.meshgrid(
            np.clip((np.arange(x0 - pad, x1 + pad) + .5 - left * size) / ((right - left) * size), 0, 1),
            np.clip((np.arange(y0 - pad, y1 + pad) + .5 - bottom * size) / ((top - bottom) * size), 0, 1),
        )
        if name == "Shell":
            rgb = _shell(u, v)
        elif name == "Deck":
            rgb = _deck(u, v)
        else:
            rgb = _surface(u, v, palettes[name], 3.0)
            if name == "Window":
                reflection = .17 * np.exp(-((v - .67 - .08 * u) / .095) ** 2)
                rgb += reflection[..., None] * np.array((77, 105, 113))
        pixels[y0-pad:y1+pad, x0-pad:x1+pad, :3] = np.clip(rgb, 0, 255) / 255
    image = bpy.data.images.new(NAME, width=size, height=size, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    output = Path(__file__).resolve().parents[3] / "assets" / "images" / "Playground" / f"{NAME}.png"
    image.filepath_raw = str(output)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image
