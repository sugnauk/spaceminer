"""Galaxy at Large cyberpunk CAPITAL CITY kit (v0.94): neon megatowers, the
arcology landmark, open shop shells, the park (holo fountain, monuments,
glow trees), the mag-train (car, rail, platform canopy), the spaceport
(terminal block, departures board, ground vehicles) and undercity clutter.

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


def build_fountain():
    """The park's holo fountain: stepped basins of glowing water round a
    spire carrying a holo ring."""
    m = V.Model(96, 80, 44)
    L = KL.Lights()
    X, Y = K.xy(m)
    r = np.sqrt((X / 1.0) ** 2 + (Y / 0.83) ** 2)
    for (r0, z1, mat) in ((47, 3, "gunmetal2"), (44, 4, "steel2"), (42, 2, "cyan_dim"), (30, 6, "gunmetal"), (27, 4, "cyan_dim"), (14, 9, "gunmetal2"), (11, 7, "teal_glow_dim")):
        mask = r <= r0
        for (i, j) in zip(*np.nonzero(mask)):
            m.g[i, j, :z1] = np.where(m.g[i, j, :z1] == 0, M[mat], m.g[i, j, :z1])
            m.g[i, j, z1 - 1] = M[mat]
            m.g[i, j, z1:] = 0
    # ripples
    for (i, j) in zip(*np.nonzero((r > 31) & (r < 41) & (np.abs(np.sin(r * 0.9)) > 0.8))):
        m.g[i, j, 1] = M["helix_glow"]
    m.cylinder((0, 0, 7), 3, 26, "z", "gunmetal", r2=1.5)
    # holo ring floating round the spire
    for a in np.linspace(0, math.tau, 80, endpoint=False):
        K.vox(m, 12 * math.cos(a), 10 * math.sin(a), 30 + int(2 * math.sin(a * 3)), "cyan")
    L.add(m, 0, 0, 34, "helix_glow")
    for a in range(8):
        L.add(m, 44 * math.cos(a * math.tau / 8), 36 * math.sin(a * math.tau / 8), 4, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_monument():
    """A founders' monument: stepped plinth, an angular obelisk with neon
    seams and a holo crest at the top."""
    m = V.Model(32, 32, 84)
    L = KL.Lights()
    m.box(-16, -16, 0, 16, 16, 3, "gunmetal2")
    m.box(-12, -12, 3, 12, 12, 7, "gunmetal")
    m.box(-12, -12, 6, 12, -11, 7, "lamp_amber")
    for z in range(7, 76):
        s = 7 - (z - 7) * 0.075
        m.box(-s, -s, z, s, s, z + 1, "umbra_black")
        K.vox(m, -s + 0.5, -s + 0.5, z, "lamp_amber")
        K.vox(m, s - 0.5, -s + 0.5, z, "lamp_amber")
    m.ellipsoid((0, 0, 79), (4, 4, 4), "helix_glow")
    L.add(m, 0, 0, 82, "helix_glow")
    for (x, y) in ((-14, -14), (14, -14), (-14, 14), (14, 14)):
        L.add(m, x, y, 3, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_glowtree():
    """A park tree with bioluminescent leaves (teal and violet)."""
    m = V.Model(28, 28, 40)
    L = KL.Lights()
    rnd = random.Random(5)
    m.box(-6, -6, 0, 6, 6, 3, "gunmetal2")
    m.box(-6, -6, 2, 6, -5, 3, "cyan_dim")
    m.cylinder((0, 0, 3), 1.6, 18, "z", "bark2")
    for k in range(14):
        c = (rnd.uniform(-7, 7), rnd.uniform(-7, 7), rnd.uniform(20, 32))
        rr = rnd.uniform(4, 7)
        m.ellipsoid(c, (rr, rr, rr * 0.8), "teal_glow_dim" if k % 3 else "umbra_violet")
    for k in range(18):
        K.vox(m, rnd.uniform(-10, 10), rnd.uniform(-10, 10), rnd.randint(22, 34), "teal_glow" if k % 2 else "umbra_seam")
    L.top(m, 0, 0, "teal_glow")
    L.finish(m, beacon=False)
    return m


def build_billboard():
    """A holo advert pillar: a slim mast carrying a bright tilted panel."""
    rnd = np.random.RandomState(11)
    m = V.Model(36, 12, 54)
    L = KL.Lights()
    m.box(-5, -4, 0, 5, 4, 3, "gunmetal2")
    m.box(-1.5, -1.5, 3, 1.5, 1.5, 34, "gunmetal")
    cols = ["umbra_seam", "cyan", "red_glow", "lamp_amber"]
    for z in range(32, 52):
        for x in range(-17, 17):
            edge = z in (32, 51) or x in (-17, 16)
            r = rnd.rand()
            band = cols[(z // 5) % len(cols)]
            mat = "cyan" if edge else (band if r < 0.6 else "dark")
            K.vox(m, x + 0.5, -1.5, z, mat)
            K.vox(m, x + 0.5, -0.5, z, "gunmetal2")
    L.add(m, -16.5, -1.5, 51, "cyan")
    L.add(m, 16.5, -1.5, 51, "cyan")
    L.finish(m, beacon=False)
    return m


def build_neonpost():
    """Street light: a dark post with a neon ring head."""
    m = V.Model(10, 10, 40)
    L = KL.Lights()
    m.box(-2.5, -2.5, 0, 2.5, 2.5, 2, "gunmetal2")
    m.box(-1, -1, 2, 1, 1, 34, "gunmetal")
    for a in np.linspace(0, math.tau, 24, endpoint=False):
        K.vox(m, 4 * math.cos(a), 4 * math.sin(a), 34, "cyan")
    m.box(-1.5, -1.5, 34, 1.5, 1.5, 37, "lamp_white")
    L.add(m, 0, 0, 37, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_bench():
    m = V.Model(28, 10, 8)
    m.box(-14, -3, 0, -11, 3, 4, "gunmetal")
    m.box(11, -3, 0, 14, 3, 4, "gunmetal")
    m.box(-14, -3, 4, 14, 3, 5, "gunmetal2")
    m.box(-14, 2, 5, 14, 3, 8, "gunmetal2")
    m.box(-14, -3, 4, 14, -2, 5, "cyan_dim")
    return m


def build_foodcart():
    m = V.Model(30, 16, 22)
    L = KL.Lights()
    m.box(-13, -6, 2, 13, 6, 10, "gunmetal2")
    for x in (-10, 10):
        m.cylinder((x, -6, 2), 2, 12, "y", "dark")
    m.box(-13, -6, 9, 13, -5, 10, "lamp_amber")
    m.box(-12, -2, 10, 12, 6, 12, "steel2")
    m.box(-1, 2, 10, 1, 4, 20, "gunmetal")
    m.box(-15, -7, 20, 15, 7, 21, "umbra_violet")
    m.box(-15, -7, 20, 15, -6, 21, "umbra_seam")
    L.add(m, 0, -6.5, 9, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_train():
    """A mag-train car: sleek nose, a long glazed side, neon underglow."""
    m = V.Model(120, 22, 20)
    L = KL.Lights()
    X, Y = K.xy(m)
    body = (np.abs(Y) < 9) & (X > -58) & (X < 58)
    nose = np.clip((X - 40) / 18.0, 0, 1)
    for (i, j) in zip(*np.nonzero(body)):
        x, y = X[i, j], Y[i, j]
        h = int(17 - nose[i, j] * 9 - (abs(y) / 9.0) ** 3 * 4)
        if abs(y) > 9 - nose[i, j] * 5:
            continue
        m.g[i, j, 3:h] = M["helix_white"]
        m.g[i, j, h - 1] = M["helix_white2"]
    # windows along the south side, a violet stripe under them
    for x in range(-54, 46):
        for z in range(9, 14):
            if x % 7 != 0:
                K.vox(m, x + 0.5, -8.5, z, "window")
        K.vox(m, x + 0.5, -8.5, 7, "umbra_seam")
        K.vox(m, x + 0.5, -8.5, 4, "cyan")
    m.box(-58, -6, 0, 58, 6, 3, "gunmetal2")
    for x in range(-50, 50, 12):
        L.add(m, x, -8.5, 4, "cyan")
    L.add(m, 56, 0, 8, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_rail():
    """One 4-tile span of mag-rail: a low guideway with a glowing spine."""
    m = V.Model(64, 18, 6)
    m.box(-32, -9, 0, 32, 9, 3, "gunmetal2")
    m.box(-32, -3, 3, 32, 3, 5, "steel2")
    m.box(-32, -0.5, 5, 32, 0.5, 6, "umbra_seam")
    for x in range(-32, 32, 8):
        m.box(x, -9, 0, x + 1, 9, 4, "gunmetal")
    return m


def build_canopy():
    """Mag-train platform canopy: a long roof on slim posts, lit underside
    strips and a station sign on the south edge."""
    m = V.Model(96, 24, 40)
    L = KL.Lights()
    for x in (-44, -15, 15, 44):
        m.box(x - 1.5, 6, 0, x + 1.5, 9, 34, "gunmetal")
    # roof slab, the south edge lower so it reads from the camera
    for j in range(24):
        y = -12 + j
        z0 = 32 + j // 6
        m.box(-48, y, z0, 48, y + 1, z0 + 2, "gunmetal2")
    m.box(-48, -12, 31, 48, -11, 33, "umbra_seam")
    m.box(-18, -12, 34, 18, -11, 39, "dark")
    m.box(-18, -12, 34, 18, -11, 35, "umbra_seam")
    m.box(-18, -12, 38, 18, -11, 39, "umbra_seam")
    for x in range(-15, 15, 3):
        K.vox(m, x + 0.5, -11.5, 36, "lamp_white")
    for x in (-36, 0, 36):
        L.add(m, x, -11.5, 31, "lamp_white")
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


def build_departures():
    """Holo departures board on two legs, for the terminal hall."""
    rnd = np.random.RandomState(31)
    m = V.Model(80, 10, 46)
    L = KL.Lights()
    for x in (-30, 28):
        m.box(x, -2, 0, x + 2, 2, 22, "gunmetal")
    m.box(-40, -3, 22, 40, 3, 46, "gunmetal2")
    for z in range(24, 44):
        for x in range(-38, 38):
            line = (z - 24) % 4
            mat = "dark"
            if line and rnd.rand() < 0.7:
                mat = "lamp_amber" if x < -10 else ("cyan" if x < 20 else ("green_glow" if rnd.rand() < 0.6 else "red_glow"))
            K.vox(m, x + 0.5, -2.5, z, mat)
    L.add(m, 0, -2.5, 45, "cyan")
    L.finish(m, beacon=False)
    return m


def build_fueltruck():
    m = V.Model(36, 16, 14)
    L = KL.Lights()
    m.box(-17, -6, 2, 17, 6, 4, "gunmetal2")
    for x in (-12, -4, 10):
        for y in (-6, 5):
            m.box(x - 2, y, 0, x + 2, y + 1, 4, "dark")
    m.box(8, -6, 4, 17, 6, 12, "opt_yellow")
    m.box(15, -5, 7, 17, 5, 11, "glass")
    m.cylinder((-16, 0, 8), 5, 22, "x", "white2")
    m.box(-16, -0.5, 13, 6, 0.5, 14, "steel2")
    L.add(m, 17, -5, 6, "lamp_white")
    L.add(m, 17, 4, 6, "lamp_white")
    L.add(m, 12, 0, 12, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_crawler():
    """Cargo crawler: a low tracked loader with a container on its back."""
    m = V.Model(36, 20, 16)
    L = KL.Lights()
    for y in (-9, 6):
        m.box(-16, y, 0, 16, y + 3, 4, "dark")
    m.box(-16, -7, 3, 16, 7, 5, "gunmetal2")
    m.box(-14, -7, 5, 8, 7, 14, "blue")
    m.box(-14, -7, 13, 8, 7, 14, "blue2")
    m.box(10, -6, 5, 16, 6, 11, "gunmetal")
    m.box(14, -5, 8, 16, 5, 10, "glass")
    L.add(m, 16, 0, 11, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_vent():
    """Undercity block: a low vent housing with glowing grille and pipes."""
    m = V.Model(40, 24, 14)
    L = KL.Lights()
    m.box(-20, -12, 0, 20, 12, 8, "gunmetal2")
    K.vent_grille(m, -16, -9, 4, 9, 8, glow="red_glow_dim")
    m.box(8, -8, 8, 16, 8, 12, "gunmetal")
    K.pipe_x(m, -20, 20, 10, 3)
    m.box(-20, -12, 7, 20, -11, 8, "umbra_seam")
    L.add(m, 12, -8, 12, "lamp_red")
    L.finish(m, beacon=False)
    return m


def build_barrier():
    """A low neon crash barrier, one tile long."""
    m = V.Model(16, 6, 8)
    m.box(-8, -2, 0, 8, 2, 6, "gunmetal2")
    m.box(-8, -2, 5, 8, -1, 6, "lamp_amber")
    m.box(-8, -2, 2, 8, -1, 3, "hazard")
    return m


def build_rail_y():
    """Yellow safety railing, one tile long, for terrace edges and stairs."""
    m = V.Model(16, 3, 14)
    for x in (-8, -1, 6):
        m.box(x, -1.5, 0, x + 2, 1.5, 12, "steel2")
    m.box(-8, -1.5, 11, 8, 1.5, 13, "opt_yellow")
    m.box(-8, -1.5, 6, 8, 1.5, 7, "opt_yellow2")
    return m


def build_rail_y_side():
    m = V.Model(3, 16, 14)
    for y in (-8, -1, 6):
        m.box(-1.5, y, 0, 1.5, y + 2, 12, "steel2")
    m.box(-1.5, -8, 11, 1.5, 8, 13, "opt_yellow")
    m.box(-1.5, -8, 6, 1.5, 8, 7, "opt_yellow2")
    return m


def build_ac():
    """Wall air-conditioner box with a fan grille and a drip pipe."""
    m = V.Model(16, 10, 14)
    m.box(-8, -5, 0, 8, 5, 12, "white2")
    m.box(-8, -5, 11, 8, 5, 12, "white")
    for a in np.linspace(0, math.tau, 20, endpoint=False):
        K.vox(m, -2 + 4 * math.cos(a), -4.5, int(6 + 4 * math.sin(a)), "gunmetal")
    m.box(-2.5, -5, 5, -1.5, -4, 7, "dark")
    m.box(5, -5, 0, 6, -4, 10, "pipe")
    return m


def build_sign_v():
    """Vertical neon shop sign on a bracket, glyph blocks down its face."""
    rnd = np.random.RandomState(41)
    m = V.Model(10, 6, 44)
    L = KL.Lights()
    m.box(-1, -1, 0, 1, 1, 10, "gunmetal")
    m.box(-5, -3, 10, 5, 3, 44, "dark")
    col = ["red_glow", "cyan", "umbra_seam", "lamp_amber"]
    for z in range(12, 42):
        for x in range(-4, 4):
            e = x in (-4, 3) or z in (12, 41)
            g = (z - 12) % 6 < 4 and rnd.rand() < 0.6
            if e or g:
                K.vox(m, x + 0.5, -2.5, z, col[(z // 6) % 4] if not e else "cyan")
    L.add(m, 0, -2.5, 40, "cyan")
    L.finish(m, beacon=False)
    return m


def build_door():
    """A doorway set against a wall: dark recess, lit frame, a small sign."""
    m = V.Model(24, 6, 30)
    L = KL.Lights()
    m.box(-12, -1, 0, 12, 3, 30, "gunmetal2")
    m.box(-7, -3, 0, 7, 3, 22, "dark")
    m.box(-8, -3, 0, -7, -2, 23, "cyan_dim")
    m.box(7, -3, 0, 8, -2, 23, "cyan_dim")
    m.box(-8, -3, 22, 8, -2, 23, "cyan_dim")
    m.box(-5, -3, 24, 5, -2, 28, "lamp_amber")
    m.box(-12, -3, 0, -10, 3, 30, "steel2")
    L.add(m, 0, -2.5, 27, "lamp_amber")
    L.finish(m, beacon=False)
    return m


def build_stall():
    """A street stall: striped awning over a crate counter."""
    m = V.Model(30, 18, 26)
    L = KL.Lights()
    m.box(-13, -6, 0, 13, 4, 9, "rusty")
    m.box(-13, -6, 8, 13, -5, 9, "lamp_amber")
    for x in (-14, 13):
        m.box(x, 4, 0, x + 1, 5, 24, "steel2")
    for j in range(16):
        y = -8 + j
        z = 24 - j // 4
        for x in range(-15, 15):
            K.vox(m, x + 0.5, y + 0.5, z, "red" if (x // 3) % 2 else "white2")
    m.box(-11, -4, 9, -5, 2, 12, "green_glow_dim")
    m.box(-3, -4, 9, 3, 2, 11, "ochre")
    m.box(5, -4, 9, 11, 2, 12, "teal")
    L.add(m, 0, -7.5, 21, "lamp_white")
    L.finish(m, beacon=False)
    return m


def build_pipes_wall():
    """A run of pipes and a junction box, to stand against a wall."""
    m = V.Model(48, 6, 22)
    for (z, mat) in ((4, "pipe"), (8, "copper"), (17, "pipe")):
        m.box(-24, -2, z, 24, 1, z + 2, mat)
    for x in (-16, 4, 20):
        m.box(x, -2.5, 3, x + 2, 1.5, 20, "steel2")
    m.box(-6, -3, 10, 2, 1, 18, "gunmetal")
    m.box(-5, -3, 14, -3, -2, 16, "lamp_green")
    return m


MODELS = {
    "vx_city_tower_0": build_tower_0,
    "vx_city_tower_1": build_tower_1,
    "vx_city_tower_2": build_tower_2,
    "vx_city_tower_3": build_tower_3,
    "vx_city_arcology": build_arcology,
    "vx_city_shop_shell": build_shop_shell,
    "vx_city_fountain": build_fountain,
    "vx_city_monument": build_monument,
    "vx_city_glowtree": build_glowtree,
    "vx_city_billboard": build_billboard,
    "vx_city_neonpost": build_neonpost,
    "vx_city_bench": build_bench,
    "vx_city_foodcart": build_foodcart,
    "vx_city_train": build_train,
    "vx_city_rail": build_rail,
    "vx_city_canopy": build_canopy,
    "vx_city_terminal": build_terminal,
    "vx_city_ctower": build_ctower,
    "vx_city_departures": build_departures,
    "vx_city_fueltruck": build_fueltruck,
    "vx_city_crawler": build_crawler,
    "vx_city_vent": build_vent,
    "vx_city_barrier": build_barrier,
    "vx_city_rail_y": build_rail_y,
    "vx_city_rail_y_side": build_rail_y_side,
    "vx_city_ac": build_ac,
    "vx_city_sign_v": build_sign_v,
    "vx_city_door": build_door,
    "vx_city_stall": build_stall,
    "vx_city_pipes_wall": build_pipes_wall,
}


def resolve(a):
    if a in MODELS:
        return a
    if "vx_city_" + a in MODELS:
        return "vx_city_" + a
    sys.exit("unknown model %s (choose from %s)" % (a, ", ".join(MODELS)))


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
