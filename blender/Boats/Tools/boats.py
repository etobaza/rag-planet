import math

import bmesh
import docks
import vehicles as law
from lawkit import Model, stack
from mathutils import Vector
from propkit import box, cyl, rod, sweep

WHITE = (255, 255, 255)
BOTTOM = (46, 54, 70)
GRAPHITE = (62, 64, 72)
NAVY = (30, 52, 112)
ORANGE = (236, 118, 34)
SOLE = (178, 172, 160)
VINYL = (234, 228, 214)
PIPING = (128, 120, 108)
CONSOLE = (54, 57, 63)
ENGINE = (36, 38, 42)
GEL = (214, 216, 214)
CHROME = law.CHROME
RUBBER = (30, 31, 34)
PORT = (226, 40, 36)
STARBOARD = (40, 200, 80)
LAMP = law.LAMP
TOP = (232, 234, 236)
LENS_RED = law.RED
LENS_BLUE = law.BLUE
GRID = 0.8
WALL = 0.45
KEEP = 0.45
LINER = 0.13
FEET = law.FEET
FLOOR = law.FLOOR


def steps(a, b, step):
    count = max(1, math.ceil(abs(b - a) / step - 1e-6))
    return [a + (b - a) * k / count for k in range(count + 1)]


def split(points, counts):
    out = []
    for index, (a, b) in enumerate(zip(points, points[1:] + points[:1])):
        count = counts[index]
        for k in range(count):
            t = k / count
            out.append(tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a))))
    return out


def tube(rings, strip=False):
    bm = bmesh.new()
    made = [[bm.verts.new(p) for p in ring] for ring in rings]
    for a, b in zip(made, made[1:]):
        count = len(a)
        for i in range(count):
            j = (i + 1) % count
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for ring in (made[0], made[-1]):
        count = len(ring)
        if strip:
            for i in range(count // 2 - 1):
                bm.faces.new((ring[i], ring[i + 1], ring[count - 2 - i], ring[count - 1 - i]))
            continue
        centre = bm.verts.new(sum((v.co for v in ring), Vector()) / count)
        for i in range(count):
            bm.faces.new((ring[i], ring[(i + 1) % count], centre))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


class Hull:
    def __init__(self, bow, stern, full, transom, widest, sheer, rise, rake, foot, deadrise, camber, counts, sole, wide, cockpit):
        self.bow, self.stern, self.full, self.transom, self.widest = bow, stern, full, transom, widest
        self.top, self.rise, self.foot = sheer, rise, foot
        self.stem = sheer + rise - rake
        self.entry = math.tan(math.radians(24)) * (widest - bow) / full
        self.rake, self.camber, self.counts = deadrise, camber, counts
        self.sole, self.wide, self.cockpit = sole, wide, cockpit
        self.bulge = 0.1

    def half(self, z):
        if z >= self.widest:
            t = (z - self.widest) / (self.stern - self.widest)
            return self.full - (self.full - self.transom) * t * t
        s = min(max((z - self.bow) / (self.widest - self.bow), 0.0), 1.0)
        a = self.entry
        return 0.14 + (self.full - 0.14) * (a * s + (3 - 2 * a) * s * s + (a - 2) * s**3)

    def sheer(self, z):
        t = (self.stern - z) / (self.stern - self.bow)
        return self.top + self.rise * t * t

    def keel(self, z):
        if z >= self.foot:
            return 0.0
        return self.stem * ((self.foot - z) / (self.foot - self.bow)) ** 1.6

    def deadrise(self, z):
        low, high = self.rake
        t = min(max((2.0 - z) / (2.0 - self.bow), 0.0), 1.0)
        return math.radians(low + (high - low) * t**1.3)

    def chine(self, z):
        cx = 0.8 * self.half(z)
        return cx, min(self.keel(z) + cx * math.tan(self.deadrise(z)), self.sheer(z) - 0.6)

    def deck(self, x, z):
        u = min(abs(x) / self.half(z), 1.0)
        return self.sheer(z) + self.camber * (1 - u * u)

    def side(self, t, z):
        cx, cy = self.chine(z)
        hb, sy = self.half(z), self.sheer(z)
        x = cx + (hb - cx) * t + self.bulge * math.sin(math.pi * t)
        dx = (hb - cx) + self.bulge * math.pi * math.cos(math.pi * t)
        dy = sy - cy
        length = math.hypot(dx, dy)
        return x, cy + dy * t, dy / length, -dx / length

    def topside(self, y, z):
        cx, cy = self.chine(z)
        return self.side((y - cy) / (self.sheer(z) - cy), z)

    def ring(self, z):
        nb, nt, nd = self.counts
        ky = self.keel(z)
        cx, cy = self.chine(z)
        hb, sy = self.half(z), self.sheer(z)
        half = []
        for i in range(nb + 1):
            t = i / nb
            half.append((cx * t, ky + (cy - ky) * t - 0.06 * math.sin(math.pi * t)))
        for j in range(1, nt + 1):
            x, y, _, _ = self.side(j / nt, z)
            half.append((x, y))
        for k in range(1, nd + 1):
            x = hb * (1 - k / nd)
            half.append((x, self.deck(x, z)))
        mirrored = [(-x, y) for x, y in reversed(half[1:-1])]
        return [(x, y, z) for x, y in half + mirrored]

    def solid(self):
        return tube([self.ring(z) for z in steps(self.bow, self.stern, GRID)])

    def section(self, z):
        w = min(self.wide, (self.sole - KEEP - self.keel(z)) / math.tan(self.deadrise(z)))
        cx, cy = self.chine(z)
        hb, sy = self.half(z), self.sheer(z)
        y1 = max(self.sole + 0.6, cy + 0.05)
        x1 = max(self.topside(y1, z)[0] - WALL, w + 0.05)
        y2 = sy + 1.5
        x2 = hb - WALL + (hb - cx) / (sy - cy) * 1.5
        return w, (x1, y1), (x2, y2)

    def wall(self, y, z):
        w, (x1, y1), (x2, y2) = self.section(z)
        if y <= self.sole:
            return w
        if y <= y1:
            return w + (x1 - w) * (y - self.sole) / (y1 - self.sole)
        return x1 + (x2 - x1) * (y - y1) / (y2 - y1)

    def cutter(self):
        z0, z1 = self.cockpit
        rings = []
        floor = math.ceil(2 * self.wide / GRID)
        rise = math.ceil((self.sheer(z0) + 1.5 - self.sole - 0.6) / GRID)
        for z in steps(z0, z1, GRID):
            w, (x1, y1), (x2, y2) = self.section(z)
            outline = [(-w, self.sole, z), (w, self.sole, z), (x1, y1, z), (x2, y2, z), (-x2, y2, z), (-x1, y1, z)]
            rings.append(split(outline, [floor, 1, rise, 1, rise, 1]))
        return tube(rings)

    def overlay(self, top, low, z0, z1):
        rings = []
        count = math.ceil(2 * self.wide / 1.6)
        for z in steps(z0, z1, 1.6):
            w = self.section(z)[0]
            edge = self.wall(top, z) + 0.08
            across = [-w + 0.02 + (2 * w - 0.04) * k / count for k in range(count + 1)]
            bottom = [(x, low, z) for x in reversed(across)]
            rings.append(bottom + [(-edge, top, z)] + [(x, top, z) for x in across[1:-1]] + [(edge, top, z)])
        return tube(rings, strip=True)

    def strake(self, sign, z0, z1, low, high, out=0.15, inn=0.15, lean=0.0, width=None):
        rings = []
        stations = steps(z0, z1, GRID) if width is None else steps(z0, z0 + width, 0.4)
        for base in stations:
            sy = self.sheer(base)
            heights = steps(sy - low, sy - high, 0.5)
            outer, inner = [], []
            for y in heights:
                z = base + lean * (y - heights[0])
                x, at, nx, ny = self.topside(y, z)
                outer.append((sign * (x + nx * out), at + ny * out, z))
                inner.append((sign * (x - nx * inn), at - ny * inn, z))
            rings.append(outer + inner[::-1])
        return tube(rings, strip=True)

    def plate(self, low, high):
        rings = []
        z = self.stern
        count = math.ceil(2 * self.topside(high, z)[0] / GRID)
        for y in steps(low, high, 0.6):
            edge = self.topside(y, z)[0] - 0.3
            across = [-edge + 2 * edge * k / count for k in range(count + 1)]
            rings.append([(x, y, z + 0.15) for x in across] + [(x, y, z - 0.15) for x in reversed(across)])
        return tube(rings, strip=True)

    def hatch(self, z0, z1, hx):
        rings = []
        for z in steps(z0, z1, GRID):
            across = steps(-hx, hx, GRID)
            rings.append([(x, self.deck(x, z) + 0.3, z) for x in across] + [(x, self.deck(x, z) - 0.2, z) for x in reversed(across)])
        return tube(rings, strip=True)

    def cap(self, z0, z1, inset, lift=LINER):
        rings = []
        count = max(2, math.ceil(2 * (self.full - inset) / 1.6))
        for z in steps(z0, z1, 1.6):
            reach = self.half(z) - inset
            across = [-reach + 2 * reach * k / count for k in range(count + 1)]
            rings.append([(x, self.deck(x, z) + lift, z) for x in across] + [(x, self.deck(x, z) - 0.1, z) for x in reversed(across)])
        return tube(rings, strip=True)

    def gunwale(self, sign, z0, z1, inset, lift=LINER):
        rings = []
        a, b = self.cockpit
        for z in [z0] + steps(a, b, GRID) + [z1]:
            inner = self.wall(self.sheer(z) + 0.1, min(max(z, a), b)) - 0.12
            outer = self.half(z) - inset
            rings.append([
                (sign * inner, self.deck(inner, z) + lift + 0.03, z),
                (sign * (outer + 0.03), self.deck(outer, z) + lift + 0.03, z),
                (sign * (outer + 0.03), self.deck(outer, z) - 0.13, z),
                (sign * inner, self.deck(inner, z) - 0.13, z),
            ])
        return tube(rings, strip=True)

    def decks(self, trim, inset=0.24):
        z0, z1 = self.cockpit
        trim.add(GEL, self.cap(self.bow + 1.3, z0 - 0.14, inset), self.cap(z1 + 0.14, self.stern - 0.12, inset))
        for sign in (-1, 1):
            trim.add(GEL, self.gunwale(sign, z0 - 0.4, z1 + 0.4, inset))

    def rubbing(self, radius):
        path = []
        for z in steps(self.stern - 0.3, self.bow + 0.25, 1.2):
            y = self.sheer(z) - radius - 0.1
            path.append((-self.topside(y, z)[0] + 0.02, y, z))
        tip = (0.0, self.sheer(self.bow) - radius - 0.1, self.bow - 0.04)
        return path + [tip] + [(-x, y, z) for x, y, z in reversed(path)]

    def railing(self, z0, inset, height, spacing):
        end = self.bow + 1.7
        reach = self.half(end) - inset
        side = []
        for z in steps(z0, end, 1.0):
            x = -(self.half(z) - inset)
            side.append((x, self.deck(x, z) + height, z))
        arc = []
        for degrees in (-60, -30, 0, 30, 60):
            angle = math.radians(degrees)
            x, z = reach * math.sin(angle), end - 0.7 * math.cos(angle)
            arc.append((x, self.deck(x, z) + height, z))
        front = end - 0.7
        posts = [(0.0, self.deck(0.0, front), front)]
        for z in steps(z0, end, spacing):
            for sign in (-1, 1):
                x = sign * (self.half(z) - inset)
                posts.append((x, self.deck(x, z), z))
        return side + arc + [(-x, y, z) for x, y, z in reversed(side)], posts


def seat(trim, x, top, z, wide, floor):
    trim.add(PIPING, box((x, (floor - 0.15 + top - 0.3) / 2, z + 0.2), (wide - 1.1, top - 0.3 - floor + 0.15, 1.2), split=False))
    trim.add(
        VINYL,
        box((x, top - 0.19, z + 0.2), (wide, 0.38, 1.9), bevel=0.14, split=False),
        box((x, top + 1.02, z + 0.91), (wide - 0.12, 2.31, 0.49), bevel=0.17, rot=(9, 0, 0), split=False),
        box((x, top + 2.34, z + 1.13), (1.73, 0.71, 0.55), bevel=0.1, split=False),
    )


def bench(trim, hull, top, z, floor, aft):
    half = hull.wall(top - 0.19, z - 0.75) + 0.06
    low = min(hull.section(z - 0.75)[0], hull.section(aft)[0]) - 0.1
    trim.add(GEL, box((0, (floor - 0.15 + top - 0.3) / 2, (z - 0.6 + aft) / 2), (2 * low, top - 0.3 - floor + 0.15, aft - z + 0.6), split=False))
    trim.add(VINYL, box((0, top - 0.19, z + 0.2), (2 * half, 0.38, 1.9), bevel=0.14, split=False))
    trim.add(VINYL, box((0, top + 0.9, z + 0.93), (2 * half - 0.5, 2.31, 0.45), bevel=0.15, rot=(9, 0, 0), split=False))


def profile(front, back, floor, top, cap):
    knee = back - 0.55
    return [(front, floor - 0.15), (knee, floor - 0.15), (knee, top - 0.15), (back, top + 0.8), (back, cap - 0.3), (back - 0.3, cap), (front, cap)]


def console(trim, x0, x1, outline):
    trim.add(CONSOLE, tube([[(x, y, z) for z, y in outline] for x in steps(x0, x1, GRID)]))


def dash(trim, hull, floor, top, front, back, cap):
    outline = profile(front, back, floor, top, cap)
    console(trim, -4.6, 4.6, outline)
    heights = steps(floor - 0.4, cap + 0.4, 0.4)
    for sign in (-1, 1):
        rings = []
        for z in steps(front - 0.2, back + 0.2, 0.4):
            inner = [(sign * (hull.wall(y, z) + 0.08), y, z) for y in heights]
            rings.append(inner + [(sign * 5.0, heights[-1], z), (sign * 5.0, heights[0], z)])
        trim.cut(tube(rings), color=CONSOLE)


def cleat(trim, x, y, z):
    y += LINER
    trim.add(CHROME, box((x, y + 0.03, z), (0.34, 0.1, 0.8), split=False))
    trim.add(CHROME, [box((x, y + 0.16, z + side * 0.2), (0.14, 0.26, 0.14), split=False) for side in (-1, 1)])
    trim.add(CHROME, box((x, y + 0.31, z), (0.17, 0.13, 1.15), bevel=0.05, split=False))


def stem(trim, hull):
    z = hull.bow + 0.75
    y = hull.deck(0.0, z) + LINER
    trim.add(CHROME, box((0, y + 0.1, z - 0.25), (0.62, 0.14, 1.5), bevel=0.04, split=False))
    trim.add(RUBBER, cyl((0, y + 0.22, hull.bow - 0.02), 0.17, 0.5, axis="X", seg=8))
    trim.add(CHROME, [box((side * 0.3, y + 0.22, hull.bow + 0.05), (0.06, 0.34, 0.5), split=False) for side in (-1, 1)])


def curve(points, radius, step=0.45):
    out = []
    for index, point in enumerate(points):
        here = Vector((point[0], 0, point[1]))
        if index in (0, len(points) - 1):
            out.append(here)
            continue
        before = (Vector((points[index - 1][0], 0, points[index - 1][1])) - here).normalized()
        after = (Vector((points[index + 1][0], 0, points[index + 1][1])) - here).normalized()
        a, b = here + before * radius, here + after * radius
        for k in range(5):
            t = k / 4
            out.append((1 - t) ** 2 * a + 2 * (1 - t) * t * here + t * t * b)
    dense = [out[0]]
    for a, b in zip(out, out[1:]):
        count = max(1, math.ceil((b - a).length / step))
        dense += [a.lerp(b, k / count) for k in range(1, count + 1)]
    return dense


def screen(glass, trim, hull, points, rise, tilt, base=None, radius=0.9):
    lean = math.radians(tilt)
    path = curve(points, radius)
    panes, rails, caps = [], [], []
    for index, point in enumerate(path):
        tangent = (path[min(index + 1, len(path) - 1)] - path[max(index - 1, 0)]).normalized()
        outward = Vector((tangent.z, 0, -tangent.x))
        if outward.z > 0 or (abs(outward.z) < 1e-6 and outward.x * point.x < 0):
            outward = -outward
        y = hull.deck(point.x, point.z) + 0.3 if base is None else base
        foot = Vector((point.x, y, point.z))
        up = Vector((0, math.cos(lean), 0)) - outward * math.sin(lean)
        thick = outward * math.cos(lean) + Vector((0, math.sin(lean), 0))
        panes.append([foot - thick * 0.05, foot + thick * 0.05, foot + thick * 0.05 + up * rise, foot - thick * 0.05 + up * rise])
        head = foot + up * rise
        caps.append([head - thick * 0.2 - up * 0.08, head + thick * 0.2 - up * 0.08, head + thick * 0.2 + up * 0.1, head - thick * 0.2 + up * 0.1])
        low = Vector((point.x, y - 0.5, point.z))
        rails.append([low - outward * 0.2, low + outward * 0.2, low + outward * 0.2 + Vector((0, 0.6, 0)), low - outward * 0.2 + Vector((0, 0.6, 0))])
    glass.add(law.GLASS, tube(panes, strip=True))
    trim.add(CHROME, tube(caps, strip=True))
    if base is None:
        trim.add(RUBBER, tube(rails, strip=True))


def outboard(trim, hull, z):
    deck = hull.deck(0.0, z)
    trim.add(ENGINE, box((0, deck - 0.1, z + 0.25), (0.8, 1.1, 1.1), split=False))
    trim.add(ENGINE, box((0, 2.0, z + 1.4), (0.5, 3.0, 0.85), split=False))
    trim.add(ENGINE, stack([(deck - 0.5, 0.58, 0.8, 0.3, 0, z + 1.5), (deck + 0.2, 0.74, 1.0, 0.4, 0, z + 1.45), (deck + 1.15, 0.72, 0.98, 0.42, 0, z + 1.4), (deck + 1.6, 0.52, 0.72, 0.34, 0, z + 1.35)]))
    trim.add(GEL, box((0, deck + 0.55, z + 1.45), (1.6, 0.22, 2.1), split=False))
    trim.add(GEL, stack([(deck + 0.84, 0.8, 1.06, 0.44, 0, z + 1.43), (deck + 1.0, 0.795, 1.055, 0.44, 0, z + 1.42)], n=2))
    trim.add(ENGINE, box((0, 1.2, z + 1.5), (1.3, 0.1, 1.4), split=False))
    hub = (0.0, 0.55, z + 1.5)
    trim.add(ENGINE, cyl(hub, 0.27, 1.5, axis="Z", seg=10), box((0, 0.3, z + 1.75), (0.12, 0.6, 0.6), split=False))
    prop(trim, (0.0, 0.55, z + 2.35))
    return (0.0, 0.55, z + 2.35), (0.0, deck + 0.6, z + 1.45)


def prop(trim, centre):
    x, y, z = centre
    trim.add(CHROME, cyl((x, y, z - 0.1), 0.15, 0.5, axis="Z", seg=8))
    for k in range(3):
        angle = math.radians(90 + 120 * k)
        trim.add(CHROME, box((x + 0.24 * math.cos(angle), y + 0.24 * math.sin(angle), z), (0.06, 0.42, 0.26), rot=(0, 0, 120 * k), split=False))


def nav(m, trim, hull, z):
    y = hull.deck(0.0, z) + LINER
    trim.add(CHROME, box((0, y + 0.08, z), (0.72, 0.16, 0.62), bevel=0.04, split=False))
    trim.add(CHROME, box((0, y + 0.28, z + 0.02), (0.08, 0.3, 0.5), split=False), box((0, y + 0.44, z), (0.6, 0.06, 0.56), bevel=0.02, split=False))
    for sign, name, color in ((-1, "TailL", PORT), (1, "TailR", STARBOARD)):
        m.mesh(name, role="Tail").add(color, box((sign * 0.16, y + 0.28, z - 0.02), (0.24, 0.26, 0.46), bevel=0.05, split=False))


def platform(trim, hull, low, wide, deep):
    stern = hull.stern
    for sign in (-1, 1):
        x = sign * (hull.transom - wide / 2 - 0.25)
        trim.add(GEL, box((x, low, stern + deep / 2 - 0.05), (wide, 0.2, deep), bevel=0.06, split=False))
        trim.add(SOLE, box((x, low + 0.11, stern + deep / 2 - 0.05), (wide - 0.4, 0.04, deep - 0.4), split=False))
    x = -(hull.transom - wide / 2 - 0.25)
    for side in (-1, 1):
        trim.add(CHROME, rod((x + side * 0.45, low + 0.1, stern + deep - 0.2), (x + side * 0.45, low + 1.5, stern + deep - 0.2), 0.06, seg=6))
    trim.add(CHROME, rod((x - 0.45, low + 1.5, stern + deep - 0.2), (x + 0.45, low + 1.5, stern + deep - 0.2), 0.06, seg=6))


def Speedboat():
    hull = Hull(-11.6, 11.0, 4.2, 3.9, -1.0, 3.6, 0.9, 0.9, -4.0, (20, 46), 0.18, (5, 3, 5), 1.85, 3.0, (-4.4, 7.2))
    m = Model("Speedboat", "vehicle", 24)
    m.paint = (33, 84, 185)
    floor = hull.sole + 0.15
    top = floor + FLOOR
    body = m.mesh("Body", allow="poke")
    body.add(WHITE, hull.solid())
    body.cut(hull.cutter(), color=WHITE)
    m.mesh("Bow", role="Panel").add(WHITE, hull.hatch(-8.2, -5.8, 1.0))
    for sign, name in ((-1, "SideL"), (1, "SideR")):
        m.mesh(name, role="Panel").add(GRAPHITE, hull.strake(sign, -8.2, 10.4, 1.5, 0.6))
    transom = m.mesh("Transom", role="Panel")
    transom.add(WHITE, hull.plate(1.6, hull.sheer(hull.stern) - 0.3))
    transom.cut(box((0, 3.4, hull.stern), (1.3, 1.6, 0.8), split=False), color=WHITE)
    trim = m.mesh("Trim", allow="islands")
    trim.add(SOLE, hull.overlay(floor, hull.sole - 0.15, -4.58, 7.45))
    seats = [(1.6, top, -1.2), (-1.6, top, -1.2), (-1.75, top, 4.4), (1.75, top, 4.4)]
    for x, y, z in seats[:2]:
        seat(trim, x, y, z, 2.9, floor)
    bench(trim, hull, top, 4.4, floor, 7.35)
    dash(trim, hull, floor, top, -4.65, -3.3, top + 2.05)
    law.steering(m, trim, 1.6, top, -1.2)
    trim.add(CHROME, rod((3.0, top + 2.0, -3.9), (3.0, top + 2.6, -3.7), 0.06, seg=6))
    trim.add(RUBBER, box((3.0, top + 2.65, -3.68), (0.3, 0.18, 0.18), bevel=0.05, split=False))
    screen(m.mesh("Glass"), trim, hull, [(-3.1, -3.75), (-2.5, -4.4), (2.5, -4.4), (3.1, -3.75)], 1.3, 25, base=top + 1.95, radius=0.7)
    trim.add(RUBBER, sweep(hull.rubbing(0.15), 0.15, sides=6))
    path, posts = hull.railing(-5.6, 0.35, 1.25, 2.2)
    trim.add(CHROME, sweep(path, 0.07, sides=6))
    for x, y, z in posts:
        trim.add(CHROME, rod((x, y - 0.35, z), (x, y + 1.25, z), 0.07, seg=6))
    for sign in (-1, 1):
        x = sign * (hull.half(9.4) - 0.5)
        cleat(trim, x, hull.deck(x, 9.4), 9.4)
    cleat(trim, 0.0, hull.deck(0.0, -9.0), -9.0)
    for sign in (-1, 1):
        x = sign * (hull.half(-6.7) - 0.95)
        cleat(trim, x, hull.deck(x, -6.7), -6.7)
    hull.decks(trim)
    stem(trim, hull)
    platform(trim, hull, 2.0, 2.3, 1.5)
    pole = (-3.0, hull.deck(-3.0, 9.9), 9.9)
    trim.add(CHROME, rod((pole[0], pole[1] - 0.5, pole[2]), (pole[0], pole[1] + 1.75, pole[2]), 0.06, seg=6))
    m.mesh("LampMast", role="Lamp").add(LAMP, cyl((pole[0], pole[1] + 1.8, pole[2]), 0.13, 0.26, seg=8))
    nav(m, trim, hull, -10.0)
    propeller, engine = outboard(trim, hull, hull.stern)
    m.mark("Seats", [list(point) for point in seats])
    m.mark("Feet", list(FEET))
    m.mark("Engine", list(engine))
    m.mark("Prop", list(propeller))
    return m


def PatrolBoat():
    hull = Hull(-15.0, 14.0, 5.0, 4.7, -1.5, 4.4, 1.0, 1.0, -5.5, (21, 46), 0.2, (6, 4, 6), 2.0, 3.4, (-6.6, 10.4))
    m = Model("PatrolBoat", "vehicle", 30)
    m.paint = (238, 240, 242)
    floor = hull.sole + 0.15
    top = floor + FLOOR
    body = m.mesh("Body", allow="poke")
    body.add(WHITE, hull.solid())
    body.cut(hull.cutter(), color=WHITE)
    m.mesh("Bow", role="Panel").add(WHITE, hull.hatch(-10.4, -7.6, 1.3))
    lean, slash = -0.7, -7.5
    for sign, name in ((-1, "SideL"), (1, "SideR")):
        panel = m.mesh(name, role="Panel")
        panel.add(NAVY, hull.strake(sign, -10.0, slash - 0.03, 1.8, 0.6, lean=lean))
        panel.add(NAVY, hull.strake(sign, slash + 1.23, 13.4, 1.8, 0.6, lean=lean))
        panel.add(ORANGE, hull.strake(sign, slash, slash, 1.8, 0.6, lean=lean, width=1.2))
    m.mesh("Transom", role="Panel").add(WHITE, hull.plate(2.2, hull.sheer(hull.stern) - 0.3))
    trim = m.mesh("Trim", allow="islands")
    trim.add(SOLE, hull.overlay(floor, hull.sole - 0.15, -6.85, 10.65))
    seats = [(1.6, top, -1.4), (-1.6, top, -1.4), (-2.4, top, 6.4), (2.4, top, 6.4)]
    for x, y, z in seats[:2]:
        seat(trim, x, y, z, 2.9, floor)
    bench(trim, hull, top, 6.4, floor, 7.4)
    trim.add(GEL, box((0, (floor - 0.15 + 3.7) / 2, 9.15), (5.2, 3.7 - floor + 0.15, 3.1), bevel=0.15, split=False))
    console(trim, -2.4, 2.4, profile(-5.4, -3.45, floor, top, top + 2.0))
    law.steering(m, trim, 1.6, top, -1.4)
    trim.add(CHROME, rod((2.0, top + 1.95, -4.0), (2.0, top + 2.55, -3.8), 0.06, seg=6))
    trim.add(RUBBER, box((2.0, top + 2.6, -3.78), (0.3, 0.18, 0.18), bevel=0.05, split=False))
    cap = top + 2.0
    screen(m.mesh("Glass"), trim, hull, [(-2.3, -4.6), (-1.6, -5.25), (1.6, -5.25), (2.3, -4.6)], 1.25, 25, base=cap - 0.1)
    cabin = m.mesh("Cabin", role="Trim")
    roof = top + 3.545 + 0.36
    for x in (-2.8, 2.8):
        for z in (-4.6, 0.4):
            cabin.add(CHROME, rod((x, hull.sole, z), (x, roof + 0.15, z), 0.11, seg=8))
    cabin.add(TOP, stack([(roof, 3.35, 3.25, 0.6, 0, -2.0), (roof + 0.3, 3.2, 3.1, 0.5, 0, -2.0)], n=2))
    cabin.add(ENGINE, box((0, roof + 0.4, -2.0), (3.8, 0.3, 0.6), split=False))
    m.mesh("LightRed").add(LENS_RED, box((-0.95, roof + 0.6, -2.0), (1.5, 0.3, 0.5), split=False))
    m.mesh("LightBlue").add(LENS_BLUE, box((0.95, roof + 0.6, -2.0), (1.5, 0.3, 0.5), split=False))
    trim.add(ORANGE, sweep(hull.rubbing(0.17), 0.17, sides=6))
    path, posts = hull.railing(-8.0, 0.4, 1.35, 2.4)
    trim.add(CHROME, sweep(path, 0.08, sides=6))
    for x, y, z in posts:
        trim.add(CHROME, rod((x, y - 0.35, z), (x, y + 1.35, z), 0.08, seg=6))
    for sign in (-1, 1):
        x = sign * (hull.half(12.4) - 0.55)
        cleat(trim, x, hull.deck(x, 12.4), 12.4)
    cleat(trim, 0.0, hull.deck(0.0, -11.6), -11.6)
    for sign in (-1, 1):
        x = sign * (hull.half(-9.2) - 1.0)
        cleat(trim, x, hull.deck(x, -9.2), -9.2)
    hull.decks(trim)
    stem(trim, hull)
    nav(m, trim, hull, -13.0)
    stern = hull.stern
    trim.add(GEL, box((0, 1.55, stern + 0.7), (8.2, 0.3, 1.6), split=False))
    trim.add(ENGINE, box((0, 0.95, stern + 0.95), (0.55, 1.5, 0.9), split=False))
    trim.add(ENGINE, cyl((0, 0.55, stern + 1.2), 0.28, 1.4, axis="Z", seg=10), box((0, 0.3, stern + 1.5), (0.12, 0.6, 0.6), split=False))
    trim.add(ENGINE, box((0, 1.15, stern + 1.25), (1.2, 0.1, 1.2), split=False))
    propeller = (0.0, 0.55, stern + 2.05)
    prop(trim, propeller)
    m.mark("Seats", [list(point) for point in seats])
    m.mark("Feet", list(FEET))
    m.mark("Engine", [0.0, 3.0, 9.15])
    m.mark("Prop", list(propeller))
    return m


MODELS = {"Speedboat": Speedboat, "PatrolBoat": PatrolBoat, **docks.MODELS}
