"""Beltbreaker sector-claim structures (voxel). Run from the repo root:

    python3 art/voxel/pipeline/outposts.py [--fast]

vx_struct_beacon   claim beacon: a small pylon on a hex buoy with a lamp
vx_struct_outpost  mining outpost: a small depot with a drone dock pad
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402


def beacon():
    m = V.Model(20, 20, 30)
    x, y = m.xy()
    r = np.hypot(x, y)
    hexr = np.maximum(np.abs(x) * 0.866 + np.abs(y) * 0.5, np.abs(y))
    # hex buoy: gunmetal skirt, white shell, orange hazard ring
    m.fill_mask = None
    for z0, z1, rad, mat in [(0, 3, 9.0, "gunmetal"), (3, 6, 8.0, "white"), (6, 7, 8.0, "orange"), (7, 9, 6.5, "white2")]:
        ii, jj = np.nonzero(hexr <= rad)
        m.g[ii, jj, z0:z1] = V.M[mat]
    ring = (hexr <= 8.0) & (hexr > 7.0)
    ii, jj = np.nonzero(ring & (np.mod(np.floor(np.arctan2(y, x) * 4), 2) == 0))
    m.g[ii, jj, 6] = V.M["hazard_k"]
    # pylon mast with orange bands and a lamp head
    m.box(-1.5, -1.5, 9, 1.5, 1.5, 24, "steel")
    for z in (12, 17, 22):
        m.box(-2, -2, z, 2, 2, z + 1, "orange")
    m.box(-2.5, -2.5, 24, 2.5, 2.5, 26, "gunmetal")
    m.box(-1.5, -1.5, 26, 1.5, 1.5, 28, "lamp_amber")
    # small fins / antennae
    for sx, sy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
        m.box(sx * 2 - 0.5 + min(sx, 0) * 2, sy * 2 - 0.5 + min(sy, 0) * 2, 9, sx * 2 + 0.5 + max(sx, 0) * 2, sy * 2 + 0.5 + max(sy, 0) * 2, 14, "white")
    for a in range(6):
        ang = a * np.pi / 3
        px, py = 7.2 * np.cos(ang), 7.2 * np.sin(ang)
        m.box(px - 0.5, py - 0.5, 9, px + 0.5, py + 0.5, 10, "lamp_amber" if a % 2 else "lamp_white")
    m.anchor("lamp", 0, 0, 27)
    m.anchor("lights", 0, 0, 27)
    return m


def outpost():
    m = V.Model(44, 36, 26)
    x, y = m.xy()
    # deck slab with hazard edge
    m.polygon([(-21, -12), (-15, -17), (21, -17), (21, 17), (-15, 17), (-21, 12)], 0, 4, "gunmetal")
    m.polygon([(-20, -11.5), (-14.5, -16), (20, -16), (20, 16), (-14.5, 16), (-20, 11.5)], 4, 5, "deck")
    edge = (m.heights() == 5) & ((np.abs(y) > 15) | (x > 19))
    m.paint_top(edge & (np.mod(np.floor(x + y + 100), 2) == 0), "hazard")
    m.paint_top(edge & (np.mod(np.floor(x + y + 100), 2) == 1), "hazard_k")
    # storage silos (2) with orange bands
    for cx, cy in [(-12, 8), (-12, -3)]:
        m.cylinder((cx, cy, 5), 4.6, 14, "z", "white")
        m.cylinder((cx, cy, 11), 4.8, 2, "z", "orange")
        m.cylinder((cx, cy, 19), 3.0, 1.5, "z", "steel")
    # office / control block with lit windows
    m.box(-4, 4, 5, 8, 15, 14, "white")
    m.box(-4, 13, 5, 8, 15, 15, "orange")
    for wx in range(-3, 8, 2):
        m.box(wx, 3.6, 10, wx + 1, 4.2, 12, "window_dim")
    m.box(2, 8, 14, 5, 11, 20, "steel")          # mast
    m.box(2.5, 8.5, 20, 4.5, 10.5, 21, "lamp_red")
    # cargo containers
    for cx, cy, mat in [(-4, -14, "orange"), (2, -14, "white2"), (-4, -10, "orange2")]:
        m.box(cx, cy, 5, cx + 5, cy + 3.5, 8, mat)
    # drone dock pad (east) with H mark and lamps
    m.cylinder((13, 0, 5), 7.0, 1.5, "z", "steel2")
    pad = (np.hypot(x - 13, y) < 6.5) & (m.heights() == 7)
    m.paint_top(pad, "deck2")
    hmark = pad & (((np.abs(x - 10.5) < 0.6) | (np.abs(x - 15.5) < 0.6)) & (np.abs(y) < 3)) | (pad & (np.abs(y) < 0.6) & (np.abs(x - 13) < 2.5))
    m.paint_top(hmark, "hazard")
    for a in range(4):
        ang = a * np.pi / 2 + np.pi / 4
        m.box(13 + 6 * np.cos(ang) - 0.5, 6 * np.sin(ang) - 0.5, 6.5, 13 + 6 * np.cos(ang) + 0.5, 6 * np.sin(ang) + 0.5, 7.5, "lamp_green")
    m.anchor("dock", 13, 0, 7)
    m.anchor("pad", 13, 0, 7)
    m.anchor("lights", 3.5, 9.5, 21)
    m.anchor("lights", 19, 6, 7)
    m.anchor("lights", 19, -6, 7)
    m.anchor("windows", 2, 4, 11)
    return m


def main():
    fast = "--fast" in sys.argv
    beacon().export("vx_struct_beacon", blend=not fast, preview=not fast)
    outpost().export("vx_struct_outpost", blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
