import math
from bisect import bisect_right

import bmesh
from mathutils import Vector, geometry

from propkit import box, cyl, lathe, prism, rod, sweep, torus
from vehiclekit import CHROME, DARK, FABRIC, LENS, PAINT, RIM, STEEL, TRIM, TYRE, Vehicle, loft, side_prism, tyre

TANK_SCALE = 1.40


def track_belt(x, travel=0.0):
    circles = [(-6.4, 1.60, 1.08), (6.4, 1.60, 1.08),
               (-4.52, 1.22, 1.09), (4.52, 1.22, 1.09),
               (-4.2, 2.08, 0.96), (4.2, 2.08, 0.96)]
    points = [Vector((z + r * math.cos(i * math.tau / 48), y + r * math.sin(i * math.tau / 48)))
              for z, y, r in circles for i in range(48)]
    outline = [points[i] for i in geometry.convex_hull_2d(points)]
    lengths = [0.0]
    normals = []
    for i, p in enumerate(outline):
        edge = outline[(i + 1) % len(outline)] - p
        lengths.append(lengths[-1] + edge.length)
        n = Vector((-edge.y, edge.x)).normalized()
        normals.append(-n if n.dot(p - Vector((0, 1.6))) < 0 else n)
    mesh = bmesh.new()
    rings = []
    for tread in range(38):
        for phase, face in ((0.0, 0.035), (0.14, 0.12), (0.76, 0.12), (0.90, 0.035)):
            at = ((tread + phase + travel) % 38) * lengths[-1] / 38
            i = bisect_right(lengths, at) - 1
            t = (at - lengths[i]) / (lengths[i + 1] - lengths[i])
            j = (i + 1) % len(outline)
            p = outline[i].lerp(outline[j], t)
            first = (normals[i - 1] + normals[i]).normalized()
            last = (normals[i] + normals[j]).normalized()
            n = first.lerp(last, t).normalized()
            profile = [(-0.94, -0.16), (0.94, -0.16), (0.94, 0.01),
                       (0.87, face), (-0.87, face), (-0.94, 0.01)]
            ring = []
            for lateral, depth in profile:
                z, y = p + depth * n
                ring.append(mesh.verts.new((x + lateral, y, z)))
            rings.append(ring)
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for i in range(6):
            j = (i + 1) % 6
            mesh.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    return mesh


def tank_wheel(vehicle, name, center, radius):
    wheel = vehicle.mesh(name)
    x, y, z = center
    wheel.add(TYRE, tyre(center, radius, 1.54, seg=24, inner=0.72))
    wheel.add(TRIM, lathe([(radius * 0.68, -0.75), (radius * 0.79, -0.64),
                          (radius * 0.79, 0.64), (radius * 0.68, 0.75)], center, axis="X", seg=24))
    for side in (-1, 1):
        wheel.add((89, 92, 88), cyl((x + side * 0.77, y, z), radius * 0.57, 0.10, axis="X", seg=20))
        wheel.add(TRIM, cyl((x + side * 0.84, y, z), radius * 0.32, 0.10, axis="X", seg=16))


def Tank():
    vehicle = Vehicle("Tank")
    hull = vehicle.mesh("Hull", allow="islands")  # Separate light lenses, grille slats, and control grips.
    hull.add(TRIM, loft([(-8.84, 3.52, 2.60, 3.32, 0.19), (-8.04, 3.40, 0.42, 3.40, 0.30),
                         (-7.53, 3.40, 0.26, 3.51, 0.31), (-3.85, 3.40, 0.26, 3.82, 0.31),
                         (-2.22, 3.72, 1.32, 3.82, 0.38), (7.40, 3.72, 1.32, 3.82, 0.38),
                         (8.65, 3.56, 2.31, 3.69, 0.24)], split=True))
    hull.add(PAINT, loft([(-9.08, 4.47, 3.02, 3.36, 0.16), (-8.41, 4.99, 3.00, 3.72, 0.32),
                          (-6.12, 5.56, 3.28, 4.08, 0.30), (-3.20, 5.56, 3.28, 4.48, 0.42),
                          (4.30, 5.56, 3.28, 4.48, 0.42), (7.67, 5.55, 3.28, 4.40, 0.40),
                          (8.82, 4.85, 3.19, 3.83, 0.23)], split=True))
    hull.cut(box((-1.0, 2.71, -5.91), (4.42, 4.50, 4.05), bevel=0.15), color=TRIM)
    hull.cut(loft([(-7.98, 2.18, 2.91, 3.59, 0.12), (-6.12, 2.18, 2.91, 3.86, 0.12),
                   (-3.82, 2.18, 2.91, 4.17, 0.12)], x=-1.0),
             box((-1.0, 4.35, -5.26), (2.92, 1.90, 2.90), bevel=0.22), color=PAINT)
    hatch_trim = (87, 92, 81)
    hull.add(hatch_trim, box((-1.0, 4.18, -5.26), (3.23, 0.29, 3.23), bevel=0.11, rot=(-7.8, 0, 0)))
    hull.cut(box((-1.0, 4.24, -5.26), (2.86, 1.80, 2.84), bevel=0.20), color=hatch_trim)
    hull.add(DARK, box((-1.0, 0.98, -5.08), (1.52, 1.16, 1.16), bevel=0.10))
    hull.add(FABRIC, box((-1.0, 1.67, -5.12), (2.24, 0.26, 1.45), bevel=0.105),
             box((-1.0, 2.36, -4.37), (2.16, 1.53, 0.28), bevel=0.115, rot=(8, 0, 0)))
    hull.add((60, 64, 72), box((-1.0, 3.25, -4.25), (1.20, 0.49, 0.28), bevel=0.11, rot=(8, 0, 0)))
    hull.add(DARK, box((-1.0, 2.97, -7.11), (2.53, 0.60, 0.64), bevel=0.10),
             sweep([(-1.83, 3.075, -6.29), (-1.79, 2.88, -6.34), (-1.61, 2.80, -6.40),
                    (-0.39, 2.80, -6.40), (-0.21, 2.88, -6.34), (-0.17, 3.075, -6.29)], 0.095, sides=8))
    hull.add(STEEL, rod((-1.0, 2.94, -6.92), (-1.0, 2.80, -6.39), 0.12, seg=8))
    for x in (-1.53, -0.47):
        hull.add(DARK, box((x, 0.96, -6.32), (0.34, 1.10, 0.54), bevel=0.065))
        hull.add(STEEL, box((x, 1.45, -6.32), (0.76, 0.16, 0.67), bevel=0.045))
    for x in (-3.77, 3.77):
        hull.add(TRIM, box((x, 3.37, -9.05), (1.16, 0.31, 0.30), bevel=0.075))
        hull.add(LENS, box((x, 3.40, -9.205), (0.91, 0.115, 0.083), bevel=0.031))
    for x in (-2.45, 2.45):
        hull.add(TRIM, box((x, 4.46, 6.71), (3.28, 0.14, 2.16), bevel=0.067))
        for z in (5.97, 6.34, 6.71, 7.08, 7.45):
            hull.add((100, 105, 94), box((x, 4.545, z), (2.94, 0.105, 0.16), bevel=0.04))
    hull.add(TRIM, cyl((0, 4.48, 1.0), 2.52, 0.45, seg=24))
    turret = vehicle.mesh("Turret")
    turret.add(PAINT, loft([(-3.13, 1.24, 5.32, 6.15, 0.28), (-2.47, 1.91, 5.00, 6.56, 0.49),
                            (-0.83, 2.83, 4.67, 6.96, 0.73), (2.60, 3.01, 4.68, 6.96, 0.81),
                            (3.90, 2.77, 4.92, 6.84, 0.70), (4.70, 2.21, 5.14, 6.60, 0.48)]))
    turret.add(PAINT, lathe([(1.79, -0.11), (1.72, 0.07), (1.60, 0.14)], (0, 6.99, 1.06), seg=8))
    turret.add(TRIM, loft([(0.12, 0.67, 7.12, 7.38, 0.08), (0.48, 0.85, 7.12, 7.46, 0.12),
                           (1.64, 0.85, 7.12, 7.46, 0.12), (1.93, 0.68, 7.12, 7.36, 0.08)]))
    barrel = vehicle.mesh("Barrel")
    barrel.add(TRIM, lathe([(0.505, -1.23), (0.56, -0.96), (0.55, -0.49), (0.32, 0.12)], (0, 5.9, -2.8), axis="Z", seg=12))
    barrel.add(PAINT, lathe([(0.35, -8.83), (0.37, -5.72), (0.435, -3.48), (0.46, -1.08)],
                            (0, 5.9, -2.8), axis="Z", seg=12))
    barrel.add(TRIM, lathe([(0.35, -9.0), (0.405, -8.93), (0.405, -8.66)], (0, 5.9, -2.8), axis="Z", seg=12))
    for side, hand in ((-1, "L"), (1, "R")):
        vehicle.mesh("Track" + hand).add((65, 68, 66), track_belt(side * 4.4))
        skirt = vehicle.mesh("Skirt" + hand)
        skirt.add(TRIM, loft([(-8.09, 0.15, 3.00, 3.40, 0.07), (-6.84, 0.20, 2.82, 3.61, 0.12),
                              (-4.99, 0.20, 2.34, 3.61, 0.12), (5.28, 0.20, 2.34, 3.61, 0.12),
                              (6.33, 0.20, 2.92, 3.61, 0.12), (7.76, 0.15, 2.99, 3.48, 0.07)], x=side * 5.62))
        for start, end, y0, y1 in ((-7.86, -4.99, 3.12, 2.73), (-4.95, 0.02, 2.73, 2.73),
                                   (0.06, 5.25, 2.73, 2.73), (5.29, 7.79, 2.73, 3.14)):
            skirt.add(PAINT, loft([(start, 0.27, y0, 3.87, 0.16), (end, 0.27, y1, 3.87, 0.16)], x=side * 5.61))
    tank_wheel(vehicle, "Wheel", (-4.40, 1.60, -6.40), 0.92)
    tank_wheel(vehicle, "Roller", (-4.40, 1.22, -4.52), 0.94)
    vehicle.resize(TANK_SCALE)
    return vehicle


def Wheelchair():
    vehicle = Vehicle("Wheelchair")
    frame = vehicle.mesh("Frame")
    frame.add(FABRIC, box((0, 1.86, 0.12), (2.70, 0.28, 1.74), bevel=0.12),
              box((0, 2.95, 1.05), (2.67, 1.85, 0.27), bevel=0.12, rot=(9, 0, 0)))
    frame.add(DARK, box((0, 2.02, 0.92), (2.53, 0.25, 0.33), bevel=0.082))
    frame.add(TRIM, rod((-1.32, 1.42, 0.50), (1.32, 1.42, 0.50), 0.118, seg=12))
    for side in (-1, 1):
        x = side * 1.43
        plate = prism([(side * px, z) for px, z in [(0.09, -2.42), (1.19, -2.42), (1.23, -2.08),
                                                    (0.69, -1.76), (0.09, -1.76)]],
                      0.35, 0.51, split=False)
        bmesh.ops.bevel(plate, geom=plate.edges[:], offset=0.039, segments=1, affect="EDGES")
        frame.add(PAINT, sweep([(side * 1.13, 0.44, -2.13), (side * 1.23, 0.71, -2.00),
                                (x, 1.62, -1.13), (x, 1.77, -0.92), (x, 1.775, -0.08), (x, 1.78, 0.84),
                                (x, 1.93, 0.99), (x, 3.68, 1.26), (x, 3.88, 1.40),
                                (x, 3.92, 1.63)], 0.122, sides=10),
                  sweep([(x, 1.78, 0.83), (side * 1.28, 1.40, 0.53), (side * 1.24, 1.205, -0.47),
                         (side * 1.20, 1.04, -1.47)], 0.102, sides=8))
        frame.add(STEEL, cyl((side * 1.20, 1.075, -1.47), 0.162, 0.41, seg=12))
        frame.add(DARK,
                  side_prism([(1.88, -0.78), (2.18, -0.63), (2.52, 0.27), (2.63, 0.89),
                              (2.56, 1.07), (1.88, 0.98)], x - 0.095, x + 0.095),
                  cyl((x, 3.92, 1.73), 0.17, 0.47, axis="Z", seg=12, bevel=0.025),
                  plate)
    center = (-1.68, 1.42, 0.50)
    x, y, z = center
    wheel = vehicle.mesh("Wheel")
    wheel.add(TYRE, tyre(center, 1.42, 0.26, seg=32, inner=0.875))
    wheel.add(TRIM, torus(center, 1.245, 0.066, axis="X", seg=32))
    for i in range(8):
        a = math.tau * i / 8
        wheel.add((71, 72, 76), rod((x, y + 0.15 * math.cos(a), z + 0.15 * math.sin(a)),
                                   (x, y + 1.24 * math.cos(a), z + 1.24 * math.sin(a)), 0.063, seg=6))
    wheel.add(CHROME, torus((x - 0.30, y, z), 1.14, 0.060, axis="X", seg=32))
    for i in range(4):
        a = (i + 0.5) * math.tau / 4
        wheel.add(STEEL, rod((x, y + 1.25 * math.cos(a), z + 1.25 * math.sin(a)),
                             (x - 0.30, y + 1.14 * math.cos(a), z + 1.14 * math.sin(a)), 0.044, seg=8))
    wheel.add(DARK, lathe([(0.13, -0.245), (0.21, -0.18), (0.21, 0.12),
                           (0.09, 0.17), (0.09, 0.36)], center, axis="X", seg=12))
    caster_x = -1.20
    fork = vehicle.mesh("CasterFork")
    fork.add(TRIM, sweep([(caster_x - 0.218, 0.39, -1.36), (caster_x - 0.218, 0.73, -1.44),
                          (caster_x - 0.12, 0.835, -1.47), (caster_x + 0.12, 0.835, -1.47),
                          (caster_x + 0.218, 0.73, -1.44), (caster_x + 0.218, 0.39, -1.36)], 0.074, sides=8))
    caster = vehicle.mesh("Caster")
    center = (caster_x, 0.39, -1.36)
    caster.add(TYRE, tyre(center, 0.39, 0.23, seg=24, inner=0.55))
    caster.add(RIM, cyl(center, 0.25, 0.27, axis="X", seg=16))
    caster.add(TRIM, cyl(center, 0.098, 0.40, axis="X", seg=12))
    return vehicle
