import math

import bmesh
import road_rework as car
from lawkit import WHITE, Model, wheel
from mathutils import Vector
from propkit import beam, box, cyl, lathe, rod, torus
from vehiclekit import PAINT, loft as slab

BLACK = (26, 27, 30)
DARK = (34, 35, 39)
BUMPER = (56, 58, 63)
CHASSIS = (40, 41, 45)
STEEL = (128, 133, 140)
GUNMETAL = (92, 96, 104)
CHROME = (196, 200, 206)
CARPET = (83, 75, 68)
CARD = (91, 82, 75)
PLASTIC = (47, 46, 45)
DASH = (85, 79, 73)
CLOTH = (100, 89, 82)
SEAM = (65, 60, 57)
LINER = (48, 47, 46)
GLASS = (225, 235, 245)
LAMP = (250, 244, 214)
AMBER = (239, 139, 40)
TAIL = (196, 38, 34)
RED = (235, 45, 40)
BLUE = (45, 95, 235)
CANVAS = (124, 120, 88)
FIELD = (60, 64, 52)
OLIVE = (90, 96, 64)
FEET = (0.54, -0.68, -1.84)
FLOOR = 0.83


class Recolor:
    def __init__(self, spec, colors):
        self.spec = spec
        self.colors = colors

    def add(self, color, *pieces):
        self.spec.add(self.colors.get(color, color), *pieces)
        return self


class Roofing:
    def __init__(self, spec, cuts):
        self.spec = spec
        self.cuts = cuts

    def add(self, color, piece):
        for axis, value in self.cuts:
            normal = (1, 0, 0) if axis == "X" else (0, 1, 0)
            bmesh.ops.bisect_plane(piece, geom=piece.verts[:] + piece.edges[:] + piece.faces[:], dist=1e-5, plane_co=[value * n for n in normal], plane_no=normal)
        self.spec.add(WHITE if color == PAINT else color, piece)


class Panes:
    def __init__(self):
        self.pieces = []

    def add(self, _color, piece):
        self.pieces.append(piece)


class Fittings:
    def __init__(self, model):
        self.model = model

    def mesh(self, name):
        if name.endswith("Frame"):
            return self.model.mesh(name, role="Frame")
        return Recolor(self.model.mesh(name, role="Glass"), {car.PANE: GLASS})


def lower(top, bottom, axles, radius, steps=4):
    reach = radius + 0.25
    end = math.asin(min(max(bottom - radius, 0.0) / reach, 0.99))
    half = [(reach * math.cos(angle), radius + reach * math.sin(angle)) for angle in (math.pi / 2 - (math.pi / 2 - end) * k / steps for k in range(steps + 1))]
    if bottom < radius:
        half.append((reach + 0.02, bottom))
    else:
        half[-1] = (half[-1][0], bottom)
    line = [(top[0][0], bottom)]
    for z in axles:
        line += [(z - delta, y) for delta, y in reversed(half[1:])] + [(z + delta, y) for delta, y in half]
    line.append((top[-1][0], bottom))
    return line


def ring(half, zs, ys):
    def y(z):
        return ys[0] + (ys[1] - ys[0]) * (z - zs[0]) / (zs[-1] - zs[0])

    right = [Vector((half, y(z), z)) for z in zs]
    left = [Vector((-half, y(z), z)) for z in reversed(zs)]
    return [left[-1]] + right + left[:-1]


def liner(s, axle, radius, inner, outer, bottom):
    reach = (radius + 0.2) / math.cos(math.pi / 12)
    low = bottom - 0.35
    rows = []
    for k in range(7):
        angle = math.pi * k / 6
        z, y = axle - reach * math.cos(angle), max(radius + reach * math.sin(angle), bottom + 0.3)
        rows.append([(s * x, h, z) for x, h in ((inner - 0.14, low), (inner, low), (inner, y), (outer, y + 0.04), (outer, y + 0.26), (inner - 0.14, y + 0.26))])
    return car.shell(rows)


def seat(trim, x, top, z):
    trim.add(SEAM, box((x, top - 0.48, z + 0.1), (2.64, 0.69, 1.5), split=False))
    trim.add(CLOTH, box((x, top - 0.19, z + 0.2), (3.36, 0.38, 1.9), bevel=0.14, split=False), box((x, top + 1.02, z + 0.91), (3.24, 2.31, 0.49), bevel=0.17, rot=(9, 0, 0), split=False), box((x, top + 2.34, z + 1.13), (1.73, 0.71, 0.55), split=False))


def bench(trim, top, z, wide):
    trim.add(SEAM, [box((side * (wide / 2 - 0.5), top - 0.6, z + 0.2), (0.4, 0.5, 1.5), split=False) for side in (-1, 1)])
    trim.add(CLOTH, box((0, top - 0.19, z + 0.2), (wide, 0.38, 1.9), bevel=0.12), box((0, top + 1.02, z + 0.91), (wide, 2.31, 0.4), bevel=0.12, rot=(9, 0, 0)))


def dash(trim, x, top, z, wide, cap):
    trim.add(DASH, slab([(z - 3.04, wide, top - 0.75, top + 1.38, 0.17), (z - 2.69, wide - 0.06, top - 0.73, top + 1.41, 0.17), (z - 2.30, wide - 0.30, top + 0.62, top + 1.47, 0.13), (z - 2.12, wide - 0.45, top + 0.82, top + 1.34, 0.11)]))
    trim.add(PLASTIC, box((x, min(top + 2.0, cap) - 0.375, z - 2.33), (1.72, 0.75, 0.45), split=False))
    trim.add(car.CHARCOAL, box((0, top - 0.32, z - 1.1), (0.48, 0.91, 3.3), split=False))


def steering(model, trim, x, top, z):
    cx, cy, cz = centre = (x, top + 2.01, z - 1.59)
    trim.add(car.CHARCOAL, rod((cx, cy - 0.254, cz - 0.565), centre, 0.13, seg=6))
    spec = model.mesh("Steering", pivot=centre, reach=3.0)
    spec.add(car.RUBBER, torus(centre, 0.63, 0.085, axis=(0, 0.45, 1), seg=14, sides=5))
    spec.add(car.CHARCOAL, box(centre, (0.47, 0.33, 0.23), bevel=0.08, rot=(-24, 0, 0), split=False))
    spec.add(car.IRON, beam((cx - 0.62, cy + 0.01, cz), (cx + 0.62, cy + 0.01, cz), 0.13, 0.13))
    spec.add(car.METAL, beam((cx, cy - 0.11, cz + 0.05), (cx, cy - 0.57, cz + 0.26), 0.14, 0.13))


class Rig:
    def __init__(self, name, paint, extent, half, bottom, top, track, axles, radius, width, arches=None):
        self.m = Model(name, "vehicle", extent)
        self.m.paint = paint
        self.half, self.bottom, self.track, self.axles, self.radius, self.width = half, bottom, track, axles, radius, width
        self.profile = (top, lower(top, bottom, arches or axles, radius))
        self.inner = track - width / 2 - 0.18
        self.body = self.m.mesh("Body")
        self.trim = self.m.mesh("Trim", allow="islands")
        self.panes = Panes()

    def top(self, z):
        return car.interp(self.profile[0], z)

    def sheet(self, a, b, inner=None):
        for s in (-1, 1):
            self.body.add(WHITE, car.side_sheet(s, a, b, self.profile, self.half, inner or self.inner))

    def door(self, suffix, a, b, sill, livery=WHITE, strip=None):
        mid = (a + b) / 2
        high = self.top(mid) - 0.59
        x = self.half - 0.28
        for s, side in ((-1, "L"), (1, "R")):
            spec = self.m.mesh(f"Door{suffix}{side}", role="Panel", allow="gap")
            spec.add(livery, car.side_sheet(s, a, b, self.profile, self.half, self.half - 0.21, "door"))
            spec.add(CARD, box((s * x, (sill + high) / 2, mid), (0.27, high - sill, b - a - 0.5), split=False))
            spec.add(car.CHARCOAL, box((s * (x - 0.14), high - 0.36, mid), (0.28, 0.22, b - a - 0.7), split=False), box((s * (self.half + 0.03), self.top(mid) - 0.41, b - 0.58), (0.24, 0.2, 0.74), split=False))
            spec.add(car.BUMPER, box((s * (self.half + 0.02), strip or self.bottom + 1.15, mid), (0.24, 0.235, b - a - 0.18), split=False))
            if suffix == "":
                z, y = a + 0.5, self.top(a + 0.5) - 0.28
                spec.add(car.IRON, beam((s * (self.half - 0.12), y, z), (s * (self.half + 0.42), y + 0.42, z - 0.13), 0.22, 0.22))
                spec.add(car.RUBBER, box((s * (self.half + 0.6), y + 0.57, z - 0.14), (0.80, 0.5, 0.40), split=False))

    def cab(self, low, high, top_y, cab_half, top_half, doors, names, cuts=()):
        front_y, rear_y = self.top(low[0]) - 0.36, self.top(low[-1]) - 0.36

        def shift(zs, amount):
            return [zs[0] + amount, *zs[1:-1], zs[-1] - amount]

        outer = (ring(cab_half, low, (front_y, rear_y)), ring(top_half, high, (top_y, top_y)))
        inner = (ring(cab_half - 0.36, shift(low, 0.19), (front_y, rear_y)), ring(top_half - 0.18, shift(high, 0.19), (top_y - 0.16, top_y - 0.16)))
        crown = ring(top_half - 0.065, shift(high, 0.07), (top_y + 0.16, top_y + 0.16))
        count = len(low) - 1
        table = {}
        for index, entry in enumerate(doors):
            if entry:
                suffix, a, b = entry
                table[1 + index] = (f"Door{suffix}R", (a, b))
                table[2 * count + 1 - index] = (f"Door{suffix}L", (b, a))
        roof = self.m.mesh("Roof", role="Body")
        car.framed_cab(Fittings(self.m), Roofing(roof, cuts), self.panes, outer, inner, crown, table)
        for name, piece in zip(names, self.panes.pieces, strict=True):
            self.m.mesh(name, role="Glass").add(GLASS, piece)

    def liners(self, axle, inner, outer=None):
        for s in (-1, 1):
            self.trim.add(LINER, liner(s, axle, self.radius, inner, outer or self.inner + 0.02, self.bottom))

    def part(self, name):
        return next(entry.spec for entry in self.m.entries if entry.spec.name == f"{self.m.name}_{name}")

    def sills(self, a, b):
        for s in (-1, 1):
            self.trim.add((74, 67, 61), box((s * (self.half - 0.34), self.bottom + 0.03, (a + b) / 2), (0.44, 0.43, b - a), split=False))

    def jambs(self, zs, low):
        for s in (-1, 1):
            for z in zs:
                high = self.top(z) - 0.31
                self.trim.add((76, 69, 62), box((s * (self.half - 0.51), (low + high) / 2, z), (0.27, high - low, 0.32), split=False))

    def quarter(self, z):
        low, high = self.radius + 0.95, self.top(z) - 0.45
        for s in (-1, 1):
            self.trim.add((81, 74, 67), box((s * (self.half - 0.42), (low + high) / 2, z), (0.42, high - low, 0.35), split=False))

    def dash(self, x, top, z, wide):
        dash(self.trim, x, top, z, wide, self.top(z - 2.33) - 0.32)
        steering(self.m, self.trim, x, top, z)

    def nose(self, lamp_y, lamp_x, lamp=(1.58, 0.68), grille=2.0, bumper_y=None, round_lamps=False, bumper=car.BUMPER):
        z, low, high = self.profile[0][0][0], self.bottom, self.profile[0][0][1]
        self.body.add(WHITE, box((0, (low + high) / 2, z + 0.29), (2 * self.half - 0.38, high - low + 0.05, 0.61), bevel=0.2))
        self.trim.add(car.CHARCOAL, box((0, lamp_y, z - 0.025), (2 * self.half - 0.44, lamp[1] + 0.42, 0.28), bevel=0.09))
        self.trim.add(car.IRON, [box((0, lamp_y - 0.29 + 0.19 * index, z - 0.19), (2 * grille, 0.082, 0.16), split=False) for index in range(4)])
        for s, side in ((-1, "L"), (1, "R")):
            piece = cyl((s * lamp_x, lamp_y, z - 0.12), lamp[1] / 2, 0.44, axis="Z", seg=12) if round_lamps else box((s * lamp_x, lamp_y, z - 0.12), (lamp[0], lamp[1], 0.44), split=False)
            self.m.mesh(f"Lamp{side}", role="Lamp").add(LAMP, piece)
            self.trim.add(AMBER, box((s * (lamp_x + lamp[0] / 2 + 0.27), lamp_y, z - 0.17), (0.4, lamp[1], 0.27), split=False))
        spec = self.m.mesh("BumperF", role="Fitting")
        height = bumper_y or low + 0.93
        spec.add(bumper, box((0, height, z - 0.03), (2 * self.half + 0.01, 0.63, 0.57), bevel=0.16))
        self.trim.add(car.CHARCOAL, box((0, height - 0.62, z - 0.06), (self.half + 0.55, 0.31, 0.31), split=False))
        return spec

    def tail(self, lamp_y, lamp_x, lamp=(1.04, 0.65), bumper_y=None, bumper=car.BUMPER):
        z, low = self.profile[0][-1][0], self.bottom
        for s, side in ((-1, "L"), (1, "R")):
            self.m.mesh(f"Tail{side}", role="Tail").add(TAIL, box((s * lamp_x, lamp_y, z + 0.035), (lamp[0], lamp[1], 0.26), split=False))
        spec = self.m.mesh("BumperR", role="Fitting")
        spec.add(bumper, box((0, bumper_y or low + 0.93, z + 0.03), (2 * self.half + 0.01, 0.63, 0.57), bevel=0.16))
        return spec

    def hood(self, end, wide=None):
        spec = self.m.mesh("Hood", role="Panel", allow="gap")
        spec.add(WHITE, car.lid([(z, y - 0.025) for z, y in self.profile[0] if z <= end + 0.02], wide or self.inner + 0.11))
        return spec

    def engine(self, z, length, top, wide=4.66):
        low = self.bottom + 0.2
        self.trim.add(car.CHARCOAL, box((0, (low + top) / 2, z), (wide, top - low, length), bevel=0.2))
        self.trim.add(GUNMETAL, box((0, top + 0.12, z), (2.2, 0.36, length * 0.55), bevel=0.08, split=False))
        return (0, top + 0.3, z)

    def running(self, rim, seg=16):
        self.trim.add(CHASSIS, [cyl((0, self.radius, z), 0.24, 2 * self.track, axis="X", seg=8) for z in self.axles])
        wheel(self.m, (-self.track, self.radius, self.axles[0]), self.radius, self.width, rim, seg=seg)

    def lights(self, red, blue):
        self.m.mesh("LightRed").add(RED, red)
        self.m.mesh("LightBlue").add(BLUE, blue)

    def finish(self, seats, engine, doors, lamp, exhaust):
        m, track, radius, axles = self.m, self.track, self.radius, self.axles
        m.mark("Wheels", [[-track, radius, axles[0]], [track, radius, axles[0]], [-track, radius, axles[1]], [track, radius, axles[1]]])
        m.mark("Radius", radius)
        m.mark("Width", self.width)
        m.mark("Seats", [list(point) for point in seats])
        m.mark("Feet", list(FEET))
        m.mark("Engine", list(engine))
        m.mark("Doors", [list(point) for point in doors])
        m.mark("Lamp", list(lamp))
        m.mark("Exhaust", list(exhaust))
        return m


def Cruiser():
    top = car.road_profile(False)[0]
    r = Rig("Cruiser", (238, 240, 242), 20, 4.40, 0.94, top, 3.9, (-5.8, 5.8), 1.53, 1.02)
    body, trim, m = r.body, r.trim, r.m
    r.sheet(-9.54, -3.59, 3.21)
    r.sheet(4.06, 9.54, 3.38)
    body.add(WHITE, box((0, 2.43, 9.20), (8.45, 2.60, 0.65), bevel=0.17))
    body.add(WHITE, car.lid([(5.03, 4.025), (6.30, 4.00)] + [(z, y) for z, y in top if z > 5.20], 3.29), car.cowl(r.profile, -3.48, -2.85, 3.33))
    r.door("", -3.556, 0.682, 1.34, BLACK)
    r.door("Rear", 0.719, 4.008, 1.34, BLACK)
    r.cab([-3.52, 0.84, 5.20], [-1.60, 0.955, 3.51], 6.27, 4.26, 3.80, [("", -3.52, 0.65), ("Rear", 0.98, 4.04)], ["GlassFront", "GlassBack"])
    r.hood(-3.51, 3.32)
    front = r.nose(2.69, 2.86)
    bar = [box((side * 1.7, 2.45, -10.08), (0.34, 2.4, 0.5), split=False) for side in (-1, 1)]
    bar += [box((side * 3.15, 2.82, -10.08), (0.3, 1.5, 0.3), split=False) for side in (-1, 1)]
    bar += [box((0, y, -10.08), (6.6, 0.3, 0.3)) for y in (2.2, 3.42)]
    front.add(DARK, bar)
    r.tail(2.95, 3.68)
    r.sills(-3.76, 4.1)
    r.jambs((-3.58, 0.70), 1.05)
    r.quarter(3.98)
    for axle in r.axles:
        r.liners(axle, 2.39)
    seats = [(-2.08, 1.75, -0.6), (2.08, 1.75, -0.6), (-2.08, 1.75, 2.95), (2.08, 1.75, 2.95)]
    trim.add(CARPET, box((0, 0.76, 0.085), (8.3, 0.32, 7.83), split=False), box((0, 0.76, 4.57), (4.94, 0.32, 1.34), split=False))
    r.dash(-2.08, 1.75, -0.6, 4.16)
    for x, y, z in seats:
        seat(trim, x, y, z)
    trim.add(car.CHARCOAL, box((0, 3.53, 5.00), (7.93, 0.20, 0.70), split=False))
    engine = r.engine(-6.45, 5.1, 3.2)
    trim.add(car.CHARCOAL, box((0, 2.12, 6.91), (4.66, 2.05, 4.38), bevel=0.19))
    trim.add(DARK, box((0, 6.5, 0.9), (5.9, 0.3, 0.86), split=False), box((0, 6.76, 0.9), (0.8, 0.5, 0.9), split=False))
    trim.add(CHROME, cyl((-4.05, 4.62, -4.1), 0.36, 0.6, axis="Z", seg=8), box((-4.05, 4.2, -4.0), (0.18, 0.5, 0.18), split=False))
    trim.add(LAMP, cyl((-4.05, 4.62, -4.42), 0.29, 0.14, axis="Z", seg=8))
    trim.add(DARK, cyl((2.2, 4.1, 7.6), 0.22, 0.56, axis="Y", seg=6), rod((2.2, 4.2, 7.6), (2.2, 6.5, 7.9), 0.075, seg=5))
    trim.add(CHROME, cyl((-2.7, 1.2, 9.3), 0.2, 1.4, axis="Z", seg=8))
    r.running(STEEL)
    r.lights(box((-1.6, 6.82, 0.9), (2.5, 0.56, 1.14), bevel=0.1), box((1.6, 6.82, 0.9), (2.5, 0.56, 1.14), bevel=0.1))
    return r.finish(seats, engine, [(-7.4, 0, -1.44), (7.4, 0, -1.44), (-7.4, 0, 2.36), (7.4, 0, 2.36)], (0, 6.82, 0.9), (-2.7, 1.2, 10.0))


def AgentSuv():
    top = [(-10.25, 3.95), (-9.7, 4.3), (-7.0, 4.6), (-3.9, 4.75), (9.7, 4.75), (10.25, 4.6)]
    r = Rig("AgentSuv", (30, 31, 35), 21, 4.75, 1.35, top, 4.0, (-6.1, 6.1), 1.8, 1.25)
    body, trim, m = r.body, r.trim, r.m
    r.sheet(-10.25, -3.97)
    r.sheet(4.01, 10.25, r.inner + 0.17)
    body.add(WHITE, box((0, 2.995, 9.93), (9.12, 3.33, 0.65), bevel=0.17), car.cowl(r.profile, -3.86, -3.23, r.inner + 0.12))
    r.door("", -3.936, 0.232, 1.8)
    r.door("Rear", 0.269, 3.97, 1.8)
    r.cab([-3.9, 0.39, 4.0, 9.95], [-2.1, 0.5, 4.0, 9.35], 7.35, 4.61, 4.1, [("", -3.9, 0.2), ("Rear", 0.53, 3.94), None], ["GlassFront", "GlassRight", "GlassBack", "GlassLeft"])
    r.hood(-3.9)
    r.nose(3.3, 3.25, lamp=(1.5, 0.75), grille=2.2, bumper_y=2.45)
    r.tail(3.9, 3.9, lamp=(0.9, 1.0))
    r.sills(-3.75, 3.75)
    r.jambs((0.25,), 1.6)
    r.quarter(3.99)
    for s in (-1, 1):
        trim.add(DARK, box((s * 3.3, 7.7, 3.6), (0.3, 0.22, 9.6), split=False))
        trim.add(CHASSIS, [box((s * 3.3, 7.58, z), (0.42, 0.3, 0.6), split=False) for z in (-1.2, 3.6, 8.4)])
        trim.add(BUMPER, box((s * 4.85, 1.2, 0), (0.7, 0.26, 6.9), split=False))
    for axle in r.axles:
        r.liners(axle, 2.375)
    seats = [(-2.08, 2.5, -0.8), (2.08, 2.5, -0.8), (-2.08, 2.5, 2.75), (2.08, 2.5, 2.75)]
    trim.add(CARPET, box((0, 1.51, 0.0), (8.6, 0.32, 7.6), split=False), box((0, 1.51, -3.875), (6.3, 0.32, 0.35), split=False), box((0, 1.51, 6.75), (4.6, 0.32, 6.1), split=False))
    r.dash(-2.08, 2.5, -0.8, 4.5)
    for x, y, z in seats:
        seat(trim, x, y, z)
    engine = r.engine(-6.6, 5.0, 3.9)
    trim.add(DARK, lathe([(0.42, 0), (0.4, 0.14), (0.24, 0.26), (0, 0.28)], (1.2, 7.49, 7.6), axis="Y", seg=6))
    trim.add(GUNMETAL, cyl((-3.0, 1.3, 9.85), 0.24, 2.1, axis="Z", seg=8))
    r.running(GUNMETAL)
    r.lights([box((-1.3, 3.3, -10.47), (1.9, 0.4, 0.5), split=False), box((-1.45, 7.6, -1.7), (2.4, 0.22, 0.5), split=False)], [box((1.3, 3.3, -10.47), (1.9, 0.4, 0.5), split=False), box((1.45, 7.6, -1.7), (2.4, 0.22, 0.5), split=False)])
    return r.finish(seats, engine, [(-7.75, 0, -1.4), (7.75, 0, -1.4), (-7.75, 0, 2.4), (7.75, 0, 2.4)], (0, 7.6, -1.7), (-3.0, 1.3, 10.9))


def SwatVan():
    top = [(-11.0, 4.9), (-10.4, 5.3), (-8.0, 5.55), (-5.6, 5.8), (10.6, 5.8)]
    r = Rig("SwatVan", (30, 36, 60), 23, 5.0, 1.75, top, 4.1, (-7.45, 7.45), 2.05, 1.5)
    body, trim, m = r.body, r.trim, r.m
    r.sheet(-11.0, -4.44)
    r.sheet(-0.26, 10.6, 4.5)
    body.add(WHITE, car.cowl(r.profile, -5.72, -4.6, r.inner + 0.12))
    for s in (-1, 1):
        body.add(WHITE, car.shell([[(s * 4.86, 5.44, z), (s * 4.7, 9.2, z), (s * 4.52, 9.04, z), (s * 4.5, 5.44, z)] for z in (-0.25, 2.5, 5.1, 7.8, 10.6)]))
    body.add(WHITE, slab([(-0.25, 4.7, 9.04, 9.36, 0.1), (10.6, 4.7, 9.04, 9.36, 0.1)], split=True), box((0, 2.065, 10.4), (9.2, 0.63, 0.4)))
    body.cut([box((s * 4.68, 7.0, 2.6), (1.0, 1.3, 2.4), split=False) for s in (-1, 1)])
    m.mesh("GlassLeft", role="Glass").add(GLASS, box((-4.65, 7.0, 2.6), (0.1, 1.42, 2.52), split=False))
    m.mesh("GlassRight", role="Glass").add(GLASS, box((4.65, 7.0, 2.6), (0.1, 1.42, 2.52), split=False))
    r.door("", -4.4, -0.3, 2.15, strip=3.6)
    r.cab([-5.6, -0.2], [-4.3, -0.2], 9.2, 4.86, 4.7, [("", -4.37, -0.33)], ["GlassFront", "GlassBack"], cuts=(("X", 0), ("Y", 7.3)))
    r.part("GlassBack").allow = "gap"
    r.hood(-5.6)
    front = r.nose(4.2, 3.5, lamp=(1.1, 0.9), grille=2.4, bumper_y=2.75)
    ram = [box((side * 1.9, 3.95, -11.4), (0.6, 2.9, 0.5), split=False) for side in (-1, 1)] + [box((0, y, -11.4), (4.7, 0.4, 0.36), split=False) for y in (3.5, 4.9)]
    front.add(DARK, ram)
    r.tail(4.6, 4.75, lamp=(0.42, 1.3), bumper_y=1.9)
    for s, side in ((-1, "L"), (1, "R")):
        gate = m.mesh(f"Gate{side}", role="Panel", allow="gap")
        gate.add(WHITE, box((s * 2.25, 5.82, 10.44), (4.4, 6.34, 0.26)), box((s * 2.25, 7.3, 10.58), (3.2, 2.2, 0.1), split=False), box((s * 2.25, 4.3, 10.58), (3.2, 2.2, 0.1), split=False))
        gate.add(STEEL, box((s * 0.45, 5.8, 10.62), (0.22, 2.8, 0.14), split=False))
        trim.add(STEEL, box((s * 5.3, 1.6, -2.35), (1.0, 0.26, 4.1)))
        trim.add(DARK, [box((s * 3.3, 9.42, z), (1.9, 0.4, 1.3), split=False) for z in (-3.0, 9.4)])
        trim.add(SEAM, box((s * 3.85, 4.57, 7.45), (1.5, 0.2, 4.9)))
    r.sills(-4.2, -0.2)
    r.liners(-7.45, 2.35)
    r.liners(7.45, 3.1, 4.52)
    seats = [(-2.08, 3.43, -1.9), (2.08, 3.43, -1.9), (-2.08, 3.43, 2.6), (2.08, 3.43, 2.6)]
    trim.add(CARPET, box((0, 2.44, 0.125), (9.1, 0.32, 8.75), split=False), box((0, 2.44, -4.6), (6.3, 0.32, 0.8), split=False), box((0, 2.44, 7.1), (5.8, 0.32, 5.6), split=False), box((0, 2.44, 10.075), (9.1, 0.32, 0.45), split=False))
    trim.add(CARD, box((0, 4.05, -0.3), (9.2, 2.9, 0.18)))
    r.dash(-2.08, 3.43, -1.9, 4.6)
    for x, y, z in seats[:2]:
        seat(trim, x, y, z)
    bench(trim, 3.43, 2.6, 7.6)
    engine = r.engine(-8.0, 4.2, 4.6, 4.3)
    trim.add(GUNMETAL, lathe([(1.45, 0), (1.45, 0.3), (1.2, 0.34), (1.2, 0.5), (0.9, 0.62), (0, 0.66)], (0, 9.3, 4.6), axis="Y", seg=12))
    trim.add(CHROME, cyl((-2.5, 1.6, 9.9), 0.28, 2.4, axis="Z", seg=8))
    r.running(GUNMETAL)
    r.lights([box((-3.3, 9.8, z), (1.5, 0.5, 0.9), split=False) for z in (-3.0, 9.4)], [box((3.3, 9.8, z), (1.5, 0.5, 0.9), split=False) for z in (-3.0, 9.4)])
    return r.finish(seats, engine, [(-8.0, 0, -2.3), (8.0, 0, -2.3), (-2.2, 0, 13.75), (2.2, 0, 13.75)], (0, 9.8, -3.0), (-2.5, 1.6, 11.1))


def canvas(z0, z1):
    outer = [(5.36, 5.9), (5.36, 8.7), (4.7, 9.45), (3.2, 9.78), (0, 9.86)]
    inner = [(5.23, 5.9), (5.23, 8.65), (4.62, 9.33), (3.17, 9.65), (0, 9.73)]
    section = outer + [(-x, y) for x, y in reversed(outer[:-1])] + [(-x, y) for x, y in inner[:-1]] + list(reversed(inner))
    front = [(5.3, 5.9), (5.3, 8.68), (4.66, 9.39), (3.18, 9.71), (0, 9.8)]
    wall = front + [(-x, y) for x, y in reversed(front[:-1])]
    count = 4
    rows = [[(x, y, z0 + (z1 - z0) * k / count) for x, y in section] for k in range(count + 1)]
    return [car.shell(rows), car.shell([[(x, y, z) for x, y in wall] for z in (z0, z0 + 0.14)])]


def ArmyTruck():
    top = [(-10.2, 4.9), (-9.6, 5.25), (-4.6, 5.45), (-3.9, 5.8), (1.0, 5.8)]
    r = Rig("ArmyTruck", (88, 96, 60), 22, 5.2, 2.3, top, 4.3, (-6.5, 6.5), 2.2, 1.7, arches=(-6.5,))
    body, trim, m = r.body, r.trim, r.m
    r.sheet(-10.2, -3.97)
    body.add(WHITE, car.cowl(r.profile, -4.02, -3.4, r.inner + 0.12), box((0, 3.87, 0.8), (9.9, 3.14, 0.2)))
    body.add(WHITE, box((0, 4.875, 5.7), (10.4, 0.25, 9.2)), box((0, 5.6, 1.225), (10.4, 1.2, 0.25)))
    for s in (-1, 1):
        body.add(WHITE, box((s * 5.075, 5.6, 5.7), (0.25, 1.2, 9.2)), [box((s * 5.24, 5.55, z), (0.14, 1.3, 0.3), split=False) for z in (2.2, 4.5, 6.8, 9.1)])
    r.door("", -3.936, 0.86, 2.7, strip=4.1)
    r.cab([-3.9, 0.9], [-3.3, 0.8], 7.6, 5.06, 4.7, [("", -3.87, 0.83)], ["GlassFront", "GlassBack"], cuts=(("X", 0),))
    r.hood(-3.9)
    front = r.nose(4.1, 3.7, lamp=(1.1, 1.1), grille=2.6, bumper_y=3.1, round_lamps=True, bumper=FIELD)
    front.add(GUNMETAL, [box((side * 2.6, 3.2, -10.75), (0.5, 0.7, 0.5), split=False) for side in (-1, 1)])
    for s, side in ((-1, "L"), (1, "R")):
        m.mesh(f"Tail{side}", role="Tail").add(TAIL, box((s * 4.4, 4.3, 10.42), (0.9, 0.6, 0.26), split=False))
        trim.add(CHASSIS, box((s * 1.9, 2.1, 1.3), (0.5, 0.56, 18.2)))
        trim.add(FIELD, box((s * 5.3, 2.15, -1.5), (1.2, 0.24, 3.6)))
    m.mesh("BumperR", role="Fitting").add(FIELD, box((0, 3.6, 10.3), (9.8, 0.6, 0.5), bevel=0.1))
    gate = m.mesh("Tailgate", role="Panel", allow="gap")
    gate.add(WHITE, box((0, 5.6, 10.18), (9.86, 1.2, 0.22)), [box((x, 5.6, 10.32), (0.3, 1.0, 0.1), split=False) for x in (-3.6, -1.2, 1.2, 3.6)])
    m.mesh("Canvas", role="Fitting", allow="gap").add(CANVAS, canvas(1.05, 10.2))
    r.sills(-3.75, 0.7)
    r.liners(-6.5, 2.45)
    seats = [(-2.08, 3.58, -1.0), (2.08, 3.58, -1.0), (-2.08, 5.83, 3.8), (2.08, 5.83, 3.8)]
    trim.add(CARPET, box((0, 2.59, -1.6), (9.5, 0.32, 4.7), split=False))
    r.dash(-2.08, 3.58, -1.0, 4.8)
    for x, y, z in seats[:2]:
        seat(trim, x, y, z)
    bench(trim, 5.83, 3.8, 8.0)
    engine = r.engine(-6.9, 5.0, 4.6, 4.4)
    trim.add(CHASSIS, [box((0, 3.5, z), (4.3, 2.6, 0.4), split=False) for z in (1.6, 9.9)], box((0, 2.2, 6.5), (1.4, 1.3, 1.3), split=False))
    trim.add(GUNMETAL, box((4.0, 3.6, 2.5), (1.5, 1.3, 2.6), bevel=0.15), box((-4.0, 3.7, 2.5), (1.5, 1.1, 2.2), bevel=0.1), cyl((-3.4, 2.5, 10.0), 0.3, 1.7, axis="Z", seg=8))
    r.running(OLIVE)
    return r.finish(seats, engine, [(-8.2, 0, -1.5), (8.2, 0, -1.5), (-2.5, 0, 13.3), (2.5, 0, 13.3)], (0, 7.9, -1.2), (-3.4, 2.5, 10.9))


MODELS = {"Cruiser": Cruiser, "SwatVan": SwatVan, "AgentSuv": AgentSuv, "ArmyTruck": ArmyTruck}
