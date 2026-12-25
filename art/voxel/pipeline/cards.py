"""The card tables you buy as decor (godot/src/broadside/table.gd).

    python3 art/voxel/pipeline/cards.py [names...] [--fast]

vx_decor_cards is the table with its two seats, two tiles wide; vx_decor_cards_s
the table alone, one tile, which fits even the Skiff's deck. Made like the
base's own game table (vx_bh_game in furnish.py) so they read as one make.
The deck itself is drawn in the game (tools/broadside_cards.py).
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


def card(m, x, y, z, ink=None, w=4, h=5):
    """One card lying at x, y: a face with its suit, or the back of one."""
    m.box(x, y, z, x + w, y + h, z + 1, "ivory" if ink else "corv_navy")
    if ink:
        m.box(x + w / 2 - 1, y + h / 2 - 1, z, x + w / 2 + 1, y + h / 2 + 1, z + 1, ink)
    else:
        m.box(x + 1, y + 1, z, x + w - 1, y + h - 1, z + 1, "teal2")


def table(seats=True):
    m = model(64 if seats else 32, 34 if seats else 32, 34)
    rod(m, 0, 0, 9, 0, 2, "gunmetal2")
    rod(m, 0, 0, 4, 2, 13, "gunmetal")
    rod(m, 0, 0, 6, 12, 14, "gunmetal2")
    rod(m, 0, 0, 14, 14, 17, "umbra_black2")
    rod(m, 0, 0, 14, 15, 16, "gold2")
    rod(m, 0, 0, 14, 17, 18, "gunmetal")
    rod(m, 0, 0, 12.4, 17, 18, "corv_navy2")
    rod(m, 0, 0, 12.4, 17, 18, "teal2")
    rod(m, 0, 0, 11.4, 17, 18, "corv_navy2")
    # a round under way: the pack on its trump, one card beaten, one to beat
    card(m, -2, 5, 18, "gold")
    for k in range(3):
        card(m, 0, 5, 18 + k)
    card(m, -6, -3, 18, "fabric_rust")
    card(m, -5, -5, 19, "blue2")
    card(m, 1, -4, 18, "teal")
    for s in (-1, 1):                            # a hand held face down at either end
        for k in range(3):
            card(m, 9 * s - 2, -5 + k * 3, 18 + k % 2, None, 4, 4)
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
