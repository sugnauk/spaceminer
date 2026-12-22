"""Furniture, plants, displays and wall decor in fine voxels.

Everything the decor shops sell for your base (vx_decor_*, the catalogue in
godot/src/stations/decor.gd), the shared counter, planter, bunk, brand totem
and plinth (vx_int_*), and the pieces that give each home base its own
character (vx_bh_*, placed by godot/src/stations/base_look.gd).

The first versions were 16 voxels to a tile with a speckled finish, and read
as pixel drawings. These have twice the voxels (manifest "fine": 0.5): round
parts are round, drawers and shelves are really sunk in, cushions sag, and
every piece has a few small things on it. Clean tones, no colour noise.

    python3 art/voxel/pipeline/furnish.py [names...] [--fast]

Fine voxel coordinates centred on the footprint: x = east, +y = north, z =
up; the camera sees the top and SOUTH (-y) faces. A person is 40 tall.
Footprints, anchors and names match the old models. orange / orange2 is the
owner's livery slot.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import cushion, leaves, model, rr_mask, slab  # noqa: E402
from props import anchors, block, crate, local, pot, seat_post  # noqa: E402
from walls import bar, bar_ns, lights, ring, rod, roomy, rows  # noqa: E402

M = V.M
line3 = KL.line3
TAU = math.tau
BOOKS = ("corv_navy", "fabric_rust", "teal2", "ivory2", "ochre2", "atlas_green2", "umbra_violet", "war_red2")


# ================================================================ helpers


def disc(m, x, y, r, z0, z1, mat, hole=0.0):
    X, Y, Z = m._grid()
    q = np.hypot(X - x, Y - y)
    m.fill((q <= r) & (q >= hole) & (Z >= z0) & (Z < z1), mat)


def frond(m, p, ang, length, rise, droop, mats, width=2.2):
    """An arching leaf spray: a rib with leaflets each side."""
    n = int(length * 1.3)
    ca, sa = math.cos(ang), math.sin(ang)
    for k in range(n + 1):
        t = k / float(n)
        x, y = p[0] + ca * length * t, p[1] + sa * length * t
        z = p[2] + rise * math.sin(t * math.pi * 0.62) * 1.1 - droop * t * t
        if z < 1:
            break
        mat = mats[0] if t < 0.75 else mats[1]
        w = width * math.sin(math.pi * min(1.0, 0.15 + t * 0.85))
        for s in np.arange(-w, w + 0.1, 0.8):
            m.box(x - sa * s - 0.5, y + ca * s - 0.5, z - abs(s) * 0.5, x - sa * s + 0.5, y + ca * s + 0.5, z - abs(s) * 0.5 + 1,
                  mat if abs(s) > 0.7 else mats[2])


def bush(m, blobs, seed, mats=("leaf1", "leaf2", "leaf3")):
    leaves(m, blobs, seed, mats, holes=0.1)


def blooms(m, n, seed, cols, zmin, r=1.1):
    """Little flowers sitting on the outside of the leaves."""
    rnd = random.Random(seed)
    h = m.heights()
    spots = [(i, j) for (i, j) in zip(*np.nonzero(h > zmin))]
    for _ in range(n):
        i, j = spots[rnd.randrange(len(spots))]
        x, y = i + 0.5 - m.cx, j + 0.5 - m.cy
        c = rnd.choice(cols)
        m.ellipsoid((x, y, h[i, j]), (r, r, 0.9), c)
    for _ in range(n // 2):                                # and on the side you see
        x = rnd.uniform(-m.cx * 0.6, m.cx * 0.6)
        i = int(x + m.cx)
        z = rnd.randint(zmin, m.sz - 3)
        js = np.nonzero(m.g[i, :, z])[0]
        if len(js) and js[0] > 0:
            m.g[max(0, i):i + 2, js[0] - 1, z:z + 2] = M[rnd.choice(cols)]


def books(m, x0, x1, y0, y1, z, hmax, seed):
    rnd = random.Random(seed)
    x = x0
    while x < x1 - 1:
        w = min(rnd.choice((2, 2, 3)), x1 - x)
        h = rnd.randint(max(3, hmax - 4), hmax)
        dy = rnd.choice((0, 0, 1))
        c = rnd.choice(BOOKS)
        m.box(x, y0 + dy, z, x + w, y1, z + h, c)
        m.box(x, y0 + dy, z + h - 2, x + w, y0 + dy + 1, z + h - 1, "corv_gold2" if c != "ivory2" else "bark")
        x += w
        if rnd.random() < 0.12:
            x += 2


def legs(m, w, d, h, mat, r=1.2, inset=2):
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod(m, sx * (w / 2.0 - inset), sy * (d / 2.0 - inset), 0, h, r, mat)


def tub(m, w, d, h, body, rim, slats=None):
    """A square planter: a lip, sunk soil, optional timber slats."""
    m.box(-w / 2, -d / 2, 1, w / 2, d / 2, h, body)
    m.box(-w / 2 + 1, -d / 2 + 1, 0, w / 2 - 1, d / 2 - 1, 1, "dark")
    if slats:
        for z in range(2, h - 2, 3):
            m.box(-w / 2 - 1, -d / 2 - 1, z, w / 2 + 1, d / 2 + 1, z + 2, slats)
    m.box(-w / 2 - 1, -d / 2 - 1, h - 2, w / 2 + 1, d / 2 + 1, h, rim)
    m.box(-w / 2 + 1, -d / 2 + 1, h - 1, w / 2 - 1, d / 2 - 1, h, 0)
    m.box(-w / 2 + 1, -d / 2 + 1, h - 2, w / 2 - 1, d / 2 - 1, h - 1, "ter_soil")


def candle(m, x, y, z):
    rod(m, x, y, z, z + 1, 1.8, "brass")
    rod(m, x, y, z + 1, z + 4, 0.8, "ivory")
    rod(m, x, y, z + 4, z + 5, 0.6, "lamp_amber")


# ================================================================ plants


def fern():
    m = model(34, 34, 34)
    pot(m, 6, 8.5, 13, "helix_white", "white")
    disc(m, 0, 0, 7.9, 5, 7, "orange", 6.6)
    rnd = random.Random(11)
    for k in range(26):
        a = k * TAU / 13 + rnd.uniform(-0.2, 0.2)
        up = k >= 13
        frond(m, (math.cos(a) * 2, math.sin(a) * 2, 12), a, rnd.uniform(7, 10) if up else rnd.uniform(12, 15.5), 15 if up else 10,
              3 if up else rnd.uniform(10, 15), ("leaf3", "ter_tip", "leaf1") if up else ("leaf1", "leaf3", "leaf2"), 1.8)
    return m


def palm():
    m = model(36, 36, 64)
    pot(m, 7, 9, 18, "gunmetal2", "steel2")
    disc(m, 0, 0, 8.4, 6, 7, "brass", 7)
    rnd = random.Random(3)
    for (x, y, lx, ly, h) in ((0, 1, 1.5, -1, 40), (-3, 2, -3.5, 2, 31), (3, -2, 4, -3, 26)):
        for z in range(17, 17 + h - 14):
            t = (z - 17) / float(h)
            rod(m, x + lx * t * 2, y + ly * t * 2, z, z + 1, 1.7 if z % 4 == 0 else 1.2, "ochre2" if z % 4 == 0 else "wood_warm2")
        tx, ty, tz = x + lx * 1.3, y + ly * 1.3, 17 + h - 14
        for k in range(9):
            a = k * TAU / 9 + rnd.uniform(-0.2, 0.2)
            frond(m, (tx, ty, tz), a, rnd.uniform(11, 14), rnd.uniform(7, 11), rnd.uniform(9, 14), ("leaf1", "leaf3", "leaf2"), 1.7)
    return m


def bonsai():
    m = model(36, 28, 36)
    m.box(-15, -10, 7, 15, 10, 9, "wood_warm2")
    for x in (-14, 12):
        for y in (-9, 7):
            m.box(x, y, 0, x + 2, y + 2, 7, "bark")
    m.box(-13, -8, 3, 13, 8, 4, "bark")
    slab(m, rr_mask(m, -11, -7, 11, 7, 3), 10, 14, "corv_navy")
    slab(m, rr_mask(m, -12, -8, 12, 8, 3), 13, 15, "blue2")
    slab(m, rr_mask(m, -10, -6, 10, 6, 2), 14, 15, "ter_moss")
    for x in (-8, 7):
        m.box(x, -5, 9, x + 2, 5, 10, "corv_navy2")
    m.ellipsoid((7, -3, 15), (2.4, 2, 1.8), "rock4")
    pts = [(-4, 0, 14), (-1, 0, 18), (3, -1, 21), (2, 0, 25), (-3, 1, 27)]
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        line3(m, a, b, "bark", r=1.9 - k * 0.3)
    line3(m, (3, -1, 21), (10, -2, 23), "bark", r=0.8)
    line3(m, (2, 0, 25), (5, 2, 30), "ivory2", r=0.4)
    bush(m, [((11, -2, 25), (6, 5, 2.6)), ((-7, 1, 28), (7, 6, 2.8)), ((1, 1, 32), (7, 6, 2.6)), ((-11, -1, 24), (3.6, 3.2, 1.8))], 4,
         ("pine1", "pine2", "leaf3"))
    return m


def vines():
    m = model(36, 26, 56)
    slab(m, rr_mask(m, -14, -6, 6, 6, 3), 0, 2, "gunmetal")
    rod(m, -11, 0, 2, 46, 1.3, "brass")
    for k in range(16):
        a = math.pi * k / 15.0
        x, z = -4 - 7 * math.cos(a), 46 + 6 * math.sin(a)
        m.ellipsoid((x, 0, z), (1.3, 1.3, 1.3), "brass")
    rod(m, 3, 0, 40, 47, 0.7, "steel")
    for z in range(30, 38):
        disc(m, 3, 0, 5 + (z - 30) * 0.45, z, z + 1, "ochre" if z % 2 else "ochre2")
    for a in range(3):
        line3(m, (3 + 7 * math.cos(a * TAU / 3), 7 * math.sin(a * TAU / 3), 37), (3, 0, 43), "bark2")
    bush(m, [((3, 0, 39), (9, 8, 4)), ((8, -4, 35), (4, 3, 4)), ((-3, -4, 35), (4, 3, 4))], 9)
    rnd = random.Random(8)
    for k in range(15):
        a = k * TAU / 15 + rnd.uniform(-0.2, 0.2)
        x, y, z = 3 + math.cos(a) * 8.5, math.sin(a) * 7, 37
        for s in range(rnd.randint(14, 31)):
            z -= 1
            if z < 3:
                break
            x += rnd.uniform(-0.35, 0.35) + math.cos(a) * 0.05
            m.box(x - 0.5, y - 0.5, z, x + 0.5, y + 0.5, z + 1, "leaf2")
            if s % 3 == 0:
                dx = rnd.choice((-1.5, 0.5))
                m.box(x + dx, y - 1, z, x + dx + 1.5, y + 0.5, z + 1.6, rnd.choice(("leaf1", "leaf3", "leaf3")))
            elif s % 11 == 5:
                m.box(x - 1, y - 1.2, z, x + 1, y + 0.2, z + 2, rnd.choice(("fabric_rust", "ter_flower")))
    return m


def shrub():
    m = model(34, 34, 40)
    tub(m, 22, 22, 13, "wood_warm2", "wood_warm", "wood_warm")
    rod(m, 0, 0, 11, 20, 1.6, "bark")
    bush(m, [((0, 0, 24), (13, 13, 9)), ((6, -5, 19), (8, 8, 6)), ((-6, 4, 27), (8, 8, 6)), ((-5, -6, 20), (7, 7, 5))], 6)
    blooms(m, 26, 5, ("war_red", "white", "ter_flower", "fabric_rust", "white"), 17, 1.4)
    return m


def bamboo():
    m = model(36, 24, 66)
    tub(m, 30, 16, 11, "umbra_black", "gunmetal")
    rnd = random.Random(5)
    for _ in range(18):
        m.ellipsoid((rnd.uniform(-13, 13), rnd.uniform(-6, 6), 10), (1.8, 1.4, 1.2), rnd.choice(("ivory2", "ore_grey", "rock4")))
    for (cx, cy, top) in ((-11, -3, 54), (-7, 3, 62), (-3, -2, 48), (1, 4, 60), (5, -3, 56), (10, 2, 46), (-10, 5, 40), (10, -5, 36), (3, 1, 42)):
        lean = rnd.uniform(-0.05, 0.05)
        for z in range(10, top):
            node = (z + cx) % 9 == 0
            rod(m, cx + lean * z, cy, z, z + 1, 1.7 if node else 1.2, "ochre2" if node else ("atlas_green" if cx % 2 else "ter_moss"))
        for k in range(5):
            zt = top - 2 - k * 7
            if zt < 24:
                break
            for s in (0, math.pi):
                frond(m, (cx + lean * zt, cy, zt), s + rnd.uniform(-0.9, 0.9), rnd.uniform(5, 8), 3, 5, ("leaf3", "ter_tip", "leaf1"), 1.0)
    return m


def bloom():
    m = model(36, 36, 48)
    X, Y, Z = m._grid()
    q = np.hypot(X, Y)
    m.fill((q < 6 + 3.5 * np.sin(Z / 13.0 * math.pi * 0.8)) & (Z < 13), "umbra_black")
    m.fill((np.cos(np.arctan2(Y, X) * 5 + Z * 0.5) > 0.93) & (Z > 2) & (Z < 11) & (q > 6), "umbra_seam", only_solid=True)
    disc(m, 0, 0, 7.5, 12, 14, "umbra_violet", 5)
    disc(m, 0, 0, 6, 12, 13, "ter_soil")
    rnd = random.Random(9)
    for k in range(7):
        a = k * TAU / 7 + 0.3
        frond(m, (0, 0, 12), a + 0.4, 13, 9, 10, ("umbra_violet", "teal2", "teal2"), 2.4)
        R, H = rnd.uniform(8, 12), rnd.uniform(20, 30)
        prev = (0, 0, 12)
        for s in range(1, 13):
            t = s / 12.0
            p = (math.cos(a + t) * R * t, math.sin(a + t) * R * t, 12 + H * math.sin(t * 2.1))
            line3(m, prev, p, "teal2", r=0.5)
            prev = p
        m.ellipsoid(prev, (2.4, 2.4, 3), "umbra_violet")
        m.ellipsoid((prev[0], prev[1] - 0.8, prev[2] - 0.8), (1.6, 2, 1.8), "red_glow_dim" if k % 2 else "teal_glow_dim")
        if k < 4:
            lights(m, (prev[0], prev[1]))
    line3(m, (0, 0, 12), (0, 0, 32), "teal2", r=1.1)
    for k in range(8):                                        # the open flower
        a = k * TAU / 8
        for t in range(9):
            r = t * 1.0
            m.ellipsoid((math.cos(a) * r, math.sin(a) * r, 33 + t * 0.55), (1.5, 1.5, 0.8), "umbra_violet" if t < 7 else "fabric_oat")
    m.ellipsoid((0, 0, 35), (2.6, 2.6, 2), "teal_glow_dim")
    return lights(m, (0, 0))


def cactus():
    m = model(30, 30, 46)
    pot(m, 6, 8, 12, "rust", "fabric_rust")
    rnd = random.Random(3)
    for _ in range(12):
        m.ellipsoid((rnd.uniform(-5, 5), rnd.uniform(-5, 5), 11), (1.2, 1.2, 0.8), rnd.choice(("ivory2", "ochre")))
    X, Y, Z = m._grid()

    def column(cx, cy, r, z0, z1):
        q, a = np.hypot(X - cx, Y - cy), np.arctan2(Y - cy, X - cx)
        rr = np.minimum(r, np.sqrt(np.maximum(0, r * r - np.maximum(0, Z - (z1 - r)) ** 2)))
        body = (q <= rr - 0.55 * (np.cos(a * 7) < -0.2)) & (Z >= z0) & (Z < z1)
        m.fill(body, "atlas_green")
        m.fill(body & (np.cos(a * 7) < -0.2), "atlas_green2")
        m.fill(body & (np.cos(a * 7) > 0.9) & (np.floor(Z) % 4 == 0) & (q > r - 1.2), "ivory")
    column(0, 0, 4.4, 10, 40)
    for s, z, top in ((1, 19, 33), (-1, 24, 36)):
        m.cylinder((s * 3 if s > 0 else -9, 0, z), 2.3, 6, "x", "atlas_green")
        column(s * 9, 0, 2.7, z - 1, top)
    for (x, z) in ((0, 40), (9, 33)):
        for k in range(6):
            m.ellipsoid((x + math.cos(k * TAU / 6) * 1.8, math.sin(k * TAU / 6) * 1.8, z + 0.5), (1.1, 1.1, 1), "war_red")
        m.ellipsoid((x, 0, z + 1), (1, 1, 1), "ter_flower")
    return m


def tree_small():
    m = model(36, 36, 58)
    tub(m, 26, 26, 15, "helix_white", "white")
    m.box(-12, -13, 1, 12, -12, 2, "window_dim")
    m.box(-13, -14, 7, 13, 14, 9, "orange")
    m.box(-13, -13, 7, 13, 13, 9, "helix_white2")
    m.box(-12, -12, 13, 12, 12, 14, "ter_soil")
    rnd = random.Random(6)
    for _ in range(16):
        m.ellipsoid((rnd.uniform(-10, 10), rnd.uniform(-10, 10), 14), (2, 1.8, 1.2), rnd.choice(("ter_moss", "leaf2", "ore_grey")))
    for k in range(18):
        rod(m, math.sin(k * 0.4) * 1.3, 0, 13 + k, 14 + k, 2.2 - k * 0.04, "bark")
    line3(m, (0, 0, 27), (7, -2, 36), "bark", r=0.9)
    line3(m, (0, 0, 26), (-7, 3, 35), "bark", r=0.9)
    bush(m, [((0, 0, 43), (14, 14, 9)), ((7, -4, 36), (8, 8, 6)), ((-7, 4, 37), (8, 8, 6)), ((1, 1, 51), (9, 9, 5)), ((-5, -7, 38), (7, 6, 5))], 21)
    return m


def hydro():
    m = model(36, 22, 46)
    for x in (-16, 14):
        for y in (-9, 7):
            m.box(x, y, 0, x + 2, y + 2, 44, "steel2")
    m.box(-16, -9, 42, 16, 9, 44, "gunmetal")
    m.box(-15, -8, 0, 15, 8, 2, "gunmetal")
    rnd = random.Random(14)
    crops = (("leaf3", "ter_tip"), ("leaf1", "leaf3"), ("war_red2", "leaf1"), ("teal2", "teal"))
    for t, z in enumerate((4, 17, 30)):
        m.box(-15, -9, z, 15, 9, z + 4, "white2")
        m.box(-14, -10, z + 1, 14, -9, z + 3, "glass")
        m.box(-13, -7, z + 3, 13, 7, z + 4, "corv_navy2")
        for i, x in enumerate(range(-12, 13, 4)):
            for y in (-5, 0, 5):
                a, b = crops[(t + i // 2) % len(crops)]
                h = rnd.randint(3, 5)
                m.ellipsoid((x, y, z + 4 + h * 0.4), (1.9, 1.9, h * 0.55), a)
                m.box(x - 1, y - 1, z + 4 + h * 0.7, x + 1, y + 1, z + 4 + h, b)
        m.box(-13, -8, z + 11, 13, -6, z + 12, "red_glow_dim")
    rod(m, 12, 0, 2, 4, 3, "teal")
    rod(m, 15.5, 0, 2, 42, 0.8, "pipe")
    m.box(-8, -10, 42, 8, -8, 44, "steel")
    m.box(-7, -10, 42.5, -3, -9, 43.4, "lamp_green")
    return anchors(m, lights=[[-6.75, 1.5], [6.75, 1.5], [0.75, -0.0]])


def tree_big():
    m = model(68, 68, 104)
    disc(m, 0, 0, 31, 0, 2, "dark")
    disc(m, 0, 0, 30, 2, 12, "white2")
    disc(m, 0, 0, 32, 11, 14, "wood_warm", 23)
    X, Y, Z = m._grid()
    a = np.degrees(np.arctan2(Y, X)) % 360
    q = np.hypot(X, Y)
    m.fill((a % 15 < 1.6) & (q > 23) & (Z >= 13) & (Z < 14), 0)
    m.fill((q > 29) & (q < 31) & (Z >= 4) & (Z < 6), "window_dim")
    disc(m, 0, 0, 23, 11, 18, "helix_white2", 20)
    disc(m, 0, 0, 20, 11, 16, "ter_soil")
    rnd = random.Random(31)
    for _ in range(46):
        b, r = rnd.uniform(0, TAU), rnd.uniform(7, 18)
        m.ellipsoid((r * math.cos(b), r * math.sin(b), 16), (2.2, 2.2, 1.6), rnd.choice(("ter_moss", "leaf1", "leaf3", "leaf2", "ore_grey")))
        if rnd.random() < 0.35:
            m.box(r * math.cos(b), r * math.sin(b), 17, r * math.cos(b) + 1, r * math.sin(b) + 1, 19, rnd.choice(("white", "ter_flower", "fabric_rust")))
    for k in range(4):
        b = k * TAU / 4 + math.pi / 4
        rod(m, 19 * math.cos(b), 19 * math.sin(b), 15, 19, 1.8, "gunmetal")
        rod(m, 19 * math.cos(b), 19 * math.sin(b), 18, 20, 1.2, "lamp_amber")
    for k in range(8):
        b = k * TAU / 8 + 0.2
        line3(m, (0, 0, 24), (math.cos(b) * 14, math.sin(b) * 14, 15), "bark", r=2.0)
    pts = [(0, 0, 15), (2, -1, 28), (-1, 1, 38), (1, 0, 48)]
    for p, n in zip(pts, pts[1:]):
        line3(m, p, n, "bark", r=5)
    for k in range(5):                                         # furrows in the bark
        line3(m, (-4 + k * 2, -4.6, 18), (-3 + k * 1.6, -5, 44), "bark2", r=0.3)
    for (dx, dy, dz) in ((17, -6, 18), (-17, 4, 16), (2, 17, 20), (4, -15, 22), (-8, -10, 26)):
        line3(m, (1, 0, 45), (dx, dy, 46 + dz), "bark", r=2.2)
    bush(m, [((1, 0, 78), (28, 27, 13)), ((16, -9, 69), (15, 14, 9)), ((-17, 6, 71), (15, 15, 10)), ((4, 18, 73), (15, 12, 9)),
             ((4, -18, 72), (14, 12, 9)), ((-6, -4, 90), (17, 16, 9)), ((11, 6, 87), (13, 13, 8)), ((-13, -13, 79), (10, 10, 7))], 17)
    blooms(m, 90, 7, ("white", "white", "ivory", "ter_flower"), 62, 1.5)
    m.extra["sway"] = True
    return anchors(m, lights=[[11.03, -11.03], [-11.03, -11.03], [-11.03, 11.03], [11.03, 11.03]])


def flowers():
    m = model(36, 20, 28)
    tub(m, 30, 13, 10, "helix_white", "white")
    m.box(-15, -7.5, 4, 15, 7.5, 6, "teal")
    m.box(-14, -5, 8, 14, 5, 9, "ter_soil")
    rnd = random.Random(6)
    cols = ("war_red", "ter_flower", "white", "umbra_violet", "orange", "fabric_rust")
    for y in (4, 0, -4):
        for x in range(-12, 14, 4):
            h = rnd.randint(8, 13) + (y > 0) * 2
            xx, yy = x + rnd.uniform(-1, 1), y + rnd.uniform(-0.8, 0.8)
            line3(m, (xx, yy, 9), (xx, yy, 8 + h), "leaf1")
            frond(m, (xx, yy, 9), rnd.uniform(0, TAU), 4, 6, 2, ("leaf3", "leaf3", "leaf1"), 0.7)
            c = rnd.choice(cols)
            if rnd.random() < 0.55:                             # a tulip
                m.ellipsoid((xx, yy, 9 + h), (1.7, 1.7, 2.3), c)
            else:                                               # a daisy
                for k in range(6):
                    m.ellipsoid((xx + 1.7 * math.cos(k * TAU / 6), yy + 1.7 * math.sin(k * TAU / 6), 9 + h), (0.9, 0.9, 0.7), c)
                m.ellipsoid((xx, yy, 9.6 + h), (0.9, 0.9, 0.9), "ochre" if c != "ter_flower" else "bark")
    return m


def planter_big():
    """The shared round planter, 1.3 tiles: a stone bowl with a ledge, ground
    cover, stones and a small spreading tree."""
    m = model(44, 44, 62)
    disc(m, 0, 0, 20, 0, 2, "dark")
    X, Y, Z = m._grid()
    q = np.hypot(X, Y)
    m.fill((q < 17 + Z * 0.25) & (Z >= 2) & (Z < 13), "gunmetal")
    disc(m, 0, 0, 20, 4, 6, "cyan_dim", 17.6)
    m.fill((q > 17.4 + Z * 0.25) & (Z >= 4) & (Z < 6), "cyan_dim", only_solid=True)
    disc(m, 0, 0, 21, 12, 15, "steel2", 16)
    disc(m, 0, 0, 16, 11, 13, "ter_soil")
    rnd = random.Random(5)
    for _ in range(26):
        a, r = rnd.uniform(0, TAU), rnd.uniform(4, 15)
        m.ellipsoid((r * math.cos(a), r * math.sin(a), 13), (2.4, 2.2, 1.7), rnd.choice(("leaf1", "leaf3", "leaf2", "ter_moss", "rock4")))
    for k in range(6):                                          # trailing over the lip
        a = -math.pi / 2 + (k - 2.5) * 0.45
        frond(m, (17 * math.cos(a), 17 * math.sin(a), 14), a, 5, 3, 12, ("leaf3", "leaf1", "leaf1"), 1.0)
    for k in range(24):
        rod(m, math.sin(k * 0.22) * 2, 0, 12 + k, 13 + k, 2.4 - k * 0.04, "bark")
    line3(m, (1, 0, 28), (9, -3, 40), "bark", r=1.0)
    line3(m, (1, 0, 27), (-9, 4, 39), "bark", r=1.0)
    bush(m, [((1, 0, 45), (15, 14, 8)), ((9, -5, 39), (9, 8, 5)), ((-9, 4, 41), (9, 9, 6)), ((1, 2, 53), (10, 10, 5)), ((-4, -8, 41), (8, 7, 5))], 9)
    return m


# ================================================================ seats


def armchair():
    m = model(32, 30, 26)
    legs(m, 24, 22, 3, "brass", 1.2)
    cushion(m, -13, -12, 13, 12, 3, 9, "corv_navy2")
    cushion(m, -9, -12, 9, 7, 9, 13, "blue2", "corv_navy")
    for s in (-1, 1):
        a, b = sorted((s * 9, s * 14))
        cushion(m, a, -12, b, 11, 5, 16, "corv_navy")
        bar_ns(m, s * 11.5, 15.4, 2.6, "corv_navy")
        m.box(a, 11, 13, b, 14, 19, 0)
        m.box(a, -14, 13, b, -12, 19, 0)
    cushion(m, -13, 7, 13, 13, 6, 25, "corv_navy")
    for x in (-6, 0, 6):
        m.box(x - 0.5, 6, 18, x + 0.5, 7, 19, "corv_gold")
    block(m, 2, 4.5, 11, 4, 13, 21, "ochre2", 8)
    m.box(-14, -8, 16, -9, 0, 18, "fabric_oat")              # a throw over the arm
    m.box(-15, -8, 8, -14, 0, 18, "fabric_oat")
    return m


def bench():
    m = model(64, 24, 26)
    for x in (-26, -1, 24):
        m.box(x, -9, 0, x + 2, 8, 2, "gunmetal2")
        m.box(x, -8, 2, x + 2, -6, 9, "gunmetal2")
        m.box(x, 5, 2, x + 2, 7, 23, "gunmetal2")
        m.box(x, -8, 8, x + 2, 7, 10, "gunmetal2")
        m.box(x - 0.6, -9, 13, x + 2.6, 5, 15, "gunmetal")      # arm rests
        m.box(x, -8, 9, x + 2, -7, 14, "gunmetal2")
    for k, y in enumerate((-8, -4, 0, 4)):
        m.box(-30 + (k % 2), y, 10, 30 - (k % 2), y + 3.1, 12, ("wood_warm", "ochre2", "wood_warm", "wood_warm2")[k])
    for k, z in enumerate((14, 18, 22)):
        m.box(-30 + (k % 2), 4, z, 30, 6, z + 3, ("wood_warm", "wood_warm2", "wood_warm")[k])
    m.box(10, -5, 12, 19, 1, 13, "ivory2")                     # today's paper, a cup
    m.box(11, -4, 13, 18, -3, 14, "dark")
    rod(m, -12, -2, 12, 16, 1.6, "white")
    return anchors(m, seats=[[-10.5, 0.0], [10.5, 0.0]])


def sofa():
    m = model(64, 32, 28)
    legs(m, 58, 24, 3, "wood_warm2", 1.3)
    cushion(m, -30, -13, 30, 13, 3, 9, "atlas_cream2")
    for x0 in (-24, -8, 8):
        cushion(m, x0 + 0.4, -13, x0 + 15.6, 8, 9, 13, "atlas_cream", "atlas_cream2")
        cushion(m, x0 + 0.4, 5, x0 + 15.6, 10, 12, 24, "atlas_cream")
    for s in (-1, 1):
        a, b = sorted((s * 24, s * 31))
        cushion(m, a, -13, b, 13, 4, 18, "atlas_cream")
    cushion(m, -30, 9, 30, 14, 6, 26, "atlas_cream2")
    block(m, -17, 3, 11, 4, 13, 22, "teal", 9)
    block(m, -8, 2, 9, 4, 13, 20, "fabric_oat", -10)
    block(m, 17, 3, 11, 4, 13, 22, "teal2", -7)
    block(m, 9, 1, 8, 4, 13, 19, "opt_yellow2", 12)
    m.box(24, -14, 8, 31, -5, 19, "fabric_rust")               # a throw
    for x in range(24, 31, 2):
        m.box(x, -14, 6, x + 1, -13, 9, "ochre2")
    return anchors(m, seats=[[-12.0, 1.5], [0.0, 1.5], [12.0, 1.5]])


def bed():
    m = model(36, 64, 32)
    m.box(-15, -29, 2, 15, 29, 7, "wood_warm2")
    for x in (-15, 12):
        m.box(x, -29, 0, x + 3, -26, 3, "bark")
    m.box(-16, -30, 4, 16, -28, 11, "wood_warm")
    m.box(-16, 27, 0, 16, 30, 28, "wood_warm2")                 # headboard, slatted
    for x in range(-14, 14, 4):
        m.box(x, 26, 10, x + 3, 27, 26, "wood_warm")
    m.box(-16, 26, 26, 16, 30, 29, "wood_warm")
    cushion(m, -14, -27, 14, 26, 7, 13, "white")
    for x in (-7, 7):
        cushion(m, x - 6, 14, x + 6, 25, 13, 18, "helix_white", "white2")
    block(m, 0, 13, 11, 4, 13, 20, "ochre2", 6)
    cushion(m, -15, -28, 15, 8, 8, 16, "corv_navy")
    for y in range(-24, 4, 7):                                   # quilting
        m.box(-14, y, 15, 14, y + 0.9, 16, "corv_navy2")
    m.box(-15, 5, 14, 15, 10, 17, "ivory")
    cushion(m, -15.6, -26, 15.6, -13, 9, 17, "fabric_rust")      # the blanket at the foot
    for y in (-24, -16):
        m.box(-15, y, 16, 15, y + 1.2, 17, "ochre")
    return m


def bunk():
    """Crew bunk with a locker at its head, long in y."""
    m = model(32, 64, 28)
    m.box(-14, -30, 0, 14, 18, 3, "gunmetal2")
    m.box(-14, -30, 3, 14, 18, 9, "steel2")
    for y in (-27, -4):                                          # drawers under it, on the side and the foot
        m.box(13, y, 4, 14, y + 20, 8, "gunmetal")
    m.box(-11, -31, 4, 11, -30, 8, "gunmetal")
    m.box(-3, -31.9, 5, 3, -31, 6, "steel")
    cushion(m, -13, -29, 13, 18, 9, 14, "white2")
    cushion(m, -8, 6, 8, 16, 14, 18, "white")
    cushion(m, -13.5, -29, 13.5, 2, 10, 16, "orange")
    m.box(-13, -1, 15, 13, 3, 17, "white")
    for y in (-22, -13):
        m.box(-13, y, 15, 13, y + 1, 16, "orange2")
    m.box(-15, -30, 3, -14, 18, 17, "gunmetal")                  # wall side rail, a net and a book
    block(m, 6, -20, 8, 6, 16, 18, "corv_navy", 14)
    m.box(-15, 18, 0, 15, 31, 25, "gunmetal")
    for x in (-14, 0.5):
        m.box(x, 17, 2, x + 13.5, 18, 23, "white2")
        m.box(x + 3, 16.4, 19, x + 10, 17, 20, "gunmetal2")
        m.box(x + 3, 16.4, 16, x + 10, 17, 17, "gunmetal2")
    m.box(9, 16.4, 11, 11, 17, 13, "lamp_green")
    m.box(-15, 18, 24, 15, 31, 25, "steel2")
    block(m, -6, 25, 13, 9, 25, 27, "olive", 7)                  # kit left on top
    return anchors(m, lights=[[5.25, -14.25]])


# ================================================================ tables


def plate(m, x, y, z, food):
    disc(m, x, y, 2.8, z, z + 1, "white")
    disc(m, x, y, 1.6, z + 1, z + 1.9, food)


def table_long():
    m = model(64, 30, 28)
    for x in (-24, 20):
        m.box(x, -9, 0, x + 4, 9, 2, "bark")
        m.box(x + 1, -3, 2, x + 3, 3, 14, "wood_warm2")
        m.box(x, -9, 12, x + 4, 9, 14, "bark")
    m.box(-22, -1, 6, 22, 1, 8, "bark")
    for k, y in enumerate(range(-12, 12, 6)):
        m.box(-30, y, 14, 30, y + 5.4, 16, ("wood_warm", "ochre2", "wood_warm", "wood_warm2")[k])
    m.box(-24, -2.5, 16, 24, 2.5, 17, "atlas_cream")
    for x in range(-24, 24, 6):
        m.box(x, -2.5, 16, x + 1, 2.5, 17, "fabric_rust")
    foods = ("war_red", "leaf3", "ochre", "fabric_rust")
    for k, x in enumerate((-21, -7, 7, 21)):
        for s in (-1, 1):
            plate(m, x, s * 7.5, 16, foods[(k + s) % 4])
            rod(m, x + 5, s * 6, 16, 19, 1, "glass")
            m.box(x - 4.5, s * 7.5 - 2, 16, x - 3.6, s * 7.5 + 2, 17, "steel")
    rod(m, 0, 0, 17, 21, 2, "teal2")
    bush(m, [((0, 0, 23), (4.5, 3.6, 2.6))], 3)
    for (x, y) in ((-2, -2), (2, 0), (0, 2), (3, -2)):
        m.ellipsoid((x, y, 25), (1.2, 1.2, 1.2), "war_red" if x > 0 else "white")
    for x in (-13, 13):
        candle(m, x, 0, 17)
    return anchors(m, lights=[[-9.75, 0.0], [9.75, 0.0]])


def table_coffee():
    m = model(36, 26, 18)
    legs(m, 28, 18, 8, "wood_warm2", 1.4)
    slab(m, rr_mask(m, -14, -9, 14, 9, 3), 3, 4, "bark")
    slab(m, rr_mask(m, -15, -10, 15, 10, 4), 7, 9, "wood_warm")
    slab(m, rr_mask(m, -12, -7, 12, 7, 3), 8, 9, "glass")
    block(m, -5, -1, 11, 8, 9, 11, "war_red2", 10)
    block(m, -5, -1, 10, 7, 11, 13, "corv_navy", -6)
    block(m, -5, -1, 9, 7, 13, 14, "ivory2", 14)
    rod(m, 5, -4, 9, 12, 1.8, "white")
    rod(m, 5, -4, 11, 12, 1.1, "bark")
    m.box(7, -4.5, 10, 8, -3.5, 11, "white")
    rod(m, 8, 3, 9, 11, 2.4, "fabric_oat")
    bush(m, [((8, 3, 12), (2.8, 2.8, 2))], 8, ("teal2", "leaf2", "leaf3"))
    return m


def table_bar():
    m = model(36, 22, 38)
    m.box(-16, -5, 0, 16, 9, 2, "bark2")
    m.box(-16, -6, 2, 16, 9, 21, "wood_warm2")
    for x in (-15, -4.6, 5.8):                                    # sunk front panels
        m.box(x, -7, 4, x + 9.2, -6, 19, "wood_warm")
        m.box(x + 1.5, -7, 6, x + 7.7, -6, 17, 0)
    bar(m, -16, 16, -9, 5, 1.1, "brass")
    for x in (-12, 11):
        m.box(x, -9, 4, x + 1, -6, 6, "brass")
    m.box(-16, -7, 20, 16, -6, 21, "window_dim")
    m.box(-17, -9, 21, 17, 10, 23, "steel")
    m.box(-17, -9, 21, 17, -8, 23, "bare_metal")
    m.box(-16, 5, 23, 16, 9, 26, "wood_warm2")
    for k, x in enumerate(range(-14, 15, 4)):                     # bottles on the back step
        c = ("teal", "war_red2", "ochre", "atlas_green2", "blue2", "umbra_violet", "ivory", "fabric_rust")[k % 8]
        h = (6, 5, 7, 5, 6, 7, 5, 6)[k % 8]
        rod(m, x, 7, 26, 26 + h, 1.5, c)
        rod(m, x, 7, 26 + h, 29 + h, 0.7, c)
        rod(m, x, 7, 29 + h, 30 + h, 0.8, "brass")
        m.box(x - 1, 5, 28, x + 1, 6, 30, "ivory2")
    for x in (-10, -6, 3):
        rod(m, x, -3, 23, 26, 1.3, "glass")
        rod(m, x, -3, 24, 25, 0.9, "ochre")
    rod(m, 10, -2, 23, 24, 3, "white")
    m.ellipsoid((9, -2, 25), (1.4, 1.4, 1.2), "ter_tip")
    m.ellipsoid((11.4, -1.6, 25), (1.4, 1.4, 1.2), "orange")
    return anchors(m, lights=[[0.0, 5.25]])


def counter():
    """The shared shop and lobby counter, 2 tiles: sunk front panels under a
    lit lip, a screen facing the customer, a card pad, a few goods."""
    m = model(68, 24, 26)
    m.box(-30, -8, 0, 30, 8, 3, "gunmetal2")
    m.box(-30, -8, 3, 30, 8, 13, "white2")
    for k in range(5):
        x = -29 + k * 11.8
        m.box(x, -9, 3, x + 10.8, -8, 12, "white")
        m.box(x + 1.5, -9, 5, x + 9.3, -8, 10, 0)
    m.box(-5, -9.6, 5, 5, -8, 10, "gunmetal")
    m.box(-4, -9.9, 6, 4, -9, 9, "cyan_dim")
    for s in (-1, 1):
        a, b = sorted((s * 30, s * 33))
        m.box(a, -10, 0, b, 10, 13, "gunmetal")
        m.box(a, -10, 6, b, 10, 8, "orange")
    m.box(-30, -9, 12, 30, -8, 13, "window_dim")
    slab(m, rr_mask(m, -33, -11, 33, 11, 2), 13, 15, "orange")
    slab(m, rr_mask(m, -32, -10, 32, 10, 2), 14, 15, "white")
    m.box(-31, 3, 14, 31, 9, 15, "white2")
    # the till: a tilted screen on a stand
    m.box(-6, 2, 15, 6, 6, 16, "gunmetal")
    for k in range(7):
        m.box(-9, 1 + k * 0.7, 16 + k, 9, 3 + k * 0.7, 17 + k, "gunmetal2")
        m.box(-8, 0.2 + k * 0.7, 16 + k, 8, 1 + k * 0.7, 17 + k, "cyan_dim" if 0 < k < 6 else "gunmetal2")
    for k in (2, 4):
        m.box(-6, 0.2 + k * 0.7, 16 + k, 1 + k, 1 + k * 0.7, 17 + k, "cyan")
    block(m, 16, -3, 7, 6, 15, 17, "gunmetal", -10)                 # card pad
    block(m, 16, -3, 4.5, 3, 17, 18, "cyan_dim", -10, soft=0)
    m.box(17.4, -6, 17, 18.6, -5, 18, "lamp_green")
    crate(m, -21, -1, 11, 9, 15, 7, "orange", "gunmetal", 9, "case")
    rod(m, -12, -4, 15, 19, 1.7, "ivory")                            # pens in a mug
    line3(m, (-12, -4, 18), (-11, -4, 22), "war_red")
    line3(m, (-12.6, -4, 18), (-13.4, -3, 21), "corv_navy")
    rod(m, 26, 2, 15, 18, 2.6, "fabric_oat")
    bush(m, [((26, 2, 20), (4, 3.6, 3))], 4)
    return anchors(m, lights=[[0.75, -0.75], [12.75, 3.75]], screen=[[0.0, -0.75]], keeper=[[0.0, -12.0]], customer=[[0.0, 12.0]])


def shelf():
    m = model(36, 18, 52)
    m.box(-16, -6, 0, 16, 7, 49, "wood_warm2")
    m.box(-14, -7, 3, 14, 5, 47, 0)
    m.box(-14, 5, 3, 14, 6, 47, "bark2")
    for z in (2, 13, 24, 35):
        m.box(-14, -6, z, 14, 5, z + 1, "wood_warm")
    m.box(-17, -7, 47, 17, 7, 49, "wood_warm")
    m.box(-17, -7, 0, 17, 7, 2, "bark")
    books(m, -14, 14, -4, 4, 3, 9, 1)
    books(m, -14, -3, -4, 4, 14, 9, 2)
    rod(m, 3, -1, 14, 17, 2.4, "white")
    bush(m, [((3, -1, 19), (4, 3.5, 2.6)), ((0, -4, 15), (1.4, 1, 3.4))], 5)
    m.box(9, -4, 14, 13, 2, 21, "brass")
    m.box(9.8, -5, 15, 12.2, -4, 20, "ivory")
    books(m, -14, 2, -4, 4, 25, 8, 3)
    rod(m, 8, -1, 25, 26, 2.4, "brass")                              # a globe on its stand
    m.ellipsoid((8, -1, 29.5), (3.6, 3.4, 3.6), "blue2")
    m.ellipsoid((7, -3.4, 30.5), (2, 1.4, 1.6), "leaf3")
    m.ellipsoid((10, -3, 28), (1.4, 1.2, 1), "ochre")
    books(m, 1, 14, -4, 4, 36, 9, 4)
    m.ellipsoid((-7, -1, 39), (5, 2, 1.6), "helix_white2")            # a model ship
    m.box(-10, -2, 39, -6, 0, 42, "orange")
    rod(m, -7, -1, 36, 38, 0.7, "steel")
    block(m, -8, 0, 12, 8, 49, 51, "corv_navy", 8)
    return m


def rug():
    """Woven rug, 2 x 2 tiles, flat enough to walk over."""
    m = model(62, 62, 2)
    X, Y = m.xy()
    inside = rr_mask(m, -28, -30, 28, 30, 3)
    m.g[inside, 0] = M["war_red2"]
    ax, ay = np.abs(X), np.abs(Y)
    r = np.maximum(ax, ay - 2)
    m.g[inside & (r < 26), 0] = M["atlas_cream"]
    m.g[inside & (r < 24), 0] = M["fabric_rust"]
    zig = (r >= 20) & (r < 24) & (((X + Y) % 6 < 2) | ((X - Y) % 6 < 2))
    m.g[inside & zig, 0] = M["corv_navy"]
    m.g[inside & (r < 20), 0] = M["corv_navy"]
    m.g[inside & (r < 19), 0] = M["fabric_rust"]
    d = ax + ay
    for lim, mat in ((25, "atlas_cream"), (23.5, "corv_navy"), (18, "atlas_cream"), (16.5, "war_red2"), (10, "ochre"), (7, "corv_navy"), (3, "atlas_cream")):
        m.g[inside & (r < 19) & (d < lim), 0] = M[mat]
    for (cx, cy) in ((-13, -14), (13, -14), (-13, 14), (13, 14)):     # small stars in the corners
        dd = np.abs(X - cx) + np.abs(Y - cy)
        m.g[inside & (dd < 5), 0] = M["ochre"]
        m.g[inside & (dd < 3), 0] = M["corv_navy"]
    fringe = (ax < 27) & (ay >= 30) & (ay < 31) & (np.floor(X) % 2 == 0)
    m.g[fringe, 0] = M["atlas_cream2"]
    return m


# ================================================================ lamps


def lamp_floor():
    m = model(36, 22, 54)
    disc(m, -11, 0, 5.4, 0, 2, "white")
    disc(m, -11, 0, 4.4, 2, 3, "white2")
    prev = None
    for k in range(29):
        a = k / 28.0 * math.pi * 0.86
        p = (-11 + 10.5 * (1 - math.cos(a)), 0, 3 + 45 * math.sin(min(a, math.pi / 2)) - 7 * max(0, 1 - math.sin(a)) * (a > math.pi / 2))
        if prev:
            line3(m, prev, p, "brass", r=0.7)
        prev = p
    x, z = prev[0], prev[2]
    for k in range(8):
        disc(m, x, 0, 2.2 + 5 * math.sin(min(1.0, k / 6.0) * math.pi / 2), z - k, z - k + 1, "ochre2" if k < 7 else "brass")
    disc(m, x, 0, 5.6, z - 8, z - 7, "lamp_amber")
    m.ellipsoid((x, 0, z - 9), (2, 2, 1.6), "lamp_amber")
    return anchors(m, lights=[[round(x * 0.75, 2), 0.0]])


def lamp_table():
    m = model(26, 26, 40)
    disc(m, 0, 0, 7, 0, 2, "bark")
    rod(m, 0, 0, 2, 12, 1.6, "wood_warm2")
    disc(m, 0, 0, 10, 12, 14, "wood_warm")
    disc(m, 0, 0, 9, 13, 14, "wood_warm2", 8)
    for k in range(5):
        disc(m, 0, 1, 4.6 - k * 0.4, 14 + k, 15 + k, "steel")
    for z in range(19, 33):
        disc(m, 0, 1, 4.2 - (z - 19) * 0.13, z, z + 1, "corv_navy2")
    for (x, zz, r) in ((0.5, 21, 2.6), (-1, 25.5, 1.9), (0.9, 29, 1.5)):
        m.ellipsoid((x, 0, zz), (r, 4.2 - (zz - 19) * 0.13, r), "umbra_violet", only_solid=True)
        m.box(x - 0.6, -4.5, zz - 0.6, x + 0.6, -1, zz + 0.6, "umbra_seam", only_solid=True)
    disc(m, 0, 1, 2.8, 33, 36, "steel")
    block(m, -5, -5, 6, 4, 14, 15, "ivory2", 20)
    return anchors(m, lights=[[0.0, 0.0]])


# ================================================================ displays


def trophy():
    m = model(30, 30, 50)
    slab(m, rr_mask(m, -11, -11, 11, 11, 2), 0, 3, "gunmetal2")
    slab(m, rr_mask(m, -9, -9, 9, 9, 1.5), 3, 23, "umbra_black")
    m.box(-7, -9, 6, 7, -8, 20, 0)
    m.box(-7, -8, 6, 7, -7, 20, "corv_navy2")
    m.box(-5, -8.9, 11, 5, -8, 16, "gold2")
    for z in (12, 14):
        m.box(-3, -9, z, 3, -8.2, z + 1, "dark")
    m.box(-9, -10, 3, 9, -9, 4, "window_dim")
    slab(m, rr_mask(m, -10, -10, 10, 10, 2), 23, 25, "gunmetal")
    slab(m, rr_mask(m, -10, -10, 10, 10, 2) & ~rr_mask(m, -9, -9, 9, 9, 2), 24, 25, "gold")
    for z, r in ((25, 4.6), (26, 4.2), (27, 2.6), (28, 1.4), (29, 1.2), (30, 1.8), (31, 1.2), (32, 2)):
        disc(m, 0, 0, r, z, z + 1, "gold2" if z < 27 else "gold")
    for z in range(33, 46):
        t = (z - 33) / 12.0
        disc(m, 0, 0, 2.6 + 4.6 * math.sqrt(t), z, z + 1, "gold", 0 if z < 36 else 1.4 + 4.6 * math.sqrt(t))
    disc(m, 0, 0, 7.6, 45, 46, "gold", 5.8)
    for s in (-1, 1):
        pts = [(s * 6, 0, 43), (s * 10, 0, 42.5), (s * 10.5, 0, 39), (s * 8, 0, 36), (s * 4.4, 0, 35)]
        for a, b in zip(pts, pts[1:]):
            line3(m, a, b, "gold", r=0.7)
    for k in range(5):                                                 # a star on the cup
        a = math.pi / 2 + k * TAU / 5
        m.box(1.9 * math.cos(a) - 0.6, -7, 40 + 1.9 * math.sin(a) - 0.6, 1.9 * math.cos(a) + 0.6, -5, 40 + 1.9 * math.sin(a) + 0.6, "ivory")
    return anchors(m, lights=[[0.0, 6.75]])


def ship_model():
    m = model(36, 32, 34)
    slab(m, rr_mask(m, -12, -8, 12, 8, 2), 0, 4, "wood_warm2")
    slab(m, rr_mask(m, -11, -7, 11, 7, 2), 4, 5, "umbra_black")
    m.box(-9, -9, 1, 9, -8, 3, "cyan_dim")
    m.box(-4, -9.6, 1, 4, -9, 3, "brass")
    line3(m, (0, 1, 5), (0, 0, 19), "steel", r=0.8)
    X, Y, Z = m._grid()
    ax = np.abs(X)
    front, back = -13 + ax * 0.75, 2 + ax * 0.42
    saw = ((ax % 8) < 4) & (Y > back - 2.5)
    wing = (Y > front) & (Y < back) & (ax < 17) & ~saw
    thick = np.clip(3.4 - ax * 0.16, 0.8, 9)
    m.fill(wing & (np.abs(Z - 21) < thick), "umbra_black")
    m.fill(wing & (np.abs(Z - 21) < thick) & (Y < front + 1.3), "steel2")
    body = (((X / 4.5) ** 2 + ((Y + 4) / 9.0) ** 2 + ((Z - 23) / 3.6) ** 2) <= 1)
    m.fill(body, "umbra_violet")
    m.fill(body & (Y < -7) & (Z > 23.5), "glass")
    m.fill(wing & (np.abs(ax - 7) < 0.6) & (Z > 21) & (np.abs(Z - 21) < thick), "umbra_seam")
    for s in (-1, 1):
        m.box(s * 3 - 1.2, 2, 20, s * 3 + 1.2, 4, 23, "engine_dim")
        line3(m, (s * 9, 3, 22), (s * 11, 6, 27), "umbra_violet", r=0.6)
    return anchors(m, lights=[[0.0, 5.25]])


def pedestal():
    """The shared holo plinth, 10 x 10 x 6: an octagon with a lit well."""
    m = model(24, 24, 13)
    X, Y, Z = m._grid()
    o = np.maximum(np.maximum(np.abs(X), np.abs(Y)), (np.abs(X) + np.abs(Y)) * 0.7071)
    m.fill((o < 10.6) & (Z < 2), "gunmetal2")
    m.fill((o < 8.2) & (Z < 10), "white2")
    side = (o < 9.2) & (Z >= 2) & (Z < 9)
    a = np.degrees(np.arctan2(Y, X)) % 45
    m.fill(side & (a > 14) & (a < 31), "white")
    m.fill((o < 9.4) & (o > 7) & (Z >= 4) & (Z < 6), "orange")
    m.fill((o < 10) & (Z >= 9) & (Z < 12), "gunmetal")
    m.fill((np.hypot(X, Y) < 7.4) & (Z >= 11), 0)
    m.fill((np.hypot(X, Y) < 7.4) & (Z >= 10) & (Z < 11), "dark")
    m.fill((np.hypot(X, Y) < 6.8) & (np.hypot(X, Y) > 5.4) & (Z >= 10) & (Z < 11), "cyan")
    m.fill((np.hypot(X, Y) < 2.4) & (Z >= 10) & (Z < 11), "cyan_dim")
    for k in range(4):
        b = k * TAU / 4 + TAU / 8
        rod(m, 8.4 * math.cos(b), 8.4 * math.sin(b), 12, 12.9, 0.8, "steel")
    m.anchor("holo", 0, 0)
    m.anchor("lights", 0, 0)
    m.extra["holo_z"] = 6
    return m


# ================================================================ on the wall
# Hung with their foot on a tile's north edge, front on -y.


def framed(w, h, frame, back):
    m = model(w + 4, 10, h + 3)
    m.box(-w / 2, -2, 0, w / 2, 1, h, frame)
    m.box(-w / 2 + 1, -2, 1, w / 2 - 1, -1, h - 1, 0)
    m.box(-w / 2 + 1, -1, 1, w / 2 - 1, 0, h - 1, back)
    return m


def face(m, y=-1):
    X, Y, Z = m._grid()
    return X, Z, (Y > y) & (Y < y + 1) & (m.g != 0)


def poster_belt():
    m = framed(30, 38, "gunmetal2", "corv_navy")
    X, Z, f = face(m)
    f = f & (np.abs(X) < 14) & (Z > 1) & (Z < 37)
    m.fill(f & (Z < 28), "corv_navy2")
    q = np.hypot(X, Z - 24)
    for r, mat in ((13, "ember"), (10.5, "orange"), (8, "ter_flower")):
        m.fill(f & (q < r) & (Z > 23), mat)
    rnd = random.Random(3)
    for _ in range(20):                                               # the belt
        x, z = rnd.uniform(-13, 13), rnd.uniform(13, 23)
        m.ellipsoid((x, -1, z), (rnd.uniform(1, 2.8), 1.2, rnd.uniform(0.8, 1.9)), rnd.choice(("rock1", "rock3", "rock4")))
    m.ellipsoid((1, -1.4, 19), (6, 1.8, 2.4), "white")                 # the miner, standing off the print
    m.box(-7, -2.4, 18, -3, -1, 20, "orange")
    m.box(4, -2.8, 19, 6, -1, 20.5, "cyan")
    line3(m, (6, -2, 17.5), (11, -2, 14), "lamp_amber")
    m.fill(f & (Z < 11), "dark")
    rows(m, -11, 8, -2, ["oo..ooo.o...ooo", "o.o.o...o....o.", "oo..oo..o....o.", "o.o.o...o....o.", "oo..ooo.ooo..o."], {"o": "orange"})
    m.box(6, -2, 5, 11, -1, 6, "white2")
    m.box(6, -2, 7, 9, -1, 8, "white2")
    return m


def poster_helix():
    m = framed(26, 34, "helix_white2", "helix_white")
    X, Z, f = face(m)
    for k in range(22):                                               # a real double helix
        z = 12 + k * 0.9
        a = k * 0.42
        for s, mat in ((1, "helix_cyan"), (-1, "blue2")):
            x, y = 6.5 * math.sin(a) * s, -1.6 - 0.9 * math.cos(a) * s
            m.box(x - 1, y - 0.6, z, x + 1, y + 0.6, z + 1.4, mat)
        if k % 3 == 0:
            w = abs(6.5 * math.sin(a))
            m.box(-w, -2, z, w, -1, z + 0.9, "helix_white2")
    m.box(-10, -2, 7, 10, -1, 8, "gunmetal2")
    m.box(-10, -2, 4, 4, -1, 5, "helix_cyan")
    m.box(6, -2, 3, 10, -1, 6, "gunmetal2")
    return m


def poster_atlas():
    m = framed(34, 26, "atlas_green2", "atlas_cream")
    X, Z, f = face(m)
    f = f & (np.abs(X) < 16)
    m.fill(f & (Z > 16) & (Z < 24), "atlas_green")
    rows(m, -14, 22, -2, ["ccc.ccc.c...ccc.ccc", "c.c..c..c...c.c.c..", "ccc..c..c...ccc.ccc", "c.c..c..c...c.c...c", "c.c..c..ccc.c.c.ccc"], {"c": "atlas_cream"})
    m.box(8, -2, 19, 13, -1, 20, "orange")
    m.box(11, -2, 17.6, 13, -1, 21.4, "orange")
    for k, mat in enumerate(("orange", "blue2", "opt_yellow2")):       # containers behind the hauler
        x = -14 + k * 7
        m.box(x, -3, 6, x + 6, -1, 12, mat)
        for i in (1, 3, 5):
            m.box(x + i, -3, 7, x + i + 0.9, -2, 11, "dark")
    m.box(7, -3, 6, 14, -1, 11, "white2")
    m.box(11, -3.6, 8, 14, -2, 11, "glass")
    m.box(-14, -2, 4, 14, -1, 5, "atlas_green2")
    return m


def tube(m, pts, mat, r=0.8, y=-2.2):
    for a, b in zip(pts, pts[1:]):
        line3(m, (a[0], y, a[1]), (b[0], y, b[1]), mat, r=r)


def neon_noodle():
    m = model(34, 12, 30)
    m.box(-15, 0, 0, 15, 2, 27, "umbra_black")
    for (x, z) in ((-13, 2), (12, 2), (-13, 24), (12, 24)):
        m.box(x, -1, z, x + 1, 0, z + 1, "steel")
    tube(m, [(-12 + k, 12 - 0.0 * k) for k in range(0, 23)], "lamp_red")
    tube(m, [(11 * math.cos(a), 12 - 8.5 * math.sin(a)) for a in np.linspace(0, math.pi, 22)], "lamp_red")
    tube(m, [(-5, 2.6), (5, 2.6)], "lamp_red")
    for k, x in enumerate((-6, -1, 4)):                                 # noodles, then steam
        tube(m, [(x - 1.5, 13), (x, 15), (x + 1.5, 13)], "lamp_amber", 0.6)
        tube(m, [(x + 1.3 * math.sin(t * 0.9), 17 + t) for t in range(0, 8 - k)], "ivory", 0.4)
    tube(m, [(5, 13), (13, 24)], "cyan")
    tube(m, [(8, 13), (14.5, 21)], "cyan")
    return anchors(m, lights=[[0.0, 1.5]])


def neon_planet():
    m = model(38, 12, 30)
    m.box(-17, 0, 0, 17, 2, 27, "umbra_black")
    for (x, z) in ((-15, 2), (14, 2), (-15, 24), (14, 24)):
        m.box(x, -1, z, x + 1, 0, z + 1, "steel")
    tube(m, [(7.5 * math.cos(a), 13.5 + 7.5 * math.sin(a)) for a in np.linspace(0, TAU, 40)], "engine_ring")
    tube(m, [(-5, 17), (0, 18), (5, 17.4)], "engine_dim", 0.6)
    ringp = [(15 * math.cos(a), 13.5 + 3.6 * math.sin(a) - 0.3 * 15 * math.cos(a)) for a in np.linspace(math.pi, TAU, 26)]
    tube(m, ringp, "lamp_amber", y=-3.2)
    for s in (-1, 1):
        tube(m, [(s * 15 * math.cos(a), 13.5 + 3.6 * math.sin(a) - s * 0.3 * 15 * math.cos(a)) for a in np.linspace(0, 0.95, 9)], "lamp_amber")
    tube(m, [(12 + 1.8 * math.cos(a), 22 + 1.8 * math.sin(a)) for a in np.linspace(0, TAU, 12)], "cyan", 0.6)
    for (x, z) in ((-12, 22), (-9, 4), (13, 5)):
        tube(m, [(x - 1.4, z), (x + 1.4, z)], "ivory", 0.4)
        tube(m, [(x, z - 1.4), (x, z + 1.4)], "ivory", 0.4)
    return anchors(m, lights=[[0.0, 1.5]])


def screen_wall():
    m = framed(34, 22, "gunmetal2", "corv_navy2")
    m.box(-17, -3, 21, 17, -1, 22, "steel2")
    rnd = random.Random(2)
    for _ in range(16):
        x, z = rnd.randint(-15, 13), rnd.randint(6, 19)
        m.box(x, -1.9, z, x + 1, -1, z + 1, rnd.choice(("solar_line", "lamp_white", "solar_line")))
    route = [(-12, 9), (-6, 14), (1, 12), (6, 17), (12, 14)]
    for a, b in zip(route, route[1:]):
        line3(m, (a[0], -1.5, a[1]), (b[0], -1.5, b[1]), "cyan_dim")
    for k, (x, z) in enumerate(route):
        ring(m, x, z, 0, 1.9 if k in (0, 4) else 1.3, -2, -1, "lamp_amber" if k == 4 else "cyan")
    m.box(-15, -2, 2, 3, -1, 4, "window_dim")
    m.box(4, -2, 2, 10, -1, 4, "gunmetal")
    for x in (12, 14):
        m.box(x, -2, 2, x + 1, -1, 4, "lamp_green")
    return anchors(m, lights=[[0.0, 1.5]])


def banner():
    """The shared brand totem, 8 x 4 x 34: a raised emblem between rails."""
    m = model(20, 12, 70)
    m.box(-9, -4, 0, 9, 4, 4, "gunmetal")
    m.box(-7, -2, 4, 7, 3, 64, "dark")
    for x in (-8, 6):
        m.box(x, -4, 4, x + 2, 4, 64, "gunmetal2")
        m.box(x, -4, 12, x + 2, -3, 14, "orange2")
    m.box(-6, -3, 5, 6, -2, 7, "cyan_dim")
    X, Y, Z = m._grid()
    d = np.abs(X) + np.abs(Z - 52) * 0.95
    front = (Y > -3) & (Y < -2)
    m.fill((Y > -4) & (Y < -2) & (d < 6) & (d > 3.2), "orange")
    m.fill((Y > -4) & (Y < -2) & (d < 2), "orange2")
    for k, mat in ((0, "orange"), (1, "orange"), (2, "orange2"), (3, "orange2")):
        c = np.abs(Z - (37 - k * 7) - np.abs(X) * 0.9)
        m.fill((Y > -4) & (Y < -2) & (np.abs(X) < 6) & (c < 1.7), mat)
    m.fill(front & (Z > 9) & (Z < 60) & (np.abs(X) > 5.2) & (np.abs(X) < 6), "steel2")
    m.box(-9, -4, 64, 9, 4, 67, "gunmetal")
    m.box(-9, -4, 64, 9, -3, 66, "orange")
    m.box(-7, -2, 66, 7, 2, 68, "lamp_white")
    return anchors(m, lights=[[-2.25, 0.75], [2.25, 0.75]])


# ================================================================ each base's own things (vx_bh_*)


def orrery():
    """The Yard: a brass orrery on a round table."""
    m = model(44, 40, 44)
    disc(m, 0, 0, 10, 0, 2, "bark")
    rod(m, 0, 0, 2, 14, 3, "wood_warm2")
    disc(m, 0, 0, 16, 14, 17, "wood_warm")
    disc(m, 0, 0, 15, 16, 17, "corv_navy", 5)
    disc(m, 0, 0, 5, 17, 19, "brass")
    rod(m, 0, 0, 19, 27, 1, "brass")
    m.ellipsoid((0, 0, 30), (4, 4, 4), "lamp_amber")
    X, Y, Z = m._grid()
    for r, z, a, pr, mat in ((9, 25, 0.6, 1.7, "fabric_rust"), (13, 23, 3.4, 2.4, "blue2"), (17.5, 27, 5.1, 3, "ochre")):
        q = np.hypot(X, Y)
        m.fill((np.abs(q - r) < 0.6) & (Z >= z) & (Z < z + 1), "brass")
        x, y = r * math.cos(a), r * math.sin(a)
        line3(m, (0, 0, z), (x, y, z), "gold2", r=0.4)
        m.ellipsoid((x, y, z + 1), (pr, pr, pr), mat)
    m.fill((np.abs(np.hypot(X - 17.5 * math.cos(5.1), Y - 17.5 * math.sin(5.1)) - 4.4) < 0.7) & (Z >= 27.5) & (Z < 28.5), "ivory2")
    return m


def coffee_cart():
    """The Yard: a coffee cart with a machine, cups and a cake under glass."""
    m = model(48, 28, 50)
    for x in (-17, 17):
        m.cylinder((x, -8, 4), 4, 2, "y", "dark")
        m.cylinder((x, -9, 4), 2, 2, "y", "brass")
        m.cylinder((x, 7, 4), 4, 2, "y", "dark")
    m.box(-20, -9, 6, 20, 9, 22, "teal2")
    for x in (-18, 1):
        m.box(x, -10, 8, x + 17, -9, 20, "teal")
        m.box(x + 2, -10, 10, x + 15, -9, 18, 0)
    m.box(-22, -11, 22, 22, 11, 24, "wood_warm")
    m.box(-17, -3, 24, -1, 8, 37, "steel")                              # the machine
    m.box(-15, -4, 26, -3, -3, 30, "dark")
    m.box(-16, -5, 33, -2, -3, 36, "war_red")
    for x in (-12, -6):
        rod(m, x, -4, 30, 33, 0.9, "bare_metal")
        rod(m, x, -5, 24, 27, 1.5, "ivory")
    for k in range(4):
        rod(m, -14 + k * 3.6, 3, 37, 40, 1.4, "white")
    m.box(-16, -4, 31, -14, -3, 32, "lamp_green")
    disc(m, 8, 1, 6, 24, 25, "white")                                    # the cake
    disc(m, 8, 1, 4.6, 25, 29, "fabric_rust")
    disc(m, 8, 1, 4.8, 28, 30, "ivory")
    m.box(8, -5, 25, 13, 1, 31, 0)
    for k in range(5):
        m.ellipsoid((8 + 3.4 * math.cos(k * 1.1 + 1), 1 + 3.4 * math.sin(k * 1.1 + 1), 30.6), (1, 1, 1), "war_red")
    rod(m, 18, 5, 24, 30, 1.8, "ochre2")
    for x in (-21, 20):
        rod(m, x, 9, 24, 46, 0.8, "brass")
    for x in range(-22, 22, 4):                                          # a striped canopy
        for y in range(5, 12):
            m.box(x, y, 44 + (y - 5) * 0.4, x + 4, y + 1, 46 + (y - 5) * 0.4, "white" if (x // 4) % 2 else "fabric_rust")
    return m


def stove():
    """The ice base: a round iron stove with a fire in it, a kettle, its
    flue, and split logs beside it."""
    m = model(48, 32, 66)
    slab(m, rr_mask(m, -20, -12, 12, 12, 3), 0, 2, "rock3")
    for (x, y) in ((-10, -5), (2, -5), (-10, 5), (2, 5)):
        rod(m, x, y, 2, 6, 1.2, "gunmetal2")
    X, Y, Z = m._grid()
    q = np.hypot(X + 4, Y)
    m.fill((q < 8 + 1.8 * np.sin((Z - 6) / 20.0 * math.pi)) & (Z >= 6) & (Z < 26), "gunmetal2")
    for z in (6, 15, 25):
        disc(m, -4, 0, 10, z, z + 1.5, "gunmetal")
    m.box(-9, -11, 9, 1, -6, 14.9, 0)
    m.box(-9, -7, 9, 1, -6, 15, "ember")
    m.box(-8, -8, 9, 0, -7, 11, "bark")
    for x, h in ((-8, 13), (-6, 14.5), (-4, 13), (-2, 14.5), (-1, 12)):
        m.box(x, -8.4, 10, x + 1.4, -7, h, "fire_orange")
        m.box(x, -8.8, 10, x + 1, -8, h - 2, "fire_yellow")
    m.box(-10, -11, 14.9, 2, -8, 16, "brass")
    rod(m, -4, 4, 27, 64, 2.6, "gunmetal")
    for z in (36, 50):
        rod(m, -4, 4, z, z + 2, 3.2, "brass")
    m.ellipsoid((-7, -3, 30), (3.6, 3.4, 3), "copper")                    # the kettle
    line3(m, (-10, -4, 30), (-13, -5, 33), "copper", r=0.6)
    rod(m, -7, -3, 33, 34, 1, "brass")
    for k, (x, z) in enumerate(((13, 3), (18, 3), (15.5, 7), (20.5, 7), (18, 11))):
        m.cylinder((x, -9, z), 2.4, 16, "y", "bark")
        m.cylinder((x, -10, z), 2, 1, "y", "wood_warm" if k % 2 else "ochre")
    return lights(m, (-4, -9))


def pine():
    """The ice base: a snowed-on pine in a wooden tub, a few lights on it."""
    m = model(38, 38, 72)
    disc(m, 0, 0, 10, 0, 13, "wood_warm2")
    for z in (3, 10):
        disc(m, 0, 0, 10.8, z, z + 1.5, "steel2", 9)
    disc(m, 0, 0, 9, 12, 13.5, "white")
    rod(m, 0, 0, 12, 24, 1.8, "bark")
    X, Y, Z = m._grid()
    a = np.arctan2(Y, X)
    q = np.hypot(X, Y)
    for k, (z0, r) in enumerate(((18, 17), (28, 14.5), (38, 11.5), (48, 8.5), (57, 5.5))):
        t = (Z - z0) / 14.0
        edge = r * (1 - t) * (0.86 + 0.14 * np.cos(a * 9 + k))
        tier = (q < edge) & (Z >= z0) & (Z < z0 + 14)
        m.fill(tier, "pine1")
        m.fill(tier & (np.cos(a * 9 + k) < -0.5), "pine2")
        m.fill(tier & (q > edge - 2.2) & (t > 0.08) & (t < 0.42) & (np.cos(a * 5 + k * 2) > 0.1), "white")
    for k in range(13):
        b, z = k * 2.4, 22 + k * 3.2
        r = 15.5 * (1 - (z - 18) / 56.0)
        m.ellipsoid((r * math.cos(b), r * math.sin(b), z), (1.1, 1.1, 1.1), "lamp_amber")
    return m


def ski_rack():
    """The ice base: skis, poles, an ice axe and boots on a stand."""
    m = model(46, 22, 62)
    m.box(-20, -5, 0, 20, 7, 3, "wood_warm2")
    for x in (-20, 18):
        m.box(x, 3, 3, x + 2, 6, 44, "wood_warm")
    for z in (16, 40):
        m.box(-20, 2, z, 20, 5, z + 3, "wood_warm")
    for x, c in ((-15, "war_red"), (-11, "war_red"), (-4, "blue"), (0, "blue")):
        m.box(x, 0, 3, x + 2.6, 2, 54, c)
        m.box(x, -1, 53, x + 2.6, 1, 58, c)
        m.box(x, -1, 24, x + 2.6, 0, 30, "gunmetal")
        m.box(x + 0.6, -0.4, 34, x + 2, 0.4, 50, "white")
    for x in (6, 9):
        rod(m, x, 1, 5, 46, 0.7, "steel")
        rod(m, x, 1, 40, 47, 1.2, "dark")
        disc(m, x, 1, 2, 8, 9, "steel")
    line3(m, (14, 1, 10), (14, 1, 42), "wood_warm2", r=0.9)                # the axe
    line3(m, (10.5, 1, 40), (18, 1, 43), "bare_metal", r=0.8)
    for x in (-12, -5):
        m.box(x, -9, 0, x + 4, -2, 3, "bark")
        m.box(x, -5, 3, x + 4, -2, 10, "ochre2")
        m.box(x, -5, 9, x + 4, -2, 11, "fabric_oat")
    m.box(8, -8, 3, 17, 0, 9, "fabric_rust")                               # a folded jumper
    m.box(8, -8, 5, 17, -7, 6, "white")
    return m


def anvil():
    """The clan base: an anvil on a stump, hammer and hot blade on it."""
    m = model(44, 32, 38)
    disc(m, 0, 2, 11, 0, 14, "bark")
    disc(m, 0, 2, 10, 13, 15, "wood_warm")
    for r in (3, 6, 8.6):
        disc(m, 0, 2, r + 0.5, 14, 15, "wood_warm2", r - 0.4)
    disc(m, 0, 2, 11.7, 4, 6, "gunmetal", 10)
    m.box(-8, -3, 15, 8, 7, 18, "opt_iron")
    m.box(-4, -1, 18, 4, 5, 23, "opt_iron2")
    m.box(-10, -3, 23, 9, 7, 29, "opt_iron")
    for k in range(9):
        w = 4.6 - k * 0.45
        m.box(9 + k, 2 - w, 25 + k * 0.2, 10 + k, 2 + w, 29, "opt_iron")
    m.box(-10, -3, 28, 9, 7, 29, "bare_metal")
    line3(m, (-9, 0, 29.6), (7, 4, 29.6), "fire_orange", r=0.9)
    line3(m, (-15, -1.4, 29.6), (-9, 0, 29.6), "gunmetal", r=0.8)
    line3(m, (-2, -9, 16), (4, -4, 28), "wood_warm", r=0.8)                 # hammer leaning on it
    block(m, 4, -4, 9, 5, 26, 31, "steel2", 20)
    crate(m, -16, -6, 9, 9, 0, 11, "rusty", "gunmetal", 12, "slat")
    for k in range(3):
        block(m, 15, -8 + k * 0.5, 9, 4, k * 3, k * 3 + 2.6, ("copper", "steel", "brass")[k], k * 9)
    return m


def crucible():
    """The clan base: a crucible of molten metal hung in a frame over moulds."""
    m = model(52, 34, 60)
    for x in (-22, 18):
        m.box(x, -9, 0, x + 4, 9, 3, "gunmetal2")
        m.box(x, -2, 3, x + 4, 2, 48, "rusty")
        line3(m, (x + 2, -8, 3), (x + 2, -1, 20), "gunmetal", r=0.8)
    m.box(-24, -3, 48, 24, 3, 53, "rusty")
    for x in range(-22, 24, 6):
        m.box(x, -4, 50, x + 1.4, -3, 51.4, "steel")
    for s in (-1, 1):
        for z in range(36, 48, 3):
            m.box(s * 9 - 1, -1, z, s * 9 + 1, 1, z + 2, "steel2")
    X, Y, Z = m._grid()
    q = np.hypot(X, Y)
    m.fill((q < 8 + (Z - 18) * 0.22) & (Z >= 18) & (Z < 36), "opt_iron2")
    for z in (22, 33):
        m.fill((q < 9.6 + (z - 18) * 0.22) & (Z >= z) & (Z < z + 2), "gunmetal")
    m.fill((q < 9.6) & (Z >= 34) & (Z < 36), 0)
    disc(m, 0, 0, 9.6, 33, 35, "fire_orange")
    for (x, y, r) in ((-3, 2, 3.4), (4, -2, 2.6)):
        disc(m, x, y, r, 34, 35, "fire_yellow")
    m.box(-1.6, -13.4, 32, 1.6, -9, 35, "opt_iron2")
    m.box(-14, -13, 0, 14, 10, 4, "rock3")
    for k in range(4):                                                       # ingot moulds, cooling
        x = -12 + k * 6.4
        m.box(x, -10, 3, x + 4.6, 6, 4, ("fire_yellow", "fire_orange", "ember", "copper")[k])
    return lights(m, (0, -6))


def trophies_iron():
    """The clan base: a rack of cogs, a chain, a clan shield and a horn."""
    m = model(46, 20, 58)
    m.box(-20, -4, 0, 20, 6, 3, "gunmetal2")
    for x in (-20, 17):
        m.box(x, 0, 3, x + 3, 4, 54, "rusty")
    m.box(-21, -1, 51, 21, 5, 55, "rusty")
    X, Y, Z = m._grid()
    a = np.arctan2(Z - 33, X + 7)
    q = np.hypot(X + 7, Z - 33)
    m.fill((q < 10 + 1.8 * (np.cos(a * 10) > 0)) & (q > 3) & (Y > -2) & (Y < 1), "opt_iron")
    m.fill((q < 7.6) & (q > 5.6) & (Y > -2) & (Y < 1) & (np.cos(a * 5) < 0.6), 0)
    m.fill((q < 3.6) & (q > 1.4) & (Y > -3) & (Y < 1), "copper")
    q2, a2 = np.hypot(X - 8, Z - 21), np.arctan2(Z - 21, X - 8)
    m.fill((q2 < 6.6 + 1.6 * (np.cos(a2 * 7 + 0.4) > 0)) & (q2 > 2) & (Y > -2) & (Y < 1), "copper")
    q3 = np.maximum(np.abs(X - 9) * 1.1, np.abs(Z - 41) * 0.85 + np.maximum(0, 41 - Z) * 0.25)
    m.fill((q3 < 8) & (Y > -3) & (Y < 0), "olive")
    m.fill((q3 < 8) & (q3 > 6.6) & (Y > -4) & (Y < 0), "ochre2")
    m.box(7.6, -4, 36, 10.4, -2, 46, "ochre")
    m.box(4, -4, 40, 14, -2, 42.6, "ochre")
    for z in range(5, 50, 4):
        m.box(-17, -3, z, -14.6, -1, z + 3, "steel")
    m.box(-12, -5, 3, 10, 3, 8, "rusty")
    m.box(-11, -4, 8, 9, 2, 10, "steel2")
    return m


def jukebox():
    """The den: an old jukebox, arched and lit."""
    m = model(38, 28, 58)
    X, Y, Z = m._grid()
    arch = (np.abs(X) < 15) & ((Z < 38) | (np.hypot(X, Z - 38) < 15))
    m.fill(arch & (Y > -7) & (Y < 9), "wood_warm2")
    q = np.where(Z < 38, np.abs(X), np.hypot(X, Z - 38))
    front = (Y > -9) & (Y < -6)
    m.fill(front & arch & (q > 12) & (Z > 4), "fire_orange")
    m.fill(front & arch & (q > 13.6) & (Z > 4), "brass")
    m.fill((Y > -9) & (Y < -7) & arch & (q > 9.4) & (q < 11) & (Z > 12), "teal_glow_dim")
    m.fill((Y > -9) & (Y < -6) & (np.hypot(X, Z - 39) < 9) & (Z > 32), "corv_navy2")
    for k in range(5):                                                     # the records behind the glass
        m.box(-7 + k * 3, -9, 34, -5.6 + k * 3, -8, 42 - abs(k - 2), ("war_red", "ivory", "teal", "ochre", "umbra_violet")[k])
    m.box(-10, -11, 27, 10, -6, 31, "brass")
    for k in range(8):
        m.box(-9 + k * 2.4, -12, 28, -7.6 + k * 2.4, -11, 30, "ivory" if k % 3 else "lamp_red")
    m.box(-10, -8, 6, 10, -6, 25, "bark2")
    for k in range(6):
        m.box(-9 + k * 3.4, -9, 7, -8 + k * 3.4, -8, 24, "brass")
    m.box(-16, -8, 0, 16, 10, 4, "gunmetal2")
    return lights(m, (0, -8))


def card_table():
    """The den: a card game left on a cable drum, three stools round it."""
    m = model(56, 50, 28)
    disc(m, 0, 0, 15, 0, 3, "wood_warm2")
    disc(m, 0, 0, 7, 3, 15, "bark")
    disc(m, 0, 0, 17, 15, 18, "wood_warm")
    disc(m, 0, 0, 15, 17, 18, "atlas_green2")
    rnd = random.Random(4)
    for k in range(3):
        a = k * TAU / 3 + 0.5
        x, y = 10 * math.cos(a), 10 * math.sin(a)
        for c in range(3):
            block(m, x + (c - 1) * 2.6, y + (c % 2), 2.6, 3.6, 18, 19, "ivory", math.degrees(a) + c * 14 + 90, soft=0)
        for c, mat in enumerate(("war_red", "blue", "ivory2")):
            rod(m, x * 0.55 + c * 2 - 2, y * 0.55, 18, 19 + rnd.randint(1, 3), 1, mat)
        sx, sy = 23 * math.cos(a), 20 * math.sin(a)
        rod(m, sx, sy, 0, 9, 1.4, "gunmetal")
        disc(m, sx, sy, 4.6, 9, 12, ("fabric_rust", "olive", "corv_navy")[k])
    rod(m, 2, 2, 18, 25, 1.7, "atlas_green")
    rod(m, 2, 2, 25, 28, 0.8, "atlas_green")
    rod(m, -5, 5, 18, 21, 1.4, "glass")
    return m


def loot():
    """The den: this month's takings, half under a tarp."""
    m = model(54, 40, 36)
    crate(m, -12, 4, 20, 18, 0, 17, "wood_warm2", "gunmetal", 8, "slat")
    crate(m, 10, 6, 18, 16, 0, 13, "steel2", "gunmetal2", -12, "case")
    crate(m, -11, 5, 13, 11, 17, 10, "war_red2", "gunmetal", -14, "case")
    X, Y, Z = m._grid()
    drape = (X > 1) & (X < 21) & (Y > -4) & (Y < 16)                      # the tarp over the middle one
    m.fill(drape & (np.abs(Z - 14 - 1.2 * np.sin(X * 0.7)) < 1), "olive")
    m.fill((X > 3) & (X < 20) & (Y > -6 + np.sin(X * 0.9)) & (Y < -3.4) & (Z > 4 + 2 * np.sin(X * 0.5)) & (Z < 14), "olive2")
    # an open strongbox spilling credits
    m.box(-8, -17, 0, 8, -6, 8, "corv_navy")
    m.box(-7, -16, 6, 7, -7, 8, 0)
    m.box(-7, -16, 5, 7, -7, 6, "gold2")
    m.box(-8, -6, 8, 8, -4.6, 17, "corv_navy")
    m.box(-7, -7, 9, 7, -6, 16, "corv_navy2")
    rnd = random.Random(2)
    for _ in range(22):
        x, y = rnd.uniform(-6, 6), rnd.uniform(-15, -8)
        rod(m, x, y, 6, 7 + rnd.randint(0, 2), 1.3, rnd.choice(("gold", "gold", "ivory2", "teal")))
    for _ in range(12):
        rod(m, rnd.uniform(8, 18), rnd.uniform(-17, -8), 0, 1, 1.3, "gold")
    m.ellipsoid((17, -12, 3), (2.6, 2.4, 3), "umbra_violet")
    return m


def neon_stand():
    """The den: a salvaged OPEN sign on a pole, wired to a battery."""
    m = model(48, 22, 64)
    slab(m, rr_mask(m, -9, -6, 9, 6, 2), 0, 3, "gunmetal2")
    rod(m, 0, 1, 3, 40, 1.3, "steel2")
    m.box(-21, 0, 40, 21, 3, 60, "umbra_black")
    for (a, b, c, d) in ((-22, 22, 39, 41), (-22, 22, 59, 61), (-22, -20, 39, 61), (20, 22, 39, 61)):
        m.box(a, -2, c, b, 3, d, "rusty")
    m.box(-22, -2, 52, -20, 3, 57, "steel")
    glyph = ["ooo.ooo.ooo.o..o", "o.o.o.o.o...oo.o", "o.o.ooo.oo..o.oo", "o.o.o...o...o..o", "ooo.o...ooo.o..o"]
    for r, row in enumerate(glyph):
        for c, ch in enumerate(row):
            if ch == "o":
                m.box(-19 + c * 2.4, -1, 54 - r * 2.4, -16.6 + c * 2.4, 0, 56.4 - r * 2.4, "red_glow_dim" if c < 8 else "teal_glow_dim")
    block(m, 14, -3, 11, 9, 0, 9, "hazard", 14, top="dark")
    line3(m, (12, -2, 9), (3, 0, 22), "dark", r=0.5)
    line3(m, (3, 0, 22), (5, 1, 40), "dark", r=0.5)
    return lights(m, (0, -1))


def herbs():
    """The garden: a raised bed of herbs with name tags and a watering can."""
    m = model(46, 34, 34)
    tub(m, 40, 28, 14, "wood_warm2", "wood_warm", "wood_warm")
    rnd = random.Random(12)
    kinds = (("leaf3", "ter_tip", 4), ("teal2", "leaf3", 5), ("leaf1", "umbra_violet", 8), ("leaf2", "leaf3", 5), ("ter_moss", "white", 6))
    for k, (a, b, h) in enumerate(kinds):
        x = -16 + k * 8
        m.box(x - 3.4, -12, 12, x - 3, 12, 13, "bark2")
        for y in range(-9, 11, 5):
            m.ellipsoid((x + rnd.uniform(-0.6, 0.6), y, 13 + h * 0.4), (2.9, 2.5, h * 0.55), a)
            for _ in range(5):
                xx, yy = x + rnd.uniform(-2.4, 2.4), y + rnd.uniform(-2, 2)
                m.box(xx, yy, 12 + h * 0.6, xx + 1, yy + 1, 13 + h, b)
        m.box(x - 1, -13, 14, x + 1.4, -12, 18, "ivory")
        m.box(x, -14, 9, x + 0.9, -12, 15, "wood_warm")
    rod(m, 15, 7, 13, 21, 3.4, "copper")
    line3(m, (18, 7, 15), (22, 7, 22), "copper", r=0.7)
    line3(m, (12, 7, 20), (12, 7, 25), "brass", r=0.6)
    line3(m, (12, 7, 25), (17, 7, 22), "brass", r=0.6)
    return m


def trellis():
    """The garden: tomatoes climbing a trellis over a long tub."""
    m = model(46, 30, 62)
    tub(m, 40, 20, 13, "helix_white2", "white")
    m.box(-20, -11, 5, 20, 11, 7, "copper")
    m.box(-18, -9, 11, 18, 9, 12, "ter_soil")
    for x in range(-16, 17, 8):
        rod(m, x, 2, 11, 56, 0.9, "wood_warm")
    for z in range(20, 58, 9):
        bar(m, -18, 18, 2, z, 0.8, "wood_warm2")
    rnd = random.Random(7)
    blobs = [((rnd.uniform(-15, 15), rnd.uniform(0, 3), rnd.uniform(18, 53)), (rnd.uniform(3, 4.6), 2.6, rnd.uniform(3, 4.6))) for _ in range(24)]
    leaves(m, blobs, 5, holes=0.22)
    for _ in range(18):
        x, z = rnd.uniform(-15, 15), rnd.uniform(17, 50)
        m.ellipsoid((x, -1.6, z), (1.9, 1.9, 1.8), rnd.choice(("war_red", "war_red", "fabric_rust", "ochre")))
        m.box(x - 0.5, -2, z + 1.4, x + 0.5, -1, z + 2.4, "leaf3")
    return m


MODELS = {
    "vx_decor_fern": fern, "vx_decor_palm": palm, "vx_decor_bonsai": bonsai, "vx_decor_vines": vines, "vx_decor_shrub": shrub,
    "vx_decor_bamboo": bamboo, "vx_decor_bloom": bloom, "vx_decor_cactus": cactus, "vx_decor_tree_small": tree_small,
    "vx_decor_hydro": hydro, "vx_decor_tree_big": tree_big, "vx_decor_flowers": flowers,
    "vx_decor_chair_lounge": armchair, "vx_decor_bench": bench, "vx_decor_table_long": table_long, "vx_decor_table_coffee": table_coffee,
    "vx_decor_table_bar": table_bar, "vx_decor_sofa": sofa, "vx_decor_bed": bed, "vx_decor_shelf": shelf, "vx_decor_rug": rug,
    "vx_decor_lamp_floor": lamp_floor, "vx_decor_lamp_table": lamp_table,
    "vx_decor_trophy": trophy, "vx_decor_ship_model": ship_model,
    "vx_decor_poster_belt": poster_belt, "vx_decor_poster_helix": poster_helix, "vx_decor_poster_atlas": poster_atlas,
    "vx_decor_neon_noodle": neon_noodle, "vx_decor_neon_planet": neon_planet, "vx_decor_screen": screen_wall,
    "vx_int_counter": counter, "vx_int_planter_big": planter_big, "vx_int_bunk": bunk, "vx_int_banner": banner, "vx_int_pedestal": pedestal,
    "vx_bh_orrery": orrery, "vx_bh_coffee": coffee_cart, "vx_bh_stove": stove, "vx_bh_pine": pine, "vx_bh_skis": ski_rack,
    "vx_bh_anvil": anvil, "vx_bh_crucible": crucible, "vx_bh_gears": trophies_iron, "vx_bh_jukebox": jukebox,
    "vx_bh_cards": card_table, "vx_bh_loot": loot, "vx_bh_neon": neon_stand, "vx_bh_herbs": herbs, "vx_bh_trellis": trellis,
}
MODELS = {_n: roomy(_b) for _n, _b in MODELS.items()}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
