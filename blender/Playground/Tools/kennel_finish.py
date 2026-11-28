from pathlib import Path

import bpy
import numpy as np
from propkit import beam, box, cyl, lathe, prism


def albedo():
    name = "KennelAlbedo"
    if image := bpy.data.images.get(name):
        return image

    size = 512
    axis = (np.arange(size, dtype=np.float32) + .5) / size
    u, v = np.meshgrid(axis, axis)
    rng = np.random.default_rng(572)
    flecks = rng.normal(0, .024, u.shape)
    grain = .037 * np.sin(470 * u + 2.3 * np.sin(v * 11 + u * 17))
    grain += .026 * np.sin(155 * u + np.sin(v * 23) + np.sin(u * 55))
    stains = .055 * np.sin(u * 16 + v * 8) * np.sin(u * 11 - v * 9)

    def timber(color, courses, wear):
        board = u * courses
        band = board % 1
        seam = np.exp(-np.minimum(band, 1 - band) * 32)
        tone = rng.uniform(-.09, .09, courses)[np.minimum(board.astype(int), courses - 1)]
        light = 1 + tone + grain + stains + flecks - .29 * seam - wear * np.exp(-3.2 * v)
        return np.array(color) * light[..., None]

    rows = v * 12
    tabs = (u * 9 + (rows.astype(int) % 2) * .5) % 1
    shingle_lines = np.exp(-(rows % 1) * 27) + .55 * np.exp(-np.minimum(tabs, 1 - tabs) * 36)
    shingle = (1.08 - .28 * shingle_lines + flecks + stains)[:, :, None] * np.array((61, 61, 61))
    dirt = (.98 + stains + flecks * 1.6 - .10 * (np.abs(2 * u - 1) ** 3 + np.abs(2 * v - 1) ** 3))
    dirt = dirt[:, :, None] * np.array((118, 91, 67))
    tiles = ((timber((133, 63, 49), 10, .12), timber((151, 120, 80), 6, .09)), (shingle, dirt))
    pixels = np.ones((size * 2, size * 2, 4), dtype=np.float32)
    for row, items in enumerate(tiles):
        for col, rgb in enumerate(items):
            pixels[row * size:(row + 1) * size, col * size:(col + 1) * size, :3] = np.clip(rgb / 255, 0, 1)
    image = bpy.data.images.new(name, width=size * 2, height=size * 2, alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(pixels.ravel())
    directory = Path(__file__).resolve().parents[3] / "assets" / "images" / "Playground"
    image.filepath_raw = str(directory / f"{name}.png")
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def mapped(mesh, tile, projection=None):
    mesh.normal_update()
    layer = mesh.loops.layers.uv.new("UVMap")
    for face in mesh.faces:
        front = abs(face.normal.z) >= abs(face.normal.x)
        for loop in face.loops:
            x, y, z = loop.vert.co
            if projection:
                u, v = projection(x, y, z)
            else:
                u, v = ((x if front else z) + 6.4) / 12.8, y / 9.25
            u, v = max(0, min(1, u)), max(0, min(1, v))
            loop[layer].uv = (.5 * (tile % 2 + .012 + .976 * u), .5 * (tile // 2 + .012 + .976 * v))
    return mesh


def build(m):
    texture = albedo()
    front, rear = -5.32, 5.88
    doorway = [(-2.24, .022), (-2.24, 4.16), (-1.64, 4.80), (1.64, 4.80), (2.24, 4.16), (2.24, .022)]
    outside = [(5.3, .022), (5.3, 6.27), (0, 9.02), (-5.3, 6.27), (-5.3, .022)]
    siding = m.part("House", "Wood", texture=texture, union=False)
    siding.add(mapped(prism(doorway + outside, front, front + .37, axis="Z", split=False), 0))
    siding.add(mapped(prism(outside, rear - .36, rear, axis="Z", split=False), 0))
    for side in (-1, 1):
        siding.add(mapped(box((side * 5.08, 3.24, .26), (.38, 6.42, 10.71), bevel=.04), 0))
        m.collide("House", (side * 5.08, 3.31, .26), (.36, 6.26, 10.68))
        m.collide("House", (side * 3.78, 3.11, front + .18), (3.05, 5.88, .36))
    m.collide("House", (0, 3.1, rear - .18), (10.5, 5.86, .36))
    m.collide("House", (0, 5.45, front + .18), (4.55, 1.28, .36))

    trim = m.part("Trim", "Wood", texture=texture, collide="None", shadow=False, union=False)
    trim_profile = [
        (-2.59,.032), (-2.18,.032), (-2.18,4.14), (-1.58,4.73), (1.58,4.73),
        (2.18,4.14), (2.18,.032), (2.59,.032), (2.59,4.28), (1.77,5.10),
        (-1.77,5.10), (-2.59,4.28),
    ]
    trim.add(mapped(prism(trim_profile, front - .19, front + .08, axis="Z", split=False), 1))
    for x in (-5.14, 5.14):
        for z in (front, rear):
            trim.add(mapped(box((x, 3.21, z), (.27, 6.35, .30), bevel=.045), 1))

    roof = m.part("Roof", "Stone", texture=texture)
    section = [(-5.92,5.86), (0,8.86), (5.92,5.86), (5.92,6.24), (0,9.24), (-5.92,6.24)]
    roof.add(mapped(prism(section, -5.94, 6.23, axis="Z", split=False), 2,
                    lambda x, y, z: ((z + 5.94) / 12.17, abs(x) / 5.92)))
    for side in (-1, 1):
        m.collide_beam("Roof", (side * 5.82,6.03,.14), (0,9.04,.14), 12, .30)

    ground = m.part("Yard", "Dirt", texture=texture)
    ground.add(mapped(box((0, .04, -6.02), (29.46,.08,25.46), bevel=.03), 3,
                      lambda x, y, z: ((x + 14.8) / 29.6, (z + 18.8) / 25.55)))
    ground.cut(box((0,.04,.34), (10.61,.6,11.46)))
    m.collide("Yard", (0,.033,-6.02), (29.4,.065,25.4))
    deck = m.part("Floor", "Wood", texture=texture)
    deck.add(mapped(box((0,.083,.34), (11.10,.433,11.89), bevel=.035), 1,
                    lambda x, y, z: ((x + 5.4) / 10.8, (z + 5.7) / 11.8)))
    m.collide("Floor", (0, .08, .34), (11.02,.42,11.81))

    fence = m.part("Fence", "Wood", texture=texture)
    post_x, z0, z1, gate_x = 14.58, -18.58, 6.58, 6.17
    for x in (-post_x, post_x):
        for z in (z0, -12.3, -6, .3, z1):
            fence.add(mapped(box((x,1.76,z), (.57,3.48,.57), bevel=.075), 1,
                             lambda px, py, pz: ((px - x + .3) / 1.8, py / 3.5)))
    for x, z in [(-gate_x,z0), (gate_x,z0), (-7.3,z1), (0,z1), (7.3,z1)]:
        fence.add(mapped(box((x,1.77,z), (.64,3.5,.64), bevel=.075), 1,
                         lambda px, py, pz: ((px - x + .33) / 1.75, py / 3.55)))
    for y in (.76,1.77,2.79):
        for x in (-post_x, post_x):
            fence.add(mapped(box((x,y,(z0+z1)/2), (.29,.43,z1-z0+.20), bevel=.035), 1,
                             lambda px, py, pz: (.24 + (py-y)*.25, (pz-z0) / (z1-z0))))
        for x0, x1, depth in [(-post_x,post_x,z1), (-post_x,-gate_x,z0), (gate_x,post_x,z0)]:
            fence.add(mapped(box(((x0+x1)/2,y,depth), (x1-x0+.19,.43,.30), bevel=.036), 1,
                             lambda px, py, pz: (.39 + (py-y)*.25, (px-x0)/(x1-x0))))
    for x in (-post_x, post_x):
        m.collide("Fence", (x,1.72,(z0+z1)/2), (.49,3.44,z1-z0+.46))
    for x0, x1, depth in [(-post_x,post_x,z1), (-post_x,-5.90,z0), (5.90,post_x,z0)]:
        m.collide("Fence", ((x0+x1)/2,1.72,depth), (x1-x0,3.44,.50))

    hinge = (-5.61, 0, z0 - .03)
    gate = m.part("Gate", "Wood", texture=texture, motion="Hinge", axis=(0,1,0),
                  pivot=hinge, travel=95)
    gate_z = hinge[2]
    ox = .035
    for x in (-5.36,5.36):
        gate.add(mapped(box((x,1.70,gate_z), (.44,2.95,.32), bevel=.037), 1,
                        lambda px, py, pz: (.12 + (px-x)*.35, py/3.4)))
    for y in (.45,2.89):
        gate.add(mapped(box((0,y,gate_z + ox), (11.05,.42,.28), bevel=.037), 1,
                        lambda px, py, pz: (.27 + (py-y)*.32, (px+5.6)/11.2)))
    for x in (-3.9,-2.34,-.78,.78,2.34,3.9):
        gate.add(mapped(box((x,1.69,gate_z + .035), (.72,2.60,.24)), 1,
                        lambda px, py, pz: (.45 + (px-x)*.24, py/3.1)))
    gate.add(mapped(beam((-5.45,.91,gate_z-.095), (5.45,2.45,gate_z-.095), .20,.34, bevel=.026), 1,
                    lambda px, py, pz: (.61 + (py - (1.68+px*.1413))*.32, (px+5.45)/10.9)))
    for y, side in ((1.02, 1), (2.46, -1)):
        gate.add(mapped(cyl((hinge[0],y,gate_z), .14,.37, axis="Y", seg=12, bevel=.024), 2))
        mount_y = y + side * .309
        fence.add(mapped(box(((-gate_x + hinge[0]) / 2, mount_y, gate_z), (.64,.17,.16), bevel=.018), 2))
        fence.add(mapped(cyl((hinge[0],mount_y,gate_z), .13,.22, axis="Y", seg=12, bevel=.016), 2))
        gate.cut(cyl((hinge[0],mount_y,gate_z), .225,.238, axis="Y", seg=16))
    m.collide("Gate", (0,1.66,gate_z), (11.08,2.92,.38))

    bowl = m.part("Bowl", "Steel", color=(105,110,113), material="Metal", collide="None", shadow=False)
    bowl.add(lathe([(0,.063), (.78,.063), (1.0,.42), (.90,.42), (.69,.20), (0,.20)],
                   center=(4.08,0,-7.19), seg=20))
    m.marker("Door", (0, .298, front - .14))
    m.marker("Nap", (0, .298, 2.35))
    m.marker("GateHinge", hinge)
    m.marker("GateControl", (6.36, 2.02, z0 - .56))
    m.marker("Whistle", (7.48, 2.1, z0 - .36))
