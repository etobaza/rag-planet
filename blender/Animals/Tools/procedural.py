import math

import numpy as np

import animal_lib as lib


def hexrgb(value):
    return np.array([int(value[i : i + 2], 16) / 255 for i in (0, 2, 4)])


def mix(a, b, t):
    t = np.clip(np.asarray(t, dtype=float), 0, 1)[..., None]
    return a * (1 - t) + b * t


def smooth(edge0, edge1, x):
    t = np.clip((np.asarray(x, dtype=float) - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)


def jitter(seed, count, amount):
    return 1 + amount * (np.random.default_rng(seed).random(count) * 2 - 1)


def superellipse(width, bottom, top, count, power, y, phase=0.0):
    angles = phase + np.arange(count) * 2 * math.pi / count
    s, c = np.sin(angles), np.cos(angles)
    x = width * np.sign(s) * np.abs(s) ** (2 / power)
    centre, half = (top + bottom) / 2, (top - bottom) / 2
    z = centre + half * np.sign(c) * np.abs(c) ** (2 / power)
    return np.stack([x, np.full(count, y), z], axis=1)


def interp(table, t):
    keys = np.array([k for k, _ in table])
    values = np.array([v for _, v in table])
    return float(np.interp(t, keys, values))


BEE_BLACK = hexrgb("1C1712")
BEE_YELLOW = hexrgb("F5C21E")
BEE_FUZZ = hexrgb("A8701F")
BEE_WING = hexrgb("DCE6F0")


def bee():
    bm = lib.new_bm()
    axis = 0.14
    profile = [(-0.36, 0.055), (-0.31, 0.085), (-0.26, 0.072), (-0.2, 0.105), (-0.11, 0.115), (-0.045, 0.082), (0.04, 0.12), (0.14, 0.14), (0.24, 0.125), (0.32, 0.085)]
    rings = [lib.ring(y, r * 0.92, r, 8, cz=axis, phase=math.pi / 8) for y, r in profile]
    lib.loft(bm, rings, start=np.array([0, -0.4, axis]), end=np.array([0, 0.4, axis - 0.01]))
    for side in (1, -1):
        outline = [(0.02, -0.19), (0.24, -0.2), (0.42, -0.08), (0.34, 0.03), (0.05, -0.07)]
        top, bottom = [], []
        for x, y in outline:
            z = 0.225 + 0.08 * (x / 0.42)
            top.append(bm.verts.new((side * x, y, z + 0.009)))
            bottom.append(bm.verts.new((side * x, y, z - 0.009)))
        bm.faces.new(top)
        bm.faces.new(list(reversed(bottom)))
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            bm.faces.new((top[j], top[i], bottom[i], bottom[j]))

    def colours(points, _normals):
        y = points[:, 1]
        out = np.tile(BEE_BLACK, (len(points), 1))
        thorax = (y >= -0.26) & (y < -0.05)
        out[thorax] = BEE_FUZZ
        stripes = ((y >= -0.05) & (y < 0.09)) | ((y >= 0.19) & (y < 0.28))
        out[stripes] = BEE_YELLOW
        wing = np.abs(points[:, 0]) > 0.125
        out[wing] = BEE_WING
        return out

    lib.paint(bm, colours)
    return {"Bee": bm}


SILK = hexrgb("EDE8DA")
SILK_RIDGE = hexrgb("F8F5EC")
SILK_GROOVE = hexrgb("C9C2B0")
SILK_TIP = hexrgb("D8D0B8")


def cocoon():
    bm = lib.new_bm()
    sides, height, radius = 16, 6.0, 1.5
    noise = np.random.default_rng(7)
    rings, bands = [], []
    for k, z in enumerate(np.linspace(0.32, height - 0.32, 15)):
        t = z / height
        base = radius * math.sin(math.pi * t) ** 0.7
        angles = np.arange(sides) * 2 * math.pi / sides + (math.pi / sides if k % 2 else 0.0)
        wrap = np.cos(2 * angles + 2 * math.pi * z / 1.15)
        cross = np.cos(-angles + 2 * math.pi * z / 1.9)
        band = np.clip(wrap, 0, 1) ** 3 * 0.7 + np.clip(cross, 0, 1) ** 4 * 0.35
        r = base * (0.9 + 0.1 * band + 0.035 * (noise.random(sides) * 2 - 1))
        rings.append(np.stack([r * np.sin(angles), r * np.cos(angles), np.full(sides, z)], axis=1))
        bands.append(band)
    verts = [[bm.verts.new(p) for p in r] for r in rings]
    for a, b in zip(verts, verts[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bottom = bm.verts.new((0.0, 0.0, 0.0))
    top = bm.verts.new((0.0, 0.0, height))
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((verts[0][j], verts[0][i], bottom))
        bm.faces.new((verts[-1][i], verts[-1][j], top))
    band_by_vert = {}
    for loop, values in zip(verts, bands):
        for vert, value in zip(loop, values):
            band_by_vert[vert] = value
    bm.verts.index_update()
    band_values = np.zeros(len(bm.verts))
    for vert, value in band_by_vert.items():
        band_values[vert.index] = value
    points = lib.points_of(bm)
    scale = 3.0 / max(np.ptp(points[:, 0]), np.ptp(points[:, 1]))
    for vert in bm.verts:
        vert.co.x *= scale
        vert.co.y *= scale

    def colours(points, _normals):
        tip = smooth(0.75, 1.0, np.abs(points[:, 2] - height / 2) / (height / 2))
        out = mix(SILK_GROOVE, SILK, smooth(0.05, 0.35, band_values))
        out = mix(out, SILK_RIDGE, smooth(0.45, 0.8, band_values))
        return mix(out, SILK_TIP, tip * 0.8)

    lib.paint(bm, colours)
    return {"Cocoon": bm}


WEB = hexrgb("E6E8EE")
WEB_HUB = hexrgb("C9CCD4")


def web():
    bm = lib.new_bm()
    rim_radius, sag, half = 20.0, 4.0, 0.19

    def surface(r, angle):
        return np.array([r * math.sin(angle), r * math.cos(angle), sag * (r / rim_radius) ** 2])

    radials = 16
    for k in range(radials):
        angle = 2 * math.pi * k / radials
        lib.tube(bm, [surface(r, angle) for r in (1.1, 2.4, 4.3, 6.6, 9.1, 12.0, 15.0, 17.6, 19.95)], half)
    spiral = []
    turns, start, end = 7, 3.0, 18.4
    steps = turns * radials
    for i in range(steps + 1):
        angle = 2 * math.pi * i / radials
        spiral.append(surface(start + (end - start) * i / steps, angle))
    lib.tube(bm, spiral, half, phase=0.0)
    lib.tube(bm, [surface(1.8, 2 * math.pi * k / 16) for k in range(16)], half, closed=True, phase=0.0)
    lib.tube(bm, [surface(19.85, 2 * math.pi * (k + 0.5) / 24) for k in range(24)], half, closed=True, phase=0.0)
    hub = [np.array([1.4 * math.sin(a), 1.4 * math.cos(a), 0.0]) for a in (np.arange(8) + 0.5) * 2 * math.pi / 8]
    top = [bm.verts.new(p + np.array([0, 0, 0.2])) for p in hub]
    bottom = [bm.verts.new(p - np.array([0, 0, 0.2])) for p in hub]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bottom)))
    for i in range(8):
        j = (i + 1) % 8
        bm.faces.new((top[j], top[i], bottom[i], bottom[j]))

    def colours(points, _normals):
        r = np.linalg.norm(points[:, :2], axis=1)
        return mix(WEB_HUB, WEB, smooth(1.0, 4.0, r))

    lib.paint(bm, colours)
    return {"Web": bm}


PY_TAN = hexrgb("B8945A")
PY_LIGHT = hexrgb("CDB385")
PY_DARK = hexrgb("4E3519")
PY_EDGE = hexrgb("1E150C")
PY_BELLY = hexrgb("E0D2A8")
PY_MOUTH = hexrgb("D49A90")
PY_EYE = hexrgb("3A2608")


def flat_belly(angle):
    return 1.0 if math.cos(angle) >= 0 else 1.0 - 0.1 * abs(math.cos(angle)) ** 2


def snake():
    parts = {}
    length = 2.4
    head = lib.new_bm()
    width = [(0.0, 0.7), (0.18, 0.8), (0.42, 0.77), (0.62, 0.66), (0.78, 0.52), (0.9, 0.38), (0.97, 0.24), (1.0, 0.14)]
    top = [(0.0, 1.05), (0.2, 1.16), (0.45, 1.12), (0.7, 1.0), (0.88, 0.86), (1.0, 0.74)]
    bottom = [(0.0, 0.47), (1.0, 0.53)]
    stations = [0.0, 0.07, 0.17, 0.3, 0.43, 0.55, 0.67, 0.78, 0.87, 0.94, 0.985]
    rings = [superellipse(interp(width, t), interp(bottom, t), interp(top, t), 16, 2.4, -length * t) for t in stations]
    back = (interp(bottom, 0) + interp(top, 0)) / 2
    tip = (interp(bottom, 1) + interp(top, 1)) / 2
    lib.loft(head, rings, start=np.array([0, 0.3, back]), end=np.array([0, -length - 0.04, tip - 0.02]))
    for side in (1, -1):
        t = 0.52
        lib.uv_sphere(head, (side * (interp(width, t) - 0.06), -length * t, 0.93), (0.09, 0.13, 0.11), segments=6, rings_count=4)

    def head_colours(points, normals):
        t = np.clip(-points[:, 1] / length, 0, 1)
        x, z = np.abs(points[:, 0]), points[:, 2]
        w = np.interp(t, [k for k, _ in width], [v for _, v in width])
        zb = np.interp(t, [k for k, _ in bottom], [v for _, v in bottom])
        out = np.tile(PY_TAN, (len(points), 1))
        spear = 0.12 + 0.42 * (1 - t) ** 1.3
        on_top = normals[:, 2] > 0.35
        out = mix(out, PY_EDGE, on_top * smooth(spear + 0.12, spear, x) * (t < 0.93))
        out = mix(out, PY_DARK, on_top * smooth(spear, spear - 0.1, x) * (t < 0.9))
        stripe = (x > w * 0.72) * smooth(0.12, 0.0, np.abs(z - (zb + 0.2 + 0.15 * t))) * (t < 0.62) * (t > 0.08)
        out = mix(out, PY_DARK, stripe)
        lips = smooth(zb + 0.14, zb + 0.04, z)
        out = mix(out, PY_BELLY, lips)
        palate = (normals[:, 2] < -0.5) * (x < w * 0.8)
        out = mix(out, PY_MOUTH, palate)
        eye = (np.abs(x - (np.interp(0.52, [k for k, _ in width], [v for _, v in width]) - 0.06)) < 0.1) & (np.abs(points[:, 1] + 0.52 * length) < 0.14) & (np.abs(z - 0.93) < 0.12)
        out[eye] = PY_EYE
        return out

    lib.paint(head, head_colours)
    parts["Snake_Head"] = head

    jaw = lib.new_bm()
    jaw_length = 2.3
    jaw_width = [(0.0, 0.64), (0.15, 0.68), (0.45, 0.6), (0.7, 0.47), (0.88, 0.32), (1.0, 0.12)]
    jaw_top = [(0.0, 0.58), (0.15, 0.58), (0.4, 0.56), (0.7, 0.57), (0.9, 0.58), (1.0, 0.58)]
    jaw_bottom = [(0.0, 0.0), (0.3, 0.0), (0.6, 0.06), (0.85, 0.16), (1.0, 0.28)]
    stations = [0.0, 0.08, 0.2, 0.35, 0.5, 0.65, 0.78, 0.89, 0.97]
    rings = [superellipse(interp(jaw_width, t), interp(jaw_bottom, t), interp(jaw_top, t), 12, 2.4, 0.04 - jaw_length * t) for t in stations]
    lib.loft(jaw, rings, start=np.array([0, 0.16, 0.3]), end=np.array([0, 0.04 - jaw_length, 0.44]))

    def jaw_colours(points, normals):
        out = np.tile(PY_TAN, (len(points), 1))
        out = mix(out, PY_BELLY, smooth(0.25, 0.08, points[:, 2]))
        out = mix(out, PY_BELLY, smooth(-0.2, -0.6, normals[:, 2]))
        out = mix(out, PY_MOUTH, smooth(0.45, 0.8, normals[:, 2]))
        return out

    lib.paint(jaw, jaw_colours)
    parts["Snake_Jaw"] = jaw

    segment = lib.new_bm()
    profile = [(0.6, 0.74), (0.5, 0.84), (0.25, 0.85), (0.0, 0.85), (-0.25, 0.85), (-0.5, 0.84), (-0.6, 0.74)]
    rings = [lib.ring(y, r, r, 16, shape=flat_belly) for y, r in profile]
    lib.loft(segment, rings, start=np.array([0, 0.65, 0.0]), end=np.array([0, -0.65, 0.0]))

    def segment_colours(points, _normals):
        angle = np.arccos(np.clip(points[:, 2] / np.maximum(np.linalg.norm(points[:, [0, 2]], axis=1), 1e-6), -1, 1))
        y = np.abs(points[:, 1])
        out = np.tile(PY_TAN, (len(points), 1))
        saddle = smooth(1.0, 0.8, angle) * smooth(0.52, 0.4, y)
        outline = smooth(1.15, 0.9, angle) * smooth(0.62, 0.48, y)
        out = mix(out, PY_EDGE, outline)
        out = mix(out, PY_DARK, saddle)
        flank = smooth(1.25, 1.5, angle) * smooth(2.25, 2.0, angle)
        out = mix(out, PY_LIGHT, flank * smooth(0.45, 0.2, y))
        out = mix(out, PY_DARK, flank * smooth(0.4, 0.58, y))
        out = mix(out, PY_BELLY, smooth(2.2, 2.5, angle))
        return out

    lib.paint(segment, segment_colours)
    parts["Snake_Segment"] = segment
    for name in ("Snake_Head", "Snake_Jaw"):
        for vert in parts[name].verts:
            vert.co.y -= 0.45
            vert.co.z -= 0.55
    return parts


LEG_DARK = hexrgb("231A14")
LEG_HAIR = hexrgb("3A2C20")
LEG_BAND = hexrgb("A88352")


def leg(profile, bands, seed, sides=10):
    bm = lib.new_bm()
    rings = []
    for i, (y, r) in enumerate(profile[1:-1]):
        rings.append(lib.ring(y, r, r, sides, phase=(math.pi / sides) * (i % 2)))
        scale = jitter(seed + i, sides, 0.07)
        rings[-1][:, 0] *= scale
        rings[-1][:, 2] *= scale
    lib.loft(bm, rings, start=np.array([0, profile[0][0], 0.0]), end=np.array([0, profile[-1][0], 0.0]))
    points = lib.points_of(bm)
    centre = (points.min(axis=0) + points.max(axis=0)) / 2
    for vert in bm.verts:
        vert.co.x -= centre[0]
        vert.co.z -= centre[2]
    speckle = np.random.default_rng(seed)

    def colours(points, _normals):
        y = points[:, 1]
        out = mix(LEG_DARK, LEG_HAIR, speckle.random(len(points)) * 0.8)
        for lo, hi in bands:
            out = mix(out, LEG_BAND, smooth(lo - 0.18, lo, y) * smooth(hi + 0.18, hi, y))
        return out

    lib.paint(bm, colours)
    return bm


def spider_legs():
    femur = [(3.25, 0), (3.17, 0.25), (3.03, 0.33), (2.78, 0.34), (2.45, 0.3), (1.0, 0.32), (-1.0, 0.31), (-2.4, 0.3), (-2.82, 0.34), (-3.06, 0.33), (-3.19, 0.25), (-3.25, 0)]
    tibia = [(4.0, 0), (3.92, 0.23), (3.75, 0.3), (3.45, 0.29), (3.1, 0.27), (1.0, 0.26), (0.2, 0.25), (0.0, 0.27), (-0.2, 0.24), (-2.6, 0.22), (-3.0, 0.23), (-3.4, 0.22), (-3.8, 0.19), (-4.0, 0)]
    parts = {
        "Spider_Femur": leg(femur, [(-3.1, -2.7), (2.6, 3.0)], 11),
        "Spider_Tibia": leg(tibia, [(3.3, 3.7), (-0.15, 0.15), (-3.15, -2.85)], 23),
    }
    for name, x in (("Spider_Femur", 5.0), ("Spider_Tibia", -5.0)):
        for vert in parts[name].verts:
            vert.co.x += x
    return parts


SP_CARAPACE = hexrgb("4A3420")
SP_SOCKET = hexrgb("2A1E15")
SP_FURROW = hexrgb("1E140C")
SP_RIM = hexrgb("9C7646")
SP_BLACK = hexrgb("120D0A")
SP_ABDOMEN = hexrgb("2A1B12")
SP_HAIR = hexrgb("6B3A1E")
SP_UNDER = hexrgb("1A120D")
SPIDER_SOCKET_ANGLES = (38.0, 72.0, 106.0, 140.0)
CARAPACE = {"a": 1.3, "b": 1.45, "cy": -0.15}


def spider_sockets():
    sockets = []
    for side in (1, -1):
        for degrees in SPIDER_SOCKET_ANGLES:
            theta = math.radians(degrees)
            edge = np.array([CARAPACE["a"] * math.sin(theta) * side, CARAPACE["cy"] - CARAPACE["b"] * math.cos(theta), 1.46])
            normal = np.array([math.sin(theta) / CARAPACE["a"] * side, -math.cos(theta) / CARAPACE["b"], 0.0])
            normal /= np.linalg.norm(normal)
            direction = normal + np.array([0.0, 0.0, 0.3])
            direction /= np.linalg.norm(direction)
            sockets.append((edge - normal * 0.35, edge + direction * 0.32))
    return sockets


def painted(build, colours):
    bm = lib.new_bm()
    build(bm)
    lib.paint(bm, colours)
    return bm


def spider_body():
    a, b, cy = CARAPACE["a"], CARAPACE["b"], CARAPACE["cy"]
    stations = [-0.97, -0.86, -0.68, -0.45, -0.2, 0.05, 0.3, 0.55, 0.76, 0.92]

    def carapace(bm):
        rings = []
        for u in stations:
            w = a * (1 - u * u) ** 0.42
            top = 1.05 + 1.35 * (1 - u * u) ** 0.55 + 0.2 * (1 - u) / 2
            bottom = 0.9 + 0.12 * u * u
            rings.append(superellipse(w, bottom, top, 16, 2.3, cy - b * u))
        lib.loft(bm, rings, start=np.array([0, cy + b, 1.2]), end=np.array([0, cy - b, 1.45]))
        lib.uv_sphere(bm, (0.0, -1.05, 2.36), (0.3, 0.26, 0.2), segments=8, rings_count=4)

    def carapace_colours(points, normals):
        rel = (points[:, :2] - np.array([0.0, cy])) / np.array([a, b])
        radial = np.linalg.norm(rel, axis=1)
        angle = np.arctan2(rel[:, 0], -rel[:, 1])
        out = np.tile(SP_CARAPACE, (len(points), 1))
        furrow = smooth(0.25, 0.05, np.abs(np.sin(angle * 4))) * smooth(0.15, 0.35, radial) * smooth(0.95, 0.75, radial)
        out = mix(out, SP_FURROW, furrow * 0.8)
        out = mix(out, SP_FURROW, smooth(0.16, 0.05, radial))
        out = mix(out, SP_RIM, smooth(0.8, 0.97, radial) * (normals[:, 2] > -0.2))
        out = mix(out, SP_UNDER, smooth(-0.2, -0.6, normals[:, 2]))
        tubercle = (np.abs(points[:, 1] + 1.05) < 0.3) & (points[:, 2] > 2.24)
        out[tubercle] = SP_BLACK
        return out

    body = painted(carapace, carapace_colours)

    def sockets(bm):
        for start, end in spider_sockets():
            lib.lathe(bm, [start, end], [0.3, 0.27], sides=10)

    def socket_colours(points, _normals):
        reach = np.linalg.norm((points[:, :2] - np.array([0.0, cy])) / np.array([a, b]), axis=1)
        return mix(SP_SOCKET, LEG_BAND, smooth(1.2, 1.26, reach))

    lib.merge(body, painted(sockets, socket_colours))

    def mouthparts(bm):
        for side in (1, -1):
            lib.uv_sphere(bm, (side * 0.33, -1.72, 1.5), (0.34, 0.52, 0.42), segments=8, rings_count=5)
            lib.lathe(bm, [(side * 0.33, -2.05, 1.18), (side * 0.3, -2.12, 0.9)], [0.13, 0.1], sides=6, apex_end=np.array([side * 0.26, -2.0, 0.62]))
            lib.lathe(bm, [(side * 0.7, -1.35, 1.42), (side * 0.92, -2.2, 1.2), (side * 1.02, -2.75, 0.86)], [0.2, 0.18, 0.16], sides=6, apex_end=np.array([side * 1.05, -2.92, 0.68]))

    def mouth_colours(points, _normals):
        out = np.tile(SP_BLACK, (len(points), 1))
        palp = np.abs(points[:, 0]) > 0.62
        out[palp] = SP_CARAPACE
        band = palp & (np.abs(points[:, 1] + 2.2) < 0.18)
        out[band] = SP_RIM
        chelicera = (~palp) & (points[:, 2] > 1.12)
        out[chelicera] = mix(SP_BLACK, SP_CARAPACE, smooth(1.2, 1.7, points[chelicera, 2]))
        return out

    lib.merge(body, painted(mouthparts, mouth_colours))

    profile = [(0.85, 0.32, 0.3, 1.55), (1.25, 0.4, 0.38, 1.62), (1.6, 1.0, 0.95, 1.95), (2.05, 1.48, 1.36, 2.2), (2.75, 1.76, 1.56, 2.35), (3.5, 1.86, 1.63, 2.4), (4.3, 1.79, 1.56, 2.38), (5.0, 1.52, 1.33, 2.3), (5.55, 1.05, 0.93, 2.16), (5.9, 0.55, 0.5, 2.02)]

    def abdomen(bm):
        rings = [lib.ring(y, w, h, 20, cz=z) for y, w, h, z in profile]
        lib.loft(bm, rings, start=np.array([0, 0.78, 1.55]), end=np.array([0, 6.05, 1.98]))
        for side in (1, -1):
            lib.lathe(bm, [(side * 0.18, 5.6, 1.72), (side * 0.22, 5.95, 1.5)], [0.14, 0.11], sides=6, apex_end=np.array([side * 0.24, 6.12, 1.38]))

    noise = np.random.default_rng(5)

    def abdomen_colours(points, normals):
        out = mix(SP_ABDOMEN, SP_HAIR, noise.random(len(points)) * 0.55 * smooth(-0.2, 0.5, normals[:, 2]))
        chevron = smooth(0.18, 0.0, np.abs(np.abs(points[:, 0]) * 0.9 - (points[:, 1] - 2.0) * 0.35 % 0.9 + 0.1)) * (points[:, 2] > 3.2)
        out = mix(out, SP_HAIR, chevron * 0.6)
        out = mix(out, SP_UNDER, smooth(-0.3, -0.8, normals[:, 2]))
        out = mix(out, SP_BLACK, smooth(1.3, 0.95, points[:, 1]))
        return out

    parts = spider_legs()
    parts["Spider_Body"] = body
    parts["Spider_Abdomen"] = painted(abdomen, abdomen_colours)
    return parts
