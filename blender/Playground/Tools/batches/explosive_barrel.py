import math
from pathlib import Path

import bmesh
import bpy
import numpy as np

from propkit import lathe, model


SIDES = 32
BARREL_RADIUS = 1.465
STRIPE_LOW, STRIPE_HIGH = 1.52, 2.49
RED = (176, 43, 35)
YELLOW = (232, 169, 35)
STEEL = (63, 67, 71)
INK = (38, 34, 32)

# The fitted P2 silhouette has rib crests at 23% and 79% of its height.
SHELL = [
    (1.30, 0), (1.419, .024), (1.478, .073), (1.478, .146), (1.402, .198),
    (BARREL_RADIUS, .31), (BARREL_RADIUS, .77), (1.494, .831), (1.522, .885),
    (1.522, .967), (1.489, 1.021), (BARREL_RADIUS, 1.079), (BARREL_RADIUS, STRIPE_LOW),
    (BARREL_RADIUS, STRIPE_HIGH), (BARREL_RADIUS, 3.055), (1.491, 3.112),
    (1.525, 3.17), (1.525, 3.257), (1.493, 3.309), (BARREL_RADIUS, 3.36),
    (BARREL_RADIUS, 3.94), (1.499, 4.001), (1.506, 4.065), (1.463, 4.117),
    (1.372, 4.117), (1.330, 4.06), (1.320, 3.91), (1.225, 3.907), (1.22, 3.75), (0, 3.75),
]


def enamel(point, center, normal):
    if center.y > .20 and normal.x * center.x + normal.z * center.z < -.35:
        yield from STEEL
        return
    angle = math.atan2(point.z, point.x)
    stripe = STRIPE_LOW < center.y < STRIPE_HIGH
    base = YELLOW if stripe else RED
    wear = max(0.0, min(1.0, 1.0 - min(point.y, 4.117-point.y) * 3.8))
    variation = 1.0 + .022 * math.sin(3*angle + point.y*.8) + .015 * math.cos(7*angle)
    for channel, worn in zip(base, (104, 76, 67)):
        blend = .36 * wear + .11 * wear * math.sin(9*angle)
        yield (channel * (1-blend) + worn*blend) * variation


def profile_v():
    lengths = [0.0]
    for (r0,y0),(r1,y1) in zip(SHELL,SHELL[1:]):
        lengths.append(lengths[-1] + math.hypot(r1-r0,y1-y0))
    return [.04+.64*distance/lengths[-1] for distance in lengths]


def barrel_uv(mesh):
    layer = mesh.loops.layers.uv.new("UVMap")
    stations = {(round(r,4),round(y,4)): v for (r,y),v in zip(SHELL,profile_v())}
    for face in mesh.faces:
        height = face.calc_center_median().y
        if all(abs(loop.vert.co.y - height) < 1e-5 for loop in face.loops):
            center = .23 if height < .01 else .67
            for loop in face.loops:
                co = loop.vert.co
                loop[layer].uv = (center + co.x*.096, .84 + co.z*.096)
        else:
            uvs = [(math.atan2(loop.vert.co.z, loop.vert.co.x)/math.tau) % 1.0 for loop in face.loops]
            crossing = max(uvs)-min(uvs) > .5
            for loop, u in zip(face.loops, uvs):
                if u > .99999:
                    u = 1.0 if crossing else 0.0
                elif crossing and u < .5:
                    u += 1.0
                co = loop.vert.co
                station = (round(math.hypot(co.x,co.z),4), round(co.y,4))
                loop[layer].uv = (.025+.95*min(u,1.0),stations[station])
    return mesh


def lid():
    return lathe([(1.319,3.911), (1.321,3.968), (1.289,4.007),
                  (1.168,4.009), (1.105,3.959), (0,3.959)], seg=SIDES)


def plug():
    return lathe([(.221,3.948), (.221,3.985), (.192,4.009), (.183,4.081),
                  (.154,4.108), (0,4.108)], (.63,0,-.24), seg=12)


def lid_uv(mesh):
    layer = mesh.loops.layers.uv.new("UVMap")
    for face in mesh.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[layer].uv = (.907 + co.x*.053, .85 + co.z*.08)
    return mesh


def barrel_albedo():
    name = "ExplosiveBarrelAlbedo"
    existing = bpy.data.images.get(name)
    if existing:
        return existing
    output = Path(__file__).resolve().parents[4] / "assets" / "images" / "Playground" / (name+".png")
    output.parent.mkdir(parents=True, exist_ok=True)
    size = 1024
    pixels = (np.arange(size, dtype=np.float32)+.5)/size
    turn = (pixels[None,:]-.025)/.95
    x = (turn % .5-.25)*math.tau*BARREL_RADIUS
    height = np.interp(pixels[:,None],profile_v(),[y for _,y in SHELL])
    outer = [(-.414,1.703),(.414,1.703),(.455,1.759),(.041,2.367),
             (-.041,2.367),(-.455,1.759)]
    inner = [(-.267,1.792),(.267,1.792),(.303,1.820),(.026,2.239),
             (-.026,2.239),(-.303,1.820)]
    stem = [(-.031,1.934),(.031,1.934),(.051,2.128),(.022,2.16),
            (-.022,2.16),(-.051,2.128)]

    def mask(points):
        edges = [((b[0]-a[0])*(height-a[1])-(b[1]-a[1])*(x-a[0]))
                 / math.hypot(b[0]-a[0],b[1]-a[1]) for a,b in zip(points,points[1:]+points[:1])]
        return np.clip(.5 + np.minimum.reduce(edges)*112,0,1)

    paint = np.where(((height >= STRIPE_LOW) & (height <= STRIPE_HIGH))[...,None], YELLOW, RED)
    wear = np.clip(1-np.minimum(height,4.117-height)*3.8,0,1)
    angle = turn*math.tau
    factor = 1+.022*np.sin(3*angle+height*.8)+.015*np.cos(7*angle)
    creases = sum(np.exp(-((height - seam) / width) ** 2) for seam, width in
                  ((.20,.06),(.78,.08),(1.08,.08),(3.06,.08),(3.36,.08),(3.93,.06)))
    factor *= .95 + .11 * np.clip(height / 4.117, 0, 1) - .12 * np.minimum(creases, 1)
    blend = wear*(.29+.08*np.sin(9*angle))
    paint = (paint*(1-blend[...,None])+np.array((103,49,43))*blend[...,None])*factor[...,None]
    dot = np.clip(.5+(.045-np.hypot(x,height-1.859))*112,0,1)
    warning = np.maximum(mask(outer)*(1-mask(inner)),np.maximum(mask(stem),dot))
    rgb = paint*(1-warning[...,None])+np.array(INK)*warning[...,None]
    rgb[pixels > .70,:,:] = (132,38,33)
    lid_region = (pixels[:,None] > .722) & (pixels[None,:] > .827)
    lid_radius = np.hypot((pixels[None,:] - .907) / .053, (pixels[:,None] - .85) / .08)
    lid_shade = 1.10 - .22 * np.clip(lid_radius / 1.32, 0, 1) ** 3
    rgb[lid_region] = np.array(STEEL) * lid_shade[lid_region, None]
    rgba = np.ones((size,size,4),dtype=np.float32)
    rgba[:,:,:3] = np.clip(rgb,0,255)/255
    image = bpy.data.images.new(name,width=size,height=size,alpha=False)
    image.colorspace_settings.name = "sRGB"
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(output)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def fragment(start, bend, bottom, top):
    mesh = bmesh.new()
    layers = []
    for inner in (False,True):
        grid = []
        for index in range(9):
            t = index/8
            angle = start + t*1.315
            jag = (.00,.12,-.08,.16,-.11,.02,-.09,.17,-.03)[index]
            flare = .092 * abs(2*t-1)**2
            heights = (bottom + jag, STRIPE_LOW, STRIPE_HIGH, top + jag*.91)
            row = []
            for station,y in enumerate(heights):
                radius = BARREL_RADIUS + flare + bend*(t-.5)*.11 + (.10 if station == 3 else 0)
                if inner:
                    radius -= .087
                row.append(mesh.verts.new((radius*math.cos(angle),y,radius*math.sin(angle))))
            grid.append(row)
        for a,b in zip(grid,grid[1:]):
            for i in range(3):
                mesh.faces.new((a[i],a[i+1],b[i+1],b[i]))
        layers.append(grid)
    def border(grid):
        return grid[0]+[row[-1] for row in grid[1:]]+grid[-1][-2::-1]+[row[0] for row in grid[-2:0:-1]]
    a,b = map(border,layers)
    for i in range(len(a)):
        j = (i+1) % len(a)
        mesh.faces.new((a[i],a[j],b[j],b[i]))
    bmesh.ops.recalc_face_normals(mesh,faces=mesh.faces[:])
    return mesh


@model
def ExplosiveBarrel(m):
    mesh = lathe(SHELL, seg=SIDES)
    mesh.normal_update()
    m.part("Drum","Red",texture=barrel_albedo()).add(barrel_uv(mesh))
    m.part("Lid","SteelDark",texture=barrel_albedo(),material="SmoothPlastic",collide="None",shadow=False,
           union=False).add(lid_uv(lid()),lid_uv(plug()))
    m.collide("Drum",(0,2,0),(2.8,4,2.8))
    m.marker("Top",(0,4.14,0),look=(0,1,0),up=(0,0,-1))


@model
def ExplosiveBarrelFragments(m):
    for index,(bottom,top) in enumerate(((.24,3.62),(.46,3.22),(.60,3.90),(.10,3.41))):
        name = f"Shell{index+1}"
        m.part(name,"Red",collide="Mesh",shadow=False,paint=enamel).add(
            fragment(index*math.pi/2+.12,(-1)**index,bottom,top))
    m.part("Lid","SteelDark",texture=barrel_albedo(),material="SmoothPlastic",collide="Mesh",shadow=False,
           union=False).add(lid_uv(lid()),lid_uv(plug()))
