from mathutils import Matrix, Vector
from propkit import prism

GREEN = (30, 140, 86)
SNOW = (246, 247, 248)


def cross(center, size, bar, depth, normal, up=(0, 1, 0)):
    a, b = size / 2, bar / 2
    points = [(-b, a), (b, a), (b, b), (a, b), (a, -b), (b, -b), (b, -a), (-b, -a), (-b, -b), (-a, -b), (-a, b), (-b, b)]
    bm = prism(points, -depth, depth, axis="Z", split=False)
    n = Vector(normal).normalized()
    u = Vector(up)
    u = (u - n * u.dot(n)).normalized()
    bm.transform(Matrix.Translation(Vector(center)) @ Matrix((u.cross(n), u, n)).transposed().to_4x4())
    return bm
