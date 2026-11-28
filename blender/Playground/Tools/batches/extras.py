import math

import bmesh
from mathutils import Matrix
from propkit import beam, box, cyl, extrude_path, lathe, model, prism, railing, ring, rod, sphere, sweep, torus, wheel
from park_stations import car_wash
from recreation import bounce_castle

CAR_Z = -12.8


def mast_section(chords, web, height, step=6.0, half=4.6):
    for sx in (-1, 1):
        for sz in (-1, 1):
            chords.add(box((sx * half, height / 2, sz * half), (0.8, height, 0.8)))
    count = int(height / step)
    for i in range(count + 1):
        y = min(max(i * step, 0.3), height - 0.3)
        for sz in (-1, 1):
            chords.add(box((0, y, sz * half), (half * 2, 0.5, 0.5)))
        for sx in (-1, 1):
            chords.add(box((sx * half, y, 0), (0.5, 0.5, half * 2)))
    for i in range(count):
        ya, yb = i * step + 0.6, (i + 1) * step - 0.6
        flip = 1 if i % 2 == 0 else -1
        for sz in (1,):
            web.add(rod((-flip * (half - 0.4), ya, sz * half), (flip * (half - 0.4), yb, sz * half), 0.18, seg=6))
        for sx in (-1, 1):
            web.add(rod((sx * half, ya, flip * (half - 0.4)), (sx * half, yb, -flip * (half - 0.4)), 0.18, seg=6))


@model
def ElevatorMast(m):
    chords = m.part("Mast", "Steel", material="Metal", color=(150, 156, 164))
    web = m.part("Lattice", "Steel", material="Metal", color=(150, 156, 164), collide="None", union=False, shadow=False)
    mast_section(chords, web, 48.0)
    rails = m.part("Rails", "SteelDark", shadow=False)
    for sx in (-1, 1):
        rails.add(box((sx * 3.0, 24.0, -5.05), (0.68, 48.0, 0.6)))
        m.collide("Rails", (sx * 3.0, 24.0, -5.05), (0.68, 48.0, 0.6))
        for sz in (-1, 1):
            m.collide("Mast", (sx * 4.6, 24, sz * 4.6), (0.8, 48, 0.8))
            chords.add(box((sx * 4.6, 0.38, sz * 4.6), (1.28, 0.72, 1.28), bevel=0.07))
            chords.add(box((sx * 4.6, 47.67, sz * 4.6), (1.18, 0.63, 1.18), bevel=0.06))
    m.marker("Bottom", (0, 0, 0))
    m.marker("Top", (0, 48, 0))


@model
def ElevatorBase(m):
    plinth = m.part("Plinth", "Concrete")
    plinth.add(box((0, 0.4, -6.65), (19.6, 0.8, 27.3), bevel=0.14))
    m.collide("Plinth", (0, 0.4, -6.65), (19.6, 0.8, 27.3))
    landing = m.part("Landing", "Plate")
    for side in (-1, 1):
        landing.add(box((side * 8.46, 1.66, -12.8), (2.68, 1.72, 13.05), bevel=0.1))
        m.collide("Landing", (side * 8.46, 1.66, -12.8), (2.68, 1.72, 13.05))
    landing.add(box((0, 1.66, -20.27), (19.6, 1.72, 2.05), bevel=0.1))
    m.collide("Landing", (0, 1.66, -20.27), (19.6, 1.72, 2.05))
    for step in range(4):
        y = 2.52 - step * 0.63
        z = -21.85 - step * 1.06
        landing.add(box((0, y / 2, z), (7.35, y, 1.12)))
        m.collide("Landing", (0, y / 2, z), (7.35, y, 1.12))
    buffers = m.part("Buffers", "Yellow")
    for sx in (-1, 1):
        for sz in (-1, 1):
            buffers.add(cyl((sx * 4.2, 1.34, CAR_Z + sz * 3.8), 0.74, 1.10, seg=12))
    guards = m.part("Guards", "Yellow", shadow=False)
    for side in (-1, 1):
        path = [(side * 3.87, 2.52, -21.08), (side * 9.18, 2.52, -21.08),
                (side * 9.18, 2.52, -10.95)]
        guards.add(railing(path, height=2.8, radius=0.14, spacing=3))
        for a, b in zip(path, path[1:]):
            m.collide_beam("Guards", (a[0], 3.88, a[2]), (b[0], 3.88, b[2]), 0.29, 2.8)
    housing = m.part("Housing", "Yellow")
    housing.add(box((7.56, 3.62, -19.7), (2.25, 2.2, 1.72), bevel=0.14))
    lever = m.part("Lever", "Red", collide="None", motion="Hinge", axis=(1, 0, 0), pivot=(7.56, 4.69, -19.7), travel=30, shadow=False)
    lever.add(rod((7.56, 4.65, -19.7), (7.56, 5.83, -20.13), 0.14, seg=8))
    lever.add(sphere((7.56, 5.83, -20.13), 0.29, subdiv=2))
    m.collide("Housing", (7.56, 3.62, -19.7), (2.25, 2.2, 1.72))
    m.marker("Car", (0, 1.9, CAR_Z))
    m.marker("Control", (7.56, 4.02, -20.11))
    m.marker("Boarding", (0, 2.52, -21.13))


@model
def ElevatorHead(m):
    head = m.part("Head", "Steel", material="Metal", color=(150, 156, 164))
    head.add(box((0, 1.5, 0), (10.6, 3.0, 10.6), bevel=0.15))
    head.add(box((0, 3.4, -6.07), (3.12, 0.8, 10.4)))
    machine = m.part("Machine", "SteelDark")
    machine.add(box((0, 4.2, 1.6), (5.0, 2.4, 4.0), bevel=0.15))
    machine.add(cyl((2.8, 4.2, 1.6), 0.9, 1.2, axis="X", seg=14))
    wheel_z = CAR_Z + 1.82
    for side in (-1, 1):
        machine.add(box((side * 1.52, 4.62, wheel_z), (0.65, 1.85, 1.25), bevel=0.1))
        machine.add(cyl((side * 1.42, 5.63, wheel_z), 0.62, 0.62, axis="X", seg=14))
    rail = m.part("ServiceRails", "Yellow", shadow=False, collide="None")
    rail.add(railing([(-4.95, 3.02, -3.4), (-4.95, 3.02, 4.89), (4.95, 3.02, 4.89), (4.95, 3.02, -3.4)], height=2.8, spacing=3))
    sheave = m.part("Sheave", "Yellow", collide="None", motion="Spin", axis=(1, 0, 0), pivot=(0, 5.63, wheel_z), shadow=False)
    sheave.add(lathe([(0, -1.15), (0.29, -1.15), (0.29, -0.5), (1.91, -0.5), (2.06, -0.35), (1.79, 0.0),
                     (2.06, 0.35), (1.91, 0.5), (0.29, 0.5), (0.29, 1.15), (0, 1.15)],
                    center=(0, 5.63, wheel_z), axis="X", seg=22))
    m.collide("Head", (0, 1.5, 0), (10.6, 3.0, 10.6))
    m.collide("Machine", (0, 4.2, 1.6), (5, 2.4, 4))
    m.marker("Cable", (0, 5.63, CAR_Z), look=(0, -1, 0), up=(0, 0, -1))


@model
def ElevatorCar(m):
    floor = m.part("Floor", "Plate")
    floor.add(box((0, 0.32, 0), (13.08, 0.64, 12.0), bevel=0.13))
    floor.add(box((0, 0.60, -6.03), (12.68, 0.20, 0.53), bevel=0.05))
    frame = m.part("Frame", "SteelDark")
    for sx in (-1, 1):
        for sz in (-1, 1):
            frame.add(box((sx * 6.21, 5.68, sz * 5.69), (0.64, 10.36, 0.59), bevel=0.09))
    frame.add(box((0, 10.86, 0), (13.05, 0.68, 11.93), bevel=0.14))
    frame.add(box((0, 11.57, 0), (2.78, 0.8, 2.7), bevel=0.08))
    frame.add(cyl((0, 12.19, 0), 0.44, 0.6, seg=12))
    for sx in (-1, 1):
        frame.add(box((sx * 6.24, 2.19, 0), (0.56, 2.92, 11.2), bevel=0.08))
        frame.add(box((sx * 3.0, 5.58, 6.33), (0.83, 5.30, 1.12), bevel=0.07))
        for y in (4.22, 7.75):
            frame.add(cyl((sx * 3.0, y, 7.01), 0.39, 0.94, axis="X", seg=12))
        frame.add(box((sx * 4.685, 1.62, -5.64), (3.17, 1.95, 0.43), bevel=0.07))
    frame.add(box((0, 2.19, 5.67), (12.09, 2.92, 0.55), bevel=0.08))
    frame.add(box((0, 9.94, -5.71), (12.2, 0.61, 0.52), bevel=0.06))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.45, shadow=False)
    for sx in (-1, 1):
        glass.add(box((sx * 6.03, 7.02, 0), (0.13, 7.04, 11.2)))
        glass.add(box((sx * 4.67, 6.22, -5.65), (3.12, 7.42, 0.15)))
    glass.add(box((0, 7.02, 5.605), (12.0, 7.04, 0.13)))
    rail = m.part("Handrail", "Chrome", collide="None", union=False, shadow=False)
    rail.add(sweep([(-5.7, 3.23, -4.85), (-5.7, 3.23, 4.92), (-5.37, 3.23, 5.26),
                    (5.37, 3.23, 5.26), (5.7, 3.23, 4.92), (5.7, 3.23, -4.85)], 0.12, sides=8))
    for sx in (-1, 1):
        for z in (-4.48, 0.0, 4.58):
            rail.add(rod((sx * 5.7, 3.26, z), (sx * 6.12, 2.97, z), 0.11, seg=8))
        rail.add(rod((sx * 3.4, 3.23, 5.26), (sx * 3.4, 2.97, 5.61), 0.11, seg=8))
    for side, name in ((1, "Door"), (-1, "DoorLeft")):
        x, z = side * 1.53, -6.08 + side * 0.02
        door = m.part(name, "Glass", collide="Boxes", motion="Slide", axis=(side, 0, 0), pivot=(x, 5.28, z), travel=3.08,
                      transparency=0.37, shadow=False)
        door.add(box((x, 5.28, z), (3.19, 9.32, 0.23), bevel=0.046))
        m.collide(name, (x, 5.28, z), (3.19, 9.32, 0.23))
    m.collide("Floor", (0, 0.32, 0), (13.08, 0.64, 12.0))
    m.collide("Floor", (0, 0.60, -6.03), (12.68, 0.20, 0.53))
    m.collide("Frame", (0, 10.86, 0), (13.05, 0.68, 11.93))
    for sx in (-1, 1):
        m.collide("Frame", (sx * 6.22, 5.59, 0), (0.55, 9.95, 11.62))
        m.collide("Frame", (sx * 4.68, 5.34, -5.65), (3.12, 9.26, 0.41))
    m.collide("Frame", (0, 5.59, 5.63), (12.25, 9.95, 0.51))
    for index, (x, z) in enumerate(((-2.74, -2.55), (2.74, -2.55), (-2.74, 2.55), (2.74, 2.55))):
        m.marker(f"Seat{index + 1}", (x, 0.64, z))
    m.marker("Cable", (0, 12.48, 0), look=(0, 1, 0), up=(0, 0, -1))


@model
def PyramidStage(m):
    deck_y = 2.48
    def wood_tone(point, face, normal):
        tint = int((face.z + 9) / 1.8) % 3
        return (144 + tint * 5, 108 + tint * 5, 73 + tint * 6)

    stage = m.part("Stage", "Wood", material="WoodPlanks", color=(153, 118, 84), union=False, paint=wood_tone)
    for i in range(10):
        stage.add(box((0, deck_y - 0.22, -8.1 + i * 1.8), (33.6, 0.44, 1.79), bevel=0.013))
    m.collide("Stage", (0, deck_y / 2, 0), (33.6, deck_y, 18.0))
    def skirt_tone(point, face, normal):
        return (63, 67, 72) if abs(normal.y) > 0.7 else (145, 42, 40)

    skirt = m.part("Skirt", "SteelDark", color=(123, 43, 40), collide="None", paint=skirt_tone)
    skirt.add(box((0, 1.13, 0), (33.18, 2.26, 17.58), bevel=0.066))
    steps = m.part("Steps", "SteelDark", color=(80, 88, 95))
    treads = [(-13.425, 0), (-13.425, .62)]
    for i in range(4):
        y = deck_y - i * 0.62
        z = -9.52 - 1.11 * i
        m.collide("Steps", (0, y / 2, z), (8.45, y, 1.15))
    for i in range(3):
        z = -12.315 + i * 1.11
        treads.extend(((z, (i + 1) * .62), (z, (i + 2) * .62)))
    treads.extend(((-8.945, deck_y), (-8.945, 0)))
    steps.add(prism(treads, -4.225, 4.225, axis="X", split=False))
    rails = m.part("Rails", "Steel", color=(115, 124, 135), shadow=False)
    for side in (-1, 1):
        x = side * 4.11
        path = [(x, 0.60, -13.35), (x, deck_y, -9.69), (x, deck_y, -7.93)]
        rails.add(railing(path, height=2.88, radius=0.14, spacing=1.8))
        for a, b in zip(path, path[1:]):
            m.collide_beam("Rails", (x, a[1]+1.44, a[2]), (x, b[1]+1.44, b[2]), 0.28, 2.88)
    post = m.part("BellPost", "SteelDark", union=False)
    post.add(box((11.75, deck_y + 0.12, -7.18), (1.95, 0.27, 1.63), bevel=0.09))
    post.add(cyl((11.75, 4.23, -7.18), 0.26, 3.35, seg=12))
    post.add(beam((10.28, 5.85, -7.18), (11.82, 5.85, -7.18), 0.32, 0.32))
    post.add(box((10.41, 5.68, -7.18), (0.40, 0.40, 0.48), bevel=0.04))
    bell = m.part("Bell", "Yellow", material="Metal", color=(214, 170, 60), collide="None",
                  motion="Hinge", axis=(1, 0, 0), pivot=(10.41, 5.61, -7.18), travel=20, shadow=False)
    bell.add(lathe([(0, 5.65), (0.21, 5.60), (0.45, 5.25), (0.55, 4.99), (0.72, 4.82),
                    (0.63, 4.76), (0.48, 5.03), (0.31, 5.29), (0, 5.47)],
                   center=(10.41, 0, -7.18), seg=18))
    m.collide("BellPost", (11.75, 4.23, -7.18), (0.54, 3.35, 0.54))
    rows = [(0, [-4.25, 0.0, 4.25]), (1, [-2.125, 2.125]), (2, [0.0])]
    index = 0
    for level, xs in rows:
        for x in xs:
            index += 1
            m.marker(f"Slot{index}", (x, deck_y + level * 3.4, 0), look=(0, 0, -1))
    m.marker("Approach", (0, 0, -15.1))
    m.marker("Landing", (0, deck_y, -7.7))
    m.marker("Bell", (10.41, 4.95, -7.18))


@model
def RevolvingDoor(m):
    radius, reach = 7.04, 6.53
    drum = m.part("Drum", "Glass", collide="Boxes", transparency=0.47, shadow=False, union=False)
    for centre in (90.0, 270.0):
        arc = [(math.sin(math.radians(a)) * radius, 0.21, math.cos(math.radians(a)) * radius)
               for a in [centre - 44.0 + k * 8.8 for k in range(11)]]
        drum.add(extrude_path(arc, [(-0.105, 0.0), (0.105, 0.0), (0.105, 10.05), (-0.105, 10.05)]))
        for a, b in zip(arc, arc[1:]):
            m.collide_beam("Drum", (a[0], 5.24, a[2]), (b[0], 5.24, b[2]), 0.34, 10.08)
    frame = m.part("Frame", "SteelDark", color=(71, 79, 87), union=False)
    frame.add(cyl((0, 0.08, 0), 7.23, 0.16, seg=40))
    frame.add(cyl((0, 10.58, 0), 7.48, 0.78, seg=40))
    for centre in (90, 270):
        for heading in (centre - 43.14, centre, centre + 43.14):
            angle = math.radians(heading)
            x, z = math.sin(angle) * radius, math.cos(angle) * radius
            frame.add(box((x, 5.14, z), (0.48, 10.23, 0.62), rot=(0, heading, 0), bevel=.06))
    canopy = m.part("Canopy", "Copper", color=(153, 118, 84))
    canopy.add(lathe([(0, 10.97), (7.57, 10.97), (7.57, 11.32), (6.82, 11.60), (5.72, 11.85), (0, 11.85)], seg=40))
    wings = m.part("Wings", "Glass", collide="Boxes", motion="Spin", axis=(0, 1, 0), pivot=(0, 0, 0), transparency=0.35, shadow=False)
    for angle in (0, 90):
        radial = math.radians(angle)
        for side in (-1, 1):
            x, z = (reach + .55) / 2 * math.cos(radial) * side, -(reach + .55) / 2 * math.sin(radial) * side
            wings.add(box((x, 5.28, z), (reach - 0.55, 9.3, 0.15), rot=(0, angle, 0), split=False))
    post = m.part("Post", "Chrome", collide="None", motion="Spin", axis=(0, 1, 0), pivot=(0, 0, 0), shadow=False)
    post.add(cyl((0, 5.23, 0), 0.54, 10.3, seg=14, split=True))
    for angle in (0, 90):
        rad = math.radians(angle)
        for sign in (-1, 1):
            post.add(box((math.cos(rad) * sign * 3.42, 1.12, -math.sin(rad) * sign * 3.42), (6.21, 0.36, 0.51), rot=(0, angle, 0)))
    m.collide("Frame", (0, 10.58, 0), (14.94, 0.78, 14.94))
    m.collide("Wings", (0, 5.27, 0), (reach * 2, 9.4, 0.18))
    m.collide("Wings", (0, 5.27, 0), (0.18, 9.4, reach * 2))
    m.marker("In", (0, 0, -8.1), look=(0, 0, 1))
    m.marker("Out", (0, 0, 8.1), look=(0, 0, 1))
    m.marker("WingEdge", (reach, 0, 0))


@model
def Pavilion(m):
    floor, wall_y, roof_y = 0.48, 7.39, 14.1
    base = m.part("Base", "Granite", color=(172, 161, 145))
    base.add(box((0, floor/2, 0), (42.0, floor, 30), bevel=0.11))
    m.collide("Base", (0, floor/2, 0), (42.0, floor, 30))
    piers = m.part("Piers", "Stone", material="Limestone", color=(193, 177, 154), union=False)
    frames = m.part("Frames", "SteelDark", color=(69, 76, 82))
    glass = m.part("Glass", "Glass", collide="Boxes", transparency=0.47, shadow=False, union=False)
    for side in (-1, 1):
        for z in (-14.25, 14.25):
            x = side * 20.0
            piers.add(box((x, wall_y, z), (1.36, 13.9, 1.38), bevel=0.1))
            m.collide("Piers", (x, wall_y, z), (1.36, 13.9, 1.38))
        for z in (-9.19, 9.19):
            x = side * 20.01
            glass.add(box((x, 7.975, z), (0.14, 10.18, 9.60)))
            m.collide("Glass", (x, 7.975, z), (0.16, 10.18, 9.74))
            for end in (z - 4.86, z + 4.86):
                frames.add(box((x, 8.42, end), (0.54, 11.54, 0.34), bevel=0.035))
            for y in (2.89, 7.41, 13.06):
                frames.add(box((x, y, z), (0.54, 0.27, 9.72), bevel=0.032))
            piers.add(box((x, 1.64, z), (0.91, 2.33, 9.94), bevel=0.066))
            m.collide("Piers", (x, 1.64, z), (0.91, 2.33, 9.94))
        frames.add(box((side * 20.01, 13.68, 0), (0.53, 0.82, 8.74), bevel=0.06))
        for z in (-14.25, 14.25):
            x, width = side * 14.12, 10.44
            glass.add(box((x, 7.975, z), (9.9, 10.18, 0.14)))
            m.collide("Glass", (x, 7.975, z), (10.03, 10.18, 0.16))
            piers.add(box((x, 1.64, z), (width, 2.33, 0.91), bevel=0.066))
            m.collide("Piers", (x, 1.64, z), (width, 2.33, 0.91))
            for stop in (x-5.02, x+5.02):
                frames.add(box((stop, 8.42, z), (0.40, 11.54, 0.54), bevel=0.035))
            for y in (2.89, 7.41, 13.06):
                frames.add(box((x, y, z), (10.1, 0.26, 0.54), bevel=0.029))
    rear_glass = (18.17, 10.18, 0.14)
    glass.add(box((0, 7.975, 14.25), rear_glass))
    m.collide("Glass", (0, 7.975, 14.25), rear_glass)
    piers.add(box((0, 1.64, 14.25), (17.76, 2.33, 0.91), bevel=0.066))
    m.collide("Piers", (0, 1.64, 14.25), (17.76, 2.33, 0.91))
    for x in (-4.6, 0.0, 4.6):
        frames.add(box((x, 8.42, 14.25), (0.42, 11.54, 0.49), bevel=0.034))
    for y in (2.89, 7.41, 13.06):
        frames.add(box((0, y, 14.25), (18.08, 0.27, 0.54), bevel=0.027))
    frames.add(box((0, 13.61, -14.25), (17.9, 1.0, 0.57)))
    for side in (-1, 1):
        x = side * 8.3
        frames.add(box((x, 7.04, -14.25), (0.94, 13.13, 0.66), bevel=0.06))
        m.collide("Frames", (x, 7.04, -14.25), (0.94, 13.13, 0.66))
    roof = m.part("Roof", "SteelDark", color=(75, 80, 87))
    roof.add(box((0, roof_y + 0.47, 0), (44.2, 1.05, 32.5), bevel=0.11))
    roof.add(box((0, roof_y + 1.16, 0), (38.9, 0.52, 27.3), bevel=0.10))
    m.collide("Roof", (0, roof_y + 0.47, 0), (44.2, 1.05, 32.5))
    counter = m.part("Counter", "Wood", material="WoodPlanks", color=(153, 118, 84))
    counter.add(box((0, 1.98, 8.1), (18.0, 3.0, 2.62), bevel=0.1))
    counter.add(box((0, 1.04, 6.76), (16.9, 0.84, 0.28), bevel=0.05))
    top = m.part("CounterTop", "Stone", material="Marble", color=(190, 180, 163), collide="None", shadow=False)
    top.add(box((0, 3.52, 8.14), (18.48, 0.28, 2.99), bevel=0.08))
    m.collide("Counter", (0, 1.98, 8.1), (18.0, 3.0, 2.62))
    m.marker("Door", (0, floor, -14.65))
    m.marker("Roof", (15.9, 15.22, -13.0))


@model
def GrandPiano(m):
    outline = [(-2.6, -3.4), (2.6, -3.4), (2.6, -1.2), (2.2, 0.4), (1.4, 1.6), (0.8, 2.6), (0.4, 3.6), (-0.4, 4.4), (-1.6, 4.7), (-2.6, 4.6)]
    body = m.part("Body", "Black", color=(22, 22, 24))
    body.add(prism(outline, 2.4, 3.8, axis="Y"))
    body.add(box((0, 2.95, -4.0), (5.6, 1.1, 1.4)))
    lid = m.part("Lid", "Black", color=(30, 30, 32), collide="Boxes", motion="Hinge", axis=(0, 0, -1), pivot=(-2.6, 3.9, 0.5), travel=45)
    lid.add(prism(outline, 3.75, 3.95, axis="Y"))
    legs = m.part("Legs", "Black", color=(22, 22, 24), shadow=False)
    for x, z in ((-2.2, -3.0), (2.2, -3.0), (-1.8, 4.0)):
        legs.add(lathe([(0.35, 0.0), (0.25, 0.3), (0.3, 1.6), (0.42, 2.5)], center=(x, 0, z), seg=10))
    keys = m.part("Keys", "White", collide="None", shadow=False)
    keys.add(box((0, 3.55, -4.3), (5.0, 0.15, 0.9)))
    blacks = m.part("BlackKeys", "Black", color=(10, 10, 12), collide="None", shadow=False)
    for i in range(14):
        x = -2.3 + i * 0.35
        if i % 7 in (2, 6):
            continue
        blacks.add(box((x, 3.71, -4.15), (0.16, 0.2, 0.5)))
    m.collide("Body", (0, 3.1, 0.6), (5.2, 1.4, 8.2))
    m.collide("Legs", (0, 1.2, 0), (4.8, 2.4, 7.2))
    m.collide("Lid", (0, 3.85, 0.6), (5.2, 0.2, 8.2))
    m.marker("Hook", (0, 5.2, 0.6), look=(0, 1, 0), up=(0, 0, -1))


@model
def PianoHoist(m):
    davit = m.part("Davit", "Yellow")
    davit.add(box((0, 0.3, 4.0), (3.0, 0.6, 3.0)))
    davit.add(box((0, 3.3, 4.0), (0.8, 6.0, 0.8)))
    davit.add(box((0, 6.3, -2.6), (0.8, 0.8, 14.0)))
    brace = m.part("Brace", "Yellow", collide="None", shadow=False)
    brace.add(beam((0, 1.8, 4.0), (0, 6.2, 0.6), 0.5, 0.5))
    pulley = m.part("Pulley", "SteelDark", collide="None", shadow=False)
    pulley.add(box((0, 5.6, -9.2), (1.0, 1.0, 0.8)))
    pulley.add(cyl((0, 5.2, -9.2), 0.5, 0.6, axis="X", seg=12))
    block = m.part("Block", "Red", collide="None", motion="Slide", axis=(0, -1, 0), pivot=(0, 3.6, -9.2), travel=40)
    block.add(box((0, 3.6, -9.2), (0.9, 1.4, 0.7), bevel=0.12))
    block.add(torus((0, 2.55, -9.2), 0.45, 0.14, axis="Z", seg=12, sides=6, arc=270, rot=(0, 0, 135)))
    rope = m.part("Rope", "Fabric", color=(150, 124, 86), collide="None", motion="Slide", axis=(0, -1, 0), pivot=(0, 3.6, -9.2), travel=40, shadow=False)
    rope.add(rod((0, 4.2, -9.2), (0, 5.0, -9.2), 0.08, seg=5))
    m.collide("Davit", (0, 3.3, 4.0), (3, 6.6, 3))
    m.collide("Davit", (0, 6.3, -2.6), (0.8, 0.8, 14))
    m.marker("Hook", (0, 2.3, -9.2), look=(0, -1, 0), up=(0, 0, -1))


@model
def Slingshot(m):
    foot_x = 12.45
    pouch_at = (0, 11.85, 0.28)
    motion = dict(motion="Slide", axis=(0, 0, 1), pivot=pouch_at, travel=16)
    posts = m.part("Posts", "Red", color=(158, 41, 38), material="SmoothPlastic")
    feet = m.part("Feet", "SteelDark", color=(54, 60, 68))
    guides = m.part("Guides", "Black", color=(63, 68, 76), material="Metal", collide="None")
    fittings = m.part("Tips", "Brass", color=(188, 137, 55), material="Metal", collide="None")
    sole = [
        (-1.82, 0.58), (1.82, 0.58), (1.82, 1.44), (1.54, 1.72), (1.19, 2.19),
        (1.01, 3.25), (0.86, 9.40), (0.88, 13.92), (1.07, 15.20), (-1.07, 15.20),
        (-0.88, 13.92), (-0.86, 9.40), (-1.01, 3.25), (-1.19, 2.19), (-1.54, 1.72), (-1.82, 1.44),
    ]
    feet.add(box((0, 0.34, 0.25), (24.9, 0.6, 1.08), bevel=0.12))
    m.collide("Feet", (0, 0.32, 0.25), (24.6, 0.56, 0.98))
    for side in (-1, 1):
        x = side * foot_x
        tower = prism(sole, -0.98, 0.98, axis="Z", center=(x, 0, 0))
        bmesh.ops.bevel(tower, geom=list(tower.edges), offset=0.13, segments=1, affect="EDGES", clamp_overlap=True)
        posts.add(tower)
        feet.add(box((x, 0.46, 0), (4.62, 0.92, 4.9), bevel=0.20))
        guides.add(box((x, 14.44, -0.04), (2.72, 4.4, 2.45), bevel=0.26))
        guides.add(box((x, 16.71, -0.04), (2.3, 0.64, 2.13), bevel=0.14))
        for z in (-1.66, 1.66):
            guides.add(box((x, 0.93, z), (3.65, 0.48, 0.86), bevel=0.10))
        fittings.add(cyl((x - side * 1.43, 15.37, -0.04), 0.83, 0.46, axis="X", seg=24, bevel=0.09))
        fittings.add(cyl((x + side * 1.43, 15.37, -0.04), 0.78, 0.38, axis="X", seg=24, bevel=0.08))
        m.collide("Feet", (x, 0.45, 0), (4.44, 0.9, 4.72))
        m.collide("Posts", (x, 7.5, 0), (1.64, 13.4, 1.72))
        m.collide("Posts", (x, 15.06, -0.04), (2.52, 3.75, 2.24))

    pouch = m.part("Pouch", "Rubber", color=(49, 47, 48), material="Leather", collide="None", **motion)
    shell = lathe([
        (0, -0.72), (0.64, -0.72), (0.83, -0.59), (0.98, -0.26), (1, 0.29),
        (0.94, 0.43), (0.79, 0.35), (0.74, 0.15), (0.61, -0.19), (0, -0.33),
    ], axis=(0, 0, -1), seg=24)
    for vertex in shell.verts:
        x, y, z = vertex.co
        radius = math.hypot(x, y)
        if radius > 1e-6:
            squaring = radius / (x ** 4 + y ** 4) ** 0.25
            vertex.co.x = x * squaring * 2.47
            vertex.co.y = y * squaring * 1.62
            if y > 0:
                notch = max(0, 1 - (vertex.co.x / 2.05) ** 2)
                vertex.co.y *= 1 - 0.51 * notch
        vertex.co.y += pouch_at[1]
        vertex.co.z = z * 1.4 + pouch_at[2]
    pouch.add(shell)
    ears = m.part("PouchTrim", "Red", color=(149, 41, 38), material="SmoothPlastic", collide="None", **motion)
    for side in (-1, 1):
        ears.add(box((side * 2.37, 11.97, 0.37), (0.72, 1.21, 1.16), bevel=0.17))
    m.marker("Pouch", pouch_at)
    m.marker("Board", (0, 2.75, 3.4))
    m.marker("Seat", (0, 12.08, -1.15))
    m.marker("PouchL", (-2.74, 12.06, 0.22))
    m.marker("PouchR", (2.74, 12.06, 0.22))
    m.marker("BandL", (-(foot_x - 1.67), 15.37, -0.04))
    m.marker("BandR", (foot_x - 1.67, 15.37, -0.04))


@model
def BounceCastle(m):
    bounce_castle(m)


TILT = math.radians(8)


def tilt(x, h, z, base=2.0):
    return (x, base + h * math.cos(TILT) + z * math.sin(TILT), -h * math.sin(TILT) + z * math.cos(TILT))


@model
def PinballTable(m):
    angle = (-8, 0, 0)
    normal = (0, math.cos(TILT), -math.sin(TILT))
    field = m.part("Field", "Blue", color=(28, 60, 130))
    field.add(box(tilt(0, -0.5, 0), (60.0, 1.0, 120.0), rot=angle))
    rails = m.part("Rails", "Wood", material="WoodPlanks", color=(130, 92, 58))
    for sx in (-1, 1):
        rails.add(box(tilt(sx * 30.6, 1.1, 0), (1.6, 3.8, 121.6), rot=angle))
    rails.add(box(tilt(0, 1.1, 60.6), (59.6, 3.8, 1.6), rot=angle))
    for sx in (-1, 1):
        rails.add(box(tilt(sx * 18.0, 1.1, -60.6), (25.6, 3.8, 1.6), rot=angle))
    rails.add(box(tilt(24.0, 1.1, 10.0), (1.0, 3.8, 98.0), rot=angle))
    legs = m.part("Legs", "SteelDark")
    for sx in (-1, 1):
        for z in (-55.0, 0.0, 55.0):
            top = tilt(sx * 28.0, -0.5, z)
            legs.add(box((top[0], top[1] / 2, top[2]), (1.2, top[1], 1.2)))
    bumpers = m.part("Bumpers", "White", collide="Boxes")
    caps = m.part("BumperCaps", "Neon", material="Neon", color=(255, 80, 160), collide="None", shadow=False)
    spots = [(-10.0, 30.0), (10.0, 30.0), (0.0, 42.0), (-14.0, 10.0), (14.0, 10.0)]
    for index, (x, z) in enumerate(spots):
        centre = tilt(x, 1.5, z)
        bumpers.add(cyl(centre, 2.6, 3.0, axis=normal, seg=16))
        caps.add(cyl(tilt(x, 3.1, z), 2.2, 0.4, axis=normal, seg=16))
        m.collide("Bumpers", centre, (5.2, 3.0, 5.2), rot=angle)
        m.marker(f"Bumper{index + 1}", tilt(x, 3.4, z), look=normal, up=(0, 0, -1))
    slings = m.part("Slings", "Red", color=(200, 40, 40))
    for sx in (-1, 1):
        points = [(sx * 20.0, -38.0), (sx * 20.0, -28.0), (sx * 14.0, -40.0)]
        flat = prism([(p[0], p[1]) for p in points], 0.0, 2.6, axis="Y", split=False, rot=None)
        flat.transform(Matrix.Rotation(-TILT, 4, "X"))
        flat.transform(Matrix.Translation((0, 2.0, 0)))
        slings.add(flat)
        m.collide("Slings", tilt(sx * 18.0, 1.3, -35.0), (6.0, 2.6, 10.0), rot=angle)
    for name, sx in (("FlipperL", -1), ("FlipperR", 1)):
        hinge = tilt(sx * 11.0, 1.2, -48.0)
        flipper = m.part(name, "Yellow", color=(240, 196, 40), collide="Boxes", motion="Hinge", axis=normal if sx < 0 else (0, -normal[1], -normal[2]), pivot=hinge, travel=40)
        flipper.add(box(tilt(sx * 7.4, 1.2, -50.0), (8.0, 2.2, 2.0), rot=(-8, sx * 18, 0)))
        flipper.add(cyl(hinge, 1.3, 2.2, axis=normal, seg=14))
        m.collide(name, tilt(sx * 7.4, 1.2, -50.0), (8.0, 2.2, 2.0), rot=(-8, sx * 18, 0))
        m.marker(name, hinge, look=normal, up=(0, 0, -1))
    m.collide("Field", tilt(0, -0.5, 0), (60, 1.0, 120), rot=angle)
    for sx in (-1, 1):
        m.collide("Rails", tilt(sx * 30.6, 1.0, 0), (1.6, 4.0, 121.6), rot=angle)
    m.collide("Rails", tilt(0, 1.0, 60.6), (59.6, 4.0, 1.6), rot=angle)
    m.marker("Launch", tilt(27.0, 1.0, -56.0), look=(0, math.sin(TILT), math.cos(TILT)))
    m.marker("Drain", tilt(0, 0.0, -61.0), look=(0, 0, -1))


@model
def CarWash(m):
    car_wash(m)


@model
def IceCreamTruck(m):
    body = m.part("Body", "White", color=(240, 238, 232))
    body.add(box((0, 6.4, 2.0), (7.6, 6.8, 12.0)))
    body.cut(box((3.8, 6.6, 2.0), (1.2, 3.2, 6.0)))
    body.add(box((0, 4.6, -6.4), (7.2, 3.2, 4.8)))
    body.add(prism([(-8.8, 3.0), (-4.0, 3.0), (-4.0, 6.2), (-6.8, 6.2)], -3.6, 3.6, axis="X"))
    trim = m.part("Trim", "Pink", material="SmoothPlastic", color=(236, 120, 170))
    trim.add(box((0, 3.7, 2.0), (8.2, 0.8, 12.4)))
    trim.add(box((0, 9.9, 2.0), (8.2, 0.6, 12.4)))
    trim.add(box((4.55, 8.45, 2.0), (1.4, 0.2, 6.6), rot=(0, 0, -18)))
    glass = m.part("Glass", "Glass", collide="None", transparency=0.35, shadow=False)
    glass.add(prism([(-6.85, 4.4), (-5.4, 4.4), (-5.4, 6.0), (-6.65, 6.0)], -3.4, 3.4, axis="X", split=False))
    counter = m.part("Counter", "Stone", material="Marble", color=(220, 216, 210), collide="None", shadow=False)
    counter.add(box((4.05, 5.05, 2.0), (0.9, 0.3, 6.0)))
    wheels = m.part("Wheels", "Rubber", shadow=False)
    for x in (-3.4, 3.4):
        for z in (-5.6, 5.0):
            tire, rim = wheel((x, 1.4, z), 1.4, 0.9, axis="X", seg=16)
            wheels.add(tire, rim)
    cone = m.part("Cone", "Wood", color=(214, 168, 96), collide="None")
    cone.add(lathe([(0.0, 10.0), (0.4, 10.0), (1.2, 12.8), (0, 12.8)], center=(0, 0, 4.0), seg=12))
    scoop = m.part("Scoop", "Pink", material="SmoothPlastic", color=(250, 170, 200), collide="None")
    scoop.add(sphere((0, 13.4, 4.0), 1.5, subdiv=2))
    m.collide("Body", (0, 6.4, 2.0), (7.8, 7.0, 12.2))
    m.collide("Body", (0, 4.6, -6.0), (7.2, 3.2, 5.6))
    m.collide("Wheels", (0, 1.4, 0), (7.6, 2.8, 12.4))
    m.marker("Serve", (5.2, 0, 2.0), look=(-1, 0, 0))
    for index in range(10):
        m.marker(f"Queue{index + 1}", (6.5 + index * 2.4, 0, 2.0), look=(-1, 0, 0))
