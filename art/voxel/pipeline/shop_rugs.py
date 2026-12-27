"""What lies on the floor of a roomy station shop (stations/shop_dress.gd):
one flat piece under the goods, by trade, in the shop's own colour.

    python3 art/voxel/pipeline/shop_rugs.py [names...] [--fast]

vx_dr_weave   a woven rug with a fringe: clothes, barber, cafe, decor, sales
vx_dr_mat     ribbed workshop matting with a painted edge: guns, armour, works
vx_dr_tile    a laid panel of small tiles: chemist, noodles, grill, food

Fine voxels (0.75 world units, the player's block size), as furnish.py.
orange / orange2 takes the shop's colour in the game.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from atelier import model, rr_mask  # noqa: E402

M = V.M
HX, HY = 68, 36                 # half its size: 4.25 x 2.25 tiles


def _base(r):
    m = model(HX * 2 + 4, HY * 2 + 4, 2)
    X, Y = m.xy()
    return m, np.floor(X), np.floor(Y), rr_mask(m, -HX, -HY, HX, HY, r)


def weave():
    m, X, Y, on = _base(3)
    on &= np.abs(Y) < HY - 1
    ax, ay = np.abs(X + 0.5), np.abs(Y + 0.5)
    edge = np.minimum(HX - ax, HY - ay)            # voxels in from the hem
    m.g[on, 0] = M["orange2"]
    m.g[on & (edge > 3), 0] = M["fabric_oat"]
    m.g[on & (edge > 5), 0] = M["orange2"]
    m.g[on & (edge > 5) & (edge < 12) & ((X + Y) % 6 < 2), 0] = M["fabric_oat2"]
    m.g[on & (edge > 12), 0] = M["fabric_oat"]
    field = on & (edge > 13)
    m.g[field, 0] = M["orange"]
    d = np.abs((X + 12) % 24 - 12) + np.abs(Y) * 1.0    # a row of lozenges down the middle
    m.g[field & (d < 13), 0] = M["fabric_oat"]
    m.g[field & (d < 11), 0] = M["corv_navy"]
    m.g[field & (d < 6), 0] = M["ochre"]
    m.g[field & (d < 3), 0] = M["orange2"]
    fringe = (ay < HY - 4) & (ax >= HX - 1) & (ax < HX + 2) & (Y % 2 == 0)
    m.g[fringe, 0] = M["fabric_oat2"]
    return m


def mat():
    m, X, Y, on = _base(2)
    ax, ay = np.abs(X + 0.5), np.abs(Y + 0.5)
    edge = np.minimum(HX - ax, HY - ay)
    m.g[on, 0] = M["gunmetal2"]
    m.g[on & (edge > 2) & (edge < 5), 0] = M["orange"]
    inner = on & (edge > 7)
    m.g[inner, 0] = M["gunmetal"]
    m.g[inner & (Y % 4 == 0), 0] = M["gunmetal2"]        # its ribs
    m.g[inner & (X % 34 == 0), 0] = M["gunmetal2"]       # and where the lengths join
    m.g[on & (edge > 7) & (edge < 10) & (X % 34 == 3), 0] = M["steel"]
    return m


def tile():
    m, X, Y, on = _base(1)
    ax, ay = np.abs(X + 0.5), np.abs(Y + 0.5)
    edge = np.minimum(HX - ax, HY - ay)
    m.g[on, 0] = M["atlas_cream2"]
    ix, iy = np.floor(X / 8), np.floor(Y / 8)
    m.g[on & ((ix + iy) % 2 == 0), 0] = M["atlas_cream"]
    m.g[on & (edge < 20) & (edge > 11), 0] = M["orange2"]
    m.g[on & ((X + 4) % 16 // 8 == 0) & ((Y + 4) % 16 // 8 == 0) & (edge > 22), 0] = M["orange"]
    m.g[on & ((X % 8 == 0) | (Y % 8 == 0)), 0] = M["stone2" if "stone2" in M else "gunmetal"]
    m.g[on & (edge < 2), 0] = M["gunmetal"]
    return m


MODELS = {"vx_dr_weave": weave, "vx_dr_mat": mat, "vx_dr_tile": tile}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"])


if __name__ == "__main__":
    main()
