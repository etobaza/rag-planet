import math

import numpy as np

import tripo_albedo
from propkit import beam, box, cyl, extrude_path, grid, ladder, lathe, model, prism, railing, rod, sphere, sweep, torus
from kennel_finish import build as build_kennel
from stair_tower import build as build_stair_tower

BOARD_SCALE = 22.8
BOARD_PILLAR = .2632
BOARD_OVERHANG = .6
BOARD_FLOOR = .4896
BOARD_PANEL = (.0032 * BOARD_SCALE, .0107 * BOARD_SCALE)
BOARD_SCREEN = (10.0, 15.6)
BOARD_SCREEN_Y = (BOARD_FLOOR - .0545) * BOARD_SCALE

STAND_SCALE = 7.76
STAND_BASE = -.1514
STAND_PROFILE = [
    (0, -.2549), (.48, -.2549), (.4895, -.2429), (.484, -.1922), (.4805, -.1762), (.4735, -.175),
    (.472, STAND_BASE), (.4564, -.1367), (.418, -.136), (.422, -.129), (.422, -.0134), (.404, -.002),
    (.404, .034), (.4228, .0467), (.422, .1819), (.406, .196), (.406, .203), (.4293, .2035),
    (.4366, .2111), (.4368, .2462), (.4279, .2545), (.4, .2545), (0, .2545),
]


def flight_z(steps, x, y0, z0, y1, z1, width):
    rise = y1 - y0
    run = z1 - z0
    sign = 1 if run > 0 else -1
    count = max(2, round(rise / 0.8))
    step = rise / count
    depth = abs(run) / count
    for i in range(count):
        top = y0 + step * (i + 1)
        steps.add(box((x, (top + y0 - 0.1) / 2, z0 + sign * depth * (i + 0.5)), (width, top - y0 + 0.1, depth + 0.1)))


def flight_x(plates, treads, z, y0, x0, y1, x1, width):
    rise = y1 - y0
    run = x1 - x0
    sign = 1 if run > 0 else -1
    count = max(2, round(rise / 0.8))
    step = rise / count
    depth = abs(run) / count
    for i in range(count):
        treads.add(box((x0 + sign * depth * (i + 0.5), y0 + step * (i + 1) - 0.15, z), (depth + 0.12, 0.3, width)))
    for sz in (-1, 1):
        pz = z + sz * (width / 2 + 0.15)
        points = [(x0, y0 - 0.7), (x1, y1 - 0.7), (x1, y1 + 0.3), (x0, y0 + 0.3)]
        if sign < 0:
            points = [(x1, y1 - 0.7), (x0, y0 - 0.7), (x0, y0 + 0.3), (x1, y1 + 0.3)]
        plates.add(prism(points, pz - 0.15, pz + 0.15, axis="Z", split=False))


SLIDE = [
    (35.0, 95.82), (33.0, 95.78), (31.0, 95.36), (29.0, 94.45), (26.0, 92.27), (22.0, 87.42),
    (14.0, 77.06), (6.0, 66.70), (-2.0, 56.34), (-10.0, 45.98), (-18.0, 35.62), (-26.0, 25.26),
    (-32.0, 17.86), (-37.0, 12.44), (-41.0, 8.99), (-44.5, 6.68), (-48.0, 5.17), (-51.0, 4.51),
    (-53.5, 4.42), (-56.0, 4.77), (-58.5, 5.57),
]


def slide_y(z):
    for (za, ya), (zb, yb) in zip(SLIDE, SLIDE[1:]):
        if zb <= z <= za:
            t = (z - za) / (zb - za)
            return ya + (yb - ya) * t
    return SLIDE[-1][1]


@model
def SlideTower(m):
    cz, deck_y = 40.0, 96.0
    frame = m.part("Tower", "Orange", color=(180, 93, 49))
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * 5.5, 47.96, cz + sz * 4.9), (1.2, 95.04, 1.2), bevel=0.1))
            frame.add(box((sx * 5.5, 0.46, cz + sz * 4.9), (2.35, 0.92, 2.35), bevel=0.14))
    for level in range(1, 12):
        y = level * 8.0
        for sz in (-1, 1):
            frame.add(box((0, y, cz + sz * 4.9), (10.4, 0.65, 0.64)))
        for sx in (-1, 1):
            frame.add(box((sx * 5.5, y, cz), (0.64, 0.65, 9.2)))
    bracing = m.part("Bracing", "Steel", union=False, collide="None", shadow=False)
    for level in range(12):
        y0, y1 = level * 8.0 + 0.3, (level + 1) * 8.0 - 0.32
        a, b = (-4.9, 4.9) if level % 2 else (4.9, -4.9)
        for sx in (-1, 1):
            bracing.add(beam((sx * 5.5, y0, cz + a), (sx * 5.5, y1, cz + b), 0.36, 0.34))
        s = 1 if level % 2 else -1
        bracing.add(beam((s * 5.0, y0, cz + 4.9), (-s * 5.0, y1, cz + 4.9), 0.42, 0.38))
    deck = m.part("Deck", "Plate")
    deck.add(box((0, deck_y - 0.42, 40.43), (17.0, 0.84, 11.14), bevel=0.1))
    for z in (35.07, 39.8, 44.86):
        deck.add(beam((-8.42, 95.28, z), (8.42, 95.28, z), 0.75, 0.65))
    m.collide("Deck", (0, deck_y - 0.42, 40.43), (17.0, 0.84, 11.14))
    rails = m.part("Rails", "Steel", shadow=False)
    for side in (-1, 1):
        path = [(side * 4.05, deck_y, 35.4), (side * 8.22, deck_y, 35.4),
                (side * 8.22, deck_y, 45.76), (side * 3.19, deck_y, 45.76)]
        rails.add(railing(path, height=3.3, radius=0.14, spacing=2.8))
        for a, b in zip(path, path[1:]):
            m.collide_beam("Rails", (a[0], deck_y + 1.65, a[2]), (b[0], deck_y + 1.65, b[2]), 0.31, 3.3)
    access = m.part("Access", "Steel", collide="None", shadow=False)
    access.add(ladder((0, 0, 46.24), deck_y, width=5.72, rung=1.18, facing=(0, 0, 1), stile=0.27))
    access.add(beam((-2.86, deck_y - 0.25, 46.24), (2.86, deck_y - 0.25, 46.24), 0.159, 0.152))
    for side in (-1, 1):
        x = side * 2.86
        access.add(beam((x, deck_y - 0.18, 46.24), (x, deck_y + 2.1, 46.24), 0.27, 0.162, up=(0, 0, 1)))
    for level in range(8, 94, 6):
        y = level + 0.23
        for side in (-1, 1):
            access.add(beam((side * 2.86, y, 46.24), (side * 3.48, y, 48.48), 0.17, 0.22))
        access.add(beam((-3.48, y, 48.48), (3.48, y, 48.48), 0.17, 0.22))
    for x in (-3.48, 3.48):
        access.add(beam((x, 8.23, 48.48), (x, 92.23, 48.48), 0.2, 0.25))
    chute = m.part("Chute", "Blue", color=(45, 108, 147), union=False)
    profile = [(-3.7, -0.31), (3.7, -0.31), (3.7, 1.68), (3.36, 1.68), (3.36, 0.18),
               (-3.36, 0.18), (-3.36, 1.68), (-3.7, 1.68)]
    chute.add(extrude_path([(0, y, z) for z, y in SLIDE], profile))
    ribs = m.part("ChuteRibs", "SteelDark", union=False, collide="None", shadow=False)
    supports = m.part("Supports", "SteelDark", color=(83, 94, 101))
    for z in (16.0, -8.0, -26.0, -43.0):
        y = slide_y(z) - 0.3
        ribs.add(beam((-3.31, y - 0.19, z), (3.31, y - 0.19, z), 0.54, 0.78))
        supports.add(beam((-4.8, y - 0.8, z), (4.8, y - 0.8, z), 0.68, 0.67))
        for side in (-1, 1):
            a, b = (side * 5.25, 0.45, z), (side * 3.79, y - 0.6, z)
            supports.add(beam(a, b, 0.65, 0.76))
            supports.add(box((side * 5.25, 0.3, z), (2.2, 0.6, 2.1), bevel=0.1))
            m.collide_beam("Supports", a, b, 0.65, 0.76)
            m.collide("Supports", (side * 5.25, 0.3, z), (2.2, 0.6, 2.1))
        if y > 15:
            supports.add(beam((-4.85, y * 0.42, z), (4.85, y * 0.42, z), 0.44, 0.5))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Tower", (sx * 5.5, 47.96, cz + sz * 4.9), (1.2, 95.04, 1.2))
            m.collide("Tower", (sx * 5.5, 0.46, cz + sz * 4.9), (2.35, 0.92, 2.35))
    solid_runs = [0, 2, 3, 4, 5, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
    for a, b in zip(solid_runs, solid_runs[1:]):
        (za, ya), (zb, yb) = SLIDE[a], SLIDE[b]
        slope = (ya - yb) / (za - zb)
        overlap = 0.11
        y0, y1 = ya + overlap * slope, yb - overlap * slope
        m.collide_beam("Chute", (0, y0 - 0.03, za + overlap), (0, y1 - 0.03, zb - overlap), 7.1, 0.38)
        for sx in (-1, 1):
            m.collide_beam("Chute", (sx * 3.54, y0 + 0.75, za + overlap), (sx * 3.54, y1 + 0.75, zb - overlap), 0.36, 1.62)
    m.marker("Ladder", (0, 0.3, 48.35))
    m.marker("ClimbBase", (0, 0, 46.24))
    m.marker("ClimbTop", (0, deck_y, 46.24))
    m.marker("ClimbEdge", (3, 0, 46.24))
    m.marker("Top", (0, deck_y, 42.0))
    m.marker("SlideStart", (0, deck_y, 36.0))
    angle = math.atan2(0.8, 2.5)
    m.marker("SlideEnd", (0, 5.78, -58.5), look=(0, math.sin(angle), -math.cos(angle)))


@model
def DiveTower(m):
    deck_y, mid_y, rear, front = 54.0, 26.5, 6.35, -3.75
    tower = m.part("Frame", "SteelDark", color=(75, 83, 92))
    footing = m.part("Footing", "Concrete", color=(142, 137, 130), union=False)
    for side in (-1, 1):
        for z in (-2.35, 4.94):
            tower.add(box((side * 5.34, 27.19, z), (1.36, 52.58, 1.3), bevel=0.09))
            tower.add(box((side * 5.34, 1.08, z), (2.08, 0.33, 1.98), bevel=0.06))
            footing.add(box((side * 5.34, 0.48, z), (2.75, 0.96, 2.7), bevel=0.16))
            m.collide("Frame", (side * 5.34, 27.19, z), (1.36, 52.58, 1.3))
            m.collide("Footing", (side * 5.34, 0.48, z), (2.75, 0.96, 2.7))
    bracing = m.part("Bracing", "Steel", color=(98, 109, 117), union=False, collide="None", shadow=False)
    for i in range(6):
        y0, y1 = 0.45 + i * 8.8, 0.45 + (i + 1) * 8.8
        for z in (-2.35, 4.94):
            bracing.add(beam((-5.28, y0, z), (5.28, y0, z), 0.55, 0.65))
            side = 1 if i % 2 else -1
            bracing.add(beam((side * 5.34, y0, z), (-side * 5.34, y1, z), 0.48, 0.42))
        for side in (-1, 1):
            a, b = (-2.35, 4.94) if i % 2 else (4.94, -2.35)
            bracing.add(beam((side * 5.34, y0, a), (side * 5.34, y1, b), 0.34, 0.36))
    deck = m.part("Deck", "Plate", color=(70, 101, 108), union=False)
    rails = m.part("Rails", "Steel", color=(76, 106, 113), shadow=False)
    for y in (mid_y, deck_y):
        deck.add(box((0, y - 0.43, (front + rear) / 2), (15.2, 0.86, rear - front), bevel=0.11))
        for z in (-2.4, 4.94):
            deck.add(beam((-7.54, y - 0.82, z), (7.54, y - 0.82, z), 0.67, 0.49))
        m.collide("Deck", (0, y - 0.43, (front + rear) / 2), (15.2, 0.86, rear - front))
        for side in (-1, 1):
            mouth = 3.56 if y == deck_y else 0.17
            path = [(side * mouth, y, front + 0.18), (side * 7.35, y, front + 0.18),
                    (side * 7.35, y, rear - 0.12), (side * 3.19, y, rear - 0.12)]
            rails.add(railing(path, height=3.45, radius=0.15, spacing=2.8))
            for a, b in zip(path, path[1:]):
                m.collide_beam("Rails", (a[0], y + 1.72, a[2]), (b[0], y + 1.72, b[2]), 0.29, 3.45)
    access = m.part("Access", "Steel", collide="None", shadow=False)
    access.add(ladder((0, 0, 6.56), deck_y, width=5.72, rung=1.13, facing=(0, 0, 1), stile=0.24))
    access.add(beam((-2.86, deck_y - 0.25, 6.56), (2.86, deck_y - 0.25, 6.56), 0.145, 0.134))
    for side in (-1, 1):
        x = side * 2.86
        access.add(beam((x, deck_y - 0.18, 6.56), (x, deck_y + 2.05, 6.56), 0.24, 0.144, up=(0, 0, 1)))
    for y in range(6, 54, 6):
        for side in (-1, 1):
            access.add(beam((side * 2.86, y, 6.56), (side * 2.86, y, 4.81), 0.22, 0.27))
    stand = m.part("Stand", "SteelDark", union=False, collide="None", shadow=False)
    stand.add(cyl((0, 53.94, -4.0), 0.21, 6.0, axis="X", seg=16))
    for side in (-1, 1):
        x = side * 2.69
        stand.add(prism([(-4.23, 53.83), (-3.11, 52.28), (-2.65, 52.28), (-2.65, 53.83)],
                        x - 0.24, x + 0.24, axis="X", split=False))
    board = m.part("Board", "Blue", color=(58, 135, 131), collide="Boxes", motion="Hinge", axis=(1, 0, 0),
                   pivot=(0, 53.94, -4.0), travel=5.5)
    board.add(box((0, 53.94, -9.84), (5.54, 0.52, 11.82), bevel=0.13))
    m.collide("Board", (0, 53.94, -9.84), (5.54, 0.52, 11.82))
    m.marker("Ladder", (0, 0.3, 8.75))
    m.marker("ClimbBase", (0, 0, 6.56))
    m.marker("ClimbTop", (0, deck_y, 6.56))
    m.marker("ClimbEdge", (3, 0, 6.56))
    m.marker("Top", (0, deck_y, 2.4))
    m.marker("Launch", (0, 54.2, -14.25))
    m.marker("Mid", (0, mid_y, 3.1))


@model
def StairTower(m):
    build_stair_tower(m)


@model
def FightRing(m):
    mat = 3.4
    steel, graphite, blue, red = (125, 133, 145), (47, 51, 57), (48, 94, 152), (157, 46, 43)
    apron = m.part("Apron", "Fabric", color=(48, 73, 106))
    apron.add(box((0, 1.61, 0), (30.0, 3.22, 30.0), bevel=.20))
    apron.add(box((0, .34, 0), (30.2, .51, 30.2), bevel=.14))
    canvas = m.part("Canvas", "Fabric", color=(149, 156, 165))
    canvas.add(box((0, 3.28, 0), (29.88, .24, 29.88), bevel=.11))
    m.collide("Apron", (0, 1.7, 0), (29.96, mat, 29.96))

    posts = m.part("Posts", "Steel", color=steel)
    pads = m.part("Pads", "Red", color=red, collide="None")
    blue_pads = m.part("BluePads", "Blue", color=blue, collide="None")
    ropes = m.part("Ropes", "Screen", color=(184, 193, 208), shadow=False, union=False)
    corner = 13.55
    gate = 3.08
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * corner, sz * corner
            posts.add(box((x, 3.36, z), (1.17, .68, 1.17), bevel=.11))
            posts.add(cyl((x, 5.78, z), .35, 4.66, seg=16, bevel=.08))
            posts.add(cyl((x, 8.12, z), .45, .21, seg=16, bevel=.05))
            pad = pads if sx < 0 else blue_pads
            pad.add(box((sx * 13.04, 5.94, sz * 13.05), (.92, 3.54, .94), bevel=.19))
            m.collide("Posts", (x, 5.76, z), (.70, 4.67, .70))
        for z in (-gate, gate):
            posts.add(cyl((sx * corner, 5.47, z), .29, 4.15, seg=14, bevel=.075))
            posts.add(box((sx * corner, 3.34, z), (.72, .37, .67), bevel=.08))
            m.collide("Posts", (sx * corner, 5.47, z), (.54, 4.12, .54))

    for y in (4.75, 5.89, 7.05):
        for sz in (-1, 1):
            ropes.add(rod((-corner + .21, y, sz * corner), (corner - .20, y, sz * corner), .135, seg=10))
        for sx in (-1, 1):
            for sz in (-1, 1):
                ropes.add(rod((sx * corner, y, sz * (gate + .21)), (sx * corner, y, sz * (corner - .19)), .135, seg=10))
    for sz in (-1, 1):
        m.collide("Ropes", (0, 5.25, sz * corner), (2 * corner - .42, 3.73, .28))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Ropes", (sx * corner, 5.25, sz * (corner + gate) / 2), (.28, 3.73, corner - gate - .28))

    steps = m.part("Steps", "SteelDark", color=graphite, union=False)
    rails = m.part("StepRails", "Steel", color=steel, union=False, shadow=False)
    for sx in (-1, 1):
        start, run = 22.23, 1.21
        profile = [(sx * 14.96, .025), (sx * start, .025)]
        for index in range(6):
            height = mat * (index + 1) / 6
            a, b = start - run * index, start - run * (index + 1)
            profile.extend(((sx * a, height), (sx * b, height)))
            m.collide("Steps", (sx * (a + b) / 2, height / 2, 0), (run, height, 5.70))
        steps.add(prism(profile, -2.86, 2.86, axis="Z", split=False))
        for sz in (-1, 1):
            z = sz * 2.94
            points = [(sx * 22.04, .51, z), (sx * 18.49, 2.19, z), (sx * 15.11, 3.38, z)]
            rails.add(railing(points, height=2.52, spacing=3.95, radius=.11))
            for a, b in zip(points, points[1:]):
                m.collide_beam("StepRails", (a[0], a[1] + 1.30, z), (b[0], b[1] + 1.30, z), .28, 2.6)

    bell_pivot = (16.7, 6.88, -14.50)
    bell_post = m.part("BellPost", "SteelDark", color=graphite)
    bell_post.add(cyl((17.96, 3.67, -14.50), .27, 7.32, seg=16))
    bell_post.add(box((17.96, .26, -14.50), (1.55, .52, 1.46), bevel=.13))
    bell_post.add(box((17.32, 7.15, -14.5), (1.56, .42, .44)))
    bell_post.add(cyl((16.7, 6.98, -14.50), .23, .36, seg=12))
    m.collide("BellPost", (17.96, 3.66, -14.5), (.56, 7.32, .56))
    bell = m.part("Bell", "Yellow", color=(215, 165, 72), material="Metal", collide="None", motion="Hinge",
                  axis=(1, 0, 0), pivot=bell_pivot, travel=25, shadow=False)
    bell.add(lathe([(.19, 6.89), (.48, 6.68), (.60, 6.17), (.84, 5.74), (.81, 5.61), (.68, 5.61),
                    (.57, 5.88), (.45, 6.23), (.35, 6.58), (.15, 6.74)],
                   center=(16.7, 0, -14.5), seg=24, closed=True))

    m.marker("Center", (0, mat, 0))
    for index, sx in enumerate((-1, 1), 1):
        z = sx * 8.4
        m.marker(f"Corner{index}", (sx * 9.62, mat, z), look=(-sx, 0, -sx))
        m.marker(f"Approach{index}", (sx * 23.7, 0, 0), look=(-sx, 0, 0))
        m.marker(f"Landing{index}", (sx * 15.18, mat, 0), look=(-sx, 0, 0))
        m.marker(f"Gate{index}", (sx * 11.28, mat, 0), look=(-sx, 0, 0))
        m.marker(f"Spawn{index}", (sx * 23.2, 0, sx * 7), look=(-sx, 0, 0))
    m.marker("Bell", (17.96, 2.68, -14.50))


@model
def Kennel(m):
    build_kennel(m)


@model
def Bleachers(m):
    rows = 5
    width, aisle, tread = 32.6, 5.35, 3.02
    front, first, rise = -7.65, 1.075, 1.57
    back = front + tread * rows + .34
    graphite, silver = (61, 66, 74), (125, 133, 145)
    frames = m.part("Frame", "SteelDark", color=graphite, union=False)

    def tier_path(points):
        return [(front, .035), *points, (back, .035)]

    profile = []
    stairs = []
    for index in range(rows):
        z0 = front + tread * index
        z1 = back if index == rows - 1 else z0 + tread
        height = first + index * rise
        profile.extend(((z0, height), (z1, height)))
        previous = first + (index - 1) * rise if index > 0 else 0
        count = 3 if index > 0 else 2
        cuts = [0, .72, 1.44, z1 - z0] if index == rows - 1 else [k * tread / count for k in range(count + 1)]
        for sub, (low, high) in enumerate(zip(cuts, cuts[1:])):
            a, b = z0 + low, z0 + high
            tick = previous + (height - previous) * (sub + 1) / count
            stairs.extend(((a, tick), (b, tick)))
            m.collide("Frame", (0, tick / 2, (a + b) / 2), (aisle, tick, b - a))
        span = (width - aisle) / 2
        for sx in (-1, 1):
            x = sx * (width + aisle) / 4
            m.collide("Frame", (x, height / 2, (z0 + z1) / 2), (span, height, z1 - z0))
    frames.add(prism(tier_path(stairs), -aisle / 2, aisle / 2, axis="X", split=False))
    for sx in (-1, 1):
        a, b = sorted((sx * (aisle / 2 + .045), sx * width / 2))
        frames.add(prism(tier_path(profile), a, b, axis="X", split=False))

    seats = m.part("Seats", "Wood", material="WoodPlanks", color=(153, 118, 84), union=False)
    rails = m.part("Rails", "Steel", color=silver, union=False, shadow=False)
    number = 0
    watch = 0
    for index in range(rows):
        z = front + tread * index + 1.98
        height = first + index * rise
        for sx in (-1, 1):
            x = sx * (width + aisle) / 4
            for offset in (-.25, .25):
                seats.add(box((x, height + .12, z + offset), (13.48, .24, .45), bevel=.052))
            m.collide("Seats", (x, height + .11, z), (13.45, .22, .94))
            for xpos in (5.5, 9.3, 13.2):
                number += 1
                m.marker(f"Seat{number}", (xpos * sx, height + .24, z - .12))
                if index == 0:
                    watch += 1
                    m.marker(f"Watch{watch}", (xpos * sx, height + .24, z - .12))

    crest = first + (rows - 1) * rise
    rear = back - .055
    sides = [
        [(sx * 16.03, first, front + .55),
         (sx * 16.03, first + rise * 2, front + tread * 2 + .74),
         (sx * 16.03, crest, rear)]
        for sx in (-1, 1)
    ]
    rails.add(railing(sides[0] + sides[1][::-1], height=2.51, spacing=3.3, radius=.12))
    m.collide("Rails", (0, crest + 1.28, rear), (32.20, 2.56, .26))
    for points in sides:
        rails.add(railing(points, height=2.51, spacing=3.3, radius=.12))
        for a, b in zip(points, points[1:]):
            m.collide_beam("Rails", (a[0], a[1] + 1.16, a[2]), (b[0], b[1] + 1.16, b[2]), .30, 2.29)
    m.marker("Aisle", (0, 0, -7.92), look=(0, 0, 1))


def board_space(points):
    width = points[:, 1]
    width = np.where(np.abs(width) > BOARD_PILLAR, np.sign(width) * (BOARD_PILLAR + (np.abs(width) - BOARD_PILLAR) * BOARD_OVERHANG), width)
    return np.stack((-width, points[:, 2] + BOARD_FLOOR, -points[:, 0]), axis=1) * BOARD_SCALE


@model
def Leaderboard(m):
    source = tripo_albedo.Source("Leaderboard", board_space)
    panel = (BOARD_PANEL[0] - .03, BOARD_PANEL[1] + .03)
    front = BOARD_PANEL[0] - .27
    plugs = [box((side * 5.3, y, .165), (.5, .5, .67), split=False) for side in (-1, 1) for y in (1.62, 18.12)]
    shell = tripo_albedo.union(source.reduce(4200),
                               box((0, BOARD_SCREEN_Y, sum(panel) / 2), (10.6, 16.1, panel[1] - panel[0])), *plugs)
    clear = front + .13
    shell = tripo_albedo.cut(shell, box((0, BOARD_SCREEN_Y, (clear - 3) / 2), (*BOARD_SCREEN, clear + 3), split=False))
    frame, albedo = source.bake(grid(shell), "LeaderboardAlbedo")
    m.part("Frame", "SteelDark", material="SmoothPlastic", texture=albedo, sharp=50).add(frame)
    screen = m.part("Screen", "Screen", color=(12, 16, 26), collide="None", shadow=False)
    screen.add(box((0, BOARD_SCREEN_Y, front + .15), (*BOARD_SCREEN, .3), split=False))
    m.collide("Frame", (0, .65, .17), (12.7, 1.3, 2.35))
    m.collide("Frame", (0, 9.75, .31), (12.1, 16.9, .96))
    for side in (-1, 1):
        m.collide("Frame", (side * 5.55, 9.75, .17), (1.02, 16.9, 1.24))
    m.collide("Frame", (0, 18.8, .17), (12.2, 1.2, 1.24))
    m.collide("Frame", (0, 20.85, .2), (4.8, 2.9, 1.3))
    m.marker("Screen", (0, BOARD_SCREEN_Y, front - .03))


@model
def DisplayStand(m):
    source = tripo_albedo.Source("DisplayStand", lambda points: np.stack(
        (points[:, 0], points[:, 2] - STAND_PROFILE[0][1], -points[:, 1]), axis=1) * STAND_SCALE)
    profile = [(r * STAND_SCALE, (z - STAND_PROFILE[0][1]) * STAND_SCALE) for r, z in STAND_PROFILE]
    body, albedo = source.bake(lathe(profile, seg=48), "DisplayStandAlbedo", reach=.3)
    m.part("Plinth", "SteelDark", material="SmoothPlastic", texture=albedo, sharp=50).add(body)
    top = profile[-1][1]
    base = (STAND_BASE - STAND_PROFILE[0][1]) * STAND_SCALE
    flat = math.tan(math.pi / 8)
    for rot in (None, (0, 45, 0)):
        for width, height in ((7.3, base), (6.6, top)):
            m.collide("Plinth", (0, height / 2, 0), (width, height, width * flat), rot=rot)
            m.collide("Plinth", (0, height / 2, 0), (width * flat, height, width), rot=rot)
    m.marker("Item", (0, top, 0))


@model
def VehiclePad(m):
    pad = m.part("Pad", "Asphalt")
    pad.add(box((0, 0.25, 0), (16.0, 0.5, 28.0), bevel=0.1))
    lines = m.part("Lines", "White", collide="None", shadow=False)
    for sx in (-1, 1):
        lines.add(box((sx * 7.4, 0.55, 0), (0.5, 0.2, 26.4)))
    lines.add(box((0, 0.55, 13.0), (14.3, 0.2, 0.5)))
    for index in range(3):
        z = -9.0 + index * 4.0
        for sx in (-1, 1):
            lines.add(box((sx * 1.4, 0.55, z), (0.5, 0.2, 3.6), rot=(0, sx * -40, 0)))
    bollards = m.part("Bollards", "Yellow")
    for sx in (-1, 1):
        bollards.add(lathe([(0, 0.4), (0.55, 0.4), (0.55, 3.0), (0.4, 3.3), (0, 3.4)], center=(sx * 7.4, 0, -13.4), seg=14))
    m.collide("Pad", (0, 0.25, 0), (16, 0.5, 28))
    m.collide("Bollards", (-7.4, 1.7, -13.4), (1.1, 3.4, 1.1))
    m.collide("Bollards", (7.4, 1.7, -13.4), (1.1, 3.4, 1.1))
    m.marker("Spawn", (0, 0.5, 0))
    m.marker("Prompt", (8.6, 0, -12.0))


@model
def PinWall(m):
    panel = m.part("Panel", "Wood", material="WoodPlanks", color=(190, 160, 118))
    panel.add(box((0, 23.0, 0), (138.8, 40.0, 1.6)))
    frame = m.part("Frame", "SteelDark")
    for index in range(8):
        x = -70.0 + index * 20.0
        frame.add(box((x, 22.5, 0.5), (1.6, 45.0, 3.0)))
        frame.add(box((x, 0.4, 0.8), (3.2, 0.8, 5.6), bevel=0.12))
    frame.add(box((0, 43.8, 0.5), (141.6, 1.6, 3.0)))
    frame.add(box((0, 2.2, 0.5), (141.6, 1.6, 3.0)))
    for index in range(7):
        x = -60.0 + index * 20.0
        frame.add(beam((x, 3.0, 1.0), (x, 43.0, 1.0), 0.6, 0.6))
    m.collide("Panel", (0, 23, 0.4), (140, 44, 2.4))
    m.marker("Face", (0, 22.0, -1.0))


@model
def Plinth(m):
    stone = m.part("Plinth", "Granite", color=(196, 192, 184))
    stone.add(box((0, 0.3, 0), (8.0, 0.6, 8.0), bevel=0.12))
    stone.add(box((0, 3.0, 0), (7.0, 5.0, 7.0), bevel=0.1))
    stone.add(box((0, 5.75, 0), (7.8, 0.5, 7.8), bevel=0.12))
    m.collide("Plinth", (0, 3.0, 0), (8, 6, 8))
    m.marker("Top", (0, 6.0, 0))


@model
def Partition(m):
    panel = m.part("Panel", "White", material="Plaster", color=(236, 234, 228))
    panel.add(box((0, 6.4, 0), (16.0, 11.6, 1.0), bevel=0.15))
    feet = m.part("Feet", "SteelDark", shadow=False)
    for sx in (-1, 1):
        feet.add(box((sx * 6.0, 0.3, 0), (1.0, 0.6, 4.0), bevel=0.1))
        feet.add(box((sx * 6.0, 0.8, 0), (0.6, 0.6, 1.6)))
    m.collide("Panel", (0, 6.4, 0), (16, 11.6, 1))
    m.collide("Feet", (0, 0.3, 0), (13, 0.6, 4))


@model
def SpawnPlaza(m):
    deck = m.part("Deck", "Paving", color=(196, 190, 178))
    deck.add(box((0, 0.6, 0), (58.0, 1.2, 42.0)))
    kerb = m.part("Kerb", "Granite", color=(150, 146, 140))
    for sz in (-1, 1):
        kerb.add(box((0, 0.65, sz * 21.4), (60.0, 1.3, 1.2)))
    for sx in (-1, 1):
        kerb.add(box((sx * 29.4, 0.65, 0), (1.2, 1.3, 41.6)))
    for sz in (-1, 1):
        kerb.add(box((0, 0.3, sz * 22.6), (24.0, 0.6, 1.4)))
    m.collide("Deck", (0, 0.65, 0), (60, 1.3, 44))
    for index, (x, z) in enumerate(((-8, -4), (8, -4), (-8, 8), (8, 8))):
        m.marker(f"Spawn{index + 1}", (x, 1.3, z), look=(0, 0, 1))
    for index, (x, z) in enumerate(((-24.5, -16.5), (24.5, -16.5), (-24.5, 16.5), (24.5, 16.5))):
        m.marker(f"Stand{index + 1}", (x, 1.3, z), look=(0, 0, 1))


@model
def ParkFence(m):
    plinth = m.part("Plinth", "Granite", color=(162, 158, 150))
    plinth.add(box((0, 0.75, 0), (12.0, 1.5, 1.4)))
    plinth.add(box((0, 1.6, 0), (12.0, 0.3, 1.6)))
    railing_part = m.part("Railing", "SteelDark", material="Metal", color=(34, 34, 36), shadow=False)
    railing_part.add(box((0, 2.3, 0), (12.0, 0.18, 0.24)))
    railing_part.add(box((0, 4.6, 0), (12.0, 0.18, 0.24)))
    for index in range(16):
        x = -5.625 + index * 0.75
        railing_part.add(box((x, 3.15, 0), (0.16, 3.0, 0.16)))
        railing_part.add(lathe([(0.3, 4.56), (0.0, 5.35)], center=(x, 0, 0), seg=4, rot=(0, 45, 0)))
    m.collide("Plinth", (0, 2.5, 0), (12, 5, 1.4))
    m.marker("Start", (-6, 0, 0), look=(1, 0, 0))
    m.marker("End", (6, 0, 0), look=(1, 0, 0))


@model
def ParkPillar(m):
    pillar = m.part("Pillar", "Granite", color=(170, 166, 158))
    pillar.add(box((0, 0.4, 0), (3.0, 0.8, 3.0), bevel=0.1))
    pillar.add(box((0, 3.0, 0), (2.4, 4.6, 2.4), bevel=0.1))
    cap = m.part("Cap", "Stone", material="Limestone", color=(206, 200, 186))
    cap.add(box((0, 5.5, 0), (3.0, 0.6, 3.0), bevel=0.12))
    cap.add(lathe([(0.7, 5.75), (0.6, 6.0), (0.75, 6.3), (0.55, 6.6), (0, 6.75)], seg=12))
    m.collide("Pillar", (0, 2.9, 0), (3, 5.8, 3))


@model
def ParkGate(m):
    stone = m.part("Pillars", "Granite", color=(170, 166, 158))
    for sx in (-1, 1):
        stone.add(box((sx * 11.0, 0.5, 0), (3.6, 1.0, 3.6), bevel=0.12))
        stone.add(box((sx * 11.0, 5.0, 0), (3.0, 8.4, 3.0), bevel=0.12))
    caps = m.part("Caps", "Stone", material="Limestone", color=(206, 200, 186))
    for sx in (-1, 1):
        caps.add(box((sx * 11.0, 9.5, 0), (3.6, 0.7, 3.6), bevel=0.12))
        caps.add(lathe([(0.9, 9.8), (0.75, 10.1), (0.95, 10.5), (0.7, 10.9), (0, 11.1)], center=(sx * 11.0, 0, 0), seg=12))
    arch = m.part("Arch", "SteelDark", material="Metal", color=(34, 34, 36), shadow=False)
    points = []
    for i in range(13):
        t = i / 12
        x = -9.5 + 19.0 * t
        points.append((x, 9.0 + math.sin(math.pi * t) * 2.4, 0))
    arch.add(sweep(points, 0.22, sides=8))
    arch.add(box((0, 8.6, 0), (19.4, 0.3, 0.3)))
    for i in range(1, 8):
        x = -9.5 + 19.0 * i / 8
        top = 9.0 + math.sin(math.pi * i / 8) * 2.4
        arch.add(box((x, (8.6 + top) / 2, 0), (0.16, top - 8.6, 0.16)))
    for name, sign in (("LeafL", -1), ("LeafR", 1)):
        hinge_x = sign * 9.4
        leaf = m.part(name, "SteelDark", material="Metal", color=(34, 34, 36), collide="Boxes", motion="Hinge", axis=(0, sign * -1, 0), pivot=(hinge_x, 0, 0), travel=100, shadow=False)
        leaf.add(box((sign * 4.85, 1.0, 0), (9.0, 0.24, 0.24)))
        leaf.add(box((sign * 4.85, 7.2, 0), (9.0, 0.24, 0.24)))
        leaf.add(box((hinge_x - sign * 0.2, 4.1, 0), (0.3, 7.0, 0.3)))
        leaf.add(box((sign * 0.55, 4.1, 0), (0.3, 7.0, 0.3)))
        for k in range(10):
            x = sign * (1.3 + k * 0.78)
            leaf.add(box((x, 4.125, 0), (0.14, 6.35, 0.14)))
            leaf.add(lathe([(0.3, 7.12), (0.0, 7.85)], center=(x, 0, 0), seg=4, rot=(0, 45, 0)))
        m.collide(name, (sign * 4.85, 4.1, 0), (9.0, 7.0, 0.4))
    for sx in (-1, 1):
        m.collide("Pillars", (sx * 11.0, 5.0, 0), (3.6, 10, 3.6))
    m.marker("Gate", (0, 0, 0))


@model
def Ladder(m):
    part = m.part("Ladder", "Steel")
    part.add(ladder((0, 0, 0), 12.0, width=2.2, facing=(0, 0, -1)))
    m.collide("Ladder", (0, 6, 0), (2.4, 12, 0.4))
    m.marker("Bottom", (0, 0, -0.8), look=(0, 0, 1))
    m.marker("Top", (0, 12, 0))


@model
def Kerb(m):
    kerb = m.part("Kerb", "Granite", color=(156, 152, 146))
    kerb.add(prism([(-0.6, 0.0), (0.6, 0.0), (0.6, 0.55), (0.45, 0.7), (-0.6, 0.7)], -4.0, 4.0, axis="X"))
    m.collide("Kerb", (0, 0.35, 0), (8, 0.7, 1.2))
