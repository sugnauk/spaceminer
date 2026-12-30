"""Galaxy at Large: aboard the Last Call (stations/lair_deck.gd), a luxury
liner nobody came back for: the pool, the fight pit's gate, stands and board,
the lounge where the Evening Set plan a job, and what the passengers left.
Also the vault a break-in opens (planets/after_hours.gd "bank") and the pit's
floor (stations/pit_fight.gd). Same grid and fine voxels as lair_decks.py.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lair_club.py [piece ...]

Out: vx_ld_<piece>, vx_rf_vault, vx_rf_vault_open.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import lair_kit as L  # noqa: E402
from lair_kit import Model, TAU, band, bottle, chain, disc, done, grid, lamp, letters, plate, rivets, studs, tube, width  # noqa: E402

M = L.M
GOLD, GOLD2 = "corv_gold2", "ca_brass2"


def fine(m, seed, much=0.0, run=0.0):
    return done(m, seed, much, run, soft=False)


def pool():
    """The pool, still lit from under. Nobody has cleaned it, or swum in it twice."""
    rnd = random.Random(5)
    m = Model(140, 84, 14)
    X, Y = np.broadcast_arrays(*m.xy())
    d = np.hypot(np.maximum(np.abs(X) - 28, 0), Y)
    along = np.where(np.abs(X) < 28, X, np.sign(X) * (28 + 34 * np.arctan2(np.abs(X) - 28, np.abs(Y) + 1e-6)))
    edge = (d < 40) & (d >= 31)
    m.col(edge, 0, 4.5, "ivory2")
    m.col(edge, 4.5, 5, "ivory2")
    joint = edge & (d >= 34) & (d < 38) & ((np.mod(along, 6) < 0.5) | (np.abs(d - 36) < 0.25))
    m.col(joint, 4.5, 5, "grime")                              # flags, and the dirt between
    m.col((d < 40) & (d >= 38), 0, 5.5, GOLD)
    m.col((d < 39.5) & (d >= 38.5), 5.5, 6, GOLD2)
    m.col((d < 34) & (d >= 31), 0, 5.5, "corv_navy2")          # a coping of small tiles
    m.col((d < 34) & (d >= 31) & (np.mod(along, 2) >= 0.5) & (np.mod(d - 31, 1.5) >= 0.5), 5, 5.5, "corv_navy")
    m.col(d < 31, 0, 1.5, "corv_navy")
    m.col((d < 31) & ((np.mod(X, 4) < 0.5) | (np.mod(Y, 4) < 0.5)), 1, 1.5, "corv_navy2")
    m.col(d < 31, 1.5, 3, "liq_river")
    n = F.noise3((m.sx, m.sy, 3), 14, 4)[:, :, 1]
    m.col((d > 28.5 + 2.5 * n) & (d < 31), 2.5, 3.5, "st_moss2")          # the tide line
    for q in range(16):                                        # the lamps round it: some work
        a = q * TAU / 16
        px, py = 28 * np.sign(math.cos(a)) * min(1, abs(math.cos(a)) * 1.6) + 31 * math.cos(a), 31 * math.sin(a)
        disc(m, px, py, 1.9, 3, 5.5, "opt_iron2")
        disc(m, px, py, 1.3, 3.5, 6, "neon_red" if q % 3 else "dark")
    for q in range(9):                                         # glasses, a chair, a hat
        px, py, w = rnd.uniform(-46, 46), rnd.uniform(-20, 20), rnd.randint(1, 4)
        c = rnd.choice(["ivory2", "wood_warm2", "soot", "leaf1"])
        if c == "ivory2":
            m.bar((px, py, 3.2), (px + 2, py + 0.6, 3.2), 0.6, "glass", 0.9)
        elif c == "leaf1":                                     # a bottle, afloat
            m.bar((px, py, 3), (px + 3, py + 1, 3.2), 0.9, c)
            m.bar((px + 3, py + 1, 3.2), (px + 4.2, py + 1.4, 3.4), 0.45, c)
        elif c == "soot":
            disc(m, px, py, 2.6, 3, 3.5, c)
            disc(m, px, py, 1.5, 3.5, 5, c)
            disc(m, px, py, 1.7, 3.5, 4, "red_dark", 1)
        else:
            m.bar((px, py, 3.2), (px + w + 1, py + 2, 3.2), 0.6, c)
    a, b = (13, -5), (25, 2.5)                                 # a lounger, on its side
    for k in range(7):
        m.box(12.5, -5.5 + k * 1.4, 2, 26, -4.7 + k * 1.4, 3.5, "wood_warm2")
    for x in (13, 24.5):
        m.box(x, -6, 2, x + 1, 4, 4, "bark2")
        m.box(x, 3.5, 3, x + 1, 4.5, 9, "bark2")
    m.block(13.5, 3, 3, 24.5, 5, 8, "fabric_oat2", 0.7)
    for x in (16, 19, 22):
        m.box(x, 2.9, 3, x + 0.5, 5.1, 8, "grime")
    for s in (-1, 1):                                          # the ladder out
        tube(m, [(58, s * 4, 4), (58, s * 4, 10), (57, s * 4, 11), (53, s * 4, 11), (52, s * 4, 10), (51, s * 4, 3)], "bare_metal", 0.7)
    for z in (4, 7):
        m.bar((51.5, -4, z), (51.5, 4, z), 0.6, "bare_metal")
    return fine(m, 5)


def lounger(v):
    m = Model(26, 44, 18)
    wood, cloth, line = ["wood_warm2", "bark2"][v], ["fabric_oat2", "red_dark"][v], ["grime", "umbra_black"][v]
    for x in (-8, 6):
        m.box(x, -18, 3, x + 2, 16, 5, wood)
        for y in (-17, 0, 13):
            m.box(x, y, 0, x + 2, y + 2, 3, wood)
            m.dot(x + (0 if x < 0 else 2), y + 1, 4, "brass", 0.6)
    for y in range(-17, 16, 3):
        m.box(-7, y, 4, 7, y + 1.5, 4.5, wood)
    m.block(-7, -18, 5, 7, 4, 7, cloth, 1)
    for k in range(20):                                        # the back, let up on its ratchet
        m.box(-7, 3.5 + k * 0.5, 5 + k * 0.45, 7, 5.5 + k * 0.5, 7 + k * 0.45, cloth)
    m.bar((-6, 12, 4), (-6, 11, 10), 0.5, "brass")
    m.bar((6, 12, 4), (6, 11, 10), 0.5, "brass")
    for y in range(-15, 4, 5):
        m.box(-7, y, 6, 7, y + 0.5, 7.5, line)
        for x in (-3.5, 3.5):
            m.dot(x, y + 0.2, 7, line, 0.7)
    for k in (5, 13):
        m.box(-7, 3.5 + k * 0.5, 6.5 + k * 0.45, 7, 4 + k * 0.5, 7.5 + k * 0.45, line)
    m.block(-5, 11, 14, 5, 14, 16.5, "ivory2" if v == 0 else "umbra_black2", 1)          # a bolster
    if v:                                                      # somebody's coat
        m.block(-3, -14, 7, 4, -7, 8, "ivory2", 0.7)
        m.bar((3, -8, 8), (8, -11, 6), 1.1, "ivory2")
        m.bar((8, -11, 6), (8.6, -12, 2), 1, "ivory2")
        m.box(0, -14, 8, 0.5, -8, 8.5, "grime")
        for y in (-12.5, -10.5):
            m.dot(1.2, y, 8.2, "brass", 0.5)
    else:
        bottle(m, 9, -4, 0, "teal2", 5)
        m.cylinder((10, -7, 0), 0.9, 2, "z", "glass")
    return fine(m, 12 + v)


def booth():
    """A round booth in buttoned leather with its own lamp and no way behind you."""
    m = Model(60, 54, 40)
    x, y, z = grid(m)
    d, a = np.hypot(x, y), np.arctan2(y, x)
    arc = ((y > -8) | (np.abs(x) > 18)) & (y > -14)
    m.fill((d < 25.5) & (d > 15) & (z < 2) & arc, "umbra_black")
    seat = (d < 25) & (d > 14) & (z >= 2) & (z < 10) & arc
    m.fill(seat, "red_dark")
    m.fill(seat & (d < 14.6) & (z > 9), 0)
    m.fill(seat & (np.mod(a * 14 / TAU, 1) < 0.03), "umbra_black")
    m.fill(seat & (z > 7.4) & (z < 8), "umbra_black")
    back = (d < 26) & (d > 21) & (z < 22) & arc
    m.fill(back, "red2")
    u = np.mod(a * 28 / TAU, 1)                                # buttoned: a fold to each button
    row = np.mod(z - 10, 6)
    face = back & (d < 21.6) & (z > 10)
    m.fill(face & (np.abs(np.abs(u - 0.5) * 2 - np.abs(row - 3) / 3) < 0.12), "red_dark")
    m.fill(face & (np.abs(u - 0.5) < 0.09) & ((row < 0.5) | (row > 5.5)), GOLD)
    m.fill((d < 26.5) & (d > 25.5) & (z < 22) & arc, "bark2")
    m.fill((d < 27) & (d > 20) & (z >= 22) & (z < 23.5) & arc, GOLD)
    m.fill((d < 26) & (d > 21) & (z >= 23.5) & (z < 24) & arc, GOLD2)
    disc(m, 0, -2, 9, 0, 1, "umbra_black")
    disc(m, 0, -2, 7, 1, 1.5, GOLD2)
    m.cylinder((0, -2, 1), 1.6, 11, "z", "brass")
    disc(m, 0, -2, 11, 12, 14, "wood_warm2")
    disc(m, 0, -2, 11.4, 12.5, 13.5, GOLD2, 10.5)
    disc(m, 0, -2, 9.6, 13.5, 14, "bark2", 9)
    m.cylinder((0, 0, 14), 0.8, 5, "z", "brass")
    disc(m, 0, 0, 2, 14, 14.5, "brass")
    m.cylinder((0, 0, 18.5), 3.4, 4, "z", "lamp_red_dim", 1.8)
    disc(m, 0, 0, 3.6, 18.5, 19, GOLD)
    disc(m, 0, 0, 1.9, 22, 22.5, GOLD)
    bottle(m, 5, -5, 14, "leaf3", 5)
    for px, py in ((-5, -5), (3.4, -9)):                       # glasses, and a card between them
        m.cylinder((px, py, 14), 0.9, 0.5, "z", "glass")
        m.cylinder((px, py, 14.5), 0.4, 1, "z", "glass")
        m.cylinder((px, py, 15.5), 0.7, 1.5, "z", "ivory2", 1.2)
    m.box(-3, -9, 14, 0.5, -6.5, 14.5, "ivory2")
    m.box(-2.5, -8, 14.5, 0, -7.5, 15, "red2")
    return fine(m, 21)


def rope():
    """Brass posts and a rope: this far."""
    m = Model(72, 12, 22)
    for x in (-32, 0, 32):
        disc(m, x, 0, 4, 0, 1, "brass")
        disc(m, x, 0, 3, 1, 1.5, "brass")
        disc(m, x, 0, 1.8, 1.5, 2.5, GOLD2)
        m.cylinder((x, 0, 2), 0.9, 14, "z", "brass")
        for z in (6, 13):
            disc(m, x, 0, 1.4, z, z + 0.5, GOLD2)
        disc(m, x, 0, 1.8, 15, 16, GOLD2)
        m.ellipsoid((x, 0, 17.6), (2, 2, 1.9), GOLD)
    for x in (-32, 0):
        pts = [(x + 1.5 + 29 * t, 0, 14.5 - 24 * t * (1 - t)) for t in np.linspace(0, 1, 40)]
        tube(m, pts, "red2", 1.2)
        for i, p in enumerate(pts):                            # its twist
            if i % 2:
                m.bar((p[0] - 0.7, -1.2, p[2] + 0.7), (p[0] + 0.7, -1.2, p[2] - 0.7), 0.4, "red_dark")
        for p in (pts[0], pts[-1]):
            m.cylinder((p[0] - 0.7, 0, p[2]), 1.5, 1.5, "x", GOLD)
    return fine(m, 23)


def chandelier():
    """The ballroom's, where it landed the night she hit."""
    rnd, rd = random.Random(8), random.Random(18)
    m = Model(98, 82, 42)
    for r, z, n in ((36, 4, 22), (25, 12, 16), (14, 20, 10)):
        at = lambda a, up=0.0, k=1.0: (r * k * math.cos(a), r * k * 0.86 * math.sin(a), z + 4 * math.cos(a + 0.6) + up)
        for k in range(72):
            if r == 36 and 15 <= k < 21:                       # a length of it gone
                continue
            a, b = k * TAU / 72, (k + 1) * TAU / 72
            m.bar(at(a), at(b), 1.1, "brass")
            m.bar(at(a, 1.4), at(b, 1.4), 0.5, GOLD)
            if k % 3 == 0:
                m.dot(*at(a, -0.6, 1.02), GOLD2, 0.9)
        for q in range(n):
            a = q * TAU / n + rnd.random() * 0.1
            px, py, pz = at(a)
            if rnd.random() < 0.8:
                m.cylinder((px, py, pz + 1), 1.8, 0.5, "z", GOLD)
                m.cylinder((px, py, pz + 1.5), 0.9, 4.5, "z", "ivory2")
                if rnd.random() < 0.3:
                    m.bar((px, py, pz + 6), (px, py, pz + 8), 0.8, "lamp_amber", 0.3)
                else:
                    m.bar((px, py, pz + 6), (px, py, pz + 7), 0.35, "soot")
            if rd.random() < 0.7 and pz > 5:                   # drops still hanging on it
                for i in range(3):
                    m.dot(px * 1.03, py * 1.03, pz - 1.6 - i * 1.3, "glass" if i % 2 else "ivory2", 0.6)
    for q in range(6):
        a = q * TAU / 6
        p = [(36 * math.cos(a), 31 * math.sin(a), 5), (25 * math.cos(a), 21.5 * math.sin(a), 13), (12 * math.cos(a), 10 * math.sin(a), 22), (3 * math.cos(a), 3 * math.sin(a), 31)]
        tube(m, p, "brass", 0.75)
    m.cylinder((0, 0, 14), 2.2, 20, "z", GOLD)
    for z, r in ((15, 3.6), (21, 3), (27, 3.4), (33, 2.6)):
        m.ellipsoid((0, 0, z), (r, r, 1.5), GOLD if z != 21 else GOLD2)
    tube(m, [(0, 0, 33), (6, 5, 24), (18, 12, 10), (30, 22, 2), (40, 24, 1)], "opt_iron2", 0.9)
    m.dot(40, 24, 1, "bare_metal", 1.2)
    for q in range(90):                                        # its glass, everywhere
        a, r = rnd.random() * TAU, rnd.uniform(6, 46)
        h, c = rnd.randint(1, 3), rnd.choice(["ivory2", "glass", "bare_metal"])
        x, y = r * math.cos(a), r * 0.82 * math.sin(a)
        b = q * 2.4
        m.bar((x, y, 0.3), (x + 0.9 * math.cos(b), y + 0.9 * math.sin(b), 0.3 + h * 0.4), 0.6, c, 0.3, only_empty=True)
    return fine(m, 31)


def piano():
    """A grand, its lid up, a crack nobody has mended."""
    m = Model(64, 60, 36)
    x, y, z = grid(m)
    far = lambda q, k: k - np.clip(q + 4, 0, 40) * 0.55 - 2.2 * np.sin(np.clip((q + 4) / 30, 0, 1) * TAU)
    body = (np.abs(x) < 26) & (y > -14) & (y < far(x, 22))
    inside = (np.abs(x) < 24.5) & (y > -12.5) & (y < far(x, 20.5))
    m.fill(body & (z >= 12) & (z < 20), "umbra_black")
    m.fill(body & (z >= 12.5) & (z < 13), GOLD2)
    m.fill(inside & (z >= 18), 0)
    m.fill(inside & (z >= 17) & (z < 18), "wood_warm2")        # the sounding board
    frame = inside & (z >= 17.5) & (z < 18.5)
    m.fill(frame & ((np.abs(x) > 23) | (y < -9.5) | (y > far(x, 18.6))), "brass")
    for q in (-12, 0, 12):
        m.fill(frame & (np.abs(x - q) < 0.6), "brass")
    m.fill(inside & (z >= 18.5) & (z < 19) & (np.mod(x, 1.5) < 0.5) & (y > -10) & (y < far(x, 19)), "bare_metal")
    m.fill(inside & (z >= 18) & (z < 19.5) & (np.abs(y + 6 - x * 0.12) < 0.7), "umbra_black2")          # dampers
    for q in np.arange(-23, 24, 1.5):
        m.dot(q, -11, 19, "bare_metal", 0.4)
    m.box(-26, -20, 11, 26, -13.5, 14.5, "umbra_black")        # the keys
    m.box(-24, -19.5, 14.5, 24, -14.5, 15.5, "ivory2")
    for q in np.arange(-24, 24, 1.5):
        m.box(q, -19.5, 15, q + 0.5, -14.5, 15.5, "grime")
    for i, q in enumerate(np.arange(-23.5, 23, 1.5)):
        if i % 7 not in (2, 6):
            m.box(q + 0.5, -17.5, 15.5, q + 1.5, -14.5, 16.5, "umbra_black")
    m.box(-3.5, -20, 14.5, -2, -14.5, 16, 0)                   # one is missing
    for s in (-1, 1):
        m.block(s * 25 - 1.5, -20.5, 11, s * 25 + 1.5, -13.5, 17.5, "umbra_black", 0.7)
    m.box(-24, -14.5, 14.5, 24, -13.5, 20, "umbra_black")
    letters(m, -width("AURORA") / 2, -14.5, 17, "AURORA", GOLD)
    m.box(-9, -12, 20, 9, -11.5, 25, "umbra_black2")           # a sheet still on the stand
    m.box(-6, -12.5, 20.5, -0.5, -12, 25, "ivory2")
    m.box(0, -12.5, 20.5, 5.5, -12, 25, "ivory2")
    for z0 in (21.5, 23, 24.5):
        m.box(-5.5, -13, z0, 5, -12.5, z0 + 0.5, "grime", only_empty=True)
    for px, py in ((-21, -11), (21, -11), (-17, 15)):          # legs, turned
        m.cylinder((px, py, 1.5), 1, 10.5, "z", "umbra_black2", 2)
        disc(m, px, py, 2, 8, 9, GOLD2)
        m.dot(px, py, 0.9, "brass", 1.1)
    m.box(-2, -8, 2, 2, -7, 12, "umbra_black2")                # pedals
    for q in (-1.6, 0, 1.6):
        m.box(q - 0.5, -11, 1.5, q + 0.5, -8, 2, "brass")
    for k in range(29):                                        # its lid, up on a stick
        a, b, h = 4 + k * 0.5, 10 - k * 0.55, 21 + k * 0.42
        m.box(-26, a, h, b, a + 1.5, h + 1, "umbra_black2")
        m.box(b - 0.5, a, h, b, a + 1.5, h + 1, GOLD2)
    m.bar((-4, -4, 19), (-4, 9, 25), 0.6, "wood_warm2")
    m.block(-12, -28, 8, 12, -22.5, 11, "red_dark", 1)         # the stool
    m.block(-12.5, -28.5, 7, 12.5, -22, 8.5, "umbra_black2", 1)
    for q in (-7, 0, 7):
        m.dot(q, -25.2, 11, "umbra_black", 0.8)
    for px in (-10.5, 9):
        for py in (-27.5, -24):
            m.box(px, py, 0, px + 1.5, py + 1.5, 7, "umbra_black2")
    m.box(17, -13.5, 19, 23, -9, 20, "umbra_black2")
    bottle(m, 18, -12.5, 20, "leaf3", 5)
    m.cylinder((22, -11, 20), 0.9, 1.8, "z", "glass")
    return fine(m, 33)


def luggage(v):
    """What the passengers meant to come back for."""
    rnd, rd = random.Random(40 + v), random.Random(4 + v)
    m = Model(58, 32, 36)
    x = -26
    while x < 18:
        z = 0
        w = rnd.randint(13, 18)
        for k in range(rnd.randint(1, 3)):
            h, d = rnd.randint(6, 9), rnd.randint(9, 13)
            c = rnd.choice(["wood_warm2", "red_dark", "corv_navy", "olive2", "bark2", "umbra_black", "teal2"])
            trim = "brass" if k % 2 else "bark"
            y0, y1 = -d, d - 2
            m.block(x + 0.5, y0, z, x + w - 0.5, y1, z + h - 0.5, c, 1)
            m.block(x + 1, y0 + 0.5, z, x + w - 1, y1 - 0.5, z + h, c, 1)
            m.box(x + 0.5, y0 - 0.25, z + h * 0.62, x + w - 0.5, y0 + 0.5, z + h * 0.62 + 0.5, "soot")          # where it opens
            for q in (3, w - 5):                               # straps
                m.box(x + q, y0 - 0.5, z, x + q + 1.5, y1 + 0.5, z + h + 0.5, trim)
                m.box(x + q - 0.25, y0 - 1, z + h * 0.35, x + q + 1.75, y0 - 0.5, z + h * 0.35 + 1.5, "bare_metal")
            for a in (x + 0.5, x + w - 2):                     # corner caps
                for b in (z, z + h - 2):
                    m.box(a, y0 - 0.5, b, a + 1.5, y0 + 1, b + 1.5, "brass")
            mid = x + w / 2
            tube(m, [(mid - 2, y0 - 0.5, z + h - 3), (mid - 1.6, y0 - 1.6, z + h - 3.6), (mid + 1.6, y0 - 1.6, z + h - 3.6), (mid + 2, y0 - 0.5, z + h - 3)], "bark2", 0.5)
            for a in (mid - 3.5, mid + 2.5):
                m.box(a, y0 - 0.75, z + h * 0.6, a + 1, y0, z + h * 0.6 + 1.5, "bare_metal")
            if rnd.random() < 0.6:                             # where it has been
                s = rnd.choice(["ivory2", "ochre", "red2"])
                m.box(x + 5, y0 - 0.5, z + 1.5, x + 8.5, y0, z + 4.5, s)
                m.box(x + 5.5, y0 - 1, z + 2.5, x + 8, y0 - 0.5, z + 3, "dark" if s != "red2" else "ivory2")
                m.box(x + 5.5, y0 - 1, z + 3.5, x + 7, y0 - 0.5, z + 4, "dark" if s != "red2" else "ivory2")
            if rd.random() < 0.5:                              # a tag on a string
                m.bar((mid + 2, y0 - 1, z + h - 3.6), (mid + 3.4, y0 - 1, z + 2), 0.3, "fabric_oat2")
                m.box(mid + 2.6, y0 - 1.4, z + 0.6, mid + 4.2, y0 - 0.6, z + 2.6, "fabric_oat")
            z += h
        x += w + rnd.randint(0, 2)
    return fine(m, 41 + v, 0.16)


def pillar():
    """A ballroom column: ivory once, gold at both ends, a crack and a cable up it."""
    m = Model(26, 24, 74)
    disc(m, 0, 0, 10, 0, 3, "umbra_black")
    disc(m, 0, 0, 9.4, 3, 4, "umbra_black")
    disc(m, 0, 0, 9, 4, 5, GOLD)
    disc(m, 0, 0, 8, 5, 6, GOLD2)
    disc(m, 0, 0, 8.6, 6, 7, GOLD)
    m.cylinder((0, 0, 7), 6.6, 56, "z", "fabric_oat2")
    x, y, z = grid(m)
    d, a = np.hypot(x, y), np.arctan2(y, x)
    shaft = (d < 6.7) & (z > 8) & (z < 61)
    m.g[shaft & (d > 5.9) & (np.mod(a * 14 / TAU + 0.25, 1) < 0.36)] = 0          # fluted
    m.fill(shaft & (d > 5.2) & (d < 5.9) & (np.mod(a * 14 / TAU + 0.25, 1) < 0.36), "grime")
    crack = np.abs(x + (z - 40) * 0.14 + 1.4 * np.sin(z * 0.7) + 0.5 * np.sin(z * 2.1))
    m.fill(shaft & (z > 26) & (z < 60) & (crack < 0.45 + (z - 26) * 0.012) & (y < 0) & (d > 4.8), "soot", only_solid=True)
    m.fill(shaft & (z > 40) & (z < 46) & (np.abs(x + 0.6 - (z - 40) * 0.5) < 0.4) & (y < 0) & (d > 4.8), "soot", only_solid=True)
    disc(m, 0, 0, 8, 62, 63, GOLD)
    disc(m, 0, 0, 7.4, 63, 64, GOLD2)
    disc(m, 0, 0, 8.6, 64, 66, GOLD)
    for k in range(12):                                        # leaves under the head
        t = k * TAU / 12
        m.bar((6.4 * math.cos(t), 6.4 * math.sin(t), 58), (8.4 * math.cos(t), 8.4 * math.sin(t), 63), 0.8, GOLD, 1.1)
    disc(m, 0, 0, 10, 66, 71, "umbra_black")
    disc(m, 0, 0, 10.4, 67, 68, GOLD2, 9)
    tube(m, [(6, -4, 2), (7, -4, 24), (6, -5, 46), (7, -4, 66)], "opt_iron2", 0.8, "bare_metal")
    lamp(m, 0, -6.5, 47.5, 2.5, 2.5, "lamp_red", "opt_iron2")
    tube(m, [(3, -7.5, 46), (5, -6.5, 44), (6, -5, 46)], "opt_iron2", 0.5)
    return fine(m, 45, 0.2)


def mast():
    """A lamp mast over the pit: four hard lights and a red one."""
    m = Model(34, 26, 104)
    disc(m, 0, 0, 9, 0, 2, "gunmetal2")
    disc(m, 0, 0, 7, 2, 3, "opt_iron2")
    studs(m, 0, 0, 7.8, 2, 10, "bare_metal", 0.7)
    for k in range(3):
        a = k * TAU / 3 + 0.5
        m.bar((8 * math.cos(a), 8 * math.sin(a), 2), (3 * math.cos(a), 1, 16), 0.7, "gunmetal")
    for s in (-1, 1):
        m.box(s * 4 - 1, -1, 3, s * 4 + 1, 1, 84, "opt_iron2")
        m.box(s * 4 - 0.5, -1.5, 3, s * 4 + 0.5, -1, 84, "opt_iron")
    for i, q in enumerate(range(6, 82, 8)):
        m.bar((-4, 0, q), (4, 0, q + 7), 0.55, "gunmetal")
        m.bar((4, 0, q), (-4, 0, q + 7), 0.45, "opt_iron2")
        m.box(-4, -0.75, q - 0.5, 4, 0.75, q + 0.5, "opt_iron")
    m.box(-16, -4, 84, 16, 2, 88, "gunmetal2")
    m.box(-16, -4.5, 87, 16, 2, 88, "opt_iron")
    m.box(-16, -4.5, 84, 16, 2, 84.5, "opt_iron")
    for x in (-15, -7, 1, 9):
        m.block(x, -7, 86, x + 6, -1, 95.5, "soot", 1)
        for q in np.arange(x + 0.5, x + 5.5, 1.5):             # fins at the back of each
            m.box(q, -1, 87, q + 0.5, 0.5, 95, "opt_iron2")
        m.box(x + 0.5, -7.5, 86.5, x + 5.5, -7, 95, "opt_iron2")
        m.box(x + 1, -8, 87, x + 5, -7, 94.5, "lamp_white")
        for z in (89.3, 91.8):
            m.box(x + 1, -8.5, z, x + 5, -8, z + 0.5, "soot")
        m.box(x, -10, 95, x + 6, -7, 95.5, "soot")             # a hood
    m.cylinder((0, -1, 95), 0.9, 6, "z", "steel")
    disc(m, 0, -1, 2, 99.5, 100, "opt_iron")
    m.ellipsoid((0, -1, 101.5), (1.9, 1.9, 1.9), "neon_red")
    tube(m, [(6, 1, 4), (5.5, 1.6, 30), (6, 1.6, 60), (5, 1.6, 84)], "dark", 0.6)
    return fine(m, 47, 0.2)


def gate():
    """Onto the sand: a cage door hauled up on chains, red lamps, old blood."""
    m = Model(84, 24, 76)
    x, y, z = grid(m)
    for s in (-1, 1):
        x0 = s * 34
        m.box(x0 - 6, -8, 0, x0 + 6, 8, 60, "gunmetal2")
        m.block(x0 - 7, -9, 0, x0 + 7, 9, 5, "umbra_black", 1)
        m.block(x0 - 6.5, -8.5, 5, x0 + 6.5, 8.5, 6, "opt_iron2", 1)
        for z0 in range(10, 58, 12):
            m.box(x0 - 6.5, -8.5, z0, x0 + 6.5, 8.5, z0 + 2, "rust_streak")
            rivets(m, (x0 - 5, -8.6, z0 + 1), (x0 + 5, -8.6, z0 + 1), 5, "bare_metal", 0.6)
        for e in (x0 - 6, x0 + 5.5):
            m.box(e, -8.5, 6, e + 0.5, -8, 60, "opt_iron")
        lamp(m, x0, -8.5, 45.5, 2.5, 3.5, "neon_red", "opt_iron2")
        for q in range(5):                                     # tally marks, one per fight
            zz = 13 + q * 4.6 if 13 + q * 4.6 < 20 else 13 + q * 4.6 + 2.5
            if zz + 3.5 > 34 and zz < 36.5:
                zz = 37.5
            for k in range(4):
                m.box(x0 - 4 + k * 1.75, -8.5, zz, x0 - 3.5 + k * 1.75, -8, zz + 3.5, "ivory2")
            if q % 2 == 0:
                m.bar((x0 - 4.8, -8.3, zz + 0.6), (x0 + 2.8, -8.3, zz + 3), 0.35, "ivory2")
        smear = (np.abs(x - x0 - 1 - 1.2 * np.sin(z * 0.5)) < 1.6 - np.abs(z - 27) * 0.12) & (y < -7.9) & (y > -8.6)
        m.fill(smear, "red_dark", only_solid=True)
    m.box(-34, -6, 56, 34, 6, 66, "gunmetal2")
    m.box(-34, -6.5, 65, 34, 6.5, 66, "opt_iron")
    m.box(-34, -6.5, 56, 34, -6, 57, "opt_iron")
    m.box(-30, -7, 57.5, 30, -6, 64.5, "red_dark")
    s = "LAST CALL"
    letters(m, -width(s, 1) / 2, -7, 58.5, s, "ivory2", random.Random(6), 0.05, px=1)
    for x0 in np.arange(-26, 27, 4):                           # the door, points down
        m.cylinder((x0, 0, 42), 0.8, 14, "z", "opt_iron")
        m.cylinder((x0, 0, 38.5), 0.3, 3.5, "z", "bare_metal", 0.9)
    for z0 in (45, 51):
        m.box(-28, -1, z0, 28, 1, z0 + 1.5, "opt_iron2")
        for x0 in np.arange(-26, 27, 4):
            m.dot(x0, -1.2, z0 + 0.7, "bare_metal", 0.6)
    for x0 in (-20, 20):
        chain(m, (x0, -7.5, 52), (x0, -7.5, 69), 1.1)
        m.cylinder((x0 - 1, -4.5, 70), 3, 2, "x", "opt_iron")
        m.cylinder((x0 - 1.5, -4.5, 70), 1, 3, "x", "bare_metal")
    m.box(-36, -3, 68, 36, 3, 71, "opt_iron2")
    m.box(-36, -3.5, 70.5, 36, 3, 71, "opt_iron")
    for x0 in (-34, 34):
        m.box(x0 - 2, -3, 60, x0 + 2, 3, 70, "opt_iron2")
    return fine(m, 51, 0.24, 0.18)


def stand(v):
    """Three steps of seats torn out of the theatre, two tiles wide (in the pit
    scene people are stood on them)."""
    m = Model(34, 40, 34)
    rnd = random.Random(60 + v)
    for k in range(3):
        y0, h = -18 + k * 12, 6 + k * 8
        m.box(-16, y0, 0, 16, y0 + 12, h, "umbra_black")
        for q in range(4):                                     # the riser, planked
            m.box(-16 + q * 8, y0 - 0.0, h - 5, -15.5 + q * 8, y0 + 0.5, h - 1, "soot")
        for q in np.arange(y0 + 2, y0 + 12, 2):
            m.box(-16, q, h - 0.5, 16, q + 0.5, h, "umbra_black2")
        m.box(-16, y0, h - 1, 16, y0 + 1, h + 0.5, "ochre2" if k else "red2")
        for q in np.arange(-15, 16, 5):
            m.dot(q, y0 + 0.5, h + 0.5, "opt_iron", 0.4)
        for x in (-15, -4, 7):
            if rnd.random() < 0.85:
                c = "red_dark" if rnd.random() < 0.8 else "soot"
                d = "soot" if c == "red_dark" else "umbra_black2"
                m.block(x, y0 + 3, h + 1, x + 8, y0 + 8.5, h + 3, c, 1)
                m.block(x, y0 + 8, h, x + 8, y0 + 10.5, h + 8.5, c, 1)
                m.block(x + 1, y0 + 8, h + 8.5, x + 7, y0 + 10.5, h + 9.5, c, 1)
                for q in (x + 2.5, x + 5):
                    m.box(q, y0 + 7.5, h + 4, q + 0.5, y0 + 8, h + 8, d)
                    m.box(q, y0 + 3, h + 2.5, q + 0.5, y0 + 8, h + 3, d)
                m.box(x + 1, y0 + 10.5, h + 1, x + 7, y0 + 11, h + 8, "bark2")
                for q in (x - 0.5, x + 7.5):                   # arms
                    m.box(q, y0 + 3.5, h, q + 1, y0 + 9, h + 4.5, "opt_iron2")
                    m.box(q, y0 + 3, h + 4.5, q + 1, y0 + 9, h + 5, "wood_warm2")
            else:                                              # the bolts of one that is gone
                for q in (x + 1, x + 6):
                    m.box(q, y0 + 5, h, q + 1, y0 + 8, h + 0.5, "opt_iron")
    return fine(m, 61 + v)


LADDER = ("CASSIUS MOLL", "ODILE CRANE", "THE RAM", "CPL TACE", "HALMA REED", "GUT LARSEN", "SISTERS VANE", "POCK DUNMORE")          # careers/pit.gd FIGHTERS, champion first


def board():
    """The ladder: a departures board with fighters' names where the ports were."""
    rnd, rd = random.Random(77), random.Random(12)
    m = Model(96, 14, 66)
    for x in (-40, 36):
        m.box(x, -2, 0, x + 4, 4, 60, "gunmetal2")
        m.block(x - 2, -4, 0, x + 6, 6, 1.5, "opt_iron2", 1)
        m.box(x + 1.5, -2.5, 2, x + 2.5, -2, 15, "opt_iron")
    m.box(-46, -3, 16, 46, 5, 64, "umbra_black")
    for z0, z1 in ((62, 65), (14.5, 17)):
        m.box(-46.5, -4, z0, 46.5, 5.5, z1, "brass")
        m.box(-46.5, -4.5, z0 + 0.5, 46.5, -4, z0 + 1, GOLD2)
    for x in (-46.5, 45):
        m.box(x, -4, 17, x + 1.5, 5.5, 62, "brass")
    for r in range(8):
        z = 56.5 - r * 5
        m.box(-43.5, -3.5, z, 43.5, -3, z + 4.5, "soot")
        m.box(-43, -4, z + 0.5, -40, -3.5, z + 4, "neon_red" if r == 0 else "ochre2")
        letters(m, -42.5, -4, z + 0.5, str(r + 1), "dark", tall=True)
        name = LADDER[r]
        for i in range(23):                                    # flaps, one to a letter
            x = -38 + i * 2.5
            m.box(x, -4, z + 0.5, x + 2, -3.5, z + 4, "umbra_black2")
            if i < len(name):
                letters(m, x + 0.5, -4, z + 0.5, name[i], "fire_yellow" if r == 0 else "ivory2", tall=True)
            m.box(x, -4, z + 2, x + 0.5, -3.5, z + 2.5, "opt_iron")
        for q in range(rnd.randint(2, 7)):                     # who has gone down to them
            m.bar((20 + q * 3, -4, z + 1.25), (21.5 + q * 3, -4, z + 3.5), 0.4, "red2")
            m.bar((21.5 + q * 3, -4, z + 1.25), (20 + q * 3, -4, z + 3.5), 0.4, "red2")
    m.box(-46, -5, 18.5, 46, -4, 19.5, "red2")
    for x in np.arange(-44, 45, 8):                            # bulbs along the foot, some dead
        m.dot(x, -5, 19, "neon_red" if rd.random() < 0.6 else "dark", 0.8)
    for x in (-24, 24):                                        # hoods over it
        m.box(x - 8, -8, 65, x + 8, -4, 66, "opt_iron2")
    return fine(m, 77)


def fairweather_table():
    """The captain's table, with somebody's tower standing on it in card."""
    m = Model(92, 44, 46)
    m.block(-40, -17, 14, 40, 17, 18, "wood_warm2", 2)
    m.block(-40.5, -17.5, 15, 40.5, 17.5, 16.5, GOLD, 2)
    m.block(-40, -17, 16.5, 40, 17, 18, "wood_warm2", 2)
    for y in np.arange(-15, 17, 4):
        m.box(-39, y, 17.5, 39, y + 0.5, 18, "wood_warm")
    for px in (-34, 30):
        for py in (-13, 9):                                    # turned legs
            m.cylinder((px + 2, py + 2, 0), 1.6, 14, "z", "bark2")
            for z, r in ((0, 2.2), (4, 2.2), (9, 2.6), (12, 2.6)):
                disc(m, px + 2, py + 2, r, z, z + 1, "bark2")
            disc(m, px + 2, py + 2, 2.4, 5, 5.5, GOLD2)
    m.box(-37, -14, 18, 37, 14, 18.5, "corv_navy2")            # plans under everything
    for q in np.arange(-35, 36, 2.5):
        m.box(q, -13.5, 18, q + 0.5, 13.5, 18.5, "corv_navy")
    for q in np.arange(-12, 13, 2.5):
        m.box(-36.5, q, 18, 36.5, q + 0.5, 18.5, "corv_navy")
    for a in ((-22, -11, 19, -10.5), (-22, 10.5, 19, 11), (-22, -11, -21.5, 11), (18.5, -11, 19, 11), (-22, 0, -12, 0.5), (10, 2, 19, 2.5), (14, -11, 14.5, 2)):
        m.box(a[0], a[1], 18, a[2], a[3], 19, "blue2")
    m.bar((36, -13.5, 18.8), (37, 13, 18.8), 1, "corv_navy2")  # an edge that has rolled up
    # the tower, floors marked, its roof off
    for x0, y0, z0, x1, y1, z1, c in ((-12, -8, 18.5, 10, 9, 26, "ivory2"), (-10, -7, 26, 8, 8, 34, "fabric_oat2"), (-8, -6, 34, 6, 6, 41, "ivory2")):
        m.box(x0, y0, z0, x1, y1, z1, c)
        m.box(x0, y0, z1 - 0.5, x1, y1, z1, "wood_warm2")
        z = z0 + 1.5
        while z < z1 - 1.4:                                    # a window to a room, and one lit
            for q in np.arange(x0 + 1, x1 - 1, 1.5):
                m.box(q, y0 - 0.01, z, q + 1, y0 + 0.5, z + 1, "corv_navy2")
            z += 2.5
        for q in (x0, x1 - 0.5):
            m.box(q, y0, z0, q + 0.5, y0 + 0.5, z1, "wood_warm2")
    m.box(1.5, -7, 30, 2.5, -6.5, 31, "neon_red")
    m.box(-7, -5, 38, 5, 5, 41, 0)                             # what is in it, seen from over it
    m.box(-7, -5, 38, 5, 5, 38.5, "corv_navy")
    m.box(-2.5, -5, 38, -2, 5, 40, "ivory2")
    m.box(-2, 0, 38, 5, 0.5, 40, "ivory2")
    m.box(1, 1.5, 38.5, 3, 3.5, 40, "neon_red")
    for a, b in (((-30, -10, 19), (-8, -6, 37)), ((26, -11, 19), (6, -4, 39)), ((28, 9, 19), (5, 5, 41))):
        m.bar(a, b, 0.4, "neon_red2")                          # three ways in, in red thread
        disc(m, a[0], a[1], 1.8, 18.5, 19.5, "red2")
        m.dot(a[0], a[1], 20.5, "red2", 1.2)
        m.dot(*b, "red2", 0.8)
    m.box(-34, 2, 18.5, -24, 11, 19, "ivory2")                 # a guest list
    m.box(-34.5, 10, 18.5, -23.5, 11.5, 20, "brass")
    for q in range(7):
        m.box(-33, 3 + q, 19, -27.5 + (q * 5) % 3, 3.5 + q, 19.5, "soot" if q != 3 else "red2")
        m.box(-25.5, 3 + q, 19, -25, 3.5 + q, 19.5, "red2" if q in (1, 3, 4) else "soot")
    m.block(16, -4, 18.5, 23, 2, 21, "umbra_black", 0.5)       # a box, open; what is in it
    m.box(16.5, 2, 20, 22.5, 3, 25, "umbra_black")
    m.box(17, 1.5, 21, 22, 2, 24.5, "red_dark")
    m.box(17, -3, 20.5, 22, 1, 21.5, "ivory2")
    m.bar((19.5, -1, 21), (19.5, -1, 23.6), 1.3, "neon_cyan", 0.4)
    bottle(m, 33, -4, 18, "ochre", 6)
    for px in (31, 36):
        m.cylinder((px, 3, 18), 1.1, 3, "z", "glass")
        m.cylinder((px, 3, 18), 1.1, 1.2, "z", "ochre")
    disc(m, -20, 12, 2.6, 18, 19, "brass")                     # a banker's lamp
    m.cylinder((-20, 12, 18), 0.8, 11, "z", "brass")
    n = m._near((-25, 8, 28), (-15, 15, 33))
    cut, X, Y, Z = n
    dd = np.hypot(X + 20, 0) * 0 + np.hypot((Y - 11.5) / 3.2, (Z - 28.5) / 4)
    m._set(cut, (np.abs(X + 20) < 5) & (dd < 1) & (Z > 28.5), "leaf1")
    m._set(cut, (np.abs(X + 20) < 4.5) & (dd < 0.72) & (Z > 28) & (Z < 29.5), "lamp_white")
    m.dot(-20, 11.5, 32.8, "brass", 0.8)
    return fine(m, 81)


def fairweather_chair():
    """The captain's own, high in the back."""
    m = Model(32, 26, 54)
    for x in (-10, 7):
        for y in (-7, 5):
            m.cylinder((x + 1.5, y + 1.5, 0), 1, 10, "z", "bark2", 1.6)
            m.dot(x + 1.5, y + 1.5, 0.8, GOLD2, 1.3)
    m.block(-11, -8, 9, 11, 9, 11, "bark2", 1)
    m.box(-11, -8.5, 9.5, 11, -8, 10.5, GOLD)
    m.block(-10.5, -8, 11, 10.5, 5, 14, "red_dark", 2)
    m.block(-11, 5, 14, 11, 9, 46, "red_dark", 1)
    X, Y, Z = grid(m)
    face = (np.abs(X) < 9) & (Y > 4.4) & (Y < 5.6) & (Z > 15) & (Z < 45)
    m.fill(face, "red2")
    u, w = np.mod(X + 2.5, 5) - 2.5, np.mod(Z - 20 + 3.5, 7) - 3.5
    m.fill(face & (np.abs(np.abs(u) / 2.5 - np.abs(w) / 3.5) < 0.1), "red_dark")          # diamonds of buttoning
    for z in range(20, 45, 7):
        for x in (-5, 0, 5):
            m.dot(x, 4.4, z, "brass", 0.7)
    for x in (-12, 10):
        m.box(x, 5, 14, x + 2, 10, 47, GOLD)
        m.box(x + 0.5, 4.5, 16, x + 1.5, 5, 46, GOLD2)
        m.ellipsoid((x + 1, 7.5, 48.5), (1.8, 1.8, 2), GOLD)
    for q in np.arange(-10, 10.5, 0.5):                        # the crest rail, bowed
        h = 46 + 3.5 * math.cos(q / 10 * math.pi / 2)
        m.box(q - 0.25, 5, 45.5, q + 0.25, 10, h, GOLD)
        m.box(q - 0.25, 4.5, 46, q + 0.25, 5, h - 1.5, GOLD2)
    m.ellipsoid((0, 7, 49.6), (3, 2.5, 2.4), GOLD)
    m.dot(0, 4.6, 49.8, "red2", 1.1)
    for x in (-13, 10):
        m.block(x, -7, 18, x + 3, 6, 20, "bark2", 1)
        m.block(x + 0.5, -6, 20, x + 2.5, 5, 21, "red_dark", 0.7)
        m.cylinder((x + 1.5, -5.5, 11), 0.9, 7, "z", "bark2")
        m.dot(x + 1.5, -7, 19, GOLD, 1.3)
    return fine(m, 82)


def loot():
    """What they took and kept: pictures, a bust, a crown under glass, each with
    a card to say whose it was."""
    m = Model(108, 22, 62)
    m.box(-52, 2, 0, 52, 8, 58, "bark2")
    for x in np.arange(-52, 52, 13):                           # panelled
        m.box(x + 1, 1.5, 11, x + 12, 2, 54, "bark2")
        m.box(x + 1.5, 1.5, 11.5, x + 11.5, 2.1, 53.5, 0)
        m.box(x + 1.5, 2, 11.5, x + 11.5, 2.5, 53.5, "red_dark")
    for z0, z1 in ((8, 9), (56, 58)):
        m.box(-52, 1, z0, 52, 2, z1, GOLD)
        m.box(-52, 1.5, z0 - 0.5, 52, 2, z0, GOLD2)
    m.box(-52, 1, 57, 52, 8, 58, GOLD)
    m.box(-52, 1.5, 0, 52, 2, 3, "umbra_black")
    pics = ((-48, 26, 20, 24, "corv_navy", "ochre"), (-24, 32, 14, 18, "red_dark", "ivory2"), (12, 28, 26, 22, "teal2", "fire_orange"), (42, 34, 8, 16, "umbra_black", "ivory2"))
    for i, (x, z, w, h, a, b) in enumerate(pics):
        m.box(x, 0, z, x + w, 2, z + h, GOLD)
        m.box(x + 0.5, -0.5, z + 0.5, x + w - 0.5, 0, z + h - 0.5, GOLD2)
        m.box(x + 1, -0.5, z + 1, x + w - 1, 0.01, z + h - 1, GOLD)
        m.box(x + 2, -0.5, z + 2, x + w - 2, 0.5, z + h - 2, a)
        n = m._near((x + 2, -0.5, z + 2), (x + w - 2, 0, z + h - 2))
        cut, X, _Y, Z = n
        u, v = (X - x - 2) / (w - 4), (Z - z - 2) / (h - 4)
        on = lambda q, c: m._set(cut, q & (u > 0) & (u < 1) & (v > 0) & (v < 1), c, only_solid=True)
        if i == 0:                                             # a moon over hills
            on(np.hypot((u - 0.62) * (w - 4), (v - 0.68) * (h - 4)) < 3, b)
            on(v < 0.32 + 0.10 * np.sin(u * 7), "corv_navy2")
            on(v < 0.18 + 0.07 * np.sin(u * 9 + 2), "umbra_black")
        elif i == 1 or i == 3:                                 # somebody's grandparents
            cx = 0.5
            on((np.hypot((u - cx) / 0.36, v / 0.42) < 1), "umbra_black" if i == 1 else "corv_navy")
            on(np.hypot((u - cx) * (w - 4), (v - 0.58) * (h - 4)) < 0.16 * (w - 4) + 0.5, b)
            on((np.hypot((u - cx) * (w - 4), (v - 0.68) * (h - 4)) < 0.17 * (w - 4) + 0.4) & (v > 0.64), "bark2" if i == 1 else "steel2")
        else:                                                  # a ship on a red sea
            on(v < 0.3 + 0.03 * np.sin(u * 20), "corv_navy2")
            on(np.hypot((u - 0.24) * (w - 4), (v - 0.32) * (h - 4)) < 4, b)
            on(v < 0.3 + 0.03 * np.sin(u * 20), "corv_navy2")
            on((np.abs(v - 0.3) < 0.06) & (np.abs(u - 0.62) < 0.16 - (0.36 - v)), "bark2")
            on((v > 0.36) & (v < 0.36 + 0.42 * (1 - np.abs(u - 0.62) / 0.14)) & (np.abs(u - 0.62) > 0.015), "ivory2")
        c = x + w / 2
        m.box(c - 3, 0.5, z - 5, c + 3, 1.6, z - 2, "ivory2")
        m.box(c - 2.5, 0, z - 3.5, c + 1.5, 0.5, z - 3, "dark")
        m.box(c - 2.5, 0, z - 4.5, c + 2, 0.5, z - 4, "dark")
        m.bar((c, 1, z + h + 1), (c, -2, z + h + 2.5), 0.4, "brass")
        m.box(c - 2.5, -3.5, z + h + 1.5, c + 2.5, -1, z + h + 3, "brass")
        m.box(c - 2, -3, z + h + 1, c + 2, -1.5, z + h + 1.5, "lamp_amber")
    for x in (-32, 0, 34):                                     # plinths in front
        m.box(x - 6, -9, 0, x + 6, 0, 15, "umbra_black")
        m.box(x - 6.5, -9.5, 0, x + 6.5, 0.5, 2, "umbra_black2")
        m.box(x - 5, -9.5, 4, x + 5, -9, 13, "umbra_black2")
        m.box(x - 7, -10, 15, x + 7, 1, 16.5, "ivory2")
        m.box(x - 6.5, -9.5, 14.5, x + 6.5, 0.5, 15, GOLD)
        m.box(x - 2, -10, 9, x + 2, -9, 11, "brass")
    m.ellipsoid((-32, -4.5, 17), (4.2, 2.6, 4), "ivory2")      # the bust
    m.cylinder((-32, -4.5, 20), 1.2, 3, "z", "ivory2")
    m.ellipsoid((-32, -4.7, 25), (2.3, 2.5, 3.1), "ivory2")
    m.ellipsoid((-32, -4, 26.4), (2.6, 2.5, 2.2), "fabric_oat2")
    m.box(-32.25, -7.6, 24, -31.75, -7, 25.5, "ivory2")
    for q in (-33, -31.5):
        m.box(q, -7.3, 25, q + 0.5, -6.6, 25.5, "grime")
    m.block(-4.5, -9, 16.5, 4.5, 0, 18, "red_dark", 1.5)       # the crown, on its cushion
    for k in range(48):
        a = k * TAU / 48
        px, py = 3.7 * math.cos(a), -4.5 + 3 * math.sin(a)
        m.cylinder((px, py, 18), 0.5, 2.0 + 2.2 * max(0.0, math.cos(a * 8)) , "z", "corv_gold")
    for k in range(8):
        a = k * TAU / 8
        m.dot(3.7 * math.cos(a), -4.5 + 3 * math.sin(a), 22.6, "ivory2", 0.6)
        m.dot(4.1 * math.cos(a), -4.5 + 3.4 * math.sin(a), 19, "neon_red" if k % 2 else "neon_cyan", 0.5)
    m.block(30.5, -7.5, 16.5, 37.5, -1.5, 18, "red_dark", 1.5) # and a thing that shines
    m.bar((34, -4.5, 18), (34, -4.5, 20.5), 0.6, "neon_cyan", 1.7)
    m.bar((34, -4.5, 20.5), (34, -4.5, 22), 1.7, "neon_cyan", 0.8)
    for k in range(4):
        a = k * TAU / 4 + 0.8
        m.bar((34 + 1.6 * math.cos(a), -4.5 + 1.6 * math.sin(a), 18), (34 + 1.8 * math.cos(a), -4.5 + 1.8 * math.sin(a), 20.2), 0.35, "brass")
    return fine(m, 85)


def easel():
    """A pinboard on wheels: faces, floor plans, thread, one face crossed out."""
    rnd = random.Random(90)
    m = Model(62, 16, 56)
    for x in (-27, 25):
        m.box(x, -1, 3, x + 2, 2, 52, "bare_metal")
        m.box(x, -6, 2, x + 2, 6, 3.5, "bare_metal")
        for y in (-5, 5):
            m.cylinder((x + 0.5, y, 1.2), 1.2, 1, "x", "umbra_black")
        m.dot(x + 1, 0.5, 52.5, "opt_iron", 1.4)
        m.dot(x + 1, -1.5, 33, "opt_iron", 1.2)
    m.box(-26, -1, 14, 26, 2, 52, "bark2")
    m.box(-26, -1.5, 14, 26, -1, 52, "wood_warm")
    m.box(-25, -1.5, 15, 25, -1, 51, "wood_warm2")
    X, _Y, Z = grid(m)
    m.fill((np.abs(X) < 25) & (_Y > -1.5) & (_Y < -1) & (Z > 15) & (Z < 51) & (F.noise3(m.g.shape, 3, 8) > 0.72), "bark")          # cork
    pins = []
    for q in range(11):
        x, z = -23 + (q % 4) * 12 + rnd.randint(0, 2), 40 - (q // 4) * 11 + rnd.randint(-1, 1)
        w, h = rnd.randint(6, 8), rnd.randint(6, 8)
        m.box(x, -2, z, x + w, -1.5, z + h, "ivory2" if q % 3 else "corv_navy2")
        c = x + w / 2
        if q % 3:                                              # a face, and what is known of them
            hair = rnd.choice(["bark2", "soot", "fabric_oat2"])
            skin = ("fabric_oat", "wood_warm", "bark")[q % 3 if q % 2 else 0]
            m.box(x + 0.5, -2.5, z + 2, x + w - 0.5, -2, z + h - 0.5, "gunmetal")
            m.box(c - 2.2, -3, z + 2, c + 2.2, -2.5, z + 3, "umbra_black" if q % 2 else "red_dark")
            m.box(c - 0.5, -3, z + 2.5, c + 0.5, -2.5, z + 3.5, skin)
            m.ellipsoid((c, -2.7, z + 4.4), (1.5, 0.45, 1.6), skin)
            m.box(c - 1.5, -3.2, z + 5, c + 1.5, -2.5, z + 6, hair)
            m.box(c - 1.5, -3.2, z + 4, c - 1, -2.5, z + 5.5, hair)
            m.box(x + 1, -2.5, z + 0.5, x + w - 1.5, -2, z + 1, "soot")
        else:                                                  # a floor plan
            for a in ((1, 1, w - 1, 1.5), (1, h - 2, w - 1, h - 1.5), (1, 1, 1.5, h - 1.5), (w - 1.5, 1, w - 1, h - 1.5), (w * 0.5, 1, w * 0.5 + 0.5, h * 0.5), (1, h * 0.5, w * 0.6, h * 0.5 + 0.5)):
                m.box(x + a[0], -2.5, z + a[1], x + a[2], -2, z + a[3], "blue2")
            m.dot(x + w * 0.75, -2.3, z + h * 0.4, "red2", 0.7)
        pins.append((c, -3.6, z + h - 1))
    for a, b in ((0, 5), (5, 2), (2, 7), (7, 9), (3, 6)):
        m.bar(pins[a], pins[b], 0.35, "red2")
    for p in pins:
        m.dot(*p, "red2", 0.8)
    m.bar((-11.5, -4, 41), (-4.5, -4, 47.5), 0.6, "neon_red2")
    m.bar((-4.5, -4, 41), (-11.5, -4, 47.5), 0.6, "neon_red2")
    m.box(-12, -3, 13, 12, -1, 14, "bare_metal")               # a tray, with chalk
    m.bar((-6, -2, 14.4), (-3, -2, 14.4), 0.5, "ivory2")
    m.bar((2, -2, 14.4), (5, -2, 14.4), 0.5, "red2")
    return fine(m, 91)


def sand(v):
    """The pit's floor: raked before a fight, never clean. The rake's lines run
    on from tile to tile."""
    m = Model(16, 16, 4)
    X, Y = np.broadcast_arrays(*m.xy())
    rng = np.random.default_rng(100 + v)
    m.col(X < 99, 0, 1.5, "ter_rego2")
    m.col(X < 99, 1, 2, "ter_sand")
    away = np.minimum(8 - np.abs(X), 8 - np.abs(Y)) / 8        # 0 along the rim: neighbours meet
    line = np.mod(X + away * 1.4 * np.sin(Y * 0.5 + v), 2)
    m.col(line < 0.5, 1.5, 2, "ter_rego2")
    if v:                                                      # scuffed out by somebody's feet
        for _ in range(v + 1):
            cx, cy, a = rng.uniform(-4, 4), rng.uniform(-4, 4), rng.uniform(0, math.pi)
            u, w = (X - cx) * math.cos(a) + (Y - cy) * math.sin(a), -(X - cx) * math.sin(a) + (Y - cy) * math.cos(a)
            m.col(np.hypot(u / 3.4, w / 1.5) < 1, 1.5, 2, "ter_sand")
            m.col((np.hypot(u / 3.4, w / 1.5) < 1.25) & (np.hypot(u / 3.4, w / 1.5) >= 1) & (w > 0), 1.5, 2, "fabric_oat2")
    for _ in range(4):                                         # grit
        m.col(np.hypot(X - rng.uniform(-7, 7), Y - rng.uniform(-7, 7)) < 0.5, 1.5, 2, "fabric_oat2")
    if v == 2:
        a = np.arctan2(Y - 1, X + 1)
        d = np.hypot(X + 1, Y - 1)
        m.col(d < 3.6 + 0.8 * np.sin(a * 5) + 0.5 * np.sin(a * 9 + 1), 1.5, 2, "red_dark")
        for px, py in ((4.5, 3), (5.6, 4.4), (-5.5, -2.5), (3, -4.6)):
            m.col(np.hypot(X - px, Y - py) < 0.7, 1.5, 2, "red_dark")
    m.soft = False
    return m


def block(v):
    """Something to stand behind on the sand: a slab off the hull, or a crate of
    cement, shot at every night."""
    m = Model(40, 20, 24)

    def shot(x, y, z, r, rim, hole):                           # a bullet's work
        m.cylinder((x, y - 0.5, z), r + 0.6, 1, "y", rim)
        m.cylinder((x, y - 0.6, z), r - 0.2, 1.6, "y", 0)
        m.cylinder((x, y + 0.5, z), r - 0.2, 0.5, "y", hole)

    if v:
        m.box(-17, -6, 0, 17, 6, 16, "ter_conc")
        m.box(-17, -6, 5.5, 17, 6, 6, "ter_rego2")
        X, Y, Z = grid(m)
        for q, (cx, cz, s) in enumerate(((-17, 16, 4), (17, 16, 3), (6, 16, 2.4), (-17, 8, 1.8))):          # corners shot away
            m.fill(np.hypot(np.hypot(X - cx, Z - cz), (Y + 6) * 0.9) < s + 0.5 * np.sin(X * 2 + Z * 3), 0)
        m.fill((m.g != 0) & (Z > 15), "grime")
        m.box(-17.5, -6.5, 4, 17.5, 6.5, 6, "rust_streak")     # a strap round it
        rivets(m, (-16, -6.6, 5), (16, -6.6, 5), 9, "opt_iron", 0.6)
        for x, z in ((-9, 10), (4, 12), (12, 9), (-1, 8)):
            shot(x + 1, -6, z, 1.6, "ter_rego2", "soot")
        for x in (-15, 15):
            m.bar((x, 3, 14), (x, 3, 18), 0.5, "rust_streak")  # iron sticking out of it
        for x, y in ((-12, -8), (-4, -8.5), (9, -8), (15, -7.6)):
            m.ellipsoid((x, y, 0), (1.4, 0.9, 1.1), "ter_conc")
    else:
        m.box(-17, -3, 0, 17, 3, 19, "opt_iron2")
        m.box(-17, -3.5, 0.5, 17, -3, 18.5, "corv_navy2")
        for x in np.arange(-17, 17, 8.5):
            m.box(x, -4, 0.5, x + 0.5, -3, 18.5, "opt_iron2")
        m.box(-17.5, -4, 13.5, 17.5, -3, 17, "ochre2")
        letters(m, -15.5, -4, 14, "SS AURORA 04", "dark", random.Random(2), 0.08)
        m.box(-17.5, -4, 18.5, 17.5, 3.5, 19.5, "opt_iron")
        rivets(m, (-16, -3.6, 2), (16, -3.6, 2), 12, "opt_iron", 0.6)
        for x in (-15, 13):
            m.bar((x, 3, 14), (x, 8, 0), 0.9, "gunmetal")
            m.box(x - 1.5, 6.5, 0, x + 1.5, 9.5, 0.5, "opt_iron2")
        for x, z in ((-10, 6), (-1, 10), (7, 5), (12, 11)):
            shot(x + 1, -3.5, z + 1, 1.5, "bare_metal", "dark")
        m.bar((-6, -4, 9), (-2.5, -4, 7.5), 0.4, "bare_metal") # and one that glanced off
    return fine(m, 95 + v, 0.2, 0.2)


def vault(open_):
    """A bank's vault set in its wall: the round door shut, or swung back."""
    m = Model(76, 40, 60)
    m.box(-34, 2, 0, 34, 14, 56, "ter_conc")
    for z0 in (18.5, 35.5):                                    # courses of dressed stone
        m.box(-34, 1.9, z0, 34, 2.5, z0 + 0.5, "ter_rego2")
    for x0, z0, z1 in ((-29, 5, 18.5), (29, 5, 18.5), (-31, 19, 35.5), (31, 19, 35.5), (-28, 36, 52), (28, 36, 52)):
        m.box(x0, 1.9, z0, x0 + 0.5, 2.5, z1, "ter_rego2")
    m.box(-34, 1, 0, 34, 2, 5, GOLD)
    m.box(-34, 0.5, 4, 34, 2, 5, GOLD)
    m.box(-34, 1, 52, 34, 14, 56, GOLD)
    m.box(-34, 0.5, 54.5, 34, 14, 56, GOLD)
    m.box(-34, 0.9, 53, 34, 1.5, 53.5, GOLD2)
    x, y, z = grid(m)
    d, a = np.hypot(x, z - 27), np.arctan2(z - 27, x)
    m.fill((d < 26) & (d > 21) & (y > -1) & (y < 3), "steel")
    m.fill((d < 25.2) & (d > 23.8) & (y > -2) & (y < 0), "bare_metal")
    m.fill((d < 26) & (d > 25.4) & (y > -1) & (y < -0.5), "steel2")
    for q in range(24):
        t = q * TAU / 24
        m.dot(22.4 * math.cos(t), -1, 27 + 22.4 * math.sin(t), "bare_metal", 0.7)
    if open_:
        m.fill((d < 21) & (y < 8), 0)                          # a room to look into
        m.fill((d < 21) & (y > 8) & (y < 14), "dark")
        m.fill((d < 21) & (d > 20) & (y > -0.6) & (y < 4), "steel2")
        for k in range(3):                                     # shelves of boxes behind it
            z0 = 12 + k * 9
            m.box(-14, 3, z0, 14, 8, z0 + 1, "gunmetal2")
            m.box(-14, 2.5, z0, 14, 3, z0 + 1, "steel2")
            for q in range(5):
                c = ["corv_gold", "bare_metal", GOLD][(q + k) % 3]
                x0 = -12 + q * 5
                if c == "bare_metal":                          # a deposit box
                    m.box(x0, 3.5, z0 + 1, x0 + 4, 7, z0 + 6, "steel2")
                    m.box(x0 + 0.5, 3, z0 + 1.5, x0 + 3.5, 3.5, z0 + 5.5, "bare_metal")
                    m.dot(x0 + 2, 3, z0 + 3, "dark", 0.5)
                else:                                          # bars, stacked
                    for r in range(3):
                        for i in range(2 if r else 3):
                            xx = x0 + i * 1.4 + (0.7 if r else 0)
                            m.box(xx, 3.5, z0 + 1 + r * 1.5, xx + 1.2, 7, z0 + 2.2 + r * 1.5, c)
        m.box(-3, 0, 40, 3, 2, 41.5, "lamp_amber")
        m.box(-3.5, 0, 41.5, 3.5, 2.5, 42, "gunmetal2")
        n = m._near((22, -18, 5), (29, -2, 49))                # the door edge on, to the east
        cut, X, Y, Z = n
        dd = np.hypot((Y + 10) / 7.8, (Z - 27) / 20.5)
        m._set(cut, (dd < 1) & (X > 23) & (X < 28), "steel")
        m._set(cut, (dd < 0.96) & (X > 22) & (X < 23), "bare_metal")
        m._set(cut, (dd > 0.9) & (dd < 1.0) & (X > 25) & (X < 26), "steel2")
        for q in range(12, 44, 6):
            m.cylinder((20, -9.5, q + 1), 1.4, 3, "x", "steel")
            m.cylinder((19.5, -9.5, q + 1), 0.9, 0.5, "x", "bare_metal")
        for q in (14, 38):                                     # hinges
            m.cylinder((26, -1.5, q), 1.8, 5, "z", "steel2")
            m.box(24, -3, q + 1, 28, 1, q + 4, "steel2")
    else:
        m.fill((d < 21) & (y > -3) & (y < 3), "steel")
        m.fill((d < 18.4) & (y > -3) & (y < -2), "bare_metal")
        m.fill((d < 21) & (d > 18.4) & (y > -4) & (y < 0), "steel")
        m.fill((d < 21) & (d > 20.4) & (y > -4) & (y < -3.5), "steel2")
        m.fill((np.abs(d - 11.5) < 0.3) & (y > -3) & (y < -2.5), "steel2")
        m.fill((d < 18.4) & (d > 11.5) & (np.mod(a * 12 / TAU + 0.5, 1) < 0.03) & (y > -3) & (y < -2.5), "steel2")
        for q in range(12):                                    # bolts
            t = q * TAU / 12
            u, w = 15.4 * math.cos(t), 27 + 15.4 * math.sin(t)
            m.cylinder((u, -4.5, w), 1.9, 2.5, "y", GOLD)
            m.cylinder((u, -5, w), 1.2, 1, "y", "corv_gold")
        m.cylinder((0, -4, 27), 5, 2, "y", "steel2")
        m.fill((d < 8.2) & (d > 6.8) & (y > -8) & (y < -6.4), "corv_gold")
        for q in range(5):
            t = q * TAU / 5 + 0.3
            m.bar((0, -7, 27), (9.6 * math.cos(t), -7, 27 + 9.6 * math.sin(t)), 0.6, "corv_gold")
            m.dot(9.6 * math.cos(t), -7, 27 + 9.6 * math.sin(t), GOLD, 1.1)
        m.cylinder((0, -8, 27), 2, 6, "y", "steel")
        m.cylinder((0, -8.5, 27), 1.2, 1, "y", "corv_gold")
        m.block(18, -4, 34.5, 26.5, 0, 45, "umbra_black", 0.7) # the keypad
        m.box(19, -5, 40.5, 25.5, -4, 44, "neon_red")
        for i in range(3):
            for j in range(3):
                m.box(19.5 + i * 2, -4.5, 35 + j * 1.75, 20.5 + i * 2, -4, 36 + j * 1.75, "steel2")
    return fine(m, 97)


PIECES = {"pool": pool, "lounger_0": lambda: lounger(0), "lounger_1": lambda: lounger(1), "booth": booth, "rope": rope, "chandelier": chandelier, "piano": piano,
          "luggage_0": lambda: luggage(0), "luggage_1": lambda: luggage(1), "pillar": pillar, "mast": mast, "gate": gate, "stand_0": lambda: stand(0), "stand_1": lambda: stand(1),
          "board": board, "fairweather_table": fairweather_table, "fairweather_chair": fairweather_chair, "loot": loot, "easel": easel,
          "sand": lambda: sand(0), "sand_v2": lambda: sand(1), "sand_v3": lambda: sand(2), "sand_v4": lambda: sand(3), "block_0": lambda: block(0), "block_1": lambda: block(1),
          "vault": lambda: vault(False), "vault_open": lambda: vault(True)}


def main():
    L.save(PIECES, lambda n: "vx_rf_" + n if n.startswith("vault") else "vx_ld_" + n, sys.argv[1:], ("piano", "sand", "sand_v2", "sand_v3", "sand_v4"))


if __name__ == "__main__":
    main()
