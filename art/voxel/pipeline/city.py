"""Galaxy at Large cyberpunk CAPITAL CITY kit (v0.94): the arcology landmark
and open shop shells. They keep the coarse voxel: in fine ones their sheets
would be wider than a texture may be. The towers, the spaceport's terminal and
its control tower are in city_towers.py, everything on the street (park,
mag-train, vehicles, signs, clutter) is in street.py.

Dark gunmetal and glass bodies, neon edges in cyan, violet, red and amber,
the look of the stations. Camera-facing (south) faces are at min y.

Run from the repo root:
    python3 art/voxel/pipeline/city.py [names...] [--fast]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M


def neon_edges(m, x0, y0, x1, y1, z0, z1, mat):
    """Glowing vertical strips up the four corners of a block."""
    for (x, y) in ((x0, y0), (x1 - 1, y0), (x0, y1 - 1), (x1 - 1, y1 - 1)):
        m.box(x, y, z0, x + 1, y + 1, z1, mat)


def window_bands(m, x0, x1, y, z0, z1, rnd, lit=("window_dim", "cyan_dim", "engine_dim"), body="glass", every=3):
    """Rows of windows across a south (y = min) face, one voxel deep."""
    for z in range(z0, z1):
        if z % every == 0:
            continue
        for x in range(int(x0), int(x1)):
            r = rnd.rand()
            mat = rnd.choice(lit) if r < 0.38 else body
            K.vox(m, x + 0.5, y + 0.5, z, mat)


def build_arcology():
    """The city's landmark: a stepped pyramid arcology with a glowing spire."""
    rnd = np.random.RandomState(9)
    m = V.Model(76, 50, 200)
    L = KL.Lights()
    m.box(-38, -25, 0, 38, 25, 8, "gunmetal2")
    m.box(-38, -25, 7, 38, -24, 8, "cyan")
    steps = 6
    for s in range(steps):
        x = 36 - s * 5.2
        y = 22 - s * 3.2
        z0 = 8 + s * 22
        z1 = z0 + 22
        m.box(-x, -y, z0, x, y, z1, "umbra_black" if s % 2 else "gunmetal2")
        window_bands(m, -x, x, -y, z0 + 1, z1 - 1, rnd, every=4)
        neon_edges(m, -x, -y, x, y, z0, z1, "umbra_seam" if s % 2 else "cyan")
        m.box(-x, -y, z1 - 1, x, -y + 1, z1, "helix_glow")
    zt = 8 + steps * 22
    m.cylinder((0, 0, zt), 4, 200 - zt - 2, "z", "gunmetal", r2=1.2)
    for zz in range(zt, 198, 5):
        K.vox(m, 0.5, -3.5, zz, "cyan")
    L.top(m, 0, 0, "lamp_red")
    # grand entrance on the south face
    m.box(-10, -25, 0, 10, -21, 18, "dark")
    m.box(-10, -25, 17, 10, -24, 18, "cyan")
    m.box(-10, -25, 0, -9, -24, 18, "cyan")
    m.box(9, -25, 0, 10, -24, 18, "cyan")
    L.finish(m, beacon=True)
    return m


def build_shop_shell():
    """An open walk-in shop unit, 8 x 5 tiles: back wall with a neon band,
    side walls, no roof and no front (the shopfront prop stands there)."""
    m = V.Model(128, 80, 40)
    L = KL.Lights()
    hw, hd = 64, 40
    m.box(-hw, hd - 6, 0, hw, hd, 40, "umbra_black")           # back wall
    m.box(-hw, hd - 7, 30, hw, hd - 6, 33, "cyan_dim")
    window_bands(m, -hw + 4, hw - 4, hd - 7, 4, 28, np.random.RandomState(4), lit=("glass",), body="gunmetal2", every=6)
    for x in (-hw, hw - 4):
        m.box(x, -hd + 4, 0, x + 4, hd, 28, "gunmetal2")       # side walls
        m.box(x, -hd + 4, 27, x + 4, hd, 28, "gunmetal")
        m.box(x + 1.5, -hd + 6, 27, x + 2.5, hd - 6, 28, "cyan_dim")   # a thin line: a whole lit cap glares white
        m.box(x, -hd + 4, 0, x + 4, -hd + 5, 28, "cyan_dim")
    # floor plate inside: dark tiles with a lit trim
    floor = K.rect_mask(m, -hw + 4, -hd + 4, hw - 4, hd - 6)
    K.top_layer(m, floor, "floor")
    m.box(-hw + 4, -hd + 4, 0, hw - 4, -hd + 5, 1, "cyan_dim")
    for x in (-hw + 6, hw - 6):
        L.add(m, x, hd - 7.5, 30, "lamp_white")
    L.finish(m, beacon=False)
    return m


MODELS = {
    "vx_city_arcology": build_arcology,
    "vx_city_shop_shell": build_shop_shell,
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [resolve(a) for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
