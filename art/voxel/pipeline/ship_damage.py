"""Galaxy at Large: what you mend your ship with, from inside (vx_rep_*).
Placed by godot/src/stations/ship_repair.gd. Run from the repo root:

    python3 art/voxel/pipeline/ship_damage.py [names...] [--fast]

  vx_rep_fuse_<burnt|out|in|ok>  a deck hatch over three fuses: lid up, the
                          middle one burnt, pulled, the new one in; ok = shut
  vx_rep_plate_<0|1|2>    a plate welded over a hole in the deck (rust, iron,
                          steel, as on the hull outside: art/hull_marks.gd)

Twice the world's voxels ("fine": 0.5), like the cabin kit (ship_cabin.py).
The holes themselves are cut into the deck by the game. The extinguisher is
in actions.py (vx_act_tool_ext), the bulkhead doors in ship_cabin.py (door).
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import model  # noqa: E402


def fuse(state):
    m = model(32, 30, 22)
    # the frame let into the deck
    m.box(-14, -11, 0, 14, 9, 3, "steel2")
    m.box(-14, -11, 2, 14, -9, 3, "opt_yellow")
    for x in range(-14, 14, 6):
        m.box(x, -11, 2, x + 3, -9, 3, "hazard_k")
    if state == "ok":
        m.box(-12, -9, 3, 12, 8, 4, "gunmetal")
        m.box(-3, -8, 4, 3, -6, 5, "steel")
        m.box(8, 4, 4, 10, 6, 5, "lamp_green")
        return m
    m.box(-12, -9, 1, 12, 8, 3, "dark")
    # three fuses side by side between copper clips
    for i, x in enumerate((-8, 0, 8)):
        m.box(x - 3, -8, 1, x + 3, -5, 4, "copper")
        m.box(x - 3, 4, 1, x + 3, 7, 4, "copper")
        mid = i == 1
        if mid and state == "out":
            continue
        burnt = mid and state == "burnt"
        m.cylinder((x, -6, 4), 2.6, 12, "y", "umbra_black" if burnt else "steel")
        m.cylinder((x, -3, 4), 2.8, 6, "y", "soot" if burnt else ("engine_hot" if mid else "cyan_dim"))
        if burnt:
            m.box(x - 1, -2, 5, x + 1, 1, 7, "ember")
            m.box(x + 1, 0, 4, x + 2, 3, 6, "fire_orange")
    # the lid stood up at the back, with the diagram inside it
    m.box(-13, 9, 2, 13, 11, 20, "gunmetal")
    m.box(-12, 8, 4, 12, 9, 19, "gunmetal2")
    m.box(-9, 7, 7, -3, 8, 15, "opt_yellow")
    m.box(-7, 6, 8, -5, 7, 14, "hazard_k")
    for k, z in enumerate((8, 11, 14)):
        m.box(0, 7, z, 9 - 2 * k, 8, z + 1, "cyan_dim")
    m.box(9, 7, 16, 11, 8, 18, "lamp_red" if state in ("burnt", "out") else "lamp_green")
    if state == "burnt":                     # soot up the lid
        X, Y = K.xy(m)
        rng = np.random.default_rng(3)
        m.g[(m.g > 0) & (np.abs(X + 1)[..., None] < 7) & (Y[..., None] > 5) & (rng.random(m.g.shape) < .45)] = V.M["soot"]
    return m


def plate(k):
    mat, seam = (("rusty", "bark2"), ("opt_iron", "opt_iron2"), ("steel2", "gunmetal2"))[k]
    rng = random.Random(40 + k)
    m = model(48, 44, 5)          # thin: what stands up fades out in front of you
    X, Y = K.xy(m)
    # a bed of foam round the edge, then the plate, then a smaller one lapped on
    foam = (np.abs(X) < 22) & (np.abs(Y) < 18) & (np.random.default_rng(k).random(X.shape) < .7)
    m.g[..., 0:1][foam] = V.M["fabric_oat"]
    m.box(-20, -16, 0, 20, 15, 2, mat)
    x0, y0 = rng.choice((-22, 2)), rng.choice((-17, 1))
    m.box(x0, y0, 0, x0 + 20, y0 + 16, 3, seam)
    for (ax, ay, bx, by, z) in ((-20, -16, 20, 15, 1), (x0, y0, x0 + 20, y0 + 16, 2)):
        edge = (X > ax) & (X < bx) & (Y > ay) & (Y < by) & ((X < ax + 1) | (X > bx - 1) | (Y < ay + 1) | (Y > by - 1))
        m.g[..., z][edge & (m.g[..., z] > 0)] = V.M["steel"]             # the bead of the weld
        riv = (X > ax + 2) & (X < bx - 2) & (Y > ay + 2) & (Y < by - 2) & ((X < ax + 4) | (X > bx - 4) | (Y < ay + 4) | (Y > by - 4)) \
            & (np.mod(np.floor(X), 6) < 2) & (np.mod(np.floor(Y), 6) < 2)
        m.g[..., z][riv & (m.g[..., z] > 0)] = V.M["gunmetal"]
    return m


MODELS = {"vx_rep_fuse_%s" % s: (lambda s=s: fuse(s)) for s in ("burnt", "out", "in", "ok")}
MODELS.update({"vx_rep_plate_%d" % k: (lambda k=k: plate(k)) for k in range(3)})


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in [n for n in MODELS if not want or n in want]:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
