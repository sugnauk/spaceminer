"""The last six outposts, as outpost_sixth.py: two houses each (`vx_oh_<town>_0`, `_1`), the works
(`vx_om_*`) and what the trade leaves lying about (`vx_ob_*`).

    tailings    washing old mine waste      cutpurse    a covered night market
    whitewake   ice-road hauliers           mandible    Vharr rope makers
    shardveil   Vharr resin tappers         tidecaul    Vharr mushroom growers

    python3 outpost_seventh.py [name ...]   then import in Godot

The plans are in godot/src/planets/towns/lasts.gd.
"""
import math
import random

import numpy as np

import outpost_fifth
from finer import V, noise3
from outpost_fifth import ONE, ladder, lean, railing, weather
from outpost_fourth import reedwall, shingles, stilts
from outpost_homes import gable, planks, snow
from outpost_marks import lattice, ring
from outpost_second import drum, flue, lamp, ribs, rod
from outpost_sixth import BASALT, BRICK, masonry, tyre
from outpost_third import hip, vault
from settlement import door, pane

Model = V.Model

SHEET = ("rusty", "opt_iron", "rust2", "gunmetal")
SHELL = ("st_wine", "red_dark", "gb_hide")
CLOTH = ("war_red2", "teal2", "oru_indigo", "ochre2", "atlas_green2", "fabric_oat2")


def goods(m, x, y, z, seed, n=6, w=10.0, d=3.0, mats=("war_red", "opt_yellow", "teal", "fabric_oat", "copper", "oru_orchid")):
    """Small things set out on a table."""
    rnd = random.Random(seed)
    for i in range(n):
        q = x - w / 2 + w * (i + 0.5) / n
        for yy in (y - d / 2, y + d / 2):
            c = rnd.choice(mats)
            if rnd.random() < 0.5:
                m.dot(q, yy, z + 1.0, c, 1.0)
            else:
                m.box(q - 0.8, yy - 0.8, z, q + 0.8, yy + 0.8, z + rnd.uniform(1.2, 2.6), c)


# ------------------------------------------------------------------ houses


def tailings(v):
    """Washers: sheet iron from the old mine, patched, up on skids out of the mud."""
    m = Model(66, 40, 36)
    if v == 0:
        for y in (-5, 10):
            m.box(-26, y - 1.4, 0, 26, y + 1.4, 2.4, "bark2")
        m.block(-25, -8, 2, 25, 13, 14, "ter_conc2", 0.5)
        ribs(m, -25, 25, -8, 2.6, 13.4, "gunmetal", 2.4)
        weather(m, "rusty", 901, 0.55, 7.0, on=("ter_conc2", "gunmetal"))
        for x0, x1, c in ((-24, -16, "rust2"), (10, 15, "teal2")):          # sheets off something else
            m.box(x0, -8.7, 3, x1, -7.8, 10 if x0 < 0 else 7, c)
        gable(m, -25, 25, -8, 13, 14, 7, SHEET, 2.4)
        door(m, -5, -8, 8, 11, "ochre2")
        for i in range(2):
            m.box(-9, -12 + i * 2, 0, -1, -8, 1.2 + i, "bark2")
        for x in (4, 20):
            pane(m, x, -8, 6, 6, 5)
        flue(m, 15, 5, 16, 28, "opt_iron", 1.6)
        drum(m, -18, 3, 19, 26, 4.0, "steel2")                             # rain is worth keeping
        drum(m, -18, 3, 22, 22.8, 4.3, "opt_iron")
    else:
        for y in (-5, 10):
            m.box(-22, y - 1.4, 0, 8, y + 1.4, 2.4, "bark2")
        m.block(-21, -8, 2, 6, 13, 20, "rust2", 0.5)
        ribs(m, -21, 6, -8, 2.6, 19.4, "rusty", 2.4)
        weather(m, "gunmetal", 902, 0.6, 7.0, on=("rust2",))
        lean(m, -22.4, 7.4, -10, 14, 20, 26, SHEET)
        door(m, -14, -8, 8, 11, "blue2")
        m.box(-18, -11, 0, -10, -8, 1.8, "bark2")
        pane(m, -1, -8, 6, 6, 5)
        for x in (-14, -1):
            pane(m, x, -8, 14, 6, 4)
        for x in (10, 27):                                                   # a dry corner for the pans and boots
            for y in (-6, 11):
                m.bar((x, y, 0), (x, y, 11 if y < 0 else 14), 0.9, "bark2")
        lean(m, 8, 28.6, -8, 13, 11, 15, SHEET)
        m.box(11, 4, 0, 26, 9, 5, "wood_warm2")
        for i in range(3):
            rod(m, (13.4 + i * 5, 6.4, 5), (13.4 + i * 5, 6.4, 6.2), 2.2, ("steel", "copper", "steel2")[i])
        for i in range(3):
            m.bar((12 + i * 2, -5, 0), (13 + i * 2, -3, 10), 0.4, "wood_warm")
        flue(m, 0, 7, 22, 32, "opt_iron", 1.6)
    return m


def cutpurse(v):
    """Traders: they sell out of the ground floor and sleep on top of the stock."""
    m = Model(66, 44, 40)
    a, b = (("fabric_rust", "rust2"), ("st_haze", "st_ash"))[v]
    x0, x1 = (-24, 24) if v == 0 else (-21, 9)
    top = 18 if v == 0 else 24
    masonry(m, x0, -7, 0, x1, 13, 10, BASALT, 911 + v, 5, 2.5)
    m.block(x0 - 1, -8, 10, x1 + 1, 13.6, top, a, 0.5)
    weather(m, b, 912 + v, 0.6, 6.0, on=(a,))
    for x in np.linspace(x0, x1, 5 if v == 0 else 4):
        m.box(x - 0.8, -8.8, 10, x + 0.8, -7.4, top, "bark2")
    m.box(x0 - 1, -9, 9.4, x1 + 1, -7, 11, "bark2")
    shops = ((-13, 9, "war_red2"), (14, 8, "teal2")) if v == 0 else ((-10, 9, "ochre2"),)
    for x, w, c in shops:                                                   # an open front under a blind
        m.box(x - w, -7.6, 3.4, x + w, -4, 9, 0)
        m.box(x - w, -4.6, 0, x + w, -3.6, 9, "wood_warm2")
        m.box(x - w, -8.4, 2.6, x + w, -4, 3.6, "wood_warm")
        goods(m, x, -6.4, 3.6, 913 + v + int(x), 7, w * 1.8, 2.2)
        m.dot(x, -6, 8.2, "lamp_amber", 1.0)
        for i in range(6):
            m.box(x - w - 0.6, -9 - i, 10 - i * 0.5, x + w + 0.6, -7.8 - i, 11 - i * 0.5, c)
    door(m, 1 if v == 0 else 4, -7, 6, 9, "gb_hide")
    for x in ((-17, -7, 7, 17) if v == 0 else (-15, 3)):
        pane(m, x, -8, 12.4, 5, 4.4)
    if v:
        for x in (-15, -6, 3):
            pane(m, x, -8, 18.4, 5, 4)
    gable(m, x0 - 1, x1 + 1, -8, 13.6, top, 8, ("opt_iron2", "umbra_black2", "gb_hide", "opt_iron"), 2.2)
    if v == 0:
        flue(m, 16, 6, 20, 32, "rust2", 1.9)
    else:                                                                   # a yard with sacking over it
        for x in (13, 28):
            for y in (-7, 11):
                m.bar((x, y, 0), (x, y, 12), 0.8, "bark2")
        for i in range(10):
            m.box(11, -9 + i * 2.2, 12.6 - abs(i - 4.5) * 0.3, 30, -6.8 + i * 2.2, 13.4 - abs(i - 4.5) * 0.3, "ochre2" if i % 3 else "fabric_oat2")
        for i, (x, z) in enumerate(((16, 0), (22, 0), (18, 5))):
            m.block(x - 3, 0, z, x + 3, 6, z + 4.8, ("wood_warm", "wood_warm2", "teal2")[i], 0.5)
        m.dot(20, -7, 10.6, "lamp_amber", 1.3)
        flue(m, 2, 6, 27, 37, "rust2", 1.8)
    return m


def whitewake(v):
    """Hauliers: thick insulated walls, a porch to stamp your boots in, plug-in leads for the engine."""
    m = Model(66, 42, 36)
    X, Y, Z = m._grid()
    a, b = (("opt_yellow2", "ochre2"), ("blue2", "corv_navy"))[v]
    if v == 0:
        m.block(-26, -7, 2, 24, 13, 15, a, 1.5)
        m.fill((m.g > 0) & (np.mod(X, 7) < 0.7), b)
        m.box(-27, -8, 0, 25, 14, 2.6, "opt_iron2")
        gable(m, -26, 24, -7, 13, 15, 8, ("gunmetal", "opt_iron", "gunmetal2"), 2.4)
        m.block(-7, -13, 0, 5, -6, 12, "wood_warm2", 0.5)
        gable(m, -7, 5, -13, -6, 12, 4, ("gunmetal", "opt_iron"), 1.6)
        door(m, -1, -13, 7, 9.4, "war_red2")
        for x in (-18, 12, 20):
            pane(m, x, -7, 6, 6, 5)
        flue(m, 14, 5, 18, 30, "steel2", 1.6)
        m.bar((28, -9, 0), (28, -9, 9), 0.8, "opt_yellow")                     # the plug post
        m.box(26.6, -9.8, 6, 29.4, -8.2, 10, "opt_iron")
        m.dot(28, -10, 8.6, "lamp_green", 0.8)
        snow(m, 14, 921, 0.36)
    else:
        m.block(-22, -7, 2, 6, 13, 24, a, 1.5)
        m.fill((m.g > 0) & (np.mod(X, 7) < 0.7), b)
        m.box(-23, -8, 0, 7, 14, 2.6, "opt_iron2")
        gable(m, -22, 6, -7, 13, 24, 7, ("gunmetal", "opt_iron", "gunmetal2"), 2.4)
        m.block(-19, -12, 0, -8, -6, 11.6, "wood_warm2", 0.5)
        m.box(-20, -13, 11.4, -7, -6, 12.8, "gunmetal")
        door(m, -13.5, -12, 7, 9.4, "ivory2")
        pane(m, 0, -7, 6, 6, 5)
        for x in (-15, -8, 0):
            pane(m, x, -7, 16, 5, 4.4)
        m.block(6, -4, 0, 28, 13, 13, "gunmetal", 0.5)                        # a warm shed for one machine
        ribs(m, 6, 28, -4, 1, 12.6, "opt_iron", 2.6)
        m.box(9, -4.8, 0, 25, -3.4, 10.6, "opt_iron2")
        for i in range(4):
            m.box(9.6, -5.2, 0.6 + i * 2.5, 24.4, -4.4, 2.6 + i * 2.5, "ivory2" if i != 2 else "window_dim")
        lean(m, 5.6, 29, -6, 14, 13, 16, ("gunmetal", "opt_iron"))
        flue(m, -2, 6, 27, 34, "steel2", 1.5)
        snow(m, 12.4, 922, 0.36)
    return m


def mandible(v):
    """Rope walkers: long low walls of laid fibre mat, bone at the corners, a shell roof."""
    m = Model(66, 42, 38)
    if v == 0:
        masonry(m, -25, -8, 0, 25, 13, 3.4, ("rock2", "rock3", "rock1"), 931, 5, 1.7)
        reedwall(m, -24, 24, -7, 12, 3.4, 13, 932)
        shingles(m, -24, 24, 2.5, 13, 12.6, 11, 3.0, ("gb_hide", "red_dark", "st_wine"))
        m.box(-10, -8.6, 1, -2, -7, 12.4, "bark2")
        m.box(-9, -9, 1, -3, -7.8, 11.4, "st_wine")
        for x in (-18, 5, 16):
            pane(m, x, -7.6, 5.4, 6, 4.4)
        for x in (-25, 25):
            m.bar((x, -8, 0), (x * 1.04, -9, 15), 1.3, "ivory2", 0.8)
        for i in range(3):                                                 # hanks hung up to dry
            m.box(10 + i * 4, -9.4, 3, 12.4 + i * 4, -8.2, 4.6, "ochre")
        rod(m, (21, -13, 2.4), (21, -9.4, 2.4), 2.6, "ochre2")
        rod(m, (21, -13.4, 2.4), (21, -13, 2.4), 1.0, "bark2")
    else:
        masonry(m, -21, -8, 0, 7, 13, 4, ("rock2", "rock3", "rock1"), 933, 5, 2)
        reedwall(m, -20, 6, -7, 12, 4, 20, 934)
        m.box(-21, -8.4, 11, 7, -7, 12.4, "bark2")
        shingles(m, -20, 6, 2.5, 13, 19.6, 11, 4.0, ("gb_hide", "red_dark", "st_wine"))
        m.box(-17, -8.6, 1, -9, -7, 10.6, "bark2")
        m.box(-16, -9, 1, -10, -7.8, 9.8, "ochre2")
        pane(m, 0, -7.6, 5, 6, 4.4)
        for x in (-14, -7, 0):
            pane(m, x, -7.6, 14, 5, 4)
        for x in (11, 28):
            m.bar((x, 2, 0), (x, 2, 13), 1.0, "bark2")
        m.bar((10, 2, 12.6), (29, 2, 12.6), 0.8, "bark2")
        for i in range(6):
            x = 12.6 + i * 2.8
            m.box(x, 0.8, 4 + (i % 2), x + 2, 3.2, 12.6, ("ochre", "fabric_oat2", "ochre")[i % 3])
    return m


def shardveil(v):
    """Tappers: dark planks sealed with their own resin, which has gone the colour of tea."""
    m = Model(66, 42, 42)
    if v == 0:
        stilts(m, -25, 25, -8, 13, 4)
        m.box(-26, -14, 3.4, 26, 13, 5, "bark2")
        m.block(-23, -7, 5, 23, 12, 16, "gb_hide", 0.5)
        planks(m, -23, 23, -7, 5, 16, "gb_rim", 3)
        shingles(m, -23, 23, 2.5, 13, 15.6, 13, 5.0, ("umbra_black2", "red_dark", "gb_rim"))
        m.box(-4, -8, 5, 4, -6.8, 14, "bark2")
        m.box(-3, -8.4, 5, 3, -7.2, 13, "st_wine")
        for x in (-15, 14):
            pane(m, x, -7.4, 8, 7, 5)
        for i in range(3):
            m.box(-4, -18 + i * 1.6, 0, 4, -13.6 + i, 1.2 + i * 1.3, "bark")
        for x in (-25, -9, 9, 25):
            m.bar((x, -13.4, 5), (x, -13.4, 13 if abs(x) > 10 else 9), 0.7, "bark2")
        for s in (-1, 1):
            m.bar((s * 25, -13.4, 8.6), (s * 9, -13.4, 8.6), 0.6, "bark2")
        m.dot(-25, -13.4, 13.8, "ember", 1.4)
        m.dot(25, -13.4, 13.8, "ember", 1.4)
        flue(m, 14, 6, 20, 35, "rock3", 1.9)
    else:
        stilts(m, -20, 8, -8, 13, 4, 3)
        m.box(-21, -13, 3.4, 9, 13, 5, "bark2")
        m.block(-18, -7, 5, 6, 12, 23, "gb_hide", 0.5)
        planks(m, -18, 6, -7, 5, 23, "gb_rim", 3)
        shingles(m, -18, 6, 2.5, 13, 22.6, 12, 6.0, ("umbra_black2", "red_dark", "gb_rim"))
        m.box(-15, -8, 5, -7, -6.8, 14, "bark2")
        m.box(-14, -8.4, 5, -8, -7.2, 13, "ochre2")
        pane(m, 0, -7.4, 8, 6, 5)
        for x in (-11, 0):
            pane(m, x, -7.4, 17, 6, 4.4)
        for i in range(3):
            m.box(-15, -17 + i * 1.6, 0, -7, -12.6 + i, 1.2 + i * 1.3, "bark")
        for x in (12, 28):                                                 # full pails under a little roof
            for y in (-6, 10):
                m.bar((x, y, 0), (x, y, 11), 0.9, "bark2")
        shingles(m, 12, 28, 2, 10, 10.6, 6, 7.0, ("umbra_black2", "red_dark", "gb_rim"), 1.4)
        for i in range(4):
            drum(m, 14.6 + (i % 2) * 7, -3 + (i // 2) * 6, 0, 5, 2.6, "wood_warm2")
            drum(m, 14.6 + (i % 2) * 7, -3 + (i // 2) * 6, 4.6, 5.4, 2.0, "ochre")
        flue(m, 1, 6, 26, 38, "rock3", 1.8)
    return m


def tidecaul(v):
    """Growers: clay over wattle, limewashed once, damp to the knee, shell on top."""
    m = Model(66, 42, 38)
    X, Y, Z = m._grid()
    clay = ("fabric_oat2", "ivory2", "fabric_oat")
    if v == 0:
        m.block(-24, -8, 0, 24, 13, 13, clay[0], 2)
        weather(m, clay[1], 951, 0.5, 6.0, on=(clay[0],))
        k = (m.g > 0) & (Z < 3 + 2.4 * noise3(m.g.shape, 4.0, 952))
        m.fill(k, "st_moss3")
        shingles(m, -24, 24, 2.5, 13.6, 12.6, 12, 8.0, ("st_teal2", "st_slate", "st_beetle"))
        for x in (-20, -8, 8, 20):
            m.box(x - 0.8, -8.8, 0, x + 0.8, -7.6, 13, "bark2")
        door(m, 0, -8, 8, 9.6, "st_teal")
        for x in (-14, 14):
            pane(m, x, -8, 4.6, 7, 5)
        for i in range(3):                                                 # trays on the sill, for supper
            m.box(-18 + i * 3, -10, 3, -15.6 + i * 3, -8, 4, "wood_warm2")
            m.dot(-16.8 + i * 3, -9, 4.6, ("ivory", "copper", "ivory")[i], 1.0)
        flue(m, 13, 6, 17, 31, "rock2", 1.8)
    else:
        m.block(-21, -8, 0, 7, 13, 21, clay[0], 2)
        weather(m, clay[1], 953, 0.5, 6.0, on=(clay[0],))
        k = (m.g > 0) & (Z < 3 + 2.4 * noise3(m.g.shape, 4.0, 954))
        m.fill(k, "st_moss3")
        m.box(-22, -8.8, 10.4, 8, -7, 11.8, "bark2")
        for x in (-20, -7, 6):
            m.box(x - 0.8, -8.8, 0, x + 0.8, -7.6, 21, "bark2")
        shingles(m, -21, 7, 2.5, 13.6, 20.6, 12, 9.0, ("st_teal2", "st_slate", "st_beetle"))
        door(m, -14, -8, 8, 9.6, "st_wine")
        pane(m, 0, -8, 4.4, 6, 5)
        for x in (-13, 0):
            pane(m, x, -8, 13.6, 6, 4.4)
        for x in (12, 28):                                                 # logs of their own, under cloth
            for y in (-8, 10):
                m.bar((x, y, 0), (x, y, 11), 0.8, "bark2")
        for i in range(9):
            m.box(10.6, -10 + i * 2.4, 11.4 - abs(i - 4) * 0.4, 29.4, -7.6 + i * 2.4, 12.2 - abs(i - 4) * 0.4, "st_teal" if i % 4 else "st_teal2")
        for y in (-5, 1, 7):
            _log(m, 13, 27, y, 2.0, 955 + y)
        flue(m, 0, 6, 25, 35, "rock2", 1.7)
    return m


CAPS = (("ivory", "fabric_oat"), ("copper", "fabric_rust"), ("oru_lilac", "oru_pale"))


def _cap(m, x, y, z, r, k):
    m.bar((x, y, z), (x, y, z + r * 0.9), max(0.5, r * 0.32), "ivory2")
    m.ellipsoid((x, y, z + r * 1.0), (r, r, r * 0.62), CAPS[k][0])
    m.dot(x - r * 0.3, y - r * 0.3, z + r * 1.4, CAPS[k][1], max(0.5, r * 0.35))


def _log(m, x0, x1, y, z, seed, k=0, r=1.8):
    rnd = random.Random(seed)
    rod(m, (x0, y, z), (x1, y, z), r, "bark")
    rod(m, (x0 - 0.3, y, z), (x0, y, z), r * 0.7, "wood_warm2")
    rod(m, (x1, y, z), (x1 + 0.3, y, z), r * 0.7, "wood_warm2")
    x = x0 + 1.4
    while x < x1 - 1:
        _cap(m, x, y + rnd.uniform(-1.6, 0.6), z + r * 0.7, rnd.uniform(1.0, 1.8), k)
        x += rnd.uniform(1.8, 3.4)


# ------------------------------------------------ Tailings: washing old waste


def washplant(_s=0):
    """Camp Tailings: waste goes up the belt, down through the screens, and out over the riffles. The heavy grains stay."""
    m = Model(118, 58, 72)
    X, Y, Z = m._grid()
    m.block(-55, -22, 0, 55, 22, 1.6, "ter_conc2", 1)
    for (a, b, top, q) in ((-30, 0, 50, 1), (0, 30, 34, 2)):                 # two steps down the plant
        for x in (a + 2, b - 2):
            for y in (-6, 17):
                lattice(m, x, y, 1.6, 1.4, 1.6, 17, "opt_iron", 4, 0.5)
        m.block(a, -8, 16, b, 19, top, "rust2", 0.5)
        ribs(m, a, b, -8, 17, top - 0.6, "rusty", 2.6)
        gable(m, a, b, -8, 19, top, 8, SHEET, 2.4)
        for z in (range(22, top - 6, 12)):
            for x in np.arange(a + 6, b - 3, 9):
                pane(m, x, -8, z, 6, 5)
    weather(m, "gunmetal", 961, 0.62, 8.0, on=("rust2", "rusty"))
    m.box(-31, -9.4, 15, 31, 19.6, 17, "opt_iron2")
    for i in range(27):                                                    # the belt in from the west
        x, z = -56 + i * 1.0, 3 + i * 1.62
        m.box(x, 2, z, x + 1.8, 10, z + 1.4, "opt_iron2")
        m.box(x, 1.2, z, x + 1.8, 2, z + 2.8, "opt_yellow2")
        m.box(x, 10, z, x + 1.8, 10.8, z + 2.8, "opt_yellow2")
        if i % 3:
            m.dot(x, 6 + math.sin(i * 2.0), z + 2, "ter_rego2" if i % 2 else "ter_gravel", 1.3)
    for x, z in ((-50, 11), (-40, 27)):
        for y in (2, 10):
            m.bar((x, y, 0), (x, y, z), 0.9, "opt_iron")
    for i, x in enumerate((-20, -6, 8, 22)):                                # sluices down the front
        for k in range(20):
            y, z = -8 - k * 0.72, 14 - k * 0.58
            m.box(x - 4.4, y - 0.8, z - 1, x + 4.4, y, z, "bark2")
            m.box(x - 3.6, y - 0.8, z, x + 3.6, y, z + 0.8, "helix_cyan" if k % 4 == 0 else "st_haze")
            if k % 4 == 2:
                m.box(x - 3.6, y - 0.8, z, x + 3.6, y, z + 1.4, "wood_warm2")
            for s in (-1, 1):
                q = x + s * 4.4
                m.box(q - 0.6, y - 0.8, z - 1, q + 0.6, y, z + 2.4, "wood_warm")
        for y, z in ((-12, 9), (-19, 3.6)):
            for s in (-1, 1):
                m.bar((x + s * 4, y, 1), (x + s * 4, y, z), 0.6, "bark2")
    for z in (17, 21):
        rod(m, (-26, -10, z), (30, -10, z), 1.1, "steel" if z == 17 else "copper")
    rod(m, (43, 4, 1.6), (43, 4, 22), 8.6, "steel2")                         # head tank
    for z in (4, 12, 20):
        rod(m, (43, 4, z), (43, 4, z + 0.9), 9.0, "opt_iron")
    m.ellipsoid((43, 4, 22), (8.4, 8.4, 3), "steel2")
    ladder(m, 43, -5.2, 2, 23)
    rod(m, (31, 4, 21), (43, 4, 21), 1.4, "copper")
    weather(m, "rust_streak", 962, 0.66, on=("steel2",))
    for x in (-54, 33, 54):
        lamp(m, x, -20, 15)
    return m


def trommel():
    """A turning screen on a frame: muck in at the high end, stones out at the low one."""
    m = Model(72, 34, 34)
    X, Y, Z = m._grid()
    for x in (-20, 18):
        for y in (-7, 7):
            m.bar((x, y, 0), (x, y * 0.8, 9), 1.2, "opt_yellow2")
    m.bar((-26, -7, 10), (26, -7, 6), 1.0, "opt_yellow2")
    m.bar((-26, 7, 10), (26, 7, 6), 1.0, "opt_yellow2")
    c = 16 - X * 0.08
    r = np.hypot(Y, Z - c)
    on = (np.abs(X) < 24) & (r < 7.6) & (r > 6.2)
    m.fill(on, "steel2")
    m.fill(on & (np.mod(X, 2) < 0.8) & (np.mod(np.arctan2(Y, Z - c) * 5, 1) < 0.6), "opt_iron2")
    for x in (-22, -8, 6, 22):
        m.fill((np.abs(X - x) < 1.0) & (r < 8.6) & (r > 6.2), "rust2")
    for i in range(9):                                                      # hopper
        m.box(-33 + i * 0.4, -5 - i * 0.6, 17 + i, -24 - i * 0.0, 5 + i * 0.6, 18 + i, "opt_yellow2" if i % 4 else "opt_iron")
    m.ellipsoid((-28.6, 0, 26), (4, 7, 2.4), "ter_gravel")
    m.block(8, -10, 0, 17, -5, 7, "blue2", 0.5)
    m.dot(12, -10.4, 5, "lamp_green", 0.8)
    rnd = random.Random(963)
    for _ in range(60):
        a = rnd.uniform(0, 1)
        m.dot(29 + rnd.uniform(-4, 4) * (1 - a), rnd.uniform(-7, 7) * (1 - a), a * 7, rnd.choice(("rock1", "rock2", "ter_gravel")), 1.4)
    m.box(-18, -4, 2, 16, 4, 3, "st_haze")
    m.soft = False
    return m


def tailheap(k):
    """Washed waste, in the cones it fell in: 0 one, 1 two run together."""
    m = Model(76, 44, 26)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6.0, 964 + k)
    h = np.zeros(X.shape)
    for cx, cy, r, t in (((0, 0, 21, 21),), ((-13, 1, 18, 16), (14, -1, 20, 20)))[k]:
        d = np.hypot((X - cx) / 1.15, Y - cy)
        h = np.maximum(h, t * np.clip(1 - d / (r * (0.86 + 0.28 * n)), 0, 1))
    m.fill(Z < h, "ter_rego2")
    m.fill((Z < h) & (n > 0.55), "ter_gravel")
    m.fill((Z < h) & (noise3(m.g.shape, 3.0, 966) > 0.64), "ter_rego1")
    ang = np.mod(np.arctan2(Y, X) * 5 + 2 * n, 1)
    m.fill((Z < h) & (ang < 0.12) & (Z < 14), "ter_rego3")
    m.soft = False
    return m


def settler(k):
    """A lined settling pond: 0 grey, 1 green as copper, 2 let dry and dug out."""
    m = Model(92, 60, 9)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5.0, 967 + k)
    e = np.maximum(np.abs(X) / 42.0, np.abs(Y) / 26.0)
    e = np.maximum(e, (np.abs(X) / 42.0 + np.abs(Y) / 26.0) / 1.72)
    bank = (e < 1.02 + 0.05 * n) & (e > 0.8)
    m.fill(bank & (Z < 6 - np.abs(e - 0.9) * 34), "ter_rego2")
    m.fill(bank & (Z < 6 - np.abs(e - 0.9) * 34) & (n > 0.55), "ter_gravel")
    c = (("st_haze", "st_haze2"), ("st_teal", "teal2"), ("ter_rego1", "ter_rego3"))[k]
    m.fill((e <= 0.84) & (Z < 2), c[0])
    m.fill((e <= 0.84) & (Z < 2) & (noise3((m.g.shape[0], m.g.shape[1], 1), 9.0, 968) > 0.58), c[1])
    if k == 2:
        crack = np.abs(noise3((m.g.shape[0], m.g.shape[1], 1), 5.0, 969) - 0.5) < 0.03
        m.fill((e <= 0.8) & (Z < 2) & crack, "ter_basalt")
        m.fill((np.hypot(X - 18, Y + 4) < 9 - Z * 1.6) & (Z < 6), "ter_rego2")
    else:
        for x in (-20, 20):                                                 # the overflow
            rod(m, (x, 16, 1), (x, 16, 5), 1.6, "opt_iron")
        rod(m, (30, -30, 2.6), (30, -17, 2.6), 1.2, "copper")
        m.box(-4, 10, 4.6, 4, 27, 5.6, "bark2")
        for y in (12, 19):
            for s in (-1, 1):
                m.bar((s * 3.4, y, 0), (s * 3.4, y, 5), 0.6, "bark2")
    m.soft = False
    return m


def rockerbox():
    """What one person can work alone: a rocker, a shovel, a pail and a pan."""
    m = Model(38, 26, 18)
    for y in (-4, 4):
        m.box(-12, y - 0.6, 4, 9, y + 0.6, 9, "wood_warm")
    m.box(-12, -4, 4, 9, 4, 5, "wood_warm2")
    m.block(-12, -5, 8, -3, 5, 13, "wood_warm", 0.5)
    m.box(-11, -4, 11, -4, 4, 13.4, "ter_gravel")
    m.bar((-3, 0, 9), (2, 0, 17), 0.6, "bark2")
    for x in (-9, 5):
        ring(m, (x, 4.4), 3.2, 4.4, -5, 5, "bark2")
    drum(m, 14, -4, 0, 5, 2.6, "steel2")
    drum(m, 14, -4, 4.4, 5.2, 2.0, "st_haze2")
    m.bar((12, 6, 0), (14, 8, 14), 0.5, "wood_warm")
    m.box(11, 5, 0, 14, 6, 4, "steel")
    m.soft = False
    return m


# --------------------------------------------- Cutpurse: the covered market


def arcade(_s=0):
    """Camp Cutpurse: the market hall. Iron ribs, old glass, and a light on over every counter until dawn."""
    m = Model(118, 58, 62)
    X, Y, Z = m._grid()
    m.block(-56, -22, 0, 56, 24, 1.6, "rock3", 1)
    for x in np.linspace(-52, 52, 9):                                        # columns down both sides
        for y in (-14, 20):
            rod(m, (x, y, 1), (x, y, 22), 1.2, "st_teal")
            m.box(x - 2, y - 2, 1, x + 2, y + 2, 3.4, "opt_iron")
            m.box(x - 1.8, y - 1.6, 20.6, x + 1.8, y + 1.6, 22.4, "brass")
    masonry(m, -53, 17, 1.6, 53, 22, 20, BRICK, 971, 4, 2)
    m.box(-54, -15.4, 22, 54, -12.6, 25, "st_teal2")
    for x in np.linspace(-52, 52, 9)[:-1]:                                   # scallops of ironwork between them
        for q in np.linspace(0, 13, 14):
            z = 22 - 3.4 * abs(math.cos(math.pi * q / 13))
            m.box(x + q, -14.6, z, x + q + 1, -13.6, 22, "st_teal")
    roof = vault(m, -54, 54, 3, 18, 25, 18, "window_dim")
    m.fill(roof, "glass")
    m.fill(roof & (noise3(m.g.shape, 9.0, 972) > 0.6), "window_dim")
    m.fill(roof & (noise3(m.g.shape, 7.0, 973) > 0.78), "window")
    m.fill(roof & ((np.mod(X + 0.5, 6.5) < 1.1)), "st_teal2")
    a = np.arctan2(Z - 25, (Y - 3))
    m.fill(roof & (np.mod(a * 5.2, 1) < 0.13), "st_teal2")
    m.fill(roof & (Z > 41.4), "st_teal")
    m.block(-52, 0, 42, 52, 6, 46, "opt_iron", 0.5)
    for x in range(-50, 51, 4):
        m.box(x, -0.6, 43, x + 2.6, 0.4, 45, "umbra_black2")
    for i, x in enumerate((-45, -31.6, -18.4, 18.4, 31.6, 45)):               # counters just inside
        c = CLOTH[i % 6]
        m.box(x - 5.4, -10, 1.6, x + 5.4, -5, 6.4, "wood_warm2")
        m.box(x - 5.6, -10.6, 3, x + 5.6, -10, 6.4, c)
        goods(m, x, -7.6, 6.4, 974 + i, 5, 10, 2.6)
        m.box(x - 5, 0, 1.6, x + 5, 4, 14, "gb_hide")
        for z in (6, 10):
            goods(m, x, -0.4, z, 980 + i + z, 5, 9, 0.6)
        m.dot(x, -8, 15, ("lamp_amber", "neon_pink", "lamp_amber", "neon_cyan", "lamp_amber", "neon_amber")[i], 1.5)
        m.bar((x, -8, 16), (x, -8, 22), 0.3, "opt_iron2")
    m.block(-11, -18, 1.6, 11, -8, 27, "rock3", 0.5)                          # the gatehouse and its clock
    masonry(m, -11, -18, 1.6, 11, -8, 27, BRICK, 990, 4, 2)
    arch = np.hypot(X, np.maximum(Z - 10, 0))
    m.fill((arch < 7.8) & (Z > 1.6) & (Y < -8) & (Y > -19.4), "ivory2")
    m.fill((arch < 6.6) & (Z > 1.6) & (Y < -6) & (Y > -20), 0)
    m.fill((arch < 6.6) & (Z > 1.6) & (np.abs(Y + 7) < 0.8), "window_dim")
    gable(m, -11, 11, -18, -8, 27, 6, ("st_teal2", "st_slate"), 1.8)
    m.box(-6, -19, 27, 6, -12, 38, "rust2")
    m.fill((np.hypot(X, Z - 33) < 4.6) & (Y < -18.6) & (Y > -20), "brass")
    m.fill((np.hypot(X, Z - 33) < 3.8) & (Y < -19) & (Y > -20.6), "lamp_white")
    m.bar((0, -20.4, 33), (0, -20.4, 36), 0.4, "umbra_black2")
    m.bar((0, -20.4, 33), (2, -20.4, 32), 0.4, "umbra_black2")
    gable(m, -6, 6, -19, -12, 38, 4, ("st_teal2", "st_slate"), 1.2)
    for x in (-55, -14, 14, 55):
        lamp(m, x, -20, 16)
    return m


def stall(k):
    """A pitch in the street: 0 fruit, 1 cloth, 2 knives and tools, 3 lamps, 4 a pot of something hot."""
    m = Model(44, 32, 30)
    c = (("war_red2", "ivory2"), ("oru_indigo", "ochre"), ("atlas_green2", "ivory2"), ("ochre2", "war_red2"), ("teal2", "fabric_oat"))[k]
    for x in (-15, 15):
        m.bar((x, -8, 0), (x, -8, 16), 0.7, "bark2")
        m.bar((x, 8, 0), (x, 8, 20), 0.7, "bark2")
    for i in range(20):                                                     # striped canvas
        y = -10 + i
        z = 16 + i * 0.24 - 0.8 * math.sin(math.pi * i / 19)
        for j in range(9):
            m.box(-18 + j * 4, y, z, -14 + j * 4, y + 1.2, z + 1, c[j % 2])
    for j in range(9):
        m.box(-18 + j * 4, -10.6, 14 + (j % 2) * 0.6, -14 + j * 4, -9.8, 17, c[j % 2])
    m.box(-15, -7, 0, 15, 0, 6, "wood_warm2")
    m.box(-16, -8, 6, 16, 1, 7, "wood_warm")
    rnd = random.Random(991 + k)
    if k == 0:
        for i in range(4):
            x = -11 + i * 7.4
            m.box(x - 3.2, -7.4, 7, x + 3.2, -1, 8.4, "bark2")
            q = ("war_red", "opt_yellow", "st_acid", "oru_orchid")[i]
            for _ in range(16):
                m.dot(x + rnd.uniform(-2.4, 2.4), rnd.uniform(-6.6, -1.8), 8.6 + rnd.uniform(0, 1.4), q, 1.0)
    elif k == 1:
        for i in range(8):
            x = -13 + i * 3.7
            rod(m, (x, -7, 8.4), (x, 0, 8.4), 1.5, rnd.choice(("war_red", "teal", "oru_lilac2", "opt_yellow2", "fabric_oat", "blue2")))
        for i in range(5):
            m.box(-13 + i * 5.6, 6, 6, -8.6 + i * 5.6, 7, 17, ("teal2", "war_red2", "ochre", "oru_plum", "ivory2")[i])
    elif k == 2:
        for i in range(9):
            x = -13 + i * 3.2
            m.box(x, -6.6, 7, x + 0.9, -2.6, 7.7, "steel")
            m.box(x, -2.6, 7, x + 0.9, -0.8, 8, "bark2")
            m.bar((x + 0.4, 7, 17), (x + 0.4, 7, 11 + i % 3), 0.5, ("steel", "copper", "opt_iron")[i % 3])
    elif k == 3:
        for i in range(6):
            x = -13 + i * 5.2
            m.bar((x, -9, 15), (x, -9, 13), 0.3, "opt_iron")
            m.ellipsoid((x, -9, 11.4), (1.7, 1.7, 2.0), ("lamp_amber", "neon_amber", "ember")[i % 3])
            m.block(x - 1.2, -5, 7, x + 1.2, -2.6, 10, "brass", 0.5)
            m.dot(x, -4, 10.4, "lamp_amber", 0.9)
    else:
        for x, q in ((-8, "ember"), (5, "copper")):
            drum(m, x, -4, 7, 11, 4.0, "opt_iron2")
            drum(m, x, -4, 10.4, 11.2, 3.2, q)
        for i in range(5):
            m.ellipsoid((11 + (i % 2) * 2.6, -6 + i * 1.3, 7.8), (1.3, 1.3, 0.8), "ivory")
        m.box(-14, 5, 6, 12, 7, 12, "gb_hide")
    m.bar((0, 0, 14), (0, 0, 17), 0.3, "opt_iron2")
    m.dot(0, 0, 13.4, "lamp_amber", 1.4)
    m.soft = False
    return m


def lampstring(_k=0):
    """Paper lanterns between two poles."""
    m = Model(74, 12, 32)
    for x in (-34, 34):
        m.bar((x, 0, 0), (x, 0, 27), 0.8, "bark2")
    m.sag((-34, 0, 26), (34, 0, 26), 5, 0.3, "opt_iron2")
    for i in range(7):
        t = (i + 1) / 8.0
        z = 26 - 5 * 4 * t * (1 - t) - 2.4
        m.ellipsoid((-34 + 68 * t, 0, z), (2.0, 2.0, 2.3), ("lamp_amber", "neon_red", "neon_amber", "lamp_amber", "neon_pink")[i % 5])
        m.dot(-34 + 68 * t, 0, z + 2.3, "opt_iron2", 0.6)
    m.soft = False
    return m


def barrow(k):
    """A hand cart: 0 loaded with bales and boxes, 1 empty and tipped up."""
    m = Model(44, 24, 22)
    for y in (-7, 7):
        ring(m, (0, 5), 3.6, 5.0, y - 0.6, y + 0.6, "bark2")
        for a in range(4):
            t = math.pi * a / 4
            m.bar((-math.cos(t) * 4, y, 5 - math.sin(t) * 4), (math.cos(t) * 4, y, 5 + math.sin(t) * 4), 0.4, "wood_warm2")
    dz = 0.0 if k == 0 else 0.34
    for i in range(26):
        x = -13 + i
        m.box(x, -5.6, 6 + x * dz, x + 1.2, 5.6, 7 + x * dz, "wood_warm")
        for y in (-5.6, 5.6):
            m.box(x, y - 0.5, 7 + x * dz, x + 1.2, y + 0.5, 9 + x * dz, "wood_warm2")
    for y in (-4, 4):
        m.bar((-13, y, 6.4 - 13 * dz), (-20, y, 6.4 - 19 * dz), 0.6, "bark2")
    if k == 0:
        for i, (x, y, w, c) in enumerate(((-7, -2, 4.6, "fabric_oat2"), (2, 0, 4.4, "war_red2"), (9, 1, 3.0, "teal2"))):
            m.block(x - w, y - 3.4, 7, x + w, y + 3.4, 12 + i % 2 * 2, c, 1)
        m.block(-5, -3, 12, 4, 3, 16, "ochre2", 1)
        m.bar((-4, -3.6, 7), (-4, -3.6, 16), 0.4, "bark")
    m.soft = False
    return m


# -------------------------------------------- Whitewake: over the ice by road


def haulshed(_s=0):
    """Whitewake Waypoint: four warm bays. A machine that stops outside overnight doesn't start in the morning."""
    m = Model(118, 58, 56)
    X, Y, Z = m._grid()
    m.block(-56, -22, 0, 56, 22, 1.4, "ter_conc2", 1)
    m.block(-54, -8, 1, 30, 20, 25, "gunmetal", 0.5)
    ribs(m, -54, 30, -8, 2, 24.6, "opt_iron", 2.7)
    m.box(-54.6, -8.8, 21.6, 30.6, -7.4, 25.6, "opt_yellow2")
    for i in range(4):
        x = -43.5 + i * 20.6
        m.box(x - 8.6, -9, 1, x + 8.6, -7, 20, "opt_iron2")
        if i in (1, 2):                                                      # open, the light on
            m.box(x - 7.6, -10, 1.4, x + 7.6, 6, 19, 0)
            m.box(x - 7.6, 5.4, 1.4, x + 7.6, 6.4, 19, "opt_iron")
            m.box(x - 7, 4.8, 13, x + 7, 5.6, 15, "lamp_amber")
            m.box(x - 7.6, -9.4, 17.4, x + 7.6, -8, 19.4, "ivory2")
        else:
            for z in range(6):
                m.box(x - 7.6, -9.8, 1.6 + z * 2.9, x + 7.6, -8.8, 4.2 + z * 2.9, "ivory2" if z != 4 else "window_dim")
                m.box(x - 7.6, -9.6, 4.1 + z * 2.9, x + 7.6, -8.8, 4.6 + z * 2.9, "steel2")
        m.box(x - 2, -9.6, 22.4, x + 2, -8.6, 24.8, "umbra_black2")
        m.dot(x, -9.8, 23.6, "lamp_white", 0.9)
        for s in (-1, 1):
            m.box(x + s * 9 - 0.8, -11, 1, x + s * 9 + 0.8, -9.6, 6, "hazard")
    _hauler(m, -22.9, -9, 1.2, "war_red", "war_red2")                          # nose out, being warmed
    gable(m, -54, 30, -8, 20, 25, 10, ("opt_iron", "gunmetal", "opt_iron2"), 2.6)
    for x in (-34, -12, 10):
        drum(m, x, 5, 33, 41, 2.6, "steel2")
        drum(m, x, 5, 40, 42, 3.6, "opt_iron")
    m.block(30, -10, 1, 54, 18, 17, "blue2", 1)                                # the office with a watch room over it
    m.block(33, -7, 17, 51, 12, 30, "blue2", 1)
    m.fill((m.g == V.M["blue2"]) & (np.mod(X, 7) < 0.7), "corv_navy")
    m.box(32, -8, 21, 52, 12.4, 27, "window")
    for x in np.arange(32, 53, 4):
        m.box(x - 0.4, -8.4, 21, x + 0.4, 12.6, 27, "ivory2")
    m.block(30.6, -10, 30, 53.4, 14, 32, "gunmetal", 0.5)
    railing(m, 31, 54, -10, 17, "ivory2")
    door(m, 36, -10, 8, 11, "ivory2")
    pane(m, 47, -10, 6, 9, 6)
    m.bar((49, 9, 32), (49, 9, 50), 0.6, "opt_iron")
    m.dot(49, 9, 50.6, "lamp_red", 1.3)
    m.bar((45, 9, 44), (53, 9, 44), 0.4, "steel")
    snow(m, 25, 1001, 0.38)
    for x in (-55, 31, 55):
        lamp(m, x, -20, 15)
    return m


def _hauler(m, x, y, z, a, b):
    """The front of a tracked tractor, nose towards you."""
    m.block(x - 5.6, y - 7, z + 3, x + 5.6, y + 12, z + 10, a, 1)
    m.block(x - 5, y - 1, z + 10, x + 5, y + 11, z + 16, a, 1)
    m.box(x - 4.4, y - 1.8, z + 11, x + 4.4, y - 0.6, z + 15, "glass")
    m.box(x - 4, y - 7.8, z + 4.4, x + 4, y - 6.8, z + 8.6, "opt_iron2")
    for q in range(4):
        m.box(x - 3.6, y - 8.2, z + 4.8 + q, x + 3.6, y - 7.4, z + 5.2 + q, "steel2")
    for s in (-1, 1):
        m.block(x + s * 7 - 1.8, y - 8, z, x + s * 7 + 1.8, y + 12, z + 5.6, "opt_iron2", 1)
        m.box(x + s * 7 - 2, y - 8.4, z + 5, x + s * 7 + 2, y + 12, z + 6.4, b)
        m.dot(x + s * 4.8, y - 8, z + 7.6, "lamp_white", 1.2)
        m.dot(x + s * 3.4, y - 1, z + 17, "lamp_amber", 0.9)


def icetrain(k):
    """0 a tracked tractor side on, 1 a covered sledge, 2 a tank sledge, 3 a flat sledge with timber and drums."""
    m = Model(88, 32, 32)
    if k == 0:
        for y in (-9, 9):
            m.block(-27, y - 2.6, 0.6, 27, y + 2.6, 8, "opt_iron2", 2.5)
            for i in range(27):
                m.box(-26.6 + i * 2, y - 3, 0, -25.4 + i * 2, y + 3, 1.4, "opt_iron")
                m.box(-26.6 + i * 2, y - 3, 7.4, -25.4 + i * 2, y + 3, 8.4, "opt_iron")
            for i in range(6):
                rod(m, (-21 + i * 8.4, y - 3.2, 4), (-21 + i * 8.4, y + 3.2, 4), 2.6, "steel2")
                rod(m, (-21 + i * 8.4, y - 3.6, 4), (-21 + i * 8.4, y - 3.2, 4), 1.0, "war_red2")
        m.block(-26, -8, 7, 28, 8, 13, "opt_iron", 1)
        m.block(-27, -9, 11, -6, 9, 17, "war_red", 1.5)                         # bonnet
        for i in range(5):
            m.box(-24 + i * 3.4, -9.6, 12.4, -22 + i * 3.4, -8.6, 15.4, "opt_iron2")
        m.block(-7, -9, 11, 9, 9, 25, "war_red", 1.5)
        m.box(-7.8, -7.6, 17.6, -6.4, 7.6, 23, "glass")
        m.box(-5, -9.8, 17.4, 0.6, -8.6, 22.6, "glass")
        m.box(2, -9.8, 17.4, 7, -8.6, 22.6, "glass")
        m.box(-28, -9.6, 14, 9, -8.8, 15.2, "ivory")
        m.block(10, -8, 13, 27, 8, 17, "opt_iron2", 0.5)
        rod(m, (13, 0, 20), (24, 0, 20), 3.4, "war_red2")
        for y in (-7, 7):
            drum(m, -9.6, y, 15, 28, 1.0, "steel")
        for y in (-6, -2, 2, 6):
            m.dot(-4, y, 26.2, "lamp_amber", 1.1)
        for y in (-7, 7):
            m.dot(-28, y, 13, "lamp_white", 1.3)
        for i in range(8):                                                     # a small plough
            m.box(-34 + abs(i - 4) * 0.5, -13 + i * 3.2, 1, -31, -9.6 + i * 3.2, 7.4, "opt_yellow2" if i % 2 else "opt_yellow")
    else:
        for y in (-7, 7):
            m.box(-30, y - 1.4, 0, 30, y + 1.4, 1.6, "steel2")
            m.bar((-30, y, 1), (-36, y, 5), 1.0, "steel2")
            for x in (-22, 0, 22):
                m.box(x - 1.6, y - 1.2, 1.4, x + 1.6, y + 1.2, 5, "opt_iron")
        m.box(-31, -9, 5, 31, 9, 7, "opt_iron")
        m.bar((-36, 0, 5.6), (-43, 0, 5.6), 0.9, "opt_yellow2")
        m.bar((-36, -7, 5), (-36, 7, 5), 0.8, "opt_iron")
        if k == 1:
            m.block(-30, -9, 7, 30, 9, 20, "teal2", 1.5)
            X, Y, Z = m._grid()
            m.fill((m.g == V.M["teal2"]) & (np.mod(X, 10) < 0.8), "opt_iron")
            for x in np.arange(-27, 29, 5):
                m.dot(x, -9.2, 8.4, "brass", 0.7)
        elif k == 2:
            rod(m, (-28, 0, 14.4), (28, 0, 14.4), 7.4, "ivory2")
            for x in (-27, -9, 9, 27):
                rod(m, (x, 0, 14.4), (x + 1, 0, 14.4), 7.8, "opt_iron")
            drum(m, 0, 0, 21, 23.6, 2.6, "opt_iron")
            m.box(-22, -8, 12, 22, -6.8, 14, "war_red2")
        else:
            for z in range(3):
                for i in range(5 - z):
                    rod(m, (-28, -6 + i * 3.4 + z * 1.7, 8.7 + z * 3), (4, -6 + i * 3.4 + z * 1.7, 8.7 + z * 3), 1.7, "wood_warm2" if (i + z) % 2 else "bark")
            for x in (-22, -4):
                m.bar((x, -9, 7), (x, -9, 16), 0.6, "opt_yellow2")
                m.bar((x, 9, 7), (x, 9, 16), 0.6, "opt_yellow2")
            for i in range(6):
                drum(m, 11 + (i % 3) * 7, -4 + (i // 3) * 8, 7, 15, 3.0, ("war_red2", "blue2", "opt_yellow2")[i % 3])
                drum(m, 11 + (i % 3) * 7, -4 + (i // 3) * 8, 10.6, 11.4, 3.3, "opt_iron")
    snow(m, 12, 1003 + k, 0.4)
    m.soft = False
    return m


def icepole():
    """A marker for the road over the ice, tall enough to see in a white-out."""
    m = Model(16, 14, 34)
    m.bar((0, 0, 0), (0, 0, 28), 0.8, "orange")
    for z in (9, 17, 25):
        m.box(-1.2, -1.2, z, 1.2, 1.2, z + 2.6, "stencil")
    m.dot(0, 0, 29.6, "lamp_amber", 1.6)
    m.ellipsoid((0, 0, 0), (4, 3.4, 2), "helix_white2")
    m.soft = False
    return m


def pumps():
    """Fuel by the road: two pumps, a roof, a tank."""
    m = Model(74, 40, 34)
    m.block(-24, -12, 0, 14, 10, 1.6, "ter_conc", 0.5)
    for x in (-20, 10):
        m.bar((x, 0, 1), (x, 0, 24), 1.4, "opt_iron")
    m.block(-28, -13, 24, 18, 11, 28, "war_red2", 0.5)
    m.box(-28.4, -13.6, 25, 18.4, -12.6, 27, "ivory")
    for x in (-18, -5, 8):
        m.dot(x, -8, 23.6, "lamp_white", 1.3)
    for x in (-13, 3):
        m.block(x - 3, -4, 1.6, x + 3, 2, 13, "war_red", 0.5)
        m.box(x - 2.2, -4.6, 8, x + 2.2, -3.6, 11.6, "lamp_white")
        m.box(x + 3, -3, 4, x + 4.2, 0, 9, "opt_iron2")
        m.bar((x + 3.6, -2, 8), (x + 5, -4, 3), 0.4, "umbra_black2")
    rod(m, (27, -14, 7), (27, 14, 7), 6.4, "ivory2")
    for y in (-8, 8):
        m.box(20, y - 1.4, 0, 34, y + 1.4, 3, "opt_iron")
        rod(m, (27, y - 0.6, 7), (27, y + 0.6, 7), 6.8, "opt_iron")
    snow(m, 12.6, 1015, 0.38)
    m.soft = False
    return m


# -------------------------------------------------- Mandible: rope by the mile


def tarhouse(_s=0):
    """Mandible Outpost: yarn goes in yellow at one end, through a copper of hot tar, and comes out black on the drum."""
    m = Model(118, 56, 60)
    X, Y, Z = m._grid()
    m.block(-56, -22, 0, 56, 22, 2, "rock3", 1)
    masonry(m, -52, -6, 2, 52, 20, 8, ("rock2", "rock3", "rock1"), 1021, 6, 2.4)
    reedwall(m, -51, 51, -5, 19, 8, 22, 1022)
    shingles(m, -51, 51, 9, 14, 21.6, 17, 11.0, ("gb_hide", "red_dark", "st_wine"), 4)
    m.box(-34, -8, 2, 10, 6, 20, 0)                                          # the front stands open
    m.box(-34, 5.4, 2, 10, 6.6, 20, "gb_hide")
    for x in (-34, -19.4, -4.6, 10):
        m.bar((x, -6, 2), (x, -6, 21), 1.4, "bark2")
        m.bar((x, -6, 0), (x, -6.8, 14), 1.7, "ivory2", 0.7)
    masonry(m, -21, -4, 2, -3, 5, 9, BASALT, 1023, 4, 2)                       # the copper, on its fire
    m.box(-16, -5, 2.6, -8, -3.4, 6.6, "furnace")
    m.ellipsoid((-12, 0.4, 10), (8, 4.6, 5), "copper")
    m.fill((np.hypot((X + 12) / 7.0, (Y - 0.4) / 3.8) < 1) & (Z > 11) & (Z < 20), 0)
    m.fill((np.hypot((X + 12) / 7.0, (Y - 0.4) / 3.8) < 1) & (Z > 10) & (Z < 11.4), "umbra_black2")
    for y in (-2.4, -0.4, 1.6):                                               # yarn over the rollers
        m.bar((-33, y, 13), (-19, y, 15), 0.5, "ochre")
        m.bar((-19, y, 15), (-14, y, 11.6), 0.5, "ochre")
        m.bar((-10, y, 11.6), (-4, y, 15), 0.5, "umbra_black2")
        m.bar((-4, y, 15), (3, y, 11), 0.5, "umbra_black2")
    for x in (-19, -4):
        rod(m, (x, -4, 14.4), (x, 4, 14.4), 1.2, "steel")
    rod(m, (4, -4, 9), (4, 4, 9), 5.4, "opt_iron2")
    for y in (-4.6, 4):
        rod(m, (4, y, 9), (4, y + 0.8, 9), 7.0, "bark2")
    for i in range(4):
        m.box(-32 + i * 2.6, -4, 2, -30 + i * 2.6, 3, 9 - i, "ochre" if i % 2 else "ochre2")
    m.block(-46, -9, 2, -39, -5, 15, "bark2", 0.5)
    door(m, -42.6, -9, 8, 12, "st_wine")
    for x in (18, 30, 42):
        pane(m, x, -5.6, 10, 8, 7)
    masonry(m, 20, 8, 20, 28, 15, 50, BASALT, 1024, 3, 2)
    m.box(19.4, 7.4, 47, 28.6, 15.6, 49, "rock2")
    for x in (-26, -12, 2):
        m.dot(x, -5, 19, "lamp_amber", 1.4)
    for i, x in enumerate((22, 34, 45)):                                        # finished coils
        for z in range(3):
            rod(m, (x, -15, 2.2 + z * 2.4), (x, -15, 4.4 + z * 2.4), 5.0 - z * 0.3, ("umbra_black2", "ochre", "umbra_black2")[(i + z) % 3] if i != 1 else "ochre")
        rod(m, (x, -15, 8.4), (x, -15, 9.6), 2.0, "bark2")
    for x in (-54, 14, 54):
        lamp(m, x, -20, 15)
    return m


def ropewalk(k):
    """The walk itself, a shed as long as the rope: 0 a length of it, 1 a length with a door, 2 an end with the hooks."""
    m = Model(52, 42, 30)
    X, Y, Z = m._grid()
    x0, x1 = -24, 24
    for x in (-24, -8, 8, 24):
        for y in (-11, 13):
            m.bar((x, y, 0), (x, y, 13), 1.0, "bark2")
    m.box(x0, 12, 0, x1, 13.6, 13, "gb_hide")
    m.box(x0, -11.6, 0, x1, -10.4, 5, "wood_warm2")
    weave = np.mod(np.floor(X / 2.0) + np.floor(Z / 1.5), 2) < 1
    m.fill((np.abs(X) < 24) & (np.abs(Y + 11.4) < 0.6) & (Z < 5) & weave, "fabric_oat2")
    for y, c in ((-7, "ochre"), (-3, "ochre"), (1, "umbra_black2"), (5, "ochre"), (9, "umbra_black2")):
        m.bar((x0, y, 8), (x1, y, 8), 0.7, c)
    for x in (-16, 0, 16):                                                   # trestles hold the strands up
        m.box(x - 0.6, -9, 0, x + 0.6, 11, 1, "bark2")
        for y in (-9, 11):
            m.bar((x, y, 0), (x, y, 8), 0.6, "bark2")
        m.box(x - 0.6, -9, 6.6, x + 0.6, 11, 7.4, "bark2")
    # a plain bowed roof, the ridge running on from one length to the next
    top = 13 + 11 * (1 - np.clip(np.abs(Y - 1) / 17.0, 0, 1)) ** 1.2
    on = (np.abs(Y - 1) < 17) & (Z < top) & (Z > top - 2.4) & (Z > 12) & (np.abs(X) < 24.4) & (Y > -7)
    row = np.floor(np.abs(Y - 1) / 2.7)
    tone = np.mod(np.sin(row * 12.9 + np.floor((X + 1.7 * np.mod(row, 2)) / 3.4) * 78.2 + 3) * 437.5, 1)
    m.fill(on, "gb_hide")
    m.fill(on & (tone < 0.34), "red_dark")
    m.fill(on & (tone > 0.8), "st_wine")
    m.fill(on & (np.mod(np.abs(Y - 1), 2.7) > 2.1), "umbra_black")
    m.bar((-24.4, 1, 24.4), (24.4, 1, 24.4), 1.0, "ivory2")
    m.box(x0, -7.6, 15.6, x1, -6.4, 17.6, "bark2")
    for x in (-24, 0, 24):
        m.bar((x, -11, 12), (x, -7, 16), 0.7, "bark2")
    if k == 1:
        m.box(-6, -12.4, 0, 6, -10, 5.4, 0)
        m.dot(-7.6, -11, 11, "lamp_amber", 1.3)
    if k == 2:
        m.block(14, -9, 0, 20, 11, 11, "opt_iron", 0.5)
        for y in (-7, -3, 1, 5, 9):
            rod(m, (12, y, 8), (14, y, 8), 1.6, "brass")
        ring(m, (23, 7), 4.0, 5.4, -12.6, -11.6, "brass")
        m.box(23.4, -11, 0, 24.6, 13, 13, "gb_hide")
    m.soft = False
    return m


def fibrerow(k):
    """Rope plant, taller than a man: 0 standing, 1 half cut and stooked, 2 stubble."""
    m = Model(60, 20, 30)
    rnd = random.Random(1031 + k)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 26) & (np.abs(Y) < 6 + noise3(m.g.shape, 3.0, 1032)) & (Z < 1.2), "ter_dirt2")
    for i in range(120):
        x, y = rnd.uniform(-25, 25), rnd.uniform(-5, 5)
        cut = k == 2 or (k == 1 and x > -2)
        h = rnd.uniform(1.6, 3.2) if cut else rnd.uniform(15, 23)
        m.bar((x, y, 0), (x + rnd.uniform(-1.4, 1.4), y, h), 0.55, "ochre2" if cut else rnd.choice(("olive", "hb_skin", "olive")))
        if not cut:
            for q in range(3):
                z = h * (0.55 + q * 0.18)
                m.dot(x + rnd.uniform(-1.4, 1.4), y - 0.6, z, rnd.choice(("hb_turf", "olive", "hb_tip")), 1.1)
            m.dot(x, y, h, "ochre", 0.9)
    if k == 1:
        for x in (5, 14, 22):
            for i in range(9):
                a = math.tau * i / 9
                m.bar((x + math.cos(a) * 3.6, math.sin(a) * 3.6, 0), (x - math.cos(a) * 1.6, -math.sin(a) * 1.6, 13), 0.7, "ochre" if i % 2 else "ochre2")
            ring_z = 8
            m.fill((np.hypot(X - x, Y) < 1.9) & (np.abs(Z - ring_z) < 0.6), "bark2")
    m.soft = False
    return m


def hankrack(k):
    """Combed fibre over rails to bleach: 0 yellow, 1 yellow and black."""
    m = Model(66, 26, 22)
    for x in (-28, 0, 28):
        for s in (-1, 1):
            m.bar((x, s * 7, 0), (x, 0, 16), 0.8, "bark2")
    for y, z in ((0, 16), (-4.6, 6.4), (4.6, 6.4)):
        m.bar((-30, y, z), (30, y, z), 0.7, "bark2")
    rnd = random.Random(1041 + k)
    for i in range(16):
        x = -26 + i * 3.4
        if i in (7, 8):
            continue
        c = rnd.choice(("ochre", "fabric_oat2", "ochre")) if k == 0 or i < 7 else rnd.choice(("umbra_black2", "gb_hide2"))
        lo = 5 + rnd.uniform(0, 2)
        for j in range(8):
            t = j / 8.0
            y = 1.0 + t * 3.6
            z = 17 - (17 - lo) * t
            for s in (-1, 1):
                m.box(x, s * y - 0.7, z - 1.6, x + 2.4, s * y + 0.7, z, c)
    m.soft = False
    return m


def ropecoil(k):
    """0 three great coils, 1 a hawser on a drum."""
    m = Model(48, 30, 22)
    X, Y, Z = m._grid()
    if k == 0:
        for (x, y, n, c) in ((-13, 2, 5, "ochre"), (2, -3, 3, "umbra_black2"), (15, 3, 4, "ochre2")):
            r = np.hypot(X - x, Y - y)
            for z in range(n):
                m.fill((r < 7.4 - 0.2 * z) & (r > 2.6) & (np.abs(Z - 1.3 - z * 2.5) < 1.2), c)
                m.fill((r < 7.6 - 0.2 * z) & (r > 7.0) & (np.abs(Z - 1.3 - z * 2.5) < 1.2) & (np.mod(np.arctan2(Y - y, X - x) * 7 + z * 0.5, 1) < 0.3), "gb_hide2")
    else:
        for x in (-12, 12):
            rod(m, (x - 0.8, 0, 9.4), (x + 0.8, 0, 9.4), 9.2, "wood_warm2")
            rod(m, (x - 1.2, 0, 9.4), (x + 1.2, 0, 9.4), 2.6, "opt_iron")
        rod(m, (-11, 0, 9.4), (11, 0, 9.4), 7.0, "umbra_black2")
        m.fill((np.abs(X) < 11) & (np.hypot(Y, Z - 9.4) > 6.0) & (np.hypot(Y, Z - 9.4) < 7.2) & (np.mod(X, 2.2) < 0.7), "gb_hide")
        m.bar((8, -6.6, 6), (17, -11, 1), 0.9, "umbra_black2")
        for y in (-9, 9):
            m.box(-15, y - 1, 0, 15, y + 1, 1.6, "bark2")
    m.soft = False
    return m


# --------------------------------------------------- Shardveil: tapping resin


def boilhouse(_s=0):
    """Fort Shardveil: the raw resin is boiled off in two tall stills. The spirit goes up the pipe, the amber runs out below."""
    m = Model(118, 56, 62)
    X, Y, Z = m._grid()
    m.block(-56, -21, 0, 56, 22, 2, "rock3", 1)
    masonry(m, -52, -8, 2, 26, 20, 9, ("rock2", "rock3", "rock4"), 1051, 6, 2.4)
    m.block(-51, -7, 9, 25, 19, 25, "gb_hide", 0.5)
    planks(m, -51, 25, -7, 9, 25, "gb_rim", 3)
    shingles(m, -51, 25, 6, 18, 24.6, 17, 13.0, ("umbra_black2", "red_dark", "gb_rim"), 4)
    for x in (-40, -13, 14):
        pane(m, x, -7.4, 14, 9, 7)
        m.box(x - 5.4, -8.6, 21.4, x + 5.4, -7, 22.6, "bark2")
    m.box(-34, -10, 2, -20, -6.6, 19, "bark2")                                  # wide doors, the glow of the fire
    m.box(-33, -10.6, 2, -21, -9, 18, "st_wine")
    for z in (6, 14):
        m.box(-33, -11, z, -21, -10.4, z + 1, "opt_iron")
    m.box(-6, -9, 2, 6, -7.4, 8, "opt_iron2")
    m.box(-4.6, -9.4, 2.6, 4.6, -8.6, 7, "furnace")
    for i, x in enumerate((34, 48)):                                          # the stills
        masonry(m, x - 6, -1, 2, x + 6, 11, 8, BASALT, 1052 + i, 4, 2)
        m.box(x - 3, -1.6, 2.6, x + 3, -0.4, 6.4, "furnace")
        rod(m, (x, 5, 8), (x, 5, 30), 6.0, "copper")
        for z in (9, 16, 23, 29):
            rod(m, (x, 5, z), (x, 5, z + 0.9), 6.4, "brass")
        m.ellipsoid((x, 5, 30), (6, 6, 5), "copper")
        rod(m, (x, 5, 33), (x, 5, 42), 2.0, "copper")
        rod(m, (x, 5, 41), (x - 9 + i * -14, 5, 41 - 3), 1.6, "copper")
        ring(m, (x, 19), 2.0, 3.2, -2.4, -1.2, "war_red")
    rod(m, (24, 5, 30), (24, 5, 38), 1.6, "copper")
    m.box(30, -12, 2, 54, -7, 4, "bark2")                                       # moulds, filling
    for i in range(4):
        m.block(31 + i * 6, -11.6, 4, 36 + i * 6, -7.4, 6.6, "opt_iron2", 0.5)
        m.box(31.8 + i * 6, -11, 6, 35.2 + i * 6, -8, 7, ("neon_amber", "ochre", "neon_amber2", "ochre2")[i])
    rod(m, (34, -1, 9), (34, -8.6, 8), 0.9, "copper")
    masonry(m, -48, 8, 22, -40, 15, 52, BASALT, 1054, 3, 2)
    m.box(-48.6, 7.4, 49, -39.4, 15.6, 51, "rock2")
    for i in range(4):                                                        # firewood along the wall
        for z in range(2):
            rod(m, (10 + i * 3, -13, 3.6 + z * 2.8), (10 + i * 3, -8, 3.6 + z * 2.8), 1.4, "wood_warm2" if (i + z) % 2 else "bark")
    for x in (-54, 27, 55):
        lamp(m, x, -19, 15)
    return m


def taptree(k):
    """A bled tree: chevrons cut down the trunk, a cup at the foot of each. 0 tall, 1 old and leaning, 2 worked out."""
    m = Model(48, 50, 80)
    X, Y, Z = m._grid()
    h = (66, 58, 24)[k]
    r = (4.6, 5.6, 5.0)[k]
    lean_ = (0.0, 0.07, 0.0)[k]
    cx = lean_ * Z * (1 if k == 1 else 0)
    rr = r * (1 - 0.5 * Z / 80.0) + 2.4 * np.exp(-Z / 3.0)
    d = np.hypot(X - cx, Y)
    m.fill((d < rr) & (Z < h * (1.0 if k == 2 else 0.8)), "bark")
    m.fill((d < rr) & (d > rr - 1.2) & (np.mod(np.arctan2(Y, X - cx) * 3.4 + 0.6 * noise3(m.g.shape, 4.0, 1061), 1) < 0.3) & (Z < h * 0.8), "gb_hide2")
    for i in range(3 if k < 2 else 2):                                          # the cuts face the road
        z0 = 6 + i * 8
        a = (np.abs(X - lean_ * Z) < 3.6) & (Y < 0) & (d > rr - 1.4) & (d < rr + 0.5) & (np.abs(Z - z0 - 0.8 * np.abs(X - lean_ * Z)) < 0.9)
        m.fill(a, "neon_amber" if i < 2 and k < 2 else "ochre2")
        m.box(lean_ * z0 - 1.6, -r - 1.8, z0 - 3, lean_ * z0 + 1.6, -r + 0.6, z0 - 0.6, "copper")
        m.dot(lean_ * z0, -r - 0.8, z0 - 0.6, "neon_amber", 0.9)
    if k == 2:
        m.fill((np.hypot(X, Y) < 5) & (np.abs(Z - 24) < 1.0) & (m.g > 0), "wood_warm")
        for i in range(5):
            a = i * 1.3
            m.dot(math.cos(a) * 7, math.sin(a) * 6, 1, "ivory2", 1.2)
    else:
        rnd = random.Random(1062 + k)
        for i in range(9):                                                   # crowns of dark needles, tier on tier
            z = h * 0.58 + i * (h * 0.44 / 9)
            rad = (19 - i * 1.9) * (1 if k == 0 else 1.05)
            ox = lean_ * z
            for j in range(13):
                a = math.tau * j / 13 + i * 0.7
                q = rad * rnd.uniform(0.75, 1.0)
                m.bar((ox, 0, z + 3), (ox + math.cos(a) * q, math.sin(a) * q, z - 2), 2.0, rnd.choice(("pine2", "pine1", "pine2", "st_beetle")), 0.8)
        m.ellipsoid((lean_ * h, 0, h + 4), (2.4, 2.4, 6), "pine1")
    m.soft = False
    return m


def resinpails(k):
    """0 full pails and a yoke, 1 cakes of finished amber stacked on a pallet, 2 a hand sledge with a tub."""
    m = Model(46, 28, 20)
    rnd = random.Random(1071 + k)
    if k == 0:
        for i in range(7):
            x, y = -14 + (i % 4) * 9 + (i // 4) * 4, -5 + (i // 4) * 9
            drum(m, x, y, 0, 6.4, 3.0, "wood_warm2", 3.6)
            drum(m, x, y, 2, 2.8, 3.5, "opt_iron")
            drum(m, x, y, 5.8, 6.8, 2.8, "neon_amber2" if i % 3 else "neon_amber")
        m.bar((-19, -10, 1), (12, -11, 1), 0.9, "bark2")
    elif k == 1:
        m.box(-18, -9, 0, 18, 9, 1.6, "bark2")
        for z in range(3):
            for i in range(4 - (z == 2)):
                for y in (-4.4, 4.4):
                    if rnd.random() < 0.94:
                        x = -13 + i * 8.6 + (z == 2) * 3
                        m.block(x - 3.8, y - 3.8, 1.6 + z * 4, x + 3.8, y + 3.8, 5.2 + z * 4, rnd.choice(("ochre", "neon_amber2", "ochre", "ochre2")), 0.5)
                        m.box(x - 2, y - 2, 5 + z * 4, x + 2, y + 2, 5.5 + z * 4, "neon_amber2")
    else:
        for y in (-6, 6):
            m.box(-16, y - 0.8, 0, 14, y + 0.8, 1.6, "ivory2")
            m.bar((14, y, 1), (19, y, 5), 0.8, "ivory2")
            for x in (-11, 8):
                m.bar((x, y, 1), (x, y, 5), 0.7, "bark2")
        m.box(-16, -7, 4.4, 14, 7, 5.6, "wood_warm2")
        drum(m, -2, 0, 5.4, 15, 6.6, "wood_warm")
        for z in (7, 12):
            drum(m, -2, 0, z, z + 1, 7.0, "opt_iron")
        drum(m, -2, 0, 14.4, 15.4, 5.6, "neon_amber2")
        m.bar((19, -6, 5), (19, 6, 5), 0.8, "bark2")
    m.soft = False
    return m


# --------------------------------------------- Tidecaul: growing in the dark


def capsheds(_s=0):
    """Camp Tidecaul: the drying loft. Louvres up top for the air, trays on every floor, and it smells of the wood after rain."""
    m = Model(118, 56, 62)
    X, Y, Z = m._grid()
    clay = ("fabric_oat2", "ivory2")
    m.block(-56, -21, 0, 56, 22, 2, "rock3", 1)
    m.block(-52, -7, 2, 52, 20, 19, clay[0], 2)
    weather(m, clay[1], 1081, 0.5, 7.0, on=(clay[0],))
    m.fill((m.g == V.M[clay[0]]) & (Z < 5 + 3 * noise3(m.g.shape, 4.0, 1082)), "st_moss3")
    for x in np.linspace(-52, 52, 9):
        m.box(x - 1, -8, 2, x + 1, -6.6, 19, "bark2")
    m.box(-53, -8.4, 18, 53, 20.6, 20, "bark2")
    m.block(-50, -5, 20, 50, 18, 31, "gb_hide", 0.5)                             # the loft: slats, half open
    for z in np.arange(20.6, 31, 1.7):
        m.box(-49, -6.2, z, 49, -4.6, z + 0.8, "wood_warm2")
        m.box(-49, -5.4, z + 0.8, 49, -4.4, z + 1.7, "umbra_black2")
    for x in np.linspace(-50, 50, 9):
        m.box(x - 0.9, -6.6, 20, x + 0.9, -4.6, 31, "bark2")
    for x in (-37.5, 12.5, 37.5):
        m.box(x - 5, -6.8, 22, x + 5, -5, 29.6, "window_dim")
        for i in range(3):
            m.box(x - 5, -7, 23 + i * 2.4, x + 5, -6, 23.8 + i * 2.4, "bark2")
    shingles(m, -50, 50, 8.5, 13.4, 30.6, 16, 15.0, ("st_teal2", "st_slate", "st_beetle"), 4)
    m.box(-19, -10, 2, 1, 6, 16, 0)                                              # an open bay: the sorting table
    m.box(-19, 5.4, 2, 1, 6.4, 16, "gb_hide")
    m.box(-17, -5, 2, -1, 1, 8, "wood_warm2")
    rnd = random.Random(1083)
    for i in range(6):
        x = -15.6 + i * 2.7
        m.box(x - 1.2, -4.6, 8, x + 1.2, 0.6, 9, "bark2")
        for y in (-3.4, -1.6, 0):
            m.dot(x, y, 9.4, CAPS[i % 3][0], 1.1)
    for z in (6, 10.4):
        m.box(-18, 3.4, z, 0, 5.4, z + 0.8, "wood_warm")
        for i in range(8):
            m.dot(-16.6 + i * 2.2, 4.2, z + 1.6, CAPS[rnd.randrange(3)][0], 1.0)
    m.dot(-9, -4, 14.6, "lamp_amber", 1.5)
    door(m, 13, -7, 10, 12, "st_teal")
    for x in (-45, -32, 26, 39):
        pane(m, x, -7, 7, 7, 6)
    for i, x in enumerate((24, 31, 38, 45)):                                      # baskets to go
        drum(m, x, -14, 2, 6.6, 2.8, "wood_warm", 3.4)
        for q in range(5):
            m.dot(x + math.cos(q * 1.3) * 1.7, -14 + math.sin(q * 1.3) * 1.7, 7.2, CAPS[i % 3][0], 1.3)
    masonry(m, 38, 9, 30, 45, 15, 52, BASALT, 1084, 3, 2)
    for x in (-54, 5, 55):
        lamp(m, x, -19, 15)
    return m


def shadebed(k):
    """Logs under dark cloth: 0 pale caps, 1 copper caps, 2 lilac caps."""
    m = Model(64, 44, 22)
    for x in (-27, 0, 27):
        for y in (-17, 17):
            m.bar((x, y, 0), (x, y, 14), 0.8, "bark2")
        m.bar((x, -17, 14), (x, 17, 14), 0.6, "bark2")
    for i in range(12):                                                    # rolled back from the front, so they can be picked
        y = -1 + i * 1.6
        z = 14.6 + 0.9 * math.sin(i * 1.3)
        m.box(-28.6, y, z, 28.6, y + 1.7, z + 0.9, "st_teal" if i % 5 else "st_teal2")
    rod(m, (-28.6, -2, 16), (28.6, -2, 16), 1.6, "st_teal2")
    for j, y in enumerate((-13, -6, 1, 8)):
        for a, b in ((-26, -2), (2, 26)):
            _log(m, a, b, y, 2.0, 1090 + k * 10 + j, k, 2.0)
    m.soft = False
    return m


def logstack(k):
    """Logs seeded and stood up to take: 0 leaned on a rail both sides, 1 cribbed up square."""
    m = Model(56, 32, 24)
    rnd = random.Random(1101 + k)
    if k == 0:
        for x in (-23, 23):
            m.bar((x, 0, 0), (x, 0, 13), 0.9, "bark2")
        m.bar((-24, 0, 12.6), (24, 0, 12.6), 0.9, "bark2")
        for i in range(11):
            for s in (-1, 1):
                x = -21 + i * 4.2 + (s > 0) * 1.6
                m.bar((x, s * 9, 0), (x, s * -0.6, 15), 1.5, rnd.choice(("bark", "gb_hide", "bark")))
                if s < 0:
                    for q in range(3):
                        t = 0.25 + q * 0.24 + rnd.uniform(-0.05, 0.05)
                        m.ellipsoid((x + rnd.uniform(-0.6, 0.6), -9 + 8.4 * t - 1.4, 15 * t), (1.5, 1.3, 0.8), CAPS[(i // 4) % 3][0])
    else:
        for z in range(5):
            for i in range(4):
                if z % 2:
                    rod(m, (-16 + i * 10.6, -9, 1.7 + z * 3.1), (-16 + i * 10.6, 9, 1.7 + z * 3.1), 1.6, "bark")
                    m.dot(-16 + i * 10.6, -9.2, 1.7 + z * 3.1, "wood_warm2", 1.2)
                else:
                    rod(m, (-20, -8 + i * 5.3, 1.7 + z * 3.1), (20, -8 + i * 5.3, 1.7 + z * 3.1), 1.6, "gb_hide" if i % 2 else "bark")
        for i in range(9):
            _cap(m, rnd.uniform(-18, 18), rnd.uniform(-9, 7), 15.4, rnd.uniform(1.0, 1.7), 0)
    m.soft = False
    return m


def dryrack(k):
    """Trays in a frame, five high: 0 full, 1 half of them out."""
    m = Model(44, 24, 28)
    for x in (-17, 17):
        for y in (-7, 7):
            m.bar((x, y, 0), (x, y, 24), 0.8, "bark2")
    rnd = random.Random(1111 + k)
    for i in range(5):
        z = 3 + i * 4.4
        if k and i in (1, 3):
            continue
        m.box(-17, -7, z, 17, 7, z + 0.8, "wood_warm")
        for y in (-7, 7):
            m.box(-17, y - 0.5, z, 17, y + 0.5, z + 1.6, "wood_warm2")
        for j in range(11):
            for y in (-5, -1.6, 2, 5):
                m.dot(-15 + j * 3 + rnd.uniform(-0.5, 0.5), y, z + 1.5, CAPS[(i + k) % 3][0], 1.0)
    m.box(-19, -9, 24, 19, 9, 25.2, "gb_hide")
    m.box(-19, -9.4, 25, 19, 9.4, 26, "st_teal2")
    m.soft = False
    return m


TOWNS = {f.__name__: f for f in (tailings, cutpurse, whitewake, mandible, shardveil, tidecaul)}
MARKS = {f.__name__: (f, 1) for f in (washplant, arcade, haulshed, tarhouse, boilhouse, capsheds)}
PIECES = {"trommel": ONE(trommel), "tailheap": (tailheap, 2), "settler": (settler, 3), "rockerbox": ONE(rockerbox), "stall": (stall, 5), "lampstring": ONE(lampstring), "barrow": (barrow, 2),
          "icetrain": (icetrain, 4), "icepole": ONE(icepole), "pumps": ONE(pumps), "ropewalk": (ropewalk, 3), "fibrerow": (fibrerow, 3), "hankrack": (hankrack, 2), "ropecoil": (ropecoil, 2),
          "taptree": (taptree, 3), "resinpails": (resinpails, 3), "shadebed": (shadebed, 3), "logstack": (logstack, 2), "dryrack": (dryrack, 2)}
CUT = {"washplant": 33, "arcade": 28, "haulshed": 25, "tarhouse": 28, "boilhouse": 30, "capsheds": 30}

if __name__ == "__main__":
    outpost_fifth.main(TOWNS, MARKS, PIECES, CUT)
