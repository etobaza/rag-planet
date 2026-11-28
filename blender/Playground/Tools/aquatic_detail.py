import os
import struct
import zlib
from pathlib import Path

import bmesh
import bpy
import numpy as np
from propkit import grid
from stunt_albedo import chunk


def tiled_water_detail():
    name = "PoolTileAlbedo"
    cached = bpy.data.images.get(name)
    if cached:
        return cached
    size = 512
    coords = np.linspace(0, 1, size)
    u,v = np.meshgrid(coords,coords)
    x,z = u*56-28,v*80-40
    rng = np.random.default_rng(5622)
    grain = rng.normal(0,1,(size,size))

    lane = np.minimum.reduce([abs(x-a) for a in (-19.60,-9.80,0.,9.80,19.60)])
    paint = np.clip((.48-lane)*20+.5,0,1) * (abs(z)<34.75)
    end_line = np.clip((.42-abs(abs(z)-34.35))*17+.5,0,1) * (lane<1.66)
    paint = np.maximum(paint,end_line)
    grout = np.minimum(abs((x+28)%2-1),abs((z+40)%2-1))
    grout = (1-np.clip(grout*28,0,1)) * 9.5
    irregular = 2*np.sin(x*1.15+z*1.2)+2*np.sin(x*1.65-z*.53)+grain*1.25
    tile = np.stack((103+irregular-grout-58*paint,
                     162+irregular-grout-60*paint,
                     174+irregular-grout-34*paint),axis=-1)

    across, down = u*45, v*17
    wall_joint = np.minimum(abs((across+.5)%1-.5),abs((down+.5)%1-.5))
    wall_mortar = (1-np.clip(wall_joint*29,0,1))*15
    pool_trim = np.clip((.022-abs(v-.050))*65,0,1)
    blue_fade = 31*(1-v**.63)
    variation = 4*np.sin(across*3.03+down*3.05)+2*np.sin(down*5.01)+grain*.8
    wall = np.stack((59+blue_fade+variation-wall_mortar-27*pool_trim,
                     102+1.28*blue_fade+variation-wall_mortar-37*pool_trim,
                     124+1.35*blue_fade+variation-wall_mortar-27*pool_trim),axis=-1)
    pixels = np.concatenate((tile,wall),axis=1).clip(0,255).astype(np.uint8)
    scanlines = b"".join(b"\0"+row.tobytes() for row in pixels)
    header = struct.pack(">2I5B",size*2,size,8,2,0,0,0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",header) + chunk(b"IDAT",zlib.compress(scanlines)) + chunk(b"IEND",b"")
    path = Path(__file__).resolve().parents[3]/"assets"/"images"/"Playground"/f"{name}.png"
    if not path.exists() or path.read_bytes()!=png:
        temporary = path.with_name(f".{name}.{os.getpid()}.tmp")
        temporary.write_bytes(png)
        temporary.replace(path)
    image = bpy.data.images.load(str(path))
    image.name = name
    image.pack()
    return image


def liner_mesh():
    profile = [(27.76,39.76,-26.),(27.95,39.95,-25.86),(28.,40.,-25.68),
               (28.,40.,0.),(30.05,42.05,0.),(30.05,42.05,-26.50)]
    mesh = bmesh.new()
    rings = [[mesh.verts.new((x*a,y,z*b)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
             for x,z,y in profile]
    mesh.faces.new(rings[0])
    mesh.faces.new(rings[-1])
    for a,b in zip(rings,rings[1:]):
        for i in range(4):
            j=(i+1)%4
            mesh.faces.new((a[i],a[j],b[j],b[i]))
    bmesh.ops.recalc_face_normals(mesh,faces=list(mesh.faces))
    grid(mesh)
    mesh.normal_update()
    uv = mesh.loops.layers.uv.new("Albedo")

    for face in mesh.faces:
        for item in face.loops:
            x,y,z=item.vert.co
            floor = face.normal.y>.45 and face.calc_center_median().y<-25.64
            if floor:
                u=.5+x/56
                v=.5-z/80
                item[uv].uv=((.008+.984*u)*.5,.008+.984*v)
            else:
                along = z/80 if abs(face.normal.x)>.5 else x/56
                u=.5+max(-.494,min(.494,along))
                v=1+max(-26,min(0,y))/26
                item[uv].uv=(.5+(.008+.984*u)*.5,.008+.984*v)
    return mesh
