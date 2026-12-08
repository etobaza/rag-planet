from lawkit import Model, clip
from propkit import beam, box, cyl, prism

STEEL = (118, 122, 130)
PLANK = (236, 238, 240)
STRIPE = (40, 80, 190)
BASE = (38, 39, 43)
SPIKE = (206, 210, 216)


def placed(name, extent):
    m = Model(name, "prop", extent)
    m.wear = "Ground"
    m.paint = (255, 255, 255)
    m.mark("Mount", "None")
    m.mark("Offset", [0, 0, 0])
    return m


def Barrier():
    m = placed("Barrier", 8.0)
    barrier = m.mesh()
    for x in (-3.3, 3.3):
        for side in (-1, 1):
            barrier.add(STEEL, beam((x, 0.04, side * 0.874), (x, 3.3, side * 0.1), 0.3, 0.24), box((x, 0.06, side * 0.9), (0.5, 0.12, 0.36), split=False))
        barrier.add(STEEL, box((x, 3.42, 0), (0.4, 0.36, 0.5), bevel=0.05, split=False), box((x, 1.3, 0), (0.2, 0.18, 1.1), split=False), box((x, 3.0, 0), (0.36, 0.5, 0.4), split=False))
    barrier.add(PLANK, box((0, 2.95, 0), (8.0, 0.9, 0.16)))
    for index in range(7):
        x = -4.5 + 1.3 * index
        outline = clip([(x, 2.53), (x + 0.6, 2.53), (x + 0.98, 3.37), (x + 0.38, 3.37)], -3.97, 3.97)
        if len(outline) >= 3:
            barrier.add(STRIPE, prism(outline, -0.11, 0.11, axis="Z", split=False))
    return m


def SpikeStrip():
    m = placed("SpikeStrip", 10.0)
    strip = m.mesh()
    strip.add(BASE, [box((x, 0.05, 0), (1.9, 0.1, 1.0), split=False) for x in (-4.05, -2.025, 0, 2.025, 4.05)])
    strip.add(BASE, box((0, 0.08, 0), (9.6, 0.16, 0.22)))
    for index in range(24):
        x = -4.6 + 0.4 * index
        z = 0.27 if index % 2 else -0.27
        strip.add(SPIKE, cyl((x, 0.225, z), 0.09, 0.32, seg=5, radius2=0.012))
    return m


MODELS = {"Barrier": Barrier, "SpikeStrip": SpikeStrip}
