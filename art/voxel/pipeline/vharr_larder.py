"""The Larder, the Vharr's prison (stations/larder*.gd): a wall of wax comb with
people sealed in it, and what the nest keeps beside it. vx_vl_*. It shares its
flesh, shell and eggs with the ordinary nest (vharr_nest.py, book "nest").

    python3 art/voxel/pipeline/vharr_larder.py [name ...] [--fast]     then import in Godot

floor_00 .. _33                 black resin laid in six-sided cells, four tiles by four, joining up
cell(_v2,_v3), cell_empty, cell_torn   one big cell of the comb: someone in it, nobody, and the one you tore open
comb(_v2.._v4)                  the small cells round them, as a wall
feeder, drip                    the trunk that feeds you, a pool of what it drips
seat                            bone fingers over a bed: where they take your blood
musk, musk_dry                  a scent gland, full and wrung out
skin(_v2)                       a shed Vharr skin, standing empty
vat                             a growth vat with somebody your shape in it
double, _w0.._w3, _s0, _s1, _p0, _p1      what they grew from your blood: standing, running, its claw back and across, beating on a door
strand(_v2), strand_end         a tendon that holds a ship down, and one burnt through
"""
import random
import sys

import numpy as np

from vharr_nest import M, blob, curve, flesh, grid, new, noise, scales, tube
from prison_ship import flat
from vharr_nest import vat

MODELS = {}


def also(name, fn, n):
    for k in range(n):
        MODELS["vx_vl_" + name + ("" if k == 0 else "_v%d" % (k + 1))] = (lambda k=k: fn(k))


def hexes(u, v, w, h):
    """Six-sided cells, points up, w across and h from row to row: how near the
    rim you are (1 on it, 0 in the middle) and a number for each cell."""
    s = h / 0.75                                                 # point to point
    best = np.full(u.shape, 9.0)
    who = np.zeros(u.shape, int)
    r0 = np.floor(v / h).astype(int)
    for dr in (-1, 0, 1, 2):
        r = r0 + dr
        off = 0.5 * np.mod(r, 2)
        c = np.round(u / w - off)
        x = np.abs(u - (c + off) * w) / (w / 2)
        y = np.abs(v - r * h) / (s / 2)
        d = np.maximum(x, y + x * 0.5)
        near = d < best
        best = np.where(near, d, best)
        who = np.where(near, r * 977 + c.astype(int), who)
    return best, who


def _wrapped(who, seed, cols, rows):
    """A random number per cell that repeats with the floor."""
    r = np.floor_divide(who + 400, 977)
    c = who - r * 977
    return np.random.default_rng(seed).random((rows, cols))[np.mod(r, rows), np.mod(c, cols)]


LEAN = 0.75


def tip(m):
    """Tip a wall back, so that it faces the camera and not the floor."""
    sx, sy, sz = m.g.shape
    more = int(sz * LEAN) + 1
    o = new(sx // 2, (sy + more + 1) // 2, sz // 2)
    for z in range(sz):
        a = int(z * LEAN)
        o.g[:sx, a:a + sy, z] = m.g[:, :, z]
    return o


def floor(i, j):
    n = 128                                                      # half voxels: 64 world voxels
    x, y = np.meshgrid(np.arange(n) * 0.5, np.arange(n) * 0.5, indexing="ij")
    d, who = hexes(x, y, 16.0, 16.0)
    a = _wrapped(who, 3, 4, 4)
    from vharr_nest import _wrap
    w1, w2 = _wrap(n, 21, 61), _wrap(n, 9, 62)
    c = np.full((n, n), M["vn_shell"], np.uint8)
    c[(a > 0.5) ^ (w2 > 0.6)] = M["vn_shell2"]
    seam = (d > 0.84 + 0.08 * w2) & (w1 > 0.42)
    c[(d > 0.74) & (w1 > 0.36)] = M["vn_deep"]
    c[seam] = M["vn_edge"]
    c[seam & (w1 > 0.60)] = M["vn_resin2"]
    h = np.where(seam, 3, 2)
    m = flat(3)
    q = (slice(i * 32, i * 32 + 32), slice(j * 32, j * 32 + 32))
    for z in range(3):
        m.g[:, :, z][h[q] > z] = c[q][h[q] > z]
    return m


for _i in range(4):
    for _j in range(4):
        MODELS["vx_vl_floor_%d%d" % (_i, _j)] = lambda i=_i, j=_j: floor(i, j)


def _hex(X, Z, cz, r):
    x, z = np.abs(X) / r, np.abs(Z - cz) / r
    return np.maximum(x / 0.88, z + x * 0.52)


def cell(k):
    """k 0..2: someone in it; 3: empty; 4: torn open, with the skin of it down
    the front and over the floor."""
    m = new(46, 30, 50)
    X, Y, Z = grid(m)
    n = noise(m, 6, 40 + k)
    d = _hex(X, Z, 24, 23.0) + (n - 0.5) * 0.05
    back = Y > 9
    m.fill((d < 1.0) & (Y > -7 + 2.0 * n), "vn_resin2")
    m.fill((d < 1.0) & (Y > -7) & (n > 0.6), "vn_resin")
    m.fill((d > 0.78) & (d < 0.90) & (Y < -5) & (n > 0.44), "vn_resin")
    m.fill((d < 0.80) & ~back, 0)
    m.fill((d < 0.80) & back & (Y < 11), "vn_deep")
    m.fill((d < 0.80) & back & (Y < 11) & (n > 0.62), "vn_shell2")
    rnd = random.Random(60 + k)
    if k < 3:
        lean = (-0.05, 0.07, 0.0)[k]
        x = X - lean * (Z - 20) - (0, 1, -1)[k]
        suit = ("steel2", "opt_iron", "ter_sand")[k]
        for s in (-1, 1):
            m.fill(((x - s * 2.6) ** 2 + (Y - 0) ** 2 < 5.2) & (Z > 6) & (Z < 16), suit)             # legs
            tube(m, [(s * 5.2 + lean * 10, 0, 26), (s * (8.6 - k) + lean * 4, -1, 20), (s * (7.6 if k != 1 else 3.4), -2.4, 13 + 2 * k)], 1.7, suit)
        m.fill((x / 5.4) ** 2 + (Y / 3.4) ** 2 + ((Z - 21) / 7.6) ** 2 < 1, suit)
        m.fill(((x / 5.6) ** 2 + (Y / 3.6) ** 2 + ((Z - 21) / 7.8) ** 2 < 1) & (np.abs(Z - 17) < 0.8), "gunmetal")
        hx = x - (0.8, -1.4, 0.4)[k]
        head = (hx / 3.6) ** 2 + ((Y + 1) / 3.6) ** 2 + ((Z - 31.0) / 3.9) ** 2
        m.fill(head < 1, "white2")
        m.fill((head < 1.06) & (Y < -3.0) & (np.abs(Z - 31.0) < 1.7), "neon_cyan2")
        for i in range(4):                                       # what holds them
            z = 9 + i * 5.4 + rnd.uniform(-1, 1)
            tube(m, curve((-17, 5, z + rnd.uniform(-6, 6)), (0, -5.6, z - 2), (17, 5, z + rnd.uniform(-6, 6))), 1.2, "vn_resin", 0.9)
            tube(m, curve((-17, 4, z + 1), (0, -6.6, z - 1), (17, 4, z)), 0.45, "vn_resin3")
        sag = Z < 11 + 2.5 * np.sin(X * 0.33 + k) + (n - 0.5) * 6                                    # still sealed at the foot
        m.fill((d < 0.84) & (Y > -6) & (Y < 0) & sag, "vn_resin")
        m.fill((d < 0.84) & (Y > -6) & (Y < -4.8) & sag & (n > 0.56), "vn_resin3")
    else:
        for i in range(6 if k == 4 else 3):
            a = rnd.uniform(-15, 15)
            tube(m, curve((a, -4, 42 - abs(a) * 0.5), (a + 1, 0, 34), (a + rnd.uniform(-2, 2), -3, rnd.uniform(20, 30))), 1.1, "vn_resin", 0.3)
    if k == 4:
        rag = np.abs(X) > 8.5 + 4 * np.sin(Z * 0.5) + (n - 0.5) * 8
        m.fill((d < 0.86) & (Y > -5) & (Y < -3) & (Z < 26) & rag, "vn_resin")
        m.fill((Z < 1.2) & ((X / 15) ** 2 + ((Y + 9) / 7) ** 2 + (n - 0.5) * 0.9 < 1), "vn_resin")
        m.fill((Z < 1.7) & ((X / 11) ** 2 + ((Y + 9) / 5) ** 2 + (n - 0.5) * 1.4 < 0.8), "vn_resin3")
    for i in range(4):                                           # wax run down the outside
        x = rnd.uniform(-17, 17)
        z = 24 + 21 * (1 - abs(x) / 26)
        tube(m, [(x, -6.6, z), (x + rnd.uniform(-1, 1), -7.4, z - rnd.uniform(6, 14))], 1.5, "vn_resin2", 0.8)
    return tip(m)


also("cell", cell, 3)
MODELS["vx_vl_cell_empty"] = lambda: cell(3)
MODELS["vx_vl_cell_torn"] = lambda: cell(4)


def comb(k):
    """A slab of small cells, the odd one lit from behind."""
    m = new(34, 16, 46)
    X, Y, Z = grid(m)
    n = noise(m, 8, 90 + k)
    top = 38 + 5 * np.sin(X * 0.16 + k * 1.7) + (n - 0.5) * 6
    d, who = hexes(X + 40 + k * 3.7, Z + 16, 9.0, 8.2)
    rng = np.random.default_rng(91 + k).random(4096)
    a = rng[np.mod(who, 4096)]
    front = -4 - 2.5 * np.sin(np.clip(Z / 40, 0, 1) * np.pi) + 6 * (np.abs(X) / 17) ** 4
    on = (Z < top) & (Y > front)
    m.fill(on, "vn_resin2")
    m.fill(on & (n > 0.56), "vn_resin")
    face = on & (Y < front + 5)
    m.fill(face & (d < 0.70), 0)
    m.fill(on & (d < 0.70) & (Y >= front + 4) & (Y < front + 6), "vn_deep")
    m.fill(on & (d < 0.70) & (a > 0.60) & (Y >= front + 1.4) & (Y < front + 6), "vn_resin2")      # capped
    m.fill(on & (d < 0.46) & (a > 0.60) & (Y >= front + 1.0) & (Y < front + 6), "vn_resin")
    m.fill(on & (d < 0.60) & (a > 0.94) & (Y >= front + 1.0) & (Y < front + 6), "vn_resin3")
    top_ = on & (Z > top - 2.5) & (n < 0.5)
    m.fill(top_, "vn_shell2")
    return tip(m)


also("comb", comb, 4)


def feeder():
    m = new(60, 44, 62)
    X, Y, Z = grid(m)
    n = noise(m, 7, 120)
    r = 7.5 + 14 * np.clip(1 - Z / 13, 0, 1) ** 2 + 9 * np.clip((Z - 40) / 20, 0, 1) ** 1.6 + (n - 0.5) * 3
    d = np.hypot(X, (Y - 3) * 1.25)
    m.fill(d < r, "vn_flesh")
    flesh(m, 121, 6, 1.6, (1, 1, 0.3))
    for i in range(7):
        a = i * 0.9 + 0.2
        c, s = np.cos(a), np.sin(a)
        tube(m, curve((26 * c, 3 + 17 * s, 0), (9 * c, 3 + 7 * s, 18), (13 * c, 3 + 9 * s, 58)), 2.4, "vn_shell2", 1.4)
    for i, (x, z) in enumerate(((-8, 27), (0, 23), (8, 28), (-4, 34), (5, 36))):
        blob(m, (x, -6.4, z + 5), (2.8, 3, 5), "vn_flesh3", 0.3, 130 + i)
        blob(m, (x, -7.4, z), (3.2, 3.2, 4.2), "vn_yolk")
        blob(m, (x, -7.8, z + 2.4), (3.3, 3.0, 3), "vn_resin3")
    return m


MODELS["vx_vl_feeder"] = feeder


def drip():
    m = new(56, 34, 4)
    X, Y, Z = grid(m)
    n = noise(m, 8, 140)
    e = (X / 26) ** 2 + (Y / 15) ** 2 + (n - 0.5) * 0.7
    m.fill((e < 1) & (Z < 2.0), "vn_flesh2")
    m.fill((e < 0.84) & (Z < 1.5), "vn_resin")
    m.fill((e < 0.84) & (Z >= 1.5), 0)
    m.fill((e < 0.62) & (Z < 1.5), "vn_resin3")
    m.fill((e < 0.62) & (n > 0.62) & (Z < 1.5), "vn_yolk")
    return m


MODELS["vx_vl_drip"] = drip


def seat():
    m = new(46, 40, 46)
    X, Y, Z = grid(m)
    n = noise(m, 6, 150)
    m.fill((X / 13) ** 2 + ((Y + 2) / 15) ** 2 + (Z / 8) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    flesh(m, 151, 6, 1.6)
    m.fill(((X / 7) ** 2 + ((Y + 3) / 12) ** 2 < 1) & (Z > 5.5), 0)
    for s in (-1, 1):
        for i in range(4):
            y = -12 + i * 6.5
            tube(m, curve((s * 13, y, 1), (s * 20, y, 17), (s * 4.5, y, 19 - i)), 1.5, "vn_bone2", 0.5)
            tube(m, curve((s * 13, y - 0.5, 2), (s * 20, y - 0.5, 18), (s * 4.5, y - 0.5, 20 - i)), 0.8, "vn_bone", 0.3)
    tube(m, curve((0, 17, 2), (0, 21, 34), (0, 4, 40)), 3.6, "vn_shell2", 2.0)
    blob(m, (0, 2, 35), (6, 5.4, 7), "vn_heart2")
    blob(m, (0, 1, 34), (5.4, 5.2, 5.6), "vn_heart3", 0.8, 152, 5)
    for i in range(5):
        x = -4 + i * 2
        tube(m, curve((x, 1, 29), (x * 2.2, -3, 20), (x * 1.3, -5 + (i % 2) * 6, 9)), 0.6, "vn_vein2", 0.35)
    return m


MODELS["vx_vl_seat"] = seat


def musk(dry):
    m = new(34, 28, 36)
    X, Y, Z = grid(m)
    n = noise(m, 6, 170)
    m.fill((X / 14) ** 2 + ((Y - 1) / 11) ** 2 + (Z / 6) ** 2 + (n - 0.5) * 0.6 < 1, "vn_flesh")
    flesh(m, 171, 5, 1.0)
    for i, (x, y, z, r) in enumerate(((0, 2, 22, 7.0), (-7.5, 0, 14, 5.2), (7.5, -1, 15, 5.6), (-1, -5, 10, 4.4))):
        k = 0.55 if dry else 1.0
        tube(m, curve((x * 0.3, 2, 1), (x * 1.2, y + 2, z * 0.6), (x, y, z)), 1.6, "vn_flesh3", 1.1)
        blob(m, (x, y, z - (3 if dry else 0)), (r * k, r * k, r * (1.15 if not dry else 0.8)), "vn_flesh3" if dry else "vn_vat2", 0.25, 175 + i)
        if not dry:
            m.fill((m.g == M["vn_vat2"]) & (noise(m, 4, 180 + i) > 0.56), "vn_vat")
            blob(m, (x, y, z + r), (r * 0.5, r * 0.5, 1.6), "vn_shell2")
    return m


MODELS["vx_vl_musk"] = lambda: musk(False)
MODELS["vx_vl_musk_dry"] = lambda: musk(True)


def glass(whole):
    """Where a nest keeps what it remembers: blades of dark glass in a bed of flesh."""
    m = new(40, 34, 48)
    X, Y, Z = grid(m)
    n = noise(m, 6, 190)
    m.fill((X / 16) ** 2 + (Y / 13) ** 2 + (Z / 6) ** 2 + (n - 0.5) * 0.6 < 1, "vn_flesh")
    flesh(m, 191, 5, 1.0)
    for i, (x, y, lx, ly, h, r) in enumerate(((0, 1, 1, 1, 42, 4.6), (-8, 0, -5, 0, 30, 3.6), (8, 0, 5, 1, 33, 3.8), (-3, -6, -2, -4, 22, 3.0), (5, -6, 3, -4, 18, 2.8))):
        if not whole:
            h *= 0.3
        u = np.clip((Z - 2) / h, 0, 1)
        cx, cy = x + lx * u, y + ly * u
        w = r * (1.0 - 0.8 * u ** 2) if whole else r * (1.0 - 0.3 * u)
        d = np.maximum(np.abs(X - cx), np.abs(Y - cy) * 1.1 + np.abs(X - cx) * 0.5)
        top = 2 + h if whole else 2 + h + (X - cx) * 0.9 + (n - 0.5) * 5
        body = (d < w) & (Z > 1) & (Z < top)
        m.fill(body, "vn_vat2" if whole else "vn_shell2")
        m.fill(body & (np.abs(d - w) < 0.8), "vn_edge")
        if whole:
            m.fill(body & (noise(m, 5, 195 + i) > 0.6), "vn_vat")
    if not whole:
        rng = np.random.default_rng(199)
        for a, q in zip(rng.uniform(0, 6.28, 14), rng.uniform(8, 16, 14)):
            x, y = np.cos(a) * q, np.sin(a) * q * 0.85
            m.bar((x, y, 1), (x + 2.5 * np.sin(a * 3), y + 1, 3.4), 0.9, "vn_vat2", r2=0.4)
    return m


MODELS["vx_vl_glass"] = lambda: glass(True)
MODELS["vx_vl_glass_broken"] = lambda: glass(False)


def skin(k):
    """Split down the front and hollow: what a grown one climbs out of."""
    m = new(34, 26, 46)
    X, Y, Z = grid(m)
    n = noise(m, 5, 200 + k)
    body = lambda g: (X / (8 - g)) ** 2 + ((Y - 2) / (6.4 - g)) ** 2 + ((Z - 24) / (12 - g)) ** 2
    head = lambda g: (X / (5 - g)) ** 2 + (Y / (6 - g)) ** 2 + ((Z - 38) / (5.6 - g)) ** 2
    m.fill((body(0) < 1) | (head(0) < 1), "vn_shell2")
    m.fill(((body(0) < 1) | (head(0) < 1)) & (n > 0.6), "vn_edge")
    m.fill((body(1.4) < 1) | (head(1.4) < 1), 0)
    m.fill((Y < 0) & (np.abs(X + 0.8 * np.sin(Z * 0.6)) < 2.8 - 0.05 * np.abs(Z - 26)) & (Z > 14), 0)
    for s in (-1, 1):
        tube(m, curve((s * 5, 3, 16), (s * 9, 2, 10), (s * (6 + 2 * k), 0, 0)), 1.9, "vn_shell2", 0.8)
        tube(m, curve((s * 7, 1, 30), (s * 14, -4, 26 + 4 * k), (s * (9 + 3 * k), -10, 13 + 9 * k)), 1.6, "vn_shell2", 0.5)
        tube(m, curve((s * 3, 3, 42), (s * 7, 6, 45), (s * 9, 9, 40)), 1.0, "vn_edge", 0.3)
    m.fill((Z < 1) & ((X / 13) ** 2 + (Y / 9) ** 2 + (n - 0.5) < 0.8) & (m.g == 0), "vn_shell")
    return m


also("skin", skin, 2)


def yours():
    """A growth vat, and what is in it stands like a person."""
    m = vat(0)
    X, Y, Z = grid(m)
    r = 9.5 + 2.6 * np.sin(np.clip((Z - 5) / 30, 0, 1) * np.pi)
    d = np.hypot(X, Y)
    m.fill((np.abs(X) < 9) & (Y < 0) & (d > r) & (Z > 7) & (Z < 36), 0)      # no rib across the front of it
    f = (d < r) & (d > r - 1.4) & (Y < 0) & (Z > 4) & (Z < 37)
    m.fill(f, "vn_vat")
    m.fill(f & (noise(m, 5, 207) > 0.6), "vn_vat2")
    s = X * 1.15
    who = ((s / 2.7) ** 2 + ((Z - 31) / 3.0) ** 2 < 1) | ((np.abs(s) < 4.4 - 0.13 * np.abs(Z - 25)) & (Z > 17) & (Z < 28))
    who |= (np.abs(np.abs(s) - 2.4) < 1.5) & (Z > 7) & (Z <= 17)
    who |= (np.abs(np.abs(s) - 6.2 + 0.05 * (Z - 20)) < 1.2) & (Z > 13) & (Z < 27)
    m.fill(f & who, "vn_deep")
    m.fill(f & (np.abs(np.abs(s) - 1.1) < 0.5) & (np.abs(Z - 31.4) < 0.5), "vn_vein")
    return m


MODELS["vx_vl_vat"] = yours


def strand(k):
    """Along x, thick where it is rooted, thin where it has hold of the hull."""
    m = new(80, 16, 34)
    if k < 2:
        pts = curve((-37, 0, 2), (-8, 0, 12 + 4 * k), (36, 0, 28), 16)
        tube(m, pts, 5.4, "vn_flesh", 2.4)
        flesh(m, 220 + k, 5, 2.0, (0.4, 1, 1))
        for s in (-1, 1):
            tube(m, [(x, y + s * 2.4 * np.sin(i * 0.7 + s), z + 2.2) for i, (x, y, z) in enumerate(pts)], 1.1, "vn_tendon", 0.6)
        blob(m, (-34, 0, 2), (6, 7.6, 5), "vn_flesh3", 0.5, 222)
        blob(m, (35, 0, 28), (4.5, 6.6, 4), "vn_resin", 0.5, 223)
    else:
        pts = curve((-37, 0, 2), (-22, 0, 14), (-6, 0, 3), 12)
        tube(m, pts, 5.4, "vn_flesh2", 2.6)
        blob(m, (-34, 0, 2), (6, 7.6, 5), "vn_flesh3", 0.5, 222)
        blob(m, (-6, 0, 3), (4, 3.4, 3), "vn_char", 0.6, 224)
        m.fill((m.g == M["vn_char"]) & (noise(m, 3, 225) > 0.64), "vn_ember")
    return m


also("strand", strand, 2)
MODELS["vx_vl_strand_end"] = lambda: strand(2)


def double(pose):
    """You, as far as they got: a person's height, stance and stride in Vharr
    shell. Its left side is finished, helmet and all; the right is still wet
    and ends in a claw. Faces +x."""
    from vharr_foot import BONE, EDGE, FLESH, SHELL, TIP, groom, model, plate, ring, rings, stride
    m = model(54, 40, 40)
    X, Y, Z = m._grid()
    run = pose[:2] == "_w"
    lx = {"": 1.0, "_s0": 0.4, "_s1": 4.6, "_p0": 2.4, "_p1": 4.4}.get(pose, 4.0)      # how far it leans in
    for sd in (-1, 1):                                           # a person's legs, knees forward
        dx, up = stride(pose, 0.0 if sd > 0 else 0.5)
        if not run:
            dx = 0.75 * sd if pose else 0.25 * sd
        hip, foot = (0.0, sd * 2.5, 14.6), (dx * 6.4, sd * 2.9, 1.0 + up * 4.4)
        knee = ((hip[0] + foot[0]) / 2 + 1.5 + up * 2.8, sd * 3.0, 7.9 + up * 2.2)
        wet = sd < 0
        m.bar(hip, knee, 2.3, FLESH, r2=1.8)
        m.bar(knee, foot, 1.6, FLESH if wet else SHELL, r2=1.25)
        plate(m, ((hip[0] + knee[0]) / 2 + 0.3, sd * 3.0, (hip[2] + knee[2]) / 2), (2.7, 2.5, 4.0), (0.8, sd * 0.6, 0.1), 0.0 if not wet else 0.3)
        m.dot(knee[0] + 0.8, knee[1], knee[2], BONE if wet else EDGE, 1.35)
        m.bar((foot[0] - 1.3, foot[1], foot[2]), (foot[0] + 2.7, foot[1], foot[2] - 0.2), 1.35, SHELL, r2=1.05)
        if wet:
            for k in (-1, 0, 1):
                m.bar((foot[0] + 2.4, foot[1] + k, foot[2] - 0.2), (foot[0] + 4.4, foot[1] + k * 1.6, max(0.5, foot[2] - 0.5)), 0.55, BONE, r2=0.3)
    c = (lx * 0.55, 0, 21.6)                                     # chest
    rings(m, (lx * 0.2, 0, 16.6), (2.9, 3.5, 3.6), 0, 1.5)
    m.ellipsoid(c, (3.7, 5.0, 4.6), FLESH)
    plate(m, (c[0] + 0.2, 0, c[2]), (4.3, 5.5, 4.8), (1, 0.45, 0.1), 0.12)
    plate(m, (c[0] - 0.3, 0, c[2] + 0.3), (4.5, 5.6, 5.0), (-1, 0.4, 0.3), 0.1)
    raw = (Y < -0.6) & (m.g == M[FLESH]) & (X > c[0]) & (Z > 17.6) & (Z < 25)
    m.fill(raw & (np.mod(Z - np.abs(Y) * 0.4, 1.9) < 0.7), BONE)                                 # ribs, the right side
    m.fill((np.abs(Y - 0.6 * np.sin(Z * 0.7)) < 0.45) & (m.g > 0) & (X > c[0] + 2) & (Z > 16) & (Z < 25), "neon_red")
    for k in range(4):                                           # the cord it hung from, torn off, down its back
        z = 24.4 - k * 2.3
        m.bar((c[0] - 3.6, -0.8, z), (c[0] - 6.0 + k * 0.4, -1.4, z + 1.7), 0.8, BONE, r2=0.35)
    m.bar((c[0] - 3.0, 1.2, 25.0), (c[0] - 7.0, 2.2, 19.0), 0.9, FLESH, r2=0.7)
    m.bar((c[0] - 7.0, 2.2, 19.0), (c[0] - 8.6, 2.0, 13.4), 0.7, EDGE, r2=0.3)
    # the left arm is yours, down to the glove
    s = (c[0], 5.6, 24.4)
    a = stride(pose, 0.5)[0] if run else 0.0
    e, h = {"_s0": ((3.4, 8.0, 21.0), (8.0, 6.4, 22.4)), "_s1": ((1.0, 8.4, 20.0), (-1.6, 9.0, 15.4)),
            "_p0": ((4.4, 7.4, 26.0), (7.4, 5.4, 31.6)), "_p1": ((8.6, 6.8, 24.6), (13.6, 4.6, 25.4))}.get(pose, ((c[0] + a * 3.4 - 0.5, 7.6, 19.4), (c[0] + a * 6.8 + 1.6, 7.0, 15.2 + abs(a) * 2.4)))
    m.bar(s, e, 1.7, FLESH, r2=1.4)
    m.bar(e, h, 1.55, SHELL, r2=1.3)
    plate(m, (s[0], s[1] + 0.3, s[2] + 0.3), (2.8, 2.6, 2.6), (0, 0.6, 0.8), -0.1)
    m.dot(*h, SHELL, 1.7)
    m.dot(h[0] + 0.7, h[1], h[2] - 0.4, EDGE, 1.2)
    # the right one isn't: bare red to the elbow, then too long, and all blade
    s = (c[0], -5.4, 24.2)
    a = -a
    e, w, t = {"_s0": ((-3.0, -9.4, 27.0), (-1.0, -12.4, 33.4), (8.4, -14.4, 36.4)), "_s1": ((6.4, -8.4, 23.4), (13.6, -5.0, 20.6), (22.6, 3.4, 16.4)),
               "_p0": ((3.4, -8.2, 27.4), (6.0, -7.0, 34.0), (13.6, -4.4, 37.0)), "_p1": ((8.4, -7.6, 25.6), (14.8, -5.0, 27.0), (22.4, -2.4, 23.0))}.get(pose,
               ((c[0] - 1.6 + a * 3.0, -8.2, 19.0), (c[0] + 1.6 + a * 5.6, -9.4, 12.6 + abs(a) * 2.0), (c[0] + 9.6 + a * 5.0, -8.6, 6.4 + abs(a) * 3.0)))
    m.bar(s, e, 1.9, FLESH, r2=1.5)
    m.bar(e, w, 1.7, FLESH, r2=1.9)
    m.bar([p * 0.7 + q * 0.3 for p, q in zip(e, w)], w, 1.8, SHELL, r2=2.0)
    m.dot(*s, EDGE, 2.1)
    m.bar(e, (e[0] - 2.6, e[1] - 0.8, e[2] + 0.8), 0.8, BONE, r2=0.3)
    mid = [(p + q) / 2 for p, q in zip(w, t)]
    for k, off in ((0, (0, 0, 0)), (1, (-2.2, 2.2, 0.6)), (2, (-2.6, -2.2, 0.4))):
        q1, q2 = [mid[i] + off[i] * 0.8 for i in range(3)], [t[i] + off[i] for i in range(3)]
        m.bar(w, (q1[0], q1[1], q1[2] + 1.6), 1.15 - 0.2 * bool(k), BONE, r2=0.95 - 0.2 * bool(k))
        m.bar((q1[0], q1[1], q1[2] + 1.6), q2, 0.9 - 0.15 * bool(k), TIP, r2=0.3)
    # the head: a helmet, copied by something that had only seen it from outside
    hx, hz = c[0] + 0.6 + lx * 0.3, 30.4
    m.bar((c[0], 0, 25.6), (hx, 0, hz - 2.6), 1.9, FLESH)
    m.ellipsoid((hx, 0, hz), (3.8, 3.5, 3.9), SHELL)
    m.fill(((X - hx) / 3.9) ** 2 + (Y / 3.6) ** 2 + ((Z - hz) / 4.0) ** 2 < 1, SHELL)
    hd = (((X - hx) / 4.1) ** 2 + (Y / 3.7) ** 2 + ((Z - hz) / 4.2) ** 2 < 1)
    crack = Y < -0.7 + 0.8 * np.sin(Z * 1.4)
    vis = hd & (X > hx + 1.2) & (np.abs(Z - hz - 0.2) < 1.5)
    m.fill(vis, "umbra_black")
    m.fill(hd & (X > hx + 0.8) & (np.abs(np.abs(Z - hz - 0.2) - 1.75) < 0.3) & ~crack, EDGE)
    m.fill(hd & crack & (X > hx - 1.0) & ~vis, FLESH)            # the shell never closed on this side
    m.fill(hd & (np.abs(Y + 0.7 - 0.8 * np.sin(Z * 1.4)) < 0.35) & (X > hx - 2), BONE)
    for y, z, r in ((1.5, 0.3, 0.75), (-1.5, 0.3, 0.75), (-2.5, 1.3, 0.45), (-2.4, -0.8, 0.45)):
        m.dot(hx + 3.35 - 0.25 * abs(y), y, hz + z, "neon_red", r)
    for sd in (-1, 1):                                           # and the jaw under it is their own
        o = 1.4 if pose in ("_s1", "_p1") else 0.3
        m.bar((hx + 1.8, sd * 1.6, hz - 2.8), (hx + 4.0, sd * (1.5 + o), hz - 4.2), 0.7, BONE, r2=0.5)
        m.bar((hx + 4.0, sd * (1.5 + o), hz - 4.2), (hx + 5.2, sd * 0.5, hz - 5.6), 0.5, TIP, r2=0.3)
    ring(m, (hx, 0, hz - 3.4), 2.7, "z", 0.8, EDGE)
    m = groom(m, 23)
    m.book = None
    m.soft = False
    m.extra["true_shade"] = True
    return m


for _p in ("", "_w0", "_w1", "_w2", "_w3", "_s0", "_s1", "_p0", "_p1"):
    MODELS["vx_vl_double" + _p] = lambda p=_p: double(p)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in MODELS.items():
        if not want or any(n.startswith("vx_vl_" + w) for w in want):
            m = fn()
            if not n.startswith("vx_vl_double"):
                m.book = "nest"
            m.export(n, blend=False, preview="--fast" not in sys.argv)
            print("built", n)


if __name__ == "__main__":
    main()
