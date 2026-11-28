import math

import bmesh
from propkit import beam, box, cyl, lathe, model, prism, ring, rock, rod, span, sphere, sweep, torus, wheel
from park_stations import target_board
from sedan_donor import build_crash_car
from rocket_albedo import HEIGHT as ROCKET_HEIGHT, atlas as rocket_atlas, uv as rocket_uv
from train_donor import build_train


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


@model
def Rocket(m):
    atlas = rocket_atlas()
    hull = m.part("Body", "White", texture=atlas)
    profile = [
        (2.54, 1.57), (2.72, 1.78), (2.84, 2.39), (2.84, 5.20),
        (2.84, 8.00), (2.82, 11.75), (2.78, 15.87), (2.71, 19.13),
        (2.62, 21.15), (2.48, 22.39), (2.37, 22.77), (2.16, 23.55),
        (1.83, 24.40), (1.38, 25.30), (.90, 26.15), (.48, 26.85),
        (.22, 27.18), (.045, ROCKET_HEIGHT),
    ]
    hull.add(rocket_uv(lathe(profile, seg=32), "Shell"))

    fins = m.part("Fins", "Red", texture=atlas)
    mounts = m.part("LandingShoes", "SteelDark", texture=atlas, collide="None")
    for angle in (-90, 0, 90):
        fin = prism([(2.58, 2.64), (2.71, 9.45), (3.21, 8.92), (4.90, 2.12),
                     (4.99, 1.02), (4.71, .69), (4.32, .74), (3.71, 2.50)],
                    -.19, .19, axis="X", rot=(0, angle, 0), split=False)
        bmesh.ops.bevel(fin, geom=list(fin.edges), offset=.10, segments=1, affect="EDGES")
        fins.add(rocket_uv(fin, "Red", (.65, 9.5)))
        offset = math.radians(angle)
        x, z = math.sin(offset), math.cos(offset)
        shoe = box((x*4.63, .72, z*4.63), (1.12, .51, 1.12), bevel=.13, rot=(0, angle, 0))
        mounts.add(rocket_uv(shoe, "Graphite", (.44, 1.05)))
        m.collide("Fins", (x*4.11, 1.66, z*4.11), (.42, 1.54, 1.42), rot=(0, angle, 0))
        m.collide("Fins", (x*3.39, 5.03, z*3.39), (.40, 4.88, 1.0), rot=(0, angle, 0))

    nozzle = m.part("Nozzle", "SteelDark", texture=atlas)
    section = [(1.30, .26), (1.61, .26), (1.74, .47), (1.64, .82), (1.37, 1.34),
               (1.28, 1.65), (1.64, 1.65), (1.64, 1.84), (1.06, 1.84),
               (1.09, 1.41), (1.27, .73)]
    nozzle.add(rocket_uv(lathe(section, seg=24, closed=True), "Graphite", (.26, 1.85)))
    m.collide("Nozzle", (0, .80, 0), (2.34, .97, 2.34))

    ports = m.part("Trim", "Steel", texture=atlas, collide="None", union=False)
    windows = m.part("Window", "Glass", texture=atlas, material="Glass", collide="None",
                     transparency=.08, shadow=False)
    for y, z in [(9.56, -2.83), (13.43, -2.81), (17.30, -2.76)]:
        rim = lathe([(.61, -.22), (.70, -.15), (.72, .11), (.60, .24), (.48, .24),
                     (.47, -.13)], center=(0, y, z), axis=(0, 0, -1), seg=20, closed=True)
        ports.add(rocket_uv(rim, "Steel", (y-.73, y+.73)))
        pane = lathe([(.46, -.16), (.47, .175), (.425, .226)], center=(0, y, z),
                     axis=(0, 0, -1), seg=20)
        windows.add(rocket_uv(pane, "Window", (y-.48, y+.48)))

    seat = m.part("Harness", "SteelDark", texture=atlas, collide="None", union=False)
    def seat_shape(mesh, tile):
        seat.add(rocket_uv(mesh, tile, (2.8, 8.4)))

    seat_shape(box((0, 5.82, -2.94), (2.85, 3.7, .60), bevel=.18), "Graphite")
    seat_shape(box((0, 5.95, -3.27), (2.58, 2.61, .42), bevel=.21), "Seat")
    seat_shape(box((0, 7.56, -3.27), (1.77, .73, .39), bevel=.17), "Seat")
    seat_shape(box((0, 4.53, -3.70), (3.38, .58, 1.72), bevel=.24), "Seat")
    seat_shape(box((0, 3.17, -4.50), (2.83, .36, 1.20), bevel=.10), "Graphite")
    for side in (-1, 1):
        x = side * 1.56
        seat_shape(beam((x, 4.57, -3.12), (x, 3.24, -4.52), .34, .31, bevel=.045), "Steel")
        rail = sweep([(side*2.25, 4.48, -4.43), (side*2.25, 5.72, -4.76),
                      (side*2.25, 7.15, -4.23), (side*2.20, 7.23, -3.21)], .18, sides=10)
        seat_shape(rail, "Ochre")
        seat_shape(rod((side*1.45, 4.78, -2.71), (side*2.25, 4.83, -4.54),
                       .14, seg=10), "Graphite")
        seat_shape(rod((side*1.09, 7.23, -3.03), (side*2.22, 7.23, -3.25),
                       .14, seg=10), "Graphite")

    for bottom, top, width, cross in [
        (1.88, 8.0, 5.15, 2.35), (8.0, 15.87, 5.10, 2.32), (15.87, 21.15, 4.80, 2.15),
        (21.15, 23.50, 4.01, 1.83), (23.50, 25.30, 2.66, 1.12), (25.30, 27.10, 1.18, .56),
    ]:
        for angle in (0, 90):
            m.collide("Body", (0, (bottom+top)/2, 0), (width, top-bottom, cross), rot=(0, angle, 0))
    m.marker("Seat", (0, 5.60, -4.05))
    m.marker("Strap", (0, 6.00, -4.05))
    m.marker("Exhaust", (0, .22, 0), look=(0, -1, 0), up=(0, 0, -1))


@model
def RocketPad(m):
    atlas = rocket_atlas()
    pad = m.part("Pad", "Concrete", texture=atlas)
    pad.add(rocket_uv(box((0, .52, 0), (23.55, 1.04, 23.55), bevel=.27), "Deck"))
    m.collide("Pad", (0, .48, 0), (23.4, .96, 23.4))
    plate = m.part("Plate", "SteelDark", texture=atlas, shadow=False)
    plate.add(rocket_uv(lathe([(4.32, .93), (4.40, 1.03), (4.33, 1.25), (4.14, 1.39),
                               (2.11, 1.39), (1.95, 1.19), (1.95, .93)], seg=32, closed=True),
                        "Graphite", (.90, 1.43)))
    m.collide("Plate", (0, 1.16, 0), (5.95, .43, 5.95))
    for x, z in ((-4.63, 0), (4.63, 0), (0, 4.63)):
        plate.add(rocket_uv(box((x, 1.445, z), (1.38, .89, 1.38), bevel=.13),
                            "Graphite", (1.0, 1.91)))
        m.collide("Plate", (x, 1.44, z), (1.25, .88, 1.25))

    gx = 8.69
    pivot = (6.78, 23.45, 0)
    tower = m.part("Gantry", "SteelDark", texture=atlas, union=False)
    def structure(mesh):
        tower.add(rocket_uv(mesh, "Graphite", (1.0, 27.3)))

    structure(box((gx, 1.57, 0), (4.15, 1.25, 4.02), bevel=.15))
    h = 1.40
    levels = (2.1, 6.78, 11.41, 16.10, 20.78, 25.08)
    for sx in (-1, 1):
        for sz in (-1, 1):
            structure(box((gx+sx*h, 13.65, sz*h), (.55, 23.27, .55), bevel=.055))
            m.collide("Gantry", (gx+sx*h, 13.4, sz*h), (.54, 23.1, .54))
        for y in levels:
            structure(box((gx+sx*h, y, 0), (.42, .33, 2.72), bevel=.037))
            structure(box((gx, y+.038, sx*h), (2.72, .34, .45), bevel=.043))
        for index, (bottom, top) in enumerate(zip(levels, levels[1:])):
            side = 1 if index % 2 else -1
            structure(beam((gx+side*(h-.21), bottom+.14, sx*h+.027), (gx-side*(h-.20), top-.14, sx*h+.027),
                           .32, .27, bevel=.034))
            structure(beam((gx+sx*h+.032, bottom+.14, -side*(h-.25)), (gx+sx*h+.032, top-.11, side*(h-.26)),
                           .31, .29, bevel=.036))
    structure(box((gx, 25.23, 0), (3.88, .47, 3.70), bevel=.11))
    structure(box((8.05, 23.45, 0), (1.1, 1.79, 1.61), bevel=.15))
    for y in (22.41, 24.43):
        structure(box((7.44, y, 0), (1.88, .37, 1.48), bevel=.09))
    structure(cyl((pivot[0], 23.42, 0), .17, 2.21, seg=16, bevel=.029))
    m.collide("Gantry", (gx, 1.55, 0), (4.1, 1.20, 4.0))
    m.collide("Gantry", (gx, 25.23, 0), (3.80, .43, 3.63))

    access = m.part("Boarding", "SteelDark", texture=atlas, union=False)
    def stair(mesh, tile="Steel"):
        access.add(rocket_uv(mesh, tile, (1.04, 6.3)))

    stairs = [(-10.89, 1.015)]
    for index in range(6):
        y, z = 1.46 + index*.56, -10.89 + index*.77
        stairs += [(z, y), (z+.77, y)]
        m.collide("Boarding", (0, (y+1.03)/2, z+.385), (3.27, y-1.03, .77))
    stairs += [(-6.27, 4.66), (-5.43, 4.66), (-5.43, 1.015)]
    stair(prism(stairs, -1.65, 1.65, axis="X"), "Graphite")
    m.collide("Boarding", (0, 2.845, -5.85), (3.27, 3.63, .84))
    for side in (-1, 1):
        for z, y in ((-10.47, 1.44), (-8.16, 3.13), (-5.93, 4.61)):
            stair(rod((side*1.57, y-.23, z), (side*1.57, y+1.63, z), .135, seg=10), "Ochre")
        stair(sweep([(side*1.57, 3.04, -10.47), (side*1.57, 4.73, -8.16),
                     (side*1.57, 6.21, -5.93), (side*1.57, 6.22, -5.57)], .134, sides=10), "Ochre")

    rail = m.part("TowerRail", "Yellow", texture=atlas, collide="None", union=False)
    for height in (25.98, 26.73):
        for side in (-1, 1):
            rail.add(rocket_uv(rod((gx-1.13, height, side*1.18), (gx+1.13, height, side*1.18),
                                   .098, seg=10), "Ochre", (25.12, 26.85)))
            rail.add(rocket_uv(rod((gx+side*1.13, height+.027, -1.18),
                                   (gx+side*1.13, height+.027, 1.18), .094, seg=10),
                               "Ochre", (25.12, 26.85)))
    for sign in (-1, 1):
        for side in (-1, 1):
            x, z = gx+sign*1.13, side*1.18
            rail.add(rocket_uv(rod((x, 25.40, z), (x, 26.80, z), .127, seg=10),
                               "Ochre", (25.12, 26.85)))

    arm = m.part("Arm", "SteelDark", texture=atlas, motion="Hinge", axis=(0, 1, 0), pivot=pivot, travel=80)
    def linkage(piece, tile="Graphite"):
        arm.add(rocket_uv(piece, tile, (22.6, 24.29)))

    linkage(ring(pivot, .52, .328, 1.1, seg=20), "Ochre")
    linkage(prism([(3.58, -.50), (5.70, -.315), (6.43, -.30), (6.50, -.20), (6.50, .21),
                   (6.43, .30), (5.70, .315), (3.58, .51)],
                  23.19, 23.72, axis="Y", split=False))
    linkage(box((3.56, 23.46, 0), (.82, 1.15, 1.76), bevel=.17))
    for side in (-1, 1):
        linkage(box((3.13, 23.46, side*.79), (.64, .70, .35), bevel=.073), "Ochre")
    m.collide("Arm", (5.04, 23.45, 0), (2.92, .51, .59))
    m.collide("Arm", (3.58, 23.46, 0), (.72, .98, 1.61))
    m.marker("Mount", (0, 1.44, 0))
    m.marker("Control", (-8.25, 0, -9.1))
    m.marker("Board", (0, 1.1, -10.25))


@model
def CrashCar(m):
    build_crash_car(m)


@model
def Train(m):
    build_train(m)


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
    roof = m.part("Roof", "Brick")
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
    target_board(m)


@model
def WreckingBall(m):
    hinge = (0, 40.82, 0)
    head = (0, 7.55, 0)
    motion = dict(motion="Hinge", axis=(1, 0, 0), pivot=hinge, travel=75)
    ochre, graphite = (215, 165, 72), (47, 51, 57)
    frame = m.part("Frame", "Yellow", color=ochre)
    brackets = m.part("Brackets", "SteelDark", color=(60, 66, 71), union=False)
    footing = m.part("Footing", "Concrete", color=(149, 156, 165), union=False)
    housing = m.part("Housing", "SteelDark", color=graphite)
    for sx in (-1, 1):
        footing.add(box((sx * 9.62, .55, 0), (3.65, 1.10, 15.65), bevel=.19))
        m.collide("Footing", (sx * 9.62, .55, 0), (3.57, 1.10, 15.57))
        for sz in (-1, 1):
            foot = (sx * 9.62, 1.32, sz * 6.32)
            top = (sx * 8.10, 41.94, sz * .92)
            frame.add(beam(foot, top, 1.73, 1.66, bevel=.13))
            brackets.add(box((foot[0], 1.36, foot[2]), (2.60, .66, 2.24), bevel=.13))
            brackets.add(box((foot[0], 1.85, foot[2] * .986), (2.04, .65, 1.90), bevel=.1))
            m.collide_beam("Frame", foot, top, 1.68, 1.61)
            m.collide("Frame", (foot[0], 1.36, foot[2]), (2.52, .66, 2.18))
        brackets.add(box((sx * 9.39, 7.19, 0), (.86, .92, 10.40), bevel=.1))
        frame.add(box((sx * 8.09, 41.92, 0), (2.70, 2.84, 3.94), bevel=.15))
        m.collide("Frame", (sx * 9.39, 7.19, 0), (.80, .84, 10.34))
        housing.add(box((sx * 1.89, 41.30, 0), (1.56, 2.63, 3.64), bevel=.20))
        housing.add(cyl((sx * 2.69, 40.82, 0), 1.24, .45, axis="X", seg=20, bevel=.09))
        housing.add(cyl((sx * 2.90, 40.82, 0), .94, .25, axis="X", seg=18, bevel=.055))
        for z in (-1.26, 1.26):
            housing.add(cyl((sx * 2.62, 42.16, z), .18, .29, axis="X", seg=8, bevel=.04))
        m.collide("Housing", (sx * 1.91, 41.30, 0), (1.51, 2.51, 3.51))
    frame.add(box((0, 42.56, 0), (18.41, 1.69, 2.30), bevel=.14))
    housing.add(box((0, 43.53, 0), (5.85, .54, 3.02), bevel=.11))
    housing.add(cyl(hinge, .39, 2.49, axis="X", seg=20, bevel=.035))
    m.collide("Frame", (0, 42.56, 0), (18.35, 1.63, 2.23))

    chain = m.part("Chain", "SteelDark", color=(61, 66, 74), collide="None", shadow=False, union=False, **motion)
    chain.add(ring(hinge, .76, .55, .86, axis="X", seg=20))
    for i in range(17):
        link = torus((0, 0, 0), .64, .14, axis="Z", seg=16, sides=7)
        offset = 39.08 - 1.63 * i
        for vertex in link.verts:
            x, y, z = vertex.co
            x, y = x * .86, y * 1.55 + offset
            vertex.co = (z, y, -x) if i % 2 else (x, y, z)
        chain.add(link)

    def ball_paint(_point, face, _normal):
        if 7.28 < face.y < 7.74:
            return (77, 83, 92)
        if face.y >= 11.48:
            return (61, 66, 74)
        return graphite

    ball = m.part("Ball", "SteelDark", collide="None", paint=ball_paint, union=False, **motion)
    ball.add(lathe([
        (0, 3.28), (.86, 3.28), (1.72, 3.64), (2.80, 4.23), (3.72, 5.39),
        (4.10, 6.42), (4.25, 7.14), (4.35, 7.28), (4.39, 7.47), (4.38, 7.74),
        (4.28, 7.89), (4.14, 8.82), (3.71, 9.79), (2.77, 10.91), (1.62, 11.40),
        (1.24, 11.48), (1.05, 11.75), (1.13, 11.84), (1.13, 12.15), (.86, 12.36), (0, 12.36),
    ], seg=32))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("Ball", head)
    m.marker("Control", (10.45, 0, -11.40))
    m.marker("Target", (0, 0, -13))
    m.marker("Staging", (0, 0, -5))
    m.marker("Send", (-8.9, 2.5, -9.25))


@model
def Catapult(m):
    hinge = (0, 6.6, 0)
    cup_z = 12.16
    motion = dict(motion="Hinge", axis=(-1, 0, 0), pivot=hinge, travel=110)
    chassis = m.part("Base", "SteelDark", color=(54, 60, 68))
    chassis.add(box((0, 0.47, 3.55), (9.6, 0.94, 22.8), bevel=0.18))
    supports = m.part("Supports", "Red", color=(158, 41, 38), material="SmoothPlastic")
    caps = m.part("Iron", "Brass", color=(188, 137, 55), material="Metal", collide="None")
    plates = m.part("Plates", "Steel", color=(126, 137, 150), material="Metal", collide="None")
    cheek_profile = [
        (-7.17, 0.66), (14.15, 0.66), (14.15, 1.20), (13.82, 1.52), (7.00, 1.52),
        (1.38, 6.92), (1.16, 7.47), (0.55, 7.88), (-0.55, 7.88),
        (-1.15, 7.48), (-1.42, 6.92), (-6.36, 1.64), (-7.17, 1.29),
    ]
    for side in (-1, 1):
        x = side * 3.65
        cheek = prism(cheek_profile, x - 0.73, x + 0.73, axis="X", split=False)
        bmesh.ops.bevel(cheek, geom=list(cheek.edges), offset=0.13, segments=1, affect="EDGES", clamp_overlap=True)
        supports.add(cheek)
        window = prism([(-4.48, 1.66), (5.03, 1.66), (0, 5.86)], x - 0.93, x + 0.93, axis="X", split=False)
        bmesh.ops.bevel(window, geom=list(window.edges), offset=0.17, segments=1, affect="EDGES", clamp_overlap=True)
        supports.cut(window)
        caps.add(cyl((side * 4.45, 6.6, 0), 0.89, 0.38, axis="X", seg=24, bevel=0.08))
        caps.add(ring((side * 2.92, 6.6, 0), 1.06, 0.84, 0.44, axis="X", seg=24))
        for z in (-7.82, 14.93):
            plates.add(box((x, 0.73, z), (2.06, 1.08, 0.65), bevel=0.11))
        m.collide("Supports", (x, 1.14, 3.35), (1.38, 0.75, 21.4))
        m.collide_beam("Supports", (x, 1.4, -5.45), (x, 6.65, 0), 1.12, 1.04)
        m.collide_beam("Supports", (x, 1.4, 6.55), (x, 6.65, 0), 1.12, 1.04)

    arm = m.part("Arm", "SteelDark", color=(67, 73, 83), **motion)
    shaft = cyl(hinge, 0.67, 5.51, axis="X", seg=24, bevel=0.10)
    for x in (-1.36, 0, 1.36):
        bmesh.ops.bisect_plane(
            shaft, geom=shaft.verts[:] + shaft.edges[:] + shaft.faces[:],
            dist=1e-5, plane_co=(x, 0, 0), plane_no=(1, 0, 0),
        )
    arm.add(shaft)
    arm.add(beam((0, 6.33, 0.13), (0, 1.87, cup_z + 0.05), 1.60, 0.89, bevel=0.12))
    arm.add(box((0, 2.40, cup_z - 0.18), (1.76, 1.28, 1.72), bevel=0.18))
    bucket = m.part("Bucket", "SteelDark", color=(63, 68, 76), **motion)
    lip = m.part("BucketLip", "Steel", color=(141, 149, 160), material="Metal", collide="None", **motion)

    def cup_profile(profile, closed=False):
        mesh = lathe(profile, seg=24, closed=closed)
        for vertex in mesh.verts:
            x, _, z = vertex.co
            radius = math.hypot(x, z)
            if radius > 1e-6:
                squaring = radius / (x ** 4 + z ** 4) ** 0.25
                vertex.co.x = x * squaring
                vertex.co.z = z * squaring * 1.18
            vertex.co.z += cup_z
        return mesh

    bucket.add(cup_profile([
        (0, 2.78), (1.46, 2.78), (1.99, 3.02), (2.22, 3.40), (2.33, 3.68),
        (2.29, 3.91), (2.11, 3.88), (1.95, 3.64), (1.79, 3.42), (1.45, 3.22), (0, 3.22),
    ]))
    lip.add(cup_profile([
        (1.96, 3.76), (2.46, 3.76), (2.53, 3.95), (2.52, 4.10),
        (2.45, 4.24), (2.22, 4.24), (2.13, 4.12), (2.02, 3.94),
    ], closed=True))
    m.collide("Base", (0, 0.45, 3.55), (9.42, 0.9, 22.62))
    m.collide_beam("Arm", (0, 6.37, 0.16), (0, 1.87, cup_z + 0.05), 1.48, 0.83)
    m.collide("Bucket", (0, 2.98, cup_z), (3.34, 0.47, 4.02))
    for side in (-1, 1):
        m.collide("Bucket", (side * 2.10, 3.74, cup_z), (0.48, 0.76, 4.64))
        m.collide("Bucket", (0, 3.74, cup_z + side * 2.50), (3.76, 0.76, 0.58))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("Load", (0, 3.6, cup_z), look=(0, 1, 0), up=(0, 0, -1))
    m.marker("Launch", (0, 14.0, -6.0), look=(0, math.sin(math.radians(38)), -math.cos(math.radians(38))))
    m.marker("Control", (8, 0, 6))


@model
def SwingCrate(m):
    hinge = (0, 28.0, 0)
    motion = {"motion": "Hinge", "axis": (1, 0, 0), "pivot": hinge, "travel": 55}
    frame = m.part("Frame", "Yellow", color=(215, 165, 72), union=False)
    hardware = m.part("HingeHardware", "SteelDark", color=(61, 66, 74), collide="None", union=False)
    footing = m.part("Footing", "Concrete", color=(77, 83, 92), union=False)
    for sx in (-1, 1):
        side = sx * 8.4
        for sz in (-1, 1):
            foot, crown = (side, .68, sz * 4.28), (side, 28.66, sz * .72)
            frame.add(beam(foot, crown, 1.32, 1.4, up=(1, 0, 0), bevel=.11))
            m.collide_beam("Frame", foot, crown, 1.28, 1.34)
            footing.add(box((side, .35, sz * 4.28), (2.6, .70, 2.5), bevel=.12))
            m.collide("Footing", (side, .34, sz * 4.28), (2.55, .68, 2.44))
        frame.add(box((side, 28.63, 0), (1.9, 2.25, 3.0), bevel=.15))
        frame.add(box((side, 15.37, 0), (.86, .81, 5.4), bevel=.085))
        hardware.add(ring((sx * 9.43, 28.0, 0), .85, .36, .40, axis="X", seg=18))
        m.collide("Frame", (side, 15.37, 0), (.84, .78, 5.37))
    frame.add(box((0, 29.24, 0), (18.78, 1.52, 1.87), bevel=.13))
    hardware.add(cyl(hinge, .32, 19.37, axis="X", seg=18, bevel=.065, split=True))
    m.collide("Frame", (0, 29.24, 0), (18.75, 1.48, 1.82))

    chains = m.part("Chains", "SteelDark", color=(47, 51, 57), collide="None", shadow=False,
                    union=False, **motion)
    for sx in (-1, 1):
        x = sx * 2.03
        chains.add(ring((x, 28, 0), .57, .34, .72, axis="X", seg=18))
        for index in range(14):
            y = 27.22 - index * 1.042
            link = torus((x, y, 0), .305, .092, axis="X" if index % 2 else "Z", seg=12, sides=6)
            for vertex in link.verts:
                vertex.co.y = y + (vertex.co.y - y) * 1.83
            chains.add(link)

    plank_seams = (8.01, 9.13, 10.25, 11.37, 12.49)

    def crate_paint(point, face, normal):
        board = sum(face.y > seam for seam in plank_seams)
        return (153, 118, 84) if abs(normal.y) < .8 and board % 2 else (114, 89, 65)

    crate = m.part("Crate", "Wood", paint=crate_paint, **motion)
    trim = m.part("CrateTrim", "SteelDark", color=(47, 51, 57), collide="None", union=False, **motion)
    crate_body = box((0, 9.92, 0), (6.17, 5.92, 5.92), bevel=.23, split=False)
    for seam in plank_seams:
        bmesh.ops.bisect_plane(crate_body, geom=crate_body.verts[:] + crate_body.edges[:] + crate_body.faces[:],
                              dist=1e-5, plane_co=(0, seam, 0), plane_no=(0, 1, 0))
    crate.add(crate_body)
    for sx in (-1, 1):
        trim.add(box((sx * 2.03, 12.98, 0), (.75, .31, 1.43), bevel=.095))
        for sz in (-1, 1):
            trim.add(box((sx * 2.94, 9.92, sz * 2.79), (.70, 6.03, .72), bevel=.09))
    for y in (7.12, 12.72):
        for sz in (-1, 1):
            trim.add(box((0, y, sz * 2.87), (5.62, .53, .58), bevel=.065))
    m.collide("Crate", (0, 9.92, 0), (6.56, 6.04, 6.26))

    deck = m.part("Deck", "SteelDark", color=(61, 66, 74), union=False)
    rails = m.part("DeckRails", "Steel", color=(125, 133, 145), union=False)
    ramp_base = (0, .17, -19.55)
    ramp_end = (0, 6.02, -9.55)
    deck.add(beam(ramp_base, ramp_end, 11.7, .47, bevel=.10))
    deck.add(box((0, 6.0, 3.05), (14.6, .50, 25.4), bevel=.10))
    m.collide_beam("Deck", ramp_base, ramp_end, 11.55, .47)
    m.collide("Deck", (0, 6.0, 3.05), (14.55, .50, 25.34))
    for sx in (-1, 1):
        side = sx * 6.8
        for z in (-7.96, .45, 12.21):
            deck.add(box((side, 3.07, z), (.55, 6.14, .71), bevel=.075))
            m.collide("Deck", (side, 3.07, z), (.52, 6.12, .69))
        for z in (-8.87, -2.72, 3.38, 9.46, 15.24):
            rails.add(box((sx * 7.02, 7.04, z), (.23, 1.75, .23), bevel=.04))
        rails.add(beam((sx * 7.02, 7.87, -9.01), (sx * 7.02, 7.87, 15.37), .24, .24, bevel=.047))
        m.collide("DeckRails", (sx * 7.02, 7.09, 3.14), (.24, 1.67, 24.28))
        rise_low = (sx * 5.66, 1.25, -19.28)
        rise_high = (sx * 5.66, 7.26, -9.34)
        rails.add(beam(rise_low, rise_high, .22, .22, bevel=.045))
        m.collide_beam("DeckRails", rise_low, rise_high, .22, .22)
        for z in (-18.91, -14.62, -10.14):
            rail_y = rise_low[1] + (z - rise_low[2]) * (rise_high[1] - rise_low[1]) / (rise_high[2] - rise_low[2])
            rails.add(box((sx * 5.66, rail_y - .48, z), (.19, 1.04, .19), bevel=.032))
            m.collide("DeckRails", (sx * 5.66, rail_y - .48, z), (.18, 1.02, .18))
    m.marker("Hinge", hinge, look=(1, 0, 0))
    m.marker("Crate", (0, 9.92, 0))
    m.marker("Approach", (0, 0, -21.0))
    m.marker("Stand", (0, 6.25, -3.3))
    m.marker("Control", (10.8, 0, 5.0))


@model
def Boulder(m):
    stone = m.part("Rock", "Rock", collide="Mesh")
    stone.add(rock((0, 0, 0), (10, 9.4, 10), seed=11, rough=0.14, flat=0.03, facets=11))
    m.marker("Center", (0, 4.7, 0))
