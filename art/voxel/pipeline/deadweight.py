"""Deadweight, the Clans' mine prison (stations/mine_prison.gd and what follows
it): vx_dw_*. Timber, rope, rusted iron and hand-dug rock; nothing poured, no
paint but chalk. Written in world voxels on the finer grid (finer.py); a floor
tile is 16 x 16.

    python3 art/voxel/pipeline/deadweight.py [name ...]     then import in Godot

head, head_up, wheel(_f1,_f2), cage     the headframe over the shaft (its lower and upper half), its wheel, the cage
plank(_v2.._v4), rock(_v2.._v5) floors: laid boards, trodden rock
top(_v2,_v3), face(_v2.._v4)   rock left standing: its top, and a tunnel's wall
water                          flood water, a tile
rail_ew, rail_ns, rail_<c>     cart track, a tile each; corners ne nw se sw
switch_dn, switch_up           points across to the next track, 6 x 4 tiles
set3, set4, prop               a timber frame across a 3 or 4 tile tunnel, a lone prop with a lamp
cart, cart_full, tub(_front)   an empty ore cart, a full one, one to ride in
fall, boards, gate             a roof fall, a boarded-up mouth, a cell's barred gate
sluice, sluice_shut            a flood door across a gallery, up and down
scale, tally                   the weighbridge, the wall where debts are chalked up
keg, powder                    a blasting charge, the powder store
bunk, table, stove             where they sleep, eat and get warm
book, book_burned              the debt book on its stand, and what you leave of it
low, trestle, leg, lantern     a beam at head height, the bridge outside, a hung lamp
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3

Model = V.Model
TAU = math.tau
WOOD = ("wood_warm2", "wood_warm", "ter_dirt2")


def rod(m, a, b, r, mat):
    m.bar(a, b, r, mat)


def grain(m, seed, dark="ter_dirt2", frac=0.3):
    """Weathering: streaks of a darker tone along the boards."""
    n = noise3(m.g.shape, 3.0, seed)
    w = np.isin(m.g, [V.M["wood_warm2"], V.M["wood_warm"]])
    m.g[w & (n > 1 - frac)] = V.M[dark]
    o = np.isin(m.g, [V.M["opt_iron"], V.M["opt_iron2"]])
    m.g[o & (n > 0.78)] = V.M["rusty"]


def bolt(m, x, y, z):
    m.dot(x, y, z, "opt_iron", 0.7)


# ------------------------------------------------------------- the headframe


def head(up=False):
    m = Model(96, 44, 92)
    for s in (-1, 1):
        for y in (-13, 13):
            m.bar((s * 42, y * 1.3, 0), (s * 17, y * 0.6, 80), 2.5, "wood_warm2", 2.0)
            m.block(s * 42 - 5, y * 1.3 - 4, 0, s * 42 + 5, y * 1.3 + 4, 4, "rock3", 1)
            m.box(s * 42 - 3, y * 1.3 - 3, 4, s * 42 + 3, y * 1.3 + 3, 7, "opt_iron2")
            m.bar((s * 17, y * 0.6, 0), (s * 17, y * 0.6, 80), 1.7, "wood_warm2")
        for k in range(5):
            t, u = k / 5.0, (k + 1) / 5.0
            x0, x1 = s * (42 - 25 * t), s * (42 - 25 * u)
            y0, y1 = 16.9 - 9.1 * t, 16.9 - 9.1 * u
            m.bar((x0, -y0, 80 * t), (x1, y1, 80 * u), 0.8, "opt_iron")
            m.bar((x1, -y1, 80 * u), (x1, y1, 80 * u), 1.1, "wood_warm")
            m.bar((x1, -y1, 80 * u), (s * 17, -7.8, 80 * u), 1.0, "wood_warm")
            bolt(m, x1, -y1 - 1.6, 80 * u)
    for y in (-8, 8):
        m.box(-22, y - 2, 77, 22, y + 2, 81, "wood_warm2")
        m.box(-22, y - 2.5, 78, -19, y + 2.5, 82, "opt_iron")
        m.box(19, y - 2.5, 78, 22, y + 2.5, 82, "opt_iron")
        m.bar((-14, y, 81), (0, y, 90), 1.3, "opt_iron")
        m.bar((14, y, 81), (0, y, 90), 1.3, "opt_iron")
    for x in (-19, 19):
        m.bar((x, -11, 77), (x, -11, 70), 0.5, "opt_iron2")
        m.ellipsoid((x, -11, 67), (2.2, 2.2, 3), "lamp_amber")
        m.box(x - 2, -13, 70, x + 2, -9, 71, "opt_iron2")
    grain(m, 3)
    m.soft = False
    cut = 80                                                       # a sheet holds only so many layers
    if up:
        m.g, m.sx, m.sz = m.g[32:-32, :, cut:], m.sx - 64, m.sz - cut
    else:
        m.g, m.sz = m.g[:, :, :cut], cut
    return m


def _wheel(f):
    m = Model(34, 6, 34)
    X, Y, Z = m._grid()
    r, a = np.hypot(X, Z - 17), np.arctan2(Z - 17, X) + f * TAU / 18
    m.fill((r < 16) & (r > 13) & (np.abs(Y) < 2), "rusty")
    m.fill((r < 16) & (r > 14.8) & (np.abs(Y) < 0.8), "ter_sand")
    m.fill((r < 13.2) & (np.abs(np.sin(a * 3)) * r < 1.1) & (np.abs(Y) < 0.9), "opt_iron")
    m.fill((r < 3.4) & (np.abs(Y) < 2.8), "opt_iron2")
    m.fill((r < 1.4) & (np.abs(Y) < 3), "brass")
    m.soft = False
    return m


def cage():
    m = Model(44, 34, 46)
    for x in np.arange(-19, 19, 4):
        m.box(x, -13, 0, x + 3.5, 13, 2, "wood_warm2")
    m.box(-20, -14, 0, 20, -13, 2.5, "opt_iron")
    m.box(-20, 13, 0, 20, 14, 2.5, "opt_iron")
    for x in (-19, 19):
        for y in (-13, 13):
            m.box(x - 1, y - 1, 0, x + 1, y + 1, 40, "opt_iron2")
        for z in (8, 16, 24):
            m.bar((x, -13, z), (x, 13, z), 0.55, "rusty")
        for y in range(-9, 13, 4):
            m.bar((x, y, 2), (x, y, 24), 0.45, "rusty")
    for z in (38, 40):
        m.box(-20, -14, z - 1, 20, -12, z, "rusty")
        m.box(-20, 12, z - 1, 20, 14, z, "rusty")
        for x in (-20, 18):
            m.box(x, -14, z - 1, x + 2, 14, z, "rusty")
    for x in range(-16, 18, 4):
        m.bar((x, 13, 2), (x, 13, 24), 0.45, "rusty")
    for s in (-1, 1):
        m.bar((s * 19, 0, 39), (0, 0, 45), 0.9, "opt_iron")
    m.ellipsoid((0, 11, 33), (1.8, 1.8, 2.4), "lamp_amber")
    grain(m, 4)
    return m


# -------------------------------------------------------------------- floors


def plank(v):
    m = Model(16, 16, 3)
    rnd = random.Random(20 + v)
    for i in range(4):
        y = -8 + i * 4
        mat = WOOD[rnd.choice([0, 0, 0, 1, 2])]
        m.box(-8, y, 0, 8, y + 3.6, 2, mat)
        m.box(-8, y + 3.6, 0, 8, y + 4, 1.2, "ter_soil")
        if rnd.random() < 0.6:
            x = rnd.randint(-6, 6)
            m.box(x, y, 0, x + 0.5, y + 3.6, 2, "ter_soil")
            for k in (-1.5, 2):
                m.box(x + k, y + 1.5, 1.5, x + k + 0.6, y + 2.1, 2, "opt_iron")
    if v == 2:
        m.block(-5, -3, 0, 4, 4, 2.4, "opt_iron2", 0.6)
        for q in ((-4, -2), (3, -2), (-4, 3), (3, 3)):
            m.dot(q[0], q[1], 2.3, "rusty", 0.6)
    if v == 3:
        m.box(-3, -4, 0.6, 2.5, -0.4, 2, "ter_soil")
    grain(m, 40 + v, frac=0.24)
    m.soft = False
    return m


def rock(v):
    """The floor of a tunnel: trodden dust over rock, paler than what is not dug."""
    m = Model(16, 16, 4)
    n = noise3(m.g.shape, 5.0, 60 + v)[:, :, 0:1]
    n2 = noise3(m.g.shape, 1.6, 80 + v)[:, :, 0:1]
    X, Y, Z = m._grid()
    edge = np.clip(np.minimum(8 - np.abs(X), 8 - np.abs(Y)) / 3.0, 0, 1)
    h = 1.6 + 0.9 * (n - 0.5) * edge
    m.fill(Z < h, "ter_dirt")
    m.fill((Z < h) & (n2 < 0.36), "ter_dirt2")
    m.fill((Z < h) & (n2 > 0.88), "rock1")
    m.fill((Z < h) & (n2 < 0.1), "ter_soil")
    if v in (1, 3):
        rnd = random.Random(v)
        for _ in range(4):
            r = rnd.uniform(0.7, 1.7)
            m.ellipsoid((rnd.uniform(-6, 6), rnd.uniform(-6, 6), 1.8), (r, r * 0.8, r * 0.8), rnd.choice(["rock2", "rock1", "rock4"]))
    m.soft = False
    return m


def top(v):
    """Rock nobody has dug: the dark all round the tunnels."""
    m = Model(16, 16, 4)
    n = noise3(m.g.shape, 4.0, 160 + v)[:, :, 0:1]
    Z = m._grid()[2]
    h = 1.5 + 1.6 * n
    m.fill(Z < h, "ter_scorch")
    m.fill((Z < h) & (n > 0.6), "ter_soil")
    m.fill((Z < h) & (n > 0.78), "rock3")
    m.soft = False
    return m


def cut_face(v):
    """A tunnel wall: rough ledges of rock, pick marks, now and then a seam."""
    m = Model(16, 7, 13)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4.5, 200 + v)
    n2 = noise3(m.g.shape, 1.8, 220 + v)
    ledge = 1.6 * np.abs(((Z * 0.36 + X * 0.05 + v * 0.7 + n * 0.8) % 1.0) - 0.5)
    out = 0.6 + 2.6 * n + ledge
    m.fill(Y > 3.4 - out, "rock2")
    m.fill((Y > 3.4 - out) & (n > 0.62), "rock1")
    m.fill((Y > 3.4 - out) & (n < 0.36), "rock3")
    m.fill((Y > 3.4 - out) & (n2 > 0.8), "ter_dirt2")
    m.fill((Y > 3.4 - out) & (Z < 0.8 * n2), "ter_soil")
    if v == 1:
        m.fill((Y > 3.4 - out) & (np.abs(Z - 6 - X * 0.25 - 3 * (n - 0.5)) < 0.7), "copper")
    m.soft = False
    return m


def water():
    """Black water over the rock, a tile of it."""
    m = Model(16, 16, 2)
    m.box(-8, -8, 0, 8, 8, 0.5, "rock3")
    m.box(-8, -8, 0.5, 8, 8, 1, "liq_river")
    m.soft = False
    return m


# --------------------------------------------------------------------- track


def _track(paths, sleepers):
    m = Model(16, 16, 4)
    for a, b in sleepers:
        m.bar((*a, 0.6), (*b, 0.6), 1.25, "wood_warm2")
    X, Y, Z = m._grid()
    for d in paths:                          # distance of each column from the track's centre line
        on = np.broadcast_to(np.abs(np.abs(d) - 3.6) < 0.6, m.g.shape)
        m.fill(on & (Z < 3) & (Z >= 1), "opt_iron")
        m.fill(on & (Z >= 2.5) & (Z < 3), "steel2")
    grain(m, 5, frac=0.35)
    m.soft = False
    return m


def rail_ew():
    m = Model(16, 16, 4)
    Y = m._grid()[1]
    return _track([Y], [((x, -6), (x, 6)) for x in (-6, -2, 2, 6)])


def rail_ns():
    m = Model(16, 16, 4)
    X = m._grid()[0]
    return _track([X], [((-6, y), (6, y)) for y in (-6, -2, 2, 6)])


def rail_c(sx, sy):
    m = Model(16, 16, 4)
    X, Y, Z = m._grid()
    c = (8 * sx, 8 * sy)
    d = np.hypot(X - c[0], Y - c[1]) - 8
    sl = []
    for k in range(4):
        a = (k + 0.5) / 4 * TAU / 4
        u = (-sx * math.cos(a), -sy * math.sin(a))
        sl.append(((c[0] + u[0] * 3, c[1] + u[1] * 3), (c[0] + u[0] * 13.5, c[1] + u[1] * 13.5)))
    return _track([d], sl)


# -------------------------------------------------------------------- timber


def switch(down):
    """Points: the way from one track to the next, four tiles over six."""
    m = Model(96, 80, 4)
    X, Y, Z = m._grid()
    def mid(x):
        t = np.clip((x + 48) / 96, 0, 1)
        return (32 - 64 * (t * t * (3 - 2 * t))) * (1 if down else -1)
    slope = np.hypot(1, (mid(X + 0.5) - mid(X - 0.5)))
    for x in np.arange(-46, 48, 4.0):
        y = float(mid(np.array(x)))
        g = float(mid(np.array(x + 0.5)) - mid(np.array(x - 0.5)))
        k = 6 / math.hypot(1, g)
        m.bar((x + g * k, y - k, 0.6), (x - g * k, y + k, 0.6), 1.2, "wood_warm2")
    on = np.broadcast_to(np.abs(np.abs(Y - mid(X)) / slope - 3.6) < 0.6, m.g.shape)
    m.fill(on & (Z < 3) & (Z >= 1), "opt_iron")
    m.fill(on & (Z >= 2.5) & (Z < 3), "steel2")
    grain(m, 6, frac=0.35)
    m.soft = False
    return m


def frame(w):
    """Two props and a cap across a tunnel w tiles wide, seen from the front."""
    half = w * 8
    m = Model(half * 2 + 10, 10, 36)
    for s in (-1, 1):
        m.bar((s * (half + 1), 0, 0), (s * (half - 1), 0, 29), 2.2, "wood_warm2")
        m.bar((s * (half - 1), -0.5, 20), (s * (half - 9), -0.5, 29), 1.2, "wood_warm")
        m.box(s * (half - 1) - 2.6, -2.8, 26, s * (half - 1) + 2.6, 2.8, 27.4, "opt_iron")
    m.box(-half - 3, -2.4, 29, half + 3, 2.4, 33, "wood_warm2")
    m.box(-half - 3, -2.4, 32.5, half + 3, 2.4, 33, "wood_warm")
    m.box(3, -3, 28.6, 5, 3, 33.6, "opt_iron")
    m.bar((-half * 0.45, -2.6, 29), (-half * 0.45, -2.6, 25), 0.4, "opt_iron2")
    m.ellipsoid((-half * 0.45, -2.6, 23), (1.6, 1.6, 2.2), "lamp_amber")
    grain(m, 7 + w)
    return m


def prop():
    m = Model(14, 12, 34)
    m.bar((0, 2, 0), (0, 2, 29), 2.1, "wood_warm2")
    m.box(-6, 0, 28, 6, 4, 31, "wood_warm")
    m.bar((0, 1, 20), (0, -4, 27), 0.6, "opt_iron")
    m.bar((0, -4, 27), (0, -4, 25), 0.35, "opt_iron2")
    m.box(-1.6, -5.6, 24.6, 1.6, -2.4, 25.2, "opt_iron2")
    m.ellipsoid((0, -4, 22.6), (1.7, 1.7, 2.4), "lamp_amber")
    m.block(-3, -1, 0, 3, 5, 1.5, "rock2", 1)
    grain(m, 9)
    return m


def low():
    """A beam across the track at head height, hung with rags so you see it."""
    m = Model(12, 58, 30)
    for s in (-1, 1):
        m.bar((0, s * 25, 0), (0, s * 25, 22), 2.0, "wood_warm2")
    m.box(-2.4, -28, 19, 2.4, 28, 23.5, "wood_warm2")
    for k in range(-24, 24, 8):
        m.box(-2.6, k, 19, 2.6, k + 4, 23.6, "hazard")
        m.box(-2.6, k + 4, 19, 2.6, k + 8, 23.6, "hazard_k")
    grain(m, 11)
    return m


def boards():
    m = Model(56, 12, 32)
    rnd = random.Random(4)
    for x in (-24, 0, 24):
        m.bar((x, 1, 0), (x + rnd.uniform(-1, 1), 1, 29), 1.8, "wood_warm2")
    for i, z in enumerate((3, 9, 14.5, 20, 25)):
        dz = rnd.uniform(-2.2, 2.2)
        x0, x1 = -26 + rnd.uniform(0, 4), 26 - rnd.uniform(0, 4)
        n = 10
        for k in range(n):
            a, b = k / n, (k + 1) / n
            m.box(x0 + (x1 - x0) * a, -2.4, z + dz * a, x0 + (x1 - x0) * b, -0.6, z + dz * a + 4, WOOD[i % 2])
        bolt(m, x0 + 2, -2.6, z + 2)
        bolt(m, x1 - 2, -2.6, z + dz + 2)
    m.box(-9, -3.6, 11, 9, -2.4, 21, "ivory")                       # a skull would be a joke: a plain cross
    for k in np.arange(-3.5, 3.6, 0.5):
        m.dot(k, -3.8, 16 + k, "red2", 0.8)
        m.dot(k, -3.8, 16 - k, "red2", 0.8)
    grain(m, 13)
    return m


def fall():
    m = Model(64, 30, 32)
    rnd = random.Random(15)
    for i in range(46):
        x, y = rnd.uniform(-26, 26), rnd.uniform(-9, 11)
        top = 21 * (1 - (abs(x) / 34) ** 2) * (0.55 + 0.45 * (y + 9) / 20)
        r = rnd.uniform(3, 6.5)
        m.ellipsoid((x, y, rnd.uniform(0, max(1, top))), (r, r * rnd.uniform(0.7, 1), r * rnd.uniform(0.6, 0.95)), rnd.choice(["rock1", "rock2", "rock2", "rock3", "rock4"]))
    n = noise3(m.g.shape, 2.2, 5)
    m.g[(m.g > 0) & (n > 0.72)] = V.M["rock3"]
    m.g[(m.g > 0) & (n < 0.2)] = V.M["rock1"]
    m.bar((-24, -8, 2), (4, -11, 17), 1.9, "wood_warm2")
    m.bar((22, -10, 0), (12, -4, 24), 1.9, "wood_warm2")
    return m


def sluice(shut):
    """A flood door across a gallery: an iron plate on a screw, wound down by hand."""
    m = Model(74, 14, 44)
    for s in (-1, 1):
        m.box(s * 33 - 2.5, -3, 0, s * 33 + 2.5, 3, 34, "wood_warm2")
        m.box(s * 33 - 3, -3.6, 14, s * 33 + 3, 3.6, 16, "opt_iron")
    m.box(-36, -3, 33, 36, 3, 38, "wood_warm2")
    m.box(-4, -4, 32, 4, 4, 40, "opt_iron2")
    z0 = 0 if shut else 22
    m.box(-30.5, -1.2, z0, 30.5, 1.2, min(33, z0 + 24), "opt_iron")
    for x in range(-28, 29, 8):
        m.box(x - 0.8, -2, z0, x + 0.8, -1, min(33, z0 + 24), "rusty")
    for z in (z0 + 2, z0 + 9):
        m.box(-30.5, -2, z, 30.5, -1.2, z + 1.4, "opt_iron2")
    m.bar((0, 0, 30), (0, 0, 43), 0.8, "steel2")
    X, Y, Z = m._grid()                                             # the wheel, on the right-hand post
    r = np.hypot(X - 33, Z - 24)
    m.fill((np.abs(r - 5) < 0.9) & (np.abs(Y + 4.4) < 0.9), "red2")
    m.fill((r < 5) & ((np.abs(X - 33) < 0.6) | (np.abs(Z - 24) < 0.6)) & (np.abs(Y + 4.4) < 0.7), "red2")
    m.ellipsoid((-33, -4.4, 26), (1.6, 1.6, 2.2), "lamp_amber")
    grain(m, 37)
    return m


def gate():
    """The front of a cell: welded track for bars, chained shut."""
    m = Model(48, 6, 27)
    m.box(-24, -1.4, 23, 24, 1.4, 25.5, "wood_warm2")
    m.box(-24, -1, 0, 24, 1, 1.5, "wood_warm2")
    for x in (-23, 23, -7, 7):
        m.box(x - 1.2, -1.5, 0, x + 1.2, 1.5, 25, "wood_warm2")
    for x in (-19, -15, -11, 11, 15, 19):
        m.bar((x, 0, 1), (x, 0, 24), 0.75, "opt_iron")
    for x in (-4.5, -1.5, 1.5, 4.5):
        m.bar((x, -0.4, 1), (x, -0.4, 22), 0.75, "rusty")
    m.box(-6, -1, 11, 6, 0, 13, "rusty")
    m.box(4.5, -2.4, 10, 7.5, -0.8, 14, "opt_iron2")
    grain(m, 17)
    return m


# --------------------------------------------------------------------- carts


def tub(front=False):
    """The one you ride in; its near side by itself, to stand in front of you."""
    m = _cart(ride=True)
    m.soft = False
    if front:
        m.g[:, 14:, :] = 0
        m.g[:, :, :10] = 0
    return m


def _cart(ride=False, full=False):
    m = Model(30, 20, 20)
    X, Y, Z = m._grid()
    for x in (-7, 7):
        m.bar((x, -6, 2.6), (x, 6, 2.6), 0.8, "opt_iron2")
        for y in (-5.4, 5.4):
            m.fill((np.hypot(X - x, Z - 2.6) < 2.6) & (np.abs(Y - y) < 0.8), "opt_iron")
    m.box(-11, -4, 3.5, 11, 4, 5, "opt_iron2")
    lean = 1 + np.clip((Z - 5) / 9, 0, 1) * 0.22                    # sides lean out
    body = (np.abs(X) < 10.5 * lean) & (np.abs(Y) < 6.6 * lean) & (Z >= 5) & (Z < 14)
    hole = (np.abs(X) < 9.3 * lean) & (np.abs(Y) < 5.4 * lean) & (Z >= 6)
    m.fill(body & ~hole, "rusty")
    m.fill(body & ~hole & (Z >= 13), "opt_iron")
    for x in (-9, 0, 9):
        m.fill(body & ~hole & (np.abs(X - x * lean) < 0.9), "opt_iron2")
    m.fill(body & hole & (Z < 6.5), "ter_soil")
    if full:
        rnd = random.Random(3)
        for _ in range(26):
            x, y = rnd.uniform(-8.5, 8.5), rnd.uniform(-5, 5)
            r = rnd.uniform(1.8, 3.2)
            m.ellipsoid((x, y, 12.5 + 3 * (1 - (x / 11) ** 2 - (y / 8) ** 2)), (r, r, r * 0.8), rnd.choice(["rock2", "rock3", "rock1", "copper", "copper"]))
    if ride:
        m.bar((-11, 0, 8), (-14, 0, 17), 0.7, "opt_iron")           # the brake
        m.dot(-14, 0, 17.4, "red2", 1.1)
        m.box(11.5, -2, 9, 13.5, 2, 13, "opt_iron2")
        m.fill((np.hypot(Y, Z - 11) < 1.6) & (X > 13) & (X < 14.2), "lamp_amber")
    n = noise3(m.g.shape, 2.4, 8)
    m.g[(m.g == V.M["rusty"]) & (n > 0.66)] = V.M["rust_streak"]
    m.g[(m.g == V.M["rusty"]) & (n < 0.24)] = V.M["opt_iron"]
    return m


# ---------------------------------------------------------------- the rooms


def scale():
    """The weighbridge: a cart on the plate, a needle over it."""
    m = Model(70, 36, 54)
    X, Y, Z = m._grid()
    m.block(-34, -16, 0, 10, 16, 3, "opt_iron2", 1)
    for x in np.arange(-32, 9, 4):
        m.box(x, -14, 3, x + 3.4, 14, 4, "wood_warm2")
    for y in (-3.6, 3.6):
        m.box(-34, y - 0.6, 4, 10, y + 0.6, 5.5, "steel2")
    for y in (-10, 10):
        m.bar((22, y, 0), (22, y * 0.5, 33), 1.9, "wood_warm2")
    m.block(15, -13, 0, 30, 13, 4, "rock3", 1)
    m.box(-12, -2, 34, 32, 2, 38, "wood_warm2")                     # the beam
    m.box(-12, -2.2, 34, -8, 2.2, 38.2, "opt_iron")
    m.box(20, -3, 31, 24, 3, 39, "opt_iron")
    m.bar((-10, 0, 34), (-30, -12, 4), 0.5, "opt_iron")
    m.bar((-10, 0, 34), (6, -12, 4), 0.5, "opt_iron")
    m.bar((-10, 0, 34), (-30, 12, 4), 0.5, "opt_iron")
    m.bar((-10, 0, 34), (6, 12, 4), 0.5, "opt_iron")
    m.bar((30, 0, 34), (30, 0, 25), 0.5, "opt_iron")
    for i in range(4):                                              # iron weights
        m.fill((np.hypot(X - 30, Y) < 5 - 0.3 * i) & (Z >= 13 + i * 3) & (Z < 15.6 + i * 3), "opt_iron2" if i % 2 else "rusty")
    r = np.hypot(X - 22, Z - 45.5)
    m.fill((r < 8) & (np.abs(Y) < 1.6), "opt_iron")
    m.fill((r < 6.8) & (Y < 0) & (Y > -2.2), "ivory")
    for k in range(9):
        a = math.pi * (k / 8.0)
        m.dot(22 + 5.6 * math.cos(a), -2.2, 45.5 + 5.6 * math.sin(a), "opt_iron2", 0.6)
    m.bar((22, -2.4, 45.5), (18, -2.4, 49.5), 0.6, "red2")
    grain(m, 21)
    return m


def tally():
    """Black boards of chalk strokes: what everybody still owes."""
    m = Model(66, 8, 34)
    rnd = random.Random(8)
    m.box(-32, 0, 3, 32, 3, 33, "wood_warm2")
    for p in range(3):
        x0 = -30 + p * 20.4
        m.box(x0, -1, 5, x0 + 19, 0.5, 31, "ter_scorch")
        z = 28
        while z > 7:
            x = x0 + 1.5
            for k in range(rnd.randint(3, 9)):
                if x > x0 + 17:
                    break
                if k % 5 == 4:
                    for q in np.arange(0, 5, 0.5):
                        m.box(x - 6 + q * 1.1, -1.5, z - 2.6 + q * 0.5, x - 5.5 + q * 1.1, -1, z - 2.1 + q * 0.5, "ivory")
                else:
                    m.box(x, -1.5, z - 3, x + 0.5, -1, z, "ivory")
                x += 1.5
            z -= 4.6
    m.box(-32, -2, 2, 32, 1, 3.5, "wood_warm")
    m.soft = False
    grain(m, 23)
    return m


def keg():
    m = Model(12, 12, 14)
    for q in ((-2.6, 0), (2.6, 0), (0, 3)):
        m.cylinder((q[0], q[1], 0), 2.4, 10.0, "z", "red2")
        m.cylinder((q[0], q[1], 8.6), 2.5, 0.8, "z", "ivory")
    m.box(-5.4, -2.9, 4, 5.4, 5.8, 5.4, "ter_sand")
    m.bar((0, 0, 10), (2, -2, 13), 0.5, "ter_sand")
    m.dot(2, -2, 13, "lamp_amber", 0.8)
    return m


def powder():
    """The powder store: a strongbox of a hut with a wire front."""
    m = Model(70, 34, 40)
    m.box(-33, -14, 0, 33, 14, 2, "wood_warm2")
    m.box(-33, 11, 2, 33, 14, 32, "opt_iron2")
    for x in (-33, 30):
        m.box(x, -14, 2, x + 3, 14, 32, "opt_iron")
    m.box(-34, 4, 32, 34, 15, 34.5, "rusty")
    for x in np.arange(-30, 30, 3.0):
        if not 6 < x < 20:
            m.bar((x, -13, 2), (x, -13, 31), 0.45, "opt_iron")
    for z in (2, 12, 22, 31):
        m.bar((-31, -13, z), (31, -13, z), 0.7, "opt_iron")
    m.box(6, -14, 2, 20, -12.4, 30, "red2")
    m.box(7, -14.4, 3, 19, -14, 29, "rusty")
    m.box(16, -15.4, 14, 18.4, -14, 18, "brass")
    for i, x in enumerate((-26, -19, -12, -5, 24)):
        for z in (2, 11):
            m.cylinder((x, 5, z), 3.2, 8.0, "z", "red2" if (i + z) % 2 else "ochre2")
            m.cylinder((x, 5, z + 5), 3.3, 1.0, "z", "opt_iron2")
    m.bar((0, -10, 31), (0, -10, 28), 0.4, "opt_iron2")
    m.ellipsoid((0, -10, 26), (1.8, 1.8, 2.4), "lamp_red")
    grain(m, 25)
    return m


def bunk():
    m = Model(20, 34, 26)
    for x in (-8, 8):
        for y in (-15, 15):
            m.box(x - 1, y - 1, 0, x + 1, y + 1, 23, "wood_warm2")
    for z in (5, 17):
        m.box(-8, -15, z, 8, 15, z + 1.5, "wood_warm")
        m.block(-7, -14, z + 1.5, 7, 14, z + 3, "ter_sand", 1)
        m.block(-7, -14, z + 2, 7, 4, z + 3.6, "olive2" if z > 9 else "rust2", 1)
        m.block(-5, 8, z + 3, 5, 13, z + 4.6, "ivory", 1)
    for z in (9, 13):
        m.bar((9, -11, z), (9, -5, z), 0.5, "wood_warm")
    grain(m, 27)
    return m


def table():
    m = Model(60, 34, 16)
    for y in (-5, -0.6, 3.8):
        m.box(-27, y - 2, 9, 27, y + 2, 10.5, WOOD[int(abs(y)) % 2])
    for x in (-20, 20):
        m.bar((x, -5, 0), (x, 5, 9), 1.1, "wood_warm2")
        m.bar((x, 5, 0), (x, -5, 9), 1.1, "wood_warm2")
    for y in (-13, 13):
        m.box(-25, y - 2, 4.6, 25, y + 2, 6, "wood_warm2")
        for x in (-20, 20):
            m.box(x - 1, y - 1.4, 0, x + 1, y + 1.4, 5, "wood_warm2")
    for x, y in ((-19, -4), (-7, 4), (6, -4), (17, 3)):
        m.cylinder((x, y, 10.5), 2.0, 1.4, "z", "opt_iron")
        m.cylinder((x, y, 11.4), 1.3, 0.8, "z", "rust2")
    m.cylinder((-1, 0, 10.5), 1.3, 3.0, "z", "copper")
    m.ellipsoid((12, 0, 12), (1.2, 1.2, 1.8), "lamp_amber")
    grain(m, 29)
    return m


def stove():
    m = Model(26, 22, 44)
    m.cylinder((0, 2, 2), 8.0, 15.0, "z", "opt_iron2")
    m.cylinder((0, 2, 16), 9.0, 2.0, "z", "opt_iron")
    m.cylinder((0, 2, 6), 8.6, 1.4, "z", "rusty")
    for q in ((-6, -4), (6, -4), (-6, 8), (6, 8)):
        m.box(q[0] - 1, q[1] - 1, 0, q[0] + 1, q[1] + 1, 3, "opt_iron")
    m.box(-4.5, -7.2, 5, 4.5, -5, 12.5, "opt_iron")
    for z in (6.5, 8.5, 10.5):
        m.box(-3.5, -7.4, z, 3.5, -6.8, z + 0.6, "furnace")
    m.cylinder((3, 6, 18), 2.0, 25.0, "z", "opt_iron")
    m.cylinder((-3, 1, 18), 4.0, 5.0, "z", "copper")
    grain(m, 31)
    return m


# ------------------------------------------------------------------ outside


def trestle():
    """Two tiles of bridge, on legs that go down out of the light."""
    m = Model(32, 24, 66)
    top = 60
    for y in (-9, 9):
        m.box(-16, y - 1.6, top - 6, 16, y + 1.6, top - 2, "wood_warm2")
    for x in np.arange(-15, 16, 4):
        m.box(x - 1.3, -11, top - 2, x + 1.3, 11, top, WOOD[int(x) % 2])
    for y in (-3.6, 3.6):
        m.box(-16, y - 0.6, top, 16, y + 0.6, top + 2, "opt_iron")
        m.box(-16, y - 0.6, top + 1.5, 16, y + 0.6, top + 2, "steel2")
    for s in (-1, 1):
        m.bar((0, s * 8, top - 4), (0, s * 11, 0), 1.7, "wood_warm2")
    for z in (12, 34):
        m.bar((0, -10, z), (0, 9, z + 18), 0.9, "wood_warm")
        m.bar((0, 10, z), (0, -9, z + 18), 0.9, "wood_warm")
    m.bar((0, -9, top - 6), (14, -9, top - 24), 0.9, "wood_warm")
    grain(m, 33)
    return m


def leg():
    """More of the trestle's legs, further down."""
    m = Model(6, 28, 60)
    for s in (-1, 1):
        m.bar((0, s * 11, 0), (0, s * 11, 60), 1.7, "wood_warm2")
    for z in (4, 32):
        m.bar((0, -11, z), (0, 11, z + 22), 0.9, "wood_warm")
        m.bar((0, 11, z), (0, -11, z + 22), 0.9, "wood_warm")
    grain(m, 34)
    return m


def book(burned=False):
    """The Clans' debt book, chained to its stand, an iron brazier beside it."""
    m = Model(56, 24, 34)
    m.box(-20, -7, 0, 12, 7, 2, "wood_warm2")
    for x in (-15, 7):
        m.box(x - 1.6, -4, 2, x + 1.6, 4, 15, "wood_warm2")
    X, Y, Z = m._grid()
    lie = 15 + (Y + 8) * 0.35                                       # the desk tilts to whoever reads
    m.fill((np.abs(X + 4) < 17) & (np.abs(Y) < 8) & (Z >= lie) & (Z < lie + 1.6), "wood_warm")
    m.fill((np.abs(X + 4) < 17) & (Y < -6.6) & (Y > -8) & (Z >= lie) & (Z < lie + 3.4), "opt_iron")
    half = np.abs(X + 4)
    fat = 3.4 - 0.10 * np.abs(half - 7)
    if burned:
        fat = fat * 0.55
    m.fill((half < 14) & (np.abs(Y - 0.4) < 6.2) & (Z >= lie + 1.6) & (Z < lie + 2.4), "rust2")
    m.fill((half < 13) & (half > 0.5) & (np.abs(Y - 0.4) < 5.4) & (Z >= lie + 2.2) & (Z < lie + 1.8 + fat), "ter_scorch" if burned else "ivory")
    if not burned:
        for r in np.arange(-3.6, 5, 1.6):                           # rows of names and what they owe
            m.fill((half > 2) & (half < 11.4) & (np.abs(Y - r) < 0.35) & (Z >= lie + 1.3 + fat) & (Z < lie + 1.8 + fat) & (np.floor(X * 0.7 + r) % 4 != 0), "ter_scorch")
        m.fill((np.abs(X + 1.4) < 0.7) & (Y < 2) & (Y > -8) & (Z >= lie + 1.8 + fat) & (Z < lie + 2.6 + fat), "rust2")
    for k in range(7):                                              # its chain
        m.ellipsoid((-21 + 0.5 * k, 2, 17 - 2.3 * k), (0.9, 0.6, 1.3), "opt_iron")
    m.cylinder((20, 0, 0), 4.6, 1.2, "z", "opt_iron2")
    m.cylinder((20, 0, 1), 1.0, 10.0, "z", "opt_iron")
    m.cylinder((20, 0, 11), 5.4, 3.6, "z", "opt_iron")
    m.cylinder((20, 0, 13), 4.4, 1.4, "z", "ter_scorch")
    rnd = random.Random(12)
    for _ in range(9):                                              # coals
        m.ellipsoid((20 + rnd.uniform(-3, 3), rnd.uniform(-3, 3), 14.4), (1.1, 1.1, 0.9), rnd.choice(["furnace", "ter_scorch", "rust_streak"]))
    grain(m, 37)
    return m


def lantern():
    m = Model(6, 6, 10)
    m.box(-2, -2, 0, 2, 2, 1, "opt_iron2")
    m.box(-1.4, -1.4, 1, 1.4, 1.4, 5, "lamp_amber")
    m.box(-2, -2, 5, 2, 2, 6, "opt_iron2")
    m.bar((0, 0, 6), (0, 0, 9), 0.4, "opt_iron")
    return m


MODELS = {"head": head, "head_up": lambda: head(True), "wheel": lambda: _wheel(0), "wheel_f1": lambda: _wheel(1), "wheel_f2": lambda: _wheel(2), "cage": cage,
          "rail_ew": rail_ew, "rail_ns": rail_ns, "rail_ne": lambda: rail_c(1, 1), "rail_nw": lambda: rail_c(-1, 1), "rail_se": lambda: rail_c(1, -1), "rail_sw": lambda: rail_c(-1, -1),
          "set3": lambda: frame(3), "set4": lambda: frame(4), "prop": prop, "low": low, "boards": boards, "fall": fall, "gate": gate, "sluice": lambda: sluice(False), "sluice_shut": lambda: sluice(True),
          "cart": _cart, "cart_full": lambda: _cart(full=True), "tub": tub, "tub_front": lambda: tub(True), "leg": leg, "switch_dn": lambda: switch(True), "switch_up": lambda: switch(False), "scale": scale, "tally": tally, "keg": keg, "powder": powder,
          "bunk": bunk, "table": table, "stove": stove, "trestle": trestle, "lantern": lantern, "book": book, "book_burned": lambda: book(True), "water": water}
for i in range(4):
    MODELS["plank" + ("_v%d" % (i + 1) if i else "")] = lambda i=i: plank(i)
for i in range(4):
    MODELS["face" + ("_v%d" % (i + 1) if i else "")] = lambda i=i: cut_face(i)
for i in range(3):
    MODELS["top" + ("_v%d" % (i + 1) if i else "")] = lambda i=i: top(i)
for i in range(5):
    MODELS["rock" + ("_v%d" % (i + 1) if i else "")] = lambda i=i: rock(i)


def main():
    for n in sys.argv[1:] or MODELS:
        m = MODELS[n]()
        man = m.export("vx_dw_" + n, blend=False, preview=False)
        print(n, m.sx, m.sy, m.sz, man["w"], man["h"])


if __name__ == "__main__":
    main()
