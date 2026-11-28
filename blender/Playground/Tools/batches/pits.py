import math
import random

from aquatic_art import deep_pool, shark_tank
from ground_enclosures import snake_trench, spider_pit
from habitat_art import bear_den, bull_shelter, gorilla_habitat
from hazard_art import acid_vat, lava_bed
from honey_sump import honey_bed
from wetland_art import croc_wetland
from natural_quicksand import quicksand_shore
from propkit import beam, box, cyl, extrude_path, ladder, lathe, model, prism, railing, ring, rock, rod, sphere, sweep, torus
from recreation import foam_pit


@model
def FoamPit(m):
    foam_pit(m)


def shell(part, width, depth, height, wall, floor_thickness, top=0.0):
    part.add(box((0, top - height / 2, 0), (width + wall * 2, height, depth + wall * 2)))
    part.cut(box((0, top - height / 2 + floor_thickness / 2 + 0.5, 0), (width, height - floor_thickness + 1.0, depth)))


def coping(part, width, depth, band, height, top=0.4):
    part.add(box((0, top - height / 2, 0), (width + band * 2, height, depth + band * 2)))
    part.cut(box((0, top - height / 2, 0), (width - 0.6, height + 1.0, depth - 0.6)))


@model
def DeepPool(m):
    deep_pool(m)


@model
def SharkTank(m):
    shark_tank(m)


def bank_rocks(part, width, depth, seed, count, size=(4.0, 2.4, 3.2)):
    rng = random.Random(seed)
    for i in range(count):
        t = i / count
        perimeter = 2 * (width + depth)
        d = t * perimeter
        if d < width:
            x, z = -width / 2 + d, -depth / 2
        elif d < width + depth:
            x, z = width / 2, -depth / 2 + (d - width)
        elif d < 2 * width + depth:
            x, z = width / 2 - (d - width - depth), depth / 2
        else:
            x, z = -width / 2, depth / 2 - (d - 2 * width - depth)
        scale = rng.uniform(0.75, 1.3)
        part.add(rock((x, -0.9, z), (size[0] * scale, size[1] * scale, size[2] * scale), seed=seed * 100 + i, rough=0.16, flat=0.1, subdiv=2))


@model
def CrocPit(m):
    croc_wetland(m)


@model
def SpiderPit(m):
    spider_pit(m)


@model
def SnakeTrench(m):
    snake_trench(m)


def scatter_plates(part, width, depth, y, seed, count):
    rng = random.Random(seed)
    columns = 3
    rows = max(1, count // columns)
    for i in range(rows * columns):
        cell_w, cell_d = (width - 4.0) / columns, (depth - 4.0) / rows
        x = -width / 2 + 2.0 + cell_w * (i % columns + 0.5) + rng.uniform(-0.2, 0.2) * cell_w
        z = -depth / 2 + 2.0 + cell_d * (i // columns + 0.5) + rng.uniform(-0.2, 0.2) * cell_d
        if rng.random() < 0.35:
            continue
        sides = rng.randint(5, 7)
        radius = min(cell_w, cell_d) * rng.uniform(0.22, 0.32)
        points = []
        for k in range(sides):
            angle = 2 * math.pi * k / sides + rng.uniform(-0.25, 0.25)
            r = radius * rng.uniform(0.75, 1.0)
            points.append((x + math.cos(angle) * r, z + math.sin(angle) * r))
        part.add(prism(points, y, y + rng.uniform(0.35, 0.55), axis="Y", split=False))


@model
def LavaBed(m):
    lava_bed(m)


@model
def QuicksandBed(m):
    quicksand_shore(m)


@model
def HoneyBed(m):
    honey_bed(m)


def densify(path, step=6.0):
    out = [path[0]]
    for a, b in zip(path, path[1:]):
        length = math.dist(a, b)
        count = max(1, int(length / step))
        for k in range(1, count + 1):
            t = k / count
            out.append(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))
    return out


def stretch(path, amount):
    (ax, ay, az), (bx, by, bz) = path[0], path[1]
    length = math.dist(path[0], path[1])
    first = (ax - (bx - ax) / length * amount, ay, az - (bz - az) / length * amount)
    (cx, cy, cz), (dx, dy, dz) = path[-1], path[-2]
    length = math.dist(path[-1], path[-2])
    last = (cx - (dx - cx) / length * amount, cy, cz - (dz - cz) / length * amount)
    return [first] + path[1:-1] + [last]


@model
def IceRink(m):
    width, depth = 92.0, 36.0
    gate = 8.0
    c = 6.0
    hx, hz = width / 2 + 0.3, depth / 2 + 0.3
    inset = 0.55
    ice = m.part("Ice", "Ice", collide="Boxes")
    ix, iz, ic = hx - inset, hz - inset, c - inset * 0.41
    ice.add(prism([(-ix + ic, -iz), (ix - ic, -iz), (ix, -iz + ic), (ix, iz - ic), (ix - ic, iz), (-ix + ic, iz), (-ix, iz - ic), (-ix, -iz + ic)], 0.0, 0.6, axis="Y"))
    lines = m.part("Lines", "Red", color=(190, 40, 40), collide="None", shadow=False)
    lines.add(box((0, 0.65, 0), (0.6, 0.2, depth - 1.0)))
    lines.add(ring((0, 0.65, 0), 5.0, 4.6, 0.2, seg=40))
    marks = m.part("Marks", "Blue", color=(40, 80, 170), collide="None", shadow=False)
    for sx in (-1, 1):
        marks.add(box((sx * 15.0, 0.65, 0), (0.6, 0.2, depth - 1.0)))
    path = [(-gate / 2, 0, -hz), (-hx + c, 0, -hz), (-hx, 0, -hz + c), (-hx, 0, hz - c), (-hx + c, 0, hz), (hx - c, 0, hz), (hx, 0, hz - c), (hx, 0, -hz + c), (hx - c, 0, -hz), (gate / 2, 0, -hz)]
    dense = densify(path)
    boards = m.part("Boards", "White", color=(236, 236, 232))
    boards.add(extrude_path(dense, [(-0.25, -0.4), (0.25, -0.4), (0.25, 3.6), (-0.25, 3.6)]))
    kick = m.part("Kick", "Yellow", color=(230, 190, 40), collide="None", shadow=False)
    kick.add(extrude_path(stretch(dense, 0.2), [(-0.4, -0.2), (0.4, -0.2), (0.4, 0.8), (-0.4, 0.8)]))
    cap = m.part("Cap", "Blue", color=(34, 84, 160), collide="None", shadow=False)
    cap.add(extrude_path(stretch(dense, 0.2), [(-0.45, 3.45), (0.45, 3.45), (0.45, 3.85), (-0.45, 3.85)]))
    m.collide("Ice", (0, 0.3, 0), (2 * ix, 0.6, 2 * (iz - ic)))
    m.collide("Ice", (0, 0.3, 0), (2 * (ix - ic), 0.6, 2 * iz))
    shift = ic / 4
    for sx in (-1, 1):
        for sz in (-1, 1):
            a = (sx * (ix - ic - shift), 0.3, sz * (iz - shift))
            b = (sx * (ix - shift), 0.3, sz * (iz - ic - shift))
            m.collide_beam("Ice", a, b, ic / math.sqrt(2), 0.6)
    for a, b in zip(path, path[1:]):
        x0, _, z0 = a
        x1, _, z1 = b
        span = math.hypot(x1 - x0, z1 - z0)
        dx, dz = (x1 - x0) * 0.07 / span, (z1 - z0) * 0.07 / span
        m.collide_beam("Boards", (x0 - dx, 1.85, z0 - dz), (x1 + dx, 1.85, z1 + dz), 0.62, 4)
    m.marker("Surface", (0, 0.6, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Gate", (0, 0, -hz), look=(0, 0, 1))


@model
def AcidVat(m):
    acid_vat(m)


@model
def PaddockFence(m):
    posts = m.part("Posts", "SteelDark")
    posts.add(box((-7.6, 8.0, 0), (1.2, 16.0, 1.2)))
    posts.add(box((-7.6, 0.4, 0), (2.4, 0.8, 2.4)))
    rails = m.part("Mesh", "Steel", material="Metal", color=(120, 124, 128))
    for y in (1.0, 8.0, 15.4):
        rails.add(box((0.4, y, 0), (16.0, 0.5, 0.5)))
    for i in range(15):
        x = -6.6 + i * 1.0 + 0.4
        rails.add(box((x, 8.2, 0), (0.22, 14.6, 0.22)))
    sign = m.part("Sign", "Yellow", collide="None", shadow=False)
    sign.add(box((0.4, 11.5, -0.45), (3.6, 2.4, 0.3)))
    m.collide("Mesh", (0, 8, 0), (16.4, 16, 1.0))
    m.marker("Start", (-8, 0, 0), look=(1, 0, 0))
    m.marker("End", (8, 0, 0), look=(1, 0, 0))


@model
def PaddockGate(m):
    pillars = m.part("Pillars", "Concrete")
    for sx in (-1, 1):
        pillars.add(box((sx * 14.2, 9.0, 0), (3.2, 18.0, 3.2), bevel=0.15))
    pillars.add(box((0, 18.6, 0), (31.6, 2.0, 2.6), bevel=0.15))
    stripes = m.part("Stripes", "Yellow", collide="None", shadow=False)
    for i in range(8):
        stripes.add(box((-12.25 + i * 3.5, 18.6, -1.38), (1.6, 1.6, 0.3), rot=(0, 0, 35)))
    for name, sign in (("LeafL", -1), ("LeafR", 1)):
        hinge = sign * 12.4
        leaf = m.part(name, "SteelDark", material="Metal", color=(70, 74, 80), collide="Boxes", motion="Hinge", axis=(0, -sign, 0), pivot=(hinge, 0, 0), travel=100)
        leaf.add(box((sign * 6.3, 1.4, 0), (12.0, 0.8, 0.8)))
        leaf.add(box((sign * 6.3, 15.4, 0), (12.0, 0.8, 0.8)))
        leaf.add(box((sign * 6.3, 8.4, 0), (12.0, 0.6, 0.6)))
        leaf.add(box((sign * 12.0, 8.4, 0), (0.9, 15.0, 0.9)))
        leaf.add(box((sign * 0.6, 8.4, 0), (0.9, 15.0, 0.9)))
        for k in range(10):
            x = sign * (1.6 + k * 1.0)
            leaf.add(box((x, 8.4, 0), (0.26, 13.6, 0.26)))
        leaf.add(box((sign * 6.3, 4.9, 0), (12.0, 0.5, 0.5)))
        leaf.add(box((sign * 6.3, 11.9, 0), (12.0, 0.5, 0.5)))
        m.collide(name, (sign * 6.3, 8.4, 0), (12.0, 14.8, 0.8))
    for sx in (-1, 1):
        m.collide("Pillars", (sx * 14.2, 9, 0), (3.2, 18, 3.2))
    m.collide("Pillars", (0, 18.6, 0), (31.6, 2, 2.6))
    m.marker("Gate", (0, 0, 0))
    m.marker("Control", (18.0, 0, -4.0))


@model
def PenFence(m):
    wood = m.part("Fence", "Wood", color=(140, 104, 66))
    wood.add(box((-5.6, 3.0, 0), (0.8, 6.0, 0.8)))
    for y in (1.6, 3.3, 5.0):
        wood.add(box((0.4, y, 0.05), (12.0, 0.6, 0.35)))
    m.collide("Fence", (0, 3, 0), (12.4, 6, 0.8))
    m.marker("Start", (-6, 0, 0), look=(1, 0, 0))
    m.marker("End", (6, 0, 0), look=(1, 0, 0))


def headstone_base(part, width, depth):
    part.add(box((0, 0.3, 0), (width + 0.8, 0.6, depth + 0.8)))


@model
def Headstone1(m):
    stone = m.part("Stone", "Granite", color=(150, 150, 148))
    headstone_base(stone, 3.0, 0.9)
    stone.add(prism([(-1.5, 0.5)] + [(math.cos(math.pi * (1 - i / 12)) * 1.5, 3.4 + math.sin(math.pi * (1 - i / 12)) * 1.5) for i in range(13)] + [(1.5, 0.5)], -0.4, 0.4, axis="Z"))
    m.collide("Stone", (0, 2.4, 0), (3.0, 4.8, 0.8))
    m.marker("Name", (0, 2.6, -0.42))


@model
def Headstone2(m):
    stone = m.part("Stone", "Stone", material="Slate", color=(118, 118, 120))
    headstone_base(stone, 3.4, 0.9)
    stone.add(prism([(-1.7, 0.5), (1.7, 0.5), (1.7, 3.4), (1.2, 3.4), (1.2, 3.9), (0.5, 4.4), (-0.5, 4.4), (-1.2, 3.9), (-1.2, 3.4), (-1.7, 3.4)], -0.4, 0.4, axis="Z"))
    m.collide("Stone", (0, 2.2, 0), (3.4, 4.4, 0.8))
    m.marker("Name", (0, 2.3, -0.42))


@model
def Headstone3(m):
    stone = m.part("Stone", "Granite", color=(170, 168, 160))
    headstone_base(stone, 2.6, 0.8)
    stone.add(prism([(-1.3, 0.5)] + [(math.cos(math.pi * (1 - i / 10)) * 1.3, 2.2 + math.sin(math.pi * (1 - i / 10)) * 0.9) for i in range(11)] + [(1.3, 0.5)], -0.35, 0.35, axis="Z", rot=(-6, 0, 3)))
    m.collide("Stone", (0, 1.7, 0), (2.6, 3.2, 0.8))
    m.marker("Name", (0, 1.8, -0.4))


@model
def GraveMound(m):
    dirt = m.part("Dirt", "Dirt", color=(90, 70, 50), collide="Boxes")
    dirt.add(sphere((0, 0.0, 0), 1.0, subdiv=2, scale=(2.0, 1.2, 4.0)))
    dirt.cut(box((0, -1.0, 0), (5.0, 2.0, 9.0)))
    m.collide("Dirt", (0, 0.5, 0), (3.6, 1.0, 7.6))
    m.marker("Rise", (0, 0.2, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def GraveFence(m):
    iron = m.part("Fence", "SteelDark", material="Metal", color=(30, 30, 34))
    iron.add(box((-5.7, 2.4, 0), (0.5, 4.8, 0.5)))
    iron.add(sphere((-5.7, 4.85, 0), 0.4, subdiv=2))
    for y in (0.9, 3.4):
        iron.add(box((0.25, y, 0), (11.9, 0.2, 0.26)))
    for i in range(14):
        x = -4.9 + i * 0.8
        iron.add(box((x, 2.25, 0), (0.14, 2.8, 0.14)))
        iron.add(lathe([(0.3, 3.36), (0.0, 4.3)], center=(x, 0, 0), seg=4, rot=(0, 45, 0)))
    m.collide("Fence", (0, 2.4, 0), (12, 4.8, 0.6))
    m.marker("Start", (-6, 0, 0), look=(1, 0, 0))
    m.marker("End", (6, 0, 0), look=(1, 0, 0))


@model
def BearDen(m):
    bear_den(m)


@model
def BullShelter(m):
    bull_shelter(m)


@model
def GorillaHabitat(m):
    gorilla_habitat(m)
