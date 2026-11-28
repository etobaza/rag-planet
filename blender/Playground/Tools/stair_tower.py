from propkit import beam, box


def build(m):
    floor = 48.0
    edge = 10.25
    lane = 5.35
    width = 8.05
    landing_z = 13.08
    frame = m.part("Frame", "SteelDark", color=(66, 73, 80), union=False)
    steps = m.part("Decks", "Plate", color=(124, 133, 141), union=False)
    braces = m.part("Braces", "SteelDark", color=(83, 91, 99), collide="None", union=False)
    # Closed fabricated rail tubes and uprights share a single mesh.
    rails = m.part("Rails", "Steel", color=(101, 110, 117), shadow=False, union=False, qa_allow="islands")
    feet = m.part("Feet", "Concrete", color=(142, 145, 138), union=False)

    for x in (-12.61, 12.61):
        for z in (-14.29, 14.29):
            frame.add(box((x, 24.02, z), (1.10, 47.34, 1.28), bevel=.095))
            feet.add(box((x, .34, z), (2.65, .68, 2.55), bevel=.13))
            m.collide("Frame", (x, 24.02, z), (1.04, 47.34, 1.18))
            m.collide("Feet", (x, .34, z), (2.58, .68, 2.45))

    def deck(y, z):
        steps.add(box((0, y - .22, z), (24.82, .44, 5.66), bevel=.08))
        m.collide("Decks", (0, y - .22, z), (24.72, .44, 5.63))
        for inward in (-1, 1):
            braces.add(box((0, y - .59, z + inward * 1.70), (24.2, .47, .36), bevel=.044))

    def guard(a, b):
        for y in (1.44, 2.96):
            rails.add(beam((a[0], a[1] + y, a[2]), (b[0], b[1] + y, b[2]), .19, .19))
        length = sum((q - p) ** 2 for p, q in zip(a, b)) ** .5
        count = max(1, round(length / 3.1))
        for index in range(count + 1):
            t = (index + .07) / (count + .14)
            x, y, z = (p + (q - p) * t for p, q in zip(a, b))
            rails.add(box((x, y + 1.44, z), (.25, 3.04, .25)))
        if abs(a[1] - b[1]) > 0.1:
            m.collide_beam("Rails", (a[0], a[1] + 1.44, a[2]), (b[0], b[1] + 1.44, b[2]), .16, 1.9)
        else:
            x, z = (a[0] + b[0]) / 2, (a[2] + b[2]) / 2
            m.collide("Rails", (x, a[1] + 1.5, z), (max(.15, abs(a[0] - b[0])), 3, max(.15, abs(a[2] - b[2]))))

    m.marker("Base", (-lane, 0, -13.85), look=(0, 0, 1))
    point = 0

    def waypoint(x, y, z):
        nonlocal point
        point += 1
        m.marker(f"Path{point}", (x, y, z))

    waypoint(-lane, 0, -11.38)
    for index in range(6):
        sign = 1 if index % 2 == 0 else -1
        x = -sign * lane
        start = index * 8.0
        end = (index + 1) * 8.0
        za, zb = -sign * edge, sign * edge
        for step in range(14):
            y = start + (end - start) * (step + 1) / 14
            z = za + (zb - za) * (step + .5) / 14
            steps.add(box((x, y - .14, z), (width, .28, abs(zb - za) / 14 + .012)))

        for side in (-1, 1):
            sx = x + side * (width / 2 + .12)
            braces.add(beam((sx, start - .49, za), (sx, end - .49, zb), .33, .86, bevel=.038))
            guard((sx, start + .05, za + sign * .22), (sx, end + .05, zb - sign * .22))

        m.collide_beam("Decks", (x, start - .19, za), (x, end - .19, zb), width - .06, .39)
        landing = sign * landing_z
        deck(end, landing)
        waypoint(x, end, sign * 12.6)
        if index != 5:
            waypoint(-x, end, sign * 12.6)
            guard((-12.24, end, sign * 15.79), (12.24, end, sign * 15.79))
            for left, right in ((-11.96, -9.59), (-1.13, 1.13), (9.59, 11.96)):
                guard((left, end, sign * 10.38), (right, end, sign * 10.38))
        else:
            for side in (-1, 1):
                guard((side * 12.24, floor, -15.79), (side * 3.33, floor, -15.79))
            guard((-11.96, floor, -10.38), (1.13, floor, -10.38))
            guard((9.59, floor, -10.38), (11.96, floor, -10.38))
        for side in (-1, 1):
            guard((side * 12.18, end, sign * 10.43), (side * 12.18, end, sign * 15.59))

    waypoint(0, floor, -13.64)
    m.marker("Top", (0, floor, -13.64))
    m.marker("Edge1", (0, floor, -15.73), look=(0, 0, -1))
