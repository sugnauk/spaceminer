"""Low cover to vault and tuck in behind (onfoot/vault.gd, tuck.gd), a pair in
each kind of site's own make: a long one and a square one, hip to waist high
(vault.gd HIGH), in props.py's crates and materials.

    python3 art/voxel/pipeline/low_cover.py [names...] [--fast]

vx_int_low_<theme>_<0 long, 1 square>; site_furnish.gd LOW lists them with the
floor they take. Coordinates as in props.py: fine voxels, x east, +y north.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from props import block, crate, local, tank  # noqa: E402
from atelier import model  # noqa: E402

LONG = (50, 22, 15)
SQUARE = (36, 27, 16)


def bag(m, cx, cy, z0, ang, mat, w=12, d=8.4, h=4.6):
    """A filled sandbag, tied at one end."""
    u, v, z = local(m, cx, cy, ang)
    q = (np.abs(u) / (w / 2)) ** 3 + (np.abs(v) / (d / 2)) ** 3 + (np.abs(z - z0 - h / 2) / (h / 2 + 0.3)) ** 4
    m.fill(q <= 1, mat)
    m.fill((np.abs(u - w * 0.36) < 0.7) & (q <= 1), "wood_warm2", only_solid=True)


def derelict(sq):
    if sq:                                    # a freight case with its lid sprung, a smaller one jammed against it
        m = model(*SQUARE)
        crate(m, -4, 0, 24, 22, 0, 15, "rust2", "gunmetal", 3, "cross")
        crate(m, 11, -2, 10, 14, 0, 11, "steel2", "gunmetal2", -7, "slat")
        return m
    m = model(*LONG)                          # a locker on its back, two doors, one bent open
    block(m, 0, 0, 46, 17, 0, 12, "gunmetal", 1.5, "gunmetal2")
    u, v, z = local(m, 0, 0, 1.5)
    for c in (-11.5, 11.5):
        m.fill((np.abs(u - c) < 10) & (np.abs(v) < 6.8) & (z >= 12) & (z < 13.2), "rust2" if c < 0 else "steel2")
        for k in (-4, -2, 0):
            m.fill((np.abs(u - c - 5) < 3) & (np.abs(v - k) < 0.6) & (z >= 12.2) & (z < 13.2), "dark")
        m.fill((np.abs(u - c + 7) < 0.9) & (np.abs(v) < 2) & (z >= 13) & (z < 14.4), "bare_metal")
    m.fill((np.abs(u) < 22.5) & (v < -7.6) & (v > -8.6) & (np.floor(u + 23) % 9 == 0) & (z > 2) & (z < 10), "dark")
    return m


def facility(sq):
    if sq:                                    # two transit cases side by side
        m = model(*SQUARE)
        crate(m, -7, 0, 18, 22, 0, 15, "white2", "steel2", 0, "case")
        crate(m, 10, 0, 13, 20, 0, 13, "white2", "gunmetal2", 0, "case")
        x, y, z = m._grid()
        m.fill((np.abs(x + 7) < 5.5) & (y < -9.6) & (y > -10.8) & (z >= 5) & (z < 6.6), "cyan_dim")
        return m
    m = model(*LONG)                          # a long instrument case on runners
    block(m, 0, 0, 44, 16, 2, 13, "white2", 0, "white")
    x, y, z = m._grid()
    for c in (-15, 0, 15):
        m.fill((np.abs(x - c) < 1.8) & (np.abs(y) < 8.8) & (z >= 0) & (z < 14), "steel2")
    m.fill((np.abs(x) < 21) & (y < -7) & (y > -8.2) & (z >= 6) & (z < 7.6) & (np.abs(np.abs(x) - 7.5) < 4), "cyan_dim")
    m.fill((np.abs(x) > 19.6) & (np.abs(x) < 23) & (np.abs(y) < 8.6) & (z >= 2) & (z < 13.6), "orange")
    return m


def bunker(sq):
    if sq:                                    # ammunition boxes strapped in a block
        m = model(*SQUARE)
        for k, (cx, h) in enumerate(((-10.5, 14), (0, 14), (10.5, 12))):
            crate(m, cx, 0, 10, 22, 0, h, "olive", "olive2", 0, "slat")
        x, y, z = m._grid()
        m.fill((np.abs(y - 4) < 1.4) & (np.abs(x) < 16) & (z >= 13) & (z < 15) & (m.g == 0) & (x < 5.6), "wood_warm2")
        m.fill((np.abs(x) < 3) & (y < -10) & (y > -11.4) & (z > 4) & (z < 8), "stencil")
        return m
    m = model(*LONG)                          # sandbags, three courses
    for k in range(4):
        bag(m, -17.5 + k * 11.7, 3.6, 0, 2 - k, "ter_sand")
        bag(m, -17.5 + k * 11.7, -4.0, 0, -3 + 2 * k, "wood_warm")
    for k in range(4):
        bag(m, -16.5 + k * 11, 0, 4.3, 3 - 2 * k, "ter_sand" if k % 2 else "wood_warm", 12.5, 11)
    for k in range(3):
        bag(m, -11.5 + k * 11.8, 0, 8.6, -2 + 2 * k, "wood_warm" if k % 2 else "ter_sand", 12.5, 9.5)
    return m


def prison(sq):
    if sq:                                    # laundry bins, shut
        m = model(*SQUARE)
        for cx in (-8, 8):
            block(m, cx, 0, 14.5, 22, 2, 14, "steel2", 0, "gunmetal2")
            block(m, cx, 0, 15.5, 23, 11, 13, "orange2", 0, soft=0)
            block(m, cx, 0, 10, 16, 0, 2, "dark", 0, soft=0)
            block(m, cx, -3, 6, 2, 14, 15.5, "bare_metal", 0, soft=0)
        return m
    m = model(*LONG)                          # a cast block with a striped edge
    x, y, z = m._grid()
    half = np.where(z < 4, 8.6, 7.2)
    m.fill((np.abs(x) <= 23.5) & (np.abs(y) <= half) & (z < 13), "ter_conc")
    m.fill((np.abs(x) <= 23.5) & (np.abs(y) <= 7.2) & (z >= 13) & (z < 14.4), "hazard")
    m.fill((np.floor((x + y) / 4) % 2 == 0) & (z >= 13) & (m.g != 0), "hazard_k")
    m.fill((np.abs(np.abs(x) - 12) < 3) & (np.abs(y) < 9) & (z < 2.5), 0)
    return m


def cave(sq):
    if sq:                                    # an ore box, filled
        m = model(*SQUARE)
        crate(m, 0, 0, 32, 23, 0, 13, "wood_warm", "wood_warm2", -2, "slat")
        x, y, z = m._grid()
        for k, (cx, cy, r) in enumerate(((-9, 3, 5), (-1, -4, 5.6), (8, 3, 5.2), (2, 5, 4), (-9, -5, 4), (10, -5, 4))):
            q = np.abs(x - cx) + np.abs(y - cy) * 1.1 + np.abs(z - 11.5) * 1.4
            m.fill((q < r * 1.35) & (z >= 10), ("steel2", "gunmetal2", "rust")[k % 3])
        return m
    m = model(*LONG)                          # pit props stacked and chocked
    x, y, z = m._grid()
    for row, zs in ((3, 3.4), (2, 9.3)):
        for k in range(row):
            cy = (k - (row - 1) / 2) * 6.6
            q = np.hypot(y - cy, z - zs)
            m.fill((q <= 3.3) & (np.abs(x) < 23.5 - (k * 7 + row) % 3), "wood_warm" if (k + row) % 2 else "wood_warm2")
            m.fill((q <= 2.0) & (np.abs(x) > 20) & (m.g != 0), "ter_sand")
    for c in (-13, 13):
        m.fill((np.abs(x - c) < 1.4) & (np.abs(y) < 10.4 - np.maximum(z - 6, 0) * 0.55) & (z < 13.6) & (m.g == 0), "gunmetal")
    return m


def outpost(sq):
    if sq:                                    # a squat cargo pod
        m = model(*SQUARE)
        crate(m, 0, 0, 32, 23, 0, 14, "orange", "gunmetal", 0, "plain")
        x, y, z = m._grid()
        m.fill((np.floor(x) % 6 == 0) & (np.abs(x) < 13) & (y < -9.4) & (y > -11.6) & (z > 2) & (z < 12), "orange2")
        m.fill((np.abs(x) < 9) & (np.abs(y) < 6) & (z >= 13) & (z < 15), "steel2")
        m.fill((np.abs(x) < 7) & (np.abs(y) < 4) & (z >= 14), 0)
        return m
    m = model(*LONG)                          # fuel bottles lying in a cradle
    tank(m, -22, 22, -4.4, 6, 4.6, "white2", "orange")
    tank(m, -21, 21, 4.8, 6, 4.6, "white2", "orange2")
    for c in (-13, 0, 13):
        block(m, c, 0, 3, 20, 0, 4, "gunmetal", 0, soft=0)
        block(m, c, 0, 2.4, 20, 10, 12.4, "gunmetal", 0, soft=0)
        for s in (-1, 1):
            block(m, c, s * 9.8, 2.4, 1.6, 0, 12.4, "gunmetal", 0, soft=0)
    return m


def street(sq):
    if sq:                                    # a market stall's crates, stacked shut, a full one at the end
        m = model(*SQUARE)
        crate(m, -7, 0, 19, 23, 0, 14, "teal2", "gunmetal2", 0, "slat")
        crate(m, 10, 0, 13, 22, 0, 12, "ochre2", "gunmetal", 0, "slat")
        x, y, z = m._grid()
        m.fill((np.abs(x - 10) < 4.6) & (np.abs(y) < 9) & (z >= 9), 0)
        for k in range(18):
            cx, cy = 7.4 + (k % 3) * 2.8, -7.4 + (k // 3) * 3
            m.fill((x - cx) ** 2 + (y - cy) ** 2 + (z - 9.6) ** 2 < 3.2, ("ember", "leaf2", "opt_yellow")[(k * 5 + k // 3) % 3])
        return m
    m = model(*LONG)                          # a street planter: a cast trough, a strip of light, a clipped hedge
    x, y, z = m._grid()
    m.fill((np.abs(x) <= 23.5) & (np.abs(y) <= 8.6) & (z < 10), "ter_conc")
    m.fill((np.abs(x) <= 23.5) & (np.abs(y) <= 9.4) & (z >= 8) & (z < 10), "steel2")
    m.fill((np.abs(x) <= 22) & (np.abs(y) <= 7) & (z >= 8), 0)
    m.fill((np.abs(x) < 21) & (np.abs(y) > 8.4) & (z >= 3) & (z < 4.4), "cyan_dim")
    m.fill((np.abs(np.abs(x) - 14) < 1.2) & (np.abs(y) <= 9.2) & (z < 9), "gunmetal")
    top = 12.2 + 1.3 * np.sin(x * 0.9 + 1.1) * np.cos(y * 1.3) + 0.6 * np.sin(x * 2.3 + y)
    m.fill((np.abs(x) <= 21.4) & (np.abs(y) <= 6.6) & (z >= 6) & (z < top), "leaf2")
    m.fill((np.abs(x) <= 21.4) & (np.abs(y) <= 6.6) & (z >= 6) & (z < top) & (np.floor(x * 0.7) + np.floor(y * 0.8 + z) % 3 == 0), "leaf1")
    m.fill((np.floor(x * 1.3 + 2 * y) % 7 == 0) & (z >= 11) & (m.g != 0) & (np.abs(y) <= 6.6), "leaf3")
    return m


THEMES = {"derelict": derelict, "facility": facility, "bunker": bunker, "prison": prison, "cave": cave, "outpost": outpost, "street": street}
MODELS = {"vx_int_low_%s_%d" % (k, s): (lambda f=f, s=s: f(s)) for k, f in THEMES.items() for s in (0, 1)}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    fast = "--fast" in sys.argv
    for n in [k for k in MODELS if not args or k in args]:
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
