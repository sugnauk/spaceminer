"""Space chess (godot/src/stations/chess_table.gd): the table you buy as decor
and the men on the board you play on.

    python3 art/voxel/pipeline/chess.py [names...] [--fast]

vx_decor_chess is the table with its two seats, two tiles wide (_s: the board
alone, one tile, which fits even the Skiff's deck), made like the
base's own game table (vx_bh_game in furnish.py) so they read as one make.
vx_cm_<man>_<w|b> are the men, all in one size of box so that they keep their
sizes beside each other on the board. They face east; the board screen shows
them from there (ui/stage3d.gd, lie "up"). Ivory with gold against ember with
gunmetal, the two sides of that same table.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
from atelier import cushion, model  # noqa: E402
from walls import lights  # noqa: E402

line3 = KL.line3
TAU = math.tau
SIDE = {"w": ("ivory", "ivory2", "gold"), "b": ("fabric_rust", "wood_warm2", "gunmetal2")}
BOX = (30, 30, 62)
# height and radius up the body; all share one foot
FOOT = [(0, 11), (3, 11), (4, 9.5), (6, 9.5), (8, 6.5)]
BODY = {
    "pawn": FOOT + [(12, 4), (19, 3.4), (21, 6), (23, 6), (24, 3)],
    "rook": FOOT + [(12, 6), (26, 5.6), (29, 8.5), (38, 8.5)],
    "bishop": FOOT + [(13, 4.4), (28, 3.4), (30, 6.6), (32, 6.6), (33, 3)],
    "queen": FOOT + [(14, 5), (34, 3.8), (36, 7), (38, 7), (39, 4.4), (46, 8)],
    "king": FOOT + [(14, 5.4), (32, 4.4), (34, 7.6), (36, 7.6), (37, 5), (42, 7.6), (44, 7.6)],
    "knight": FOOT + [(11, 7), (13, 7)],
}


def rod(m, x, y, r, z0, z1, mat):
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Y - y) <= r) & (Z >= z0) & (Z < z1), mat)


def ball(m, x, y, z, r, mat, rz=None):
    m.ellipsoid((x, y, z), (r, r, rz or r), mat)


def man(kind, side):
    def make():
        main, dark, trim = SIDE[side]
        m = model(*BOX)
        zs = [p[0] for p in BODY[kind]]
        rs = [p[1] for p in BODY[kind]]
        for z in range(zs[-1]):
            rod(m, 0, 0, float(np.interp(z + 0.5, zs, rs)), z, z + 1, main)
        rod(m, 0, 0, 11, 0, 1, dark)
        rod(m, 0, 0, 9.9, 4, 6, trim)
        if kind == "pawn":
            ball(m, 0, 0, 28, 6.2, main)
        elif kind == "rook":                     # a watchtower, open at the top
            rod(m, 0, 0, 8.9, 29, 31, trim)
            rod(m, 0, 0, 5.6, 34, 40, 0)
            for a in range(6):
                t = math.radians(a * 60)
                x, y = 7.4 * math.cos(t), 7.4 * math.sin(t)
                m.box(x - 2.2, y - 2.2, 38, x + 2.2, y + 2.2, 42, main)
        elif kind == "bishop":                   # a nose cone with its slit
            m.ellipsoid((0, 0, 39), (6, 6, 8.5), main)
            ball(m, 0, 0, 48.5, 2, trim)
            line3(m, (6, -4, 38), (4.5, 3.5, 45), trim, r=1.2)
        elif kind == "queen":                    # a crown round a small world
            rod(m, 0, 0, 7.4, 36, 38, trim)
            for a in range(8):
                t = math.radians(a * 45 + 22.5)
                ball(m, 7.2 * math.cos(t), 7.2 * math.sin(t), 47, 1.9, main, 2.8)
            ball(m, 0, 0, 49, 4.4, trim)
        elif kind == "king":                     # the star over them all
            rod(m, 0, 0, 8, 34, 36, trim)
            ball(m, 0, 0, 44, 5.4, main, 2.4)
            X, Y, Z = m._grid()
            star = np.sqrt(np.abs(Y)) + np.sqrt(np.abs(Z - 53)) < 3
            m.fill(star & (np.abs(X) < 2), trim)
        elif kind == "knight":                   # looks along the board
            X, Y, Z = m._grid()
            for z in range(12, 42):
                t = (z - 12) / 30.0
                cy = 3.5 * math.sin(t * 2.6) - 1.0
                half = 6.6 - 2.0 * t
                thick = 5.0 - 1.4 * t
                m.fill((np.abs(Z - z - 0.5) < 0.6) & (((Y - cy) / half) ** 2 + (X / thick) ** 2 < 1), main)
            for k in range(12):                  # the head, down to the muzzle
                y = 3 - k * 1.05
                z = 39.5 - k * 0.72
                m.ellipsoid((0, y, z), (4.0 - k * 0.1, 3.2, 5.4 - k * 0.2), main)
            for s in (-1, 1):
                line3(m, (s * 2.2, 3.5, 43), (s * 2.6, 4.2, 48.5), main, r=1.4)
                ball(m, s * 3.9, -1.2, 40, 1.1, trim)
            line3(m, (0, 6.2, 44), (0, 7.6, 34), trim, r=1.4)
            line3(m, (0, 7.6, 34), (0, 5.8, 20), trim, r=1.4)
        return m
    return make


def table(seats=True):
    """A lit board on a pedestal and a seat at either end; without the seats it
    stands on one tile, for the narrow decks."""
    m = model(64 if seats else 32, 34 if seats else 32, 34)
    rod(m, 0, 0, 9, 0, 2, "gunmetal2")
    rod(m, 0, 0, 4, 2, 13, "gunmetal")
    rod(m, 0, 0, 6, 12, 14, "gunmetal2")
    m.box(-13, -13, 14, 13, 13, 17, "umbra_black2")
    m.box(-13, -13, 15, 13, 13, 16, "gold2")
    m.box(-12, -12, 16, 12, 12, 18, "gunmetal")
    X, Y, Z = m._grid()
    on = (np.maximum(np.abs(X), np.abs(Y)) < 11.9) & (Z > 17) & (Z < 18)
    m.fill(on, "corv_navy2")
    m.fill(on & ((np.floor((X + 12) / 3) + np.floor((Y + 12) / 3)) % 2 == 0), "teal2")
    # a game under way, seats east and west
    men = [(0, 0, 4, "w"), (0, 3, 7, "w"), (0, 4, 5, "w"), (0, 7, 4, "w"), (1, 1, 2, "w"), (1, 5, 2, "w"), (1, 6, 2, "w"), (3, 3, 2, "w"), (2, 5, 4, "w"),
           (7, 0, 4, "b"), (7, 4, 7, "b"), (7, 3, 5, "b"), (6, 1, 2, "b"), (6, 5, 2, "b"), (6, 6, 2, "b"), (4, 4, 2, "b"), (5, 2, 4, "b")]
    for f, r, h, s in men:
        x, y = -10.5 + f * 3, -10.5 + r * 3
        rod(m, x, y, 1.25, 18, 18 + h, SIDE[s][0])
        if h > 4:
            m.box(x - 0.5, y - 0.5, 18 + h, x + 0.5, y + 0.5, 19 + h, SIDE[s][2])
    for s, c in ((-1, "ivory2"), (1, "fabric_rust")) if seats else ():
        x = 23 * s
        rod(m, x, 0, 5, 0, 1, "gunmetal2")
        rod(m, x, 0, 1.6, 1, 8, "steel")
        cushion(m, x - 6, -7, x + 6, 7, 8, 11, c)
        m.box(x + (4 if s > 0 else -6), -6, 10, x + (6 if s > 0 else -4), 6, 21, "gunmetal")
        m.box(x + (3 if s > 0 else -4), -5, 12, x + (4 if s > 0 else -3), 5, 20, c)
    return lights(m, (0, 0))


MODELS = {"vx_decor_chess": table, "vx_decor_chess_s": lambda: table(False)}
MODELS.update({"vx_cm_%s_%s" % (k, s): man(k, s) for k in BODY for s in "wb"})


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        man_ = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man_["w"], man_["h"])


if __name__ == "__main__":
    main()
