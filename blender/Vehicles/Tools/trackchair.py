import math

import bmesh

from propkit import box, cyl, lathe, rod, sweep, torus
from vehiclekit import CHROME, DARK, FABRIC, RIM, STEEL, TRIM, TYRE, Vehicle, loft, tyre


OLIVE = (140, 151, 108)
DECK = (111, 124, 87)
WHEEL_GREEN = (123, 135, 99)
BELT = (65, 69, 67)
BLUE = (61, 116, 164)
CLOTH = (61, 70, 83)


def track_belt(x):
    radius = 1.48
    straight = 12.8
    turn = math.pi * radius
    length = 2 * (straight + turn)

    def point(distance, offset):
        if distance < straight:
            return 1.6 - radius - offset, -6.4 + distance
        if distance < straight + turn:
            angle = (distance - straight) / radius
            return 1.6 - (radius + offset) * math.cos(angle), 6.4 + (radius + offset) * math.sin(angle)
        if distance < 2 * straight + turn:
            return 1.6 + radius + offset, 6.4 - (distance - straight - turn)
        angle = (distance - 2 * straight - turn) / radius
        return 1.6 + (radius + offset) * math.cos(angle), -6.4 - (radius + offset) * math.sin(angle)

    mesh = bmesh.new()
    rings = []
    for index in range(38):
        for phase, raised in ((0.0, False), (0.14, True), (0.77, True), (0.90, False)):
            distance = (index + phase) * length / 38
            half = 0.94
            face = 0.12 if raised else 0.04
            profile = [(-half, -0.16), (half, -0.16), (half, 0.017),
                       (half - 0.08, face), (-half + 0.08, face), (-half, 0.017)]
            rings.append([mesh.verts.new((x + offset, *point(distance, depth))) for offset, depth in profile])
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for i in range(6):
            j = (i + 1) % 6
            mesh.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    return mesh


def tank_wheel(vehicle, name, center, radius, side):
    x, y, z = center
    wheel = vehicle.mesh(name)
    wheel.add(TYRE, tyre(center, radius, 1.44, seg=24, inner=0.77))
    wheel.add(WHEEL_GREEN, lathe([(radius * 0.70, -0.76), (radius * 0.83, -0.67),
                                  (radius * 0.83, 0.67), (radius * 0.70, 0.76)],
                                 center, axis="X", seg=24))
    for s in (-1, 1):
        wheel.add(DECK, cyl((x + s * 0.763, y, z), radius * 0.51, 0.10, axis="X", seg=20))
        wheel.add(STEEL, cyl((x + s * 0.825, y, z), radius * 0.24, 0.14, axis="X", seg=12))
    for i in range(6):
        angle = i * math.tau / 6
        wheel.add(DARK, cyl((x + side * 0.77, y + radius * 0.61 * math.cos(angle),
                             z + radius * 0.61 * math.sin(angle)), radius * 0.065, 0.055, axis="X", seg=8))


def Tank():
    vehicle = Vehicle("Tank")
    hull = vehicle.mesh("Hull")
    hull.add(DECK, loft([(-8.89, 2.99, 2.00, 3.30, 0.21), (-7.8, 3.45, 1.39, 3.70, 0.30),
                         (7.75, 3.45, 1.39, 3.70, 0.30), (8.95, 3.11, 2.05, 3.58, 0.26)], split=True))
    hull.add(OLIVE, loft([(-9.42, 4.33, 3.14, 3.41, 0.09), (-8.77, 5.19, 3.08, 3.65, 0.16),
                          (-6.05, 5.44, 3.24, 4.12, 0.18), (-4.43, 5.45, 3.24, 4.27, 0.17),
                          (3.75, 5.45, 3.24, 4.36, 0.17), (7.91, 5.43, 3.24, 4.37, 0.19),
                          (9.32, 4.95, 3.36, 4.09, 0.16)], split=True))
    hull.add(TRIM, cyl((0, 4.39, 1), 2.13, 0.39, seg=32))
    for x in (-2.6, 2.6):
        hull.add(FABRIC, box((x, 4.575, 6.12), (2.34, 0.30, 1.90), bevel=0.10),
                 box((x, 5.04, 7.02), (2.34, 1.04, 0.29), bevel=0.10, rot=(7, 0, 0)))
    hull.add(FABRIC, box((-2.6, 4.32, -5.16), (2.35, 0.25, 1.88), bevel=0.08),
             box((-2.6, 4.79, -4.21), (2.34, 1.05, 0.29), bevel=0.10, rot=(7, 0, 0)))
    for x in (-3.47, -1.73):
        hull.add(STEEL, rod((x, 4.00, -6.58), (x, 4.99, -6.34), 0.075, seg=10))
        hull.add(DARK, rod((x, 4.86, -6.37), (x, 5.18, -6.29), 0.108, seg=12))
    for z in (6.47, 6.90, 7.33, 7.76):
        hull.add(TRIM, box((0, 4.42, z), (1.67, 0.16, 0.23), bevel=0.049))
    hull.add(DECK, cyl((2.5, 4.20, -5.16), 0.87, 0.22, seg=24),
             box((2.5, 4.35, -5.53), (0.89, 0.22, 0.36), bevel=0.079))
    turret = vehicle.mesh("Turret")
    turret.add(OLIVE, loft([(-3.18, 1.35, 5.25, 6.31, 0.28), (-2.12, 2.13, 4.88, 6.61, 0.43),
                            (-0.39, 2.84, 4.59, 6.79, 0.50), (2.72, 2.86, 4.58, 6.79, 0.53),
                            (3.75, 2.34, 4.81, 6.58, 0.39), (4.33, 1.89, 5.00, 6.50, 0.32)]))
    turret.add(DECK, cyl((0.66, 6.85, 1.1), 0.99, 0.22, seg=24),
               box((-1.04, 6.87, 0.15), (0.70, 0.41, 0.87), bevel=0.10))
    turret.add(DARK, box((-1.04, 6.93, -0.251), (0.46, 0.135, 0.12), bevel=0.031))
    barrel = vehicle.mesh("Barrel")
    barrel.add(DECK, cyl((0, 5.9, -2.8), 0.63, 1.52, axis="X", seg=20))
    barrel.add(OLIVE, lathe([(0.41, -9.0), (0.45, -8.88), (0.42, -8.51), (0.31, -8.41),
                             (0.34, -4.35), (0.44, -4.19), (0.45, -3.63), (0.38, -3.52),
                             (0.45, -1.36), (0.56, -1.23), (0.57, -0.18)],
                            (0, 5.9, -2.8), axis="Z", seg=20))
    barrel.add(DARK, cyl((0, 5.9, -11.79), 0.28, 0.048, axis="Z", seg=20))
    for side, hand in ((-1, "L"), (1, "R")):
        x = side * 4.4
        vehicle.mesh("Track" + hand).add(BELT, track_belt(x))
        skirt = vehicle.mesh("Skirt" + hand)
        skirt.add(DECK, loft([(-7.84, 0.14, 3.04, 3.60, 0.075), (-6.92, 0.17, 2.66, 3.81, 0.09),
                              (6.50, 0.17, 2.66, 3.82, 0.09), (7.80, 0.14, 3.10, 3.61, 0.07)],
                             x=side * 5.38, split=True))
        for z in (-4.75, -1.60, 1.55, 4.70):
            skirt.add(OLIVE, box((side * 5.53, 3.25, z), (0.16, 0.89, 2.99), bevel=0.06))
        for z, name in ((-6.4, "Wheel" if side < 0 else "WheelRFront"), (6.4, "Wheel" + hand + "Rear")):
            tank_wheel(vehicle, name, (x, 1.6, z), 1.21, side)
        for i in range(5):
            tank_wheel(vehicle, f"Road{hand}{i+1}", (x, 1.22, (i - 2) * 2.26), 1.04, side)
    return vehicle


def chair_wheel(vehicle, name, side):
    center = (side * 1.68, 1.42, 0.50)
    x, y, z = center
    wheel = vehicle.mesh(name)
    wheel.add(TYRE, tyre(center, 1.42, 0.26, seg=36, inner=0.88))
    wheel.add(RIM, torus(center, 1.26, 0.067, axis="X", seg=36),
              cyl(center, 0.18, 0.43, axis="X", seg=16))
    wheel.add(STEEL, cyl((x - side * 0.20, y, z), 0.10, 0.32, axis="X", seg=12))
    for i in range(16):
        angle = math.tau * i / 16
        to = angle + (0.11 if i % 2 else -0.11)
        wheel.add(CHROME, rod((x + side * (0.13 if i % 2 else -0.13), y + 0.12 * math.cos(angle),
                               z + 0.12 * math.sin(angle)),
                              (x, y + 1.26 * math.cos(to), z + 1.26 * math.sin(to)), 0.035, seg=8))
    wheel.add(STEEL, torus((x + side * 0.30, y, z), 1.14, 0.060, axis="X", seg=36))
    for i in range(4):
        angle = (i + 0.5) * math.tau / 4
        wheel.add(RIM, rod((x, y + 1.25 * math.cos(angle), z + 1.25 * math.sin(angle)),
                           (x + side * 0.30, y + 1.14 * math.cos(angle), z + 1.14 * math.sin(angle)),
                           0.047, seg=8))


def Wheelchair():
    vehicle = Vehicle("Wheelchair")
    frame = vehicle.mesh("Frame")
    frame.add(CLOTH, box((0, 1.89, 0.05), (2.55, 0.22, 1.90), bevel=0.094),
              box((0, 2.95, 1.01), (2.55, 1.61, 0.24), bevel=0.092, rot=(9, 0, 0)))
    frame.add(STEEL, rod((-1.44, 1.42, 0.50), (1.44, 1.42, 0.50), 0.12, seg=14),
              rod((-1.39, 0.98, 0.11), (1.39, 1.78, 0.11), 0.085, seg=12),
              rod((1.39, 0.98, 0.34), (-1.39, 1.78, 0.34), 0.085, seg=12))
    for side, hand in ((-1, "L"), (1, "R")):
        x = side * 1.35
        frame.add(BLUE, sweep([(side * 1.03, 0.46, -1.95), (side * 1.17, 0.51, -1.72),
                               (x, 1.64, -1.01), (x, 1.82, -0.82), (x, 1.82, 0.83),
                               (x, 1.97, 0.99), (x, 3.62, 1.24), (x, 3.80, 1.36),
                               (x, 3.83, 1.83)], 0.095, sides=12),
                  sweep([(x, 1.81, 0.87), (x, 1.07, 0.75), (x, 0.96, 0.59),
                         (x, 0.96, -0.88), (side * 1.21, 1.06, -1.47)], 0.095, sides=12))
        frame.add(STEEL, sweep([(side * 1.44, 1.82, -0.59), (side * 1.44, 2.58, -0.63),
                                (side * 1.44, 2.67, -0.50), (side * 1.44, 2.67, 0.80),
                                (x, 2.55, 1.07)], 0.062, sides=10),
                  cyl((side * 1.20, 1.04, -1.47), 0.139, 0.36, seg=16))
        frame.add(DARK, cyl((x, 3.83, 1.72), 0.133, 0.55, axis="Z", seg=16),
                  box((side * 1.44, 2.73, 0.02), (0.29, 0.17, 1.54), bevel=0.075),
                  box((side * 0.62, 0.46, -1.94), (1.05, 0.14, 0.82), bevel=0.06))
        chair_wheel(vehicle, "Wheel" if side < 0 else "WheelR", side)
        caster_x = side * 1.20
        fork = vehicle.mesh("CasterFork" + hand)
        fork.add(BLUE, sweep([(caster_x - 0.181, 0.39, -1.36), (caster_x - 0.181, 0.73, -1.44),
                              (caster_x - 0.121, 0.835, -1.47), (caster_x + 0.121, 0.835, -1.47),
                              (caster_x + 0.181, 0.73, -1.44), (caster_x + 0.181, 0.39, -1.36)],
                             0.064, sides=10))
        caster = vehicle.mesh("CasterWheel" + hand)
        center = (caster_x, 0.39, -1.36)
        caster.add(TYRE, tyre(center, 0.39, 0.23, seg=24, inner=0.58))
        caster.add(RIM, cyl(center, 0.255, 0.16, axis="X", seg=20))
        caster.add(TRIM, cyl(center, 0.106, 0.39, axis="X", seg=14))
    return vehicle
