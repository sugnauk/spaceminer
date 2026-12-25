"""Seven working outposts: two houses each (`vx_oh_<town>_0`, `_1`), the works the
town lives by (`vx_om_*`), and what the trade leaves lying about (`vx_ob_*`).

    clinker     a cement works          coldlamp    a bush pilots' airfield
    scaffold    peat cutters            hollowsong  Vharr dyers
    null        growing tunnels         payday      a date plantation
    tongs       a wool station

    python3 outpost_fifth.py [name ...]     then import in Godot

Same rules as outpost_fourth.py. The plans are in godot/src/planets/towns/works.gd.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3
from outpost_fourth import reedwall, shingles, stilts
from outpost_homes import gable, planks, snow
from outpost_marks import lattice, ring
from outpost_second import courses, drum, flue, lamp, ribs, rod
from outpost_third import halves, hip, vault
from settlement import door, pane, patch

Model = V.Model
STEP = 32


def lean(m, x0, x1, y0, y1, z0, z1, mats, n=8):
    """A single slope of roof, high at the back, in sheets."""
    d = (y1 - y0) / n
    for i in range(n):
        z = z0 + (z1 - z0) * i / (n - 1.0)
        m.box(x0, y0 + d * i, z, x1, y0 + d * (i + 1), z + 1.2, mats[i % len(mats)])


def weather(m, mat, seed, cut=0.64, scale=6.0, below=None, on=None):
    """Patches of another tone over whatever is built so far."""
    k = (m.g > 0) & (noise3(m.g.shape, scale, seed) > cut)
    if on is not None:
        k = k & np.isin(m.g, [V.M[q] for q in on])
    if below is not None:
        k = k & (m._grid()[2] < below)
    m.fill(k, mat)


def ladder(m, x, y, z0, z1, mat="opt_iron"):
    for s in (-1.4, 1.4):
        m.bar((x + s, y, z0), (x + s, y, z1), 0.4, mat)
    for z in np.arange(z0 + 1.5, z1, 2.4):
        m.bar((x - 1.4, y, z), (x + 1.4, y, z), 0.35, mat)


def railing(m, x0, x1, y, z, mat="opt_yellow2"):
    m.bar((x0, y, z + 4), (x1, y, z + 4), 0.45, mat)
    m.bar((x0, y, z + 2.2), (x1, y, z + 2.2), 0.35, mat)
    for x in np.linspace(x0, x1, max(2, int(abs(x1 - x0) / 6) + 1)):
        m.bar((x, y, z), (x, y, z + 4), 0.45, mat)


# ------------------------------------------------------------------ houses


def clinker(v):
    """Kiln hands: cast from what they make, flat on top, everything a little dusty."""
    m = Model(66, 40, 34)
    if v == 0:
        m.block(-27, -8, 0, 27, 13, 14, "ter_conc2", 0.5)
        for z in (4.6, 9.2):                                     # the marks of the boards it was cast in
            m.box(-27.2, -8.3, z, 27.2, -7.8, z + 0.5, "hdeck3")
        weather(m, "ter_conc", 501, 0.6)
        m.box(-27.4, -8.6, 0, 27.4, 13.4, 2, "hdeck")
        m.block(-28.4, -10, 14, 28.4, 14, 16, "ter_conc", 0.5)
        m.block(-26, -8, 15.4, 26, 12, 16.4, "hdeck3", 0.5)
        for s in (-1, 1):
            door(m, s * 6, -8, 7, 9, "rust2")
            pane(m, s * 18, -8, 4, 9, 5)
            m.box(s * 6 - 5.4, -13, 11.6, s * 6 + 5.4, -8, 12.8, "ter_conc")
        drum(m, -18, 4, 16, 23, 4.4, "rust2")                    # water on the roof
        drum(m, -18, 4, 22.4, 23.6, 4.9, "opt_iron")
        m.block(8, 2, 16, 17, 8, 20, "hdeck3", 0.5)
        m.box(9, 1.6, 17, 16, 2.4, 19, "dark")
        m.bar((22, 9, 16), (22, 9, 28), 0.5, "opt_iron")
        m.bar((18.6, 9, 25), (25.4, 9, 25), 0.4, "opt_iron")
    else:
        m.block(-21, -8, 0, 11, 13, 21, "ter_conc2", 0.5)
        weather(m, "ter_conc", 502, 0.6)
        m.box(-21.4, -8.6, 0, 11.4, 13.4, 2, "hdeck")
        m.box(-21.4, -8.6, 10, 11.4, 13.4, 11.4, "ter_conc")
        m.block(-22.4, -10, 21, 12.4, 14, 23, "ter_conc", 0.5)
        m.block(-20, -8, 22.4, 10, 12, 23.4, "hdeck3", 0.5)
        door(m, -14, -8, 7, 9, "teal2")
        pane(m, 1, -8, 3.6, 9, 5)
        for x in (-14, 1):
            pane(m, x, -8, 13.6, 7, 4.6)
        m.block(11, -5, 0, 27, 12, 10, "rust2", 0.5)             # a brick shed against it
        courses(m, 11, 27, -5, 0, 10, "rock3", 2.2)
        lean(m, 11, 28.4, -7.4, 13, 9.6, 13, ("opt_iron", "gunmetal", "opt_iron"))
        m.box(15, -5.8, 0, 23, -4.6, 8, "opt_iron")
        for z in (2, 4, 6):
            m.box(15, -6, z, 23, -5.4, z + 0.5, "gunmetal")
        flue(m, 4, 8, 23, 30, "rust2", 1.8)
        railing(m, -21, 11, -8.6, 23, "opt_iron")
    return m


def coldlamp(v):
    """Pilots' timber: red boards, white corners, a steep roof the snow slides off."""
    m = Model(66, 40, 40)
    if v == 0:
        m.block(-26, -8, 0, 26, 13, 13, "war_red2", 0.5)
        planks(m, -26, 26, -8, 2, 13, "st_wine", 3)
        m.box(-26.6, -8.6, 0, 26.6, 13.6, 2.4, "rock3")
        for x in (-26, 26):
            m.box(x - 1, -8.8, 2, x + 1, -7, 13, "ivory")
        gable(m, -26, 26, -8, 13, 13, 12, ("st_slate", "st_ash"), 2.4)
        door(m, 0, -8, 8, 9, "ivory2")
        for x in (-17, -9, 9, 17):
            pane(m, x, -8, 4, 5, 5)
        m.block(-6, -13, 11.6, 6, -7, 13, "st_slate", 0.5)       # porch
        for x in (-5, 5):
            m.bar((x, -12.4, 0), (x, -12.4, 12), 0.7, "ivory")
        flue(m, 15, 4, 18, 32, "rock2", 2.0)
        snow(m, 12.6, 511, 0.36)
    else:
        m.block(-22, -8, 0, 8, 13, 13, "war_red2", 0.5)
        planks(m, -22, 8, -8, 2, 13, "st_wine", 3)
        for i in range(11):                                      # this one's gable faces you
            m.box(-22 + i * 1.36, -8, 13 + i, 8 - i * 1.36, 13, 14 + i, "war_red2")
        for i in range(13):
            for s in (-1, 1):
                x = -7 + s * (17.4 - i * 1.36)
                m.box(min(x, x + s * 2), -10.4, 12 + i, max(x, x + s * 2), 14.4, 14 + i, "st_slate" if i % 2 else "st_ash")
        m.box(-8.4, -10.4, 23, -5.6, 14.4, 26.4, "st_slate")
        m.box(-22.6, -8.6, 0, 8.6, 13.6, 2.4, "rock3")
        door(m, -14, -8, 8, 9, "ivory2")
        pane(m, 0, -8, 4, 7, 5)
        pane(m, -7, -8, 15, 6, 4.6)
        m.block(8, -4, 0, 27, 12, 10, "wood_warm2", 0.5)          # a store for skis, drums and spares
        planks(m, 8, 27, -4, 0, 10, "bark2", 3)
        lean(m, 7.6, 28.4, -7, 13, 9.6, 14, ("st_ash", "st_slate"))
        for x in (12, 14.6):
            m.bar((x, -6.4, 0), (x, -5, 13), 0.6, "opt_yellow2")
        drum(m, 20, -8, 0, 6.4, 3, "blue2")
        drum(m, 20, -8, 2.8, 3.6, 3.3, "opt_iron")
        flue(m, 1, 6, 18, 31, "rock2", 1.9)
        snow(m, 9.4, 512, 0.36)
    return m


def scaffold(v):
    """Cutters: tarred boards up on legs, turf on the roof, a stack for the stove."""
    m = Model(66, 42, 36)
    X, Y, Z = m._grid()
    if v == 0:
        stilts(m, -25, 25, -8, 13, 5)
        m.box(-27, -14, 4.4, 27, 13, 6, "wood_warm2")
        planks(m, -27, 27, -14.2, 4.4, 6, "bark2", 4)
        m.block(-24, -7, 6, 24, 12, 16, "gb_hide", 0.5)
        planks(m, -24, 24, -7, 6, 16, "bark2", 3)
        x0, x1, z0, rise = -24, 24, 16, 9
        door(m, -6, -7, 7, 14, "olive")
        m.box(-11.2, -8.4, 0, -0.8, -6.9, 4.4, 0)
        for x in (-17, 8, 18):
            pane(m, x, -7, 9, 6, 4.4)
        for i in range(3):
            m.box(-10, -19 + i * 1.7, 0, -2, -14 + i, 1.4 + i * 1.5, "bark")
        for i in range(9):                                       # turf for the stove
            m.box(13 + i % 3 * 3.6, -12.6, 6 + i // 3 * 1.8, 16.2 + i % 3 * 3.6, -9, 7.5 + i // 3 * 1.8, "ter_soil" if i % 2 else "gb_hide2")
        fx = 12
    else:
        stilts(m, -21, 9, -7, 13, 5, 3)
        m.box(-22, -13, 4.4, 28, 13, 6, "wood_warm2")
        planks(m, -22, 28, -13.2, 4.4, 6, "bark2", 4)
        stilts(m, 13, 27, -11, 12, 5, 2)
        m.block(-19, -6, 6, 8, 12, 18, "gb_hide", 0.5)
        planks(m, -19, 8, -6, 6, 18, "bark2", 3)
        x0, x1, z0, rise = -19, 8, 18, 8
        door(m, -11, -6, 7, 14, "teal2")
        m.box(-16.2, -7.4, 0, -5.8, -5.9, 4.4, 0)
        pane(m, 2, -6, 9, 6, 5)
        for i in range(3):
            m.box(-15, -18 + i * 1.7, 0, -7, -13 + i, 1.4 + i * 1.5, "bark")
        for x in (13, 27):                                       # a drying loft, open to the wind
            for y in (-10, 10):
                m.bar((x, y, 6), (x, y, 17), 0.8, "bark2")
        for z in (8, 11.6):
            m.box(12.4, -10, z, 27.6, 10, z + 0.8, "bark")
            for i in range(10):
                m.box(13.4 + i % 5 * 2.8, -8 + i // 5 * 8, z + 0.8, 15.4 + i % 5 * 2.8, -2 + i // 5 * 8, z + 2.6, "ter_soil" if i % 3 else "gb_hide2")
        lean(m, 11, 29, -12, 12, 15.6, 18.6, ("wood_warm2", "bark"))
        fx = 2
    gable(m, x0, x1, -6.5, 12.5, z0, rise, ("ter_moss",), 2.2)
    roof = (Z >= z0) & np.isin(m.g, [V.M["ter_moss"]])
    patch(m, roof, ("st_moss3", "ter_moss", "leaf2"), 521 + v, 4.0)
    m.box(x0 - 2.4, -8.9, z0 - 0.4, x1 + 2.4, -8, z0 + 1.4, "bark2")    # a board that keeps the sods on
    flue(m, fx, 4, z0 + 3, z0 + rise + 7, "rock2", 1.9)
    return m


def hollowsong(v):
    """Dyers: limewashed mud, a shell roof, and whatever colour was left over round the door."""
    m = Model(66, 40, 40)
    a, b = ("teal2", "red2") if v == 0 else ("oru_plum", "ochre")
    if v == 0:
        m.block(-24, -8, 0, 24, 13, 14, "st_tooth", 1)
        weather(m, "ivory2", 531, 0.6)
        m.box(-24.6, -8.6, 0, 24.6, 13.6, 3, "gb_hide")
        shingles(m, -24, 24, 2.5, 13.5, 13.6, 12, 3.0, ("oru_plum3", "umbra_black", "st_wine"))
        door(m, -7, -8, 8, 9.5, a)
        for x in (-18, 8, 18):
            pane(m, x, -8, 4.6, 6, 5)
        for x in (-20, -4, 12):
            m.bar((x, -9, 12.4), (x, -7, 12.4), 0.9, "bark2")
        m.fill((np.abs(m._grid()[1] + 8.4) < 0.5) & (np.abs(m._grid()[2] - 11.4) < 0.7) & (np.abs(m._grid()[0]) < 24), b)
        drum(m, 26.6, -6, 0, 6, 3.4, "gb_hide")
        drum(m, 26.6, -6, 5.2, 6.2, 2.8, "liq_violet")
    else:
        m.block(-19, -8, 0, 11, 13, 20, "st_tooth", 1)
        weather(m, "ivory2", 532, 0.6)
        m.box(-19.6, -8.6, 0, 11.6, 13.6, 3, "gb_hide")
        m.box(-19.6, -9.6, 10.4, 11.6, -7, 11.6, "bark2")
        shingles(m, -19, 11, 2.5, 13.5, 19.6, 11, 4.0, ("st_wine", "red_dark", "oru_plum3"))
        door(m, -12, -8, 8, 9, a)
        pane(m, 3, -8, 3.6, 8, 5)
        for x in (-12, 3):
            pane(m, x, -8, 13, 6, 4.8)
        for x in (14, 27):                                       # cloth over a pole, drying
            m.bar((x, -4, 0), (x, -4, 15), 0.8, "bark2")
        m.bar((12, -4, 15), (29, -4, 15), 0.7, "bark2")
        for i, c in enumerate(("oru_orchid", "ochre", "teal2")):
            m.box(14.6 + i * 4.2, -4.8, 3 + i % 2, 18 + i * 4.2, -3.2, 15.6, c)
        m.fill((np.abs(m._grid()[1] + 8.4) < 0.5) & (np.abs(m._grid()[2] - 9) < 0.7) & (m._grid()[0] > -2) & (m._grid()[0] < 11), b)
    return m


def null(v):
    """Growers: a pressure hull, sand banked up its back, a lock to come in by."""
    m = Model(66, 42, 30)
    X, Y, Z = m._grid()
    if v == 0:
        on = vault(m, -26, 26, 3, 11, 4, 11, "vapour2")
        m.fill((np.abs(X) < 26) & (Y > -8) & (Y < 14) & (Z < 4), "vapour2")
        body = m.g > 0
        m.fill(body & (np.mod(X, 13) < 1.2), "steel2")
        weather(m, "hdeck3", 541, 0.62, on=("vapour2",))
        m.fill(body & (np.abs(Z - 4) < 0.7), "atlas_green")
        m.block(-6, -14, 0, 6, -4, 13, "hdeck3", 1.5)               # the lock
        m.box(-6.6, -14.6, 11.6, 6.6, -4, 13.4, "atlas_green")
        door(m, 0, -14, 7, 9, "opt_yellow2")
        for s in (-1, 1):
            for x in (13, 21):
                m.fill((np.hypot(X - s * x, Z - 7) < 3.2) & (Y < -3) & (Y > -10) & (m.g > 0), "opt_iron")
                m.fill((np.hypot(X - s * x, Z - 7) < 2.4) & (Y < -3) & (Y > -10) & (m.g > 0), "window")
        m.block(14, 0, 14, 21, 6, 18, "hdeck", 0.5)
        m.dot(17.5, 0, 16, "dark", 1.5)
        m.bar((-19, 4, 14), (-19, 4, 25), 0.5, "opt_iron")
        m.dot(-19, 4, 25, "lamp_red", 1.0)
        bank = (np.abs(X) < 29) & (Y > 5) & (Z < 9 - (np.abs(Y - 12)) * 0.6 + 1.5 * noise3(m.g.shape, 5.0, 542))
    else:
        rod(m, (-20, 3, 5), (4, 3, 5), 10.6, "vapour2")
        m.fill((X > -20) & (X < 4) & (np.abs(Y - 3) < 10.6) & (Z < 5), "vapour2")
        m.fill((np.hypot(X - 15, Y - 3) < 11.4) & (Z < 13), "hdeck3")
        m.fill((np.hypot(X - 15, Y - 3) < 12) & (np.abs(Z - 12.6) < 0.8), "atlas_green")
        q = np.hypot(X - 15, Y - 3)
        m.fill((q < 10.6 - np.clip(Z - 13, 0, 9) * 1.1) & (Z >= 13) & (Z < 18), "vapour2")
        body = m.g > 0
        m.fill(body & (X < 4) & (np.mod(X, 8) < 1.0), "steel2")
        weather(m, "hdeck", 543, 0.64, on=("vapour2", "hdeck3"))
        door(m, 15, -8.6, 7, 9, "opt_yellow2")
        for x in (-15, -5):
            m.fill((np.hypot(X - x, Z - 7) < 3.4) & (Y < 0) & (m.g > 0), "opt_iron")
            m.fill((np.hypot(X - x, Z - 7) < 2.6) & (Y < 0) & (m.g > 0), "window")
        m.block(-24, -4, 0, -19, 8, 9, "steel2", 1)
        rod(m, (-14, -9.5, 2), (2, -9.5, 2), 1.0, "copper")
        bank = (X > -26) & (X < 6) & (Y > 6) & (Z < 10 - (np.abs(Y - 13)) * 0.6 + 1.5 * noise3(m.g.shape, 5.0, 544))
    m.fill(bank, "ter_rego2", only_empty=True)
    m.fill(bank & (noise3(m.g.shape, 3.0, 545) > 0.6) & np.isin(m.g, [V.M["ter_rego2"]]), "ter_rego1")
    return m


def payday(v):
    """Planters: whitewash over mud, blue doors, a roof to sleep on when it is hot."""
    m = Model(66, 40, 34)
    if v == 0:
        m.block(-26, -8, 0, 12, 13, 14, "ivory", 1)
        m.block(12, -5, 0, 26, 13, 10, "ivory", 1)
        weather(m, "ivory2", 551, 0.62)
        m.box(-26.4, -8.4, 0, 26.4, 13.4, 2.6, "fabric_oat2")
        m.box(12, -8.6, 0, 26.6, -5.6, 2.8, 0)
        m.block(-25, -7, 13, 11, 12, 15, 0, 0.5)
        m.block(-25, -7, 12.4, 11, 12, 13, "fabric_oat2", 0.5)
        for x in range(-22, 12, 7):                              # beam ends
            m.bar((x, -10, 11.4), (x, -7, 11.4), 0.8, "bark2")
        door(m, -15, -8, 7, 9, "blue2")
        pane(m, -3, -8, 4, 6, 5)
        pane(m, 7, -8, 4, 5, 5)
        pane(m, 20, -5, 3.4, 6, 4)
        for x in (-22, -8):                                      # shade on the roof
            for y in (-2, 10):
                m.bar((x, y, 13), (x, y, 22), 0.6, "bark2")
        for i in range(8):
            m.box(-23.4, -3.6 + i * 1.9, 21.6 + i % 2 * 0.3, -6.6, -2 + i * 1.9, 22.6, "fabric_oat" if i % 2 else "blue2")
        for i, c in enumerate(("fabric_rust", "ochre")):
            m.dot(1 + i * 5, 4, 14, c, 2.2)
    else:
        m.block(-24, -8, 0, 6, 13, 12, "ivory", 1)
        m.block(-24, 0, 12, -4, 13, 22, "ivory", 1)
        weather(m, "ivory2", 552, 0.62)
        m.box(-24.4, -8.4, 0, 6.4, 13.4, 2.6, "fabric_oat2")
        m.block(-23, -7, 11, 5, -0.6, 13, "fabric_oat2", 0.5)
        m.box(-23, 1, 21.4, -5, 12, 23, 0)
        for x in range(-21, 6, 6):
            m.bar((x, -10, 9.6), (x, -7, 9.6), 0.8, "bark2")
        for x in range(-21, -5, 6):
            m.bar((x, -2, 19.4), (x, 1, 19.4), 0.8, "bark2")
        door(m, -2, -8, 7, 9, "teal2")
        pane(m, -15, -8, 4, 7, 5)
        pane(m, -14, 0, 14.6, 7, 4.4)
        for x in (10, 27):                                       # an arbour
            for y in (-9, 8):
                m.bar((x, y, 0), (x, y, 11), 0.8, "bark2")
        for i in range(8):
            m.box(8, -10 + i * 2.6, 11, 29, -9 + i * 2.6, 12, "bark")
        k = (m._grid()[0] > 7) & (np.abs(m._grid()[2] - 12.4) < 1.6) & (m._grid()[1] < 10) & (noise3(m.g.shape, 2.6, 553) > 0.5)
        m.fill(k, "leaf2")
        m.fill(k & (noise3(m.g.shape, 2.0, 554) > 0.6), "leaf3")
        m.box(13, -1, 0, 24, 4, 3, "blue2")
        drum(m, 18, -5, 0, 5, 2.6, "fabric_rust", 3.2)
    return m


def tongs(v):
    """Shearers: weatherboard under a tin roof, a veranda all along the front."""
    m = Model(66, 42, 36)
    if v == 0:
        m.block(-24, -5, 0, 24, 14, 17, "fabric_oat2", 0.5)
        for z in range(2, 17, 2):                                # boards lie flat here
            m.box(-24.2, -5.3, z, 24.2, -4.8, z + 0.4, "wood_warm2")
        hip(m, -24, 24, -5, 14, 17, 8, ("rust2", "rusty", "rust2", "opt_iron"), 1.6)
        lean(m, -27, 27, -11.6, -4, 14, 16.4, ("rusty", "rust2", "opt_iron"), 5)
        m.box(-27, -13, 0, 27, -4, 1.6, "wood_warm2")
        planks(m, -27, 27, -13.2, 0, 1.6, "bark2", 4)
        for x in (-26, -13, 0, 13, 26):
            m.bar((x, -11, 0), (x, -11, 14.4), 0.8, "ivory2")
        door(m, 0, -5, 8, 9, "atlas_green2")
        for x in (-16, 16):
            pane(m, x, -5, 4, 8, 4.6)
        m.box(-22, -11, 1.6, -12, -8, 4, "wood_warm")
        flue(m, 14, 6, 19, 30, "rock4", 2.0)
    else:
        m.block(-16, -6, 0, 16, 14, 13, "fabric_oat2", 0.5)
        for z in range(2, 13, 2):
            m.box(-16.2, -6.3, z, 16.2, -5.8, z + 0.4, "wood_warm2")
        gable(m, -16, 16, -6, 14, 13, 8, ("opt_iron", "rusty", "rust2"), 2)
        door(m, -8, -6, 8, 9, "blue2")
        pane(m, 6, -6, 4, 8, 4.6)
        flue(m, 9, 7, 16, 27, "rock4", 2.0)
        for y in (-3, 9):                                        # the rain it ever gets, kept
            m.box(19, y - 0.8, 0, 28, y + 0.8, 6, "bark2")
        drum(m, 23.6, 3, 6, 18, 6.4, "rusty")
        for z in (7.4, 11.6, 16):
            drum(m, 23.6, 3, z, z + 0.7, 6.8, "opt_iron")
        m.bar((16, 1, 13), (20, 1, 17), 0.6, "opt_iron")
        m.box(-28, -4, 0, -17, 8, 7, "wood_warm2")
        lean(m, -29, -16, -7, 9, 7, 11, ("rusty", "opt_iron"))
        m.box(-26, -4.4, 0, -19, -3.6, 6, "dark")
    return m


# ------------------------------------------------------ the works themselves


def cementworks(k):
    """Clinker Outpost: 0 the tower that heats the meal, 1 the mill it goes to, with four silos and a loading bay.
    Built as one and cut apart, so the bridge between them meets."""
    m = Model(124, 52, 92)
    X, Y, Z = m._grid()
    for x in (-34, -12):                                          # the tower: concrete frame, six floors, open
        for y in (-12, 12):
            m.box(x - 1.8, y - 1.8, 0, x + 1.8, y + 1.8, 80, "ter_conc2")
    for z in (14, 28, 42, 56, 70, 80):
        m.block(-37, -15, z, -9, 15, z + 1.8, "ter_conc", 0.5)
        railing(m, -36, -10, -14.4, z + 1.8)
        railing(m, -36, -10, 14.4, z + 1.8)
    for i, z in enumerate((18, 32, 46, 60)):                       # cyclones, one a floor, left and right in turn
        for s, y in ((-1, -5), (1, 5)):
            x = -23 + (5.4 if (i + s) % 2 else -5.4)
            drum(m, x, y, z + 4, z + 9.6, 5.2, "radiator")
            drum(m, x, y, z - 3, z + 4, 1.4, "radiator", 5.2)
            drum(m, x, y, z + 9.4, z + 10.4, 5.6, "steel2")
        m.bar((-28, -5, z + 11), (-18, -5, z + 15), 1.7, "pipe")
    m.block(-29, -7, 71.8, -17, 7, 79, "hdeck3", 0.5)
    m.block(-28, -8, 81.8, -18, 6, 88, "rust2", 0.5)
    ribs(m, -28, -18, -8, 82, 88, "rusty")
    ladder(m, -35.4, -16.4, 0, 80)
    m.block(-6, -14, 0, 26, 18, 26, "radiator", 0.5)               # the mill
    ribs(m, -6, 26, -14, 9, 26, "vapour2", 2.4)
    m.box(-6.4, -14.6, 0, 26.4, 18.4, 8, "ter_conc2")
    gable(m, -6, 26, -14, 18, 26, 7, ("rust2", "rusty", "rust2"), 1.6)
    m.block(4, -4, 32, 16, 8, 37, "rust2", 0.5)
    for x in (5.4, 8.4, 11.4, 14):
        m.box(x - 0.8, -4.4, 33, x + 0.8, -3.6, 36, "dark")
    m.box(5, -15.2, 0, 15, -13.6, 13, "opt_iron2")                 # a roller door, half up, warm behind
    m.box(6, -15.4, 0, 14, -14, 7, "window_dim")
    for z in np.arange(8, 13, 1.4):
        m.box(5.4, -15.6, z, 14.6, -15, z + 0.4, "steel2")
    for x in (0, 20):
        pane(m, x, -14, 14, 7, 5)
        pane(m, x, -14, 3, 6, 4)
    for i, (x, y) in enumerate(((35, 8), (50, 8), (35, -7), (50, -7))):
        drum(m, x, y, 9, 46, 7.0, "ter_conc")
        drum(m, x, y, 3, 9, 3.0, "steel2", 7.0)
        for z in (16, 28, 40):
            drum(m, x, y, z, z + 0.8, 7.3, "ter_conc2")
        for s in (-1, 1):
            m.bar((x + s * 5, y - 4, 0), (x + s * 5, y - 4, 10), 0.9, "opt_iron")
    X0 = (np.abs(X + 23) < 9.6) & (np.abs(Y) < 10.4)
    m.fill(X0 & np.isin(m.g, [V.M["ter_conc"]]) & (Z < 62), 0)      # only beams: you look down through it
    weather(m, "ter_conc2", 561, 0.62, 7.0, on=("ter_conc",))
    m.block(29, -13, 46, 57, 14, 48, "hdeck3", 0.5)
    railing(m, 30, 56, -12.6, 48)
    m.block(38, -2, 48, 47, 6, 55, "rust2", 0.5)
    ribs(m, 38, 47, -2, 48, 55, "rusty")
    m.bar((44, 2, 53), (-14, 2, 57.6), 2.6, "opt_yellow2")            # the elevator bridge from tower to silos
    m.bar((44, 0, 53), (-14, 0, 57.6), 1.0, "rusty")
    for y in (-15.4,):
        m.box(41, y - 0.6, 22, 44.4, y + 1.6, 33, "stencil")
        m.box(42, y - 0.9, 23.4, 43.4, y, 31.6, "corv_navy")
    for x in (-38, 28, 57):
        lamp(m, x, -17, 15)
    m.dot(-23, -1, 89, "lamp_red", 1.4)
    m.soften()
    a, b = ((-40, -6), (-6, 60))[k]
    part = Model(b - a, 52, 92)
    part.g = m.g[int((a + 62) * 2):int((b + 62) * 2)].copy()
    part.soft = False
    return part


def rotary(step=0):
    """The kiln: a steel tube as long as a street, on a slope, never not turning."""
    m = Model(118, 30, 34)
    X, Y, Z = m._grid()
    axis = 17.5 - X * 0.055
    d = np.hypot(Y, Z - axis)
    a = np.arctan2(Z - axis, Y) + step * math.tau / 24.0
    on = (d < 6.6) & (np.abs(X) < 52)
    m.fill(on, "rust2")
    m.fill(on & (noise3(m.g.shape, 7.0, 571) > 0.58), "rusty")
    hot = on & (X > 20)
    m.fill(hot & (noise3(m.g.shape, 5.0, 572) < 0.72), "rust_streak")
    m.fill(on & (np.abs(np.mod(X, 13) - 6.5) < 0.5), "opt_iron")          # its plates, going round
    m.fill(on & (np.abs(np.mod(a * 6 / math.tau, 1) - 0.5) < 0.05) & (d > 5.8), "opt_iron")
    for x in (-34, 0, 34):                                          # tyres, rollers and the piers they sit on
        ax = 17.5 - x * 0.055
        m.fill((d < 8.2) & (np.abs(X - x) < 2.0), "steel2")
        m.fill((d < 8.2) & (d > 7.2) & (np.abs(X - x) < 1.0), "steel")
        m.block(x - 5, -10, 0, x + 5, 10, ax - 9.6, "ter_conc2", 0.5)
        m.box(x - 5.6, -10.6, 0, x + 5.6, 10.6, 2, "hdeck")
        for s in (-1, 1):
            rod(m, (x - 2, s * 6.4, ax - 7.6), (x + 2, s * 6.4, ax - 7.6), 2.6, "opt_iron")
    m.fill((d < 9.8) & (np.abs(X + 14) < 1.3), "opt_iron2")               # the gear that drives it
    m.fill((d < 10.4) & (d > 9) & (np.abs(X + 14) < 1.3) & (np.mod(a * 36 / math.tau, 1) < 0.5), "opt_iron")
    m.block(-19, -13, 0, -9, -7, 9, "opt_yellow2", 0.5)
    rod(m, (-14, -13, 6), (-14, -9, 6), 3.0, "opt_iron")
    m.block(48, -9, 0, 57, 9, 25, "hdeck3", 0.5)                       # the burner's hood
    m.box(49, -9.6, 7, 56, -8.6, 14, "opt_iron2")
    m.box(50, -9.9, 8, 55, -9, 13, "furnace")
    m.block(47, -10, 24.4, 58, 10, 26.4, "rust2", 0.5)
    m.block(-57, -8, 0, -49, 8, 29, "hdeck3", 0.5)
    m.block(-58, -9, 28.4, -48, 9, 30.4, "rust2", 0.5)
    m.box(-48, -11, 6.4, 47, -8.6, 7.2, "opt_iron")
    railing(m, -48, 47, -10.6, 7.2, "opt_yellow2")
    m.g = m.g[::-1].copy()                                          # its high end meets the tower, on the east
    m.soft = False
    return m


def cementsilo():
    """One of the old ones, round and dusted white down its lee."""
    m = Model(26, 26, 52)
    X, Y, Z = m._grid()
    drum(m, 0, 0, 0, 40, 10, "ter_conc2")
    for z in (3, 13, 23, 33):
        drum(m, 0, 0, z, z + 0.7, 10.3, "hdeck3")
    drum(m, 0, 0, 40, 45, 10.4, "rust2", 2.4)
    weather(m, "ter_conc", 573, 0.55, 6.0, on=("ter_conc2",))
    m.fill((np.hypot(X, Y) < 10.2) & (np.hypot(X, Y) > 9.2) & (X > 2) & (noise3(m.g.shape, 4.0, 574) > 0.62) & (Z < 38), "stencil")
    m.block(-4, -4, 44, 4, 4, 48, "opt_iron", 0.5)
    ladder(m, -5.6, -9.2, 0, 41, "opt_yellow2")
    m.box(-3, -10.8, 0, 3, -8, 8, "opt_iron2")
    m.dot(0, -10.6, 10, "lamp_amber", 1.2)
    return m


def clinkerheap(k):
    """Clinker cooling: grey-green nuts of it in a cone, a dozer's bite out of one side."""
    m = Model(44, 34, 18)
    X, Y, Z = m._grid()
    h = (15, 11)[k]
    r = np.hypot(X / 1.25, Y) + 1.6 * noise3(m.g.shape, 5.0, 575 + k)
    on = Z < h * (1 - r / 15.0)
    on = on & ~((X > 6) & (Y < -2) & (Z < 9) & (np.hypot(X - 16, Y + 6) < 9))
    patch(m, on, ("hdeck", "opt_iron2", "hdeck3"), 577 + k, 2.4)
    rnd = random.Random(578 + k)
    for _ in range(26):
        q, w = rnd.uniform(0, math.tau), rnd.uniform(12, 16)
        m.dot(math.cos(q) * w * 1.2, math.sin(q) * w * 0.9, 0.4, rnd.choice(("hdeck", "opt_iron2", "hdeck3")), rnd.uniform(0.8, 1.5))
    m.soft = False
    return m


def airtower(_s=0):
    """Coldlamp Outpost: the terminal, such as it is, with a glass room on top that is never dark."""
    m = Model(112, 48, 64)
    X, Y, Z = m._grid()
    m.block(-50, -10, 0, 50, 16, 15, "war_red2", 0.5)
    planks(m, -50, 50, -10, 3, 15, "st_wine", 3)
    m.box(-50.6, -10.6, 0, 50.6, 16.6, 3, "rock3")
    gable(m, -50, 50, -10, 16, 15, 11, ("st_slate", "st_ash"), 2.4)
    for x in (-50, 50):
        m.box(x - 1, -10.8, 3, x + 1, -9, 15, "ivory")
    lean(m, -48, -14, -20, -9, 11, 14, ("st_ash", "st_slate"))      # the waiting side
    for x in (-47, -36, -26, -15):
        m.bar((x, -19, 0), (x, -19, 11.6), 0.9, "ivory")
    m.box(-46, -13, 0, -34, -10.8, 3, "wood_warm")
    m.box(-29, -13, 0, -17, -10.8, 3, "wood_warm")
    door(m, -31.5, -10, 8, 10, "ivory2")
    for x in (-43, -20):
        pane(m, x, -10, 4, 9, 6)
    for x in (24, 33, 42):
        pane(m, x, -10, 4, 5.4, 6)
    m.block(-9, -13, 0, 13, 13, 40, "war_red2", 0.5)               # the tower
    planks(m, -9, 13, -13, 3, 40, "st_wine", 3)
    m.box(-9.6, -13.6, 0, 13.6, 13.6, 3, "rock3")
    for x in (-9, 13):
        m.box(x - 1, -13.8, 3, x + 1, -12, 40, "ivory")
    m.box(-9.6, -13.8, 22, 13.6, -12.8, 23.4, "ivory")
    door(m, 2, -13, 8, 10, "ivory2")
    for z in (14, 27):
        for x in (-3, 7):
            pane(m, x, -13, z, 5, 5)
    m.block(-14, -18, 39, 18, 18, 41, "wood_warm2", 0.5)            # gallery
    railing(m, -13, 17, -17.4, 41, "ivory2")
    railing(m, -13, 17, 17.4, 41, "ivory2")
    m.block(-8, -12, 41, 12, 12, 51, "window", 1)                   # the glass room
    m.block(-7, -11, 41, 11, 11, 51, "window_dim", 1)
    for x in np.linspace(-8, 12, 6):
        m.box(x - 0.5, -12.4, 41, x + 0.5, 12.4, 51, "ivory")
    m.box(-8.4, -12.4, 41, 12.4, 12.4, 43, "war_red2")
    m.block(-11, -15, 51, 15, 15, 53, "st_slate", 1)
    hip(m, -8, 12, -12, 12, 53, 4, ("st_slate", "st_ash"), 1)
    m.bar((2, 0, 56), (2, 0, 62), 0.6, "opt_iron")
    m.dot(2, 0, 62.4, "lamp_red", 1.4)
    m.bar((10, 6, 53), (10, 6, 61), 0.5, "opt_iron")
    m.bar((7, 6, 60), (13, 6, 60), 0.4, "opt_iron")
    snow(m, 14.4, 581, 0.42)
    m.fill(np.isin(m.g, [V.M["helix_white2"], V.M["white2"]]) & (Z > 40.5) & (Z < 43.5) & (np.abs(X - 2) < 10), "wood_warm2")
    drum(m, 47, -15, 0, 6.4, 3, "blue2")
    drum(m, 41, -16, 0, 6.4, 3, "opt_yellow2")
    drum(m, 44, -19, 0, 6.4, 3, "blue2")
    lamp(m, -52, -15, 14)
    lamp(m, 20, -16, 14)
    return m


def planehangar(k):
    """A half round shed, doors open. 0 has a plane in it, 1 an engine on a stand."""
    m = Model(80, 50, 38)
    X, Y, Z = m._grid()
    q = np.abs(X / 34.0) ** 2.2 + np.abs(Z / 30.0) ** 2.2
    m.fill((q < 1) & (np.abs(Y) < 21), ("st_belly2", "teal2")[k])
    m.fill((q < 1) & (np.abs(Y) < 21) & (np.mod(Y, 5) < 0.8), "st_ash")
    weather(m, ("st_haze", "st_beetle2")[k], 583 + k, 0.62)
    m.fill((np.abs(X / 32.0) ** 2.2 + np.abs(Z / 28.4) ** 2.2 < 1) & (Y < 19), 0)
    m.fill((np.abs(X) < 32) & (Y > -21) & (Y < 19) & (Z < 0.8), "hdeck2")
    m.fill((np.abs(X / 32.0) ** 2.2 + np.abs(Z / 28.4) ** 2.2 < 1) & (Y > 18) & (Y < 19.4) & (Z < 9), "window_dim")
    rim = (np.abs(X / 35.2) ** 2.2 + np.abs(Z / 31.2) ** 2.2 < 1) & (q > 0.9) & (np.abs(Y + 20.4) < 1.2)
    m.fill(rim, "ivory2")
    for s in (-1, 1):                                             # doors run back on their rail
        a, b = sorted((s * 24, s * 37))
        m.box(a, -23.4, 0, b, -21.8, 21, ("war_red2", "opt_yellow2")[k])
        for x in np.arange(a, b, 3.2):
            m.box(x, -23.8, 0, x + 0.6, -23.2, 21, "opt_iron2")
    m.box(-37, -23, 21, 37, -21.4, 22.6, "opt_iron")
    for x in (-15, 0, 15):
        m.dot(x, -14, 24.4, "lamp_amber", 1.6)
    if k == 0:
        _plane(m, 0, -4, 1, "opt_yellow2")
    else:
        m.block(-8, -8, 0.8, 8, -6, 7, "opt_iron", 0.5)
        rod(m, (-7, -8, 10), (7, -8, 10), 4.4, "steel2")
        rod(m, (7, -8, 10), (10, -8, 10), 1.6, "opt_iron2")
        for a in range(6):
            t = math.tau * a / 6
            m.bar((0, -8, 10), (0, -8 + math.cos(t) * 6.4, 10 + math.sin(t) * 6.4), 1.1, "copper")
        m.box(16, -8, 0.8, 27, -3, 7, "war_red2")
        for z in (2.4, 4.4):
            m.box(16.6, -8.4, z, 26.4, -7.8, z + 1.2, "steel")
        drum(m, -20, -9, 0.8, 7, 3, "blue2")
        drum(m, -26, -8, 0.8, 7, 3, "blue2")
    snow(m, 25, 585 + k, 0.34)
    return m


def _plane(m, cx, cy, z0, body):
    """A bush plane on skis, nose to the south."""
    X, Y, Z = m._grid()
    x, y, z = X - cx, Y - cy, Z - z0 - 7
    w = np.interp(y, (-15, -13, -6, 2, 16), (2.2, 3.4, 3.8, 3.4, 1.2))
    m.fill((np.abs(x) < w) & (np.abs(z) < w * 1.05) & (y > -15) & (y < 16), body)
    m.fill((np.abs(x) < 3.2) & (y > -8) & (y < -1) & (z > 1.5) & (z < 5.6), "glass")
    m.fill((np.abs(x) < 3.0) & (y > -6) & (y < 0) & (z > 5.2) & (z < 6.2), body)
    m.fill((np.abs(x) < 24) & (np.abs(y + 3) < 3.6) & (np.abs(z - 6.4) < 0.8), body)          # the wing, over the cabin
    m.fill((np.abs(np.abs(x) - 17) < 2.2) & (np.abs(y + 3) < 3.6) & (np.abs(z - 6.4) < 0.9), "ivory")
    m.fill((np.abs(x) < 8) & (np.abs(y - 14) < 2) & (np.abs(z - 1) < 0.6), body)
    m.fill((np.abs(x) < 0.7) & (np.abs(y - 14.5) < 2.4) & (z > 0) & (z < 7), "ivory")
    for s in (-1, 1):
        m.bar((cx + s * 3, cy - 4, z0 + 7), (cx + s * 13, cy - 4, z0 + 13), 0.5, "ivory2")
        m.bar((cx + s * 2, cy - 6, z0 + 4), (cx + s * 6, cy - 6, z0 + 1), 0.6, "opt_iron")
        m.box(cx + s * 6 - 1.2, cy - 14, z0, cx + s * 6 + 1.2, cy + 3, z0 + 1, "wood_warm")
        m.dot(cx + s * 6, cy - 14, z0 + 1, "wood_warm", 1.2)
    m.fill((np.hypot(x, z) < 2.6) & (y < -14) & (y > -16.4), "opt_iron2")
    m.dot(cx, cy - 16.6, z0 + 7, "ivory", 1.2)
    m.bar((cx - 6, cy - 16.4, z0 + 10), (cx + 6, cy - 16.4, z0 + 4), 0.6, "bark2")


def bushplane(k):
    """What the town flies: out on the snow, tied down."""
    m = Model(54, 40, 18)
    _plane(m, 0, 0, 0, ("war_red2", "blue2")[k])
    for s in (-1, 1):
        m.bar((s * 16, -3, 13), (s * 17, -3, 0), 0.3, "fabric_oat")
        m.block(s * 17 - 1.4, -4.4, 0, s * 17 + 1.4, -1.6, 2, "ter_conc2", 0.5)
    return m


def runlamp():
    """A flare pot and a red board: that is where the runway ends."""
    m = Model(12, 10, 12)
    m.block(-3, -2.4, 0, 3, 2.4, 1.6, "opt_iron2", 0.5)
    drum(m, 0, 0, 1.6, 5.4, 2.2, "opt_yellow2")
    drum(m, 0, 0, 5.4, 7.4, 1.7, "lamp_amber")
    drum(m, 0, 0, 7.4, 8.4, 2.4, "opt_iron")
    return m


def windsock(step=0):
    m = Model(40, 16, 40)
    lattice(m, -10, 0, 2.6, 1.0, 0, 28, "opt_iron", 4, 0.45)
    m.bar((-10, 0, 28), (-10, 0, 36), 0.6, "opt_iron")
    last = None
    for i in range(12):
        t = i / 11.0
        x = -8.6 + i * 2.2
        z = 34 - 4.5 * t * t + math.sin(i * 0.8 - step * math.tau / 4) * 1.0 * t
        r = 3.0 - 1.5 * t
        if last:
            m.bar(last, (x, 0, z), r, "ivory" if (i // 2) % 2 else "orange", r)
        last = (x, 0, z)
    m.dot(-10, 0, 37, "lamp_red", 1.0)
    return m


def peatmill(_s=0):
    """Scaffold Outpost: wet turf goes up the ramp, dry bricks come out of the front. The chimney never cools."""
    m = Model(112, 54, 66)
    X, Y, Z = m._grid()
    stilts(m, -52, 52, -16, 20, 6, 10)
    m.box(-55, -22, 5, 55, 21, 7, "wood_warm2")
    planks(m, -55, 55, -22.2, 5, 7, "bark2", 4)
    m.fill((np.abs(X) < 55) & (Y > -22) & (Y < 21) & (Z >= 6.5) & (Z < 7) & (np.mod(X, 4) < 0.6), "bark2")
    m.block(-22, -12, 7, 26, 18, 27, "gb_hide", 0.5)                 # press hall
    planks(m, -22, 26, -12, 7, 27, "bark2", 3)
    gable(m, -22, 26, -12, 18, 27, 12, ("rusty", "rust2", "rusty", "opt_iron"), 2.4)
    m.block(-12, 0, 37, 16, 6, 42, "gb_hide", 0.5)                   # a louvred ridge
    for x in range(-11, 16, 3):
        m.box(x, -0.6, 38, x + 1.6, 0.4, 41, "dark")
    gable(m, -12, 16, 0, 6, 42, 3, ("rusty", "rust2"), 1.6)
    m.box(-9, -13, 7, 13, -11.4, 19, "bark2")                       # open doors, the presses lit behind
    m.box(-8, -13.2, 7, 12, -8, 18, 0)
    m.box(-8, -8.4, 7, 12, -7.6, 18, "window_dim")
    for x in (-4, 2, 8):
        m.block(x - 2, -10.6, 7, x + 2, -8, 14, "opt_iron", 0.5)
        m.bar((x, -10, 14), (x, -10, 18), 0.8, "steel")
        m.box(x - 2, -13.4, 7, x + 2, -10.8, 8.6, "ter_soil")
    for x in (-16, 19.6):
        pane(m, x, -12, 11, 6, 6)
        pane(m, x, -12, 20, 6, 4)
    m.block(28, -9, 7, 46, 16, 19, "rust2", 0.5)                     # boiler house, brick, and its chimney
    courses(m, 28, 46, -9, 7, 19, "rock3", 2.2)
    lean(m, 27, 48, -11, 17, 19, 24, ("opt_iron", "gunmetal", "opt_iron"))
    m.box(33, -9.8, 8, 41, -8.6, 15, "opt_iron2")
    m.box(34.4, -10, 9, 39.6, -9, 12.4, "furnace")
    r = np.interp(Z, (19, 62), (5.2, 3.6))
    d = np.hypot(X - 37, Y - 9)
    on = (d < r) & (Z > 15) & (Z < 62)
    m.fill(on, "rust2")
    m.fill(on & (np.mod(Z, 2.0) < 0.5), "rock3")
    m.fill(on & (Z > 50) & (noise3(m.g.shape, 4.0, 591) > 0.4), "soot")
    for z in (32, 44, 56):
        m.fill((d < r + 0.7) & (np.abs(Z - z) < 0.8) & (d > r - 1), "opt_iron")
    m.fill((d < r - 1.2) & (Z > 57), "ember")
    m.fill((d < 4.2) & (d > 2.4) & (Z > 60) & (Z < 63), "rock3")
    for i in range(15):                                             # the ramp up into the loft
        x = -52 + i * 2.2
        m.box(x, 0, 7 + i * 1.5, x + 2.3, 9, 8.6 + i * 1.5, "bark")
        for y in (0, 9):
            m.box(x, y - 0.4, 8.6 + i * 1.5, x + 2.3, y + 0.4, 10.4 + i * 1.5, "bark2")
        if i % 4 == 1:
            for y in (1, 8):
                m.bar((x + 1, y, 7), (x + 1, y, 8 + i * 1.5), 0.8, "bark2")
        if i % 3 == 2:
            m.block(x - 1.6, 2, 8.4 + i * 1.5, x + 2, 7, 11.6 + i * 1.5, "ter_soil", 1)
    for k, x in enumerate((-46, -35)):                              # finished bricks, stacked for the lift
        for r0 in range(4):
            for c in range(3):
                m.box(x + c * 3 + r0 % 2 * 0.6, -18, 7 + r0 * 2.2, x + 2.6 + c * 3 + r0 % 2 * 0.6, -12, 9 + r0 * 2.2, "gb_hide2" if (r0 + c + k) % 3 else "ter_soil")
    for i in range(4):
        m.box(-18, -27 + i * 1.6, 0, -8, -23 + i * 1.6, 1.4 + i * 1.5, "bark")
    railing(m, -54, -20, -21.4, 7, "bark2")
    railing(m, 16, 54, -21.4, 7, "bark2")
    for x in (-20, 14, 52):
        lamp(m, x, -20, 20)
    return m


def peatstack(k):
    """Cut turf set up to dry: 0 little pyramids, 1 a long wall of it, 2 fresh and flat on a board."""
    m = Model(48, 22, 18)
    rnd = random.Random(601 + k)
    tones = ("ter_soil", "gb_hide2", "hb_hide", "gb_hide2")
    if k == 0:
        for cx in (-16, 0, 16):
            for lay, n in enumerate((4, 3, 2)):
                for i in range(n):
                    a = math.tau * i / n + lay * 0.8
                    r = 4.4 - lay * 1.3
                    m.bar((cx + math.cos(a) * r, math.sin(a) * r, lay * 3.4), (cx + math.cos(a) * r * 0.45, math.sin(a) * r * 0.45, lay * 3.4 + 4.6), 1.4, rnd.choice(tones))
    elif k == 1:
        for z in range(7):
            w = 20 - max(0, z - 3) * 1.6
            for i in range(int(w * 2 / 3.4)):
                x = -w + i * 3.4 + z % 2 * 1.4
                m.box(x, -5 + z * 0.4, z * 2, x + 3, 5 - z * 0.4, z * 2 + 1.7, rnd.choice(tones))
        m.box(-17, -4, 14, 17, 4, 15, "fabric_oat2")
        for x in (-12, 0, 12):
            m.dot(x, -1, 15.4, "rock4", 1.4)
    else:
        m.box(-21, -7, 0.6, 21, 7, 1.6, "bark")
        for i in range(10):
            for j in range(3):
                x, y = -19.4 + i * 4.1, -5.6 + j * 4.4
                m.box(x, y, 1.6, x + 3, y + 3.2, 3.6, rnd.choice(tones))
    m.soft = False
    return m


def peatcart():
    """A turf tub: slatted sides, heaped."""
    m = Model(36, 24, 18)
    for s in (-1, 1):
        for x in (-8, 8):
            rod(m, (x, s * 7 - 1, 3), (x, s * 7 + 1, 3), 3, "opt_iron2")
    m.box(-14, -8, 4, 14, 8, 5.4, "bark2")
    for z in (6, 8.6, 11.2):
        for y in (-8, 8):
            m.box(-14, y - 0.5, z, 14, y + 0.5, z + 1.7, "wood_warm2")
        for x in (-14, 14):
            m.box(x - 0.5, -8, z, x + 0.5, 8, z + 1.7, "wood_warm2")
    for x in (-13, 0, 13):
        for y in (-8.6, 8.6):
            m.box(x - 0.7, y - 0.4, 4, x + 0.7, y + 0.4, 13.4, "bark2")
    rnd = random.Random(607)
    for i in range(34):
        x, y = rnd.uniform(-12, 10), rnd.uniform(-6.4, 4)
        z = 9 + 4 * (1 - (x / 14) ** 2)
        m.box(x, y, z - 3, x + 3, y + 2.4, z, rnd.choice(("ter_soil", "gb_hide2", "hb_hide")))
    m.soft = False
    return m


def dyehouse(_s=0):
    """Hollowsong Rest: the boiling house. Six coppers along the front, the roof open where the steam goes."""
    m = Model(116, 60, 56)
    X, Y, Z = m._grid()
    m.block(-52, -20, 0, 52, 22, 3, "gb_hide", 1)
    m.fill((np.abs(X) < 51) & (np.abs(Y - 1) < 20) & (Z > 2.4) & (Z < 3), "st_tooth")
    m.block(-48, 12, 3, 48, 19, 24, "st_tooth", 1)                    # back wall and two end rooms
    for s in (-1, 1):
        a, b = sorted((s * 30, s * 48))
        m.block(a, -11, 3, b, 19, 24, "st_tooth", 1)
        weather(m, "ivory2", 611 + s, 0.62, on=("st_tooth",))
        m.box(a - 0.5, -11.6, 3, b + 0.5, 19.5, 6, "gb_hide")
        door(m, s * 39, -11, 8, 13, "teal2")
        m.box(s * 39 - 5.4, -12.6, 0, s * 39 + 5.4, -10.8, 3, "gb_hide")
        pane(m, s * 39, -11, 17, 9, 4)
    cols = ("liq_violet", "red2", "liq_lit", "ochre", "oru_orchid", "teal2")
    for i, c in enumerate(cols):                                    # the coppers, a fire under each
        x = -25 + i * 10
        m.block(x - 4.6, -12, 3, x + 4.6, -2, 8, "rock3", 1)
        m.box(x - 2, -12.6, 3.4, x + 2, -11, 6.4, "furnace")
        drum(m, x, -7, 8, 13, 4.6, "copper")
        drum(m, x, -7, 12.4, 13.4, 5.0, "brass")
        drum(m, x, -7, 11, 13.5, 4.0, c)
    for x in range(-30, 31, 10):
        m.bar((x, -14, 3), (x, -14, 24), 1.2, "bark2")
        m.bar((x, -14, 19), (x - 4, -14, 24), 0.7, "bark2")
        m.bar((x, -14, 19), (x + 4, -14, 24), 0.7, "bark2")
    for i, c in enumerate(("oru_plum", "ochre", "red2", "teal2", "oru_orchid", "blue2", "ochre")):  # lengths hung up at the back
        x = -26 + i * 8.4
        m.box(x, 9.4, 8, x + 5.6, 10.4, 23, c)
        m.box(x, 9.2, 11 + i % 3 * 3, x + 5.6, 10, 12 + i % 3 * 3, "ivory2")
    shingles(m, -48, 48, 2.5, 18.5, 24, 16, 5.0, ("oru_plum3", "umbra_black", "st_wine"), 4.0)
    for x in (-20, 0, 20):                                         # vents
        m.block(x - 5, -1, 37, x + 5, 6, 44, "bark2", 0.5)
        for z in (38.6, 41):
            m.box(x - 4.4, -1.6, z, x + 4.4, -0.6, z + 1.4, "ember")
        shingles(m, x - 5, x + 5, 2.5, 6, 44, 5, x, ("st_wine", "red_dark", "oru_plum3"), 1.6)
    for x in (-50, 50):
        m.bar((x, -17, 3), (x, -17, 15), 0.8, "bark2")
        m.dot(x, -17, 16, "lamp_amber", 1.7)
    return m


DYES = ("liq_violet", "red2", "liq_lit", "ochre", "oru_orchid", "st_acid")


def dyevat(k):
    """A stone tub to soak in, its rim stained by forty years of one colour."""
    m = Model(40, 34, 12)
    X, Y, Z = m._grid()
    d = np.hypot(X / 1.12, Y)
    on = (d < 15.6 + 0.5 * noise3(m.g.shape, 3.0, 620)) & (Z < 8.4)
    patch(m, on, ("rock4", "rock1", "st_tooth"), 621 + k, 4.0)
    a = np.arctan2(Y, X)
    m.fill(on & (np.mod(a * 13 / math.pi + np.floor(Z / 2.8) * 0.5, 1) < 0.08) & (d > 14), "rock3")
    m.fill(on & (np.mod(Z, 2.8) < 0.5) & (d > 14.4), "rock3")
    m.fill((d < 13) & (Z > 2), 0)
    m.fill((d < 13) & (Z < 6), DYES[k])
    m.fill((d >= 12.6) & (d < 14.6) & (Z > 7) & (Z < 9) & (noise3(m.g.shape, 3.0, 622 + k) > 0.45), {"liq_violet": "oru_plum", "liq_lit": "blue2"}.get(DYES[k], DYES[k]))
    if k % 2:                                                      # a paddle left across it
        m.bar((-15, -5, 9.4), (12, 8, 9.4), 0.7, "wood_warm")
        m.box(-3, -2, 8.8, 4, 2, 9.4, "wood_warm")
    m.soft = False
    return m


def clothline(k):
    """New cloth on tall frames, long enough to touch the ground."""
    m = Model(56, 16, 36)
    X, Y, Z = m._grid()
    for x in (-25, 0, 25):
        m.bar((x, -4, 0), (x, 0, 32), 1.0, "bark2")
        m.bar((x, 4, 0), (x, 0, 32), 1.0, "bark2")
    m.bar((-27, 0, 31), (27, 0, 31), 0.9, "bark")
    sets = (("oru_plum", "ochre", "teal2", "red2", "oru_orchid"), ("red2", "blue2", "fabric_oat", "oru_plum", "ochre"), ("teal2", "oru_orchid", "oru_indigo", "ochre", "red2"))[k]
    for i, c in enumerate(sets):
        x0 = -23.4 + i * 9.6
        low = 3 + (i * 7 + k * 3) % 5
        wave = 1.0 * np.sin(X * 0.9 + i) * np.clip((31 - Z) / 26, 0, 1) + 2.0 * np.clip((31 - Z) / 26, 0, 1) ** 2
        on = (X > x0) & (X < x0 + 7.6) & (Z > low) & (Z < 32) & (np.abs(Y + wave) < 0.8)
        m.fill(on, c)
        m.fill(on & (np.abs(Z - low - 2.4) < 0.7), "ivory2")
        m.fill(on & (np.sin(X * 0.9 + i) > 0.86), {"oru_plum": "oru_plum2", "ochre": "ochre2", "teal2": "st_teal", "red2": "st_wine", "oru_orchid": "oru_plum", "blue2": "corv_navy", "fabric_oat": "fabric_oat2", "oru_indigo": "oru_indigo2"}[c])
    m.soft = False
    return m


def growtunnel(k):
    """A growing tunnel: glass between hoops, lamps on, and three beds that never see a night."""
    m = Model(118, 34, 22)
    X, Y, Z = m._grid()
    q = np.hypot(Y / 14.0, Z / 17.0)
    skin = (q < 1) & (np.abs(X) < 54)
    m.fill(skin & (Z < 1.6), "ter_soil")
    m.fill(skin & (q > 0.92), "steel2")
    a = np.arctan2(Z / 17.0, Y / 14.0)
    bay = (np.mod(X + 54, 9) > 1.0) & (np.abs(np.mod(a / (math.pi / 6), 1) - 0.5) < 0.44)
    m.fill(skin & bay & (Z > 1.6), 0)                               # no glass at all: you look straight in
    rnd = random.Random(631 + k)
    for r, y in enumerate((-8, 0, 8)):
        m.box(-52, y - 2.6, 1, 52, y + 2.6, 4, "hdeck3")
        m.box(-51.6, y - 2.2, 3.4, 51.6, y + 2.2, 4.4, "ter_soil")
        kind = (r + k) % 3
        for i in range(34):
            x = -50 + i * 3.0
            if kind == 0:
                m.dot(x, y + rnd.uniform(-0.6, 0.6), 5.4, rnd.choice(("leaf3", "hb_tip")), 1.6)
            elif kind == 1:
                m.bar((x, y, 4), (x, y, 10 + rnd.uniform(0, 1.6)), 0.8, "leaf2", 1.4)
                if i % 2:
                    m.dot(x, y - 1.6, 7 + rnd.uniform(0, 2), "war_red", 0.9)
            else:
                m.dot(x, y, 5.6, "hb_turf", 1.5)
                if i % 3 == 0:
                    m.dot(x + 1, y - 1, 6.8, "opt_yellow", 0.8)
    for y in (-4, 4):
        m.box(-50, y - 0.5, 14.4, 50, y + 0.5, 15.2, "opt_iron")
        for x in range(-46, 50, 9):
            m.box(x - 2.4, y - 0.5, 13.6, x + 2.4, y + 0.5, 14.5, "neon_pink" if k else "lamp_white")
    for s in (-1, 1):                                             # an end wall, with a lock at the near one
        m.fill((q < 1.04) & (np.abs(X - s * 54) < 1.4), "vapour2")
        m.fill((q < 1.06) & (q > 0.9) & (np.abs(X - s * 54) < 1.8), "atlas_green")
    m.block(50, -15.6, 0, 58, -5, 12, "hdeck3", 1)
    m.box(51.4, -16, 0, 56.6, -15, 9, "opt_yellow2")
    m.dot(54, -16, 10.4, "lamp_amber", 1.0)
    m.fill((np.abs(X) < 54) & (np.abs(np.abs(Y) - 14) < 1.0) & (Z < 2.4), "atlas_green")
    m.soft = False
    return m


def airplant(_s=0):
    """Null Outpost: what the tunnels breathe and drink. Four spheres, a pump hall and more pipe than you'd think."""
    m = Model(120, 50, 58)
    X, Y, Z = m._grid()
    m.block(-56, -20, 0, 56, 20, 2, "hdeck", 1)
    m.box(-55, -20.4, 1, 55, -19.6, 2.4, "opt_yellow2")
    for i, (x, y, r) in enumerate(((-44, 4, 11), (-20, 6, 11), (43, 5, 12))):
        c = (x, y, r + 8)
        m.ellipsoid(c, (r, r, r), "vapour2")
        d = np.sqrt((X - x) ** 2 + (Y - y) ** 2 + (Z - c[2]) ** 2)
        m.fill((d < r + 0.5) & (d > r - 1.2) & (np.abs(Z - c[2]) < 1.2), ("atlas_green", "blue2", "atlas_green")[i])
        m.fill((d < r) & (np.abs(np.mod(np.arctan2(Y - y, X - x) * 5 / math.pi, 1) - 0.5) < 0.03), "steel2")
        for a in range(6):
            t = math.tau * (a + 0.5) / 6
            m.bar((x + math.cos(t) * r * 0.86, y + math.sin(t) * r * 0.86, 0), (x + math.cos(t) * r * 0.86, y + math.sin(t) * r * 0.86, c[2] - 2), 1.0, "opt_iron")
        m.block(x - 3, y - 3, c[2] + r - 1, x + 3, y + 3, c[2] + r + 1.4, "opt_iron", 0.5)
        ladder(m, x, y - r - 0.8, 2, c[2])
    m.block(-6, -10, 2, 28, 16, 22, "hdeck3", 0.5)                   # the pump hall
    ribs(m, -6, 28, -10, 9, 22, "radiator", 2.4)
    m.box(-6.5, -10.6, 2, 28.5, 16.5, 5, "atlas_green2")
    on = vault(m, -7, 29, 3, 14, 22, 9, "vapour2")
    m.fill(on & (np.mod(X + 7, 9) < 1.0), "steel2")
    m.box(4, -11.4, 2, 18, -9.4, 16, "opt_iron2")
    m.box(5, -11.6, 2, 17, -9.8, 15, "window_dim")
    for x in (8, 14):                                              # two pumps, seen through the door
        rod(m, (x, -14, 6), (x, -10, 6), 3.2, "blue2")
        rod(m, (x, -14.6, 6), (x, -14, 6), 1.4, "opt_iron")
    for x in (-1, 23):
        pane(m, x, -10, 8, 5, 5)
    for x in (2, 20):
        drum(m, x, 6, 28, 36, 3.6, "steel2")
        drum(m, x, 6, 35, 36.4, 4.2, "opt_iron")
    rod(m, (-52, -14, 8), (52, -14, 8), 1.8, "copper")               # mains along the front
    rod(m, (-52, -14, 13), (52, -14, 13), 1.4, "atlas_green")
    m.box(4, -16.4, 5, 18, -11.8, 15, 0)
    m.box(4, -11.8, 2, 18, -11.2, 3, "opt_yellow2")
    for x in (2, 20):
        for z in (8, 13):
            rod(m, (x - 1, -14, z), (x + 1, -14, z), 2.8, "opt_iron")
    for x in range(-50, 53, 13):
        if not 2 < x < 20:
            m.bar((x, -14, 2), (x, -14, 14), 1.0, "opt_iron2")
    for x in (-44, -20, 43):
        rod(m, (x + 5, -14, 8), (x + 5, 0, 8), 1.5, "copper")
        m.dot(x + 5, -15.6, 10.6, "war_red", 1.8)
    for x in (-32, 31):
        lamp(m, x, -17.6, 17)
    m.bar((36, 14, 0), (36, 14, 50), 0.8, "opt_iron")
    m.dot(36, 14, 50.6, "lamp_red", 1.3)
    return m


def packhouse(_s=0):
    """Payday Depot: where the dates are weighed, sorted and boxed, in the shade of its own arches."""
    m = Model(120, 54, 50)
    X, Y, Z = m._grid()
    m.block(-54, -18, 0, 54, 20, 2.4, "fabric_oat2", 1)
    m.block(-52, -4, 2, 52, 19, 25, "ivory", 1)
    m.block(-52, -16, 2, 52, 0, 19, "ivory", 1)
    arch = np.zeros(m.g.shape, bool)
    for i in range(8):                                             # the arcade
        x = -45.5 + i * 13
        a = (np.hypot(X - x, np.maximum(Z - 10.4, 0)) < 5.0) & (Z > 2.4) & (Z < 16)
        arch |= a & (Y < -5)
        m.fill((np.hypot(X - x, np.maximum(Z - 10.4, 0)) < 6.0) & (Y < -15.4) & (Y > -16.8) & (Z > 2.4), "blue2")
    m.fill(arch, 0)
    m.fill((np.abs(X) < 50) & (Y > -13) & (Y < -5) & (Z > 2.4) & (Z < 17), 0)
    m.fill((np.abs(X) < 50) & (Y > -16.4) & (Y < -4) & (Z > 1.4) & (Z < 2.5), "rust")
    m.fill((np.abs(X) < 50) & (Y > -16.4) & (Y < -4) & (Z > 1.4) & (Z < 2.5) & ((np.mod(X, 3) < 0.5) | (np.mod(Y, 3) < 0.5)), "rust2")
    m.fill((np.abs(X) < 50) & (np.abs(Y + 4.6) < 0.8) & (Z > 2.4) & (Z < 17), "fabric_oat")
    m.fill((np.abs(X) < 50) & (Y > -13) & (Y < -5) & (Z > 16) & (Z < 17), "bark2")
    for i in range(8):
        x = -45.5 + i * 13
        m.dot(x, -8, 14.6, "lamp_amber", 1.4)
        if i in (1, 4, 6):                                         # doors to the store
            m.box(x - 3.6, -5.6, 2.4, x + 3.6, -4.4, 13, "blue2")
        else:                                                    # sorting tables
            m.box(x - 4.4, -14.4, 5, x + 4.4, -10.4, 6, "wood_warm")
            for q in (-3.8, 3.8):
                m.box(x + q - 0.4, -14, 2.4, x + q + 0.4, -10.8, 5, "bark2")
            m.block(x - 3.6, -13.8, 6, x + 3.6, -11, 7, ("gb_hide", "rust2")[i % 2], 1)
    m.block(-53, -17, 19, 53, -3, 20.6, "ivory2", 0.5)
    m.block(-51, -15.4, 19.6, 51, -4.4, 21, "fabric_oat2", 0.5)
    m.block(-53, -5, 25, 53, 20, 26.6, "ivory2", 0.5)
    m.block(-51, -3, 25.6, 51, 18, 27, "fabric_oat2", 0.5)
    weather(m, "ivory2", 641, 0.62, 7.0, on=("ivory",))
    for x in range(-48, 50, 8):
        m.bar((x, -6.4, 23.4), (x, -3, 23.4), 0.8, "bark2")
    for i in range(6):                                             # trays out in the sun on the lower roof
        x = -44 + i * 17.6
        m.box(x - 6, -13, 21, x + 6, -7, 21.8, "wood_warm2")
        m.box(x - 5.4, -12.4, 21.6, x + 5.4, -7.6, 22.4, ("gb_hide", "rust2", "rusty")[i % 3])
    m.block(16, 0, 26, 34, 17, 40, "ivory", 1)                       # the overseer's room and its little dome
    m.block(15, -1, 39, 35, 18, 41, "blue2", 0.5)
    m.ellipsoid((25, 8.5, 41), (7.6, 7.6, 6.4), "blue2")
    m.bar((25, 8.5, 47), (25, 8.5, 49.4), 0.6, "corv_gold")
    for x in (20.6, 29.4):
        pane(m, x, 0, 30, 5, 6)
    for k, x in enumerate((-49, -37, 3, 41)):                         # boxed
        for r0 in range(2 + k % 2):
            m.block(x - 3.4, -22, r0 * 5, x + 3.4, -17, r0 * 5 + 4.6, "wood_warm", 0.5)
            m.box(x - 3.6, -22.4, r0 * 5 + 1.6, x + 3.6, -16.8, r0 * 5 + 2.6, "blue2")
    return m


def datepalm(k):
    """A bearing palm: a ringed trunk, a full crown, and the fruit hanging under it. 1 has a picker's ladder."""
    m = Model(44, 44, 46)
    rnd = random.Random(651 + k)
    h = (27, 24)[k]
    for z in range(0, h, 2):
        r = 2.0 - 0.7 * z / h
        drum(m, 0.3 * math.sin(z * 0.2), 0, z, z + 1.5, r + 0.4, "bark", r + 0.7)
        drum(m, 0.3 * math.sin(z * 0.2), 0, z + 1.4, z + 2, r, "bark2")
    for i in range(15):
        a = math.tau * i / 15 + rnd.uniform(-0.15, 0.15)
        long = rnd.uniform(15, 19)
        rise = (8, 4, 1)[i % 3]
        last = (0.0, 0.0, float(h))
        for j in range(1, 10):
            t = j / 9.0
            p = (math.cos(a) * long * t, math.sin(a) * long * t, h + rise * math.sin(t * 2.2) * 1.4 - 9 * t * t * (1.2 if i % 3 == 2 else 0.8))
            m.bar(last, p, 0.7, "leaf2")
            w = 3.4 * math.sin(min(1, t * 1.3) * math.pi * 0.8) + 0.8
            for s in (-1, 1):
                m.bar(p, (p[0] - math.sin(a) * w * s + math.cos(a) * 1.4, p[1] + math.cos(a) * w * s + math.sin(a) * 1.4, p[2] - 1.4), 0.5, ("leaf1", "leaf3", "leaf2")[(i + j) % 3])
            last = p
    for i in range(6):
        a = math.tau * i / 6 + 0.3
        p = (math.cos(a) * 4.4, math.sin(a) * 4.4, h - 3)
        m.bar((0, 0, h - 0.5), p, 0.5, "ochre")
        for j in range(7):
            m.dot(p[0] + rnd.uniform(-1.4, 1.4), p[1] + rnd.uniform(-1.4, 1.4), p[2] - rnd.uniform(0, 4), ("rust2", "gb_hide", "fabric_rust")[j % 3], 1.0)
    if k:
        for s in (-1.2, 1.2):
            m.bar((s, -8, 0), (s, -2.4, h - 3), 0.45, "wood_warm")
        for j in range(1, 9):
            t = j / 9.0
            m.bar((-1.2, -8 + 5.6 * t, (h - 3) * t), (1.2, -8 + 5.6 * t, (h - 3) * t), 0.4, "wood_warm")
        drum(m, 5, -8, 0, 4, 2.4, "fabric_oat2", 3.0)
        m.dot(5, -8, 4, "rust2", 2.2)
    m.soft = False
    return m


def datemat(k):
    """Mats of fruit laid out to cure."""
    m = Model(44, 26, 6)
    rnd = random.Random(661 + k)
    for i in range(2):
        x = -11 + i * 22
        m.box(x - 9.6, -10, 0, x + 9.6, 10, 0.9, "fabric_oat")
        m.box(x - 9.6, -10, 0.6, x + 9.6, -9, 1.2, "blue2")
        m.box(x - 9.6, 9, 0.6, x + 9.6, 10, 1.2, "blue2")
        for _ in range(110):
            m.dot(x + rnd.uniform(-8, 8), rnd.uniform(-7.6, 7.6), 1.3, (("rust2", "gb_hide", "fabric_rust"), ("ochre", "rust", "ochre2"))[(i + k) % 2][rnd.randrange(3)], 0.9)
    m.soft = False
    return m


def sluice():
    """A gate in the channel: turn the wheel, and it is your row's hour."""
    m = Model(34, 14, 20)
    for x in (-11, 11):
        m.block(x - 3, -4, 0, x + 3, 4, 8, "ivory", 0.5)
        m.box(x - 0.9, -1, 8, x + 0.9, 1, 17, "bark2")
    m.box(-12.6, -1.4, 16, 12.6, 1.4, 17.8, "bark2")
    m.box(-8.4, -0.8, 1, 8.4, 0.8, 8, "wood_warm2")
    for z in (3, 5.4):
        m.box(-8.4, -1.2, z, 8.4, -0.4, z + 0.8, "opt_iron")
    m.bar((0, 0, 8), (0, 0, 16), 0.7, "steel")
    ring(m, (0.0, 14.0), 2.4, 3.6, -3, -2, "blue2")
    m.bar((-3, -2.5, 14), (3, -2.5, 14), 0.4, "blue2")
    m.bar((0, -2.5, 11), (0, -2.5, 17), 0.4, "blue2")
    return m


def runmark(kind=0):
    """Paint on the runway: 0 a dash of the middle line, 1 the bars at its end."""
    m = Model(44, 44, 4)
    if kind == 0:
        m.box(-16, -1.8, 0, 16, 1.8, 0.8, "white")
    else:
        for y in range(-18, 19, 6):
            m.box(-12, y - 1.4, 0, 12, y + 1.4, 0.8, "white")
    weather(m, "steel", 921 + kind, 0.6, 3.0)
    return m


def stair(kind=0):
    """A flight up one terrace, five tiles wide (kit.gd stair()): 0 dressed stone, 1 timber, 2 the bone and
    black shell of the Vharr. Six treads between two walls, a lamp at the top of each."""
    m = Model(100, 30, 44)
    wide, rise, deep = 40.0, 3.0, 16.0 / 6
    tread, riser, nose, wall, cap, light = (("ter_conc", "ter_conc2", "ivory", "ter_conc2", "ter_conc", "window"), ("wood_warm", "bark2", "wood_warm2", "bark2", "wood_warm2", "window"),
                                            ("ivory2", "umbra_black2", "ivory", "umbra_black2", "ivory", "ember"))[kind]
    for i in range(6):
        y = -8.0 + deep * i
        m.box(-wide, y, 0, wide, 9, rise * (i + 1) + 0.4, riser)
        m.box(-wide, y - 0.5, rise * (i + 1) - 0.4, wide, y + deep, rise * (i + 1) + 0.5, tread)
        m.box(-wide, y - 0.5, rise * (i + 1) - 0.4, wide, y + 0.3, rise * (i + 1) + 0.5, nose)
    weather(m, "wood_warm2" if kind == 1 else "ter_conc2" if kind == 0 else "ochre2", 911 + kind, 0.66, 5.0, on=(tread,))
    for s in (-1, 1):
        x0, x1 = sorted((s * wide, s * (wide + 3.4)))
        for i in range(12):
            y = -8.6 + 1.5 * i
            m.box(x0, y, 0, x1, y + 1.5, 4.4 + 1.5 * i, wall)
            m.box(x0 - 0.3, y, 4.4 + 1.5 * i, x1 + 0.3, y + 1.5, 5.4 + 1.5 * i, cap)
        c = s * (wide + 1.7)
        for y, z in ((-9.6, 8.0), (10.0, 26.0)):
            m.box(c - 2.2, y - 2, 0, c + 2.2, y + 2, z, wall)
            m.box(c - 2.7, y - 2.5, z, c + 2.7, y + 2.5, z + 1.2, cap)
        m.box(c - 1.3, 8.7, 27.2, c + 1.3, 11.3, 30.2, light)
        m.box(c - 1.8, 8.2, 30.2, c + 1.8, 11.8, 31, "opt_iron")
    return m


def woolshed(_s=0):
    """Camp Tongs: the shearing shed. Up the ramps with a coat, out through the front without one."""
    m = Model(124, 56, 54)
    X, Y, Z = m._grid()
    stilts(m, -50, 50, -12, 22, 6, 9)
    m.box(-52, -17, 5, 52, 23, 7, "wood_warm2")
    planks(m, -52, 52, -17.2, 5, 7, "bark2", 4)
    m.block(-50, -11, 7, 50, 22, 19, "fabric_oat2", 0.5)
    for z in range(9, 19, 2):
        m.box(-50.2, -11.3, z, 50.2, -10.8, z + 0.4, "wood_warm2")
    weather(m, "wood_warm2", 671, 0.68, 8.0, on=("fabric_oat2",))
    gable(m, -50, 50, -11, 22, 19, 13, ("rusty", "rust2", "rusty", "rust2", "opt_iron"), 3)
    roof = np.isin(m.g, [V.M["rusty"], V.M["rust2"], V.M["opt_iron"]])
    m.fill(roof & (np.mod(X, 2.6) < 0.6), "rust_streak")
    m.block(-34, 2, 30, 34, 9, 36, "fabric_oat2", 0.5)                # light from above: you want to see what you cut
    for x in range(-31, 33, 7):
        pane(m, x, 2, 31, 4.6, 3.6)
    gable(m, -34, 34, 2, 9, 36, 4, ("rust2", "rusty"), 1.8)
    for i in range(6):                                             # a hatch for each shearer, and the slide out of it
        x = -40 + i * 11
        m.box(x - 3, -12, 7, x + 3, -10.6, 14, "bark2")
        m.box(x - 2.2, -12.2, 7, x + 2.2, -10.8, 13, "window_dim")
        for j in range(5):
            m.box(x - 2.4, -17 - j * 1.6, 5.4 - j * 1.1, x + 2.4, -15.4 - j * 1.6, 6.6 - j * 1.1, "wood_warm")
        for s in (-3, 3):
            m.bar((x + s, -16, 9), (x + s, -24, 3), 0.5, "bark2")
    m.box(28, -12, 7, 46, -10.4, 18, "bark2")                       # the big doors, and bales inside
    m.box(29, -12.4, 7, 45, -9, 17, 0)
    m.box(29, -9.2, 7, 45, -8.4, 17, "window_dim")
    for i, (x, z) in enumerate(((32, 7), (37.4, 7), (42, 7), (34.6, 11.6))):
        m.block(x - 2.3, -11, z, x + 2.3, -9, z + 4.4, "fabric_oat", 0.7)
        m.box(x - 2.5, -11.2, z + 1.8, x + 2.5, -10.4, z + 2.4, "rust2")
    lattice(m, 57, 6, 3.6, 2.6, 0, 26, "bark2", 3, 0.8)               # its tank
    drum(m, 57, 6, 26, 28, 5, "bark2")
    for z in (28,):
        drum(m, 57, 6, z, z + 9, 4.8, "rusty")
        drum(m, 57, 6, z + 4, z + 4.8, 5.2, "opt_iron")
    drum(m, 57, 6, 37, 41, 5.2, "opt_iron", 0.8)
    m.block(-58, -4, 0, -51, 16, 5, "bark", 0.5)
    for i in range(4):
        m.box(-60 + i * 2.2, -4, 0, -57.6 + i * 2.2, 16, 1.6 + i * 1.5, "bark")
    for x in (-48, 24, 49):
        lamp(m, x, -19, 18)
    return m


def fence(k):
    """Post and rail, a panel of it. 1 is the gate."""
    m = Model(STEP + 1, 8, 16)
    for x in ((-15.4, 0) if k == 0 else (-15.4, 15.4)):
        m.box(x - 1, -1, 0, x + 1, 1, 12, "bark2")
    for i, z in enumerate((3, 6.4, 9.8)):
        m.box(-16.5, -1.6, z, 16.5, -0.6, z + 1.6, ("wood_warm2", "bark", "wood_warm2")[i])
    if k == 1:
        for z in (3, 6.4, 9.8):
            m.box(-13.4, -1.8, z, 13.4, -0.4, z + 1.5, "ivory2")
        m.bar((-13, -1.6, 3.6), (13, -1.6, 10.8), 0.8, "ivory2")
        m.box(-13.8, -1.8, 2.6, -12.4, -0.4, 11.8, "ivory2")
        m.box(12.4, -1.8, 2.6, 13.8, -0.4, 11.8, "ivory2")
    m.soft = False
    return m


def woolbale(k):
    """The year's money. 0 stacked, 1 on a flat cart."""
    m = Model(42, 24, 24)
    at = ((-12, 0, 0), (0, 1, 0), (12, 0, 0), (-6, 1, 7), (6, 0, 7)) if k == 0 else ((-10, 0, 7), (1, 0, 7), (-4, 0, 14))
    if k:
        m.box(-18, -8, 5, 18, 8, 7, "wood_warm2")
        m.bar((18, 0, 5), (20.6, 0, 2), 0.9, "opt_iron")
        for x in (-10, 10):
            for s in (-1, 1):
                rod(m, (x, s * 8.4 - 0.9, 4), (x, s * 8.4 + 0.9, 4), 4, "bark2")
                rod(m, (x, s * 8.4 - 1.1, 4), (x, s * 8.4 + 1.1, 4), 1.4, "opt_iron")
    for i, (x, y, z) in enumerate(at):
        m.block(x - 5.4, y - 6, z, x + 5.4, y + 6, z + 6.8, ("fabric_oat", "fabric_oat2")[i % 2], 1.6)
        for q in (-2.6, 2.6):
            m.box(x + q - 0.4, y - 6.3, z, x + q + 0.4, y + 6.3, z + 7, "rust2")
        m.box(x - 1.2, y - 6.3, z + 2.2, x + 1.2, y - 5.6, z + 4.6, "corv_navy")
    return m


def trough():
    m = Model(40, 16, 10)
    m.block(-17, -4.4, 1, 17, 4.4, 6.4, "opt_iron", 1)
    m.block(-16, -3.4, 3, 16, 3.4, 7, 0, 1)
    m.block(-16, -3.4, 2, 16, 3.4, 5.4, "liq_water", 1)
    for x in (-12, 12):
        m.box(x - 1, -5, 0, x + 1, 5, 2, "bark2")
    m.bar((14, 5.4, 0), (14, 5.4, 9), 0.7, "rusty")
    m.bar((14, 5.4, 9), (14, 1, 8.4), 0.7, "rusty")
    return m


TOWNS = {f.__name__: f for f in (clinker, coldlamp, scaffold, hollowsong, null, payday, tongs)}
MARKS = {n: (f, 1) for n, f in dict(airtower=airtower, peatmill=peatmill, dyehouse=dyehouse, airplant=airplant, packhouse=packhouse, woolshed=woolshed).items()}
MARKS["cementworks"] = (cementworks, 2)
ONE = lambda f: (lambda _i: f(), 1)  # noqa: E731
PIECES = {"rotary": (rotary, 4), "cementsilo": ONE(cementsilo), "clinkerheap": (clinkerheap, 2), "planehangar": (planehangar, 2), "bushplane": (bushplane, 2), "runlamp": ONE(runlamp),
          "windsock": (windsock, 4), "peatstack": (peatstack, 3), "peatcart": ONE(peatcart), "dyevat": (dyevat, 6), "clothline": (clothline, 3), "growtunnel": (growtunnel, 2),
          "datepalm": (datepalm, 2), "datemat": (datemat, 2), "sluice": ONE(sluice), "fence": (fence, 2), "woolbale": (woolbale, 2), "trough": ONE(trough), "stair": (stair, 3), "runmark": (runmark, 2)}

# Cut in two at this height, as in outpost_fourth.py; `top` in towns/works.gd has the same number.
CUT = {"airtower": 34, "peatmill": 32, "dyehouse": 30, "airplant": 30, "packhouse": 27, "woolshed": 28}


def main(towns=None, marks=None, pieces=None, cut=None):
    towns, marks, pieces, cut = towns or TOWNS, marks or MARKS, pieces or PIECES, cut or CUT
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = []
    for n, fn in towns.items():
        todo += [(n, "vx_oh_%s_%d" % (n, v), fn, v) for v in range(2)]
    for pre, table in (("vx_om_", marks), ("vx_ob_", pieces)):
        for n, (fn, frames) in table.items():
            todo += [(n, pre + n + ("_%d" % i if frames > 1 else ""), fn, i) for i in range(frames)]
    for n, name, fn, i in todo:
        if want and n not in want and name not in want:
            continue
        m = fn(i)
        if n in cut:
            m, top = halves(m, cut[n])
            top.export(name.replace(n, n + "_top"), blend=False, preview=False)
        m.export(name, blend=False, preview=False)
        print("built", name, flush=True)


if __name__ == "__main__":
    main()
