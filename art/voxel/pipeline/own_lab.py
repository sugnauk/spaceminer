"""The way down to your own drug lab (godot/src/stations/home_lab.gd). Run from
the repo root, then a Godot import:

    python3 art/voxel/pipeline/own_lab.py [names...]

| model | what |
|---|---|
| vx_ol_hatch | the floor plate in the workshop, shut |
| vx_ol_hatch_open | the same, up on its stay, a ladder and violet light in the hole |
| vx_ol_ladder | the ladder back up, seen from below, against the north wall |

The machines are lab_rooms.py's (vx_lab_*), the pallets heist_rooms.py's.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from pastimes import grid, model, put  # noqa: E402

import numpy as np  # noqa: E402


def frame(m):
    m.box(-20, -16, 0, 20, 16, 2, "gunmetal2")
    for x in range(-20, 20, 5):
        for y in (-16, 14):
            m.box(x, y, 1, x + 3, y + 2, 2, "hazard")


def hatch():
    m = model(44, 36, 5)
    frame(m)
    m.box(-17, -13, 1, 17, 13, 3, "gunmetal")
    X, Y, Z = grid(m)
    tread = (np.abs(X) < 16) & (np.abs(Y) < 12) & (Z > 2) & (Z < 3) & (((X + Y) // 1 % 5 < 1) | ((X - Y) // 1 % 5 < 1))
    put(m, tread, "steel")
    m.box(-5, -10, 2, 5, -6, 3, "dark")                             # a grip let into it
    m.box(-4, -9, 2, 4, -7, 4, "steel2")
    for x in (-13, 10):
        m.box(x, 12, 2, x + 4, 15, 4, "steel2")
    return m


def hatch_open():
    m = model(44, 40, 34)
    frame(m)
    m.box(-17, -13, 0, 17, 13, 2, 0)
    m.box(-17, -13, 0, 17, 13, 1, "umbra_black")
    m.box(-17, 8, 0, 17, 13, 1, "umbra_violet")
    for x in (-7, 5):
        m.box(x, -11, 0, x + 2, 13, 2, "steel2")
    for y in range(-9, 13, 4):
        m.box(-7, y, 1, 7, y + 1, 2, "steel")
    for z in range(30):                                             # the plate, leaning back
        y = 13 + z * 0.14
        m.box(-17, int(y), z + 1, 17, int(y) + 2, z + 2, "gunmetal" if z % 6 else "steel")
    m.box(14, 0, 1, 15, 14, 2, "steel2")
    return m


def ladder():
    m = model(26, 12, 96)
    for x in (-9, 7):
        m.box(x, 0, 0, x + 2, 2, 94, "steel2")
        for z in (10, 46, 82):
            m.box(x, 2, z, x + 2, 6, z + 2, "gunmetal2")
    for z in range(6, 94, 7):
        m.box(-7, 0, z, 7, 2, z + 2, "steel" if z % 2 else "steel2")
    m.box(-12, -5, 92, 12, 6, 96, "gunmetal2")                      # the edge of the hole, lit from above
    m.box(-9, -3, 92, 9, 4, 96, "lamp_amber")
    return m


MODELS = {"hatch": hatch, "hatch_open": hatch_open, "ladder": ladder}

if __name__ == "__main__":
    want = sys.argv[1:]
    for n, fn in MODELS.items():
        if not want or n in want:
            fn().export("vx_ol_" + n)
