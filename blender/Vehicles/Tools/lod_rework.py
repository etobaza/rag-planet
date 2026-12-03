import math

import bmesh
from mathutils import Vector

import propkit
import vehiclekit
from vehiclekit import CHROME, DARK, LENS, PAINT, RED, RIM, TRIM, TYRE, Vehicle

GLASS = (138, 160, 182)
HUB = (180, 184, 190)
FIGURE = (163, 162, 165)
SADDLE = (62, 56, 55)
CREAM = (246, 225, 193)
STATIONS = (
    (-9.55, 3.90, 1.25, 4.40, 1.95, 4.34, 3.20, 3.95, 3.40, 3.30, 3.45),
    (-7.75, 4.10, 1.15, 4.44, 2.00, 4.36, 3.57, 3.98, 3.70, 3.30, 3.74),
    (-7.60, 4.42, 2.00, 4.42, 2.00, 4.36, 3.59, 3.98, 3.72, 3.30, 3.76),
    (-6.80, 4.40, 3.35, 4.40, 3.35, 4.36, 3.68, 3.98, 3.80, 3.30, 3.84),
    (-4.80, 4.40, 3.35, 4.40, 3.35, 4.38, 3.92, 3.98, 4.02, 3.30, 4.06),
    (-4.00, 4.42, 2.00, 4.42, 2.00, 4.38, 3.96, 3.98, 4.10, 3.33, 4.14),
    (-3.85, 4.10, 0.80, 4.46, 2.00, 4.38, 3.97, 3.98, 4.11, 3.34, 4.15),
    (-3.10, 4.10, 0.75, 4.50, 2.00, 4.38, 4.02, 3.95, 4.18, 3.40, 4.22),
    (-1.40, 4.10, 0.75, 4.50, 2.00, 4.38, 4.08, 3.95, 4.25, 3.40, 6.43),
    (3.40, 4.10, 0.75, 4.50, 2.00, 4.38, 4.08, 3.95, 4.25, 3.40, 6.43),
    (3.85, 4.10, 0.80, 4.46, 2.00, 4.38, 4.07, 3.95, 4.22, 3.40, 5.6875),
    (4.00, 4.42, 2.00, 4.42, 2.00, 4.38, 4.07, 3.95, 4.21, 3.40, 5.44),
    (4.80, 4.40, 3.35, 4.40, 3.35, 4.38, 4.00, 3.95, 4.10, 3.38, 4.12),
    (6.80, 4.40, 3.35, 4.40, 3.35, 4.36, 3.92, 3.95, 4.03, 3.35, 4.07),
    (7.60, 4.42, 2.00, 4.42, 2.00, 4.36, 3.89, 3.95, 4.00, 3.35, 4.04),
    (7.75, 4.10, 1.15, 4.44, 2.00, 4.36, 3.88, 3.95, 3.99, 3.35, 4.03),
    (9.55, 3.90, 1.25, 4.40, 1.95, 4.34, 3.45, 3.95, 3.80, 3.30, 3.86),
)
COWL, ROOF_FRONT, ROOF_REAR, DECK = STATIONS[7], STATIONS[8], STATIONS[9], STATIONS[12]
PILLARS = {(7, 3): 0, (7, 5): 1, (9, 3): 1, (9, 5): 0, (10, 3): 1, (10, 5): 0, (11, 3): 1, (11, 5): 0}
NOSE = 9.55
AXLES = (-5.8, 5.8)
TRACK, RADIUS, TYRE_WIDTH = 3.9, 1.53, 1.02
PROUD, PANE = 0.16, 0.4


def hull():
    bm = bmesh.new()
    rings = []
    for z, w0, yb, w, ym, ws, ys, wg, yg, wr, yr in STATIONS:
        half = ((w0, yb), (w, ym), (ws, ys), (wg, yg), (wr, yr))
        ring = [*half, *((-x, y) for x, y in reversed(half))]
        rings.append([bm.verts.new((x, y, z)) for x, y in ring])
    count = len(rings[0])
    for segment, (a, b) in enumerate(zip(rings, rings[1:])):
        for i in range(count):
            j = (i + 1) % count
            quad = (a[i], a[j], b[j], b[i])
            turn = PILLARS.get((segment, i))
            if turn is not None:
                bm.faces.new((quad[0], quad[1], quad[2 + turn]))
                bm.faces.new((quad[turn], quad[2], quad[3]))
            elif (a[i].co - a[j].co).length > 1e-5 or (b[i].co - b[j].co).length > 1e-5:
                bm.faces.new(quad)
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def pane(corners, normal):
    lift = normal.normalized() * (PROUD - PANE / 2)
    return vehiclekit.panel([tuple(Vector(corner) + lift) for corner in corners], PANE)


def raked(low, high, start, stop, inset):
    def at(t, side):
        z = low[0] + (high[0] - low[0]) * t
        wide = low[9] + (high[9] - low[9]) * t - inset
        return (side * wide, low[10] + (high[10] - low[10]) * t, z)

    normal = Vector((0, high[0] - low[0], low[10] - high[10]))
    if normal.y < 0:
        normal = -normal
    return pane((at(start, -1), at(start, 1), at(stop, 1), at(stop, -1)), normal)


def side(mirror, low0, low1, high1, high0):
    wg, yg, wr, yr = ROOF_FRONT[7:]

    def at(t, z):
        return (mirror * (wg + (wr - wg) * t), yg + (yr - yg) * t, z)

    normal = Vector((mirror * (yr - yg), wg - wr, 0))
    return pane((at(0.07, low0), at(0.07, low1), at(0.74, high1), at(0.74, high0)), normal)


def face(x, y, wide, tall, end):
    deep = 0.4
    z = end * (NOSE + PROUD - deep / 2)
    return propkit.box((x, y, z), (wide, tall, deep), split=False)


def hub(mirror, z):
    bm = bmesh.new()
    out = mirror * (TRACK + TYRE_WIDTH / 2 + PROUD)
    ring = [bm.verts.new((out, RADIUS + 0.85 * math.cos(i * math.pi / 3), z + 0.85 * math.sin(i * math.pi / 3))) for i in range(6)]
    tip = bm.verts.new((out - mirror * 0.5, RADIUS, z))
    bm.faces.new(ring)
    for a, b in zip(ring, ring[1:] + ring[:1]):
        bm.faces.new((b, a, tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def CarLod():
    car = Vehicle("CarLod")
    bumpers = [propkit.box((0, 1.87, end * 9.53), (9.0, 0.62, 0.66), split=False) for end in (-1, 1)]
    car.mesh("Body", sharp=10).add(PAINT, hull()).add(TRIM, bumpers)
    glass = [raked(COWL, ROOF_FRONT, 0.12, 0.9, 0.35), raked(DECK, ROOF_REAR, 0.14, 0.9, 0.35)]
    tyres, hubs, lenses, tails = [], [], [], []
    for mirror in (-1, 1):
        glass.append(side(mirror, -2.6, 0.9, 0.9, -1.5))
        glass.append(side(mirror, 1.2, 3.5, 3.2, 1.2))
        lenses.append(face(mirror * 3.1, 2.72, 1.5, 0.56, -1))
        tails.append(face(mirror * 3.2, 3.0, 1.6, 0.6, 1))
        for z in AXLES:
            tyres.append(propkit.cyl((mirror * TRACK, RADIUS, z), RADIUS, TYRE_WIDTH, axis="X", seg=12))
            hubs.append(hub(mirror, z))
    grille = face(0, 2.72, 4.5, 0.56, -1)
    trim = car.mesh("Trim")
    trim.add(GLASS, glass).add(DARK, grille).add(TYRE, tyres).add(HUB, hubs).add(LENS, lenses).add(RED, tails)
    return car


def bar(a, b, wide, deep, taper=1.0):
    a, b = Vector(a), Vector(b)
    along = (b - a).normalized()
    side = Vector((1, 0, 0)) - along * along.x
    if side.length < 1e-4:
        side = Vector((0, 0, 1))
    side.normalize()
    up = along.cross(side)
    bm = bmesh.new()
    rings = []
    for at, scale in ((a, 1.0), (b, taper)):
        corners = ((-1, -1), (1, -1), (1, 1), (-1, 1))
        rings.append([bm.verts.new(at + side * (u * wide * scale / 2) + up * (v * deep * scale / 2)) for u, v in corners])
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(rings[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def hoop(center, radius, inner, width, seg):
    bm = bmesh.new()
    x, y, z = center
    rings = []
    for i in range(seg):
        angle = 2 * math.pi * i / seg
        c, s = math.cos(angle), math.sin(angle)
        rings.append([bm.verts.new((x + u, y + r * c, z + r * s)) for u, r in ((-width / 2, radius), (width / 2, radius), (0, inner))])
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def shell(stations):
    bm = bmesh.new()
    rings = []
    for z, wide, low, high in stations:
        middle = low + (high - low) * 0.62
        ring = ((-wide, low), (wide, low), (wide, middle), (wide * 0.5, high), (-wide * 0.5, high), (-wide, middle))
        rings.append([bm.verts.new((x, y, z)) for x, y in ring])
    for a, b in zip(rings, rings[1:]):
        for i in range(6):
            j = (i + 1) % 6
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def rider(seat):
    lean = Vector((0, math.cos(0.42), -math.sin(0.42)))
    hips = Vector((0, seat[1] + 0.25, seat[2]))
    neck = hips + lean * 2.0
    pieces = [bar(hips, neck, 2.0, 1.0), bar(neck, neck + lean * 1.2, 1.2, 1.2)]
    reach = Vector((0, -math.cos(1.03), -math.sin(1.03)))
    for mirror in (-1, 1):
        shoulder = hips + lean * 1.8 + Vector((mirror * 1.5, 0, 0))
        pieces.append(bar(shoulder - reach * 0.3, shoulder + reach * 2.35, 0.98, 0.98))
    hip = hips + lean * 0.1
    knee = hip + Vector((0, -math.cos(0.63), -math.sin(0.63))) * 1.3
    foot = knee + Vector((0, -math.cos(0.62), math.sin(0.62))) * 1.5
    pieces.append(bar(hip - (knee - hip) * 0.2, knee + (knee - hip) * 0.3, 1.76, 0.98))
    pieces.append(bar(knee, foot, 1.5, 0.9))
    return pieces


def BicycleLod():
    cycle = Vehicle("BicycleLod")
    crank, lug, head, rear, front = (0, 1.26, 0.22), (0, 2.73, 0.69), (0, 3.16, -1.83), (0, 1.3, 2.05), (0, 1.3, -2.46)
    frame = [bar(lug, head, 0.26, 0.26), bar(crank, (0, 2.96, -1.9), 0.3, 0.3), bar(crank, (0, 3.02, 0.78), 0.28, 0.28)]
    for mirror in (-1, 1):
        axle = (mirror * 0.27, 1.3, 2.05)
        frame.append(bar((mirror * 0.2, 1.26, 0.22), axle, 0.17, 0.17))
        frame.append(bar((mirror * 0.14, 2.71, 0.7), axle, 0.17, 0.17))
        frame.append(bar((mirror * 0.27, 1.3, -2.46), (mirror * 0.2, 2.78, -1.95), 0.2, 0.2))
    frame.append(bar((0, 2.66, -1.99), (0, 3.5, -1.73), 0.62, 0.3))
    cycle.mesh("Body", sharp=10, loose=True).add(PAINT, frame)
    trim = cycle.mesh("Trim", sharp=10, loose=True)
    for hub in (front, rear):
        trim.add(TYRE, hoop(hub, 1.3, 1.08, 0.26, 12))
        for turn in (0.5, 0.5 + math.pi / 2):
            reach = Vector((0, math.cos(turn), math.sin(turn))) * 1.1
            trim.add(RIM, bar(Vector(hub) - reach, Vector(hub) + reach, 0.1, 0.1))
    trim.add(SADDLE, propkit.box((0, 3.08, 0.83), (0.62, 0.22, 1.0), split=False))
    trim.add(CHROME, bar((0, 3.42, -1.76), (0, 4.14, -1.02), 0.16, 0.16), bar((-1.2, 4.16, -0.98), (1.2, 4.16, -0.98), 0.22, 0.22))
    trim.add(FIGURE, rider((0, 3.2, 0.85)))
    return cycle


def ScooterLod():
    scooter = Vehicle("ScooterLod")
    body = scooter.mesh("Body", allow="poke", sharp=10, loose=True)  # The cowl starts inside the seat column and the rider.
    body.add(
        PAINT,
        bar((0, 0.72, -0.74), (0, 3.08, -1.62), 1.78, 0.34, 0.58),
        propkit.box((0, 0.7, -0.18), (2.32, 0.22, 1.5), split=False),
        shell(((0.28, 0.5, 0.78, 1.5), (1.0, 0.86, 1.03, 2.42), (2.2, 0.82, 1.43, 2.32), (2.88, 0.47, 1.15, 1.6))),
        bar((0, 2.2, -2.2), (0, 3.45, -1.82), 0.9, 0.66),
        bar((0, 1.36, -3.43), (0, 2.06, -2.78), 0.74, 0.14),
        bar((0, 2.04, -2.84), (0, 2.04, -1.79), 0.74, 0.14),
    )
    trim = scooter.mesh("Trim", sharp=10, loose=True)
    for z in (-2.30, 1.9):
        trim.add(TYRE, propkit.cyl((0, 0.95, z), 0.95, 0.5, axis="X", seg=12))
        trim.add(RIM, propkit.cyl((0, 0.95, z), 0.5, 0.58, axis="X", seg=6))
    trim.add(TRIM, bar((0, 0.95, -2.30), (0, 2.3, -1.98), 0.92, 0.2))
    trim.add(CREAM, propkit.box((0, 1.54, 0.46), (1.1, 1.68, 0.74), split=False))
    trim.add(SADDLE, propkit.box((0, 2.49, 0.8), (1.14, 0.3, 1.46), split=False))
    trim.add(DARK, bar((0, 3.2, -1.8), (0, 3.62, -1.12), 0.18, 0.18), bar((-1.2, 3.65, -1.05), (1.2, 3.65, -1.05), 0.22, 0.22))
    trim.add(LENS, propkit.box((0, 3.11, -2.26), (0.6, 0.6, 0.2), split=False))
    trim.add(RED, propkit.box((0, 1.84, 2.62), (0.5, 0.3, 0.3), split=False))
    scooter.resize(1.14)
    trim.add(FIGURE, rider((0, 3.021, 0.912)))
    return scooter
