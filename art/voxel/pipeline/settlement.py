"""A walled village on a frontier world, and what you defend it with
(godot/src/planets/field_gen.gd lays it out, settlement.gd plays it).

    vx_st_hall_<w|c|e>      the village hall, in three: a ribbed long house round a dome
    vx_st_home_<0..2>       domes, a turf-roofed cabin, a landed cargo pod
    vx_st_*_burnt           the same after the raiders were here first
    vx_st_wall_<0..3>       a piece of the village wall, 48 units long
    vx_st_post, _rubble     beside a gate; where the wall came down
    vx_st_rock_<0..2>       something to hide behind on open ground
    vx_st_cart, _turbine_<0..5>, _tank, _well, _beds, _line, _logs   the yard
    vx_st_turret_base, _head, _wreck    a gun you set down
    vx_st_barricade_<0..2>  whole, holed, nearly gone
    vx_st_flood_base, _head             the floodlight
    vx_st_bell              rung when you are ready
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
import props as P  # noqa: E402

M = V.M


def patch(m, on, mats, seed, scale=9.0, cut=(0.35, 0.68)):
    """Paint a mask in three tones by smooth noise: nothing out here is one colour."""
    n = V.noise3(m.g.shape, scale, seed)
    m.fill(on, mats[0])
    m.fill(on & (n < cut[0]), mats[1])
    m.fill(on & (n > cut[1]), mats[2])


def shell(m, x0, x1, cy, ry, rz, mats, seed, ribs=11.0, z0=0.0, rib="gunmetal2"):
    """A half round roof along x: pressed panels between ribs, some replaced."""
    X, Y, Z = m._grid()
    q = np.abs((Y - cy) / ry) ** 2.3 + np.abs((Z - z0) / rz) ** 2.3
    on = (q <= 1) & (X > x0) & (X < x1) & (Z >= z0)
    rnd = random.Random(seed)
    m.fill(on, mats[0])
    a = np.arctan2((Z - z0) / rz, (Y - cy) / ry)
    k = np.floor((X - x0) / ribs).astype(int)
    h = np.floor(a / (math.pi / 5)).astype(int)
    for i in range(int((x1 - x0) / ribs) + 1):
        for j in range(5):
            m.fill(on & (k == i) & (h == j), rnd.choice(mats))
    seam = (np.abs(np.mod(a, math.pi / 5)) < 0.05) & (q > 0.93)
    m.fill(on & seam, "grime")
    for i in range(int((x1 - x0) / ribs) + 2):
        x = min(x1 - 0.8, max(x0 + 0.8, x0 + i * ribs))
        r = np.abs((Y - cy) / (ry + 0.9)) ** 2.3 + np.abs((Z - z0) / (rz + 0.9)) ** 2.3
        m.fill((r <= 1) & (np.abs(X - x) < 0.8) & (Z >= z0), rib)


def dome(m, cx, cy, r, h, mats, seed, z0=0.0, wall=0.0, panes=7):
    X, Y, Z = m._grid()
    d = np.hypot(X - cx, Y - cy)
    zz = np.maximum(Z - z0 - wall, 0)
    on = ((d / r) ** 2 + (zz / max(1, h - wall)) ** 2 <= 1) & (Z >= z0)
    patch(m, on, mats, seed, 8.0)
    a = np.arctan2(Y - cy, X - cx)
    seam = np.abs(np.mod(a * panes / math.pi + 0.5, 1) - 0.5) * math.pi / panes * d < 0.5
    top = on & ((d / (r - 0.9)) ** 2 + (zz / max(1, h - wall - 0.9)) ** 2 > 1)
    m.fill(top & seam & (Z > z0 + wall), "gunmetal2")
    m.fill(on & (np.abs(Z - z0 - wall) < 0.6) & (d > r - 1.2), "gunmetal2")


def door(m, x, y, w=8.0, h=13.0, mat="wood_warm2"):
    """A warm doorway in the south face at y, with a lamp over it."""
    m.block(x - w / 2 - 1.5, y - 1.2, 0, x + w / 2 + 1.5, y + 3, h + 1.5, "bark2", 1)
    m.box(x - w / 2, y - 1.4, 0, x + w / 2, y + 0.6, h, 0)
    m.box(x - w / 2, y + 0.4, 0, x + w / 2, y + 1.4, h, mat)
    for q in np.arange(-w / 2 + 1.6, w / 2, 2.0):
        m.box(x + q, y + 0.2, 0, x + q + 0.4, y + 0.6, h, "bark2")
    m.dot(x + w / 2 - 1.4, y + 0.1, h * 0.45, "brass", 0.7)
    m.bar((x, y - 0.6, h + 2), (x, y - 3, h + 2.6), 0.5, "gunmetal")
    m.dot(x, y - 3.2, h + 1.6, "lamp_amber", 1.2)


def pane(m, x, y, z, w=6.0, h=5.0):
    m.block(x - w / 2 - 0.8, y - 0.9, z - 0.8, x + w / 2 + 0.8, y + 2.5, z + h + 0.8, "bark2", 0.5)
    m.box(x - w / 2, y - 1.0, z, x + w / 2, y + 0.2, z + h, 0)
    m.box(x - w / 2, y + 0.2, z, x + w / 2, y + 0.9, z + h, "window")
    m.box(x - 0.25, y - 0.4, z, x + 0.25, y + 0.3, z + h, "bark2")


def footing(m, on2, seed, h=2.5):
    """Field stones round the foot of a wall."""
    rnd = random.Random(seed)
    X, Y, _Z = m._grid()
    ed = on2 & ~V._inner(on2, 2)
    cells = list(zip(*np.nonzero(ed)))
    for _ in range(len(cells) // 11):
        i, j = rnd.choice(cells)
        r = rnd.uniform(1.2, 2.3)
        m.dot(X[i, 0, 0], Y[0, j, 0], rnd.uniform(0.2, h - 1), rnd.choice(("rock1", "rock2", "rock4", "ter_gravel")), r)


def turf(m, on, seed):
    patch(m, on, ("leaf2", "ter_moss", "leaf1"), seed, 6.0)


def burn(m, seed):
    """What fire leaves: holes to the ribs, soot, embers in the cracks."""
    g = m.g
    n = V.noise3(g.shape, 11.0, seed)
    k = V.noise3(g.shape, 4.0, seed + 1)
    _X, _Y, Z = m._grid()
    top = max(2.0, np.nonzero(g)[2].max() * 0.5)
    solid = g > 0
    core = solid.copy()
    for ax in range(3):
        for d in range(-5, 6):
            core &= np.roll(solid, d, ax)
    gone = solid & (n * 0.75 + k * 0.25 + 0.34 * Z / top > 0.79)
    hot = solid & ~gone & (n * 0.75 + k * 0.25 + 0.34 * Z / top > 0.765) & (k > 0.6)
    m.fill(solid, "soot")
    was = g.copy()
    m.fill(solid & (k > 0.6), "gunmetal2")
    m.fill(solid & (k < 0.27), "bark2")
    m.fill(core, "ter_scorch")
    for c in ("gunmetal2", "brass", "rusty"):                    # the frame outlasts the panels
        m.fill((was == M[c]) & (n > 0.4), c)
    m.fill(hot, "fire_deep")
    m.fill(hot & (k > 0.72), "fire_orange")
    g[gone & (Z > 3)] = 0
    return m


# ------------------------------------------------------------------ houses

METAL = ("steel2", "steel2", "gunmetal", "steel2", "steel", "gunmetal", "rusty", "atlas_green2", "steel2")
WARM = ("ivory2", "fabric_oat2", "ivory")


def hall():
    m = V.Model(148, 78, 54)
    X, Y, Z = m._grid()
    # two wings of different length and lean, and the dome they meet at
    shell(m, -65, -8, 3, 20, 25, METAL, 3, 9.5)
    shell(m, 8, 62, 0, 22, 28, METAL, 8, 9.0)
    for x, cy, ry, rz in ((-65, 3, 20, 25), (62, 0, 22, 28)):    # timber ends
        s = 1 if x > 0 else -1
        q = np.abs((Y - cy) / (ry - 1.6)) ** 2.3 + np.abs(Z / (rz - 1.6)) ** 2.3
        m.fill((q <= 1) & (np.abs(X - x) < 1.2), "wood_warm2")
        m.fill((q <= 1) & (np.abs(X - x - s * 0.8) < 0.6) & (np.mod(Y, 3) < 0.5), "bark2")
    dome(m, 0, 1, 25, 38, WARM, 5, 0, 13, 8)
    # skylight on top, lit from the hearth below, and its smoke hood
    d = np.hypot(X, Y - 1)
    m.fill((d < 7.5) & (Z > 35.5) & (Z < 38.5), "brass")
    m.fill((d < 6.3) & (Z > 36.5) & (Z < 39.5), "window")
    for a in range(6):
        c, s = math.cos(a * math.pi / 3), math.sin(a * math.pi / 3)
        m.bar((0, 1, 40), (c * 6.6, 1 + s * 6.6, 38), 0.5, "brass")
    m.bar((0, 1, 39), (0, 1, 43), 1.4, "gunmetal")
    m.fill((d < 3.4) & (Z > 43) & (Z < 44.5), "gunmetal2")
    # windows let into both wings, low and long
    for x in (-54, -42, -28, 28, 40, 52):
        cy, ry = (3, 20) if x < 0 else (0, 22)
        pane(m, x, cy - ry + 0.6, 5, 7.5, 6)
    # porch: a timber deck, posts and an awning of sailcloth
    m.block(-15, -36, 0, 15, -20, 2, "wood_warm2", 3)
    for x in np.arange(-14.5, 15, 2.6):
        m.box(x, -36, 1.5, x + 0.4, -20, 2.2, "bark2")
    door(m, 0, -23, 11, 15)
    for x in (-12.5, 12.5):
        m.bar((x, -34, 2), (x, -34, 16), 0.9, "bark")
        m.bar((x, -34, 16), (x, -23, 19), 0.7, "bark")
        m.dot(x, -34.8, 14, "lamp_amber", 1.3)
    aw = (np.abs(X) < 14 + 0.6 * np.sin(Y)) & (Y > -36) & (Y < -22)
    zt = 16.6 + (Y + 36) * 0.24 - 1.2 * np.cos(X / 14 * math.pi) * 0.5
    m.fill(aw & (np.abs(Z - zt) < 0.55), "fabric_sage")
    m.fill(aw & (np.abs(Z - zt) < 0.55) & (np.mod(X + 2, 8) < 3), "fabric_oat")
    # stove pipes, a rain barrel, a stack of wood under the eave
    for x, y, h in ((-36, 8, 33), (30, 7, 37), (47, 5, 34)):
        m.bar((x, y, 14), (x, y, h), 1.2, "rusty")
        m.dot(x, y, h, "gunmetal2", 2.0)
    P.drum(m, 20, -27, 5, 12, "atlas_green", "atlas_green2")
    for i in range(3):
        for j in range(5 - i):
            m.bar((-26 + j * 3 + i * 1.5, -24, 1.5 + i * 2.6), (-26 + j * 3 + i * 1.5, -18, 1.5 + i * 2.6), 1.4, ("bark", "wood_warm")[(i + j) % 2])
    # moss creeping up the north side
    n = V.noise3(m.g.shape, 7.0, 21)
    turf(m, (m.g > 0) & (Y > 9) & (n * 26 > Z + 2), 4)
    footing(m, m.g[:, :, 1] > 0, 7)
    return m


CUTS = {"w": (-74, -24), "c": (-24, 24), "e": (24, 74)}


def third(burnt, k):
    """A sheet can only be so wide, so the hall is drawn as three side by side."""
    whole = hall()
    whole.soften()
    if burnt:
        burn(whole, 3)
    x0, x1 = CUTS[k]
    m = V.Model(x1 - x0, 78, 54)
    m.g[:] = whole.g[(x0 + 74) * 2:(x1 + 74) * 2]
    m.soft = False
    return m


def home0():
    """Two domes grown together, a pipe and a pot plant or two."""
    m = V.Model(72, 44, 32)
    dome(m, -13, 2, 17, 24, ("fabric_oat2", "ivory2", "ter_sand"), 11, 0, 7, 6)
    dome(m, 15, -1, 14, 19, ("fabric_rust", "rust", "rust2"), 12, 0, 6, 5)
    X, Y, Z = m._grid()
    d = np.hypot(X + 13, Y - 2)
    m.fill((d < 4) & (Z > 22) & (Z < 24.5), "window")
    m.fill((d < 5) & (d >= 4) & (Z > 21.5) & (Z < 25), "brass")
    door(m, -8, -14.5, 7, 12)
    pane(m, 15, -13.6, 5, 7, 5)
    m.bar((20, 5, 8), (20, 5, 24), 1.1, "rusty")
    m.dot(20, 5, 24, "gunmetal2", 1.8)
    for x in (1, 5):
        m.bar((x, -15.5, 0), (x, -15.5, 3), 1.7, "copper")
        m.dot(x, -15.5, 4.5, "leaf3", 2)
        m.dot(x + 0.7, -16.2, 6, "ter_flower", 0.8)
    footing(m, m.g[:, :, 1] > 0, 3)
    return m


def home1():
    """A cabin under a turf roof that sags in the middle."""
    m = V.Model(72, 44, 32)
    X, Y, Z = m._grid()
    r = np.abs(X / 31) ** 5 + np.abs((Y - 1) / (14.5 - 0.7 * np.cos(X / 9))) ** 5
    m.fill((r <= 1) & (Z < 12), "wood_warm")
    for z in range(0, 12, 3):
        m.fill((r <= 1) & (r > 0.8) & (Z > z) & (Z < z + 0.5), "bark2")
    ridge = 23 - 2.6 * np.cos(X / 13) - np.abs(Y - 1) * 0.62
    roof = (np.abs(X / 34) ** 6 + np.abs((Y - 1) / 18) ** 6 <= 1) & (Z > 9) & (Z < ridge)
    turf(m, roof, 14)
    m.fill(roof & (Z < 11) & (Z > 9) & (np.abs(X / 32.5) ** 6 + np.abs((Y - 1) / 17) ** 6 > 1), "bark")
    rnd = random.Random(9)
    for _ in range(34):
        x, y = rnd.uniform(-30, 30), rnd.uniform(-14, 15)
        z = 23 - 2.6 * math.cos(x / 13) - abs(y - 1) * 0.62
        m.dot(x, y, z, rnd.choice(("ter_flower", "leaf3", "leaf3", "ter_tip", "fabric_oat")), rnd.uniform(0.7, 1.5))
    m.bar((16, 5, 10), (16, 5, 28), 2.6, "rock2")
    m.bar((16, 5, 27), (16, 5, 28.4), 3.1, "rock1")
    m.bar((16, 5, 28), (16, 5, 29), 1.6, "soot")
    door(m, 6, -14.6, 7, 9.5, "fabric_rust")
    pane(m, -9, -13.6, 3.5, 6, 4.5)
    pane(m, -21, -13.4, 3.5, 6, 4.5)
    footing(m, m.g[:, :, 1] > 0, 5, 3)
    return m


def home2():
    """The pod they came down in, on its struts, with a lean-to of planks."""
    m = V.Model(72, 44, 34)
    X, Y, Z = m._grid()
    for x in (-26, -10, 4):
        for y in (-7, 11):
            m.bar((x, y, 0), (x + 1.5, y * 0.8, 8), 1.1, "gunmetal")
            m.bar((x, y, 0), (x, y, 1), 2.4, "gunmetal2")
    q = np.hypot((Y - 2) / 13, (Z - 15) / 11.5)
    cap = np.clip(np.abs(X + 10.5) - 15, 0, None) / 9
    on = q ** 2 + cap ** 2 <= 1
    patch(m, on, ("atlas_cream2", "ivory2", "atlas_cream2"), 6)
    m.fill(on & (np.abs(q - 0.99) < 0.1) & (np.abs(X + 10.5) < 1.6), "atlas_green")
    m.fill(on & (np.mod(X, 8) < 0.5), "gunmetal")
    m.fill(on & (X > 1) & (X < 6), "atlas_green")
    n = V.noise3(m.g.shape, 5.0, 31)
    m.fill(on & (n > 0.72), "rust_streak")
    for x in (-25, -18):
        m.bar((x, -10.6, 15), (x, -12, 15), 2.4, "brass")
        m.bar((x, -11.6, 15), (x, -12.4, 15), 1.7, "window")
    # the lean-to, its roof one storey lower
    m.block(9, -13, 0, 31, 13, 11, "wood_warm2", 2)
    for x in np.arange(10, 31, 2.4):
        m.box(x, -13.2, 0, x + 0.4, -12.6, 11, "bark2")
    slope = 16 - (X - 6) * 0.17
    rf = (X > 5) & (X < 34) & (np.abs(Y) < 16) & (Z > slope - 1.6) & (Z < slope)
    m.fill(rf, "rusty")
    m.fill(rf & (np.mod(Y, 4) < 2), "rust2")
    m.fill(rf & (n > 0.62), "steel2")
    door(m, 18, -13, 7, 9)
    m.bar((-10, 3, 26), (-10, 3, 32), 0.5, "steel")
    m.dot(-10, 3, 32, "lamp_red", 0.9)
    # a ladder to the hatch
    for s in (-1.8, 1.8):
        m.bar((-6 + s, -15, 0), (-6 + s, -10.5, 11), 0.5, "steel")
    for z in range(2, 11, 2):
        m.bar((-7.8, -15 + z * 0.41, z), (-4.2, -15 + z * 0.41, z), 0.45, "steel")
    return m


# ------------------------------------------------------------------ the wall


def wall(k):
    """Stones, then whatever stands up: hull plate, trunks, a crawler's track."""
    m = V.Model(37, 12, 21)
    rnd = random.Random(70 + k)
    X, Y, Z = m._grid()
    x = -16.5
    while x < 17:                                                # stones at the foot, both sides
        for y in (-3.4, 0, 3.4):
            r = rnd.uniform(1.8, 3.0)
            m.dot(x + rnd.uniform(-0.6, 0.6), y, rnd.uniform(1.0, 2.6), rnd.choice(("rock1", "rock2", "rock4", "ter_gravel")), r)
        x += 3.0
    x = -16.8
    while x < 16.5:
        w = rnd.uniform(4.5, 8.5) if k != 1 else rnd.uniform(2.4, 3.2)
        trunk = k == 1 or rnd.random() < 0.3
        x1 = min(17.0, x + (min(w, 4.4) if trunk else w))
        h = rnd.uniform(12.5, 16.5)
        y = rnd.uniform(-0.8, 0.8)
        if trunk:                         # trunks, tops cut to a slope
            m.bar(((x + x1) / 2, y, 1), ((x + x1) / 2 + rnd.uniform(-0.4, 0.4), y, h), (x1 - x) / 2, rnd.choice(("bark", "wood_warm2", "bark")))
            m.bar(((x + x1) / 2, y, h), ((x + x1) / 2, y, h + 0.8), (x1 - x) / 2 - 0.5, "wood_warm")
        else:
            c = rnd.choice(("steel2", "rusty", "atlas_green2", "ivory2", "bare_metal", "olive"))
            m.block(x, y - 1.3, 1, x1 - 0.3, y + 1.3, h, c, 0.6, top="grime")
            for q in (x + 0.8, x1 - 1.1):
                for z in (4, h - 2):
                    m.dot(q, y - 1.4, z, "dark", 0.45)
                    m.dot(q, y + 1.4, z, "dark", 0.45)
            if rnd.random() < 0.5:
                n = V.noise3(m.g.shape, 4.0, k * 9 + int(x + 20))
                m.fill((m.g == M[c]) & (n > 0.6) & (X > x) & (X < x1), "rust_streak")
        x = x1
    for z in (6, 11):                                            # rails that hold it together
        m.bar((-18, -2.1, z), (18, -2.1, z), 0.6, "bark2")
        m.bar((-18, 2.1, z), (18, 2.1, z), 0.6, "bark2")
    if k == 2:                                                   # a walk along the inside with a lamp
        m.dot(4, -2.6, 13.5, "lamp_amber", 1.0)
    if k == 3:                                                   # washing over the top, somebody lives here
        m.fill((np.abs(X + 5) < 4.5) & (np.abs(np.abs(Y) - 1.9) < 0.45) & (Z > 8.5 + np.sin(X) * 0.6) & (Z < 16.6), "fabric_rust")
        m.fill((np.abs(X + 5) < 4.5) & (np.abs(Y) < 2.2) & (np.abs(Z - 16.8) < 0.5), "fabric_rust")
    m.soft = False
    return m


def post():
    m = V.Model(16, 14, 34)
    X, Y, Z = m._grid()
    rnd = random.Random(4)
    for _ in range(26):
        a = rnd.uniform(0, math.tau)
        m.dot(math.cos(a) * rnd.uniform(2, 4), math.sin(a) * rnd.uniform(2, 3.4), rnd.uniform(1, 5), rnd.choice(("rock1", "rock2", "rock4")), rnd.uniform(1.4, 2.4))
    m.bar((0, 0, 0), (0.4, 0, 27), 2.5, "bark")
    for z in (9, 19):
        m.bar((0, 0, z), (0, 0, z + 1.4), 2.9, "gunmetal2")
    m.bar((0, 0, 25), (0, -5, 27), 0.7, "gunmetal")
    m.block(-1.7, -6.6, 21, 1.7, -3.4, 26, "gunmetal2", 0.8)
    m.block(-1.2, -7, 21.8, 1.2, -3, 25, "lamp_amber", 0.6)
    m.fill((X > 2) & (X < 7.5) & (np.abs(Y - 0.4 * np.sin(X)) < 0.6) & (Z > 14 + (X - 2) * 0.4) & (Z < 24 - (X - 2) * 0.4), "fabric_sage")
    return m


def rubble():
    m = V.Model(28, 18, 14)
    rnd = random.Random(12)
    for _ in range(46):
        x, y = rnd.gauss(0, 5), rnd.gauss(0, 3.2)
        if abs(x) > 11 or abs(y) > 7:
            continue
        m.dot(x, y, rnd.uniform(0.6, max(1, 6 - math.hypot(x / 2.4, y / 1.6))), rnd.choice(("rock1", "rock2", "rock3", "rock4")), rnd.uniform(1.2, 2.6))
    m.bar((-9, 2, 1), (2, -1, 10), 1.3, "bark")
    m.bar((9, 3, 1), (0, 3, 8), 1.2, "wood_warm2")
    P.block(m, 5, -3, 9, 1.6, 0, 8, "rusty", 24, soft=0.5)
    P.block(m, -6, -4, 8, 6, 0, 1.4, "steel2", -18, soft=0.5)
    return m


def rock(k):
    m = V.Model(32, 20, 18)
    X, Y, Z = m._grid()
    rnd = random.Random(30 + k)
    n = V.noise3(m.g.shape, 5.0, 60 + k)
    on = np.zeros(m.g.shape, bool)
    for i in range(3 + k % 2):
        cx, cy = [-6, 5, 0, 8][i] + rnd.uniform(-1.5, 1.5), [0, 1, -3, 3][i] + rnd.uniform(-1, 1)
        rx, ry, rz = rnd.uniform(5.5, 8), rnd.uniform(4.5, 6), [12, 9, 6, 7][i] + rnd.uniform(-1, 2)
        on |= np.abs((X - cx) / rx) ** 2.8 + np.abs((Y - cy) / ry) ** 2.8 + np.abs(Z / rz) ** 2.8 < 0.72 + n * 0.5
    patch(m, on, ("rock2", "rock3", "rock1"), 80 + k, 5.0)
    m.fill(on & (np.abs(np.mod(Z + n * 5, 4)) < 0.6), "rock3")
    h = m.heights() / 2.0
    m.fill(on & (Z > h[:, :, None] - 1) & (n > 0.6) & (Z > 4), "ter_moss")
    m.soft = False
    return m


# ------------------------------------------------------------------ the yard


def cart():
    m = V.Model(52, 24, 24)
    X, Y, Z = m._grid()
    m.block(-19, -6.5, 6, 17, 6.5, 8, "wood_warm2", 1.5)
    for x in np.arange(-18, 17, 3):
        m.box(x, -6.5, 7.5, x + 0.4, 6.5, 8.2, "bark2")
    for y in (-6.3, 6.3):
        m.box(-19, y - 0.6, 8, 17, y + 0.6, 10.5, "wood_warm")
        for x in (-18, -6, 6, 16):
            m.bar((x, y, 5), (x, y, 11.5), 0.7, "bark2")
    for x in (-11, 9):
        for y in (-8, 8):
            m.bar((x, y - 0.9, 5), (x, y + 0.9, 5), 5, "dark")
            m.bar((x, y - 1.1, 5), (x, y + 1.1, 5), 3.4, "rusty")
            m.bar((x, y - 1.4, 5), (x, y + 1.4, 5), 1.2, "brass")
    m.bar((17, -3, 7), (24, -1.5, 3), 0.8, "bark")
    m.bar((17, 3, 7), (24, 1.5, 3), 0.8, "bark")
    # what it carries: gun heads under a cloth, sandbags, coiled cable, a lamp
    m.block(-16, -4, 8, -7, 4, 14, "gunmetal2", 1.5, top="steel2")
    m.bar((-11, -2, 13), (-2, -2, 14), 1.0, "steel")
    m.bar((-11, 2, 13), (-2, 2, 14), 1.0, "steel")
    m.dot(-12, 0, 14.5, "cyan", 1.0)
    for i, (x, y, z) in enumerate(((2, -3, 9.4), (2, 3, 9.4), (8, -3, 9.4), (8, 3, 9.4), (5, 0, 12))):
        m.fill(((X - x) / 3.8) ** 4 + ((Y - y) / 2.9) ** 4 + ((Z - z) / 1.9) ** 4 <= 1, ("fabric_oat2", "fabric_oat")[i % 2])
    m.bar((14, 0, 8), (14, 0, 17), 0.8, "steel")
    m.block(12, -3, 16, 15.5, 3, 21, "gunmetal", 1)
    m.fill((X > 15) & (X < 16.4) & (np.abs(Y) < 2.4) & (np.abs(Z - 18.5) < 2), "lamp_white")
    return m


def turbine(k):
    """A twisted wind rotor on a stayed mast, seen from above as it turns."""
    m = V.Model(26, 26, 52)
    for a in range(3):
        c, s = math.cos(a * math.tau / 3 + 0.5), math.sin(a * math.tau / 3 + 0.5)
        m.bar((c * 8, s * 8, 0), (c, s, 18), 0.8, "steel2")
        m.dot(c * 8, s * 8, 0.5, "rock1", 1.8)
    m.bar((0, 0, 0), (0, 0, 49), 0.9, "steel")
    m.block(-3, -3, 14, 3, 3, 20, "atlas_green2", 1.5)
    m.dot(0, -3.2, 17, "lamp_green", 0.8)
    for a in range(3):
        last = None
        for z in np.arange(22, 48.5, 1.5):
            t = (z - 22) / 26
            th = a * math.tau / 3 + k * math.tau / 18 + t * 1.3
            r = 10 * math.sin(math.pi * (0.16 + 0.68 * t))
            q = (math.cos(th) * r, math.sin(th) * r, z)
            if last:
                m.bar(last, q, 1.1, "ivory" if int(z) % 9 else "fabric_rust")
            last = q
        for z in (24, 46):
            t = (z - 22) / 26
            th = a * math.tau / 3 + k * math.tau / 18 + t * 1.3
            r = 10 * math.sin(math.pi * (0.16 + 0.68 * t))
            m.bar((0, 0, z), (math.cos(th) * r, math.sin(th) * r, z), 0.6, "steel2")
    return m


def tank():
    m = V.Model(44, 28, 28)
    for x in (-12, 12):
        for y in (-7, 7):
            m.bar((x, y, 0), (x * 0.95, y * 0.7, 9), 1.1, "bark")
        m.bar((x, -7, 3), (x, 7, 7), 0.6, "bark2")
    X, Y, Z = m._grid()
    q = np.hypot(Y / 9.5, (Z - 15) / 8.5)
    on = q ** 2 + (np.clip(np.abs(X) - 13, 0, None) / 4) ** 2 <= 1
    patch(m, on, ("atlas_green", "atlas_green2", "atlas_green"), 9)
    m.fill(on & (np.abs(np.abs(X) - 9) < 0.8), "gunmetal")
    n = V.noise3(m.g.shape, 4.0, 77)
    m.fill(on & (n > 0.7), "rust_streak")
    m.fill((np.hypot(X, Y) < 3) & (Z > 22) & (Z < 25), "steel2")
    m.bar((8, -6, 10), (8, -10, 9), 0.7, "copper")
    m.bar((8, -10, 9), (8, -10, 5), 0.6, "copper")
    P.drum(m, 8, -10.5, 2.6, 4, "steel2", "gunmetal")
    m.fill((np.hypot(X - 8, Y + 10.5) < 1.9) & (Z > 3) & (Z < 4), "liq_water")
    return m


def well():
    m = V.Model(30, 24, 26)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y)
    rnd = random.Random(2)
    for z in (1.2, 4.2):
        for a in range(13):
            t = (a + z / 6) * math.tau / 13
            m.dot(math.cos(t) * 8, math.sin(t) * 7.4, z, rnd.choice(("rock1", "rock4", "rock2", "ter_gravel")), 2.3)
    m.fill((d < 6) & (Z < 3), "liq_water")
    for x in (-8.5, 8.5):
        m.bar((x, 0, 0), (x, 0, 20), 1.0, "bark")
    m.bar((-9.5, 0, 15), (10.5, 0, 15), 1.2, "wood_warm2")
    m.bar((10.5, 0, 15), (10.5, -4, 15), 0.6, "steel")
    m.bar((1, 0, 15), (1, 0, 8), 0.3, "fabric_oat2")
    m.bar((1, 0, 5), (1, 0, 8), 1.9, "copper")
    r = (np.abs(X) < 11.5) & (np.abs(Y) < 6.5)
    zt = 22.5 - np.abs(Y) * 0.55
    m.fill(r & (Z > zt - 1.4) & (Z < zt), "wood_warm")
    m.fill(r & (Z > zt - 1.4) & (Z < zt) & (np.mod(X, 2.6) < 0.4), "bark2")
    return m


def beds():
    """Four raised beds, no two of them straight."""
    m = V.Model(54, 32, 12)
    X, Y, Z = m._grid()
    rnd = random.Random(8)
    crops = (("leaf3", "ter_flower"), ("leaf1", "fabric_rust"), ("ter_tip", "gold"), ("leaf2", "oru_orchid"))
    for i, (cx, cy, rx, ry) in enumerate(((-14, 7, 10.5, 5.2), (11, 8, 12, 4.6), (-10, -6.5, 14, 4.8), (16, -6, 8, 5.4))):
        q = np.abs((X - cx) / rx) ** 4 + np.abs((Y - cy - 0.6 * np.sin(X / 4)) / ry) ** 4
        m.fill((q <= 1) & (Z < 3.4), "wood_warm2")
        m.fill((q <= 0.62) & (Z < 4) & (Z > 1), "ter_soil")
        a, b = crops[i]
        for x in np.arange(cx - rx + 2.6, cx + rx - 2, 2.7):
            for y in (cy - ry * 0.45, cy + ry * 0.4):
                yy = y + 0.6 * math.sin(x / 4)
                h = rnd.uniform(4.6, 7.4)
                m.dot(x, yy, h - 0.6, a, rnd.uniform(1.0, 1.7))
                if rnd.random() < 0.55:
                    m.dot(x + 0.5, yy - 0.8, h + 0.4, b, 0.8)
    return m


def washing():
    m = V.Model(48, 9, 22)
    X, Y, Z = m._grid()
    for x in (-21, 21):
        m.bar((x, 0, 0), (x * 1.02, 0, 19), 0.9, "bark")
    m.sag((-21, 0, 18), (21, 0, 18), 2.2, 0.35, "fabric_oat")
    for x, w, h, c in ((-15, 5, 9, "fabric_rust"), (-7, 6, 7, "fabric_oat"), (1.5, 4, 10, "fabric_sage"), (8, 5, 6, "corv_navy"), (15, 4, 8, "ivory")):
        top = 18 - 2.2 * (1 - (x / 21) ** 2)
        m.fill((np.abs(X - x) < w / 2 + 0.4 * np.sin(Z)) & (np.abs(Y - 0.8 * np.sin(X * 0.9 + Z * 0.25)) < 0.55) & (Z < top) & (Z > top - h), c)
    m.soft = False
    return m


def logs():
    m = V.Model(36, 18, 14)
    rnd = random.Random(6)
    for i in range(3):
        for j in range(4 - i):
            y = -5 + j * 3.4 + i * 1.7
            a = rnd.uniform(-1.5, 1.5)
            m.bar((-13 + a, y, 1.8 + i * 2.9), (13 + a, y, 1.8 + i * 2.9), 1.75, ("bark", "bark2")[(i + j) % 2])
            for s in (-13.4, 13.4):
                m.bar((s + a, y, 1.8 + i * 2.9), (s + a + 0.2, y, 1.8 + i * 2.9), 1.3, "wood_warm")
    m.bar((9, -7.5, 0), (11, -6.5, 9), 0.6, "wood_warm")
    m.block(9, -8, 7.5, 13, -6.6, 10, "steel", 0.5)
    return m


# ------------------------------------------------------------- your defences


def turret_base():
    m = V.Model(28, 28, 12)
    for a in range(3):
        c, s = math.cos(a * math.tau / 3 + math.pi / 2), math.sin(a * math.tau / 3 + math.pi / 2)
        m.bar((c * 11, s * 11, 1), (c * 2, s * 2, 7), 1.3, "steel2")
        m.bar((c * 11, s * 11, 0), (c * 11, s * 11, 1.4), 2.6, "gunmetal2")
        m.bar((c * 9, s * 9, 2.6), (c * 5, s * 5, 5.2), 0.5, "brass")
    m.bar((0, 0, 2), (0, 0, 10), 3.4, "gunmetal")
    m.bar((0, 0, 9), (0, 0, 11), 4.6, "steel2")
    m.block(-9, -4, 0, -4, 1, 6, "atlas_green2", 1)
    m.dot(-6.5, -4.2, 4, "lamp_green", 0.7)
    return m


def turret_head():
    """Points east. Twin barrels, a drum of rounds, one seeing eye."""
    m = V.Model(40, 24, 14)
    X, Y, Z = m._grid()
    m.fill(np.abs((X + 2) / 9) ** 3 + np.abs(Y / 6.5) ** 3 + np.abs((Z - 5) / 5.5) ** 3 <= 1, "atlas_cream2")
    m.fill((np.abs((X + 2) / 9) ** 3 + np.abs(Y / 6.5) ** 3 + np.abs((Z - 5) / 5.5) ** 3 <= 1) & (np.abs(Y) < 1.6), "atlas_green")
    for y in (-3.4, 3.4):
        m.bar((4, y, 5), (16, y, 5), 1.0, "gunmetal")
        m.bar((5, y, 5), (11, y, 5), 1.7, "gunmetal2")
        m.bar((15.5, y, 5), (18, y, 5), 1.5, "dark")
        for x in (6.5, 8.5):
            m.bar((x, y, 5), (x + 0.6, y, 5), 2.0, "steel2")
    for y in (-8.2, 8.2):
        m.bar((-4, y - 1.7, 5), (-4, y + 1.7, 5), 4, "olive")
        m.bar((-4, y - 2, 5), (-4, y + 2, 5), 1.4, "brass")
    m.bar((5.5, 0, 7), (8, 0, 7), 1.6, "gunmetal2")
    m.bar((7.6, 0, 7), (8.6, 0, 7), 1.1, "cyan")
    m.bar((-9, 0, 8), (-9, 0, 13), 0.4, "steel")
    m.dot(-9, 0, 13, "lamp_green", 0.8)
    return m


def turret_wreck():
    m = V.Model(36, 28, 14)
    m.bar((-9, -8, 1), (-1, -1, 6), 1.3, "soot")
    m.bar((10, -8, 1), (2, -1, 4), 1.3, "gunmetal2")
    m.bar((0, 11, 1), (0, 3, 6), 1.3, "soot")
    m.bar((0, 0, 1), (1, 0, 7), 3.4, "soot")
    X, Y, Z = m._grid()
    n = V.noise3(m.g.shape, 4.0, 5)
    on = np.abs((X - 4) / 9) ** 3 + np.abs((Y + 1) / 6) ** 3 + np.abs((Z - 6 + X * 0.3) / 4.5) ** 3 <= 0.6 + n * 0.6
    patch(m, on, ("atlas_cream2", "soot", "gunmetal2"), 6, 4.0)
    m.bar((9, -4, 3), (16, -6, 0.8), 1.0, "gunmetal")
    m.bar((9, 2, 3), (15, 5, 1), 1.0, "soot")
    m.dot(3, -2, 8, "fire_deep", 1.2)
    m.dot(-3, 4, 1, "olive", 2.4)
    return m


def barricade(k):
    """Sandbags behind a sheet of hull plate; k is how much of it is gone."""
    m = V.Model(40, 18, 17)
    X, Y, Z = m._grid()
    rnd = random.Random(16)
    for lay in range(3):
        n = 6 - (lay == 2)
        for i in range(n):
            x = (i - (n - 1) / 2) * 5.7 + rnd.uniform(-0.4, 0.4)
            y = -1.2 + rnd.uniform(-0.6, 0.6) - 0.8 * math.cos(x / 9)
            c = rnd.choice(("fabric_oat2", "fabric_oat2", "fabric_oat", "ter_sand"))
            if rnd.random() < k * (0.22 + lay * 0.17):
                continue
            m.fill(((X - x) / 3.2) ** 4 + ((Y - y) / 3.3) ** 4 + ((Z - 1.9 - lay * 3.4) / 2.1) ** 4 <= 1, c)
            m.fill((((X - x) / 3.2) ** 4 + ((Y - y) / 3.3) ** 4 + ((Z - 1.9 - lay * 3.4) / 2.1) ** 4 <= 1) & (np.abs(X - x - 2.4) < 0.3), "bark")
    plate = (np.abs(X - 1) < 13) & (np.abs(Y - 3.4 - 0.05 * Z) < 0.8) & (Z < 13.5 - 0.02 * X * X)
    nz = V.noise3(m.g.shape, 5.0, 44)
    plate &= nz < (2, 0.6, 0.4)[k]
    patch(m, plate, ("steel2", "rusty", "steel2"), 3)
    m.fill(plate & (np.abs(np.mod(X + Z, 8) - 1) < 1) & (Z > 9.5) & (Z < 12), "hazard")
    if k < 2:
        for x in (-9, 9):
            m.bar((x, 8, 0), (x, 4, 10), 0.8, "gunmetal")
    if k:
        for _ in range(18 * k):
            m.dot(rnd.uniform(-17, 17), rnd.uniform(-7, 7), 0.5, rnd.choice(("ter_sand", "fabric_oat2", "rusty")), rnd.uniform(0.6, 1.3))
    return m


def flood_base():
    m = V.Model(26, 26, 34)
    for a in range(4):
        c, s = math.cos(a * math.pi / 2 + 0.785), math.sin(a * math.pi / 2 + 0.785)
        m.bar((c * 10, s * 10, 0.6), (c, s, 12), 0.9, "steel2")
        m.bar((c * 10, s * 10, 0), (c * 10, s * 10, 1), 1.9, "gunmetal2")
    m.bar((0, 0, 3), (0, 0, 32), 1.2, "steel")
    m.bar((0, 0, 18), (0, 0, 20), 2.0, "brass")
    m.block(-4, -9, 0, 4, -3, 6, "opt_yellow2", 1.5, top="gunmetal2")
    m.dot(0, -9.2, 3.5, "lamp_amber", 0.8)
    m.sag((3, -5, 6), (0, 0, 17), 3, 0.5, "dark")
    return m


def flood_head():
    m = V.Model(20, 30, 12)
    X, Y, Z = m._grid()
    for y in (-8, 0, 8):
        d = np.hypot(Y - y, Z - 6)
        m.fill((d < 4.6 - np.clip(-X, 0, 5) * 0.5) & (X > -5) & (X < 3), "gunmetal2")
        m.fill((d < 4.6) & (X > 2) & (X < 4), "brass")
        m.fill((d < 3.7) & (X > 2.6) & (X < 4.5), "lamp_white")
    m.bar((-2, -13, 6), (-2, 13, 6), 0.8, "steel2")
    return m


def bell():
    m = V.Model(28, 16, 30)
    for s in (-1, 1):
        m.bar((s * 10, -4, 0), (s * 7, 0, 23), 1.1, "bark")
        m.bar((s * 10, 4, 0), (s * 7, 0, 23), 1.1, "bark")
    m.bar((-11, 0, 23), (11, 0, 23), 1.4, "wood_warm2")
    X, Y, Z = m._grid()
    d = np.hypot(X, Y)
    t = np.clip((21 - Z) / 9, 0, 1)
    m.fill((d < 2.2 + 3.6 * t ** 1.6) & (Z > 12) & (Z < 21), "gold")
    m.fill((d < 6.2) & (Z > 12) & (Z < 13.2), "gold2")
    m.bar((0, 0, 12.4), (0, 0, 7), 0.35, "fabric_oat")
    m.dot(0, 0, 11.4, "dark", 1.2)
    return m


MODELS = {"vx_st_home_0": home0, "vx_st_home_1": home1, "vx_st_home_2": home2,
          "vx_st_post": post, "vx_st_rubble": rubble, "vx_st_cart": cart, "vx_st_tank": tank,
          "vx_st_well": well, "vx_st_beds": beds, "vx_st_line": washing, "vx_st_logs": logs, "vx_st_turret_base": turret_base,
          "vx_st_turret_head": turret_head, "vx_st_turret_wreck": turret_wreck, "vx_st_flood_base": flood_base, "vx_st_flood_head": flood_head, "vx_st_bell": bell}
for _k in CUTS:
    MODELS["vx_st_hall_" + _k] = lambda k=_k: third(False, k)
    MODELS["vx_st_hall_%s_burnt" % _k] = lambda k=_k: third(True, k)
for _k in range(3):
    MODELS["vx_st_home_%d_burnt" % _k] = lambda k=_k: burn((home0, home1, home2)[k](), 5 + k)
    MODELS["vx_st_rock_%d" % _k] = lambda k=_k: rock(k)
    MODELS["vx_st_barricade_%d" % _k] = lambda k=_k: barricade(k)
for _k in range(4):
    MODELS["vx_st_wall_%d" % _k] = lambda k=_k: wall(k)
for _k in range(6):
    MODELS["vx_st_turbine_%d" % _k] = lambda k=_k: turbine(k)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=True)
            print("built", n, flush=True)


if __name__ == "__main__":
    main()
