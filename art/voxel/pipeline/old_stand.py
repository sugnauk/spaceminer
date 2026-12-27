"""The loggers of the Old Stand, the wood on Terra where a Stiltwalker lives
(godot/src/planets/giants/old_stand.gd): what they work with, most of it once
the wood is safe. Units are the game's own 1.5.

    python3 old_stand.py [name ...]     then import in Godot

  crawler       their logging crawler, whole (giant_stilt.py has the other one)
  saw_0 .. 2    the open saw shed, a step apart
  road_0 .. 1   a length of log road, along x
  lamp          a lantern on a post beside it
  wall_0 .. 2   great dead trunks fallen across each other, along x: the wall
                round the clearing
  gate          two of them leaning together over the only way in
  gate_x        the same once the loggers have opened it
  keepout       what the loggers put in front of it
"""
import math
import sys

import numpy as np

from finer import noise3
from giant_ray import Fine
import giant_stilt as S
import outpost_second


def crawler():
    m = S.wreck(whole=True)
    m.book = "stilt"
    return m


def road(k):
    """Trunks laid side by side in the mud, none of them quite straight."""
    m = Fine(46, 56, 10, 0.75)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 60 + k)
    rng = np.random.default_rng(31 + k)
    m.fill(np.broadcast_to((np.abs(Y) < 23 + 5 * (n - 0.5)) & (Z < 1.2), m.g.shape), "ter_dirt2")
    x = -20.5
    while x < 21:
        r, off, bend = rng.uniform(1.9, 2.5), rng.uniform(-1.6, 1.6), rng.uniform(-0.02, 0.02)
        lg = np.broadcast_to((np.hypot(X - x - bend * Y, (Z - 1.4) * 1.1) < r) & (np.abs(Y - off) < 20.5), m.g.shape)
        m.fill(lg, ("bark", "wood_warm2", "bark2")[int(rng.integers(3))])
        m.fill(lg & (np.abs(Y - off) > 19.6), "wood_warm")
        m.fill(lg & (Z > 2.4) & (n > 0.62) & (np.abs(Y) > 9), "leaf2")            # moss where nobody treads
        x += r * 2.0
    m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


def lamp():
    m = Fine(22, 16, 46, 0.6)
    m.bar((-4, 0, 0), (-3, 0, 40), 1.7, "bark", r2=1.3)
    m.bar((-3, 0, 37), (6, 0, 38.5), 1.0, "bark2")
    m.bar((-3, 0, 29), (2, 0, 37.5), 0.8, "bark2")
    m.bar((5, 0, 38), (5, 0, 35), 0.4, "steel2")
    m.box(2.8, -2.4, 27.4, 7.4, 2.4, 28.4, "gunmetal2")
    m.box(3.2, -2.0, 28.4, 7.0, 2.0, 33.6, "lamp_amber")
    for x, y in ((3, -2.2), (7, -2.2), (3, 2.2), (7, 2.2)):
        m.bar((x, y, 28), (x, y, 34), 0.4, "gunmetal2")
    m.box(2.6, -2.6, 33.6, 7.6, 2.6, 34.8, "gunmetal2")
    for i in range(7):
        a = i * math.tau / 7
        m.bar((-4 + math.cos(a) * 2.6, math.sin(a) * 2.6, 0), (-4, 0, 3.4), 0.9, ("rock4", "gunmetal2")[i % 2])
    return m


def spikes(m, seed, count, x, y, z, long=(12, 26)):
    """Dead boughs broken off short, standing out of the heap."""
    g = np.random.default_rng(seed)
    for i in range(count):
        p = np.array((g.uniform(*x), g.uniform(*y), g.uniform(*z)))
        a = g.uniform(-0.9, 0.9)
        l = g.uniform(*long)
        q = p + (math.sin(a) * l, g.uniform(-3, 5), math.cos(a) * l)
        k = (p + q) / 2 + (g.uniform(-3, 3), 0, 0)
        c = (S.BARK2, S.BARK, S.BARK3)[i % 3]
        m.bar(p, k, 2.6, c, r2=1.9)
        m.bar(k, q, 1.9, c, r2=0.6)


def sawn(m, x, y, z, r):
    """The end of a trunk with a flat cut on top."""
    X, Y, Z = m._grid()
    R = np.hypot(X - x, Y - y)
    top = np.broadcast_to((R < r) & (np.abs(Z - z) < 1.0), m.g.shape)
    m.fill(top, S.WOOD2)
    m.fill(top & (np.sin(R * 1.9) > 0.35), S.WOOD)


def wall(k):
    m = Fine(156, 56, 72, 0.82)
    g = np.random.default_rng(400 + k)
    e = (-1, 1, -1)[k]
    S.limb(m, [(-72, 6, 12), (0, 9, 13), (72, 5, 11)], [15, 16, 13], 410 + k, 2.0, 6, 1.0, n=44, moss_on=0.42)
    S.limb(m, [(-70, -10, 14), (0, -12, 16), (70, -9, 14)], [14, 13, 15], 420 + k, 2.0, 5, 1.0, n=44, moss_on=0.35)
    S.limb(m, [(-66 * e, -2, 20 + 4 * k), (-8 * e, 0, 38), (62 * e, -4, 34 + 6 * (k % 2))], [11, 13, 8], 430 + k, 3.0, 5, 1.0, n=40, moss_on=0.45)
    spikes(m, 440 + k, 9, (-62, 62), (-10, 4), (24, 38))
    for i in range(7):                                                   # rootlets hanging down its face
        x = g.uniform(-64, 64)
        m.bar((x, 15, 30), (x + g.uniform(-5, 5), 23, 9), 1.5, S.BARK2, r2=1.0)
        m.bar((x, 23, 9), (x + g.uniform(-8, 8), 26, 0), 1.0, S.BARK, r2=0.6)
    return m


def gate(cut=False):
    m = Fine(164, 64, 92, 0.98)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 9, 450)
    if cut:
        S.limb(m, [(-54, 0, -4), (-50, 0, 20), (-46, 0, 46)], [21, 16, 14], 451, 1.5, 6, 1.2, n=30, moss_on=0.3)
        S.limb(m, [(56, 0, -4), (51, 0, 20), (48, 0, 38)], [22, 17, 15], 452, 1.5, 6, 1.2, n=30, moss_on=0.3)
        m.fill(np.broadcast_to(((Z > 40) & (X < 0)) | ((Z > 32) & (X > 0)), m.g.shape), 0)
        sawn(m, -47, 0, 40, 13)
        sawn(m, 49, 0, 32, 14)
    else:
        for i, (y, z) in enumerate(((-25, 50), (-15, 59), (-5, 64))):    # a roof of dead wood over the way in
            S.limb(m, [(-60, y, z - 20), (-22, y - 1, z), (24, y + 1, z + 1), (62, y, z - 22)], [9, 8, 8, 9], 456 + i, 2.5, 5, 1.0, n=40, moss_on=0.22)
        for sd in (-1, 1):
            S.limb(m, [(sd * 50, -22, -4), (sd * 47, -20, 24), (sd * 38, -17, 48)], [14, 12, 9], 461 + sd, 1.5, 5, 1.0, n=30, moss_on=0.2)
        S.limb(m, [(-54, 2, -4), (-47, 3, 34), (-26, 4, 64), (12, 3, 84)], [18, 14, 11, 5], 451, 2.5, 6, 1.2, n=54, moss_on=0.24)
        S.limb(m, [(56, 2, -4), (48, 0, 34), (26, -2, 66), (-16, -1, 88)], [19, 15, 11, 5], 452, 2.5, 6, 1.2, n=54, moss_on=0.24)
        S.limb(m, [(-42, 8, 54), (0, 9, 63), (43, 7, 52)], [6, 7, 6], 453, 3.0, 4, 1.0, n=36, moss_on=0.35)
        spikes(m, 454, 7, (-34, 34), (-6, 4), (66, 72), (8, 14))
        g = np.random.default_rng(455)
        for i in range(11):                                              # roots hanging in the way in
            x = -27 + i * 5.4 + g.uniform(-1.5, 1.5)
            low = 46 - 13 * abs(x) / 27 + g.uniform(-5, 5)
            m.bar((x, 10, 60), (x + g.uniform(-2, 2), 12, (60 + low) / 2), 1.4, S.BARK2, r2=1.1)
            m.bar((x + g.uniform(-1, 1), 12, (60 + low) / 2), (x + g.uniform(-3, 3), 11, low), 1.1, S.BARK3, r2=0.6)
        for x, z in ((-37, 40), (38, 36), (-10, 62)):                    # the same amber its own joints have
            m.dot(x, 17 if abs(x) > 20 else 19, z, S.GLOW2, 2.2)
            m.bar((x, 18, z), (x + 0.6, 19, z - 7), 1.2, S.GLOW, r2=0.6)
    for sd in (-1, 1):                                                   # their feet, spread over the ground
        for i in range(5):
            a = (0.15 + i * 0.55) * (1 if sd > 0 else -1) + (0 if sd > 0 else math.pi)
            p = np.array((sd * 55, 0, 5.0))
            q = p + (math.cos(a) * 26, abs(math.sin(a)) * 20 * (1 if i % 2 else -1), -4.5)
            if abs(q[0]) < 46:                                           # none in the way
                continue
            m.bar(p, q, 7.0, (S.BARK, S.BARK3)[i % 2], r2=2.0)
    if not cut:                                                          # bare black earth, trodden by something
        way = np.broadcast_to((np.abs(X) < 46) & (np.hypot(X / 45, (Y + 5) / 26) < 1 + 0.6 * (n - 0.5)) & (Z < 0.98), m.g.shape) & (m.g == 0)
        m.fill(way, "ter_dirt2")
        m.fill(way & (Y + 14 * (n - 0.5) < 17), S.SOIL2)
        m.fill(way & (Y + 14 * (n - 0.5) < 11), S.SOIL)
        m.fill(way & (Y + 14 * (n - 0.5) < 4), S.DEEP)
    m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


def keepout():
    """Two trestles and a plank with a hand painted across it."""
    m = Fine(62, 20, 34, 0.6)
    for x in (-22, 22):
        for e in (-1, 1):
            m.bar((x + e * 5, e * 5, 0), (x, 0, 24), 1.3, "wood_warm2")
        m.bar((x - 3, 0, 9), (x + 3, 0, 9), 0.9, "wood_warm2")
    X, Y, Z = m._grid()
    b = np.broadcast_to((np.abs(X) < 28) & (np.abs(Y - 2) < 1.0) & (np.abs(Z - 21 - 0.03 * X) < 3.4), m.g.shape)
    m.fill(b, "hazard")
    m.fill(b & (((X + Z) % 11) < 5), "gunmetal2")
    b = np.broadcast_to((np.abs(X) < 27) & (np.abs(Y - 2) < 0.9) & (np.abs(Z - 12 + 0.04 * X) < 2.2), m.g.shape)
    m.fill(b, "wood_warm")
    m.box(19, -1, 24, 25, 4, 25, "gunmetal2")
    m.box(20, 0, 25, 24, 3.4, 30, "lamp_amber")
    m.box(19.4, -0.6, 30, 24.6, 4, 31, "gunmetal2")
    return m


PARTS = {"crawler": crawler, "lamp": lamp, "gate": gate, "gate_x": lambda: gate(True), "keepout": keepout}
PARTS.update({"wall_%d" % k: (lambda k=k: wall(k)) for k in range(3)})
PARTS.update({"saw_%d" % k: (lambda k=k: outpost_second.sawmill(k, True)) for k in range(3)})
PARTS.update({"road_%d" % k: (lambda k=k: road(k)) for k in range(2)})


def main():
    args = sys.argv[1:]
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        if not n.startswith("saw"):
            m.soft = False
            m.extra["true_shade"] = True
            if n[:4] in ("wall", "gate"):
                m.book = "stilt"
        m.export("vx_os_" + n, blend=False, preview=False)
        print("built", n, m.g.shape, flush=True)


if __name__ == "__main__":
    main()
