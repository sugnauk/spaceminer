"""Beltbreaker station connectors and transport (voxel), player style.
Run from the repo root:

    python3 art/voxel/pipeline/links.py [--fast]

vx_link_tube    one 16-voxel glass transit-tube segment along +x: gunmetal
                track bed, steel rib frames, glass roof, a cyan guide strip.
                The game tiles segments end to end between two buildings.
vx_link_pylon   tube support / junction collar placed at each tube end.
vx_link_tram    a small orange/white tram car that runs inside the tubes.
vx_link_ferry   a little cargo ferry that flies ore between the hub and the
                outlying depots and refineries.
Tubes sit with their floor TUBE_Z voxels up (the game lifts trams to match).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

TUBE_Z = 4


def tube():
    m = V.Model(16, 9, 12)  # open-topped glass channel
    x, y = m.xy()
    # track bed on a truss spine
    m.box(-8, -2, 0, 8, 2, TUBE_Z - 1, "gunmetal2")
    m.box(-8, -3.5, TUBE_Z - 1, 8, 3.5, TUBE_Z, "gunmetal")
    # glass arch: walls and roof (hollow inside so the tram shows through)
    m.box(-8, -4.5, TUBE_Z, 8, -3.5, TUBE_Z + 5, "glass")
    m.box(-8, 3.5, TUBE_Z, 8, 4.5, TUBE_Z + 5, "glass")
    # steel rib frames at both ends and the middle
    for cx in (-8, -0.5, 7):
        m.box(cx, -4.5, TUBE_Z - 1, cx + 1, -3.5, TUBE_Z + 6.5, "white2")
        m.box(cx, 3.5, TUBE_Z - 1, cx + 1, 4.5, TUBE_Z + 6.5, "white2")
        m.box(cx, -4.5, TUBE_Z + 6, cx + 1, 4.5, TUBE_Z + 7, "orange")
    # cyan guide strips along the glass wall tops (the roof is open: the
    # top-down camera sees trams running between the walls)
    m.box(-7, -4.5, TUBE_Z + 5, 7, -3.5, TUBE_Z + 5.5, "cyan_dim")
    m.box(-7, 3.5, TUBE_Z + 5, 7, 4.5, TUBE_Z + 5.5, "cyan_dim")
    # rail in the bed
    m.box(-8, -0.5, TUBE_Z, 8, 0.5, TUBE_Z + 0.5, "steel")
    m.anchor("a", -8, 0)
    m.anchor("b", 8, 0)
    return m


def pylon():
    m = V.Model(13, 13, 16)
    x, y = m.xy()
    r = np.hypot(x, y)
    for z0, z1, rad, mat in [(0, 3, 6.0, "gunmetal"), (3, 10, 5.0, "white"), (10, 11, 5.2, "orange"), (11, 13, 4.6, "white2")]:
        ii, jj = np.nonzero(r <= rad)
        m.g[ii, jj, z0:z1] = V.M[mat]
    ii, jj = np.nonzero((r <= 3.2))
    m.g[ii, jj, 13] = V.M["glass"]
    ii, jj = np.nonzero((r <= 1.2))
    m.g[ii, jj, 13:15] = V.M["lamp_amber"]
    ring = (r <= 5.2) & (r > 4.4)
    ii, jj = np.nonzero(ring & (np.mod(np.floor(np.arctan2(y, x) * 3), 2) == 0))
    m.g[ii, jj, 10] = V.M["hazard_k"]
    m.anchor("lights", 0, 0, 14)
    return m


def tram():
    m = V.Model(10, 6, 5)
    m.box(-5, -2.5, 0, 5, 2.5, 3, "white")
    m.box(-5, -2.5, 3, 5, 2.5, 4, "orange")
    m.box(-3.5, -2.5, 1.5, 3.5, -2, 2.5, "window_dim")
    m.box(-3.5, 2, 1.5, 3.5, 2.5, 2.5, "window_dim")
    m.box(4, -1.5, 1, 5, 1.5, 3, "lamp_white")
    m.box(-5, -1.5, 1, -4, 1.5, 3, "lamp_red_dim")
    return m


def ferry():
    m = V.Model(16, 12, 8)
    x, y = m.xy()
    # cab + flat cargo bed with an ore skip, twin thrusters
    m.polygon([(-7, -4), (5, -4), (8, -2), (8, 2), (5, 4), (-7, 4)], 0, 3, "gunmetal")
    m.box(2, -3, 3, 7, 3, 6, "white")
    m.box(5, -2.5, 4.5, 7.5, 2.5, 5.5, "glass")
    m.box(-6, -3.5, 3, 1, 3.5, 4, "steel2")
    m.box(-5.5, -3, 4, 0.5, 3, 6, "orange")
    m.box(-4.5, -2, 5, -0.5, 2, 6, "ore_grey")
    for sy in (-5, 4):
        m.box(-7, sy, 0.5, -2, sy + 1, 2.5, "white2")
        m.box(-8, sy, 1, -7, sy + 1, 2, "engine")
    m.anchor("engine", -8, -4.5)
    m.anchor("engine", -8, 4.5)
    return m


def main():
    fast = "--fast" in sys.argv
    tube().export("vx_link_tube", blend=not fast, preview=not fast)
    pylon().export("vx_link_pylon", blend=not fast, preview=not fast)
    tram().export("vx_link_tram", blend=not fast, preview=not fast)
    ferry().export("vx_link_ferry", blend=not fast, preview=not fast)


if __name__ == "__main__":
    main()
