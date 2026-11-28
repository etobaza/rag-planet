import math
import random

from sedan_donor import build_old_car
from fracture import Chunk, assemble, fragments, frame_ring, sector, slab, voronoi
from propkit import beam, box, cyl, extrude_path, ladder, lathe, model, prism, railing, ring, rock, rod, sphere, sweep, torus, wheel


EAVE = 7.0
PITCH = 0.5
RAFTER = 0.671
SHEET = 0.335
BOARD = {"key": "Wood", "material": "WoodPlanks", "color": (122, 138, 108), "spread": 18}
SHINGLE = {"key": "Stone", "material": "Slate", "color": (84, 66, 60), "spread": 12}
SHED = {
    "Frame": {"key": "White", "material": "WoodPlanks", "color": (230, 226, 214)},
    "Front": BOARD,
    "Back": BOARD,
    "Left": BOARD,
    "Right": BOARD,
    "RoofFront": SHINGLE,
    "RoofBack": SHINGLE,
    "Door": {"key": "WoodDark", "material": "WoodPlanks", "color": (98, 74, 52)},
    "Glass": {"key": "Glass", "transparency": 0.4, "shadow": False},
}
WALL = {
    "Wall": {"key": "Brick", "material": "Brick", "color": (156, 74, 56), "spread": 30},
    "Cap": {"key": "Concrete", "color": (176, 170, 160)},
}
CONCRETE = {
    "Panel": {"key": "Concrete", "color": (178, 174, 165), "spread": 6},
    "Posts": {"key": "ConcreteDark", "color": (150, 146, 138)},
}
FENCE = {
    "Posts": {"key": "Wood", "material": "WoodPlanks", "color": (120, 90, 60)},
    "Pickets": {"key": "Wood", "material": "WoodPlanks", "color": (168, 130, 88), "spread": 20},
}
STONE = {"key": "Stone", "material": "Cobblestone", "color": (150, 144, 134), "spread": 34}
TOWER = {"Storey1": STONE, "Storey2": STONE, "Storey3": STONE}
DOOR_HINGE = (-4.42, -7.2)
DOOR_SWING = 165.0


def under(z):
    return 8.0 + (EAVE - abs(z)) * PITCH


def over(z):
    return under(z) + RAFTER


def door_centre():
    angle = math.radians(DOOR_SWING)
    x = math.cos(angle) * 1.75 + math.sin(angle) * 0.1
    z = -math.sin(angle) * 1.75 + math.cos(angle) * 0.1
    return (DOOR_HINGE[0] + x, 3.55, DOOR_HINGE[1] + z)


def shed_chunks():
    chunks = []

    def add(section, kind, shape):
        chunks.append(Chunk(section, kind, shape))

    def board(section, x0, x1, y0, y1, z0, z1):
        add(section, "Board", box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), bevel=0.08, split=False))

    def gable(section, x0, x1, z0, z1, y0):
        points = [(z0, y0), (z1, y0), (z1, over(z1)), (z0, over(z0))]
        if z0 < 0.3 and z1 > -0.3:
            top = 11.15
            if z0 >= -0.01:
                points = [(z0, y0), (z1, y0), (z1, over(z1)), (0.3, over(0.3)), (0.3, top), (z0, top)]
            else:
                points = [(z0, y0), (z1, y0), (z1, top), (-0.3, top), (-0.3, over(-0.3)), (z0, over(z0))]
        add(section, "Board", slab(points, x0, x1, "X"))

    for sx in (-1, 1):
        for sz in (-1, 1):
            add("Frame", "Post", box((sx * 8.6, 3.975, sz * 6.6), (0.8, 7.15, 0.8), split=False))
    for x in (-4.67, -0.57):
        add("Frame", "Post", box((x, 3.6, -6.6), (0.5, 6.4, 0.8), split=False))
    add("Frame", "Lintel", box((-2.62, 7.0, -6.55), (4.6, 0.4, 0.7), split=False))
    for sz in (-1, 1):
        add("Frame", "Plate", box((0, 7.85, sz * 6.45), (18.0, 0.6, 0.5), split=False))
    for sx in (-1, 1):
        add("Frame", "Plate", box((sx * 8.45, 7.85, 0), (0.5, 0.6, 12.4), split=False))
    for slope in (-1, 1):
        for x in (-8.5, -2.85, 2.85, 8.5):
            points = [(slope * 7.4, under(7.4) - 0.05), (slope * 0.3, under(0.3) - 0.05), (slope * 0.3, over(0.3)), (slope * 7.4, over(7.4))]
            add("Frame", "Rafter", slab(points, x - 0.2, x + 0.2, "X"))
    add("Frame", "Ridge", box((0, 11.8, 0), (19.2, 1.3, 0.6), split=False))
    add("Frame", "Trim", frame_ring((4.792, 4.6, -7.075), (4.008, 3.0), (3.308, 2.3), 0.15))
    add("Frame", "Trim", frame_ring((9.075, 4.6, 0), (3.7, 3.0), (3.0, 2.3), 0.15, axis="X"))
    front = (-7.0, -6.7)
    for k in range(2):
        board("Front", -8.2 + 1.64 * k, -8.2 + 1.64 * (k + 1), 0.4, 8.0, *front)
    for k in range(3):
        board("Front", -4.92 + 4.6 / 3 * k, -4.92 + 4.6 / 3 * (k + 1), 7.2, 8.0, *front)
    width = 8.52 / 5
    for k in range(5):
        x0, x1 = -0.32 + width * k, -0.32 + width * (k + 1)
        if k in (2, 3):
            board("Front", x0, x1, 0.4, 3.4, *front)
            board("Front", x0, x1, 5.8, 8.0, *front)
        else:
            board("Front", x0, x1, 0.4, 8.0, *front)
    for k in range(10):
        board("Back", -8.2 + 1.64 * k, -8.2 + 1.64 * (k + 1), 0.4, 8.0, 6.7, 7.0)
    for sx, section in ((-1, "Left"), (1, "Right")):
        x0, x1 = (8.7, 9.0) if sx > 0 else (-9.0, -8.7)
        for k in range(8):
            z0, z1 = -6.2 + 1.55 * k, -6.2 + 1.55 * (k + 1)
            if section == "Right" and k in (3, 4):
                board(section, x0, x1, 0.4, 3.4, z0, z1)
                gable(section, x0, x1, z0, z1, 5.8)
            else:
                gable(section, x0, x1, z0, z1, 0.4)
    for slope, section in ((-1, "RoofFront"), (1, "RoofBack")):
        for k in range(4):
            x0 = -9.6 + 4.8 * k
            points = [(slope * 7.9, over(7.9)), (slope * 0.3, over(0.3)), (slope * 0.3, over(0.3) + SHEET), (slope * 7.9, over(7.9) + SHEET)]
            add(section, "Shingle", slab(points, x0, x0 + 4.8, "X"))
    add("Door", "Door", box(door_centre(), (3.5, 6.3, 0.2), bevel=0.04, rot=(0, DOOR_SWING, 0), split=False))
    add("Glass", "Glass", box((4.792, 4.6, -6.8), (3.608, 2.6, 0.1), split=False))
    add("Glass", "Glass", box((8.8, 4.6, 0), (0.1, 2.6, 3.3), split=False))
    return chunks


@model
def Shed(m):
    base = m.part("Base", "Concrete", collide="Boxes")
    base.add(box((0, 0.2, 0), (19.6, 0.4, 15.6)))
    m.collide("Base", (0, 0.2, 0), (19.6, 0.4, 15.6))
    assemble(m, shed_chunks(), SHED)
    m.collide("Front", (-6.56, 4.2, -6.85), (3.28, 7.6, 0.3))
    m.collide("Front", (-2.62, 7.6, -6.85), (4.6, 0.8, 0.3))
    m.collide("Front", (3.94, 4.2, -6.85), (8.52, 7.6, 0.3))
    m.collide("Back", (0, 4.2, 6.85), (16.4, 7.6, 0.3))
    for sx, section in ((-1, "Left"), (1, "Right")):
        m.collide(section, (sx * 8.85, 4.2, 0), (0.3, 7.6, 12.4))
        m.collide(section, (sx * 8.85, 8.9, 0), (0.3, 1.8, 9.4))
        m.collide(section, (sx * 8.85, 10.6, 0), (0.3, 1.6, 3.0))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Frame", (sx * 8.6, 3.975, sz * 6.6), (0.8, 7.15, 0.8))
    for x in (-4.67, -0.57):
        m.collide("Frame", (x, 3.6, -6.6), (0.5, 6.4, 0.8))
    m.collide("Frame", (-2.62, 7.0, -6.6), (4.6, 0.4, 0.8))
    m.collide("Frame", (0, 11.8, 0), (19.2, 1.3, 0.6))
    slope_angle = math.degrees(math.atan(PITCH))
    for slope, section in ((-1, "RoofFront"), (1, "RoofBack")):
        middle = (7.9 + 0.3) / 2
        m.collide(section, (0, over(middle) + SHEET / 2, slope * middle), (19.2, 0.3, 7.6 / math.cos(math.atan(PITCH))), rot=(slope * slope_angle, 0, 0))
    m.collide("Door", door_centre(), (3.5, 6.3, 0.2), rot=(0, DOOR_SWING, 0))
    m.collide("Glass", (4.792, 4.6, -6.8), (3.408, 2.4, 0.1))
    m.collide("Glass", (8.8, 4.6, 0), (0.1, 2.4, 3.1))
    m.marker("Door", (-2.62, 0.4, -8.6))


@model
def ShedChunks(m):
    fragments(m, shed_chunks(), SHED)


def brick_chunks():
    chunks = []
    for course in range(4):
        cuts = [-8.0, -4.0, 0.0, 4.0, 8.0] if course % 2 == 0 else [-8.0, -6.0, -2.0, 2.0, 6.0, 8.0]
        for a, b in zip(cuts, cuts[1:]):
            chunks.append(Chunk("Wall", "Brick", box(((a + b) / 2, course * 2.0 + 1.0, 0), (b - a, 2.0, 1.6), bevel=0.08, split=False)))
    for a in (-8.0, -4.0, 0.0, 4.0):
        chunks.append(Chunk("Cap", "Brick", box((a + 2.0, 8.2, 0), (4.0, 0.4, 1.9), bevel=0.05, split=False)))
    return chunks


@model
def BrickWall(m):
    assemble(m, brick_chunks(), WALL)
    m.collide("Wall", (0, 4.0, 0), (16.0, 8.0, 1.6))
    m.collide("Cap", (0, 8.2, 0), (16.0, 0.4, 1.9))


@model
def BrickWallChunks(m):
    fragments(m, brick_chunks(), WALL)


def concrete_chunks():
    chunks = [Chunk("Posts", "Post", box((sx * 9.2, 5.3, 0), (1.6, 10.6, 2.4), bevel=0.1, split=False)) for sx in (-1, 1)]
    for cell in voronoi(-8.4, 0.0, 8.4, 10.0, 4, 4, seed=13):
        chunks.append(Chunk("Panel", "Panel", slab(cell, -0.9, 0.9, "Z")))
    return chunks


@model
def ConcreteWall(m):
    assemble(m, concrete_chunks(), CONCRETE)
    for sx in (-1, 1):
        m.collide("Posts", (sx * 9.2, 5.3, 0), (1.6, 10.6, 2.4))
    m.collide("Panel", (0, 5.0, 0), (16.8, 10.0, 1.8))


@model
def ConcreteWallChunks(m):
    fragments(m, concrete_chunks(), CONCRETE)


def fence_chunks():
    chunks = []
    for x in (-5.7, 0.0, 5.7):
        chunks.append(Chunk("Posts", "Post", slab([(x - 0.3, 0.0), (x + 0.3, 0.0), (x + 0.3, 4.6), (x, 5.0), (x - 0.3, 4.6)], -0.3, 0.3, "Z")))
    for a, b in ((-6.0, 0.0), (0.0, 6.0)):
        for y in (1.2, 3.4):
            chunks.append(Chunk("Posts", "Rail", box(((a + b) / 2, y, 0.45), (b - a, 0.5, 0.3), bevel=0.04, split=False)))
    for left in (-5.4, 0.3):
        for k in range(5):
            x = left + 0.1 + 0.41 + k * 1.02
            outline = [(x - 0.41, 0.7), (x + 0.41, 0.7), (x + 0.41, 4.2), (x, 4.6), (x - 0.41, 4.2)]
            chunks.append(Chunk("Pickets", "Picket", slab(outline, 0.6, 0.78, "Z")))
    return chunks


@model
def WoodFence(m):
    assemble(m, fence_chunks(), FENCE)
    for x in (-5.7, 0.0, 5.7):
        m.collide("Posts", (x, 2.5, 0), (0.6, 5.0, 0.6))
    m.collide("Posts", (0, 2.3, 0.45), (12.0, 2.7, 0.3))
    m.collide("Pickets", (0, 2.65, 0.69), (11.0, 3.9, 0.18))


@model
def WoodFenceChunks(m):
    fragments(m, fence_chunks(), FENCE)


def tower_radius(course):
    return 6.3 - 0.07 * course


def stone(section, outer, inner, start, sweep, bottom, top):
    def test(point, start=start, sweep=sweep):
        offset = (math.degrees(math.atan2(point[0], point[2])) - start) % 360
        return offset <= sweep + 0.05 or offset >= 359.95
    return Chunk(section, "Stone", sector(outer, inner, math.radians(start), math.radians(sweep), bottom, top), test)


def tower_chunks():
    chunks = []
    for course in range(8):
        section = "Storey1" if course < 3 else "Storey2" if course < 6 else "Storey3"
        offset = 22.5 if course < 2 or course % 2 == 1 else 0.0
        outer = tower_radius(course)
        for k in range(8):
            start = offset + k * 45.0
            if course < 2 and abs(start + 22.5 - 180.0) < 1.0:
                continue
            chunks.append(stone(section, outer, outer - 1.5, start, 45.0, course * 4.0, course * 4.0 + 4.0))
    outer = tower_radius(7) + 0.45
    for k in range(8):
        chunks.append(stone("Storey3", outer, tower_radius(7) - 1.5, k * 45.0, 45.0, 32.0, 33.2))
    for k in range(4):
        chunks.append(stone("Storey3", outer, outer - 1.2, k * 90.0 - 15.0, 30.0, 33.2, 35.0))
    return chunks


@model
def StoneTower(m):
    assemble(m, tower_chunks(), TOWER)
    for section, bottom, top, course in (("Storey1", 0.0, 12.0, 1), ("Storey2", 12.0, 24.0, 4), ("Storey3", 24.0, 33.2, 7)):
        outer = tower_radius(course)
        for k in range(8):
            angle = k * 45.0
            low = 8.0 if section == "Storey1" and k == 4 else bottom
            rad = math.radians(angle)
            m.collide(section, (math.sin(rad) * (outer - 0.75), (low + top) / 2, math.cos(rad) * (outer - 0.75)), (2 * outer * math.tan(math.radians(22.5)), top - low, 1.5), rot=(0, angle, 0))
    m.marker("Top", (0, 32.0, 0))


@model
def StoneTowerChunks(m):
    fragments(m, tower_chunks(), TOWER)


@model
def IceBlock(m):
    block = m.part("Block", "Ice", transparency=0.25)
    block.add(box((0, 3.0, 0), (6.0, 6.0, 6.0), bevel=0.35))
    m.collide("Block", (0, 3.0, 0), (6.0, 6.0, 6.0))
    m.meta["Breakable"] = True


@model
def OldCar(m):
    build_old_car(m)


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
    mass = m.part("Rock", "Rock", color=(128, 120, 108), sharp=26, collide="Mesh", qa_allow="notch")
    mass.add(rock((0, 0, 4.0), (50.0, 44.0, 32.0), seed=101, rough=0.16, flat=0.02, subdiv=3, facets=16))
    mass.add(rock((-15.0, 0, -4.0), (26.0, 30.0, 24.0), seed=102, rough=0.18, flat=0.02, subdiv=2, facets=13))
    mass.add(rock((16.0, 0, -2.0), (24.0, 36.0, 24.0), seed=103, rough=0.18, flat=0.02, subdiv=2, facets=13))
    mass.add(rock((4.0, 0, 18.0), (30.0, 22.0, 16.0), seed=104, rough=0.18, flat=0.02, subdiv=2, facets=12))
    mass.cut(box((0, 41.0, 0), (90.0, 10.0, 70.0)))
    top = m.part("Top", "Dirt", color=(102, 92, 70))
    top.add(box((0, 35.95, 4.0), (18.0, 0.6, 14.0)))
    climb_y, climb_z = 36.25, 26.35
    access = m.part("Access", "SteelDark", material="Metal", color=(68, 79, 82))
    access.add(ladder((0, .14, climb_z), climb_y - .14, width=6, rung=.91, stile=.5))
    for x in (-3, 3):
        access.add(box((x, .19, climb_z - .22), (.99, .43, 1.0), bevel=.06))
    support = m.part("Supports", "SteelDark", material="Metal", color=(68, 79, 82), collide="None")
    for x in (-2.55, 2.55):
        support.add(beam((x, 14.6, 17.7), (x, 35.82, 25.68), .42, .6, bevel=.055))
    access.add(box((0, 35.99, 18.895), (6.56, .52, 15.85), bevel=.06))
    m.collide("Access", (0,35.99,18.78),(6.48,.52,15.62))
    rail = m.part("Rails", "SteelDark", material="Metal", color=(68, 79, 82), union=False, qa_allow="islands")
    for x in (-3.16, 3.16):
        rail.add(railing([(x, climb_y, 11.12), (x, climb_y, 26.5)], height=3.3, radius=.13, spacing=3.0))
        m.collide("Rails", (x, climb_y + 1.63, 18.82), (.26, 3.26, 15.38))
    plank = m.part("Plank", "Wood", material="WoodPlanks", color=(150, 116, 76), collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=(6.0, 36.4, -3.0), travel=25)
    plank.add(box((6.0, 36.43, -10.88), (5.3, 0.36, 15.9), bevel=.055))
    m.collide("Top", (0, 35.95, 4.0), (18, 0.6, 14))
    m.collide("Plank", (6.0, 36.43, -10.88), (5.2, 0.36, 15.9))
    m.marker("Top", (0, 36.25, 4.0))
    m.marker("PlankTip", (6.0, 36.61, -17.0), look=(0, 0, -1))
    m.marker("BoulderTop", (-5.0, 36.25, -1.0))
    m.marker("Climb", (0, 0.0, 27.0))
    m.marker("ClimbEdge", (3.07, 0.0, 27.0))
    m.marker("ClimbTop", (0, 36.25, 23.0))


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
