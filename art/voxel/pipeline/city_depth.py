"""Galaxy at Large capital city DEPTH kit (vx_cd_*): the things that give a
city street height and life (godot/src/planets/city_depth.gd places them).
Things on the walls (balconies, awnings, fire escapes, signs), things strung
overhead (lantern lines), planted beds and trees, tall columns and masts,
street stalls, cargo stacks, and the parts that move (hover cars, drones,
river barges, holo fish, fans).

Same look as city.py: dark bodies, neon used as thin lines. Large lit areas
use the *_dim glows, since the full ones wash out to white under the lamps.
Camera-facing (south) faces are at min y.

Run from the repo root:
    python3 art/voxel/pipeline/city_depth.py [names...] [--fast]
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402


# ------------------------------------------------------------- plants

def fern(m, rnd, x, y, z, h, mat, tip):
    """A tuft of blades leaning out from (x, y)."""
    for _ in range(5):
        a = rnd.uniform(0, math.tau)
        n = rnd.randint(max(2, h - 2), h)
        for k in range(n):
            r = (k / n) ** 1.5 * 2.6
            K.vox(m, x + math.cos(a) * r, y + math.sin(a) * r, z + k, tip if k == n - 1 else mat)


def planter(seed, flower, mats):
    m = V.Model(48, 18, 18)
    rnd = random.Random(seed)
    m.box(-24, -9, 0, 24, 9, 5, "gunmetal2")
    m.box(-24, -9, 4, 24, 9, 5, "steel2")
    m.box(-22, -7, 3, 22, 7, 5, "ter_soil")
    m.box(-22, -9, 1, 22, -8, 2, "cyan_dim")
    for x in (-24, -8, 7, 23):
        m.box(x, -9, 0, x + 1, -8, 5, "steel2")
    for _ in range(26):
        fern(m, rnd, rnd.uniform(-20, 20), rnd.uniform(-5, 5), 5, rnd.randint(4, 9), rnd.choice(mats), rnd.choice(mats))
    for _ in range(9):
        x, y, h = rnd.uniform(-20, 20), rnd.uniform(-5.5, 5), rnd.randint(8, 12)
        K.column(m, x, y, 5, h, "leaf2")
        K.vox(m, x, y, h, flower)
    return m


def tree(seed, dark, mid, tip, h=52):
    """A street tree with layered foliage: dark underneath, lit only at the
    tips, so the crown has volume."""
    m = V.Model(40, 40, h)
    rnd = random.Random(seed)
    m.box(-8, -8, 0, 8, 8, 4, "gunmetal2")
    m.box(-6, -6, 3, 6, 6, 4, "ter_soil")
    m.box(-7, -8, 1, 7, -7, 2, "cyan_dim")
    KL.line3(m, (0, 0, 3), (1, 0, h * 0.5), "bark2", r=1.6)
    blobs = []
    for k in range(9):
        a = k * 2.4 + rnd.uniform(-0.3, 0.3)
        r = rnd.uniform(5, 11)
        c = (math.cos(a) * r, math.sin(a) * r, h * 0.5 + rnd.uniform(0, h * 0.28))
        KL.line3(m, (1, 0, h * 0.42), c, "bark2", r=0.8)
        blobs.append((c, rnd.uniform(5, 7.5)))
    blobs.append(((0, 0, h * 0.78), 7.5))
    for c, r in blobs:
        m.ellipsoid(c, (r, r, r * 0.62), dark)
    for c, r in blobs:
        m.ellipsoid((c[0], c[1], c[2] + r * 0.34), (r * 0.78, r * 0.78, r * 0.42), mid)
    top = m.heights()
    for i, j in zip(*np.nonzero(top > h * 0.5)):
        q = rnd.random()
        if q < 0.10:
            m.g[i, j, top[i, j] - 1] = V.M[tip]
        elif q < 0.2:
            m.g[i, j, top[i, j] - 1] = 0          # ragged leaves
    return m


# ------------------------------------------------------------ on the walls

def awning(a, b, bulbs):
    """A shop awning on brackets, a row of bulbs under its edge."""
    m = V.Model(48, 16, 14)
    for j in range(16):
        y = -8 + j
        z = 5 + j // 2
        for x in range(-24, 24):
            K.vox(m, x + 0.5, y + 0.5, z, a if (x + 24) // 4 % 2 else b)
    for x in range(-24, 24):                         # the hanging valance
        for z in range(3 if (x + 24) % 4 in (1, 2) else 4, 5):
            K.vox(m, x + 0.5, -7.5, z, a if (x + 24) // 4 % 2 else b)
    for x in range(-22, 24, 5):
        K.vox(m, x + 0.5, -6.5, 2, bulbs)
        K.vox(m, x + 0.5, -6.5, 3, "dark")
    for x in (-23, 22):
        KL.line3(m, (x, 7, 2), (x, -5, 5), "steel2")
    return m


def balcony(seed):
    """A balcony on the wall: a lit door behind, railing, plants, washing."""
    m = V.Model(40, 16, 28)
    rnd = random.Random(seed)
    m.box(-18, 6, 2, 18, 8, 28, "umbra_black")
    m.box(-7, 5, 4, 7, 7, 24, "gunmetal2")
    m.box(-6, 5, 4, 6, 6, 23, "window_dim" if seed % 2 else "cyan_dim")
    m.box(-0.5, 5, 4, 0.5, 6, 23, "dark")
    m.box(-20, -8, 1, 20, 8, 3, "gunmetal2")
    m.box(-20, -8, 2, 20, -7, 3, "steel2")
    for x in range(-20, 21, 4):
        K.column(m, min(x + 0.5, 19.5), -7.5, 3, 11, "steel2")
    m.box(-20, -8, 11, 20, -7, 12, "bare_metal")
    for y in range(-7, 7, 4):
        for x in (-19.5, 19.5):
            K.column(m, x, y + 0.5, 3, 11, "steel2")
    for x in (-20, 19):
        m.box(x, -8, 11, x + 1, 7, 12, "bare_metal")
    for x in (-15, -11, 12, 15):
        m.box(x - 1.5, -5, 3, x + 1.5, -2, 6, "rusty")
        for _ in range(3):
            fern(m, rnd, x, -3.5, 6, rnd.randint(4, 8), "leaf2", "leaf3")
    if seed % 2:
        for x in range(-18, 19):                     # a washing line
            K.vox(m, x + 0.5, -1.5, 21, "steel2")
        for (x, w, d, c) in ((-16, 6, 7, "fabric_rust"), (-8, 5, 9, "teal2"), (8, 7, 6, "fabric_oat2")):
            m.box(x, -2, 21 - d, x + w, -1, 21, c)
    else:
        m.ellipsoid((13, 1, 17), (5, 2.5, 5), "helix_white2")
        m.ellipsoid((13, -0.5, 17.5), (4, 2, 4), "gunmetal2")
        KL.line3(m, (13, 4, 4), (13, 1, 14), "steel2")
    # brackets underneath
    for x in (-15, 15):
        KL.line3(m, (x, 6, -1), (x, -5, 1), "steel2")
    return m


def build_escape():
    """A fire escape: a grated landing, a ladder to the street, a lamp."""
    m = V.Model(44, 14, 34)
    m.box(-22, 5, 14, 22, 7, 15, "steel2")
    for x in range(-22, 22):
        for y in range(-7, 5):
            if x % 3 == 0 or y % 4 == 0:
                K.vox(m, x + 0.5, y + 0.5, 15, "steel2")
    for z in (20, 24):
        m.box(-22, -7, z, 22, -6, z + 1, "rusty")
    for x in range(-22, 22, 7):
        K.column(m, x + 0.5, -6.5, 15, 25, "rusty")
    for x in (-18, -11):
        K.column(m, x + 0.5, -6.5, 0, 15, "steel2")
    for z in range(1, 15, 2):
        m.box(-18, -7, z, -10, -6, z + 1, "steel2")
    m.box(4, 5, 16, 14, 7, 32, "dark")
    m.box(4, 4, 16, 5, 7, 33, "steel2")
    m.box(13, 4, 16, 14, 7, 33, "steel2")
    m.box(6, 4, 31, 12, 6, 33, "window_dim")
    return m


def build_wallac():
    """Two air conditioners on brackets with their pipes down the wall."""
    m = V.Model(30, 11, 26)
    for (x, z) in ((-14, 12), (2, 6)):
        m.box(x, -5, z, x + 12, 4, z + 10, "hdeck")
        m.box(x, -5, z + 9, x + 12, 4, z + 10, "ter_conc2")
        for a in np.linspace(0, math.tau, 26, endpoint=False):
            K.vox(m, x + 5 + 3.6 * math.cos(a), -4.5, int(z + 4.5 + 3.6 * math.sin(a)), "dark")
        m.box(x + 4, -5, z + 4, x + 6, -4, z + 6, "dark")
        for yy in range(1, 8, 2):
            m.box(x + 9.4, -5, z + yy, x + 11.4, -4, z + yy + 0.8, "gunmetal")
        KL.line3(m, (x + 1, 4, z - 3), (x + 1, -4, z - 1), "steel2")
        KL.line3(m, (x + 10, 4, z - 3), (x + 10, -4, z - 1), "steel2")
        K.column(m, x + 6.5, 4.5, 0, z, "copper")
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
    """A neon wall sign: a framed box with one pictogram and a bar of light."""
    m = V.Model(34, 7, 24)
    rows = GLYPHS[glyph]
    m.box(-17, -2, 2, 17, 2, 22, "umbra_black")
    for z in (2, 21):
        m.box(-17, -3, z, 17, -2, z + 1, dim)
    for x in (-17, 16):
        m.box(x, -3, 2, x + 1, -2, 22, dim)
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == "#":
                for dx in range(2):
                    for dz in range(2):
                        K.vox(m, -10 + i * 2 + dx + 0.5, -2.5, 19 - j * 2 - dz, col)
    for x in (-12, 11):
        m.box(x, 2, 9, x + 1, 3.5, 11, "steel2")
        m.box(x, -1, 0, x + 1, 1, 2, "steel2")
    return m


def drape(kind):
    """Something trailing over the brink of a wall."""
    m = V.Model(20, 7, 26)
    rnd = random.Random({"vine": 3, "cable": 4, "cloth": 5}[kind])
    if kind == "vine":
        m.box(-9, 0, 22, 9, 3, 25, "leaf2")
        for x in range(-9, 9):
            n = rnd.randint(5, 20)
            for k in range(n):
                K.vox(m, x + 0.5 + (rnd.random() < 0.3), -0.5 - (k % 5 == 0), 23 - k, rnd.choice(["leaf1", "leaf2", "pine1", "leaf3"]))
            if rnd.random() < 0.35:
                K.vox(m, x + 0.5, -1.5, 23 - n, "teal_glow")
    elif kind == "cable":
        for (x0, x1, s, c) in ((-9, 7, 12, "dark"), (-6, 9, 18, "gunmetal2"), (-8, 3, 7, "rusty"), (0, 9, 10, "corv_navy")):
            for k in range(60):
                u = k / 59.0
                K.vox(m, x0 + (x1 - x0) * u, -1.0, int(24 - s * 4 * u * (1 - u)), c)
        m.box(-3, -2, 16, 2, 1, 22, "gunmetal")
        K.vox(m, -1.5, -2.5, 20, "lamp_amber")
    else:
        for x in range(-8, 8):
            for z in range(3 + abs(x) // 3, 24):
                band = (z // 5) % 4 == 1
                K.vox(m, x + 0.5, -0.5 - (math.sin(x * 0.9) > 0.3), z, "corv_gold" if band else "umbra_violet")
        m.box(-10, -1, 24, 10, 1, 25, "bare_metal")
    return m


# ------------------------------------------------------------ overhead

def festoon(kind):
    """A line of lights hung between two posts 5 tiles apart (hung by its top)."""
    m = V.Model(80, 7, 22)
    for x in range(-40, 40):
        u = (x + 40) / 80.0
        z = int(20 - 9 * 4 * u * (1 - u))
        K.vox(m, x + 0.5, 0.5, z, "dark")
        if (x + 40) % (13 if kind == "lantern" else 6) == (6 if kind == "lantern" else 3):
            if kind == "lantern":
                c = "ember" if (x + 40) // 13 % 2 else "window_dim"
                m.ellipsoid((x + 0.5, 0.5, z - 4.5), (3, 3, 3.6), c)
                m.box(x - 0.6, -0.4, z - 1.6, x + 1.6, 1.4, z - 0.5, "dark")
                m.box(x - 0.6, -0.4, z - 9, x + 1.6, 1.4, z - 8, "corv_gold")
            else:
                c = ["window_dim", "umbra_violet", "teal_glow_dim"][((x + 40) // 6) % 3]
                m.box(x, -0.5, z - 3, x + 2, 1.5, z - 1, c)
    return m


def build_pole():
    """The post a line of lights hangs from, with a planter foot."""
    m = V.Model(12, 12, 46)
    m.box(-6, -6, 0, 6, 6, 4, "gunmetal2")
    m.box(-5, -6, 1, 5, -5, 2, "cyan_dim")
    m.box(-1.5, -1.5, 4, 1.5, 1.5, 44, "gunmetal")
    for z in (12, 26, 40):
        m.box(-2.5, -2.5, z, 2.5, 2.5, z + 1.5, "steel2")
    m.box(-2, -2.5, 28, 2, -1.5, 37, "umbra_black")
    m.box(-1, -2.5, 30, 1, -1.5, 35, "umbra_seam")
    m.box(-4.5, -0.5, 43, 4.5, 0.5, 44, "steel2")
    return m


def build_column():
    """A service column: ribbed shaft, pipes up its side, a holo band."""
    m = V.Model(24, 22, 74)
    m.box(-12, -11, 0, 12, 11, 5, "gunmetal2")
    m.box(-12, -11, 3, 12, -10, 4, "umbra_seam")
    m.box(-8, -7, 5, 8, 7, 66, "umbra_black")
    for x in range(-8, 8, 4):
        m.box(x, -8, 5, x + 1, -7, 66, "gunmetal2")
    for z in (18, 48, 62):
        m.box(-9, -9, z, 9, 8, z + 3, "gunmetal")
    for z in range(24, 44):
        for x in range(-7, 7):
            on = (x * 5 + z * 3 + (x * z) % 7) % 6 < 2
            K.vox(m, x + 0.5, -8.5, z, "cyan_dim" if on else "corv_navy2")
    for (x, c) in ((9, "copper"), (10, "pipe")):
        m.box(x - 0.5, -3 + (x - 9) * 5, 5, x + 1.2, -1 + (x - 9) * 5, 64, c)
    m.box(-11, -10, 66, 11, 10, 70, "gunmetal2")
    m.box(-11, -10, 67, 11, -9, 68, "umbra_seam")
    K.radiator(m, -8, -7, 8, 7, 71)
    K.antenna(m, 5, 4, 70, 73)
    return m


def build_mast():
    """A floodlight mast for the apron: a lattice tower with a lamp head."""
    m = V.Model(26, 22, 96)
    m.box(-9, -9, 0, 9, 9, 4, "ter_conc2")
    K.hazard(m, K.ring_of_rect(m, -9, -9, 9, 9, 2))
    for z in range(4, 82):
        s = 6 - z * 0.035
        for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            K.vox(m, sx * s, sy * s, z, "opt_iron")
        k = (z - 4) % 14
        u = -s + 2 * s * (k / 13.0)
        for sy in (-1, 1):
            K.vox(m, u, sy * s, z, "steel2")
            K.vox(m, sy * s, u, z, "steel2")
    m.box(-13, -5, 82, 13, 5, 85, "gunmetal2")
    for x in (-11, -5, 1, 7):
        m.box(x, -8, 84, x + 5, -3, 92, "gunmetal")
        m.box(x + 0.6, -9, 85, x + 4.4, -8, 91, "lamp_white")
    K.antenna(m, 0, 3, 85, 94)
    return m


# ------------------------------------------------------------ street things

def stall(kind):
    """A market stall with a roof, a lit counter and its goods."""
    m = V.Model(46, 26, 36)
    rnd = random.Random(8 if kind == "noodle" else 9)
    a, b, neon = (("war_red2", "fabric_oat2", "lamp_amber") if kind == "noodle" else ("corv_navy", "umbra_violet", "cyan"))
    m.box(-21, -8, 0, 21, -2, 10, "wood_warm2" if kind == "noodle" else "gunmetal2")
    m.box(-22, -9, 10, 22, -1, 11.4, "bare_metal")
    m.box(-21, -9, 7, 21, -8, 8, neon)
    for x in range(-20, 20, 6):
        m.box(x, -9, 1, x + 4, -8, 6, "dark")
    m.box(-21, 8, 0, 21, 11, 24, "umbra_black")
    for z in (12, 18):
        m.box(-20, 5, z, 20, 8, z + 1, "steel2")
        for x in range(-19, 18, 4):
            m.box(x, 5.4, z + 1, x + 2.6, 7.4, z + rnd.randint(3, 5), rnd.choice(["ochre", "teal2", "war_red", "leaf1", "window_dim", "helix_white2"]))
    if kind == "noodle":
        for x in (-14, -3):
            m.cylinder((x, -5, 11), 4, 5, "z", "steel")
            m.cylinder((x, -5, 15), 3, 1, "z", "ember")
        for x in (6, 11, 16):
            m.cylinder((x, -5, 11), 2, 2, "z", "helix_white")
            K.vox(m, x, -5, 12, "ochre")
        for x in (-15, -5, 5, 15):
            m.cylinder((x, -12, 5), 2.3, 1, "z", "war_red")
            K.column(m, x, -12, 0, 5, "steel2")
    else:
        for x in range(-18, 18, 9):
            m.box(x, -7, 11, x + 6, -3, 13, "dark")
            m.box(x + 0.6, -5, 13, x + 5.4, -4, 18, rnd.choice(["cyan_dim", "teal_glow_dim", "engine_dim"]))
        for x in (-19, 15):
            m.box(x, -13, 0, x + 6, -9.6, 5, "rusty")
            m.box(x + 1, -12, 4, x + 5, -10.4, 6, "copper")
    for x in (-22, 21):
        m.box(x, -8, 11, x + 1, -7, 27, "steel2")
        m.box(x, 8, 0, x + 1, 9, 31, "steel2")
    for j in range(24):                               # the roof falls towards the street
        y = -12 + j
        z = 27 + j // 5
        for x in range(-23, 23):
            K.vox(m, x + 0.5, y + 0.5, z, a if (x + 23) // 5 % 2 else b)
    for x in range(-20, 21, 8):
        m.box(x - 1, -12.6, 23, x + 1, -11, 26, "ember" if kind == "noodle" else "cyan_dim")
    return m


def build_steamer():
    """A street vent: a ribbed housing round a grille glowing from below."""
    m = V.Model(26, 18, 11)
    m.box(-13, -9, 0, 13, 9, 6, "gunmetal2")
    m.box(-11, -7, 3, 11, 7, 6, "dark")
    for x in range(-11, 11, 3):
        m.box(x, -7, 5, x + 1, 7, 6, "steel2")
    m.box(-9, -5, 2, 9, 5, 3, "ember")
    for x in range(-13, 13, 4):
        m.box(x, -9, 0, x + 1, -8, 6, "steel2")
    m.cylinder((9, 6, 6), 2, 4, "z", "copper")
    return m


def build_booth():
    """A holo booth: a glazed cabin with a lit screen and a sign on top."""
    m = V.Model(20, 18, 40)
    m.box(-9, -8, 0, 9, 8, 2, "gunmetal2")
    m.box(-9, 5, 2, 9, 8, 32, "umbra_black")
    for x in (-9, 8):
        m.box(x, -8, 2, x + 1, 6, 32, "gunmetal2")
        for y in range(-6, 4):
            K.column(m, x + 0.5, y + 0.5, 8, 28, "glass")
    m.box(-6, 4, 14, 6, 5, 26, "cyan_dim")
    for z in (16, 19, 22):
        m.box(-4, 3.4, z, 3, 4.4, z + 1, "helix_glow")
    m.box(-6, 1, 10, 6, 5, 12, "steel2")
    m.box(-10, -9, 32, 10, 9, 34, "gunmetal2")
    m.box(-8, -8, 34, 8, -6, 40, "dark")
    m.box(-7, -9, 35, 7, -8, 39, "umbra_seam")
    m.box(-5, -9, 36, 5, -8, 38, "umbra_black")
    return m


def build_bollard():
    m = V.Model(8, 8, 11)
    m.cylinder((0, 0, 0), 3.5, 1.5, "z", "gunmetal2")
    m.cylinder((0, 0, 1), 2.2, 8, "z", "gunmetal")
    m.cylinder((0, 0, 6), 2.4, 1.2, "z", "lamp_amber")
    m.cylinder((0, 0, 9), 2.4, 1, "z", "steel2")
    return m


# ------------------------------------------------------------ the spaceport

def build_seats():
    """Lounge seating, back to back, with armrests and a charging strip."""
    m = V.Model(56, 20, 15)
    m.box(-27, -3, 0, 27, 3, 3, "gunmetal2")
    m.box(-28, -1, 3, 28, 1, 14, "gunmetal")
    m.box(-28, -1, 13, 28, 1, 14, "cyan_dim")
    for i in range(5):
        x = -27 + i * 11
        c = "corv_navy" if i != 3 else "war_red2"
        for s in (-1, 1):
            y0, y1 = (-9, -1) if s < 0 else (1, 9)
            m.box(x, y0, 4, x + 9, y1, 7, c)
            m.box(x, -2 if s < 0 else 1, 7, x + 9, -1 if s < 0 else 2, 13, c)
        m.box(x + 9.2, -8, 5, x + 10.6, 8, 9, "steel2")
    m.box(-21, -8, 7, -16, -4, 10, "rusty")            # someone's bag
    return m


def build_trolley():
    """A luggage trolley piled with cases."""
    m = V.Model(28, 16, 20)
    m.box(-12, -6, 2, 10, 6, 3.4, "steel")
    for x in (-10, 8):
        for y in (-6, 5):
            m.box(x - 1, y, 0, x + 1, y + 1, 2, "dark")
    for y in (-6, 5):
        K.column(m, 11.5, y + 0.5, 2, 15, "steel2")
    m.box(11, -6, 14, 12, 6, 15, "opt_yellow")
    for (x0, y0, z0, x1, y1, z1, c) in ((-11, -5, 4, -2, 5, 11, "corv_navy"), (-1, -5, 4, 9, 1, 9, "war_red2"), (-1, 1, 4, 9, 5, 13, "fabric_oat2"),
                                        (-10, -4, 11, -3, 4, 16, "ochre2"), (0, -4, 9, 7, 0, 13, "teal2")):
        m.box(x0, y0, z0, x1, y1, z1, c)
        m.box(x0 + 2, y0, z0, x0 + 3, y1, z1, "gunmetal2")
    return m


def build_gate():
    """A gate to the apron: an arch you walk under with a sign over it."""
    m = V.Model(80, 14, 58)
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
                K.vox(m, x + 0.5, -4.5, 55 - (k if k < 4 else 6 - k) - w, "window_dim")
    K.greebles(m, K.rect_mask(m, -34, -3, -22, 4) | K.rect_mask(m, 22, -3, 34, 4), 47, 8, seed=3)
    return m


def containers(seed):
    """A stack of freight containers, two or three high."""
    m = V.Model(56, 26, 44)
    rnd = random.Random(seed)
    cols = [("blue2", "blue"), ("rust2", "rust"), ("atlas_green2", "atlas_green"), ("ochre2", "ochre"), ("hdeck2", "hdeck")]

    def box(x0, z0, w):
        c, c2 = rnd.choice(cols)
        m.box(x0, -12, z0, x0 + w, 12, z0 + 14, c)
        for x in range(x0, x0 + w, 3):
            m.box(x, -13, z0 + 2, x + 1, -12, z0 + 12, c2)
        for x in (x0, x0 + w - 2):
            m.box(x, -13, z0, x + 2, 13, z0 + 14, c2)
        m.box(x0, -13, z0 + 13, x0 + w, 13, z0 + 14, c2)
        m.box(x0 + w // 2 - 5, -13, z0 + 5, x0 + w // 2 + 5, -12, z0 + 10, "stencil")
        m.box(x0 + w // 2 - 4, -13, z0 + 6, x0 + w // 2 + rnd.randint(-1, 4), -12, z0 + 7, "dark")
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
    return m


def build_globe():
    """A slowly turning holo planet (turned by the scene)."""
    m = V.Model(44, 44, 40)
    x, y, z = m._grid()
    r = np.sqrt(x ** 2 + y ** 2 + (z - 20) ** 2)
    shell = np.abs(r - 14.5) < 0.62
    lon = np.arctan2(y, x)
    lat = np.arcsin(np.clip((z - 20) / 14.5, -1, 1))
    land = np.sin(lon * 2 + 1.2 * np.sin(lat * 3)) + np.sin(lon * 3 + lat * 4) * 0.7 + np.cos(lat * 5) * 0.4 > 0.75
    lines = (np.abs(np.mod(lon / (math.pi / 6) + 0.5, 1) - 0.5) < 0.07) | (np.abs(np.mod(lat / (math.pi / 8) + 0.5, 1) - 0.5) < 0.08)
    m.fill(shell & lines, "cyan_dim")
    m.fill(shell & land, "teal_glow_dim")
    ring = (np.abs(np.hypot(x, y) - 20) < 0.8) & (np.abs(z - 20 - x * 0.25) < 0.7)
    m.fill(ring, "umbra_seam")
    return m


def build_globe_base():
    m = V.Model(48, 44, 14)
    X, Y = K.xy(m)
    for (r, z1, c) in ((22, 4, "gunmetal2"), (18, 8, "umbra_black"), (11, 12, "gunmetal"), (8, 13, "cyan_dim")):
        mk = np.hypot(X, Y) <= r
        for z in range(z1):
            m.g[mk, z] = V.M[c]
    mk = (np.hypot(X, Y) > 16.6) & (np.hypot(X, Y) <= 18)
    m.g[mk, 7] = V.M["cyan"]
    return m


# ------------------------------------------------------------ the showroom

def build_truss():
    """A lighting gantry that stands behind a hull on show."""
    m = V.Model(120, 14, 74)
    for s in (-1, 1):
        x = s * 54
        m.box(x - 5, -6, 0, x + 5, 6, 3, "gunmetal2")
        for z in range(3, 62):
            for (dx, dy) in ((-3, -3), (2, -3), (-3, 2), (2, 2)):
                K.vox(m, x + dx + 0.5, dy + 0.5, z, "steel2")
            k = z % 10
            K.vox(m, x - 3 + k * 0.55, -2.5, z, "gunmetal")
        m.box(x - 0.6, -4, 6, x + 0.6, -3, 56, "umbra_seam")
    for z in (60, 66):
        for y in (-3, 2):
            m.box(-57, y, z, 57, y + 1, z + 1, "steel2")
    for x in range(-56, 56):
        k = (x + 56) % 12
        K.vox(m, x + 0.5, -2.5, 60 + (k if k < 6 else 12 - k), "gunmetal")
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
    m = V.Model(26, 14, 30)
    m.box(-7, -5, 0, 7, 5, 2, "gunmetal2")
    m.box(-4, -3, 2, 4, 3, 11, "umbra_black")
    m.box(-4, -4, 9, 4, -3, 10, "cyan")
    m.box(-12, -1, 13, 12, 0, 28, "corv_navy2")
    for (x0, x1, z) in ((-10, 9, 25), (-10, 2, 22), (-10, 6, 20), (-10, -1, 18), (-10, 4, 16)):
        m.box(x0, -2, z, x1, -1, z + 1, "helix_glow" if z == 25 else "cyan_dim")
    m.box(-12, -1.6, 13, 12, 0, 14, "cyan_dim")
    return m


def build_rope():
    """A post and rope barrier, two tiles long."""
    m = V.Model(36, 6, 13)
    for x in (-17, 16):
        m.cylinder((x, 0, 0), 2.6, 1, "z", "gunmetal2")
        K.column(m, x, 0, 1, 11, "corv_gold")
        K.vox(m, x, 0, 11, "corv_gold2")
    for x in range(-16, 16):
        u = (x + 16) / 32.0
        z = int(9 - 4 * 4 * u * (1 - u))
        K.vox(m, x + 0.5, 0.5, z, "war_red")
        K.vox(m, x + 0.5, 0.5, z - 1, "war_red2")
    return m


# ------------------------------------------------------------ the undercity

def build_ducts():
    """Fat ducts and a valve set along the camera-side edge."""
    m = V.Model(72, 28, 18)
    m.box(-36, -13, 0, 36, 13, 3, "gunmetal2")
    for (y, r, c) in ((6, 5.5, "hdeck2"), (-6, 4, "rust2")):
        m.cylinder((-36, y, 3 + r), r, 72, "x", c)
        for x in range(-34, 36, 14):
            m.cylinder((x, y, 3 + r), r + 1, 2, "x", "steel2")
    m.cylinder((0, -6, 10), 2, 5, "z", "copper")
    m.cylinder((0, -6, 15), 4, 1.4, "z", "war_red")
    m.box(14, -11, 3, 26, -2, 13, "gunmetal")
    m.box(15, -12, 6, 25, -11, 12, "dark")
    for x in (17, 20, 23):
        m.box(x, -12, 8, x + 1, -11, 10, "lamp_amber" if x != 20 else "lamp_green")
    return m


def build_fan():
    """A big roof fan's housing (the blades turn: vx_cd_fan_blades)."""
    m = V.Model(44, 44, 12)
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    sq = (np.abs(X) <= 22) & (np.abs(Y) <= 22)
    for z in range(11):
        m.g[sq & (d > 18), z] = V.M["gunmetal2" if z < 10 else "hdeck2"]
    m.g[d <= 18, 0] = V.M["ember"]
    m.g[(d <= 18) & (d > 15), 1] = V.M["dark"]
    m.g[(d > 18) & (d < 19.4), 10] = V.M["hazard"]
    return m


def build_fan_blades():
    m = V.Model(36, 36, 5)
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    a = np.mod(np.arctan2(Y, X) + d * 0.045, math.tau / 5)
    bl = (d < 17) & (a < 0.62)
    m.g[bl, 1] = V.M["hdeck3"]
    m.g[bl & (a < 0.3), 2] = V.M["hdeck3"]
    m.g[d < 4.5, 0:4] = V.M["opt_yellow2"]
    return m


# ------------------------------------------------------------ what moves

def hovercar(c, c2, glow):
    m = V.Model(36, 18, 12)
    X, Y = K.xy(m)
    for i, j in zip(*np.nonzero((np.abs(Y) < 8) & (np.abs(X) < 17))):
        x, y = X[i, j], Y[i, j]
        nose = max(0.0, (x - 6) / 11.0)
        if abs(y) > 7.6 - nose ** 2 * 3.5:
            continue
        h = 7 - nose * 2.5
        m.g[i, j, 2:int(h)] = V.M[c]
        if -11 < x < 5 and abs(y) < 5.6:
            m.g[i, j, int(h):10] = V.M["glass"]
            if -8 < x < 1:
                m.g[i, j, 9:11] = V.M[c2]
    m.box(-17, -7.6, 3, 10, -6.6, 4, c2)
    m.box(-17, 6.6, 3, 10, 7.6, 4, c2)
    m.box(-13, -6, 1, 9, 6, 2, glow)
    for y in (-6, 4):
        m.box(-18, y, 4, -16, y + 2, 6, "lamp_red")
        m.box(14, y * 0.6, 3, 16, y * 0.6 + 2, 5, "lamp_white")
    m.box(-16, -7, 8, -13, 7, 9, c2)
    for y in (-6, 5):
        m.box(-15, y, 6, -14, y + 1, 8, c2)
    return m


def build_drone():
    """A parcel drone with a crate slung under it."""
    m = V.Model(26, 22, 16)
    m.box(-5, -4, 9, 5, 4, 13, "opt_yellow")
    m.box(3, -3, 10, 6, 3, 12, "cyan")
    for sx in (-1, 1):
        for sy in (-1, 1):
            KL.line3(m, (sx * 4, sy * 3, 11), (sx * 9, sy * 7, 12), "gunmetal")
            m.cylinder((sx * 9, sy * 7, 13), 3.8, 0.9, "z", "hdeck3")
            m.cylinder((sx * 9, sy * 7, 13), 1.2, 1.6, "z", "dark")
    m.box(-5, -4, 0, 5, 4, 7, "wood_warm")
    m.box(-0.6, -4, 0, 0.6, 4, 7, "stencil")
    for x in (-3, 3):
        K.column(m, x, 0, 7, 9, "dark")
    K.vox(m, -4.5, 0, 13, "lamp_red")
    return m


def build_barge():
    """A river barge: a low hull, cargo under nets, a lit wheelhouse."""
    m = V.Model(108, 34, 28)
    X, Y = K.xy(m)
    for i, j in zip(*np.nonzero(np.abs(X) < 54)):
        x, y = X[i, j], Y[i, j]
        bow = max(0.0, (x - 34) / 20.0)
        half = 16 * math.sqrt(max(0.0, 1 - bow ** 2))
        if abs(y) > half:
            continue
        edge = abs(y) > half - 1.6 or x < -52 or bow > 0.93
        m.g[i, j, 0:8 if edge else 5] = V.M["war_gun" if not edge else "rusty"]
        if edge:
            m.g[i, j, 7] = V.M["bare_metal"]
    rnd = random.Random(4)
    for x in range(-22, 28, 13):
        for y in (-12, 1):
            h = rnd.randint(9, 14)
            c = rnd.choice(["blue2", "rust2", "ochre2", "atlas_green2", "hdeck2"])
            m.box(x, y, 5, x + 11, y + 11, h, c)
            m.box(x, y + 5, h - 1, x + 11, y + 6, h, "dark")
            m.box(x + 5, y, h - 1, x + 6, y + 11, h, "dark")
    m.box(-46, -9, 5, -28, 9, 17, "atlas_cream2")
    m.box(-47, -10, 17, -27, 10, 19, "war_red2")
    m.box(-44, -10, 9, -30, -9, 14, "window_dim")
    m.box(-28, -7, 9, -27, 7, 14, "window_dim")
    m.cylinder((-40, 4, 19), 2, 6, "z", "gunmetal")
    K.antenna(m, -32, 0, 19, 26)
    for x in range(-24, 34, 8):
        K.column(m, x, -15, 8, 11, "steel2")
        K.vox(m, x, -15, 11, "lamp_amber")
    K.vox(m, 50, 0, 8, "lamp_green")
    return m


def koi(phase):
    """A holo fish, tail to one side or the other."""
    m = V.Model(48, 22, 12)
    for k in range(38):
        u = k / 37.0                                  # 0 nose .. 1 tail
        x = 20 - k
        y = math.sin(u * 3.4 + phase) * u * 5
        w = 4.6 * math.sin(math.pi * min(1.0, u * 0.86 + 0.12)) + 0.4
        for dy in np.arange(-w, w + 0.5, 0.8):
            for dz in range(-int(w * 0.6), int(w * 0.6) + 1):
                if (dy / w) ** 2 + (dz / max(1.0, w * 0.65)) ** 2 <= 1.05:
                    patch = math.sin(k * 0.55) + math.sin(dy * 1.1 + k * 0.2) > 0.7
                    K.vox(m, x, y + dy, 6 + dz, "ember" if patch else "cyan_dim")
        if k in (10, 11, 12, 13):
            for s in (-1, 1):
                for q in range(1, 15 - k):
                    K.vox(m, x - q * 0.7, y + s * (w + q), 5, "engine_ring")
    ty = math.sin(3.4 + phase) * 5
    for q in range(7):
        for s in (-1, 1):
            for r in (0, 0.8):
                K.vox(m, -17 - q, ty + s * (q * 0.75 + r) + math.sin(phase) * q * 0.3, 6, "engine_ring")
    for s in (-1, 1):
        K.vox(m, 17.5, s * 2.2, 8, "helix_glow")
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
        # no more empty layers on top than the one the shader needs to light
        # the roof: every one costs the ray
        m.sz = min(m.sz, int(m.heights().max()) + 1)
        m.g = m.g[:, :, :m.sz]
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
