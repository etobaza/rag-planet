import math

from mathutils import Vector
from mathutils.bvhtree import BVHTree

from emblem import GREEN, SNOW, cross
from gear import ARMS, GRIP, held
from headgear import lining, worn
from lawkit import HEAD_AXIS, dummy_origin, dummy_tree, head_curve, loft, mirrored, oriented, ribbon, rrect, spin, surface, wrap
from propkit import TO_BLENDER, box, cyl, sphere, sweep

CAP = (28, 104, 70)
SCRUB = (84, 150, 196)
HIVIS = (206, 232, 46)
SILVER = (196, 202, 208)
TUBE = (38, 42, 48)
CHROME = (190, 196, 202)
BAG = (34, 122, 80)
POCKET = (26, 92, 62)
ZIP = (30, 32, 36)


def plated(angle):
    return angle <= 62 or 118 <= angle <= 242 or angle >= 298


def badge(spec, center, normal, size):
    n = Vector(normal).normalized()
    spec.add(SNOW, cyl(Vector(center) - n * 0.005, 0.72 * size, 0.06, axis=n[:], seg=16))
    spec.add(GREEN, cross(Vector(center) + n * 0.03, size, 0.34 * size, 0.025, n))


def outside(bm):
    copy = bm.copy()
    copy.transform(TO_BLENDER)
    tree = BVHTree.FromBMesh(copy)
    copy.free()
    return tree


def patch(spec, shell, x, y, half, facing):
    points = [Vector((x + dx, y + dy, facing * surface(shell, (x + dx, y + dy, 0), (0, 0, facing)))) for dx in (-half, 0, half) for dy in (-half, 0, half)]
    n = (points[8] - points[0]).cross(points[2] - points[6]).normalized()
    n = n if n.z * facing > 0 else -n
    heights = [(point - points[4]).dot(n) for point in points]
    back, front = min(heights) - 0.02, max(heights) + 0.03
    spec.add(SNOW, oriented(points[4] + n * ((back + front) / 2), (2 * half, 2 * half, front - back), n))
    spec.add(GREEN, cross(points[4] + n * (front + 0.01), 1.6 * half, 0.55 * half, 0.025, n))


def MedicCap():
    m = worn("MedicCap", (255, 255, 255))
    cap = m.mesh()
    cap.add(CAP, spin(head_curve(0.1, 0.22, coarse=True) + lining(0.22, True)))
    rings = []
    for a in range(-70, 71, 10):
        reach = 0.52 * math.cos(math.radians(a * 90 / 78)) ** 0.8
        ring = []
        for top in (True, False):
            for t in (0, 0.5, 1) if top else (1, 0.5, 0):
                r = 0.68 + t * reach
                y = 0.3 + (0.025 if top else -0.025) - 0.065 * (r - 0.68) / 0.52
                ring.append((HEAD_AXIS[0] + r * math.sin(math.radians(a)), y, HEAD_AXIS[2] - r * math.cos(math.radians(a))))
        rings.append(ring)
    cap.add(CAP, loft(rings))
    badge(cap, (0, 0.5, HEAD_AXIS[2] - 0.628), (0, 0.44, -0.898), 0.26)
    return m


def ScrubCap():
    m = worn("ScrubCap", (255, 255, 255))
    m.figure = ["Head", "UpperTorso"]
    m.near += [("UpperTorso", 0.02, None)]
    cap = m.mesh()
    cap.add(SCRUB, spin(head_curve(0.075, -0.3, coarse=True) + lining(-0.3, True)))
    tilt = math.radians(19.6)
    normal = (0, math.cos(tilt), math.sin(tilt))
    cap.cut(box((0, 0.05 - normal[1], -normal[2]), (3, 2, 3), rot=(19.6, 0, 0), split=False), color=SCRUB)
    cap.add(SCRUB, box((0, -0.1, 0.74), (0.24, 0.16, 0.14), bevel=0.04, split=False))
    cap.add(SCRUB, [box((side * 0.07, -0.34, 0.715), (0.09, 0.36, 0.05), rot=(-8, 0, side * 10), split=False) for side in (-1, 1)])
    return m


def MedicVest():
    m = held("MedicVest", "UpperTorso", (255, 255, 255), 3.0, 4.0, [0, 0, 0])
    m.near = [("UpperTorso", 0.02, 0.05), ("LowerTorso", 0.02, None), ("Head", 0.02, None)] + [(arm, 0.02, None) for arm in ARMS]
    m.figure = ["UpperTorso", "LowerTorso", "Head"] + ARMS
    body = dummy_tree(["UpperTorso", "LowerTorso"])[0]
    angles = [0, 21, 42, 62, 90, 118, 138, 159, 180, 201, 222, 242, 270, 298, 318, 339]
    levels = [-0.84, -0.56, -0.28, 0.1, 0.48, 0.84]
    vest = m.mesh()
    carrier = wrap(body, levels, angles, 0.045, 0.12, keep=lambda i, j: i < 2 or (plated(angles[j]) and plated(angles[(j + 1) % len(angles)])), floor=0.032)
    shell = outside(carrier)
    vest.add(HIVIS, carrier)
    vest.add(SILVER, wrap(shell, [-0.62, -0.46], angles, -0.028, 0.035))
    for span in ([-58, -42, -21, 0, 21, 42, 58], [122, 138, 159, 180, 201, 222, 238]):
        vest.add(SILVER, wrap(shell, [0.02, 0.18], span, -0.028, 0.035))
    for side in (-1, 1):
        inner = [0.08, 0.06, 0.045, 0.045, 0.045, 0.06, 0.08]
        vest.add(HIVIS, ribbon(body, side * 0.7, 0.09, (0.55, 0), [16, 38, 62, 90, 118, 142, 164], inner, 0.15, floor=0.032))
    patch(vest, shell, 0, 0.5, 0.22, 1)
    patch(vest, shell, -0.4, 0.5, 0.14, -1)
    return m


def Stethoscope():
    m = held("Stethoscope", "UpperTorso", (255, 255, 255), 2.0, 6.0, [0, 0, 0])
    m.near = [("UpperTorso", 0.02, 0.07), ("Head", 0.02, None)]
    m.figure = ["UpperTorso", "Head"]
    body = dummy_tree(["UpperTorso"])[0]
    radius, clear = 0.045, 0.045

    def around(x, angle):
        ray = (0, math.sin(math.radians(angle)), -math.cos(math.radians(angle)))
        reach = surface(body, (x, 0.55, 0), ray) + clear + radius
        return (x, 0.55 + ray[1] * reach, ray[2] * reach)

    def front(x, y, lift=0.0, spread=0.0):
        reach = max(surface(body, (x + dx, y + dy, 0), (0, 0, -1)) for dx in (-spread, 0, spread) for dy in (-spread, 0, spread))
        return (x, y, -reach - clear - lift)

    half = [(0.34, -35), (0.38, -12), (0.44, 12), (0.52, 38), (0.6, 64), (0.64, 90), (0.62, 116), (0.55, 136), (0.42, 150), (0.22, 158)]
    path = [around(-x, a) for x, a in half] + [around(0, 160)] + [around(x, a) for x, a in reversed(half)]
    chest = front(0.3, -0.02, 0.035, 0.14)
    scope = m.mesh()
    scope.add(TUBE, sweep(path + [front(0.31, 0.1, radius)], radius, sides=6))
    scope.add(CHROME, cyl(chest, 0.14, 0.07, axis="Z", seg=14))
    scope.add(TUBE, cyl((chest[0], chest[1], chest[2] - 0.045), 0.1, 0.03, axis="Z", seg=14))
    root = Vector(path[0]) + (Vector(path[1]) - Vector(path[0])).normalized() * 0.01
    for side in (-1, 1):
        tip = front(-0.34 + side * 0.13, -0.32, 0.04, 0.05)
        scope.add(CHROME, sweep([root + Vector((side * 0.012, 0, 0)), front(-0.34 + side * 0.07, 0.0, 0.025, 0.03), tip], 0.025, sides=5))
        scope.add(TUBE, sphere(tip, 0.045, subdiv=1))
    return m


def MedicBag():
    m = held("MedicBag", "RightHand", (255, 255, 255), 2.4, 4.0, list(GRIP))
    m.origin = dummy_origin("RightGrip")
    m.near = [("RightLowerArm", 0.02, None), ("LowerTorso", 0.02, None)]
    m.figure = ["RightLowerArm", "LowerTorso", "UpperTorso"]
    m.mark("Grip", [0, 0, 0])
    bag = m.mesh()
    stations = [(-0.95, 0.92), (-0.88, 1.0), (0.88, 1.0), (0.95, 0.92)]
    bag.add(BAG, loft([[(x * scale, -1.0 + y * scale, z) for x, y in rrect(0.42, 0.4, 0.12)] for z, scale in stations]))
    for z in (-1, 1):
        bag.add(POCKET, loft([[(x, -1.06 + y, z * depth) for x, y in rrect(0.3, 0.26, 0.08)] for depth in (0.9, 1.1)]))
    for z in (-0.62, 0.62):
        bag.add(SILVER, loft([[(x, -1.0 + y, z + offset) for x, y in rrect(0.45, 0.43, 0.14)] for offset in (-0.05, 0.05)]))
    bag.add(ZIP, box((0, -0.6, 0), (0.12, 0.06, 1.06), split=False))
    for side in (-1, 1):
        bag.add(SNOW, box((side * 0.43, -1.0, 0), (0.08, 0.44, 0.6), split=False))
        bag.add(GREEN, cross((side * 0.485, -1.0, 0), 0.34, 0.12, 0.025, (side, 0, 0)))
    handle = [(0.3, -0.62, -0.4), (0.2, -0.3, -0.38), (0.05, 0, -0.2), (0.05, 0, 0.2), (0.2, -0.3, 0.38), (0.3, -0.62, 0.4)]
    bag.add(ZIP, mirrored(sweep(handle, 0.045, sides=6)), cyl((0, 0, 0), 0.11, 0.46, axis="Z", seg=8))
    return m


MODELS = {
    "MedicCap": MedicCap,
    "ScrubCap": ScrubCap,
    "MedicVest": MedicVest,
    "Stethoscope": Stethoscope,
    "MedicBag": MedicBag,
}
