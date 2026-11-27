import argparse
import math
import sys

import bpy
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree


def geometry(name, depsgraph):
    obj = bpy.data.objects.get(name)
    if obj is None or obj.type != "MESH":
        raise ValueError(f"Expected a mesh named {name}")
    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    try:
        mesh.calc_loop_triangles()
        vertices = [evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]
        triangles = [tuple(triangle.vertices) for triangle in mesh.loop_triangles]
        if not triangles:
            raise ValueError(f"Mesh {name} has no faces")
        return vertices, triangles
    finally:
        evaluated.to_mesh_clear()


def main():
    parser = argparse.ArgumentParser(description="Check mesh intersections throughout a Blender motion sweep")
    parser.add_argument("--moving", required=True)
    parser.add_argument("--fixed", nargs="+", required=True)
    parser.add_argument("--axis", type=float, nargs=3, required=True, help="Axis in Blender world coordinates")
    parser.add_argument("--pivot", type=float, nargs=3, help="World pivot for rotation. Omit for a slide.")
    parser.add_argument("--range", type=float, nargs=2, required=True, help="Start and end in studs or degrees")
    parser.add_argument("--step", type=float, required=True, help="Maximum interval between samples")
    parser.add_argument("--extra-travel", type=float, default=0, help="Extend both ends by this amount")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    start, end = args.range
    axis = Vector(args.axis)
    if not axis.length or args.step <= 0 or args.extra_travel < 0 or start > end:
        parser.error("Use a nonzero axis, a positive step, and an ordered range with nonnegative extra travel")
    if args.moving in args.fixed:
        parser.error("The moving mesh must differ from the fixed meshes")
    axis.normalize()
    pivot = Vector(args.pivot) if args.pivot else None
    start -= args.extra_travel
    end += args.extra_travel
    intervals = max(1, math.ceil((end - start) / args.step))
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vertices, triangles = geometry(args.moving, depsgraph)
    fixed = {
        name: BVHTree.FromPolygons(*geometry(name, depsgraph), all_triangles=True)
        for name in args.fixed
    }
    unit = "degrees" if pivot is not None else "studs"
    for index in range(intervals + 1):
        travel = start + (end - start) * index / intervals
        if pivot is not None:
            rotation = Quaternion(axis, math.radians(travel))
            posed = [pivot + rotation @ (vertex - pivot) for vertex in vertices]
        else:
            offset = axis * travel
            posed = [vertex + offset for vertex in vertices]
        moving = BVHTree.FromPolygons(posed, triangles, all_triangles=True)
        for name, tree in fixed.items():
            if moving.overlap(tree):
                print(f"[defect] {args.moving} intersects {name} at {travel:.4f} {unit}", file=sys.stderr)
                raise SystemExit(1)
    print(f"[qa] {args.moving}: {intervals + 1} clear poses from {start:g} to {end:g} {unit}")


main()
