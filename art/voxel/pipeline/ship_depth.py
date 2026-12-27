"""Galaxy at Large: SHIP DEPTH kit (vx_sd_sh_*). What gives a ship's interior
layers: service channels sunk in the deck, hull frames that curve in over it,
and lashed freight tall enough to walk between. The channels are laid by
godot/src/stations/ship_layout.gd in every walkable hull; the rest stands in
ships you board (godot/src/stations/site_depth.gd).

Run from the repo root:
    python3 art/voxel/pipeline/ship_depth.py [names...] [--fast]

Half-size voxels (finer.py), coordinates in world voxels.
x = east, +y voxel = NORTH, z = up; the camera sees top and SOUTH (-y) faces.

| Model | Size | What |
|---|---|---|
| vx_sd_sh_chan, _v2 | 16x16x6 | a deck tile with a channel under a grate, running N-S |
| vx_sd_sh_rib, _v2 | 34x8x40 | hull frame: a post at the west edge, its arm curving in |
| vx_sd_sh_stand | 36x22x34 | freight under a cargo net |
| vx_sd_sh_stand_v2 | 34x22x34 | two upright tanks in a cradle |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
from site_depth import collar, grid  # noqa: E402


def chan(v):
    m = V.Model(16, 16, 6)
    m.soft = False
    m.box(-8, -8, 0, 8, 8, 1, "dark")
    for x, lip in ((-8, -6.5), (6, 6)):
        m.box(x, -8, 0, x + 2, 8, 6, "gunmetal")
        m.box(lip, -8, 5.5, lip + 0.5, 8, 6, "steel2")
        for y in (-6, -2, 2, 6):
            m.box(x + 0.75, y - 0.25, 5.5, x + 1.25, y + 0.25, 6, "steel2")
    m.bar((-3.4, -9, 2.4), (-3.4, 9, 2.4), 1.4, "copper" if v == 0 else "teal2")
    m.bar((0.4, -9, 2), (0.4, 9, 2), 0.9, "steel2")
    for y in (-4.5, 3.5):                        # clamps over both pipes
        collar(m, (-3.4, y, 2.4), (0, 1, 0), 1.9, "gunmetal2")
        collar(m, (0.4, y, 2), (0, 1, 0), 1.4, "gunmetal2")
    for x, mat in ((2.6, "orange2"), (3.5, "gunmetal2")):
        m.bar((x, -9, 1.4), (x, 9, 1.4), 0.4, mat)
    if v:                                        # a junction box and its light
        m.block(-5, -3, 1, 2, 3, 4, "opt_iron", r=0.5)
        m.block(-4.5, -2.5, 4, 1.5, 2.5, 4.5, "gunmetal", r=0.5)
        m.dot(-3, 0, 4.7, "lamp_green", 0.5)
        m.box(-1, -1, 4.5, 0.5, 1, 5, "steel2")
    else:
        m.box(4.75, -6, 1, 5.5, 5, 2, "window_dim")
        for y in (-6, -0.75, 4.5):
            m.box(4.5, y, 1, 5.75, y + 0.5, 2.5, "gunmetal")
    for y in (-8, 0):                            # bearers
        m.box(-6, y, 5, 6, y + 1, 5.5, "steel2")
        m.box(-6, y + 0.5, 5, 6, y + 1, 5.5, "gunmetal")
    return m


def rib(v):
    m = V.Model(34, 8, 40)
    m.soft = False
    x0 = -17
    m.block(x0, -4, 0, x0 + 6, 4, 2.5, "gunmetal2", r=0.5)
    m.block(x0, -3, 2.5, x0 + 5.5, 3, 4, "gunmetal", r=0.5)
    m.box(x0, -2, 4, x0 + 4, 2, 28, "war_gun")
    m.box(x0 + 4, -3, 4, x0 + 4.5, 3, 28, "steel2")
    for z in (7, 12, 21.5, 26):                  # lightening holes and rivets
        m.box(x0 + 1.5, -2, z - 1, x0 + 3, -1, z + 1, 0)
        m.box(x0 + 1.5, -1, z - 1, x0 + 3, -0.5, z + 1, "dark", only_solid=True)
        m.box(x0 + 4, -3.5, z, x0 + 4.5, -3, z + 0.5, "gunmetal")
    X, Y, Z = grid(m)
    cx, cz = x0 + 28, 25                         # the arm: a quarter of an ellipse
    for (rx, rz, half, mat) in ((25, 11, 2, "war_gun"), (23.6, 9.8, 2.8, "steel2"), (26.4, 12.2, 2.8, "steel2")):
        q = np.hypot((X - cx) / rx, (Z - cz) / rz)
        w = 0.055 if mat == "war_gun" else 0.024
        m.fill((np.abs(q - 1) < w) & (X < cx + 0.5) & (Z > cz - 0.5) & (np.abs(Y) < half) & (X > x0), mat)
    for k in range(1, 7):                        # stiffeners across its web
        a = k / 7 * math.pi / 2
        p = np.array((math.cos(a), math.sin(a)))
        m.bar((cx - 23.6 * p[0], -2.2, cz + 9.8 * p[1]), (cx - 26.4 * p[0], -2.2, cz + 12.2 * p[1]), 0.4, "gunmetal")
    m.sag((x0 + 4.5, -3, 24), (10, -3, 33), -5, 0.35, "orange2")
    m.block(10, -3, 33, 14, 3, 37.5, "gunmetal", r=0.5)   # the arm's end: a lamp, or a hook
    m.box(10, -3.5, 35, 14, -3, 35.5, "steel2")
    if v == 0:
        m.box(10.5, -3.5, 30.5, 13.5, 1.5, 33, "lamp_amber")
        for x in (10, 13.5):
            m.box(x, -4, 30.5, x + 0.5, 2, 33.5, "steel2")
        m.box(11.75, -4, 30.5, 12.25, -3.5, 33.5, "steel2")
    else:
        for z in np.arange(25, 33, 1.5):         # chain
            m.box(11.5, -0.25, z, 12.5, 0.25, z + 1, "steel2")
            m.box(11.75, -0.5, z + 0.75, 12.25, 0.5, z + 1.5, "gunmetal")
        q = np.hypot(X - 12, Z - 22.8)
        m.fill((q < 2.4) & (q > 1.3) & (np.abs(Y) < 0.8) & ~((X < 12) & (Z > 22.8)), "opt_yellow2")
        m.box(11.25, -0.8, 24, 12.75, 0.8, 26, "opt_yellow2")
    m.box(x0 + 1, -3, 14, x0 + 5, -2, 19.5, "orange2")
    m.box(x0 + 1.5, -3.5, 14.5, x0 + 4.5, -3, 19, "gunmetal2")
    m.box(x0 + 2, -4, 16.5, x0 + 4, -3.5, 18.5, "orange2")
    m.box(x0 + 2, -4, 15, x0 + 2.5, -3.5, 15.5, "lamp_green")
    for z in (9, 24):
        m.box(x0, -3.5, z, x0 + 5.5, 3.5, z + 0.5, "steel2")
        m.box(x0, -3.5, z + 0.5, x0 + 5.5, 3.5, z + 1, "gunmetal")
    return m


def pallet(m, w, d, mat):
    """A freight pallet with a striped rim and fork holes."""
    X, Y, Z = grid(m)
    m.block(-w, -d, 0, w, d, 2.5, mat, r=0.5)
    rim = (Z > 2) & (Z < 2.5) & ((np.abs(X) > w - 1) | (np.abs(Y) > d - 1))
    m.fill(rim, "hazard_k", only_solid=True)
    m.fill(rim & (np.mod(X + Y, 4) < 2), "hazard", only_solid=True)
    for x in (-w * 0.55, w * 0.55 - 5):
        m.sink(x, x + 5, 0.5, 1.5, -d, 1, "dark")


def net():
    m = V.Model(36, 22, 34)
    pallet(m, 17, 10, "opt_iron")
    rnd = random.Random(12)
    mats = ("orange2", "steel2", "olive2", "teal2", "gunmetal", "ochre2")
    n = 0
    for z0, z1, xs in ((2.5, 14, (-16, -5, 6, 16)), (14, 24, (-14, -1, 12)), (24, 31, (-9, 5))):
        for i in range(len(xs) - 1):
            d, x, w, mat = 9 - (z0 > 13) - rnd.randint(0, 1), xs[i], xs[i + 1] - 0.5, mats[n % 6]
            z = z1 - rnd.choice((0, 0.5, 1))
            m.block(x, -d, z0, w, d, z, mat, r=0.5)
            for q in (x + 0.5, w - 1):                      # corner posts and a lid line
                m.box(q, -d - 0.5, z0, q + 0.5, -d, z, "gunmetal2")
            m.box(x, -d, z - 1.5, w, -d + 0.5, z - 1, "gunmetal2", only_solid=True)
            m.box(x + 2, -d - 0.5, z0 + 3, x + 5, -d, z0 + 5, "white2")
            m.box(x + 2.5, -d - 0.5, z0 + 3.5, x + 4.5, -d, z0 + 4, "gunmetal")
            m.box(w - 4, -d - 0.5, z0 + 3, w - 2.5, -d, z0 + 3.5, "steel2")
            n += 1
    X, Y, Z = grid(m)
    g = m.g > 0
    up = g & ~np.concatenate([g[:, :, 1:], np.zeros_like(g[:, :, :1])], axis=2)
    out = g & (up | ~np.roll(g, 1, axis=1) | ~np.roll(g, 1, axis=0) | ~np.roll(g, -1, axis=0)) & (Z > 3)
    a, b = np.where(up, X + Y, X + Z + Y), np.where(up, X - Y, X - Z + Y)
    m.fill(out & ((np.mod(a, 5) < 0.5) | (np.mod(b, 5) < 0.5)), "fabric_oat2")
    for x in (-15, -5, 5, 15):                              # straps down to the pallet's rings
        m.bar((x * 0.93, -9.2, 10), (x, -9.8, 2.8), 0.4, "orange2")
        m.box(x - 0.5, -10.5, 2, x + 0.5, -9.5, 3, "steel2")
    return m


def tank():
    m = V.Model(34, 22, 34)
    pallet(m, 16, 10, "gunmetal2")
    for x, mat in ((-8, "hdeck3"), (8, "teal2")):
        m.cylinder((x, 0, 2.5), 7, 1.5, "z", "gunmetal")
        m.cylinder((x, 0, 4), 6.5, 21, "z", mat)
        m.ellipsoid((x, 0, 25), (6.5, 6.5, 4), mat)
        for z in (7, 19):
            m.cylinder((x, 0, z), 7, 1.5, "z", "opt_iron")
            m.box(x + 3, -7.5, z, x + 4.5, -5, z + 1.5, "steel2")
        m.block(x - 2, -8, 10.5, x + 2, -5.5, 16.5, "gunmetal", r=0.5)
        m.box(x - 1.5, -8.5, 13, x + 1.5, -8, 15.5, "green_glow_dim" if x < 0 else "window_dim")
        m.box(x - 1.5, -8.5, 11.5, x - 1, -8, 12, "lamp_green" if x < 0 else "lamp_amber")
        m.box(x, -8.5, 11.5, x + 1.5, -8, 12, "steel2")
        m.cylinder((x, 0, 28.5), 1.9, 1.5, "z", "gunmetal")
        m.cylinder((x, 0, 30), 1.2, 1, "z", "steel2")
        for q in (-6.2, 6.2):                               # the cage's uprights
            m.bar((x + q, -5.2, 2.5), (x + q, -5.2, 26), 0.4, "steel2")
        m.bar((x - 6.2, -5.2, 26), (x + 6.2, -5.2, 26), 0.4, "steel2")
    m.bar((-8, 0, 30.2), (8, 0, 30.2), 0.8, "copper")
    collar(m, (0, 0, 30.2), (1, 0, 0), 1.4, "gunmetal")
    return m


MODELS = {"vx_sd_sh_stand": net, "vx_sd_sh_stand_v2": tank}
for _v in range(2):
    MODELS["vx_sd_sh_chan" + ("_v2" if _v else "")] = lambda v=_v: chan(v)
    MODELS["vx_sd_sh_rib" + ("_v2" if _v else "")] = lambda v=_v: rib(v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_sd_sh_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
