"""Galaxy at Large: aboard Splitrock (stations/lair_deck.gd), the Shears'
breaking yard: stolen ships half cut up, what comes off them, the paint bays
and Greta Cutler's table. Also the mooring a job steals a ship from
(careers/side_jobs.gd). Same grid, dirt and fine voxels as lair_decks.py.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lair_yard.py [piece ...]

Out: vx_ld_<piece>, vx_den_mooring.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import lair_kit as L  # noqa: E402
from lair_kit import Model, TAU, band, chain, crate, disc, done, grid, lamp, letters, plate, rivets, studs, tube, width  # noqa: E402

M = L.M
PAINT = [("red_dark", "red2"), ("gunmetal2", "teal2"), ("ochre2", "opt_yellow2"), ("umbra_black", "umbra_violet")]


def _half(t, bow=0.34, stern=0.14):
    """How wide a hull is along its length, 0 at the stern, 1 at the nose."""
    t = np.clip(t, 0, 1)
    a = np.clip(1 - np.clip((t - (1 - bow)) / bow, 0, 1) ** 2, 0, 1) ** 0.6
    b = 0.78 + 0.22 * np.clip(t / stern, 0, 1)
    return a * b


def sheared(m, x, y, z, w, d, h, mat, bend):
    """A bent offcut lying about: sheet, not brick."""
    for i in range(int(w * 2)):
        q = i / max(1.0, w * 2 - 1)
        zz = z + h * 0.6 * math.sin(q * math.pi * (0.55 + 0.45 * bend))
        m.box(x + i * 0.5, y + q * bend, zz, x + i * 0.5 + 0.5, y + d + q * bend, zz + 0.5, mat, only_empty=True)


def wreck(k, skin, dark, stripe, gone, seed):
    """A stolen ship nose to the west, its stern half cut down to the ribs."""
    rnd, rd = random.Random(seed), random.Random(seed + 50)
    Ln, W, H = 176, 82 - 4 * k, 40
    m = Model(Ln + 14, W + 20, H + 12)
    x, y, z = grid(m)
    t = 0.5 - x / Ln                                           # 1 at the nose (west)
    w = _half(t) * W / 2
    e = np.abs(y) / np.maximum(w, 0.1)
    top = 9 + (H - 9) * np.sqrt(np.clip(1.04 - np.minimum(e, 1.02) ** 2.4, 0.02, 1)) * (0.62 + 0.38 * np.clip((1 - t) * 3.2, 0, 1))
    body = (t > 0) & (t < 1) & (e < 1) & (z >= 5) & (z < top)
    inner = (t > 0) & (t < 0.97) & (e < 0.9) & (z >= 8) & (z < top - 2)
    # where the torches have got to: a ragged line, further on along the top
    edge = gone + 0.03 * np.sin(y * 0.35 + seed) + 0.05 * (z / H) + 0.018 * np.floor(np.mod(y * 0.21, 3)) + 0.003 * np.sin(y * 2.3)
    whole = body & (t > edge)
    skinned = whole & (z > top - 1.5)
    m.fill(whole, skin)
    m.fill(whole & (z < 14), dark)
    m.fill(whole & (z > 13.5) & (z < 14.5) & (e > 0.9), "opt_iron")          # a rubbing strake
    m.fill(whole & (e > 0.52) & (e < 0.66) & (z > 20), stripe)
    m.fill(whole & (e > 0.68) & (e < 0.69) & (z > 20), stripe)
    fx, fy = np.mod(x, 13), np.mod(np.abs(y), 11)
    m.fill(skinned & ((fx < 0.5) | ((fy < 0.5) & (t < 0.8))), dark)
    m.fill(whole & (z <= 20) & (z > 14) & (fx < 0.5), dark)
    rows = skinned & (t < 0.8) & ((np.abs(fx - 1.75) < 0.3) | (np.abs(fx - 11.75) < 0.3)) & (np.mod(np.abs(y), 2.75) < 0.5)
    m.fill(rows, "opt_iron")                                   # rivets each side of a seam
    for q in range(26):                                        # plates lifted, plates that don't match
        px, py = rnd.uniform(-Ln * 0.42, Ln * 0.5 - gone * Ln), rnd.uniform(-W * 0.4, W * 0.4)
        s, u = rnd.randint(4, 9), rnd.randint(4, 8)
        c = rnd.choice(["grime", "opt_iron2", dark, "rust_streak", "soot"])
        dx, dy = np.abs(x - px), np.abs(y - py)
        sel = whole & (dx < s) & (dy < u) & (z > top - 1.5)
        m.fill(sel, "soot")
        m.fill(sel & (dx < s - 0.5) & (dy < u - 0.5), c)
        if q % 2:                                              # one that is bolted on over it
            lift = body & False
            lift = (t > edge) & (t < 0.95) & (e < 0.92) & (dx < s - 0.5) & (dy < u - 0.5) & (z >= top) & (z < top + 0.6)
            m.fill(lift, c)
            m.fill((lift | sel) & (np.abs(dx - s + 1.5) < 0.3) & (np.abs(dy - u + 1.5) < 0.3) & (z > top - 0.6), "bare_metal")
    glass = whole & (t > 0.79) & (t < 0.89) & (e < 0.42) & (z > top - 2.5)
    m.fill(whole & (t > 0.782) & (t < 0.898) & (e < 0.47) & (z > top - 2), "opt_iron2")          # the frame round her canopy
    m.fill(glass, "umbra_black")
    m.fill(glass & ((np.abs(t - 0.84) < 0.003) | (np.mod(np.abs(y) + 0.25, 6) < 0.5)), "steel2")
    m.fill(glass & (np.abs(y - 5 - (t - 0.84) * 60) < 0.8) & (z > top - 1), "glass")
    m.fill(whole & (t > 0.80) & (t < 0.806) & (e < 0.3) & (z > top - 1), "steel")
    hollow = inner & (t < edge + 0.22)
    m.g[hollow] = 0                                            # hollow behind the cut
    m.g[hollow & (z < 10)] = M["soot"]
    # decks and bulkheads you can see into, each with a door
    for zf in (19, 29):
        dk = inner & (t > edge) & (t < edge + 0.2) & (z >= zf) & (z < zf + 1)
        m.fill(dk, "opt_iron2")
        m.fill(dk & (z > zf + 0.4) & ((np.mod(x, 4) < 0.5) | (np.mod(y, 4) < 0.5)), "soot")
        m.fill(inner & (t > edge + 0.004) & (t < edge + 0.01) & (z >= zf + 0.5) & (z < zf + 1), "hazard")
    for q in (0.09, 0.18):
        b = inner & (np.abs(t - edge - q) < 0.005)
        m.fill(b, "gunmetal2")
        m.fill(b & (np.mod(y, 6) < 0.6), "opt_iron")
        m.g[b & (np.abs(y - 4) < 3) & (np.mod(z - 9, 10) < 8.5) & (z < 38)] = M["dark"] if q > 0.1 else 0
    # the ribs of what is gone, cut lower the further back you look: a web and two flanges
    left = np.clip((t - 0.02) / max(gone, 0.05), 0, 1)
    off = body & (t <= edge)
    r12 = np.mod(x, 12)
    lim = 11 + (top - 9) * (0.4 + 0.6 * left) + 0.8 * np.sin(y * 3.1 + x)
    rib = off & (r12 < 3) & (e > 0.68) & (z < lim)
    m.fill(rib & (r12 > 1) & (r12 < 2), "opt_iron")
    m.fill(rib & ((e > 0.94) | (e < 0.74)), "bare_metal")
    m.fill(rib & (r12 > 1) & (r12 < 2) & (np.mod(z, 6) < 2) & (e > 0.79) & (e < 0.89), 0)          # lightening holes
    m.fill(off & (r12 < 3) & (z < 12) & (z > 9), "opt_iron")
    m.fill(off & (r12 > 1) & (r12 < 2) & (z < 11), "opt_iron2")
    a24 = np.mod(x, 24)
    arch = off & (a24 < 3) & (z > top - 4) & (left > 0.45)
    m.fill(arch & (a24 > 1) & (a24 < 2), "opt_iron2")
    m.fill(arch & ((z > top - 1.2) | (z < top - 3)), "opt_iron")
    m.fill(off & (e < 0.13) & (z < 13), "gunmetal")            # the keel
    m.fill(off & (e < 0.16) & (z >= 13) & (z < 14), "steel2")
    m.fill(off & (e < 0.16) & (z >= 13.5) & (z < 14) & (np.mod(x, 4) < 0.6) & (np.abs(e - 0.11) < 0.03), "bare_metal")
    for o in (-0.5, 0.5):
        m.fill(off & (np.abs(y - o * W * 0.62) < 1.6) & (z < 9), "opt_iron")
        m.fill(off & (np.abs(y - o * W * 0.62) < 0.5) & (z > 8) & (z < 9.5), "opt_iron2")
    m.fill(off & (z < 6) & (np.mod(x, 6) < 0.5), "soot")
    # the cut itself, still hot in places
    lip = whole & (t < edge + 0.009) & ~hollow
    m.fill(lip, "bare_metal")
    warm = F.noise3(m.g.shape, 9, seed + 3)
    m.fill(lip & (warm > 0.52) & (z > 14), "ember")
    m.fill(lip & (warm > 0.66) & (z > 14), "furnace")
    m.fill(whole & ~lip & (t < edge + 0.022) & (z > top - 2), "soot")
    # pipes and cables hanging out of it
    for q in range(15):
        a = Ln * (0.5 - gone) - rnd.uniform(0, 8)
        yy, zz = rnd.uniform(-W * 0.3, W * 0.3), rnd.uniform(14, 28)
        p = [(a - 12, yy, zz), (a + rnd.uniform(2, 9), yy, zz - 1), (a + rnd.uniform(9, 16), yy + rnd.uniform(-3, 3), max(4, zz - rnd.uniform(9, 22)))]
        c, r = rnd.choice(["copper", "soot", "red_dark", "gunmetal"]), rnd.choice([0.7, 1.0, 1.3])
        far = p[1][0] + 3
        curve = [tuple((1 - s) ** 2 * i + 2 * s * (1 - s) * j + s * s * n for i, j, n in zip(p[1], (far, yy, zz), p[2])) for s in np.linspace(0, 1, 7)]
        tube(m, [p[0]] + curve, c, r * 0.8)
        m.dot(*p[2], "bare_metal", r * 0.8)
    # keel blocks under it and what has dropped
    for q in range(6):
        bx = -Ln * 0.38 + q * Ln * 0.15
        for i in range(2):                                     # sleepers, two high
            for j in range(4):
                yy = -W * 0.22 + j * W * 0.11
                m.box(bx + 0.5 * i, yy + 0.25, i * 2.5, bx + 7 - 0.5 * i, yy + W * 0.11 - 0.25, i * 2.5 + 2.5, "bark2" if (i + j + q) % 3 else "bark", only_empty=True)
    for q in range(20):
        px, py = rnd.uniform(Ln * (0.45 - gone), Ln * 0.52), rnd.uniform(-W * 0.55, W * 0.55)
        a, b, c = rnd.randint(2, 9), rnd.randint(2, 5), rnd.randint(1, 3)
        sheared(m, px, py, 0, a, b, c, rnd.choice([skin, "opt_iron", "bare_metal", "rust_streak"]), rd.uniform(-1.5, 1.5))
    # chalk marks: where the next cut goes
    m.fill(whole & (np.abs(t - edge - 0.13) < 0.0035) & (z > top - 1.5) & (np.mod(y, 5) < 3.4), "ivory2")
    cx = -Ln * (edge.mean() + 0.17 - 0.5)
    for s in (-1, 1):                                          # and a cross by it
        m.fill(skinned & (np.abs((x - cx + 5) - s * (y + 9)) < 0.5) & (np.abs(y + 9) < 2.5), "ivory2")
    return done(m, seed, 0.2, 0.0, soft=False)


def bells():
    """Engine bells stood on their ends, sorted by size."""
    m = Model(96, 40, 32)
    m.block(-46, -14, 0, 46, 16, 1.5, "soot", 1)
    m.block(-45.5, -13.5, 1.5, 45.5, 15.5, 2, "opt_iron2", 1)
    X, Y, Z = grid(m)
    for i, (x, r, h) in enumerate(((-34, 11, 24), (-10, 10, 21), (12, 8.5, 18), (30, 7, 15), (43, 5, 11))):
        n = m._near((x - r - 2, -r - 1, 2), (x + r + 2, r + 3, h + 1))
        cut, a, b, c = n
        d, an = np.hypot(a - x, b - 1), np.arctan2(b - 1, a - x)
        q = r * (0.62 + 0.38 * np.clip((c - 2) / (h - 2), 0, 1) ** 1.6)
        wall = (d < q) & (d > q - 1.5) & (c < h)
        g = m.g[cut]
        g[np.broadcast_to((d < q) & (c < 5), g.shape)] = M["soot"]
        g[np.broadcast_to(wall, g.shape)] = M["gunmetal2"]
        g[np.broadcast_to(wall & (c > h * 0.62), g.shape)] = M["rust_streak"]
        g[np.broadcast_to(wall & (c > h * 0.8), g.shape)] = M["heat_blue"]          # blued by its own fire
        g[np.broadcast_to(wall & (d < q - 0.8) & (c < h - 1), g.shape)] = M["soot"]
        ribs = (d < q + 0.5) & (d >= q - 0.2) & (np.mod(an * 16 / TAU, 1) < 0.22) & (c < h - 2) & (c > 5)
        g[np.broadcast_to(ribs, g.shape)] = M["opt_iron"]
        m.g[cut] = g
        for z in (6, h * 0.5):
            rr = r * (0.62 + 0.38 * ((z - 2) / (h - 2)) ** 1.6)
            disc(m, x, 1, rr + 1, z, z + 1, "opt_iron2", rr - 0.8)
        disc(m, x, 1, r + 0.4, h - 1, h + 0.5, "bare_metal", r - 1.4)
        disc(m, x, 1, r * 0.5, 5, 6.5, "ember" if i == 1 else "heat_blue")
        disc(m, x, 1, r * 0.5, 6, 6.5, "opt_iron", r * 0.5 - 0.8)
        for w in range(6):
            t = w * TAU / 6 + 0.2
            tube(m, [(x + (r + 0.7) * math.cos(t), 1 + (r + 0.7) * math.sin(t), h - 2.5), (x + (r - 0.6) * math.cos(t), 1 + (r - 0.6) * math.sin(t), h * 0.5), (x + (r - 2) * math.cos(t), 1 + (r - 2) * math.sin(t), 3)], "copper", 0.6)
    m.box(-46, -16, 0, -30, -14.5, 6.5, "opt_iron2")           # the price, chalked on a plate
    m.box(-45.5, -16.5, 0.5, -30.5, -14.5, 6, "ivory2")
    letters(m, -44.5, -16.5, 2, "5 FOR 4", "dark")
    return done(m, 11, 0.2, 0.0, soft=False)


def plates(v):
    """Hull panels racked on edge like records, every maker's colours."""
    rnd, rd = random.Random(30 + v), random.Random(3 + v)
    m = Model(92, 34, 44)
    for x in (-44, 41):
        m.block(x - 0.5, -12, 0, x + 3.5, 13, 3, "soot", 0.7)
        m.box(x, 9, 3, x + 3, 13, 36, "opt_iron2")
        m.box(x + 0.5, 8.5, 4, x + 2.5, 9, 35, "opt_iron")
        m.bar((x + 1.5, -10, 3), (x + 1.5, 9, 18), 0.8, "opt_iron2")
    m.box(-44, 10, 30, 44, 12, 33, "opt_iron")
    m.box(-44, -9, 1, 44, -7, 2, "opt_iron")
    m.box(-44, 6, 1, 44, 8, 2, "opt_iron")
    cols = ["corv_navy2", "ter_rego2", "olive2", "war_red2", "ochre2", "gunmetal", "umbra_black", "grime", "teal2"]
    x, n = -40, 0
    while x < 36:
        c, h, d = rnd.choice(cols), rnd.randint(20, 36), rnd.randint(9, 13)
        c2 = rd.choice(cols)
        for z in range(2, h):
            if z > h - 6:
                rnd.random()                                   # (keeps the rack as it was)
        ch = rd.choice((0, 0, 3, 5))                           # a corner cut off
        for q in range(4, h * 2):
            z = q * 0.5
            a = x + (z / h) * 5
            tear = 1.2 * abs(math.sin(z * 1.9 + x)) + 0.8 * abs(math.sin(z * 0.7 + x * 2)) if z > h - 6 else 0
            y0 = -d + max(tear, ch - (h - z) if z > h - ch else 0)
            m.box(a, y0, z, a + 2, 9, z + 0.5, "opt_iron2")
            m.box(a + 0.5, y0 - 0.5, z, a + 1.5, 9, z + 0.5, c)          # the edge you see: skin between two sheets
            m.box(a + 2, y0 + 0.5, z, a + 2.5, 9, z + 0.5, "bare_metal" if int(z) % 6 == 0 else c)
            if h * 0.55 < z < h * 0.7:
                m.box(a + 0.5, y0 - 0.5, z, a + 1.5, 9, z + 0.5, c2)          # its maker's stripe
        for y in np.arange(-d + 2, 8, 2.5):                    # bolt holes along the top
            a = x + 5
            m.box(a, y, h - 1.5, a + 2, y + 0.5, h, "bare_metal")
        if rnd.random() < 0.5:                                 # half a number, still on it
            m.box(x + 1.5, -d - 1, 11, x + 4.5, -d, 18, "ivory2")
            letters(m, x + 2.25, -d - 1, 12, str(rd.randint(1, 9)), "dark", px=1)
        n += 1
        x += rnd.randint(5, 8)
    return done(m, 31 + v, 0.2, 0.0, soft=False)


def bay(v):
    """A paint bay: a tin box open to the front, a hull inside with one side done."""
    wet, bright = PAINT[v]
    rnd = random.Random(50 + v)
    m = Model(104, 76, 50)
    m.box(-50, -34, 0, 50, 36, 1, "soot")
    X, Y = m.xy()
    m.col((np.abs(X) < 46) & (Y < 31) & ((np.mod(X, 12) < 0.5) | (np.mod(Y, 12) < 0.5)), 0.5, 1, "opt_iron2")
    m.box(-50, 32, 0, 50, 36, 44, "gunmetal2")                 # back and sides
    for s in (-1, 1):
        a, b = (-50, -46) if s < 0 else (46, 50)
        m.box(a, -10, 0, b, 36, 40, "gunmetal2")
        m.box(a, -34, 0, b, -10, 16, "opt_iron2")
        m.box(a - 0.0, -34, 15, b, -10, 16, "opt_iron")
        m.box(a, -10, 39, b, 36, 40, "opt_iron")
        for y in range(-9, 32, 5):                             # tin, in folds
            m.box(46 - 0.5 if s > 0 else -46, y, 2, 46 if s > 0 else -45.5, y + 2.5, 39, "gunmetal2")
        m.box(a + 1, -34.5, 2, b - 1, -34, 14, "hazard")
        for z in (2, 6, 10):
            m.box(a + 1, -34.5, z, b - 1, -34, z + 2, "hazard_k")
    for x in np.arange(-46, 46, 3):
        m.box(x, 31.5, 2, x + 1.5, 32, 43, "gunmetal2")
    m.box(-50, 31, 43, 50, 36, 44, "opt_iron")
    for x in range(-46, 47, 18):
        m.box(x, 31, 2, x + 1, 32, 43, "opt_iron2")
        rivets(m, (x + 0.5, 31, 5), (x + 0.5, 31, 41), 8, "opt_iron", 0.5)
    for q in range(150):                                       # years of other colours on the walls
        x, z, s = rnd.randint(-45, 44), rnd.randint(4, 38), rnd.randint(1, 5)
        h, c = rnd.randint(1, 4), rnd.choice([bright, wet, wet, "grime", "soot"])
        n = m._near((x - s, 30, z - h), (x + s, 32, z + h))    # a burst, and a run under some
        cut, a, b, e = n
        d = np.hypot((a - x) / (s * 0.8 + 0.4), (e - z) / (h * 0.7 + 0.4)) + 0.25 * np.sin((a - x) * 2.6 + (e - z) * 1.9 + q)
        m._set(cut, d < 0.8, c, only_solid=True)
        if q % 4 == 0:
            m.box(x, 31, z - 2 - q % 5, x + 0.5, 32, z, c, only_solid=True)
    for q in range(26):                                        # and on the floor
        x, y, r = rnd.uniform(-42, 42), rnd.uniform(-32, 28), rnd.uniform(2, 8)
        a = np.arctan2((Y - y) * 1.4, X - x)
        on = np.hypot(X - x, (Y - y) * 1.4) < r * (1 + 0.16 * np.sin(a * 5 + q) + 0.1 * np.sin(a * 9 + 2 * q))
        m.col(on & (np.abs(X) < 46) & (Y < 31), 0, 1, rnd.choice([wet, bright, wet]))
    rd = random.Random(80 + v)
    for q in range(60):                                        # drops
        m.col(np.hypot(X - rd.uniform(-44, 44), Y - rd.uniform(-32, 28)) < rd.uniform(0.4, 0.9), 0.5, 1, bright)
    x, y, z = grid(m)                                          # the ship
    t = 0.5 + x / 74.0
    w = _half(t, 0.42) * 17
    e = np.abs(y + 1) / np.maximum(w, 0.1)
    top = 8 + 15 * np.sqrt(np.clip(1.04 - np.minimum(e, 1.02) ** 2, 0.02, 1)) * (0.7 + 0.3 * np.clip((1 - t) * 3, 0, 1))
    b = (t > 0) & (t < 1) & (e < 1) & (z >= 7) & (z < top)
    m.fill(b, "grime")
    wash = 8 + 4 * np.sin(y * 0.6) + 1.5 * np.sin(y * 2.1 + z)
    m.fill(b & (x < wash), bright)
    m.fill(b & (x < wash) & (x > wash - 1.5) & (np.mod(y * 1.7 + x, 3) < 1), wet)          # where the last pass thins out
    m.fill(b & (np.mod(x, 12) < 0.5), "soot")
    m.fill(b & (np.abs(np.abs(y + 1) - 7) < 0.3) & (z > 14), "soot")
    mask = b & (t > 0.74) & (t < 0.86) & (e < 0.5) & (z > 16)
    m.fill(mask, "ivory2")                                     # masked with paper
    m.fill(mask & ((np.abs(t - 0.745) < 0.006) | (np.abs(t - 0.855) < 0.006) | (np.abs(e - 0.47) < 0.03) | (np.abs(t - 0.80) < 0.004)), "ochre2")
    for s in (-1, 1):
        m.block(-24, s * 19 - 6, 9, 4, s * 19 + 6, 11.5, bright, 2)
        m.box(-10, s * 19 - 6, 11, -9.5, s * 19 + 6, 11.5, "soot")
        m.box(-22, s * 19 - 0.25, 11, 3, s * 19 + 0.25, 11.5, "soot")
        m.cylinder((-27, s * 24, 11), 2.8, 19, "x", "gunmetal")
        for q in (-25, -18, -11):
            m.cylinder((q, s * 24, 11), 3.2, 1, "x", "opt_iron")
        m.cylinder((-27, s * 24, 11), 1.8, 1, "x", "dark")
    for x0 in (-22, 16):                                       # trestles
        m.box(x0, -10, 5.5, x0 + 3, 9, 7, "opt_iron")
        for y0 in (-9, 8):
            for q in (-2, 5):
                m.bar((x0 + 1.5, y0, 6), (x0 + q, y0, 1), 0.7, "opt_iron")
    for i, x0 in enumerate((30, 36, 42)):                      # tins
        c, h = rnd.choice([wet, bright, "grime"]), 6 + x0 % 3
        m.cylinder((x0, -24, 1), 2.6, h - 1, "z", "steel2")
        m.cylinder((x0, -24, 2), 2.8, h - 3.5, "z", c)
        disc(m, x0, -24, 2.8, h - 0.5, h, "bare_metal", 2)
        disc(m, x0, -24, 2, h - 1, h - 0.5, c)
        m.box(x0 - 2, -27, h - 3, x0 - 1.5, -26, h, c)
    tube(m, [(38, -20, 4), (34, -17, 1.6), (30, -16, 1.6), (24, -19, 1.6), (18, -20, 1.6), (13, -18, 4), (10, -14, 10)], "red_dark", 0.7)
    m.box(8, -16, 10.5, 12, -14, 12.5, "bare_metal")           # the gun, left on a wing
    m.box(9, -15.5, 8.5, 10, -14.5, 10.5, "opt_iron")
    m.cylinder((11, -15, 12.5), 1.2, 1.5, "z", bright)
    m.box(-46, 28, 40, 46, 32, 43, "opt_iron")                 # one tube light
    m.box(-46, 27.5, 42.5, 46, 28, 43.5, "opt_iron2")
    m.cylinder((-30, 27.5, 41), 0.9, 60, "x", "lamp_red" if v == 0 else "lamp_red_dim")
    for x0 in (-32, 30):
        m.box(x0, 26.5, 40, x0 + 2, 28.5, 42.5, "opt_iron2")
    return done(m, 51 + v, 0.18, 0.14, soft=False)


def torch():
    """A cutting arm on a rail truck, bowed over its work, the tip lit."""
    m = Model(56, 40, 62)
    m.block(-12, -12, 1, 12, 12, 5, "soot", 1)
    m.block(-14, -10, 3, 14, 10, 8, "opt_iron2", 1.5)
    m.block(-13.5, -9.5, 8, 13.5, 9.5, 9, "gunmetal2", 1.5)
    for x in (-9, 9):
        for y, s in ((-13, -1), (11, 1)):
            m.cylinder((x, y, 2.4), 2.4, 2, "y", "bare_metal")
            m.cylinder((x, y - 0.5, 2.4), 1.2, 3, "y", "opt_iron2")
    m.box(-13, -10.5, 4, 13, -10, 7, "hazard")
    for x in range(-13, 13, 4):
        m.box(x, -10.5, 4, x + 2, -10, 7, "hazard_k")
    disc(m, 0, 0, 8, 9, 13, "rust_streak")
    disc(m, 0, 0, 8.4, 12, 13.5, "opt_iron2", 6)
    studs(m, 0, 0, 7.4, 13.5, 14, "bare_metal", 0.6)
    disc(m, 0, 0, 5, 13, 17, "gunmetal2")
    a, b, c, d = (0, 0, 15), (-9, 0, 40), (12, 0, 55), (22, 0, 38)
    for p, q, r in ((a, b, 2.6), (b, c, 2.2)):                 # box arms, a web plate down each
        m.bar(p, q, r, "ochre2")
        p2, q2 = [np.array(p) * (1 - s) + np.array(q) * s for s in (0.2, 0.8)]
        m.bar(tuple(p2 + (0, -r, 0)), tuple(q2 + (0, -r, 0)), 0.7, "opt_yellow2")
        mid = (np.array(p) + np.array(q)) / 2
        m.dot(mid[0], mid[1] - r, mid[2], "soot", 1)
    m.bar(c, d, 1.6, "opt_iron")
    m.bar((-2, 3, 16), (-7, 3, 33), 1.4, "opt_iron2")          # the ram that lifts it
    m.bar((-4, 3, 24), (-8, 3, 38), 0.8, "bare_metal")
    for p, r in ((b, 3.8), (c, 3.4)):
        m.cylinder((p[0], p[1] - 3.5, p[2]), r, 7, "y", "soot")
        m.cylinder((p[0], p[1] - 4, p[2]), r - 1, 8, "y", "opt_iron2")
        m.dot(p[0], p[1] - 4, p[2], "bare_metal", 1)
    m.block(19.5, -2.5, 32, 25, 2.5, 40, "gunmetal2", 1)
    m.box(19, -3, 35, 25.5, 3, 36, "opt_iron")
    m.cylinder((22.3, 0, 30), 0.9, 2, "z", "bare_metal", 1.6)
    m.cylinder((22.3, 0, 28), 0.5, 2, "z", "furnace", 0.9)
    m.dot(22.3, 0, 28.5, "ember", 0.9)
    tube(m, [(-6, 6, 22), (-14, 5, 28), (-16, 4, 36), (-12, 3.5, 44), (-4, 3, 50), (8, 3, 58), (17, 2, 52), (22, 2, 41)], "red_dark", 0.7, "opt_iron")
    for x, c in ((-4, "red2"), (4, "gunmetal")):               # gas
        m.cylinder((x, 7, 9), 3, 12, "z", c)
        m.ellipsoid((x, 7, 21), (3, 3, 2), c)
        m.cylinder((x, 7, 22), 0.9, 2, "z", "brass")
        band(m, x, 7, 3, 14, 15, "opt_iron2")
        m.box(x - 1, 3.7, 16, x + 1, 4.5, 19, "ivory2")
    return done(m, 60, 0.18, 0.0, soft=False)


def hook():
    """An engine block turning slowly on a chain, a hand's width off the floor."""
    m = Model(48, 40, 88)
    chain(m, (0, 2, 88), (0, 2, 46), 1.6)
    m.block(-4, -1, 40, 4, 5, 46, "ochre2", 1)
    m.cylinder((0, -1.5, 43), 2, 7, "y", "opt_iron2")
    m.dot(0, -1.5, 43, "bare_metal", 0.9)
    for x in (-13, 13):
        chain(m, (x * 0.3, 2, 40), (x, 2, 31), 1.0)
        m.dot(x, 2, 30.5, "opt_iron", 1.5)
    m.block(-17, -9, 9, 17, 11, 29, "gunmetal2", 1)
    m.box(-17.5, -9.5, 18.5, 17.5, 11.5, 19.5, "opt_iron")     # where the two halves bolt up
    rivets(m, (-16, -9.7, 19), (16, -9.7, 19), 13, "bare_metal", 0.6)
    for x in range(-16, 17, 4):
        m.block(x, -11, 11, x + 2, -9, 27, "rust_streak", 0.5)
        m.box(x + 0.5, -11.5, 12, x + 1.5, -11, 26, "opt_iron2")
        m.box(x, -9, 29, x + 2, 11, 30.5, "opt_iron")
        for y in (-7, 0, 9):
            m.dot(x + 1, y, 30.5, "bare_metal", 0.7)
    m.cylinder((17, 1, 19), 7, 5, "x", "soot")
    m.cylinder((21, 1, 19), 7.4, 1, "x", "opt_iron2")
    m.cylinder((22, 1, 19), 2, 0.5, "x", "bare_metal")
    for k in range(6):
        t = k * TAU / 6
        m.dot(22, 1 + 5 * math.cos(t), 19 + 5 * math.sin(t), "bare_metal", 0.7)
    m.cylinder((-23, 1, 19), 5, 6, "x", "copper", 4)
    m.cylinder((-23.5, 1, 19), 3.6, 1, "x", "dark")
    for x in (-22, -19):
        m.cylinder((x, 1, 19), 5.4, 0.5, "x", "brass")
    for q in range(6):
        c = ["copper", "red_dark", "soot"][q % 3]
        tube(m, [(-12 + q * 5, -10, 12), (-13 + q * 5, -11.4, 10), (-14 + q * 5, -11, 7), (-13 + q * 5, -10, 3 + q % 3)], c, 0.6)
        m.dot(-13 + q * 5, -10, 3 + q % 3, "bare_metal", 0.6)
    X, Y = m.xy()
    a = np.arctan2(Y, X)
    m.col(np.hypot(X, Y) < 9 + np.sin(a * 5) + 0.6 * np.sin(a * 11), 0, 0.5, "ter_scorch")               # what it has dripped
    m.col(np.hypot(X - 2, Y + 1) < 4 + 0.7 * np.sin(a * 4), 0, 0.5, "soot")
    return done(m, 62, 0.22, 0.18, soft=False)


def trophy():
    """Three ships' noses on a wall, mounted the way other people mount stags."""
    m = Model(108, 40, 60)
    m.box(-52, 12, 4, 52, 16, 58, "soot")
    for x in np.arange(-52, 52, 8):
        m.box(x, 11.5, 5, x + 7.5, 12, 54, "opt_iron2")
    m.box(-52, 11, 54, 52, 12, 57, "opt_iron")
    m.box(-52, 11, 4, 52, 12, 6, "opt_iron")
    rivets(m, (-50, 11, 55.5), (50, 11, 55.5), 21, "bare_metal", 0.6)
    X, Y, Z = grid(m)
    for i, (cx, skin, trim, tag) in enumerate(((-34, "corv_navy2", "ochre2", "NO 41"), (0, "war_red2", "soot", "THE LOUD"), (34, "ter_rego2", "olive2", "HERS"))):
        d = np.abs(X - cx) + np.abs(Z - 32)                    # a shield of a board, corners off
        board = (np.abs(X - cx) < 14) & (np.abs(Z - 32) < 18) & (d < 27)
        m.fill(board & (Y > 10) & (Y < 12), "bark2")
        m.fill(board & (Y > 9.5) & (Y < 10.5) & ((np.abs(X - cx) > 13) | (np.abs(Z - 32) > 17) | (d > 25.6)), "bark")
        r = 12 * _half((9 - Y) / 28.0, 0.8, 0.01)
        u, w = np.abs(X - cx), np.abs(Z - 32)
        nose = (Y > -18) & (Y < 10) & (u < r) & (w < r) & (u + w < r * 1.62)
        m.fill(nose, skin)
        m.fill(nose & (np.mod(Y, 7) < 0.6), trim)
        m.fill(nose & (np.abs(u - r * 0.62) < 0.5) & (Y < 8), trim)
        m.fill(nose & (Y < -14.5), "opt_iron")
        m.fill(nose & (Y > 3.4) & (Y < 4.6) & (np.mod(X + Z, 2.5) < 0.6), "bare_metal")
        win = (Y > -5) & (Y < 1) & (u < 6) & (Z > 37) & (Z < 32 + r + 0.5)
        m.fill(nose & win, "window_dim" if i != 1 else "dark")
        m.fill(nose & win & ((np.abs(u - 2) < 0.3) | (u > 5.4) | (Y < -4.5) | (Y > 0.5)), "opt_iron")
        w2 = width(tag) / 2 + 1.5
        m.box(cx - w2, 9, 8.5, cx + w2, 11, 13, "brass")
        letters(m, cx - w2 + 1.5, 9, 9.6, tag, "dark")
        for q in (cx - w2 + 0.5, cx + w2 - 1):
            m.box(q, 8.5, 10.5, q + 0.5, 9, 11, "opt_iron")
        if i == 1:                                             # its lamp still blinks
            m.dot(cx - 3.5, -4, 41, "lamp_red", 1.5)
            m.box(cx - 5, -4, 39, cx - 2, -2.5, 40, "opt_iron")
    return done(m, 64, 0.14, 0.0, soft=False)


def cutler_table():
    """A wing laid across two engine blocks: plans, calipers, a ship in slices."""
    m = Model(84, 36, 30)
    for x in (-28, 18):
        m.block(x, -9, 0, x + 11, 9, 12, "gunmetal2", 1)
        for q in range(-8, 9, 4):
            m.box(x - 1, q, 2, x + 12, q + 2, 10, "rust_streak")
            m.box(x - 1, q + 0.5, 9.5, x + 12, q + 1.5, 10.5, "opt_iron2")
        for q in range(4):
            m.cylinder((x + 1.8 + q * 2.5, -9.7, 6), 1, 1, "y", "soot")
            m.dot(x + 1.8 + q * 2.5, -9.6, 9.5, "bare_metal", 0.6)
    x, y, z = grid(m)
    wing = (np.abs(y) < 14 - np.abs(x) * 0.10) & (np.abs(x) < 40) & (z >= 12) & (z < 16)
    rim = np.abs(y) > 13 - np.abs(x) * 0.10
    m.fill(wing & ~(rim & (z > 15)), "grime")                  # its edges fall away
    m.fill(wing & (np.mod(x, 14) < 0.5) & (z > 15), "soot")
    m.fill(wing & (np.abs(y - 8) < 0.3) & (z > 15), "soot")
    m.fill(wing & (np.mod(x, 14) > 1) & (np.mod(x, 14) < 1.5) & (np.mod(y, 2) < 0.5) & (z > 15.4), "opt_iron")
    m.fill(wing & (x > 22) & (x < 34) & (z > 15), "war_red2")
    m.fill(wing & ((np.abs(x - 21) < 0.5) | (np.abs(x - 35) < 0.5)) & (z > 15), "ivory2")
    m.box(-10, -8, 16, 10, 7, 16.5, "corv_navy")               # the plans
    for q in np.arange(-9, 10, 2):
        m.box(q, -7.5, 16, q + 0.5, 6.5, 16.5, "corv_navy2")
    X, Y = m.xy()
    t = (X + 8.5) / 17
    out = np.abs(np.abs(Y + 0.5) - 5.5 * _half(t, 0.5)) < 0.45
    m.col(out & (np.abs(X) < 8.5), 16, 17, "ivory2")           # a ship in outline, and where to cut it
    for q in (-5, 0, 4):
        m.col((np.abs(X - q) < 0.3) & (np.abs(Y + 0.5) < 6.5) & (np.mod(Y, 2) < 1.2), 16, 17, "red2")
    for px, py in ((-9.5, -7.5), (8.5, 5.5)):
        m.box(px, py, 16.5, px + 1.5, py + 1.5, 18, "bare_metal")
    for i in range(5):                                         # a model ship, cut like bread
        cx, r = -36 + i * 5, [3, 5, 6, 5, 2.4][i]
        m.cylinder((cx, 0, 16 + r * 0.72), r * 0.8, 2.5, "x", "ivory2")
        m.cylinder((cx + 2.5, 0, 16 + r * 0.72), r * 0.8, 0.5, "x", "bark2")
        m.cylinder((cx + 2.5, 0, 16 + r * 0.72), r * 0.62, 0.5, "x", "red2")
        m.box(cx, -r * 0.4, 16, cx + 2.5, r * 0.4, 17, "bark2")
    m.box(-37, -7, 16, -14, -6.5, 16.5, "opt_iron")            # a rule beside it
    for a, b in (((22.5, -8, 16.7), (34, -3, 16.7)), ((22.5, -3, 16.7), (34, -8, 16.7))):          # the shears
        m.bar(a, b, 0.9, "bare_metal", 0.4)
    m.dot(28.2, -5.5, 17.2, "opt_iron", 0.9)
    for y0 in (-9.5, -1.5):
        disc(m, 20, y0, 2.4, 16, 17.5, "red_dark", 1.4)
    m.box(26, 3, 16, 33, 9, 17, "opt_iron")                    # money, in a parts tray
    for a in ((26, 3, 26.5, 9), (32.5, 3, 33, 9), (26, 3, 33, 3.5), (26, 8.5, 33, 9), (29.2, 3, 29.7, 9)):
        m.box(a[0], a[1], 17, a[2], a[3], 19.5, "opt_iron")
    for q in range(3):
        m.box(26.7 + q * 2.1, 4, 17, 28.2 + q * 2.1, 8, 20.5 + (q % 2) * 0.5, "corv_gold2")
        m.box(26.7 + q * 2.1, 5.7, 17, 28.2 + q * 2.1, 6.3, 21 + (q % 2) * 0.5, "ivory2")
    disc(m, 12, 9, 2, 16, 17, "opt_iron2")
    tube(m, [(12, 9, 16), (12, 10, 22), (12, 9.5, 27), (7, 4, 28)], "opt_iron", 0.6, "bare_metal")
    m.cylinder((6.5, 3.5, 25), 2.8, 3, "z", "soot", 1.2)
    disc(m, 6.5, 3.5, 2, 24.5, 25.5, "lamp_white")
    return done(m, 65, 0.16, 0.0, soft=False)


def cutler_chair():
    """A pilot's seat, still with the ship's straps on it."""
    m = Model(30, 26, 44)
    disc(m, 0, 0, 9, 0, 1, "soot")
    disc(m, 0, 0, 7.5, 1, 2, "opt_iron2")
    studs(m, 0, 0, 7.8, 1.2, 8, "bare_metal", 0.7)
    m.cylinder((0, 0, 2), 3, 7, "z", "bare_metal")
    for z in np.arange(3, 9, 1.5):
        disc(m, 0, 0, 3.4, z, z + 0.5, "opt_iron")
    m.block(-9, -8, 9, 9, 7, 12, "umbra_black", 1.5)
    m.block(-8, -8, 12, 8, 4, 14, "red_dark", 1.5)
    m.block(-9, 4, 12, 9, 9, 36, "umbra_black", 1.5)
    m.block(-7, 3, 14, 7, 5, 33, "red_dark", 1)
    for z in range(17, 33, 4):                                 # ribbed cushions
        m.box(-7, 2.5, z, 7, 3.5, z + 0.5, "umbra_black")
    for y in (-5, -2, 1):
        m.box(-8, y, 13.5, 8, y + 0.5, 14, "umbra_black")
    for s in (-1, 1):                                          # wings round the shoulders
        m.block(s * 8.5 - 1.5, 1.5, 24, s * 8.5 + 1.5, 7, 34, "umbra_black", 1)
        m.cylinder((s * 4, 6.5, 35), 0.6, 2, "z", "bare_metal")
    m.block(-6, 3, 36, 6, 9, 42, "umbra_black", 1.5)
    m.block(-4.5, 2.5, 37, 4.5, 4, 41, "red_dark", 0.5)
    for x in (-12, 9):
        m.block(x, -7, 14, x + 3, 7, 19, "gunmetal2", 0.7)
        m.box(x + 0.5, -6, 19, x + 2.5, 5, 19.5, "umbra_black")
        m.dot(x + 1.5, -5.5, 19.5, "lamp_red", 0.8)
        m.bar((x + 1.5, 2, 15), (x * 0.75, 4, 11), 1, "opt_iron")
    m.bar((10.5, -3, 19), (10.5, -4, 23), 0.5, "bare_metal")   # the stick
    m.dot(10.5, -4, 23.4, "soot", 1.1)
    for s in (-1, 1):
        tube(m, [(s * 4, 2, 34), (s * 5, 1.8, 28), (s * 6, 1, 22), (s * 8, -4, 14.5), (s * 9, -8.5, 11), (s * 8.5, -8.8, 6)], "ochre2", 0.75)
        m.box(s * 8.5 - 1, -9.5, 4.5, s * 8.5 + 1, -8.5, 6.5, "bare_metal")
    m.box(-9.5, 4.5, 28, 9.5, 9.5, 30, "opt_iron")
    m.box(-9.5, 4, 28.5, -7, 9.5, 29.5, "bare_metal")
    m.box(7, 4, 28.5, 9.5, 9.5, 29.5, "bare_metal")
    return done(m, 66, 0.14, 0.0, soft=False)


def sorted_():
    """Shelves of small parts in ammunition boxes, each with a tag."""
    rnd, rd = random.Random(70), random.Random(7)
    m = Model(72, 20, 46)
    for x in (-35, -1, 33):
        for y in (-7, 6.5):
            m.box(x, y, 0, x + 2, y + 1.5, 44, "opt_iron2")
            for z in np.arange(1.5, 43, 2):                    # punched uprights
                m.box(x + 0.75, y - 0.01, z, x + 1.25, y + 0.5, z + 0.5, "dark")
        for z in (2, 16, 30, 43):
            m.box(x, -6, z, x + 2, 7, z + 1, "opt_iron2")
    m.bar((-34, 7.5, 4), (0, 7.5, 42), 0.5, "opt_iron")
    m.bar((34, 7.5, 4), (0, 7.5, 42), 0.5, "opt_iron")
    for z in (3, 17, 31):
        m.box(-35, -7, z, 35, 8, z + 1, "gunmetal2")
        m.box(-35, -7.5, z, 35, -7, z + 1.5, "opt_iron")
        x = -32
        while x < 30:
            w = rnd.randint(6, 11)
            if not (-3 < x + w and x < 2):
                h = rnd.randint(5, 10)
                c = rnd.choice(["olive2", "rust_streak", "soot", "gunmetal", "red_dark"])
                f = rnd.choice(["bare_metal", "copper", "gunmetal2", "brass", "soot"])
                b, t = x + w - 0.5, z + 1 + h
                m.box(x, -6, z + 1, b, 6, t, c)
                m.box(x, -6.5, t - 1, b, 6, t - 0.5, "opt_iron")
                m.box(x + 0.5, -5.5, t - 1, b - 0.5, 5.5, t, 0)
                for q in range(int(w * 5)):                    # what is in it: rods, rings, bolts
                    px, py = rd.uniform(x + 1, b - 1), rd.uniform(-5, 5)
                    if f in ("copper", "gunmetal2"):
                        m.bar((px, py, t - 1), (min(b - 1, px + 2), py + rd.uniform(-1, 1), t - 0.6), 0.45, f)
                    else:
                        m.dot(px, py, t - 0.9, f, rd.uniform(0.5, 0.9))
                m.box(x + 0.75, -6.5, z + 2, x + 4.25, -6, z + 5, "ivory2")          # the tag
                letters(m, x + 1, -6.5, z + 2.25, rd.choice(("M6", "M8", "K2", "R4", "T9", "O3")), "dark")
                if w > 6:
                    m.box(b - 2, -7, z + 3, b - 0.5, -6, z + 3.5, "bare_metal")
            x += w + 1
    return done(m, 70, 0.16, 0.0, soft=False)


def mooring():
    """A company's outer mooring with four clamps shut on whatever is in it
    (top view, model scale; the ship lies along x and is drawn over it)."""
    m = Model(150, 118, 30)
    m.box(-70, 44, 6, 70, 54, 16, "steel2")
    m.box(-70, 43.5, 15, 70, 54.5, 16, "steel")
    m.box(-70, 47, 16, 70, 51, 17.5, "ivory2")
    m.box(-70, 48.75, 17, 70, 49.25, 17.5, "corv_navy")
    for x in range(-70, 71, 10):
        m.box(x - 0.25, 47, 17, x + 0.25, 51, 17.5, "steel2")
    for x in range(-66, 66, 12):
        m.box(x, 43, 8, x + 2, 44, 14, "gunmetal")
        m.block(x + 5, 51, 16, x + 8.5, 53.5, 17, "gunmetal", 0.5)
        if x % 24:
            m.box(x + 5.5, 51.5, 17, x + 8, 53, 18, "lamp_amber")
        for y in (45, 46.3):
            m.dot(x + 3, y, 16, "gunmetal", 0.6)
    for x in (-46, 40):                                        # arms out to the clamps
        for s in (-1, 1):
            a, b = (-44, -26) if s < 0 else (26, 44)
            m.box(x, a, 4, x + 7, b, 9, "steel2")
            for q in (x, x + 6):
                m.box(q, a, 9, q + 1, b, 10, "steel")
            for q in np.arange(a + 1, b - 3, 4):               # lattice over it
                m.bar((x + 1, q, 9), (x + 6, q + 4, 9), 0.5, "gunmetal")
            y = s * 24
            m.block(x - 4, y - 5, 3, x + 11, y + 5, 13, "hazard_k", 1.5)
            n = m._near((x - 4, y - 5, 12), (x + 11, y + 5, 13))
            cut, X, Y, _Z = n
            m._set(cut, np.mod(X + Y, 5) < 2.5, "hazard", only_solid=True)
            m.block(x - 2, s * 21 - 3, 13, x + 9, s * 21 + 3, 16.5, "red2", 1)
            m.box(x - 1, s * 21 - 2, 16.5, x + 8, s * 21 + 2, 17, "red_dark")
            for q in (x + 0.5, x + 6.5):
                m.dot(q, s * 21, 17, "bare_metal", 0.9)
        m.box(x + 1, -44, 2, x + 6, 44, 5, "gunmetal")
        m.box(x + 3, -44, 4.5, x + 4, 44, 5.5, "steel2")
    m.box(-70, -48, 2, 70, -43, 6, "gunmetal")
    m.box(-70, -46.5, 6, 70, -44.5, 6.5, "steel2")
    for x in range(-66, 70, 11):
        m.dot(x, -47.2, 6, "steel", 0.7)
    for y in (-9, 5):                                          # the cradle it rests in
        m.box(-46, y, 1, 47, y + 4, 4, "steel2")
        m.box(-44, y + 0.75, 4, 45, y + 3.25, 5, "hazard_k")
        for x in range(-42, 44, 6):
            m.box(x, y + 0.75, 4.5, x + 3, y + 3.25, 5, "hazard")
    for x in range(-30, 40, 15):
        m.box(x, -14, 0, x + 4, 14, 2, "gunmetal")
        m.box(x + 1.5, -14, 2, x + 2.5, 14, 2.5, "steel2")
    for x in (-46, 40):                                        # jaws in from the clamps
        for s in (-1, 1):
            m.box(x + 1, min(s * 21, s * 12), 8, x + 6, max(s * 21, s * 12), 11.5, "bare_metal")
            m.box(x + 2.5, min(s * 20, s * 13), 11.5, x + 4.5, max(s * 20, s * 13), 12, "steel2")
            m.block(x - 1, min(s * 13, s * 10), 6, x + 8, max(s * 13, s * 10), 15, "gunmetal", 0.7)
            for q in np.arange(x - 0.5, x + 8, 1.5):           # teeth
                m.box(q, s * 10 - 0.5, 7, q + 0.75, s * 10 + 0.5, 14, "steel2")
    tube(m, [(20, 44, 10), (19, 36, 8.6), (16, 30, 8), (12, 23, 7), (8, 18, 6), (6, 8, 5)], "red_dark", 0.9, "gunmetal")
    tube(m, [(-14, 44, 10), (-11, 37, 7), (-10, 32, 6), (-13, 26, 6), (-16, 20, 6), (-12, 8, 5)], "copper", 0.9, "gunmetal")
    m.block(52, 40, 16, 70, 58, 26, "ivory2", 1.5)             # the warden's box
    m.block(53, 41, 26, 69, 57, 26.5, "white2", 1.5)
    m.box(53.5, 39, 18.5, 68.5, 40.5, 23.5, "gunmetal")
    m.box(54, 38.5, 19, 68, 40.5, 23, "window")
    for x in (58.4, 63):
        m.box(x, 38, 19, x + 0.6, 40, 23, "gunmetal")
    m.block(55, 43, 26, 60, 47, 27.5, "gunmetal", 0.7)
    for y in (43.7, 44.9, 46.1):
        m.box(55.5, y, 27.5, 59.5, y + 0.6, 28, "steel2")
    m.cylinder((61, 49, 26), 0.6, 2.5, "z", "gunmetal")
    m.dot(61, 49, 28.8, "lamp_red", 1.2)
    crate(m, -64, 41, 16, 12, 10, 7, "corv_navy", "steel2")
    return done(m, 92, 0.0, 0.0, soft=False)


PIECES = {"wreck_0": lambda: wreck(0, "corv_navy", "corv_navy2", "ochre2", 0.36, 1),
          "wreck_1": lambda: wreck(1, "ter_rego2", "grime", "teal2", 0.56, 2),
          "wreck_2": lambda: wreck(2, "olive2", "gunmetal2", "grime", 0.78, 3),
          "bells": bells, "plates_0": lambda: plates(0), "plates_1": lambda: plates(1),
          "bay_0": lambda: bay(0), "bay_1": lambda: bay(1), "bay_2": lambda: bay(2), "bay_3": lambda: bay(3),
          "torch": torch, "hook": hook, "trophy": trophy, "cutler_table": cutler_table, "cutler_chair": cutler_chair, "sorted": sorted_, "mooring": mooring}


def main():
    L.save(PIECES, lambda n: "vx_den_mooring" if n == "mooring" else "vx_ld_" + n, sys.argv[1:])


if __name__ == "__main__":
    main()
