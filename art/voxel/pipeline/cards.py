"""The games tables, where Broadside is played (godot/src/broadside/table.gd).

    python3 art/voxel/pipeline/cards.py [names...] [--fast]

vx_decor_cards is the one you buy with its two seats, two tiles wide;
vx_decor_cards_s the table alone, one tile, which fits even the Skiff's deck.
top() is the table itself, laid as the board on the screen shows it: a dark
round-cornered top with a brass line, four ships a side, the pack, lamps for
the ships sunk, counters. The base's own (vx_bh_game in furnish.py) and the
Flint's (ship_decks_slim.py) use it too, so they read as one make.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from atelier import cushion, model  # noqa: E402
from walls import lights  # noqa: E402


def rod(m, x, y, r, z0, z1, mat):
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Y - y) <= r) & (Z >= z0) & (Z < z1), mat)


def slab(m, x, y, z0, z1, r, mat):
    """A box about the middle, x and y half wide, with round corners."""
    X, Y, Z = m._grid()
    qx, qy = np.maximum(np.abs(X) - (x - r), 0), np.maximum(np.abs(Y) - (y - r), 0)
    m.fill((np.hypot(qx, qy) <= r) & (np.abs(X) <= x) & (np.abs(Y) <= y) & (Z >= z0) & (Z < z1), mat)


SHIPS = (("teal2", "helix_white"), ("copper", "gold"), ("leaf2", "ivory"), ("fabric_rust", "steel2"))


def top(m, z, x=15, y=13):
    """A match under way on a table whose top is at height z. The players sit
    left and right."""
    slab(m, x, y, z - 4, z, 5, "gunmetal")
    slab(m, x, y, z - 3, z - 2, 5, "gold2")
    slab(m, x - 1, y - 1, z - 1, z, 4, "gold2")
    slab(m, x - 2, y - 2, z - 1, z, 4, "corv_navy2")
    for s in (-1, 1):
        for k in range(4):                       # a fleet: the ship, and what is played on it
            ship, light = SHIPS[(k + (s > 0) * 2) % 4]
            yy = -y + 4 + k * 4
            x0 = 1 if s > 0 else -6
            m.box(x0, yy, z, x0 + 5, yy + 3, z + 1, ship)
            m.box(x0 + (3 if s > 0 else 1), yy + 1, z, x0 + (4 if s > 0 else 2), yy + 2, z + 1, light)
            if (k + s) % 3:
                m.box(x0 + (0 if s > 0 else 3), yy, z, x0 + (2 if s > 0 else 5), yy + 3, z + 1, "ivory")
        for k in range(3):                       # a hand of cards
            xx = (x - 5) * s
            m.box(xx - 1, -4 + k * 3, z, xx + 2, -2 + k * 3, z + 1 + k % 2, "ivory" if s < 0 else "corv_navy")
    f = y - 5                                    # along the far edge: the pack, lamps, counters
    m.box(-9, f, z, -5, f + 3, z + 3, "corv_navy")
    m.box(-8, f + 1, z + 2, -6, f + 2, z + 3, "gold")
    for k in range(3):
        m.box(-2 + k * 2, f + 1, z, -1 + k * 2, f + 2, z + 1, "helix_glow" if k < 2 else "gunmetal2")
    rod(m, 6, f + 1, 1.2, z, z + 3, "gold")
    rod(m, 9, f + 1, 1.2, z, z + 2, "copper")


def table(seats=True):
    m = model(64 if seats else 32, 34 if seats else 32, 34)
    slab(m, 9, 7, 0, 2, 4, "gunmetal2")
    slab(m, 5, 3, 2, 14, 2, "gunmetal")
    slab(m, 5, 3, 6, 7, 2, "gold2")
    top(m, 18)
    for s, c in ((-1, "ivory2"), (1, "fabric_rust")) if seats else ():
        x = 23 * s
        rod(m, x, 0, 5, 0, 1, "gunmetal2")
        rod(m, x, 0, 1.6, 1, 8, "steel")
        cushion(m, x - 6, -7, x + 6, 7, 8, 11, c)
        m.box(x + (4 if s > 0 else -6), -6, 10, x + (6 if s > 0 else -4), 6, 21, "gunmetal")
        m.box(x + (3 if s > 0 else -4), -5, 12, x + (4 if s > 0 else -3), 5, 20, c)
    return lights(m, (0, 0))


MODELS = {"vx_decor_cards": table, "vx_decor_cards_s": lambda: table(False)}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
