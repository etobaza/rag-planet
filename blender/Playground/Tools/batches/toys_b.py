import math

from propkit import beam, box, cyl, lathe, model, prism, ring, rock, rod, span, sphere, sweep, torus, wheel


def shrink(points, distance, floor=None):
    count = len(points)
    area = sum(points[k][0] * points[(k + 1) % count][1] - points[(k + 1) % count][0] * points[k][1] for k in range(count))
    lines = []
    for i in range(count):
        ax, ay = points[i]
        bx, by = points[(i + 1) % count]
        dx, dy = bx - ax, by - ay
        length = math.hypot(dx, dy)
        nx, ny = -dy / length, dx / length
        if area < 0:
            nx, ny = -nx, -ny
        lines.append((ax + nx * distance, ay + ny * distance, dx, dy))
    result = []
    for i in range(count):
        x1, y1, dx1, dy1 = lines[i - 1]
        x2, y2, dx2, dy2 = lines[i]
        det = dx1 * dy2 - dy1 * dx2
        t = ((x2 - x1) * dy2 - (y2 - y1) * dx2) / det
        result.append((x1 + dx1 * t, y1 + dy1 * t))
    if floor is not None:
        lowest = min(p[1] for p in result)
        result = [(x, floor if abs(y - lowest) < 1e-6 else y) for x, y in result]
    return result


def car_wheel(part, centre, radius, width, side):
    tire = lathe([(radius * 0.55, -width / 2), (radius * 0.9, -width / 2), (radius, -width * 0.3), (radius, width * 0.3), (radius * 0.9, width / 2), (radius * 0.55, width / 2)], center=centre, axis="X", seg=20, closed=True)
    hub = cyl((centre[0] + side * 0.05, centre[1], centre[2]), radius * 0.62, width * 0.7, axis="X", seg=20)
    cap = cyl((centre[0] + side * 0.2, centre[1], centre[2]), radius * 0.25, width * 0.7, axis="X", seg=12)
    part.add(tire, hub, cap)


@model
def Rocket(m):
    body = m.part("Body", "White")
    body.add(cyl((0, 7.8, 0), 1.6, 10.6, seg=24))
    body.add(ring((0, 2.9, 0), 1.75, 1.4, 0.6, seg=24))
    nose = m.part("Nose", "Red", color=(196, 44, 36))
    nose.add(lathe([(1.62, 12.9), (1.55, 14.2), (1.3, 15.5), (0.9, 16.6), (0.45, 17.3), (0, 17.7)], seg=24))
    nose.add(ring((0, 8.2, 0), 1.75, 1.4, 0.7, seg=24))
    for index in range(4):
        nose.add(prism([(1.45, 2.7), (3.6, 0.0), (3.6, 1.3), (1.45, 6.4)], -0.18, 0.18, axis="X", rot=(0, 45 + index * 90, 0)))
    nozzle = m.part("Nozzle", "SteelDark", shadow=False)
    nozzle.add(lathe([(0, 0.7), (1.3, 0.6), (1.2, 1.2), (1.0, 2.0), (0.9, 2.9), (0, 2.9)], seg=20))
    nozzle.cut(lathe([(0, 0.3), (1.1, 0.3), (0.95, 1.1), (0.5, 1.7), (0, 1.8)], seg=20))
    window = m.part("Window", "Glass", collide="None", transparency=0.2, shadow=False)
    window.add(cyl((0, 11.2, -1.55), 0.55, 0.5, axis="Z", seg=16))
    trim = m.part("Trim", "SteelDark", collide="None", shadow=False)
    trim.add(ring((0, 11.2, -1.75), 0.75, 0.5, 0.3, axis="Z", seg=16))
    m.collide("Body", (0, 8.5, 0), (3.2, 15, 3.2))
    m.collide("Nose", (0, 1.4, 0), (6.4, 2.8, 6.4))
    m.marker("Seat", (0, 9.2, -2.1))
    m.marker("Strap", (0, 7.2, -1.8))
    m.marker("Exhaust", (0, 0.4, 0), look=(0, -1, 0), up=(0, 0, -1))


@model
def RocketPad(m):
    pad = m.part("Pad", "Concrete")
    pad.add(box((0, 0.6, 0), (22, 1.2, 22), bevel=0.25))
    pad.add(box((0, 1.4, 0), (14, 0.6, 14), bevel=0.15))
    plate = m.part("Plate", "Plate", shadow=False)
    plate.add(cyl((0, 1.85, 0), 4.2, 0.5, seg=28))
    gantry = m.part("Gantry", "Orange", color=(204, 78, 36))
    gx = 8.5
    for sx in (-1, 1):
        for sz in (-1, 1):
            gantry.add(box((gx + sx * 1.6, 15.0, sz * 1.6), (0.7, 28.0, 0.7)))
    for level in range(1, 8):
        y = 1.6 + level * 3.6
        for sz in (-1, 1):
            gantry.add(box((gx, y, sz * 1.6), (3.9, 0.5, 0.5)))
        for sx in (-1, 1):
            gantry.add(box((gx + sx * 1.6, y, 0), (0.5, 0.5, 3.9)))
    gantry.add(box((gx, 29.1, 0), (4.6, 0.6, 4.6), bevel=0.1))
    gantry.add(box((gx, 1.9, 0), (4.6, 0.6, 4.6), bevel=0.1))
    deck = m.part("Decks", "Plate", shadow=False)
    for y in (9.2, 16.4, 23.6):
        deck.add(box((gx, y + 0.35, 0), (3.6, 0.2, 3.6)))
    arm = m.part("Arm", "Orange", color=(204, 78, 36), collide="Boxes", motion="Hinge", axis=(0, 1, 0), pivot=(gx - 1.6, 22.0, 0), travel=70)
    arm.add(box((gx - 4.2, 22.0, 0), (5.4, 0.8, 1.0), bevel=0.1))
    arm.add(cyl((gx - 1.6, 22.0, 0), 0.6, 1.6, seg=12))
    arm.add(box((gx - 6.7, 22.0, 0), (0.6, 1.8, 2.6), bevel=0.08))
    clamps = m.part("Clamps", "Yellow", shadow=False)
    for angle in (0, 90, 180, 270):
        rad = math.radians(angle)
        clamps.add(box((math.sin(rad) * 2.6, 2.4, math.cos(rad) * 2.6), (1.0, 1.6, 1.0), bevel=0.12, rot=(0, angle, 0)))
    m.collide("Pad", (0, 0.85, 0), (22, 1.7, 22))
    m.collide("Gantry", (gx, 15, 0), (4.0, 28, 4.0))
    m.collide("Arm", (gx - 4.2, 22, 0), (5.4, 0.8, 1))
    m.marker("Mount", (0, 2.1, 0))
    m.marker("Control", (14, 0, -10))


@model
def CrashCar(m):
    cabin = [(4.8, 3.3), (3.6, 5.3), (-0.8, 5.4), (-3.0, 3.3)]
    body = m.part("Body", "Yellow", color=(240, 196, 40))
    body.add(prism([(-7.0, 1.0), (7.0, 1.0), (7.15, 2.0), (6.9, 3.2), (4.8, 3.45), (-3.0, 3.45), (-6.6, 3.2), (-7.15, 2.2)], -3.4, 3.4, axis="X"))
    for z in (-4.4, 4.4):
        body.cut(cyl((0, 1.45, z), 1.75, 8, axis="X", seg=20))
    body.add(prism([(3.75, 5.0), (3.5, 5.48), (-0.9, 5.58), (-0.65, 5.1)], -3.1, 3.1, axis="X"))
    for sx in (-1, 1):
        body.add(beam((sx * 2.98, 3.3, 4.7), (sx * 2.98, 5.3, 3.55), 0.4, 0.4, up=(1, 0, 0)))
        body.add(box((sx * 2.98, 4.4, 0.75), (0.4, 2.3, 0.45)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.45, shadow=False)
    glass.add(prism(cabin, -2.95, 2.95, axis="X", split=False))
    trim = m.part("Trim", "Black", shadow=False)
    for z in (-7.25, 7.25):
        trim.add(box((0, 1.7, z), (6.6, 0.8, 0.6), bevel=0.15))
    for sx in (-1, 1):
        trim.add(box((sx * 3.42, 1.4, 0), (0.3, 0.5, 4.6)))
        trim.add(box((sx * 3.2, 3.8, -2.4), (0.7, 0.35, 0.6), bevel=0.08))
        trim.add(cyl((sx * 3.5, 2.6, -1.2), 0.5, 0.32, axis="X", seg=14))
        trim.add(cyl((sx * 3.5, 2.6, 2.6), 0.5, 0.32, axis="X", seg=14))
    trim.add(box((0, 2.35, -7.15), (3.0, 0.7, 0.3)))
    lamps = m.part("Lamps", "Neon", material="Neon", color=(255, 246, 220), collide="None", shadow=False)
    for sx in (-1, 1):
        lamps.add(box((sx * 2.5, 2.6, -7.05), (1.2, 0.5, 0.4)))
    tail = m.part("Tail", "Neon", material="Neon", color=(220, 30, 30), collide="None", shadow=False)
    for sx in (-1, 1):
        tail.add(box((sx * 2.6, 2.7, 7.05), (1.0, 0.45, 0.4)))
    seats = m.part("Seats", "Fabric", color=(50, 52, 58), collide="None", shadow=False)
    for sx in (-1.3, 1.3):
        seats.add(box((sx, 3.65, 0.4), (1.6, 0.6, 1.8)))
        seats.add(box((sx, 4.45, 1.3), (1.5, 1.5, 0.4), rot=(-10, 0, 0)))
    seats.add(box((0, 3.65, 3.0), (4.8, 0.6, 1.4)))
    seats.add(box((0, 3.8, -1.9), (5.0, 0.6, 0.7)))
    seats.add(torus((-1.3, 4.3, -1.3), 0.55, 0.1, axis=(0, 0.5, 0.86), seg=16, sides=6))
    wheels = {}
    for name, x, z in (("WheelFL", -3.05, -4.4), ("WheelFR", 3.05, -4.4), ("WheelRL", -3.05, 4.4), ("WheelRR", 3.05, 4.4)):
        part = m.part(name, "Rubber", collide="Boxes", motion="Spin", axis=(1, 0, 0), pivot=(x, 1.4, z), shadow=False)
        car_wheel(part, (x, 1.4, z), 1.4, 1.0, 1 if x > 0 else -1)
        m.collide(name, (x, 1.4, z), (1.0, 2.8, 2.8))
        wheels[name] = part
    m.collide("Body", (0, 2.2, 0), (6.8, 2.4, 14.2))
    m.collide("Body", (0, 4.4, 0.9), (6.0, 2.0, 7.2))
    m.marker("Seat", (-1.3, 3.6, 0.4))
    m.marker("Windscreen", (-1.3, 4.4, -2.3), look=(0, 0.35, -0.94))
    m.marker("Front", (0, 2.0, -7.6))


@model
def CrashWall(m):
    block = m.part("Block", "Concrete")
    block.add(box((0, 5.0, 1.8), (26, 10, 4.4), bevel=0.3))
    block.add(box((0, 0.4, 1.0), (28, 0.8, 7.0), bevel=0.15))
    pad = m.part("Pad", "Yellow", color=(242, 190, 30))
    for index in range(6):
        x = -10.0 + index * 4.0
        pad.add(cyl((x, 3.85, -1.85), 1.9, 6.1, seg=20, bevel=0.25))
    stripes = m.part("Stripes", "Black", collide="None", shadow=False)
    for index in range(7):
        x = -11.4 + index * 3.8
        stripes.add(box((x, 7.9, -0.5), (1.2, 1.8, 0.3), rot=(0, 0, 35)))
    for index in range(6):
        x = -10.0 + index * 4.0
        stripes.add(ring((x, 5.6, -1.85), 2.1, 1.8, 0.7, seg=20))
    m.collide("Block", (0, 5, 1.8), (26, 10, 4.4))
    m.collide("Pad", (0, 3.85, -1.85), (24, 6.1, 3.8))
    m.marker("Face", (0, 4.0, -3.9))


@model
def CrashRail(m):
    bed = m.part("Bed", "Paving", color=(150, 148, 142))
    bed.add(box((0, 0.25, 0), (12, 0.5, 32)))
    guide = m.part("Guide", "Steel")
    guide.add(box((0, 0.6, 0), (0.6, 0.4, 32)))
    guide.add(box((0, 0.95, 0), (0.35, 0.5, 32)))
    lines = m.part("Lines", "White", collide="None", shadow=False)
    for sx in (-1, 1):
        lines.add(box((sx * 5.4, 0.57, 0), (0.45, 0.16, 32)))
    for index in range(4):
        lines.add(box((0, 0.57, -12 + index * 8), (2.4, 0.16, 0.4)))
    m.collide("Bed", (0, 0.25, 0), (12, 0.5, 32))
    m.marker("Start", (0, 0.5, 16))
    m.marker("End", (0, 0.5, -16))


@model
def Train(m):
    chassis = m.part("Chassis", "SteelDark")
    chassis.add(box((0, 3.0, 0), (7.6, 1.2, 32), bevel=0.15))
    for z in (-10.0, 10.0):
        chassis.add(box((0, 2.0, z), (6.4, 1.2, 7.2)))
        for sx in (-1, 1):
            chassis.add(box((sx * 3.35, 1.6, z), (0.5, 1.4, 7.6)))
    for sx in (-1, 1):
        chassis.add(box((sx * 3.2, 2.0, 0), (0.6, 1.2, 8.0)))
    body = m.part("Body", "Blue", color=(28, 74, 140))
    body.add(box((0, 7.2, -11.6), (8.4, 7.4, 8.8), bevel=0.3))
    body.add(box((0, 6.6, 4.6), (7.2, 6.2, 23.8), bevel=0.3))
    body.add(box((0, 10.4, 4.6), (6.0, 1.4, 23.0), bevel=0.3))
    body.cut(box((0, 8.8, -16.2), (6.8, 2.4, 1.2)))
    for sx in (-1, 1):
        body.cut(box((sx * 4.3, 8.8, -11.2), (1.2, 2.4, 5.6)))
    cab_roof = m.part("Roof", "White")
    cab_roof.add(box((0, 11.25, -11.6), (8.6, 0.9, 9.0), bevel=0.3))
    cab_roof.add(box((0, 4.3, 0), (8.2, 0.7, 32.4)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.4, shadow=False)
    glass.add(box((0, 8.8, -11.6), (8.1, 2.5, 8.5)))
    wheels = m.part("Wheels", "Steel", shadow=False)
    for z in (-12.2, -7.8, 7.8, 12.2):
        for sx in (-1, 1):
            wheels.add(cyl((sx * 2.55, 1.4, z), 1.4, 0.5, axis="X", seg=18))
            wheels.add(cyl((sx * 2.25, 1.4, z), 1.55, 0.2, axis="X", seg=18))
        wheels.add(cyl((0, 1.4, z), 0.3, 5.2, axis="X", seg=10))
    plow = m.part("Plow", "Yellow")
    plow.add(prism([(-17.6, 0.5), (-16.0, 0.5), (-16.0, 3.6), (-16.6, 3.6)], -3.8, 3.8, axis="X"))
    plow.add(box((0, 3.0, 16.4), (6.0, 1.0, 1.0), bevel=0.15))
    plow_stripes = m.part("PlowStripes", "Black", collide="None", shadow=False)
    for index in range(4):
        x = -3.0 + index * 2.0
        plow_stripes.add(box((x, 2.0, -17.0), (0.9, 2.6, 0.6), rot=(-25, 0, 35)))
    lamps = m.part("Lamps", "Neon", material="Neon", color=(255, 244, 214), collide="None", shadow=False)
    for sx in (-1, 1):
        lamps.add(cyl((sx * 2.6, 5.6, -16.15), 0.5, 0.7, axis="Z", seg=14))
    lamps.add(cyl((0, 10.65, -16.15), 0.4, 0.7, axis="Z", seg=14))
    fittings = m.part("Fittings", "Steel", collide="None", shadow=False)
    fittings.add(cyl((0, 12.2, -9.6), 0.35, 1.2, seg=10))
    fittings.add(cyl((0.6, 12.85, -9.6), 0.3, 1.6, axis="X", seg=10))
    fittings.add(cyl((-1.6, 11.6, 8.0), 0.7, 1.6, seg=14))
    for sx in (-1, 1):
        fittings.add(box((sx * 3.7, 6.6, 4.6), (0.3, 0.5, 22.0)))
    m.collide("Chassis", (0, 2.6, 0), (7.6, 2.4, 32))
    m.collide("Body", (0, 7.6, -11.6), (8.6, 8.2, 9.0))
    m.collide("Body", (0, 7.0, 4.6), (7.2, 7.4, 23.8))
    m.collide("Plow", (0, 2.0, -16.8), (7.6, 3.0, 1.6))
    m.marker("Front", (0, 3.0, -18.0))
    m.marker("Horn", (0, 12.9, -9.6))
    m.marker("Seat", (-2.0, 7.0, -11.0))


@model
def TrainTrack(m):
    ballast = m.part("Ballast", "Rock", material="Pebble", color=(128, 124, 118))
    ballast.add(prism([(-6.0, 0.0), (6.0, 0.0), (4.4, 0.8), (-4.4, 0.8)], -16, 16, axis="Z"))
    sleepers = m.part("Sleepers", "WoodDark", color=(92, 72, 56))
    for index in range(16):
        sleepers.add(box((0, 0.85, -15.0 + index * 2.0), (8.6, 0.45, 1.0), bevel=0.06))
    rails = m.part("Rails", "Steel")
    for sx in (-1, 1):
        rails.add(prism([(-0.4, 0.98), (0.4, 0.98), (0.4, 1.18), (0.12, 1.3), (0.12, 1.5), (0.26, 1.55), (0.26, 1.85), (-0.26, 1.85), (-0.26, 1.55), (-0.12, 1.5), (-0.12, 1.3), (-0.4, 1.18)], -16, 16, axis="Z", center=(sx * 2.55, 0, 0)))
    m.collide("Ballast", (0, 0.5, 0), (10, 1.0, 32))
    m.marker("Start", (0, 1.85, 16))
    m.marker("End", (0, 1.85, -16))


def arch(outer, inner, segments=18):
    points = []
    for i in range(segments + 1):
        angle = math.pi * i / segments
        points.append((math.cos(angle) * outer, math.sin(angle) * outer))
    for i in range(segments, -1, -1):
        angle = math.pi * i / segments
        points.append((math.cos(angle) * inner, math.sin(angle) * inner))
    return points


@model
def TunnelShed(m):
    walls = m.part("Walls", "Brick")
    for sx in (-1, 1):
        walls.add(box((sx * 11.0, 6.0, 0), (2.2, 12.0, 44.0)))
        walls.add(box((sx * 11.3, 0.4, 0), (3.0, 0.8, 44.6)))
    roof = m.part("Roof", "Steel", material="CorrodedMetal", color=(120, 112, 104))
    roof.add(prism([(x, y + 11.6) for x, y in arch(12.4, 11.6)], -22.6, 22.6, axis="Z"))
    portal = m.part("Portal", "Concrete")
    for sz in (-1, 1):
        portal.add(prism([(x, y + 11.6) for x, y in arch(13.4, 10.0)], sz * 22.0 - 0.9, sz * 22.0 + 0.9, axis="Z"))
        for sx in (-1, 1):
            portal.add(box((sx * 11.5, 6.1, sz * 22.0), (3.8, 12.6, 1.8), bevel=0.15))
    m.collide("Walls", (-11, 6, 0), (2.2, 12, 44))
    m.collide("Walls", (11, 6, 0), (2.2, 12, 44))
    m.collide("Roof", (0, 23.6, 0), (12, 0.8, 45))
    for sx in (-1, 1):
        m.collide("Roof", (sx * 8.6, 20.2, 0), (7.4, 0.8, 45), rot=(0, 0, sx * -45))
    m.marker("Entry", (0, 1.4, -22.5), look=(0, 0, 1))
    m.marker("Exit", (0, 1.4, 22.5), look=(0, 0, 1))


@model
def TargetBoard(m):
    centre = (0, 10.0, 0)
    stand = m.part("Stand", "Wood")
    for sx in (-1, 1):
        stand.add(beam((sx * 6.0, 0.0, 2.6), (sx * 7.6, 10.0, 0.9), 0.8, 0.8, up=(1, 0, 0)))
        stand.add(beam((sx * 6.0, 0.0, -1.6), (sx * 7.6, 10.0, -0.1), 0.8, 0.8, up=(1, 0, 0)))
        stand.add(box((sx * 7.6, 10.0, 0.4), (1.2, 1.6, 2.6), bevel=0.12))
    stand.add(box((0, 2.0, 0.5), (13.0, 0.7, 0.7)))
    back = m.part("Back", "WoodDark", collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=centre, travel=8)
    back.add(cyl((0, 10.0, 0.25), 7.4, 0.5, axis="Z", seg=40))
    back.add(cyl(centre, 0.45, 14.4, axis="X", seg=12))
    colours = {1: "Red", 2: "White", 3: "Red", 4: "White", 5: "Red"}
    radii = [0, 1.4, 2.8, 4.2, 5.6, 7.0]
    for index in range(1, 6):
        inner = radii[index - 1] - 0.1 if index > 1 else 0
        outer = radii[index]
        front = 0.15 * (6 - index)
        part = m.part(f"Ring{index}", colours[index], collide="None", motion="Hinge", axis=(1, 0, 0), pivot=centre, travel=8, shadow=False)
        depth = front + 0.3
        piece = cyl((0, 10.0, 0.3 - depth / 2), outer, depth, axis="Z", seg=40) if index == 1 else ring((0, 10.0, 0.3 - depth / 2), outer, max(inner, 0.2), depth, axis="Z", seg=40)
        part.add(piece)
    m.collide("Back", (0, 10, 0), (14.8, 14.8, 1.4))
    m.collide("Stand", (0, 5, 0.5), (16, 10, 2.0))
    m.marker("Center", (0, 10.0, -1.0))
    m.marker("Hinge", centre, look=(1, 0, 0))


@model
def WreckingBall(m):
    hinge = (0, 41.0, 0)
    frame = m.part("Frame", "Yellow")
    for sx in (-1, 1):
        frame.add(beam((sx * 9.6, 0.6, -6.0), (sx * 9.6, 41.2, -0.95), 1.4, 1.4, up=(1, 0, 0)))
        frame.add(beam((sx * 9.6, 0.6, 6.0), (sx * 9.6, 41.2, 0.95), 1.4, 1.4, up=(1, 0, 0)))
        frame.add(box((sx * 9.6, 14.0, 0), (1.0, 1.0, 9.0)))
        frame.add(box((sx * 9.6, 41.4, 0), (2.4, 2.4, 4.2), bevel=0.15))
    frame.add(box((0, 42.4, 0), (21.6, 1.6, 2.0), bevel=0.15))
    footing = m.part("Footing", "Concrete")
    for sx in (-1, 1):
        footing.add(box((sx * 9.6, 0.5, 0), (3.6, 1.0, 14.6), bevel=0.15))
    chain = m.part("Chain", "SteelDark", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=75, shadow=False)
    chain.add(cyl(hinge, 0.7, 2.6, axis="X", seg=14))
    chain.add(rod((0, 41.0, 0), (0, 13.0, 0), 0.35, seg=10))
    chain.add(box((0, 13.0, 0), (1.6, 1.8, 0.7), bevel=0.15))
    ball = m.part("Ball", "Black", color=(44, 44, 46), collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=75)
    ball.add(sphere((0, 8.0, 0), 4.0, subdiv=3))
    ball.add(cyl((0, 12.2, 0), 1.0, 1.6, seg=14))
    m.collide("Ball", (0, 8, 0), (6.8, 7.2, 6.8))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 9.6, 21, 0), (1.6, 41, 4))
        m.collide("Footing", (sx * 9.6, 0.5, 0), (3.6, 1.0, 14.6))
    m.collide("Frame", (0, 42.4, 0), (21.6, 1.6, 2))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("Ball", (0, 8.0, 0))
    m.marker("Control", (13, 0, -8))


@model
def Catapult(m):
    hinge = (0, 6.6, 0)
    base = m.part("Base", "Wood", material="WoodPlanks", color=(150, 108, 66))
    for sx in (-1, 1):
        base.add(box((sx * 3.4, 1.8, 4.0), (1.2, 1.2, 22.0), bevel=0.12))
        base.add(beam((sx * 3.4, 2.0, -3.0), (sx * 3.4, 7.0, -0.5), 1.0, 1.0, up=(1, 0, 0)))
        base.add(beam((sx * 3.4, 2.0, 3.0), (sx * 3.4, 7.0, 0.5), 1.0, 1.0, up=(1, 0, 0)))
        base.add(box((sx * 3.4, 6.8, 0), (1.4, 1.6, 1.6), bevel=0.12))
    for z in (-6.0, 4.0, 14.2):
        base.add(box((0, 1.8, z), (8.0, 1.0, 1.0)))
    base.add(box((0, 9.6, -4.2), (8.0, 1.2, 1.2), bevel=0.12))
    for sx in (-1, 1):
        base.add(beam((sx * 3.4, 2.2, -6.0), (sx * 3.4, 10.0, -4.2), 0.9, 0.9, up=(1, 0, 0)))
    iron = m.part("Iron", "SteelDark", shadow=False)
    iron.add(cyl(hinge, 0.45, 8.6, axis="X", seg=12))
    for sx in (-1, 1):
        iron.add(cyl((sx * 4.15, 6.6, 0), 1.0, 0.4, axis="X", seg=14))
    wheels = m.part("Wheels", "WoodDark", color=(96, 70, 48))
    for z in (-5.0, 13.0):
        for sx in (-1, 1):
            wheels.add(cyl((sx * 4.6, 1.8, z), 1.8, 0.8, axis="X", seg=18, bevel=0.15))
    arm = m.part("Arm", "Wood", material="WoodPlanks", color=(170, 124, 78), collide="Boxes", motion="Hinge", axis=(-1, 0, 0), pivot=hinge, travel=110)
    arm.add(beam((0, 6.6, -1.6), (0, 3.6, 12.2), 1.2, 1.0))
    arm.add(cyl(hinge, 0.9, 1.6, axis="X", seg=14))
    bucket = m.part("Bucket", "SteelDark", collide="Boxes", motion="Hinge", axis=(-1, 0, 0), pivot=hinge, travel=110)
    bucket.add(lathe([(0, -0.6), (1.6, -0.6), (2.2, 0.8), (1.9, 0.8), (1.4, -0.3), (0, -0.3)], center=(0, 3.4, 13.2), seg=16, rot=(-12, 0, 0), closed=True))
    m.collide("Base", (0, 1.8, 4), (8, 1.2, 22))
    m.collide("Base", (0, 9.6, -4.2), (8, 1.2, 1.2))
    m.collide_beam("Arm", (0, 6.6, -1.6), (0, 3.6, 12.2), 1.2)
    m.collide("Bucket", (0, 3.6, 13.2), (4.4, 1.6, 4.4))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("Load", (0, 4.0, 13.2), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Launch", (0, 14.0, -6.0), look=(0, math.sin(math.radians(38)), -math.cos(math.radians(38))))
    m.marker("Control", (8, 0, 6))


@model
def SwingCrate(m):
    hinge = (0, 28.0, 0)
    frame = m.part("Frame", "Yellow")
    for sx in (-1, 1):
        frame.add(beam((sx * 8.4, 0.6, -4.0), (sx * 8.4, 28.6, -0.8), 1.2, 1.2, up=(1, 0, 0)))
        frame.add(beam((sx * 8.4, 0.6, 4.0), (sx * 8.4, 28.6, 0.8), 1.2, 1.2, up=(1, 0, 0)))
        frame.add(box((sx * 8.4, 28.6, 0), (2.0, 2.0, 3.4), bevel=0.12))
    frame.add(box((0, 29.4, 0), (18.6, 1.4, 1.6), bevel=0.12))
    footing = m.part("Footing", "Concrete")
    for sx in (-1, 1):
        footing.add(box((sx * 8.4, 0.4, 0), (3.0, 0.8, 10.0), bevel=0.12))
    chains = m.part("Chains", "SteelDark", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=60, shadow=False)
    for sx in (-1, 1):
        chains.add(rod((sx * 1.8, 28.9, 0), (sx * 2.0, 9.6, 0), 0.22, seg=8))
        chains.add(cyl((sx * 1.8, 28.6, 0), 0.5, 0.8, axis="X", seg=10))
    crate = m.part("Crate", "Wood", material="WoodPlanks", color=(170, 124, 78), collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=60)
    crate.add(box((0, 6.8, 0), (5.6, 5.6, 5.6)))
    for sx in (-1, 1):
        for sz in (-1, 1):
            crate.add(box((sx * 2.65, 6.8, sz * 2.65), (0.75, 6.0, 0.75)))
    for y in (4.175, 9.425):
        for sz in (-1, 1):
            crate.add(box((0, y, sz * 2.65), (5.3, 0.75, 0.75)))
        for sx in (-1, 1):
            crate.add(box((sx * 2.65, y, 0), (0.75, 0.75, 5.3)))
    m.collide("Crate", (0, 6.8, 0), (6, 6, 6))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 8.4, 14.5, 0), (1.4, 28, 3))
    m.collide("Frame", (0, 29.4, 0), (18.6, 1.4, 1.6))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("Crate", (0, 6.8, 0))


@model
def Boulder(m):
    stone = m.part("Rock", "Rock", collide="Mesh")
    stone.add(rock((0, 0, 0), (10, 9.4, 10), seed=11, rough=0.14, flat=0.03, facets=11))
    m.marker("Center", (0, 4.7, 0))
