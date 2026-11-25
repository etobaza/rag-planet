import math

from kit import lathe, prism, tube


def grip(top=0.06, bottom=-0.44, front=-0.12, back=0.1, rake=0.1, depth=0.19, at_y=0.0):
    outline = [(front + at_y, top), (back + at_y, top), (back + rake + at_y, bottom), (front + rake - 0.02 + at_y, bottom - 0.02)]
    return prism(outline, depth, bevel=0.03, segments=2)


def trigger(y=-0.2, z=0.04):
    return prism([(y, z + 0.04), (y + 0.01, z - 0.03), (y - 0.03, z - 0.1), (y - 0.06, z - 0.09), (y - 0.035, z - 0.03), (y - 0.04, z + 0.04)], 0.05)


def barrel(profile, z=0.3, start=0.0, seg=12):
    return lathe([(r, h) for r, h in profile], at=(0, -start, z), axis=(0, -1, 0), seg=seg)


def helix(radius, start, end, turns, wire, z=0.0, seg=6, steps_per_turn=10):
    count = max(2, int(turns * steps_per_turn))
    points = []
    for i in range(count + 1):
        t = i / count
        angle = 2 * math.pi * turns * t
        points.append((radius * math.cos(angle), start + (end - start) * t, z + radius * math.sin(angle)))
    return tube(points, wire, seg=seg)
