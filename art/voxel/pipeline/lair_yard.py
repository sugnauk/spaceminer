"""Galaxy at Large: aboard Splitrock (stations/lair_deck.gd), the Shears'
breaking yard: stolen ships half cut up, what comes off them, the paint bays
and Greta Cutler's table. Also the mooring a job steals a ship from
(careers/side_jobs.gd). Same grid and same dirt as lair_decks.py.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lair_yard.py [piece ...] [--fast]

Out: vx_ld_<piece>, vx_den_mooring.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from lair_decks import chain  # noqa: E402
from mother_decks import crate, done, line3, tube  # noqa: E402

M = V.M
PAINT = [("red_dark", "red2"), ("gunmetal2", "teal2"), ("ochre2", "opt_yellow2"), ("umbra_black", "umbra_violet")]


def _half(t, bow=0.34, stern=0.14):
    """How wide a hull is along its length, 0 at the stern, 1 at the nose."""
    t = np.clip(t, 0, 1)
    a = np.clip(1 - np.clip((t - (1 - bow)) / bow, 0, 1) ** 2, 0, 1) ** 0.6
    b = 0.78 + 0.22 * np.clip(t / stern, 0, 1)
    return a * b


def wreck(k, skin, dark, stripe, gone, seed):
    """A stolen ship nose to the west, its stern half cut down to the ribs."""
    rnd = random.Random(seed)
    rng = np.random.default_rng(seed)
    L, W, H = 176, 82 - 4 * k, 40
    m = V.Model(L + 14, W + 20, H + 12)
    x, y, z = m._grid()
    t = 0.5 - x / L                                            # 1 at the nose (west)
    w = _half(t) * W / 2
    e = np.abs(y) / np.maximum(w, 0.1)
    top = 9 + (H - 9) * np.sqrt(np.clip(1.04 - np.minimum(e, 1.02) ** 2.4, 0.02, 1)) * (0.62 + 0.38 * np.clip((1 - t) * 3.2, 0, 1))
    body = (t > 0) & (t < 1) & (e < 1) & (z >= 5) & (z < top)
    inner = (t > 0) & (t < 0.97) & (e < 0.88) & (z >= 8) & (z < top - 3)
    shape = m.g.shape
    body, inner, tt, ee, tp = (np.broadcast_to(q, shape) for q in (body, inner, t, e, top))
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    # where the torches have got to: a ragged line, further on along the top
    edge = gone + 0.03 * np.sin(yy * 0.35 + seed) + 0.05 * (zz / H) + 0.018 * np.floor(np.mod(yy * 0.21, 3))
    whole = body & (tt > edge)
    m.fill(whole, skin)
    m.fill(whole & (zz < 14), dark)
    m.fill(whole & (ee > 0.52) & (ee < 0.66) & (zz > 20), stripe)
    seam = (np.mod(np.floor(xx), 13) < 1) | ((np.mod(np.floor(np.abs(yy)), 11) < 1) & (tt < 0.8))
    m.fill(whole & seam & (zz > tp - 2), dark)
    for q in range(26):                                        # plates lifted, plates that don't match
        px, py = rnd.uniform(-L * 0.42, L * 0.5 - gone * L), rnd.uniform(-W * 0.4, W * 0.4)
        s, u = rnd.randint(4, 9), rnd.randint(4, 8)
        sel = whole & (np.abs(xx - px) < s) & (np.abs(yy - py) < u) & (zz > tp - 2)
        m.fill(sel, rnd.choice(["grime", "opt_iron2", dark, "rust_streak", "soot"]))
    m.fill(whole & (tt > 0.79) & (tt < 0.89) & (ee < 0.42) & (zz > tp - 3), "umbra_black")
    m.fill(whole & (tt > 0.80) & (tt < 0.812) & (ee < 0.3) & (zz > tp - 2), "steel")
    m.fill(whole & (tt > 0.835) & (tt < 0.845) & (zz > tp - 3) & (ee < 0.44), dark)
    m.g[inner & (tt < edge + 0.22)] = 0                        # hollow behind the cut
    m.g[inner & (tt < edge + 0.22) & (zz < 10)] = M["soot"]
    # decks and bulkheads you can see into
    for zf in (19, 29):
        m.fill(inner & (tt > edge) & (tt < edge + 0.2) & (np.floor(zz) == zf), "opt_iron2")
    for q in (0.09, 0.18):
        m.fill(inner & (np.abs(tt - edge - q) < 0.006), "gunmetal2")
    # the ribs of what is gone, cut lower the further back you look
    left = np.clip((tt - 0.02) / max(gone, 0.05), 0, 1)
    rib = body & (tt <= edge) & (np.mod(np.floor(xx), 12) < 3) & (ee > 0.66) & (zz < 11 + (tp - 9) * (0.4 + 0.6 * left))
    m.fill(rib, "bare_metal")
    m.fill(body & (tt <= edge) & (np.mod(np.floor(xx), 12) < 3) & (zz < 12), "opt_iron")
    arch = body & (tt <= edge) & (np.mod(np.floor(xx), 24) < 3) & (zz > tp - 4) & (left > 0.45)
    m.fill(arch, "opt_iron")
    m.fill(body & (tt <= edge) & (ee < 0.13) & (zz < 14), "gunmetal")                   # the keel
    for o in (-0.5, 0.5):
        m.fill(body & (tt <= edge) & (np.abs(yy - o * W * 0.62) < 1.6) & (zz < 9), "opt_iron")
    m.fill(body & (tt <= edge) & (zz < 6) & (np.mod(np.floor(xx), 6) < 1), "soot")
    # the cut itself, still hot in places
    lip = whole & (tt < edge + 0.012) & ~inner
    m.fill(lip, "bare_metal")
    hot = lip & (rng.random(shape) < 0.5) & (zz > 14)
    m.fill(hot, "ember")
    # pipes and cables hanging out of it
    for q in range(15):
        a = L * (0.5 - gone) - rnd.uniform(0, 8)
        yy0, zz0 = rnd.uniform(-W * 0.3, W * 0.3), rnd.uniform(14, 28)
        tube(m, [(a - 12, yy0, zz0), (a + rnd.uniform(2, 9), yy0, zz0 - 1), (a + rnd.uniform(9, 16), yy0 + rnd.uniform(-3, 3), max(4, zz0 - rnd.uniform(9, 22)))], rnd.choice(["copper", "soot", "red_dark", "gunmetal"]), r=rnd.choice([0.7, 1.0, 1.3]))
    # keel blocks under it and what has dropped
    for q in range(6):
        bx = -L * 0.38 + q * L * 0.15
        m.box(bx, -W * 0.22, 0, bx + 7, W * 0.22, 5, "bark2", only_empty=True)
    for q in range(20):
        px, py = rnd.uniform(L * (0.45 - gone), L * 0.52), rnd.uniform(-W * 0.55, W * 0.55)
        m.box(px, py, 0, px + rnd.randint(2, 9), py + rnd.randint(2, 5), rnd.randint(1, 3), rnd.choice([skin, "opt_iron", "bare_metal", "rust_streak"]), only_empty=True)
    # chalk marks: where the next cut goes
    m.fill(whole & (np.abs(tt - edge - 0.13) < 0.005) & (zz > tp - 2) & (np.mod(np.floor(yy), 6) < 4), "ivory2")
    return done(m, seed, dapple=0.22)


def bells():
    """Engine bells stood on their ends, sorted by size."""
    m = V.Model(96, 40, 32)
    X, Y = K.xy(m)
    m.box(-46, -14, 0, 46, 16, 2, "soot")
    for i, (x, r, h) in enumerate(((-34, 11, 24), (-10, 10, 21), (12, 8.5, 18), (30, 7, 15), (43, 5, 11))):
        d = np.hypot(X - x, Y - 1)
        for z in range(2, h):
            q = r * (0.62 + 0.38 * ((z - 2) / (h - 2)) ** 1.6)
            sel = (d < q) & (d > q - 2.4) if z > 5 else d < q
            m.g[sel, z] = M["rust_streak" if (z // 5) % 2 else "gunmetal2"]
        m.g[(d < r) & (d > r - 2.6), h - 1] = M["bare_metal"]
        m.g[d < r * 0.5, 6] = M["ember" if i == 1 else "heat_blue"]
        for w in range(6):
            a = w * math.tau / 6
            tube(m, [(x + (r + 0.5) * math.cos(a), 1 + (r + 0.5) * math.sin(a), h - 3), (x + (r - 2) * math.cos(a), 1 + (r - 2) * math.sin(a), 4)], "copper", r=0.7)
    m.box(-46, -16, 0, -30, -14, 6, "ivory2")                  # the price, chalked on a plate
    for q in range(-44, -32, 3):
        m.box(q, -17, 2, q + 1, -16, 5, "dark")
    return done(m, 11, dapple=0.24)


def plates(v):
    """Hull panels racked on edge like records, every maker's colours."""
    rnd = random.Random(30 + v)
    m = V.Model(92, 34, 44)
    for x in (-44, 41):
        m.box(x, -12, 0, x + 3, 13, 3, "soot")
        m.box(x, 9, 0, x + 3, 13, 36, "opt_iron2")
    m.box(-44, 10, 30, 44, 12, 33, "opt_iron")
    cols = ["corv_navy2", "ter_rego2", "olive2", "war_red2", "ochre2", "gunmetal", "umbra_black", "grime", "teal2"]
    x = -40
    while x < 36:
        c, h, d = rnd.choice(cols), rnd.randint(20, 36), rnd.randint(9, 13)
        for z in range(2, h):
            lean = int((z / h) * 5)
            bite = 4 if (z > h - 6 and rnd.random() < 0.4) else 0
            m.box(x + lean, -d + bite, z, x + lean + 3, 9, z + 1, c)
        m.box(x + 5, -d + 1, h - 1, x + 8, 8, h, "bare_metal")
        if rnd.random() < 0.5:                                 # half a number, still on it
            for q in range(3):
                m.box(x + 2, -d - 0.5 + q, 12 + q * 4, x + 4, -d + 1 + q, 14 + q * 4, "ivory2")
        x += rnd.randint(5, 8)
    return done(m, 31 + v, dapple=0.22)


def bay(v):
    """A paint bay: a tin box open to the front, a hull inside with one side done."""
    wet, bright = PAINT[v]
    rnd = random.Random(50 + v)
    m = V.Model(104, 76, 50)
    m.box(-50, -34, 0, 50, 36, 1, "soot")
    m.box(-50, 32, 0, 50, 36, 44, "gunmetal2")                 # back and sides
    for s in (-1, 1):
        a, b = (-50, -46) if s < 0 else (46, 50)
        m.box(a, -10, 0, b, 36, 40, "gunmetal2")
        m.box(a, -34, 0, b, -10, 16, "opt_iron2")
    for x in range(-46, 46, 6):
        m.box(x, 31, 2, x + 1, 32, 44, "opt_iron2")
    for q in range(150):                                       # years of other colours on the walls
        x, z, s = rnd.randint(-45, 44), rnd.randint(4, 38), rnd.randint(1, 5)
        m.box(x, 31, z, x + s, 32, z + rnd.randint(1, 4), rnd.choice([bright, wet, wet, "grime", "soot"]), only_solid=False)
    X, Y = K.xy(m)
    for q in range(26):                                        # and on the floor
        x, y, r = rnd.uniform(-42, 42), rnd.uniform(-32, 28), rnd.uniform(2, 8)
        m.g[(np.hypot(X - x, (Y - y) * 1.4) < r) & (np.abs(X) < 46), 0] = M[rnd.choice([wet, bright, wet])]
    x, y, z = m._grid()                                        # the ship
    t = 0.5 + x / 74.0
    w = _half(t, 0.42) * 17
    e = np.abs(y + 1) / np.maximum(w, 0.1)
    top = 8 + 15 * np.sqrt(np.clip(1.04 - np.minimum(e, 1.02) ** 2, 0.02, 1)) * (0.7 + 0.3 * np.clip((1 - t) * 3, 0, 1))
    b = np.broadcast_to((t > 0) & (t < 1) & (e < 1) & (z >= 7) & (z < top), m.g.shape)
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    m.fill(b, "grime")
    m.fill(b & (xx < 8 + 4 * np.sin(yy * 0.6)), bright)
    m.fill(b & (np.mod(np.floor(xx), 12) < 1), "soot")
    m.fill(b & np.broadcast_to((t > 0.74) & (t < 0.86) & (e < 0.5), m.g.shape) & (zz > 16), "ivory2")      # masked with paper
    for s in (-1, 1):
        m.box(-24, s * 19 - 6, 9, 4, s * 19 + 6, 12, bright)
        m.box(-27, s * 24 - 2, 8, -8, s * 24 + 2, 14, "gunmetal")
    for x0 in (-22, 16):                                       # trestles
        m.box(x0, -10, 1, x0 + 3, 9, 7, "opt_iron")
    for x0 in (30, 36, 42):                                    # tins
        KI.disc_slab(m, x0, -24, 2.8, 1, 6 + x0 % 3, rnd.choice([wet, bright, "grime"]))
    tube(m, [(38, -20, 4), (30, -16, 2), (18, -20, 2), (10, -14, 10)], "red_dark", r=0.8)
    m.box(8, -16, 9, 12, -13, 13, "bare_metal")
    m.box(-46, 28, 40, 46, 32, 43, "opt_iron")                 # one tube light
    m.box(-30, 27, 41, 30, 28, 42, "lamp_red" if v == 0 else "lamp_red_dim")
    return done(m, 51 + v, dapple=0.18)


def torch():
    """A cutting arm on a rail truck, bowed over its work, the tip lit."""
    m = V.Model(56, 40, 62)
    m.box(-12, -12, 0, 12, 12, 5, "soot")
    m.box(-14, -10, 3, 14, 10, 9, "opt_iron2")
    for x in (-11, 8):
        for y in (-13, 11):
            m.box(x, y, 0, x + 4, y + 2, 4, "bare_metal")
    KI.disc_slab(m, 0, 0, 8, 9, 14, "rust_streak")
    KI.disc_slab(m, 0, 0, 5, 14, 17, "gunmetal2")
    tube(m, [(0, 0, 15), (-9, 0, 40)], "ochre2", r=2.8)
    tube(m, [(-9, 0, 40), (12, 0, 55)], "ochre2", r=2.3)
    tube(m, [(12, 0, 55), (22, 0, 38)], "opt_iron", r=1.7)
    for p in ((-9, 0, 40), (12, 0, 55)):
        m.ellipsoid(p, (4, 4, 4), "soot")
    m.box(20, -2, 32, 25, 2, 40, "gunmetal2")
    m.box(21.5, -1, 28, 23.5, 1, 32, "ember")
    tube(m, [(-6, 6, 12), (-16, 4, 34), (-6, 3, 47), (8, 3, 57)], "red_dark", r=0.8)
    m.cylinder((-4, 7, 9), 3, 14, "z", "red2")                 # gas
    m.cylinder((4, 7, 9), 3, 14, "z", "gunmetal")
    return done(m, 60, dapple=0.2)


def hook():
    """An engine block turning slowly on a chain, a hand's width off the floor."""
    m = V.Model(48, 40, 88)
    chain(m, (0, 2, 88), (0, 2, 44), 1.4)
    m.box(-4, -1, 40, 4, 5, 45, "ochre2")
    for x in (-13, 13):
        chain(m, (x * 0.3, 2, 40), (x, 2, 30), 0.9)
    m.box(-17, -9, 9, 17, 11, 29, "gunmetal2")
    for x in range(-16, 17, 4):
        m.box(x, -11, 11, x + 2, -9, 27, "rust_streak")
        m.box(x, -9, 29, x + 2, 11, 31, "opt_iron")
    m.cylinder((17, 1, 19), 7, 6, "x", "soot")
    m.cylinder((-23, 1, 19), 5, 6, "x", "copper")
    for q in range(6):
        tube(m, [(-12 + q * 5, -10, 12), (-14 + q * 5, -11, 7), (-13 + q * 5, -10, 3 + q % 3)], ["copper", "red_dark", "soot"][q % 3], r=0.7)
    KI.disc_slab(m, 0, 0, 9, 0, 1, "ter_scorch")               # what it has dripped
    return done(m, 62, dapple=0.24)


def trophy():
    """Three ships' noses on a wall, mounted the way other people mount stags."""
    m = V.Model(108, 40, 60)
    m.box(-52, 12, 4, 52, 16, 58, "soot")
    m.box(-52, 11, 54, 52, 12, 57, "opt_iron")
    for i, (cx, skin, trim) in enumerate(((-34, "corv_navy2", "ochre2"), (0, "war_red2", "soot"), (34, "ter_rego2", "olive2"))):
        m.box(cx - 14, 10, 14, cx + 14, 12, 50, "bark2")
        for y in range(-17, 10):
            k = _half(np.array([(9 - y) / 28.0]), 0.8, 0.01)[0]
            r = 12 * k
            m.box(cx - r, y, 32 - r * 0.72, cx + r, y + 1, 32 + r * 0.72, skin)
            m.box(cx - r * 0.72, y, 32 - r, cx + r * 0.72, y + 1, 32 + r, skin)
            if y % 7 == 0:
                m.box(cx - r, y, 32 - r * 0.72, cx + r, y + 1, 32 + r * 0.72, trim, only_solid=True)
        m.box(cx - 6, -4, 38, cx + 6, 0, 43, "window_dim")
        m.box(cx - 8, 9, 9, cx + 8, 10, 13, "brass")
        for q in range(-6, 6, 2):
            K.vox(m, cx + q, 8.5, 11, "dark")
        if i == 1:
            m.box(cx - 5, -5, 39, cx - 2, -3, 42, "lamp_red")
    return done(m, 64, dapple=0.2)


def cutler_table():
    """A wing laid across two engine blocks: plans, calipers, a ship in slices."""
    m = V.Model(84, 36, 30)
    for x in (-28, 18):
        m.box(x, -9, 0, x + 11, 9, 12, "gunmetal2")
        for q in range(-8, 9, 4):
            m.box(x - 1, q, 2, x + 12, q + 2, 10, "rust_streak")
    x, y, z = m._grid()
    wing = np.broadcast_to((np.abs(y) < 14 - np.abs(x) * 0.10) & (np.abs(x) < 40) & (z >= 12) & (z < 16), m.g.shape)
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    m.fill(wing, "grime")
    m.fill(wing & (np.mod(np.floor(xx), 14) < 1) & (zz > 14), "soot")
    m.fill(wing & (xx > 22) & (xx < 34) & (zz > 14), "war_red2")
    m.box(-10, -8, 16, 10, 7, 17, "corv_navy")                 # the plans
    for q in range(-8, 8, 3):
        m.box(q, -5, 17, q + 1, 5 - (q % 4), 17.6, "ivory2")
    for i in range(5):                                         # a model ship, cut like bread
        cx, r = -36 + i * 5, [3, 5, 6, 5, 2.4][i]
        m.box(cx, -r * 0.8, 16, cx + 3, r * 0.8, 16 + r * 1.3, "ivory2")
        m.box(cx + 2.6, -r * 0.6, 17, cx + 3.4, r * 0.6, 16 + r, "red2")
    line3(m, (22, -8, 16.5), (34, -3, 16.5), "bare_metal", r=0.9)      # the shears
    line3(m, (22, -3, 16.5), (34, -8, 16.5), "bare_metal", r=0.9)
    KI.disc_slab(m, 20, -9, 2.4, 16, 18, "red_dark", r0=1)
    KI.disc_slab(m, 20, -2, 2.4, 16, 18, "red_dark", r0=1)
    m.box(26, 3, 16, 33, 9, 20, "opt_iron")                    # money, in a parts tray
    for q in range(3):
        m.box(27 + q * 2, 4, 20, 28.5 + q * 2, 8, 21 + q % 2, "corv_gold2")
    tube(m, [(12, 9, 16), (12, 10, 27), (7, 4, 28)], "opt_iron", r=0.8)
    m.box(4, 1, 26, 9, 6, 28, "soot")
    m.box(5, 2, 25, 8, 5, 26, "lamp_white")
    return done(m, 65, dapple=0.2)


def cutler_chair():
    """A pilot's seat, still with the ship's straps on it."""
    m = V.Model(30, 26, 44)
    KI.disc_slab(m, 0, 0, 9, 0, 2, "soot")
    m.cylinder((0, 0, 2), 3, 7, "z", "bare_metal")
    m.box(-9, -8, 9, 9, 7, 14, "umbra_black")
    m.box(-9, 4, 12, 9, 9, 36, "umbra_black")
    m.box(-7, 3, 14, 7, 4, 33, "red_dark")
    m.box(-6, 3, 35, 6, 9, 42, "umbra_black")
    for x in (-12, 9):
        m.box(x, -7, 13, x + 3, 7, 19, "gunmetal2")
        K.vox(m, x + 1, -6, 19, "lamp_red")
    for s in (-1, 1):
        tube(m, [(s * 5, 2, 34), (s * 6, 1, 22), (s * 8, -4, 15)], "ochre2", r=0.8)
    m.box(-9, 5, 28, 9, 9.5, 30, "bare_metal")
    return done(m, 66, dapple=0.16)


def sorted_():
    """Shelves of small parts in ammunition boxes, each with a tag."""
    rnd = random.Random(70)
    m = V.Model(72, 20, 46)
    for x in (-35, -1, 33):
        m.box(x, -7, 0, x + 2, 8, 44, "opt_iron2")
    for z in (3, 17, 31):
        m.box(-35, -7, z, 35, 8, z + 1, "gunmetal2")
        x = -32
        while x < 30:
            w = rnd.randint(6, 11)
            if not (-3 < x + w and x < 2):
                h = rnd.randint(5, 10)
                m.box(x, -6, z + 1, x + w, 6, z + 1 + h, rnd.choice(["olive2", "rust_streak", "soot", "gunmetal", "red_dark"]))
                m.box(x + 1, -7, z + 2, x + 4, -6, z + 5, "ivory2")
                m.box(x + 1, -5, z + h, x + w - 1, 5, z + 1 + h, rnd.choice(["bare_metal", "copper", "gunmetal2", "brass", "soot"]))
            x += w + 1
    return done(m, 70, dapple=0.24)


def mooring():
    """A company's outer mooring with four clamps shut on whatever is in it
    (top view, model scale; the ship lies along x and is drawn over it)."""
    m = V.Model(150, 118, 30)
    m.box(-70, 44, 6, 70, 54, 16, "steel2")
    m.box(-70, 47, 16, 70, 51, 18, "ivory2")
    for x in range(-66, 66, 12):
        m.box(x, 43, 8, x + 2, 44, 14, "gunmetal")
        m.box(x + 5, 51, 16, x + 8, 53, 18, "lamp_amber" if x % 24 else "gunmetal")
    for x in (-46, 40):                                        # arms out to the clamps
        for s in (-1, 1):
            m.box(x, -44 if s < 0 else 26, 4, x + 7, -26 if s < 0 else 44, 10, "steel2")
            m.box(x - 4, s * 24 - 5, 3, x + 11, s * 24 + 5, 13, "hazard_k")
            m.box(x - 2, s * 21 - 3, 13, x + 9, s * 21 + 3, 17, "red2")
        m.box(x + 1, -44, 2, x + 6, 44, 5, "gunmetal")
    m.box(-70, -48, 2, 70, -43, 6, "gunmetal")
    for y in (-9, 5):                                          # the cradle it rests in
        m.box(-46, y, 1, 47, y + 4, 4, "steel2")
        m.box(-44, y + 1, 4, 45, y + 3, 5, "hazard_k")
    for x in range(-30, 40, 15):
        m.box(x, -14, 0, x + 4, 14, 2, "gunmetal")
    for x in (-46, 40):                                        # jaws in from the clamps
        for s in (-1, 1):
            m.box(x + 1, min(s * 21, s * 12), 8, x + 6, max(s * 21, s * 12), 12, "bare_metal")
            m.box(x - 1, min(s * 13, s * 10), 6, x + 8, max(s * 13, s * 10), 15, "gunmetal")
    tube(m, [(20, 44, 10), (16, 30, 8), (8, 18, 6), (6, 8, 5)], "red_dark", r=1.0)
    tube(m, [(-14, 44, 10), (-10, 32, 6), (-16, 20, 6), (-12, 8, 5)], "copper", r=1.0)
    m.box(52, 40, 16, 70, 58, 26, "ivory2")                    # the warden's box
    m.box(54, 39, 19, 68, 40, 23, "window")
    m.box(60, 48, 26, 62, 50, 30, "lamp_red")
    crate(m, -64, 41, 16, 12, 10, 7, "corv_navy", "steel2")
    return done(m, 92, dapple=0.16)


PIECES = {"wreck_0": lambda: wreck(0, "corv_navy", "corv_navy2", "ochre2", 0.36, 1),
          "wreck_1": lambda: wreck(1, "ter_rego2", "grime", "teal2", 0.56, 2),
          "wreck_2": lambda: wreck(2, "olive2", "gunmetal2", "grime", 0.78, 3),
          "bells": bells, "plates_0": lambda: plates(0), "plates_1": lambda: plates(1),
          "bay_0": lambda: bay(0), "bay_1": lambda: bay(1), "bay_2": lambda: bay(2), "bay_3": lambda: bay(3),
          "torch": torch, "hook": hook, "trophy": trophy, "cutler_table": cutler_table, "cutler_chair": cutler_chair, "sorted": sorted_, "mooring": mooring}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n, fn in PIECES.items():
        if want and n not in want:
            continue
        m = fn()
        man = m.export("vx_den_mooring" if n == "mooring" else "vx_ld_" + n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
