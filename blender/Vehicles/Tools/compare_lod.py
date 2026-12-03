import math
import os
import sys
from types import SimpleNamespace

import bpy
from mathutils import Matrix, Vector

TOOLS = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
sys.path.insert(0, TOOLS)

from review_vehicles import ANGLES, FIT, paint  # noqa: E402

VIEWS = (("Hero", 1.0), ("Rear", 1.0), ("Side", 1.0), ("Hero", 0.3))
GLASS = (196 / 255, 222 / 255, 238 / 255, 0.55)
FRAMES = {"Car": (11.5, 3.2), "Bicycle": (4.6, 3.3), "Scooter": (4.6, 3.2)}


def glazing():
    material = bpy.data.materials.new("Game Glazing")
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*[c**2.2 for c in GLASS[:3]], 1)
    shader.inputs["Alpha"].default_value = GLASS[3]
    shader.inputs["Roughness"].default_value = 0.3
    material.surface_render_method = "BLENDED"
    return material


def full(kind, glass):
    scene = bpy.data.scenes[f"{kind} Assembly"]
    bpy.context.window.scene = scene
    scene.frame_set(1)
    bpy.context.view_layer.update()
    shown = []
    for obj in scene.objects:
        if obj.type != "MESH" or not obj.name.startswith(kind + "Preview_"):
            continue
        mesh = obj.data
        if obj.name.endswith("Glass"):
            mesh = mesh.copy()
            mesh.materials.clear()
            mesh.materials.append(glass)
        shown.append((mesh, obj.matrix_world.copy()))
    return shown


def light(kind, color):
    shown = []
    for obj in list(bpy.data.scenes["Export"].collection.children[kind + "Lod"].all_objects):
        mesh = obj.data.copy()
        if obj.name.endswith("_Body"):
            paint(SimpleNamespace(data=mesh), color)
        shown.append((mesh, obj.matrix_world.copy()))
    return shown


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    kind, path = arguments[0], os.path.abspath(arguments[1])
    columns = (full(kind, glazing()), light(kind, FIT[kind]["color"]))
    view = bpy.data.scenes.new("Lod Compare")
    bpy.context.window.scene = view
    radius, middle = FRAMES[kind]
    for row, (angle, scale) in enumerate(VIEWS):
        look = Vector(ANGLES[angle]).to_track_quat("Z", "Y").to_matrix().to_4x4().inverted()
        orient = Matrix.Rotation(math.pi / 2, 4, "X") @ look
        for column, shown in enumerate(columns):
            at = Matrix.Translation(((column - 0.5) * 2.2, 0, (1.5 - row) * 1.5))
            place = at @ orient @ Matrix.Scale(scale / radius, 4) @ Matrix.Translation((0, 0, -middle))
            for mesh, world in shown:
                copy = bpy.data.objects.new("_compare", mesh)
                view.collection.objects.link(copy)
                copy.matrix_world = place @ world
    camera_data = bpy.data.cameras.new("Compare")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 6.0
    camera = bpy.data.objects.new("Compare", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -20, 0)
    view.collection.objects.link(camera)
    view.camera = camera
    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 3.0
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(58), 0, math.radians(18))
    view.collection.objects.link(sun)
    view.world = bpy.data.worlds.new("Compare Sky")
    view.world.use_nodes = True
    background = view.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (0.42, 0.46, 0.52, 1)
    background.inputs["Strength"].default_value = 1.0
    view.render.engine = "BLENDER_EEVEE"
    view.render.resolution_x = 1600
    view.render.resolution_y = 2200
    view.render.resolution_percentage = 100
    view.render.filepath = path
    view.view_settings.view_transform = "Standard"
    bpy.ops.render.render(write_still=True, scene=view.name)
    print(f"[compare] {path}", flush=True)


main()
