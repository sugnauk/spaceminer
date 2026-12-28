#!/usr/bin/env python3
"""The abandoned outlaw base the Squatter lives in (galaxy/deep/dead_base.gd), dug into
an asteroid and seen from above with its roof off: python3 dead_base.py [part ...] [--fast]
In the style of the criminal bases (dens.py): dark rock, black iron, red strips.

A square of it is 200 cells (300 units); 0 is the top of its deck. Along the edges of
every square runs a channel with a power line in it: they are what wakes in the fight.
    floor_0..4   the great dock's deck: bare, holed, a loading bay, half of the way in, its number
    pad          a quarter of a landing pad (its middle is at one corner)
    cabins, market, tanks   the rooms round it, their walls cut open
    bulk_0..1    the dock's own wall, 200 long, whole and broken
    rock_0..1, ledge, crust, spike   the asteroid: its top, its edge over the dock, its edge over
                 nothing, and the sharpened beams outlaws set in it
    pillar, lintel, flank, burrow, spill   the cave: a side of its mouth, half of what is over that,
                 a side of the hill it is in, its floor, the rubble before it. The far halves are these turned round.
    breach       a hole the fight makes; duct a line with power in it
"""
import math
import sys

import numpy as np
from scipy.ndimage import gaussian_filter

import giant_squatter as S
import voxlib as V

M = V.M
R = 100
DECK, DECK2, DECK3, SEAM, DARK, STEEL = "ds_deck", "ds_deck2", "ds_deck3", "ds_seam", "ds_dark", "ds_steel"
WALL, WALL2, WALL3, TOP = "ds_wall", "ds_wall2", "ds_wall3", "ds_top"
CREAM, CREAM2, RUST, RUST2, LINE, WHITE = "ds_cream", "ds_cream2", "ds_rust", "ds_rust2", "ds_line", "ds_white"
ROCK, ROCK2, ROCK3, ROCK4, ROCK5 = "ds_rock", "ds_rock2", "ds_rock3", "ds_rock4", "ds_rock5"
NEON, NEON2 = "ds_neon", "ds_neon2"
HILL = 104                                               # how high the hill over the cave is
RIM = 16                                                 # ... and the rock anywhere else, at a square's edge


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
    a, b, h = (int(q * k) for q in (r.integers(9, 16), r.integers(6, 8), r.integers(8, 13)))
    c = ("ds_red", "ds_blue", CREAM2, "ds_teal", LINE)[int(r.integers(5))]
    m.box((x - a, y - b, 0), (x + a, y + b, h), c)
    m.box((x - a, y - b, h - 1), (x + a, y + b, h), STEEL)
    m.box((x - a + 1, y - b + 1, h - 1), (x + a - 1, y + b - 1, h), c)
    for q in range(-a + 3, a, 6):
        m.box((x + q, y - b, 0), (x + q + 1, y + b, h + 1), STEEL)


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
        m.tint(skin_ & (np.abs(m.X + 74) < 3), NEON2)
        m.tint((m.Z >= -1) & (m.Z < 0) & (np.abs(m.X + 74) < 2) & (np.mod(m.Y, 25) < 14) & (m.noise(60, 341)[..., :1] > 0.45), NEON)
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
    for _ in range((2, 1, 7, 0, 2)[k]):                     # what was being loaded stands together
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
    m.tint(skin & (np.abs(d - 172) < 5), "ds_red")
    m.tint((m.Z >= -1) & (m.Z < 0) & (np.abs(d - 172) < 1.6) & (np.mod(np.arctan2(R - m.Y, R - m.X) * 16 / math.pi * 2, 1) < 0.6), NEON2)
    a = np.arctan2(R - m.Y, R - m.X)
    m.tint(skin & (np.abs(d - 156) < 6) & (np.mod(a * 14 / math.pi * 2, 1) < 0.5), LINE)
    m.tint(skin & (np.abs(d - 74) < 2.5), "ds_red")
    m.tint(skin & (np.abs(m.X - m.Y) < 5) & (d > 86) & (d < 138), LINE)
    for v in np.linspace(0.13, math.pi / 2 - 0.13, 4):   # lamps in its rim, dead
        x, y = R - 184 * math.cos(v), R - 184 * math.sin(v)
        if x > -92 and y > -92:
            m.egg((x, y, 1), (4, 4, 3), STEEL)
            m.egg((x, y, 3), (2.4, 2.4, 2.4), NEON if v < 0.6 else NEON2)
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
            m.box((sx * 60 - 12, sy * 31 - 1, 21), (sx * 60 + 12, sy * 31 + 2, 24), NEON if lit else NEON2)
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
        m.tint(q, "ds_win" if (i * 7 + k * 3) % 10 == 2 else NEON if (i * 7 + k * 3) % 10 == 6 else "ds_glass")
    strip = (np.abs(y + 8) < 1) & (np.abs(z - 9) < 1.4) & (np.mod(x, 20) < 12)
    m.tint((m.noise(5, 373) > 0.45) & (n > 0.62), RUST)
    m.put(strip, NEON2)
    m.tint(strip & (m.noise(50, 374)[..., :1] > 0.42), NEON)
    return m


def strata(m, n, f, on=None):
    """An asteroid's rock: flat tones in bands, darker down in it, worn pale on its edges."""
    on = m.is_(ROCK) if on is None else on & m.is_(ROCK)
    band = np.mod(np.floor((m.Z + 90 + 14 * (n - 0.5)) / 7.0) * 5, 11)
    m.tint(on & (band > 6), ROCK2)
    m.tint(on & (f > 0.66), ROCK4)
    m.tint(on & (n + 0.3 * (f - 0.5) > 0.60), ROCK3)
    m.tint(on & (n + 0.3 * (f - 0.5) > 0.71), ROCK5)


def steps(h, by=5.0):
    """Terraces: a height in flat steps."""
    q = h / by
    return by * (np.floor(q) + np.clip((q - np.floor(q) - 0.8) * 5, 0, 1))


def tiled(seed, blur):
    """Noise for a square of 200 that runs on into the next one, 0..1."""
    q = gaussian_filter(np.random.default_rng(seed).random((2 * R, 2 * R)), blur, mode="wrap")
    return ((q - q.min()) / (q.max() - q.min()))[:, :, None]


def slabs(seed, count=46):
    """Broken rock: slabs that lean every way, with cracks between, over soft hills. Runs on like tiled()."""
    r = np.random.default_rng(seed)
    p, lean, up = r.uniform(-R, R, (count, 2)), r.uniform(-0.34, 0.34, (count, 2)), r.uniform(-5, 7, count)
    x = np.arange(-R, R) + 0.5
    wob = (tiled(seed + 50, 5)[:, :, 0] - 0.5) * 16
    X, Y = np.meshgrid(x, x, indexing="ij")
    near = np.full((3, 2 * R, 2 * R), 1e9)                                                   # nearest, second, height of the nearest
    for (px, py), l, u in zip(p, lean, up):
        dx = (X + wob - px + R) % (2 * R) - R
        dy = (Y + wob.T - py + R) % (2 * R) - R
        d = np.hypot(dx, dy)
        first = d < near[0]
        near[1] = np.where(first, near[0], np.minimum(near[1], d))
        near[2] = np.where(first, u + dx * l[0] + dy * l[1], near[2])
        near[0] = np.where(first, d, near[0])
    crack = np.clip((near[1] - near[0]) / 5.0, 0, 1)
    return (6 + 24 * tiled(seed, 24)[:, :, 0] + near[2] * crack - 5 * (1 - crack) + 3 * (tiled(seed + 51, 2)[:, :, 0] - 0.5))[:, :, None]


def rock(k):
    """The top of it: leaning slabs and boulders. Every one fits on to every other, unturned."""
    m = S.Part((-R, -R, -5), (R, R, 44))
    n, f = m.noise(30, 420 + 9 * k, 2), m.noise(5, 421)
    side = np.maximum(np.abs(m.X), np.abs(m.Y))
    mid = np.clip((R - side) / 30.0, 0, 1)
    a, b = slabs(422), slabs(432 + k)
    h = np.clip(a + (b - a) * mid, 4, 40)
    m.put(m.Z < h, ROCK)
    strata(m, n, f)
    r = np.random.default_rng(424 + k)
    for _ in range(40):                                  # boulders
        x, y, w = r.uniform(-88, 88), r.uniform(-88, 88), r.uniform(3, 9)
        z = float(h[int(x) + R, int(y) + R, 0])
        m.egg((x, y, z), (w, w * r.uniform(0.6, 1), w * 0.8), (ROCK, ROCK2, ROCK3)[int(r.integers(3))], 2.6, "empty")
    for _ in range(1 + k):                               # boxes the outlaws bolted to it
        x, y = r.integers(-70, 70, 2)
        z = int(h[x + R, y + R, 0])
        m.box((x - 9, y - 7, 0), (x + 9, y + 7, min(43, z + 4)), WALL2)
        m.box((x - 7, y - 5, 0), (x + 7, y + 5, min(43, z + 5)), RUST)
        m.box((x - 2, y - 7, z), (x + 2, y - 6, min(43, z + 4)), NEON)
    return m


def ledge():
    """Its edge over the dock, 200 long: blasted rock with iron stays and a red strip. The dock is to -y."""
    m = S.Part((-R, -22, -2), (R, 14, 30))
    n, f = m.noise(20, 430, 2), m.noise(5, 431)
    e = np.abs(m.X) / R
    face = -8 - 12 * (m.noise(17, 432, 2) - 0.45) - 0.35 * np.clip(16 - m.Z, 0, 20) * (1 - e ** 6)
    top = RIM + 9 * (m.noise(12, 433, 2)[..., :1] - 0.4) * (1 - e ** 4)
    m.put((m.Y > steps(face, 3.0)) & (m.Z < top), ROCK)
    strata(m, n, f)
    for x in range(-80, 100, 40):
        m.box((x - 3, -21, 0), (x + 3, -6, 24), WALL2)
        m.box((x - 3, -21, 22), (x + 3, 8, 25), STEEL)
    dash = (np.abs(m.Y + 20) < 1.5) & (np.abs(m.Z - 10) < 1.5)
    m.put(dash, NEON2)
    m.tint(dash & (np.mod(m.X, 20) < 12) & (m.noise(50, 434)[..., :1] > 0.42), NEON)
    return m


def crust():
    """Its edge over nothing, 200 long: cliffs that go down into the dark. Out is -y."""
    m = S.Part((-R, -62, -54), (R, 12, 25))
    n, f = m.noise(24, 440, 2), m.noise(5, 441)
    out = 18 + 58 * (m.noise(40, 442, 2)[..., 40:41] - 0.30) + 14 * (m.noise(11, 443, 2) - 0.5)
    out = out * np.clip(1.15 - np.abs(m.Z + 8) / 54.0, 0, 1) ** 0.6 + np.clip(m.Z + 54, 0, 14) - 14
    top = RIM + 8 * (m.noise(14, 444, 2)[..., :1] - 0.5) - np.clip(-m.Y - 14, 0, 60) * 0.5
    m.put((m.Y > -steps(out, 4.0)) & (m.Z < top), ROCK)
    strata(m, n, f)
    return m


def spike():
    """A sharpened beam set in the rock, along +x."""
    m = S.Part((-10, -9, -9), (118, 9, 9))
    w = np.where(m.X > 84, np.clip((116 - m.X) / 32.0, 0, 1) * 6.5, 6.5)
    m.put((np.abs(m.Y) < w) & (np.abs(m.Z) < w), WALL2)
    m.cut((np.abs(m.Y) < 2.4) & (m.Z > 4) & (m.X < 84))
    m.put((np.mod(m.X + 10, 24) < 4) & (np.maximum(np.abs(m.Y), np.abs(m.Z)) < 8.4) & (m.X < 84), WALL3)
    m.tint(m.X > 88, STEEL)
    m.tint(m.noise(12, 450, 2) > 0.60, RUST)
    m.tint((m.X > 88) & (m.X < 91), NEON)
    return m


MOUTH = 196                                              # half as wide as the cave's mouth is, and how high
ARCH = 88


def cave_edge(gx, z):
    """How far inside the mouth a place is: under 1 is open."""
    return (np.abs(gx / MOUTH) ** 3.2 + np.abs(np.clip(z, 0, None) / ARCH) ** 3.2) ** (1 / 3.2)


def arch(cx, half):
    """A piece of the mouth, its middle cx from the cave's. The same from in front and from behind."""
    m = S.Part((-half, -56, 0), (half, 56, HILL + 14))
    gx = m.X + cx
    at = lambda sc, seed, octs, y=None: S._field(m.ax[0] + cx, m.ax[1] if y is None else y, m.ax[2], float(sc), seed, octs)  # noqa: E731  (one rock over all the pieces)
    n, f = at(26, 460, 2), at(5, 461, 1)
    big, small = at(30, 462, 2, np.abs(m.ax[1])), at(8, 463, 2, np.abs(m.ax[1]))            # both faces alike
    seam = np.clip((280 + gx) / 16.0, 0, 1)                                                  # flat where the hill's side begins
    face = 38 + steps((44 * (big - 0.45) + 9 * (small - 0.5)) * seam + 0.12 * (HILL - m.Z), 4.0)
    top = HILL + (26 * (at(20, 464, 2)[..., :1] - 0.5) + 6 * np.cos(gx / 90.0)) * seam
    q = cave_edge(gx, m.Z) + 0.05 * (small - 0.5)
    m.put((np.abs(m.Y) < face) & (m.Z < top) & (q > 1.0), ROCK)
    strata(m, n, f)
    m.tint(m.is_(ROCK, ROCK2, ROCK3, ROCK5) & (q < 1.10) & (np.abs(m.Y) < 34), ROCK4)
    # what is left of the door it broke out: a frame of iron, bent, and its lamps
    rim = (q > 0.965) & (q < 1.045) & (np.abs(np.abs(m.Y) - 40) < 7)
    m.put(rim & (at(26, 465, 2)[..., :1] < 0.62), WALL)
    m.tint(m.is_(WALL) & (np.mod(np.arctan2(m.Z, gx) * 24, 1) < 0.18), WALL3)
    m.tint(m.is_(WALL) & (at(9, 466, 2) > 0.58), RUST)
    strip = (q > 0.985) & (q < 1.02) & (np.abs(np.abs(m.Y) - 46.6) < 1.2)
    m.put(strip & (np.mod(np.arctan2(m.Z, gx) * 30, 1) < 0.55), NEON2)
    m.tint(m.is_(NEON2) & (np.sin(np.floor(np.arctan2(m.Z, gx) * 30) * 7.3) > -0.1), NEON)
    r = np.random.default_rng(467 + int(cx))
    for k in range(8):                                                                      # plates of it, still hanging on
        v = r.uniform(0.05, math.pi - 0.05)
        c, d = math.cos(v), math.sin(v)
        w = 1.0 / (abs(c) ** 3.2 + abs(d) ** 3.2) ** (1 / 3.2)
        x, z = -c * w * MOUTH - cx, d * w * ARCH
        if abs(x) > half - 12:
            continue
        for sd in (-1, 1):
            a = np.array((x, sd * 42.0, z))
            m.rod(a, a + (c * r.uniform(8, 26), sd * r.uniform(2, 11), -d * r.uniform(8, 24)), 5.0, (WALL, RUST, WALL2)[k % 3], 1.4)
    return m


def flank():
    """The side of the hill, 100 along it: HILL high at +x, down to the rest of the rock at -x."""
    m = S.Part((-70, -50, 0), (70, 50, HILL + 8))
    n, f = m.noise(26, 470, 2), m.noise(5, 471)
    seam = np.clip((50 - np.abs(m.Y)) / 14.0, 0, 1)
    u = np.clip((m.X + 62) / 118.0 + 0.24 * (m.noise(26, 472, 2)[..., :1] - 0.5) * seam, 0, 1)
    h = steps(RIM + (HILL - RIM) * u ** 0.75 + 9 * (m.noise(9, 473, 2)[..., :1] - 0.5) * seam, 8.0)
    m.put(m.Z < h, ROCK)
    strata(m, n, f)
    return m


def spill():
    """What it broke out of the hill: a tongue of rubble on the deck, thinning out to -y."""
    m = S.Part((-R, -R, 0), (R, R, 26))
    n, f = m.noise(20, 490, 2), m.noise(5, 491)
    k = np.clip((m.Y + 96) / 150.0, 0, 1) * np.clip((97 - np.abs(m.X)) / 44.0, 0, 1) ** 0.6
    h = steps(17 * k - 15 * (n[..., :1] - 0.32) * (1.1 - k) - 1.5, 2.5)
    m.put(m.Z < h, ROCK)
    r = np.random.default_rng(492)
    for _ in range(150):
        x, y, w = r.uniform(-94, 94), r.uniform(-94, 94), r.uniform(2, 8)
        if r.random() < 0.25 + k[int(x) + R, int(y) + R, 0]:
            z = max(0.0, float(h[int(x) + R, int(y) + R, 0]))
            m.egg((x, y, z + w * 0.3), (w, w * r.uniform(0.6, 1), w * 0.8), (ROCK, ROCK2, ROCK3)[int(r.integers(3))], 2.6, "empty")
    strata(m, n, f)
    for _ in range(9):
        x, y, a = r.uniform(-80, 80), r.uniform(-60, 80), r.uniform(0, 6.3)
        m.rod((x, y, 6), (x + 22 * math.cos(a), y + 22 * math.sin(a), 6 + r.uniform(0, 14)), 2.6, (STEEL, "ds_bone", RUST)[int(r.integers(3))], 1.0)
    return m


def stone():
    """A piece of the hill in the air."""
    m = S.Part((-15, -15, -13), (15, 15, 13))
    n, f = m.noise(6, 495, 2), m.noise(3, 496)
    r = np.sqrt((m.X / 13) ** 2 + (m.Y / 11) ** 2 + (m.Z / 9) ** 2)
    m.put(r < 0.72 + 0.55 * (n - 0.35), ROCK)
    strata(m, n, f)
    return m


def burrow():
    """The floor of its cave: rock worn into furrows by a dragged ship, and what it has eaten."""
    m = S.Part((-R, -R, -5), (R, R, 16))
    n, f = m.noise(28, 480, 2), m.noise(5, 481)
    h = steps(1 + 9 * (n[..., :1] - 0.45) - 3.0 * (np.abs(np.sin(m.X * 0.055 + 2 * n[..., :1])) < 0.25), 2.0)
    m.put(m.Z < h, ROCK)
    m.tint(m.Z < 20, ROCK2)
    m.tint((n > 0.55) | (f > 0.6), ROCK4)
    r = np.random.default_rng(482)
    for _ in range(26):
        x, y, a, w = r.uniform(-90, 90), r.uniform(-90, 90), r.uniform(0, 6.3), r.uniform(5, 15)
        c = ("ds_bone", STEEL, WALL2, RUST)[int(r.integers(4))]
        m.rod((x, y, 4), (x + w * math.cos(a), y + w * math.sin(a), 5 + r.uniform(0, 6)), 2.0, c, 1.0)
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


PARTS = {"floor_%d" % k: (lambda k=k: floor(k)) for k in range(5)}
PARTS.update({"pad": pad, "cabins": cabins, "market": market, "tanks": tanks, "bulk_0": lambda: bulk(0), "bulk_1": lambda: bulk(1), "rock_0": lambda: rock(0), "rock_1": lambda: rock(1), "spill": spill, "stone": stone, "ledge": ledge, "crust": crust, "spike": spike,
              "pillar": lambda: arch(-210, 70), "lintel": lambda: arch(-70, 70), "flank": flank, "burrow": burrow, "breach": breach, "duct": duct})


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
        m.book = "dead_base"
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
