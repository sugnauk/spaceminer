"""The loggers of the Old Stand, the wood on Terra where a Stiltwalker lives
(godot/src/planets/giants/old_stand.gd): what they work with, most of it once
the wood is safe. Units are the game's own 1.5.

    python3 old_stand.py [name ...]     then import in Godot

  crawler       their logging crawler, whole (giant_stilt.py has the other one)
  saw_0 .. 2    the open saw shed, a step apart
  road_0 .. 1   a length of log road, along x
  lamp          a lantern on a post beside it
"""
import math
import sys

import numpy as np

from finer import noise3
from giant_ray import Fine
import giant_stilt
import outpost_second


def crawler():
    m = giant_stilt.wreck(whole=True)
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


PARTS = {"crawler": crawler, "lamp": lamp}
PARTS.update({"saw_%d" % k: (lambda k=k: outpost_second.sawmill(k, True)) for k in range(3)})
PARTS.update({"road_%d" % k: (lambda k=k: road(k)) for k in range(2)})


def main():
    args = sys.argv[1:]
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        if n in ("crawler", "lamp") or n.startswith("road"):
            m.soft = False
            m.extra["true_shade"] = True
        m.export("vx_os_" + n, blend=False, preview=False)
        print("built", n, m.g.shape, flush=True)


if __name__ == "__main__":
    main()
