import math
from pathlib import Path

import bmesh
import bpy
import numpy as np

from propkit import model


SIDES = 40
CORNER = .62
ORANGE = (238, 98, 24)
WHITE = (242, 242, 238)
HOLLOW = (122, 48, 16)
BASE_SHADE = .93
BANDS = ((1.125, 1.5), (1.82, 2.05))

# Measured P2 cone: radius .7194 - .2243 * height, a 1.66-stud base slab .25 tall with .62 corner centres.
OUTER = [
    (0, 2.506, False), (.131, 2.5, False), (.153, 2.492, False), (.165, 2.473, False), (.19, 2.36, False),
    (.625, .42, False), (.649, .312, False), (.665, .28, False), (.693, .258, False), (.727, .25, False),
    (.79, .25, True), (.822, .238, True), (.833, .21, True), (.833, .04, True), (.822, .012, True),
    (.795, 0, True), (.6, 0, False), (.56, .04, False), (0, 1.4, False),
]
BODY_END = 9
HOLLOW_START = 16


def square_ring(half):
    radius = half - CORNER
    octant = [(half, 0), (half, CORNER / 2)] + [
        (CORNER + radius * math.cos(math.radians(a)), CORNER + radius * math.sin(math.radians(a))) for a in (0, 15, 30, 45)
    ]
    quadrant = octant + [(y, x) for x, y in reversed(octant[1:-1])]
    points = []
    for turn in range(4):
        for x, y in quadrant:
            for _ in range(turn):
                x, y = -y, x
            points.append((x, y))
    return points


def ring(radius, square):
    if square:
        return square_ring(radius)
    return [(radius * math.cos(math.tau * i / SIDES), radius * math.sin(math.tau * i / SIDES)) for i in range(SIDES)]


def body_v():
    lengths = [0.0]
    for (r0, y0, _), (r1, y1, _) in zip(OUTER[:BODY_END], OUTER[1:BODY_END + 1]):
        lengths.append(lengths[-1] + math.hypot(r1 - r0, y1 - y0))
    return [.98 - .61 * distance / lengths[-1] for distance in lengths]


def shell():
    mesh = bmesh.new()
    stations = []
    for radius, height, square in OUTER:
        if radius == 0:
            stations.append([mesh.verts.new((0, height, 0))])
        else:
            stations.append([mesh.verts.new((x, height, z)) for x, z in ring(radius, square)])
    faces = []
    for station, (upper, lower) in enumerate(zip(stations, stations[1:])):
        for i in range(SIDES):
            j = (i + 1) % SIDES
            if len(upper) == 1:
                corners = ((upper[0], None), (lower[i], i), (lower[j], j))
            elif len(lower) == 1:
                corners = ((upper[i], i), (lower[0], None), (upper[j], j))
            else:
                corners = ((upper[i], i), (lower[i], i), (lower[j], j), (upper[j], j))
            faces.append((mesh.faces.new([v for v, _ in corners]), station, corners))
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces[:])
    layer = mesh.loops.layers.uv.new("UVMap")
    heights = body_v()
    for face, station, corners in faces:
        index = {v: i for v, i in corners}
        if station < BODY_END:
            known = [index[loop.vert] for loop in face.loops if index[loop.vert] is not None]
            wraps = max(known) - min(known) > 1
            turns = {i: (SIDES if wraps and i == 0 else i) / SIDES for i in known}
            middle = sum(turns.values()) / len(turns)
            for loop in face.loops:
                i = index[loop.vert]
                u = middle if i is None else turns[i]
                v = heights[station] if loop.vert in stations[station] else heights[station + 1]
                loop[layer].uv = (.02 + .96 * u, v)
        else:
            left = .02 if station < HOLLOW_START else .36
            for loop in face.loops:
                co = loop.vert.co
                loop[layer].uv = (left + (co.x + .85) / 1.7 * .3, .02 + (co.z + .85) / 1.7 * .3)
    return mesh


def cone_albedo():
    name = "ConeAlbedo"
    existing = bpy.data.images.get(name)
    if existing:
        return existing
    output = Path(__file__).resolve().parents[4] / "assets" / "images" / "Playground" / (name + ".png")
    output.parent.mkdir(parents=True, exist_ok=True)
    size = 512
    pixels = (np.arange(size, dtype=np.float32) + .5) / size
    stations = body_v()
    height = np.interp(pixels, stations[::-1], [y for _, y, _ in OUTER[:BODY_END + 1]][::-1])
    edge = 2.3 / .61 / size
    band = np.zeros(size, dtype=np.float32)
    for low, high in BANDS:
        band = np.maximum(band, np.clip(np.minimum(height - low, high - height) / edge + .5, 0, 1))
    contact = BASE_SHADE + (1 - BASE_SHADE) * np.clip((height - .25) / .3, 0, 1)
    column = (np.array(ORANGE) * contact[:, None]) * (1 - band[:, None]) + np.array(WHITE) * band[:, None]
    rgb = np.empty((size, size, 3), dtype=np.float32)
    rgb[:] = column[:, None, :]
    rgb[pixels < .34, :, :] = np.array(ORANGE) * BASE_SHADE
    x = (pixels[None, :] - .51) / .15
    z = (pixels[:, None] - .17) / .15
    depth = np.clip(1 - np.hypot(x, z) / .66, 0, 1)
    hollow = (pixels[:, None] < .34) & (pixels[None, :] > .34) & (pixels[None, :] < .68)
    shade = np.array(HOLLOW)[None, None, :] * (1 - .35 * depth[..., None])
    rgb[hollow] = shade[hollow]
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0, 255) / 255
    image = bpy.data.images.new(name, width=size, height=size, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(output)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


@model
def Cone(m):
    m.part("Cone", "Orange", texture=cone_albedo()).add(shell())
    m.collide("Cone", (0, .125, 0), (1.66, .25, 1.66))
    m.collide("Cone", (0, .775, 0), (1.0, 1.05, 1.0))
    m.collide("Cone", (0, 1.9, 0), (.56, 1.2, .56))
