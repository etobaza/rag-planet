import math

import bmesh

from propkit import box, cyl, lathe, rod, sweep
from vehiclekit import CHROME, DARK, LENS, PAINT, RED, RIM, STEEL, TRIM, TYRE, Vehicle, loft, loop_lathe, spokes, tyre


CREAM = (246, 225, 193)
SADDLE = (62, 56, 55)


def closed_sections(sections):
    bm = bmesh.new()
    rings = [[bm.verts.new(point) for point in section] for section in sections]
    for a, b in zip(rings, rings[1:]):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def cycle_wheel(vehicle, center, radius, width, count, inner, hub):
    wheel = vehicle.mesh("Wheel")
    wheel.add(TYRE, tyre(center, radius, width, seg=32, inner=inner))
    edge = radius * inner
    wheel.add(RIM,
              loop_lathe([(edge + 0.034, -width * 0.31), (edge - 0.019, -width * 0.37),
                          (edge - 0.093, -width * 0.23), (edge - 0.093, width * 0.23),
                          (edge - 0.019, width * 0.37), (edge + 0.034, width * 0.31)], center, 32),
              cyl(center, hub, width * 0.94, axis="X", seg=16),
              spokes(center, hub * 0.67, edge - 0.045, width * 0.25, count, radius * 0.087))


def handlebar(trim, height, bottom, front, clamp, metal, grip_z=-0.73):
    half = [(0, bottom, front), (0.29, bottom + 0.02, front + 0.06),
            (0.51, bottom + 0.12, front + 0.22), (0.70, height - 0.08, -1.21),
            (0.88, height, -0.91), (1.12, height, -0.61)]
    trim.add(metal, sweep([(-x, y, z) for x, y, z in reversed(half[1:])] + half, 0.078, sides=10))
    trim.add(STEEL, box((0, bottom + 0.005, front + 0.005), (0.34, 0.21, 0.31), bevel=0.045))
    trim.add(CHROME, rod(clamp, (0, bottom - 0.015, front), 0.102, seg=12))
    for sign in (-1, 1):
        trim.add(DARK, rod((sign * 0.87, height, grip_z - 0.20), (sign * 1.19, height, grip_z + 0.20), 0.128, seg=12))


def platform(x, z):
    outer = [(0.255, 0.095), (0.197, 0.182), (-0.197, 0.182), (-0.255, 0.095),
             (-0.255, -0.095), (-0.197, -0.182), (0.197, -0.182), (0.255, -0.095)]
    bm = bmesh.new()
    rings = [[bm.verts.new((x + u * sx, 1.26 + h, z + v * sz)) for u, v in outer]
             for sx, sz, h in [(0.91, 0.91, -0.07), (1, 1, -0.037), (1, 1, 0.037),
                               (0.91, 0.91, 0.07), (0.54, 0.46, 0.07), (0.54, 0.46, -0.07)]]
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for i in range(8):
            j = (i + 1) % 8
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def Bicycle():
    vehicle = Vehicle("Bicycle")
    frame = vehicle.mesh("Frame")
    crank = (0, 1.26, 0.22)
    lug = (0, 2.73, 0.69)
    head = (0, 3.16, -1.83)
    frame.add(PAINT, rod(lug, head, 0.123, seg=8),
              rod(crank, (0, 3.12, -1.80), 0.155, seg=8),
              rod(crank, (0, 2.778, 0.705), 0.132, seg=10),
              rod((0, 2.841, -1.946), (0, 3.263, -1.806), 0.173, seg=12),
              cyl(crank, 0.191, 0.48, axis="X", seg=16))
    for sign in (-1, 1):
        axle = (sign * 0.24, 1.3, 2.05)
        frame.add(PAINT, sweep([(sign * 0.171, 1.26, 0.24), (sign * 0.249, 1.27, 0.67), axle],
                                0.086, sides=8),
                  sweep([axle, (sign * 0.25, 1.68, 1.70), (sign * 0.235, 2.30, 1.11),
                         (sign * 0.06, 2.71, 0.70)], 0.085, sides=8))
    trim = vehicle.mesh("Trim")
    trim.add(CHROME, rod((0, 2.745, 0.69), (0, 3.056, 0.81), 0.085, seg=12),
             cyl((0, 1.3, 2.05), 0.107, 0.67, axis="X", seg=12))
    frame.add(STEEL, rod((0, 2.775, 0.705), (0, 2.846, 0.73), 0.148, seg=12),
             rod((0, 3.263, -1.806), (0, 3.335, -1.782), 0.186, seg=12))
    trim.add(SADDLE, loft([(0.337, 0.095, 3.048, 3.143, 0.034),
                           (0.57, 0.143, 2.995, 3.18, 0.054), (0.82, 0.277, 2.96, 3.20, 0.074),
                           (1.05, 0.372, 2.955, 3.20, 0.085), (1.23, 0.336, 2.98, 3.18, 0.072),
                           (1.32, 0.258, 3.005, 3.145, 0.054)]))
    fork = vehicle.mesh("Fork")
    fork.add(PAINT, sweep([(-0.268, 1.30, -2.46), (-0.27, 2.17, -2.22), (-0.25, 2.58, -2.023),
                           (-0.18, 2.727, -1.96), (0, 2.749, -1.96), (0.18, 2.727, -1.96),
                           (0.25, 2.58, -2.023), (0.27, 2.17, -2.22), (0.268, 1.30, -2.46)],
                          0.102, sides=10))
    fork.add(STEEL, rod((0, 2.689, -1.996), (0, 2.775, -1.969), 0.178, seg=12))
    controls = vehicle.mesh("ForkTrim")
    controls.add(CHROME, cyl((0, 1.3, -2.46), 0.106, 0.678, axis="X", seg=12),
                 rod((0, 2.746, -1.980), (0, 2.94, -1.916), 0.071, seg=12),
                 rod((0, 3.22, -1.820), (0, 3.51, -1.727), 0.091, seg=12))
    handlebar(controls, 4.18, 3.83, -1.47, (0, 3.445, -1.744), CHROME)
    drive = vehicle.mesh("Crank")
    drive.add(STEEL, cyl(crank, 0.116, 0.80, axis="X", seg=16),
              cyl((0.293, 1.26, 0.22), 0.299, 0.097, axis="X", seg=24))
    for sign, name in [(-1, "PedalL"), (1, "PedalR")]:
        z = 0.22 - sign * 0.57
        drive.add(CHROME, rod((sign * 0.38, 1.26, 0.22), (sign * 0.401, 1.26, z), 0.083, seg=10),
                  cyl((sign * 0.449, 1.26, z), 0.068, 0.169, axis="X", seg=12))
        vehicle.mesh(name).add(DARK, platform(sign * 0.73, z))
    cycle_wheel(vehicle, (0, 1.3, -2.46), 1.3, 0.25, 8, 0.862, 0.151)
    return vehicle


def fender():
    sections = []
    for angle in (-73, -60, -45, -30, -15, 0, 15, 26):
        t = math.radians(angle)
        profile = [(-0.385, 1.012), (-0.385, 1.068), (-0.295, 1.139), (-0.14, 1.166),
                   (0.14, 1.166), (0.295, 1.139), (0.385, 1.068), (0.385, 1.012),
                   (0.29, 1.056), (-0.29, 1.056)]
        sections.append([(x, 0.95 + radius * math.cos(t), -2.30 + radius * math.sin(t)) for x, radius in profile])
    return closed_sections(sections)


def rear_cowl():
    sections = []
    for z, width, top, skirt, arch in [
        (0.27, 0.49, 1.49, 0.76, 0.78), (0.49, 0.69, 2.08, 0.72, 0.80),
        (0.75, 0.81, 2.30, 0.79, 0.97), (0.99, 0.86, 2.42, 1.03, 1.45),
        (1.27, 0.90, 2.48, 1.26, 1.81), (1.56, 0.91, 2.48, 1.43, 1.97),
        (1.90, 0.89, 2.44, 1.47, 2.015), (2.23, 0.82, 2.31, 1.43, 1.97),
        (2.51, 0.72, 2.13, 1.31, 1.83), (2.74, 0.56, 1.88, 1.22, 1.58),
        (2.89, 0.47, 1.57, 1.14, 1.32)]:
        height = top - skirt
        profile = [(-0.31, arch), (0.31, arch), (0.35, skirt), (width * 0.93, skirt + 0.03),
                   (width, skirt + height * 0.26), (width * 0.96, top - height * 0.28),
                   (width * 0.77, top - height * 0.08), (width * 0.48, top),
                   (-width * 0.48, top), (-width * 0.77, top - height * 0.08),
                   (-width * 0.96, top - height * 0.28), (-width, skirt + height * 0.26),
                   (-width * 0.93, skirt + 0.03), (-0.35, skirt)]
        sections.append([(x, y, z) for x, y in profile])
    return closed_sections(sections)


def leg_shield(front):
    sections = []
    seam = [(0.94, 0.38), (0.65, -0.18), (-0.65, -0.18), (-0.94, 0.38)]
    outline = ([(-1, 0.18), (-0.82, -0.90), (-0.50, -1.38), (0.50, -1.38),
                (0.82, -0.90), (1, 0.18)] + seam if front else
               list(reversed(seam)) + [(0.96, 0.90), (0.78, 1.2), (0.45, 0.50),
                                       (-0.45, 0.50), (-0.78, 1.2), (-0.96, 0.90)])
    for y, z, width, depth in [(0.71, -0.70, 0.80, 0.13), (1.02, -0.74, 0.90, 0.155),
                               (1.40, -0.84, 0.91, 0.16), (1.89, -1.075, 0.86, 0.15),
                               (2.12, -1.20, 0.83, 0.15),
                               (2.35, -1.38, 0.79, 0.15), (2.59, -1.56, 0.75, 0.14),
                               (2.81, -1.66, 0.68, 0.13),
                               (3.02, -1.62, 0.56, 0.11), (3.12, -1.59, 0.45, 0.09)]:
        sections.append([(x * width, y, z + d * depth) for x, d in outline])
    return closed_sections(sections)


def Scooter():
    vehicle = Vehicle("Scooter")
    body = vehicle.mesh("Body", allow="zfight")  # Inner and outer leg-shield skins share a fitted edge.
    body.add(PAINT, leg_shield(True), loft([(-0.93, 0.84, 0.68, 0.82, 0.055), (-0.84, 1.12, 0.60, 0.80, 0.065),
                          (-0.68, 1.18, 0.59, 0.80, 0.065), (0.19, 1.18, 0.59, 0.80, 0.065),
                          (0.45, 1.02, 0.62, 0.80, 0.065), (0.57, 0.79, 0.63, 0.80, 0.065)]))
    trim = vehicle.mesh("Trim")
    trim.add(CREAM, leg_shield(False),
             loft([(-0.90, 0.78, 0.75, 1.04, 0.07), (-0.80, 0.98, 0.77, 0.92, 0.06),
                   (-0.68, 1.05, 0.77, 0.92, 0.06), (0.18, 1.05, 0.77, 0.92, 0.06),
                   (0.46, 0.89, 0.79, 1.04, 0.08), (0.61, 0.64, 0.83, 1.16, 0.09)]),
             loft([(0.095, 0.37, 0.84, 1.17, 0.108), (0.31, 0.54, 0.84, 1.94, 0.14),
                   (0.49, 0.597, 0.86, 2.40, 0.14), (0.82, 0.53, 1.28, 2.39, 0.12)]))
    for sign in (-1, 1):
        trim.add(TRIM, box((sign * 0.60, 0.919, -0.43), (0.66, 0.059, 0.89), bevel=0.025))
    trim.add(SADDLE, loft([(0.075, 0.29, 2.38, 2.53, 0.061), (0.24, 0.47, 2.336, 2.596, 0.09),
                           (0.56, 0.57, 2.325, 2.65, 0.107), (0.89, 0.59, 2.33, 2.65, 0.11),
                           (1.18, 0.57, 2.339, 2.65, 0.112), (1.44, 0.48, 2.385, 2.63, 0.091),
                           (1.52, 0.392, 2.44, 2.585, 0.063)]))
    trim.add(DARK, loft([(0.66, 0.29, 0.87, 1.24, 0.088), (0.89, 0.32, 0.70, 1.31, 0.133),
                         (1.85, 0.26, 0.71, 1.23, 0.14), (2.04, 0.15, 0.83, 1.1, 0.066)], x=0.38),
             cyl((0, 0.95, 1.9), 0.16, 0.96, axis="X", seg=16))
    vehicle.mesh("Cover").add(PAINT, rear_cowl())
    trim.add(RED, box((0, 1.78, 2.736), (0.49, 0.24, 0.22), bevel=0.07, rot=(-24, 0, 0)))
    fork = vehicle.mesh("Fork")
    fork.add(PAINT, fender(),
             loft([(-2.32, 0.285, 2.28, 2.54, 0.09), (-2.21, 0.419, 2.19, 3.40, 0.14),
                   (-2.01, 0.48, 2.17, 3.49, 0.15), (-1.82, 0.43, 2.23, 3.48, 0.14),
                   (-1.61, 0.29, 3.07, 3.43, 0.10)]))
    controls = vehicle.mesh("ForkTrim")
    for sign in (-1, 1):
        controls.add(TRIM, rod((sign * .36, .935, -2.30), (sign * .35, 2.39, -1.96), .111, seg=12))
        controls.add(STEEL, rod((sign * .356,1.47,-2.175), (sign * .354,1.72,-2.118), .142, seg=12))
    controls.add(STEEL, cyl((0, 0.95, -2.30), 0.126, 0.86, axis="X", seg=16),
                 rod((0, 2.29, -1.985), (0, 3.13, -1.787), 0.129, seg=12),
                 box((0, 2.36, -1.968), (0.78, 0.22, 0.23), bevel=0.075))
    trim.add(STEEL, rod((0, 2.89, -1.842), (0, 3.122, -1.788), .18, seg=16))
    controls.add(DARK, lathe([(0.31, -0.144), (0.348, -0.108), (0.348, 0.07), (0.305, 0.11)],
                             (0, 3.11, -2.183), axis="Z", seg=24))
    controls.add(LENS, lathe([(0.172, -0.094), (0.267, -0.060), (0.292, -0.029), (0.295, 0.04)],
                             (0, 3.11, -2.309), axis="Z", seg=24))
    handlebar(controls, 3.65, 3.56, -1.61, (0, 3.31, -1.91), TRIM, grip_z=-0.74)
    for sign in (-1, 1):
        controls.add(SADDLE,
                     sweep([(sign * 0.78, 3.62, -1.04), (sign * 0.82, 3.88, -1.10),
                            (sign * 1.10, 4.08, -1.13)], 0.048, sides=8),
                     lathe([(0.164, -0.070), (0.191, -0.040), (0.191, 0.056), (0.158, 0.077)],
                           (sign * 1.11, 4.13, -1.13), axis="Z", seg=16))
        controls.add(STEEL,
                     lathe([(0.142, -0.046), (0.152, 0.016), (0.139, 0.038)],
                           (sign * 1.11, 4.13, -1.052), axis="Z", seg=16),
                     sweep([(sign * 0.70, 3.57, -1.21), (sign * 0.76, 3.50, -1.33),
                            (sign * 1.19, 3.49, -0.86)], 0.043, sides=8))
    cycle_wheel(vehicle, (0, 0.95, -2.30), 0.95, 0.50, 6, 0.706, 0.208)
    vehicle.resize(1.14)
    return vehicle
