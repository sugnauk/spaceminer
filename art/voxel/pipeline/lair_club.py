"""Galaxy at Large: aboard the Last Call (stations/lair_deck.gd), a luxury
liner nobody came back for: the pool, the fight pit's gate, stands and board,
the lounge where the Evening Set plan a job, and what the passengers left.
Also the vault a break-in opens (planets/after_hours.gd "bank") and the pit's
floor (stations/pit_fight.gd). Same grid and same dirt as lair_decks.py.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lair_club.py [piece ...] [--fast]

Out: vx_ld_<piece>, vx_rf_vault, vx_rf_vault_open.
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
from lair_decks import bottle, chain  # noqa: E402
from mother_decks import crate, done, line3, tube  # noqa: E402

M = V.M
GOLD = "corv_gold2"


def pool():
    """The pool, still lit from under. Nobody has cleaned it, or swum in it twice."""
    rnd = random.Random(5)
    m = V.Model(140, 84, 14)
    x, y, z = m._grid()
    d = np.broadcast_to(np.hypot(np.maximum(np.abs(x) - 28, 0), y), m.g.shape)
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    m.fill((d < 40) & (d >= 31) & (zz < 5), "ivory2")
    m.fill((d < 40) & (d >= 38.5) & (zz < 6), GOLD)
    m.fill((d < 33) & (d >= 31) & (zz < 6), "corv_navy2")
    m.fill((d < 31) & (zz < 2), "corv_navy")
    m.fill((d < 31) & (zz >= 2) & (zz < 3), "liq_river")
    m.fill((d < 40) & (d >= 34) & (zz >= 4) & (zz < 5) & (np.mod(np.floor(xx), 9) < 1), "grime")
    for q in range(16):                                        # the lamps round it: some work
        a = q * math.tau / 16
        px, py = 28 * np.sign(math.cos(a)) * min(1, abs(math.cos(a)) * 1.6) + 32 * math.cos(a), 32 * math.sin(a)
        m.box(px - 1, py - 1, 3, px + 1, py + 1, 5, "neon_red" if q % 3 else "dark")
    for q in range(9):                                         # glasses, a chair, a hat
        px, py = rnd.uniform(-46, 46), rnd.uniform(-20, 20)
        m.box(px, py, 3, px + rnd.randint(1, 4), py + 2, 4, rnd.choice(["ivory2", "wood_warm2", "soot", "leaf1"]))
    m.box(12, -6, 2, 26, 4, 4, "wood_warm2")                   # a lounger, on its side
    m.box(13, 3, 3, 25, 5, 8, "fabric_oat2")
    for s in (-1, 1):                                          # the ladder out
        tube(m, [(58, s * 4, 4), (58, s * 4, 11), (52, s * 4, 11), (51, s * 4, 3)], "bare_metal", r=0.8)
    return done(m, 5, dapple=0.14)


def lounger(v):
    m = V.Model(24, 44, 18)
    wood = ["wood_warm2", "bark2"][v]
    for x in (-8, 6):
        m.box(x, -18, 3, x + 2, 16, 5, wood)
        for y in (-17, 0, 13):
            m.box(x, y, 0, x + 2, y + 2, 3, wood)
    m.box(-7, -18, 5, 7, 4, 7, ["fabric_oat2", "red_dark"][v])
    for k in range(9):
        m.box(-7, 4 + k, 5 + k * 0.9, 7, 6 + k, 7 + k * 0.9, ["fabric_oat2", "red_dark"][v])
    for y in range(-15, 4, 5):
        m.box(-7, y, 6, 7, y + 1, 7.4, ["grime", "umbra_black"][v])
    if v:
        m.box(-3, -14, 7, 4, -8, 9, "ivory2")                  # somebody's coat
    else:
        bottle(m, 9, -4, 0, "teal2", 5)
    return done(m, 12 + v, dapple=0.18)


def booth():
    """A round booth in buttoned leather with its own lamp and no way behind you."""
    m = V.Model(60, 52, 40)
    x, y, z = m._grid()
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    d = np.hypot(xx, yy)
    arc = (yy > -8) | (np.abs(xx) > 18)
    m.fill((d < 25) & (d > 14) & (zz < 10) & arc & (yy > -14), "red_dark")
    m.fill((d < 26) & (d > 21) & (zz < 22) & arc & (yy > -14), "red2")
    m.fill((d < 26) & (d > 21) & (zz < 22) & arc & (yy > -14) & (np.mod(np.arctan2(yy, xx) * 7, 1) < 0.14), "red_dark")
    m.fill((d < 27) & (d > 20) & (zz >= 22) & (zz < 24) & arc & (yy > -14), GOLD)
    KI.disc_slab(m, 0, -2, 9, 0, 1, "umbra_black", r0=1)
    m.cylinder((0, -2, 1), 1.6, 11, "z", "brass")
    KI.disc_slab(m, 0, -2, 11, 12, 14, "wood_warm2", r0=1)
    KI.disc_slab(m, 0, -2, 11, 13, 14, "bark2", r0=9)
    m.cylinder((0, 0, 14), 1, 5, "z", "brass")
    KI.disc_slab(m, 0, 0, 3, 19, 22, "lamp_red_dim", r0=1)
    bottle(m, 5, -5, 14, "leaf3", 5)
    m.box(-6, -6, 14, -4, -4, 17, "ivory2")
    m.box(-3, -9, 14, 1, -6, 14.8, "ivory2")
    return done(m, 21, dapple=0.16)


def rope():
    """Brass posts and a rope: this far."""
    m = V.Model(70, 12, 22)
    for x in (-32, 0, 32):
        KI.disc_slab(m, x, 0, 4, 0, 2, "brass", r0=1)
        m.cylinder((x, 0, 2), 1, 14, "z", "brass")
        KI.disc_slab(m, x, 0, 2, 16, 19, GOLD, r0=1)
    for x in (-32, 0):
        tube(m, [(x + 1, 0, 14), (x + 8, 0, 10), (x + 16, 0, 8.5), (x + 24, 0, 10), (x + 31, 0, 14)], "red2", r=1.3)
    return done(m, 23, dapple=0.14)


def chandelier():
    """The ballroom's, where it landed the night she hit."""
    rnd = random.Random(8)
    m = V.Model(96, 80, 40)
    for r, z, n in ((36, 4, 22), (25, 12, 16), (14, 20, 10)):
        pts = [(r * math.cos(a * math.tau / 24), r * 0.86 * math.sin(a * math.tau / 24), z + 4 * math.cos(a * math.tau / 24 + 0.6)) for a in range(25)]
        gone = 5 if r == 36 else -1
        for k in range(24):
            if k not in (gone, gone + 1):
                line3(m, pts[k], pts[k + 1], "brass", r=1.2)
        for q in range(n):
            a = q * math.tau / n + rnd.random() * 0.1
            px, py = r * math.cos(a), r * 0.86 * math.sin(a)
            pz = z + 4 * math.cos(a + 0.6)
            if rnd.random() < 0.8:
                m.box(px - 1, py - 1, pz + 1, px + 1, py + 1, pz + 6, "ivory2")
                m.box(px - 1, py - 1, pz + 6, px + 1, py + 1, pz + 8, "lamp_amber" if rnd.random() < 0.3 else "soot")
    for q in range(6):
        a = q * math.tau / 6
        line3(m, (36 * math.cos(a), 31 * math.sin(a), 5), (3 * math.cos(a), 3 * math.sin(a), 31), "brass", r=0.9)
    m.cylinder((0, 0, 14), 3, 20, "z", GOLD)
    tube(m, [(0, 0, 33), (6, 5, 24), (18, 12, 10), (30, 22, 2), (40, 24, 1)], "opt_iron2", r=1.2)
    for q in range(90):                                        # its glass, everywhere
        a, r = rnd.random() * math.tau, rnd.uniform(6, 46)
        m.box(r * math.cos(a), r * 0.82 * math.sin(a), 0, r * math.cos(a) + 1.4, r * 0.82 * math.sin(a) + 1.4, rnd.randint(1, 3), rnd.choice(["ivory2", "glass_blue2" if "glass_blue2" in M else "ivory", "bare_metal"]))
    return done(m, 31, dapple=0.12)


def piano():
    m = V.Model(62, 58, 34)
    x, y, z = m._grid()
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    body = (np.abs(xx) < 26) & (yy > -14) & (yy < 22 - np.clip(xx + 4, 0, 40) * 0.55)
    m.fill(body & (zz >= 12) & (zz < 20), "umbra_black")
    m.fill(body & (zz >= 19) & (zz < 20) & (xx > -23) & (xx < 23) & (yy > -11) & (yy < 18 - np.clip(xx + 4, 0, 40) * 0.55), "brass")
    for q in range(-20, 20, 3):
        m.box(q, -10, 20, q + 0.9, 14 - max(0, q + 4) * 0.5, 20.6, "bare_metal")
    m.box(-26, -20, 11, 26, -13, 15, "umbra_black")
    m.box(-23, -20, 15, 23, -15, 16, "ivory2")
    for q in range(-22, 22, 4):
        m.box(q, -18, 16, q + 2, -15, 17, "umbra_black")
    for px, py in ((-22, -12), (20, -12), (-18, 14)):
        m.box(px, py, 0, px + 3, py + 3, 12, "umbra_black2")
    for k in range(14):                                        # its lid, up on a stick
        m.box(-26, 4 + k, 21 + k * 0.8, 10 - k, 6 + k, 22.4 + k * 0.8, "umbra_black2")
    line3(m, (-4, -4, 20), (-4, 10, 28), "wood_warm2", r=0.7)
    m.box(-12, -27, 8, 12, -22, 11, "red_dark")
    for px in (-10, 8):
        m.box(px, -26, 0, px + 2, -23, 8, "umbra_black2")
    bottle(m, 18, -5, 20, "leaf3", 5)
    return done(m, 33, dapple=0.1)


def luggage(v):
    """What the passengers meant to come back for."""
    rnd = random.Random(40 + v)
    m = V.Model(58, 32, 34)
    x = -26
    while x < 18:
        z = 0
        w = rnd.randint(13, 18)
        for k in range(rnd.randint(1, 3)):
            h, d = rnd.randint(6, 9), rnd.randint(9, 13)
            c = rnd.choice(["wood_warm2", "red_dark", "corv_navy", "olive2", "bark2", "umbra_black", "teal2"])
            m.box(x, -d, z, x + w, d - 2, z + h, c)
            for q in (3, w - 5):
                m.box(x + q, -d - 0.8, z, x + q + 2, d - 1, z + h + 0.6, "brass" if k % 2 else "bark2")
            m.box(x + w / 2 - 2, -d - 1.4, z + h - 3, x + w / 2 + 2, -d, z + h - 1, "bare_metal")
            if rnd.random() < 0.6:
                m.box(x + 5, -d - 1, z + 2, x + 8, -d, z + 4, rnd.choice(["ivory2", "ochre", "red2"]))
            z += h
        x += w + rnd.randint(0, 2)
    return done(m, 41 + v, dapple=0.2)


def pillar():
    """A ballroom column: ivory once, gold at both ends, a crack and a cable up it."""
    m = V.Model(26, 24, 74)
    KI.disc_slab(m, 0, 0, 10, 0, 4, "umbra_black", r0=1)
    KI.disc_slab(m, 0, 0, 9, 4, 7, GOLD, r0=1)
    m.cylinder((0, 0, 7), 6.4, 56, "z", "fabric_oat2")
    x, y, z = m._grid()
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    d = np.hypot(xx, yy)
    m.fill((d < 6.4) & (d > 5) & (zz > 7) & (zz < 63) & (np.mod(np.arctan2(yy, xx) * 12 / math.tau, 1) < 0.3), "grime")
    m.fill((d < 6.6) & (d > 4) & (zz > 26) & (zz < 60) & (np.abs(xx + (zz - 40) * 0.14 + 1.4 * np.sin(zz * 0.7)) < 0.8) & (yy < 0), "soot")
    KI.disc_slab(m, 0, 0, 8, 62, 66, GOLD, r0=1)
    KI.disc_slab(m, 0, 0, 10, 66, 71, "umbra_black", r0=1)
    tube(m, [(6, -4, 2), (7, -4, 24), (6, -5, 46), (7, -4, 66)], "opt_iron2", r=1)
    m.box(-4, -9, 44, 4, -6, 51, "opt_iron2")
    m.box(-3, -10, 45, 3, -9, 50, "lamp_red")
    return done(m, 45, dapple=0.2)


def mast():
    """A lamp mast over the pit: four hard lights and a red one."""
    m = V.Model(34, 26, 104)
    KI.disc_slab(m, 0, 0, 9, 0, 3, "gunmetal2", r0=1)
    for s in (-1, 1):
        m.box(s * 4 - 1, -1, 3, s * 4 + 1, 1, 84, "opt_iron2")
    for q in range(6, 82, 8):
        line3(m, (-4, 0, q), (4, 0, q + 7), "gunmetal", r=0.7)
    m.box(-15, -4, 84, 15, 2, 88, "gunmetal2")
    for x in (-13, -5, 3, 11 - 1):
        m.box(x - 1, -7, 86, x + 5, -1, 95, "soot")
        m.box(x, -8, 87, x + 4, -7, 94, "lamp_white")
    m.box(-1, -1, 95, 1, 1, 102, "steel")
    m.box(-2, -2, 100, 2, 2, 103, "neon_red")
    return done(m, 47, dapple=0.2)


def gate():
    """Onto the sand: a cage door hauled up on chains, red lamps, old blood."""
    m = V.Model(84, 24, 76)
    for s in (-1, 1):
        x0 = s * 34
        m.box(x0 - 6, -8, 0, x0 + 6, 8, 60, "gunmetal2")
        m.box(x0 - 7, -9, 0, x0 + 7, 9, 6, "umbra_black")
        for z in range(10, 58, 12):
            m.box(x0 - 6.6, -8.8, z, x0 + 6.6, 8.6, z + 2, "rust_streak")
        m.box(x0 - 3, -10, 40, x0 + 3, -8, 50, "neon_red")
        for q in range(5):                                     # tally marks, one per fight
            for k in range(4):
                m.box(x0 - 4 + k * 2, -8.9, 9 + q * 6, x0 - 3.2 + k * 2, -8, 13 + q * 6, "ivory2")
    m.box(-34, -6, 56, 34, 6, 66, "gunmetal2")
    m.box(-30, -7, 58, 30, -6, 64, "red_dark")
    for x in range(-26, 27, 6):
        m.box(x, -1, 42, x + 1.6, 1, 58, "bare_metal")
        m.box(x + 0.3, -0.5, 39, x + 1.3, 0.5, 42, "steel")
    for z in (46, 52):
        m.box(-28, -1, z, 28, 1, z + 1.6, "opt_iron2")
    for x in (-20, 20):
        chain(m, (x, 0, 58), (x, 0, 74))
    m.box(-36, -3, 68, 36, 3, 71, "opt_iron2")
    return done(m, 51, dapple=0.24)


def stand(v):
    """Three steps of seats torn out of the theatre, two tiles wide (in the pit
    scene people are stood on them)."""
    m = V.Model(34, 40, 34)
    rnd = random.Random(60 + v)
    for k in range(3):
        y0 = -18 + k * 12
        m.box(-16, y0, 0, 16, y0 + 12, 6 + k * 8, "umbra_black")
        m.box(-16, y0, 5 + k * 8, 16, y0 + 1.2, 6.6 + k * 8, "ochre2" if k else "red2")
        for x in (-15, -4, 7):
            if rnd.random() < 0.85:
                c = "red_dark" if rnd.random() < 0.8 else "soot"
                m.box(x, y0 + 3, 6 + k * 8, x + 8, y0 + 9, 9 + k * 8, c)
                m.box(x, y0 + 8, 6 + k * 8, x + 8, y0 + 10.5, 15 + k * 8, c)
                m.box(x + 1, y0 + 10.5, 7 + k * 8, x + 7, y0 + 11, 14 + k * 8, "bark2")
    return done(m, 61 + v, dapple=0.2)


def board():
    """The ladder: a departures board with fighters' names where the ports were."""
    rnd = random.Random(77)
    m = V.Model(96, 14, 66)
    for x in (-40, 36):
        m.box(x, -2, 0, x + 4, 4, 60, "gunmetal2")
    m.box(-46, -3, 16, 46, 5, 64, "umbra_black")
    m.box(-46, -4, 62, 46, 5, 65, "brass")
    m.box(-46, -4, 15, 46, 5, 17, "brass")
    for r in range(8):
        z = 56 - r * 5
        m.box(-43, -4, z, 43, -3, z + 4, "soot")
        m.box(-42, -5, z + 1, -39, -4, z + 3, "neon_red" if r == 0 else "ochre2")
        x = -35
        while x < 14:                                          # letters, read from far enough away
            w = rnd.randint(1, 3)
            if rnd.random() < 0.86:
                m.box(x, -5, z + 1, x + w, -4, z + rnd.choice([2, 3, 3]), "ivory2" if r else "fire_yellow")
            x += w + 1
        for q in range(rnd.randint(2, 7)):
            m.box(20 + q * 3, -5, z + 1, 21.4 + q * 3, -4, z + 3, "red2")
    m.box(-46, -5, 24, 46, -4, 25, "red2")
    return done(m, 77, dapple=0.1)


def fairweather_table():
    """The captain's table, with somebody's tower standing on it in card."""
    m = V.Model(92, 44, 46)
    m.box(-40, -17, 14, 40, 17, 18, "wood_warm2")
    m.box(-41, -18, 16, 41, 18, 17, GOLD)
    m.box(-37, -14, 18, 37, 14, 18.6, "corv_navy2")            # plans under everything
    for q in range(-35, 36, 5):
        m.box(q, -14, 18, q + 0.8, 14, 18.9, "blue2")
    for q in range(-12, 13, 5):
        m.box(-37, q, 18, 37, q + 0.8, 18.9, "blue2")
    for px in (-34, 30):
        for py in (-13, 10):
            m.box(px, py, 0, px + 4, py + 4, 14, "bark2")
    # the tower, floors marked, its roof off
    m.box(-12, -8, 18, 10, 9, 26, "ivory2")
    m.box(-10, -7, 26, 8, 8, 34, "fabric_oat")
    m.box(-8, -6, 34, 6, 6, 41, "ivory2")
    m.box(-6, -4, 38, 4, 4, 42, "corv_navy")
    m.box(-2, -2, 38, 1, 1, 40, "neon_red")
    for z in (20, 23, 28, 31, 36):
        m.box(-12.6 if z < 26 else -10.6 if z < 34 else -8.6, -9, z, 10.6 if z < 26 else 8.6 if z < 34 else 6.6, -5, z + 1, "corv_navy2")
    for a, b in (((-30, -10, 19), (-8, -6, 37)), ((26, -11, 19), (6, -4, 38)), ((28, 9, 19), (5, 5, 41))):
        line3(m, a, b, "neon_red2", r=0.6)                     # three ways in, in red thread
        KI.disc_slab(m, a[0], a[1], 2, 18, 21, "red2", r0=1)
    m.box(-34, 2, 18, -24, 11, 20, "ivory2")                   # a guest list
    for q in range(4):
        m.box(-33, 4 + q * 2, 20, -26 + q % 3, 4.8 + q * 2, 20.4, "soot")
    m.box(16, -4, 18, 23, 2, 21, "umbra_black")                # a box, open; what is in it
    m.box(17, -3, 21, 22, 1, 22, "ivory")
    m.box(19, -2, 22, 21, 0, 23.4, "neon_cyan")
    bottle(m, 33, -4, 18, "ochre", 6)
    for px in (30, 35):
        m.box(px, 2, 18, px + 2, 4, 21, "ivory2")
    m.cylinder((-20, 12, 18), 1, 12, "z", "brass")
    KI.disc_slab(m, -20, 11, 4, 29, 33, "leaf1", r0=1)
    KI.disc_slab(m, -20, 11, 3, 28, 29, "lamp_white", r0=1)
    return done(m, 81, dapple=0.1)


def fairweather_chair():
    """The captain's own, high in the back."""
    m = V.Model(32, 26, 54)
    for x in (-10, 7):
        for y in (-7, 5):
            m.box(x, y, 0, x + 3, y + 3, 10, "bark2")
    m.box(-11, -8, 10, 11, 9, 14, "red_dark")
    m.box(-11, 5, 14, 11, 9, 46, "red_dark")
    m.box(-9, 4.4, 17, 9, 5, 43, "red2")
    for z in range(20, 42, 7):
        for x in (-5, 0, 5):
            K.vox(m, x, 4, z, "brass")
    m.box(-12, 5, 14, -10, 10, 49, GOLD)
    m.box(10, 5, 14, 12, 10, 49, GOLD)
    m.box(-11, 5, 46, 11, 10, 49, GOLD)
    KI.disc_slab(m, 0, 7, 4, 49, 52, GOLD, r0=1)
    for x in (-13, 10):
        m.box(x, -7, 18, x + 3, 6, 21, "bark2")
    return done(m, 82, dapple=0.12)


def loot():
    """What they took and kept: pictures, a bust, a crown under glass, each with
    a card to say whose it was."""
    m = V.Model(108, 20, 62)
    m.box(-52, 2, 0, 52, 8, 58, "bark2")
    m.box(-52, 1, 8, 52, 2, 9, GOLD)
    m.box(-52, 1, 56, 52, 8, 58, GOLD)
    for x, z, w, h, a, b in ((-48, 26, 20, 24, "corv_navy", "ochre"), (-24, 32, 14, 18, "red_dark", "ivory2"), (12, 28, 26, 22, "teal2", "fire_orange"), (42, 34, 8, 16, "umbra_black", "ivory2")):
        m.box(x, 0, z, x + w, 2, z + h, GOLD)
        m.box(x + 2, -0.6, z + 2, x + w - 2, 1, z + h - 2, a)
        m.box(x + w * 0.3, -1, z + h * 0.25, x + w * 0.62, 0, z + h * 0.7, b)
        m.box(x + w / 2 - 3, 0.4, z - 5, x + w / 2 + 3, 1.6, z - 2, "ivory2")
        m.box(x + w / 2 - 2, -3, z + h + 1, x + w / 2 + 2, 0, z + h + 3, "lamp_amber")
    for x in (-32, 0, 34):                                     # plinths in front
        m.box(x - 6, -9, 0, x + 6, 0, 16, "umbra_black")
        m.box(x - 7, -10, 15, x + 7, 1, 17, "ivory2")
    m.box(-35, -7, 17, -29, -2, 21, "ivory2")                  # the bust
    KI.disc_slab(m, -32, -5, 3.4, 21, 28, "ivory2", r0=1)
    for a in range(8):                                         # the crown
        px, py = 4.2 * math.cos(a * math.tau / 8), -4.5 + 3.4 * math.sin(a * math.tau / 8)
        m.box(px - 0.8, py - 0.8, 18, px + 0.8, py + 0.8, 22 + 2 * (a % 2), "corv_gold")
    m.box(-1, -8.4, 19, 1, -7.4, 21, "neon_red")
    m.box(31, -7, 17, 37, -2, 18, "red_dark")                  # and a thing that shines
    m.box(33, -6, 18, 35, -4, 21, "neon_cyan")
    return done(m, 85, dapple=0.1)


def easel():
    """A pinboard on wheels: faces, floor plans, thread, one face crossed out."""
    rnd = random.Random(90)
    m = V.Model(62, 16, 56)
    for x in (-27, 25):
        m.box(x, -2, 3, x + 2, 2, 52, "bare_metal")
        m.box(x, -6, 1, x + 2, 6, 3, "bare_metal")
    m.box(-26, -1, 14, 26, 2, 52, "bark2")
    m.box(-25, -2, 15, 25, -1, 51, "wood_warm2")
    pins = []
    for q in range(11):
        x, z = -23 + (q % 4) * 12 + rnd.randint(0, 2), 40 - (q // 4) * 11 + rnd.randint(-1, 1)
        w, h = rnd.randint(6, 8), rnd.randint(6, 8)
        m.box(x, -3, z, x + w, -2, z + h, "ivory2" if q % 3 else "corv_navy2")
        if q % 3:
            m.box(x + 2, -3.6, z + 2, x + w - 2, -3, z + h - 1, rnd.choice(["bark2", "soot", "fabric_oat2"]))
        pins.append((x + w / 2, -4, z + h - 1))
        m.box(x + w / 2 - 0.6, -4.4, z + h - 1.6, x + w / 2 + 0.6, -3, z + h - 0.4, "red2")
    for a, b in ((0, 5), (5, 2), (2, 7), (7, 9), (3, 6)):
        line3(m, pins[a], pins[b], "red2", r=0.45)
    line3(m, (-11, -4, 41), (-4, -4, 47), "neon_red2", r=0.8)
    line3(m, (-4, -4, 41), (-11, -4, 47), "neon_red2", r=0.8)
    return done(m, 91, dapple=0.1)


def sand(v):
    """The pit's floor: raked before a fight, never clean."""
    rng = np.random.default_rng(100 + v)
    m = V.Model(16, 16, 4)
    g = np.full((16, 16), M["ter_sand"], m.g.dtype)
    q = rng.random((16, 16))
    g[q < 0.12] = M["ter_rego2"]
    g[q > 0.95] = M["fabric_oat2"]
    for k in range(0, 16, 4):
        g[:, (k + v) % 16][rng.random(16) < 0.7] = M["ter_rego2"]
    if v == 2:
        i, j = np.indices((16, 16))
        g[(np.hypot(i - 7, j - 9) < 4 + rng.random((16, 16)) * 2) & (rng.random((16, 16)) < 0.8)] = M["red_dark"]
    m.g[:, :, :1] = M["ter_rego2"]
    m.g[:, :, 1] = g
    return m


def block(v):
    """Something to stand behind on the sand: a slab off the hull, or a crate of
    cement, shot at every night."""
    m = V.Model(40, 20, 24)
    if v:
        m.box(-17, -6, 0, 17, 6, 16, "ter_conc")
        m.box(-17, -6, 15, 17, 6, 17, "grime")
        m.box(-18, -7, 4, 18, 7, 6, "rust_streak")
        for x, z in ((-9, 9), (3, 11), (11, 8), (-2, 6)):
            m.box(x, -7, z, x + 3, -5, z + 3, "soot")
    else:
        m.box(-17, -3, 0, 17, 3, 19, "opt_iron2")
        m.box(-17, -4, 0, 17, -3, 19, "corv_navy2")
        m.box(-17, -4.6, 14, 17, -3, 17, "ochre2")
        for x in (-15, 13):
            line3(m, (x, 3, 14), (x, 8, 0), "gunmetal", r=1.0)
        for x, z in ((-10, 6), (-1, 10), (7, 5), (12, 11)):
            m.box(x, -5, z, x + 2.4, -3, z + 2.4, "bare_metal")
    return done(m, 95 + v, dapple=0.24)


def vault(open_):
    """A bank's vault set in its wall: the round door shut, or swung back."""
    m = V.Model(76, 40, 60)
    m.box(-34, 2, 0, 34, 14, 56, "ter_conc")
    m.box(-34, 1, 0, 34, 2, 5, "corv_gold2")
    m.box(-34, 1, 52, 34, 14, 56, "corv_gold2")
    x, y, z = m._grid()
    xx, yy, zz = np.broadcast_arrays(x, y, z)
    d = np.hypot(xx, zz - 27)
    m.fill((d < 26) & (d > 21) & (yy > -1) & (yy < 3), "steel")
    m.fill((d < 25) & (d > 23.6) & (yy > -2) & (yy < 0), "bare_metal")
    if open_:
        m.fill((d < 21) & (yy > 0) & (yy < 14), "dark")
        for k in range(3):                                     # shelves of boxes behind it
            m.box(-13, 9, 12 + k * 9, 13, 12, 13 + k * 9, "gunmetal2")
            for q in range(5):
                m.box(-12 + q * 5, 8, 13 + k * 9, -8 + q * 5, 11, 18 + k * 9, ["corv_gold", "bare_metal", "corv_gold2"][(q + k) % 3])
        m.box(-3, 7, 40, 3, 9, 42, "lamp_amber")
        for k in range(8):                                     # the door edge on, to the east
            m.box(23, -17 + k, 7, 28, -16 + k, 47, "steel")
        m.box(22, -18, 10, 23, -3, 44, "bare_metal")
        for q in range(12, 44, 8):
            m.box(20, -11, q, 22, -8, q + 4, "steel")
    else:
        m.fill((d < 21) & (yy > -3) & (yy < 3), "bare_metal")
        m.fill((d < 21) & (d > 18.4) & (yy > -4) & (yy < 0), "steel")
        for q in range(12):
            a = q * math.tau / 12
            m.box(15.4 * math.cos(a) - 1.4, -5, 27 + 15.4 * math.sin(a) - 1.4, 15.4 * math.cos(a) + 1.4, -2, 27 + 15.4 * math.sin(a) + 1.4, "corv_gold2")
        m.fill((d < 8) & (d > 6.4) & (yy > -8) & (yy < -6), "corv_gold")
        for q in range(5):
            a = q * math.tau / 5 + 0.3
            line3(m, (0, -7, 27), (7 * math.cos(a), -7, 27 + 7 * math.sin(a)), "corv_gold", r=0.8)
        m.cylinder((0, -7, 27), 2, 6, "y", "steel")
        m.box(18, -4, 35, 26, 0, 45, "umbra_black")
        m.box(19, -5, 40, 25, -4, 44, "neon_red")
    return done(m, 97, dapple=0.06)


PIECES = {"pool": pool, "lounger_0": lambda: lounger(0), "lounger_1": lambda: lounger(1), "booth": booth, "rope": rope, "chandelier": chandelier, "piano": piano,
          "luggage_0": lambda: luggage(0), "luggage_1": lambda: luggage(1), "pillar": pillar, "mast": mast, "gate": gate, "stand_0": lambda: stand(0), "stand_1": lambda: stand(1),
          "board": board, "fairweather_table": fairweather_table, "fairweather_chair": fairweather_chair, "loot": loot, "easel": easel,
          "sand": lambda: sand(0), "sand_v2": lambda: sand(1), "sand_v3": lambda: sand(2), "sand_v4": lambda: sand(3), "block_0": lambda: block(0), "block_1": lambda: block(1),
          "vault": lambda: vault(False), "vault_open": lambda: vault(True)}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n, fn in PIECES.items():
        if want and n not in want:
            continue
        m = fn()
        man = m.export("vx_rf_" + n if n.startswith("vault") else "vx_ld_" + n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), man["w"], man["h"])


if __name__ == "__main__":
    main()
