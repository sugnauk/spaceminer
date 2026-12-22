"""Galaxy at Large capital city DEPTH kit (vx_cd_*): the things that give a
city street height and life (godot/src/planets/city_depth.gd places them).
Things on the walls (balconies, awnings, fire escapes, signs), things strung
overhead (lantern lines), planted beds and trees, tall columns and masts,
street stalls, cargo stacks, and the parts that move (hover cars, drones,
river barges, holo fish, fans).

Same look as city.py: dark bodies, neon used as thin lines. Large lit areas
use the *_dim glows, since the full ones wash out to white under the lamps.
Camera-facing (south) faces are at min y.

Everything is in fine voxels (finer.py) but the apron gate and the lighting
truss, whose sheets would be wider than a texture may be.

Run from the repo root:
    python3 art/voxel/pipeline/city_depth.py [names...] [--fast]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_station  # noqa: E402
import voxlib  # noqa: E402
from finer import K, KL, V  # noqa: E402
from nature import foliage  # noqa: E402
from street import awning as cloth_roof  # noqa: E402
from street import bulb, text, wheel  # noqa: E402

TAU = math.tau


# ------------------------------------------------------------- plants

def fern(m, rnd, x, y, z, h, mat, tip):
    """A tuft of blades arching out from (x, y)."""
    for _ in range(6):
        a = rnd.uniform(0, TAU)
        n = rnd.uniform(max(2, h - 2), h)
        out = rnd.uniform(1.6, 3.4)
        p = (x, y, z)
        for k in range(1, 6):
            t = k / 5.0
            q = (x + math.cos(a) * out * t ** 1.5, y + math.sin(a) * out * t ** 1.5, z + n * (1.25 * t - 0.25 * t * t))
            m.bar(p, q, 0.55 - 0.2 * t, tip if k == 5 else mat)
            p = q


def planter(seed, flower, mats):
    """A long bed: a steel trough with ribs, leafy mounds, ferns and flowers."""
    m = V.Model(48, 18, 18)
    rnd = random.Random(seed)
    m.block(-24, -9, 0, 24, 9, 5, "gunmetal2", 1.0)
    m.block(-24, -9, 4.5, 24, 9, 5.5, "steel2", 1.0)
    m.box(-22.5, -7.5, 3, 22.5, 7.5, 5.5, 0)
    m.box(-22.5, -7.5, 3, 22.5, 7.5, 4.5, "ter_soil")
    for k in range(3):
        x = -22 + k * 15
        m.sink(x, x + 14, 1.5, 3.8, -9, 0.5, "gunmetal")
        m.box(x + 1, -9, 2.2, x + 13, -8.4, 2.7, "cyan_dim")
    for x in (-24, -8, 7, 23):
        m.box(x, -9.5, 0, x + 1, -8, 5.5, "steel2")
    c = []
    for k in range(9):
        c.append(((-19 + k * 4.8 + rnd.uniform(-1, 1), rnd.uniform(-3, 4), 5.5 + rnd.uniform(0, 1.5)), rnd.uniform(2.6, 3.9)))
    foliage(m, c, ("pine2", mats[2], mats[0], mats[1]), seed + 3)
    for _ in range(13):
        fern(m, rnd, rnd.uniform(-20, 20), rnd.uniform(-5.5, 5), 5, rnd.randint(5, 9), rnd.choice(mats), rnd.choice(mats))
    for _ in range(13):
        x, y, h = rnd.uniform(-20, 20), rnd.uniform(-6, 5), rnd.uniform(8.5, 13)
        m.bar((x, y, 5), (x + rnd.uniform(-1, 1), y, h), 0.35, "leaf2")
        for q in range(5):
            m.dot(x + math.cos(q * TAU / 5) * 0.8, y + math.sin(q * TAU / 5) * 0.8, h + 0.4, "umbra_violet" if flower == "umbra_seam" else "ember", 0.5)
        m.dot(x, y, h + 0.8, flower, 0.5)
    m.extra["true_shade"] = True
    return m


def tree(seed, dark, mid, tip, h=52):
    """A street tree in a kerbed bed: a branching trunk, boughs of leaves
    dark underneath, glowing only at the tips."""
    m = V.Model(42, 42, h)
    rnd = random.Random(seed)
    m.block(-8, -8, 0, 8, 8, 3.5, "gunmetal2", 1.5)
    m.block(-8.5, -8.5, 3, 8.5, 8.5, 4, "steel2", 1.5)
    m.block(-7, -7, 3, 7, 7, 4, "ter_soil", 1.0)
    m.box(-7, -8.6, 1, 7, -7.8, 1.5, "cyan_dim")
    for k in range(9):                                     # moss and stones round the foot
        a = rnd.uniform(0, TAU)
        m.ellipsoid((math.cos(a) * 5, math.sin(a) * 5, 4), (1.6, 1.3, 1.0), rnd.choice(("ter_moss", "leaf2", "rock1")))
    for k in range(5):                                     # roots
        a = k * TAU / 5 + 0.4
        m.bar((math.cos(a) * 3.4, math.sin(a) * 3.4, 3.6), (0, 0, 7), 0.7, "bark2")
    m.bar((0, 0, 3), (1, 0, h * 0.44), 1.9, "bark", r2=1.3)
    m.bar((-0.9, -0.9, 3), (0.2, -0.8, h * 0.42), 0.6, "bark2")
    c = []
    for k in range(13):
        a = k * 2.399 + rnd.uniform(-0.3, 0.3)
        q = 13.0 * math.sqrt((k + 0.4) / 13)
        p = (1 + math.cos(a) * q, math.sin(a) * q, h * 0.56 + (1 - (q / 13.5) ** 2) * h * 0.24 + rnd.uniform(-1.5, 1.5))
        m.bar((1, 0, h * 0.42), p, 0.8, "bark2", r2=0.4)
        c.append((p, rnd.uniform(4.2, 5.8)))
    foliage(m, c, (dark, mid, mid, tip), seed)
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------ on the walls

def awning(a, b, bulbs):
    """A shop awning on brackets, a row of bulbs under its edge."""
    m = V.Model(48, 18, 15)
    cloth_roof(m, -24, 24, -8, 8, 5.5, 13, a, b, 4.0, 2.2)
    m.box(-24, 7, 12, 24, 8.5, 13.5, "steel2")
    for x in (-22.5, -8, 8, 22.5):
        m.bar((x, 8, 3), (x, -6.5, 5), 0.45, "steel2")
    m.bar((-23.5, -7, 5), (23.5, -7, 5), 0.45, "steel")
    for x in range(-20, 21, 5):
        bulb(m, None, x, -6.2, 2.4, bulbs)
    m.soft = False
    return m


def balcony(seed):
    """A balcony on the wall: a glazed door with someone home, a railing,
    pots, washing or a dish."""
    m = V.Model(42, 18, 29)
    rnd = random.Random(seed)
    glow = "window_dim" if seed % 2 else "cyan_dim"
    m.block(-18, 6, 2, 18, 8.5, 28, "umbra_black", 0.6)
    for z in range(6, 27, 4):
        m.box(-18, 5.8, z, 18, 6.2, z + 0.5, "gunmetal2")
    m.block(-7.5, 5, 3, 7.5, 7, 24.5, "gunmetal2", 0.5)
    for s in (-1, 1):
        x0, x1 = min(s * 0.5, s * 6.5), max(s * 0.5, s * 6.5)
        m.sink(x0, x1, 4, 23.5, 5, 0.5, glow)
        m.box(x0, 5, 13, x1, 5.6, 13.6, "gunmetal2")
        m.box(x0 + 4.2 * (s > 0), 5.2, 14, x0 + 4.2 * (s > 0) + 1.6, 5.7, 23, "fabric_rust" if seed % 2 else "corv_navy")
    m.box(1.0, 4.6, 10, 1.5, 5, 13, "brass")
    m.block(-9, 3.5, 25, 9, 7, 26.5, "steel2", 0.5)
    m.block(-20, -8, 1, 20, 8, 3, "gunmetal2", 0.5)
    m.box(-20, -8.3, 2, 20, -7.8, 2.5, "steel2")
    for y in range(-6, 6, 2):
        m.box(-19, y, 3, 19, y + 0.5, 3.4, "gunmetal")
    for x in np.arange(-19.5, 20, 3.0):
        m.bar((x, -7.4, 3), (x, -7.4, 11), 0.38, "steel2")
    for s in (-1, 1):
        for y in np.arange(-5, 7, 3):
            m.bar((s * 19.5, y, 3), (s * 19.5, y, 11), 0.38, "steel2")
        m.bar((s * 19.5, -7.4, 11.4), (s * 19.5, 7, 11.4), 0.6, "bare_metal")
    m.bar((-19.5, -7.4, 11.4), (19.5, -7.4, 11.4), 0.6, "bare_metal")
    m.bar((-19.5, -7.4, 6.5), (19.5, -7.4, 6.5), 0.3, "steel2")
    for k, x in enumerate((-15.5, -11.5, 12, 15.5)):
        m.cylinder((x, -4, 3), 1.4, 3, "z", "rusty", r2=1.9)
        m.cylinder((x, -4, 5.4), 2.1, 0.8, "z", "fabric_rust")
        if k % 2:
            foliage(m, [((x, -4, 8), 2.4)], ("pine1", "leaf2", "leaf1", "leaf3"), seed + k)
        else:
            for _ in range(3):
                fern(m, rnd, x, -4, 6, rnd.randint(4, 8), "leaf2", "leaf3")
    if seed % 2:
        m.sag((-19, -1.5, 23), (19, -1.5, 23), 1.2, 0.3, "steel2")
        for (x, w, d, c) in ((-16, 5.5, 7, "fabric_rust"), (-8.6, 3, 9, "teal2"), (-4.9, 3, 9, "teal2"), (8, 7, 6, "fabric_oat2")):
            z = 22.6 - 1.2 * (1 - (x / 19.0) ** 2)
            for q in np.arange(0, w, 0.5):
                m.box(x + q, -1.9 + 0.5 * (math.sin(q * 1.9) > 0.2), z - d, x + q + 0.5, -1.2 + 0.5 * (math.sin(q * 1.9) > 0.2), z, c)
            for q in (0.6, w - 0.8):
                m.box(x + q, -2.3, z - 0.5, x + q + 0.4, -1.4, z + 1, "wood_warm")
    else:
        KL.tilted_dish(m, (13, 2, 17), 5.0, 3.4, 0.95, -math.pi / 2 + 0.3, mat="helix_white2", back="steel2")
        KL.line3(m, (13, 4, 4), (13, 3, 16), "steel2")
        m.block(-15, 1, 3, -9, 5, 5.5, "wood_warm", 0.4)
        m.block(-15, 4, 5, -9, 5, 9, "wood_warm", 0.4)
    for x in (-15, 0, 15):
        m.bar((x, 7, -1), (x, -5, 1.2), 0.6, "steel2")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def build_escape():
    """A fire escape: a grated landing with railings, a ladder, a lit door."""
    m = V.Model(46, 16, 35)
    m.box(-22, 5, 14, 22, 7, 15, "steel2")
    m.box(-22, -7, 14, 22, -6.2, 15.5, "steel2")
    for x in np.arange(-22, 22, 1.5):                              # the grating
        m.box(x, -7, 14.5, x + 0.5, 6, 15, "steel2")
    for y in np.arange(-5, 5, 3):
        m.box(-22, y, 14.5, 22, y + 0.5, 15, "gunmetal")
    for z in (19.5, 24.5):
        m.bar((-21.6, -6.6, z), (21.6, -6.6, z), 0.45, "rusty")
        for x in (-21.6, 21.6):
            m.bar((x, -6.6, z), (x, 6, z), 0.45, "rusty")
    for x in np.arange(-21.6, 22, 7.2):
        m.bar((x, -6.6, 15), (x, -6.6, 24.8), 0.5, "rusty")
        m.dot(x, -6.6, 25, "rust", 0.7)
    for x in (-17.5, -11.5):
        m.bar((x, -6.8, 0), (x, -6.8, 18), 0.5, "steel2")
    for z in np.arange(1.5, 15, 2):
        m.bar((-17.5, -6.8, z), (-11.5, -6.8, z), 0.4, "steel")
    for x in (-16, 16):
        m.bar((x, 7, 8), (x, -5, 14), 0.6, "steel2")
    m.block(3.5, 4, 15, 14.5, 7.5, 33, "steel2", 0.4)
    m.sink(4.5, 13.5, 15.5, 31.5, 4, 1.0, "corv_navy2")
    m.sink(6, 12, 24, 30, 5, 0.5, "window_dim")
    m.box(6, 4.6, 27, 12, 5, 27.5, "corv_navy")
    m.box(11.5, 4.2, 21, 12.8, 5, 21.6, "brass")
    m.block(6.5, 1.5, 32, 11.5, 5, 33.5, "gunmetal", 0.4)
    m.box(7, 1.8, 31.5, 11, 4, 32, "lamp_amber")
    m.block(-6, 1, 15, 0, 5, 19, "wood_warm2", 0.3)                    # what a tenant keeps out here
    m.cylinder((-9, 3, 15), 1.8, 3, "z", "rusty", r2=2.2)
    foliage(m, [((-9, 3, 20), 2.6)], ("pine1", "leaf2", "leaf1", "leaf3"), 6)
    m.soft = False
    m.extra["true_shade"] = True
    return m


def build_wallac():
    """Two air conditioners on brackets, fans behind guards, their pipes
    down the wall."""
    m = V.Model(30, 13, 26)
    X, Y, Z = m._grid()
    for (x, z) in ((-14, 12), (2, 5)):
        m.block(x, -5, z, x + 12, 4, z + 9.5, "hdeck", 0.6)
        m.box(x + 0.5, -4.5, z + 9.5, x + 11.5, 3.5, z + 10, "ter_conc2")
        q = np.hypot(X - x - 4.6, Z - z - 4.8)
        m.fill((q < 3.9) & (Y < -3.5) & (Y > -5.5), 0)
        m.fill((q < 3.9) & (Y > -3.5) & (Y < -3), "dark")
        a = np.mod(np.arctan2(Z - z - 4.8, X - x - 4.6) + q * 0.15 + x, TAU / 3)
        m.fill((q < 3.4) & (a < 0.9) & (Y < -3.4) & (Y > -4), "steel2")
        for rr in (4.0, 2.3):
            m.fill((np.abs(q - rr) < 0.3) & (Y < -4.5) & (Y > -5.5), "steel")
        m.fill((q < 0.8) & (Y < -3.5) & (Y > -5.5), "gunmetal")
        for yy in np.arange(1.2, 8.6, 1.3):
            m.sink(x + 9.2, x + 11.4, z + yy, z + yy + 0.6, -5, 0.5, "dark")
        for bx in (x + 1.5, x + 10.5):
            m.bar((bx, 4.5, z - 3), (bx, -4, z - 0.4), 0.5, "steel2")
            m.box(bx - 0.5, -4.5, z - 0.6, bx + 0.5, 4.5, z, "steel2")
        m.bar((x + 6.5, 4.6, 0), (x + 6.5, 4.6, z), 0.7, "copper")
        m.bar((x + 7.9, 4.6, 0), (x + 7.9, 4.6, z), 0.45, "dark")
        m.box(x + 5.6, 4, z / 2, x + 8.6, 5.4, z / 2 + 0.8, "steel2")
    return m


GLYPHS = {
    "bowl": ["...#..#...", "..#..#....", "...#..#...", "..........", "##########", "#........#", ".#......#.", "..######.."],
    "planet": ["...####...", "..#....#.#", ".#......##", ".#.....##.", ".#...##.#.", ".####...#.", "###....#..", "#..####..."],
    "bolt": [".....###..", "....##....", "...##.....", "..######..", "....##....", "...##.....", "..##......", "..#......."],
    "cup": ["..#..#....", "...#..#...", ".#######..", ".#.....###", ".#.....#.#", ".#.....###", "..#####...", ".#######.."],
    "arrow": ["....##....", "...####...", "..##..##..", ".##....##.", "....##....", "...####...", "..##..##..", ".##....##."],
    "eye": ["..........", "...####...", ".##....##.", "#...##...#", "#...##...#", ".##....##.", "...####...", ".........."],
}


def sign(glyph, col, dim):
    """A neon wall sign: a deep case, its pictogram bent from tube standing
    off a dark face, transformer and conduit behind."""
    m = V.Model(36, 9, 24)
    rows = GLYPHS[glyph]
    m.block(-17, -2, 2, 17, 2, 22, "umbra_black", 1.0)
    for (x0, z0, x1, z1) in ((-17.5, 1.5, 17.5, 3), (-17.5, 21, 17.5, 22.5), (-17.5, 1.5, -16, 22.5), (16, 1.5, 17.5, 22.5)):
        m.box(x0, -3, z0, x1, -1, z1, "gunmetal2")
    for (x0, z0, x1, z1) in ((-16.5, 2, 16.5, 2.5), (-16.5, 21.5, 16.5, 22), (-17, 2, -16.5, 22), (16.5, 2, 17, 22)):
        m.box(x0, -3.5, z0, x1, -3, z1, dim)
    on = {(i, j) for j, row in enumerate(rows) for i, ch in enumerate(row) if ch == "#"}
    for (i, j) in on:                                                # tube: join each cell to its neighbours
        p = (-9 + i * 2, -3.4, 19 - j * 2)
        m.dot(p[0], p[1], p[2], col, 0.62)
        for (di, dj) in ((1, 0), (0, 1), (1, 1), (-1, 1)):
            q = (i + di, j + dj)
            if q in on and not (di and dj and ((i + di, j) in on or (i, j + dj) in on)):
                m.bar(p, (-9 + q[0] * 2, -3.4, 19 - q[1] * 2), 0.5, col)
        if (i + j) % 3 == 0:
            m.bar((p[0], -3, p[2]), (p[0], -2, p[2]), 0.3, "steel2")      # stand-offs
    for x in (-12, 12):
        m.block(x - 1, 2, 8, x + 1, 4, 11, "steel2", 0.3)
        m.bar((x, 0, 2.5), (x, 0, 0), 0.6, "steel2")
    m.block(5, -1.5, 22, 11, 1.5, 24, "gunmetal", 0.4)
    m.sag((5, 0, 23), (-6, 1, 22.3), 0.4, 0.35, "dark")
    m.soft = False
    return m


def drape(kind):
    """Something trailing over the brink of a wall."""
    m = V.Model(20, 9, 26)
    rnd = random.Random({"vine": 3, "cable": 4, "cloth": 5}[kind])
    if kind == "vine":
        foliage(m, [((-7 + k * 2.4, 1.4, 23), 2.3) for k in range(7)], ("pine2", "leaf2", "leaf1", "leaf3"), 3)
        for k in range(20):
            x, y = -9 + k * 0.92 + rnd.uniform(-0.3, 0.3), -0.8 - rnd.random() * 1.2
            n = rnd.uniform(6, 21)
            z = 23.0
            while z > 23 - n:                                          # a stem with leaves either side
                x += rnd.uniform(-0.25, 0.25)
                m.box(x - 0.25, y, z - 0.5, x + 0.25, y + 0.5, z, "pine1")
                if rnd.random() < 0.62:
                    s = rnd.choice((-1, 1))
                    m.box(x + s * 0.5 - 0.5, y - 0.4, z - 0.6, x + s * 0.5 + 0.5, y + 0.4, z + 0.3, rnd.choice(("leaf1", "leaf2", "leaf2", "leaf3")))
                z -= 0.5
            if k % 3 == 0:
                m.dot(x, y - 0.2, 23 - n, "teal_glow", 0.6)
    elif kind == "cable":
        for k, (x0, x1, s, c) in enumerate(((-9, 7, 12, "dark"), (-6, 9, 18, "gunmetal2"), (-8, 3, 7, "rusty"), (0, 9, 10, "corv_navy"), (-9, 9, 15, "war_red2"))):
            m.sag((x0, -0.5 - k * 0.45, 24), (x1, -0.5 - k * 0.45, 24), s, 0.45, c)
        m.block(-3.5, -2.8, 15.5, 2.5, 1, 22.5, "gunmetal", 0.5)
        m.sink(-2.5, 1.5, 16.5, 21.5, -2.8, 0.5, "gunmetal2")
        m.box(-2, -2.8, 20, -1.2, -2.2, 20.8, "lamp_amber")
        m.box(0, -2.8, 20, 0.8, -2.2, 20.8, "lamp_green")
        text(m, -2, 1.2, 18, -2.8, "stencil", 3, 0.5)
        for x in (-9, 0, 8):
            m.block(x - 1, -2.5, 23, x + 1, 1, 24.5, "steel2", 0.3)
    else:
        X, Y, Z = m._grid()
        fold = -0.6 + 0.8 * np.sin(X * 0.95) * (1 - 0.35 * Z / 24)
        hem = 3 + np.abs(X) * 0.34 + 0.6 * np.sin(X * 0.95)
        cl = (np.abs(X) < 8) & (Z < 24) & (Z > hem) & (np.abs(Y - fold) < 0.55)
        m.fill(cl, "umbra_violet")
        m.fill(cl & (np.abs(X) > 7.2), "corv_gold2")
        m.fill(cl & (Z < hem + 1.2), "corv_gold")
        m.fill(cl & (np.abs(np.hypot(X, Z - 14) - 3.6) < 0.5), "corv_gold")
        m.fill(cl & (np.hypot(X, Z - 14) < 1.6), "corv_gold")
        for x in np.arange(-7.5, 8, 1.5):
            m.bar((x, -0.6, 3 + abs(x) * 0.34), (x, -0.6, 1.6 + abs(x) * 0.34), 0.3, "corv_gold2")
        m.bar((-9.5, -0.4, 24.4), (9.5, -0.4, 24.4), 0.7, "bare_metal")
        for x in (-9.5, 9.5):
            m.dot(x, -0.4, 24.4, "corv_gold", 1.0)
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------ overhead

def festoon(kind):
    """A line of lights hung between two posts 5 tiles apart (hung by its top)."""
    m = V.Model(80, 8, 22)
    X, Y, Z = m._grid()

    def zat(x):
        u = (x + 40) / 80.0
        return 20.5 - 9 * 4 * u * (1 - u)
    for x in np.arange(-40, 40, 0.5):
        m.dot(x, 0, zat(x), "dark", 0.45)
    if kind == "lantern":
        for k in range(6):
            x = -33.5 + k * 13.2
            z = zat(x) - 5.2
            c, rib = (("ember", "red_dark") if k % 2 else ("window_dim", "ochre2"))
            m.ellipsoid((x, 0, z), (3.4, 3.4, 3.5), c)
            r = np.hypot(X - x, Y)
            body = (r < 3.6) & (np.abs(Z - z) < 3.4) & (m.g > 0)
            m.fill(body & (np.mod(Z - z + 40, 1.7) < 0.5) & (r > 1.5), rib)
            for s in (-1, 1):
                m.cylinder((x, 0, z + s * 3.4 - 0.4), 1.7, 0.9, "z", "corv_gold2")
            m.bar((x, 0, z + 3.6), (x, 0, zat(x)), 0.3, "dark")
            m.bar((x, 0, z - 3.6), (x, 0, z - 6.4), 0.45, "corv_gold")
            m.bar((x, 0, z - 5), (x, 0, z - 6.6), 0.75, "war_red")
    else:
        for k in range(13):
            x = -37 + k * 6.2
            z = zat(x)
            c = ("window_dim", "umbra_violet", "teal_glow_dim")[k % 3]
            m.cylinder((x, 0, z - 1.4), 0.75, 1.2, "z", "gunmetal")
            m.dot(x, 0, z - 2.4, c, 1.25)
    m.soft = False
    return m


def build_pole():
    """The post a line of lights hangs from: a planted foot, collars, a small
    sign and a hooked arm."""
    m = V.Model(14, 14, 46)
    m.block(-6, -6, 0, 6, 6, 4, "gunmetal2", 1.0)
    m.block(-6.5, -6.5, 3.3, 6.5, 6.5, 4.3, "steel2", 1.0)
    m.block(-5, -5, 3.3, 5, 5, 4.3, "ter_soil", 0.8)
    m.box(-5, -6.5, 1, 5, -5.8, 1.5, "cyan_dim")
    foliage(m, [((-3, -3, 5), 2.2), ((3, 2.6, 5), 2.4), ((3, -3.2, 4.6), 1.8), ((-3, 3, 5), 2.0)], ("pine2", "leaf2", "leaf1", "leaf3"), 4)
    m.cylinder((0, 0, 4), 1.5, 39, "z", "gunmetal", r2=1.1)
    for z in (12, 26, 39.5):
        m.cylinder((0, 0, z), 2.2, 1.4, "z", "steel2")
    m.block(-2.6, -3, 28, 2.6, -1.4, 37, "umbra_black", 0.4)
    m.box(-2.6, -3.3, 28.2, 2.6, -2.9, 28.7, "umbra_seam")
    for k, z in enumerate((30, 32, 34)):
        text(m, -1.8, 1.9, z, -3, "umbra_seam", 20 + k, 1.0)
    for s in (-1, 1):
        m.bar((0, 0, 41), (s * 4.6, 0, 43), 0.5, "steel2")
        m.dot(s * 4.8, 0, 43, "bare_metal", 0.7)
    m.dot(0, 0, 44, "corv_gold2", 1.1)
    m.extra["true_shade"] = True
    return m


def build_column():
    """A service column: a fluted shaft with collars, a curved holo band,
    pipes and cable up its side, plant on its head."""
    m = V.Model(26, 24, 74)
    X, Y, Z = m._grid()
    m.block(-12, -11, 0, 12, 11, 4, "gunmetal2", 1.5)
    m.block(-10.5, -9.5, 4, 10.5, 9.5, 5.5, "steel2", 1.5)
    m.box(-10.5, -11.4, 2.4, 10.5, -10.8, 2.9, "umbra_seam")
    m.block(-8, -7, 5, 8, 7, 66, "umbra_black", 2.0)
    for x in np.arange(-6.5, 6, 3.0):
        m.box(x, -7.4, 6, x + 1.0, -6.8, 65, "gunmetal2")
    for z in (17, 46, 62):
        m.block(-9.5, -8.5, z, 9.5, 8.5, z + 2.5, "gunmetal", 2.0)
        m.block(-9, -9, z + 0.8, 9, 9, z + 1.6, "steel2", 2.0)
        for x in range(-7, 8, 7):
            m.dot(x, -8.9, z + 0.4, "bare_metal", 0.5)
    m.block(-7.6, -8.8, 22, 7.6, -7, 43, "corv_navy2", 0.6)                    # the holo band
    for k in range(9):
        text(m, -6.6, 6.8, 23.4 + k * 2.1, -8.8, "cyan_dim" if k % 4 else "helix_glow", 30 + k, 1.0)
    for z in (21.5, 43):
        m.box(-8, -9.2, z, 8, -7, z + 0.8, "steel2")
    for (y, r, c) in ((-3, 1.2, "copper"), (0.4, 0.9, "pipe"), (3.2, 1.3, "hdeck2")):
        m.bar((9.4, y, 5), (9.4, y, 64), r, c)
        for z in range(12, 62, 12):
            m.cylinder((9.4, y, z), r + 0.5, 1, "z", "steel2")
    m.sag((-8.6, -4, 58), (-8.6, -4, 25), 0, 0.45, "dark")
    m.block(-10.4, -6, 30, -7.6, -1, 37, "gunmetal", 0.5)
    m.box(-9.8, -6.4, 34.6, -8.8, -5.9, 35.6, "lamp_green")
    m.block(-11, -10, 65.5, 11, 10, 69.5, "gunmetal2", 1.5)
    m.box(-10, -10.4, 67, 10, -9.8, 67.6, "umbra_seam")
    K.radiator(m, -8, -7, 2, 7, 69.5)
    m.block(4, -6, 69, 9, 0, 72.5, "gunmetal", 0.6)
    for y in np.arange(-5.4, -0.6, 1.0):
        m.box(4.6, y, 72, 8.4, y + 0.5, 72.5, "dark")
    K.antenna(m, 6, 5, 69, 73)
    return m


def build_mast():
    """A floodlight mast for the apron: a braced lattice tower, a ladder, a
    head of hooded lamps."""
    m = V.Model(28, 24, 96)
    m.block(-9, -9, 0, 9, 9, 3, "ter_conc2", 1.0)
    K.hazard(m, K.ring_of_rect(m, -9, -9, 9, 9, 1.5))

    def leg(z):
        return 6.2 - z * 0.036
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.block(sx * 6 - 1.4, sy * 6 - 1.4, 3, sx * 6 + 1.4, sy * 6 + 1.4, 4.5, "steel2", 0.4)
            m.bar((sx * leg(0), sy * leg(0), 3), (sx * leg(82), sy * leg(82), 82), 0.75, "opt_iron", r2=0.6)
    zs = [4 + k * 13 for k in range(7)]
    for k, (z0, z1) in enumerate(zip(zs, zs[1:])):
        a, b = leg(z0), leg(z1)
        s = 1 if k % 2 else -1
        for q in (-1, 1):
            m.bar((-s * a, q * a, z0), (s * b, q * b, z1), 0.42, "steel2")
            m.bar((q * a, -s * a, z0), (q * b, s * b, z1), 0.42, "steel2")
            m.bar((-b, q * b, z1), (b, q * b, z1), 0.42, "steel2")
            m.bar((q * b, -b, z1), (q * b, b, z1), 0.42, "steel2")
    for x in (-1.3, 1.3):
        m.bar((x, -leg(6) - 0.6, 5), (x, -leg(82) - 0.6, 82), 0.32, "steel")
    for z in range(6, 82, 2):
        m.bar((-1.3, -leg(z) - 0.6, z), (1.3, -leg(z) - 0.6, z), 0.3, "steel")
    m.block(-3.6, 5.2, 7, 3.6, 8.4, 15, "gunmetal", 0.6)                       # its switch box
    m.block(-13, -6, 82, 13, 6, 84, "gunmetal2", 0.8)
    for x in np.arange(-12, 13, 2):
        m.box(x, -5, 83.5, x + 0.5, 5, 84.4, "steel2")
    m.bar((-12.6, 5.6, 88), (12.6, 5.6, 88), 0.35, "steel2")
    for x in (-9.4, -3.1, 3.1, 9.4):
        m.bar((x, -1, 84), (x, -3, 89), 0.6, "steel2")
        m.block(x - 2.8, -7, 85.5, x + 2.8, -3, 92, "gunmetal", 0.6)
        m.sink(x - 2.2, x + 2.2, 86.2, 91.3, -7, 0.5, "lamp_white")
        m.box(x - 0.2, -7, 86.2, x + 0.2, -6.6, 91.3, "gunmetal2")
        m.box(x - 3, -8.5, 91.6, x + 3, -5, 92.2, "gunmetal2")
        for z in (87, 88.5, 90):
            m.box(x - 2, -3, z, x + 2, -2.2, z + 0.6, "steel2")
    K.antenna(m, 0, 3, 84, 94)
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------ street things

def stall(kind):
    """A market stall: a panelled counter under a striped roof, shelves of
    goods behind it, stools or crates in front."""
    noodle = kind == "noodle"
    m = V.Model(48, 28, 36)
    rnd = random.Random(8 if noodle else 9)
    a, b, neon = (("war_red2", "fabric_oat2", "lamp_amber") if noodle else ("corv_navy", "umbra_violet", "cyan"))
    m.block(-21, -8, 0, 21, -2, 10, "wood_warm2" if noodle else "gunmetal2", 0.5)
    for x in range(-20, 20, 6):
        m.sink(x, x + 5, 1.5, 6.5, -8, 0.5, "wood_warm" if noodle else "umbra_black")
        m.box(x + 2.2, -8.4, 3.6, x + 2.8, -7.4, 4.8, "brass")
    m.block(-22.5, -9.5, 10, 22.5, -1, 11.2, "bare_metal" if not noodle else "wood_warm", 0.6)
    m.box(-21, -9, 9.3, 21, -8.4, 9.8, neon)
    m.block(-21, 8, 0, 21, 11, 25, "umbra_black", 0.5)
    for z in (12, 18):
        m.box(-20, 4.6, z, 20, 8, z + 0.7, "steel2")
        x = -19.5
        while x < 18:
            w, h = rnd.uniform(1.4, 3), rnd.uniform(2.2, 4.6)
            c = rnd.choice(("ochre", "teal2", "war_red", "leaf1", "corv_navy", "helix_white2", "fabric_rust"))
            if rnd.random() < 0.5:
                m.cylinder((x + w / 2, 6.4, z + 0.7), w / 2, h, "z", c)
                m.cylinder((x + w / 2, 6.4, z + 0.7 + h), w / 3, 0.7, "z", "steel")
            else:
                m.box(x, 5.2, z + 0.7, x + w, 7.6, z + 0.7 + h, c)
                m.box(x + 0.4, 5, z + 1.4, x + w - 0.4, 5.4, z + 2.2, "stencil")
            x += w + 0.5
    if noodle:
        for k, x in enumerate((-15, -5.5)):
            m.block(x - 4.4, -7.6, 11, x + 4.4, -2, 12, "gunmetal", 0.4)
            m.cylinder((x, -4.8, 12), 3.8, 4, "z", "steel")
            m.cylinder((x, -4.8, 15), 4.2, 0.8, "z", "bare_metal")
            m.cylinder((x, -4.8, 15.2), 3.4, 0.8, "z", "ochre2" if k else "red2")
            for q in range(7):
                m.dot(x + rnd.uniform(-2.2, 2.2), -4.8 + rnd.uniform(-2.2, 2.2), 16, rnd.choice(("ochre", "leaf3", "stencil")), 0.6)
            for s in (-1, 1):
                m.block(x + s * 4.2 - 0.6, -5.8, 13.6, x + s * 4.2 + 0.6, -3.8, 14.6, "gunmetal2", 0.3)
        m.bar((-5.5, -4.8, 16), (-2.4, -3, 20), 0.35, "wood_warm")
        for x in (3, 8, 13, 18):                                               # bowls, chopsticks across
            m.cylinder((x, -5.4, 11.2), 1.1, 1.6, "z", "helix_white", r2=2.0)
            m.cylinder((x, -5.4, 12.4), 1.5, 0.5, "z", "ochre")
            m.bar((x - 2, -6, 13), (x + 2, -4.4, 13), 0.28, "wood_warm")
        for x in (-15, -5, 5, 15):
            m.cylinder((x, -12, 0), 1.6, 0.6, "z", "gunmetal2")
            m.bar((x, -12, 0), (x, -12, 5), 0.5, "steel2")
            m.cylinder((x, -12, 4.6), 2.1, 1.4, "z", "war_red")
            m.cylinder((x, -12, 4.8), 2.3, 0.5, "z", "bare_metal")
    else:
        for x in range(-18, 18, 9):
            m.block(x, -7.4, 11, x + 6.5, -2.6, 12, "dark", 0.4)
            c = rnd.choice(("cyan_dim", "teal_glow_dim", "engine_dim"))
            m.box(x + 0.4, -4.2, 12, x + 6.1, -3.4, 17.6, "gunmetal")
            m.box(x + 0.9, -4.5, 12.6, x + 5.6, -4, 17, c)
            for k in range(3):
                text(m, x + 1.3, x + 5.2, 13.2 + k * 1.2, -4.7, "helix_glow", x + k + 40, 0.5)
            for q in range(4):
                m.box(x + 0.8 + q * 1.3, -6.8, 12, x + 1.8 + q * 1.3, -5.2, 12.5, rnd.choice(("copper", "atlas_green", "gold", "steel")))
        for x in (-19, 15):
            m.block(x, -13, 0, x + 6, -9.6, 4.5, "rusty", 0.3)
            m.box(x + 0.5, -12.5, 3.5, x + 5.5, -10.1, 4.5, "dark")
            for q in range(6):
                m.block(x + 0.8 + (q % 3) * 1.6, -12.2 + (q // 3) * 1.1, 3.6, x + 1.9 + (q % 3) * 1.6, -11.4 + (q // 3) * 1.1, 5 + q % 2 * 0.6, rnd.choice(("copper", "steel", "brass", "atlas_green")), 0.2)
    for x in (-21.6, 21.6):
        m.bar((x, -7.4, 11), (x, -7.4, 27), 0.5, "steel2")
        m.bar((x, 8.4, 0), (x, 8.4, 32), 0.6, "steel2")
        m.bar((x, 8, 24), (x, -6, 28), 0.4, "steel2")
    cloth_roof(m, -23, 23, -12, 12, 27, 33, a, b, 4.6, 2.2)
    for x in range(-20, 21, 8):
        if noodle:                                                              # paper lanterns
            m.ellipsoid((x, -11.4, 22.6), (1.7, 1.7, 1.9), "ember")
            for z in (20.6, 24.2):
                m.cylinder((x, -11.4, z), 0.9, 0.5, "z", "corv_gold2")
        else:
            m.box(x - 2.4, -11.8, 23.4, x + 2.4, -11, 24.2, "cyan_dim")
        m.bar((x, -11.4, 24.4), (x, -11.4, 27), 0.28, "dark")
    m.extra["true_shade"] = True
    return m


def build_steamer():
    """A street vent: a ribbed housing round a grille glowing from below."""
    m = V.Model(28, 20, 11)
    m.block(-13, -9, 0, 13, 9, 6, "gunmetal2", 1.0)
    m.box(-11, -7, 2.5, 11, 7, 6, 0)
    m.box(-11, -7, 2.5, 11, 7, 3, "dark")
    m.box(-9, -5, 3, 9, 5, 3.5, "ember")
    for x in np.arange(-11, 11, 2.0):
        m.box(x, -7, 4.8, x + 1, 7, 6, "steel2")
    for y in (-2.5, 2):
        m.box(-11, y, 4.4, 11, y + 0.6, 5.6, "gunmetal")
    for (x0, y0, x1, y1) in ((-12, -8, 12, -7), (-12, 7, 12, 8), (-12, -8, -11, 8), (11, -8, 12, 8)):
        m.box(x0, y0, 5.5, x1, y1, 6.6, "steel2")
    for x in np.arange(-11.5, 12, 3.6):
        m.box(x, -9.5, 0, x + 1, -8.8, 5.4, "steel2")
    m.cylinder((10, 6, 6), 1.7, 3.2, "z", "copper")
    m.cylinder((10, 6, 8.4), 2.4, 0.8, "z", "steel2")
    m.box(-12, -9.6, 1, -9, -9, 3, "hazard")
    return m


def build_booth():
    """A holo booth: a glazed cabin with a lit screen, a shelf and a handset,
    a sign on its hood."""
    m = V.Model(22, 20, 40)
    m.block(-9.5, -8.5, 0, 9.5, 8.5, 1.5, "gunmetal2", 1.0)
    m.box(-7.5, -7, 1.5, 7.5, 5, 2, "gunmetal")
    m.block(-9, 5, 1.5, 9, 8, 32, "umbra_black", 0.8)
    for s in (-1, 1):
        x = s * 8.6
        for y in (-7.4, 4.8):
            m.bar((x, y, 1.5), (x, y, 32), 0.75, "gunmetal2")
        for z in (7, 18, 29):
            m.box(min(x - 0.4, x + 0.4), -7, z, max(x - 0.4, x + 0.4), 5, z + 0.8, "steel2")
        m.box(x - 0.25, -7, 7.8, x + 0.25, 5, 29, "glass")
    m.block(-6.6, 4, 13, 6.6, 5.4, 27, "gunmetal2", 0.6)
    m.sink(-5.8, 5.8, 13.8, 26.2, 4, 0.5, "cyan_dim")
    m.box(-2.2, 4, 18.6, 2.2, 4.6, 24.6, "engine_halo")
    m.ellipsoid((0, 4.3, 22.4), (1.5, 0.6, 1.8), "helix_glow")
    m.ellipsoid((0, 4.3, 18.8), (2.8, 0.6, 1.9), "helix_glow")
    for k, z in enumerate((14.6, 16)):
        text(m, -5, 5, z, 3.9, "helix_glow", 60 + k, 0.5)
    m.block(-6.6, 0.6, 9.6, 6.6, 5, 11, "steel2", 0.6)
    for k in range(8):
        m.box(-3 + (k % 4) * 1.5, 1.4 + (k // 4) * 1.3, 11, -2 + (k % 4) * 1.5, 2.2 + (k // 4) * 1.3, 11.5, "cyan_dim" if k % 3 else "lamp_amber")
    m.bar((-7.6, 3.6, 16), (-7.6, 3.6, 21), 0.6, "dark")
    m.sag((-7.6, 3.2, 16), (-5, 3, 11), 1.6, 0.3, "dark")
    m.block(-10, -9, 32, 10, 9, 34, "gunmetal2", 1.2)
    m.box(-9, -9.4, 32.6, 9, -8.8, 33.1, "umbra_seam")
    m.block(-8, -8, 34, 8, -5.4, 40, "umbra_black", 0.6)
    m.box(-7.5, -8.4, 34.4, 7.5, -8, 34.9, "umbra_seam")
    m.box(-7.5, -8.4, 39, 7.5, -8, 39.5, "umbra_seam")
    text(m, -5.6, 5.8, 35.8, -8.4, "umbra_seam", 71, 2.0)
    K.greebles(m, K.rect_mask(m, -8, -4, 8, 8), 34, 5, seed=4)
    m.extra["true_shade"] = True
    return m


def build_bollard():
    m = V.Model(9, 9, 11)
    m.cylinder((0, 0, 0), 3.8, 1, "z", "gunmetal2")
    m.cylinder((0, 0, 1), 3.0, 0.6, "z", "steel2")
    m.cylinder((0, 0, 1), 2.3, 7, "z", "gunmetal", r2=2.0)
    m.cylinder((0, 0, 3), 2.5, 0.8, "z", "hazard")
    m.cylinder((0, 0, 6.2), 1.7, 1.2, "z", "lamp_amber")
    for k in range(4):
        a = k * TAU / 4 + 0.78
        m.bar((2 * math.cos(a), 2 * math.sin(a), 6), (2 * math.cos(a), 2 * math.sin(a), 7.6), 0.35, "steel2")
    m.cylinder((0, 0, 7.4), 2.6, 1.2, "z", "steel2")
    m.cylinder((0, 0, 8.6), 2.6, 1.3, "z", "gunmetal", r2=0.8)
    m.soft = False
    return m


# ------------------------------------------------------------ the spaceport

def build_seats():
    """Lounge seating, back to back: shells with sewn cushions on a beam,
    armrests, a charging strip, someone's bag."""
    m = V.Model(58, 22, 16)
    m.block(-27, -1.6, 2, 27, 1.6, 4, "gunmetal", 0.6)
    for x in (-22, 0, 22):
        m.bar((x, 0, 3), (x, -5.5, 0.5), 0.8, "steel2")
        m.bar((x, 0, 3), (x, 5.5, 0.5), 0.8, "steel2")
        for y in (-6, 6):
            m.cylinder((x, y, 0), 1.3, 0.7, "z", "gunmetal2")
    m.block(-28, -0.7, 4, 28, 0.7, 14, "gunmetal2", 0.4)
    m.box(-28, -0.4, 14, 28, 0.4, 14.6, "cyan_dim")
    for i in range(5):
        x = -27 + i * 11
        c, seam = ("corv_navy", "corv_navy2") if i != 3 else ("war_red2", "red_dark")
        for s in (-1, 1):
            m.block(x, min(s * 1, s * 9.4), 4, x + 9.2, max(s * 1, s * 9.4), 5, "steel2", 1.0)
            m.block(x + 0.2, min(s * 1.4, s * 9), 5, x + 9, max(s * 1.4, s * 9), 7, c, 1.2)
            m.box(x + 4.4, min(s * 2.4, s * 8.6), 6.5, x + 4.9, max(s * 2.4, s * 8.6), 7, seam)
            m.block(x + 0.2, min(s * 0.8, s * 2.6), 7, x + 9, max(s * 0.8, s * 2.6), 13.4, c, 0.8)
            m.box(x + 1, min(s * 2.2, s * 2.8), 10, x + 8.2, max(s * 2.2, s * 2.8), 10.5, seam)
    for i in range(6):
        x = -28.2 + i * 11.05
        for s in (-1, 1):
            m.bar((x + 0.6, s * 2, 4), (x + 0.6, s * 2, 9), 0.4, "steel2")
            m.bar((x + 0.6, s * 1.6, 9.4), (x + 0.6, s * 8.4, 9.4), 0.6, "gunmetal")
    m.block(-21, -7.6, 7, -16, -4, 10.4, "rusty", 0.8)
    m.box(-21, -7.8, 9, -16, -7.2, 9.5, "brass")
    m.sag((-20, -6, 10.4), (-17, -6, 10.4), -1.2, 0.35, "bark2")
    m.extra["true_shade"] = True
    return m


def build_trolley():
    """A luggage trolley piled with cases: ribbed shells, straps, tags."""
    m = V.Model(28, 16, 20)
    m.block(-12, -6, 2, 10, 6, 3, "steel", 0.8)
    m.box(-11, -5, 2.6, 9, 5, 3.2, "gunmetal")
    for x in (-9.5, 8):
        for y in (-5.4, 5.4):
            wheel(m, x, y, 1.3, 1.0)
    for y in (-5.5, 5.5):
        m.bar((10.5, y, 2), (12, y, 15), 0.55, "steel2")
    m.bar((12, -5.5, 15), (12, 5.5, 15), 0.8, "opt_yellow")
    m.bar((11.2, -5.5, 9), (11.2, 5.5, 9), 0.4, "steel2")
    for (x0, y0, z0, x1, y1, z1, c, c2) in ((-11, -5, 3.2, -2, 5, 10.8, "corv_navy", "corv_navy2"), (-1, -5, 3.2, 9, 0.8, 8.8, "war_red2", "red_dark"),
                                            (-1, 1.2, 3.2, 9, 5, 12.8, "fabric_oat2", "ochre2"), (-10, -4, 10.8, -3, 4, 15.4, "ochre2", "bark"), (0, -4, 8.8, 7, 0, 12.4, "teal2", "corv_navy")):
        m.block(x0, y0, z0, x1, y1, z1, c, 0.8)
        for x in np.arange(x0 + 1.4, x1 - 1, 1.6):                          # moulded ribs
            m.box(x, y0 + 0.8, z1 - 0.5, x + 0.6, y1 - 0.8, z1, c2)
            m.box(x, y0, z0 + 1, x + 0.6, y0 + 0.4, z1 - 1, c2)
        mx = (x0 + x1) / 2
        m.box(mx - 1.2, y0 - 0.4, z1 - 2, mx + 1.2, y0 + 0.2, z1 - 1.4, "bare_metal")
        for x in (x0 + 0.4, x1 - 0.9):
            m.box(x, y0 - 0.2, z0, x + 0.5, y0 + 0.4, z0 + 0.8, "steel2")
    m.box(-3.4, -5.4, 6, -2.4, -4.9, 8, "stencil")
    m.box(-7, -5.2, 3.2, -6.3, 5.2, 11, "hazard_k")
    return m


def build_gate():
    """A gate to the apron: an arch you walk under with a sign over it."""
    m = voxlib.Model(80, 14, 58)
    for s in (-1, 1):
        x = s * 34
        m.box(x - 5, -6, 0, x + 5, 6, 5, "gunmetal2")
        m.box(x - 3.5, -4, 5, x + 3.5, 4, 44, "umbra_black")
        m.box(x - 0.8, -5, 6, x + 0.8, -4, 42, "cyan")
        for z in (12, 26, 38):
            m.box(x - 4.5, -5, z, x + 4.5, 5, z + 2, "gunmetal")
    m.box(-38, -5, 42, 38, 5, 47, "gunmetal2")
    m.box(-38, -6, 43, 38, -5, 44, "cyan")
    m.box(-20, -4, 47, 20, 2, 58, "umbra_black")
    m.box(-20, -5, 47, 20, -4, 48, "lamp_amber")
    m.box(-20, -5, 57, 20, -4, 58, "lamp_amber")
    for i in range(3):                               # chevrons to the pads
        for k in range(7):
            x = -13 + i * 10 + k
            for w in (0, 1):
                kit_station.vox(m, x + 0.5, -4.5, 55 - (k if k < 4 else 6 - k) - w, "window_dim")
    kit_station.greebles(m, kit_station.rect_mask(m, -34, -3, -22, 4) | kit_station.rect_mask(m, 22, -3, 34, 4), 47, 8, seed=3)
    return m


def containers(seed):
    """A stack of freight containers, two or three high: corrugated sides,
    corner castings, locking bars, stencils."""
    m = V.Model(56, 26, 44)
    rnd = random.Random(seed)
    cols = [("blue2", "blue"), ("rust2", "rust"), ("atlas_green2", "atlas_green"), ("ochre2", "ochre"), ("hdeck2", "hdeck")]

    def box(x0, z0, w):
        c, c2 = rnd.choice(cols)
        x1 = x0 + w
        m.box(x0 + 0.5, -12, z0, x1 - 0.5, 12, z0 + 13, c)
        for x in np.arange(x0 + 2.5, x1 - 2.5, 2.0):
            m.box(x, -12.5, z0 + 1.5, x + 1.0, 12.5, z0 + 12, c2)               # corrugation
            m.box(x, -11.5, z0 + 13, x + 1.0, 11.5, z0 + 13.5, c2)
        for y in (-13, 12):
            for z in (z0, z0 + 12.5):
                m.box(x0, y, z, x1, y + 1, z + 1.5, c2)
        for x in (x0, x1 - 1.5):
            for y in (-13, 11.5):
                m.box(x, y, z0, x + 1.5, y + 1.5, z0 + 14, c2)
                for z in (z0, z0 + 12.6):
                    m.box(x - 0.2, y - 0.2, z, x + 1.7, y + 1.7, z + 1.4, "steel2")
        for x in (x0, x1 - 1):
            m.box(x, -13, z0 + 12.6, x + 1, 13, z0 + 14, c2)
        mx = x0 + w / 2.0
        m.box(mx - 5.5, -13, z0 + 5, mx + 5.5, -12.4, z0 + 10, "stencil")
        text(m, mx - 4.8, mx + 4.6, z0 + 7.6, -13.1, "dark", seed * 9 + x0 + z0, 1.5)
        text(m, mx - 4.8, mx + 1.6, z0 + 5.8, -13.1, "dark", seed * 7 + x0 + z0, 0.5)
        for x in (x1 - 8, x1 - 5):                                              # locking bars and handles
            m.bar((x, -13, z0 + 1), (x, -13, z0 + 13), 0.4, "steel")
            m.box(x - 0.3, -13.2, z0 + 5, x + 1.8, -12.6, z0 + 5.6, "bare_metal")
    box(-28, 0, 56)
    if seed % 3 == 0:
        box(-28, 14, 27)
        box(1, 14, 27)
        box(-14, 28, 40)
    elif seed % 3 == 1:
        box(-22, 14, 50)
    else:
        box(-28, 14, 56)
        box(-28, 28, 27)
    m.soft = False
    return m


def build_globe():
    """A slowly turning holo planet (turned by the scene)."""
    m = V.Model(46, 46, 40)
    x, y, z = m._grid()
    r = np.sqrt(x ** 2 + y ** 2 + (z - 20) ** 2)
    shell = np.abs(r - 14.5) < 0.45
    lon = np.arctan2(y, x)
    lat = np.arcsin(np.clip((z - 20) / 14.5, -1, 1))
    land = (np.sin(lon * 2 + 1.2 * np.sin(lat * 3)) + np.sin(lon * 3 + lat * 4) * 0.7 + np.cos(lat * 5) * 0.4
            + 0.35 * np.sin(lon * 9 + lat * 7) * np.cos(lat * 11)) * np.cos(lat)
    ring = np.abs(np.mod(lat / (math.pi / 8) + 0.5, 1) - 0.5) < 0.05
    mer = np.abs(np.mod(lon / (math.pi / 6) + 0.5, 1) - 0.5) * np.cos(lat) < 0.035
    m.fill(shell & (ring | mer), "engine_rim")
    m.fill(shell & (land > 0.66), "teal_glow_dim")
    m.fill((np.abs(r - 15) < 0.4) & (land > 1.25), "cyan_dim")                 # high ground
    m.fill(shell & (np.abs(lat) > 1.22), "helix_white2")
    for k in range(9):                                                         # cities
        a, b = k * 2.4, math.sin(k * 1.7) * 0.8
        m.dot(15 * math.cos(a) * math.cos(b), 15 * math.sin(a) * math.cos(b), 20 + 15 * math.sin(b), "lamp_amber", 0.7)
    q = np.hypot(x, y)
    tilt = np.abs(z - 20 - x * 0.25) < 0.4
    m.fill((np.abs(q - 20) < 0.4) & tilt, "umbra_seam")
    m.fill((np.abs(q - 21.8) < 0.4) & tilt & (np.mod(lon * 18 / math.pi, 1) < 0.6), "umbra_violet")
    m.ellipsoid((20, 0, 25), (1.5, 1.5, 1.5), "helix_glow")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def build_globe_base():
    """The projector the globe floats over: stepped rings, lens, emitters."""
    m = V.Model(48, 46, 14)
    X, Y = K.xy(m)
    q = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.col(q <= 22.5, 0, 2, "gunmetal2")
    m.col(q <= 21, 2, 4, "gunmetal")
    m.col((q <= 21.4) & (q > 20.6) & (np.mod(a / TAU * 24, 1) < 0.6), 2.4, 3, "cyan_dim")
    m.col(q <= 18, 0, 8, "umbra_black")
    m.col((q <= 18.4) & (np.mod(a / TAU * 32, 1) < 0.16), 4, 7.5, "gunmetal")
    m.col((q <= 17.4) & (q > 16.6), 7.5, 8.5, "cyan")
    m.col(q <= 11, 0, 10.5, "gunmetal")
    m.col((q <= 13.5) & (q > 11.6) & (np.mod(a / TAU * 16, 1) < 0.5), 8, 9, "gunmetal2")
    m.col((q <= 11) & (q > 8.6), 10, 12.5, "steel2")
    m.col(q <= 8.4, 10, 11.5, "cyan_dim")
    m.col(q <= 3.4, 11, 12.5, "helix_glow")
    for k in range(4):
        t = k * TAU / 4 + TAU / 8
        x, y = math.cos(t) * 15, math.sin(t) * 14
        m.block(x - 1.6, y - 1.6, 8, x + 1.6, y + 1.6, 11, "gunmetal2", 0.6)
        m.bar((x, y, 11), (x * 0.86, y * 0.86, 13), 0.8, "steel2", r2=0.45)
        m.dot(x * 0.84, y * 0.84, 13, "cyan", 0.6)
    return m


# ------------------------------------------------------------ the showroom

def build_truss():
    """A lighting gantry that stands behind a hull on show."""
    m = voxlib.Model(120, 14, 74)
    for s in (-1, 1):
        x = s * 54
        m.box(x - 5, -6, 0, x + 5, 6, 3, "gunmetal2")
        for z in range(3, 62):
            for (dx, dy) in ((-3, -3), (2, -3), (-3, 2), (2, 2)):
                kit_station.vox(m, x + dx + 0.5, dy + 0.5, z, "steel2")
            k = z % 10
            kit_station.vox(m, x - 3 + k * 0.55, -2.5, z, "gunmetal")
        m.box(x - 0.6, -4, 6, x + 0.6, -3, 56, "umbra_seam")
    for z in (60, 66):
        for y in (-3, 2):
            m.box(-57, y, z, 57, y + 1, z + 1, "steel2")
    for x in range(-56, 56):
        k = (x + 56) % 12
        kit_station.vox(m, x + 0.5, -2.5, 60 + (k if k < 6 else 12 - k), "gunmetal")
    for x in range(-44, 45, 22):
        m.box(x - 3, -6, 53, x + 3, 0, 60, "umbra_black")
        m.box(x - 2, -7, 53, x + 2, -5, 57, "lamp_white")
    m.box(-24, -5, 63, 24, -3, 73, "umbra_black")
    m.box(-24, -5.6, 63, 24, -4, 64, "umbra_seam")
    m.box(-24, -5.6, 72, 24, -4, 73, "umbra_seam")
    for x in range(-20, 20, 5):
        m.box(x, -5.6, 66, x + 3, -4, 70, "cyan_dim")
    return m


def build_spec():
    """A plinth with the ship's details on a holo panel."""
    m = V.Model(28, 16, 30)
    m.block(-7.5, -5.5, 0, 7.5, 5.5, 1.5, "gunmetal2", 1.2)
    m.block(-6, -4.2, 1.5, 6, 4.2, 2.5, "steel2", 1.0)
    m.block(-4, -3, 2.5, 4, 3, 10, "umbra_black", 1.0)
    m.box(-3, -3.4, 3.6, 3, -2.9, 8.6, "gunmetal2")
    m.box(-3.4, -3.6, 9, 3.4, -3, 9.5, "cyan")
    m.block(-5, -3.6, 10, 5, 3.6, 11.5, "steel2", 0.8)
    m.block(-13, -0.8, 12, 13, 0.8, 29, "corv_navy2", 0.6)
    for (x0, z0, x1, z1) in ((-13, 12, 13, 12.8), (-13, 28.2, 13, 29), (-13, 12, -12.2, 29), (12.2, 12, 13, 29)):
        m.box(x0, -1.4, z0, x1, 0, z1, "cyan_dim")
    m.bar((-10, -0.9, 22), (0, -0.9, 22), 0.9, "helix_glow", r2=0.4)             # the hull in outline
    m.bar((-9, -0.9, 20), (-5, -0.9, 22), 0.4, "helix_glow")
    m.bar((-9, -0.9, 24), (-5, -0.9, 22), 0.4, "helix_glow")
    text(m, -11, 6, 25.6, -1.2, "helix_glow", 90, 1.5)
    for k in range(4):
        text(m, 3, 10.5, 23.4 - k * 1.8, -1.2, "cyan_dim", 91 + k, 0.8)
        m.box(-11, -1.2, 18.2 - k * 1.5, -11 + (8, 13, 6, 10)[k], -0.8, 18.8 - k * 1.5, "cyan_dim")
        m.box(-11 + (8, 13, 6, 10)[k], -1.2, 18.2 - k * 1.5, 3, -0.8, 18.8 - k * 1.5, "engine_halo")
    m.soft = False
    return m


def build_rope():
    """A post and rope barrier, two tiles long."""
    m = V.Model(38, 7, 13)
    for x in (-17, 17):
        m.cylinder((x, 0, 0), 2.6, 0.7, "z", "gunmetal2")
        m.cylinder((x, 0, 0.7), 1.9, 0.6, "z", "corv_gold2")
        m.cylinder((x, 0, 1), 0.8, 9.6, "z", "corv_gold")
        m.cylinder((x, 0, 9.4), 1.2, 0.8, "z", "corv_gold2")
        m.dot(x, 0, 11.4, "corv_gold", 1.2)
    m.sag((-16.4, 0, 9.8), (16.4, 0, 9.8), 4.2, 0.75, "war_red", n=26)
    for x in (-15.8, 15.8):
        m.dot(x, 0, 9.4, "corv_gold2", 1.0)
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ------------------------------------------------------------ the undercity

def build_ducts():
    """Fat ducts on saddles with flanged joints, a bypass valve and a control
    cabinet."""
    m = V.Model(72, 28, 18)
    X, Y, Z = m._grid()
    m.block(-36, -13, 0, 36, 13, 2, "gunmetal2", 0.6)
    for x in np.arange(-34, 35, 4):
        m.box(x, -12, 1.8, x + 0.5, 12, 2.4, "gunmetal")
    for (y, r, c) in ((6, 5.5, "hdeck2"), (-6, 4, "rust2")):
        cz = 3 + r
        m.bar((-38, y, cz), (38, y, cz), r, c)
        m.fill((np.hypot(Y - y, Z - cz) < r + 0.3) & (np.mod(X + 40, 3.5) < 0.5) & (m.g > 0), "gunmetal" if c == "hdeck2" else "rusty")
        for x in range(-33, 36, 14):
            for dx in (0, 1.4):
                m.cylinder((x + dx, y, cz), r + 0.9, 0.9, "x", "steel2")
            for k in range(8):
                a = k * TAU / 8
                m.dot(x + 1.1, y + math.cos(a) * (r + 0.6), cz + math.sin(a) * (r + 0.6), "bare_metal", 0.5)
            m.box(x - 0.4, y - r * 0.7, 2, x + 2.8, y + r * 0.7, 4, "gunmetal")
    m.fill((np.hypot(Y - 6, Z - 8.5) < 5.7) & (np.abs(X + 15) < 1.2) & (m.g > 0), "hazard")
    m.cylinder((0, -6, 9), 1.8, 6, "z", "copper")
    m.cylinder((0, -6, 11), 2.4, 1, "z", "steel2")
    wheel_r = np.hypot(X, Y + 6)
    m.fill((Z > 15) & (Z < 16.2) & (((wheel_r < 4.2) & (wheel_r > 3.2)) | ((wheel_r < 3.6) & ((np.abs(X) < 0.5) | (np.abs(Y + 6) < 0.5)))), "war_red")
    m.block(14, -11.5, 2, 26, -2, 13.5, "gunmetal", 0.8)
    m.sink(15, 25, 4, 12.5, -11.5, 0.5, "gunmetal2")
    m.sink(16, 24, 8, 12, -11, 0.5, "corv_navy2")
    text(m, 16.6, 23.6, 10.2, -10.8, "cyan_dim", 3, 1.0)
    text(m, 16.6, 21.6, 8.8, -10.8, "cyan_dim", 4, 0.5)
    for k, c in enumerate(("lamp_green", "lamp_amber", "lamp_amber", "dark")):
        m.box(16.5 + k * 1.9, -11.3, 5.4, 17.5 + k * 1.9, -10.6, 6.4, c)
    m.bar((26, -7, 6), (31, -6, 6), 0.8, "copper")
    m.soft = False
    return m


def build_fan():
    """A big roof fan's housing (the blades turn: vx_cd_fan_blades)."""
    m = V.Model(44, 44, 12)
    X, Y = K.xy(m)
    q = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    sq = (np.abs(X) <= 22) & (np.abs(Y) <= 22)
    m.col(sq & (q > 18), 0, 10, "gunmetal2")
    m.col(sq & (q > 20.4) & (np.abs(X) < 21) & (np.abs(Y) < 21), 10, 10.5, "hdeck2")
    m.col((q > 18) & (q <= 20), 10, 11.5, "gunmetal")
    m.col((q > 18) & (q <= 19.6) & (np.mod(a / TAU * 24, 1) < 0.5), 11, 11.5, "hazard")
    m.col((q > 18) & (q <= 19.6) & (np.mod(a / TAU * 24, 1) >= 0.5), 11, 11.5, "hazard_k")
    m.col(q <= 18, 0, 1, "ember")
    m.col((q <= 18) & (np.mod(X + 30, 4) < 1), 0.5, 1.5, "dark")
    m.col((q <= 18) & (q > 15), 0, 1.5, "dark")
    m.col((q <= 18) & (q > 17.2) & (np.mod(a / TAU * 36, 1) < 0.3), 1, 9, "steel2")
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.block(sx * 18.6 - 2, sy * 18.6 - 2, 10, sx * 18.6 + 2, sy * 18.6 + 2, 11, "steel2", 0.6)
            m.dot(sx * 18.6, sy * 18.6, 11.2, "bare_metal", 0.8)
    for x in np.arange(-19, 18, 4.5):
        m.sink(x, x + 3.2, 2.5, 7.5, -22, 0.5, "dark")
        m.box(x, -22, 4.8, x + 3.2, -21.4, 5.3, "steel2")
    return m


def build_fan_blades():
    """Five pitched blades on a spinner, thin at the trailing edge."""
    m = V.Model(36, 36, 5)
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    a = np.mod(np.arctan2(Y, X) + d * 0.045, TAU / 5)
    bl = (d < 17) & (a < 0.66) & (d > 2)
    z = 0.8 + 2.4 * (1 - a / 0.66)
    m.col(bl, z, z + 0.8, "hdeck3")
    m.col(bl & (d > 15.4), z, z + 0.8, "opt_yellow")
    m.col(d < 4.5, 0, 3, "gunmetal2")
    m.col(d < 3.6, 3, 4, "opt_yellow2")
    m.col(d < 2, 4, 5, "steel2")
    m.soft = False
    return m


# ------------------------------------------------------------ what moves

def hovercar(c, c2, glow):
    """A hover car: a wedge body with arches, a glazed cabin with a roof panel,
    four lift pods, a spoiler, lamps and tail light."""
    m = V.Model(38, 20, 13)
    X, Y, Z = m._grid()
    nose = np.clip((X - 3) / 14.5, 0, 1)
    tail = np.clip((-X - 13) / 4.5, 0, 1)
    half = 7.8 - 2.6 * nose ** 2.2 - 0.8 * tail
    top = 7.4 - 3.0 * nose ** 1.5 - 0.6 * tail
    ay = np.abs(Y)
    body = (np.abs(X) < 17.5) & (ay < half) & (Z > 2 + 0.8 * nose) & (Z < top - 1.1 * np.clip((ay - half + 2) / 2, 0, 1) ** 2)
    m.fill(body, c)
    m.fill(body & (Z < 3.2), c2)
    m.fill(body & (np.abs(Z - 5) < 0.3) & (ay > half - 0.6), c2)
    cab = np.clip(1 - ((X + 3.2) / 9.2) ** 4, 0, 1)
    roof = 7 + 3.8 * cab ** 0.6
    cabin = (np.abs(X + 3.2) < 9.2) & (ay < 5.9 - (Z - 7) * 0.42) & (Z >= 6) & (Z < roof)
    m.fill(cabin, "glass")
    m.fill(cabin & (Z > roof - 0.8) & (np.abs(X + 4) < 5), c)
    m.fill(cabin & (np.abs(X + 4) < 0.5) & (ay > 4), c)
    m.fill(body & (ay < 4.2) & (np.abs(X - 9) < 0.35) & (Z > top - 1.2), c2)
    m.fill(body & (np.abs(ay - 2.6) < 0.35) & (X > 9) & (Z > top - 0.9), c2)
    m.fill(body & (np.abs(X + 3) < 0.3) & (ay > half - 0.8), c2)                # door line
    for x in (-11, 9.5):
        for s in (-1, 1):
            y = s * (7.6 if x < 0 else 6.4)
            m.block(x - 3.2, y - 1.5, 1.2, x + 3.2, y + 1.5, 4.4, "gunmetal2", 1.2)
            m.box(x - 2.3, y - 1, 0.6, x + 2.3, y + 1, 1.3, glow)
    m.box(-9, -4, 1, 7, 4, 2, "gunmetal")
    m.box(-8, -0.8, 0.5, 6, 0.8, 1, glow)
    for s in (-1, 1):
        m.box(15.2, min(s * 1.8, s * 4), 3.4, 17, max(s * 1.8, s * 4), 4.2, "lamp_white")
        m.block(-15.6, s * 5 - 0.4, 6, -13.6, s * 5 + 0.4, 9, c2, 0.3)
        m.bar((3.6, s * 6, 7), (3.6, s * 7.6, 7.6), 0.5, c2)
    m.box(-17.8, -6, 4.6, -16.6, 6, 5.4, "lamp_red")
    m.block(-17, -7, 8.8, -13.4, 7, 9.6, c2, 0.5)
    m.soft = False
    return m


def build_drone():
    """A parcel drone: four ducted rotors on arms, a sensor eye, a strapped
    carton slung under it."""
    m = V.Model(28, 24, 16)
    X, Y, Z = m._grid()
    m.block(-5.5, -3.6, 9, 5.5, 3.6, 12.4, "opt_yellow", 1.2)
    m.block(-3.6, -2.4, 12.2, 2.6, 2.4, 13.6, "gunmetal2", 0.8)
    for x in (-2.6, -1.2, 0.2):
        m.box(x, -1.8, 13.4, x + 0.6, 1.8, 14, "dark")
    m.dot(5.4, 0, 10.6, "dark", 1.9)
    m.dot(6.6, 0, 10.6, "cyan", 1.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 9, sy * 7
            m.bar((sx * 4, sy * 2.6, 11), (cx, cy, 11.6), 0.75, "gunmetal")
            q = np.hypot(X - cx, Y - cy)
            m.fill((np.abs(q - 4) < 0.5) & (np.abs(Z - 12.4) < 1.1), "steel2")
            a = np.mod(np.arctan2(Y - cy, X - cx) + sx * sy * 0.5, math.pi)
            m.fill((q < 3.4) & (a < 0.42) & (np.abs(Z - 13) < 0.4), "hdeck3")
            m.cylinder((cx, cy, 10.8), 1.1, 2.6, "z", "dark")
            m.dot(cx + sx * 4, cy, 12.4, "lamp_red" if sx < 0 else "lamp_green", 0.6)
    m.block(-5, -4, 0, 5, 4, 7, "wood_warm", 0.3)
    m.box(-5.1, -0.6, 0, 5.1, 0.6, 7.2, "fabric_oat")
    m.box(-0.5, -4.2, 0, 0.5, 4.2, 7.2, "dark")
    m.box(1.4, -4.2, 2.6, 4.2, -3.8, 5, "stencil")
    text(m, 1.8, 4, 3.6, -4.3, "dark", 3, 0.5)
    for x in (-3, 3):
        for y in (-2, 2):
            m.bar((x, y, 6.8), (x, y, 9.2), 0.35, "dark")
    m.soft = False
    m.extra["true_shade"] = True
    return m


def build_barge():
    """A river barge: a plated hull with rubbing strakes and tyres, a planked
    deck, lashed cargo, a lit wheelhouse with a funnel."""
    m = V.Model(108, 36, 28)
    X, Y, Z = m._grid()
    bow = np.clip((X - 30) / 23.5, 0, 1)
    half = 16.4 * np.sqrt(np.clip(1 - bow ** 2.2, 0, 1))
    ay = np.abs(Y)
    on = (np.abs(X) < 53.5) & (ay < half)
    sheer = 7.6 + 2.6 * bow ** 2
    rim = on & ((ay > half - 1.3) | (X < -52.2) | (bow > 0.955))
    m.fill(on & (Z < 5), "war_gun")
    m.fill(rim & (Z < sheer), "rusty")
    m.fill(rim & (Z < 2.2), "red2")
    m.fill(rim & (Z > sheer - 0.8) & (Z < sheer + 0.4), "bare_metal")
    m.fill(rim & (np.mod(X + 60, 9) < 0.5) & (Z > 2) & (Z < sheer - 1), "rust2")
    deck = on & ~rim & (Z > 4) & (Z < 5)
    m.fill(deck & (Z > 4.5), "wood_warm2")
    m.fill(deck & (np.mod(Y + 20, 2) < 0.5), "bark2")
    for x in range(-44, 30, 12):                                              # tyres along the side
        t = np.hypot(X - x, Z - 4.4)
        m.fill((t < 2.6) & (t > 1.1) & (Y < -15.4) & (Y > -17.4), "hazard_k")
    rnd = random.Random(4)
    for k, x in enumerate(range(-22, 28, 13)):
        for y in (-12.5, 1):
            h = rnd.randint(10, 14)
            c, c2 = rnd.choice((("blue2", "blue"), ("rust2", "rust"), ("ochre2", "ochre"), ("atlas_green2", "atlas_green"), ("hdeck2", "hdeck")))
            m.box(x, y, 5, x + 11, y + 11.5, h, c)
            for q in np.arange(x + 0.8, x + 10.4, 1.7):
                m.box(q, y - 0.4, 6, q + 0.8, y + 11.9, h - 0.8, c2)
                m.box(q, y + 0.6, h, q + 0.8, y + 10.9, h + 0.4, c2)
            for (cx, cy) in ((x, y), (x + 10, y), (x, y + 10.5), (x + 10, y + 10.5)):
                m.box(cx, cy, 5, cx + 1, cy + 1, h + 0.5, "steel2")
            m.sag((x + 5.5, y - 0.6, h + 0.6), (x + 5.5, y + 12, h + 0.6), -0.4, 0.45, "hazard_k")
            m.box(x + 5, y - 0.8, 5, x + 6, y - 0.3, h, "hazard_k")
    m.block(-46, -9, 5, -28, 9, 16.5, "atlas_cream2", 1.0)
    m.block(-48, -10.5, 16.5, -26, 10.5, 18.5, "war_red2", 1.2)
    for x in np.arange(-44.6, -31, 3.6):
        m.sink(x, x + 2.8, 9.5, 14, -9, 0.5, "window_dim")
    m.box(-46, -9.4, 8, -28, -8.8, 8.7, "war_red2")
    for y in np.arange(-7.6, 6, 3.6):
        m.box(-28.4, y, 9.5, -27.8, y + 2.8, 14, "window_dim")
    m.cylinder((-41, 4, 18), 2.4, 6.5, "z", "gunmetal")
    m.cylinder((-41, 4, 21), 2.6, 1.6, "z", "war_red")
    m.cylinder((-41, 4, 24), 1.6, 0.8, "z", "dark")
    m.block(-37, -5, 18.5, -32, 0, 20.5, "gunmetal2", 0.6)
    K.antenna(m, -31, 0, 18.5, 26)
    m.bar((-31, -3, 23), (-31, 3, 23), 0.35, "steel")
    for y in (-15, 15):
        for x in range(-24, 34, 8):
            m.bar((x, y, 7), (x, y, 10.8), 0.45, "steel2")
            if y < 0:
                m.dot(x, y, 11.4, "lamp_amber", 0.8)
        m.bar((-24, y, 10.4), (32, y, 10.4), 0.35, "steel2")
    m.cylinder((41, 0, 5), 2.6, 3, "z", "gunmetal")
    m.cylinder((41, 0, 8), 3.2, 0.8, "z", "steel2")
    m.dot(50, 0, 11, "lamp_green", 0.9)
    return m


def koi(phase):
    """A holo fish: a scaled body that bends as it swims, fins and a forked
    tail like gauze."""
    m = V.Model(50, 24, 13)
    X, Y, Z = m._grid()
    u = np.clip((20 - X) / 37.0, 0, 1)                     # 0 nose .. 1 tail
    mid = np.sin(u * 3.4 + phase) * u * 5
    w = 4.8 * np.sin(math.pi * np.minimum(1.0, u * 0.86 + 0.12)) + 0.35
    dy, dz = (Y - mid) / w, (Z - 6.3) / np.maximum(w * 0.72, 0.6)
    e = dy * dy + dz * dz
    body = (e < 1) & (X < 20) & (X > -17)
    m.fill(body, "engine_dim")
    scale = np.mod(np.floor(X * 1.0) + np.floor((Y - mid) * 1.0), 2) == 0
    m.fill(body & scale & (dz > 0), "cyan_dim")
    patch = np.sin(X * 0.55 + 1) + np.sin((Y - mid) * 1.1 + X * 0.2) > 0.75
    m.fill(body & patch & (dz > -0.3), "ember")
    m.fill(body & (np.abs(Y - mid) < 0.5) & (dz > 0.4), "helix_glow")
    for s in (-1, 1):                                       # side fins: rays with gaps
        fx, fy = 9 - X, s * (Y - mid) - w
        fin = (fy > -0.5) & (fy < 5.5) & (fx > fy * 0.5) & (fx < 3 + fy * 0.9) & (np.abs(Z - 5.4) < 0.5)
        m.fill(fin & (np.mod(np.floor(fx * 2 - fy), 3) > 0), "engine_ring")
    ty = math.sin(3.4 + phase) * 5
    tx = -15.5 - X
    for s in (-1, 1):
        lobe = (tx > 0) & (tx < 8.5) & (np.abs(Z - 6.3) < 0.5)
        c = ty + s * tx * 0.62 + math.sin(phase) * tx * 0.3
        m.fill(lobe & (np.abs(Y - c) < 1.5 - tx * 0.1) & (np.mod(np.floor((Y - c) * 2 + tx * 0.4), 3) != 1), "engine_ring")
    dorsal = (np.abs(Y - mid) < 0.5) & (X > -6) & (X < 9) & (Z > 6) & (Z < 9.6 + np.sin((X + 6) / 15 * math.pi) * 2)
    m.fill(dorsal, "engine_ring")
    for s in (-1, 1):
        m.dot(16.6, s * 2.1, 8.2, "helix_glow", 0.7)
        m.bar((19, s * 1.4, 5), (22, s * 2.6, 4), 0.3, "cyan_dim")
    m.soft = False
    return m


MODELS = {
    "vx_cd_planter": lambda: planter(1, "umbra_seam", ["leaf1", "leaf3", "leaf2"]),
    "vx_cd_planter_v2": lambda: planter(2, "lamp_amber", ["leaf3", "ter_moss", "leaf1"]),
    "vx_cd_tree": lambda: tree(5, "pine2", "teal2", "teal_glow"),
    "vx_cd_tree_v2": lambda: tree(11, "corv_navy", "umbra_violet", "umbra_seam", 46),
    "vx_cd_awning": lambda: awning("war_red2", "fabric_oat2", "lamp_amber"),
    "vx_cd_awning_v2": lambda: awning("teal2", "corv_navy", "teal_glow"),
    "vx_cd_balcony": lambda: balcony(1),
    "vx_cd_balcony_v2": lambda: balcony(2),
    "vx_cd_escape": build_escape,
    "vx_cd_wallac": build_wallac,
    "vx_cd_sign_bowl": lambda: sign("bowl", "lamp_amber", "ember"),
    "vx_cd_sign_planet": lambda: sign("planet", "cyan", "umbra_violet"),
    "vx_cd_sign_bolt": lambda: sign("bolt", "umbra_seam", "cyan_dim"),
    "vx_cd_sign_cup": lambda: sign("cup", "teal_glow", "teal_glow_dim"),
    "vx_cd_sign_arrow": lambda: sign("arrow", "red_glow", "red_glow_dim"),
    "vx_cd_sign_eye": lambda: sign("eye", "umbra_seam", "red_glow_dim"),
    "vx_cd_drape": lambda: drape("vine"),
    "vx_cd_drape_v2": lambda: drape("cable"),
    "vx_cd_drape_v3": lambda: drape("cloth"),
    "vx_cd_festoon": lambda: festoon("lantern"),
    "vx_cd_festoon_v2": lambda: festoon("bulb"),
    "vx_cd_pole": build_pole,
    "vx_cd_column": build_column,
    "vx_cd_mast": build_mast,
    "vx_cd_stall": lambda: stall("noodle"),
    "vx_cd_stall_v2": lambda: stall("tech"),
    "vx_cd_steamer": build_steamer,
    "vx_cd_booth": build_booth,
    "vx_cd_bollard": build_bollard,
    "vx_cd_seats": build_seats,
    "vx_cd_trolley": build_trolley,
    "vx_cd_gate": build_gate,
    "vx_cd_stack": lambda: containers(3),
    "vx_cd_stack_v2": lambda: containers(7),
    "vx_cd_stack_v3": lambda: containers(5),
    "vx_cd_globe": build_globe,
    "vx_cd_globe_base": build_globe_base,
    "vx_cd_truss": build_truss,
    "vx_cd_spec": build_spec,
    "vx_cd_rope": build_rope,
    "vx_cd_ducts": build_ducts,
    "vx_cd_fan": build_fan,
    "vx_cd_fan_blades": build_fan_blades,
    "vx_cd_car": lambda: hovercar("war_red", "war_gun2", "umbra_seam"),
    "vx_cd_car_v2": lambda: hovercar("hdeck3", "corv_navy", "cyan_dim"),
    "vx_cd_car_v3": lambda: hovercar("opt_yellow", "war_gun2", "ember"),
    "vx_cd_drone": build_drone,
    "vx_cd_barge": build_barge,
    "vx_cd_koi_0": lambda: koi(0.0),
    "vx_cd_koi_1": lambda: koi(1.6),
    "vx_cd_koi_2": lambda: koi(3.2),
    "vx_cd_koi_3": lambda: koi(4.7),
}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a if a in MODELS else "vx_cd_" + a for a in args if not a.startswith("--")] or list(MODELS)
    for n in names:
        if n not in MODELS:
            sys.exit("unknown model %s (choose from %s)" % (n, ", ".join(MODELS)))
        m = MODELS[n]()
        if not isinstance(m, V.Model):
            # no more empty layers on top than the one the shader needs to
            # light the roof: every one costs the ray (finer.py trims its own)
            m.sz = min(m.sz, int(m.heights().max()) + 1)
            m.g = m.g[:, :, :m.sz]
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
