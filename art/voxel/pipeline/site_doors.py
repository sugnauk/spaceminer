"""Ordinary doors of the mission sites (stations/site_doors.gd): a pair of
leaves that swing, made to be kicked in. In half blocks, like the player.

    python3 art/voxel/pipeline/site_doors.py [names...]

A leaf runs along x, its hinge at -x, and reads the same from both sides.
vx_kd_<look>_<2|3|4>        a leaf for an opening that many tiles across
vx_kd_<look>_<2|3|4>_bent   the same after a boot: buckled about the middle
vx_kd_<look>_post           the post it hangs on
vx_kd_<look>_bit<0|1>       torn scraps that fly when it goes
look: steel (derelicts), office (company places), hut (outposts)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import Model  # noqa: E402

H = 18.0
TH = 1.0                   # half as thick as it is
LOOKS = ("steel", "office", "hut")


def both(m, x0, x1, z0, z1, out, mat, deep=0.5):
    """A piece on both faces, standing out from the slab by `out`."""
    m.box(x0, -TH - out, z0, x1, -TH - out + deep, z1, mat)
    m.box(x0, TH + out - deep, z0, x1, TH + out, z1, mat)


def leaf(look, tiles):
    n = tiles * 8.0
    a, b = -n / 2 + 0.5, n / 2 - 0.5
    m = Model(int(n) + 4, 8, int(H) + 2)
    if look == "steel":
        m.box(a, -TH, 0.5, b, TH, H, "war_gun")
        both(m, a, b, H - 1.5, H, 0.5, "steel2")                    # a rim all round
        both(m, a, b, 0.5, 2, 0.5, "steel2")
        both(m, a, a + 1.5, 0.5, H, 0.5, "steel2")
        both(m, b - 1.5, b, 0.5, H, 0.5, "steel2")
        both(m, a + 1.5, b - 1.5, 8.5, 9.5, 0.5, "gunmetal")        # a rib, and a pressed panel over and under it
        both(m, a + 3, b - 3, 11, 15, 0.5, "gunmetal")
        both(m, a + 3.5, b - 3.5, 11.5, 14.5, 0.5, "gunmetal2")
        x, k = a + 1.5, 0
        while x < b - 1.5:                                          # chevrons to kick at
            both(m, x, min(x + 1.5, b - 1.5), 3, 6, 0.5, "hazard" if k % 2 else "hazard_k")
            x, k = x + 1.5, k + 1
        both(m, b - 3.5, b - 2.5, 7, 10.5, 1.0, "bare_metal", 1.0)  # the push bar
        m.box(a, -TH, H, b, TH, H + 0.5, "steel")
    elif look == "office":
        m.box(a, -TH, 0.5, b, TH, H, "white2")
        both(m, a, b, 0.5, 3, 0.5, "steel2")                        # a scuffed kick plate
        both(m, a, b, H - 1, H, 0.5, "white")
        both(m, a + 2, b - 3.5, 8, 15.5, 0.5, "gunmetal2")          # a window in a dark frame
        m.box(a + 2.5, -TH, 8.5, b - 4, TH, 15, "glass")
        both(m, a + 2.5, b - 4, 8.5, 15, 0.0, "glass")
        both(m, a + 3, a + 4, 10, 14.5, 0.0, "teal2")               # light down the pane
        both(m, b - 2.5, b - 1.5, 6.5, 12, 1.0, "bare_metal", 1.0)  # a tall handle
        both(m, a, b, 4, 4.5, 0.0, "cyan_dim")
        m.box(a, -TH, H, b, TH, H + 0.5, "white")
    else:
        x, k = a, 0
        while x < b:                                                # corrugated sheet
            t = TH if k % 2 else TH - 0.5
            m.box(x, -t, 0.5, min(x + 1, b), t, H, "rusty" if k % 7 == 3 else "ochre2" if k % 2 else "wood_warm2")
            x, k = x + 1, k + 1
        for z in (2, 14.5):
            both(m, a, b, z, z + 1.5, 0.5, "steel2")
        for i in range(int((b - a) * 2)):                           # a brace from corner to corner
            z = 3.5 + 10.5 * i / ((b - a) * 2)
            both(m, a + i * 0.5, a + i * 0.5 + 0.5, z, z + 1.5, 0.5, "steel2")
        both(m, b - 2.5, b - 1.5, 7.5, 10.5, 1.0, "gunmetal", 1.0)
        m.box(a, -TH, H, b, TH, H + 0.5, "steel2")
    # hinges
    for z in (3, 13.5):
        m.box(a - 0.5, -TH - 0.5, z, a + 1, TH + 0.5, z + 2, "gunmetal2")
    return m


def bent(look, tiles):
    """Buckled where the boot went in: the slab bows, and the paint is off."""
    m = leaf(look, tiles)
    g = m.g.copy()
    out = np.zeros_like(g)
    sx, sy, sz = g.shape
    rng = np.random.default_rng(len(look) * 10 + tiles)
    from voxlib import M
    for x in range(sx):
        for z in range(sz):
            near = np.hypot((x - sx * 0.62) / (sx * 0.4), (z - sz * 0.42) / (sz * 0.45))
            by = int(round(3.0 * max(0.0, 1.0 - near)))
            for y in range(sy):
                if g[x, y, z] and 0 <= y + by < sy:
                    q = g[x, y, z]
                    if 0.25 < near < 0.6 and rng.random() < 0.28:
                        q = M["bare_metal"] if look != "hut" else M["bark2"]
                    out[x, y + by, z] = q
    m.g = out
    return m


def post(look):
    m = Model(6, 6, int(H) + 4)
    body, cap, foot = {"steel": ("gunmetal", "steel", "war_gun2"), "office": ("steel2", "white2", "gunmetal2"), "hut": ("wood_warm2", "steel2", "bark2")}[look]
    m.block(-1.5, -2, 0, 1.5, 2, H + 1, body)
    m.block(-2, -2.5, 0, 2, 2.5, 2, foot)
    m.block(-2, -2.5, H + 1, 2, 2.5, H + 2, cap)
    return m


def scrap(look, k):
    """A torn corner of the slab with a curl in it, or a strip off the rim."""
    m = Model(8, 6, 6)
    face, back = {"steel": ("gunmetal", "bare_metal"), "office": ("white2", "steel2"), "hut": ("ochre2", "wood_warm2")}[look]
    if k:
        for i in range(8):
            m.box(-2 + i * 0.5, -0.5, 1 + (i > 4) * 0.5, -1.5 + i * 0.5, 0.5, 1.5 + (i > 4) * 0.5, "steel2" if i % 3 else back)
        return m
    for i in range(6):                                              # narrower and higher as it goes
        z = 0.5 + 0.5 * (i // 2)
        m.box(-1.5 + i * 0.5, -1.5 + 0.25 * i, z, -1 + i * 0.5, 1.5 - 0.25 * (i % 3), z + 0.5, back if i in (0, 5) else face)
    return m


MODELS = {}
for q in LOOKS:
    MODELS["vx_kd_%s_post" % q] = lambda q=q: post(q)
    for w in (0, 1):
        MODELS["vx_kd_%s_bit%d" % (q, w)] = lambda q=q, w=w: scrap(q, w)
    for w in (2, 3, 4):
        MODELS["vx_kd_%s_%d" % (q, w)] = lambda q=q, w=w: leaf(q, w)
        MODELS["vx_kd_%s_%d_bent" % (q, w)] = lambda q=q, w=w: bent(q, w)


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in MODELS:
        if not names or any(n.startswith(a) for a in names):
            man = MODELS[n]().export(n, blend=False, preview=False)
            print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
