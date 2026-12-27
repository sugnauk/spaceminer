"""The second nine planet outposts: two houses each (`vx_oh_<town>_0`, `_1`),
one landmark each (`vx_om_*`), and the pieces of what runs through them on
trestles or sleepers (`vx_ob_*`: rails, log slide, belt, legs).

    python3 outpost_second.py [name ...]     then import in Godot

Same rules as outpost_homes.py (plain houses, 64 x 34 voxels, south face at
about y = -12) and outpost_marks.py (`_0`, `_1`, `_2` are one step apart).
The plans that stand them are in godot/src/planets/towns/.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3
from outpost_homes import gable, planks, snow
from outpost_marks import lattice, ring
from settlement import door, dome, footing, pane, patch, shell

Model = V.Model


# ----------------------------------------------------------------- helpers


def rod(m, a, b, r, mat):
    """A round bar along one axis with flat ends."""
    k = [i for i in range(3) if a[i] != b[i]][0]
    g = m._grid()
    o = [i for i in range(3) if i != k]
    d = np.hypot(g[o[0]] - a[o[0]], g[o[1]] - a[o[1]])
    return m.fill((d <= r) & (g[k] >= min(a[k], b[k])) & (g[k] <= max(a[k], b[k])), mat)


def drum(m, x, y, z0, z1, r0, mat, r1=None):
    """An upright drum, drawn in or out towards the top."""
    X, Y, Z = m._grid()
    r = r0 + ((r1 if r1 is not None else r0) - r0) * np.clip((Z - z0) / max(0.5, z1 - z0), 0, 1)
    return m.fill((np.hypot(X - x, Y - y) <= r) & (Z >= z0) & (Z < z1), mat)


def courses(m, x0, x1, y, z0, z1, mat, step=3):
    for z in np.arange(z0 + step, z1, step):
        m.box(x0, y - 0.2, z, x1, y + 0.4, z + 0.5, mat)


def ribs(m, x0, x1, y, z0, z1, mat, step=2.5):
    """Corrugated sheet."""
    for x in np.arange(x0 + 0.6, x1 - 0.5, step):
        m.box(x, y - 0.4, z0, x + 1, y + 0.3, z1, mat)


def flue(m, x, y, z0, z1, mat="rock2", r=2.2):
    m.block(x - r, y - r, z0, x + r, y + r, z1, mat, 0.5)
    m.block(x - r - 0.6, y - r - 0.6, z1 - 2, x + r + 0.6, y + r + 0.6, z1 - 0.6, "rock3", 0.5)


def lamp(m, x, y, z):
    m.bar((x, y, 0), (x, y, z), 0.6, "opt_iron2")
    m.dot(x, y, z + 0.8, "lamp_amber", 1.3)


# ------------------------------------------------------------------ houses


def cryos(v):
    """Railway people: a long hut of sheet and a tall brick one, in company teal."""
    m = Model(66, 38, 38)
    if v == 0:
        m.block(-28, -9, 0, 28, 13, 14, "teal2", 0.5)
        ribs(m, -28, 28, -9, 2, 14, "teal")
        m.box(-28.4, -9.6, 0, 28.4, 13.4, 2, "rock4")
        gable(m, -28, 28, -9, 13, 14, 7, ("steel2", "gunmetal", "steel2"), 2.5)
        door(m, -18, -9, 8, 11, "ivory")
        for x in (-6, 5, 18):
            pane(m, x, -9, 5, 7, 5)
        flue(m, 10, 6, 14, 27, "opt_iron", 1.6)
        m.box(20, -14, 0, 27, -10.5, 4, "wood_warm2")
    else:
        m.block(-20, -9, 0, 12, 13, 22, "rust2", 0.5)
        courses(m, -20, 12, -9, 0, 22, "rust", 2.5)
        m.box(-20.5, -9.6, 11, 12.5, -8.8, 12.4, "ivory2")
        gable(m, -20, 12, -9, 13, 22, 8, ("teal2", "teal", "teal2"), 2)
        m.block(12, -5, 0, 27, 13, 11, "rust2", 0.5)
        courses(m, 12, 27, -5, 0, 11, "rust", 2.5)
        gable(m, 12, 27, -5, 13, 11, 5, ("teal2", "teal2"), 1.5)
        door(m, -4, -9, 7, 10, "teal")
        for x, z in ((-14, 4), (6, 4), (-14, 15), (-4, 15), (6, 15)):
            pane(m, x, -9, z, 5, 5)
        pane(m, 20, -5, 4, 6, 4)
        flue(m, -14, 6, 24, 36)
    snow(m, 12, 61 + v, 0.6)
    return m


def rime(v):
    """Log houses with a winter's snow on the roof."""
    m = Model(66, 42, 38)
    if v == 0:
        x0, x1 = -25, 17
        gable(m, x0, x1, -9, 13, 13, 12, ("bark2", "gunmetal", "bark2"), 4)
        flue(m, 6, 5, 14, 34)
        m.block(17, -5, 0, 27, 12, 9, "bark2", 0.5)              # wood under a lean-to
        for i in range(5):
            m.box(16, -8 + i * 4.4, 12 - i * 0.2, 28.5, -3.4 + i * 4.4, 13 - i * 0.2, "bark2")
        for i in range(4):
            for j in range(3):
                rod(m, (18.6 + i * 2.3, -7, 1.3 + j * 2.4), (18.6 + i * 2.3, 0, 1.3 + j * 2.4), 1.1, ("wood_warm", "wood_warm2")[(i + j) % 2])
    else:
        x0, x1 = -21, 21
        gable(m, x0, x1, -9, 13, 13, 9, ("banner", "atlas_green2", "banner"), 3)
        for i in range(8):                                    # the porch roof
            m.box(-21, -17 + i, 11 + i * 0.35, 21, -15.8 + i, 12 + i * 0.35, "atlas_green2")
        m.box(-22, -17, 0, 22, -9, 1.6, "wood_warm2")
        for x in (-20, -7, 7, 20):
            m.bar((x, -16, 0), (x, -16, 11), 0.9, "bark")
        flue(m, -12, 6, 14, 30)
    m.block(x0 + 1, -8, 0, x1 - 1, 12, 13, "bark2", 0.5)
    for i in range(5):                                        # logs, their ends crossed at the corners
        for y in (-8.4, 12):
            rod(m, (x0 - 1, y, 1.4 + i * 2.6), (x1 + 1, y, 1.4 + i * 2.6), 1.35, "wood_warm2" if i % 2 else "bark")
        for x in (x0 + 0.6, x1 - 0.6):
            rod(m, (x, -10, 2.7 + i * 2.6), (x, 14, 2.7 + i * 2.6), 1.2, "bark")
    door(m, x0 + (9 if v == 0 else 21), -9.4, 8, 10, "war_red" if v == 0 else "ivory")
    for x in ((-3, 8) if v == 0 else (-12, 12)):
        pane(m, x, -9.4, 5, 6, 4)
    snow(m, 11, 71 + v, 0.34)
    return m


def glasswater(v):
    """Whitewash and reed roofs on stone feet, above the wet."""
    m = Model(66, 40, 36)
    m.block(-26, -11, 0, 26, 14, 4, "rock4", 1)
    footing(m, (np.abs(m._grid()[0][:, :, 0]) < 26.5) & (np.abs(m._grid()[1][:, :, 0] - 1.5) < 13), 81 + v, 4)
    if v == 0:
        m.block(-23, -8, 4, 23, 12, 16, "ivory", 1)
        for x in (-23, -8, 8, 21):
            m.box(x, -8.4, 4, x + 1.8, -7.6, 16, "bark2")
        gable(m, -23, 23, -8, 12, 16, 12, ("ochre2", "ochre", "ochre2", "ochre"), 4)
        m.box(-25, 1, 27, 25, 3, 29.4, "bark2")
        door(m, 0, -8, 8, 14, "teal2")
        pane(m, -15, -8, 8, 6, 5)
        pane(m, 14, -8, 8, 6, 5)
    else:
        m.block(-23, -8, 4, 10, 12, 17, "ivory", 1)
        m.block(9, -5, 4, 24, 12, 13, "ivory2", 1)
        gable(m, -23, 10, -8, 12, 17, 9, ("blue2", "corv_navy", "blue2"), 2.5)
        gable(m, 10, 24, -5, 12, 13, 6, ("blue2", "corv_navy"), 2)
        door(m, -14, -8, 8, 14, "war_red2")
        pane(m, -3, -8, 8, 6, 5)
        pane(m, 5, -8, 8, 5, 5)
        pane(m, 17, -5, 7, 6, 4)
        flue(m, 2, 6, 18, 32, "rock4")
    for i in range(4):
        x = -14 if v else 0
        m.box(x - 5, -15 + i, 0, x + 5, -11 + i, 1 + i, "rock2")
    return m


def tribune(v):
    """Plantation houses: a verandah all along, or concrete with a garden on it."""
    m = Model(66, 44, 34)
    if v == 0:
        for x in (-23, -8, 8, 23):
            for y in (-14, 0, 13):
                m.bar((x, y, 0), (x, y, 5), 1.3, "bark2")
        m.box(-27, -17, 4, 27, 15, 5.6, "wood_warm2")
        planks(m, -27, 27, -17, 4, 5.6)
        m.block(-23, -7, 5, 23, 13, 17, "atlas_cream", 0.5)
        planks(m, -23, 23, -7, 6, 17, "atlas_cream2", 4)
        gable(m, -23, 23, -7, 13, 17, 8, ("atlas_green2", "atlas_green", "atlas_green2"), 3)
        for i in range(6):
            m.box(-27, -18 + i * 1.6, 15 + i * 0.5, 27, -16 + i * 1.6, 16 + i * 0.5, "atlas_cream2" if i % 2 else "ivory2")
        for x in (-26, -9, 9, 26):
            m.bar((x, -16.6, 5), (x, -16.6, 15), 0.7, "ivory")
        m.bar((-26, -16.6, 9), (-5, -16.6, 9), 0.5, "ivory")
        m.bar((5, -16.6, 9), (26, -16.6, 9), 0.5, "ivory")
        door(m, 0, -7, 8, 15, "atlas_green")
        pane(m, -14, -7, 8, 7, 5)
        pane(m, 14, -7, 8, 7, 5)
        for i in range(4):
            m.box(-4, -21 + i, 0, 4, -17 + i, 1.2 + i * 1.3, "wood_warm2")
    else:
        m.block(-26, -9, 0, 26, 13, 13, "ter_conc2", 1)
        m.block(-10, -6, 13, 26, 13, 24, "ter_conc", 1)
        m.box(-26.6, -9.6, 12, 26.6, 13.4, 14, "ter_conc")
        m.box(-10.6, -6.6, 23, 26.6, 13.4, 25, "ter_conc2")
        rnd = random.Random(9)
        for _ in range(26):
            m.dot(rnd.uniform(-24, -13), rnd.uniform(-6, 11), 14.5, rnd.choice(("leaf1", "leaf2", "leaf3")), rnd.uniform(1.5, 2.8))
            m.dot(rnd.uniform(-7, 23), rnd.uniform(5, 11), 25.2, rnd.choice(("leaf1", "leaf2", "leaf3")), rnd.uniform(1.2, 2.2))
        for x in (-22, -9, 3, 12):                            # creepers over the edge
            for i in range(6):
                m.dot(x + math.sin(i + x), -10, 13 - i * 1.3, "leaf2" if i % 2 else "leaf1", 1.1)
        door(m, -4, -9, 8, 10, "atlas_green")
        for x, y, z in ((-16, -9, 4), (8, -9, 4), (19, -9, 4), (-2, -6, 16), (9, -6, 16), (19, -6, 16)):
            pane(m, x, y, z, 6, 5)
    return m


def shale(v):
    """Garrison blocks of rammed earth."""
    m = Model(66, 40, 32)
    if v == 0:
        m.block(-27, -9, 0, 27, 13, 15, "ter_sand", 1)
        for x in range(-26, 26, 6):                           # crenels
            m.box(x, -9, 15, x + 3.4, -7, 17.4, "ivory2")
            m.box(x, 11, 15, x + 3.4, 13, 17.4, "ivory2")
        m.box(-27.3, -9.3, 0, 27.3, 13.3, 2.6, "rust2")
        for x in range(-24, 26, 6):
            m.box(x, -10.6, 12, x + 1.5, -9, 13.4, "bark2")
        door(m, -16, -9, 8, 10, "war_gun")
        pane(m, -3, -9, 6, 6, 4)
        pane(m, 8, -9, 6, 6, 4)
        pane(m, 19, -9, 6, 6, 4)
        m.block(10, 2, 15, 20, 10, 21, "ochre", 0.5)
        m.box(-22, 0, 15, -8, 9, 16, "war_red2")
    else:                                                     # two brick vaults side by side
        for i, x in enumerate((-13.5, 13.5)):
            X, Y, Z = m._grid()
            on = (np.abs(X - x) < 13) & (Y > -9) & (Y < 13) & (Z < 9 + 11 * np.sqrt(np.maximum(0, 1 - ((X - x) / 13) ** 2)))
            m.fill(on, "ochre")
            m.fill(on & (np.mod(Y, 3.5) < 0.6), "ochre2")
            m.fill(on & (Y < -8), "ivory2")
            m.fill(on & (np.abs(X - x) > 12) & (Z < 9), "rust2")
        door(m, -13.5, -9, 9, 11, "blue2")
        pane(m, 9, -9, 5, 6, 6)
        pane(m, 18, -9, 5, 6, 6)
        pane(m, 13.5, -9, 14, 5, 3)
        for y in range(-17, -8):
            m.box(3, y, 13.2 + (y + 17) * 0.2, 25, y + 1, 14 + (y + 17) * 0.2, "blue2" if y % 2 else "ivory")
        for x in (4, 24):
            m.bar((x, -16.4, 0), (x, -16.4, 13), 0.6, "bark2")
    return m


def wakefall(v):
    """What a ship's hull is good for when it won't fly again."""
    m = Model(66, 40, 32)
    if v == 0:                                               # a slice of the hold, on its flat side
        shell(m, -27, 27, 2, 12, 18, ("white2", "steel2", "white", "steel"), 90, 9.0, 3)
        m.block(-28, -11, 0, 28, 14, 4, "gunmetal", 0.5)
        m.box(-28, -10.6, 8, 28, -9.6, 9.6, "war_red")
        door(m, -4, -10, 9, 11, "opt_iron")
        for x in (-19, 9, 20):
            pane(m, x, -10, 5, 6, 5)
        m.block(-18, 0, 20, -10, 6, 24, "gunmetal", 1)
    else:                                                    # plate over a frame
        m.block(-24, -9, 0, 24, 13, 15, "gunmetal", 0.5)
        rnd = random.Random(91)
        for x in range(-24, 24, 8):
            for z in (0, 7.5):
                m.block(x + 0.3, -9.7, z + 0.3, x + 7.7, -8, z + 7.2, rnd.choice(("steel2", "white2", "rusty", "steel", "radiator")), 0.3)
        for i in range(9):
            m.box(-27, -11 + i * 2.8, 15 + i * 0.55, 27, -7.8 + i * 2.8, 16.2 + i * 0.55, "steel2" if i % 3 else "war_red2")
        door(m, 13, -9.6, 8, 11, "opt_yellow")
        pane(m, -15, -9.6, 5, 7, 5)
        pane(m, -2, -9.6, 5, 7, 5)
        m.bar((-20, 7, 16), (-20, 7, 28), 0.6, "steel")
        m.dot(-20, 7, 28.6, "lamp_red", 1)
    return m


def pyre(v):
    """Dark timber, steep red roofs."""
    m = Model(66, 40, 42)
    if v == 0:
        m.block(-21, -9, 0, 21, 13, 8, "rock2", 0.5)
        footing(m, (np.abs(m._grid()[0][:, :, 0]) < 22) & (np.abs(m._grid()[1][:, :, 0] - 2) < 12), 100, 4)
        m.block(-21, -9.6, 8, 21, 13.6, 17, "ivory2", 0.5)
        for x in range(-21, 22, 7):
            m.box(x - 0.7, -10, 8, x + 0.7, -9.2, 17, "bark2")
        m.box(-21.6, -10.2, 7.4, 21.6, -9, 8.8, "bark2")
        gable(m, -21, 21, -9.6, 13.6, 17, 14, ("war_red2", "rust2", "war_red2"), 3)
        door(m, -10, -9, 7, 10, "bark")
        pane(m, 6, -9, 2.6, 7, 4)
        for x in (-3.5, 10.5):
            pane(m, x, -9.6, 10.5, 5, 4.5)
        flue(m, 14, 5, 18, 38)
    else:
        m.block(-25, -9, 0, 13, 13, 14, "bark", 0.5)
        planks(m, -25, 13, -9, 0, 14, "bark2", 3)
        gable(m, -25, 13, -9, 13, 14, 11, ("rust2", "war_red2", "rust2"), 3)
        m.block(13, -4, 0, 27, 13, 9, "rock2", 1)
        gable(m, 13, 27, -4, 13, 9, 7, ("rust2", "war_red2"), 1.5)
        door(m, -5, -9, 8, 10, "ochre")
        pane(m, -17, -9, 4, 7, 5)
        pane(m, 6, -9, 4, 6, 5)
        pane(m, 20, -4, 3, 6, 4)
        flue(m, -18, 6, 16, 32)
    return m


def slagheap(v):
    """Works housing: brick under saw-tooth roofs, and tin with a stack."""
    m = Model(66, 40, 34)
    if v == 0:
        m.block(-27, -9, 0, 27, 13, 14, "rust2", 0.5)
        courses(m, -27, 27, -9, 0, 14, "rock2", 2.5)
        for k in range(3):                                    # three teeth, glass to the west
            x = -27 + k * 18
            for i in range(9):
                m.box(x + i * 2, -10, 14, x + i * 2 + 2, 14, 14 + 8 - i * 0.8, "opt_iron" if i % 3 else "gunmetal")
            m.box(x, -9, 15, x + 0.8, 13, 21, "window")
        door(m, -18, -9, 8, 10, "opt_yellow2")
        for x in (-5, 7, 19):
            pane(m, x, -9, 5, 6, 5)
        m.box(-27.4, -9.6, 0, 27.4, -8.8, 2, "rock3")
    else:
        m.block(-25, -9, 0, 21, 13, 13, "steel2", 0.5)
        ribs(m, -25, 21, -9, 0, 13, "rusty")
        for i in range(9):
            m.box(-27, -11 + i * 2.8, 18 - i * 0.6, 23, -7.8 + i * 2.8, 19.2 - i * 0.6, "rusty" if i % 3 else "steel2")
        m.block(-25, -9, 13, 21, 2, 17, "gunmetal", 0.5)
        drum(m, 26, 5, 0, 30, 3.4, "rust2", 2.4)
        for z in (6, 14, 22):
            m.fill((np.hypot(m._grid()[0] - 26, m._grid()[1] - 5) < 3.6) & (np.abs(m._grid()[2] - z) < 0.7), "opt_iron")
        drum(m, 26, 5, 29, 31, 3.2, "opt_iron")
        door(m, -12, -9, 8, 10, "teal2")
        pane(m, 2, -9, 4.5, 7, 5)
        pane(m, 13, -9, 4.5, 7, 5)
    return m


def cradle(v):
    """Vharr housing: shell over bone, one low door."""
    m = Model(66, 42, 34)
    X, Y, Z = m._grid()
    cs = ((-9, 3, 17, 13, 22), (15, 4, 13, 11, 15)) if v == 0 else ((0, 3, 28, 13, 17),)
    for k, (cx, cy, rx, ry, h) in enumerate(cs):
        q = (np.abs((X - cx) / rx) ** 2.2 + np.abs((Y - cy) / ry) ** 2.2 + (Z / h) ** 2.2)
        n = noise3(m.g.shape, 6.0, 110 + v * 3 + k)
        on = q < 1
        patch(m, on, ("umbra_black", "soot", "gunmetal2"), 111 + k, 6.0)
        band = np.mod((X - cx) + np.abs(Y - cy) * 0.35, 10.0)      # plates that overlap
        m.fill(on & (q > 0.86) & (band < 1.0), "red2")
        m.fill((q >= 0.98) & (q < 1.1) & (band < 1.1) & (Z < h * 0.62), "ivory2")       # ribs outside
        m.fill(on & (q > 0.9) & (n > 0.78), "red2")
        for x in np.arange(cx - rx + 4, cx + rx - 2, 5.5):        # spines along the back
            t = math.sqrt(max(0.0, 1 - ((x - cx) / rx) ** 2)) * h
            m.bar((x, cy + 1, t - 1.5), (x - 1.5, cy + 3, t + 4.5), 1.2, "ivory", 0.3)
    dx = -9 if v == 0 else 6
    m.fill(((X - dx) ** 2 / 36 + Z ** 2 / 150 < 1) & (Y < -3) & (Y > -13), "ivory2")
    m.fill(((X - dx) ** 2 / 20 + Z ** 2 / 105 < 1) & (Y < -4), 0)
    m.fill(((X - dx) ** 2 / 20 + Z ** 2 / 105 < 1) & (Y < -3) & (Y > -4.5), "lamp_red_dim")
    for x in ((15,) if v == 0 else (-16, -6, 18)):
        m.dot(x, -8.6 if v == 0 else -9.3, 6, "ivory2", 3.0)
        m.dot(x, -9.6 if v == 0 else -10.6, 6, "lamp_amber", 2.2)
    return m


# --------------------------------------------------------------- landmarks


def plough(step=0):
    """Cryos Depot: the engine that clears the line, a snow blower on its nose (west)."""
    m = Model(108, 34, 36)
    for y in (-8, 8):
        m.block(-36, y - 2, 1, 50, y + 2, 5, "opt_iron2", 0.5)
        for x in (-28, -17, 8, 19, 32, 43):
            rod(m, (x, y - 3, 4.6), (x, y + 3, 4.6), 4.4, "steel2")
            rod(m, (x, y - 3.4, 4.6), (x, y + 3.4, 4.6), 1.5, "opt_iron")
    m.block(-38, -10, 7, 52, 10, 10, "gunmetal", 1)
    m.block(-34, -9, 10, 20, 9, 23, "teal2", 2)                    # the long hood
    m.box(-34, -9.4, 14, 20, 9.4, 16, "ivory")
    for x in range(-30, 18, 5):
        m.box(x, -9.2, 17, x + 3, -8.6, 21.5, "dark")
    for x in (-24, -12, 0, 12):                                   # fans on its back
        drum(m, x, 0, 23, 24.5, 4.4, "opt_iron")
        drum(m, x, 0, 24, 25, 3.2, "dark")
        m.bar((x - 3, 0, 25), (x + 3, 0, 25), 0.6, "steel2")
    m.block(20, -10, 10, 40, 10, 31, "teal", 1.5)                   # the cab
    m.box(20.5, -10.4, 22, 39, 10.4, 28, "opt_iron2")
    m.box(22, -10.8, 22.6, 29, 10.8, 27.4, "window")
    m.box(31, -10.8, 22.6, 38, 10.8, 27.4, "window")
    m.box(19.6, -8, 23, 20.4, 8, 28, "window")
    m.block(18, -11, 31, 42, 11, 33, "ivory", 1)
    m.block(41, -8, 10, 52, 8, 19, "opt_iron", 1)
    rod(m, (46, 0, 19), (46, 0, 28), 2.2, "rusty")
    X, Y, Z = m._grid()                                          # the blower: a drum with a spiral of blades
    m.block(-50, -15, 1, -38, 15, 24, "opt_yellow", 1)
    m.fill((X < -41) & (np.abs(Y) < 13.6) & (np.hypot(X + 45, Z - 10.5) < 9.6), 0)
    q = np.hypot(X + 44, Z - 10.5)
    a = np.mod(np.arctan2(Z - 10.5, X + 44) / math.tau * 3 + np.abs(Y) / 9.0 + step / 3.0, 1)
    m.fill((np.abs(Y) < 13) & (q < 3), "opt_iron")
    m.fill((np.abs(Y) < 13) & (q < 8.6) & (q > 2) & (a < 0.24), "war_red")
    m.fill((np.abs(Y) < 13) & (q < 8.6) & (q > 7.2) & (a < 0.24), "steel")
    for y in range(-14, 14, 5):
        m.box(-50.3, y, 20, -49, y + 2.6, 24, "hazard_k")
    m.block(-47, -4, 24, -41, 4, 31, "opt_yellow2", 1)
    m.dot(-36, 0, 25, "lamp_white", 1.8)
    m.dot(-49, -13, 25, "lamp_amber", 1.2)
    m.dot(-49, 13, 25, "lamp_amber", 1.2)
    snow(m, 23, 66, 0.72)
    return m


def tanker(v=0):
    """A wagon: cold gas in a tank, or boxes under a sheet."""
    m = Model(66, 28, 30)
    for x in (-24, -16, 16, 24):
        for y in (-8, 8):
            rod(m, (x, y - 2, 4), (x, y + 2, 4), 3.8, "steel2")
    m.block(-31, -9, 6, 31, 9, 9, "opt_iron", 0.5)
    if v == 0:
        for x0, x1, r in ((-28, 28, 8.6), (-30, 30, 6.5)):
            rod(m, (x0, 0, 17), (x1, 0, 17), r, "white2")
        for x in (-20, 0, 20):
            rod(m, (x - 1, 0, 17), (x + 1, 0, 17), 9.1, "teal2")
        m.box(-16, -9, 15, 16, -7, 19, "teal")
        drum(m, 0, 0, 24, 28, 3, "opt_iron")
        m.bar((-20, 0, 26), (20, 0, 26), 0.5, "steel")
    else:
        for i, x in enumerate((-20, 0, 20)):
            m.block(x - 9, -8, 9, x + 9, 8, 21 + (i % 2) * 3, ("rust2", "ochre", "corv_navy")[i], 0.5)
            ribs(m, x - 9, x + 9, -8, 10, 20 + (i % 2) * 3, ("rust", "ochre2", "blue2")[i])
    snow(m, 18, 67 + v, 0.55)
    return m


def sawmill(step=0, mild=False):
    """Rime Depot: open along the front, a log on the carriage and the great blade in it.
    mild: where it never snows, with moss on bark shingles and no board (old_stand.py)."""
    m = Model(100, 46, 40)
    m.box(-46, -19, 0, 46, 20, 2.4, "wood_warm2")
    planks(m, -46, 46, -19, 0, 2.4)
    m.block(-46, 15, 2, 46, 19, 21, "bark2", 0.5)
    for i in range(7):
        rod(m, (-46, 14.6, 3.5 + i * 2.7), (46, 14.6, 3.5 + i * 2.7), 1.3, "bark" if i % 2 else "wood_warm2")
    for x in (-45, -16, 16, 45):
        m.bar((x, -9, 2), (x, -9, 27), 1.6, "bark")
        m.bar((x, -9, 20), (x + (5 if x < 45 else -5), -9, 26), 1.0, "bark")
    for i in range(11):                                       # high in front, low behind: you see in
        m.box(-49, -12 + i * 3.1, 31 - i * 0.7, 49, -8.6 + i * 3.1, 32.2 - i * 0.7, ("bark" if i % 2 else "wood_warm2") if mild else "atlas_green2" if i % 3 else "banner")
    if not mild:
        m.box(-12, -14, 31, 12, -11, 37, "bark2")                  # its board
        m.box(-11, -14.4, 32, 11, -13.8, 36, "ivory")
        for x in (-8, -3, 2, 7):
            m.box(x - 1.4, -14.8, 32.8, x + 1, -14.2, 35.2, "war_red2")
    for y in (-8, -2):                                        # the bed the log rides on
        m.box(-44, y - 0.8, 2, 44, y + 0.8, 5, "opt_iron2")
    k = step * 1.4
    rod(m, (-40 + k, -5, 9.5), (-3 + k, -5, 9.5), 4.4, "bark")
    rod(m, (-3 + k, -5, 9.5), (-2 + k, -5, 9.5), 4.2, "wood_warm")
    m.box(8, -9, 5, 40, -6, 13, "wood_warm")                      # sawn
    m.box(8, -4.4, 5, 40, -1, 13, "wood_warm")
    for z in (7, 9.5):
        m.box(8, -9.2, z, 40, -8.6, z + 0.5, "wood_warm2")
    c = (3.0, 11.0)
    ring(m, c, 0, 10, -5.8, -4.6, "steel")
    ring(m, c, 0, 3, -6.6, -3.8, "war_red")
    for i in range(20):
        a = math.tau * (i + step / 3.0) / 20
        x, z = c[0] + math.cos(a) * 10.5, c[1] + math.sin(a) * 10.5
        if z > 3:
            m.box(x - 0.8, -5.8, z - 0.8, x + 0.8, -4.6, z + 0.8, "white")
    for i in range(5):
        a = math.tau * (i / 5.0 + step / 60.0)
        m.dot(c[0] + math.cos(a) * 6.5, -5.8, c[1] + math.sin(a) * 6.5, "gunmetal", 0.9)
    rnd = random.Random(12 + step)
    for _ in range(12):
        m.dot(rnd.uniform(4, 12), rnd.uniform(-9, -2), rnd.uniform(5, 18), "ochre", 0.5)
    m.block(20, 4, 2, 32, 13, 16, "opt_iron", 1)                    # the engine
    m.box(22, 3.6, 4, 28, 4.4, 8, "furnace")
    drum(m, 28, 9, 16, 38, 2.4, "rusty")
    for i, (x, z) in enumerate(((36, 0), (41, 0), (38.5, 4))):     # planks waiting
        m.box(x - 2.2, -18, 2.4 + z, x + 2.2, -11, 6 + z, "wood_warm")
    for x in (-30, 0, 34):
        m.dot(x, -10, 24, "lamp_amber", 1.5)
    if mild:
        snow(m, 22, 72, 0.60, ("leaf2", "leaf1"))
    else:
        snow(m, 25, 72, 0.36)
    return m


def glasshouse(_s=0):
    """Glasswater: iron and glass over the seed beds, lit all night."""
    m = Model(78, 56, 46)
    X, Y, Z = m._grid()
    m.block(-36, -24, 0, 36, 24, 4, "rock4", 2)
    m.block(-34, -22, 4, 34, 22, 7, "rust2", 1)
    frame = np.zeros(m.g.shape, bool)
    skin = np.zeros(m.g.shape, bool)
    # a long vault, and a dome where the cross aisle meets it
    q1 = np.hypot((Y) / 19.0, (Z - 7) / 20.0)
    q2 = np.sqrt((X / 17.0) ** 2 + (Y / 21.0) ** 2 + (np.maximum(Z - 14, 0) / 26.0) ** 2)
    a1 = np.arctan2(Z - 7, Y)
    a2 = np.arctan2(Y, X)
    v1 = (np.abs(X) < 33) & (Z >= 7) & (q1 < 1) & (q2 > 1)
    v2 = (Z >= 7) & (q2 < 1)
    e1 = v1 & (q1 > 0.94)
    e2 = v2 & (q2 > 0.945)
    ends = v1 & (np.abs(X) > 32)
    skin |= e1 | e2 | ends
    frame |= e1 & ((np.mod(X + 33, 5.5) < 0.9) | (np.mod(a1 * 8 / math.pi, 1) < 0.09))
    frame |= ends & ((np.mod(Y + 19, 5) < 0.9) | (np.mod(Z - 7, 6) < 0.8))
    frame |= e2 & ((np.mod(a2 * 8 / math.pi, 1) < 0.14) | (np.mod(Z - 7, 7) < 0.8))
    rnd = random.Random(31)
    for _ in range(95):                                       # what grows inside
        x, y = rnd.uniform(-31, 31), rnd.uniform(-15, 15)
        m.dot(x, y, rnd.uniform(8, 14 if abs(x) > 13 else 22), rnd.choice(("leaf1", "leaf3", "leaf2", "leaf3", "green_glow_dim")), rnd.uniform(1.4, 3.0))
    cell = np.mod(np.floor((X + 33) / 5.5) * 7 + np.floor(np.mod(a1 * 8 / math.pi, 16)) * 3, 11)       # pane by pane
    dome_ = np.mod(np.floor(np.mod(a2 * 8 / math.pi, 16)) * 5 + np.floor((Z - 7) / 7) * 3, 11)
    cell = np.where(v2, dome_, cell)
    m.fill(skin, "teal2")
    m.fill(skin & (cell < 2), "window")
    m.fill(skin & (cell > 1) & (cell < 5), "teal")
    m.fill(skin & (cell > 8), 0)                              # and some stand open: you see the green
    m.fill(frame, "ivory")
    m.fill((np.abs(Z - 14) < 0.8) & (q2 < 1.04) & (q2 > 0.9), "brass")
    drum(m, 0, 0, 39, 42, 4, "ivory", 3)
    m.bar((0, 0, 42), (0, 0, 45), 0.7, "brass")
    m.block(-6, -26, 2, 6, -18, 18, "ivory", 1)                    # the porch
    gable(m, -6, 6, -26, -18, 18, 4, ("brass", "ivory2"), 1)
    m.box(-4, -26.4, 3, 4, -25, 14, "window")
    m.box(-0.4, -26.8, 3, 0.4, -25, 14, "ivory")
    for i in range(3):
        m.box(-6, -28 + i, 0, 6, -25 + i, 1.4 + i * 0.9, "rock2")
    for s in (-1, 1):
        lamp(m, s * 11, -25, 13)
        m.block(s * 22 - 8, -27.5, 0, s * 22 + 8, -23, 3.5, "wood_warm2", 0.5)
        for i in range(8):
            m.dot(s * 22 - 6 + i * 1.7, -25, 4.4, ("ter_flower", "leaf3", "neon_pink2")[i % 3], 1.3)
    return m


def dam(step=0):
    """Fort Tribune: holds the lake back, and lets it down three sluices. The lake is behind (+y)."""
    m = Model(108, 40, 36)
    X, Y, Z = m._grid()
    bow = 6 - (X / 54.0) ** 2 * 10                              # it curves into the lake
    face = bow - 9 - (30 - Z) * 0.28
    on = (Y > face) & (Y < bow) & (Z < 30)
    m.fill(on, "ter_conc2")
    m.fill(on & (np.mod(Z, 6) < 0.6), "ter_conc")
    m.fill(on & (np.mod(X + 54, 12) < 0.7), "deck2")
    m.fill(on & (noise3(m.g.shape, 7.0, 41) > 0.63) & (Z < 24), "ter_moss")
    m.fill(on & (noise3(m.g.shape, 5.0, 42) > 0.68) & (Z < 16), "leaf2")
    for x in (-26, 0, 26):                                    # sluices: white water down to the river
        ch = (np.abs(X - x) < 6.5) & (Z < 27)
        m.fill(ch & (Y > face - 0.5) & (Y < bow), "ter_conc")
        w = (np.abs(X - x) < 5.4) & (Y > face - 2.0 - (Z < 4) * 3.5) & (Y < face + 1) & (Z < 25)
        m.fill(w, "blue")
        s = np.mod(Z / 9.0 + step / 3.0 + noise3(m.g.shape, 3.0, 43 + int(x)) * 0.9, 1)
        m.fill(w & (s < 0.5), "helix_white2")
        m.fill(w & (s < 0.22), "white")
        m.fill(w & (Z < 3.5) & (noise3(m.g.shape, 3.0, 50 + step) > 0.42), "white")
        for q in (-7.5, 7.5):
            m.fill((np.abs(X - x - q) < 1.6) & (Y > face - 3.4) & (Y < bow + 1) & (Z < 33), "ter_conc")
        m.box(x - 7, 0, 29, x + 7, 7, 31, "opt_iron")
        m.box(x - 6, 1.5, 24, x + 6, 3, 30, "opt_yellow2")
    m.fill((Y > bow - 8.5) & (Y < bow + 0.5) & (Z >= 30) & (Z < 31.5), "deck")
    for y in (-8.2, 0.2):
        rail = (np.abs(Y - bow - y) < 0.5) & (Z >= 31)
        m.fill(rail & (Z > 33.6) & (Z < 34.4), "opt_yellow")
        m.fill(rail & (Z < 34) & (np.mod(X, 5) < 0.7), "opt_yellow2")
    for x in (-42, 42):                                       # valve towers
        m.block(x - 6, -8, 0, x + 6, 5, 33, "ter_conc", 1)
        m.box(x - 7, -9, 32, x + 7, 6, 34, "atlas_green2")
        pane(m, x, -8, 25, 6, 4)
        pane(m, x, -8, 14, 4, 4)
        m.dot(x, -8, 35, "lamp_amber", 1.2)
    return m


def fortgun(_s=0):
    """Fort Shale: the old siege gun on its turntable. Nobody has fired it in forty years."""
    m = Model(92, 60, 42)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y * 1.25)
    m.fill((d < 34) & (Z < 5), "ter_sand")
    m.fill((d < 34) & (d > 31) & (Z < 9), "ochre")
    m.fill((d < 34.2) & (d > 32.4) & (Z < 3), "rust2")
    m.fill((d < 27) & (Z < 6.5), "opt_iron2")
    m.fill((d < 27) & (d > 24) & (Z < 7.5), "rusty")
    m.fill((d < 27) & (d > 24) & (Z < 7.6) & (np.mod(np.arctan2(Y, X) * 14 / math.pi, 1) < 0.3), "brass")
    m.fill((Y < -20) & (np.abs(X) < 7) & (Z >= 5), 0)              # the way up onto it
    for y in (-7, 7):                                         # cheeks
        for i in range(12):
            m.block(6 - i * 0.2, y - 2, 6 + i * 1.6, 28 - i * 1.4, y + 2, 7.8 + i * 1.6, "olive2" if i % 5 else "rusty", 0.5)
        rod(m, (14, y - 3, 22), (14, y + 3, 22), 4, "brass")
    a, b = np.array((24.0, 0, 19.0)), np.array((-43.0, 0, 37.0))
    u = b - a
    for k0, k1, r, mat in ((0, 0.34, 6.4, "olive"), (0.3, 0.62, 4.8, "olive2"), (0.58, 0.97, 3.6, "olive"), (0.93, 1.0, 4.8, "opt_iron")):
        m.bar(a + u * k0, a + u * k1, r, mat)
    for k in (0.08, 0.32, 0.6):
        m.bar(a + u * k, a + u * (k + 0.025), 6.6 - k * 3, "brass")
    m.bar(b - u * 0.002, b + u * 0.02, 2.4, "dark")
    m.block(24, -5, 13, 32, 5, 24, "opt_iron", 1)
    m.bar((6, 0, 13), (-14, 0, 23), 1.6, "steel2")
    m.block(12, -14, 6, 26, -9, 16, "olive2", 1)                    # gunner's seat and wheel
    ring(m, (8, 13), 0, 4, -13, -12, "brass")
    for i in range(6):                                        # shells, long since painted white
        drum(m, -20 + (i % 3) * 4.4, 14 + (i // 3) * 4, 6, 13, 1.8, "ivory")
        drum(m, -20 + (i % 3) * 4.4, 14 + (i // 3) * 4, 13, 16, 1.8, "war_red2", 0.4)
    m.bar((30, 19, 5), (30, 19, 41), 0.8, "bark2")                 # the flag
    for i in range(18):
        m.box(30.6 + i * 0.7, 18.4 + math.sin(i * 0.5), 30, 31.4 + i * 0.7, 19.4 + math.sin(i * 0.5), 40, "war_red" if i % 9 < 6 else "ivory")
    m.dot(-8, -24, 8, "lamp_amber", 1.3)
    m.dot(8, -24, 8, "lamp_amber", 1.3)
    return m


def wreckbow(_s=0):
    """Wakefall Depot: the bow of the ship that dug the furrow (nose to the east), half cut up."""
    m = Model(112, 54, 34)
    X, Y, Z = m._grid()
    k = np.clip((X + 50) / 100.0, 0, 1)
    ry = 21 * np.sqrt(np.clip(1 - k ** 2.6, 0, 1)) + 1.0
    rz = 25 * np.sqrt(np.clip(1 - k ** 3.2, 0, 1)) + 1.5
    lean = Y + (Z - 8) * 0.18
    q = np.abs(lean / ry) ** 2.4 + np.abs((Z - 5) / rz) ** 2.4
    body = (q < 1) & (X > -46) & (X < 50)
    inner = (np.abs(lean / np.maximum(ry - 2.2, 0.5)) ** 2.4 + np.abs((Z - 5) / np.maximum(rz - 2.2, 0.5)) ** 2.4) < 1
    hull = body & ~inner
    patch(m, hull, ("steel2", "white2", "radiator"), 121, 9.0)
    m.fill(hull & (np.mod(X, 9) < 0.6), "gunmetal")
    m.fill(hull & (np.abs(Z - 13) < 0.6), "gunmetal")
    m.fill(hull & (np.abs(Z - 17) < 1.8) & (X > -30), "war_red")
    m.fill(hull & (noise3(m.g.shape, 9.0, 122) > 0.62), "rusty")
    m.fill(hull & (Z < 9) & (noise3(m.g.shape, 6.0, 123) > 0.4), "soot")
    # the plates are off towards the stern: ribs and decks stand open
    gone = (X < -12 + noise3(m.g.shape, 7.0, 124) * 16) & (Z > 9)
    m.fill(hull & gone, 0)
    m.fill(hull & gone & (np.mod(X + 46, 8) < 1.8), "rusty")
    m.fill(inner & body & (X < 8) & ((np.abs(Z - 9) < 0.8) | ((np.abs(Z - 18) < 0.7) & (X < -2) & (Y > 0))), "gunmetal")
    m.fill(inner & body & (np.abs(X - 6) < 0.8), "deck2")
    m.fill(inner & body & (np.abs(X + 20) < 0.7) & (Y > 2) & (Z < 18), "deck2")
    for x, y, z in ((-36, 4, 10), (-28, -5, 10), (-12, 6, 10), (-30, 8, 19)):
        m.block(x - 3, y - 3, z, x + 3, y + 3, z + 5, "opt_iron" if x % 3 else "ochre2", 0.5)
    for x in (16, 24, 32):                                    # her windows, dark but for one
        m.dot(x, -(21 * math.sqrt(1 - ((x + 50) / 100) ** 2.6)) + 0.5, 11, "window" if x == 24 else "dark", 1.7)
    m.block(12, -6, 27, 24, 5, 32, "gunmetal", 1)                   # the bridge
    m.box(24, -5, 28, 24.8, 4, 31, "glass")
    rnd = random.Random(15)
    for _ in range(34):                                       # the bank she pushed up
        x = rnd.uniform(-40, 53)
        s = rnd.choice((-1, 1))
        y = s * (22 * math.sqrt(max(0.0, 1 - (max(0, x + 50) / 103) ** 2.6)) + rnd.uniform(0, 3))
        m.dot(x, y, 0.5, rnd.choice(("ter_rego1", "ter_rego2", "rock4", "ter_scorch")), rnd.uniform(2.5, 5))
    for x, y, z in ((-34, -21, 7.0), (-13, -24, 5.5)):             # cutters' ladders and light
        m.box(x - 2, y, 0, x + 2, y + 1, z + 11, "opt_yellow")
        m.box(x - 1.2, y - 0.2, 0, x + 1.2, y + 1.2, z + 10.4, 0)
        for i in range(8):
            m.box(x - 1.2, y, 1 + i * 2, x + 1.2, y + 0.8, 1.8 + i * 2, "opt_yellow2")
    m.dot(-24, -15, 12, "jet_white", 1.4)
    m.dot(-24, -16, 11, "lamp_amber", 0.9)
    return m


def cutcrane(_s=0):
    """The breakers' crane over the wreck, a plate on its hook."""
    m = Model(72, 34, 55)
    for y in (-9, 9):
        m.block(16, y - 4, 0, 36, y + 4, 5, "opt_iron2", 1.5)
    lattice(m, 26, 0, 8, 5, 5, 44, "opt_yellow2", 5, 0.9)
    m.block(18, -7, 43, 35, 7, 53, "opt_yellow", 1)
    m.box(17.6, -5, 46, 18.4, 5, 51, "window")
    m.box(20, -7.4, 46, 27, -6.6, 51, "window")
    for y in (-3, 3):
        m.bar((18, y, 45), (-34, y, 50), 1.0, "opt_yellow")
        m.bar((18, y, 51), (-34, y, 52), 0.8, "opt_yellow2")
        for i in range(8):
            m.bar((18 - i * 6.5, y, 45 + i * 0.62), (14.7 - i * 6.5, y, 51 + i * 0.1), 0.6, "opt_yellow2")
    m.bar((-26, 0, 49), (-26, 0, 26), 0.5, "steel2")
    m.dot(-26, 0, 26, "opt_iron", 2)
    for s in (-1, 1):
        m.bar((-26, 0, 25), (-26 + s * 7, 0, 19), 0.4, "steel2")
    m.box(-35, -1, 7, -17, 1, 19, "steel2")
    m.box(-35, -1.3, 11, -17, 1.3, 14, "war_red")
    m.dot(-34, 0, 54, "lamp_red", 1.3)
    m.dot(26, 0, 54.5, "lamp_red", 1.3)
    return m


def beacon(step=0):
    """Pyre Waypoint: the fire on the hill that ships steer by."""
    m = Model(64, 54, 60)
    X, Y, Z = m._grid()
    for i, (r, z) in enumerate(((29, 3), (24, 6), (19, 9))):
        d = np.hypot(X, Y * 1.15)
        m.fill((d < r) & (Z < z), ("rock2", "rock1", "rock2")[i])
        m.fill((d < r) & (d > r - 1.2) & (Z < z) & (Z > z - 1), "rock4")
    m.fill((np.abs(X) < 6) & (Y < 0) & (Y > -25 + Z) & (Z < 9), "rock4")   # steps
    m.fill((np.abs(X) < 6) & (Y < -14) & (Z < 9) & (Z > (Y + 26) * 0.75), 0)
    for i in range(6):                                        # iron legs round it, leaning in
        a = math.tau * (i + 0.5) / 6
        p, q = (math.cos(a) * 16, math.sin(a) * 14, 8), (math.cos(a) * 12, math.sin(a) * 10.5, 33)
        m.bar(p, q, 1.5, "opt_iron")
        m.bar(q, (math.cos(a) * 17, math.sin(a) * 15, 41), 1.3, "opt_iron", 0.5)
        m.dot(p[0], p[1], 9, "rusty", 2.4)
    d = np.hypot(X, Y * 1.15)
    bowl = (d < 6 + (Z - 22) * 0.95) & (Z >= 22) & (Z < 32) & (d > 3 + (Z - 24) * 0.95)
    m.fill(bowl, "opt_iron2")
    m.fill((np.abs(d - 14.6) < 1.2) & (np.abs(Z - 31.6) < 1.0), "brass")
    m.fill((np.abs(d - 11) < 0.8) & (np.abs(Z - 20) < 0.7), "rusty")
    drum(m, 0, 0, 8, 23, 5, "rock2", 3.6)
    m.box(-2, -6, 11, 2, -3, 17, "furnace")
    m.fill((d < 12.4) & (Z >= 28) & (Z < 32), "ember")
    m.fill((d < 12.4) & (Z >= 31) & (Z < 32.4) & (noise3(m.g.shape, 3.0, 5) > 0.45), "molten")
    rnd = random.Random(8)
    for i in range(9):                                        # tongues of flame, each with its own beat
        a, r = i * 2.4, 1.2 + i * 1.0
        x, y = math.cos(a) * r, math.sin(a) * r * 0.85
        ph = math.tau * (step / 3.0 + rnd.random())
        h = (24 - i * 1.7) * (0.86 + 0.2 * math.sin(ph))
        sx = math.sin(ph) * 2.4
        m.bar((x, y, 31), (x + sx * 0.5, y, 31 + h * 0.55), 4.6 - i * 0.22, "fire_orange", 3.0)
        m.bar((x + sx * 0.5, y, 31 + h * 0.5), (x + sx, y, 31 + h), 3.0, "fire_orange", 0.4)
        m.bar((x, y - 1.6, 31), (x + sx * 0.5, y - 1.6, 31 + h * 0.6), 3.6 - i * 0.2, "fire_yellow", 0.8)
        m.bar((x, y - 3.2, 31), (x + sx * 0.3, y - 3.2, 31 + h * 0.36), 2.2, "fire_white", 0.5)
    for s in (-1, 1):
        for j in range(4):                                    # cordwood
            rod(m, (s * 23 - 4, -9 + (j % 2) * 3, 4.4 + (j // 2) * 2.6), (s * 23 + 4, -9 + (j % 2) * 3, 4.4 + (j // 2) * 2.6), 1.4, "wood_warm2" if j % 2 else "bark")
    return m


def smelter(step=0):
    """Slagheap: the furnace that made the hills, tapped day and night."""
    m = Model(88, 50, 44)
    m.block(-42, -14, 0, 42, 20, 3, "rock3", 2)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y - 3)                                    # the stack: belly, waist, throat
    r = np.interp(Z, (0, 8, 16, 34, 40), (13, 14, 15, 9, 9))
    on = (d < r) & (Z >= 2) & (Z < 40)
    patch(m, on, ("rusty", "opt_iron", "rust2"), 131, 7.0)
    for z in (8, 16, 24, 32, 39):
        m.fill((np.abs(d - r) < 0.9) & (np.abs(Z - z) < 0.8), "gunmetal2")
    for i in range(12):                                       # tuyeres round the belly
        a = math.tau * i / 12
        m.dot(math.cos(a) * 14.6, 3 + math.sin(a) * 14.6, 12, "furnace", 1.4)
    m.fill((np.abs(d - 18) < 1.7) & (np.abs(Z - 18) < 1.7), "copper")       # the hot blast ring
    m.fill((d < 7.4) & (Z >= 38), "ember")
    m.fill((d < 7.4) & (Z >= 38) & (noise3(m.g.shape, 3.0, 20 + step) > 0.5), "molten")
    for x, h in ((-30, 34), (-19.5, 30)):                          # stoves
        drum(m, x, 8, 3, h, 5.6, "steel2")
        dome(m, x, 8, 5.6, 5, ("opt_iron", "gunmetal", "opt_iron"), 3, h)
        for z in (10, 18, 26):
            m.fill((np.abs(np.hypot(X - x, Y - 8) - 5.6) < 0.7) & (np.abs(Z - z) < 0.6), "gunmetal2")
        m.bar((x, 3, h - 6), (-10, 5, 30), 1.6, "copper")
    m.block(20, -4, 3, 40, 16, 20, "rust2", 0.5)                     # the cast house
    courses(m, 20, 40, -4, 3, 20, "rock2", 2.6)
    for i in range(8):
        m.box(18, -6 + i * 3, 24 - i * 0.6, 42, -2.6 + i * 3, 25.2 - i * 0.6, "opt_iron" if i % 3 else "rusty")
    m.box(20, -4, 20, 40, 4, 24, "gunmetal")
    m.box(24, -4.4, 3, 36, -3, 14, "opt_iron2")
    pane(m, 30, -4, 15.6, 9, 3.4)
    m.box(-3.5, -13.5, 3, 3.5, -9, 10, "opt_iron2")                  # the tap, its runner and the ladle
    m.box(-2.4, -14, 3, 2.4, -9, 8, "molten")
    m.box(-2.6, -20, 2.5, 2.6, -13, 4, "opt_iron")
    m.box(-1.6, -20, 3, 1.6, -13, 4.6, "molten" if step != 1 else "furnace")
    drum(m, 0, -20.5, 0, 6.5, 5, "opt_iron")
    drum(m, 0, -20.5, 4, 6.8, 4, "molten" if step else "furnace")
    rnd = random.Random(40 + step)
    for _ in range(9):
        m.dot(rnd.uniform(-7, 7), rnd.uniform(-23, -14), rnd.uniform(6, 15), "fire_yellow", 0.6)
    lattice(m, 13, 15, 4, 4, 3, 41, "opt_yellow2", 5, 0.7)          # the skip hoist
    m.bar((13, 11, 41), (3, 5, 42), 1.4, "opt_yellow")
    for x in (-38, 38):
        m.dot(x, -13, 5, "lamp_amber", 1.4)
    return m


def broodcradle(step=0):
    """Cradle Outpost: ribs of a dead carrier, and the egg the clan sings to."""
    m = Model(72, 56, 56)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8.0, 140)
    patch(m, ((X / 34) ** 2 + (Y / 25) ** 2 + (Z / 9) ** 2) < 0.7 + 0.4 * n, ("red_dark", "red2", "umbra_black"), 141, 6.0)
    for i in range(9):                                        # ribs that close over it, open in front
        a = math.pi * (-0.13 + 1.26 * i / 8.0)
        p = np.array((math.cos(a) * 29, math.sin(a) * 21, 3.0))
        last = p
        h = 44 + 6 * math.sin(math.pi * i / 8.0)
        for j in range(1, 13):
            k = j / 12.0
            c = math.cos(k * 1.25) + 0.12 * math.sin(k * math.pi)
            q = np.array((math.cos(a) * 29 * c, math.sin(a) * 21 * c, 3 + h * math.sin(k * 1.45)))
            m.bar(last, q, 2.6 - k * 1.7, "ivory2" if j % 4 else "ivory", 2.5 - k * 1.7)
            last = q
        m.dot(p[0], p[1], 5, "umbra_black", 4.2)
        m.dot(p[0], p[1], 8.5, "red2", 2.6)
    grow = (0.0, 0.5, 1.0, 0.5)[step]                           # it breathes
    ex, ey, ez = 11 + grow * 0.7, 10 + grow * 0.7, 15.5 + grow * 0.5
    e = (X / ex) ** 2 + (Y / ey) ** 2 + ((Z - 20) / ez) ** 2
    shape = e < 1
    m.fill(shape, "red_glow_dim")
    vein = np.abs(np.sin(np.arctan2(Y, X) * 4 + Z * 0.22 + n * 4))
    m.fill(shape & (e > 0.8) & (vein > 0.42), "red2" if step in (0,) else "red")
    m.fill(shape & (e > 0.8) & (vein < 0.13 + grow * 0.12), "red_glow")
    m.fill(shape & (e > 0.8) & (Z > 29), "umbra_black")
    m.fill(shape & (e > 0.8) & (Z > 27) & (Z < 29.5) & (vein > 0.5), "umbra_black")
    for i in range(7):                                        # cords that hold it
        a = math.pi * (0.0 + i / 6.0)
        m.bar((math.cos(a) * 9, math.sin(a) * 8, 22), (math.cos(a) * 27, math.sin(a) * 19, 12), 1.1, "red", 1.7)
    for s in (-1, 1):
        for x, y in ((14, -20), (25, -14)):
            m.bar((s * x, y, 0), (s * x, y, 9), 1.5, "umbra_black", 0.9)
            m.dot(s * x, y, 11, "lamp_amber", 2.0)
    return m


# ------------------------------------------- what runs through them, by the piece

STEP = 32


def rail():
    m = Model(STEP, 36, 5)
    rnd = random.Random(3)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 15 - Z * 1.5) & (Z < 1.5) & (noise3(m.g.shape, 2.5, 8) > 0.25), "ter_gravel")
    m.fill((np.abs(Y) < 15 - Z * 1.5) & (Z < 1.5) & (noise3(m.g.shape, 2.5, 9) > 0.6), "rock2")
    for x in range(-14, 16, 5):
        m.box(x, -13 - rnd.uniform(0, 1), 1, x + 2.6, 13 + rnd.uniform(0, 1), 2.4, "bark2" if x % 2 else "bark")
    for y in (-8, 8):
        m.box(-16, y - 1, 2.2, 16, y + 1, 4, "steel2")
        m.box(-16, y - 0.4, 3.6, 16, y + 0.4, 4.4, "steel")
    return m


def slide(step=0):
    """Rime's log slide: an iced trough, logs on their way down (to the +x end)."""
    m = Model(STEP, 18, 11)
    for s in (-1, 1):
        for i in range(3):
            m.box(-16, s * (4.5 + i) - 0.6, 1 + i * 2, 16, s * (4.5 + i) + 0.6, 3.6 + i * 2, ("bark", "wood_warm2", "bark")[i])
        m.box(-1.5, s * 8 - 0.8, 0, 1.5, s * 8 + 0.8, 8.4, "bark2")
    m.box(-16, -5, 0, 16, 5, 1.6, "bark2")
    m.box(-16, -4, 1.5, 16, 4, 2.4, "rock_ice")
    x0 = step * STEP / 3.0 - 16
    for k in (-1, 0, 1):                                      # one log a piece, over the joints
        a, b = x0 + k * STEP + 3, x0 + k * STEP + 25
        if b > -16 and a < 16:
            rod(m, (max(a, -16), 0, 4.8), (min(b, 16), 0, 4.8), 2.7, "bark")
            if -16 < b - 0.8 < 16:
                rod(m, (b - 0.8, 0, 4.8), (min(b, 16), 0, 4.8), 2.4, "wood_warm")
    return m


def belt(step=0):
    """Slagheap's conveyor, slag going up (to the +x end)."""
    m = Model(STEP, 18, 10)
    for s in (-1, 1):
        m.box(-16, s * 6 - 0.9, 0, 16, s * 6 + 0.9, 5, "opt_yellow2")
        m.box(-16, s * 6 - 1.1, 1.8, 16, s * 6 + 1.1, 2.8, "rusty")
    m.box(-16, -5, 2, 16, 5, 3.4, "hazard_k")
    rnd = random.Random(6)
    for i in range(12):
        x = -16 + (i * STEP / 12.0 + step * STEP / 3.0) % STEP
        hot = i % 4 == 0
        m.dot(x, rnd.uniform(-2.4, 2.4), 4.6, "furnace" if hot else rnd.choice(("rock3", "gunmetal2", "rock2")), rnd.uniform(1.6, 2.5))
    return m


SANDS = ("ter_sand",) * 6 + ("ivory2", "ivory2", "wood_warm")


def ashlar(m, on, u, seed, high=4.0, wide=8.0, tones=SANDS, joint="wood_warm2"):
    """Cut stone in courses: u runs along the face, every block its own tone."""
    Z = m._grid()[2]
    row = np.floor(Z / high)
    at = (u + (row % 2) * wide * 0.5 + np.sin(row * 7.1 + seed) * 1.4) / wide
    rnd = np.sin(np.floor(at) * 127.1 + row * 311.7 + seed * 17.3) * 43758.5
    pick = np.broadcast_to(np.floor((rnd - np.floor(rnd)) * len(tones)), m.g.shape)
    for i, t in enumerate(tones):
        m.fill(on & (pick == i), t, only_solid=True)
    m.fill(on & ((np.mod(Z, high) < 0.55) | (np.mod(at, 1) < 0.07)), joint, only_solid=True)


def fortwall(v=0):
    """Fort Shale's wall: a battered stone face, a plank walk on top and
    battlements on both sides. 0 plain, 1 a buttress, 2 a firing slit and a lamp."""
    m = Model(33, 24, 38)
    X, Y, Z = m._grid()
    half = 7.6 + np.clip(12 - Z, 0, 12) * 0.22
    m.fill((np.abs(X) <= 16.4) & (np.abs(Y) <= half) & (Z < 26), "ter_sand")
    if v == 1:
        for y in (-1, 1):
            m.fill((np.abs(X) < 3.4) & (y * Y > 0) & (np.abs(Y) < 11.4 - Z * 0.16) & (Z < 23), "ter_sand")
    m.fill((np.abs(X) <= 16.4) & (np.abs(Y) <= 8.8) & (np.abs(Y) > 6) & (Z >= 24) & (Z < 30), "ter_sand")
    m.fill((np.abs(X) <= 16.4) & (np.abs(Y) <= 8.8) & (np.abs(Y) > 6) & (Z >= 30) & (Z < 35) & (np.mod(X + 16.4, 8.2) < 5), "ter_sand")
    ashlar(m, m.g > 0, X, 3 + v)
    m.fill((np.abs(X) <= 16.4) & (np.abs(Y) <= 8.8) & (np.abs(Y) > 7.4) & (Z >= 24) & (Z < 25.2), "ivory2")          # a string course
    m.fill((np.abs(X) <= 16.4) & (np.abs(Y) < 6) & (Z >= 25) & (Z < 26.4), "wood_warm2")
    m.fill((np.abs(Y) < 6) & (Z >= 25) & (Z < 26.4) & (np.mod(X, 4) < 0.6), "bark2")
    m.fill((np.abs(X) < 16.4) & (Z < 3.5) & (noise3(m.g.shape, 3.0, 11 + v) > 0.55), "ter_dirt", only_solid=True)
    if v == 2:
        for y in (-1, 1):
            m.box(-1, y * 9 - 2.4, 11, 1, y * 9 + 2.4, 19, "dark", only_solid=True)
            m.dot(9, y * 9.6, 20, "lamp_amber", 1.4)
    return m


def fortower(_s=0):
    """A round tower where two walls meet, a fire basket on it."""
    m = Model(46, 46, 62)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.fill((r < 17 + np.clip(16 - Z, 0, 16) * 0.22) & (Z < 38), "ter_sand")
    m.fill((r < 19.4) & (r > 15) & (Z >= 35) & (Z < 42), "ter_sand")
    m.fill((r < 19.4) & (r > 15) & (Z >= 42) & (Z < 47) & (np.mod(a / math.tau * 10, 1) < 0.62), "ter_sand")
    ashlar(m, m.g > 0, a * 17, 8, 4.0, 8.9)
    m.fill((r < 19.6) & (r > 17) & (Z >= 34.6) & (Z < 36), "ivory2")
    m.fill((r < 15) & (Z >= 37) & (Z < 38.6), "wood_warm2")
    m.fill((r < 15) & (Z >= 37) & (Z < 38.6) & (np.mod(X, 4) < 0.6), "bark2")
    m.fill((r < 21) & (Z < 4) & (noise3(m.g.shape, 3.0, 5) > 0.55), "ter_dirt", only_solid=True)
    for k in range(5):                                         # firing slits all round
        q = k * math.tau / 5 + math.pi / 2
        m.box(18 * math.cos(q) - 1.1, 18 * math.sin(q) - 2.6, 17, 18 * math.cos(q) + 1.1, 18 * math.sin(q) + 2.6, 26, "dark", only_solid=True)
    for q in range(3):
        m.bar((6 * math.cos(q * 2.1), 6 * math.sin(q * 2.1), 38), (0, 0, 48), 0.9, "opt_iron2")
    drum(m, 0, 0, 46, 51, 3.4, "opt_iron", 6)
    drum(m, 0, 0, 50, 51.4, 5, "furnace")
    for k in range(9):
        q = k * 2.4
        m.bar((2.6 * math.cos(q), 2.6 * math.sin(q), 51), (1.2 * math.cos(q), 1.2 * math.sin(q), 54 + k % 4 * 1.6), 1.2, "furnace" if k % 2 else "lamp_amber", 0.4)
    return m


def fortgate(_s=0):
    """The gate: two square towers, an arch you walk under, the leaves open."""
    m = Model(78, 30, 56)
    X, Y, Z = m._grid()
    for s in (-1, 1):
        m.fill((np.abs(X - s * 27) < 10 + np.clip(10 - Z, 0, 10) * 0.2) & (np.abs(Y) < 11 + np.clip(10 - Z, 0, 10) * 0.2) & (Z < 42), "ter_sand")
        rim = (np.abs(X - s * 27) < 11.4) & (np.abs(Y) < 12.4) & ~((np.abs(X - s * 27) < 8.6) & (np.abs(Y) < 9.6))
        m.fill(rim & (Z >= 39) & (Z < 45), "ter_sand")
        m.fill(rim & (Z >= 45) & (Z < 50) & (np.mod(X - s * 27 + 11.4, 7.6) < 4.8) & (np.mod(Y + 12.4, 8.2) < 5.2), "ter_sand")
    over = np.sqrt(np.clip(1 - (X / 17.5) ** 2, 0, 1)) * 9 + 22
    m.fill((np.abs(X) < 18) & (np.abs(Y) < 7.5) & (Z > over) & (Z < 38), "ter_sand")
    m.fill((np.abs(X) < 18) & (np.abs(Y) < 7.5) & (np.abs(Y) > 5) & (Z >= 38) & (Z < 42) & (np.mod(X + 18, 8.4) < 5), "ter_sand")
    ashlar(m, m.g > 0, X + Y, 21)
    for s in (-1, 1):                                           # floors up there
        m.fill((np.abs(X - s * 27) < 8.6) & (np.abs(Y) < 9.6) & (Z >= 40) & (Z < 42.5), "wood_warm2")
        m.fill((np.abs(X - s * 27) < 8.6) & (np.abs(Y) < 9.6) & (Z >= 40) & (Z < 42.5) & (np.mod(X, 4) < 0.6), "bark2")
    m.fill((np.abs(X) < 16) & (np.abs(Y) < 5) & (Z >= 36.5) & (Z < 38.5), "wood_warm2")
    m.fill((np.abs(X) < 16) & (np.abs(Y) < 5) & (Z >= 36.5) & (Z < 38.5) & (np.mod(X, 4) < 0.6), "bark2")
    m.fill((np.abs(X) < 18) & (np.abs(Y) < 8) & (np.abs(Y) > 6.6) & (Z > over - 0.3) & (Z < over + 2.6), "ivory2")
    for x in np.arange(-15, 16, 5):                             # the portcullis, drawn up
        top = 22 + 9 * math.sqrt(max(0, 1 - (x / 17.5) ** 2))
        m.box(x - 0.7, -0.8, top - 4, x + 0.7, 0.8, top + 1, "opt_iron2")
    for s in (-1, 1):
        m.block(s * 16.6 - 1, 7, 0.5, s * 16.6 + 1, 14.6, 22, "bark", 0.3)     # leaves, folded back
        for z in (5, 16):
            m.box(s * 16.6 - 1.3, 7, z, s * 16.6 + 1.3, 14.6, z + 1.4, "opt_iron2")
        m.box(s * 27 - 1, 10, 24, s * 27 + 1, 12.6, 32, "dark", only_solid=True)
        m.dot(s * 20.5, 12.6, 21, "lamp_amber", 1.7)
        m.box(s * 27 - 4, 12.2, 14, s * 27 + 4, 13, 23, "war_red2")           # a banner on each
        m.box(s * 27 - 4, 12.3, 18, s * 27 + 4, 13.1, 19.4, "ivory")
    return m


def drywall(v=0):
    """Pyre's terraces: a wall of field stones that holds the step above it (18 voxels) and stands a little over it."""
    m = Model(33, 12, 27)
    X, Y, Z = m._grid()
    rnd = random.Random(40 + v)
    m.fill((np.abs(X) <= 16.3) & (np.abs(Y) < 3) & (Z < 20), "rock3")
    z = 0.0
    while z < 21:
        h = rnd.uniform(3.2, 4.6)
        x = -16.6 - rnd.uniform(0, 3)
        while x < 16:
            w = rnd.uniform(4, 8.5)
            y = 4.4 - z * 0.05 + rnd.uniform(-0.4, 0.5)
            m.block(max(-16.4, x), -y, z, min(16.4, x + w - 0.5), y, z + h - 0.4, rnd.choice(("rock1", "rock4", "rock4", "rock2", "ter_conc2")), 1.0)
            x += w
        z += h
    for i in range(5):                                         # cope stones, on edge
        x = -14 + i * 6.8 + rnd.uniform(-1, 1)
        m.block(x - 2.6, -4.4, z - 0.6, x + 2.4, 4.4, z + rnd.uniform(1.4, 3), rnd.choice(("rock4", "rock1")), 1.2)
    m.fill((noise3(m.g.shape, 3.0, 50 + v) > 0.68) & (Z > 5), "ter_moss", only_solid=True)
    return m


def leg(k):
    """A trestle 9 x (k + 1) voxels tall."""
    h = 9 * (k + 1)
    m = Model(12, 26, h + 1)
    w = 5 + min(5.0, h * 0.09)
    for s in (-1, 1):
        m.bar((0, s * w, 0), (0, s * 5, h), 1.3, "bark2")
        m.block(-2.4, s * w - 2.4, 0, 2.4, s * w + 2.4, 1.6, "rock2", 0.5)
    for z in range(6, h, 12):
        q = w + (5 - w) * z / h
        m.bar((0, -q, z), (0, q, min(h, z + 9)), 0.8, "bark")
        m.bar((0, q, z), (0, -q, min(h, z + 9)), 0.8, "bark")
    m.box(-1.6, -7, h - 1.6, 1.6, 7, h, "bark2")
    return m


TOWNS = {f.__name__: f for f in (cryos, rime, glasswater, tribune, shale, wakefall, pyre, slagheap, cradle)}
MARKS = {"plough": (plough, 3), "sawmill": (sawmill, 3), "glasshouse": (glasshouse, 1), "dam": (dam, 3), "fortgun": (fortgun, 1), "wreckbow": (wreckbow, 1),
         "cutcrane": (cutcrane, 1), "beacon": (beacon, 3), "smelter": (smelter, 3), "broodcradle": (broodcradle, 4)}
PIECES = {"rail": (lambda _i: rail(), 1), "slide": (slide, 3), "belt": (belt, 3),
          "fortwall": (fortwall, 3), "fortower": (fortower, 1), "fortgate": (fortgate, 1), "drywall": (drywall, 3)}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = []
    for n, fn in TOWNS.items():
        todo += [(n, "vx_oh_%s_%d" % (n, v), fn, v) for v in range(2)]
    todo += [("tanker", "vx_om_tanker_%s" % "ab"[v], tanker, v) for v in range(2)]
    todo += [("leg", "vx_ob_leg_%d" % k, leg, k) for k in range(8)]
    for pre, table in (("vx_om_", MARKS), ("vx_ob_", PIECES)):
        for n, (fn, frames) in table.items():
            todo += [(n, pre + n + ("_%d" % i if frames > 1 else ""), fn, i) for i in range(frames)]
    for n, name, fn, i in todo:
        if not want or n in want:
            fn(i).export(name, blend=False, preview=False)
            print("built", name, flush=True)


if __name__ == "__main__":
    main()
