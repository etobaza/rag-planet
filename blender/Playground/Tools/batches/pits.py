import math
import random

from propkit import beam, box, cyl, extrude_path, ladder, lathe, model, prism, railing, ring, rock, rod, sphere, sweep, torus


def shell(part, width, depth, height, wall, floor_thickness, top=0.0):
    part.add(box((0, top - height / 2, 0), (width + wall * 2, height, depth + wall * 2)))
    part.cut(box((0, top - height / 2 + floor_thickness / 2 + 0.5, 0), (width, height - floor_thickness + 1.0, depth)))


def coping(part, width, depth, band, height, top=0.4):
    part.add(box((0, top - height / 2, 0), (width + band * 2, height, depth + band * 2)))
    part.cut(box((0, top - height / 2, 0), (width - 0.6, height + 1.0, depth - 0.6)))


def pool_ladder(part, x, z, inward, bottom=-6.0):
    side = (inward[1], 0, -inward[0])
    for s in (-1, 1):
        ox, oz = x + side[0] * s * 0.9, z + side[2] * s * 0.9
        part.add(sweep([(ox + inward[0] * 0.45, bottom, oz + inward[1] * 0.45), (ox + inward[0] * 0.45, 2.2, oz + inward[1] * 0.45), (ox, 3.0, oz), (ox - inward[0] * 0.9, 3.0, oz - inward[1] * 0.9), (ox - inward[0] * 1.2, 2.4, oz - inward[1] * 1.2), (ox - inward[0] * 1.2, 0.2, oz - inward[1] * 1.2)], 0.14, sides=8))
    for i in range(5):
        y = bottom + 0.8 + i * 1.1
        a = (x - side[0] * 0.9 + inward[0] * 0.45, y, z - side[2] * 0.9 + inward[1] * 0.45)
        b = (x + side[0] * 0.9 + inward[0] * 0.45, y, z + side[2] * 0.9 + inward[1] * 0.45)
        part.add(box(((a[0] + b[0]) / 2, y, (a[2] + b[2]) / 2), (abs(b[0] - a[0]) + 0.3 if abs(b[0] - a[0]) > 0.1 else 0.5, 0.16, abs(b[2] - a[2]) + 0.3 if abs(b[2] - a[2]) > 0.1 else 0.5)))


@model
def DeepPool(m):
    width, depth, deep = 56.0, 80.0, 26.0
    tiles = m.part("Shell", "White", material="CeramicTiles", color=(196, 224, 230))
    shell(tiles, width, depth, deep + 0.6, 2.0, 0.6, top=0.0)
    stone = m.part("Coping", "Granite", color=(214, 210, 200))
    coping(stone, width, depth, 3.0, 0.8, top=0.4)
    lines = m.part("Lines", "Blue", color=(28, 70, 130), collide="None", shadow=False)
    for index in range(5):
        x = -20.0 + index * 10.0
        lines.add(box((x, -deep + 0.1, 0), (0.8, 0.3, depth - 8.0)))
    water = m.part("Water", "Water", color=(130, 200, 215), collide="None", transparency=0.35, shadow=False)
    water.add(box((0, -1.4, 0), (width - 0.3, 0.4, depth - 0.3)))
    ladders = m.part("Ladders", "Chrome", collide="None", shadow=False)
    exits = [(-width / 2, -20.0, (1, 0)), (-width / 2, 20.0, (1, 0)), (width / 2, -20.0, (-1, 0)), (width / 2, 20.0, (-1, 0))]
    for x, z, inward in exits:
        pool_ladder(ladders, x + inward[0] * 0.05, z, inward)
    m.collide("Shell", (0, -deep - 0.3, 0), (width + 4, 0.6, depth + 4))
    for sx in (-1, 1):
        m.collide("Shell", (sx * (width / 2 + 1), -deep / 2, 0), (2, deep, depth + 4))
    for sz in (-1, 1):
        m.collide("Shell", (0, -deep / 2, sz * (depth / 2 + 1)), (width + 4, deep, 2))
    for sx in (-1, 1):
        m.collide("Coping", (sx * (width / 2 + 1.35), 0.0, 0), (3.3, 0.8, depth + 6))
    for sz in (-1, 1):
        m.collide("Coping", (0, 0.0, sz * (depth / 2 + 1.35)), (width, 0.8, 3.3))
    m.meta["Hole"] = (width + 4.0, depth + 4.0)
    m.meta["Depth"] = deep
    m.marker("Water", (0, -1.2, 0), look=(0, 1, 0), up=(0, 0, -1))
    for index, (x, z, inward) in enumerate(exits):
        m.marker(f"Exit{index + 1}", (x - inward[0] * 1.6, 0.4, z), look=(-inward[0], 0, -inward[1]))


@model
def SharkTank(m):
    half = 32.0
    height = 16.0
    base = m.part("Base", "Concrete")
    base.add(box((0, 0.4, 0), (half * 2 + 3.0, 0.8, half * 2 + 3.0)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.45, shadow=False)
    for sz in (-1, 1):
        glass.add(box((0, 8.6, sz * half), (half * 2, height - 0.6 - 0.2, 0.6)))
    for sx in (-1, 1):
        glass.add(box((sx * half, 8.6, 0), (0.6, height - 0.6 - 0.2, half * 2 - 1.0)))
    frame = m.part("Frame", "SteelDark")
    for i in range(5):
        p = -half + i * 16.0
        for sz in (-1, 1):
            frame.add(box((p, 8.6, sz * half), (1.2, height + 0.6, 1.2)))
        if 0 < i < 4:
            for sx in (-1, 1):
                frame.add(box((sx * half, 8.6, p), (1.2, height + 0.6, 1.2)))
    for sz in (-1, 1):
        frame.add(box((0, 1.1, sz * half), (half * 2 + 1.2, 0.8, 1.4)))
    for sx in (-1, 1):
        frame.add(box((sx * half, 1.1, 0), (1.4, 0.8, half * 2 + 1.2)))
    walk = m.part("Walkway", "Plate")
    for sz in (-1, 1):
        walk.add(box((0, height + 0.85, sz * (half + 0.9)), (half * 2 + 5.0, 0.5, 3.4)))
    for sx in (-1, 1):
        walk.add(box((sx * (half + 0.9), height + 0.85, 0), (3.4, 0.5, half * 2 - 2.0)))
    steps = m.part("Steps", "Plate")
    rise = height + 1.1
    count = 21
    for i in range(count):
        top = rise * (i + 1) / count
        x = -half + 6.0 + i * 1.1
        steps.add(box((x, top / 2, -half - 4.2), (1.2, top, 3.6)))
    rails = m.part("Rails", "Yellow", shadow=False)
    edge = half + 2.5
    rails.add(railing([(-edge, height + 1.1, -edge), (edge, height + 1.1, -edge), (edge, height + 1.1, edge), (-edge, height + 1.1, edge)], height=3.2, spacing=5.0, closed=True))
    water = m.part("Water", "Water", color=(120, 180, 190), collide="None", transparency=0.35, shadow=False)
    water.add(box((0, 14.6, 0), (half * 2 - 0.9, 0.4, half * 2 - 1.9)))
    m.collide("Base", (0, 0.4, 0), (half * 2 + 3, 0.8, half * 2 + 3))
    for sz in (-1, 1):
        m.collide("Frame", (0, 8.6, sz * half), (half * 2 + 1.2, height + 0.6, 1.2))
        m.collide("Walkway", (0, height + 0.85, sz * (half + 0.9)), (half * 2 + 5, 0.5, 3.4))
        m.collide("Rails", (0, height + 2.7, sz * edge), (edge * 2, 3.2, 0.3))
    for sx in (-1, 1):
        m.collide("Frame", (sx * half, 8.6, 0), (1.2, height + 0.6, half * 2))
        m.collide("Walkway", (sx * (half + 0.9), height + 0.85, 0), (3.4, 0.5, half * 2 - 2))
        m.collide("Rails", (sx * edge, height + 2.7, 0), (0.3, 3.2, edge * 2))
    m.collide_beam("Steps", (-half + 5.4, 0.8, -half - 4.2), (-half + 6.0 + count * 1.1, rise, -half - 4.2), 3.6, 0.6)
    m.marker("Water", (0, 14.8, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Exit", (-half + 6.0 + count * 1.1 + 1.0, rise, -half - 1.0))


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
    width, depth, deep = 40.0, 32.0, 8.0
    banks = m.part("Banks", "Mud", color=(92, 78, 54))
    banks.add(box((0, -deep / 2 - 0.3, 0), (width + 8.0, deep + 0.6, depth + 8.0)))
    banks.cut(prism([(-width / 2 + 5.0, -deep), (width / 2 - 5.0, -deep), (width / 2 + 0.5, 1.0), (-width / 2 - 0.5, 1.0)], -depth / 2 + 4.0, depth / 2 - 4.0, axis="Z", split=False))
    banks.cut(prism([(-depth / 2 + 4.0, -deep), (depth / 2 - 4.0, -deep), (depth / 2 + 0.5, 1.0), (-depth / 2 - 0.5, 1.0)], -width / 2 + 5.0, width / 2 - 5.0, axis="X", split=False))
    stones = m.part("Rocks", "Rock", color=(110, 104, 94), collide="None")
    bank_rocks(stones, width + 2.0, depth + 2.0, 7, 26)
    water = m.part("Water", "Water", color=(150, 150, 100), collide="None", transparency=0.15, shadow=False)
    water.add(box((0, -2.2, 0), (width - 2.0, 0.4, depth - 2.0)))
    logs = m.part("Logs", "Bark", collide="None")
    logs.add(cyl((-6.0, -2.0, 4.0), 0.9, 9.0, axis=(1, 0, 0.35), seg=10))
    logs.add(cyl((9.0, -1.95, -6.0), 0.8, 7.0, axis=(0.4, 0, 1), seg=10))
    reeds = m.part("Reeds", "Green", color=(88, 112, 56), collide="None", shadow=False)
    rng = random.Random(3)
    for i in range(18):
        angle = rng.uniform(0, 2 * math.pi)
        x = math.cos(angle) * (width / 2 - 1.0)
        z = math.sin(angle) * (depth / 2 - 1.0)
        reeds.add(lathe([(0.18, -0.6), (0.0, rng.uniform(2.2, 3.6))], center=(x, 0, z), seg=5))
    m.collide("Banks", (0, -deep - 0.15, 0), (width, 0.3, depth))
    for sx in (-1, 1):
        m.collide("Banks", (sx * (width / 2 - 2.6), -deep / 2, 0), (12.0, 0.6, depth), rot=(0, 0, sx * 55))
    for sz in (-1, 1):
        m.collide("Banks", (0, -deep / 2, sz * (depth / 2 - 2.6)), (width, 0.6, 12.0), rot=(sz * -55, 0, 0))
    m.meta["Hole"] = (width + 8.0, depth + 8.0)
    m.meta["Depth"] = deep
    m.marker("Water", (0, -2.0, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Exit1", (-width / 2 - 2.0, 0.2, 0), look=(-1, 0, 0))
    m.marker("Exit2", (width / 2 + 2.0, 0.2, 0), look=(1, 0, 0))


@model
def SpiderPit(m):
    width, depth, deep = 82.0, 40.0, 16.0
    concrete = m.part("Shell", "ConcreteDark", color=(112, 110, 104))
    shell(concrete, width, depth, deep + 0.6, 2.0, 0.6)
    dirt = m.part("Floor", "Dirt", color=(78, 64, 48))
    dirt.add(box((0, -deep + 0.2, 0), (width - 0.4, 0.8, depth - 0.4)))
    rim = m.part("Rim", "Concrete")
    coping(rim, width, depth, 3.0, 0.8, top=0.4)
    posts = m.part("WebPosts", "Bark", color=(84, 64, 46))
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (width / 2 + 1.5), sz * (depth / 2 + 1.5)
            posts.add(cyl((x, 4.0, z), 0.7, 8.0, seg=10))
            posts.add(cyl((x, 7.6, z), 0.9, 0.5, seg=10))
    hooks = m.part("Hooks", "SteelDark", collide="None", shadow=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (width / 2 + 1.5), sz * (depth / 2 + 1.5)
            hooks.add(torus((x - sx * 0.85, 7.0, z), 0.4, 0.12, axis=(0, 0, 1), seg=12, sides=6))
    ladder_part = m.part("Ladder", "Steel", collide="Boxes", shadow=False)
    ladder_part.add(ladder((0, -deep + 0.4, -depth / 2 + 0.55), deep + 3.0, width=2.2, facing=(0, 0, 1)))
    m.collide("Shell", (0, -deep - 0.3, 0), (width + 4, 0.6, depth + 4))
    for sx in (-1, 1):
        m.collide("Shell", (sx * (width / 2 + 1), -deep / 2, 0), (2, deep, depth + 4))
    for sz in (-1, 1):
        m.collide("Shell", (0, -deep / 2, sz * (depth / 2 + 1)), (width + 4, deep, 2))
    m.collide("Floor", (0, -deep + 0.2, 0), (width - 0.4, 0.8, depth - 0.4))
    for sx in (-1, 1):
        m.collide("Rim", (sx * (width / 2 + 1.35), 0.0, 0), (3.3, 0.8, depth + 6))
    for sz in (-1, 1):
        m.collide("Rim", (0, 0.0, sz * (depth / 2 + 1.35)), (width, 0.8, 3.3))
    m.collide("Ladder", (0, -deep / 2 + 1.5, -depth / 2 + 0.35), (2.4, deep + 3, 0.4))
    m.meta["Hole"] = (width + 4.0, depth + 4.0)
    m.meta["Depth"] = deep
    m.marker("Web", (0, -4.0, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Exit", (0, 0.4, -depth / 2 - 1.6), look=(0, 0, -1))
    for index, (sx, sz) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        m.marker(f"Post{index + 1}", (sx * (width / 2 + 0.65), 7.0, sz * (depth / 2 + 1.5)))


@model
def SnakeTrench(m):
    length, width, deep = 56.0, 10.0, 8.0
    earth = m.part("Earth", "Dirt", color=(96, 74, 52))
    earth.add(box((0, -deep / 2 - 0.3, 0), (length + 4.0, deep + 0.6, width + 4.0)))
    earth.cut(box((0, -deep / 2 + 0.5, 0), (length, deep + 1.0, width)))
    earth.add(box((0, -deep - 0.15, 0), (length - 0.1, 0.3, width - 0.1)))
    shoring = m.part("Shoring", "WoodDark", material="WoodPlanks", color=(110, 84, 58))
    for sz in (-1, 1):
        shoring.add(box((0, -deep / 2 + 0.2, sz * (width / 2 - 0.25)), (length - 0.2, deep - 0.4, 0.6)))
        for i in range(8):
            x = -length / 2 + 3.5 + i * 7.0
            shoring.add(box((x, -deep / 2 + 0.6, sz * (width / 2 - 0.75)), (0.9, deep + 1.2, 0.6)))
    for i in range(4):
        x = -length / 2 + 7.0 + i * 14.0
        shoring.add(box((x, -1.4, 0), (0.8, 0.8, width - 0.8)))
    ramp = m.part("Ramp", "Dirt", color=(104, 82, 58))
    ramp.add(prism([(length / 2 - 14.0, -deep - 0.1), (length / 2 - 0.4, -deep - 0.1), (length / 2 - 0.4, -0.05)], -width / 2 + 0.7, width / 2 - 0.7, axis="Z"))
    m.collide("Earth", (0, -deep - 0.15, 0), (length, 0.3, width))
    for sz in (-1, 1):
        m.collide("Shoring", (0, -deep / 2, sz * (width / 2 - 0.25)), (length, deep, 0.6))
    for sx in (-1, 1):
        m.collide("Earth", (sx * (length / 2 + 1.0), -deep / 2, 0), (2.0, deep, width))
    m.collide_beam("Ramp", (length / 2 - 14.0, -deep - 0.05, 0), (length / 2 - 0.4, -0.05, 0), width - 1.4, 0.4)
    m.meta["Hole"] = (length + 4.0, width + 4.0)
    m.meta["Depth"] = deep
    m.marker("Den", (-length / 2 + 4.0, -deep, 0))
    m.marker("Exit", (length / 2 + 1.0, 0.0, 0), look=(1, 0, 0))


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
    width, depth = 24.0, 108.0
    rim = m.part("Rim", "Stone", material="Basalt", color=(58, 54, 52))
    rim.add(box((0, 0.6, 0), (width + 4.0, 1.2, depth + 4.0)))
    rim.cut(box((0, 1.0, 0), (width, 1.2, depth)))
    rocks = m.part("Rocks", "Stone", material="Basalt", color=(52, 46, 44), collide="None")
    bank_rocks(rocks, width + 6.0, depth + 6.0, 21, 40, size=(3.2, 2.0, 2.6))
    lava = m.part("Lava", "Neon", material="Neon", color=(255, 150, 52), collide="None", shadow=False)
    lava.add(box((0, 0.55, 0), (width - 0.3, 0.3, depth - 0.3)))
    crust = m.part("Crust", "Stone", material="CrackedLava", color=(64, 44, 36), collide="None", shadow=False)
    scatter_plates(crust, width, depth, 0.6, 5, 22)
    m.collide("Rim", (0, 0.2, 0), (width, 0.4, depth))
    for sx in (-1, 1):
        m.collide("Rim", (sx * (width / 2 + 1), 0.6, 0), (2, 1.2, depth + 4))
    for sz in (-1, 1):
        m.collide("Rim", (0, 0.6, sz * (depth / 2 + 1)), (width, 1.2, 2))
    m.marker("Surface", (0, 0.7, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def QuicksandBed(m):
    size = 44.0
    rim = m.part("Rim", "Sand", material="Sandstone", color=(176, 156, 120))
    rim.add(box((0, 0.5, 0), (size + 4.0, 1.0, size + 4.0)))
    rim.cut(box((0, 0.9, 0), (size, 1.2, size)))
    sand = m.part("Sand", "Sand", color=(150, 132, 100), collide="None", shadow=False)
    sand.add(box((0, 0.55, 0), (size - 0.3, 0.3, size - 0.3)))
    for i in range(5):
        sand.add(ring((0, 0.7, 0), 4.0 + i * 3.6, 3.4 + i * 3.6, 0.3, seg=40))
    reeds = m.part("Reeds", "Green", color=(110, 120, 64), collide="None", shadow=False)
    rng = random.Random(9)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(6):
                angle = k * math.pi / 3
                x = sx * (size / 2 + 1.0) + math.cos(angle) * 0.75
                z = sz * (size / 2 + 1.0) + math.sin(angle) * 0.75
                reeds.add(lathe([(0.16, 0.8), (0.0, rng.uniform(2.6, 4.2))], center=(x, 0, z), seg=5))
    m.collide("Rim", (0, 0.05, 0), (size, 0.1, size))
    for sx in (-1, 1):
        m.collide("Rim", (sx * (size / 2 + 1), 0.5, 0), (2, 1.0, size + 4))
    for sz in (-1, 1):
        m.collide("Rim", (0, 0.5, sz * (size / 2 + 1)), (size, 1.0, 2))
    m.marker("Surface", (0, 0.7, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def HoneyBed(m):
    size = 44.0
    frame = m.part("Frame", "Wood", material="WoodPlanks", color=(150, 108, 64))
    frame.add(box((0, 0.6, 0), (size + 4.0, 1.2, size + 4.0)))
    frame.cut(box((0, 1.0, 0), (size, 1.2, size)))
    honey = m.part("Honey", "Yellow", material="SmoothPlastic", color=(214, 140, 22), collide="None", transparency=0.1, shadow=False)
    honey.add(box((0, 0.6, 0), (size - 0.3, 0.3, size - 0.3)))
    comb = m.part("Comb", "Yellow", color=(236, 176, 48), collide="None")
    for sx in (-1, 1):
        for sz in (-1, 1):
            for k in range(4):
                angle = k * 1.2
                x = sx * (size / 2 + 1.0) + math.cos(angle) * 1.3 * (k > 0)
                z = sz * (size / 2 + 1.0) + math.sin(angle) * 1.3 * (k > 0)
                comb.add(cyl((x, 1.5 + (k == 0) * 0.6, z), 0.75, 1.4 + (k == 0) * 1.2, seg=6))
    drips = m.part("Drips", "Yellow", material="SmoothPlastic", color=(200, 122, 18), collide="None", shadow=False)
    for i in range(10):
        t = i / 10
        x = -size / 2 + 2 + t * (size - 4)
        drips.add(sphere((x, 0.9, -size / 2 + 1.8), 0.55, subdiv=1, scale=(1.4, 0.7, 1.0)))
        drips.add(sphere((x + 1.5, 0.9, size / 2 - 1.8), 0.55, subdiv=1, scale=(1.4, 0.7, 1.0)))
    m.collide("Frame", (0, 0.1, 0), (size, 0.2, size))
    for sx in (-1, 1):
        m.collide("Frame", (sx * (size / 2 + 1), 0.6, 0), (2, 1.2, size + 4))
    for sz in (-1, 1):
        m.collide("Frame", (0, 0.6, sz * (size / 2 + 1)), (size, 1.2, 2))
    m.marker("Surface", (0, 0.75, 0), look=(0, 1, 0), up=(0, 0, -1))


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
    gate = 6.0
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
    m.collide("Ice", (0, 0.3, 0), (width, 0.6, depth))
    m.collide("Boards", (0, 1.9, hz), (width, 3.8, 0.6))
    m.collide("Boards", (-hx, 1.9, 0), (0.6, 3.8, depth))
    m.collide("Boards", (hx, 1.9, 0), (0.6, 3.8, depth))
    for sx in (-1, 1):
        m.collide("Boards", (sx * (hx + gate / 2) / 2, 1.9, -hz), (hx - gate / 2, 3.8, 0.6))
    m.marker("Surface", (0, 0.6, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Gate", (0, 0, -hz), look=(0, 0, 1))


@model
def AcidVat(m):
    width, depth = 44.0, 28.0
    vat = m.part("Vat", "Steel", material="DiamondPlate", color=(120, 126, 120))
    vat.add(box((0, 0.6, 0), (width + 3.0, 1.2, depth + 3.0)))
    vat.cut(box((0, 1.0, 0), (width, 1.2, depth)))
    acid = m.part("Acid", "Green", material="SmoothPlastic", color=(226, 236, 170), collide="None", transparency=0.15, shadow=False)
    acid.add(box((0, 0.55, 0), (width - 0.3, 0.3, depth - 0.3)))
    foam = m.part("Foam", "White", color=(238, 248, 218), collide="None", shadow=False)
    rng = random.Random(14)
    for i in range(16):
        foam.add(sphere((rng.uniform(-width / 2 + 2, width / 2 - 2), 0.7, rng.uniform(-depth / 2 + 2, depth / 2 - 2)), rng.uniform(0.5, 1.1), subdiv=1, scale=(1.0, 0.35, 1.0)))
    posts = m.part("Posts", "Yellow")
    stripes = m.part("PostStripes", "Black", collide="None", shadow=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (width / 2 + 0.8), sz * (depth / 2 + 0.8)
            posts.add(cyl((x, 2.6, z), 0.45, 2.8, seg=12))
            for y in (1.9, 3.1):
                stripes.add(ring((x, y, z), 0.6, 0.35, 0.4, seg=12))
    rails = m.part("Rails", "Yellow", shadow=False)
    for sz in (-1, 1):
        rails.add(railing([(-width / 2 + 3.0, 1.2, sz * (depth / 2 + 0.8)), (width / 2 - 3.0, 1.2, sz * (depth / 2 + 0.8))], height=3.0, spacing=6.0))
    drums = m.part("Drums", "Green", color=(52, 120, 60))
    for x, z in ((-width / 2 - 3.6, -4.0), (-width / 2 - 3.6, 0.0), (width / 2 + 3.6, 3.0)):
        drums.add(lathe([(0, 0.0), (1.25, 0.0), (1.4, 0.12), (1.4, 3.88), (1.25, 4.0), (0, 4.0)], center=(x, 0, z), seg=16))
    m.collide("Vat", (0, 0.2, 0), (width, 0.4, depth))
    for sx in (-1, 1):
        m.collide("Vat", (sx * (width / 2 + 0.75), 0.6, 0), (1.5, 1.2, depth + 3))
    for sz in (-1, 1):
        m.collide("Vat", (0, 0.6, sz * (depth / 2 + 0.75)), (width, 1.2, 1.5))
        m.collide("Rails", (0, 2.7, sz * (depth / 2 + 0.8)), (width - 6, 3.0, 0.3))
    for x, z in ((-width / 2 - 3.6, -4.0), (-width / 2 - 3.6, 0.0), (width / 2 + 3.6, 3.0)):
        m.collide("Drums", (x, 2.0, z), (2.8, 4.0, 2.8))
    m.marker("Surface", (0, 0.7, 0), look=(0, 1, 0), up=(0, 0, -1))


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
