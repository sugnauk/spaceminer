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
import vharr_nest as N  # noqa: E402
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

def roofs(sq):
    if sq:                                    # a squat extractor, its fan under a grille
        m = model(*SQUARE)
        block(m, 0, 0, 33, 24, 0, 3, "gunmetal2", 0, soft=0)
        block(m, 0, 0, 30, 21, 3, 14, "steel2", 0, "steel", 1.5)
        x, y, z = m._grid()
        q = np.hypot(x, y * 1.12)
        m.fill((q < 9.4) & (z >= 12), 0)
        m.fill((q < 9.4) & (z >= 10) & (z < 11), "dark", only_solid=True)
        a = np.arctan2(y, x)
        m.fill((q < 8.6) & (z >= 11) & (z < 12) & (np.mod(a + q * 0.05, 1.257) < 0.62), "gunmetal")
        m.fill((q < 2.2) & (z >= 11) & (z < 13.5), "bare_metal")
        m.fill((q < 9.4) & (np.abs(q - 6) < 0.6) & (z >= 13) & (z < 14), "steel")
        m.fill((q < 9.4) & ((np.abs(x) < 0.6) | (np.abs(y) < 0.6)) & (z >= 13) & (z < 14), "steel")
        for k in (5, 7, 9):
            m.fill((np.abs(x) < 11) & (y < -9.4) & (np.abs(z - k) < 0.6), "dark", only_solid=True)
        return m
    m = model(*LONG)                          # a run of air duct on feet, seams taped
    block(m, 0, 0, 46, 15, 2.5, 13.6, "steel2", 0, "steel", 1.5)
    x, y, z = m._grid()
    for c in (-22, -7.5, 7.5, 22):
        block(m, c, 0, 2, 17, 2, 14.4, "gunmetal2", 0, soft=0)
    for c in (-15, 15):
        block(m, c, 0, 4, 18, 0, 3, "gunmetal", 0, soft=0)
    m.fill((np.abs(x - 14) < 4) & (y < -6.4) & (np.abs(z - 8) < 3) & (np.floor(z) % 2 == 0), "dark", only_solid=True)
    m.fill((np.abs(x + 2) < 2.2) & (np.abs(y) < 7.8) & (z >= 3) & (m.g != 0), "rust2")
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


def top(sq):
    if sq:                                    # a low cabinet: drawers in the front, books and a bowl on it
        m = model(*SQUARE)
        block(m, 0, 0, 29, 19, 0, 2, "dark", 0, soft=0)
        block(m, 0, 0, 32, 22, 2, 12, "wood_warm2", 0, "wood_warm")
        x, y, z = m._grid()
        m.fill((y < -10) & ((np.abs(x) < 0.7) | (np.abs(z - 7) < 0.6)) & (np.abs(x) < 15) & (z > 3) & (z < 11), "dark", only_solid=True)
        for cx in (-7.5, 7.5):
            for cz in (4.8, 9.2):
                m.fill((np.abs(x - cx) < 2.2) & (y < -10.8) & (y > -12) & (np.abs(z - cz) < 0.6), "brass")
        block(m, -8, 2, 9, 12, 12, 13.6, "corv_navy", 6, soft=0)
        block(m, -8, 2, 8, 10, 13.6, 15, "fabric_oat", -8, soft=0)
        q = np.hypot(x - 7, y - 1)
        m.fill((q < 5.4) & (q > 3.6) & (z >= 12) & (z < 14.6), "brass")
        return m
    m = model(*LONG)                          # a long upholstered bench without a back
    x, y, z = m._grid()
    for cx in (-19, 19):
        for cy in (-6, 6):
            block(m, cx, cy, 2.6, 2.6, 0, 5, "wood_warm2", 0, soft=0)
    block(m, 0, 0, 45, 17, 4, 6.5, "wood_warm2", 0, soft=0)
    for c in (-15, 0, 15):
        block(m, c, 0, 14.4, 17, 6.5, 13, "fabric_oat", 0, "fabric_oat", 1.6)
        m.fill((np.hypot(x - c, y) < 1) & (z >= 12) & (z < 13), "fabric_oat2")
    block(m, 15.5, 0, 9, 18.6, 7, 13.8, "fabric_rust", 0, soft=0.8)      # a throw over one end
    return m


def refinery(sq):
    if sq:                                    # a skip of cold slag
        m = model(*SQUARE)
        x, y, z = m._grid()
        k = z * 0.18
        m.fill((np.abs(x) < 14 + k) & (np.abs(y) < 9.4 + k) & (z >= 1) & (z < 13), "opt_iron")
        m.fill((np.abs(x) < 12.2 + k) & (np.abs(y) < 7.6 + k) & (z >= 9) & (z < 13), 0)
        for i, (cx, cy, r) in enumerate(((-9, 3, 5), (-2, -3, 5.6), (7, 3, 5.2), (1, 5, 4.4), (-9, -4, 4.4), (10, -4, 4.6))):
            q = np.abs(x - cx) + np.abs(y - cy) * 1.1 + np.abs(z - 10.5) * 1.5
            m.fill((q < r * 1.3) & (z >= 8), ("ter_basalt", "rock3", "rusty")[i % 3])
        m.fill((np.abs(x) < 16.6) & (np.abs(y) < 12) & ((np.abs(x) > 14) | (np.abs(y) > 9.6)) & (z >= 12) & (z < 14), "opt_yellow2")
        for cx in (-9, 9):
            block(m, cx, 0, 4, 21, 0, 2, "gunmetal2", 0, soft=0)
        return m
    m = model(*LONG)                          # cast billets on two bearers
    for cx in (-15, 15):
        block(m, cx, 0, 4, 19, 0, 3, "gunmetal2", 0, soft=0)
    for k, c in enumerate((-5.8, 0, 5.8)):
        block(m, (k - 1) * 0.8, c, 46, 5, 3, 8.4, "opt_iron2" if k % 2 else "copper", 0, soft=1)
    for k, c in enumerate((-2.9, 2.9)):
        block(m, k * 1.6 - 0.8, c, 44, 5, 8.4, 13.8, "opt_iron2" if k else "rusty", 0, soft=1)
    x, y, z = m._grid()
    for cx in (-12, 12):                      # strapped down
        w = np.where(z < 8.6, 9.2, 6.2)
        m.fill((np.abs(x - cx) < 1) & (np.abs(y) < w) & (z >= 3) & (z < 14.6) & (m.g == 0), "opt_yellow2")
    return m


def nest(sq):
    """What the Vharr leave lying: nothing here was made by hand."""
    m = model(*(SQUARE if sq else LONG))
    m.book = "nest"
    x, y, z = m._grid()
    n = N.noise(m, 7, 211 + sq)
    if sq:                                    # a cast shell, sunk in the floor
        d = (x / 15.5) ** 2 + (y / 11.4) ** 2 + (z / 13.5) ** 2 + (n - 0.5) * 0.18
        N.scales(m, d <= 1, np.arctan2(y, x) * 11, z * 0.8 + np.hypot(x, y) * 0.55, 4.6, 31)
        m.fill((np.abs(x) < 1.2) & (d <= 1.12) & (d > 0.86) & (z > 3), "vn_bone")
        m.fill((x / 17) ** 2 + (y / 13) ** 2 + (z / 3.4) ** 2 + (n - 0.5) * 0.6 < 1, "vn_flesh")
        N.flesh(m, 214, 5)
        return m
    arch = 4.5 + 3.0 * np.cos(x * 0.12)       # a root as thick as a body, ribbed with bone, across the way
    d = np.hypot((y - 1.6 * np.sin(x * 0.16)) / 8.0, (z - arch * 0.8) / 8.2) + (n - 0.5) * 0.2
    m.fill((d <= 1) & (np.abs(x) < 23.6), "vn_flesh")
    m.fill((np.abs(x) > 17) & (np.hypot(y / 10.0, z / 5.5) + (n - 0.5) * 0.4 < 1) & (np.abs(x) < 24.4), "vn_flesh")
    N.flesh(m, 217, 6, 0.8)
    for c in (-14, -5, 5, 14):
        m.fill((np.abs(x - c - (z - 6) * 0.12) < 1.1) & (d <= 1.13) & (d > 0.8) & (z > 2), "vn_bone")
    return m


def store(sq):
    if sq:                                    # two lidded tubs, roped together
        m = model(*SQUARE)
        x, y, z = m._grid()
        for cx, mat in ((-8.4, "steel2"), (8.4, "gunmetal")):
            block(m, cx, 0, 14.6, 21, 0, 11.5, mat, 0, soft=0)
            block(m, cx, 0, 16, 23, 10, 13.6, "wood_warm2", 0, "wood_warm")
            m.fill((np.abs(x - cx) < 3) & (y < -10) & (y > -11.6) & (np.abs(z - 6) < 1.2), "fabric_oat")
        m.fill((np.abs(y - 5) < 0.9) & (np.abs(x) < 16.6) & (z >= 13) & (z < 14.6), "ter_sand")
        return m
    m = model(*LONG)                          # a flat dolly of taped boxes
    x, y, z = m._grid()
    block(m, 0, 0, 46, 18, 2.6, 4.6, "gunmetal", 0, soft=0)
    for cx in (-17, 17):
        for cy in (-6.4, 6.4):
            m.fill((np.hypot(x - cx, z - 1.8) < 1.9) & (np.abs(y - cy) < 1.4), "dark")
    for cx, w, h, a in ((-15, 14, 9, 1), (0.4, 14.6, 8, -1.5), (15.4, 13, 9.4, 1)):
        block(m, cx, 0, w, 15.4, 4.6, 4.6 + h, "wood_warm", a, soft=0.6)
        u, v, zz = local(m, cx, 0, a)
        m.fill((np.abs(u) < 1.5) & (np.abs(v) < 8.4) & (m.g != 0) & (zz >= 4.6) & ((zz >= 3.4 + h) | (v < -6.6)), "fabric_oat2")
    return m


THEMES = {"derelict": derelict, "facility": facility, "bunker": bunker, "prison": prison, "cave": cave, "outpost": outpost,
          "roofs": roofs, "top": top, "refinery": refinery, "nest": nest, "store": store, "street": street}
MODELS = {"vx_int_low_%s_%d" % (k, s): (lambda f=f, s=s: f(s)) for k, f in THEMES.items() for s in (0, 1)}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    fast = "--fast" in sys.argv
    for n in [k for k in MODELS if not args or k in args]:
        man = MODELS[n]().export(n, blend=not fast, preview=not fast)
        print(n, man["w"], man["h"], man["depth"])


if __name__ == "__main__":
    main()
