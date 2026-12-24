"""Galaxy at Large: the WONDERS of the capitals that are machines, water and
gardens (see wonders.py, which exports these with the rest).

| Model | What |
|---|---|
| vx_wo_quench_floor, _kiln, _arms, _bar (_hot, _cool), _puff | Anvilgate: a slow carousel that heats iron and dips it in a pool |
| vx_wo_lift_shaft, _front, _frame, _sheave (_f1, _f2), _cage, _rope | Shaftside: the first lift, its shaft and cage gone to garden |
| vx_wo_chute_base, _back, _front, _tower | Lanesend: a parcel lift and the spiral the crates ride down |
"""
import math
import random

import numpy as np

import finer as F
import voxlib as V
from wonder_kit import GREENS, TAU, bloom, cut8, grid, limb, slab, trail, tuft


# ------------------------------------------------- Anvilgate: the quench


def quench_floor():
    """An eight-sided pool behind a kerb of brass and rust, as round the
    turntables near it, warm enough that things grow along it."""
    m = V.Model(156, 124, 30)
    X, Y, Z = grid(m)
    rnd = random.Random(3)
    m.fill(cut8(X, Y, 76, 60, 32) & (Z < 1), "opt_iron2")
    m.fill(cut8(X, Y, 76, 60, 32) & (Z < 1) & ((np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0)), "umbra_black")
    m.fill(cut8(X, Y, 68, 52, 29) & (Z < 9), "opt_iron2")
    m.fill(cut8(X, Y, 68, 52, 29) & ~cut8(X, Y, 67, 51, 28.6) & (Z >= 3) & (Z < 4), "ad_orange")
    m.fill(cut8(X, Y, 69, 53, 29.4) & (Z >= 7) & (Z < 10), "rusty")
    m.fill(cut8(X, Y, 65, 49, 27.6) & (Z >= 9) & (Z < 10), "corv_gold2")
    m.fill(cut8(X, Y, 61, 45, 26) & (Z >= 5), 0)
    m.fill(cut8(X, Y, 61, 45, 26) & (Z >= 4) & (Z < 7), "liq_lit")
    for a in range(24):                                          # rivets down the kerb
        t = a * TAU / 24
        m.box(math.cos(t) * 62, -53.6, 5, math.cos(t) * 62 + 1, -52, 6, "corv_gold2")
    m.fill(((X / 15) ** 2 + (Y / 12) ** 2 < 1) & (Z < 11), "opt_iron2")          # the foot of the post
    m.fill(((X / 15) ** 2 + (Y / 12) ** 2 < 1) & (Z >= 10) & (Z < 11), "corv_gold2")
    for s in (-1, 1):                                            # beds in the four cut corners
        for v in (-1, 1):
            for k in range(6):
                t = k / 5.0
                x, y = s * (63 - 26 * t), v * (28 + 21 * t)
                tuft(m, rnd, x, y, 9, rnd.uniform(6, 12), 5)
                if k % 2:
                    bloom(m, x + rnd.uniform(-3, 3), y - 2, 9, 14 + rnd.randint(0, 5), rnd.choice(("ad_coral", "ad_yellow", "ad_orange")))
            if v < 0:
                for k in range(5):
                    trail(m, rnd, s * (64 - 24 * k / 4.0), -30 - 20 * k / 4.0, 10, rnd.uniform(1, 6))
    return m


def quench_kiln():
    """The little kiln at the back, its mouth to you, a pipe going up."""
    m = V.Model(54, 34, 70)
    X, Y, Z = grid(m)
    slab(m, -24, -14, 0, 24, 14, 8, "opt_iron2", 3)
    body = (np.hypot(X / 22.0, (Z - 8) / 30.0) < 1) & (np.abs(Y) < 12) & (Z >= 8)
    m.fill(body, "rusty")
    m.fill(body & ((np.floor(Z / 5) + np.floor((X + 3 * (np.floor(Z / 5) % 2)) / 7)) % 2 == 0), "ad_rust")
    for y in (-11, 0, 10):
        m.fill((np.abs(np.hypot(X / 22.0, (Z - 8) / 30.0) - 1) < 0.05) & (np.abs(Y - y) < 1.5) & (Z >= 8), "corv_gold2")
    mouth = np.hypot(X / 12.0, (Z - 9) / 17.0) < 1
    m.fill(mouth & (Y < -4) & (Z > 9), 0)
    m.fill(mouth & (Y >= -5) & (Y < -3) & (Z > 9), "fire_orange")
    m.fill((np.hypot(X / 8.0, (Z - 9) / 10.0) < 1) & (Y >= -6) & (Y < -4) & (Z > 9), "fire_yellow")
    m.fill((np.abs(np.hypot(X / 12.0, (Z - 9) / 17.0) - 1.05) < 0.09) & (Y < -10) & (Z > 8), "opt_iron")
    m.cylinder((12, 4, 28), 4, 34, "z", "opt_iron2")
    m.cylinder((12, 4, 58), 5.5, 4, "z", "corv_gold2")
    return m


def quench_arms():
    """The carousel: a post with a crown of gears and four arms."""
    m = V.Model(104, 104, 62)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    m.fill((r < 6) & (Z < 52), "opt_iron2")
    m.fill((r < 7) & ((Z % 13) < 2) & (Z < 52), "corv_gold2")
    a = np.arctan2(Y, X)
    m.fill((r < 14 + 1.6 * (np.sin(a * 16) > 0)) & (Z >= 38) & (Z < 41), "corv_gold2")
    m.fill((r < 11) & (r > 7) & (Z >= 40) & (Z < 41), "umbra_black")
    m.fill((r < 10) & (Z >= 44) & (Z < 52), "rusty")
    m.fill((r < 8 - (Z - 52) * 0.9) & (Z >= 52), "corv_gold2")
    m.ellipsoid((0, 0, 58), (2.4, 2.4, 2.4), "neon_amber")
    for k in range(4):
        c, s = round(math.cos(k * TAU / 4)), round(math.sin(k * TAU / 4))
        u, v = X * c + Y * s, np.abs(-X * s + Y * c)
        m.fill((u > 6) & (u < 47) & (v < 2.4) & (Z >= 46) & (Z < 49), "rusty")
        m.fill((u > 6) & (u < 47) & (v < 1) & (Z >= 49) & (Z < 50), "corv_gold2")
        m.fill((u > 6) & (u < 40) & (v < 1) & (np.abs(Z - (56 - (u - 6) * 0.2)) < 0.8), "opt_iron")
        m.fill((np.hypot(u - 45, v) < 5) & (Z >= 44) & (Z < 51), "opt_iron2")
        m.fill((np.hypot(u - 45, v) < 5.4) & (Z >= 49) & (Z < 50), "corv_gold2")
    return m


def _bar(c1, c2):
    """A rod out of an arm's head, tongs, and the iron in them."""
    m = V.Model(26, 12, 58)
    m.box(-1, -1, 16, 1, 1, 56, "corv_gold2")
    m.box(-5, -2, 14, 5, 2, 17, "opt_iron2")
    for s in (-1, 1):
        m.box(s * 6 - 1, -3, 5, s * 6 + 1, 3, 16, "opt_iron")
    slab(m, -11, -4, 2, 11, 4, 10, c1, 1.0)
    m.box(-9, -3, 8, 9, 3, 10, c2)
    return m


def quench_bar():
    return _bar("ad_rust", "ad_coral")


def quench_bar_hot():
    return _bar("fire_orange", "fire_yellow")


def quench_bar_cool():
    return _bar("steel2", "steel")


def quench_puff():
    m = V.Model(16, 16, 13)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 3, 5)
    q = np.sqrt((X / 6.5) ** 2 + (Y / 6.5) ** 2 + ((Z - 6) / 5.0) ** 2) + (n - 0.5) * 0.8
    m.fill(q < 1, "ad_silver")
    m.fill((q < 1) & (Z > 6), "ad_ice")
    return m


# -------------------------------------------- Shaftside: the first lift


def _eight(X, Y, w, h):
    return np.maximum(np.maximum(np.abs(X) / w, np.abs(Y) / h), (np.abs(X) / w + np.abs(Y) / h) / 1.55)


def lift_shaft():
    """The mouth of the first shaft: you look down its north wall, planted in
    terraces with a lamp at each, into the dark."""
    m = V.Model(172, 122, 9)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 6, 3)[:, :, :1]
    n1 = F.noise3(m.g.shape, 1.6, 4)[:, :, :1]
    rnd = random.Random(6)
    rim = _eight(X, Y, 84, 58)
    m.fill((rim < 1) & (Z < 1), "deck2")
    m.fill((rim < 1) & (Z < 1) & ((np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0)), "umbra_black")
    k = _eight(X, Y, 74, 49)
    m.fill((k < 1) & (Z < 6), "opt_iron2")
    m.fill((k < 1) & (Z >= 5) & (Z < 6), "corv_gold2")
    hole = _eight(X, Y, 68, 43) < 1
    m.g[hole & (Z >= 1)] = 0
    m.fill(hole & (Z < 1), "umbra_black")
    d = 43 - Y + np.abs(X) * 0.10
    for a, b, c in ((0, 14, "opt_iron"), (14, 17, "corv_gold2"), (17, 33, "opt_iron2"), (33, 35, "rusty"), (35, 50, "umbra_black2")):
        m.fill(hole & (Z < 1) & (d >= a) & (d < b), c)
    m.fill(hole & (Z < 1) & (d < 50) & (np.floor(X) % 13 == 0) & (n1 > 0.2), "umbra_black")
    for row, y in enumerate((27, 9)):                            # what hangs off each ledge, and its lamps
        w = 60 - row * 12
        for _ in range(60 - row * 18):
            x = rnd.uniform(-w, w)
            for q in range(rnd.randint(3, 13 - row * 4)):
                m.box(x + rnd.randint(-1, 1), y - q, 0, x + 1, y - q + 1, 1, GREENS[rnd.randint(0, 2 - row)])
        for i in range(-3, 4):
            if row == 0 or abs(i) < 3:
                m.box(i * 17 - 1, y + 1, 0, i * 17 + 1, y + 3, 1, "neon_amber" if row == 0 else "neon_amber2")
    for _ in range(26):                                          # a few flowers down there
        x, y = rnd.uniform(-58, 58), rnd.uniform(16, 27)
        m.box(x, y, 0, x + 1.4, y + 1.4, 1, rnd.choice(("ad_pink", "ad_coral", "ad_cream")))
    m.fill((rim < 1) & (k >= 1) & (Z < 1) & (n > 0.62), "rust_streak")
    return m


def lift_front():
    """The planted kerb round it: all but the middle of the front."""
    m = V.Model(164, 112, 26)
    X, Y, Z = grid(m)
    rnd = random.Random(16)
    for i in range(74):
        t = i * TAU / 74
        x, y = math.cos(t) * 92, math.sin(t) * 60
        q = float(_eight(np.array(x), np.array(y), 71.5, 46.5))
        x, y = x / q, y / q
        if y < -40 and abs(x) < 17:
            continue
        tuft(m, rnd, x, y, 5, rnd.uniform(5, 13 if y > -20 else 8), 5)
        if i % 4 == 0:
            bloom(m, x, y - 1, 5, rnd.randint(9, 15), rnd.choice(("ad_pink", "ad_coral", "ad_cream", "ad_lilac")))
        if y < 0 and i % 3 == 0:
            trail(m, rnd, x * 1.04, y * 1.05, 6, rnd.uniform(0, 3))
    return m


def lift_frame():
    """The headframe: two lattice legs on the kerb and a deck for the wheel."""
    m = V.Model(146, 34, 109)
    X, Y, Z = grid(m)
    rnd = random.Random(9)
    for s in (-1, 1):
        for y in (-11, 11):
            limb(m, (s * 69, y * 1.2, 0), (s * 21, y * 0.6, 94), 2.6, 2.0, "rusty")
            m.box(s * 69 - 5, y * 1.2 - 4, 0, s * 69 + 5, y * 1.2 + 4, 4, "opt_iron2")
        for k in range(6):
            t, u = k / 6.0, (k + 1) / 6.0
            x0, x1 = s * (69 - 48 * t), s * (69 - 48 * u)
            y0, y1 = 13.2 - 6.6 * t, 13.2 - 6.6 * u
            limb(m, (x0, -y0, 94 * t), (x1, y1, 94 * u), 1.0, 1.0, "opt_iron")
            limb(m, (x0, y0, 94 * t), (x1, -y1, 94 * u), 1.0, 1.0, "opt_iron")
            limb(m, (x1, -y1, 94 * u), (x1, y1, 94 * u), 1.2, 1.2, "corv_gold2")
        for k in range(26):                                      # it has grown up the legs
            t = rnd.random() ** 1.6 * 0.8
            x = s * (69 - 48 * t) + rnd.uniform(-2, 2)
            m.ellipsoid((x, -(13.2 - 6.6 * t) - 1.5, 94 * t + 3), (rnd.uniform(2, 3.6), 1.8, rnd.uniform(2, 3.6)), GREENS[rnd.randint(0, 2)])
            if k % 5 == 0:
                m.ellipsoid((x, -(13.2 - 6.6 * t) - 3.4, 94 * t + 4), (1.3, 1, 1.3), "ad_pink")
    for y in (-7, 7):
        m.box(-25, y - 2, 90, 25, y + 2, 95, "rusty")
        m.box(-25, y - 2.4, 94, 25, y + 2.4, 96, "corv_gold2")
        limb(m, (-16, y, 95), (0, y, 107), 1.6, 1.4, "opt_iron")
        limb(m, (16, y, 95), (0, y, 107), 1.6, 1.4, "opt_iron")
    for x in (-22, 22):
        m.ellipsoid((x, -10, 86), (3, 3, 3.6), "neon_amber")
        m.box(x - 1, -11, 89, x + 1, -9, 91, "opt_iron2")
    return m


def _sheave(f):
    m = V.Model(36, 6, 36)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Z - 18), np.arctan2(Z - 18, X) + f * TAU / 18
    m.fill((r < 17) & (r > 13.6) & (np.abs(Y) < 2.4), "corv_gold2")
    m.fill((r < 17) & (r > 15.6) & (np.abs(Y) < 1), "umbra_black")
    m.fill((r < 14) & (np.abs(np.sin(a * 3)) * r < 1.3) & (np.abs(Y) < 1), "rusty")
    m.fill((r < 4) & (np.abs(Y) < 3), "opt_iron")
    m.fill((r < 2) & (Y < 0), "neon_amber")
    return m


def lift_sheave():
    return _sheave(0)


def lift_sheave_f1():
    return _sheave(1)


def lift_sheave_f2():
    return _sheave(2)


def lift_cage():
    """The cage. Somebody has planted a tree in it, and hung a lamp."""
    m = V.Model(44, 34, 60)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 2.6, 7)
    rnd = random.Random(2)
    m.box(-20, -13, 0, 20, 13, 3, "opt_iron2")
    m.box(-20, -14, 2, 20, -13, 3, "corv_gold2")
    m.box(-18, -11, 3, 18, 11, 7, "ter_soil")
    for x in (-19, 19):
        for y in (-12, 12):
            m.box(x - 1, y - 1, 0, x + 1, y + 1, 50, "rusty")
    for z in (12, 48):
        m.fill((np.abs(X) < 20) & (np.abs(Y) < 13) & ((np.abs(X) > 18) | (np.abs(Y) > 11)) & (np.abs(Z - z) < 1), "corv_gold2")
    limb(m, (-19, 0, 49), (0, 0, 58), 1, 1, "opt_iron")
    limb(m, (19, 0, 49), (0, 0, 58), 1, 1, "opt_iron")
    limb(m, (3, 2, 6), (-1, 2, 18), 2.2, 1.7, "bark")
    limb(m, (-1, 2, 18), (4, 1, 30), 1.7, 1.0, "bark")
    limb(m, (-1, 2, 18), (-9, 0, 26), 1.3, 0.8, "bark")
    for c, r in (((5, 0, 34), 9), ((-9, -1, 30), 7), ((12, 2, 28), 6.5), ((-1, 2, 41), 7.5)):
        dz = (Z - c[2]) / (r * 0.7)
        q = ((X - c[0]) / r) ** 2 + ((Y - c[1]) / r) ** 2 + dz ** 2 + (n - 0.5) * 1.2
        m.fill(q < 1, "ad_teal")
        m.fill((q < 1) & (dz < -0.2), "ad_pine")
        m.fill((q < 1) & (dz > 0.2) & (n > 0.4), "ad_green")
        m.fill((q < 1) & (dz > 0.3) & (n > 0.66), "ad_pink")
    for _ in range(9):
        tuft(m, rnd, rnd.uniform(-15, 15), rnd.uniform(-10, 6), 6, rnd.uniform(4, 8), 4)
    for x in (-13, -4, 9, 15):
        trail(m, rnd, x, -13, 7, 0)
    m.ellipsoid((-14, -9, 38), (2.4, 2.4, 3), "neon_amber")
    m.box(-15, -9, 41, -14, -8, 47, "opt_iron")
    return m


def lift_rope():
    m = V.Model(4, 4, 8)
    m.box(-1, -1, 0, 1, 1, 6, "opt_iron")
    return m


# --------------------------------------------- Lanesend: the parcel chute

CHUTE_R, CHUTE_TURNS, CHUTE_LOW, CHUTE_HIGH = 44, 2, 8, 74       # art/wonders.gd rides the crates down the same line


def chute_base():
    """The round of deck it stands on, in the plaza's own tile, a bed of
    grass inside it."""
    m = V.Model(156, 124, 22)
    X, Y, Z = grid(m)
    rnd = random.Random(5)
    r = np.hypot(X, Y)
    o = np.hypot(X / 74.0, Y / 60.0)
    m.fill((o < 1) & (Z < 2), "oru_indigo")
    m.fill((o < 1) & (o > 0.965) & (Z < 3), "corv_gold2")
    m.fill((o < 0.93) & (Z >= 1) & (Z < 2), "deck2")
    m.fill((o < 0.93) & (Z >= 1) & (Z < 2) & ((np.floor(X) % 12 == 0) | (np.floor(Y) % 12 == 0)), "umbra_black")
    ring = (r > 14) & (r < 32)
    m.fill(ring & (Z < 5), "oru_indigo")
    m.fill((r > 15) & (r < 31) & (Z >= 4) & (Z < 6), "ad_pine")
    for _ in range(46):
        a, q = rnd.uniform(0, TAU), rnd.uniform(18, 29)
        tuft(m, rnd, math.cos(a) * q, math.sin(a) * q, 5, rnd.uniform(4, 9), 4)
    for _ in range(16):
        a, q = rnd.uniform(0, TAU), rnd.uniform(18, 29)
        bloom(m, math.cos(a) * q, math.sin(a) * q, 5, rnd.randint(9, 14), rnd.choice(("ad_sky", "ad_cream", "ad_lilac")))
    m.box(6, -6, 2, 58, 6, 7, "opt_iron2")                       # the belt that takes them back into the lift
    m.box(6, -5, 7, 58, 5, 8, "umbra_black")
    for x in range(8, 58, 4):
        m.box(x, -5, 7, x + 1, 5, 8, "opt_iron")
    for y in (-7, 6):
        m.box(6, y, 6, 58, y + 1, 9, "corv_gold2")
    return m


def _chute(front):
    """Half of the spiral, so that a crate can pass behind one and before the
    other."""
    m = V.Model(112, 112, 88)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(-Y, X) % TAU               # clockwise from the east, as on the screen
    half = (Y < 0) if front else (Y >= 0)
    for t in range(CHUTE_TURNS):
        u = (a + t * TAU) / (CHUTE_TURNS * TAU)                  # 0 at the top
        bed = CHUTE_HIGH + (CHUTE_LOW - CHUTE_HIGH) * u
        on = half & (r > CHUTE_R - 9) & (r < CHUTE_R + 9)
        m.fill(on & (Z > bed - 3) & (Z <= bed), "steel2")
        m.fill(on & (Z > bed - 1) & (Z <= bed), "ad_navy")
        m.fill(on & (np.abs(r - CHUTE_R) < 1) & (Z > bed - 1) & (Z <= bed) & (np.floor(a * 14) % 2 == 0), "ad_cyan")
        for q in (CHUTE_R - 8.5, CHUTE_R + 8.5):
            wall = half & (np.abs(r - q) < 1) & (Z > bed - 3) & (Z <= bed + 4)
            m.fill(wall, "ad_orange")
            m.fill(wall & (np.floor(a * 9) % 4 == 0), "ad_cream")
            m.fill(wall & (Z > bed + 3), "corv_gold2")
    for k in range(6):                                           # what holds it up
        t = (k + 0.5) * TAU / 6
        x, y = math.cos(t) * (CHUTE_R + 9), -math.sin(t) * (CHUTE_R + 9)
        if (y < 0) != front:
            continue
        top = CHUTE_HIGH + (CHUTE_LOW - CHUTE_HIGH) * t / (CHUTE_TURNS * TAU)
        m.fill((np.hypot(X - x, Y - y) < 1.8) & (Z < top + 4), "oru_indigo")
        m.fill((np.hypot(X - x, Y - y) < 2.6) & (Z >= top + 3) & (Z < top + 6), "neon_amber")
    return m


def chute_back():
    return _chute(False)


def chute_front():
    return _chute(True)


def chute_tower():
    """The lift in the middle: open sides, a lit shaft, a bell on the roof."""
    m = V.Model(36, 36, 112)
    X, Y, Z = grid(m)
    slab(m, -12, -12, 0, 12, 12, 8, "oru_indigo", 2)
    for x in (-10, 10):
        for y in (-10, 10):
            m.box(x - 1.5, y - 1.5, 8, x + 1.5, y + 1.5, 94, "steel2")
    for z in range(20, 94, 18):
        m.fill((np.abs(X) < 12) & (np.abs(Y) < 12) & ((np.abs(X) > 9) | (np.abs(Y) > 9)) & (np.abs(Z - z) < 1), "ad_orange")
    m.box(-8, 9, 8, 8, 10, 92, "ad_navy")                        # its back wall, a light down it
    m.box(-1, 8, 10, 1, 9, 90, "neon_amber")
    slab(m, -15, -15, 92, 15, 15, 95, "ad_orange", 3)
    slab(m, -13, -13, 95, 13, 13, 97, "ad_silver", 3)
    r = np.hypot(X, Y)
    m.fill((r < 7 - (Z - 97) * 0.25) & (Z >= 97) & (Z < 106), "corv_gold2")
    m.fill((r < 8) & (Z >= 97) & (Z < 99), "corv_gold")
    m.ellipsoid((0, 0, 107), (2, 2, 2), "neon_amber")
    return m


MODELS = {"vx_wo_" + f.__name__: f for f in (
    quench_floor, quench_kiln, quench_arms, quench_bar, quench_bar_hot, quench_bar_cool, quench_puff,
    lift_shaft, lift_front, lift_frame, lift_sheave, lift_sheave_f1, lift_sheave_f2, lift_cage, lift_rope,
    chute_base, chute_back, chute_front, chute_tower)}
