import math
from pathlib import Path

import bpy
import numpy as np

from propkit import box, cyl, model, prism


NAME = "CrashRailAlbedo"
SIZE = 1024
HALF_LENGTH = 16.0
DECK, FLOOR = .5, .3
CHANNEL, LIP, BAND = .65, .73, .88
WHEEL = (3.35, 4.45)
LINE = (4.55, 4.8)
GUTTER, KERB = 4.85, 5.35
GRATE_X, GRATE_HALF = (4.9, 5.3), .8
GRATES = (-12.0, 4.0)
PLATES = (-12.0, -4.0, 4.0, 12.0)
TARGETS = ((-2.1, 4.0), (2.1, -12.0))
STAINS = ((-2.4, -5.5, .55), (1.9, 9.2, .42), (2.7, -1.3, .35), (-1.5, 13.4, .3), (-3.9, 10.6, .5), (3.8, -9.8, .45))

CONCRETE = np.array((170, 167, 160), dtype=np.float32)
YELLOW = np.array((232, 176, 34), dtype=np.float32)
BLACK = np.array((38, 38, 40), dtype=np.float32)
PAINT = np.array((228, 228, 222), dtype=np.float32)
STEEL = np.array((150, 154, 157), dtype=np.float32)
STEEL_DARK = np.array((70, 74, 80), dtype=np.float32)
RUST = np.array((118, 86, 64), dtype=np.float32)
SEALANT = np.array((30, 30, 32), dtype=np.float32)

# Each region maps an s coordinate across u and a t coordinate up v; "z" spans the whole tile so it repeats.
REGIONS = {
    "Top": ((.006, .369), (-6.0, 6.0), "z"),
    "Side": ((.386, .444), (0.0, .75), "z"),
    "Wall": ((.461, .494), (.25, .55), "z"),
    "RailSide": ((.511, .619), (.2, 1.2), "z"),
    "RailTop": ((.636, .694), (-.6, .6), "z"),
    "Plate": ((.711, .744), (-.6, .6), "z"),
    "Bolt": ((.761, .774), (-.6, .6), "z"),
    "Under": ((.791, .869), (-6.0, 6.0), "z"),
    "Cap": ((.886, .994), (0.0, .8), ((.01, .99), (-6.0, 6.0))),
}

KERB_PROFILE = [(6.0, 0.0), (6.0, .64), (5.92, .72), (5.55, .72), (5.49, .7), (KERB, DECK), (LIP, DECK), (CHANNEL, .42), (CHANNEL, FLOOR)]
RAIL_PROFILE = [(.31, .26), (.31, .35), (.09, .47), (.09, .86), (.175, .93), (.175, 1.08), (.13, 1.12)]


def mirrored(half):
    return half + [(-x, y) for x, y in reversed(half)]


def put(loop, layer, region, s, t):
    (u0, u1), (s0, s1), along = REGIONS[region]
    u = u0 + (u1 - u0) * min(1.0, max(0.0, (s - s0) / (s1 - s0)))
    if along == "z":
        v = (t + HALF_LENGTH) / (2 * HALF_LENGTH)
    else:
        (v0, v1), (t0, t1) = along
        v = v0 + (v1 - v0) * min(1.0, max(0.0, (t - t0) / (t1 - t0)))
    loop[layer].uv = (u, v)


def bed_uv(mesh, flip=False):
    layer = mesh.loops.layers.uv.verify()
    mesh.normal_update()
    for face in mesh.faces:
        normal = -face.normal if flip else face.normal
        across = abs(face.calc_center_median().x)
        for loop in face.loops:
            x, y, z = loop.vert.co
            if normal.y > .6:
                put(loop, layer, "Top", x, z)
            elif normal.y < -.6:
                put(loop, layer, "Under", x, z)
            elif abs(normal.z) > abs(normal.x):
                put(loop, layer, "Cap", y, x)
            else:
                put(loop, layer, "Wall" if across < 1 else "Side", y, z)
    return mesh


def rail_uv(mesh):
    layer = mesh.loops.layers.uv.verify()
    mesh.normal_update()
    for face in mesh.faces:
        normal = face.normal
        for loop in face.loops:
            x, y, z = loop.vert.co
            if normal.y > .6:
                put(loop, layer, "RailTop", x, z)
            elif normal.y < -.6 or abs(normal.z) > .7:
                put(loop, layer, "Plate", x, z)
            else:
                put(loop, layer, "RailSide", y, z)
    return mesh


def flat_uv(mesh, region):
    layer = mesh.loops.layers.uv.verify()
    for face in mesh.faces:
        for loop in face.loops:
            x, _, z = loop.vert.co
            put(loop, layer, region, x, z)
    return mesh


def noise(seed, sigma_v, sigma_u=None):
    rng = np.random.default_rng(seed)
    frequency = np.fft.fftfreq(SIZE)
    sigma_u = sigma_v if sigma_u is None else sigma_u
    kernel = np.exp(-2 * math.pi ** 2 * ((sigma_v * frequency[:, None]) ** 2 + (sigma_u * frequency[None, :]) ** 2))
    field = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * kernel))
    return (field / field.std()).astype(np.float32)


def band(value, low, high, soft):
    return np.clip(np.minimum(value - low, high - value) / soft + .5, 0, 1)


def mix(base, color, amount):
    return base * (1 - amount[..., None]) + color * amount[..., None]


def periodic(z, period):
    return np.abs(np.mod(z + period / 2, period) - period / 2)


def hazard(z, chips):
    phase = np.mod(z + HALF_LENGTH, 4.0)
    edge = periodic(z, 2.0)
    yellow = np.clip((np.minimum(phase - 2.0, 4.0 - phase)) * 32 + .5, 0, 1)
    rgb = mix(np.broadcast_to(BLACK, z.shape + (3,)).copy(), YELLOW, yellow)
    worn = np.clip((chips - 2.1) * 3, 0, .85) + .22 * np.exp(-(edge / .04) ** 2) * np.clip(chips, 0, 1)
    return mix(rgb, CONCRETE * .92, np.clip(worn, 0, 1))


def joints(z, rgb, contraction=True):
    expansion = periodic(z - HALF_LENGTH, 2 * HALF_LENGTH)
    rgb = rgb * (1 - .16 * np.exp(-((expansion - .1) / .035) ** 2))[..., None]
    if contraction:
        line = periodic(z, 8.0)
        away = expansion > 1
        rgb = rgb * (1 - away * (.42 * np.clip((.035 - line) * 32 + .5, 0, 1) + .07 * np.exp(-line / .12)))[..., None]
    return mix(rgb, SEALANT, np.clip((.075 - expansion) * 32 + .5, 0, 1))


def top(x, z, n):
    ax = np.abs(x)
    rgb = CONCRETE * (1 + .035 * n["large"] + .022 * n["mid"] + .03 * n["fine"])[..., None]
    slab = np.floor((z + HALF_LENGTH) / 8) + 4 * (x > 0)
    rgb = rgb * (1 + .018 * np.sin(slab * 2.7 + 1.1))[..., None]
    dirt = .13 * np.exp(-np.clip(KERB - ax, 0, None) / .3) + .08 * np.exp(-np.clip(ax - BAND, 0, None) / .22)
    dirt += .05 * band(ax, GUTTER, KERB, .03)
    tyre = band(ax, *WHEEL, .25) * (.07 + .05 * np.clip(n["streak"], -1, 1.5))
    for sx, sz, radius in STAINS:
        distance = np.hypot(x - sx, periodic(z - sz, 2 * HALF_LENGTH))
        dirt += .1 * np.exp(-(distance / radius) ** 2) * (1 + .3 * n["mid"])
    rgb = rgb * (1 - np.clip(dirt + tyre, 0, .45))[..., None]
    rgb = rgb * (1 - .32 * np.clip((.03 - np.abs(ax - GUTTER)) * 32 + .5, 0, 1))[..., None]
    line = band(ax, *LINE, .03) * (1 - .55 * np.clip((n["fine"] - .9) * 1.5, 0, 1))
    rgb = mix(rgb, PAINT * (1 + .02 * n["mid"])[..., None], line * .95)
    minor = periodic(z, 1.0)
    major = periodic(z, 4.0)
    ticks = np.maximum(band(ax, .95, 1.23, .03) * np.clip((.035 - minor) * 32 + .5, 0, 1),
                       band(ax, .95, 1.6, .03) * np.clip((.05 - major) * 32 + .5, 0, 1))
    rgb = mix(rgb, PAINT, ticks * .9)
    for sx, sz in TARGETS:
        dx, dz = x - sx, np.mod(z - sz + HALF_LENGTH, 2 * HALF_LENGTH) - HALF_LENGTH
        radius = np.hypot(dx, dz)
        disc = np.clip((.42 - radius) * 32 + .5, 0, 1)
        quadrant = (dx * dz > 0).astype(np.float32)
        face = mix(np.broadcast_to(BLACK, x.shape + (3,)).copy(), YELLOW, quadrant)
        rgb = mix(rgb, face, disc)
        rgb = mix(rgb, BLACK, np.clip((.03 - np.abs(radius - .44)) * 32 + .5, 0, 1))
    rgb = joints(z, rgb)
    lip = np.clip((BAND - ax) * 32 + .5, 0, 1)
    steel = STEEL * (1 + .04 * n["mid"] + .025 * n["fine"])[..., None]
    steel = steel * (1 - .14 * np.exp(-((ax - BAND) / .03) ** 2))[..., None]
    bolts = np.hypot(ax - .81, periodic(z - 1.0, 2.0))
    steel = steel * (1 - .3 * np.clip((.07 - bolts) * 32 + .5, 0, 1) + .2 * np.clip((.045 - bolts) * 32 + .5, 0, 1))[..., None]
    trough = mix(STEEL_DARK * (1 + .05 * n["mid"])[..., None], RUST, np.clip(.35 + .3 * n["streak"], 0, .8))
    trough = trough * (1 - .25 * np.exp(-(CHANNEL - ax) / .12))[..., None]
    steel = mix(steel, trough, np.clip((CHANNEL - ax) * 32 + .5, 0, 1))
    steel = steel * (1 - .5 * np.clip((.03 - periodic(z - HALF_LENGTH, 2 * HALF_LENGTH)) * 32 + .5, 0, 1))[..., None]
    rgb = mix(rgb, steel, lip)
    for gz in GRATES:
        inside = band(ax, *GRATE_X, .02) * band(z, gz - GRATE_HALF, gz + GRATE_HALF, .02)
        rim = np.minimum(np.minimum(ax - GRATE_X[0], GRATE_X[1] - ax), GRATE_HALF - np.abs(z - gz))
        bars = np.clip((periodic(z - gz, .16) - .045) * 40 + .5, 0, 1) * (rim > .05)
        grate = mix(STEEL_DARK * .95, np.array((16, 16, 18), dtype=np.float32), bars)
        grate = mix(grate, RUST, .25 * np.clip(n["mid"] + .5, 0, 1))
        rgb = mix(rgb, grate, inside)
        rgb = rgb * (1 - .14 * np.exp(-np.clip(-rim, 0, None) / .06) * (1 - inside))[..., None]
    kerb = np.clip((ax - KERB) * 32 + .5, 0, 1)
    paint = hazard(z, n["chips"]) * (1 + .03 * n["fine"])[..., None]
    paint = joints(z, paint * (1 - .1 * np.exp(-(ax - KERB) / .1))[..., None])
    return mix(rgb, paint, kerb)


def side(y, z, n):
    concrete = CONCRETE * (1 + .035 * n["large"] + .03 * n["fine"])[..., None]
    concrete = concrete * (.72 + .22 * np.clip(y / DECK, 0, 1))[..., None]
    paint = hazard(z, n["chips"]) * (.9 + .1 * np.clip((y - DECK) / .2, 0, 1))[..., None]
    return joints(z, mix(concrete, paint, np.clip((y - DECK) * 40 + .5, 0, 1)))


def wall(y, z, n):
    trough = mix(STEEL_DARK * (1 + .05 * n["fine"])[..., None], RUST, np.clip(.3 + .35 * n["drip"], 0, .85))
    return trough * (.75 + .3 * np.clip((y - FLOOR) / .12, 0, 1))[..., None]


def rail_side(y, z, n):
    head = STEEL * 1.12 * (1 + .03 * n["streak"])[..., None]
    head = mix(head, np.array((206, 209, 212), dtype=np.float32), np.clip((y - 1.05) * 30, 0, 1))
    body = mix(STEEL_DARK * 1.5, RUST * 1.1, np.clip(.35 + .3 * n["drip"], 0, .75))
    body = body * (.8 + .2 * np.clip((y - .3) / .3, 0, 1))[..., None]
    return mix(body, head, np.clip((y - .92) * 40 + .5, 0, 1))


def rail_top(x, z, n):
    ax = np.abs(x)
    polished = np.array((206, 209, 212), dtype=np.float32) * (1 + .025 * n["streak"])[..., None]
    rgb = mix(STEEL * 1.1, polished, np.clip((.13 - ax) * 40 + .5, 0, 1))
    foot = mix(STEEL_DARK * 1.4, RUST * 1.1, np.clip(.4 + .3 * n["drip"], 0, .8))
    return mix(rgb, foot, np.clip((ax - .19) * 40 + .5, 0, 1))


def under(_s, _t, n):
    return CONCRETE * .7 * (1 + .03 * n["large"])[..., None]


def cap(y, x, n):
    concrete = CONCRETE * (.94 + .04 * n["large"] + .03 * n["fine"])[..., None]
    concrete = concrete * (.78 + .2 * np.clip(y / DECK, 0, 1))[..., None]
    kerb = np.clip((np.abs(x) - KERB) * 32 + .5, 0, 1) * np.clip((y - DECK) * 40 + .5, 0, 1)
    channel = np.clip((CHANNEL - np.abs(x)) * 32 + .5, 0, 1)
    rgb = mix(concrete, YELLOW, kerb)
    return mix(rgb, STEEL_DARK, channel)


def plate(_s, _t, n):
    return STEEL_DARK * (.92 + .05 * n["mid"] + .03 * n["fine"])[..., None]


def bolt(_s, _t, n):
    return np.array((158, 160, 156), dtype=np.float32) * (1 + .03 * n["fine"])[..., None]


PAINTERS = {"Top": top, "Side": side, "Wall": wall, "RailSide": rail_side, "RailTop": rail_top, "Plate": plate,
            "Bolt": bolt, "Under": under, "Cap": cap}


def albedo():
    existing = bpy.data.images.get(NAME)
    if existing:
        return existing
    fields = {"large": noise(1, 48), "mid": noise(2, 10), "fine": noise(3, 1.6), "chips": noise(4, 1.3),
              "streak": noise(5, 36, 1.4), "drip": noise(6, 3, 18)}
    pixels = (np.arange(SIZE, dtype=np.float32) + .5) / SIZE
    rgb = np.empty((SIZE, SIZE, 3), dtype=np.float32)
    rgb[:] = CONCRETE * .7
    pad = 6
    for name, ((u0, u1), (s0, s1), along) in REGIONS.items():
        columns = slice(max(0, round(u0 * SIZE) - pad), min(SIZE, round(u1 * SIZE) + pad))
        s = s0 + (s1 - s0) * np.clip((pixels[columns] - u0) / (u1 - u0), 0, 1)
        if along == "z":
            t = (pixels - .5) * 2 * HALF_LENGTH
        else:
            (v0, v1), (t0, t1) = along
            t = t0 + (t1 - t0) * np.clip((pixels - v0) / (v1 - v0), 0, 1)
        grid_s, grid_t = np.meshgrid(s, t)
        local = {key: field[:, columns] for key, field in fields.items()}
        rgb[:, columns] = PAINTERS[name](grid_s, grid_t, local)
    rgba = np.ones((SIZE, SIZE, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0, 255) / 255
    output = Path(__file__).resolve().parents[4] / "assets" / "images" / "Playground" / f"{NAME}.png"
    output.parent.mkdir(parents=True, exist_ok=True)
    image = bpy.data.images.new(NAME, width=SIZE, height=SIZE, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(output)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


@model
def CrashRail(m):
    atlas = albedo()
    bed = m.part("Bed", "Concrete", texture=atlas)
    bed.add(bed_uv(prism(mirrored(KERB_PROFILE), -HALF_LENGTH, HALF_LENGTH, axis="Z")))
    for sx in (-1, 1):
        for gz in GRATES:
            centre = (sx * sum(GRATE_X) / 2, DECK, gz)
            bed.cut(bed_uv(box(centre, (GRATE_X[1] - GRATE_X[0], .24, 2 * GRATE_HALF)), flip=True))
    guide = m.part("Guide", "Steel", texture=atlas)
    guide.add(rail_uv(prism(mirrored(RAIL_PROFILE), -HALF_LENGTH, HALF_LENGTH, axis="Z")))
    for z in PLATES:
        guide.add(flat_uv(box((0, .36, z), (1.1, .22, .6), bevel=.03), "Plate"))
        for sx in (-1, 1):
            guide.add(flat_uv(cyl((sx * .43, .505, z), .085, .1, seg=6), "Bolt"))
    m.collide("Bed", (0, .25, 0), (12, .5, 32))
    for sx in (-1, 1):
        m.collide("Bed", (sx * 5.71, .6, 0), (.58, .2, 32))
    m.marker("Start", (0, DECK, HALF_LENGTH))
    m.marker("End", (0, DECK, -HALF_LENGTH))
