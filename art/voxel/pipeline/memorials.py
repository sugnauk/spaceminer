"""Galaxy at Large: the memorials that appear for people who died in your
stories (godot/src/art/aftermath.gd). Run from the repo root, then import:

    python3 art/voxel/pipeline/memorials.py

  vx_mem_shrine        a street shrine: a dark slab with a garland, on steps
  vx_mem_lights_0..2   the candles, jars and flowers on those steps, drawn over
                       it; the three differ only in their flames
The picture between the two is a painted one (tools/murals.py MEMORIALS).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import finer  # noqa: E402

FLAMES = 3


def candle(m, x, y, z, high, r, wax, lean):
    """Wax with a run down its side, and a flame that leans as lean says."""
    m.bar((x, y, z), (x, y, z + high), r, wax)
    m.bar((x + r * 0.8, y - r * 0.5, z + high * 0.5), (x + r * 0.7, y - r * 0.5, z + high - 0.3), 0.35, wax)
    a, tall = lean
    m.bar((x, y, z + high + 0.2), (x + a * 0.4, y, z + high + tall * 0.55), 0.75, "fire_yellow", r2=0.6)
    m.bar((x + a * 0.4, y, z + high + tall * 0.55), (x + a, y, z + high + tall), 0.5, "fire_orange", r2=0.25)
    m.dot(x, y - 0.3, z + high + 0.7, "fire_white", 0.5)


def jar(m, x, y, z, glass, rim, lit):
    """A coloured glass with a light in it."""
    m.bar((x, y, z), (x, y, z + 2.6), 1.5, rim)
    m.bar((x, y, z + 0.4), (x, y, z + 2.2), 1.6, glass)
    m.dot(x, y - 0.5, z + 2.9, "fire_white" if lit else "fire_yellow", 0.7)


def bunch(m, x, y, z, blooms, rng, lie=0.0):
    """Cut flowers in paper, standing or laid down with their heads to `lie`."""
    for _ in range(9):
        a, s = rng.uniform(0, math.tau), rng.uniform(0.3, 2.2)
        tip = (x + math.cos(a) * s + lie * 4.6, y + math.sin(a) * s * 0.7, z + (5.4 if not lie else 1.8) + rng.uniform(-0.6, 0.9))
        m.bar((x, y, z + 0.6), tip, 0.35, "leaf3")
        m.dot(*tip, rng.choice(blooms), rng.uniform(0.8, 1.15))
    m.bar((x, y, z), (x + lie * 2.2, y, z + (2.6 if not lie else 0.8)), 0.9, "ivory2", r2=1.5)


SIZE = (36, 17, 38)


def shrine():
    m = finer.Model(*SIZE)
    m.block(-16, -7, 0, 16, 7, 1.5, "gunmetal2", 1.0, top="gunmetal")       # steps
    m.block(-13.5, -2.5, 1.5, 13.5, 6.5, 4, "gunmetal2", 0.8, top="gunmetal")
    m.box(-13.5, -2.6, 3.2, 13.5, -2.4, 3.7, "gold2")
    m.block(-10.5, 2.5, 4, 10.5, 6.5, 32, "gunmetal2", 0.8)                 # the slab the picture stands against
    m.box(-9.5, 2.4, 31, 9.5, 2.6, 31.5, "gold")
    m.box(-0.8, 3, 32, 0.8, 5, 35.5, "gold2")                               # a small star over it
    m.box(-2.4, 3.4, 33.4, 2.4, 4.6, 34.4, "gold2")
    m.dot(0, 3, 33.9, "lamp_amber", 0.9)
    rng = random.Random(4)
    for i in range(62):                                                     # the garland over its head and down both sides
        t = i / 61 * 2 - 1
        x = max(-1.0, min(1.0, t * 1.7)) * 11
        z = 32.4 - max(0.0, abs(t) - 0.58) * 38 + rng.uniform(-0.5, 0.5)
        m.dot(x + rng.uniform(-0.6, 0.6), 2.4 + rng.uniform(-0.5, 0.3), z, rng.choice(["leaf1", "leaf2", "leaf3"]), rng.uniform(0.8, 1.3))
        if i % 5 == 2:
            m.dot(x, 1.5, z + 0.2, rng.choice(["white", "oru_orchid", "ivory"]), 1.0)
    return m


def lights(k):
    m = finer.Model(*SIZE)
    fl = random.Random(90 + k)
    lean = lambda: (fl.uniform(-0.6, 0.6), fl.uniform(1.7, 2.8))
    for x, y, z, h, r, w in ((-12, 0.5, 4, 6.5, 1.1, "ivory"), (-12.2, -1.6, 4, 3.4, 0.9, "ivory2"), (12, 0.5, 4, 5.2, 1.1, "ivory"), (11.4, -1.6, 4, 7.4, 0.9, "ivory"),
                             (-14, -5, 1.5, 4.2, 1.0, "ivory2"), (-10.4, -5.6, 1.5, 2.6, 1.2, "ivory"), (-6.4, -4.6, 1.5, 3.6, 0.9, "ivory"), (7.2, -5.2, 1.5, 2.4, 1.1, "ivory2"),
                             (13.8, -4.6, 1.5, 3.4, 1.0, "ivory"), (0.4, -5.6, 1.5, 2.0, 1.2, "ivory"), (-4.0, -6.0, 1.5, 1.6, 0.9, "ivory2")):
        candle(m, x, y, z, h, r, w, lean())
    for x, y, z, g, r in ((-8.6, -1.2, 4, "oru_plum", "gunmetal"), (8.4, -1.2, 4, "neon_amber2", "gunmetal"), (10.4, -5.6, 1.5, "neon_pink2", "gunmetal"), (3.8, -4.6, 1.5, "oru_plum", "gunmetal"), (-12.4, -6.0, 1.5, "neon_amber2", "gunmetal")):
        jar(m, x, y, z, g, r, fl.random() < 0.5)
    rng = random.Random(12)
    bunch(m, -4.6, -1.2, 4, ["oru_orchid", "white", "oru_pale"], rng)
    bunch(m, 4.4, -1.2, 4, ["white", "ivory", "oru_lilac"], rng)
    bunch(m, -9.0, -3.6, 1.5, ["red", "oru_orchid", "white"], rng, 0.8)
    return m


if __name__ == "__main__":
    shrine().export("vx_mem_shrine", blend=False, preview=False)
    for i in range(FLAMES):
        lights(i).export("vx_mem_lights_%d" % i, blend=False, preview=False)
