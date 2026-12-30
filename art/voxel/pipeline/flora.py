"""Plants of every biome (vx_fl_*), in fine voxels (see finer.py). Where each
one grows is in godot/src/planets/biomes.gd; godot/src/planets/flora.gd
plants them.

Run from the repo root:
    python3 art/voxel/pipeline/flora.py [names or prefix*] [--fast]

Leaves, bark, turf and soil use the leaf*, pine* and ter_* materials, which
the game recolours per biome (biomes.gd "pal"): one fern is green in a
jungle, rust red on tundra and violet in a glow forest. Anything that must
keep its colour uses another material.

| Group | Models |
|---|---|
| trees, with wind poses `_w0` `_w1` | palm, acacia, jungle, willow, birch, snowpine, dead, bamboo, lumen, spore |
| trees that stand still | cactus, yucca, shroom, crystal, ironwood, ember |
| undergrowth | fern, broad, reeds, tallgrass, heath, thorn, agave, tubes, lichen, shards, bloom, log, stump |
| ground cover (c_*), baked into the ground | tuft, dry, petals, clover, buttons, moss, shells, twigs, litter, frost, cinder, chips, pads |
| city planting | tub, hedge, basket, pond |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
from nature import GREENS, boughs, foliage, lean, noise, stone, tops, tree_pine, trunk  # noqa: E402

TAU = math.tau


def blade(m, p, a, out, up, droop, mat, tip, w=0.6, n=9):
    """A leaf arching from p: out along a, up, then down by droop."""
    q = p
    for k in range(1, n + 1):
        t = k / n
        e = (p[0] + math.cos(a) * out * t, p[1] + math.sin(a) * out * t, p[2] + up * math.sin(min(1.0, t * 1.25) * math.pi / 2) - droop * t * t)
        m.bar(q, e, max(0.36, w * (1.15 - t)), tip if t > 0.72 else mat)
        q = e


def on_top(m, mat, seed, n, rnd, low=2, r=0.6, mat2=None):
    """Beads (flowers, berries, spots) on the highest cells."""
    h = m.heights()
    spots = [(i, j) for (i, j) in zip(*np.nonzero(h > low * 2))]
    rnd.shuffle(spots)
    for (i, j) in spots[:n]:
        x, y, z = (i + 0.5 - m.sx / 2) / 2, (j + 0.5 - m.sy / 2) / 2, h[i, j] / 2.0
        m.dot(x, y, z, mat, r)
        if mat2:
            m.dot(x, y, z + 0.5, mat2, 0.4)


# ----------------------------------------------------------------- trees


def palm(v):
    m = V.Model(42, 42, 44)
    H = 33.0 if v == 0 else 25.0
    bend = 5.0 if v == 0 else -6.0
    p = (-bend * 0.6, 0, 0)
    for k in range(1, 23):
        t = k / 22.0
        q = (-bend * 0.6 + bend * t ** 1.7, 0.8 * math.sin(t * 2), H * t)
        m.bar(p, q, 1.75 - 0.7 * t, "bark" if k % 2 else "wood_warm2")
        p = q
    m.bar((-bend * 0.6, 0, 0), (-bend * 0.6, 0, 1.5), 2.6, "bark2", r2=1.7)
    n = 11
    for k in range(n):
        a = k * TAU / n + 0.2
        up, out = (7.0, 13.5) if k % 2 else (3.5, 15.0)
        mats = (("leaf2", "leaf1"), ("leaf1", "leaf3"))[k % 2]
        q = p
        for s in range(1, 12):
            t = s / 11.0
            e = (p[0] + math.cos(a) * out * t, p[1] + math.sin(a) * out * t, p[2] + up * math.sin(t * 2.0) - 9.5 * t * t)
            m.bar(q, e, 0.5, "pine1")
            # leaflets hang either side of the rib
            for sd in (-1, 1):
                b = a + sd * 1.15
                L = 3.6 * math.sin(math.pi * min(1.0, t * 0.85 + 0.16))
                m.bar(e, (e[0] + math.cos(b) * L, e[1] + math.sin(b) * L, e[2] - 1.5 - t), 0.52, mats[(s + (sd > 0)) % 2])
            q = e
    for k in range(4):
        a = k * TAU / 4 + 0.6
        m.ellipsoid((p[0] + math.cos(a) * 1.9, p[1] + math.sin(a) * 1.9, p[2] - 1.4), (1.3, 1.3, 1.4), "rusty" if k % 2 else "ochre2")
    return m


def acacia():
    """A thorn tree: a forked trunk under flat plates of leaves."""
    m = V.Model(46, 42, 34)
    foot = (0, 0, 0)
    ends = [(-14, -3, 21), (13, 2, 24), (3, -13, 19), (-4, 11, 27)]
    m.bar(foot, (0.5, 0, 9), 2.4, "bark", r2=1.7)
    m.bar(foot, (0, 0, 2), 3.2, "bark2", r2=2)
    for e in ends:
        mid = (e[0] * 0.45, e[1] * 0.45, 17)
        m.bar((0.5, 0, 9), mid, 1.3, "bark", r2=1.0)
        m.bar(mid, e, 1.0, "bark2", r2=0.5)
    X, Y, Z = m._grid()
    n = noise(m, 1.2, 4)
    n2 = noise(m, 4.0, 5)
    for k, e in enumerate(ends):
        r = (8.2, 9.0, 7.0, 9.4)[k]
        q = np.hypot((X - e[0]), (Y - e[1])) / r + (n - 0.5) * 0.5
        top = e[2] + 1.9 - 1.3 * q * q
        on = (q < 1) & (Z > e[2] - 0.8 + n2) & (Z < top)
        m.fill(on, "leaf2")
        m.fill(on & (Z > top - 1.5), "leaf1")
        m.fill(on & (Z > top - 1.0) & (n > 0.52), "leaf3")
        m.fill(on & (Z > top - 0.7) & (n > 0.70), "ter_tip")
    return m


def jungle():
    """A buttressed giant hung with vines."""
    m = V.Model(40, 40, 54)
    X, Y, Z = m._grid()
    a, q = np.arctan2(Y, X), np.hypot(X, Y)
    fin = np.maximum(0, np.cos(a * 5 + 0.5)) ** 3
    r = 2.6 + 5.2 * fin * np.exp(-Z / 6.0) + 0.8 * np.exp(-Z / 3.0)
    m.fill((q < r) & (Z < 36), "bark")
    m.fill((q < r) & (Z < 36) & (np.sin(a * 9 + Z * 0.3) > 0.5), "bark2")
    m.fill((q < r) & (q > r - 0.8) & (Z < 13) & (noise(m, 1.6, 2) > 0.62), "ter_moss")
    c = boughs(m, (0, 0, 32), (0, 0, 40, 13.4, 9), 19, 61, r=1.5)
    foliage(m, [(p, 4.5 + (k % 4) * 0.6) for k, p in enumerate(c)], ("pine2", "leaf2", "leaf1", "leaf3"), 62)
    rnd = random.Random(8)
    for k in range(13):
        b = rnd.uniform(0, TAU)
        s = rnd.uniform(6, 14)
        x, y = math.cos(b) * s, math.sin(b) * s
        z0, z1 = 38 - s * 0.25, rnd.uniform(12, 27)
        m.bar((x, y, z0), (x + rnd.uniform(-1, 1), y, z1), 0.42, "pine1")
        for z in np.arange(z1, z0, 2.6):
            m.dot(x + rnd.uniform(-0.8, 0.8), y, z, rnd.choice(("leaf1", "leaf3")), 0.8)
        if k % 3 == 0:
            m.dot(x, y, z1 - 0.4, "war_red", 0.9)
    return m


def willow():
    """A swamp tree on stilt roots, its crown hanging in curtains."""
    m = V.Model(38, 38, 38)
    rnd = random.Random(3)
    for k in range(8):
        a = k * TAU / 8 + 0.2
        m.bar((math.cos(a) * 6.2, math.sin(a) * 6.2, 0), (math.cos(a) * 1.6, math.sin(a) * 1.6, 8), 0.75, "bark2", r2=1.1)
    m.bar((0, 0, 6), (0.8, 0, 24), 2.2, "bark", r2=1.4)
    c = boughs(m, (0.6, 0, 20), (0, 0, 27, 10.5, 6), 12, 44, r=1.1)
    foliage(m, [(p, 3.8 + (k % 3) * 0.6) for k, p in enumerate(c)], ("pine2", "pine1", "leaf2", "leaf1"), 45)
    for k in range(74):
        a = k * 2.399
        s = 8.5 + 7.5 * rnd.random()
        x, y = math.cos(a) * s, math.sin(a) * s
        z0 = 31 - s * 0.62
        z1 = rnd.uniform(6, 17)
        mat = rnd.choice(("pine1", "leaf2", "leaf2", "leaf1"))
        m.bar((x, y, z0), (x * 1.04, y * 1.04, z1), 0.55, mat)
        m.dot(x * 1.04, y * 1.04, z1, "leaf3", 0.55)
    return m


def birch(v):
    m = V.Model(28, 28, 46)
    H = 40 if v == 0 else 35
    X, Y, Z = m._grid()
    stems = [((0, 0), (1.5, 0.5), H)] if v == 0 else [((-1.5, 0), (-5, 1), H), ((1.5, 0.6), (5, -1), H - 6)]
    n = noise(m, 0.9, 6)
    c = []
    for k, (p, e, h) in enumerate(stems):
        m.bar((p[0], p[1], 0), (e[0], e[1], h - 4), 1.45, "ivory", r2=0.6)
        rnd = random.Random(20 + k + v)
        for i in range(15 if v == 0 else 9):
            t = 0.40 + 0.60 * i / (14.0 if v == 0 else 8.0)
            a = i * 2.399
            s = (7.6 if v == 0 else 5.6) * math.sin(math.pi * min(1, 0.25 + (1 - t) * 1.05)) + 1.0
            x0, y0 = p[0] + (e[0] - p[0]) * t, p[1] + (e[1] - p[1]) * t
            q = (x0 + math.cos(a) * s, y0 + math.sin(a) * s, h * t + 1.5 + rnd.random())
            m.bar((x0, y0, h * t - 2), q, 0.5, "bark2")
            c.append((q, 2.8 + rnd.random() * 1.0))
    m.fill((m.g == V.M["ivory"]) & (n > 0.66) & (np.mod(Z, 5.0) < 1.6), "smoke_dark")
    foliage(m, c, ("leaf2", "leaf1", "leaf3", "ter_tip"), 24 + v, 0.6)
    return m


def snowpine(v):
    m = tree_pine(v)
    n = noise(m, 1.5, 30 + v)
    solid = m.g > 0
    X, Y, Z = m._grid()
    t = tops(solid) & (Z > 6)
    m.fill(t & (n > 0.36), "white")
    m.fill(np.roll(t & (n > 0.5), -1, axis=2) & solid, "white2")
    m.fill((np.hypot(X, Y) < 7 - Z * 2.4 + n * 2) & (Z < 2), "white")
    return m


def dead(ember=False):
    """A bare snag, or one that still burns inside."""
    m = V.Model(28, 26, 38)
    rnd = random.Random(5)
    dark, mid = ("ter_scorch", "soot") if ember else ("bark2", "bark")
    trunk(m, 25, 2.3, (1.5, 0.6), 4)
    m.g[m.g == V.M["bark"]] = V.M[mid]
    m.g[m.g == V.M["bark2"]] = V.M[dark]

    def limb(p, a, up, L, r, deep):
        e = (p[0] + math.cos(a) * L, p[1] + math.sin(a) * L, p[2] + up)
        m.bar(p, e, r, mid, r2=r * 0.55)
        if deep:
            for s in (-0.7, 0.6):
                limb(e, a + s + rnd.uniform(-0.2, 0.2), up * rnd.uniform(0.5, 1.0), L * 0.6, r * 0.55, deep - 1)
    for k in range(5):
        limb((0.6 + k * 0.2, 0.2, 12 + k * 3.1), k * 2.2 + 0.4, rnd.uniform(3, 6), 6.4 - k * 0.6, 1.0, 2)
    if ember:
        X, Y, Z = m._grid()
        n = noise(m, 1.6, 9)
        s = m.g > 0
        crack = s & (np.abs(n - 0.5) < 0.045)
        m.fill(crack & (Z < 24), "fire_deep")
        m.fill(crack & (Z < 9) & (np.abs(n - 0.5) < 0.02), "fire_yellow")
    return m


def cactus(v):
    m = V.Model(20, 16, 32)
    X, Y, Z = m._grid()

    def stem(x, y, z0, z1, r):
        a = np.arctan2(Y - y, X - x)
        q = np.hypot(X - x, Y - y)
        cap = np.where(Z > z1 - r, np.sqrt(np.maximum(0.0, r * r - (Z - z1 + r) ** 2)), r)
        on = (q < cap + 0.25 * np.cos(a * 8)) & (Z > z0) & (Z < z1)
        m.fill(on, "leaf2")
        m.fill(on & (np.cos(a * 8) > 0.25), "leaf1")
        m.fill(on & (np.cos(a * 8) > 0.86) & (np.mod(Z, 2.0) < 0.5), "ivory")
    if v == 0:
        stem(0, 0, 0, 28, 2.9)
        for (sd, z, h) in ((-1, 10, 21), (1, 14, 25)):
            m.bar((0, 0, z), (sd * 6.4, 0, z + 1), 1.7, "leaf2")
            stem(sd * 6.5, 0, z, h, 2.0)
        for k in range(5):
            m.dot(math.cos(k * 1.3) * 1.6, math.sin(k * 1.3) * 1.6, 28, "helix_white" if k % 2 else "corv_gold", 0.8)
    else:
        for (x, y, r, h) in ((-3.5, 0, 4.4, 7.5), (4.2, 1.8, 3.2, 5.6), (2.8, -4, 2.5, 4.4)):
            stem(x, y, 0, h, r)
            for k in range(6):
                a = k * TAU / 6
                m.dot(x + math.cos(a) * r * 0.4, y + math.sin(a) * r * 0.4, h, "war_red" if x < 0 else "corv_gold", 0.7)
    return m


def yucca():
    m = V.Model(26, 24, 30)
    rnd = random.Random(2)
    heads = [((0, 0, 0), (-1, 0, 11)), ((-1, 0, 11), (-6, 2, 19)), ((-1, 0, 10), (4.5, -2.5, 17)), ((4.5, -2.5, 17), (6.5, 2, 23))]
    for (a, b) in heads:
        m.bar(a, b, 1.6, "bark", r2=1.3)
    for h in (heads[1][1], heads[2][1], heads[3][1]):
        m.ellipsoid((h[0], h[1], h[2] - 2), (2.2, 2.2, 2.6), "ochre2")
        for k in range(30):
            a = k * 2.399
            t = k / 30.0
            blade(m, h, a, 5.2 * (1 - t * 0.6), 1.0 + 4.5 * t, 1.5 * (1 - t), "leaf2" if k % 2 else "leaf1", "leaf3", 0.55, 5)
    rnd.random()
    return m


def shroom(v):
    """Giant toadstools: gills under the cap, spots on it, a skirt."""
    m = V.Model(30, 28, 34)
    X, Y, Z = m._grid()
    caps = [((0, 0), 24, 12.0, 1.5)] if v == 0 else [((-5, 2), 19, 7.6, -1.5), ((5.5, -1), 13, 6.4, 1.5), ((0, -7), 7.5, 4.2, 0.4)]
    n = noise(m, 2.0, 5 + v)
    for k, ((cx, cy), h, R, lx) in enumerate(caps):
        m.bar((cx - lx, cy, 0), (cx, cy, h), 2.3 * R / 11 + 0.6, "ivory2", r2=1.5 * R / 11 + 0.5)
        m.bar((cx - lx, cy, 0), (cx - lx, cy, 1.5), 3.4 * R / 11 + 0.6, "ivory2", r2=1.6)
        m.cylinder((cx, cy, h * 0.66), 3.4 * R / 11 + 0.6, 0.9, "z", "ivory", r2=1.6)
        q = np.hypot(X - cx, Y - cy) / R
        a = np.arctan2(Y - cy, X - cx)
        top = h + 6.0 * R / 11 * np.sqrt(np.maximum(0, 1 - q * q))
        bot = h - 2.0 * q * q
        on = (q < 1) & (Z < top) & (Z > bot)
        m.fill(on, "leaf1")
        m.fill(on & (Z > top - 1.0) & (n > 0.45), "leaf3")
        m.fill(on & (q > 0.9), "leaf2")
        m.fill(on & (Z < bot + 1.0) & (q < 0.93), "ivory2")
        m.fill(on & (Z < bot + 1.0) & (q < 0.93) & (np.cos(a * 22) > 0.2), "umbra_violet")
        rnd = random.Random(k + v * 3)
        for s in range(11):
            b, r = s * 2.399, R * 0.9 * math.sqrt((s + 0.4) / 11)
            z = h + 6.0 * R / 11 * math.sqrt(max(0, 1 - (r / R) ** 2))
            m.ellipsoid((cx + math.cos(b) * r, cy + math.sin(b) * r, z), (rnd.uniform(0.7, 1.5),) * 2 + (0.7,), "ter_flower")
    return m


def spore():
    """A stalk with a swollen lantern that vents spores."""
    m = V.Model(18, 18, 34)
    for k in range(3):
        a = k * TAU / 3 + 0.4
        r, h = (5.2, 25) if k == 0 else (4.2, 12 + k * 3)
        x, y = math.cos(a) * r * 0.55, math.sin(a) * r * 0.55
        m.bar((x * 0.3, y * 0.3, 0), (x, y, h), 1.1, "leaf2", r2=0.7)
        s = 4.4 if k == 0 else 3.0
        m.ellipsoid((x, y, h + s * 0.7), (s, s, s * 1.15), "leaf1")
        X, Y, Z = m._grid()
        b = np.arctan2(Y - y, X - x)
        near = ((X - x) / s) ** 2 + ((Y - y) / s) ** 2 + ((Z - h - s * 0.7) / (s * 1.15)) ** 2
        m.fill((near < 1) & (near > 0.7) & (np.cos(b * 7) > 0.72), "green_glow_dim")
        m.fill((near < 1) & (Z > h + s * 1.5), "leaf3")
        m.dot(x, y, h + s * 1.85, "green_glow", 0.8)
    for k in range(9):
        blade(m, (0, 0, 0), k * TAU / 9, 6.5, 3.5, 2.5, "leaf2", "leaf3", 0.9, 6)
    return m


def lumen():
    """A glow tree: a coiled trunk, long arms with lanterns hung from them."""
    m = V.Model(34, 34, 42)
    p = (0, 0, 0)
    for k in range(1, 26):
        t = k / 25.0
        q = (math.cos(t * 7) * 2.6 * (1 - t), math.sin(t * 7) * 2.6 * (1 - t), 30 * t)
        m.bar(p, q, 2.4 - 1.3 * t, "bark" if k % 3 else "leaf2")
        p = q
    for k in range(9):
        a = k * TAU / 9
        q = p
        L, up = (13.5, 7) if k % 2 else (9.5, 10)
        for s in range(1, 13):
            t = s / 12.0
            e = (p[0] + math.cos(a + t * 0.7) * L * t, p[1] + math.sin(a + t * 0.7) * L * t, p[2] + up * math.sin(t * 2.6))
            m.bar(q, e, 0.95 - 0.5 * t, "leaf2" if s < 7 else "leaf1")
            if s % 3 == 0:
                blade(m, e, a + 1.6, 3.0, 0.6, 1.6, "leaf1", "leaf3", 0.7, 4)
                blade(m, e, a - 1.2, 3.0, 0.6, 1.6, "leaf1", "leaf3", 0.7, 4)
            q = e
        z = q[2] - (6 if k % 2 else 4)
        m.bar(q, (q[0], q[1], z), 0.36, "leaf2")
        m.ellipsoid((q[0], q[1], z - 1.4), (1.7, 1.7, 2.1), "cyan_dim" if k % 2 else "ter_flower")
        m.dot(q[0], q[1], z - 1.4, "cyan" if k % 2 else "ter_flower", 1.0)
    return m


def prism(m, base, ax, L, r, mats):
    X, Y, Z = m._grid()
    ax = np.asarray(ax, float) / np.linalg.norm(ax)
    P = np.stack(np.broadcast_arrays(X - base[0], Y - base[1], Z - base[2]), -1)
    t = P @ ax
    u = np.cross(ax, [0.0, 1.0, 0.0])
    u /= np.linalg.norm(u)
    w = np.cross(ax, u)
    pu, pw = P @ u, P @ w
    fs = [pu * math.cos(g) + pw * math.sin(g) for g in (0.2, 0.2 + math.pi / 3, 0.2 + 2 * math.pi / 3)]
    hexr = np.max(np.abs(fs), axis=0)
    cut = np.clip((L - t) / (r * 1.9), 0, 1)
    on = (t > -1) & (t < L) & (hexr <= r * np.maximum(cut, 0.12))
    face = np.argmax(np.abs(fs), axis=0)
    for k in range(3):
        m.fill(on & (face == k), mats[k])
    m.fill(on & (t > L - r * 1.2), mats[3])


CRYS = ("umbra_violet", "heat_blue", "blue2", "helix_cyan")


def crystal(v):
    """Crystals that branch like a tree out of a glassy root."""
    m = V.Model(28, 26, 38 if v == 0 else 24)
    rnd = random.Random(12 + v)
    m.ellipsoid((0, 0, 0), (7, 6.4, 2.6), "ter_basalt")
    if v == 0:
        prism(m, (0, 0, 0), (0.05, 0, 1), 33, 2.5, CRYS)
        for k in range(9):
            a = k * 2.399
            z = 7 + k * 2.5
            prism(m, (0, 0, z), (math.cos(a), math.sin(a), 0.75), 12.5 - k * 0.7, 1.35, CRYS)
    for k in range(11):
        a = k * 2.399 + 0.5
        q = 2.5 + rnd.random() * 4.5
        L = rnd.uniform(5, 9) if v == 0 else rnd.uniform(6, 19) * (1.15 - q / 9)
        prism(m, (math.cos(a) * q, math.sin(a) * q, 0), (math.cos(a) * 0.4, math.sin(a) * 0.4, 1), L, rnd.uniform(1.0, 2.0), CRYS)
    m.soft = False
    return m


def ironwood():
    """A tree that eats ore: metal bark, leaves like stacked plates."""
    m = V.Model(28, 28, 40)
    X, Y, Z = m._grid()
    trunk(m, 35, 2.2, (0.4, 0), 7)
    m.g[m.g == V.M["bark"]] = V.M["rusty"]
    m.g[m.g == V.M["bark2"]] = V.M["opt_iron2"]
    a, q = np.arctan2(Y, X), np.hypot(X, Y)
    for k in range(7):
        z = 12 + k * 3.7
        R = 12.2 - k * 1.35
        arms = 6
        c = np.cos((a + k * 0.5) * arms)
        leaf = (q < R * (0.55 + 0.45 * c)) & (np.abs(Z - z - q * 0.24) < 0.55)
        m.fill(leaf, "copper" if k % 2 else "leaf1")
        m.fill(leaf & (c > 0.93), "leaf3" if k % 2 == 0 else "heat_gold")
        m.fill(leaf & (q > R * 0.82), "teal2")
    m.bar((0.4, 0, 34), (0.4, 0, 38), 0.8, "copper", r2=0.4)
    m.soft = False
    return m


def bamboo():
    m = V.Model(20, 18, 42)
    rnd = random.Random(17)
    for k in range(11):
        a = k * 2.399
        q = 1.2 + 4.0 * math.sqrt(k / 11.0)
        x, y = math.cos(a) * q, math.sin(a) * q * 0.85
        h = rnd.uniform(26, 39)
        lx, ly = rnd.uniform(-1.6, 1.6) + math.cos(a) * 1.8, math.sin(a) * 1.6
        for z in np.arange(0, h, 3.5):
            t0, t1 = z / h, min(1.0, (z + 3.5) / h)
            m.bar((x + lx * t0 ** 2, y + ly * t0 ** 2, z), (x + lx * t1 ** 2, y + ly * t1 ** 2, h * t1), 0.72, "leaf3" if k % 3 else "ter_moss")
            m.bar((x + lx * t0 ** 2, y + ly * t0 ** 2, z), (x + lx * t0 ** 2, y + ly * t0 ** 2, z + 0.4), 0.95, "leaf2")
        for j in range(8):
            t = 0.45 + 0.55 * j / 7
            blade(m, (x + lx * t * t, y + ly * t * t, h * t), rnd.uniform(0, TAU), 4.2, 1.2, 2.8, "leaf1", "leaf3", 0.75, 5)
    return m


# ----------------------------------------------------------- undergrowth


def fern():
    m = V.Model(20, 20, 9)
    for k in range(13):
        a = k * 2.399
        t = k / 13.0
        L, up = 8.6 * (1 - 0.35 * t), 3.0 + 3.6 * t
        p = q = (0, 0, 0.5)
        for s in range(1, 9):
            u = s / 8.0
            e = (math.cos(a) * L * u, math.sin(a) * L * u, 0.5 + up * math.sin(u * 2.3))
            m.bar(q, e, 0.42, "leaf2")
            w = 2.1 * math.sin(math.pi * min(1, u * 0.8 + 0.2))
            for sd in (-1, 1):
                m.bar(e, (e[0] - math.sin(a) * w * sd, e[1] + math.cos(a) * w * sd, e[2] - 0.5), 0.45, "leaf3" if s > 5 else "leaf1")
            q = e
        assert p
    return m


def broad(v):
    """Elephant ears: big ribbed leaves on stalks."""
    m = V.Model(24, 24, 17)
    rnd = random.Random(3 + v)
    X, Y, Z = m._grid()
    for k in range(9):
        a = k * 2.399
        q = 3.0 + 4.6 * math.sqrt(k / 9.0)
        c = (math.cos(a) * q, math.sin(a) * q, rnd.uniform(6, 13) - q * 0.35)
        m.bar((0, 0, 0), c, 0.5, "leaf2")
        u = (X - c[0]) * math.cos(a) + (Y - c[1]) * math.sin(a)
        w = -(X - c[0]) * math.sin(a) + (Y - c[1]) * math.cos(a)
        L, W = 5.0, 3.3
        t = np.clip((u + 2.4) / (L + 2.4), 0, 1)
        on = (u > -2.4) & (u < L) & (np.abs(w) < W * np.sin(np.pi * np.sqrt(t) * 0.98)) & (np.abs(Z - (c[2] + 0.8 - 0.09 * u * u + 0.10 * w * w)) < 0.6)
        m.fill(on, "leaf1" if k % 2 else "leaf2")
        m.fill(on & (np.abs(w) < 0.3), "leaf3")
        m.fill(on & (np.mod(u - np.abs(w) + 20, 1.9) < 0.45), "leaf3" if k % 2 else "leaf1")
    if v:
        for k in range(3):
            a = k * 2.1
            m.bar((0, 0, 4), (math.cos(a) * 2, math.sin(a) * 2, 13), 0.4, "leaf2")
            m.ellipsoid((math.cos(a) * 2, math.sin(a) * 2, 14), (1.1, 1.1, 2.2), "war_red" if k else "corv_gold")
    return m


def reeds():
    m = V.Model(18, 14, 21)
    rnd = random.Random(6)
    for k in range(34):
        a, q = rnd.uniform(0, TAU), rnd.uniform(0, 5.6)
        x, y = math.cos(a) * q, math.sin(a) * q * 0.7
        h = rnd.uniform(8, 17)
        lx = rnd.uniform(-1.6, 1.6)
        m.bar((x, y, 0), (x + lx, y, h), 0.45, rnd.choice(("leaf1", "leaf2", "leaf3")), r2=0.36)
        if k % 4 == 0:
            m.bar((x + lx, y, h), (x + lx * 1.1, y, h + 2.8), 0.8, "rusty")
    return m


def tallgrass(v):
    m = V.Model(22, 18, 14)
    rnd = random.Random(31 + v)
    for k in range(120):
        a, q = rnd.uniform(0, TAU), abs(rnd.gauss(0, 3.6))
        p = (math.cos(a) * q, math.sin(a) * q * 0.8, 0)
        h = rnd.uniform(5, 10.5) * (1 - q * 0.04)
        mats = rnd.choice((("ter_grass3", "ter_grass1"), ("ter_grass1", "ter_tip"), ("ter_grass2", "ter_tip")))
        blade(m, p, a + rnd.uniform(-0.6, 0.6), rnd.uniform(0.8, 3.0), h, 1.0, mats[0], mats[1], 0.45, 6)
        if v and k % 6 == 0:
            m.bar((p[0], p[1], h - 1), (p[0] + 0.5, p[1], h + 2.2), 0.55, "ter_flower")
    m.soft = False
    return m


def snip(v):
    """What a shot or a blast tears off: a few blades, or a leaf."""
    m = V.Model(11, 9, 5)
    if v:
        m.bar((-3.6, 0, 1.4), (3.4, 0.4, 1.4), 0.55, "leaf2")
        m.bar((-1.8, 1.0, 1.6), (2.0, 1.2, 1.6), 0.8, "leaf1")
        m.bar((-1.6, -1.0, 1.6), (2.2, -0.6, 1.6), 0.8, "leaf3")
    else:
        m.bar((-4.0, -1.4, 1.2), (3.2, 0.4, 1.8), 0.55, "ter_grass1")
        m.bar((-2.6, 1.6, 1.2), (3.8, -0.8, 2.2), 0.55, "ter_tip")
        m.bar((-1.0, 2.2, 1.0), (2.4, 2.6, 1.4), 0.55, "ter_grass2")
    m.soft = False
    return m


def heath(v):
    """Low cushions in flower."""
    m = V.Model(20, 16, 9)
    rnd = random.Random(14 + v)
    c = [((math.cos(k * 2.4) * 5.2 * math.sqrt(k / 9.0), math.sin(k * 2.4) * 3.9 * math.sqrt(k / 9.0), 2.2 + rnd.random() * 1.2), 2.4 + rnd.random()) for k in range(9)]
    foliage(m, c, ("pine2", "pine1", "leaf2", "leaf1"), 15 + v, 0.6)
    on_top(m, "ter_flower" if v == 0 else "leaf3", 1, 34, rnd, 2, 0.55)
    return m


def bloom():
    """Tall flowers on stems, three colours of the biome."""
    m = V.Model(20, 16, 14)
    rnd = random.Random(77)
    for k in range(22):
        a, q = rnd.uniform(0, TAU), rnd.uniform(0, 7)
        x, y = math.cos(a) * q, math.sin(a) * q * 0.75
        h = rnd.uniform(5, 11)
        e = (x + rnd.uniform(-1, 1), y, h)
        m.bar((x, y, 0), e, 0.38, "leaf2")
        blade(m, (x, y, 0), a, 2.4, 2.6, 0.8, "leaf1", "leaf3", 0.55, 4)
        c = ("ter_flower", "fabric_rust", "umbra_violet")[k % 3]
        for j in range(5):
            b = j * TAU / 5
            m.dot(e[0] + math.cos(b) * 0.95, e[1] + math.sin(b) * 0.95, h, c, 0.6)
        m.dot(e[0], e[1], h + 0.4, "corv_gold" if k % 3 else "rusty", 0.5)
    m.soft = False
    return m


def thorn():
    m = V.Model(20, 18, 13)
    rnd = random.Random(23)
    for k in range(17):
        a = k * 2.399
        p = (0, 0, 0)
        for s in range(4):
            e = (p[0] + math.cos(a) * 2.2, p[1] + math.sin(a) * 2.0, p[2] + rnd.uniform(0.8, 3.0))
            m.bar(p, e, 0.62 - s * 0.08, "bark" if s % 2 else "bark2")
            m.bar(e, (e[0] - math.sin(a) * 1.2, e[1] + math.cos(a) * 1.2, e[2] + 0.8), 0.36, "ochre2")
            if s > 1 and rnd.random() < 0.75:
                m.dot(e[0], e[1], e[2] + 0.4, rnd.choice(("leaf1", "leaf3", "leaf2")), 0.9)
            a += rnd.uniform(-0.7, 0.7)
            p = e
    return m


def agave():
    m = V.Model(20, 20, 11)
    for k in range(24):
        t = k / 24.0
        blade(m, (0, 0, 0.6), k * 2.399, 8.4 * (1 - 0.62 * t), 2.0 + 7.0 * t, 0.6 * (1 - t), "leaf2" if k % 2 else "leaf1", "leaf3", 1.15 - 0.4 * t, 6)
    return m


def tubes(v):
    """Tube worms: ribbed pipes with a fan of feelers, some lit."""
    m = V.Model(16, 15, 17)
    rnd = random.Random(40 + v)
    for k in range(11):
        a, q = k * 2.399, 5.4 * math.sqrt(k / 11.0)
        x, y = math.cos(a) * q, math.sin(a) * q * 0.9
        h = rnd.uniform(9, 13.5) * (1 - q * 0.07)
        for z in np.arange(0, h, 1.0):
            m.bar((x, y, z), (x, y, z + 0.6), 1.15 if int(z) % 2 else 0.95, "ivory2" if int(z) % 2 else "fabric_oat2")
        m.cylinder((x, y, h - 0.4), 1.3, 0.8, "z", "leaf2")
        for j in range(6):
            b = j * TAU / 6
            m.bar((x, y, h), (x + math.cos(b) * 1.6, y + math.sin(b) * 1.6, h + 1.7), 0.42, "leaf1" if j % 2 else "leaf3")
        if k % 3 == 0:
            m.dot(x, y, h + 0.8, "teal_glow" if v == 0 else "lamp_amber", 0.8)
    return m


def lichen(v):
    """Crusts and cups growing over a stone."""
    m = stone("moon", 61 + v, [((0, 0, 0.6), (5.6, 4.8, 4.6))], (16, 14, 9), 2)
    n = noise(m, 1.8, 70 + v)
    solid = m.g > 0
    t = tops(solid)
    m.fill(t & (n > 0.42), "leaf2")
    m.fill(t & (n > 0.56), "leaf1")
    m.fill(t & (n > 0.68), "leaf3")
    rnd = random.Random(5 + v)
    h = m.heights()
    for k in range(13):
        i, j = rnd.randrange(6, m.sx - 6), rnd.randrange(6, m.sy - 6)
        if h[i, j] < 2:
            continue
        x, y, z = (i + 0.5 - m.sx / 2) / 2, (j + 0.5 - m.sy / 2) / 2, h[i, j] / 2.0
        m.bar((x, y, z), (x, y, z + 1.6), 0.4, "leaf1", r2=0.9)
        if k % 5 == 0:
            m.dot(x, y, z + 1.8, "teal_glow_dim", 0.55)
    return m


def shards():
    m = V.Model(16, 14, 11)
    rnd = random.Random(3)
    for k in range(12):
        a, q = k * 2.399, 5.2 * math.sqrt(k / 12.0)
        prism(m, (math.cos(a) * q, math.sin(a) * q * 0.85, 0), (math.cos(a) * 0.5, math.sin(a) * 0.4, 1), rnd.uniform(3, 9.5) * (1.1 - q / 9), rnd.uniform(0.7, 1.3), CRYS)
    m.soft = False
    return m


def log():
    """A fallen trunk with moss, shelf fungus and a hollow end."""
    m = V.Model(44, 16, 12)
    X, Y, Z = m._grid()
    n = noise(m, 1.6, 8)
    r = 3.5 - (X + 20) * 0.02 + (n - 0.5) * 0.9
    q = np.hypot(Y - np.sin(X * 0.12) * 0.9, Z - 3.1)
    on = (q < r) & (np.abs(X) < 20 - (n - 0.5) * 5)
    m.fill(on, "bark")
    m.fill(on & (np.mod(np.arctan2(Y, Z - 3) * 5 + n * 3, 2) < 0.6), "bark2")
    m.fill((q < 2.0) & (X < -15), 0)
    m.fill((q < 2.6) & (q >= 2.0) & (X < -16) & on, "wood_warm")
    m.fill(on & tops(m.g > 0) & (n > 0.46), "ter_moss")
    m.fill(on & tops(m.g > 0) & (n > 0.64), "leaf3")
    for k in range(4):
        x = -8 + k * 6.3
        m.ellipsoid((x, -3.3, 3.4 + k % 2), (1.9, 1.4, 0.6), "ivory" if k % 2 else "ochre")
    m.bar((6, 1, 5), (10, 5, 10), 0.9, "bark", r2=0.4)
    return m


def stump():
    m = V.Model(16, 15, 9)
    X, Y, Z = m._grid()
    trunk(m, 6.5, 4.0, seed=3)
    q = np.hypot(X, Y)
    top = tops(m.g > 0) & (q < 3.6) & (Z > 4)
    m.fill(top, "wood_warm")
    m.fill(top & (np.mod(q, 1.3) < 0.5), "wood_warm2")
    m.fill((m.g > 0) & (Z < 3.5) & (noise(m, 1.4, 4) > 0.58), "ter_moss")
    for k in range(3):
        blade(m, (3.5, -2 + k, 0), k - 1.0, 3, 4, 1, "leaf1", "leaf3", 0.5, 5)
    return m


# ---------------------------------------------------------- ground cover


def cover(kind, seed):
    rnd = random.Random(seed)
    m = V.Model(20, 18, 5.5)

    def spots(n, r=7.5):
        for _ in range(n):
            a, q = rnd.uniform(0, TAU), r * math.sqrt(rnd.random())
            yield math.cos(a) * q, math.sin(a) * q * 0.88, a
    if kind in ("tuft", "dry", "frost"):
        cols = {"tuft": (("ter_grass3", "ter_grass1"), ("leaf1", "ter_tip"), ("ter_grass1", "ter_tip")),
                "dry": (("ochre2", "ter_sand"), ("ter_path", "ter_tip"), ("ter_dirt", "ter_sand")),
                "frost": (("ter_grass3", "white"), ("leaf2", "white2"), ("ter_grass1", "white"))}[kind]
        for c in range(4):
            cx, cy = rnd.uniform(-5.5, 5.5), rnd.uniform(-5, 5)
            for k in range(13):
                a = rnd.uniform(0, TAU)
                mt = rnd.choice(cols)
                blade(m, (cx + math.cos(a) * 0.7, cy + math.sin(a) * 0.7, 0), a, rnd.uniform(1.2, 3.0), rnd.uniform(2, 4.3), 0.8, mt[0], mt[1], 0.42, 5)
    elif kind == "petals":
        for k, (x, y, _a) in enumerate(spots(17)):
            h = rnd.uniform(1.5, 3.4)
            m.bar((x, y, 0), (x, y, h), 0.36, "leaf1")
            c = ("ter_flower", "helix_white", "ter_flower", "fabric_rust")[(k // 5) % 4]
            for d in ((0.5, 0), (-0.5, 0), (0, 0.5), (0, -0.5)):
                m.dot(x + d[0], y + d[1], h, c, 0.45)
            m.dot(x, y, h + 0.4, "corv_gold", 0.36)
    elif kind == "clover":
        for (x, y, _a) in spots(48):
            m.dot(x, y, rnd.uniform(0.3, 1.5), rnd.choice(("leaf1", "leaf2", "leaf3", "leaf1")), rnd.uniform(0.6, 1.1))
    elif kind == "buttons":
        for (x, y, _a) in spots(12):
            h, r = rnd.uniform(1.0, 3.0), rnd.uniform(0.8, 1.7)
            m.bar((x, y, 0), (x, y, h), 0.45, "ivory2")
            m.ellipsoid((x, y, h + 0.3), (r, r, r * 0.6), "leaf1")
            m.dot(x, y, h + r * 0.6 + 0.2, "ter_flower", 0.5)
    elif kind == "moss":
        X, Y, Z = m._grid()
        n = noise(m, 2.4, seed)
        q = np.hypot(X / 8.6, Y / 7.6)
        on = (Z < (1.3 - q) * 3.0 * n + 0.2) & (q < 0.75 + n * 0.3)
        m.fill(on, "leaf2")
        m.fill(on & (n > 0.5), "leaf1")
        m.fill(on & (n > 0.68), "leaf3")
    elif kind == "shells":
        for k, (x, y, a) in enumerate(spots(12)):
            if k % 5 == 0:
                for j in range(5):
                    b = a + j * TAU / 5
                    m.bar((x, y, 0.4), (x + math.cos(b) * 2, y + math.sin(b) * 2, 0.3), 0.6, "fabric_rust", r2=0.4)
            else:
                m.ellipsoid((x, y, 0.2), (1.2, 0.9, 0.9), ("ivory", "fabric_oat", "white2")[k % 3])
                m.dot(x + math.cos(a), y + math.sin(a), 0.5, "fabric_rust", 0.4)
    elif kind == "twigs":
        for k, (x, y, a) in enumerate(spots(8)):
            L = rnd.uniform(2, 5)
            m.bar((x, y, 0.4), (x + math.cos(a) * L, y + math.sin(a) * L, rnd.uniform(0.4, 1.6)), 0.45, "bark" if k % 2 else "bark2", r2=0.36)
    elif kind == "litter":
        for (x, y, _a) in spots(60, 8):
            m.box(x - 0.6, y - 0.4, 0, x + 0.6, y + 0.4, 0.5, rnd.choice(("leaf3", "fabric_rust", "ochre", "ter_tip", "leaf1")))
    elif kind == "cinder":
        for k, (x, y, _a) in enumerate(spots(12)):
            r = rnd.uniform(0.5, 1.5)
            m.ellipsoid((x, y, 0), (r, r, r), "ter_scorch" if k % 2 else "ter_basalt")
            if k % 4 == 0:
                m.dot(x, y, r, "fire_deep", 0.45)
        for k, (x, y, a) in enumerate(spots(7)):
            blade(m, (x, y, 0), a, 1.6, 3.4, 0.4, "leaf2", "leaf3", 0.45, 5)
    elif kind == "chips":
        for k, (x, y, a) in enumerate(spots(9)):
            prism(m, (x, y, 0), (math.cos(a) * 0.5, math.sin(a) * 0.5, 1), rnd.uniform(1.4, 4.2), rnd.uniform(0.5, 0.9), CRYS)
    elif kind == "pads":
        X, Y, Z = m._grid()
        for k, (x, y, a) in enumerate(spots(7, 7)):
            r = rnd.uniform(1.6, 2.7)
            b = np.mod(np.arctan2(Y - y, X - x) - a, TAU)
            q = np.hypot(X - x, Y - y)
            on = (q < r) & (Z < 0.5) & (b > 0.5)
            m.fill(on, "leaf1")
            m.fill(on & (q > r - 0.5), "leaf3")
            if k % 3 == 0:
                for j in range(6):
                    c = j * TAU / 6
                    m.bar((x, y, 0.5), (x + math.cos(c) * 1.1, y + math.sin(c) * 1.1, 1.8), 0.42, "helix_white" if j % 2 else "fabric_rust")
                m.dot(x, y, 1.3, "corv_gold", 0.5)
    m.soft = False
    return m


# ----------------------------------------------------------- city planting


def neon_rim(m, x0, y0, x1, y1, z, mat):
    m.box(x0, y0, z, x1, y0 + 0.5, z + 0.5, mat)
    m.box(x0, y1 - 0.5, z, x1, y1, z + 0.5, mat)


def tub():
    """A steel tub, a line of light round its foot. The game stands one of
    the planet's own trees in it (its soil is TUB_Z up)."""
    m = V.Model(23, 23, 9)
    m.cylinder((0, 0, 0), 10.2, 7.5, "z", "gunmetal2", r2=11.0)
    m.cylinder((0, 0, 1.5), 10.55, 0.6, "z", "cyan_dim")
    m.cylinder((0, 0, 6.5), 11.2, 1.0, "z", "steel2")
    m.cylinder((0, 0, 6), 9.7, 3, "z", 0)
    m.cylinder((0, 0, 5), 9.8, 1.8, "z", "ter_soil")
    X, Y, Z = m._grid()
    m.fill((m.g == V.M["gunmetal2"]) & (np.cos(np.arctan2(Y, X) * 12) > 0.85) & (Z < 6), "gunmetal")
    rnd = random.Random(1)
    for k in range(26):
        a, q = rnd.uniform(0, TAU), 9.0 * math.sqrt(rnd.random())
        m.dot(math.cos(a) * q, math.sin(a) * q, 7.0 + rnd.random(), rnd.choice(("leaf1", "leaf2", "leaf3")), rnd.uniform(0.7, 1.4))
    return m


def hedge(v):
    """A clipped hedge in a long trough, flowers or fairy lights in it."""
    m = V.Model(50, 14, 17)
    m.block(-24, -6.4, 0, 24, 6.4, 5, "gunmetal2", 0.8)
    m.block(-24.5, -6.8, 4.6, 24.5, 6.8, 5.6, "steel2", 0.8)
    neon_rim(m, -23.5, -6.9, 23.5, 6.9, 2.0, "engine_ring" if v else "teal_glow_dim")
    X, Y, Z = m._grid()
    n = noise(m, 1.0, 3 + v)
    n2 = noise(m, 4.0, 4 + v)
    hgt = 13.0 + (1.8 * np.sin(X * 0.4) if v else 0) + (n - 0.5) * 2.2
    on = (np.abs(X) < 22.6 + (n - 0.5) * 2) & (np.abs(Y) < 5.0 + (n - 0.5) * 2) & (Z > 5.0) & (Z < hgt)
    m.fill(on, "leaf2")
    m.fill(on & (n > 0.44) & ((Z > hgt - 1.6) | (n2 > 0.5)), "leaf1")
    m.fill(on & (Z > hgt - 1.0) & (n > 0.6), "leaf3")
    rnd = random.Random(9 + v)
    for k in range(30):
        x = rnd.uniform(-22, 22)
        z = rnd.uniform(7, 13)
        m.dot(x, rnd.choice((-5.2, rnd.uniform(-4, 4))), z if k % 2 else 13.2, "ter_flower" if v == 0 else ("umbra_violet" if k % 3 else "helix_white"), 0.6)
    return m


def basket():
    """A post with two baskets of trailing plants."""
    m = V.Model(26, 13, 36)
    m.bar((0, 0, 0), (0, 0, 32), 0.9, "gunmetal", r2=0.7)
    m.cylinder((0, 0, 0), 2.6, 1.6, "z", "steel2", r2=1.6)
    m.dot(0, 0, 32.8, "lamp_amber", 1.0)
    for sd in (-1, 1):
        m.bar((0, 0, 30), (sd * 7.5, 0, 30.5), 0.5, "gunmetal")
        m.bar((sd * 7.5, 0, 30.5), (sd * 7.5, 0, 26), 0.36, "steel2")
        c = (sd * 7.5, 0, 24)
        m.ellipsoid(c, (4.4, 4.4, 3.4), "bark2")
        foliage(m, [((c[0], 0, 25.5), 4.6), ((c[0] - 2, 1.5, 24.5), 3.2), ((c[0] + 2, -1.6, 24.5), 3.2)], ("pine1", "leaf2", "leaf1", "leaf3"), 31 + sd)
        rnd = random.Random(4 + sd)
        for k in range(17):
            a = rnd.uniform(0, TAU)
            x, y = c[0] + math.cos(a) * 4.2, math.sin(a) * 4.2
            z = rnd.uniform(9, 19)
            m.bar((x, y, 24), (x, y, z), 0.45, rnd.choice(("leaf1", "leaf2", "leaf3")))
            if k % 2:
                m.dot(x, y, z, "ter_flower", 0.7)
    return m


def pond():
    """A raised pool with lilies, reeds at one end and lights under water."""
    m = V.Model(62, 40, 15)
    X, Y, Z = m._grid()
    q = (np.abs(X) / 30.0) ** 4 + (np.abs(Y) / 19.0) ** 4
    m.fill((q < 1) & (Z < 5), "gunmetal2")
    m.fill((q < 1) & (Z >= 4) & (Z < 5.5), "steel2")
    m.fill((q < 1.0) & (q > 0.93) & (np.abs(Z - 2.2) < 0.3), "teal_glow_dim")
    m.fill((q < 0.80) & (Z > 3.4), 0)
    w = (q < 0.80) & (Z < 3.5) & (Z > 2.4)
    m.fill(w, "liq_water")
    rnd = random.Random(12)
    for k in range(15):
        x, y, r = rnd.uniform(-22, 23), rnd.uniform(-12, 12), rnd.uniform(1.7, 3.1)
        a = rnd.uniform(0, TAU)
        on = (np.hypot(X - x, Y - y) < r) & (Z > 3.4) & (Z < 4.0) & (np.mod(np.arctan2(Y - y, X - x) - a, TAU) > 0.5) & (q < 0.78)
        m.fill(on, "leaf1" if k % 2 else "leaf2")
        if k % 3 == 0:
            for j in range(7):
                c = j * TAU / 7
                m.bar((x, y, 4), (x + math.cos(c) * 1.5, y + math.sin(c) * 1.5, 5.8), 0.5, "helix_white" if j % 2 else "ter_flower")
            m.dot(x, y, 5.2, "lamp_amber", 0.6)
    for k in range(26):
        x, y = -22 + rnd.uniform(-4, 4), rnd.uniform(-10, 11)
        h = rnd.uniform(9, 13.5)
        m.bar((x, y, 3), (x + rnd.uniform(-1, 1), y, h), 0.45, rnd.choice(("leaf1", "leaf2", "leaf3")))
        if k % 4 == 0:
            m.bar((x, y, h - 1), (x, y, h + 1), 0.8, "rusty")
    for (x, y) in ((12, 8), (2, -9), (22, -6)):
        m.dot(x, y, 3.2, "cyan_dim", 1.0)
    return m


# name -> (maker, lean at the top in fine cells; 0 = it stands still)
MODELS = {
    "palm": (lambda: palm(0), 3.4), "palm_v2": (lambda: palm(1), 3.0),
    "acacia": (acacia, 2.0), "jungle": (jungle, 2.4), "willow": (willow, 3.4),
    "birch": (lambda: birch(0), 3.2), "birch_v2": (lambda: birch(1), 3.2),
    "snowpine": (lambda: snowpine(0), 1.8), "snowpine_v2": (lambda: snowpine(1), 2.0),
    "dead": (dead, 1.4), "bamboo": (bamboo, 3.6), "lumen": (lumen, 3.0), "spore": (spore, 2.6),
    "ember": (lambda: dead(True), 0), "cactus": (lambda: cactus(0), 0), "cactus_v2": (lambda: cactus(1), 0),
    "yucca": (yucca, 0), "shroom": (lambda: shroom(0), 0), "shroom_v2": (lambda: shroom(1), 0),
    "crystal": (lambda: crystal(0), 0), "crystal_v2": (lambda: crystal(1), 0), "ironwood": (ironwood, 0),
    "fern": (fern, 0), "broad": (lambda: broad(0), 1.6), "broad_v2": (lambda: broad(1), 1.6),
    "reeds": (reeds, 3.0), "tallgrass": (lambda: tallgrass(0), 2.6), "tallgrass_v2": (lambda: tallgrass(1), 2.6),
    "heath": (lambda: heath(0), 0), "heath_v2": (lambda: heath(1), 0), "bloom": (bloom, 2.0), "thorn": (thorn, 0),
    "agave": (agave, 0), "tubes": (lambda: tubes(0), 0), "tubes_v2": (lambda: tubes(1), 0),
    "lichen": (lambda: lichen(0), 0), "lichen_v2": (lambda: lichen(1), 0), "shards": (shards, 0), "log": (log, 0), "stump": (stump, 0),
    "snip": (lambda: snip(0), 0), "snip_v2": (lambda: snip(1), 0), "tub": (tub, 0), "hedge": (lambda: hedge(0), 0), "hedge_v2": (lambda: hedge(1), 0),
    "basket": (basket, 0), "pond": (pond, 0),
}
for _i, _k in enumerate(("tuft", "dry", "petals", "clover", "buttons", "moss", "shells", "twigs", "litter", "frost", "cinder", "chips", "pads")):
    for _v in range(2):
        MODELS["c_" + _k + ("_v2" if _v else "")] = (lambda k=_k, s=100 + _i * 7 + _v: cover(k, s), 0)


def main():
    from multiprocessing import Pool
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [n for n in MODELS if not args or any(n == a or (a.endswith("*") and n.startswith(a[:-1])) for a in args)]
    with Pool(3) as p:
        for line in p.imap_unordered(build, todo):
            print(line, flush=True)


def build(n):
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)
    make, amount = MODELS[n]
    m = make()
    for tail, s in ((("_w0", -amount), ("_w1", amount), ("", 0)) if amount else (("", 0),)):
        p = lean(m, s) if s else m
        p.extra["true_shade"] = True
        p.export("vx_fl_" + n + tail, **kw)
    return "%s %s" % (n, m.g.shape)


if __name__ == "__main__":
    main()
