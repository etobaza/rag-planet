import math
import random

from propkit import beam, box, cyl, extrude_path, ladder, lathe, model, prism, railing, ring, rock, rod, sphere, sweep, torus, wheel


def pieces(m, specs):
    for index, (key, options, shapes, boxes) in enumerate(specs):
        name = f"Piece{index + 1}"
        part = m.part(name, key, **options)
        part.add(shapes)
        for centre, size in boxes:
            m.collide(name, centre, size)
    m.meta["Breakable"] = True


@model
def BrickWall(m):
    brick = {"material": "Brick", "color": (156, 74, 56)}
    rows = [(0.0, 4.0, [-8.0, -4.0, 0.0, 4.0, 8.0]), (4.0, 8.0, [-8.0, -5.0, -1.0, 3.0, 8.0])]
    specs = []
    for bottom, top, cuts in rows:
        for a, b in zip(cuts, cuts[1:]):
            depth = 1.6 if len(specs) % 2 == 0 else 1.5
            centre = ((a + b) / 2, (bottom + top) / 2, 0)
            size = (b - a, top - bottom, depth)
            shapes = [box(centre, size)]
            if top == 8.0:
                shapes.append(box(((a + b) / 2, 8.2, 0), (b - a, 0.4, 1.9)))
            specs.append(("Brick", dict(brick), shapes, [(centre, (b - a, top - bottom + (0.4 if top == 8.0 else 0), 1.6))]))
    pieces(m, specs)


@model
def ConcreteWall(m):
    specs = []
    for sx in (-1, 1):
        specs.append(("Concrete", {}, [box((sx * 9.2, 5.0, 0), (1.6, 10.0, 2.4)), box((sx * 9.2, 10.2, 0), (2.0, 0.4, 2.8))], [((sx * 9.2, 5.2, 0), (1.6, 10.4, 2.4))]))
    for column in range(3):
        for row in range(2):
            x0 = -8.4 + column * 5.6
            y0 = row * 5.0
            centre = (x0 + 2.8, y0 + 2.5, 0)
            specs.append(("Concrete", {"color": (168, 164, 156) if (row + column) % 2 else (178, 174, 165)}, [box(centre, (5.6, 5.0, 1.8))], [(centre, (5.6, 5.0, 1.8))]))
    pieces(m, specs)


@model
def WoodFence(m):
    wood = {"material": "WoodPlanks", "color": (164, 126, 86)}
    specs = []
    for sx in (-1, 1):
        specs.append(("Wood", {"color": (120, 90, 60)}, [box((sx * 5.7, 2.3, 0), (0.6, 4.6, 0.6)), lathe([(0.42, 4.6), (0.0, 5.0)], center=(sx * 5.7, 0, 0), seg=4, rot=(0, 45, 0))], [((sx * 5.7, 2.3, 0), (0.6, 4.6, 0.6))]))
    for y in (1.2, 3.4):
        specs.append(("Wood", {"color": (130, 98, 64)}, [box((0, y, 0.45), (10.8, 0.5, 0.3))], [((0, y, 0.45), (10.8, 0.5, 0.3))]))
    for panel in range(4):
        x0 = -5.4 + panel * 2.7
        shapes = []
        for k in range(3):
            x = x0 + 0.45 + k * 0.9
            shapes.append(prism([(x - 0.4, 0.2), (x + 0.4, 0.2), (x + 0.4, 3.9), (x, 4.3), (x - 0.4, 3.9)], 0.6, 0.8, axis="Z"))
        specs.append(("Wood", dict(wood), shapes, [((x0 + 1.35, 2.2, 0.7), (2.7, 4.0, 0.2))]))
    pieces(m, specs)


@model
def Shed(m):
    base = m.part("Base", "Concrete", collide="Boxes")
    base.add(box((0, 0.2, 0), (10.4, 0.4, 8.4)))
    m.collide("Base", (0, 0.2, 0), (10.4, 0.4, 8.4))
    wood = {"material": "WoodPlanks", "color": (122, 138, 108)}
    walls = []
    back = m.part("Piece1", "Wood", **wood)
    back.add(prism([(-4.8, 0.3), (4.8, 0.3), (4.8, 7.0), (-4.8, 7.0)], 3.6, 3.9, axis="Z"))
    front = m.part("Piece2", "Wood", **wood)
    front.add(prism([(-4.8, 0.3), (4.8, 0.3), (4.8, 7.0), (-4.8, 7.0)], -3.9, -3.6, axis="Z"))
    front.cut(box((-1.4, 3.0, -3.75), (2.8, 6.0, 1.0)))
    for index, sx in enumerate((-1, 1)):
        side = m.part(f"Piece{3 + index}", "Wood", **wood)
        side.add(prism([(-3.6, 0.3), (3.6, 0.3), (3.6, 7.0), (0, 9.0), (-3.6, 7.0)], sx * 4.8 - 0.15, sx * 4.8 + 0.15, axis="X"))
        if sx > 0:
            side.cut(box((4.8, 4.6, 0), (1.0, 1.8, 2.4)))
        walls.append(side)
    for index, sz in enumerate((-1, 1)):
        roof = m.part(f"Piece{5 + index}", "Stone", material="Slate", color=(84, 66, 60))
        roof.add(box((0, 8.0, sz * 2.2), (10.6, 0.35, 5.0), rot=(sz * 29, 0, 0)))
    door = m.part("Piece7", "Wood", material="WoodPlanks", color=(96, 74, 52))
    door.add(box((-1.4, 3.05, -4.05), (3.0, 5.5, 0.3)))
    door.add(box((-0.4, 3.0, -4.3), (0.3, 0.3, 0.3)))
    trim = m.part("Piece8", "White", color=(226, 222, 210))
    trim.add(box((4.98, 4.6, 0), (0.2, 2.2, 2.8)))
    trim.cut(box((5.0, 4.6, 0), (1.0, 1.5, 2.1)))
    trim.add(box((4.96, 4.6, 0), (0.12, 1.8, 0.2)))
    m.collide("Piece1", (0, 3.65, 3.75), (9.6, 6.7, 0.3))
    m.collide("Piece2", (2.0, 3.65, -3.75), (5.6, 6.7, 0.3))
    m.collide("Piece3", (-4.8, 3.65, 0), (0.3, 6.7, 7.2))
    m.collide("Piece4", (4.8, 3.65, 0), (0.3, 6.7, 7.2))
    for index, sz in enumerate((-1, 1)):
        m.collide(f"Piece{5 + index}", (0, 8.0, sz * 2.2), (10.6, 0.35, 5.0), rot=(sz * 29, 0, 0))
    m.collide("Piece7", (-1.4, 3.1, -4.05), (2.6, 5.5, 0.3))
    m.collide("Piece8", (4.98, 4.6, 0), (0.2, 2.2, 2.8))
    m.meta["Breakable"] = True
    m.marker("Door", (-1.4, 0.4, -5.0))


@model
def StoneTower(m):
    stone = {"material": "Cobblestone", "color": (150, 144, 134)}
    heights = [(0.0, 9.0), (9.0, 17.5), (17.5, 26.0), (26.0, 34.0)]
    for index, (bottom, top) in enumerate(heights):
        part = m.part(f"Piece{index + 1}", "Stone", **stone)
        radius = 6.4 - index * 0.35
        part.add(cyl((0, (bottom + top) / 2, 0), radius, top - bottom, seg=12, rot=(0, 15, 0), split=True))
        part.add(ring((0, top - 0.35, 0), radius + 0.35, radius - 1.3, 0.7, seg=12, rot=(0, 15, 0)))
        y = (bottom + top) / 2 + 0.5
        face = radius * math.cos(math.radians(15))
        for sign in (-1, 1):
            if index % 2 == 0:
                part.cut(box((0, y, sign * face), (1.4, 2.6, 1.4)))
            else:
                part.cut(box((sign * face, y, 0), (1.4, 2.6, 1.4)))
        m.collide(f"Piece{index + 1}", (0, (bottom + top) / 2, 0), (radius * 2 - 0.5, top - bottom, radius * 2 - 0.5))
    crown = m.part("Piece5", "Stone", material="Cobblestone", color=(136, 130, 122))
    crown.add(ring((0, 35.0, 0), 5.6, 4.2, 2.0, seg=12, rot=(0, 15, 0)))
    for k in range(6):
        angle = k * 60
        rad = math.radians(angle)
        crown.add(box((math.sin(rad) * 4.9, 36.6, math.cos(rad) * 4.9), (2.0, 1.4, 1.4), rot=(0, angle, 0)))
    crown.add(cyl((0, 34.2, 0), 4.4, 0.4, seg=12, rot=(0, 15, 0)))
    m.collide("Piece5", (0, 35.5, 0), (11, 3.0, 11))
    m.meta["Breakable"] = True
    m.marker("Top", (0, 34.4, 0))


@model
def IceBlock(m):
    block = m.part("Block", "Ice", transparency=0.25)
    block.add(box((0, 3.0, 0), (6.0, 6.0, 6.0), bevel=0.35))
    m.collide("Block", (0, 3.0, 0), (6.0, 6.0, 6.0))
    m.meta["Breakable"] = True


@model
def OldCar(m):
    rust = {"material": "CorrodedMetal", "color": (122, 86, 62)}
    body = m.part("Piece1", "Rust", **rust)
    body.add(prism([(-3.6, 1.0), (7.0, 1.0), (7.15, 2.0), (6.9, 3.2), (4.8, 3.45), (-3.6, 3.45)], -3.4, 3.4, axis="X"))
    body.add(prism([(-6.9, 1.0), (-3.5, 1.0), (-3.5, 3.2), (-6.9, 2.9)], -3.4, 3.4, axis="X"))
    body.add(box((0.6, 5.35, 0.0), (5.6, 0.3, 6.1)))
    for z in (-4.4, 4.4):
        body.cut(cyl((0, 1.45, z), 1.75, 8, axis="X", seg=18))
    for sx in (-1, 1):
        body.add(beam((sx * 2.9, 3.3, 4.7), (sx * 2.9, 5.4, 3.4), 0.4, 0.4, up=(1, 0, 0)))
        body.add(beam((sx * 2.9, 3.3, -2.9), (sx * 2.9, 5.4, -2.0), 0.4, 0.4, up=(1, 0, 0)))
    hood = m.part("Piece2", "Rust", material="CorrodedMetal", color=(110, 78, 58))
    hood.add(prism([(-6.8, 2.8), (-3.5, 3.1), (-3.5, 3.5), (-6.8, 3.2)], -3.2, 3.2, axis="X"))
    for index, sx in enumerate((-1, 1)):
        door = m.part(f"Piece{3 + index}", "Rust", material="CorrodedMetal", color=(132, 92, 66))
        door.add(box((sx * 3.55, 2.3, 0.6), (0.3, 2.4, 4.4)))
        door.add(box((sx * 3.72, 2.8, -0.9), (0.2, 0.25, 0.7)))
        m.collide(f"Piece{3 + index}", (sx * 3.55, 2.3, 0.6), (0.3, 2.4, 4.4))
    for index, (x, z) in enumerate(((-3.0, -4.4), (3.0, -4.4), (-3.0, 4.4), (3.0, 4.4))):
        wheel_part = m.part(f"Piece{5 + index}", "Rubber", color=(46, 44, 42))
        tire, rim = wheel((x, 1.35, z), 1.35, 0.9, axis="X", seg=16)
        wheel_part.add(tire, rim)
        m.collide(f"Piece{5 + index}", (x, 1.35, z), (0.9, 2.7, 2.7))
    glass = m.part("Piece9", "Glass", color=(150, 170, 160), transparency=0.35)
    glass.add(prism([(4.6, 3.35), (3.55, 5.2), (-0.75, 5.25), (-2.85, 3.35)], -2.8, 2.8, axis="X", split=False))
    m.collide("Piece1", (0, 2.2, 0), (6.8, 2.4, 14.2))
    m.collide("Piece1", (0.6, 4.4, 0.9), (6.0, 2.0, 7.0))
    m.collide("Piece2", (-5.1, 3.15, 0), (6.4, 0.6, 3.3))
    m.collide("Piece9", (0.9, 4.3, 0.9), (5.6, 1.9, 6.8))
    m.meta["Breakable"] = True


def leaf_cluster(part, centre, size, seed):
    part.add(rock(centre, size, seed=seed, rough=0.3, flat=0.02, subdiv=2, facets=9))


@model
def Oak(m):
    hinge = (0, 1.4, 0)
    stump = m.part("Stump", "Bark")
    stump.add(lathe([(0, 0.0), (1.9, 0.0), (1.6, 0.6), (1.35, 1.5), (0, 1.5)], seg=12))
    trunk = m.part("Trunk", "Bark", collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90, union=False)
    trunk.add(lathe([(1.3, 1.4), (1.15, 5.0), (1.0, 9.0), (0.85, 12.5), (0.6, 15.0), (0, 15.6)], seg=12))
    for angle, rise in ((20, 1.0), (140, 0.8), (260, 1.2)):
        rad = math.radians(angle)
        trunk.add(sweep([(0, 9.0, 0), (math.sin(rad) * 2.6, 11.0 + rise, math.cos(rad) * 2.6), (math.sin(rad) * 5.0, 13.5 + rise, math.cos(rad) * 5.0)], 0.5, sides=7))
    crown = m.part("Crown", "Leaves", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90, sharp=20)
    leaf_cluster(crown, (0, 15.0, 0), (12.0, 9.0, 12.0), 1)
    for k, (angle, rise) in enumerate(((20, 1.0), (140, 0.8), (260, 1.2), (80, 0.0), (200, -0.5), (320, 0.4))):
        rad = math.radians(angle)
        r = 5.2 if k < 3 else 4.2
        leaf_cluster(crown, (math.sin(rad) * r, 13.0 + rise, math.cos(rad) * r), (8.0, 6.5, 8.0), 10 + k)
    m.collide("Stump", (0, 0.75, 0), (3.0, 1.5, 3.0))
    m.collide("Trunk", (0, 8.0, 0), (2.2, 13.0, 2.2))
    m.marker("Hinge", hinge, look=(1, 0, 0))


@model
def Pine(m):
    hinge = (0, 1.2, 0)
    stump = m.part("Stump", "Bark")
    stump.add(lathe([(0, 0.0), (1.4, 0.0), (1.15, 0.5), (1.0, 1.3), (0, 1.3)], seg=10))
    trunk = m.part("Trunk", "Bark", collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90)
    trunk.add(lathe([(0.95, 1.2), (0.8, 8.0), (0.6, 16.0), (0.35, 26.0), (0, 30.0)], seg=10))
    crown = m.part("Crown", "Pine", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90)
    tiers = [(7.0, 6.8, 6.0), (11.5, 5.8, 5.6), (15.5, 4.8, 5.2), (19.5, 3.8, 4.8), (23.0, 2.8, 4.4), (26.2, 1.8, 4.0)]
    for index, (y, radius, height) in enumerate(tiers):
        crown.add(lathe([(radius * 0.25, y - 0.2), (radius, y), (radius * 0.85, y + 0.5), (radius * 0.45, y + height * 0.55), (0.0, y + height)], seg=9, rot=(0, index * 17, 0)))
    m.collide("Stump", (0, 0.65, 0), (2.4, 1.3, 2.4))
    m.collide("Trunk", (0, 9.0, 0), (1.8, 16.0, 1.8))
    m.marker("Hinge", hinge, look=(1, 0, 0))


@model
def Palm(m):
    hinge = (0, 1.0, 0)
    stump = m.part("Stump", "Bark", color=(120, 96, 70))
    stump.add(lathe([(0, 0.0), (1.3, 0.0), (1.0, 0.5), (0.9, 1.1), (0, 1.1)], seg=10))
    trunk = m.part("Trunk", "Bark", color=(128, 102, 74), collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90, union=False)
    points = []
    for i in range(12):
        t = i / 11
        points.append((0, 1.0 + t * 24.0, math.sin(t * 1.4) * 3.2 * t))
    trunk.add(sweep(points, 0.75, sides=9))
    for i in range(1, 11):
        x, y, z = points[i]
        trunk.add(torus((x, y, z), 0.78, 0.12, seg=9, sides=4))
    top = points[-1]
    crown = m.part("Crown", "Leaves", color=(70, 124, 52), collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90, union=False)
    crown.add(sphere((top[0], top[1] + 0.3, top[2]), 1.3, subdiv=2))
    for k in range(8):
        angle = math.radians(k * 45 + 10)
        dx, dz = math.sin(angle), math.cos(angle)
        lift = 0.4 + (k % 2) * 0.25
        path = [(top[0] + dx * 1.0, top[1] + lift, top[2] + dz * 1.0)]
        for j in range(1, 6):
            d = 1.0 + j * 1.6
            path.append((top[0] + dx * d, top[1] + lift + 1.3 * j - 0.42 * j * j, top[2] + dz * d))
        crown.add(extrude_path(path, [(-0.8, -0.1), (0.8, -0.1), (0.8, 0.1), (-0.8, 0.1)]))
    nuts = m.part("Coconuts", "Bark", color=(92, 66, 42), collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=90, shadow=False)
    for k in range(3):
        angle = math.radians(k * 120)
        nuts.add(sphere((top[0] + math.sin(angle) * 0.75, top[1] - 0.5, top[2] + math.cos(angle) * 0.75), 0.5, subdiv=1))
    m.collide("Stump", (0, 0.55, 0), (2.2, 1.1, 2.2))
    m.collide("Trunk", (0, 12.0, 1.6), (1.8, 22.0, 4.0))
    m.marker("Hinge", hinge, look=(1, 0, 0))


@model
def Rock1(m):
    m.part("Rock", "Rock", collide="Mesh", sharp=24).add(rock((0, 0, 0), (6.0, 4.0, 5.0), seed=31, rough=0.22, flat=0.12, subdiv=2, facets=12))


@model
def Rock2(m):
    m.part("Rock", "Rock", color=(132, 126, 116), collide="Mesh", sharp=24).add(rock((0, 0, 0), (9.0, 6.0, 7.0), seed=47, rough=0.22, flat=0.1, subdiv=2, facets=13))


@model
def Rock3(m):
    m.part("Rock", "Rock", color=(116, 110, 102), collide="Mesh", sharp=24).add(rock((0, 0, 0), (12.0, 5.0, 9.0), seed=59, rough=0.2, flat=0.14, subdiv=2, facets=14))


@model
def RockCliff(m):
    mass = m.part("Rock", "Rock", color=(128, 120, 108), sharp=26, qa_allow="notch")
    mass.add(rock((0, 0, 4.0), (50.0, 44.0, 32.0), seed=101, rough=0.16, flat=0.02, subdiv=3, facets=16))
    mass.add(rock((-15.0, 0, -4.0), (26.0, 30.0, 24.0), seed=102, rough=0.18, flat=0.02, subdiv=2, facets=13))
    mass.add(rock((16.0, 0, -2.0), (24.0, 36.0, 24.0), seed=103, rough=0.18, flat=0.02, subdiv=2, facets=13))
    mass.add(rock((4.0, 0, 18.0), (30.0, 22.0, 16.0), seed=104, rough=0.18, flat=0.02, subdiv=2, facets=12))
    mass.cut(box((0, 41.0, 0), (90.0, 10.0, 70.0)))
    top = m.part("Top", "Dirt", color=(102, 92, 70))
    top.add(box((0, 35.95, 4.0), (18.0, 0.6, 14.0)))
    steps = m.part("Steps", "Stone", material="Slate", color=(110, 106, 98))
    for i in range(18):
        y = 2.0 * (i + 1)
        x = 27.0 - i * 1.4
        steps.add(box((x, y / 2 - 0.5, 21.0 + i * 0.25), (2.4, y + 1.0, 5.0)))
    plank = m.part("Plank", "Wood", material="WoodPlanks", color=(150, 116, 76), collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=(6.0, 36.4, -3.0), travel=25)
    plank.add(box((6.0, 36.45, -9.5), (2.6, 0.35, 16.0)))
    m.collide("Rock", (0, 18.0, 4.0), (44.0, 36.0, 26.0))
    m.collide("Top", (0, 35.95, 4.0), (18, 0.6, 14))
    m.collide("Plank", (6.0, 36.45, -9.5), (2.6, 0.35, 16.0))
    m.collide_beam("Steps", (27.0, 0.0, 21.0), (2.0, 36.0, 25.5), 3.0, 1.0)
    m.marker("Top", (0, 36.25, 4.0))
    m.marker("PlankTip", (6.0, 36.7, -17.2), look=(0, 0, -1))
    m.marker("BoulderTop", (-5.0, 36.25, -1.0))
    m.marker("Climb", (29.0, 0, 21.0), look=(-1, 0, 0))


@model
def RopeBridge(m):
    half = 30.0
    posts = m.part("Posts", "Bark", color=(98, 74, 52))
    for sz in (-1, 1):
        for sx in (-1, 1):
            posts.add(cyl((sx * 2.6, 3.0, sz * half), 0.45, 6.0, seg=10))
            posts.add(cyl((sx * 2.6, 6.1, sz * half), 0.6, 0.4, seg=10))
        posts.add(box((0, 0.3, sz * (half + 1.0)), (6.0, 0.6, 3.0)))
    deck = m.part("Deck", "Wood", material="WoodPlanks", color=(150, 116, 76))
    planks = 30
    for i in range(planks):
        t = (i + 0.5) / planks
        z = -half + 2 * half * t
        y = 0.8 - 2.2 * math.sin(math.pi * t)
        slope = -2.2 * math.pi * math.cos(math.pi * t) / (2 * half)
        deck.add(box((0, y, z), (4.6, 0.3, 1.6), rot=(-math.degrees(math.atan(slope)), 0, 0)))
    ropes = m.part("Ropes", "Fabric", color=(150, 124, 86), shadow=False)
    for sx in (-1, 1):
        rope = []
        for i in range(21):
            t = i / 20
            rope.append((sx * 2.5, 4.2 - 2.0 * math.sin(math.pi * t), -half + 2 * half * t))
        ropes.add(sweep(rope, 0.16, sides=6))
        under = []
        for i in range(21):
            t = i / 20
            under.append((sx * 2.4, 0.6 - 2.2 * math.sin(math.pi * t), -half + 2 * half * t))
        ropes.add(sweep(under, 0.14, sides=6))
        for i in range(1, 10):
            t = i / 10
            z = -half + 2 * half * t
            ropes.add(rod((sx * 2.4, 0.6 - 2.2 * math.sin(math.pi * t), z), (sx * 2.5, 4.2 - 2.0 * math.sin(math.pi * t), z), 0.1, seg=6))
    for i in range(6):
        t0, t1 = i / 6, (i + 1) / 6
        z0, z1 = -half + 2 * half * t0, -half + 2 * half * t1
        m.collide_beam("Deck", (0, 0.8 - 2.2 * math.sin(math.pi * t0), z0), (0, 0.8 - 2.2 * math.sin(math.pi * t1), z1), 4.6, 0.3)
    m.marker("EndA", (0, 1.0, -half - 1.0), look=(0, 0, 1))
    m.marker("EndB", (0, 1.0, half + 1.0), look=(0, 0, -1))


@model
def Dock(m):
    deck = m.part("Deck", "Wood", material="WoodPlanks", color=(140, 110, 76))
    deck.add(box((0, 3.0, 0), (10.0, 0.5, 40.0)))
    frame = m.part("Frame", "WoodDark", color=(96, 74, 52))
    for sx in (-1, 1):
        frame.add(box((sx * 4.7, 2.4, 0), (0.6, 0.8, 40.4)))
    piles = m.part("Piles", "Bark", color=(84, 64, 46))
    for z in range(-18, 22, 6):
        for sx in (-1, 1):
            piles.add(cyl((sx * 4.7, -1.6, float(z)), 0.55, 9.2, seg=10))
    bollards = m.part("Bollards", "SteelDark")
    for sx in (-1, 1):
        bollards.add(lathe([(0, 3.2), (0.5, 3.2), (0.4, 3.9), (0.6, 4.2), (0, 4.4)], center=(sx * 3.8, 0, -18.6), seg=12))
    ladder_part = m.part("Ladder", "Steel", shadow=False)
    ladder_part.add(ladder((0, -4.0, -20.4), 7.6, width=2.0, facing=(0, 0, -1), stile=0.3))
    m.collide("Deck", (0, 3.0, 0), (10, 0.5, 40))
    m.collide("Ladder", (0, -0.2, -20.4), (2.2, 7.6, 0.4))
    m.marker("End", (0, 3.25, -19.0), look=(0, 0, -1))
    m.marker("Ladder", (0, 3.25, -20.0), look=(0, 0, -1))


@model
def Lookout(m):
    tower = m.part("Tower", "White", color=(232, 230, 224))
    tower.add(lathe([(0, 0.0), (5.6, 0.0), (5.6, 1.2), (4.8, 1.4), (4.0, 26.0), (0, 26.0)], seg=20))
    bands = m.part("Bands", "Red", color=(186, 40, 36), collide="None")
    for y0 in (5.0, 14.0):
        r0 = 4.8 - (4.8 - 4.0) * (y0 - 1.4) / 24.6
        r1 = 4.8 - (4.8 - 4.0) * (y0 + 4.0 - 1.4) / 24.6
        bands.add(lathe([(r0 + 0.15, y0), (r1 + 0.15, y0 + 4.0), (r1 - 0.4, y0 + 4.0), (r0 - 0.4, y0)], seg=20, closed=True))
    gallery = m.part("Gallery", "SteelDark")
    gallery.add(cyl((0, 26.3, 0), 6.0, 0.6, seg=20))
    gallery_rail = m.part("Rail", "SteelDark", collide="None", shadow=False)
    gallery_rail.add(torus((0, 29.55, 0), 5.7, 0.14, seg=32, sides=6))
    gallery_rail.add(torus((0, 28.05, 0), 5.7, 0.11, seg=32, sides=6))
    for k in range(8):
        angle = 2 * math.pi * k / 8
        gallery_rail.add(rod((math.sin(angle) * 5.7, 26.45, math.cos(angle) * 5.7), (math.sin(angle) * 5.7, 29.6, math.cos(angle) * 5.7), 0.16, seg=6))
    lantern = m.part("Lantern", "Glass", transparency=0.35, collide="None", shadow=False)
    lantern.add(cyl((0, 29.15, 0), 2.6, 4.5, seg=12))
    lamp = m.part("Lamp", "Neon", material="Neon", color=(255, 236, 170), collide="None", shadow=False)
    lamp.add(sphere((0, 29.0, 0), 1.2, subdiv=2))
    cap = m.part("Cap", "Red", color=(150, 36, 32))
    cap.add(lathe([(0, 31.2), (3.2, 31.2), (3.0, 31.6), (1.6, 33.6), (0.4, 34.4), (0, 34.6)], seg=16))
    cap.add(cyl((0, 26.9, 0), 2.9, 0.6, seg=12))
    m.collide("Tower", (0, 13, 0), (9.0, 26, 9.0))
    m.collide("Gallery", (0, 26.3, 0), (12, 0.6, 12))
    m.marker("Top", (0, 26.6, -4.0))
    m.marker("Door", (0, 0, -5.8))
