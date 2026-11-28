import os
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np
from aquatic_art import bank_loop
from propkit import box, cyl, prism, ring, sweep
from stunt_albedo import chunk


def honey_albedo():
    name = "HoneySumpAlbedo"
    existing = bpy.data.images.get(name)
    if existing:
        return existing
    size = 512
    axis = np.linspace(-1, 1, size)
    x, z = np.meshgrid(axis, axis)
    edge = np.maximum(np.abs(x), np.abs(z))
    feed = np.hypot((x - .856) * 1.28, z - .882)
    disturbed = np.exp(-6.2 * feed) * (np.sin(49 * feed + np.sin(12 * x - 3 * z)) + 1) * .5
    tide = np.sin(7 * x + 2.1 * z + np.sin(z * 8)) * .5 + np.sin(7 * z - x * 4) * .25
    shimmer = 18 * np.maximum(0, np.sin(18 * x + 12 * z + np.sin(z * 8))) ** 9
    shimmer *= np.exp(-12 * (z + .20 - .32 * np.sin(x * 3)) ** 2)
    glow = 10 * tide + 27 * disturbed + shimmer * .38 + 22 * edge ** 4 - 30 * edge ** 16
    rgb = np.stack((116 + 1.95 * glow, 46 + 1.47 * glow, 10 + .46 * glow), axis=-1)
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    data = b"".join(b"\0" + row.tobytes() for row in rgb)
    header = struct.pack(">2I5B", size, size, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(data)) + chunk(b"IEND", b"")
    path = Path(__file__).resolve().parents[3] / ".cache" / "honey-sump" / f"{name}.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists() or path.read_bytes() != png:
        draft = path.with_name(f".{name}.{os.getpid()}.tmp")
        draft.write_bytes(png)
        draft.replace(path)
    image = bpy.data.images.load(str(path))
    image.name = name
    image.pack()
    return image


def surface(width, depth, top):
    liquid = box((0, top - .16, 0), (width, .32, depth), bevel=.034)
    uv = liquid.loops.layers.uv.new("Albedo")
    for face in liquid.faces:
        for loop in face.loops:
            x, _, z = loop.vert.co
            loop[uv].uv = (.015 + .97 * (x / width + .5), .015 + .97 * (z / depth + .5))
    return liquid


def honey_bed(model):
    half_x, half_z, top = 18.20, 21.50, 1.73
    tank = model.part("Basin", "SteelDark", color=(66, 73, 82), union=False)
    tank.add(bank_loop([
        (half_x - .16, half_z - .16, .30, .30), (half_x - .055, half_z - .055, 2.13, .38),
        (half_x + .18, half_z + .18, 2.35, .53), (19.74, 23.06, 2.35, 1.21),
        (20.09, 23.43, 1.83, 1.51), (20.19, 23.35, .27, 1.56),
        (19.96, 23.16, .08, 1.39), (half_x - .16, half_z - .16, .08, .30),
    ]))
    base = model.part("Floor", "SteelDark", color=(53, 57, 66))
    base.add(box((0, .21, 0), (36.2, .31, 42.8), bevel=.10))
    model.collide("Floor", (0, .23, 0), (36.22, .42, 42.9))
    for side in (-1, 1):
        model.collide("Basin", (side * 19.14, 1.11, 0), (1.98, 2.18, 43.0))
        model.collide("Basin", (0, 1.11, side * 22.49), (39.25, 2.18, 1.98))

    reinforcement = model.part("Stiffeners", "Steel", color=(72, 81, 91), union=False)
    for side in (-1, 1):
        for along in (-12.32, -4.08, 4.08, 12.32):
            reinforcement.add(box((along, 1.12, side * 23.48), (6.71, 1.37, .31), bevel=.09))
            reinforcement.add(box((along + 3.64, 1.07, side * 23.56), (.28, 2.09, .40), bevel=.053))
        for along in (-16.61, -11.2, 11.20, 16.61):
            reinforcement.add(box((side * 20.20, 1.06, along), (.41, 1.82, 3.71), bevel=.081))

    wax = model.part("Honey", "Yellow", material="SmoothPlastic", color=(162, 69, 18),
                     collide="None", transparency=.055, shadow=False, texture=honey_albedo())
    wax.add(surface(half_x * 2, half_z * 2, top))
    model.marker("Surface", (0, top, 0))

    deck = model.part("Decks", "Plate", color=(127, 139, 151), union=False)
    rail = model.part("Rails", "Steel", color=(140, 151, 162), union=False)
    pads = model.part("DeckPads", "SteelDark", color=(62, 68, 72), union=False)
    for index, sign in enumerate((-1, 1), 1):
        for x, y, depth in ((23.99, .57, .91), (23.19, 1.17, .92), (22.34, 1.78, .95)):
            deck.add(box((sign * x, y - .14, 0), (depth, .28, 6.49), bevel=.07))
            model.collide("Decks", (sign * x, y - .14, 0), (depth - .035, .28, 6.32))
        deck.add(box((sign * 20.31, 2.34, 0), (3.29, .36, 12.16), bevel=.11))
        model.collide("Decks", (sign * 20.31, 2.34, 0), (3.22, .36, 12.04))
        for dz in (-5.75, 5.75):
            pads.add(box((sign * 21.43, 1.16, dz), (.30, 2.27, .33), bevel=.051))
            pads.add(box((sign * 21.43, .12, dz), (.78, .24, .73), bevel=.06))
            rail.add(sweep([(sign * 21.78, 2.41, dz), (sign * 21.78, 4.54, dz),
                            (sign * 21.54, 4.79, dz), (sign * 19.34, 4.79, dz),
                            (sign * 19.12, 4.57, dz), (sign * 19.12, 2.41, dz)], .105, sides=8))
            model.collide("Rails", (sign * 20.46, 3.61, dz), (2.62, 2.26, .21))
        for dz in (-3.04, 3.04):
            pads.add(box((sign * 23.65, .17, dz), (1.48, .34, .42), bevel=.055))
            inner = dz * .81
            profile = [(24.383, .04), (24.383, .35), (23.58, .35), (23.58, .95),
                       (22.73, .95), (22.73, 1.55), (21.88, 1.55), (21.88, 2.22),
                       (21.67, 2.22), (21.67, .15)]
            pads.add(prism([(sign * x, y) for x, y in profile], inner - .17, inner + .17, axis="Z"))
            rail.add(sweep([(sign * 24.37, .44, dz), (sign * 24.37, 2.75, dz),
                            (sign * 24.12, 2.97, dz), (sign * 22.40, 4.46, dz),
                            (sign * 22.01, 4.58, dz), (sign * 21.83, 4.40, dz),
                            (sign * 21.83, 2.43, dz)], .10, sides=8))
            model.collide_beam("Rails", (sign * 24.14, 1.66, dz),
                               (sign * 21.89, 3.47, dz), .16, 1.75)
        model.marker(f"Exit{index}", (sign * 23.95, .57, 0), look=(sign, 0, 0))
        for x, y in ((17.81, .82), (18.20, 1.41), (18.56, 1.96)):
            deck.add(box((sign * x, y - .09, 0), (.72, .18, 5.33), bevel=.04))
            model.collide("Decks", (sign * x, y - .09, 0), (.71, .18, 5.17))

    housing = model.part("ReturnHousing", "SteelDark", color=(74, 79, 85), union=False)
    housing.add(box((16.04, 2.68, -22.03), (4.12, 1.47, 2.39), bevel=.19))
    housing.add(box((16.04, 2.30, -22.09), (4.56, .47, 2.94), bevel=.09))
    model.collide("ReturnHousing", (16.04, 2.68, -22.03), (4.02, 1.41, 2.29))
    fittings = model.part("ReturnPipe", "Copper", color=(159, 105, 56), collide="None", union=False)
    return_profile = [
        (-.06, -1.82, .18), (-.06, -1.82, 1.94), (-.08, -1.75, 2.53),
        (-.11, -1.49, 2.76), (-.06, -1.17, 2.92), (-.03, -.65, 2.99),
        (-.07, -.11, 2.97), (-.08, .43, 2.88), (-.09, .77, 2.69),
        (-.09, 1.10, 2.53), (-.11, 1.40, 2.12), (-.11, 1.42, 1.89),
    ]
    pipe = [(16.08 + x * .7, 3.27 + height * .67, -20.77 + z * .86)
            for x, z, height in return_profile]
    start_x, _, start_z = pipe[0]
    end_x, end_y, end_z = pipe[-1]
    fittings.add(sweep(pipe[:-2] + [(end_x, end_y + .16, end_z)], .32, sides=12))
    fittings.add(ring((end_x, end_y + .065, end_z), .44, .23, .29, seg=14))
    fittings.add(cyl((start_x, 3.38, start_z), .53, .32, seg=14, bevel=.05))
    model.marker("HoneyFeed", (end_x, end_y - .14, end_z))
