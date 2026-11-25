import math

from propkit import beam, box, cyl, lathe, model, prism, ring, rod, span, sphere, sweep, torus, wheel


def polar(radius, angle, y=0.0):
    return (radius * math.sin(math.radians(angle)), y, radius * math.cos(math.radians(angle)))


def stripes_on_band(part, centre, width, height, depth, count, normal="Z"):
    step = width / count
    for i in range(count):
        if i % 2:
            continue
        x = centre[0] - width / 2 + step * (i + 0.5)
        if normal == "Z":
            part.add(box((x, centre[1], centre[2]), (step * 0.92, height, depth), rot=(0, 0, 35)))


@model
def Fan(m):
    hub = (0, 17, 0)
    base = m.part("Base", "Concrete")
    base.add(box((0, 0.6, 0.5), (22, 1.2, 11), bevel=0.25))
    base.add(box((0, 1.6, 0.5), (16, 1.0, 8), bevel=0.2))
    housing = m.part("Housing", "Yellow")
    housing.add(ring(hub, 13.2, 12.2, 6.0, axis="Z", seg=48))
    housing.add(ring((0, 17, -2.9), 13.9, 12.2, 0.9, axis="Z", seg=48))
    housing.add(ring((0, 17, 2.9), 13.9, 12.2, 0.9, axis="Z", seg=48))
    for sx in (-1, 1):
        housing.add(prism([(sx * 4.6, 1.8), (sx * 9.4, 1.8), (sx * 6.6, 5.6), (sx * 5.0, 5.6)], -2.2, 2.2, axis="Z"))
    motor = m.part("Motor", "SteelDark")
    motor.add(lathe([(0, 1.3), (2.2, 1.3), (2.6, 1.8), (2.6, 6.2), (1.6, 7.4), (0, 7.4)], center=hub, axis="Z", seg=24))
    for angle in (45, 135, 225, 315):
        inner = (math.sin(math.radians(angle)) * 2.0, 17 + math.cos(math.radians(angle)) * 2.0, 4.6)
        outer = (math.sin(math.radians(angle)) * 12.6, 17 + math.cos(math.radians(angle)) * 12.6, 4.6)
        motor.add(beam(inner, outer, 0.7, 0.9, up=(0, 0, 1)))
    guard = m.part("Guard", "Black", collide="Boxes", shadow=False)
    for radius in (4.2, 8.2, 12.25):
        guard.add(torus((0, 17, -3.4), radius, 0.24, axis="Z", seg=40 if radius > 6 else 24, sides=6))
    for angle in range(0, 360, 45):
        a = (math.sin(math.radians(angle)) * 1.6, 17 + math.cos(math.radians(angle)) * 1.6, -3.4)
        b = (math.sin(math.radians(angle)) * 12.5, 17 + math.cos(math.radians(angle)) * 12.5, -3.4)
        guard.add(rod(a, b, 0.2, seg=6))
    guard.add(cyl((0, 17, -3.4), 1.8, 0.6, axis="Z", seg=16))
    rotor = m.part("Rotor", "Steel", collide="None", motion="Spin", axis=(0, 0, -1), pivot=hub, union=False)
    rotor.add(lathe([(0, -2.6), (0.9, -2.3), (1.7, -1.4), (1.9, -0.2), (1.9, 1.0), (0, 1.0)], center=hub, axis="Z", seg=20))
    rotor.add(cyl((0, 17, 1.2), 0.6, 1.0, axis="Z", seg=12))
    for index in range(5):
        angle = index * 72
        centre = (-math.sin(math.radians(angle)) * 6.6, 17 + math.cos(math.radians(angle)) * 6.6, -0.6)
        rotor.add(box(centre, (3.4, 9.8, 0.4), rot=(0, 24, angle)))
    m.collide("Base", (0, 1.05, 0.5), (22, 2.1, 11))
    for sx in (-1, 1):
        m.collide("Housing", (sx * 7, 3.7, 0), (5, 3.8, 4.4))
        m.collide("Housing", (sx * 12.9, 17, 0), (1.6, 18, 6.4))
    m.collide("Housing", (0, 17 + 12.9, 0), (24, 1.6, 6.4))
    m.collide("Housing", (0, 17 - 12.9, 0), (24, 1.6, 6.4))
    m.collide("Guard", (0, 17, -3.4), (24.4, 24.4, 0.6))
    m.marker("Hub", hub)
    m.marker("Wind", (0, 17, -4.2))
    m.marker("Intake", (0, 17, 8.0))
    m.marker("Control", (11, 0, -9))


@model
def Trampoline(m):
    top = 3.2
    frame = m.part("Frame", "Steel")
    frame.add(torus((0, top, 0), 8.6, 0.26, seg=40, sides=8))
    frame.add(torus((0, 0.3, 0), 8.6, 0.24, seg=40, sides=8))
    for index in range(8):
        x, _, z = polar(8.6, index * 45 + 22.5)
        frame.add(rod((x, 0.3, z), (x, top, z), 0.22, seg=8))
    pad = m.part("Pad", "Blue", color=(30, 96, 176))
    pad.add(ring((0, top + 0.3, 0), 9.2, 7.12, 0.5, seg=40))
    mat = m.part("Mat", "Rubber", collide="Boxes", motion="Slide", axis=(0, -1, 0), pivot=(0, top + 0.12, 0), travel=1.5)
    mat.add(cyl((0, top + 0.12, 0), 6.95, 0.16, seg=40))
    m.collide("Mat", (0, top, 0), (13.4, 0.4, 9.6))
    m.collide("Mat", (0, top, 0), (9.6, 0.4, 13.4))
    for angle in (0, 90, 180, 270):
        x, _, z = polar(8.0, angle)
        m.collide("Pad", (x, top + 0.3, z), (2.4 if angle % 180 else 11, 0.5, 11 if angle % 180 else 2.4))
    m.marker("Bed", (0, top + 0.2, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def Seesaw(m):
    hinge = (0, 4.2, 0)
    base = m.part("Base", "Concrete")
    base.add(box((0, 0.35, 0), (7, 0.7, 7), bevel=0.15))
    frame = m.part("Frame", "Yellow")
    for sx in (-1, 1):
        frame.add(prism([(-2.6, 0.5), (2.6, 0.5), (0.7, 4.9), (-0.7, 4.9)], sx * 1.3 - 0.3, sx * 1.3 + 0.3, axis="X"))
    axle = m.part("Axle", "SteelDark", shadow=False)
    axle.add(cyl(hinge, 0.42, 3.6, axis="X", seg=14))
    for sx in (-1, 1):
        axle.add(cyl((sx * 1.75, 4.2, 0), 0.7, 0.3, axis="X", seg=14))
    beam_part = m.part("Beam", "Red", collide="Boxes", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=16)
    beam_part.add(box((0, 4.95, 0), (2.2, 0.5, 38), bevel=0.12))
    beam_part.add(box((0, 4.55, 0), (0.8, 0.5, 30)))
    beam_part.add(cyl(hinge, 0.95, 2.0, axis="X", seg=16))
    beam_part.add(box((0, 4.65, 0), (1.9, 1.0, 2.0)))
    grips = m.part("Grips", "Rubber", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=16, shadow=False)
    for sz in (-1, 1):
        grips.add(box((0, 5.35, sz * 16.6), (2.4, 0.4, 3.2), bevel=0.15))
        grips.add(sweep([(-0.9, 5.0, sz * 14.6), (-0.9, 6.5, sz * 14.6), (-0.6, 6.85, sz * 14.6), (0.6, 6.85, sz * 14.6), (0.9, 6.5, sz * 14.6), (0.9, 5.0, sz * 14.6)], 0.16, sides=8))
    m.collide("Base", (0, 0.35, 0), (7, 0.7, 7))
    m.collide("Frame", (0, 2.6, 0), (3.2, 4.2, 3.6))
    m.collide("Beam", (0, 4.95, 0), (2.2, 0.5, 38))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("EndA", (0, 5.6, -16.6))
    m.marker("EndB", (0, 5.6, 16.6), look=(0, 0, 1))


@model
def Cannon(m):
    pitch = math.radians(38)
    direction = (0, math.sin(pitch), -math.cos(pitch))
    trunnion = (0, 5.4, 1.6)

    def along(distance, lift=0.0):
        return (0, trunnion[1] + direction[1] * distance + lift, trunnion[2] + direction[2] * distance)

    carriage = m.part("Carriage", "Red", color=(160, 34, 30))
    carriage.add(box((0, 1.5, 1.2), (6.4, 0.8, 9.0), bevel=0.15))
    for sx in (-1, 1):
        carriage.add(prism([(-3.0, 1.2), (5.4, 1.2), (4.2, 4.8), (2.0, 6.6), (0.6, 6.6), (-2.2, 3.0)], sx * 2.6 - 0.35, sx * 2.6 + 0.35, axis="X"))
    carriage.add(box((0, 0.9, 5.4), (3.0, 1.2, 1.4), bevel=0.15))
    trim = m.part("Trim", "Yellow", shadow=False)
    for sx in (-1, 1):
        trim.add(cyl((sx * 2.95, 5.4, 1.6), 0.9, 0.5, axis="X", seg=14))
    wheels = m.part("Wheels", "Rubber")
    rims = m.part("Rims", "SteelDark", collide="None", shadow=False)
    for sx in (-1, 1):
        tire, rim = wheel((sx * 4.0, 2.4, 0.4), 2.4, 0.9, axis="X", seg=22)
        wheels.add(tire)
        rims.add(rim)
    for sx in (-1, 1):
        rims.add(rod((sx * 2.7, 2.4, 0.4), (sx * 4.0, 2.4, 0.4), 0.36, seg=12))
    barrel = m.part("Barrel", "SteelDark", collide="Boxes", motion="Slide", axis=(0, -direction[1], -direction[2]), pivot=trunnion, travel=2.2)
    barrel.add(lathe([(0, -4.4), (1.1, -4.3), (1.7, -3.6), (1.9, -2.0), (1.89, -1.2), (1.88, 1.2), (1.85, 2.0), (1.75, 6.0), (1.75, 9.6), (2.05, 9.9), (2.05, 11.0), (0, 11.0)], center=trunnion, axis=direction, seg=24))
    barrel.add(sphere(along(-4.6), 0.75, subdiv=2))
    barrel.add(cyl(trunnion, 0.6, 6.0, axis="X", seg=12))
    barrel.cut(cyl(along(9.8), 1.3, 2.6, axis=direction, seg=20))
    bands = m.part("Bands", "Yellow", collide="None", motion="Slide", axis=(0, -direction[1], -direction[2]), pivot=trunnion, travel=2.2, shadow=False)
    for distance in (1.6, 5.2):
        bands.add(ring(along(distance), 2.0, 1.5, 0.7, axis=direction, seg=24))
    m.collide("Carriage", (0, 2.6, 1.2), (6.0, 3.0, 9.0))
    m.collide_beam("Barrel", along(-4.4), along(11.0), 3.6)
    m.marker("Muzzle", along(11.2), look=direction)
    m.marker("Load", along(10.2, 1.2), look=direction)
    m.marker("Control", (6, 0, 4))


@model
def SpinArm(m):
    hub = m.part("Hub", "Concrete")
    hub.add(cyl((0, 1.2, 0), 5.0, 2.4, seg=24, bevel=0.2))
    column = m.part("Column", "SteelDark")
    column.add(cyl((0, 3.5, 0), 2.2, 2.6, seg=20))
    column.add(cyl((0, 2.5, 0), 3.0, 0.6, seg=20))
    rotor = m.part("Rotor", "Yellow", collide="Boxes", motion="Spin", axis=(0, 1, 0), pivot=(0, 0, 0))
    rotor.add(cyl((0, 5.6, 0), 3.4, 2.0, seg=24, bevel=0.15))
    rotor.add(lathe([(3.0, 6.5), (2.2, 7.6), (0.8, 8.1), (0, 8.2)], seg=24))
    for sz in (-1, 1):
        rotor.add(prism([(sz * 2.8, 4.2), (sz * 37.0, 3.3), (sz * 37.0, 4.6), (sz * 2.8, 6.4)], -0.8, 0.8, axis="X"))
        rotor.add(box((0, 3.95, sz * 36.4), (2.2, 2.2, 1.2), bevel=0.1))
    pads = m.part("Pads", "Rubber", collide="Boxes", motion="Spin", axis=(0, 1, 0), pivot=(0, 0, 0))
    for sz in (-1, 1):
        pads.add(box((0, 3.95, sz * 37.9), (4.0, 3.2, 2.2), bevel=0.5))
    m.collide("Hub", (0, 1.2, 0), (9, 2.4, 9))
    m.collide("Column", (0, 4, 0), (4.4, 3, 4.4))
    m.collide("Rotor", (0, 5.6, 0), (6.4, 2, 6.4))
    for sz in (-1, 1):
        m.collide("Rotor", (0, 4.4, sz * 20), (1.6, 2.2, 34))
        m.collide("Pads", (0, 3.95, sz * 37.9), (4, 3.2, 2.2))
    m.marker("Center", (0, 0, 0))
    m.marker("Control", (0, 0, -47))


@model
def ArmArena(m):
    radius = 44.5
    gap = 12.0
    half_angle = math.degrees(math.asin(gap / 2 / radius))
    wall = m.part("Wall", "Concrete")
    wall.add(ring((0, 1.6, 0), radius + 0.8, radius - 0.8, 3.2, seg=96))
    wall.cut(box((0, 1.6, -radius), (gap, 5, 4)))
    cap = m.part("Cap", "Granite", color=(170, 166, 158))
    cap.add(ring((0, 3.35, 0), radius + 1.05, radius - 1.05, 0.5, seg=96))
    cap.cut(box((0, 3.35, -radius), (gap - 0.01, 2, 4)))
    pad = m.part("Padding", "Red", color=(170, 40, 36), collide="None", shadow=False)
    pad.add(ring((0, 1.7, 0), radius - 0.65, radius - 1.25, 2.0, seg=96))
    pad.cut(box((0, 1.7, -radius), (gap + 1.0, 3, 4)))
    segments = 24
    for index in range(segments):
        angle = 360 * (index + 0.5) / segments
        if abs(((angle + 180) % 360) - 180) > 180 - half_angle - 7.5:
            continue
        x, _, z = polar(radius, angle)
        m.collide("Wall", (x, 1.85, z), (1.8, 3.7, 2 * math.pi * radius / segments + 0.4), rot=(0, angle, 0))
    m.marker("Gate", (0, 0, -radius), look=(0, 0, 1))
    for index, angle in enumerate((90, 180, 270, 0)):
        x, _, z = polar(radius + 1.6, angle)
        m.marker(f"Climb{index + 1}", (x, 0, z), look=(-x / (radius + 1.6), 0, -z / (radius + 1.6)))


@model
def CrusherPress(m):
    frame = m.part("Frame", "Yellow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * 21.5, 17.5, sz * 21.5), (3.2, 33, 3.2), bevel=0.2))
            frame.add(box((sx * 21.5, 1.2, sz * 21.5), (5, 1.6, 5), bevel=0.2))
    frame.add(box((0, 34.3, 0), (47, 3.0, 47), bevel=0.25))
    for sx in (-1, 1):
        frame.add(box((sx * 12, 36.2, 0), (2.4, 1.2, 44)))
    for sz in (-1, 1):
        frame.add(box((0, 36.2, sz * 12), (44, 1.2, 2.4)))
    hydraulics = m.part("Hydraulics", "SteelDark")
    hydraulics.add(cyl((0, 43.0, 0), 4.2, 15, seg=28, bevel=0.3))
    hydraulics.add(cyl((0, 36.2, 0), 5.0, 1.2, seg=28))
    hydraulics.add(cyl((0, 50.6, 0), 3.4, 0.6, seg=28))
    for sx in (-1, 1):
        hydraulics.add(cyl((sx * 7.4, 40.4, 0), 1.2, 10, seg=14))
    bed = m.part("Bed", "Plate")
    bed.add(box((0, 0.75, 0), (40, 1.5, 40), bevel=0.2))
    bed.add(box((0, 0.3, 0), (44, 0.6, 44), bevel=0.15))
    ram = m.part("Ram", "SteelDark", collide="Boxes", motion="Slide", axis=(0, -1, 0), pivot=(0, 19.0, 0), travel=16.5)
    ram.add(box((0, 20.5, 0), (39, 3.0, 39), bevel=0.25))
    ram.add(box((0, 22.4, 0), (30, 1.4, 30), bevel=0.2))
    for sx in (-1, 1):
        for sz in (-1, 1):
            ram.add(box((sx * 19.8, 20.5, sz * 19.8), (2.6, 3.4, 2.6)))
    rod_part = m.part("Rod", "Chrome", collide="None", motion="Slide", axis=(0, -1, 0), pivot=(0, 19.0, 0), travel=16.5, shadow=False)
    rod_part.add(cyl((0, 33.4, 0), 2.2, 22.0, seg=20))
    stripes = m.part("Stripes", "Yellow", collide="None", motion="Slide", axis=(0, -1, 0), pivot=(0, 19.0, 0), travel=16.5, shadow=False)
    for sz in (-1, 1):
        for i in range(10):
            stripes.add(box((-17.1 + i * 3.8, 20.5, sz * 19.6), (1.7, 3.6, 0.5), rot=(0, 0, 32)))
    for sx in (-1, 1):
        for i in range(10):
            stripes.add(box((sx * 19.6, 20.5, -17.1 + i * 3.8), (0.5, 3.6, 1.7), rot=(32, 0, 0)))
    m.collide("Bed", (0, 0.75, 0), (40, 1.5, 40))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Frame", (sx * 21.5, 17.5, sz * 21.5), (3.2, 33, 3.2))
    m.collide("Frame", (0, 34.4, 0), (47, 3.6, 47))
    m.collide("Ram", (0, 20.8, 0), (39, 3.6, 39))
    m.marker("Bed", (0, 1.5, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("RamTop", (0, 19.0, 0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("RamBottom", (0, 2.5, 0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("Control", (27, 0, -27))


@model
def Shredder(m):
    housing = m.part("Housing", "Yellow")
    housing.add(box((0, 4.0, 0), (14, 8.0, 12), bevel=0.25))
    housing.cut(box((0, 6.0, 0), (11.6, 8.0, 8.0)))
    housing.add(box((0, 0.3, 0), (15, 0.6, 13), bevel=0.15))
    housing.add(box((0, 1.9, -6.6), (8, 0.5, 3.4), rot=(-28, 0, 0)))
    hopper = m.part("Hopper", "Plate")
    hopper.add(lathe([(8.2, 7.6), (8.9875, 8.5), (10.3, 10.0), (11.35, 11.2), (12.4, 12.4), (12.0, 12.4), (10.9, 11.2), (9.8, 10.0), (8.425, 8.5), (7.6, 7.6)], center=(0, 0, 0), seg=4, rot=(0, 45, 0), closed=True))
    for sz in (-1, 1):
        hopper.add(box((0, 8.2, sz * 4.4), (13.6, 0.6, 1.2)))
    for sx in (-1, 1):
        hopper.add(box((sx * 6.2, 8.2, 0), (1.2, 0.6, 9.4)))
    motor = m.part("Motor", "SteelDark")
    motor.add(box((9.2, 2.6, 0), (4.0, 4.4, 6.0), bevel=0.2))
    motor.add(cyl((9.2, 5.4, 0), 1.8, 4.6, axis="Z", seg=18, bevel=0.15))
    motor.add(box((7.4, 6.0, 0), (1.2, 1.2, 9.0)))
    for sz in (-1, 1):
        roller = m.part(f"Roller{'A' if sz < 0 else 'B'}", "Steel", collide="Boxes", motion="Spin", axis=(sz, 0, 0), pivot=(0, 5.2, sz * 1.9), shadow=False, union=False)
        roller.add(cyl((0, 5.2, sz * 1.9), 1.3, 11.2, axis="X", seg=16))
        for ring_index in range(6):
            x = -4.6 + ring_index * 1.84
            for tooth in range(6):
                angle = tooth * 60 + (30 if ring_index % 2 else 0) + (15 if sz > 0 else 0)
                rad = math.radians(angle)
                roller.add(box((x, 5.2 + math.cos(rad) * 1.4, sz * 1.9 + math.sin(rad) * 1.4), (0.6, 0.7, 0.7), rot=(-angle, 0, 0)))
        m.collide(f"Roller{'A' if sz < 0 else 'B'}", (0, 5.2, sz * 1.9), (11.2, 2.6, 2.6))
    m.collide("Housing", (0, 0.6, 0), (14, 1.2, 12))
    for sx in (-1, 1):
        m.collide("Housing", (sx * 6.4, 4, 0), (1.2, 8, 12))
    for sz in (-1, 1):
        m.collide("Housing", (0, 4, sz * 5.4), (14, 8, 1.2))
    m.collide("Motor", (9.2, 3.5, 0), (4, 7, 6))
    m.marker("Mouth", (0, 12.4, 0), look=(0, -1, 0), up=(0, 0, -1))
    m.marker("RollerA", (0, 5.2, -1.9), look=(1, 0, 0))
    m.marker("RollerB", (0, 5.2, 1.9), look=(1, 0, 0))
    m.marker("Out", (0, 1.4, -6.8))
    m.marker("Control", (11, 0, -9))


@model
def TeslaCoil(m):
    base = m.part("Base", "Concrete")
    base.add(cyl((0, 1.0, 0), 6.0, 2.0, seg=8, bevel=0.2, rot=(0, 22.5, 0)))
    deck = m.part("Deck", "SteelDark")
    deck.add(cyl((0, 2.3, 0), 4.6, 0.6, seg=24))
    for index in range(6):
        x, _, z = polar(3.6, index * 60)
        deck.add(lathe([(0.45, 2.5), (0.6, 2.8), (0.45, 3.1), (0.6, 3.4), (0.45, 3.7), (0.3, 3.9)], center=(x, 0, z), seg=10))
    coil = m.part("Coil", "Copper")
    coil.add(cyl((0, 12.6, 0), 1.3, 19.4, seg=20))
    for y in range(4, 23, 2):
        coil.add(torus((0, y, 0), 1.33, 0.14, seg=20, sides=6))
    for turn in range(3):
        coil.add(torus((0, 3.95 + turn * 0.5, 0), 3.6, 0.16, seg=28, sides=6))
    torus_part = m.part("Torus", "Chrome")
    torus_part.add(torus((0, 23.8, 0), 4.0, 1.5, seg=32, sides=12))
    torus_part.add(cyl((0, 23.8, 0), 3.0, 1.2, seg=24))
    torus_part.add(rod((0, 23.8, 0), (0, 27.0, 0), 0.25, seg=8))
    torus_part.add(sphere((0, 27.2, 0), 0.6, subdiv=2))
    glow = m.part("Glow", "Neon", material="Neon", color=(120, 170, 255), collide="None", shadow=False)
    glow.add(ring((0, 3.3, 0), 1.85, 1.2, 0.5, seg=20))
    glow.add(ring((0, 21.9, 0), 1.85, 1.2, 0.5, seg=20))
    m.collide("Base", (0, 1.3, 0), (10.4, 2.6, 10.4))
    m.collide("Coil", (0, 12.6, 0), (2.8, 19.4, 2.8))
    m.collide("Torus", (0, 23.8, 0), (11, 3, 11))
    m.marker("Top", (0, 27.4, 0), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Control", (9, 0, -9))


@model
def SpikeWall(m):
    frame = m.part("Frame", "Yellow")
    for sx in (-1, 1):
        frame.add(box((sx * 11.6, 7.4, 0.5), (1.8, 14.8, 3.6), bevel=0.15))
    frame.add(box((0, 14.2, 0.5), (25, 1.6, 3.6), bevel=0.15))
    frame.add(box((0, 0.5, 0.5), (25, 1.0, 5.0), bevel=0.15))
    housing = m.part("Housing", "SteelDark")
    housing.add(box((0, 7.4, 4.6), (20, 11, 3.2), bevel=0.2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            housing.add(cyl((sx * 6, 7.4 + sy * 3, 2.6), 1.0, 1.6, axis="Z", seg=14))
    plate = m.part("Plate", "Steel", collide="Boxes", motion="Slide", axis=(0, 0, -1), pivot=(0, 7.4, 0), travel=5)
    plate.add(box((0, 7.4, 0.2), (20.6, 11.6, 1.2), bevel=0.15))
    for sx in (-1, 1):
        for sy in (-1, 1):
            plate.add(cyl((sx * 6, 7.4 + sy * 3, 2.6), 0.55, 4.4, axis="Z", seg=10))
    spikes = m.part("Spikes", "Chrome", collide="None", motion="Slide", axis=(0, 0, -1), pivot=(0, 7.4, 0), travel=5, shadow=False)
    for column in range(7):
        for row in range(4):
            x = -8.7 + column * 2.9
            y = 3.5 + row * 2.6 + (0.65 if column % 2 else 0)
            spikes.add(lathe([(0.62, 0.0), (0.62, 0.4), (0.0, 3.0)], center=(x, y, -0.3), axis=(0, 0, -1), seg=10))
    m.collide("Frame", (0, 0.5, 0.5), (25, 1, 5))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 11.6, 7.4, 0.5), (1.8, 14.8, 3.6))
    m.collide("Frame", (0, 14.2, 0.5), (25, 1.6, 3.6))
    m.collide("Housing", (0, 7.4, 4.6), (20, 11, 3.2))
    m.collide("Plate", (0, 7.4, 0.2), (20.6, 11.6, 1.2))
    m.marker("Front", (0, 7.4, -3.4))
    m.marker("Control", (15, 0, -6))


@model
def GyroCage(m):
    centre = (0, 14.5, 0)
    stand = m.part("Stand", "Yellow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            stand.add(beam((sx * 13.4, 0.8, sz * 4.6), (sx * 13.4, 15.0, sz * 0.2), 1.0, 1.0, up=(1, 0, 0)))
        stand.add(box((sx * 13.4, 14.5, 0), (1.8, 2.6, 2.4), bevel=0.15))
        stand.add(box((sx * 13.4, 0.8, 0), (2.4, 1.0, 11), bevel=0.15))
        stand.add(box((sx * 13.4, 6.0, 0), (0.8, 0.8, 5.6)))
    base = m.part("Base", "Concrete")
    base.add(box((0, 0.2, 0), (30, 0.4, 12), bevel=0.1))
    outer = m.part("Outer", "SteelDark", collide="None", motion="Spin", axis=(1, 0, 0), pivot=centre)
    outer.add(ring(centre, 11.2, 10.0, 1.1, axis="Z", seg=48))
    for sx in (-1, 1):
        outer.add(cyl((sx * 11.6, 14.5, 0), 0.5, 2.6, axis="X", seg=12))
    middle = m.part("Middle", "Red", color=(176, 38, 34), collide="None", motion="Spin", axis=(0, 1, 0), pivot=centre)
    middle.add(ring(centre, 9.2, 8.0, 1.0, axis="X", seg=40))
    for sy in (-1, 1):
        middle.add(cyl((0, 14.5 + sy * 9.6, 0), 0.42, 1.8, axis="Y", seg=10))
    inner = m.part("Inner", "Blue", collide="None", motion="Spin", axis=(0, 0, 1), pivot=centre)
    inner.add(ring(centre, 7.2, 6.0, 0.9, axis="Y", seg=36))
    for sz in (-1, 1):
        inner.add(cyl((0, 14.5, sz * 7.6), 0.38, 1.6, axis="Z", seg=10))
    harness = m.part("Harness", "Black", collide="None", motion="Spin", axis=(0, 0, 1), pivot=centre, shadow=False)
    harness.add(rod((-6.4, 14.5, 0), (6.4, 14.5, 0), 0.28, seg=8))
    harness.add(box((0, 14.5, 0.6), (2.6, 3.4, 0.6), bevel=0.2))
    harness.add(box((0, 12.9, 0.1), (2.2, 0.5, 1.4), bevel=0.15))
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.collide("Stand", (sx * 13.4, 7.8, sz * 2.4), (1.2, 14.4, 1.2), rot=(sz * 17.5, 0, 0))
    m.collide("Base", (0, 0.2, 0), (30, 0.4, 12))
    m.marker("Center", centre)
    m.marker("Seat", (0, 14.5, 0.1))
    m.marker("Control", (17, 0, -7))
