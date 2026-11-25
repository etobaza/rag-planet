import math

from propkit import beam, box, cyl, extrude_path, ladder, lathe, model, prism, railing, ring, rod, sphere, sweep, torus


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
    (35.3, 55.65), (33.0, 55.6), (30.5, 55.1), (28.0, 53.9), (25.0, 52.0), (18.0, 47.4), (10.0, 42.1), (2.0, 36.8),
    (-6.0, 31.6), (-14.0, 26.3), (-22.0, 21.0), (-30.0, 15.7), (-36.0, 11.9), (-41.0, 8.9), (-45.0, 6.8),
    (-48.5, 5.4), (-51.5, 4.7), (-54.0, 4.6), (-56.5, 5.1), (-58.5, 5.9),
]


def slide_y(z):
    for (za, ya), (zb, yb) in zip(SLIDE, SLIDE[1:]):
        if zb <= z <= za:
            t = (z - za) / (zb - za)
            return ya + (yb - ya) * t
    return SLIDE[-1][1]


@model
def SlideTower(m):
    cz = 40.0
    frame = m.part("Tower", "Orange", color=(214, 96, 34))
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * 4.6, 29.75, cz + sz * 4.6), (0.9, 59.5, 0.9)))
            frame.add(box((sx * 4.6, 0.4, cz + sz * 4.6), (1.8, 0.8, 1.8), bevel=0.12))
    for level in range(1, 8):
        y = level * 7.0
        for sz in (-1, 1):
            frame.add(box((0, y, cz + sz * 4.6), (8.4, 0.6, 0.6)))
        for sx in (-1, 1):
            frame.add(box((sx * 4.6, y, cz), (0.6, 0.6, 8.4)))
    bracing = m.part("Bracing", "Steel", union=False, collide="None", shadow=False)
    for level in range(7):
        y0, y1 = level * 7.0 + 0.6, level * 7.0 + 6.6
        for sx in (-1, 1):
            bracing.add(rod((sx * 4.6, y0, cz - 4.6), (sx * 4.6, y1, cz + 4.6), 0.16, seg=6))
        bracing.add(rod((-4.6, y0, cz + 4.6), (4.6, y1, cz + 4.6), 0.16, seg=6))
    deck = m.part("Deck", "Plate")
    deck.add(box((0, 55.6, cz), (10.8, 0.8, 10.8)))
    rails = m.part("Rails", "Steel", shadow=False)
    rails.add(railing([(-2.7, 56.0, cz - 4.6), (-4.6, 56.0, cz - 4.6), (-4.6, 56.0, cz + 4.6), (4.6, 56.0, cz + 4.6), (4.6, 56.0, cz - 4.6), (2.7, 56.0, cz - 4.6)], height=3.4, radius=0.14, spacing=3.0))
    rails.add(ladder((0, 0.0, cz + 5.3), 56.0, width=2.2, facing=(0, 0, 1)))
    chute = m.part("Chute", "Blue", color=(36, 110, 190))
    profile = [(-2.6, -0.3), (2.6, -0.3), (2.6, 1.5), (2.2, 1.5), (2.2, 0.1), (-2.2, 0.1), (-2.2, 1.5), (-2.6, 1.5)]
    chute.add(extrude_path([(0, y, z) for z, y in SLIDE], profile))
    supports = m.part("Supports", "Steel")
    for z in (18.0, 2.0, -14.0, -30.0, -45.0):
        top = slide_y(z) + 1.0
        for sx in (-1, 1):
            supports.add(box((sx * 2.8, top / 2, z), (0.6, top, 0.6)))
            supports.add(box((sx * 2.8, 0.25, z), (1.4, 0.5, 1.4)))
        supports.add(box((0, top * 0.45, z), (6.2, 0.5, 0.5)))
    m.collide("Deck", (0, 55.6, cz), (10.8, 0.8, 10.8))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Tower", (sx * 4.6, 29.75, cz + sz * 4.6), (0.9, 59.5, 0.9))
    m.collide("Rails", (0, 57.7, cz + 4.6), (9.6, 3.4, 0.3))
    for sx in (-1, 1):
        m.collide("Rails", (sx * 4.6, 57.7, cz), (0.3, 3.4, 9.6))
    keys = [0, 4, 7, 11, 14, 16, 19]
    for a, b in zip(keys, keys[1:]):
        za, ya = SLIDE[a]
        zb, yb = SLIDE[b]
        m.collide_beam("Chute", (0, ya - 0.1, za), (0, yb - 0.1, zb), 5.2, 0.4)
        for sx in (-1, 1):
            m.collide_beam("Chute", (sx * 2.4, ya + 0.7, za), (sx * 2.4, yb + 0.7, zb), 0.4, 1.6)
    m.marker("Base", (0, 0, cz + 7.5), look=(0, 0, -1))
    m.marker("Ladder", (0, 0, cz + 5.8), look=(0, 0, -1))
    m.marker("Top", (0, 56.0, cz))
    m.marker("SlideStart", (0, 56.0, 34.6))
    m.marker("SlideEnd", (0, 6.1, -58.6), look=(0, math.sin(math.radians(22)), -math.cos(math.radians(22))))


@model
def DiveTower(m):
    tower = m.part("Frame", "Concrete")
    for sx in (-1, 1):
        tower.add(box((sx * 4.4, 25.0, 3.0), (2.2, 50.0, 2.2), bevel=0.15))
        tower.add(box((sx * 4.4, 0.5, 3.0), (3.6, 1.0, 3.6), bevel=0.15))
    for y in (16.0, 33.0):
        tower.add(box((0, y, 3.0), (11.0, 1.2, 2.2), bevel=0.15))
    deck = m.part("Deck", "Granite", color=(176, 172, 164))
    deck.add(box((0, 50.4, 1.6), (12.0, 1.0, 9.0), bevel=0.15))
    deck.add(box((0, 30.4, -0.2), (6.0, 0.8, 5.0), bevel=0.12))
    deck.add(box((0, 29.3, 2.0), (2.0, 1.6, 2.4)))
    rails = m.part("Rails", "Steel", shadow=False)
    rails.add(railing([(-1.4, 50.9, -2.8), (-5.8, 50.9, -2.8), (-5.8, 50.9, 5.9), (5.8, 50.9, 5.9), (5.8, 50.9, -2.8), (1.4, 50.9, -2.8)], height=3.4, spacing=3.0))
    rails.add(ladder((0, 0.0, 4.5), 50.9, width=2.0, facing=(0, 0, 1)))
    rails.add(railing([(-2.9, 30.8, -2.6), (-2.9, 30.8, 2.2)], height=3.0))
    rails.add(railing([(2.9, 30.8, -2.6), (2.9, 30.8, 2.2)], height=3.0))
    stand = m.part("Stand", "SteelDark", shadow=False)
    stand.add(box((0, 51.3, -2.3), (2.2, 0.8, 1.2), bevel=0.1))
    stand.add(cyl((0, 51.5, -5.6), 0.35, 2.4, axis="X", seg=10))
    stand.add(box((0, 51.25, -5.6), (1.8, 0.7, 0.8), bevel=0.1))
    board = m.part("Board", "Blue", color=(30, 120, 170), collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=(0, 51.95, -2.3), travel=6)
    board.add(box((0, 51.95, -7.8), (2.4, 0.4, 11.4), bevel=0.12))
    m.collide("Frame", (-4.4, 25, 3), (2.2, 50, 2.2))
    m.collide("Frame", (4.4, 25, 3), (2.2, 50, 2.2))
    m.collide("Deck", (0, 50.4, 1.6), (12, 1, 9))
    m.collide("Deck", (0, 30.4, -0.2), (6, 0.8, 5))
    m.collide("Board", (0, 51.95, -7.8), (2.4, 0.4, 11.4))
    m.marker("Ladder", (0, 0, 5.2), look=(0, 0, -1))
    m.marker("Top", (0, 50.9, 1.6))
    m.marker("Launch", (0, 52.2, -13.2))
    m.marker("Mid", (0, 30.8, -2.2))


@model
def StairTower(m):
    half = 9.0
    frame = m.part("Frame", "Green", color=(46, 104, 74))
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * half, 23.6, sz * half), (1.0, 47.2, 1.0)))
            frame.add(box((sx * half, 0.4, sz * half), (2.0, 0.8, 2.0), bevel=0.12))
    for y in (11.0, 22.0, 33.0, 44.0):
        for sz in (-1, 1):
            frame.add(box((0, y - 0.6, sz * half), (18.6, 0.8, 0.8)))
        for sx in (-1, 1):
            frame.add(box((sx * half, y - 0.6, 0), (0.8, 0.8, 18.6)))
    decks = m.part("Decks", "Plate")
    levels = [0.0, 11.0, 22.0, 33.0, 44.0]
    for index in range(1, 5):
        y = levels[index]
        if index < 4:
            decks.add(box((0, y - 0.2, 6.05), (18.4, 0.4, 6.3)))
            decks.add(box((0, y - 0.2, -6.05), (18.4, 0.4, 6.3)))
        else:
            decks.add(box((0, y - 0.2, 0), (18.4, 0.4, 18.4)))
    for index in range(4):
        y0, y1 = levels[index], levels[index + 1]
        x = -4.5 if index % 2 == 0 else 4.5
        z0, z1 = (-2.9, 2.9) if index % 2 == 0 else (2.9, -2.9)
        flight_z(decks, x, y0 if index else 0.0, z0 if index else -8.9, y1, z1, 3.6)
    rails = m.part("Rails", "Yellow", shadow=False)
    rails.add(railing([(-9.0, 44.0, -9.0), (9.0, 44.0, -9.0), (9.0, 44.0, 9.0), (-9.0, 44.0, 9.0)], height=3.4, spacing=4.5, closed=True))
    for y in (11.0, 22.0, 33.0):
        for sz in (-1, 1):
            rails.add(railing([(-9.0, y, sz * 9.0), (9.0, y, sz * 9.0)], height=3.4, spacing=4.5))
    for index, y in enumerate(levels[1:]):
        m.collide("Decks", (0, y - 0.2, 0), (18.8, 0.4, 18.8) if y == 44.0 else (18.8, 0.4, 6.6))
        if y != 44.0:
            m.collide("Decks", (0, y - 0.2, -6.2), (18.8, 0.4, 6.6))
            m.collide("Decks", (0, y - 0.2, 6.2), (18.8, 0.4, 6.6))
    for index in range(4):
        y0, y1 = levels[index], levels[index + 1]
        x = -4.5 if index % 2 == 0 else 4.5
        z0, z1 = (-2.9, 2.9) if index % 2 == 0 else (2.9, -2.9)
        if index == 0:
            z0 = -8.9
        m.collide_beam("Decks", (x, y0, z0), (x, y1 - 0.1, z1), 3.6, 0.5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Frame", (sx * half, 23.6, sz * half), (1.0, 47.2, 1.0))
    m.collide("Rails", (0, 45.7, -9), (18, 3.4, 0.3))
    m.collide("Rails", (0, 45.7, 9), (18, 3.4, 0.3))
    m.collide("Rails", (-9, 45.7, 0), (0.3, 3.4, 18))
    m.collide("Rails", (9, 45.7, 0), (0.3, 3.4, 18))
    m.marker("Base", (-4.5, 0, -10.5), look=(0, 0, 1))
    m.marker("Top", (0, 44.0, 0))
    for index, (x, z) in enumerate(((0, -8.6), (8.6, 0), (0, 8.6), (-8.6, 0))):
        m.marker(f"Edge{index + 1}", (x, 44.0, z), look=(x / 8.6, 0, z / 8.6))


@model
def FightRing(m):
    apron = m.part("Apron", "Fabric", color=(30, 44, 92))
    apron.add(box((0, 1.8, 0), (28.0, 3.6, 28.0), bevel=0.2))
    canvas = m.part("Canvas", "Fabric", color=(214, 210, 200))
    canvas.add(box((0, 3.65, 0), (27.0, 0.3, 27.0), bevel=0.1))
    posts = m.part("Posts", "Steel")
    corners = [(-12.6, -12.6), (12.6, -12.6), (12.6, 12.6), (-12.6, 12.6)]
    for x, z in corners:
        posts.add(cyl((x, 6.6, z), 0.42, 6.4, seg=12))
        posts.add(sphere((x, 9.85, z), 0.5, subdiv=2))
    ropes = m.part("Ropes", "Red", color=(196, 30, 30), shadow=False)
    for y in (5.0, 6.5, 8.0):
        for (ax, az), (bx, bz) in zip(corners, corners[1:] + corners[:1]):
            ropes.add(rod((ax, y, az), (bx, y, bz), 0.2, seg=8))
    pads = m.part("Pads", "Blue", color=(30, 70, 170), shadow=False)
    for x, z in corners:
        inward = (-math.copysign(1, x), -math.copysign(1, z))
        pads.add(box((x + inward[0] * 0.6, 6.5, z + inward[1] * 0.6), (1.1, 4.2, 1.1), bevel=0.25))
    steps = m.part("Steps", "SteelDark")
    for i in range(3):
        top = 1.2 * (i + 1)
        steps.add(box((14.0 + 1.3 * (2 - i) + 0.65, top / 2, 10.0), (1.5, top, 4.0)))
    bell_post = m.part("BellPost", "SteelDark")
    bell_post.add(cyl((17.5, 4.0, -17.5), 0.3, 8.0, seg=10))
    bell_post.add(box((17.5, 0.25, -17.5), (1.6, 0.5, 1.6), bevel=0.1))
    bell_post.add(beam((17.5, 7.8, -17.5), (16.0, 7.8, -17.5), 0.35, 0.35))
    bell = m.part("Bell", "Yellow", color=(214, 170, 60), material="Metal", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=(16.0, 7.6, -17.5), travel=25, shadow=False)
    bell.add(lathe([(0.25, 7.65), (0.55, 7.4), (0.7, 6.9), (0.9, 6.5), (0.85, 6.35), (0, 6.35)], center=(16.0, 0, -17.5), seg=16))
    m.collide("Apron", (0, 1.9, 0), (28, 3.8, 28))
    for (ax, az), (bx, bz) in zip(corners, corners[1:] + corners[:1]):
        m.collide("Ropes", ((ax + bx) / 2, 6.5, (az + bz) / 2), (abs(bx - ax) + 0.4, 4.6, abs(bz - az) + 0.4))
    m.collide("Steps", (16.0, 1.8, 10.0), (4.0, 3.6, 4.0))
    m.collide("BellPost", (17.5, 4, -17.5), (0.6, 8, 0.6))
    m.marker("Center", (0, 3.8, 0))
    for index, (x, z) in enumerate(corners):
        m.marker(f"Corner{index + 1}", (x * 0.85, 3.8, z * 0.85), look=(-x, 0, -z))
        m.marker(f"Spawn{index + 1}", (x * 0.45, 3.8, z * 0.45), look=(-x, 0, -z))
    m.marker("Bell", (16.0, 6.6, -17.5))


@model
def Kennel(m):
    house = m.part("House", "Wood", material="WoodPlanks", color=(150, 62, 44))
    house.add(box((0, 0.3, 0), (8.8, 0.6, 8.8), bevel=0.1))
    house.add(prism([(-4.0, 0.5), (4.0, 0.5), (4.0, 6.3), (0, 8.85), (-4.0, 6.3)], -4.0, 4.0, axis="Z"))
    house.cut(prism([(-1.7, 0.75), (1.7, 0.75), (1.7, 3.7), (1.0, 4.6), (-1.0, 4.6), (-1.7, 3.7)], -4.6, -1.0, axis="Z", split=False))
    trim = m.part("Trim", "White", shadow=False)
    trim.add(prism([(-1.9, 0.6), (-1.5, 0.6), (-1.5, 3.6), (-0.9, 4.4), (0.9, 4.4), (1.5, 3.6), (1.5, 0.6), (1.9, 0.6), (1.9, 3.75), (1.1, 4.8), (-1.1, 4.8), (-1.9, 3.75)], -4.15, -3.85, axis="Z", split=False))
    roof = m.part("Roof", "Stone", material="Slate", color=(70, 72, 78))
    roof.add(prism([(-5.0, 5.55), (0, 8.75), (5.0, 5.55), (5.0, 6.05), (0, 9.25), (-5.0, 6.05)], -4.8, 4.8, axis="Z"))
    bowl = m.part("Bowl", "Steel", shadow=False)
    bowl.add(lathe([(0, 0.0), (0.9, 0.0), (1.1, 0.55), (0.95, 0.55), (0.75, 0.15), (0, 0.15)], center=(2.8, 0, -6.0), seg=16))
    m.collide("House", (0, 3.4, 0), (8.8, 6.8, 8.8))
    m.collide("Roof", (0, 7.6, 0), (9.6, 2.4, 9.8))
    m.marker("Door", (0, 0.6, -5.0))
    m.marker("Whistle", (5.5, 0, -6.5))


@model
def Bleachers(m):
    frame = m.part("Frame", "SteelDark")
    rows = 5
    for index in range(rows):
        y = 1.2 + index * 1.9
        z = -6.0 + index * 3.0
        for x in (-15.0, -5.0, 5.0, 15.0):
            frame.add(box((x, (y - 0.2) / 2, z), (0.5, y - 0.2, 0.5)))
        frame.add(box((0, y - 0.55, z), (31.0, 0.4, 0.5)))
        for x in (-15.0, -5.0, 5.0, 15.0):
            frame.add(box((x, y - 0.55, z - 1.5), (0.4, 0.4, 3.0)))
    seats = m.part("Seats", "Steel", material="Metal", color=(186, 190, 196))
    for index in range(rows):
        y = 1.2 + index * 1.9
        z = -6.0 + index * 3.0
        seats.add(box((0, y - 0.15, z + 0.2), (32.0, 0.3, 1.2)))
        seats.add(box((0, y - 1.05, z - 1.3), (32.0, 0.24, 1.4)))
    rails = m.part("Rails", "Steel", shadow=False)
    top_y = 1.2 + (rows - 1) * 1.9
    rails.add(railing([(-16.0, top_y, 6.8), (16.0, top_y, 6.8)], height=3.0, spacing=4.0))
    for sx in (-1, 1):
        rails.add(railing([(sx * 16.2, 1.2, -6.0), (sx * 16.2, top_y, 6.0)], height=3.0, spacing=4.0))
    for index in range(rows):
        y = 1.2 + index * 1.9
        z = -6.0 + index * 3.0
        m.collide("Seats", (0, y / 2, z), (32, y, 3.0))
    m.marker("Aisle", (0, 0, -8.0), look=(0, 0, 1))
    count = 0
    for index in range(4):
        y = 1.2 + index * 1.9
        z = -6.0 + index * 3.0
        for x in (-10.0, 0.0, 10.0):
            count += 1
            m.marker(f"Seat{count}", (x, y, z + 0.2))


@model
def Leaderboard(m):
    frame = m.part("Frame", "SteelDark")
    for sx in (-1, 1):
        frame.add(box((sx * 6.0, 7.0, 0.4), (0.9, 14.0, 0.9)))
        frame.add(box((sx * 6.0, 0.25, 0.4), (2.0, 0.5, 2.4), bevel=0.1))
    frame.add(box((0, 13.5, 0.2), (16.0, 11.0, 1.4), bevel=0.15))
    frame.cut(box((0, 13.0, -0.6), (14.4, 9.0, 1.0)))
    screen = m.part("Screen", "Screen", collide="None", shadow=False)
    screen.add(box((0, 13.0, -0.25), (14.6, 9.2, 0.5)))
    header = m.part("Header", "Blue", color=(32, 96, 180), shadow=False)
    header.add(box((0, 18.6, 0.2), (16.6, 1.4, 1.9), bevel=0.15))
    m.collide("Frame", (0, 13.5, 0.2), (16, 11, 1.4))
    m.collide("Frame", (-6, 4, 0.4), (0.9, 8, 0.9))
    m.collide("Frame", (6, 4, 0.4), (0.9, 8, 0.9))
    m.marker("Screen", (0, 13.0, -0.55))


@model
def DisplayStand(m):
    plinth = m.part("Plinth", "White", material="Marble", color=(226, 224, 218))
    plinth.add(lathe([(0, 0), (3.8, 0), (3.8, 0.5), (3.3, 0.7), (3.0, 0.7), (3.0, 2.6), (3.6, 2.8), (3.6, 3.2), (0, 3.2)], seg=32))
    plinth.cut(cyl((0, 3.3, 0), 3.2, 0.6, seg=32))
    top = m.part("Top", "SteelDark", collide="Boxes", motion="Spin", axis=(0, 1, 0), pivot=(0, 3.1, 0), shadow=False)
    top.add(cyl((0, 3.15, 0), 3.0, 0.4, seg=32))
    glow = m.part("Glow", "Neon", material="Neon", color=(255, 210, 120), collide="None", shadow=False)
    glow.add(ring((0, 1.6, 0), 3.15, 2.9, 0.3, seg=32))
    m.collide("Plinth", (0, 1.5, 0), (6.4, 3.0, 6.4))
    m.collide("Top", (0, 3.15, 0), (5.6, 0.4, 5.6))
    m.marker("Item", (0, 3.4, 0))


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
    planters = m.part("Planters", "Concrete")
    shrubs = m.part("Shrubs", "Leaves", collide="None")
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 24.5, sz * 16.5
            planters.add(box((cx, 2.2, cz), (6.0, 2.0, 6.0), bevel=0.15))
            planters.cut(box((cx, 3.0, cz), (5.0, 1.0, 5.0)))
            for k in range(5):
                angle = k * 72 + 18
                rx = cx + math.sin(math.radians(angle)) * 1.3
                rz = cz + math.cos(math.radians(angle)) * 1.3
                shrubs.add(sphere((rx, 3.6, rz), 1.3, subdiv=1, scale=(1.0, 0.8, 1.0)))
            shrubs.add(sphere((cx, 4.2, cz), 1.5, subdiv=1, scale=(1.0, 0.9, 1.0)))
    poles = m.part("Flagpoles", "Chrome", shadow=False)
    for sx in (-1, 1):
        poles.add(cyl((sx * 12.0, 1.4, -19.0), 0.8, 0.6, seg=12))
        poles.add(lathe([(0.25, 1.2), (0.24, 4.0), (0.22, 7.0), (0.21, 10.0), (0.19, 13.0), (0.18, 16.0), (0.16, 20.1), (0, 20.1)], center=(sx * 12.0, 0, -19.0), seg=10))
        poles.add(sphere((sx * 12.0, 20.35, -19.0), 0.42, subdiv=2))
    sign = m.part("SignFrame", "SteelDark")
    for sx in (-1, 1):
        sign.add(box((sx * 8.0, 4.6, -19.6), (0.8, 7.0, 0.8)))
    sign.add(box((0, 6.6, -19.6), (17.0, 5.0, 0.8), bevel=0.12))
    face = m.part("SignFace", "Screen", collide="None", shadow=False)
    face.add(box((0, 6.6, -19.35), (15.8, 4.2, 0.6)))
    m.collide("Deck", (0, 0.65, 0), (60, 1.3, 44))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Planters", (sx * 24.5, 2.2, sz * 16.5), (6, 2.0, 6))
    m.collide("SignFrame", (0, 5.0, -19.6), (17, 8.6, 0.8))
    for index, (x, z) in enumerate(((-8, -4), (8, -4), (-8, 8), (8, 8))):
        m.marker(f"Spawn{index + 1}", (x, 1.3, z), look=(0, 0, 1))
    m.marker("Sign", (0, 6.6, -19.0), look=(0, 0, 1))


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
