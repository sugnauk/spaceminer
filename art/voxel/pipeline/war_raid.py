"""Galaxy at Large: what sneaking into a war base needs beyond its own decks
(stations/warbase_raid.gd, careers/war_jobs.gd). A nerve knot of the Vharr
base, and the lock in each base's tail that you board through, seen from space.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/war_raid.py [piece ...]

Out: vx_wb_knot, vx_wb_hatch_<fleet>. Same grid as mother_decks.py.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from mother_decks import done, line3, tube  # noqa: E402


def knot():
    """Where the base's nerves meet: a bulb on roots, lit through its folds."""
    m = V.Model(34, 28, 40)
    x, y, z = m._grid()
    m.ellipsoid((0, 0, 0), (13, 10, 4), "umbra_black")
    rnd = random.Random(8)
    for k in range(9):
        a = k * math.tau / 9 + 0.3
        c, s = math.cos(a), math.sin(a)
        tube(m, [(15 * c, 12 * s, 0), (9 * c, 7 * s, 5 + rnd.random() * 4), (4 * c, 3 * s, 14)], "umbra_violet", r=1.3)
    tube(m, [(0, 0, 4), (1, 0, 13), (0, 0, 20)], "umbra_black2", r=3.2)
    for cx, cy, cz, r in ((0, 0, 24, 8.5), (-6, -1, 19, 5), (6, 1, 21, 5.5), (2, 2, 31, 5)):
        d = np.sqrt((x - cx) ** 2 + ((y - cy) * 1.1) ** 2 + ((z - cz) * 1.05) ** 2)
        m.fill(d < r, "umbra_violet")
        fold = np.abs(np.sin(np.arctan2(y - cy, x - cx) * 3 + (z - cz) * 0.55)) < 0.3
        m.fill((d < r) & (d > r - 1.6) & fold, "red_glow_dim")
        m.fill((d < r) & (d > r - 1.4) & fold & (np.abs(z - cz) < r * 0.45), "red_glow")
    for k in range(5):
        a = -math.pi / 2 + (k - 2) * 0.62
        c, s = math.cos(a), math.sin(a)
        tube(m, [(5 * c, 4 * s, 29), (10 * c, 7 * s, 34), (13 * c, 9 * s, 37 - abs(k - 2) * 2)], "umbra_violet", r=0.7)
        K.vox(m, 13 * c, 9 * s, 37 - abs(k - 2) * 2, "red_glow")
    return done(m, 61, dapple=0.1)


def hatch(f):
    """A lock on a stub of hull, open to the west."""
    m = V.Model(96, 74, 44)
    x, y, z = m._grid()
    r = np.hypot(y, z - 18)
    if f == "vharr":
        wob = 1.6 * np.sin(np.arctan2(z - 18, y) * 5 + x * 0.16)
        body = (x > -30) & (r < 20 + (x + 30) * 0.16 + wob)
        m.fill(body & (z >= 0), "umbra_black")
        m.fill(body & (np.sin(x * 0.42) > 0.72), "umbra_violet")
        m.fill((x > -38) & (x < -24) & (np.abs(r - 18 - wob) < 3.4), "umbra_violet")
        m.fill((x > -31) & (x < -6) & (r < 13), 0)
        m.fill((x > -10) & (x < -5) & (r < 13), "red_glow_dim")
        for k in range(9):                                      # lips round the opening
            a = k * math.tau / 9
            c, s = math.cos(a), math.sin(a)
            if 18 + 17 * s > 0:
                tube(m, [(-30, 17 * c, 18 + 17 * s), (-39, 15 * c, 18 + 15 * s), (-44, 9 * c, 18 + 9 * s)], "umbra_black2", r=1.5)
                K.vox(m, -45, 8 * c, round(18 + 8 * s), "red_glow")
        for q in (-24, 24):
            tube(m, [(-20, q * 0.6, 30), (4, q, 26), (30, q * 1.2, 8)], "umbra_violet", r=2.2)
        return done(m, 62, dapple=0.2)
    base, trim, lit = ("ivory2", "gold2", "teal_glow") if f == "concord" else ("rusty", "ochre2", "lamp_amber")
    KI.round_box(m, -26, -27, 0, 44, 27, 30, base)
    m.fill((x > -26) & (x < 44) & (np.abs(np.abs(y) - 27) < 1.2) & (z < 30) & (np.floor(x / 9) % 2 == 0), "gunmetal")
    m.box(-14, -22, 30, 40, 22, 33, "gunmetal")
    for k in range(4):
        KI.round_box(m, -8 + k * 12, -16, 33, 0 + k * 12, 16, 36, base if k % 2 else trim)
    m.fill((x > -40) & (x < -22) & (r < 19) & (r > 13), "gunmetal2")
    m.fill((x > -41) & (x < -38) & (r < 19) & (r > 13), trim)
    m.fill((x > -40) & (x < -18) & (r < 13), 0)
    m.fill((x > -20) & (x < -17) & (r < 13), "soot")
    m.fill((x > -19) & (x < -16) & (np.abs(y) < 1) & (r < 13), lit)
    for k in range(12):
        a = k * math.tau / 12
        K.vox(m, -41, 16 * math.cos(a), round(18 + 16 * math.sin(a)), lit if k % 2 else "hazard")
    for q in (-1, 1):                                           # a gantry either side
        line3(m, (-40, q * 24, 8), (-24, q * 24, 8), "steel2", r=0.8)
        line3(m, (-40, q * 24, 8), (-40, q * 24, 24), "steel2", r=0.8)
        m.box(-42, q * 24 - 2, 24, -38, q * 24 + 2, 27, "lamp_red")
    if f == "rust":
        line3(m, (10, 0, 36), (10, 0, 43), "steel2")
        m.box(18, -24, 30, 34, -8, 40, "olive")
    return done(m, 63, dapple=0.22)


PIECES = {"knot": knot, **{"hatch_" + f: (lambda f=f: hatch(f)) for f in ("concord", "vharr", "rust")}}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in PIECES.items():
        if not want or n in want:
            m = fn()
            man = m.export("vx_wb_" + n, preview=True)
            print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
