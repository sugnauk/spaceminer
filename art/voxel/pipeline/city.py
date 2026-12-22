"""Galaxy at Large cyberpunk CAPITAL CITY kit (v0.94): the big buildings: neon
megatowers, the arcology landmark, open shop shells, the spaceport's terminal
block and control tower. They keep the coarse voxel: in fine ones their
sheets would be wider than a texture may be. Everything on the street (park,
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
NEONS = ["cyan", "umbra_seam", "red_glow", "lamp_amber", "teal_glow", "green_glow", "helix_glow"]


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


def tower(seed, w, d, h):
    rnd = np.random.RandomState(seed)
    m = V.Model(w, d, h)
    L = KL.Lights()
    neon = NEONS[seed % len(NEONS)]
    neon2 = NEONS[(seed * 3 + 1) % len(NEONS)]
    hw, hd = w / 2.0, d / 2.0
    # plinth
    m.box(-hw, -hd, 0, hw, hd, 6, "gunmetal2")
    m.box(-hw, -hd, 5, hw, -hd + 1, 6, neon)
    # stepped body: up to three setbacks
    tiers = 2 + seed % 2
    x0, y0, x1, y1 = -hw + 2, -hd + 2, hw - 2, hd - 2
    z = 6
    for t in range(tiers):
        top = int(6 + (h - 14) * (t + 1) / tiers)
        m.box(x0, y0, z, x1, y1, top, "umbra_black" if t % 2 == 0 else "gunmetal2")
        window_bands(m, x0, x1, y0, z + 1, top - 1, rnd)
        # side faces get windows too (the camera sees a little of them)
        for x in (x0, x1 - 1):
            for zz in range(z + 1, top - 1):
                if zz % 3 and rnd.rand() < 0.3:
                    for yy in range(int(y0), int(y1)):
                        if rnd.rand() < 0.35:
                            K.vox(m, x + 0.5, yy + 0.5, zz, "window_dim")
        neon_edges(m, x0, y0, x1, y1, z, top, neon if t % 2 == 0 else neon2)
        m.box(x0, y0, top - 1, x1, y1, top, neon2)          # a glowing cornice
        roof = K.rect_mask(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1)
        K.greebles(m, roof, top, 6 + t * 2, seed=seed + t, mats=("gunmetal", "steel2", "pipe", "gunmetal2"))
        z = top
        dx = (x1 - x0) * 0.16
        dy = (y1 - y0) * 0.14
        x0, x1 = x0 + dx, x1 - dx
        y0, y1 = y0 + dy * 0.4, y1 - dy * 1.6
    # a big holo sign on the camera face, part way up
    sz0 = int(h * (0.35 + 0.15 * (seed % 3)))
    sw = max(6, int(w * 0.32))
    sx = -hw + 4 + (seed * 7) % max(1, int(w - sw - 8))
    sign = NEONS[(seed + 2) % len(NEONS)]
    for zz in range(sz0, min(h - 2, sz0 + 12)):
        for xx in range(int(sx), int(sx + sw)):
            edge = zz in (sz0, sz0 + 11) or xx in (int(sx), int(sx + sw) - 1)
            fill = rnd.rand() < 0.55
            mat = sign if edge else (sign if fill else "dark")
            K.vox(m, xx + 0.5, -hd + 0.5, zz, mat)
            K.vox(m, xx + 0.5, -hd + 1.5, zz, "dark")
    # rooftop mast with a red light
    K.antenna(m, 0, 0, z, min(h, z + 8), tip="lamp_red")
    L.top(m, 0, 0, "lamp_red")
    L.add(m, -hw + 0.5, -hd + 0.5, 6, neon)
    L.add(m, hw - 0.5, -hd + 0.5, 6, neon)
    L.finish(m, beacon=True)
    return m


def build_tower_0():
    return tower(1, 48, 34, 150)


def build_tower_1():
    return tower(2, 40, 30, 120)


def build_tower_2():
    return tower(3, 56, 36, 170)


def build_tower_3():
    return tower(4, 34, 28, 100)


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


def build_terminal():
    """The spaceport terminal block behind the grand hall: a wide glass
    front, the control tower rising from its west wing."""
    rnd = np.random.RandomState(21)
    m = V.Model(200, 40, 60)
    L = KL.Lights()
    m.box(-100, -20, 0, 100, 20, 38, "gunmetal2")
    window_bands(m, -98, 98, -20, 2, 36, rnd, lit=("cyan_dim", "window_dim"), body="glass", every=5)
    m.box(-100, -20, 37, 100, -19, 38, "cyan")
    neon_edges(m, -100, -20, 100, 20, 0, 38, "cyan")
    roof = K.rect_mask(m, -98, -18, 98, 18)
    K.greebles(m, roof, 38, 30, seed=7, mats=("gunmetal", "steel2", "pipe", "gunmetal2"))
    # a big sign over the middle of the front
    m.box(-40, -20, 40, 40, -18, 56, "dark")
    m.box(-40, -20, 40, 40, -19, 41, "lamp_amber")
    m.box(-40, -20, 55, 40, -19, 56, "lamp_amber")
    for x in range(-36, 36, 4):
        m.box(x, -20, 44, x + 3, -19, 52, "lamp_amber" if (x // 4) % 3 else "cyan")
    m.box(-40, -2, 38, 40, 2, 56, "gunmetal")
    L.add(m, -98, -19.5, 37, "cyan")
    L.add(m, 98, -19.5, 37, "cyan")
    L.finish(m, beacon=True)
    return m


def build_ctower():
    """The spaceport control tower: a tapering shaft and a glazed cab."""
    m = V.Model(40, 40, 140)
    L = KL.Lights()
    m.box(-12, -12, 0, 12, 12, 6, "gunmetal2")
    m.box(-12, -12, 5, 12, -11, 6, "cyan")
    m.cylinder((0, 0, 6), 9, 94, "z", "umbra_black", r2=6)
    for z in range(10, 98, 6):
        K.vox(m, 0.5, -8.5 + z * 0.03, z, "cyan")
    m.cylinder((0, 0, 100), 15, 12, "z", "gunmetal2", r2=18)
    for a in np.linspace(0, math.tau, 72, endpoint=False):
        for z in range(103, 111):
            K.vox(m, 17 * math.cos(a), 17 * math.sin(a), z, "glass" if z % 3 else "cyan")
    m.cylinder((0, 0, 112), 6, 24, "z", "gunmetal", r2=1)
    L.top(m, 0, 0, "lamp_red")
    L.finish(m, beacon=True)
    return m


MODELS = {
    "vx_city_tower_0": build_tower_0,
    "vx_city_tower_1": build_tower_1,
    "vx_city_tower_2": build_tower_2,
    "vx_city_tower_3": build_tower_3,
    "vx_city_arcology": build_arcology,
    "vx_city_shop_shell": build_shop_shell,
    "vx_city_terminal": build_terminal,
    "vx_city_ctower": build_ctower,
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
