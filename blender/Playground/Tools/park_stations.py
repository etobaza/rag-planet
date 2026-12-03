import math
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np
from propkit import beam, box, cyl, lathe, prism, ring, rod, sweep, torus
from stunt_albedo import chunk


def target_albedo():
    name = "ImpactTargetAlbedo"
    cached = bpy.data.images.get(name)
    if cached:
        return cached
    size = 512
    grid = np.linspace(-8.25, 8.25, size)
    x, y = np.meshgrid(grid, grid)
    distance = np.hypot(x, y)
    surface = np.empty((size, size, 3))
    surface[:, :] = (62, 64, 71)
    colors = ((145, 56, 45), (210, 202, 179), (151, 56, 41), (218, 215, 195), (163, 56, 44))
    for radius, color in reversed(tuple(zip((1.5, 3, 4.5, 6, 7.5), colors))):
        coverage = np.clip((radius + .025 - distance) / .05, 0, 1)[:, :, None]
        surface = (1 - coverage) * surface + coverage * np.array(color)
    for at_x in (-7.24, 7.24):
        for at_y in (-7.24, 7.24):
            dx, dy = np.abs(x - at_x), np.abs(y - at_y)
            socket = np.maximum(dy, np.sqrt(3) / 2 * dx + dy / 2)
            shadow = np.clip((.23 - socket) / .05, 0, 1)[:, :, None]
            head = np.clip((.156 - socket) / .035, 0, 1)[:, :, None]
            surface = (1 - shadow) * surface + shadow * np.array((36, 39, 45))
            surface = (1 - head) * surface + head * np.array((102, 111, 119))
    grain = np.random.default_rng(92).normal(0, 1.25, (size, size))
    surface += (grain + y * .51 - np.minimum(distance * .31, 6))[:, :, None]
    data = b"".join(b"\0" + row.tobytes() for row in np.clip(surface, 0, 255).astype(np.uint8))
    header = struct.pack(">2I5B", size, size, 8, 2, 0, 0, 0)
    dest = Path(__file__).resolve().parents[3] / ".cache" / "tripo-stations" / f"{name}.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(data)) + chunk(b"IEND", b""))
    image = bpy.data.images.load(str(dest))
    image.name = name
    image.pack()
    return image


def target_board(model):
    center_height = 11.52
    pivot = (0, 3.76, .31)
    motion = dict(motion="Hinge", axis=(1, 0, 0), pivot=pivot, travel=8.0)
    panel = model.part("Back", "SteelDark", color=(75, 78, 82), texture=target_albedo(), union=False, **motion)
    face = box((0, center_height, 0), (16.0, 16.0, .80), bevel=.20)
    face.normal_update()
    layer = face.loops.layers.uv.new("Albedo")
    for polygon in face.faces:
        for corner in polygon.loops:
            x, y, _ = corner.vert.co
            corner[layer].uv = (.5 + x / 16.5, .5 + (y - center_height) / 16.5) if polygon.normal.z < -.84 else (.033, .033)
    panel.add(face)
    model.collide("Back", (0, center_height, 0), (15.92, 15.91, .74))
    backing = model.part("Ribbing", "Steel", color=(113, 122, 132), collide="None", union=False, **motion)
    for left, right, height in ((-.340, .455, .449), (-.153, .455, .777)):
        x = ((left + right) / 2 - .1) * 20
        y = center_height - 8 + (height - .169) * 19.35
        backing.add(box((x, y, .48), ((right - left) * 18.3, .65, .32), bevel=.072))
    backing.add(cyl(pivot, .28, 17.44, axis="X", seg=14))
    stand = model.part("Stand", "SteelDark", color=(71, 77, 86), union=False)
    for sign in (-1, 1):
        x = sign * 8.81
        stand.add(box((x, .19, .19), (2.07, .38, 4.62), bevel=.092))
        stand.add(prism([(-1.45, .33), (1.65, .33), (.67, 3.43), (.53, 9.95), (-.5, 10.26),
                        (-.76, 9.96), (-.68, 3.84)], x - .37, x + .37, axis="X"))
        stand.add(ring((x, pivot[1], pivot[2]), .54, .29, .65, axis="X", seg=16))
        model.collide("Stand", (x, 5.22, .27), (.73, 9.96, 1.30))
        model.collide("Stand", (x, .20, .19), (2.01, .38, 4.55))
    model.marker("Center", (0, center_height, -.43))
    model.marker("Hinge", pivot)


def tesla_coil(model):
    body = model.part("Base", "SteelDark", color=(60, 67, 76), union=False)
    body.add(box((0, .34, 0), (11.8, .68, 11.8), bevel=.22))
    body.add(box((0, 2.09, 0), (10.53, 3.05, 10.53), bevel=.45))
    body.add(box((0, 3.64, 0), (6.80, .86, 6.80), bevel=.30))
    model.collide("Base", (0, 1.83, 0), (10.50, 3.66, 10.56))
    model.collide("Base", (0, .33, 0), (11.72, .63, 11.72))
    panels = model.part("Panels", "Steel", color=(87, 99, 111), collide="None", union=False)
    panels.add(box((0, 2.26, -5.32), (4.64, 2.18, .29), bevel=.11))
    panels.add(box((1.71, 2.18, -5.57), (.36, .82, .29), bevel=.082))
    for x in (-4.38, 4.38):
        for y in (1.52, 1.95, 2.38, 2.80):
            panels.add(box((x, y, -5.38), (1.14, .17, .33), bevel=.048))
    copper = model.part("Windings", "Copper", color=(153, 97, 59), collide="None", union=False)
    copper.add(cyl((0, 6.21, 0), 1.71, 4.69, seg=22, bevel=.15))
    for y in (4.36, 5.08, 5.80, 6.52, 7.24, 7.96):
        copper.add(torus((0, y, 0), 1.72, .145, seg=22, sides=6))
    column = model.part("Coil", "White", color=(191, 196, 191), union=False)
    section = [(0, 8.18), (1.70, 8.18)]
    for index in range(13):
        y = 8.35 + index * 1.25
        section.extend(((1.78, y), (2.26, y + .32), (2.15, y + .60), (1.77, y + .77)))
    section.extend(((1.64, 24.69), (0, 24.69)))
    column.add(lathe(section, seg=24))
    model.collide("Coil", (0, 14.53, 0), (3.63, 22.31, 3.59))
    guard = model.part("CoilGlass", "Glass", color=(126, 145, 146), material="Glass", transparency=.60, collide="None", shadow=False)
    guard.add(ring((0, 6.25, 0), 2.14, 2.00, 4.79, seg=28))
    cap = model.part("Torus", "Chrome", color=(130, 145, 149), union=False)
    terminal_profile = [
        (.116, .921), (.130, .905), (.163, .895), (.190, .895),
        (.205, .907), (.216, .924), (.221, .944), (.220, .960),
        (.212, .976), (.199, .986), (.178, .996), (.150, .998),
        (.126, .987), (.109, .966), (.108, .947),
    ]
    cap.add(lathe([(radius * 25.1, 25.8 + (height - .895) * 28.8)
                   for radius, height in terminal_profile], seg=40, closed=True))
    cap.add(cyl((0, 25.6, 0), 1.73, 2.44, seg=21, radius2=2.18, bevel=.14))
    for offset in range(4):
        angle = math.tau * offset / 4 + math.pi / 4
        x, z = math.cos(angle), math.sin(angle)
        cap.add(rod((x * 1.40, 25.61, z * 1.40), (x * 3.68, 26.34, z * 3.68), .19, seg=8))
    for index in range(8):
        a, b = (index - .51) * math.tau / 8, (index + .51) * math.tau / 8
        model.collide_beam("Torus", (4.2 * math.cos(a), 27.29, 4.2 * math.sin(a)),
                           (4.2 * math.cos(b), 27.29, 4.2 * math.sin(b)), 2.40, 2.38)
    model.collide("Torus", (0, 25.57, 0), (3.5, 2.38, 3.5))
    glow = model.part("Glow", "Blue", color=(55, 66, 73), collide="None", shadow=False, union=False)
    for y in (10.73, 15.71, 20.72):
        glow.add(ring((0, y, 0), 2.09, 1.76, .19, seg=24))
    model.marker("Top", (0, 28.86, 0))
    model.marker("Control", (9.15, 0, -8.88))


def car_wash(model):
    deck = model.part("Foundation", "Concrete", color=(119, 130, 137), union=False)
    deck.add(box((0, .27, 0), (17.65, .54, 39.37), bevel=.12))
    model.collide("Foundation", (0, .22, 0), (17.55, .45, 39.29))
    belt = model.part("Belt", "Rubber", color=(50, 55, 61), union=False)
    belt.add(box((0, .62, -.20), (9.55, .24, 38.1), bevel=.09))
    model.collide("Belt", (0, .62, -.20), (9.48, .24, 38.0))
    strips = model.part("Curbs", "Yellow", color=(204, 158, 56), union=False)
    for x in (-4.94, 4.94):
        strips.add(box((x, .62, -.14), (.37, .33, 36.7), bevel=.055))
        model.collide("Curbs", (x, .62, -.15), (.34, .33, 36.6))
    frame = model.part("Frame", "Steel", color=(133, 146, 155), union=False)
    motors = model.part("Motors", "SteelDark", color=(69, 81, 94), union=False)
    for z in (-15.1, -4.9, 6.0, 16.03):
        frame.add(box((0, 10.51, z), (15.59, .74, .71), bevel=.11))
        for sign in (-1, 1):
            x = sign * 7.81
            frame.add(box((x, 5.58, z), (.69, 10.04, .73), bevel=.09))
            frame.add(box((x, .72, z), (1.43, .39, 1.51), bevel=.08))
            frame.add(beam((sign * 7.72, 9.25, z), (sign * 6.32, 10.34, z), .30, .57, bevel=.045))
            model.collide("Frame", (x, 5.58, z), (.65, 10.04, .68))
    for x in (-7.80, 7.80):
        frame.add(box((x, 10.5, .46), (.68, .74, 31.2), bevel=.095))
    for z in (-13.57, -7.51, 3.78):
        frame.add(box((0, 10.56, z), (15.65, .49, .65), bevel=.074))
    for index, (x, z) in enumerate(((-5.48, -7.51), (5.48, -7.51), (-5.48, 3.78), (5.48, 3.78)), 1):
        motors.add(box((x, 10.07, z), (1.88, 1.01, 1.7), bevel=.15))
        motors.add(cyl((x, 9.51, z), .36, 1.07, seg=14, bevel=.06))
        axis = (0, 1 if x > 0 else -1, 0)
        brush = model.part(f"Brush{index}", "Blue", color=(46, 114, 174), collide="None", union=False,
                           motion="Spin", axis=axis, pivot=(x, 5.46, z))
        brush.add(cyl((x, 5.56, z), .75, 7.8, seg=16, bevel=.10))
        for layer in range(12):
            y = 1.99 + layer * .64
            brush.add(cyl((x, y, z), 1.75 + .11 * math.sin(layer * 1.67), .43, seg=15, bevel=.087,
                          rot=(0, layer * 13, 0)))
    for sign in (-1, 1):
        x = sign * 4.24
        motors.add(box((x, 9.79, -13.57), (.74, 1.29, 1.42), bevel=.10))
        motors.add(cyl((x, 9.09, -13.57), .32, .55, seg=12, bevel=.045))
        motors.add(cyl((x, 8.52, -13.57), .44, .61, axis="X", seg=14, bevel=.053))
    overhead = model.part("Brush5", "Blue", color=(48, 98, 160), collide="None", union=False,
                          motion="Spin", axis=(1, 0, 0), pivot=(0, 8.52, -13.57))
    overhead.add(cyl((0, 8.52, -13.57), .67, 8.44, axis="X", seg=16, bevel=.11))
    for layer in range(13):
        x = (layer - 6) * .60
        overhead.add(cyl((x, 8.52, -13.57), 1.35 + .11 * math.cos(layer), .46, axis="X", seg=16, bevel=.083))
    dryer = model.part("Dryer", "Steel", color=(112, 131, 149), union=False)
    elbow = [(.324, .173), (.322, .196), (.314, .213), (.299, .227),
             (.283, .242), (.263, .253), (.234, .264), (.202, .269)]
    for sign in (-1, 1):
        x = sign * 6.36
        dryer.add(box((x, 1.25, 15.37), (2.02, 2.05, 2.51), bevel=.15))
        duct = [(sign * (.18 + (across - .202) * 50.65), 6.86 + (height - .173) * 24, 15.37)
                for across, height in elbow]
        dryer.add(sweep([(x, 2.05, 15.37)] + duct, .56, sides=12))
        dryer.add(rod((sign * 4.32, 8.63, 15.37), (sign * 3.31, 7.77, 15.37), .65, seg=12))
        model.collide("Dryer", (x, 1.28, 15.4), (1.97, 2.06, 2.47))
    dryer.add(rod((0, 9.11, 15.37), (0, 7.83, 15.37), .71, seg=12))
    for name, z, color in (("SoapArch", -10.6, (230, 116, 37)), ("RinseArch", 9.8, (76, 147, 215))):
        arch = model.part(name, "Steel", color=color, collide="None", union=False)
        half, top = 6.95, 9.2
        arch.add(sweep([(-half, .62, z), (-half, 8.3, z), (-half + .3, 8.9, z), (-half + .9, top, z),
                        (half - .9, top, z), (half - .3, 8.9, z), (half, 8.3, z), (half, .62, z)], .22, sides=10))
        for sign in (-1, 1):
            arch.add(box((sign * half, .64, z), (.72, .2, .72), bevel=.05))
            for y in (2.6, 5.4):
                arch.add(cyl((sign * (half - .34), y, z), .16, .46, axis="X", seg=10, bevel=.03))
        for x in (-3.2, 0, 3.2):
            arch.add(cyl((x, top - .32, z), .17, .44, seg=10, radius2=.1, bevel=.03))
        key = name[:-4]
        model.marker(f"{key}1", (0, top - .6, z), look=(0, -1, 0), up=(0, 0, 1))
        model.marker(f"{key}2", (-half + .55, 4.0, z), look=(1, -.25, 0))
        model.marker(f"{key}3", (half - .55, 4.0, z), look=(-1, -.25, 0))
    model.marker("Air1", (0, 7.55, 15.37), look=(0, -1, 0), up=(0, 0, 1))
    model.marker("Air2", (-3.2, 7.55, 15.37), look=(.35, -1, 0), up=(0, 0, 1))
    model.marker("Air3", (3.2, 7.55, 15.37), look=(-.35, -1, 0), up=(0, 0, 1))
    housing = model.part("Signal", "Black", collide="None", union=False)
    housing.add(box((-7.81, 8.1, -15.78), (.92, 1.96, .62), bevel=.1))
    housing.add(box((-7.81, 8.1, -15.44), (.4, .5, .3), bevel=.04))
    for y in (8.55, 7.65):
        housing.add(box((-7.81, y + .34, -16.19), (.78, .08, .26), bevel=.02))
    for name, y, key in (("SignalStop", 8.55, "Red"), ("SignalGo", 7.65, "Green")):
        lamp = model.part(name, key, collide="None", union=False)
        lamp.add(cyl((-7.81, y, -16.12), .3, .12, axis="Z", seg=14, bevel=.02))
    model.marker("In", (0, .74, -20.19), look=(0, 0, 1))
    model.marker("Out", (0, .74, 20.09), look=(0, 0, 1))
    model.marker("Control", (7.97, 0, -18.61))
