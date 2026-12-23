"""Galaxy at Large: what belongs to Hedda Averill's big hunts and to no one
beast (godot/src/planets/giants/giant_hunt.gd, careers/big_hunts.gd). Run from
the repo root:

    python3 art/voxel/pipeline/big_hunt.py [names...] [--fast]

  vx_gb_bait_meat      the block where she cuts and ties fresh meat
  vx_gb_bait_bitter    her pot of glands over a small flame
  vx_gb_mount_gilt, _elite    what an Elite giant's head hangs on at home:
                       the mount with a gilded rim, and behind it a crown of
                       bone and two crossed harpoons
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
from giant_worm import Body, mount, tube  # noqa: E402


def meat():
    """A log block with a cleaver in it, a haunch, and three joints hung from a pole on two forks."""
    m = Body(46, 34, 44)
    for x in (-19, 19):                                             # the forks and the pole
        m.bar((x, 7, 0), (x, 7, 30), 1.2, "bark2")
        for s in (-1, 1):
            m.bar((x, 7, 29), (x, 7 + s * 3.4, 35), 0.9, "bark2")
    m.bar((-22, 7, 32), (22, 7, 32), 1.1, "bark")
    for x, l, r in ((-11, 15, 3.6), (0, 19, 4.4), (11, 13, 3.4)):
        m.bar((x, 7, 32), (x, 7, 28), 0.4, "steel2")
        tube(m, [(x, 7, 29), (x - 0.8, 7, 29 - l * 0.45), (x + 0.4, 7, 29 - l)], [1.2, r, r * 0.45], "war_red2", n=16)
        tube(m, [(x + 1.6, 5.4 - r * 0.6, 26), (x + 1.4, 5.0 - r * 0.6, 29 - l * 0.7)], [0.9, 0.7], "ivory2", n=10)
        m.bar((x + 0.4, 7, 29 - l), (x + 0.6, 7, 25 - l), 0.8, "ivory")
    X, Y, Z = m._grid()
    q = np.hypot(X + 4, Y + 7)                                      # the block
    m.fill(np.broadcast_to((q < 8.6) & (Z < 11), m.g.shape), "bark")
    m.fill(np.broadcast_to((q < 8.6) & (Z < 11) & (np.sin(np.arctan2(Y + 7, X + 4) * 11) > 0.5) & (q > 7.4), m.g.shape), "bark2")
    m.fill(np.broadcast_to((q < 7.6) & (Z >= 10) & (Z < 11.4), m.g.shape), "wood_warm")
    m.fill(np.broadcast_to((np.abs(q - 4.6) < 0.6) & (Z >= 10) & (Z < 11.4), m.g.shape), "wood_warm2")
    tube(m, [(-9, -9, 13), (-4, -7, 14), (0, -6, 13)], [2.6, 3.6, 1.6], "war_red2", n=14)
    tube(m, [(0, -6, 13), (5, -4, 13)], [1.0, 0.9], "ivory", n=8)
    m.dot(6, -3.6, 13, "ivory", 1.5)
    m.box(-9, -4, 11, -3, -3, 17, "steel")                          # the cleaver
    m.bar((-9.4, -3.4, 15.6), (-14, -3.4, 18), 0.8, "bark2")
    return m


def bitter():
    """An iron pot hung over a fire, thick and green, with two glands laid by."""
    m = Body(38, 34, 44)
    for x in (-14, 14):
        m.bar((x, 3, 0), (x, 3, 33), 1.0, "bark2")
        m.bar((x, 3, 32), (x, 0, 37), 0.8, "bark2")
        m.bar((x, 3, 32), (x, 6, 37), 0.8, "bark2")
    m.bar((-16, 3, 34), (16, 3, 34), 0.9, "gunmetal2")
    for s in (-1, 1):
        m.bar((0, 3, 34), (s * 7.4, 2, 24), 0.45, "steel2")
    X, Y, Z = m._grid()
    q = np.hypot(X, Y - 2)
    r = 8.8 * np.sqrt(np.clip(1 - ((Z - 20) / 8.4) ** 2, 0, 1))
    m.fill((q < r + 0.2) & (Z > 12) & (Z < 24), "gunmetal")
    m.fill((q < 8.8) & (q > 6.6) & (Z >= 22.6) & (Z < 24.4), "gunmetal2")
    m.fill((q < 6.8) & (Z >= 21.4) & (Z < 23), "atlas_green2")
    for x, y, s in ((-2.6, 0, 1.3), (2.6, 3, 1.6), (0.4, 5, 1.0)):
        m.dot(x, y, 23.2, "leaf3", s)
    for i in range(8):                                              # the fire, stones round it
        a = i * 0.79
        m.dot(math.cos(a) * 9, 2 + math.sin(a) * 7, 1.2, "gunmetal2" if i % 2 else "ter_rego2", 1.9)
        m.bar((math.cos(a) * 6, 2 + math.sin(a) * 5, 0.6), (math.cos(a) * 1.4, 2 + math.sin(a) * 1.4, 4.0), 1.0, "bark2")
    for x, y, l, r, c in ((0, 1, 10, 3.0, "ember"), (-2.6, -1, 7.6, 1.9, "lamp_amber"), (2.8, -1.4, 6.4, 1.7, "lamp_amber")):
        m.bar((x, y, 2), (x * 1.2, y, l), r, c, r2=0.5)
    for x, y in ((14, -11), (9.6, -13)):
        m.dot(x, y, 1.6, "umbra_violet", 2.2)
        m.dot(x - 0.6, y - 1, 2.8, "neon_pink2", 0.9)
    return m


def mount_elite():
    """Behind the gilded mount: harpoons and bone."""
    m = Body(84, 9, 80)
    for s in (-1, 1):                                               # two harpoons, behind it all
        m.bar((s * 33, -1.6, 10), (-s * 25, -1.6, 66), 1.1, "bark2")
        m.bar((-s * 25, -1.6, 66), (-s * 31, -1.6, 74), 1.9, "steel", r2=0.4)
        m.bar((-s * 27, -1.6, 68.6), (-s * 23.4, -1.6, 71.4), 0.9, "steel")
        m.bar((-s * 27, -1.6, 68.6), (-s * 30.4, -1.6, 66), 0.9, "steel")
        for t in (0.14, 0.18, 0.22):
            m.dot(s * 33 - s * 58 * t, -1.6, 10 + 56 * t, "war_red2", 1.7)
    for i in range(9):                                              # a crown of its own bone over the top
        a = math.pi * (0.16 + 0.68 * i / 8.0)
        l = 9.0 + 5.0 * math.sin(math.pi * i / 8.0)
        x, z = math.cos(a) * 21, 34 + math.sin(a) * 24
        m.bar((x, 1.4, z), (x + math.cos(a) * l, 1.4, z + math.sin(a) * l), 2.0, "ivory", r2=0.5)
        m.dot(x + math.cos(a) * 1.5, 1.4, z + math.sin(a) * 1.5, "ivory2", 2.2)
    return m


def mount_gilt():
    m = mount()
    was = m.g.copy()
    for old, new in (("gunmetal2", "gold"), ("bark", "umbra_black2"), ("bark2", "umbra_black"), ("brass", "gold2")):
        m.g[was == V.M[old]] = V.M[new]
    return m


PARTS = {"bait_meat": meat, "bait_bitter": bitter, "mount_elite": mount_elite, "mount_gilt": mount_gilt}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        m.export("vx_gb_" + n, blend=slow, preview=slow)
        print(n, m.g.shape)


if __name__ == "__main__":
    main()
