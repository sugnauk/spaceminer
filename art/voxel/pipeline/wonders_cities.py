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
| vx_wo_stacks_plinth, _0 to _4, _ring_0 to _3 | Ashport: five chimneys on a stepped plinth, blowing smoke rings |
| vx_wo_gears_0 to _2 | Grindhollow: old mill gears turning on the floor, planted |
| vx_wo_yacht_pond, _a, _b, _c | Keelyard: a pond where toy yachts race |
| vx_wo_bells_frame, _0 to _7 (_l, _r) | Meridian: the bells of the colony ships |
| vx_wo_hover_pool, _isle, _rotor, _fall | Concordia: a garden held up by four rotors |
| vx_wo_tune_case, _drum_0 to _3 | Tollmarket: a music box as long as a cart |
| vx_wo_plot_beds, _spray, _lights | Lights-On: a dry fountain planted with vegetables |
| vx_wo_dig_pit, _arch, _rune_0 to _8 | Archfoot: an old gate, half dug out |
| vx_wo_dish_deck, _a, _b, _c | Earshot: dishes that turn together |
| vx_wo_choir_floor, _0 to _6 (_lit) | Thousandvoice: pillars of resin that sing in turn |
| vx_wo_mire_pool, _plant_0 to _5 | Kethmaw: a plant with a light at the end of each arm |
| vx_wo_maze_floor, _pane, _beam_0 to _7 | Prismhollow: turning mirrors handing one light round |
| vx_wo_bath_pool, _shell_0 to _3 | Warmcomb: warm water under a breathing shell |
| vx_wo_pact_steel, _shell, _table | Gatecomb: an arch half built and half grown, tea under it |
"""
import math
import random

import numpy as np

import finer as F
import voxlib as V
from wonder_kit import GREENS, TAU, Fine, bloom, crown, cut8, grid, limb, noise, slab, trail, tuft, water_flower


# ------------------------------------------------- Anvilgate: the quench


def quench_floor():
    """An eight-sided pool behind a kerb of brass and rust, as round the
    turntables near it, warm enough that things grow along it."""
    m = Fine(156, 124, 30)
    X, Y, Z = grid(m)
    rnd = random.Random(3)
    m.fill(cut8(X, Y, 76, 60, 32) & (Z < 1), "opt_iron2")
    m.fill(cut8(X, Y, 76, 60, 32) & (Z < 1) & ((np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0)), "umbra_black")
    m.fill(cut8(X, Y, 68, 52, 29) & (Z < 9), "opt_iron2")
    m.fill(cut8(X, Y, 68, 52, 29) & ~cut8(X, Y, 67, 51, 28.6) & (Z >= 3) & (Z < 4), "ad_orange")
    m.fill(cut8(X, Y, 69, 53, 29.4) & (Z >= 7) & (Z < 10), "rusty")
    m.fill(cut8(X, Y, 65, 49, 27.6) & (Z >= 9) & (Z < 10), "corv_gold2")
    m.fill(cut8(X, Y, 69, 53, 29.4) & (Z >= 1) & (Z < 9) & (np.abs(X % 23) < 0.5) & (Y < 0), "umbra_black")      # its plates
    m.fill(cut8(X, Y, 61, 45, 26) & (Z >= 5), 0)
    m.fill(cut8(X, Y, 61, 45, 26) & (Z >= 4) & (Z < 7), "liq_lit")
    for a in range(24):                                          # rivets down the kerb
        x = (a - 11.5) * 3.2
        m.dot(x, -52.2, 6, "corv_gold2", 0.7)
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
    m = Fine(54, 34, 70)
    X, Y, Z = grid(m)
    slab(m, -24, -14, 0, 24, 14, 8, "opt_iron2", 3)
    body = (np.hypot(X / 22.0, (Z - 8) / 30.0) < 1) & (np.abs(Y) < 12) & (Z >= 8)
    m.fill(body, "rusty")
    m.fill(body & ((np.floor(Z / 5) + np.floor((X + 3 * (np.floor(Z / 5) % 2)) / 7)) % 2 == 0), "ad_rust")
    m.fill(body & (((Z % 5) < 0.5) | (((X + 3 * (np.floor(Z / 5) % 2)) % 7) < 0.5)), "ad_maroon")      # its courses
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
    m = Fine(104, 104, 62)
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
        m.fill((u > 8) & (u < 38) & (v > 1.9) & (v < 2.9) & (Z >= 47) & (Z < 48) & (u % 5 < 1), "corv_gold2")       # rivets, and lightening holes
        m.fill((u > 8) & (u < 38) & (np.hypot(u % 8 - 4, (Z - 47.5) * 1.6) < 1.6) & (v > 1.4) & (v < 2.5), "umbra_black")
    return m


def _bar(c1, c2):
    """A rod out of an arm's head, tongs, and the iron in them."""
    m = Fine(26, 12, 58)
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
    m = Fine(16, 16, 13)
    X, Y, Z = grid(m)
    n = noise(m, 3, 5)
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
    m = Fine(172, 122, 9)
    X, Y, Z = grid(m)
    n = noise(m, 6, 3)[:, :, :1]
    n1 = noise(m, 1.6, 4)[:, :, :1]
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
    m.fill(hole & (Z < 1) & (d > 1) & (d < 14) & (np.abs((X % 13) - 6.5) < 3.5) & (np.abs(d - 7.5) < 4) & ((np.abs((X % 13) - 6.5) > 3) | (np.abs(d - 7.5) > 3.5)), "opt_iron2")      # its panels
    for x in (-40, 38):                                          # a ladder and a run of pipe down it
        m.fill(hole & (Z < 1) & (d < 40) & ((np.abs(X - x) < 0.5) | (np.abs(X - x - 4) < 0.5) | ((X > x) & (X < x + 4) & (d % 3 < 0.6))), "rusty")
        m.fill(hole & (Z < 1) & (d < 46) & (np.abs(X - x - 9) < 1), "copper")
    for row, y in enumerate((27, 9)):                            # what hangs off each ledge, and its lamps
        w = 60 - row * 12
        for _ in range(60 - row * 18):
            x = rnd.uniform(-w, w)
            for q in range(rnd.randint(3, 13 - row * 4)):
                e = x + 0.8 * math.sin(q * 0.9 + x)
                for s in (-1, 1):
                    m.bar((e, y - q, 0.5), (e + s * 1.3, y - q - 0.8, 0.5), 0.4, GREENS[rnd.randint(0, 2 - row)])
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
    m = Fine(164, 112, 26)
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
    m = Fine(146, 34, 109)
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
            for _ in range(9):
                m.ellipsoid((x + rnd.gauss(0, 1.7), -(13.2 - 6.6 * t) - 1.5 + rnd.uniform(-1, 1), 94 * t + 3 + rnd.gauss(0, 1.9)), (0.9, 0.8, 0.7), GREENS[rnd.randint(0, 2)])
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
    m = Fine(36, 6, 36)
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
    m = Fine(44, 34, 60)
    X, Y, Z = grid(m)
    n = noise(m, 2.6, 7)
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
    crown(m, rnd, ((5, 0, 34, 8), (-9, -1, 30, 6.5), (12, 2, 28, 6), (-1, 2, 41, 7)), ("ad_pine", "ad_pine", "ad_green", "ad_green", "ad_lime"))
    for _ in range(9):
        tuft(m, rnd, rnd.uniform(-15, 15), rnd.uniform(-10, 6), 6, rnd.uniform(4, 8), 4)
    for x in (-13, -4, 9, 15):
        trail(m, rnd, x, -13, 7, 0)
    m.ellipsoid((-14, -9, 38), (2.4, 2.4, 3), "neon_amber")
    m.box(-15, -9, 41, -14, -8, 47, "opt_iron")
    return m


def lift_rope():
    m = Fine(4, 4, 8)
    m.box(-1, -1, 0, 1, 1, 6, "opt_iron")
    return m


# --------------------------------------------- Lanesend: the parcel chute

CHUTE_R, CHUTE_TURNS, CHUTE_LOW, CHUTE_HIGH = 44, 2, 8, 74       # art/wonders.gd rides the crates down the same line


def chute_base():
    """The round of deck it stands on, in the plaza's own tile, a bed of
    grass inside it."""
    m = Fine(156, 124, 22)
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
    m = Fine(112, 112, 88)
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
            m.fill(wall, "ad_rust")
            m.fill(wall & ((a * 9) % 2 < 0.12), "ad_maroon")     # sheet by sheet
            m.fill(wall & (np.floor(a * 9) % 8 == 0) & (Z > bed) & (Z < bed + 2.5), "ad_cream")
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
    m = Fine(36, 36, 112)
    X, Y, Z = grid(m)
    slab(m, -12, -12, 0, 12, 12, 8, "oru_indigo", 2)
    for x in (-10, 10):
        for y in (-10, 10):
            m.box(x - 1.5, y - 1.5, 8, x + 1.5, y + 1.5, 94, "steel2")
    for z in range(20, 94, 18):
        m.fill((np.abs(X) < 12) & (np.abs(Y) < 12) & ((np.abs(X) > 9) | (np.abs(Y) > 9)) & (np.abs(Z - z) < 1), "ad_orange")
    m.box(-8, 9, 8, 8, 10, 92, "ad_navy")                        # its back wall, a light down it
    m.box(-1, 8, 10, 1, 9, 90, "neon_amber")
    slab(m, -15, -15, 92, 15, 15, 95, "ad_rust", 3)
    slab(m, -13, -13, 95, 13, 13, 97, "steel2", 3)
    m.fill((np.abs(X) < 13) & (np.abs(Y) < 13) & (Z >= 96) & (Z < 97) & ((np.abs(X) % 6 < 0.5) | (np.abs(Y) % 6 < 0.5)), "opt_iron2")
    r = np.hypot(X, Y)
    m.fill((r < 7 - (Z - 97) * 0.25) & (Z >= 97) & (Z < 106), "corv_gold2")
    m.fill((r < 8) & (Z >= 97) & (Z < 99), "corv_gold")
    m.ellipsoid((0, 0, 107), (2, 2, 2), "neon_amber")
    return m


# -------------------------------------------- Prism Reach: the rain harp

HARP_X = (0, 7, 14, 21, 28, 35, 42)                              # its strings, out from the middle


def _harp_top(x):
    return 98 * math.sqrt(1 - (x / 66.0) ** 2)


def _shard(m, a, b, r, c, lit, dark=None):
    """A six-sided crystal from a to its point b, a tone to each face: light on
    top, dark below, a bright edge where two meet and a seam or two inside."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    half = np.array((m.sx / 4.0, m.sy / 4.0, 0.0))               # only the cells it can reach
    lo = np.clip(np.floor((np.minimum(a, b) - r * 1.2 + half) * 2), 0, None).astype(int)
    hi = np.minimum(np.ceil((np.maximum(a, b) + r * 1.2 + half) * 2), m.g.shape).astype(int)
    if (hi <= lo).any():
        return
    part = m.g[tuple(slice(p, q) for p, q in zip(lo, hi))]
    X, Y, Z = np.meshgrid(*(np.arange(p, q) * 0.5 + 0.25 - h for p, q, h in zip(lo, hi, half)), indexing="ij")

    def fill(on, mat):
        part[on] = V.M[mat]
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
    rr = r * np.minimum(1, (L - t) / (L * 0.3))
    on = (t > 0) & (t < L) & (q < rr)
    fill(on, c)
    if dark:
        fill(on & (w < -r * 0.25), dark)
        fill(on & (np.abs((t * 0.31 + u * 0.4) % 5.0 - 2.5) < 0.16), dark)
    fill(on & (w > r * 0.25), lit)
    fill(on & (np.abs(u - rr * 0.5) < 0.3) & (w > 0) & (q > rr - 0.8), "ad_ice")


CRYSTAL = (("ad_violet", "ad_lilac", "ad_plum"), ("ad_blue", "ad_sky", "ad_navy"), ("ad_blue", "ad_teal", "ad_navy"))


def harp_base():
    """Its pool: a stepped rim of cut stone, a coping of pale slabs, crystals
    coming up through it."""
    m = F.Model(176, 104, 40)
    m.book = "calm"
    X, Y, Z = grid(m)
    rnd = random.Random(11)
    o = np.hypot(X / 80.0, Y / 44.0)
    a = (np.arctan2(Y / 44.0, X / 80.0) / TAU * 40) % 1
    m.fill((o < 1) & (Z < 2.5), "oru_indigo")
    m.fill((o < 0.985) & (Z < 3.5), "oru_stone")
    m.fill((o < 0.95) & (Z < 8), "oru_stone3")
    m.fill((o < 0.955) & (Z >= 3.5) & (Z < 6.5) & (np.abs(a - 0.5) < 0.035), "oru_indigo")        # joints
    m.fill((o < 0.955) & (o > 0.945) & (Z >= 5) & (Z < 5.5), "ad_lilac")                          # one thin line of light
    m.fill((o < 0.97) & (Z >= 6.5) & (Z < 8), "ter_rego1")
    m.fill((o < 0.97) & (o > 0.86) & (Z >= 7.5) & (Z < 8) & (np.abs((a + 0.5) % 1 - 0.5) < 0.03), "oru_stone3")
    m.fill((o < 0.86) & (Z >= 4), 0)
    m.fill((o < 0.86) & (Z >= 3) & (Z < 6), "liq_violet")
    for k in range(34):
        t = rnd.uniform(0, TAU)
        if -2.2 < (t if t < math.pi else t - TAU) < -0.9:        # the front stays open
            continue
        x, y, h = math.cos(t) * 75, math.sin(t) * 41, rnd.uniform(6, 22)
        c = rnd.choice(CRYSTAL)
        _shard(m, (x, y, 4), (x + rnd.uniform(-5, 5), y + rnd.uniform(-3, 3), 6 + h), rnd.uniform(1.8, 3.4), *c)
        for _ in range(3):                                       # little ones round its foot
            p, s = rnd.uniform(0, TAU), rnd.uniform(2, 5)
            _shard(m, (x + math.cos(p) * 3, y + math.sin(p) * 2, 5), (x + math.cos(p) * (3 + s), y + math.sin(p) * (2 + s * 0.6), 7 + s), 1.1, *c)
    return m


def harp_arch():
    """The bow: a bundle of long crystals grown end to end over the water, blue
    at its feet and violet at its crown."""
    m = F.Model(152, 28, 112)
    m.book = "calm"
    rnd = random.Random(21)
    at = lambda t: np.array((-math.cos(t) * 66, 0, 98 * math.sin(t)))
    n = 15
    for k in range(n):
        t = math.pi * k / n
        p, q = at(t), at(t + math.pi / n)
        d = q - p
        high = math.sin(t + math.pi / n / 2)
        out_ = np.array((p[0], 0, p[2])) / (math.hypot(p[0], p[2]) or 1)
        for j in range(4):                                       # four strands, laid round one another
            s = j * TAU / 4 + k * 0.7
            off = out_ * math.cos(s) * 2.6 + np.array((0, math.sin(s) * 2.6, 0))
            c = CRYSTAL[0 if high > 0.72 + 0.1 * (j % 2) else (1 if high > 0.34 else 2)]
            r = (3.6 - 1.2 * high) * rnd.uniform(0.85, 1.1)
            _shard(m, p + off - d * rnd.uniform(0.2, 0.5), q + off + d * rnd.uniform(0.2, 0.6), r, *c)
        for _ in range(4):                                       # side shoots, up and out
            L = rnd.uniform(4, 11)
            b = p + d * rnd.random()
            c = CRYSTAL[0 if high > 0.75 else (1 if high > 0.34 else 2)]
            e = b + out_ * (L + 2) + np.array((rnd.uniform(-3, 3), rnd.uniform(-6, 6), 2))
            _shard(m, b, (e[0], e[1], min(109, e[2])), rnd.uniform(1.0, 1.9), *c)
    return m


def _string(k, lit):
    """Water falling: a thin thread that beads."""
    top = int(_harp_top(HARP_X[k])) - 5
    m = F.Model(6, 6, top + 2)
    m.book = "calm"
    m.soft = False
    X, Y, Z = grid(m)
    r = 0.62 + 0.38 * (np.sin(Z * 0.9 + k * 1.7) > 0.72)
    m.fill((np.hypot(X, Y) < r) & (Z >= 5) & (Z < top), "ad_ice" if lit else "liq_coolant")
    ring = np.abs(np.hypot(X, Y) - (2.4 if lit else 1.4)) < 0.5
    m.fill(ring & (Z >= 5) & (Z < 5.5), "ad_white" if lit else "ad_sky")
    return m


# ------------------------------------------- Last Light: the lighthouse


def beacon_pool():
    """A round black pool with the sky in it, a jetty, and the rock the
    lighthouse stands on."""
    m = Fine(156, 124, 24)
    X, Y, Z = grid(m)
    n = noise(m, 6, 13)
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
        for x in (-4, 4):
            m.box(x - 0.2, y + 0.6, 7.5, x + 0.2, y + 1.2, 8.4, "opt_iron")
    for y in (-50, -34, -18):
        for x in (-6, 5):
            m.box(x, y, 2, x + 1, y + 1, 13, "wood_warm2")
            m.box(x, y, 13, x + 1, y + 1, 15, "neon_amber")
    return m


def beacon_tower():
    m = Fine(44, 44, 120)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    w = 13.5 - 5.0 * np.clip(Z / 84.0, 0, 1) ** 0.8
    body = (r < w) & (Z < 84)
    m.fill(body, "ad_cream")
    m.fill(body & (((Z + a / TAU * 30) % 30) < 13), "ad_teal")
    m.fill(body & (r > w - 1) & ((Z % 5 < 0.5) | (((a / TAU * 12 + 0.5 * (np.floor(Z / 5) % 2)) % 1) < 0.03)), "ad_sand")
    m.fill(body & (r > w - 1) & (((Z + a / TAU * 30) % 30) < 13) & (Z % 5 < 0.5), "ad_navy")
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
    m = Fine(6, 6, 3)
    m.box(-1, -1, 0, 1, 1, 1, "ad_white")
    return m


def beacon_star_f1():
    m = Fine(6, 6, 3)
    m.box(-1, -1, 0, 1, 1, 1, "ad_white")
    m.box(-2, 0, 0, 2, 0.6, 1, "ad_ice")
    m.box(0, -2, 0, 0.6, 2, 1, "ad_ice")
    return m


# ------------------------------------------ Port Mercato: the water scales

SCALE_ARM, SCALE_Z, SCALE_F = 46, 88, 7                          # half the beam, its pivot, pictures from tilt to tilt


def scales_pool():
    """A merchants' well: tiled in the market's blue and cream, coins on the
    bottom, a standpipe at each end."""
    m = Fine(172, 108, 92)
    X, Y, Z = grid(m)
    rnd = random.Random(15)
    m.fill(cut8(X, Y, 78, 48, 22) & (Z < 2), "oru_indigo")
    wall = cut8(X, Y, 74, 44, 20) & (Z < 9)
    m.fill(wall, "ad_navy")
    tile = (np.floor(X / 5) + np.floor(Y / 5) + np.floor(Z / 4)) % 2 == 0
    m.fill(wall & tile & (Z >= 2) & (Z < 8), "ad_blue")
    m.fill(wall & (Z >= 2) & (Z < 7) & ((X % 5 < 0.5) | (Y % 5 < 0.5) | (Z % 4 < 0.5)), "ad_night")       # grout
    m.fill(wall & (Z >= 7), "ter_rego1")
    m.fill(wall & (Z >= 8) & ((X % 11 < 0.5) & (np.abs(X) < 58) | (Y % 11 < 0.5) & (np.abs(X) >= 58)), "oru_stone3")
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
    m = Fine(28, 24, 112)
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
    m = Fine(108, 8, 40)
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
    m = Fine(44, 36, 40)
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
    m = Fine(8, 8, 40)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X, Y) < 1.9) & (Z < 38), "liq_coolant")
    return m


def scales_spill():
    """What runs over the low pan's lip into the pool."""
    m = Fine(40, 8, 26)
    X, Y, Z = grid(m)
    m.fill((np.abs(Y) < 1.2) & (np.abs(X) < 15) & (np.sin(X * 1.3 + 0.7 * np.sin(Z * 0.35)) > -0.35) & (Z < 24), "liq_coolant")
    for k in range(26):                                          # where it lands
        t = k * 2.4
        m.dot(math.cos(t) * (4 + k * 0.5), -1.2 + math.sin(t) * 1.6, 0.4, "ad_ice" if k % 3 else "ad_sky", 0.6)
    return m


# ------------------------------------------ Bannerhold: the engine hearth


def hearth_bell():
    """The bell of a warship's engine, turned up to the sky for a fire, and
    benches of hull plate round it."""
    m = Fine(160, 124, 36)
    X, Y, Z = grid(m)
    n = noise(m, 5, 17)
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
    m.fill(bell & (r > w - 1) & (np.abs(np.sin(a * 24)) < 0.16), "opt_iron2")            # the pipes it was cooled by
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
    m = Fine(50, 42, 56)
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
    m = Fine(40, 14, 92)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X + 15, Y) < 1.5) & (Z < 88), "corv_gold2")
    m.fill((np.hypot(X + 15, Y) < 4.5) & (Z < 4), "opt_iron2")
    m.ellipsoid((-15, 0, 89), (2.4, 2.4, 2.4), "neon_amber")
    m.box(-15, -1, 82, 14, 1, 84, "corv_gold2")
    y = np.sin((82 - Z) * 0.13 - f * TAU / 4) * 2.0 * np.clip((82 - Z) / 40.0, 0, 1)
    cloth = (np.abs(Y - y) < 1.6) & (X > -13) & (X < 13) & (Z < 82) & (Z > 34 + 10 * np.abs(X) / 13.0 * -1 + 10)
    m.fill(cloth, "ad_red")
    m.fill(cloth & (np.abs(X) > 10.5), "ad_yellow")
    m.fill(cloth & (np.abs(Z - 62 - np.abs(X) * 0.9) < 2.6) & (np.abs(X) < 9), "ad_cream")
    m.fill(cloth & (np.abs(Z - 54 - np.abs(X) * 0.9) < 1.6) & (np.abs(X) < 9), "ad_cream")
    return m


def hearth_spark():
    m = Fine(4, 4, 4)
    m.box(-0.5, -0.5, 1, 0.5, 0.5, 2, "fire_yellow")
    return m


# ----------------------------------------- Smeltgate: the glass garden


def glass_bed():
    """A mound of black slag glass in three steps, broken in sharp flakes, hair
    cracks still warm in it."""
    m = F.Model(164, 112, 30)
    m.book = "calm"
    X, Y, Z = grid(m)
    n = F.noise3(m.g.shape, 18, 41)[:, :, :1]
    n1 = F.noise3(m.g.shape, 7, 42)[:, :, :1]
    n2 = F.noise3(m.g.shape, 3, 43)[:, :, :1]
    d = np.hypot(X / 78.0, Y / 52.0) + (n - 0.5) * 0.34
    top = np.where(d < 0.34, 23.5, np.where(d < 0.62, 15.5, np.where(d < 0.92, 7.5, 0)))
    for at in (0.34, 0.62, 0.92):                                # each step's edge flaked away
        top = np.where((d < at) & (d > at - 0.035) & (n1 > 0.42), top - 1.5 - np.floor(n2 * 4) * 0.5, top)
    top = np.where((top > 2) & (n1 > 0.60), top - 0.5, top)
    on = Z < top
    m.fill(on, "umbra_black2")
    m.fill(on & (np.abs((Z + n1 * 9) % 5) < 0.5), "ad_black")    # it cooled in layers
    m.fill(on & (Z > top - 1), "ad_coal")
    m.fill(on & (Z > top - 1) & (n > 0.53), "ad_night")
    m.fill(on & (Z > top - 1) & (n2 > 0.86), "ad_grey")          # a glint where it chipped
    m.fill(on & (Z > top - 1) & (np.abs(n - 0.5) < 0.007), "ember")
    m.fill(on & (Z < 2), "opt_iron2")
    return m


GLASS = (("ad_coral", "ad_cream", "ad_rust"), ("ad_teal", "ad_ice", "ad_pine"), ("ad_violet", "ad_lilac", "ad_plum"), ("ad_blue", "ad_sky", "ad_navy"))     # body, lip, throat


def _glass_flower(k, wide):
    """A blown flower on a glass stem: six thin petals drawn out from one
    bubble, darker down its throat, a vein down each."""
    m = F.Model(32, 32, 46)
    m.book = "calm"
    m.soft = False
    X, Y, Z = grid(m)
    c, lit, deep = GLASS[k]
    h = 28 - k * 3
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    lean = np.sin(Z * 0.16) * np.clip((h - Z) / 6.0, 0, 1)
    m.fill((np.hypot(X - lean, Y) < 0.8 + 0.5 * np.clip((4 - Z) / 4, 0, 1)) & (Z < h), "ad_teal" if k != 1 else "ad_green")
    for s in (-1, 1):                                            # leaves: thin blades, folded
        for q in range(12):
            t, t2 = q / 12.0, (q + 1) / 12.0
            p = [(s * 9 * u, -3 * u, 4 + 3 * s + 11 * math.sin(u * 2.2)) for u in (t, t2)]
            m.bar(p[0], p[1], 0.5 + 1.1 * math.sin(t * math.pi), "ad_green" if q < 8 else "ad_teal")
    t = np.clip((Z - h) / 13.0, 0, 1)
    flare = 1.5 + (11.5 if wide else 5.0) * t ** (1.7 if wide else 0.9)
    petal = np.abs(np.cos(a * 3))
    edge = flare * (0.74 + 0.34 * petal ** 0.7)
    tall = 13 - (1 - petal) * 4                                  # cut down between the petals
    cup = (r < edge) & (r > edge - np.where(t > 0.6, 2.2, 1.3)) & (Z >= h) & (Z < h + tall)
    m.fill(cup, c)
    m.fill(cup & (t < 0.42), deep)
    m.fill(cup & (petal > 0.985) & (t > 0.2), deep)              # a vein
    m.fill(cup & ((r > edge - 0.7) & (t > 0.66) | (Z > h + tall - 1)), lit)
    m.fill((r < 1.0) & (Z >= h) & (Z < h + 7), "ad_cream")
    for q in range(5):                                           # and its light, on threads
        b = q * TAU / 5
        m.bar((0, 0, h + 5), (math.cos(b) * 2.2, math.sin(b) * 2.2, h + 10), 0.35, "ad_cream")
        m.dot(math.cos(b) * 2.2, math.sin(b) * 2.2, h + 10.3, "neon_amber", 0.6)
    return m


# ----------------------------------------- Ashport: the smoke-ring stacks

STACKS = [(-32, 5, 62, 9), (-17, -13, 44, 9), (0, 8, 104, 14), (32, 5, 74, 10), (17, -13, 34, 8)]      # x, y, height, radius: art/wonders.gd has them too


def stacks_plinth():
    """Three eight-sided steps of dark stone, brass on each edge, soot and
    flowers on the top one: open all round."""
    m = Fine(148, 112, 34)
    X, Y, Z = grid(m)
    rnd = random.Random(44)
    for w, h, z0, z1, c in ((70, 52, 0, 5, "steel2"), (60, 43, 5, 11, "opt_iron2"), (50, 34, 11, 18, "steel2")):
        q = _eight(X, Y, w, h)
        here = (Z >= z0) & (Z < z1)
        m.fill((q < 1) & here, c)
        m.fill((q < 1) & (q > 0.9) & here & (((np.abs(X) + 0.45 * np.abs(Y)) % 9) < 0.5), "umbra_black")       # cut in blocks
        m.fill((q < 1) & here & (Z < z0 + 1), "umbra_black")
        m.fill((q < 1) & (q > 0.94) & (Z >= z1 - 1) & (Z < z1), "corv_gold2")
    top = _eight(X, Y, 44, 29) < 1
    m.fill(top & (Z >= 17) & (Z < 19), "ad_bark")
    for x in (-39, 0, 39):                                       # a lamp in each face you can see
        y = -34 if x == 0 else -24
        m.box(x - 3, y - 1, 12, x + 3, y + 2, 16, "opt_iron")
        m.box(x - 2, y - 2, 13, x + 2, y, 15, "neon_amber")
    for k in range(64):
        a = k * TAU / 64
        q = float(_eight(np.array(math.cos(a)), np.array(math.sin(a)), 1.0, 0.66))
        x, y = 40 * math.cos(a) / q, 40 * math.sin(a) / q
        tuft(m, rnd, x, y, 18, rnd.uniform(4, 10), 5)
        if k % 3 == 0:
            bloom(m, x, y - 1, 18, rnd.randint(22, 27), rnd.choice(("ad_yellow", "ad_coral", "ad_cream")))
    return m


def _stack(k):
    _x, _y, h, r0 = STACKS[k]
    m = Fine(2 * r0 + 8, 2 * r0 + 8, h + 4)
    X, Y, Z = grid(m)
    a = np.arctan2(Y, X)
    r = np.hypot(X, Y) if k % 2 == 0 else np.maximum(np.maximum(np.abs(X), np.abs(Y)), (np.abs(X) + np.abs(Y)) * 0.72)
    w = r0 * (1 - 0.28 * Z / h)
    body = (r < w) & (Z < h)
    row = np.floor(Z / 4)
    m.fill(body, ("ad_rust", "ad_maroon", "ad_rust", "ad_brown", "ad_maroon")[k])
    m.fill(body & (((a / TAU * 14 + row * 0.5) % 1) < 0.5) & (row % 3 != 0), ("ad_maroon", "ad_rust", "ad_brown", "ad_rust", "ad_brown")[k])
    m.fill(body & (((Z % 4) < 0.5) | (((a / TAU * 14 + row * 0.5) % 0.5) < 0.035)), "ad_bark")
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
    m = Fine(38, 38, 9)
    X, Y, Z = grid(m)
    n = noise(m, 4, 45 + k)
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
    m = Fine(2 * R + 14, 2 * R + 14, 54 if k == 0 else 26)
    X, Y, Z = grid(m)
    n = noise(m, 3, 50 + k)
    rnd = random.Random(50 + k)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    tooth = np.cos(a * teeth)
    rim = R - 3 + 6 * np.clip(tooth * 2.2, -0.5, 1)
    m.fill((r < rim) & (Z < 7), ("rusty", "corv_gold2", "steel2")[k])
    m.fill((r < rim) & (Z < 7) & (Z > 5) & (r > R - 5), ("corv_gold2", "rusty", "corv_gold2")[k])
    m.fill((r < rim) & (Z < 2), "umbra_black")
    m.fill((r < rim) & (r > R - 6) & (Z >= 6.5) & (Z < 7) & ((r < R - 5) | (np.abs(tooth) < 0.12)), "umbra_black")      # a worn groove, and the roots of its teeth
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
        crown(m, rnd, ((3, 0, 37, 11), (-10, 4, 33, 8.5), (13, -4, 32, 8), (0, -9, 31, 7.5)), ("ad_maroon", "ad_rust", "ad_rust", "ad_coral", "ad_orange"))
    return m


# ------------------------------------------- Keelyard: the yacht pond


def yacht_pond():
    """A pond shaped like a bean, a kerb of ship's plank round it, a small
    harbour in the bay and buoys to race about."""
    m = Fine(184, 118, 26)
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
    m.fill(bean(4) & (Z >= 5) & (Z < 7) & ((np.arctan2(Y, X) * 14) % 1 < 0.06), "umbra_black")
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
    for k in range(44):                                          # a brass pin in each plank
        t = (k + 0.5) / 14.0 - math.pi / 2 - 1.57
        for g in np.arange(30.0, 100.0, 0.5):
            x, y = math.cos(t) * g, math.sin(t) * g
            q = min(math.hypot((x + 34) / 49, (y + 4) / 45), math.hypot((x - 38) / 47, (y - 6) / 43), math.hypot(x / 47, (y - 12) / 33))
            if q >= 1:
                m.dot(x, y, 6.9, "corv_gold2", 0.6)
                break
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


# --------------------------------------------- Meridian: the ships' bells

BELLS = ((-62, 15, 48), (-40, 13, 55), (-20, 11, 60), (0, 10, 62), (18, 9, 60), (35, 8, 56), (50, 7, 51), (63, 6, 46))    # x, size, hung at


def bells_frame():
    """Three curved steps and a rack bent like a ship's rib, one hook for
    every colony ship that came home as scrap and left its bell."""
    m = F.Model(172, 92, 84)
    m.book = "calm"
    X, Y, Z = grid(m)
    rnd = random.Random(70)
    for k, (w, h) in enumerate(((80, 42), (73, 36), (66, 30))):
        o = np.hypot(X / w, (Y - 6) / h)
        in_ = np.hypot(X / (w - 1), (Y - 6) / (h - 1))
        on = (o < 1) & (Y < 22) & (Z < 2 + k)
        m.fill(on, "ter_rego1" if k % 2 == 0 else "oru_stone3")
        m.fill(on & (Z >= 1.5 + k) & (in_ > 1), "corv_gold2")                       # a brass nosing on each step
        a = (np.arctan2((Y - 6) / h, X / w) / TAU * 44) % 1
        m.fill(on & (a < 0.05) & (in_ < 1) & (o > 0.86), "oru_stone")               # and joints in its treads
    m.fill((np.abs(X) < 60) & (Y < 13) & (Z >= 3.5) & (Z < 4) & (((np.floor(X / 6) + np.floor(Y / 6)) % 2) == 0) & (np.hypot(X / 60, (Y - 6) / 25) < 1), "ter_rego1")
    m.block(-78, 14, 0, 78, 24, 11, "oru_stone3", 1.5)            # a bed along the back
    m.box(-77.5, 13.5, 10, 77.5, 24.5, 11.5, "ter_rego1")
    m.box(-76, 15, 10, 76, 23, 11.5, "bark2")
    for x in range(-72, 78, 12):
        m.box(x, 13.5, 1, x + 0.5, 14, 10, "oru_stone")
    for _ in range(90):
        tuft(m, rnd, rnd.uniform(-74, 74), rnd.uniform(16, 22), 11, rnd.uniform(4, 9), 4)
    for _ in range(30):
        x, y, z, c = rnd.uniform(-74, 74), rnd.uniform(15, 20), rnd.uniform(15, 20), rnd.choice(("ad_sky", "ad_cream", "ad_lilac"))
        m.bar((x, y, 11), (x, y, z), 0.35, "ad_green")
        for q in range(5):
            m.dot(x + math.cos(q * TAU / 5) * 1.0, y + math.sin(q * TAU / 5) * 1.0, z, c, 0.7)
        m.dot(x, y, z + 0.5, "ad_yellow", 0.5)
    rib = lambda x: 74 - (x / 78.0) ** 2 * 22
    pts = [(x, rib(x)) for x in np.linspace(-76, 76, 25)]
    for p, q in zip(pts, pts[1:]):                               # the rib: two flanges and a web with holes in it
        for y in (2, 6):
            m.bar((p[0], y, p[1]), (q[0], y, q[1]), 1.1, "ad_navy")
        m.bar((p[0], 4, p[1] + 1.6), (q[0], 4, q[1] + 1.6), 1.3, "ad_navy")
        m.bar((p[0], 1.0, p[1] + 1.2), (q[0], 1.0, q[1] + 1.2), 0.45, "corv_gold2")
        m.bar((p[0], 2, p[1]), (q[0], 6, q[1]), 0.6, "opt_iron")
        m.dot(p[0], 0.8, p[1] - 0.4, "ter_rego1", 0.6)
    for x in (-74, -30, 28, 74):
        top = rib(x)
        m.block(x * 1.02 - 4, 2, 3, x * 1.02 + 4, 10, 5, "opt_iron", 1)             # bolted down
        for bx, by in ((-3, 3), (3, 3), (-3, 9), (3, 9)):
            m.dot(x * 1.02 + bx, by, 5.2, "steel", 0.7)
        for s in (-1, 1):
            m.bar((x * 1.02 + s * 1.7, 6, 5), (x + s * 1.1, 4, top), 0.9, "ad_navy")
        for q in range(1, 9):                                    # laced between
            z = 5 + (top - 9) * q / 9.0
            m.bar((x * 1.02 - 1.6, 5.4, z), (x * 1.02 + 1.6, 5.4, z + 3), 0.4, "opt_iron")
        m.bar((x * 1.02, 16, 8), (x, 5, top * 0.72), 0.9, "ad_navy")
        m.bar((x, 1.4, top + 1), (x, 1.4, top + 2.2), 1.6, "corv_gold2")
        m.ellipsoid((x, 1.4, top + 4), (1.7, 1.6, 2.0), "neon_amber")
        m.bar((x, 1.4, top + 5.6), (x, 1.4, top + 6.6), 1.5, "corv_gold2", 0.5)
    for bx, r, z in BELLS:
        m.bar((bx, 4, z + 4), (bx, 4, rib(bx)), 0.6, "corv_gold2")
        m.box(bx - 1.5, 2.6, rib(bx) - 2.5, bx + 1.5, 5.4, rib(bx) - 1, "steel")
    return m


# a bell's metal, what it has gone where the rain stands, the paint of its ship round the lip
BELL_METAL = (("corv_gold2", "ke_none", "ad_navy"), ("ad_teal", "ad_pine", "ad_cream"), ("copper", "ad_teal", "ad_navy"), ("corv_gold", "corv_gold2", "ad_maroon"),
              ("ad_navy", "ad_night", "ad_cream"), ("steel", "steel2", "ad_teal"), ("ad_rust", "ad_brown", "ad_cream"), ("corv_gold", "corv_gold2", "ad_navy"))


def _bell(k, f):
    """One bell, hung or out to one side: turned rings, a line of lettering
    round its waist, its ship's colour at the lip and a hollow under it."""
    _x, r, _z = BELLS[k]
    metal, old, paint = BELL_METAL[k]
    old = "copper" if old == "ke_none" else old
    h = r * 1.9
    m = F.Model(int(r * 3.4) + 6, 2 * r + 8, int(h) + 12)
    m.book = "calm"
    X, Y, Z = grid(m)
    a = f * 0.32
    top = h + 8
    U = X * math.cos(a) + (Z - top) * math.sin(a)
    W = -(-X * math.sin(a) + (Z - top) * math.cos(a))            # down from the hook
    d, turn = np.hypot(U, Y), np.arctan2(Y, U)
    t = np.clip((W - 4) / h, 0, 1)
    w = r * (0.40 + 0.10 * np.clip(t * 8, 0, 1) + 0.12 * t + 0.42 * t ** 5)
    ring = (np.abs(t - 0.14) < 0.02) | (np.abs(t - 0.52) < 0.015) | (np.abs(t - 0.70) < 0.015)
    w = w + 0.5 * ring
    on = (W >= 4) & (W < 4 + h) & (d < w)
    m.fill(on, metal)
    n = F.noise3(m.g.shape, 5, 90 + k)
    m.fill(on & (n + 0.25 * t > 0.80), old)                      # weathered, most towards the lip
    m.fill(on & ring, "corv_gold" if metal != "corv_gold" else "corv_gold2")
    m.fill(on & (np.abs(t - 0.61) < 0.045) & (np.sin(turn * r * 1.7) + 0.6 * np.sin(turn * r * 4.1) > 0.45), paint)     # the ship's name
    m.fill(on & (t > 0.88) & (t < 0.95), paint)
    m.fill(on & (d < w - 1.4) & (t > 0.45), 0)
    m.fill((np.abs(np.hypot(U, W - 2) - 2.2) < 0.7) & (np.abs(Y) < 0.8), "corv_gold2")                                  # its eye
    m.fill((np.hypot(U, Y) < 0.5) & (W > 5) & (W < 4 + h), "opt_iron")
    m.fill(np.sqrt(U ** 2 + Y ** 2 + (W - 4 - h * 0.97) ** 2) < max(1.4, r * 0.17), "corv_gold2")
    return m


# -------------------------------------------- Concordia: the hover garden


def hover_pool():
    """The ring of water under it, in white stone, and four small lamps."""
    m = Fine(148, 118, 16)
    X, Y, Z = grid(m)
    o = np.hypot(X / 70.0, Y / 55.0)
    a = np.arctan2(Y / 55.0, X / 70.0)
    m.fill((o < 1) & (Z < 2), "oru_indigo")
    m.fill((o < 0.96) & (Z < 6), "ter_rego1")
    m.fill((o < 0.97) & (Z >= 4) & (Z < 6), "steel2")
    m.fill((o < 0.97) & (o > 0.95) & (Z >= 2) & (Z < 4) & (np.floor(a / TAU * 60) % 2 == 0), "ad_cyan")
    m.fill((o < 0.86) & (Z >= 3), 0)
    m.fill((o < 0.86) & (Z >= 2) & (Z < 5), "liq_lit")
    m.fill((np.abs(o - 0.44) < 0.008) & (Z >= 4) & (Z < 5) & (np.sin(a * 23) > -0.3), "ad_ice")
    m.fill((np.abs(o - 0.56) < 0.006) & (Z >= 4) & (Z < 5) & (np.sin(a * 17) > 0.2), "ad_sky")
    m.fill((o < 0.97) & (o > 0.86) & (Z >= 5) & (Z < 6) & (((a / TAU * 36) % 1) < 0.05), "opt_iron2")
    for t in (0.6, 2.54, 3.74, 5.68):
        x, y = math.cos(t) * 65, math.sin(t) * 51
        m.fill((np.hypot(X - x, Y - y) < 3) & (Z < 12), "ad_navy")
        m.fill((np.hypot(X - x, Y - y) < 2.2) & (Z >= 11) & (Z < 14), "neon_amber")
    return m


def hover_isle():
    """An acre of somebody's home, or as much of it as four rotors can lift."""
    m = Fine(112, 92, 92)
    X, Y, Z = grid(m)
    n = noise(m, 8, 71)
    n1 = noise(m, 2.8, 72)
    rnd = random.Random(72)
    top = 34
    w = np.clip(Z / top, 0, 1) ** 0.55
    d = np.hypot(X / 38.0, Y / 30.0) + (n - 0.5) * 0.3
    body = (Z < top) & (d < w)
    m.fill(body, "oru_stone3")
    m.fill(body & (n1 > 0.58), "oru_stone")
    m.fill(body & (Z > top - 7), "ad_bark")
    m.fill(body & (Z > top - 3.5 - 4 * n), "ad_green")
    m.fill(body & (Z > top - 2) & (n1 > 0.60), "ad_pine")
    pond = np.hypot((X + 4) / 13.0, (Y + 12) / 9.0) < 1
    m.fill(pond & (Z >= top - 2), 0)
    m.fill(pond & (Z >= top - 4) & (Z < top - 1), "liq_lit")
    m.fill((np.abs(X + 4) < 4) & (Y < -14) & (Z >= top - 1), 0)
    m.fill((np.abs(X + 4) < 4) & (Y < -14) & (Z >= top - 4) & (Z < top - 1) & (d < 1.0), "liq_lit")
    limb(m, (12, 6, top), (16, 6, top + 14), 2.8, 2.2, "bark")
    limb(m, (16, 6, top + 14), (11, 5, top + 26), 2.2, 1.4, "bark")
    crown(m, rnd, ((11, 4, top + 34, 11), (23, 8, top + 28, 9), (0, 7, top + 29, 8.5), (14, -4, top + 27, 7.5)), ("ad_plum", "ad_violet", "ad_lilac", "ad_lilac", "ad_cream"))
    m.box(-30, 2, top, -18, 12, top + 9, "ad_cream")             # a hut with its light on
    for k in range(7):
        m.box(-32 + k, 0, top + 9 + k, -16 - k, 14, top + 10 + k, "ad_rust")
        for y in range(0, 14, 2):                                # shingles
            m.box(-32 + k, y + (k % 2), top + 9.5 + k, -16 - k, y + (k % 2) + 0.4, top + 10 + k, "ad_maroon")
    m.box(-26, 1, top, -22, 2, top + 6, "wood_warm2")
    m.box(-21, 1, top + 3, -19, 2, top + 6, "neon_amber")
    for _ in range(26):
        t, u = rnd.uniform(0, TAU), rnd.uniform(0.5, 0.9)
        x, y = math.cos(t) * 36 * u, math.sin(t) * 28 * u
        if not (abs(x + 4) < 14 and y < -2):
            tuft(m, rnd, x, y, top - 1, rnd.uniform(3, 7), 4)
            if rnd.random() < 0.4:
                bloom(m, x, y, top - 1, top + 5, rnd.choice(("ad_yellow", "ad_coral", "ad_sky")))
    for _ in range(16):
        t = rnd.uniform(math.pi, TAU)
        trail(m, rnd, math.cos(t) * 35, math.sin(t) * 28, top, top - rnd.uniform(8, 24))
    for t in (0.6, 2.54, 3.74, 5.68):                            # the arms out to the rotors
        x, y = math.cos(t) * 48, math.sin(t) * 38
        limb(m, (x * 0.6, y * 0.6, top - 12), (x, y, top - 4), 2.0, 1.6, "steel2")
        m.fill((np.hypot(X - x, Y - y) < 3.6) & (np.abs(Z - top + 3) < 4), "ad_navy")
        m.fill((np.hypot(X - x, Y - y) < 1.6) & (np.abs(Z - top) < 4), "corv_gold2")
    return m


def hover_rotor():
    m = Fine(34, 34, 5)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((np.abs(r - 15) < 0.9) & (Z < 3), "ad_rust")
    m.fill((np.abs(r - 15) < 0.9) & (Z >= 1) & (Z < 2) & (np.floor(a / TAU * 24) % 2 == 0), "ad_cream")
    m.fill((r < 14) & (np.abs(np.sin(a * 1.5)) * r < 1.5 - r * 0.05) & (Z >= 1) & (Z < 2), "steel")
    m.fill((r < 3) & (Z < 3), "corv_gold2")
    return m


def hover_fall():
    m = Fine(12, 6, 46)
    X, Y, Z = grid(m)
    m.fill((np.abs(X) < 3.6 + 0.6 * np.sin(Z * 0.4)) & (np.abs(Y) < 1.4) & (Z < 44), "liq_coolant")
    m.fill((np.abs(X) < 5) & (Z < 1) & (np.floor(X) % 2 == 0), "ad_ice")
    return m


# ------------------------------------------- Tollmarket: the music box


def tune_case():
    """The case of a music box as long as a cart, its front let down, organ
    pipes behind."""
    m = Fine(152, 68, 92)
    X, Y, Z = grid(m)
    m.box(-72, -30, 0, 72, 26, 5, "ad_bark")
    m.box(-73, -31, 4, 73, 27, 6, "corv_gold2")
    m.box(-71, -29, 5, 71, 25, 6, "wood_warm2")
    for x in range(-68, 72, 6):
        m.box(x, -29, 5, x + 0.5, 25, 6, "ad_bark")
    m.box(-66, 8, 6, 66, 24, 34, "ad_maroon")
    m.box(-67, 7, 33, 67, 25, 36, "corv_gold2")
    for x in range(-60, 60, 20):                                 # panels, a small gold flower in each
        m.box(x + 2, 7, 10, x + 18, 8, 30, "ad_red")
        m.fill((np.abs(np.hypot((X - x - 10) / 7.0, (Z - 20) / 8.5) - 1) < 0.07) & (Y > 6) & (Y < 8), "corv_gold2")
    for s in (-1, 1):
        m.box(s * 62 - 5, -16, 6, s * 62 + 5, 24, 40, "ad_maroon")
        m.box(s * 62 - 6, -17, 38, s * 62 + 6, 25, 41, "corv_gold2")
        m.box(s * 62 - 4.5, -15.5, 40, s * 62 + 4.5, 23.5, 41, "ad_maroon")
        m.fill((np.hypot(Y + 4, Z - 27) < 8) & (np.abs(X - s * 62) < 6), "corv_gold2")
        m.ellipsoid((s * 62, -18, 34), (2.6, 2.6, 3), "neon_amber")
        for z in range(9, 37, 3):                                # fluted
            m.box(s * 62 - 4, -16.6, z, s * 62 + 4, -15.5, z + 0.5, "ad_brown")
    for k in range(17):                                          # the pipes, tall in the middle
        x = (k - 8) * 7.2
        h = 84 - abs(k - 8) ** 1.25 * 3.4
        p = np.hypot(X - x, Y - 16) < 3
        m.fill(p & (Z >= 36) & (Z < h), "corv_gold2" if k % 2 else "copper")
        m.fill(p & (Z >= h - 3) & (Z < h), "corv_gold")
        z = 42 if h > 52 else h - 8
        m.box(x - 1.3, 12.4, z, x + 1.3, 13.6, z + 3, "umbra_black")
        m.box(x - 1.3, 12.2, z - 0.6, x + 1.3, 13.4, z, "corv_gold")
    m.box(-54, -26, 6, 54, -20, 10, "steel2")                    # the comb
    for x in range(-52, 53, 3):
        m.box(x, -21, 9, x + 2, -13, 11, "steel")
    return m


TUNE_F = 4


def _tune_drum(f):
    """The drum with the tune on it: pins in rows, brass hoops."""
    m = Fine(112, 46, 46)
    X, Y, Z = grid(m)
    r, a = np.hypot(Y, Z - 23), np.arctan2(Z - 23, Y) + f / TUNE_F * TAU / 20
    m.fill((r < 18) & (np.abs(X) < 54), "corv_gold2")
    m.fill((r < 18) & (np.abs(X) < 54) & (np.floor(a / TAU * 20) % 2 == 0), "ad_brown")
    col = np.floor((X + 54) / 3)
    row = np.floor(a / TAU * 20) % 20
    pin = ((col * 7 + row * 5) % 11 == 0) & (np.abs((X + 54) % 3 - 1.5) < 1) & (np.abs((a / TAU * 20) % 1 - 0.5) < 0.22)
    m.fill((r < 20.5) & (r >= 17) & (np.abs(X) < 53) & pin, "ad_cream")
    m.fill((r < 18) & (r > 17) & (np.abs(X) < 54) & (((a / TAU * 20) % 1) < 0.07), "ad_brown")
    for x in (-53, -18, 18, 53):
        m.fill((r < 20) & (np.abs(X - x) < 1.4), "copper")
    return m


# ----------------------------------------- Lights-On: the kitchen fountain


def plot_beds():
    """A dry fountain, three square basins one on another, and what the
    street grows in it now."""
    m = Fine(136, 112, 56)
    X, Y, Z = grid(m)
    rnd = random.Random(80)
    tiers = ((62, 50, 0, 10), (42, 33, 10, 22), (22, 17, 22, 36))
    for w, h, z0, z1 in tiers:
        on = (np.abs(X) < w) & (np.abs(Y) < h) & (Z >= z0) & (Z < z1)
        m.fill(on, "oru_stone3")
        m.fill(on & (Z >= z1 - 3), "ter_rego1")
        c = np.floor((Z - z0) / 3.5) % 2 * 5
        m.fill(on & ((((X + c) % 10) < 0.5) | (((Y + c) % 10) < 0.5) | (((Z - z0) % 3.5) < 0.5)) & (Z < z1 - 3) & (Z > z0), "oru_indigo")
        m.fill((np.abs(X) < w - 3) & (np.abs(Y) < h - 3) & (Z >= z1 - 3) & (Z < z1 + 1), 0)
        m.fill((np.abs(X) < w - 3) & (np.abs(Y) < h - 3) & (Z >= z1 - 4) & (Z < z1 - 1), "ad_bark")
        m.fill((np.abs(X) < w - 3) & (np.abs(Y) < h - 3) & (Z >= z1 - 2) & (Z < z1 - 1) & (np.floor(Y / 2) % 2 == 0), "ad_brown")

    def cabbage(x, y, z):
        m.ellipsoid((x, y, z + 1.6), (2.4, 2.3, 2.4), "ad_pine")
        for q in range(16):                                      # leaf over leaf
            a, w = q * 2.4, 3.3 - q * 0.17
            m.bar((x + math.cos(a) * w * 0.5, y + math.sin(a) * w * 0.5, z + 1 + q * 0.2), (x + math.cos(a) * w, y + math.sin(a) * w, z + 1.8 + q * 0.17), 1.1, "ad_green", 0.8)
        m.ellipsoid((x, y, z + 3.6), (1.9, 1.8, 1.5), "ad_lime")

    def pumpkin(x, y, z):
        m.ellipsoid((x, y, z + 2.6), (4, 3.6, 3.2), "ad_orange")
        th = np.arctan2(Y - y, X - x)
        m.fill((np.hypot((X - x) / 4.2, (Y - y) / 3.8) < 1) & (m.g == V.M["ad_orange"]) & (np.abs(np.sin(th * 4)) < 0.25), "ad_rust")
        m.box(x - 0.5, y - 0.5, z + 5, x + 0.5, y + 0.5, z + 7, "ad_green")

    def tomato(x, y, z):
        m.box(x, y, z, x + 1, y + 1, z + 15, "wood_warm")
        for q in range(5):
            m.ellipsoid((x + rnd.uniform(-2, 2), y + rnd.uniform(-1, 1), z + 3 + q * 2.6), (2.4, 2, 1.8), "ad_green")
        for q in range(4):
            m.ellipsoid((x + rnd.uniform(-3, 3), y - 2, z + 4 + q * 3), (1.4, 1.2, 1.4), "ad_red")

    def leek(x, y, z):
        tuft(m, rnd, x, y, z, 9, 3, ("ad_cream", "ad_teal", "ad_green", "ad_lime"))
    z = 9
    for k, x in enumerate(range(-55, 56, 10)):                   # the low bed: a row to the front, plots at the sides
        (pumpkin if k % 3 == 1 else cabbage)(x, -42, z)
    for s in (-1, 1):
        for y in range(-30, 44, 9):
            (tomato if s < 0 else leek)(s * 52, y, z)
            if s > 0:
                leek(s * 56, y + 4, z)
    for x in range(-34, 35, 8):
        (cabbage if x % 16 else leek)(x, -26, 21)
    for s in (-1, 1):
        for y in range(-16, 28, 9):
            (pumpkin if y % 2 else tomato)(s * 32, y, 21)
    for x in (-14, -5, 5, 14):                                   # sunflowers on top
        m.box(x, 6, 34, x + 1, 7, 50, "ad_green")
        for q in range(12):
            t = q * TAU / 12
            m.bar((x + 0.5, 4.8, 50), (x + 0.5 + math.cos(t) * 3.8, 4.6, 50 + math.sin(t) * 3.8), 0.8, "ad_yellow" if q % 2 else "ad_orange", 0.4)
        m.ellipsoid((x + 0.5, 3.6, 50), (1.8, 1, 1.8), "ad_brown")
    for x in range(-14, 15, 7):
        cabbage(x, -8, 35)
    m.box(-4, -51, 0, 4, -49, 7, "wood_warm")                    # a crate of it, for whoever comes by
    return m


def plot_spray():
    """The arm that waters it all, its fall of drops with it."""
    m = Fine(120, 12, 30)
    X, Y, Z = grid(m)
    rnd = random.Random(82)
    m.fill((np.hypot(X, Y) < 2) & (Z >= 14) & (Z < 24), "copper")
    limb(m, (-26, 0, 25), (26, 0, 25), 1.3, 1.3, "copper")
    for s in (-1, 1):
        m.ellipsoid((s * 26, 0, 25), (2.2, 2.2, 2.2), "corv_gold2")
        for k in range(46):
            t = rnd.random()
            x = s * (27 + 30 * t)
            z = 26 + 5 * t - 28 * t * t
            m.box(x, rnd.uniform(-3, 3) * t, z, x + 1, 0, z + 1.6, "ad_ice" if k % 3 else "ad_sky")
    return m


def plot_lights():
    """Bulbs strung between two poles."""
    m = Fine(148, 10, 74)
    for s in (-1, 1):
        m.box(s * 70 - 1, -1, 0, s * 70 + 1, 1, 70, "ad_navy")
        m.box(s * 70 - 3, -3, 0, s * 70 + 3, 3, 3, "steel2")
    for k in range(29):
        x = -70 + k * 5
        z = 68 - 14 * (1 - (x / 70.0) ** 2)
        x2 = x + 5
        if x2 <= 70:
            limb(m, (x, 0, z), (x2, 0, 68 - 14 * (1 - (x2 / 70.0) ** 2)), 0.6, 0.6, "umbra_black")
        if k % 2:
            m.ellipsoid((x, 0, z - 2.4), (1.6, 1.6, 2), "neon_amber")
    return m


# ------------------------------------------------- Archfoot: the dig


def dig_pit():
    """The paving taken up, the sand under it, boards, a tent and string."""
    m = Fine(172, 118, 34)
    X, Y, Z = grid(m)
    n = noise(m, 10, 90)[:, :, :1]
    n1 = noise(m, 3, 91)[:, :, :1]
    rnd = random.Random(90)
    d = np.hypot(X / 82.0, Y / 56.0) + (n - 0.5) * 0.3
    flat = Z < 1
    m.fill((d < 0.97) & flat, "ter_rego2")
    m.fill((d < 0.97) & flat & (n1 > 0.7), "ter_rego1")
    m.fill((d < 0.66) & flat, "oru_stone3")
    m.fill((d < 0.66) & flat & (n1 > 0.7), "ter_rego2")
    m.fill((np.abs(d - 0.66) < 0.02) & flat, "oru_indigo")
    heap = np.maximum(0, 15 * (1 - np.hypot((X - 54) / 24.0, (Y - 24) / 18.0)) + (n1 - 0.5) * 3)
    m.fill((Z < heap) & (np.hypot((X - 54) / 24.0, (Y - 24) / 18.0) < 1), "ter_rego1")
    m.fill((Z < heap) & (Z > heap - 1.5) & (n1 > 0.62), "ter_rego2")
    for _ in range(16):                                          # paving slabs stacked and lying about
        t = rnd.uniform(0, TAU)
        x, y = math.cos(t) * 76, math.sin(t) * 51
        m.box(x - 5, y - 4, 0, x + 4, y + 3, 2, "deck2")
        m.box(x - 5, y - 4, 1.5, x + 4, y - 3, 2, "steel2")
    for k in range(4):
        m.box(-70, 26, k * 2.5, -58, 36, k * 2.5 + 2, "deck2")
    for x in range(-48, 49, 16):                                 # pegs, their squares marked with string
        for y in (-38, -22):
            m.box(x, y, 0, x + 1, y + 1, 5, "ad_red")
        m.box(x, -38, 3.5, x + 0.6, -22, 4, "ad_cream")
    for y in (-38, -22):
        m.box(-48, y, 3.5, 48, y + 0.6, 4, "ad_cream")
    for x, y, c in ((-36, -31, "ad_teal"), (-4, -30, "ad_silver"), (28, -32, "corv_gold2")):       # what has come up so far
        m.ellipsoid((x, y, 1), (3.6, 2.6, 2.6), c)
        m.box(x - 1, y - 1, 2, x + 1, y + 1, 4, c)
    m.box(-52, -10, 1, -20, -4, 3, "wood_warm")                  # boards to walk on
    m.box(20, -14, 1, 58, -8, 3, "wood_warm")
    for k in range(12):                                          # an awning over the finds table
        z = 26 - abs(k - 6) * 0.9
        m.box(-74 + k * 2, -8, z, -72 + k * 2, 14, z + 1, "ad_cream" if k % 4 < 2 else "ad_coral")
    for x in (-74, -52):
        for y in (-8, 13):
            m.box(x, y, 0, x + 1, y + 1, 22, "wood_warm2")
    m.box(-71, -2, 8, -54, 8, 10, "wood_warm")
    m.box(-68, 0, 10, -65, 3, 13, "neon_amber")
    m.box(-62, 1, 10, -58, 5, 12, "ad_teal")
    return m


def dig_arch():
    """A gate older than the city, a third of it still in the ground."""
    m = Fine(118, 30, 92)
    X, Y, Z = grid(m)
    n = noise(m, 5, 92)
    a0 = 0.07
    U, W = X * math.cos(a0) + (Z - 30) * math.sin(a0), -X * math.sin(a0) + (Z - 30) * math.cos(a0)
    r, a = np.hypot(U, W), np.arctan2(W, U)
    ring = (r < 54) & (r > 38 + (n - 0.5) * 2) & (np.abs(Y) < 9)
    seg = (a / TAU * 24) % 1
    m.fill(ring, "oru_stone")
    m.fill(ring & (n > 0.56), "oru_stone3")
    m.fill(ring & (seg < 0.07), 0)
    m.fill(ring & (np.abs(r - 46) < 5) & (Y < -7.5), 0)
    m.fill(ring & (np.abs(r - 46) < 5) & (Y < -6) & (seg >= 0.07), "oru_indigo")
    m.fill(ring & (np.abs(r - 39.6) < 1.4), "corv_gold2")
    m.fill(ring & (np.abs(r - 46) < 4.4) & (Y < -6) & (np.abs(np.sin(a * 72) * 2 - (r - 46)) < 0.35), "ad_navy")       # a line of cutting along it
    m.fill(ring & (r > 52) & ((seg * 4) % 1 < 0.08), "oru_stone3")
    m.fill((r < 54) & (r > 49) & (np.abs(a - 1.1) < 0.12), 0)    # a piece it has lost
    solid = m.g > 0
    top = solid & ~np.roll(solid, -1, 2)
    m.fill(top & (n > 0.55), "ad_pine")
    m.fill((np.abs(np.abs(X) - 46) < 13 - Z * 0.8) & (Z < 14) & (np.abs(Y) < 13 - Z * 0.6), "ter_rego1")
    return m


DIG_RUNES = 9


def _rune(k):
    """One sign out of its groove, lit."""
    m = Fine(12, 4, 12)
    rnd = random.Random(300 + k)
    p = [(rnd.choice((-3, 0, 3)), rnd.choice((2, 5, 8))) for _ in range(4)]
    for a, b in zip(p, p[1:]):
        limb(m, (a[0], 0, a[1]), (b[0], 0, b[1]), 0.9, 0.9, "ad_cyan")
    m.ellipsoid((p[0][0], 0, p[0][1]), (1.4, 1, 1.4), "ad_ice")
    return m


# ------------------------------------------------- Earshot: the dishes


def dish_deck():
    """The listening garden: a floor of cable runs under grating, moss where
    nobody walks, a bench to hear it from."""
    m = Fine(156, 118, 20)
    X, Y, Z = grid(m)
    n = noise(m, 7, 95)[:, :, :1]
    rnd = random.Random(95)
    on = cut8(X, Y, 74, 55, 26)
    m.fill(on & (Z < 3), "oru_indigo")
    m.fill(cut8(X, Y, 72, 53, 25.2) & (Z >= 2) & (Z < 4), "deck2")
    m.fill(cut8(X, Y, 72, 53, 25.2) & ~cut8(X, Y, 70, 51, 24.4) & (Z >= 2) & (Z < 4), "corv_gold2")
    moss = cut8(X, Y, 66, 47, 23) & (n > 0.5)
    m.fill(moss & (Z >= 3) & (Z < 5), "ad_pine")
    f = noise(m, 1.6, 96)
    m.fill(moss & (Z >= 4) & (Z < 5) & (n + f * 0.5 > 0.92), "ad_green")
    slat = cut8(X, Y, 70, 51, 24.4) & (Z >= 3) & (Z < 4) & ~moss
    m.fill(slat & ((X % 12 < 0.5) | (Y % 12 < 0.5)), "umbra_black")
    m.fill(slat & (np.floor(X / 12) % 3 == 1) & (np.floor(Y / 12) % 2 == 0) & (Y % 2 < 1), "opt_iron2")       # some of it grating
    for (x0, y0), (x1, y1) in (((-46, 8), (0, 14)), ((44, 10), (0, 14)), ((-28, -26), (0, 14)), ((32, -28), (0, 14))):
        for q in (-2, 0, 2):
            limb(m, (x0, y0 + q, 4), (x1, y1 + q, 4), 0.9, 0.9, ("ad_orange", "ad_silver", "ad_teal")[(q + 2) // 2])
    for _ in range(30):
        x, y = rnd.uniform(-60, 60), rnd.uniform(-40, 42)
        i, j = int((x + 78) * 2), int((y + 59) * 2)
        if n[i, j, 0] > 0.53:
            tuft(m, rnd, x, y, 4, rnd.uniform(4, 8), 4)
    m.box(-14, -46, 7, 14, -39, 9, "wood_warm")
    for x in (-12, 10):
        m.box(x, -45, 3, x + 2, -40, 7, "steel2")
    return m


def _dish(r, h, c):
    """A dish on its mast, looking east and up."""
    m = Fine(2 * r + 22, 2 * r + 8, h + 2 * r + 4)
    X, Y, Z = grid(m)
    m.fill((np.hypot(X, Y) < 2.6) & (Z < h), "steel2")
    m.fill((np.hypot(X, Y) < 4.6) & (Z < 5), "oru_indigo")
    m.fill((np.hypot(X, Y) < 4) & (np.abs(Z - h + 2) < 4), "corv_gold2")
    e = 0.62                                                     # how far up it looks
    U = X * math.cos(e) + (Z - h - 4) * math.sin(e)
    W = -X * math.sin(e) + (Z - h - 4) * math.cos(e)
    d = np.hypot(W, Y)
    s = 0.42 * d * d / r
    turn = np.arctan2(W, Y)
    m.fill((d < r) & (U > s - 1.6) & (U < s + 0.8), "steel")
    m.fill((d < r) & (U > s - 0.6) & (U < s + 0.8) & ((np.abs(np.sin(turn * 6)) * d < 0.5) | (np.abs(d - r * 0.8) < 0.3) | (np.abs(d - r * 0.3) < 0.3)), "steel2")
    m.fill((d < r) & (U > s - 1.6) & (U < s - 0.4), c)
    m.fill((d < r) & (d > r - 1.8) & (U > s - 1.8) & (U < s + 1.2), c)
    m.fill((d < r) & (np.abs(np.hypot(W, Y) - r * 0.55) < 0.6) & (U > s - 0.6) & (U < s + 0.8), "steel2")
    tip = np.array((math.cos(e) * r * 0.72, 0, math.sin(e) * r * 0.72 + h + 4))
    for t in (0.5, 2.6, 4.7):
        w, y = math.cos(t) * r * 0.7, math.sin(t) * r * 0.7
        u = 0.42 * (r * 0.7) ** 2 / r
        limb(m, (u * math.cos(e) - w * math.sin(e), y, h + 4 + u * math.sin(e) + w * math.cos(e)), tip, 0.6, 0.6, "corv_gold2")
    m.ellipsoid(tuple(tip), (2, 2, 2), "neon_amber")
    return m


def dish_a():
    return _dish(24, 34, "ad_coral")


def dish_b():
    return _dish(17, 26, "ad_teal")


def dish_c():
    return _dish(12, 20, "ad_yellow")


# ------------------------------------- Thousandvoice: the resin choir

CHOIR = ((0, 14, 84, 12), (-32, 6, 66, 10), (31, 8, 72, 10), (-56, -10, 46, 9), (56, -8, 50, 9), (-20, -22, 34, 8), (22, -22, 38, 8))   # x, y, height, girth


def choir_floor():
    """Shell grown over the paving in plates, veins between them."""
    m = Fine(164, 112, 12, "nest")
    X, Y, Z = grid(m)
    n = noise(m, 9, 101)[:, :, :1]
    cells = [(math.cos(k * 2.399) * 76 * math.sqrt((k + 0.5) / 60), math.sin(k * 2.399) * 50 * math.sqrt((k + 0.5) / 60)) for k in range(60)]
    ds = np.sort(np.stack([np.hypot(X - x, (Y - y) * 1.2) for x, y in cells]), axis=0)
    o = np.hypot(X / 78.0, Y / 52.0) + (n - 0.5) * 0.2
    gap = ds[1] - ds[0]
    m.fill((o < 1) & (Z < 1), "vn_deep")
    m.fill((o < 1) & (gap < 0.7) & (Z < 1), "vn_vein2")
    high = np.clip(gap * 0.5, 0, 4) * np.clip((1.05 - o) * 4, 0, 1)
    plate = (o < 0.98) & (gap >= 1.6) & (Z < 1 + high)
    m.fill(plate, "vn_shell2")
    m.fill(plate & (Z > high - 0.6), "vn_edge")
    m.fill(plate & (Z > high - 0.6) & (n > 0.56), "vn_shell2")
    return m


def _choir(k, lit):
    """A pillar of resin held in claws of shell, the voice inside it dim or
    singing."""
    _x, _y, h, r0 = CHOIR[k]
    m = Fine(2 * r0 + 20, 2 * r0 + 20, h + 6, "nest")
    X, Y, Z = grid(m)
    n = noise(m, 5, 110 + k)
    a, r = np.arctan2(Y, X), np.hypot(X, Y)
    t = Z / h
    w = r0 * (0.62 + 0.38 * np.cos(t * math.pi * 1.5) ** 2) * (1 - 0.18 * t) + 0.8 * np.cos(a * 5 + Z * 0.16)
    body = (r < w) & (Z < h)
    m.fill(body, "vn_resin" if lit else "vn_resin2")
    m.fill(body & (n > 0.60), "vn_resin2" if lit else "vn_slime")
    m.fill(body & (np.abs((n * 9) % 1 - 0.5) < 0.05), "vn_resin3" if lit else "vn_resin")            # rings, as amber has
    m.fill(body & (np.abs(np.sin(a * 2.5 + Z * 0.08)) < 0.14), "vn_resin2")
    core = body & (r > w - 2.5) & (np.abs(np.sin(Z * 0.21 + a * 1.5)) < 0.14) & (t > 0.2) & (t < 0.86)
    m.fill(core, "vn_yolk" if lit else "vn_resin3")
    m.fill((r < w - 3) & (Z > h - 5), 0)
    m.fill((r < w - 3) & (Z > h - 7) & (Z <= h - 5), "vn_yolk" if lit else "vn_vein2")
    m.fill((r < w + 1.2) & (Z > h - 3) & (Z < h), "vn_shell2")
    m.fill((r < w + 1.2) & (Z > h - 1) & (Z < h) & (np.abs(np.sin(a * 4)) < 0.5), "vn_edge")
    for i in range(5):                                           # the claws
        q = i * TAU / 5 + 0.3 * k
        c, s_ = math.cos(q), math.sin(q)
        p = [(c * (r0 + 7), s_ * (r0 + 7), 0), (c * (r0 + 6), s_ * (r0 + 6), h * 0.18), (c * (r0 + 1), s_ * (r0 + 1), h * 0.34)]
        limb(m, p[0], p[1], 3.2, 2.4, "vn_shell2")
        limb(m, p[1], p[2], 2.4, 0.9, "vn_edge")
        limb(m, p[2], (c * (r0 - 2), s_ * (r0 - 2), h * 0.42), 0.9, 0.5, "vn_bone")
    return m


# --------------------------------------------- Kethmaw: the lantern plant


def mire_pool():
    """A pool of the mire in a lip of root and shell."""
    m = Fine(172, 120, 22, "nest")
    X, Y, Z = grid(m)
    n = noise(m, 8, 121)[:, :, :1]
    n1 = noise(m, 3, 122)
    a = np.arctan2(Y / 54.0, X / 80.0)
    o = np.hypot(X / 80.0, Y / 54.0) + (n - 0.5) * 0.16 + 0.03 * np.cos(a * 7)
    lip = 9 * np.clip(1 - np.abs(o - 0.88) / 0.13, 0, 1) ** 0.5
    m.fill((o < 1) & (Z < 1), "vn_deep")
    m.fill((o < 1.01) & (Z < lip), "vn_shell")
    m.fill((o < 1.01) & (Z < lip) & (n1 > 0.55), "vn_shell2")
    m.fill((o < 1.01) & (Z < lip) & (Z > lip - 1.6) & (n1 > 0.42), "vn_edge")
    m.fill((o < 0.8) & (Z >= 1) & (Z < 4), "liq_violet")
    for k in range(17):                                          # shell thorns out of the lip
        t = k * TAU / 17 + 0.1
        x, y = math.cos(t) * 73, math.sin(t) * 48
        if abs(x) < 20 and y < 0:
            continue
        limb(m, (x, y, 5), (x * 1.06, y * 1.08, 13 + 5 * (k % 3)), 2.2, 0.6, "vn_shell2")
        limb(m, (x * 1.05, y * 1.06, 11 + 4 * (k % 3)), (x * 1.06, y * 1.08, 14 + 5 * (k % 3)), 0.9, 0.5, "vn_bone")
    return m


def _mire_plant(f):
    """The plant itself, at one moment of its sway: a bulb with its mouth to
    the sky and arms with a light at the end of each."""
    m = Fine(122, 90, 110, "nest")
    m.most = 30
    X, Y, Z = grid(m)
    n = noise(m, 5, 125)
    ph = f * TAU / 6
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    w = 18 * np.sin(np.clip((Z + 6) / 46.0, 0, 1) * math.pi) ** 0.7
    bulb = (r < w + 1.2 * np.cos(a * 8)) & (Z < 38)
    m.fill(bulb, "vn_flesh")
    m.fill(bulb & (np.cos(a * 8) > 0.55), "vn_ridge")
    m.fill(bulb & (np.cos(a * 8) < -0.8), "vn_flesh2")
    m.fill(bulb & (n > 0.68), "vn_flesh3")
    m.fill((r < 8) & (Z > 28) & (Z < 40), 0)
    m.fill((r < 9) & (Z > 26) & (Z < 30), "vn_yolk")
    for i in range(8):                                           # lips of the mouth
        q = i * TAU / 8 + 0.2
        c, s = math.cos(q), math.sin(q)
        limb(m, (c * 9, s * 9, 34), (c * 15, s * 13, 44 + 1.5 * math.sin(ph + i)), 3.2, 1.0, "vn_vat" if i % 2 else "vn_ridge")
    for i in range(9):
        q = i * TAU / 9 + 0.15
        c, s = math.cos(q), math.sin(q) * 0.72
        L = 28 + 7 * (i % 3)
        top = 62 + 16 * ((i * 4) % 3)
        p = np.array((c * 13, s * 13, 14.0))
        for k in range(1, 13):
            t = k / 12.0
            sway = 6.5 * t * t * math.sin(ph + i * 1.3 - t * 2.2)
            e = np.array((c * (13 + L * t ** 0.8) + sway, s * (13 + L * t ** 0.8) + sway * 0.3, 14 + top * math.sin(t * 2.2) / 1.0))
            e[2] = max(4.0, min(100.0, e[2]))
            limb(m, p, e, 3.4 - 2.2 * t + 0.2, 3.3 - 2.2 * t, "vn_shell2")
            m.dot(e[0], e[1], e[2], "vn_edge", 3.7 - 2.2 * t)
            if k % 2 == 0:
                m.dot(e[0], e[1] - 2.6 + 1.6 * t, e[2] - 0.4, "vn_vat", 1.1 - 0.4 * t)
            p = e
        m.ellipsoid(tuple(p - (0, 0, 4)), (3.6, 3.6, 5), "vn_yolk")
        m.ellipsoid(tuple(p + (0, 0, 0)), (3.0, 3.0, 2), "vn_shell2")
    return m


# ------------------------------------------ Prismhollow: the light maze

PANES, PANE_R = 8, 56


def maze_floor():
    """A round of dark polished stone with a rose let into it in glass."""
    m = Fine(152, 152, 4)
    X, Y, Z = grid(m)
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    m.fill((r < 72) & (Z < 2), "ad_night")
    m.fill((r < 72) & (r > 70) & (Z < 3), "corv_gold2")
    m.fill((r < 70) & (r > 48) & (Z >= 1) & (Z < 2) & ((np.abs((r - 48) % 7.4) < 0.5) | (((a / TAU * 40 + 0.5 * (np.floor((r - 48) / 7.4) % 2)) % 1) < 0.03)), "ad_navy")
    m.fill((r < 48) & (r > 47) & (Z < 2), "steel2")
    petal = np.abs(np.sin(a * 4)) ** 0.6 * 40
    m.fill((r < petal) & (r > 4) & (Z >= 1) & (Z < 2), "ad_violet")
    m.fill((r < petal - 4) & (r > 6) & (Z >= 1) & (Z < 2) & (np.floor(a / TAU * 8) % 2 == 0), "ad_blue")
    m.fill((r < petal * 0.55) & (r > 6) & (Z >= 1) & (Z < 2), "ad_teal")
    lead = (r > 4) & (r < 47) & (Z >= 1) & (Z < 2)
    m.fill(lead & ((np.abs(r - petal) < 0.5) | (np.abs(r - petal * 0.55) < 0.4) | ((r < petal) & (np.abs(np.sin(a * 4 + math.pi / 2)) * r < 1.2))), "steel2")
    m.fill((r < 5) & (Z < 3), "corv_gold2")
    for k in range(PANES):
        t = k * TAU / PANES
        m.fill((np.hypot(X - math.cos(t) * PANE_R, Y - math.sin(t) * PANE_R) < 7) & (Z < 3), "steel2")
        m.fill((np.hypot(X - math.cos(t) * PANE_R, Y - math.sin(t) * PANE_R) < 5) & (Z < 3), "corv_gold2")
    return m


def maze_pane():
    """One tall mirror on its pivot, faces east and west."""
    m = Fine(8, 26, 60)
    X, Y, Z = grid(m)
    top = 54 - np.abs(Y) * 0.9
    on = (np.abs(X) < 1.6) & (np.abs(Y) < 11) & (Z > 4) & (Z < top)
    m.fill(on, "corv_gold2")
    glass = (np.abs(X) < 1.7) & (np.abs(Y) < 9.4) & (Z > 6) & (Z < top - 2)
    m.fill(glass, "ad_blue")
    m.fill(glass & (Z > 24 + 2 * np.sin(Y * 0.6)), "ad_sky")
    m.fill(glass & (np.abs((Y + Z * 0.6) % 26 - 13) < 1.6), "ad_ice")
    m.fill(glass & (np.abs((Y + Z * 0.6) % 26 - 16.5) < 0.5), "ad_ice")
    m.fill(on & ~glass & (np.abs(Z % 6 - 3) < 0.5), "ad_brown")
    m.dot(0, 0, 54.5, "corv_gold2", 1.4)
    m.fill(glass & (Z < 16), "ad_blue")
    m.fill((np.hypot(X, Y) < 1.6) & (Z < 6), "steel2")
    return m


def _beam(k):
    """A length of light from one mirror to the next, in one of its colours."""
    L = int(2 * PANE_R * math.sin(3 * math.pi / PANES)) - 4
    m = Fine(L, 6, 6)
    c = ("ad_red", "ad_orange", "ad_yellow", "ad_lime", "ad_cyan", "ad_sky", "ad_violet", "ad_pink")[k]
    m.fill((np.abs(grid(m)[1]) < 0.7) & (np.abs(grid(m)[2] - 3) < 0.7), c)
    return m


# --------------------------------------------- Warmcomb: the shell bath


def bath_pool():
    """Warm water in a ring of comb, the cells round it lit."""
    m = Fine(164, 118, 12, "nest")
    X, Y, Z = grid(m)
    n = noise(m, 7, 131)[:, :, :1]
    o = np.hypot(X / 77.0, Y / 54.0)
    m.fill((o < 1) & (Z < 1), "vn_deep")
    q, p = Y / 7.0, X / 8.0 + (np.floor(Y / 7.0) % 2) * 0.5
    cell = np.maximum(np.abs(p % 1 - 0.5), np.abs(q % 1 - 0.5) * 0.9)
    ring = (o < 0.98) & (o > 0.7)
    m.fill(ring & (Z < 7), "vn_resin2")
    m.fill(ring & (cell > 0.36) & (Z < 8), "vn_shell2")
    m.fill(ring & (cell > 0.36) & (Z >= 7.5) & (Z < 8), "vn_edge")
    m.fill(ring & (cell <= 0.36) & (Z >= 5), 0)
    m.fill(ring & (cell <= 0.36) & (Z >= 4) & (Z < 5) & (n > 0.60), "vn_resin3")
    m.fill((o < 0.7) & (Z >= 1) & (Z < 5), "liq_lit")
    m.fill((np.abs(o - 0.7) < 0.02) & (Z < 9), "vn_bone2")
    m.fill((np.abs(o - 0.7) < 0.02) & (Z < 9) & (((np.arctan2(Y / 54.0, X / 77.0) / TAU * 70) % 1) < 0.45), "vn_bone")
    return m


BATH_F = 4


def _bath_shell(f):
    """A great ribbed shell over the back of the pool; it lifts a little and
    settles, as if it were still breathing."""
    m = Fine(148, 74, 104, "nest")
    m.most = 40
    X, Y, Z = grid(m)
    lift = 5.0 * f / (BATH_F - 1)
    # a fan: ribs out of the hinge at the back, curling over to the front
    dx, dz = X / 68.0, (Z - 6) / (86.0 + lift)
    r, a = np.hypot(dx, dz), np.arctan2(dz, dx)
    rib = np.cos(a * 15)
    yy = 28 - 62 * np.clip(r, 0, 1) ** 2.3 + 2.0 * rib
    edge = 0.96 + 0.035 * rib
    skin = (r < edge) & (Z > 5) & (np.abs(Y - yy) < 2.4)
    m.fill(skin, "vn_bone")
    m.fill(skin & (rib < -0.4), "vn_bone2")
    m.fill(skin & (np.abs((r * 5) % 1 - 0.5) < 0.1), "vn_tendon")
    m.fill(skin & (r > edge - 0.05), "vn_egg")
    m.fill(skin & (Y < yy - 1.2) & (r < edge - 0.05) & (rib > 0.2), "vn_tendon")
    m.fill((np.hypot(X / 20.0, (Y - 28) / 8.0) < 1) & (Z < 14), "vn_shell2")
    m.fill((np.hypot(X / 20.0, (Y - 28) / 8.0) < 1) & (Z >= 12) & (Z < 14), "vn_edge")
    return m


# ------------------------------------------ Gatecomb: the arch of two hands


def _half_arch(X, Z):
    r = np.hypot(X / 60.0, Z / 84.0)
    return (r < 1) & (r > 0.74), r, np.arctan2(Z / 84.0, X / 60.0)


def pact_steel():
    """The west half, laid in blocks by people."""
    m = Fine(66, 30, 90)
    X, Y, Z = grid(m)
    X = X - 31
    on, r, a = _half_arch(X, Z)
    on = on & (X < 0) & (np.abs(Y) < 11)
    k = a / math.pi * 22
    m.fill(on, "ter_rego1")
    m.fill(on & (np.floor(k) % 2 == 0), "oru_stone3")
    m.fill(on & ((k % 1) < 0.1), "oru_indigo")
    m.fill(on & (np.abs(r - 0.96) < 0.03), "steel2")
    m.fill(on & (np.abs(r - 0.76) < 0.02), "corv_gold2")
    m.fill(on & (Y < -9) & (np.abs(r - 0.86) < 0.025) & (np.abs(k % 1 - 0.5) < 0.2), "neon_amber")
    m.fill((X < -40) & (np.abs(Y) < 14) & (Z < 7), "oru_stone3")
    m.fill((X < -39) & (np.abs(Y) < 14.6) & (Z >= 6) & (Z < 8), "corv_gold2")
    rnd = random.Random(140)
    for _ in range(9):
        q = rnd.uniform(2.2, 3.0)
        x, z = math.cos(q) * 61, math.sin(q) * 85
        trail(m, rnd, x + 31, -9, z, z - rnd.uniform(6, 18))
    return m


def pact_shell():
    """The east half, grown to meet it by the Vharr."""
    m = Fine(66, 34, 92, "nest")
    X, Y, Z = grid(m)
    n = noise(m, 5, 141)
    X = X + 31
    r = np.hypot(X / 60.0, Z / 84.0)
    a = np.arctan2(Z / 84.0, X / 60.0)
    k = a / (math.pi / 2) * 7
    bulge = 0.03 * np.sin((k % 1) * math.pi)
    w = 9 + 3 * np.sin((k % 1) * math.pi)
    on = (r < 0.97 + bulge) & (r > 0.76 - bulge) & (X > 0) & (np.abs(Y) < w)
    m.fill(on, "vn_shell2")
    m.fill(on & (n > 0.56), "vn_shell")
    m.fill(on & ((k % 1) < 0.14), "vn_resin3")
    m.fill(on & (r > 0.94), "vn_edge")
    m.fill(on & (Y < -w + 2) & (np.abs(r - 0.86) < 0.035) & (np.abs(k % 1 - 0.55) < 0.2), "vn_yolk")
    for i in range(6):
        q = (i + 0.8) / 7 * math.pi / 2
        c, s = math.cos(q), math.sin(q)
        limb(m, (c * 59 - 31, 0, s * 82), (c * 66 - 31, 0, min(90, s * 91)), 2.2, 0.5, "vn_bone")
    foot = (np.hypot((X - 49) / 14.0, Y / 15.0) < 1) & (Z < 9 - 5 * np.hypot((X - 49) / 14.0, Y / 15.0))
    m.fill(foot, "vn_flesh2")
    m.fill(foot & (n > 0.5), "vn_ridge")
    return m


def pact_table():
    """A round table under it, one kettle, two kinds of cup, two kinds of
    seat."""
    m = Fine(72, 46, 26)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y * 1.1)
    m.fill((np.hypot(X, Y) < 3) & (Z < 9), "corv_gold2")
    m.fill((r < 14) & (Z >= 9) & (Z < 11), "wood_warm")
    m.fill((r < 14.6) & (r > 13) & (Z >= 9) & (Z < 11), "corv_gold2")
    m.ellipsoid((0, 1, 14), (4, 4, 3.4), "ad_teal")
    m.ellipsoid((0, 1, 17.4), (1.4, 1.4, 1), "corv_gold")
    limb(m, (3, 0, 13), (7, -1, 16), 1.0, 0.7, "ad_teal")
    limb(m, (-3, 1, 16), (-5, 1, 14), 0.7, 0.7, "corv_gold2")
    m.fill((np.hypot(X + 9, Y + 4) < 1.8) & (Z >= 11) & (Z < 13.6), "ad_cream")
    m.fill((np.hypot(X - 9, Y + 5) < 2.6 - 0.4 * (Z - 11)) & (Z >= 11) & (Z < 13), "ad_orange")
    m.fill((np.hypot(X + 25, Y) < 7) & (Z < 7), "steel2")       # a stool, and a cushion of moss for the other
    m.fill((np.hypot(X + 25, Y) < 7) & (Z >= 6) & (Z < 8), "ad_maroon")
    m.ellipsoid((26, 0, 2), (9, 8, 5), "ad_pine")
    m.ellipsoid((26, 0, 4), (7, 6, 3.4), "ad_teal")
    return m


MODELS = {"vx_wo_" + f.__name__: f for f in (
    quench_floor, quench_kiln, quench_arms, quench_bar, quench_bar_hot, quench_bar_cool, quench_puff,
    lift_shaft, lift_front, lift_frame, lift_sheave, lift_sheave_f1, lift_sheave_f2, lift_cage, lift_rope,
    chute_base, chute_back, chute_front, chute_tower,
    harp_base, harp_arch, beacon_pool, beacon_tower, beacon_star, beacon_star_f1,
    scales_pool, scales_post, scales_pan, scales_pan_full, scales_stream, scales_spill, hearth_bell, hearth_spark,
    glass_bed, stacks_plinth, yacht_pond, yacht_a, yacht_b, yacht_c,
    bells_frame, hover_pool, hover_isle, hover_rotor, hover_fall, tune_case, plot_beds, plot_spray, plot_lights,
    dig_pit, dig_arch, dish_deck, dish_a, dish_b, dish_c,
    choir_floor, mire_pool, maze_floor, maze_pane, bath_pool, pact_steel, pact_shell, pact_table)}
for _k in range(len(CHOIR)):
    MODELS["vx_wo_choir_%d" % _k] = lambda k=_k: _choir(k, False)
    MODELS["vx_wo_choir_%d_lit" % _k] = lambda k=_k: _choir(k, True)
for _k in range(6):
    MODELS["vx_wo_mire_plant_%d" % _k] = lambda k=_k: _mire_plant(k)
for _k in range(PANES):
    MODELS["vx_wo_maze_beam_%d" % _k] = lambda k=_k: _beam(k)
for _k in range(BATH_F):
    MODELS["vx_wo_bath_shell_%d" % _k] = lambda k=_k: _bath_shell(k)
for _k in range(len(BELLS)):
    for _f, _n in ((-1, "_l"), (0, ""), (1, "_r")):
        MODELS["vx_wo_bells_%d%s" % (_k, _n)] = lambda k=_k, f=_f: _bell(k, f)
for _k in range(TUNE_F):
    MODELS["vx_wo_tune_drum_%d" % _k] = lambda k=_k: _tune_drum(k)
for _k in range(DIG_RUNES):
    MODELS["vx_wo_dig_rune_%d" % _k] = lambda k=_k: _rune(k)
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
