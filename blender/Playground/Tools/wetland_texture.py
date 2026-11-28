import os
import struct
import zlib
from pathlib import Path

import bpy
import numpy as np
from stunt_albedo import chunk


def wetland_texture():
    name = "WetlandAlbedo"
    cache = bpy.data.images.get(name)
    if cache:
        return cache
    size = 512
    x,z = np.meshgrid(np.linspace(-1,1,size),np.linspace(-1,1,size))
    noise = np.random.default_rng(1991).normal(0,1,(size,size))
    phase = np.arctan2(z,x)
    ring = np.hypot(x,z)
    fringe = np.clip((ring-.79+.05*np.sin(7*phase))*5.6,0,1)
    fern = .5+.5*np.sin(9*x+9*z+2*np.sin(z*11))
    fleck = 3*noise + 2*np.cos(x*99+z*82)+ 3*np.sin(z*58+x*82)
    mottling = 8*np.sin(x*22+z*13)+7*np.sin(x*15-z*22 + np.sin(z*39)*.7) + fleck
    bank = np.stack((109-33*fringe+14*fern+mottling,
                     79+5*fringe+15*fern+.82*mottling,
                     48-3*fringe+8*fern+.64*mottling),axis=-1)
    seamless = np.clip((np.maximum(abs(x),abs(z))-.89)*10.5,0,1)[...,None]
    bank = bank*(1-seamless) + np.array((91,116,73))*seamless
    stratum = np.sin(34*z+np.sin(8*x)*2+1.22*np.sin(x*18+z*4.5))
    shale = (4*noise + 8*stratum + 9*np.sin(42*z+5*np.cos(4*x))*stratum**2
             + 12*np.cos(x*11+z*6 + 2.3*np.sin(x*6)))
    deposits = 20*np.clip((.53*np.sin(x*21+z*14)+.49*np.cos(x*15-z*25))*1.35-.38,0,1)
    rock = np.stack((102+shale+deposits*.91,
                     97+.96*shale+deposits*.73,
                     91+.92*shale-deposits*.58),axis=-1)
    pixels = np.concatenate((bank,rock),axis=1).clip(0,255).astype(np.uint8)
    scanlines = b"".join(b"\0"+row.tobytes() for row in pixels)
    header = struct.pack(">2I5B",size*2,size,8,2,0,0,0)
    file = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",header) + chunk(b"IDAT",zlib.compress(scanlines)) + chunk(b"IEND",b"")
    path = Path(__file__).resolve().parents[3]/"assets"/"images"/"Playground"/f"{name}.png"
    if not path.exists() or path.read_bytes()!=file:
        temporary = path.with_name(f".{name}.{os.getpid()}.tmp")
        temporary.write_bytes(file)
        temporary.replace(path)
    image = bpy.data.images.load(str(path))
    image.name = name
    image.pack()
    return image


def ground_uv(mesh):
    uv=mesh.loops.layers.uv.new("Albedo")
    for face in mesh.faces:
        for loop in face.loops:
            x,y,z=loop.vert.co
            loop[uv].uv=(.253+.224*x/34.5,.5-.455*z/29.7+.008*y)
    return mesh
