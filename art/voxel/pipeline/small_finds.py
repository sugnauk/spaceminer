"""Galaxy at Large: SMALL FINDS that move on a step every time you come back.
Little scenes off to the side of a street or a deck: nobody mentions them and
they do nothing. art/small_finds.gd says which place has which, and stands them.

vx_sf_KIND_STAGE, stages 0 to 3 (cat and pot come in three kinds: _a, _b, _c).

| Kind | From | To |
|---|---|---|
| pot | a pot of earth | a small tree in flower |
| nest | twigs on an old lamp | the young ones learning to fly |
| mend | a heap of robot parts | the robot, sweeping |
| boat | a keel on trestles | a model yacht under sail |
| cat | an empty box | a cat with kittens |
| shrooms | a crack in the paving | a ring of them, with a tiny door |
| books | an empty shelf | a full one, with a lamp and a cushion |
| knit | a bare post | a post in a jumper and a hat |
| bowl | a bowl of water | fish, a castle, a snail |
| paint | a blank canvas | a finished picture |
| tea | a camp stove | a tea corner with lanterns |
| bike | a wreck of a bicycle | painted, with flowers in its basket |
| dog | a bowl and a blanket | a dog that has decided to stay |
| mouse | a hole in a skirting | a front door, a letterbox, a garden |
| egg | a resin egg | its broodling, with a toy |
| fort | two boxes | a cardboard spaceship |
"""
import math
import random
import sys

import numpy as np

import voxlib as V
from wonder_kit import TAU, bloom, grid, limb, tuft


def _m(sx=36, sy=26, sz=40):
    m = V.Model(sx, sy, sz)
    m.book = "ads"
    return m


def _disc(m, x, y, z0, z1, r, mat, hollow=0.0):
    X, Y, Z = grid(m)
    q = np.hypot(X - x, Y - y)
    m.fill((q < r) & (q >= hollow) & (Z >= z0) & (Z < z1), mat)


def _eyes(m, x, y, z, gap=1.0, c="ad_black"):
    for s in (-1, 1):
        m.box(x + s * gap - 0.5, y - 0.6, z, x + s * gap + 0.5, y + 0.4, z + 1, c)


def pot(s, k):
    leaf, flower = ((("ad_pine", "ad_green", "ad_lime"), "ad_pink"), (("ad_pine", "ad_teal", "ad_green"), "ad_yellow"), (("ad_plum", "ad_violet", "ad_lilac"), "ad_ice"))[k]
    m = _m(36, 32, 54)
    X, Y, Z = grid(m)
    q = np.hypot(X, Y)
    m.fill((q < 6 + Z * 0.25) & (Z < 9), ("ad_rust", "ad_blue", "ad_silver")[k])
    m.fill((q < 9.2) & (Z >= 8) & (Z < 10), ("ad_brown", "ad_sky", "ad_grey")[k])
    m.fill((q < 7) & (Z >= 9) & (Z < 10), "ad_bark")
    rnd = random.Random(k)
    if s == 0:
        limb(m, (3, -2, 9), (3, -2, 17), 0.7, 0.7, "ad_brown")                  # a label on a stick
        m.box(0, -3, 15, 6, -2, 19, "ad_cream")
    if s == 1:
        limb(m, (0, 0, 9), (0.5, 0, 17), 0.9, 0.7, leaf[1])
        for a in (0.4, 2.6, 4.4):
            limb(m, (0, 0, 14), (5 * math.cos(a), 5 * math.sin(a), 18), 1.0, 1.4, leaf[2])
    if s >= 2:
        h = 24 if s == 2 else 32
        limb(m, (0, 0, 9), (1, 0, h), 1.6, 1.1, "ad_brown")
        n = 7 if s == 2 else 14
        R = 6 if s == 2 else 11
        for i in range(n):
            a = i * 2.4
            r = R * math.sqrt((i + 0.5) / n)
            m.ellipsoid((r * math.cos(a), r * math.sin(a) * 0.8, h + 3 + (R - r) * 0.6), (4.4, 4.0, 3.6), leaf[i % 3])
        if s == 3:
            for i in range(26):
                a, r = rnd.uniform(0, TAU), 13 * math.sqrt(rnd.random())
                m.ellipsoid((r * math.cos(a), r * math.sin(a) * 0.8 - 1, h + 6 + (11 - r) * 0.55), (1.4, 1.4, 1.4), flower)
            for i in range(6):
                x, y = rnd.randint(-14, 13), rnd.randint(-13, -8)
                m.box(x, y, 0, x + 1, y + 1, 1, flower)
    return m


def nest(s, k):
    m = _m(32, 24, 46)
    _disc(m, 0, 2, 0, 2, 5, "ad_coal")
    limb(m, (0, 2, 0), (0, 2, 27), 1.5, 1.3, "ad_grey")                             # an old lamp nobody lights
    m.box(-5, -3, 26, 5, 7, 28, "ad_coal")
    X, Y, Z = grid(m)
    q = np.hypot(X, Y - 2)
    n = 3 + 2 * min(s, 1)
    m.fill((q < 7.5) & (q > 3.5) & (Z >= 28) & (Z < 28 + n), "ad_brown")
    m.fill((q < 7.5) & (Z >= 28) & (Z < 29), "ad_bark")
    rnd = random.Random(2)
    for _ in range(12):
        a = rnd.uniform(0, TAU)
        limb(m, (6 * math.cos(a), 2 + 6 * math.sin(a), 28 + n - 1), (8.5 * math.cos(a + 0.6), 2 + 8.5 * math.sin(a + 0.6), 28 + rnd.uniform(0, n + 1)), 0.6, 0.6, "ad_sand")
    if s == 1:
        for x, y in ((-2, 1), (2, 1), (0, 4)):
            m.ellipsoid((x, y, 31), (1.8, 1.8, 2.2), "ad_ice")
    if s >= 2:                                                                      # the parent keeps an eye on you
        x = -9 if s == 3 else 5
        z = 29 if s == 3 else 33
        if s == 3:
            limb(m, (-3, 2, 27), (-13, 2, 28), 0.9, 0.8, "ad_grey")
        m.ellipsoid((x, 2, z + 2), (3.2, 2.4, 2.4), "ad_blue")
        m.ellipsoid((x - 2, 1.4, z + 5), (2.1, 2, 2), "ad_sky")
        m.box(x - 5, 1, z + 4, x - 3.6, 2, z + 5, "ad_orange")
        _eyes(m, x - 2, -0.2, z + 5, 0.9)
    if s == 2:
        for x in (-3, 0.4):
            m.ellipsoid((x, 1, 33), (1.6, 1.6, 1.8), "ad_cream")
            m.box(x - 0.6, -1.2, 33, x + 0.6, 0, 35, "ad_coral")
    if s == 3:
        for x, y, z in ((8, -4, 0), (-6, -7, 0), (3, 2, 32)):
            m.ellipsoid((x, y, z + 2), (2.4, 1.9, 1.9), "ad_sky")
            m.ellipsoid((x - 1.4, y, z + 4), (1.5, 1.5, 1.5), "ad_cream")
            m.box(x - 3.6, y - 0.5, z + 3.4, x - 2.6, y + 0.5, z + 4.4, "ad_orange")
    return m


def _bot(m, x, y, z=0, arms=0):
    """The little robot everybody walked past: a bucket of a body, one big eye."""
    for s in (-1, 1):
        m.box(x + s * 2.6 - 1.4, y - 2, z, x + s * 2.6 + 1.4, y + 2, z + 4, "ad_coal")
    m.box(x - 5, y - 3.6, z + 4, x + 5, y + 3.6, z + 13, "ad_yellow")
    m.box(x - 5, y - 3.6, z + 7, x + 5, y + 3.6, z + 8, "ad_cream")
    m.box(x - 3.6, y - 3, z + 14, x + 3.6, y + 3, z + 20, "ad_silver")
    m.box(x - 2, y - 3.8, z + 15.4, x + 2, y - 3, z + 18.6, "ad_night")
    m.box(x - 1, y - 4.4, z + 16, x + 1, y - 3.6, z + 18, "ad_cyan")
    if arms:
        limb(m, (x - 6, y, z + 11), (x - 8, y - 4, z + 7), 1.2, 1.2, "ad_grey")
        limb(m, (x + 6, y, z + 11), (x + 8, y - 4, z + 8), 1.2, 1.2, "ad_grey")


def mend(s, k):
    m = _m(38, 28, 34)
    if s < 3:
        m.box(-15, -9, 0, 15, 8, 1, "ad_teal")                                      # a mat to work on
        m.box(-15, -9, 0, 15, -8, 1, "ad_cream")
    if s == 0:
        m.box(-9, -2, 1, 1, 5, 9, "ad_grey")
        m.box(-9, -2, 4, 1, 5, 5, "ad_rust")
        m.box(4, 0, 1, 11, 6, 7, "ad_silver")
        m.box(6, -0.8, 2.4, 9, 0, 5.4, "ad_night")
        limb(m, (-12, -5, 2), (-4, -6, 2), 1.2, 1.2, "ad_grey")
        limb(m, (3, -5, 2), (10, -4, 2), 1.2, 1.2, "ad_coal")
    elif s == 1:
        m.box(-5, -2, 1, 5, 5, 10, "ad_yellow")
        m.box(-5, -2, 4, 5, 5, 5, "ad_cream")
        m.box(-2, -2.8, 6, 2, -2, 9, "ad_night")
        m.box(8, 0, 1, 14, 6, 7, "ad_silver")
        m.box(9.6, -0.8, 2.4, 12.4, 0, 5.4, "ad_night")
        m.box(-13, -4, 1, -8, 0, 5, "ad_red")
        limb(m, (-12, -7, 1.6), (-6, -7, 1.6), 0.8, 0.8, "ad_silver")
    elif s == 2:
        _bot(m, 0, 2, 1)
        limb(m, (6, 1, 12), (8, -2, 6), 1.2, 1.2, "ad_grey")
        m.box(-13, -4, 1, -8, 0, 5, "ad_red")
        m.box(-12, -2.4, 5, -9, -1.6, 6.4, "ad_silver")
    else:
        _bot(m, -2, 2, 0, 1)
        X, Y, Z = grid(m)
        q = np.hypot(X + 2, Y - 2)
        m.fill((q < 7) & (Z >= 20) & (Z < 21), "ad_sand")                           # a straw hat, a broom
        m.fill((q < 4) & (Z >= 21) & (Z < 24), "ad_sand")
        m.fill((q < 4.2) & (Z >= 21) & (Z < 22), "ad_red")
        limb(m, (6, -2, 18), (10, -6, 3), 0.8, 0.8, "ad_brown")
        m.box(7, -9, 0, 14, -4, 3, "ad_sand")
    return m


def boat(s, k):
    m = _m(44, 22, 48)
    for x in (-10, 10):                                                             # trestles
        for a in (-1, 1):
            limb(m, (x, a * 6, 0), (x, a * 1.5, 8), 1.0, 1.0, "ad_brown")
        m.box(x - 1.5, -5, 7, x + 1.5, 5, 9, "ad_sand")
    X, Y, Z = grid(m)
    hw = 5.5 * np.clip(1 - (np.abs(X + 1) / 19.0) ** 2.6, 0, 1)
    rise = 9 + (X / 19.0) ** 2 * 3
    m.fill((np.abs(Y) < 0.8) & (np.abs(X) < 18) & (Z >= 9) & (Z < rise + 1.6), "ad_brown")
    if s >= 1:
        rib = (np.abs(Y) < hw * np.clip((Z - 8) / 5.0, 0.2, 1) ** 0.5) & (Z >= 10) & (Z < rise + 7) & (np.abs(X) < 18)
        inner = np.abs(Y) < hw * np.clip((Z - 8) / 5.0, 0.2, 1) ** 0.5 - 1.3
        if s == 1:
            m.fill(rib & ~inner & (np.floor(X) % 4 < 1.4), "ad_sand")
            m.fill((np.abs(np.abs(Y) - hw) < 0.9) & (Z >= rise + 5.6) & (Z < rise + 7) & (np.abs(X) < 17.6), "ad_sand")
        else:
            m.fill(rib, ("ad_sand", "ad_blue")[s == 3])
            m.fill(rib & (Z > rise + 5), "ad_cream")
            m.fill(rib & inner & (Z > rise + 5.6), "ad_brown")
    if s >= 2:
        limb(m, (1, 0, 14), (1, 0, 45), 0.8, 0.6, "ad_brown")
    if s == 3:
        m.fill((np.abs(Y - 0.8 * np.sin((Z - 18) * 0.12)) < 0.8) & (Z > 19) & (Z < 43) & (X < 0.4) & (X > -15 * (43 - Z) / 24.0), "ad_cream")
        m.fill((np.abs(Y - 0.8 * np.sin((Z - 18) * 0.12)) < 0.8) & (Z > 19) & (Z < 39) & (X > 2) & (X < 2 + 13 * (39 - Z) / 20.0), "ad_red")
        m.box(-3, -0.4, 43, 1, 0.4, 46, "ad_yellow")
    return m


def _cat(m, x, y, z, c, c2, k=1.0, curl=False):
    if curl:
        m.ellipsoid((x, y, z + 2.4 * k), (5 * k, 3.8 * k, 2.6 * k), c)
        m.ellipsoid((x - 3.4 * k, y - 1.8 * k, z + 3.4 * k), (2.3 * k, 2.1 * k, 2 * k), c)
        for s in (-1, 1):
            m.ellipsoid((x - 3.4 * k + s * 1.3 * k, y - 1.6 * k, z + 5.4 * k), (0.8 * k, 0.7, 1.0 * k), c2)
        limb(m, (x + 4 * k, y - 1.5, z + 1), (x - 1, y - 3.6 * k, z + 1), 1.0 * k, 0.9 * k, c2)
        return
    m.ellipsoid((x, y, z + 3 * k), (2.6 * k, 2.8 * k, 3.4 * k), c)                   # sat up, looking at you
    m.ellipsoid((x, y - 1.4 * k, z + 7.6 * k), (2.7 * k, 2.2 * k, 2.2 * k), c)
    for s in (-1, 1):
        limb(m, (x + s * 1.7 * k, y - 1.2 * k, z + 9 * k), (x + s * 2.0 * k, y - 1.2 * k, z + 11 * k), 1.0 * k, 0.5, c2)
        m.box(x + s * 1.1 * k - 0.5, y - 3.8 * k, z + 7.4 * k, x + s * 1.1 * k + 0.5, y - 2.8 * k, z + 8.4 * k, "ad_lime")
    m.ellipsoid((x, y - 2.4 * k, z + 3 * k), (1.4 * k, 0.9 * k, 2.4 * k), "ad_cream")
    limb(m, (x + 2 * k, y + 1, z + 1), (x + 5.6 * k, y - 1, z + 1.4), 0.9 * k, 0.8, c2)


def cat(s, k):
    c, c2 = (("ad_orange", "ad_rust"), ("ad_coal", "ad_black"), ("ad_silver", "ad_grey"))[k]
    m = _m(40, 28, 24)
    bx = -6 if s == 3 else 0
    for r in (((bx - 9, -5, 0), (bx + 9, -4, 7)), ((bx - 9, 6, 0), (bx + 9, 7, 9)), ((bx - 9, -5, 0), (bx - 8, 7, 8)), ((bx + 8, -5, 0), (bx + 9, 7, 8)), ((bx - 9, -5, 0), (bx + 9, 7, 1))):
        m.box(*r[0], *r[1], "ad_sand")
    m.box(bx - 9, 7, 8, bx + 9, 10, 9, "ad_brown")
    m.box(bx - 2, -5.6, 2, bx + 3, -4.6, 5, "ad_red")
    if s >= 1:
        m.box(bx - 8, -4, 1, bx + 8, 6, 3, "ad_teal" if s > 1 else "ad_brown")
    if s in (1, 2):
        _cat(m, bx - (2 if s == 2 else 0), 1, 3, c, c2, 1.15, curl=True)
    if s == 2:
        for i, x in enumerate((3.4, 6)):
            m.ellipsoid((x, -1.5 + i * 3, 4.4), (2.0, 1.8, 1.6), (c, "ad_cream")[i])
    if s == 3:
        _cat(m, bx, 2, 3, c, c2, 1.1)
        _cat(m, 9, -4, 0, "ad_cream", c, 0.72)
        _cat(m, 15, 3, 0, c, c2, 0.72)
        m.ellipsoid((4, -10, 1.6), (1.8, 1.8, 1.8), "ad_pink")
    return m


def _shroom(m, x, y, h, r, cap):
    limb(m, (x, y, 0), (x, y, h), 0.9, 0.8, "ad_cream")
    X, Y, Z = grid(m)
    d = ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - h) / (r * 0.75)) ** 2
    m.fill((d < 1) & (Z >= h - 0.5), cap)
    m.box(x - r * 0.4, y - r * 0.6, h + r * 0.4, x - r * 0.4 + 1, y - r * 0.6 + 1, h + r * 0.75, "ad_white")


def shrooms(s, k):
    m = _m(38, 30, 20)
    rnd = random.Random(6)
    x = -12.0
    y = 2.0
    while x < 12:                                                                   # the crack they come out of
        x2, y2 = x + 2, max(-6.0, min(6.0, y + rnd.uniform(-2, 2)))
        limb(m, (x, y, 0), (x2, y2, 0), 0.9, 0.9, "ad_black" if s == 0 else "ad_pine")
        x, y = x2, y2
    if s >= 1:
        tuft(m, rnd, -6, 1, 0, 4, 3)
        tuft(m, rnd, 5, 2, 0, 3, 3)
    if s == 1:
        for p in ((-2, 0, 4, 2.4), (2, 1, 6, 3), (0, -3, 3, 2)):
            _shroom(m, *p, "ad_coral")
    if s >= 2:
        n = 9
        for i in range(n):
            a = i * TAU / n + 0.3
            if s == 3 and 4.2 < a < 5.2:
                continue
            _shroom(m, 14 * math.cos(a), 10 * math.sin(a), 4 + (i * 5) % 4, 2.4 + (i * 3) % 3 * 0.5, ("ad_coral", "ad_red", "ad_orange")[i % 3])
    if s == 3:
        _shroom(m, 0, 2, 9, 7.4, "ad_red")
        X, Y, Z = grid(m)
        m.fill((np.hypot(X, Y - 2) < 4) & (Z < 9), "ad_cream")
        m.fill((np.abs(X) < 1.6) & (Y < -1) & (Y > -3) & (Z < 5), "ad_teal")
        m.box(2.2, -2.4, 4.6, 3.4, -1, 6, "ad_yellow")
        for i in range(4):
            m.box(-1, -5 - i * 2, 0, 1, -4 - i * 2, 1, "ad_silver")
    return m


def books(s, k):
    m = _m(38, 26, 36)
    m.box(-11, 2, 0, 11, 9, 24, "ad_brown")
    m.box(-9.6, 1, 2, 9.6, 7, 11, "ad_bark")
    m.box(-9.6, 1, 13, 9.6, 7, 22, "ad_bark")
    m.box(-12, 1, 23, 12, 10, 25, "ad_sand")
    cols = ("ad_red", "ad_teal", "ad_yellow", "ad_blue", "ad_cream", "ad_violet", "ad_green", "ad_orange")
    rnd = random.Random(3)
    for z0, n in ((2, (0, 3, 9, 9)[s]), (13, (1, 6, 9, 9)[s])):
        for i in range(n):
            h = rnd.randint(5, 8)
            m.box(-9 + i * 2, 1.4, z0, -7.2 + i * 2, 6, z0 + h, cols[(i * 3 + z0) % 8])
    if s >= 2:
        m.box(4, 2, 25, 10, 7, 27, "ad_teal")
        m.box(4.6, 2.4, 27, 9.4, 7, 28.6, "ad_coral")
    if s == 3:
        limb(m, (-6, 5, 25), (-6, 5, 31), 0.7, 0.7, "corv_gold2")
        m.ellipsoid((-6, 4, 32), (3, 3, 2.4), "ad_yellow")
        m.ellipsoid((-4, -7, 2), (6.6, 4.6, 2.4), "ad_maroon")                      # somewhere to sit
        m.ellipsoid((-4, -7, 3.4), (4.6, 3, 1.4), "ad_red")
        m.box(5, -8, 0, 11, -3, 1, "ad_blue")
        m.box(5.6, -7.6, 1, 10.4, -3.4, 2, "ad_cream")
    return m


def knit(s, k):
    m = _m(26, 24, 50)
    X, Y, Z = grid(m)
    q = np.hypot(X, Y)
    m.fill((q < 6) & (Z < 3), "ad_coal")
    m.fill((q < 2.6) & (Z < 36), "ad_grey")
    m.fill((q < 4) & (Z >= 34) & (Z < 37), "ad_coal")
    top = (0, 12, 34, 34)[s]
    bot = (0, 5, 4, 4)[s]
    cols = ("ad_red", "ad_cream", "ad_teal", "ad_yellow", "ad_coral", "ad_blue")
    if s:
        for z in range(bot, top):
            c = cols[(z // 3) % 6]
            m.fill((q < 4.0) & (Z >= z) & (Z < z + 1), c)
            m.fill((q < 4.0) & (q > 3) & (Z >= z) & (Z < z + 1) & ((np.floor(X) + z) % 3 == 0), "ad_cream" if (z // 3) % 6 != 1 else "ad_red")
    if s in (1, 2):
        m.ellipsoid((7, -5, 2.6), (2.8, 2.8, 2.6), "ad_coral")                      # the wool, left for next time
        limb(m, (5, -4, 2), (2.6, -2, top), 0.5, 0.5, "ad_coral")
        limb(m, (6, -7, 1), (9, -3, 6), 0.5, 0.5, "ad_silver")
    if s == 3:
        for a in (-1, 1):
            limb(m, (a * 4, 0, 27), (a * 8, -2, 17), 2.0, 1.8, "ad_teal")
            m.ellipsoid((a * 8.2, -2.2, 15.4), (1.9, 1.9, 1.7), "ad_red")
        m.ellipsoid((0, 0, 38), (5.4, 5.4, 4.6), "ad_red")
        m.fill((q < 6) & (Z >= 35) & (Z < 38), "ad_cream")
        m.ellipsoid((0, 0, 44), (2.6, 2.6, 2.4), "ad_cream")
        _eyes(m, 0, -4.6, 31, 1.8)
    return m


def bowl(s, k):
    m = _m(28, 24, 32)
    m.box(-9, -6, 0, 9, 7, 2, "ad_brown")
    m.box(-8, -5, 2, 8, 6, 9, "ad_sand")
    m.box(-10, -7, 9, 10, 8, 11, "ad_brown")
    X, Y, Z = grid(m)
    r = np.sqrt(X ** 2 + (Y * 1.1) ** 2 + ((Z - 19) * 1.05) ** 2)
    m.fill((r < 9) & (Z >= 11) & (Z < 25), "ad_sky")
    m.fill((r < 9.2) & (r > 7) & (Z >= 24) & (Z < 26), "ad_ice")
    m.fill((r < 9) & (Z >= 11) & (Z < 14), "ad_cream" if s else "ad_sand")
    m.fill((r < 9) & (r > 8) & (X < -4) & (Z > 19) & (Z < 23), "ad_white")
    fish = ((), ((0, 18, "ad_orange"),), ((-3, 20, "ad_orange"), (3, 17, "ad_coral")), ((-3, 21, "ad_orange"), (4, 19, "ad_coral"), (-1, 16, "ad_yellow")))[s]
    for x, z, c in fish:
        y = -math.sqrt(max(0.0, 81 - x * x - ((z - 19) * 1.05) ** 2)) / 1.1
        m.ellipsoid((x, y, z), (2.4, 1.0, 1.4), c)
        limb(m, (x + 2, y, z), (x + 3.6, y + 0.4, z + 1), 0.7, 0.9, c)
    if s >= 2:
        for x in (-6, 6):
            limb(m, (x, -5, 13), (x * 0.9, -5.4, 21), 0.8, 0.6, "ad_green")
    if s == 3:
        m.box(1, -7.6, 13, 6, -5, 16, "ad_silver")
        for x in (1, 4):
            m.box(x, -7.6, 16, x + 2, -5, 18, "ad_silver")
        m.ellipsoid((-8, -6.4, 12.4), (1.8, 1.5, 1.6), "ad_violet")                 # a snail, on the outside
        m.box(-10.6, -7, 11, -7, -6, 12, "ad_skin")
    return m


def paint(s, k):
    m = _m(36, 28, 40)
    for x in (-7, 7):
        limb(m, (x, -3, 0), (x * 0.3, 2, 36), 0.9, 0.8, "ad_brown")
    limb(m, (0, 9, 0), (0, 2, 34), 0.9, 0.8, "ad_brown")
    m.box(-11, -2.4, 11, 11, 1, 13, "ad_brown")
    m.box(-12, -1.4, 13, 12, 0.6, 31, "ad_cream")
    X, Y, Z = grid(m)
    f = (np.abs(X) < 11) & (Y < -0.4) & (Y > -2) & (Z >= 14) & (Z < 30)
    hill = 18 + 2.4 * np.sin(X * 0.35)
    if s == 1:
        m.fill(f & (np.abs(Z - hill) < 0.6), "ad_grey")
        m.fill(f & (np.abs(np.hypot(X - 4, Z - 24) - 3) < 0.6), "ad_grey")
    if s >= 2:
        sky = f & ((X < 2) | (s == 3))
        for z0, z1, c in ((14, 19, "ad_plum"), (19, 22, "ad_coral"), (22, 25, "ad_orange"), (25, 28, "ad_pink"), (28, 30, "ad_violet")):
            m.fill(sky & (Z >= z0) & (Z < z1), c)
        m.fill(sky & (np.hypot(X - 4, Z - 23) < 3.2), "ad_yellow")
        m.fill(sky & (Z < hill), "ad_navy")
        if s == 2:
            m.fill(f & (X >= 2) & (np.abs(Z - hill) < 0.6), "ad_grey")
    if s == 3:
        m.fill((np.abs(X) < 12.6) & (np.abs(Y + 0.6) < 1.4) & (Z >= 12.4) & (Z < 31.6) & ~((np.abs(X) < 11) & (Z >= 14) & (Z < 30)), "corv_gold2")
        m.box(-3, -2.6, 17, -2, -1.6, 20, "ad_black")                               # somebody in it, looking at the sun
    for i, c in enumerate(("ad_red", "ad_yellow", "ad_blue")[:max(1, s)]):
        _disc(m, 11 + (i % 2) * 3, -8 + i * 2, 0, 4, 1.8, "ad_silver")
        _disc(m, 11 + (i % 2) * 3, -8 + i * 2, 4, 5, 1.4, c)
    if s:
        m.box(-14, -10, 0, -5, -4, 6, "ad_brown")
        m.box(-14, -10, 6, -5, -4, 7, "ad_red")
    return m


def tea(s, k):
    m = _m(42, 32, 42)
    X, Y, Z = grid(m)
    if s >= 1:
        q = np.hypot(X / 1.2, Y)
        m.fill((q < 13) & (Z < 1), "ad_maroon")
        m.fill((q < 13) & (q > 11.4) & (Z < 1), "ad_yellow")
        _disc(m, 0, 0, 1, 6, 2, "ad_brown")
        m.fill((np.hypot(X / 1.2, Y) < 6.4) & (Z >= 6) & (Z < 8), "ad_sand")
    z = 8 if s else 0
    _disc(m, 0, 1, z, z + 2, 2.6, "ad_coal")
    m.fill((np.hypot(X, Y - 1) < 2) & (Z >= z + 2) & (Z < z + 3), "ad_orange")
    m.ellipsoid((0, 1, z + 6), (3.4, 3.2, 3), "ad_teal")
    limb(m, (3, 1, z + 5), (6.4, 1, z + 8), 0.9, 0.6, "ad_teal")
    m.box(-0.8, 0.2, z + 9, 0.8, 1.8, z + 10, "ad_yellow")
    if s == 0:
        m.box(-9, -4, 0, -5, 0, 3, "ad_brown")
    if s >= 2:
        for a in (0.2, 2.9, 4.7):
            x, y = 6 * math.cos(a), 4.4 * math.sin(a)
            _disc(m, x, y, 8, 10, 1.4, "ad_white")
        for x, c in ((-14, "ad_blue"), (14, "ad_coral")):
            m.ellipsoid((x, -2, 2), (4.4, 4, 2.2), c)
    if s == 3:
        for x in (-17, 17):
            limb(m, (x, 11, 0), (x, 11, 36), 0.9, 0.8, "ad_brown")
        for i in range(12):
            u0, u1 = i / 12.0, (i + 1) / 12.0
            limb(m, (-17 + 34 * u0, 11, 36 - 8 * math.sin(u0 * math.pi)), (-17 + 34 * u1, 11, 36 - 8 * math.sin(u1 * math.pi)), 0.5, 0.5, "ad_coal")
        for u, c in ((0.2, "ad_yellow"), (0.5, "ad_coral"), (0.8, "ad_yellow")):
            m.ellipsoid((-17 + 34 * u, 10.4, 32 - 8 * math.sin(u * math.pi)), (2.6, 2.4, 3), c)
        m.ellipsoid((0, 12, 2), (4.4, 3, 2.2), "ad_green")
    return m


def bike(s, k):
    m = _m(42, 20, 30)
    X, Y, Z = grid(m)
    c = ("ad_rust", "ad_rust", "ad_teal", "ad_teal")[s]
    lean = 3 if s == 0 else 0
    for i, x in enumerate((-10, 10)):
        if s == 0 and i == 1:
            q = np.hypot(X - 13, Y + 4)
            m.fill((np.abs(q - 5.4) < 1.0) & (Z < 1.6), "ad_coal")                  # the front wheel, on the ground
            continue
        q = np.hypot(X - x, Z - 6)
        m.fill((np.abs(q - 5.4) < 0.9) & (np.abs(Y) < 1), "ad_coal")
        m.fill((q < 5) & (np.abs(np.sin(np.arctan2(Z - 6, X - x) * 4)) * q < 0.7) & (np.abs(Y) < 0.6), "ad_silver" if s else "ad_rust")
    B, H, S, P, R = (-10, 0, 6), (8, 0, 17), (-5, 0, 17), (-1, 0, 6), (10, 0, 6 - lean)
    for a, b in ((B, P), (P, S), (S, B), (S, H), (P, H), (H, R)):
        limb(m, a, b, 1.0, 1.0, c)
    limb(m, H, (7, 0, 22), 0.9, 0.9, c)
    limb(m, (7, -4, 22), (7, 4, 22), 0.9, 0.9, "ad_coal")
    limb(m, S, (-5.4, 0, 19.6), 0.8, 0.8, "ad_silver")
    m.ellipsoid((-6, 0, 21), (3.4, 2.0, 1.3), "ad_brown")
    if s >= 2:
        m.box(9, -4, 16, 15, 4, 21, "ad_sand")
        m.box(10, -3, 18, 14, 3, 21, "ad_bark")
        m.box(-14, -2, 13, -8, 2, 14, "ad_silver")
    if s == 3:
        rnd = random.Random(9)
        for i in range(9):
            x, y = 9.6 + (i % 3) * 2.2, -3 + (i // 3) * 2.8
            bloom(m, x, y, 20, 22 + rnd.randint(0, 3), ("ad_pink", "ad_yellow", "ad_white")[i % 3])
        m.ellipsoid((7, -4.4, 24), (1.3, 1.3, 1.3), "ad_yellow")
    return m


def _dog(m, x, y, z, lie):
    c, c2 = "ad_sand", "ad_brown"
    if lie:
        m.ellipsoid((x, y, z + 3), (7, 3.6, 3), c)
        m.ellipsoid((x - 7.6, y - 1, z + 4.4), (3, 2.8, 2.6), c)
        m.ellipsoid((x - 10.4, y - 1.6, z + 3.6), (1.9, 1.7, 1.4), "ad_cream")
        m.box(x - 12.6, y - 2.2, z + 3.6, x - 11.6, y - 1.2, z + 4.8, "ad_black")
        for s in (-1, 1):
            m.ellipsoid((x - 6.6, y - 1 + s * 2.8, z + 4.4), (1.6, 0.9, 2.2), c2)
        limb(m, (x + 6, y, z + 2), (x + 10, y - 2, z + 1), 1.2, 0.9, c2)
        limb(m, (x - 5, y - 3, z + 1), (x - 9, y - 4, z + 1), 1.2, 1.1, c)
        return
    m.ellipsoid((x, y + 1, z + 5), (4, 3.8, 5), c)                                   # sat, facing you
    m.ellipsoid((x, y - 1, z + 11), (3.6, 3.2, 3.2), c)
    m.ellipsoid((x, y - 3.8, z + 10), (1.9, 1.8, 1.5), "ad_cream")
    m.box(x - 0.7, y - 6, z + 10.4, x + 0.7, y - 5, z + 11.6, "ad_black")
    _eyes(m, x, y - 4, z + 12, 1.7)
    for s in (-1, 1):
        m.ellipsoid((x + s * 3.6, y - 0.6, z + 11), (1.1, 1.7, 2.8), c2)
        limb(m, (x + s * 2, y - 2, z + 5), (x + s * 2.2, y - 3.4, z), 1.3, 1.3, c)
    limb(m, (x + 3, y + 3, z + 1), (x + 8, y + 2, z + 5), 1.2, 0.9, c2)


def dog(s, k):
    m = _m(44, 28, 22)
    m.box(-9, -4, 0, 14, 9, 1, "ad_blue")
    for i in range(4):
        m.box(-9 + i * 6, -4, 0, -7 + i * 6, 9, 1.4, "ad_cream")
    X, Y, Z = grid(m)
    q = np.hypot(X + 15, Y + 7)
    m.fill((q < 4.4) & (Z < 3), "ad_red")
    m.fill((q < 3.2) & (Z >= 1), 0)
    m.fill((q < 3.2) & (Z >= 1) & (Z < 2), "ad_sky" if s < 2 else "ad_brown")
    if s == 1:                                                                      # only a nose and eyes, under a crate
        m.box(-6, -2, 1, 12, 9, 13, "ad_brown")
        m.box(-5, -2.6, 2, 11, 4, 11, "ad_black")
        for z in (4, 9):
            m.box(-6, -2.8, z + 3.4, 12, -2, z + 4.2, "ad_sand")
        _eyes(m, 3, -2, 5.4, 1.8, "ad_yellow")
        m.box(2.2, -3, 3.4, 3.8, -2, 4.6, "ad_grey")
    if s == 2:
        _dog(m, 4, 2, 1, True)
    if s == 3:
        _dog(m, 3, 3, 1, False)
        m.box(0, -1.6, 9.0, 6, 1, 10, "ad_red")
        m.box(2.2, -2.4, 7.6, 3.8, -1.6, 9, "ad_yellow")
        m.ellipsoid((-6, -8, 2), (2.2, 2.2, 2.2), "ad_lime")
        m.box(10, -8, 0, 17, -6, 1.6, "ad_cream")
    return m


def mouse(s, k):
    m = _m(34, 22, 22)
    X, Y, Z = grid(m)
    m.box(-15, 3, 0, 15, 8, 13, "ad_grey")                                          # a low vent housing with a hole in it
    m.box(-16, 2, 12, 16, 9, 14, "ad_silver")
    for x in range(-13, 14, 4):
        m.box(x, 2.4, 9, x + 2, 3.4, 11, "ad_coal")
    hole = (np.hypot(X, np.maximum(Z - 4, 0)) < 3.2) & (Y < 5) & (Z < 8)
    m.fill(hole & (Y >= 3), 0)
    m.fill(hole & (Y >= 4), "ad_black")
    if s >= 1:
        m.fill((np.abs(np.hypot(X, np.maximum(Z - 4, 0)) - 3.6) < 0.8) & (Y < 3.4) & (Y > 1.6) & (Z < 9), "ad_cream")
        m.fill((np.hypot(X, np.maximum(Z - 4, 0)) < 3) & (Y >= 2.6) & (Y < 3.6), "ad_red")
        m.box(1.2, 1.6, 3, 2.2, 2.6, 4, "ad_yellow")
    if s >= 2:
        m.box(6, 1, 0, 7, 2, 5, "ad_brown")
        m.box(5, 0, 5, 9, 2.6, 8, "ad_blue")
        m.box(-6.4, 1.4, 6, -5, 2.8, 8, "ad_yellow")
        for i in range(3):
            m.box(-1.4, -1 - i * 3, 0, 1.4, 0.8 - i * 3, 1, "ad_silver")
    if s == 3:
        rnd = random.Random(5)
        for x in range(-14, 15, 2):
            if abs(x) > 3:
                m.box(x, -9, 0, x + 1, -8, 3, "ad_white")
        m.box(-14, -9, 1.4, -3, -8, 2.2, "ad_white")
        m.box(4, -9, 1.4, 15, -8, 2.2, "ad_white")
        for x, y, c in ((-11, -4, "ad_pink"), (-8, -2, "ad_yellow"), (-12, -1, "ad_coral"), (10, -4, "ad_yellow"), (12, -1, "ad_pink"), (9, -1, "ad_sky")):
            tuft(m, rnd, x, y, 0, 3, 2.4)
            bloom(m, x, y, 0, 3, c)
        m.ellipsoid((3.6, -3, 1.8), (1.6, 2.0, 1.6), "ad_silver")                   # and who lives there
        m.ellipsoid((3.6, -4.8, 2.6), (1.2, 1.2, 1.1), "ad_silver")
        for e in (-1, 1):
            m.box(3.6 + e * 1.2 - 0.5, -4.4, 3.4, 3.6 + e * 1.2 + 0.5, -3.6, 4.6, "ad_pink")
    return m


def egg(s, k):
    m = _m(32, 28, 26)
    m.book = "nest"
    X, Y, Z = grid(m)
    r = np.hypot(X / 13.0, Y / 10.0)
    a = np.arctan2(Y, X)
    m.fill((r + 0.06 * np.sin(a * 7) < 1) & (Z < 3 - 1.5 * (r < 0.6)), "vn_shell2")
    m.fill((r + 0.06 * np.sin(a * 7) < 1) & (r > 0.7) & (Z < 3) & (np.sin(a * 11) > 0.6), "vn_resin")
    if s < 2:
        e = np.sqrt((X / 6.4) ** 2 + (Y / 6.0) ** 2 + ((Z - 9) / 8.4) ** 2)
        m.fill(e < 1, "vn_egg" if s else "vn_egg2")
        m.fill((e < 1) & (e > 0.8) & (np.sin(X * 1.1 + Z * 0.7) > 0.86), "vn_vein2")
    if s == 1:
        for i in range(6):                                                          # it has started
            limb(m, (-5 + i * 2, -5.6 + abs(i - 2.5) * 0.5, 11 + (i % 2) * 2), (-3 + i * 2, -5.6 + abs(i - 1.5) * 0.5, 11 + ((i + 1) % 2) * 2), 0.8, 0.8, "vn_acid")
    if s >= 2:
        x0 = -5 if s == 3 else 0
        for b in range(7):
            t = b * TAU / 7
            if s == 2 or b < 4:
                limb(m, (x0 + 5.4 * math.cos(t), 2 + 4.6 * math.sin(t), 2), (x0 + 6 * math.cos(t), 2 + 5 * math.sin(t), 6 + (b % 2) * 2), 1.5, 0.6, "vn_egg")
        x, y, z = (0, 0, 3) if s == 2 else (5, -4, 0)
        m.ellipsoid((x, y + 2, z + 3), (4, 4.4, 3.2), "vn_flesh3")
        m.ellipsoid((x, y - 2, z + 6), (3.4, 3, 2.8), "vn_ridge")
        for e in (-1, 1):
            m.ellipsoid((x + e * 1.7, y - 4.4, z + 6.8), (1.1, 0.9, 1.1), "vn_yolk")
            limb(m, (x + e * 3, y, z + 2), (x + e * 6, y - 2, 0), 1.0, 0.7, "vn_flesh")
            limb(m, (x + e * 1.6, y - 1, z + 8), (x + e * 3, y + 1, z + 12), 0.8, 0.6, "vn_flesh")
        if s == 3:
            m.ellipsoid((-5, -8, 2.4), (2.4, 2.4, 2.4), "vn_vat")
            m.box(-7.4, -10.6, 2, -2.6, -5.4, 3, "vn_bone")
    return m


def fort(s, k):
    m = _m(42, 28, 40)

    def crate(x0, y0, z0, x1, y1, z1, c="ad_sand"):
        m.box(x0, y0, z0, x1, y1, z1, c)
        m.box(x0, y0 - 0.4, (z0 + z1) / 2 - 0.6, x1, y0 + 1, (z0 + z1) / 2 + 0.6, "ad_brown")
    if s == 0:
        crate(-9, -3, 0, 2, 6, 9)
        crate(4, -5, 0, 12, 2, 6)
    if s >= 1:
        crate(-12, -3, 0, 8, 8, 14)
        m.box(-5, -4, 0, 2, 3, 10, "ad_black")
        m.box(-12, 7, 14, 8, 9, 15, "ad_brown")
    if s == 1:
        crate(10, -5, 0, 17, 2, 6)
    if s >= 2:
        crate(-9, -1, 14, 5, 7, 23)
        X, Y, Z = grid(m)
        m.fill((np.hypot(X + 2, Z - 18.5) < 3) & (Y < 0) & (Y > -2.4), "ad_sky")
        m.fill((np.abs(np.hypot(X + 2, Z - 18.5) - 3.4) < 0.7) & (Y < 0) & (Y > -2.4), "ad_red")
        for a, x in ((-1, -12), (1, 8)):
            for i in range(9):
                m.box(min(x, x + a * (9 - i) * 0.8), 1, i, max(x, x + a * (9 - i) * 0.8), 3, i + 1, "ad_red" if s == 3 else "ad_sand")
    if s == 3:
        for i in range(8):
            w = 6 * (1 - i / 8.0)
            m.box(-2 - w, 3 - w * 0.6, 23 + i, -2 + w, 3 + w * 0.6, 24 + i, "ad_red" if i % 4 < 3 else "ad_cream")
        limb(m, (-2, 3, 31), (-2, 3, 37), 0.6, 0.6, "ad_silver")
        m.box(-2, 2.6, 34, 3, 3.4, 37, "ad_yellow")
        m.box(-11, -3.8, 11, -6, -2.8, 13, "ad_blue")
        m.box(4, -3.8, 11, 7, -2.8, 13, "ad_yellow")
        m.box(-3.4, -4.6, 0, 0.4, -3.4, 3, "ad_teal")                               # a pair of boots, going in
    return m


KINDS = (pot, nest, mend, boat, cat, shrooms, books, knit, bowl, paint, tea, bike, dog, mouse, egg, fort)
MODELS = {}
for _f in KINDS:
    for _s in range(4):
        for _k in range(3 if _f in (pot, cat) else 1):
            MODELS["vx_sf_%s%s_%d" % (_f.__name__, "_" + "abc"[_k] if _f in (pot, cat) else "", _s)] = lambda f=_f, s=_s, k=_k: f(s, k)


def main():
    fast = "--fast" in sys.argv
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in [n for n in MODELS if not want or any(n.startswith("vx_sf_" + a) for a in want)]:
        m = MODELS[n]()
        m.extra["true_shade"] = True
        m.g[:, :, -1] = 0
        m.export(n, blend=not fast, preview=not fast)
        print(n)


if __name__ == "__main__":
    main()
