#!/usr/bin/env python3
"""The derelict station the Squatter lives in (galaxy/deep/dead_station.gd), seen from
above with its roof torn off: python3 dead_station.py [part ...] [--fast]

A square of it is 200 cells (300 units); 0 is the top of its deck. Along the edges of
every square runs a channel with a power line in it: they are what wakes in the fight.
    floor_0..4   the great dock's deck: bare, holed, a loading bay, half of the way in, its number
    pad          a quarter of a landing pad (its middle is at one corner)
    cabins, market, tanks, garden   the rooms round it, their walls cut open
    bulk_0..1    the dock's own wall, 200 long, whole and broken; skin its outer wall
    tower        the control tower, that has come down
    breach       a hole the fight makes; duct a line with power in it
"""
import math
import sys

import numpy as np

import giant_squatter as S
import voxlib as V

M = V.M
R = 100
DECK, DECK2, DECK3, SEAM, DARK, STEEL = "ds_deck", "ds_deck2", "ds_deck3", "ds_seam", "ds_dark", "ds_steel"
WALL, WALL2, WALL3, TOP = "ds_wall", "ds_wall2", "ds_wall3", "ds_top"
CREAM, CREAM2, RUST, RUST2, LINE, WHITE = "ds_cream", "ds_cream2", "ds_rust", "ds_rust2", "ds_line", "ds_white"
PANELS = (WALL, WALL2, WALL3)


def slab(high, seed, plate=(50.0, 40.0)):
    """A square of deck with the channels round it."""
    m = S.Part((-R, -R, -5), (R, R, high))
    r = np.random.default_rng(seed)
    n, f = m.noise(34, seed, 2), m.noise(4, seed + 1)
    m.put(m.Z < 0, DECK)
    i, j = np.floor((m.X + R) / plate[0]).astype(int), np.floor((m.Y + R) / plate[1]).astype(int)
    tone = r.random((12, 12))[i, j]
    m.tint((m.Z < 0) & (tone > 0.70), DECK2)
    m.tint((m.Z < 0) & (tone < 0.16), DECK3)
    seam = (np.mod(m.X + R, plate[0]) < 1.2) | (np.mod(m.Y + R, plate[1]) < 1.2)
    m.cut(seam & (m.Z > -1) & (m.Z < 0))
    m.tint(seam & (m.Z < 0), SEAM)
    m.tint((m.Z < 0) & (n + 0.2 * (f - 0.5) > 0.66), RUST2)
    m.tint((m.Z < 0) & (n + 0.2 * (f - 0.5) > 0.74), RUST)
    m.tint((m.Z < 0) & (n + 0.2 * (f - 0.5) < 0.33) & m.is_(DECK, DECK3), DECK2)
    side = np.maximum(np.abs(m.X), np.abs(m.Y))
    m.cut((side > R - 3) & (m.Z > -3) & (m.Z < 0))
    m.tint((side > R - 3) & (m.Z < 0), SEAM)
    return m, r, n, f


def hole(m, c, rad, seed, stand=9):
    """Torn through, its edge bent up and the ribs under it bare."""
    d = np.hypot(m.X - c[0], m.Y - c[1]) / rad + 0.55 * (m.noise(11, seed, 2) - 0.5)
    m.cut((d < 1) & (m.Z > -4))
    m.cut((d < 0.86) & (np.mod(m.X, 22) > 3) & (np.mod(m.Y, 34) > 3))
    m.tint((d < 1) & (m.Z < -3), DARK)
    m.tint((d >= 1) & (d < 1.10) & (m.Z < 0), RUST2)
    r = np.random.default_rng(seed)
    for k in range(18):
        a = k / 18 * math.tau + r.uniform(-0.1, 0.1)
        e = np.array((math.cos(a), math.sin(a), 0)) * rad * r.uniform(0.92, 1.06)
        p = np.array((c[0], c[1], -1.0)) + e
        m.rod(p, p + e * r.uniform(-0.05, 0.16) + np.array((0, 0, r.uniform(3, stand))), 2.6, (STEEL, DECK3, RUST, DECK)[k % 4], 1.0)


def crate(m, r, x, y, k=1.0):
    a, b, h = (int(q * k) for q in (r.integers(5, 10), r.integers(4, 7), r.integers(5, 9)))
    c = ("ds_red", "ds_blue", CREAM2, "ds_teal")[int(r.integers(4))]
    m.box((x - a, y - b, 0), (x + a, y + b, h), c)
    m.box((x - a, y - b, h - 1), (x + a, y + b, h), STEEL)
    m.box((x - a + 1, y - b + 1, h - 1), (x + a - 1, y + b - 1, h), c)
    m.box((x - 1, y - b, 0), (x + 1, y + b, h + 1), STEEL)


def floor(k):
    m, r, n, f = slab(14, 300 + 7 * k)
    if k == 1:
        hole(m, (-14, 10), 50, 311, 12)
    if k == 2:                                           # a loading bay
        box = np.maximum(np.abs(m.X) / 66.0, np.abs(m.Y) / 50.0)
        paint = (box < 1) & (box > 0.93) & (m.Z >= -1) & (m.Z < 0) & (f < 0.62)
        m.tint(paint, LINE)
        m.tint((np.abs(np.abs(m.Y) - 66) < 5) & (np.abs(m.X) < 80) & (m.Z >= -1) & (m.Z < 0) & (np.mod(m.X + m.Y, 20) < 10) & (f < 0.60), LINE)
    if k == 3:                                           # half of the way in: its middle at +x
        skin_ = (m.Z >= -1) & (m.Z < 0) & (f < 0.62)
        m.tint((m.X > -74) & (m.Z < 0) & m.is_(DECK, DECK3), DECK2)
        m.tint(skin_ & (np.abs(m.X + 74) < 3), WHITE)
        m.tint(skin_ & (np.abs(m.X + 84) < 5) & (np.mod(m.X + m.Y, 20) < 10), LINE)
        m.tint(skin_ & (m.X > R - 8) & (np.mod(m.Y, 50) < 28), LINE)
        for y in (-50, 50):
            m.egg((-94, y, 0), (4, 4, 4), STEEL)
            m.egg((-94, y, 3), (2, 2, 2), "ds_win" if y > 0 else DARK)
    if k == 4:                                           # the dock's number, for a pilot to read
        for c, bars in ((-42, "abcdef"), (42, "bcfg")):
            for b in bars:
                x, y, w, h = {"a": (0, 46, 30, 7), "g": (0, 0, 30, 7), "d": (0, -46, 30, 7), "f": (-24, 23, 7, 28), "b": (24, 23, 7, 28), "e": (-24, -23, 7, 28), "c": (24, -23, 7, 28)}[b]
                m.tint((np.abs(m.X - c - x) < w) & (np.abs(m.Y - y) < h) & (m.Z >= -1) & (m.Z < 0) & (f + 0.5 * (n - 0.5) < 0.64), WHITE)
    heap = r.integers(-55, 55, 2)
    for _ in range((3, 1, 8, 0, 3)[k]):                     # what was being loaded stands together
        x, y = np.clip(heap + r.integers(-24, 24, 2), -80, 80)
        if k != 1 or math.hypot(x + 14, y - 10) > 72:
            crate(m, r, x, y)
    for _ in range(2):                                   # gratings and hatches
        x, y = r.integers(-80, 80, 2)
        q = (np.abs(m.X - x) < 9) & (np.abs(m.Y - y) < 6) & (m.Z >= -1) & (m.Z < 0)
        m.tint(q, SEAM)
        m.tint(q & (np.mod(m.X, 4) < 2), STEEL)
    for _ in range(2):                                   # where legs have been dragged
        a, x, y = r.uniform(0, 3.1), *r.uniform(-50, 50, 2)
        u, w = (m.X - x) * math.cos(a) + (m.Y - y) * math.sin(a), (m.Y - y) * math.cos(a) - (m.X - x) * math.sin(a) + 5 * np.sin((m.X + m.Y) / 40.0)
        m.tint((np.abs(u) < 60) & (np.abs(np.abs(w) - 5) < 1.2) & (m.Z >= -1) & (m.Z < 0), DECK3)
    return m


def pad():
    """Its middle is at (100, 100)."""
    m, r, n, f = slab(8, 320)
    d = np.hypot(m.X - R, m.Y - R)
    skin = (m.Z >= -1) & (m.Z < 0) & (f < 0.64)
    m.tint((d < 176) & (m.Z < 0) & m.is_(DECK, DECK3), DECK2)
    m.tint(skin & (np.abs(d - 172) < 5), WHITE)
    a = np.arctan2(R - m.Y, R - m.X)
    m.tint(skin & (np.abs(d - 156) < 6) & (np.mod(a * 14 / math.pi * 2, 1) < 0.5), LINE)
    m.tint(skin & (np.abs(d - 74) < 2.5), WHITE)
    m.tint(skin & (np.abs(m.X - m.Y) < 5) & (d > 86) & (d < 138), LINE)
    for v in np.linspace(0.13, math.pi / 2 - 0.13, 4):   # lamps in its rim, dead
        x, y = R - 184 * math.cos(v), R - 184 * math.sin(v)
        if x > -92 and y > -92:
            m.egg((x, y, 1), (4, 4, 3), STEEL)
            m.egg((x, y, 3), (2, 2, 2), DARK)
    return m


def walls(m, on, high, r, seed, worn=0.62):
    """Walls where `on` (x, y): panels, a pale cut edge, torn down in places."""
    n = m.noise(26, seed, 2)[..., :1]
    top = high - np.clip((n - worn) * 90, 0, high - 3)
    up = on & (m.Z >= 0) & (m.Z < top)
    m.put(up, WALL)
    p = np.floor((m.X + m.Y + 400) / 13.0).astype(int) % 64
    tone = r.random(64)[p]
    m.tint(up & (tone > 0.66), WALL2)
    m.tint(up & (tone < 0.12), WALL3)
    m.tint(up & (m.Z < 3), WALL3)
    m.tint(up & (m.Z >= top - 1.5), TOP)
    m.tint(up & (n > worn) & (m.noise(5, seed + 1) > 0.5), RUST)


def roof(m, inside, high, seed, share=0.60):
    """What is left of the ceiling."""
    n = m.noise(30, seed, 2)[..., :1] + 0.10 * (m.noise(5, seed + 1)[..., :1] - 0.5)
    on = inside & (n > share)
    m.put(on & (m.Z >= high) & (m.Z < high + 2), WALL2)
    m.tint(on & (m.Z >= high) & ((np.mod(m.X, 24) < 1.2) | (np.mod(m.Y, 18) < 1.2)), SEAM)
    m.tint(on & (n < share + 0.02) & (m.Z >= high), RUST)
    return on


ROOM = 22                                                # how high a room's walls stand


def cabins():
    """Two rows of them on a corridor, everything still in them."""
    m, r, n, f = slab(ROOM + 3, 330, (30.0, 46.0))
    x, y = m.X, m.Y
    inside = (np.abs(x) < 90) & (np.abs(y) < 90)
    on = (np.abs(np.maximum(np.abs(x), np.abs(y)) - 88) < 2) | (np.abs(np.abs(y) - 13) < 1.6) & inside | (np.abs(np.mod(x + 88, 35.2)) < 2.4) & (np.abs(y) > 13) & inside
    doors = (np.abs(np.mod(x + 88, 35.2) - 26) < 5) & (np.abs(np.abs(y) - 13) < 3) | (np.abs(x) > 80) & (np.abs(y) < 7)
    m.tint(inside & (np.abs(y) > 13) & (m.Z < 0) & (m.Z >= -1) & (f < 0.8), CREAM2)
    walls(m, on & ~doors, ROOM, r, 331)
    for i in range(5):
        for sd in (-1, 1):
            a = -88 + 35.2 * i
            cloth = ("ds_red", "ds_blue", "ds_teal", CREAM2)[int(r.integers(4))]
            flip = r.random() < 0.5
            bx = a + (6 if flip else 19)
            if r.random() < 0.85:                       # a bunk against the far wall
                m.box((bx, *sorted((sd * 85, sd * 58))[:1], 0), (bx + 12, sorted((sd * 85, sd * 58))[1], 5), "ds_wood")
                m.box((bx + 1, sorted((sd * 84, sd * 59))[0], 5), (bx + 11, sorted((sd * 84, sd * 59))[1], 7), cloth)
                m.box((bx + 2, sorted((sd * 84, sd * 78))[0], 7), (bx + 10, sorted((sd * 84, sd * 78))[1], 8), WHITE)
            lx = a + (24 if flip else 4)
            m.box((lx, sorted((sd * 85, sd * 74))[0], 0), (lx + 8, sorted((sd * 85, sd * 74))[1], 15), "ds_steel")
            m.rod((a + 14, sd * 38, 0), (a + 14, sd * 38, 5), 1.2, STEEL)
            m.egg((a + 14, sd * 38, 6), (6, 6, 1.4), "ds_wood")
            m.box((a + 21, sd * 38 - 2, 0), (a + 25, sd * 38 + 2, 4), cloth)
            if r.random() < 0.4:
                m.egg((a + r.uniform(8, 28), sd * r.uniform(24, 54), 0), (r.uniform(4, 8), r.uniform(3, 6), 3), CREAM2)
    roof(m, inside, ROOM, 333, 0.61)
    for q in (-52, 18, 70):                              # corridor lamps: one still lit
        m.box((q - 5, -11, 15), (q + 5, -9, 17), "ds_win" if q == 18 else STEEL)
    return m


def market():
    """Four blocks of shops round a crossing with tables."""
    m, r, n, f = slab(ROOM + 3, 340, (20.0, 20.0))
    x, y = m.X, m.Y
    ax, ay = np.abs(x), np.abs(y)
    tile = (np.floor((x + R) / 10).astype(int) + np.floor((y + R) / 10).astype(int)) % 2 == 0
    m.tint(tile & (m.Z < 0) & (m.Z >= -1) & (np.maximum(ax, ay) < 92) & (f < 0.7), CREAM2)
    block = (ax > 30) & (ax < 90) & (ay > 30) & (ay < 90)
    edge = np.minimum(np.minimum(ax - 30, 90 - ax), np.minimum(ay - 30, 90 - ay))
    front = (np.abs(ay - 30) < 4) & (ax > 38) & (ax < 82)
    walls(m, block & (edge < 3) & ~front | block & (np.abs(ax - 61) < 1.5) & (ay > 34), ROOM, r, 341, 0.60)
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = ("ds_red", "ds_teal", "ds_blue", LINE)[(sx > 0) * 2 + (sy > 0)]
            for i in range(2):
                a = sx * (46 + 30 * i)
                m.box((a - 10, sy * 40 - 2, 0), (a + 10, sy * 40 + 3, 7), "ds_wood")          # a counter
                m.box((a - 10, sy * 40 - 3, 7), (a + 10, sy * 40 + 4, 8), CREAM)
                for q in range(3):                                                         # shelves behind it
                    yy = sy * (56 + 11 * q)
                    m.box((a - 11, yy - 2, 0), (a + 11, yy + 2, 12), STEEL)
                    for w in range(6):
                        if r.random() < 0.55:
                            m.box((a - 11 + 4 * w, yy - 2, 12), (a - 8 + 4 * w, yy + 2, 12 + int(r.integers(1, 4))), ("ds_red", "ds_blue", CREAM, "ds_teal", WHITE)[int(r.integers(5))])
                y0, y1 = sorted((sy * 21, sy * 32))
                aw = (np.abs(x - a) < 14) & (y > y0) & (y < y1) & (np.abs(m.Z - 17 + (30 - ay) * -0.3 - 3) < 1.1)
                if r.random() < 0.8:                                                       # its awning
                    m.put(aw, c)
                    m.tint(aw & (np.mod(x, 7) < 3.5), CREAM)
            lit = sx > 0 > sy
            m.box((sx * 60 - 14, sy * 31 - 1, 20), (sx * 60 + 14, sy * 31 + 2, 25), DARK)
            m.box((sx * 60 - 12, sy * 31 - 1, 21), (sx * 60 + 12, sy * 31 + 2, 24), "ds_sign" if lit else "ds_teal")
    for a, b in ((-12, -10), (13, 6), (-8, 14), (62, 8), (-66, -6), (4, 64), (-9, -70)):     # tables, some over
        up = r.random() < 0.7
        m.egg((a, b, 7 if up else 4), (8, 8, 1.4) if up else (1.6, 8, 6), CREAM)
        m.rod((a, b, 0), (a, b, 6), 1.3, STEEL)
        for q in range(3):
            v = q * 2.1 + a
            m.egg((a + 12 * math.cos(v), b + 12 * math.sin(v), 2), (3, 3, 3), "ds_red")
    roof(m, block, ROOM, 343, 0.62)
    return m


def tanks():
    """Air and water: four tanks, their pipes, a walk between them."""
    m, r, n, f = slab(34, 350, (25.0, 25.0))
    for i, (a, b, w) in enumerate(((-46, -46, 36), (46, -46, 36), (-46, 46, 36), (48, 48, 30))):
        d = np.hypot(m.X - a, m.Y - b)
        top = 26 + 6 * np.sqrt(np.clip(1 - (d / w) ** 2, 0, 1))
        m.put((d < w) & (m.Z >= 0) & (m.Z < top), WALL if i != 2 else CREAM)
        v = np.arctan2(m.Y - b, m.X - a)
        m.tint((d < w + 1) & (d > w - 2) & (m.Z >= 0) & (np.mod(v * 12 / math.pi, 1) < 0.10), WALL3)
        m.tint((d < w + 1) & (m.Z > 6) & (m.Z < 9) & (d > w - 2), STEEL)
        m.tint((d < w - 2) & (m.Z > 20) & ((np.mod(v * 4 / math.pi, 1) < 0.05) | (np.abs(d - w * 0.62) < 1)), WALL3)
        m.put((np.abs(d - w * 0.26) < 2.4) & (m.Z >= 28) & (m.Z < 34), STEEL)
        m.tint((d < w + 1) & (m.Z >= 0) & (m.noise(16, 352 + i, 2) > 0.60), RUST)
        if i == 3:                                       # one has burst: empty, its side peeled open
            m.cut((d < w - 3) & (m.Z >= 1) & (d + 14 * (m.noise(9, 357, 2) - 0.5) < w - 5))
            m.put((d < w - 3) & (m.Z >= 0) & (m.Z < 1), RUST2)
    for a, b in (((-46, -8, 5), (92, -8, 5)), ((-8, -92, 9), (-8, 92, 9)), ((6, -92, 6), (6, 40, 6)), ((-92, 6, 8), (30, 6, 8))):
        m.rod(a, b, 3.4, STEEL)
        for t in np.linspace(0.1, 0.9, 6):
            p = np.asarray(a) + (np.asarray(b) - a) * t
            m.egg(p, 4.6, RUST2)
    for x, y in ((-8, -8), (6, 6)):
        m.egg((x, y, 13), (6, 6, 2), "ds_red")           # the wheel of a valve
    return m


def garden():
    """Where its food grew: long beds under the ribs of a glass roof. Some of it still does."""
    m, r, n, f = slab(ROOM + 8, 360, (33.0, 33.0))
    x, y = m.X, m.Y
    walls(m, (np.abs(np.maximum(np.abs(x), np.abs(y)) - 88) < 2) & ~((np.abs(x) < 10) | (np.abs(y) < 8)), 13, r, 361)
    for b in (-66, -34, 34, 66):
        bed = (np.abs(y - b) < 11) & (np.abs(x) > 10) & (np.abs(x) < 80)
        m.put(bed & (m.Z >= 0) & (m.Z < 5), CREAM2)
        soil = bed & (np.abs(y - b) < 9) & (np.abs(x) > 12) & (np.abs(x) < 78)
        m.tint(soil & (m.Z >= 2), "ds_soil")
        wild = m.noise(16, 362 + b, 2)[..., :1]
        m.put(soil & (m.Z >= 4) & (m.Z < 5 + 16 * np.clip(wild - 0.5, 0, 1) + 4 * (m.noise(3, 364)[..., :1] - 0.4)) & (wild > 0.5), "ds_moss")
        m.tint(m.is_("ds_moss") & (m.noise(3, 365) > 0.56), "ds_moss2")
    for a, b in ((-56, -66), (30, -34), (-28, 34), (62, 66), (0, 0)):                         # trees, long dead
        base = np.array((a, b, 4.0 if (a, b) != (0, 0) else 0.0))
        if (a, b) == (0, 0):
            d = np.hypot(x, y)
            m.put((d < 20) & (m.Z >= 0) & (m.Z < 5), CREAM)
            m.tint((d < 17) & (m.Z >= 2) & (m.Z < 5), "ds_soil")
        top = base + (r.uniform(-4, 4), r.uniform(-4, 4), 16)
        m.rod(base, top, 2.6, "ds_wood", 1.8)
        for q in range(7):
            v = q * 0.9 + a
            e = top + (13 * math.cos(v), 13 * math.sin(v), r.uniform(1, 7))
            m.rod(top - (0, 0, r.uniform(0, 7)), e, 1.6, "ds_wood", 0.8)
            if r.random() < 0.3:
                m.egg(e, 3.4, "ds_moss2")
    for a in (-88, -52, -18, 18, 52, 88):                                                   # the ribs
        if r.random() < 0.75:
            pts = [(a, -88 + 176 * t, 12 + 16 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 13)]
            stop = 13 if r.random() < 0.5 else int(r.integers(4, 9))
            for p, q in zip(pts[:stop - 1], pts[1:stop]):
                m.rod(p, q, 1.5, TOP)
    pane = (np.abs(m.Z - 12 - 16 * np.sin(math.pi * np.clip((y + 88) / 176.0, 0, 1))) < 0.8) & (np.maximum(np.abs(x), np.abs(y)) < 88) & (m.noise(20, 367, 2)[..., :1] > 0.64)
    m.put(pane, "ds_glass")
    return m


def bulk(k):
    """The dock's wall: 200 long, its good side (doors, lamps) to -y."""
    m = S.Part((-R, -9, 0), (R, 9, 58))
    r = np.random.default_rng(370 + k)
    n = m.noise(24, 371 + k, 2)
    x, y, z = m.X, m.Y, m.Z
    top = 54 - np.clip(((n[..., :1] if k == 0 else n[..., :1] + 0.10) - 0.55) * 150, 0, 48)
    m.put((np.abs(y) < 5) & (z < top), WALL)
    rib = np.mod(x + R, 40) < 5
    m.put(rib & (np.abs(y) < 8) & (z < top - 1), STEEL)
    tone = r.random((12, 6))[np.floor((x + R) / 20).astype(int), np.floor(z / 14).astype(int)]
    m.tint(m.is_(WALL) & (tone > 0.62), WALL2)
    m.tint(m.is_(WALL) & (tone < 0.10), WALL3)
    m.tint(m.is_(WALL, WALL2, WALL3) & ((np.mod(x + R, 20) < 1) | (np.mod(z, 14) < 1)), SEAM)
    m.tint((np.abs(y) < 8) & (z >= top - 2), TOP)
    m.tint(m.is_(WALL, WALL2, WALL3) & (z < 6) & (np.mod(x + z, 16) < 8), LINE)
    m.tint(m.is_(WALL, WALL2, WALL3) & (z < 6) & (np.mod(x + z, 16) >= 8), DARK)
    for c in ((-40,) if k else (0,)):                                                       # a cargo door, half up
        door = (np.abs(x - c) < 27) & (z < 34)
        m.cut(door & (z < (12 if k else 20)))
        m.tint(door & (np.abs(y) < 5) & (np.mod(z, 5) < 1.4), DARK)
        m.tint(door & (np.abs(y) < 5) & (np.mod(z, 5) >= 1.4), STEEL)
        m.put((np.abs(np.abs(x - c) - 29) < 3) & (z < 38) & (np.abs(y) < 8), LINE)
        m.put((np.abs(x - c) < 32) & (np.abs(z - 37) < 2.4) & (np.abs(y) < 8), LINE)
        m.tint((np.abs(np.abs(x - c) - 29) < 3.2) & (np.mod(z, 9) < 4), DARK)
    for i in range(10):                                                                     # windows of the gallery
        c = -90 + 20 * i
        q = (np.abs(x - c) < 6) & (np.abs(z - 45) < 3.4) & (np.abs(y) < 6) & (z < top - 3)
        m.tint(q, "ds_win" if (i * 7 + k * 3) % 10 == 2 else "ds_glass")
    m.tint((m.noise(5, 373) > 0.45) & (n > 0.62), RUST)
    return m


def skin():
    """The station's outer wall, 200 long: stepped armour, ribs, a row of ports. Out is -y."""
    m = S.Part((-R, -26, -30), (R, 12, 30))
    r = np.random.default_rng(380)
    x, y, z = m.X, m.Y, m.Z
    n = m.noise(24, 381, 2)
    top = 26 - np.clip((n[..., :1] - 0.60) * 130, 0, 30)
    out = 8 + 12 * np.clip(1 - np.abs(z + 2) / 26.0, 0, 1) ** 0.6
    m.put((y > -out) & (y < 8) & (z < top), WALL2)
    m.put((np.mod(x + R, 50) < 7) & (y > -out - 4) & (y < 9) & (z < top - 1), STEEL)
    tone = r.random((12, 12))[np.floor((x + R) / 25).astype(int), np.floor((z + 30) / 8).astype(int)]
    m.tint(m.is_(WALL2) & (tone > 0.60), WALL)
    m.tint(m.is_(WALL2) & (tone < 0.18), WALL3)
    m.tint(m.is_(WALL, WALL2, WALL3) & ((np.mod(x + R, 25) < 1) | (np.mod(z + 30, 8) < 1)), SEAM)
    m.tint((z >= top - 2) & (z < top), TOP)
    for i in range(12):
        c = -91 + 16.5 * i
        m.tint((np.abs(x - c) < 3.4) & (np.abs(z - 6) < 2.4) & (y < 0), "ds_win" if i in (3, 9) else "ds_glass")
    m.tint((n > 0.60) & (m.noise(5, 383) > 0.42), RUST)
    return m


def tower():
    """Its control tower, lying where it fell: the shaft along x, the round bridge at the far end."""
    m = S.Part((-94, -46, 0), (76, 46, 78))
    x, y, z = m.X, m.Y, m.Z
    d = np.hypot(y, z - 24)
    n = m.noise(20, 391, 2)
    v = np.arctan2(z - 24, y)
    m.put((d < 20) & (x > -92 + 26 * n) & (x < 40), WALL)
    m.cut((d < 15) & (x < 20))
    m.tint((np.mod(x + 100, 26) < 1.2) & (d < 21), SEAM)
    m.put((np.mod(x + 100, 52) < 5) & (d < 23) & (d > 15) & (x < 40), STEEL)
    m.tint(m.is_(WALL) & (np.sin(v * 3 + np.floor((x + 100) / 26) * 2.1) > 0.55), WALL2)
    hub = np.hypot(y, z - 34)                                                               # the bridge: a drum on its side
    m.put((hub < 42) & (np.abs(x - 50) < 13), WALL)
    m.put((hub < 44) & (np.abs(x - 38) < 2.4), STEEL)
    m.put((hub < 44) & (np.abs(x - 62) < 2.4), STEEL)
    vh = np.arctan2(z - 34, y)
    glass = (hub < 43) & (hub > 38) & (np.abs(x - 50) < 8)
    m.tint(glass, "ds_glass")
    m.tint(glass & (np.mod(vh * 14 / math.pi, 1) < 0.14), STEEL)
    m.tint(glass & (np.floor(vh * 14 / math.pi) % 14 == 5) & (np.mod(vh * 14 / math.pi, 1) >= 0.14), "ds_win")
    m.cut((hub < 36) & (x > 56) & (n > 0.50))
    for a, b, w in ((0, 20, 2), (-12, 26, 1.6), (14, 14, 1.4)):                                # its aerials
        m.rod((62, a, 34 + b), (75, a * 1.3, 42 + b), w, STEEL, 0.9)
    m.tint((n + 0.2 * (m.noise(4, 392) - 0.5) > 0.63), RUST)
    m.tint((n + 0.2 * (m.noise(4, 392) - 0.5) > 0.70), RUST2)
    m.cut((n > 0.68) & (d < 21) & (d > 14) & (x < 30) & (m.noise(6, 393) > 0.4))
    return m


def breach():
    """A hole just made in the deck: laid over it."""
    m = S.Part((-46, -46, -1), (46, 46, 22))
    d = np.hypot(m.X, m.Y) / 32 + 0.6 * (m.noise(9, 400, 2) - 0.5)
    m.put((d < 1) & (m.Z < 0), DARK)
    m.put((d < 0.9) & (m.Z < 0) & ((np.mod(m.X, 15) < 2) | (np.mod(m.Y + 4, 21) < 2)), RUST2)
    r = np.random.default_rng(401)
    for k in range(20):
        a = k / 20 * math.tau + r.uniform(-0.12, 0.12)
        e = np.array((math.cos(a), math.sin(a), 0)) * r.uniform(27, 34)
        m.rod(e, e * r.uniform(1.0, 1.22) + np.array((0, 0, r.uniform(7, 19))), 4.2, (DECK3, STEEL, DECK, RUST, DECK2)[k % 5], 1.0)
    return m


def duct():
    m = S.Part((-R, -13, -2), (R, 13, 3))
    w = np.abs(m.Y - 2.2 * np.sin(m.X * 0.11))
    m.put((w < 11 - 5 * (np.mod(m.X + 0.5 * m.Y, 14) < 5)) & (m.Z < -1), "ds_arc2")          # its light on the deck
    m.put((w < 4.6) & (m.Z < 1), "ds_arc")
    m.tint((np.mod(m.X + R, 20) < 2) & (w < 4.6), STEEL)
    return m


PARTS = {"floor_0": lambda: floor(0), "floor_1": lambda: floor(1), "floor_2": lambda: floor(2), "floor_3": lambda: floor(3), "floor_4": lambda: floor(4), "pad": pad, "cabins": cabins, "market": market, "tanks": tanks, "garden": garden,
         "bulk_0": lambda: bulk(0), "bulk_1": lambda: bulk(1), "skin": skin, "tower": tower, "breach": breach, "duct": duct}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    total = 0
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        S.drop_scraps(m.g)
        m = S.trim(m)
        m.book = "dead_station"
        if n != "duct":
            m.extra["true_shade"] = True
        sheet = (m.sx + 2) * (m.sz + 1)
        assert sheet <= 16384, (n, sheet)
        total += sheet * (m.sy + 2)
        m.export("vx_dp_dead_" + n, blend=slow, preview=slow)
        print("%-10s %s sheet %d joint %s" % (n, m.g.shape, sheet, m.extra["joint"]), flush=True)
    print("%.1f M texels" % (total / 1e6))


if __name__ == "__main__":
    main()
