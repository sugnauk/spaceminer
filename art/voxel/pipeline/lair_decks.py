"""Galaxy at Large: aboard the criminal bases (stations/lair_deck.gd), and the
guns on them outside (galaxy/dens.gd). Black iron, rust and soot, lit by what
is cooking.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lair_decks.py [piece ...] [--fast]

Out: vx_ld_<piece>, vx_den_gun, vx_den_lab, and the hall kit in soot (<model>_den). Same grid as interior.py: a floor tile is
16 x 16 voxels, x = east, +y = NORTH, z = up; the camera sees tops and SOUTH faces.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import interior as I  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_station as K  # noqa: E402
import ship_interior as SI  # noqa: E402
import station_hall as H  # noqa: E402
import voxlib as V  # noqa: E402
import walls as W  # noqa: E402
from mother_decks import crate, done, line3, tube  # noqa: E402

M = V.M
IRON = ["opt_iron2", "gunmetal2", "soot", "rust_streak", "opt_iron2"]


def chain(m, a, b, r=0.9):
    """Links from a to b: thick, thin, thick."""
    a, b = np.array(a, float), np.array(b, float)
    n = max(2, int(np.linalg.norm(b - a) / 4.0))
    for k in range(n):
        p, q = a + (b - a) * k / n, a + (b - a) * (k + 0.72) / n
        line3(m, tuple(p), tuple(q), "opt_iron" if k % 2 else "bare_metal", r=r if k % 2 else r * 0.55)


def bottle(m, x, y, z, mat, tall=4):
    m.box(x, y, z, x + 2, y + 2, z + tall, mat)
    K.vox(m, x + 0.5, y + 0.5, z + tall, "grime")


# ================================================================= the vats


def vat():
    """The big one: a ship's fuel bowl sunk in the deck, brimming."""
    m = V.Model(132, 132, 12)
    X, Y = K.xy(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.g[r < 63, 0:3] = M["soot"]
    m.g[(r < 63) & (r > 54), 0:7] = M["opt_iron2"]
    m.g[(r < 60) & (r > 55), 7:9] = M["rust_streak"]
    seg = np.mod(a * 24 / math.tau, 1) < 0.10
    m.g[(r < 63) & (r > 54) & seg, 0:9] = M["gunmetal2"]
    m.g[(r < 62) & (r > 60) & (np.mod(a * 48 / math.tau, 1) < 0.4), 7] = M["bare_metal"]
    m.g[r < 54, 3:4] = M["liq_acid"]
    m.g[(r < 54) & (r > 51.5), 4] = M["st_moss2"]              # the scum line
    rnd = random.Random(8)
    for _ in range(26):                                        # skin and lumps on the brew
        q, w = rnd.uniform(0, 48), rnd.uniform(0, math.tau)
        x, y, s = q * math.cos(w), q * math.sin(w), rnd.uniform(1.4, 4.5)
        m.g[np.hypot(X - x, (Y - y) * 1.3) < s, 4] = M[rnd.choice(["st_moss2", "st_moss", "hb_sap"])]
    for k in range(8):                                         # drip trays and valves
        w = k * math.tau / 8 + 0.2
        x, y = 58 * math.cos(w), 58 * math.sin(w)
        m.box(x - 3, y - 3, 7, x + 3, y + 3, 10, "gunmetal2")
        m.box(x - 1, y - 1, 10, x + 1, y + 1, 12, "red_dark" if k % 2 else "ochre2")
    return done(m, 3, dapple=0.24)


def pot(v):
    """A cook's cauldron on burners, tall enough to need steps."""
    m = V.Model(50, 46, 42)
    X, Y = K.xy(m)
    h = 24 if v == 0 else 30
    skin = "opt_iron2" if v == 0 else "rust_streak"
    for k in range(6):
        w = k * math.tau / 6
        m.box(15 * math.cos(w) - 2, 13 * math.sin(w) - 2, 0, 15 * math.cos(w) + 2, 13 * math.sin(w) + 2, 6, "soot")
    KI.disc_slab(m, 0, 0, 9, 1, 3, "green_glow_dim")
    m.cylinder((0, 0, 5), 19, h - 5, "z", skin)
    for z in (9, h - 8):
        KI.disc_slab(m, 0, 0, 20, z, z + 2, "gunmetal2", r0=16)
    KI.disc_slab(m, 0, 0, 20.5, h - 2, h + 1, "gunmetal2", r0=16)
    m.g[np.hypot(X, Y) < 16.5, h - 3:h + 1] = 0
    m.g[np.hypot(X, Y) < 16.5, h - 4] = M["liq_acid"]
    a = np.arctan2(Y, X)
    for z in range(6, h - 1):                                  # boiled over, down the front
        run = (np.hypot(X, Y) < 20.6) & (np.hypot(X, Y) > 18.4) & (Y < 0) & (np.abs(np.sin(a * 11 + v)) > 0.93) & (z > 9 + 5 * np.sin(a * 5))
        m.g[run, z] = M["st_moss2"]
    for x in (-24, -18):                                       # steps
        line3(m, (x, -14, 0), (x, -9, h), "bare_metal")
    for z in range(3, h, 4):
        line3(m, (-24, -14 + z * 5 / h, z), (-18, -14 + z * 5 / h, z), "opt_iron")
    if v == 0:                                                 # a paddle left in it
        line3(m, (4, -4, h - 6), (18, 8, h + 15), "bark2", r=0.9)
        m.box(-3, -21, 11, 4, -18, 18, "dark")
        K.vox(m, 0, -21, 14, "lamp_red")
    else:                                                      # a hood and its flue
        for x in (-17, 16):
            line3(m, (x, 13, h), (x, 13, h + 10), "opt_iron", r=0.7)
        tube(m, [(0, 18, h + 9), (0, 20, h + 9), (20, 20, h + 9), (20, 20, 0)], "copper", r=1.8)
    return done(m, 5 + v, dapple=0.26)


def still():
    """Copper bellies, coils and a rack of drip jars."""
    m = V.Model(62, 34, 50)
    m.box(-29, -8, 0, 29, 12, 4, "soot")
    m.box(-29, -8, 3, 29, 12, 4, "gunmetal2")
    for x, r, h in ((-18, 9, 22), (4, 7, 17)):
        m.cylinder((x, 3, 6), r, h - 8, "z", "copper")
        m.ellipsoid((x, 3, h - 2), (r, r, 6), "copper")
        m.ellipsoid((x, 3, h + 6), (r * 0.42, r * 0.42, 6), "brass")
        KI.disc_slab(m, x, 3, r + 0.8, 11, 12, "rust_streak", r0=r - 2)
        m.box(x - 2, 3 - r - 1, 6, x + 2, 3 - r + 1, 9, "furnace")
        KI.disc_slab(m, x, 3, r - 2, 4, 6, "ember")
    tube(m, [(-18, 3, 32), (-12, 3, 40), (2, 3, 38), (4, 3, 27)], "copper", r=1.0)
    tube(m, [(4, 3, 25), (10, 3, 34), (20, 3, 33)], "copper", r=1.0)
    for k in range(60):                                        # the worm
        w = k * 0.62
        m.box(20 + 6 * math.cos(w) - 0.8, 3 + 5 * math.sin(w) - 0.8, 33 - k * 0.42, 20 + 6 * math.cos(w) + 0.8, 3 + 5 * math.sin(w) + 0.8, 34.4 - k * 0.42, "copper")
    for i, x in enumerate(range(-26, 27, 6)):                  # jars catching what drips
        bottle(m, x, -7, 4, ["st_acid", "hb_sap", "liq_violet", "st_acid"][i % 4], 4 + i % 3)
    m.box(12, 8, 4, 28, 12, 26, "opt_iron2")
    KI.face_cells(m, 14, 26, 18, 22, "lamp_red_dim", j=7)
    return done(m, 9, dapple=0.2)


def bench(v):
    """Where it is weighed, cut and bagged."""
    rnd = random.Random(20 + v)
    m = V.Model(46, 22, 26)
    for x in (-21, 18):
        for y in (-7, 6):
            m.box(x, y, 0, x + 2, y + 2, 9, "opt_iron")
    m.box(-22, -8, 9, 22, 9, 11, "opt_iron2")
    m.box(-22, -9, 10, 22, -8, 11, "bare_metal")
    m.box(-20, 5, 0, 20, 8, 3, "soot")
    if v == 0:                                                 # powder, scales, bricks in cloth
        m.ellipsoid((-12, 0, 11), (6, 4, 3), "vapour")
        for k in range(8):
            m.box(1 + (k % 4) * 5, -5 + (k // 4) * 5, 11, 5 + (k % 4) * 5, -1 + (k // 4) * 5, 13 + (k % 3 == 0) * 2, rnd.choice(["fabric_oat2", "grime", "red_dark"]))
        line3(m, (-1, 4, 11), (-1, 4, 20), "brass")
        line3(m, (-6, 4, 19), (4, 4, 20), "brass")
        for x in (-6, 4):
            m.box(x - 2, 3, 14, x + 2, 6, 15, "brass")
    elif v == 1:                                               # glassware
        for x in range(-19, 19, 5):
            bottle(m, x, rnd.choice([-5, -1, 3]), 11, rnd.choice(["st_acid", "liq_violet", "hb_sap", "glass", "st_acid"]), rnd.randint(3, 7))
        m.cylinder((15, 2, 11), 4, 8, "z", "glass")
        m.cylinder((15, 2, 11), 4, 4, "z", "st_acid")
        tube(m, [(15, 2, 19), (12, 2, 23), (4, 2, 21), (4, 2, 16)], "copper")
    else:                                                      # a press, moss and a cleaver
        m.box(-18, -4, 11, -6, 6, 13, "gunmetal2")
        m.box(-17, -3, 21, -7, 5, 23, "opt_iron")
        for x in (-17, -8):
            m.box(x, 0, 13, x + 1, 1, 22, "bare_metal")
        m.cylinder((-12, 1, 14), 3, 7, "z", "bare_metal")
        for k in range(9):
            m.ellipsoid((rnd.uniform(0, 18), rnd.uniform(-5, 5), 12), (3, 2, 1.6), rnd.choice(["st_moss", "st_moss2", "st_moss3"]))
        m.box(3, -7, 11, 10, -4, 12, "white2")
    return done(m, 22 + v, dapple=0.2)


def rack(v):
    """A drying line: moss, hides and masks on wire between two posts."""
    rnd = random.Random(40 + v)
    m = V.Model(74, 14, 44)
    for x in (-35, 33):
        m.box(x, -1, 0, x + 2, 1, 40, "opt_iron")
        m.box(x - 2, -5, 0, x + 4, 5, 2, "soot")
    for y, z in ((-3, 36), (3, 40)):
        line3(m, (-35, y * 0.3, z), (0, y, z - 3), "bare_metal")
        line3(m, (0, y, z - 3), (34, y * 0.3, z), "bare_metal")
        x = -31
        while x < 30:
            w, h = rnd.randint(4, 7), rnd.randint(10, 22)
            c = rnd.choice(["st_moss", "st_moss2", "st_moss3", "st_moss", "red_dark"] if v == 0 else ["grime", "bark2", "red_dark", "rust_streak", "st_moss2"])
            top = z - 2
            for q in range(h):
                s = w * 0.5 * (1 - (q / h) ** 2 * (0.7 if v == 0 else 0.2))
                m.box(x + w / 2 - s, y - 1, top - q, x + w / 2 + s, y + (1 if q < h * 0.7 else 0), top - q + 1, c if (q + x) % 5 else "soot")
            x += w + rnd.randint(1, 4)
    return done(m, 42 + v, dapple=0.24)


# ================================================================= the warnings


def hung():
    """The front half of a ship that crossed them, on chains from a gallows."""
    m = V.Model(118, 50, 78)
    for x in (-54, 50):
        m.box(x, 12, 0, x + 5, 18, 74, "opt_iron2")
        m.box(x - 2, 8, 0, x + 7, 22, 4, "soot")
        line3(m, (x + 2, 15, 52), (x + (16 if x < 0 else -11), 15, 71), "opt_iron", r=1.1)
    m.box(-56, 11, 71, 57, 19, 76, "opt_iron2")
    for x in range(-52, 54, 9):
        m.box(x, 11, 71, x + 1, 12, 76, "bare_metal")
    x, y, z = m._grid()
    t = (x + 40) / 78.0                                        # 0 at the torn end, 1 at the nose
    k = np.clip(1.0 - np.clip(t, 0, 1) ** 2.2, 0, 1) ** 0.6
    d = np.hypot((y - 2) / (17 * k + 0.1), (z - 34 + t * 8) / (12 * k + 0.1))
    body = np.broadcast_to((d < 1) & (t > 0) & (t < 1), m.g.shape)
    shell = body & np.broadcast_to(d > 0.8, m.g.shape)
    m.fill(shell, "grime")
    rng = np.random.default_rng(4)
    hole = rng.random((13, 9, 9)) < 0.34                       # plates gone, ribs left
    ix = np.clip(((x + 45) // 9).astype(int), 0, 12)
    iy = np.clip(((y + 25) // 6).astype(int), 0, 8)
    iz = np.clip(((z - 14) // 5).astype(int), 0, 8)
    ix, iy, iz = np.broadcast_arrays(ix, iy, iz)
    gone = hole[ix, iy, iz] & shell & np.broadcast_to(np.mod(x, 9) > 2, m.g.shape)
    m.g[gone] = 0
    m.fill(shell & np.broadcast_to(np.mod(x, 9) < 2, m.g.shape), "opt_iron", only_solid=True)
    m.fill(np.broadcast_to((d < 0.3) & (t > 0) & (t < 0.9), m.g.shape), "soot")
    m.fill(np.broadcast_to((d > 0.72) & (d < 1.02) & (t > 0.55) & (t < 0.72) & (z > 32) & (np.abs(y - 2) < 7), m.g.shape), "window_dim")
    m.fill(shell & np.broadcast_to((np.abs(z - 30) < 2) & (t < 0.5), m.g.shape), "red_dark", only_solid=True)
    rnd = random.Random(3)
    for q in range(9):                                         # cables out of the torn end
        yy, zz = rnd.uniform(-9, 12), rnd.uniform(26, 42)
        tube(m, [(-38, yy, zz), (-44 - rnd.random() * 6, yy, zz - 5), (-46, yy + 2, zz - rnd.uniform(12, 26))], rnd.choice(["copper", "soot", "red_dark"]), r=0.7)
    for a, b in (((-30, 15, 72), (-26, 6, 44)), ((8, 15, 72), (4, 4, 42)), ((30, 15, 72), (22, 3, 34))):
        chain(m, a, b, 1.3)
    for q in range(14):                                        # what fell off it
        px, py = rnd.randint(-44, 34), rnd.randint(-20, 8)
        m.box(px, py, 0, px + rnd.randint(2, 7), py + rnd.randint(2, 4), rnd.randint(1, 3), rnd.choice(["grime", "opt_iron", "bare_metal"]))
    return done(m, 61, dapple=0.26)


def cage():
    """An iron cage off the floor. Nobody in it today."""
    m = V.Model(26, 24, 60)
    chain(m, (0, 0, 60), (0, 0, 44), 1.1)
    KI.disc_slab(m, 0, 0, 10, 8, 10, "opt_iron2")
    for k in range(12):
        w = k * math.tau / 12
        x, y = 9.4 * math.cos(w), 9.4 * math.sin(w)
        line3(m, (x, y, 9), (x, y, 36), "opt_iron")
        line3(m, (x, y, 36), (0, 0, 45), "opt_iron")
    for z in (20, 32):
        KI.disc_slab(m, 0, 0, 10.2, z, z + 1, "rust_streak", r0=8.6)
    m.box(-4, -2, 10, -1, 3, 13, "bark2")                      # a pair of boots
    m.box(2, 0, 10, 5, 5, 12, "bark2")
    return done(m, 63, dapple=0.2)


def names():
    """Name plates off ships, screwed to a board."""
    rnd = random.Random(71)
    m = V.Model(70, 8, 40)
    m.box(-34, 0, 4, 34, 3, 38, "soot")
    for x in (-32, 30):
        m.box(x, 0, 0, x + 2, 3, 5, "opt_iron")
    y0 = 7
    while y0 < 35:
        x = -32 + rnd.randint(0, 3)
        while x < 24:
            w = rnd.randint(9, 19)
            c = rnd.choice(["ivory2", "corv_navy", "olive2", "ochre2", "helix_white2", "red_dark", "gunmetal", "teal2"])
            m.box(x, -1, y0, min(33, x + w), 0, y0 + 5, c)
            for q in range(x + 2, min(31, x + w - 2), 2):      # letters, half worn off
                if rnd.random() < 0.8:
                    m.box(q, -2, y0 + 1 + rnd.randint(0, 1), q + 1, -1, y0 + 4, "dark" if c in ("ivory2", "helix_white2", "ochre2") else "grime")
            x += w + rnd.randint(1, 3)
        y0 += 7
    return done(m, 71, dapple=0.24)


# ================================================================= Slake's own room


def table():
    """A butcher's table: ledger, scales, a pistol, a dish she never offers."""
    m = V.Model(66, 28, 26)
    for x in (-29, 25):
        for y in (-9, 7):
            m.box(x, y, 0, x + 4, y + 3, 12, "bark2")
    m.box(-32, -12, 12, 32, 12, 16, "bark2")
    m.box(-32, -13, 12, 32, -12, 16, "bark")
    X, Y = K.xy(m)
    m.paint_top((np.abs(X) < 32) & (np.abs(Y) < 12) & (np.floor(Y) % 6 == 0), "soot")
    m.paint_top(np.hypot(X - 14, (Y + 2) * 1.6) < 7, "red_dark")
    m.box(-9, -8, 16, 3, 0, 17, "fabric_oat2")                 # the ledger
    m.box(-3.5, -8, 16, -2.5, 0, 18, "dark")
    m.box(-26, -4, 16, -16, 5, 18, "opt_iron")                 # money, in blocks
    for k in range(5):
        m.box(-26 + (k % 3) * 4, -4 + (k // 3) * 5, 18, -23 + (k % 3) * 4, -1 + (k // 3) * 5, 20 + k % 2, "corv_gold2")
    m.box(10, -7, 16, 19, -6, 18, "war_gun")                   # the pistol
    m.box(17, -7, 16, 19, -4, 17, "bark")
    line3(m, (22, 4, 16), (24, 7, 25), "opt_iron", r=0.7)      # cleaver, stood in the wood
    m.box(19, 2, 16, 26, 4, 22, "white2")
    KI.disc_slab(m, 8, 6, 4.5, 16, 18, "brass")
    KI.disc_slab(m, 8, 6, 3.6, 17, 18, "st_acid")
    for x in (-12, 29):                                        # stub candles
        m.box(x, 7, 16, x + 2, 9, 20, "ivory2")
        K.vox(m, x + 0.5, 8, 20, "fire_orange")
    return done(m, 80, dapple=0.2)


def chair():
    """High-backed, made out of hooks."""
    m = V.Model(28, 24, 46)
    KI.disc_slab(m, 0, 0, 9, 0, 2, "soot")
    m.box(-7, -7, 2, 7, 7, 10, "bark2")
    m.box(-7, 4, 10, 7, 7, 34, "red_dark")
    m.box(-9, 4, 6, -7, 8, 37, "opt_iron")
    m.box(7, 4, 6, 9, 8, 37, "opt_iron")
    for x in (-10, 8):
        m.box(x, -6, 13, x + 2, 6, 15, "opt_iron")
    for k in range(-3, 4):                                     # meat hooks fanned over the top
        x = k * 2.8
        tube(m, [(x, 6, 34), (x * 1.5, 6, 41 - abs(k)), (x * 1.8 + 1.5, 6, 43 - abs(k)), (x * 1.8 + 3, 6, 40 - abs(k))], "bare_metal", r=0.6)
    return done(m, 81, dapple=0.16)


# ================================================================= deck furniture


def pad():
    """A patch of the slip burnt black by a lot of quick departures."""
    m = V.Model(108, 58, 3)
    X, Y = K.xy(m)
    ins = (np.abs(X) < 52) & (np.abs(Y) < 27) & (np.abs(X) * 0.6 + np.abs(Y) < 48)
    m.g[ins, 0] = M["soot"]
    rnd = random.Random(2)
    for x in range(-52, 52, 13):
        for y in (-27, -9, 9):
            sel = ins & (X >= x) & (X < x + 12) & (Y >= y) & (Y < y + 17)
            m.g[sel, 1] = M[rnd.choice(IRON)]
    burn = np.hypot(X / 1.9, Y) + 4 * np.sin(np.arctan2(Y, X) * 7)
    m.g[ins & (burn < 13), 1] = M["ter_scorch"]
    for s in (-1, 1):                                          # two hooks for a mark
        w = np.hypot(X - s * 34, Y)
        m.g[ins & (np.abs(w - 11) < 1.3) & (s * X < 38), 1] = M["red2"]
    for x, y in ((-49, 0), (49, 0), (-30, -25), (30, -25), (-30, 25), (30, 25)):
        m.box(x - 1.5, y - 1.5, 1, x + 1.5, y + 1.5, 3, "dark")
        K.vox(m, x, y, 2, "lamp_red")
    return done(m, 4, dapple=0.24)


def grate():
    """Gantry floor: you see what is under it."""
    m = V.Model(16, 16, 2)
    X, Y = K.xy(m)
    bars = (np.mod(np.floor(X), 4) < 2) | (np.mod(np.floor(Y), 8) < 1)
    m.g[bars, 0] = M["opt_iron2"]
    m.g[bars, 1] = M["opt_iron"]
    m.g[(np.mod(np.floor(Y), 8) < 1), 1] = M["rust_streak"]
    return done(m, 6, dapple=0.2)


def column():
    m = V.Model(24, 20, 72)
    m.box(-6, -4, 0, 6, 6, 72, "opt_iron2")
    m.box(-9, -7, 0, 9, 9, 5, "soot")
    m.box(-9, -7, 66, 9, 9, 72, "soot")
    m.box(-2, -5, 5, 2, -4, 66, "gunmetal2")
    for z in range(10, 64, 9):
        for x in (-5, 4):
            K.vox(m, x, -4.5, z, "bare_metal")
    tube(m, [(8, 0, 0), (8, 0, 72)], "copper", r=1.2)
    tube(m, [(-8, 2, 30), (-8, 2, 72)], "rust_streak", r=1.0)
    m.box(-4, -7, 40, 4, -4, 47, "dark")
    m.box(-3, -8, 41, 3, -6, 45, "lamp_red_dim")
    return done(m, 7, dapple=0.24)


def pipes():
    """A wall of pipework with one valve weeping."""
    m = V.Model(96, 12, 52)
    for i, (z, r, c) in enumerate(((8, 2.6, "opt_iron2"), (17, 2.0, "copper"), (25, 3.0, "rust_streak"), (35, 1.7, "copper"), (43, 2.4, "gunmetal2"))):
        m.cylinder((-48, 3, z), r, 96, "x", c)
        for x in range(-42 + i * 5, 46, 19):
            m.cylinder((x, 3, z), r + 1, 2, "x", "soot")
    for x in (-30, 6, 33):
        tube(m, [(x, 1, 8), (x, -1, 17), (x, 1, 25), (x, 1, 43)], "opt_iron", r=1.1)
        KI.ring_xz(m, x, 21, 2.2, 4.0, -3, -1, "red_dark")
    for z in range(0, 16):                                     # the leak
        K.vox(m, 14 + (z % 3 == 0), 0, z, "st_acid")
    m.box(11, -4, 0, 18, 1, 1, "liq_acid")
    KI.face_cells(m, -20, -12, 28, 32, "lamp_red_dim", j=1)
    return done(m, 8, dapple=0.24)


def drums():
    m = V.Model(44, 32, 30)
    rnd = random.Random(14)
    for x, y, h in ((-14, 7, 16), (-1, 8, 16), (12, 6, 16), (-8, -5, 16), (6, -6, 16)):
        c = rnd.choice(["olive2", "rust_streak", "opt_iron2", "red_dark"])
        m.cylinder((x, y, 0), 6, h, "z", c)
        for z in (5, 10):
            KI.disc_slab(m, x, y, 6.6, z, z + 1, "soot", r0=4)
        KI.disc_slab(m, x, y, 5, h - 1, h, "gunmetal2")
    m.cylinder((-2, 7, 16), 5.6, 12, "z", "ochre2")
    m.box(2, -13, 5, 10, -11, 11, "ochre2")
    m.box(5, -13.5, 6, 7, -12, 10, "dark")
    m.box(14, -14, 0, 21, -9, 1, "liq_acid")
    return done(m, 15, dapple=0.24)


def gun():
    """The big turret on the hull outside, barrels to +x (top view, model scale)."""
    m = V.Model(66, 40, 26)
    KI.disc_slab(m, -8, 0, 17, 0, 5, "soot")
    KI.disc_slab(m, -8, 0, 15, 5, 7, "gunmetal2")
    m.box(-24, -13, 7, 8, 13, 17, "opt_iron2")
    m.box(-20, -11, 17, 2, 11, 21, "rust_streak")
    m.box(8, -10, 8, 13, 10, 16, "opt_iron2")
    for y in (-13, 11):                                        # bolted-on armour, not matching
        m.box(-20, y, 8, 4, y + 2, 15, "grime" if y < 0 else "olive2")
    for y in (-6, 6):
        m.cylinder((12, y, 12), 2.6, 18, "x", "gunmetal2")
        m.cylinder((28, y, 12), 3.4, 4, "x", "soot")
        m.cylinder((16, y, 12), 3.2, 3, "x", "bare_metal")
    m.box(-14, -3, 21, -6, 3, 24, "dark")
    K.vox(m, -6, 0, 22, "lamp_red")
    crate(m, -24, -8, 21, 6, 7, 4, "red_dark", "soot")
    return done(m, 90, dapple=0.26)


def lab():
    """Another crew's lab adrift in a belt: tanks and a stolen hab strapped to
    a raft of scaffold, a red lamp and a leak (top view, model scale)."""
    m = V.Model(104, 72, 34)
    for y in (-26, -9, 8, 25):                                 # the raft
        m.box(-44, y, 3, 44, y + 2, 6, "rust_streak")
    for x in (-42, -16, 12, 38):
        m.box(x, -30, 1, x + 3, 30, 4, "gunmetal2")
    m.box(-40, -24, 6, -8, 6, 20, "opt_iron2")                 # the hab, one side patched
    m.box(-38, -22, 20, -12, 2, 22, "grime")
    m.box(-34, -18, 22, -26, -8, 24, "dark")
    m.box(-18, -20, 22, -12, -12, 25, "olive2")
    for k in range(4):
        m.box(-38 + k * 7, 5, 11, -34 + k * 7, 7, 14, "lamp_red" if k == 1 else "dark")
    for x, y, r, mat in ((8, -14, 11, "red_dark"), (31, -16, 9, "olive2"), (22, 14, 12, "opt_iron2")):   # tanks
        KI.disc_slab(m, x, y, r, 6, 20, mat)
        KI.disc_slab(m, x, y, r - 2, 20, 23, "soot")
        KI.disc_slab(m, x, y, r - 5, 23, 24, "helix_cyan" if mat == "olive2" else "gunmetal2")
    m.cylinder((-8, -6, 13), 2.0, 22, "x", "bare_metal")       # feed lines
    m.cylinder((-8, 12, 10), 2.0, 22, "x", "gunmetal2")
    crate(m, -38, 12, 6, 14, 12, 9, "red_dark", "soot")
    crate(m, -20, 16, 6, 11, 10, 7, "olive2", "soot")
    m.box(42, -2, 6, 45, 1, 28, "gunmetal2")                   # the mast
    m.box(41, -3, 28, 46, 2, 30, "lamp_red")
    return done(m, 91, dapple=0.26)


PIECES = {"vat": vat, "pot_0": lambda: pot(0), "pot_1": lambda: pot(1), "still": still,
          "bench_0": lambda: bench(0), "bench_1": lambda: bench(1), "bench_2": lambda: bench(2),
          "rack_0": lambda: rack(0), "rack_1": lambda: rack(1), "hung": hung, "cage": cage, "names": names,
          "table": table, "chair": chair, "pad": pad, "grate": grate, "column": column, "pipes": pipes, "drums": drums, "gun": gun, "lab": lab}


# The hall kit (interior.py, walls.py) gone to rust and soot, nothing on it lit
# but a few red lamps: <model>_den, picked by lair_deck.gd's kit.
SOOT = {"gunmetal2": "opt_iron2", "gunmetal": "opt_iron2", "steel2": "rust_streak", "steel": "gunmetal2", "white": "grime", "white2": "grime",
        "ivory": "grime", "ivory2": "soot", "cyan": "lamp_red_dim", "cyan_dim": "soot", "window": "lamp_red_dim", "window_dim": "soot",
        "lamp_amber": "lamp_red_dim", "ore_grey": "rust_streak", "corv_navy2": "soot", "umbra_black": "soot", "orange": "rust_streak", "orange2": "rust_streak",
        "teal_glow": "lamp_red_dim", "teal_glow_dim": "soot", "hdeck": "grime", "hdeck2": "soot", "hdeck3": "rust_streak"}
# floors, joints darkest: the dark tile is laid the other way round
PLATE = dict(SOOT, floor="grime", floor2="soot", floor3="rust_streak")
DARK = dict(SOOT, floor="dark", floor2="soot", floor3="rust_streak")


def _vs(n, k):
    return [n] + ["%s_v%d" % (n, i) for i in range(2, k + 1)]


KIT = (_vs("vx_int_wall_back", 8) + _vs("vx_int_deck_front", 8) + _vs("vx_int_floor_dark", 7) + _vs("vx_int_floor_walk", 7) +
       ["vx_int_wall_side", "vx_int_wall_front", "vx_int_rail", "vx_int_rail_side", "vx_int_stairs_wide"] + _vs("vx_int_hangar_deck", 6))
for _n in KIT:
    _b = W.MODELS.get(_n) or I.MODELS.get(_n) or H.MODELS.get(_n) or SI.MODELS.get(_n)
    if _b is None:
        continue
    PIECES["%s_den" % _n] = I.recolour(_b, DARK if "floor_dark" in _n else PLATE)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n, fn in PIECES.items():
        if want and n not in want:
            continue
        m = fn()
        man = m.export("vx_den_" + n if n in ("gun", "lab") else n if n.startswith("vx_") else "vx_ld_" + n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
