"""Galaxy at Large: SHIP DEPTH kit (vx_sd_sh_*). What gives a ship's interior
layers: service channels sunk in the deck, hull frames that curve in over it,
and lashed freight tall enough to walk between. The channels are laid by
godot/src/stations/ship_layout.gd in every walkable hull; the rest stands in
ships you board (godot/src/stations/site_depth.gd).

Run from the repo root:
    python3 art/voxel/pipeline/ship_depth.py [names...] [--fast]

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

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

line3 = KL.line3
vox = K.vox


def chan(v):
    m = V.Model(16, 16, 6)
    m.box(-8, -8, 0, 8, 8, 1, "dark")
    for x in (-8, 6):
        m.box(x, -8, 0, x + 2, 8, 6, "gunmetal")
        m.box(x + (1 if x < 0 else 0), -8, 5, x + (2 if x < 0 else 1), 8, 6, "steel2")
    m.cylinder((-3, -8, 2), 1.4, 16, "y", "copper" if v == 0 else "teal2")
    m.cylinder((0.6, -8, 2), 1.0, 16, "y", "steel2")
    m.box(3, -8, 1, 4, 8, 2, "orange2")
    if v:                                        # a junction box and its light
        m.box(-5, -3, 1, 2, 3, 4, "opt_iron")
        vox(m, -1.5, -0.5, 4, "lamp_green")
    else:
        m.box(4.5, -6, 1, 5.5, 5, 2, "window_dim")
    for y in range(-8, 8, 8):
        m.box(-6, y, 5, 6, y + 1, 6, "steel2")
    return m


def rib(v):
    m = V.Model(34, 8, 40)
    x0 = -17
    m.box(x0, -4, 0, x0 + 6, 4, 4, "gunmetal2")
    m.box(x0, -2, 4, x0 + 4, 2, 30, "war_gun")
    m.box(x0 + 4, -3, 4, x0 + 5, 3, 28, "steel2")
    p = None
    for k in range(13):
        a = k / 12 * math.pi / 2
        q = (x0 + 3 + 25 * (1 - math.cos(a)), 0, 25 + 11 * math.sin(a))
        if p:
            for y in (-2, 1):
                line3(m, (p[0], y, p[2]), (q[0], y, q[2]), "war_gun", r=1.2)
            line3(m, (p[0], -3.4, p[2] + 1), (q[0], -3.4, q[2] + 1), "steel2")
        p = q
    m.box(10, -3, 33, 14, 3, 37, "gunmetal")     # the arm's end: a lamp, or a hook
    if v == 0:
        m.box(10, -4, 31, 14, 2, 33, "lamp_amber")
    else:
        line3(m, (12, 0, 33), (12, 0, 25), "steel2")
        KI.ring_xz(m, 12, 23, 1.0, 2.4, -1, 1, "opt_yellow2")
    m.box(x0 + 1, -4, 14, x0 + 5, -3, 20, "orange2")
    for z in (9, 24):
        m.box(x0, -4, z, x0 + 6, 4, z + 1, "steel2")
    return KR.finish(m, seed=v + 5, dapple=0.15, light=0.35)


def net():
    m = V.Model(36, 22, 34)
    m.box(-17, -10, 0, 17, 10, 3, "opt_iron")
    K.hazard(m, K.ring_of_rect(m, -17, -10, 17, 10))
    rnd = random.Random(12)
    mats = ("orange2", "steel2", "olive2", "teal2", "gunmetal", "ochre2")
    n = 0
    for z0, z1, xs in ((3, 14, (-16, -5, 6, 16)), (14, 24, (-14, -1, 12)), (24, 31, (-9, 5))):
        for i in range(len(xs) - 1):
            d = 9 - (z0 > 13) - rnd.randint(0, 1)
            m.box(xs[i], -d, z0, xs[i + 1] - 1, d, z1 - rnd.randint(0, 1), mats[n % 6])
            m.box(xs[i] + 1, -d - 0.6, z0 + 3, xs[i] + 4, -d, z0 + 5, "white2")
            n += 1
    x, y, z = m._grid()
    solid = m.g > 0
    top = np.where(solid, z, 0).max(axis=2, keepdims=True)
    skin = solid & (z > 3) & ((z >= top - 0.1) | ~np.roll(solid, 1, axis=1))
    m.fill(skin & ((np.floor(x + z) % 6 == 0) | (np.floor(x - z) % 6 == 0) & (y < 0) | ((z >= top - 0.1) & (np.floor(x - y) % 6 == 0))), "fabric_oat2")
    return m


def tank():
    m = V.Model(34, 22, 34)
    m.box(-16, -10, 0, 16, 10, 3, "gunmetal2")
    K.hazard(m, K.ring_of_rect(m, -16, -10, 16, 10))
    for x, mat in ((-8, "white2"), (8, "teal2")):
        m.cylinder((x, 0, 3), 6.6, 22, "z", mat)
        m.ellipsoid((x, 0, 25), (6.6, 6.6, 4.2), mat)
        for z in (7, 19):
            m.cylinder((x, 0, z), 7.3, 1.6, "z", "opt_iron")
        m.box(x - 2, -8, 11, x + 2, -6, 16, "gunmetal")
        m.box(x - 1, -8, 12, x + 1, -7, 15, "green_glow_dim" if x < 0 else "window_dim")
        m.cylinder((x, 0, 29), 1.8, 2, "z", "steel2")
    line3(m, (-8, 0, 30), (8, 0, 30), "copper", r=1.0)
    return KR.finish(m, seed=8, dapple=0.14, light=0.35)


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
