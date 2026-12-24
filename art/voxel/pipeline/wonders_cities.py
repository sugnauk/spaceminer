"""Galaxy at Large: the WONDERS of the capitals that are machines, water and
gardens (see wonders.py, which exports these with the rest).

| Model | What |
|---|---|
| vx_wo_quench_floor, _kiln, _arms, _bar (_hot, _cool), _puff | Anvilgate: a slow carousel that heats iron and dips it in a pool |
| vx_wo_lift_shaft, _front, _frame, _sheave (_f1, _f2), _cage, _rope | Shaftside: the first lift, its shaft and cage gone to garden |
| vx_wo_chute_base, _back, _front, _tower | Lanesend: a parcel lift and the spiral the crates ride down |
| vx_wo_harp_base, _arch, _s0 to _s6 (_lit) | Prism Reach: a bow of crystal strung with falling water |
| vx_wo_beacon_pool, _tower, _star (_f1) | Last Light: a lighthouse in a pool of stars |
| vx_wo_scales_pool, _post, _beam_0 to _6, _pan (_full), _stream, _spill | Port Mercato: a merchants' balance weighing water |
| vx_wo_hearth_bell, _fire_0 to _3, _banner_0 to _3, _spark | Bannerhold: a fire in a warship's engine bell |
| vx_wo_glass_bed, _f0 to _f3 (_open) | Smeltgate: flowers blown out of slag glass |
| vx_wo_stacks_yard, _0 to _4, _ring_0 to _3 | Ashport: five chimneys that blow smoke rings |
| vx_wo_gears_0 to _2 | Grindhollow: old mill gears turning on the floor, planted |
| vx_wo_yacht_pond, _a, _b, _c | Keelyard: a pond where toy yachts race |
"""
import math
import random

import numpy as np

import finer as F
import voxlib as V
from wonder_kit import GREENS, TAU, bloom, cut8, grid, limb, slab, trail, tuft, water_flower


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


# -------------------------------------------- Prism Reach: the rain harp

HARP_X = (0, 7, 14, 21, 28, 35, 42)                              # its strings, out from the middle


def _harp_top(x):
    return 98 * math.sqrt(1 - (x / 66.0) ** 2)


def _shard(m, a, b, r, c, lit):
    """A six-sided crystal from a to its point b."""
    X, Y, Z = m._grid()
    a, b = np.asarray(a, float), np.asarray(b, float)
    v = b - a
    L = float(np.linalg.norm(v))
    v = v / L
    e = np.cross(v, (0, 1, 0))
    e = e / max(np.linalg.norm(e), 1e-6)
    f = np.cross(v, e)
    px, py, pz = X - a[0], Y - a[1], Z - a[2]
    t = px * v[0] + py * v[1] + pz * v[2]
    u, w = px * e[0] + py * e[1] + pz * e[2], px * f[0] + py * f[1] + pz * f[2]
    q = np.maximum(np.abs(u), np.abs(u) * 0.5 + np.abs(w) * 0.866)
    on = (t > 0) & (t < L) & (q < r * np.minimum(1, (L - t) / (L * 0.3)))
    m.fill(on, c)
    m.fill(on & (w > r * 0.25), lit)
    m.fill(on & (np.abs(u) < 0.6) & (w > 0) & (t > L * 0.72), "ad_ice")


def harp_base():
    """Its pool, in pale cut stone, crystals coming up through the rim."""
    m = V.Model(176, 104, 40)
    X, Y, Z = grid(m)
    rnd = random.Random(11)
    o = np.hypot(X / 80.0, Y / 44.0)
    a = np.arctan2(Y / 44.0, X / 80.0)
    m.fill((o < 1) & (Z < 3), "oru_indigo")
    m.fill((o < 0.95) & (Z < 8), "oru_stone3")
    m.fill((o < 0.95) & (Z >= 1) & (Z < 7) & (np.abs((a / TAU * 40) % 1 - 0.5) < 0.05), "oru_indigo")
    m.fill((o < 0.97) & (Z >= 6) & (Z < 8), "ter_rego1")
    m.fill((o < 0.96) & (o > 0.93) & (Z >= 4) & (Z < 5), "ad_lilac")
    m.fill((o < 0.86) & (Z >= 4), 0)
    m.fill((o < 0.86) & (Z >= 3) & (Z < 6), "liq_violet")
    for k in range(26):
        t = rnd.uniform(0, TAU)
        if -2.2 < (t if t < math.pi else t - TAU) < -0.9:        # the front stays open
            continue
        x, y, h = math.cos(t) * 75, math.sin(t) * 41, rnd.uniform(8, 24)
        c = rnd.choice((("ad_violet", "ad_lilac"), ("ad_blue", "ad_sky"), ("ad_teal", "ad_cyan")))
        _shard(m, (x, y, 4), (x + rnd.uniform(-5, 5), y + rnd.uniform(-3, 3), 6 + h), rnd.uniform(2.2, 4), *c)
    return m


def harp_arch():
    """The bow: crystals grown end to end over the water."""
    m = V.Model(144, 26, 111)
    rnd = random.Random(21)
    pts = [(-math.cos(t) * 66, 98 * math.sin(t)) for t in np.linspace(0.0, math.pi, 15)]
    for k, (p, q) in enumerate(zip(pts, pts[1:])):
        c = (("ad_violet", "ad_lilac"), ("ad_blue", "ad_sky"), ("ad_violet", "ad_pink"))[k % 3]
        d = (q[0] - p[0], q[1] - p[1])
        r = 6.4 - 2.2 * math.sin(k / 13.0 * math.pi)
        _shard(m, (p[0] - d[0] * 0.3, 0, p[1] - d[1] * 0.3), (q[0] + d[0] * 0.5, 0, q[1] + d[1] * 0.5), r, *c)
        for _ in range(2):                                       # side shoots, up and out
            n = math.hypot(p[0], p[1]) or 1
            L = rnd.uniform(5, 13)
            _shard(m, (p[0], 0, p[1]), (p[0] + p[0] / n * L + rnd.uniform(-3, 3), rnd.uniform(-7, 7), min(108, p[1] + p[1] / n * L + 2)), rnd.uniform(1.8, 2.8), *c)
    return m


def _string(k, lit):
    top = int(_harp_top(HARP_X[k])) - 5
    m = V.Model(6, 6, top + 2)
    m.box(-1, -1, 5, 1, 1, top, "ad_ice" if lit else "liq_coolant")
    if lit:
        m.box(-3, -1, 5, 3, 1, 6, "ad_white")
        m.box(-1, -3, 5, 1, 3, 6, "ad_white")
    return m


# ------------------------------------------- Last Light: the lighthouse


def beacon_pool():
    """A round black pool with the sky in it, a jetty, and the rock the
    lighthouse stands on."""
    m = V.Model(156, 124, 24)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 6, 13)
    rnd = random.Random(13)
    o = np.hypot(X / 74.0, Y / 58.0)
    a = np.arctan2(Y / 58.0, X / 74.0)
    m.fill((o < 1) & (Z < 2), "oru_indigo")
    m.fill((o < 0.96) & (Z < 7), "ad_navy")
    m.fill((o < 0.97) & (Z >= 5) & (Z < 7), "steel2")
    m.fill((o < 0.97) & (Z >= 5) & (Z < 7) & (np.abs((a / TAU * 32) % 1 - 0.5) < 0.06), "umbra_black")
    m.fill((o < 0.9) & (Z >= 3), 0)
    m.fill((o < 0.9) & (Z >= 2) & (Z < 5), "liq_river")
    d = np.hypot(X / 25.0, (Y - 8) / 21.0) + (n - 0.5) * 0.5
    rock = (d < 1) & (Z < 15 * np.clip(1.25 - d, 0, 1) ** 0.6 + (n - 0.5) * 4) & (Z >= 2)
    m.fill(rock, "oru_stone3")
    m.fill(rock & (n > 0.55), "oru_stone")
    for _ in range(10):
        t = rnd.uniform(0, TAU)
        tuft(m, rnd, math.cos(t) * 19, 8 + math.sin(t) * 15, 8, rnd.uniform(4, 8), 4)
    for y in range(-54, -10, 3):                                 # the jetty from the front of the pool to its door
        m.box(-5, y, 7, 5, y + 2, 8, "wood_warm")
    for y in (-50, -34, -18):
        for x in (-6, 5):
            m.box(x, y, 2, x + 1, y + 1, 13, "wood_warm2")
            m.box(x, y, 13, x + 1, y + 1, 15, "neon_amber")
    return m


def beacon_tower():
    m = V.Model(44, 44, 120)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    w = 13.5 - 5.0 * np.clip(Z / 84.0, 0, 1) ** 0.8
    body = (r < w) & (Z < 84)
    m.fill(body, "ad_cream")
    m.fill(body & (((Z + a / TAU * 30) % 30) < 13), "ad_teal")
    m.fill((r < 15) & (Z < 4), "oru_stone3")
    m.box(-4, -15, 3, 4, -9, 16, "wood_warm2")
    m.box(-3, -16, 4, 3, -14, 14, "neon_amber")
    m.box(-4, -16, 14, 4, -13, 16, "corv_gold2")
    for z in (34, 58):
        m.box(-2, -14, z, 2, -5, z + 7, "neon_amber")
        m.g[(np.abs(X) < 2.2) & (Y < -(13.5 - 5.0 * (z / 84.0) ** 0.8) - 0.5) & (np.abs(Z - z - 3) < 5)] = 0
    m.fill((r < 14) & (Z >= 82) & (Z < 85), "oru_indigo")        # the gallery
    m.fill((r < 14) & (r > 12.6) & ((np.floor(a * 7) % 2 == 0) | (Z >= 90)) & (Z >= 85) & (Z < 92), "corv_gold2")
    m.fill((r < 7) & (Z >= 85) & (Z < 102), "fire_yellow")       # the lamp
    m.fill((r < 7.6) & (r > 6) & (np.abs(np.sin(a * 4)) < 0.2) & (Z >= 85) & (Z < 102), "oru_indigo")
    m.fill((r < 10 - (Z - 102) * 0.75) & (Z >= 102) & (Z < 115), "ad_teal")
    m.fill((r < 10.5) & (Z >= 101) & (Z < 103), "corv_gold2")
    m.fill((r < 1) & (Z >= 113), "corv_gold2")
    return m


def beacon_star():
    m = V.Model(6, 6, 3)
    m.box(-1, -1, 0, 1, 1, 1, "ad_white")
    return m


def beacon_star_f1():
    m = V.Model(6, 6, 3)
    m.box(-1, -1, 0, 1, 1, 1, "ad_white")
    m.box(-2, 0, 0, 2, 0.6, 1, "ad_ice")
    m.box(0, -2, 0, 0.6, 2, 1, "ad_ice")
    return m


# ------------------------------------------ Port Mercato: the water scales

SCALE_ARM, SCALE_Z, SCALE_F = 46, 88, 7                          # half the beam, its pivot, pictures from tilt to tilt


def scales_pool():
    """A merchants' well: tiled in the market's blue and cream, coins on the
    bottom, a standpipe at each end."""
    m = V.Model(172, 108, 92)
    X, Y, Z = grid(m)
    rnd = random.Random(15)
    m.fill(cut8(X, Y, 78, 48, 22) & (Z < 2), "oru_indigo")
    wall = cut8(X, Y, 74, 44, 20) & (Z < 9)
    m.fill(wall, "ad_navy")
    tile = (np.floor(X / 5) + np.floor(Y / 5) + np.floor(Z / 4)) % 2 == 0
    m.fill(wall & tile & (Z >= 2) & (Z < 8), "ad_blue")
    m.fill(wall & (Z >= 7), "ter_rego1")
    m.fill(cut8(X, Y, 74, 44, 20) & ~cut8(X, Y, 72, 42, 19.4) & (Z >= 7) & (Z < 9), "corv_gold2")
    m.fill(cut8(X, Y, 67, 37, 17) & (Z >= 4), 0)
    m.fill(cut8(X, Y, 67, 37, 17) & (Z >= 3) & (Z < 6), "liq_lit")
    for _ in range(46):
        x, y = rnd.gauss(0, 30), rnd.uniform(-34, 30)
        if abs(x) < 60 and abs(x) + abs(y) < 84:
            m.box(x, y, 5, x + 1.5, y + 1.5, 6, "corv_gold")
    m.fill(((X / 13.0) ** 2 + (Y / 11.0) ** 2 < 1) & (Z < 12), "ad_navy")
    m.fill(((X / 13.0) ** 2 + (Y / 11.0) ** 2 < 1) & (Z >= 11) & (Z < 13), "corv_gold2")
    for s in (-1, 1):                                            # the standpipes, bent over
        x = s * 70
        m.fill((np.hypot(X - x, Y - 14) < 3) & (Z < 84), "copper")
        for z in (12, 44, 76):
            m.fill((np.hypot(X - x, Y - 14) < 4) & (np.abs(Z - z) < 1.5), "corv_gold2")
        limb(m, (x, 14, 84), (s * 62, 9, 88), 3, 3, "copper")
        limb(m, (s * 62, 9, 88), (s * 47, 1, 85), 3, 2.6, "copper")
        m.fill((np.hypot(X - s * 47, Y - 1) < 3.6) & (Z >= 79) & (Z < 83), "corv_gold2")
        for k in range(9):
            tuft(m, rnd, x + rnd.uniform(-3, 3), 14 + rnd.uniform(-8, 6), 9, rnd.uniform(5, 10), 5)
        for k in range(5):
            trail(m, rnd, s * (50 + 5 * k), -44 + 5 * k * 0.9, 8, rnd.uniform(0, 4))
    return m


def scales_post():
    m = V.Model(28, 24, 112)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    m.fill((r < 5.5 - Z * 0.022) & (Z < 90), "ad_navy")
    for z in (2, 30, 58, 84):
        m.fill((r < 7 - z * 0.022) & (np.abs(Z - z) < 1.6), "corv_gold2")
    m.fill((np.hypot(X, Z - 88) < 7) & (np.abs(Y) < 6), "corv_gold2")
    m.fill((np.hypot(X, Z - 88) < 4) & (Y < -4) & (Y > -8), "neon_amber")
    m.fill((r < 4 - (Z - 95) * 0.3) & (Z >= 94) & (Z < 104), "corv_gold")
    m.ellipsoid((0, 0, 105), (2.6, 2.6, 2.6), "neon_amber")
    return m


def _scales_beam(f):
    m = V.Model(108, 8, 40)
    a = (f - (SCALE_F - 1) / 2.0) / ((SCALE_F - 1) / 2.0) * 0.26
    e = np.array((math.cos(a) * SCALE_ARM, math.sin(a) * SCALE_ARM))
    limb(m, (-e[0], 0, 20 - e[1]), (0, 0, 20), 1.7, 3.0, "corv_gold2")
    limb(m, (0, 0, 20), (e[0], 0, 20 + e[1]), 3.0, 1.7, "corv_gold2")
    n = np.array((-math.sin(a), math.cos(a))) * 6
    limb(m, (-e[0] * 0.8, 0, 20 - e[1] * 0.8), (n[0], 0, 20 + n[1]), 0.9, 0.9, "copper")
    limb(m, (e[0] * 0.8, 0, 20 + e[1] * 0.8), (n[0], 0, 20 + n[1]), 0.9, 0.9, "copper")
    for s in (-1, 1):
        m.ellipsoid((s * e[0], 0, 20 + s * e[1]), (3, 3, 3), "corv_gold")
    return m


def _scales_pan(full):
    m = V.Model(44, 36, 40)
    X, Y, Z = grid(m)
    r = np.hypot(X / 19.0, Y / 15.0)
    bowl = (r < 1) & (Z < 8) & (Z > 8 * r ** 3 - 1)
    m.fill(bowl & (Z < 8), "corv_gold2")
    m.fill(((r < 0.86) & (Z >= 3 + 4 * r ** 3)) & (Z < 9), 0)
    if full:
        m.fill((r < 0.88) & (Z >= 3 + 3 * r ** 3) & (Z < 7), "liq_lit")
    else:
        m.fill((r < 0.7) & (Z >= 3 + 3 * r ** 3) & (Z < 5), "liq_lit")
    for t in (0.5, 2.6, 4.7):
        limb(m, (math.cos(t) * 17.5, math.sin(t) * 13.8, 7), (0, 0, 38), 0.7, 0.7, "corv_gold")
    return m


def scales_pan():
    return _scales_pan(False)


def scales_pan_full():
    return _scales_pan(True)


def scales_stream():
    m = V.Model(8, 8, 40)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X, Y) < 1.9) & (Z < 38), "liq_coolant")
    return m


def scales_spill():
    """What runs over the low pan's lip into the pool."""
    m = V.Model(40, 8, 26)
    X, Y, Z = grid(m)
    m.fill((np.abs(Y) < 1.2) & (np.abs(X) < 15) & ((np.floor(X / 3) % 3) != 0) & (Z < 24), "liq_coolant")
    m.fill((np.abs(Y + 1.5) < 1.6) & (np.abs(X) < 16) & ((np.floor(X / 2) % 3) != 0) & (Z < 1), "ad_sky")
    return m


# ------------------------------------------ Bannerhold: the engine hearth


def hearth_bell():
    """The bell of a warship's engine, turned up to the sky for a fire, and
    benches of hull plate round it."""
    m = V.Model(160, 124, 36)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 5, 17)
    o = np.hypot(X / 76.0, Y / 59.0)
    a = np.arctan2(Y, X)
    m.fill((o < 1) & (Z < 1), "deck2")
    m.fill((o < 1) & (Z < 1) & ((np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0)), "umbra_black")
    m.fill((o < 1) & (o > 0.965) & (Z < 2), "rusty")
    m.fill((o < 0.55 + (n - 0.5) * 0.3) & (Z < 1), "soot")
    r = np.hypot(X, Y * 1.0)
    w = 14 + 14 * (np.clip(Z, 0, 30) / 30.0) ** 0.6
    bell = (r < w) & (Z < 30)
    m.fill(bell, "steel2")
    m.fill(bell & (Z > 8) & (Z < 14), "ad_rust")                 # colours the heat left in the metal
    m.fill(bell & (Z >= 14) & (Z < 18), "corv_gold2")
    m.fill(bell & (Z >= 18) & (Z < 22), "ad_violet")
    m.fill(bell & (Z >= 22) & (Z < 25), "ad_navy")
    m.fill((r < w + 1.4) & (Z < 30) & (np.abs(np.sin(a * 9)) < 0.12), "opt_iron")
    for z in (3, 27):
        m.fill((r < w + 2) & (np.abs(Z - z) < 1.6), "opt_iron2")
    m.fill((r < 25) & (Z >= 20), 0)
    m.fill((r < 25) & (Z >= 18) & (Z < 21), "soot")
    m.fill((r < 24) & (Z >= 18) & (Z < 22) & (n > 0.5), "ember")
    for t0, t1 in ((0.12, 0.88), (2.26, 3.02), (3.5, 4.2), (5.2, 5.92)):         # benches
        q = np.hypot(X / 60.0, Y / 45.0)
        b = np.arctan2(Y / 45.0, X / 60.0) % TAU
        seat = (np.abs(q - 1) < 0.1) & (b > t0) & (b < t1)
        m.fill(seat & (Z >= 5) & (Z < 8), "steel2")
        m.fill(seat & (Z >= 7) & (Z < 8) & (np.abs(q - 1) < 0.07), "ad_maroon")
        m.fill(seat & (Z < 5) & ((np.floor(b * 14) % 5) == 0), "opt_iron2")
    for x, y in ((-46, -36), (-41, -38)):                        # boots put out to dry
        m.box(x - 1.5, y - 2, 1, x + 1.5, y + 3, 3, "wood_warm2")
        m.box(x - 1.5, y + 1, 3, x + 1.5, y + 3, 7, "wood_warm2")
        m.box(x - 1.5, y + 1, 6, x + 1.5, y + 3, 7, "ad_cream")
    return m


def _flames(f):
    """Tongues of fire, each on its own clock, red at the edge."""
    m = V.Model(50, 42, 56)
    X, Y, Z = grid(m)
    rnd = random.Random(30)
    heart = []
    for k in range(11):
        t = k * 2.4
        q = 0 if k == 0 else rnd.uniform(9, 17)
        ph = f * TAU / 4 + k * 1.7
        h = (46 if k == 0 else rnd.uniform(16, 36)) * (1 + 0.18 * math.sin(ph))
        cx, cy = math.cos(t) * q, math.sin(t) * q * 0.8
        z = np.clip(Z / h, 0, 1)
        bx = cx + 4.5 * z * np.sin(z * 5 - ph)
        rr = (6.5 if k == 0 else 4.4) * (1 - z) ** 0.8 * (0.8 + 0.5 * np.sin(np.clip(z * 3, 0, math.pi)))
        d = np.hypot(X - bx, Y - cy)
        m.fill((d < rr) & (Z < h), "ad_red" if k % 3 == 1 else "fire_orange")
        m.fill((d < rr * 0.72) & (Z < h * 0.8), "fire_orange")
        heart.append((d < rr * 0.5) & (Z < h * 0.5))
    for on in heart:
        m.fill(on, "fire_yellow")
    return m


def _hearth_banner(f):
    """A war banner on a pole, the wind in it."""
    m = V.Model(40, 14, 92)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X + 15, Y) < 1.5) & (Z < 88), "corv_gold2")
    m.fill((np.hypot(X + 15, Y) < 4.5) & (Z < 4), "opt_iron2")
    m.ellipsoid((-15, 0, 89), (2.4, 2.4, 2.4), "neon_amber")
    m.box(-15, -1, 82, 14, 1, 84, "corv_gold2")
    y = np.sin((82 - Z) * 0.13 - f * TAU / 4) * 3.4 * np.clip((82 - Z) / 40.0, 0, 1)
    cloth = (np.abs(Y - y) < 1.0) & (X > -13) & (X < 13) & (Z < 82) & (Z > 34 + 10 * np.abs(X) / 13.0 * -1 + 10)
    m.fill(cloth, "ad_red")
    m.fill(cloth & (np.abs(X) > 10.5), "ad_yellow")
    m.fill(cloth & (np.abs(Z - 62 - np.abs(X) * 0.9) < 2.6) & (np.abs(X) < 9), "ad_cream")
    m.fill(cloth & (np.abs(Z - 54 - np.abs(X) * 0.9) < 1.6) & (np.abs(X) < 9), "ad_cream")
    return m


def hearth_spark():
    m = V.Model(4, 4, 4)
    m.box(-0.5, -0.5, 1, 0.5, 0.5, 2, "fire_yellow")
    return m


# ----------------------------------------- Smeltgate: the glass garden


def glass_bed():
    """A mound of black slag glass in three steps, cracks still warm in it."""
    m = V.Model(164, 112, 30)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 9, 41)[:, :, :1]
    n1 = F.noise3(m.g.shape, 3, 42)[:, :, :1]
    d = np.hypot(X / 78.0, Y / 52.0) + (n - 0.5) * 0.34
    top = np.where(d < 0.34, 24, np.where(d < 0.62, 16, np.where(d < 0.92, 8, 0)))
    on = Z < top
    m.fill(on, "umbra_black2")
    m.fill(on & (n1 > 0.6), "ad_night")
    m.fill(on & (Z > top - 2), "ad_coal")
    m.fill(on & (Z > top - 1) & (n1 > 0.56), "ad_night")
    m.fill(on & (Z > top - 1) & (np.abs(n1 - 0.5) < 0.012), "ember")
    m.fill(on & (Z < 2), "opt_iron2")
    return m


GLASS = (("ad_coral", "ad_yellow"), ("ad_teal", "ad_ice"), ("ad_violet", "ad_pink"), ("ad_blue", "ad_sky"))


def _glass_flower(k, wide):
    """A blown flower on a glass stem: a trumpet that flares open."""
    m = V.Model(30, 30, 46)
    X, Y, Z = grid(m)
    c, lit = GLASS[k]
    h = 28 - k * 3
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((np.hypot(X - np.sin(Z * 0.16), Y) < 1.1) & (Z < h), "ad_teal" if k != 1 else "ad_green")
    for s in (-1, 1):
        limb(m, (0, 0, 5 + 3 * s), (s * 6, -2, 13 + 3 * s), 1.4, 0.6, "ad_green")
    t = np.clip((Z - h) / 13.0, 0, 1)
    flare = 1.6 + (11.0 if wide else 5.0) * t ** (1.6 if wide else 0.9)
    edge = flare * (1 + 0.16 * np.cos(a * 6))
    cup = (r < edge) & (r > edge - 1.8) & (Z >= h) & (Z < h + 13)
    m.fill(cup, c)
    m.fill(cup & (t > 0.72), lit)
    m.fill((r < 1.6) & (Z >= h) & (Z < h + 9), "neon_amber")
    return m


# ----------------------------------------- Ashport: the smoke-ring stacks

STACKS = ((-56, 4, 58, 9), (-30, 12, 84, 11), (0, 14, 96, 12), (30, 12, 70, 10), (55, 3, 46, 8))     # x, y, height, thickness


def stacks_yard():
    """A brick yard with a low wall, coal beds gone to garden and a bench."""
    m = V.Model(160, 92, 22)
    X, Y, Z = grid(m)
    rnd = random.Random(44)
    m.fill((np.abs(X) < 76) & (np.abs(Y) < 42) & (Z < 2), "ad_maroon")
    m.fill((np.abs(X) < 76) & (np.abs(Y) < 42) & (Z >= 1) & (Z < 2) & (((np.floor(Y / 4) % 2) * 4 + np.floor(X)) % 8 < 1), "umbra_black")
    m.fill((np.abs(X) < 76) & (np.abs(Y) < 42) & (Z >= 1) & (Z < 2) & (np.floor(Y) % 4 == 0), "umbra_black")
    edge = (np.abs(X) < 76) & (np.abs(Y) < 42) & ((np.abs(X) > 72) | (np.abs(Y) > 38)) & ~((Y < 0) & (np.abs(X) < 20))
    m.fill(edge & (Z < 8), "ad_rust")
    m.fill(edge & (Z < 8) & ((Z % 4) < 1), "ad_maroon")
    m.fill(edge & (Z >= 7) & (Z < 9), "steel2")
    m.box(-70, -4, 2, 70, 26, 5, "rusty")
    m.box(-68, -2, 4, 68, 24, 6, "ad_bark")
    for _ in range(60):
        tuft(m, rnd, rnd.uniform(-66, 66), rnd.uniform(-1, 20), 5, rnd.uniform(4, 9), 5)
    for _ in range(24):
        bloom(m, rnd.uniform(-64, 64), rnd.uniform(-1, 6), 5, rnd.randint(8, 13), rnd.choice(("ad_yellow", "ad_coral", "ad_cream")))
    for x in (-46, 34):
        m.box(x, -28, 6, x + 24, -20, 8, "wood_warm")
        for q in (x + 2, x + 20):
            m.box(q, -27, 2, q + 2, -21, 6, "opt_iron")
    return m


def _stack(k):
    _x, _y, h, r0 = STACKS[k]
    m = V.Model(2 * r0 + 8, 2 * r0 + 8, h + 4)
    X, Y, Z = grid(m)
    a = np.arctan2(Y, X)
    r = np.hypot(X, Y) if k % 2 == 0 else np.maximum(np.maximum(np.abs(X), np.abs(Y)), (np.abs(X) + np.abs(Y)) * 0.72)
    w = r0 * (1 - 0.28 * Z / h)
    body = (r < w) & (Z < h)
    row = np.floor(Z / 4)
    m.fill(body, ("ad_rust", "ad_maroon", "ad_rust", "ad_brown", "ad_maroon")[k])
    m.fill(body & (((a / TAU * 14 + row * 0.5) % 1) < 0.5) & (row % 3 != 0), ("ad_maroon", "ad_rust", "ad_brown", "ad_rust", "ad_brown")[k])
    m.fill(body & ((Z % 12) < 0.9), "umbra_black")
    band = ("ad_teal", "ad_cream", "corv_gold2", "ad_blue", "ad_yellow")[k]
    for z in (h * 0.3, h * 0.62, h - 9):
        m.fill((r < w + 1) & (np.abs(Z - z) < 2), band)
    m.fill((r < w + 2.4) & (Z >= h - 5) & (Z < h), "steel2")
    m.fill((r < w - 1.6) & (Z >= h - 4), 0)
    m.fill((r < w - 1.6) & (Z >= h - 6) & (Z < h - 4), "ember")
    m.box(-2, -r0 - 1, 6, 2, -r0 + 4, 13, "opt_iron2")
    m.box(-1.4, -r0 - 1.6, 7, 1.4, -r0, 11, "neon_amber")
    return m


def _smoke(k):
    """A ring of smoke, wider and thinner as it goes up."""
    R, w = ((7, 2.8), (10, 2.6), (13, 2.0), (16, 1.4))[k]
    m = V.Model(38, 38, 9)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 4, 45 + k)
    d = np.hypot(np.hypot(X, Y) - R, Z - 4)
    m.fill(d < w * (0.7 + 0.6 * n), "ad_silver")
    m.fill((d < w * (0.7 + 0.6 * n)) & (Z > 4.4), "ad_white" if k < 2 else "ad_silver")
    m.fill((d < w * (0.7 + 0.6 * n)) & (n > 0.62) & (k > 1), 0)
    return m


# -------------------------------------------- Grindhollow: the gear garden

GEARS = ((54, 18), (36, 12), (24, 8))                            # radius and teeth; art/wonders.gd meshes them


def _gear(k):
    """A wheel out of the old mill, flat on the floor, planted."""
    R, teeth = GEARS[k]
    m = V.Model(2 * R + 14, 2 * R + 14, 54 if k == 0 else 26)
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 3, 50 + k)
    rnd = random.Random(50 + k)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    tooth = np.cos(a * teeth)
    rim = R - 3 + 6 * np.clip(tooth * 2.2, -0.5, 1)
    m.fill((r < rim) & (Z < 7), ("rusty", "corv_gold2", "steel2")[k])
    m.fill((r < rim) & (Z < 7) & (Z > 5) & (r > R - 5), ("corv_gold2", "rusty", "corv_gold2")[k])
    m.fill((r < rim) & (Z < 2), "umbra_black")
    m.fill((r < R - 8) & (Z >= 5), 0)
    m.fill((r < R - 8) & (r > R * 0.26) & (Z >= 4) & (Z < 6), "ad_bark" if k != 1 else "liq_lit")
    for i in range((6, 5, 4)[k]):
        q = i * TAU / (6, 5, 4)[k]
        u, w = X * math.cos(q) + Y * math.sin(q), np.abs(-X * math.sin(q) + Y * math.cos(q))
        m.fill((u > 0) & (u < R - 6) & (w < 2.4) & (Z >= 3) & (Z < 7), ("rusty", "corv_gold2", "steel2")[k])
        m.box(math.cos(q) * (R - 5) - 1, math.sin(q) * (R - 5) - 1, 7, math.cos(q) * (R - 5) + 1, math.sin(q) * (R - 5) + 1, 9, "neon_amber")
    m.fill((r < R * 0.28) & (Z < 9), "opt_iron2")
    m.fill((r < R * 0.24) & (Z >= 8) & (Z < 10), "corv_gold2")
    if k == 1:                                                   # one is a pond
        for i in range(5):
            q = (i + 0.5) * TAU / 5
            x, y = math.cos(q) * 19, math.sin(q) * 19
            m.fill((np.hypot(X - x, Y - y) < 3.4) & (Z >= 5) & (Z < 7) & ~((X > x) & (np.abs(Y - y) < 0.8)), "ad_green")
            if i % 2 == 0:
                water_flower(m, x, y, 7, "ad_pink", 0.8)
    else:
        for _ in range(70 if k == 0 else 16):
            q, u = rnd.uniform(0, TAU), rnd.uniform(R * 0.34, R - 10)
            tuft(m, rnd, math.cos(q) * u, math.sin(q) * u, 5, rnd.uniform(4, 9), 4)
        for _ in range(34 if k == 0 else 10):
            q, u = rnd.uniform(0, TAU), rnd.uniform(R * 0.34, R - 10)
            bloom(m, math.cos(q) * u, math.sin(q) * u, 5, rnd.randint(9, 14), rnd.choice(("ad_yellow", "ad_cream", "ad_sky", "ad_coral")))
    if k == 0:                                                   # and one has the tree
        limb(m, (0, 0, 8), (2, 1, 26), 3.4, 2.4, "bark")
        for c, rr in (((3, 0, 36), 12), ((-10, 4, 32), 9), ((13, -4, 31), 8.5), ((0, -9, 30), 8)):
            dz = (Z - c[2]) / (rr * 0.8)
            q = ((X - c[0]) / rr) ** 2 + ((Y - c[1]) / rr) ** 2 + dz ** 2 + (n - 0.5) * 1.1
            m.fill(q < 1, "ad_orange")
            m.fill((q < 1) & (dz < 0), "ad_rust")
            m.fill((q < 1) & (dz > 0.35) & (n > 0.5), "ad_yellow")
    return m


# ------------------------------------------- Keelyard: the yacht pond


def yacht_pond():
    """A pond shaped like a bean, a kerb of ship's plank round it, a small
    harbour in the bay and buoys to race about."""
    m = V.Model(184, 118, 26)
    X, Y, Z = grid(m)
    rnd = random.Random(61)

    def bean(g):
        a = np.hypot((X + 34) / (48 + g), (Y + 4) / (44 + g))
        b = np.hypot((X - 38) / (46 + g), (Y - 6) / (42 + g))
        c = np.hypot(X / (46 + g), (Y - 12) / (32 + g))
        return np.minimum(np.minimum(a, b), c) < 1
    m.fill(bean(6) & (Z < 2), "oru_indigo")
    m.fill(bean(3) & (Z < 7), "wood_warm2")
    m.fill(bean(4) & (Z >= 5) & (Z < 7), "wood_warm")
    m.fill(bean(4) & (Z >= 5) & (Z < 7) & (np.floor(X) % 9 == 0), "wood_warm2")
    m.fill(bean(4) & ~bean(3) & (Z >= 3) & (Z < 4), "corv_gold2")
    m.fill(bean(-2) & (Z >= 3), 0)
    m.fill(bean(-2) & (Z >= 2) & (Z < 5), "liq_lit")
    for y in range(-46, -24, 3):                                 # the harbour: a jetty, a crane no taller than you
        m.box(3, y, 5, 11, y + 2, 7, "wood_warm")
    for y in (-42, -28):
        for x in (2, 11):
            m.box(x, y, 2, x + 1, y + 1, 11, "wood_warm2")
    m.box(5, -36, 7, 9, -32, 9, "steel2")
    limb(m, (7, -34, 8), (7, -34, 20), 1.2, 1.2, "ad_red")
    limb(m, (7, -34, 20), (-5, -32, 24), 1.0, 0.8, "ad_red")
    m.box(-5, -32, 14, -4.4, -31.4, 23, "steel")
    for x, y in ((-52, 2), (58, 6), (2, 16)):                    # the marks they turn at
        m.ellipsoid((x, y, 6), (3, 3, 2.4), "ad_red")
        m.box(x - 0.5, y - 0.5, 8, x + 0.5, y + 0.5, 13, "ad_cream")
        m.box(x - 1, y - 1, 13, x + 1, y + 1, 15, "neon_amber")
    for t in np.linspace(0.3, 2.9, 24):                          # reeds along the back
        x, y = math.cos(t) * 82, 4 + math.sin(t) * 42
        if abs(x) < 86:
            tuft(m, rnd, x, y, 6, rnd.uniform(6, 13), 4)
    return m


def _yacht(sail, trim):
    m = F.Model(20, 9, 26)
    X, Y, Z = grid(m)
    w = 3.2 * np.clip(1 - np.clip(X / 9.5, 0, 1) ** 2, 0, 1)
    m.fill((np.abs(Y) < w * (0.6 + 0.1 * Z)) & (X > -8.5) & (Z < 4), trim)
    m.fill((np.abs(Y) < w * 0.75) & (X > -7.5) & (Z >= 3.5) & (Z < 4), "wood_warm")
    m.box(-0.3, -0.3, 3, 0.3, 0.3, 24, "wood_warm2")
    m.fill((np.abs(Y - 0.6 * np.sin(np.clip(-X / 8, 0, 1) * 3)) < 0.4) & (X < -0.4) & (X > -7.5 * (1 - (Z - 5) / 18.0)) & (Z > 5) & (Z < 23), sail)
    m.fill((np.abs(Y - 0.4) < 0.4) & (X > 0.6) & (X < 7.5 * (1 - (Z - 5) / 15.0)) & (Z > 5) & (Z < 20), "ad_cream")
    m.fill((np.abs(Y) < 0.5) & (X <= 0) & (X > -2.4) & (Z >= 23.5) & (Z < 25), trim)
    m.box(-7, -0.6, 4, -6, 0.6, 5, "neon_amber")
    return m


def yacht_a():
    return _yacht("ad_coral", "ad_navy")


def yacht_b():
    return _yacht("ad_sky", "ad_red")


def yacht_c():
    return _yacht("ad_yellow", "ad_teal")


MODELS = {"vx_wo_" + f.__name__: f for f in (
    quench_floor, quench_kiln, quench_arms, quench_bar, quench_bar_hot, quench_bar_cool, quench_puff,
    lift_shaft, lift_front, lift_frame, lift_sheave, lift_sheave_f1, lift_sheave_f2, lift_cage, lift_rope,
    chute_base, chute_back, chute_front, chute_tower,
    harp_base, harp_arch, beacon_pool, beacon_tower, beacon_star, beacon_star_f1,
    scales_pool, scales_post, scales_pan, scales_pan_full, scales_stream, scales_spill, hearth_bell, hearth_spark,
    glass_bed, stacks_yard, yacht_pond, yacht_a, yacht_b, yacht_c)}
for _k in range(4):
    MODELS["vx_wo_glass_f%d" % _k] = lambda k=_k: _glass_flower(k, False)
    MODELS["vx_wo_glass_f%d_open" % _k] = lambda k=_k: _glass_flower(k, True)
    MODELS["vx_wo_stacks_ring_%d" % _k] = lambda k=_k: _smoke(k)
for _k in range(len(STACKS)):
    MODELS["vx_wo_stacks_%d" % _k] = lambda k=_k: _stack(k)
for _k in range(len(GEARS)):
    MODELS["vx_wo_gears_%d" % _k] = lambda k=_k: _gear(k)
for _k in range(len(HARP_X)):
    MODELS["vx_wo_harp_s%d" % _k] = lambda k=_k: _string(k, False)
    MODELS["vx_wo_harp_s%d_lit" % _k] = lambda k=_k: _string(k, True)
for _k in range(SCALE_F):
    MODELS["vx_wo_scales_beam_%d" % _k] = lambda k=_k: _scales_beam(k)
for _k in range(4):
    MODELS["vx_wo_hearth_fire_%d" % _k] = lambda k=_k: _flames(k)
    MODELS["vx_wo_hearth_banner_%d" % _k] = lambda k=_k: _hearth_banner(k)
