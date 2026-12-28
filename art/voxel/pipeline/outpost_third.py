"""The third nine planet outposts: two houses each (`vx_oh_<town>_0`, `_1`), their
landmarks (`vx_om_*`), and the pieces laid out over their ground (`vx_ob_*`:
mirrors, rows of grain, the gas pipe).

    python3 outpost_third.py [name ...]     then import in Godot

Same rules as outpost_second.py: plain houses of 64 x 34 voxels with their south
face at about y = -12, landmarks drawn about 65 to 110 wide and stood up larger,
`_0`, `_1`, ... one step apart. The plans are in godot/src/planets/towns/.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3
from outpost_homes import gable, planks, snow
from outpost_marks import lattice, ring
from outpost_second import courses, drum, flue, lamp, ribs, rod
from settlement import dome, door, footing, pane, patch, shell

Model = V.Model


# ----------------------------------------------------------------- helpers


def vault(m, x0, x1, cy, ry, z0, rz, mat):
    """A half round roof along x; returns where it is, to paint on."""
    X, Y, Z = m._grid()
    q = ((Y - cy) / ry) ** 2 + ((Z - z0) / rz) ** 2
    on = (q <= 1) & (X >= x0) & (X <= x1) & (Z >= z0)
    m.fill(on, mat)
    return on


def hip(m, x0, x1, y0, y1, z, rise, mats, over=2.0):
    """A roof that falls to all four sides, in courses."""
    n = int(rise)
    d = (min(y1 - y0, x1 - x0) + over * 2) / 2.0 / (n + 0.8)
    for i in range(n):
        m.box(x0 - over + d * i, y0 - over + d * i, z + i, x1 + over - d * i, y1 + over - d * i, z + i + 1, mats[i % len(mats)])


# ------------------------------------------------------------------ houses


def halo(v):
    """Mirror keepers: white, low, and everything on the roof is there to catch light."""
    m = Model(66, 38, 32)
    if v == 0:
        m.block(-27, -9, 0, 27, 13, 12, "white2", 1.5)
        m.box(-27.4, -9.4, 0, 27.4, 13.4, 2, "gunmetal2")
        m.box(-27.4, -9.3, 8.6, 27.4, -8.6, 9.8, "ochre")
        for i in range(8):                                    # one long tilted panel
            m.box(-24, -7 + i * 2.2, 13 + i * 0.8, 24, -4.6 + i * 2.2, 14 + i * 0.8, "solar")
        for x in range(-24, 25, 6):
            for i in range(8):
                m.box(x - 0.3, -7 + i * 2.2, 14 + i * 0.8, x + 0.4, -4.6 + i * 2.2, 14.4 + i * 0.8, "solar_line")
        m.block(-24, 9, 12, 24, 11, 19, "gunmetal", 0.5)
        door(m, -16, -9, 8, 9, "ochre")
        for x in (-3, 8, 19):
            pane(m, x, -9, 3.4, 6, 4)
    else:
        m.block(-24, -9, 0, 8, 13, 15, "white2", 3)
        m.box(-24, -9.3, 11.6, 8, -8.6, 12.8, "ochre")
        m.block(-25, -10, 14.5, 9, 14, 16.5, "steel2", 3)
        dome(m, 17, 3, 11, 15, ("white", "white2", "steel"), 5, wall=5)
        door(m, -9, -9, 8, 10, "gunmetal")
        pane(m, -18, -9, 4, 5, 5)
        pane(m, 2, -9, 4, 5, 5)
        pane(m, 17, -8, 3.4, 6, 4)
        for x in (-18, -7):
            m.block(x - 4.5, -2, 16.5, x + 4.5, 9, 18, "solar", 0.3)
            m.box(x - 0.3, -2, 18, x + 0.3, 9, 18.4, "solar_line")
        m.bar((3, 9, 16), (3, 9, 28), 0.6, "steel")
        m.dot(3, 9, 28.6, "lamp_amber", 1.1)
    return m


def vesper(v):
    """Plaster the colour of evening under deep brown roofs, a gallery to the west."""
    m = Model(66, 40, 38)
    if v == 0:
        m.block(-18, -9, 0, 24, 13, 16, "fabric_rust", 0.5)
        m.box(-18.4, -9.5, 0, 24.4, 13.4, 3, "rock4")
        hip(m, -18, 24, -9, 13, 16, 9, ("oru_stone", "oru_stone2", "oru_stone"), 3)
        m.box(-27, -9, 4, -18, 12, 5.4, "wood_warm2")
        for y in (-8, 1, 11):
            m.bar((-26, y, 0), (-26, y, 16), 0.8, "bark2")
        for i in range(5):
            m.box(-28 + i * 2.2, -10, 15 + i * 0.6, -25 + i * 2.2, 13.6, 16 + i * 0.6, "oru_stone" if i % 2 else "oru_stone2")
        m.box(-26.4, -8.6, 9, -25.6, 11, 9.8, "wood_warm2")
        door(m, 13, -9, 8, 11, "teal2")
        for x in (-11, 1):
            pane(m, x, -9, 5.4, 7, 6)
        flue(m, 14, 6, 18, 32)
    else:
        m.block(-22, -8, 0, 22, 13, 11, "ochre2", 0.5)
        m.block(-23, -10, 11, 23, 13, 21, "bark", 0.5)        # an upper floor that leans out
        planks(m, -23, 23, -10, 11, 21, "bark2", 3)
        m.box(-23.4, -10.6, 10.4, 23.4, -9.4, 11.8, "bark2")
        gable(m, -23, 23, -10, 13, 21, 9, ("oru_stone2", "oru_stone"), 2.5)
        door(m, -13, -8, 8, 9, "war_red2")
        pane(m, 2, -8, 3.4, 6, 4.6)
        pane(m, 13, -8, 3.4, 6, 4.6)
        for x in (-16, -5, 6, 17):
            pane(m, x, -10, 14, 5, 4.4)
        for s in (-1, 1):
            m.dot(s * 20, -11.6, 10, "lamp_amber", 1.3)
    return m


def lyceum(v):
    """College houses: pale walls, slate, tall windows and a clock."""
    m = Model(66, 40, 44)
    if v == 0:
        m.block(-27, -8, 0, 27, 13, 15, "ivory", 0.5)
        m.box(-27.6, -8.6, 0, 27.6, 13.6, 2.4, "corv_navy2")
        m.box(-27.4, -8.7, 14, 27.4, 13.4, 15.4, "ivory2")
        gable(m, -27, 27, -8, 13, 15, 9, ("corv_navy", "corv_navy2", "corv_navy"), 1.5)
        for x in (-22, -14, 14, 22):
            pane(m, x, -8, 4, 4.4, 8)
        m.block(-6, -13, 0, 6, -7, 19, "ivory2", 0.5)          # a porch with a gable of its own
        for i in range(6):
            m.box(-7 + i * 1.1, -14, 19 + i, 7 - i * 1.1, 0, 20 + i, "corv_navy2" if i % 2 else "corv_navy")
        door(m, 0, -13, 7, 11, "corv_gold2")
        m.dot(0, -13.4, 16.4, "lamp_amber", 1.8)
    else:
        m.block(-25, -8, 0, 10, 13, 14, "ivory2", 0.5)
        m.box(-25.4, -8.6, 0, 10, 13.6, 2.4, "corv_navy2")
        gable(m, -25, 10, -8, 13, 14, 8, ("corv_navy2", "corv_navy"), 1.5)
        m.block(10, -9, 0, 25, 7, 27, "ivory", 0.5)            # the stair tower
        m.box(9.6, -9.4, 0, 25.4, 7.4, 2.4, "corv_navy2")
        m.box(9.4, -9.6, 17, 25.6, 7.6, 18.2, "ivory2")
        hip(m, 10, 25, -9, 7, 27, 8, ("corv_navy", "corv_navy2"), 1.4)
        ring(m, (17.5, 22.4), 0, 3.6, -10, -8.6, "white")       # the clock
        ring(m, (17.5, 22.4), 3.4, 4.2, -10.2, -8.6, "corv_gold")
        m.box(17.2, -10.4, 22.2, 17.8, -9.6, 25, "dark")
        m.box(17.2, -10.4, 22.1, 19.8, -9.6, 22.7, "dark")
        m.bar((17.5, -1, 34), (17.5, -1, 41), 0.6, "corv_gold")
        door(m, 17.5, -9, 7, 11, "corv_gold2")
        for x in (-20, -11, -2):
            pane(m, x, -8, 4, 4.4, 7)
    return m


def coffer(v):
    """Counting houses: sandy plaster, green shutters, flat roofs with somewhere to sit."""
    m = Model(66, 40, 34)
    if v == 0:
        m.block(-25, -9, 0, 25, 13, 17, "atlas_cream", 0.5)
        m.box(-25.5, -9.5, 0, 25.5, 13.5, 2.4, "rust2")
        m.box(-26, -10, 16, 26, 14, 18, "ivory")
        m.box(-23.6, -7.6, 16.8, 23.6, 11.6, 18.2, "ochre2")
        for x in range(-24, 25, 4):
            m.bar((x, -9, 18), (x, -9, 21), 0.6, "ivory")
        m.box(-25, -9.7, 20.6, 25, -8.4, 21.8, "ivory")
        door(m, 0, -9, 9, 12, "atlas_green")
        for x in (-17, 17):
            pane(m, x, -9, 5, 6, 7)
            for s in (-1, 1):
                m.box(x + s * 5 - 1.4, -10, 4.6, x + s * 5 + 1.4, -9, 12.4, "atlas_green")
        for i in range(4):                                    # an awning on the roof
            m.box(4, -2 + i * 3, 25 + i * 0.7, 21, 1 + i * 3, 26 + i * 0.7, "atlas_green" if i % 2 else "ivory")
        for x in (5, 20):
            for y in (-1, 9):
                m.bar((x, y, 18), (x, y, 26), 0.5, "bark2")
        for x, y in ((-18, 6), (-11, 8), (-20, 0)):
            drum(m, x, y, 18, 20, 1.8, "rust")
            m.dot(x, y, 22, "leaf1", 2.6)
    else:
        m.block(-24, -9, 0, 4, 13, 20, "atlas_cream2", 0.5)
        m.block(4, -5, 0, 25, 13, 12, "atlas_cream", 0.5)
        m.box(-24.5, -9.5, 0, 25.5, 13.5, 2.2, "rust2", only_solid=True)
        hip(m, -24, 4, -9, 13, 20, 6, ("rust", "rust2"), 2)
        hip(m, 4, 25, -5, 13, 12, 5, ("rust2", "rust"), 1.6)
        door(m, -10, -9, 8, 11, "atlas_green")
        pane(m, -19, -9, 4, 5, 5.6)
        pane(m, -1, -9, 4, 5, 5.6)
        for x in (-19, -10, -1):
            pane(m, x, -9, 14, 4.6, 3.6)
        for x in (11, 19):
            m.block(x - 3.4, -5.6, 0, x + 3.4, -3, 8.4, "ivory", 0.5)      # arches of a loggia
            m.box(x - 2.4, -5.8, 0, x + 2.4, -3.6, 7.4, "dark")
            m.dot(x, -5, 5.4, "lamp_amber", 1.0)
    return m


def redmarch(v):
    """Farms: a red barn, and a long house under thatch."""
    m = Model(66, 42, 40)
    if v == 0:
        m.block(-24, -9, 0, 14, 13, 13, "war_red", 0.5)
        planks(m, -24, 14, -9, 0, 13, "war_red2", 3)
        x0, x1 = -26, 16
        for i in range(12):                                   # a roof with a knee in it
            y = i * 0.75 if i < 7 else 5.2 + (i - 7) * 1.6
            m.box(x0, -10.6 + y, 13 + i, x1, 14.6 - y, 14 + i, ("rust2", "bark2", "bark2")[i % 3])
        m.box(-12, -9.6, 0, 2, -8.6, 11, "bark2")
        for s in (-5.2, -4.8):
            m.box(s - 0.2, -10, 0, s + 0.4, -9, 11, "ivory")
        for a, b in (((-11.4, 0.6), (-5.6, 10)), ((-5.6, 0.6), (-11.4, 10)), ((-4.4, 0.6), (1.4, 10)), ((1.4, 0.6), (-4.4, 10))):
            m.bar((a[0], -9.8, a[1]), (b[0], -9.8, b[1]), 0.55, "ivory")
        m.box(-12.6, -10, 11, 2.6, -9, 12, "ivory")
        pane(m, -18.6, -9, 5, 4, 4)
        pane(m, 8.6, -9, 5, 4, 4)
        drum(m, 22, 3, 0, 24, 6.4, "ochre2")                  # the grain store
        for z in range(3, 24, 4):
            m.fill((np.abs(np.hypot(m._grid()[0] - 22, m._grid()[1] - 3) - 6.4) < 0.7) & (np.abs(m._grid()[2] - z) < 0.5), "bark2")
        drum(m, 22, 3, 24, 31, 7.4, "rust2", 1.0)
    else:
        m.block(-26, -8, 0, 26, 12, 10, "atlas_cream", 0.5)
        for x in range(-26, 27, 9):
            m.box(x - 0.7, -8.6, 0, x + 0.7, -7.6, 10, "bark2")
        X, Y, Z = m._grid()
        on = vault(m, -28, 28, 2, 13.6, 9, 14, "ochre2")
        n = noise3(m.g.shape, 2.2, 5)
        m.fill(on & (n > 0.56), "ochre")
        m.fill(on & (np.mod(Z, 3.6) < 0.5), "wood_warm2")
        m.box(-28, 0.6, 22.4, 28, 3.4, 24, "bark2")
        for x in range(-26, 27, 5):
            m.bar((x, 0, 23.6), (x + 2, 4, 25), 0.6, "wood_warm2")
        door(m, -7, -8, 8, 8.6, "war_red")
        for x in (-19, 6, 18):
            pane(m, x, -8, 2.6, 6, 4)
        flue(m, 16, 5, 14, 33)
    return m


def bellows(v):
    """Out of the wet on short legs: tarred boards, or iron with a gas lamp each end."""
    m = Model(66, 42, 36)
    for x in (-23, -8, 8, 23):
        for y in (-12, 1, 12):
            m.bar((x, y, 0), (x, y, 5), 1.5, "bark2")
    m.box(-27, -16, 4, 27, 14, 5.6, "wood_warm2")
    planks(m, -27, 27, -16, 4, 5.6)
    if v == 0:
        m.block(-23, -8, 5, 23, 12, 17, "opt_iron2", 0.5)
        planks(m, -23, 23, -8, 6, 17, "dark", 3)
        gable(m, -23, 23, -8, 12, 17, 8, ("ter_moss", "bark2", "ter_moss"), 3)
        door(m, -12, -8, 8, 15, "opt_yellow2")
        for x in (2, 14):
            pane(m, x, -8, 8.6, 7, 5)
        flue(m, 14, 5, 19, 33, "rust2")
    else:
        on = vault(m, -24, 24, 2, 11, 5, 17, "rusty")
        X, Y, Z = m._grid()
        m.fill(on & (np.mod(X, 3) < 1), "rust2")
        m.fill(on & (np.abs(np.mod(X + 24, 16) - 8) > 7.2), "opt_iron")
        m.fill((np.abs(X) < 25) & (np.abs(X) > 23.4) & (((Y - 2) / 11) ** 2 + ((Z - 5) / 17) ** 2 < 1) & (Z > 5), "wood_warm2")
        m.block(-8, -12, 5, 8, 0, 17, "wood_warm2", 0.5)
        gable(m, -8, 8, -12, 0, 17, 5, ("opt_iron", "rusty"), 1)
        door(m, 0, -12, 8, 15, "teal2")
        for x in (-16, 16):
            m.dot(x, -9, 11, "window", 2.6)
            m.dot(x, -8.4, 11, "window", 2.6)
    for x in (-25, 25):                                       # gas light: a flame, not a bulb
        m.bar((x, -14, 5), (x, -14, 15), 0.8, "copper")
        m.dot(x, -14, 16.6, "fire_yellow", 1.3)
        m.dot(x, -14, 18.0, "fire_orange", 0.8)
    return m


def coldwake(v):
    """Fishing people: bright boards against the white, and an upturned boat."""
    m = Model(66, 40, 36)
    if v == 0:
        m.block(-22, -9, 0, 14, 13, 15, "blue2", 0.5)
        for z in np.arange(1.5, 15, 2.2):
            m.box(-22, -9.4, z, 14, -8.8, z + 0.5, "corv_navy")
        for x in (-22, 14):
            m.box(x - 0.8, -9.7, 0, x + 0.8, -8.6, 15, "ivory")
        gable(m, -22, 14, -9, 13, 15, 11, ("gunmetal", "opt_iron", "gunmetal"), 2.5)
        door(m, -4, -9, 8, 10, "ivory")
        for x in (-15, 7):
            pane(m, x, -9, 4.4, 6, 5)
        m.block(14, -3, 0, 26, 12, 9, "war_red", 0.5)
        for i in range(6):
            m.box(14, -4.6 + i * 3, 9 + i * 0.6, 27.4, -1.4 + i * 3, 10 + i * 0.6, "gunmetal")
        for i in range(4):                                    # nets and floats on the wall
            m.dot(16.6 + i * 2.6, -4, 6 - (i % 2), ("orange", "ivory")[i % 2], 1.3)
        flue(m, -14, 5, 17, 33)
    else:
        X, Y, Z = m._grid()
        k = np.clip(np.abs(X + 2) / 27.0, 0, 1)               # the hull, keel up
        q = np.abs((Y - 2) / np.maximum(0.6, 12.5 * np.sqrt(1 - k ** 2.4))) ** 2 + (np.maximum(Z - 8, 0) / 13.0) ** 2
        on = (q < 1) & (np.abs(X + 2) < 27)
        m.fill(on, "war_red2")
        m.fill(on & (np.mod(Z, 2.6) < 0.5), "red_dark")
        m.fill(on & (Z < 10) & (Z > 7.6), "ivory")
        m.fill(on & (Z < 8), "wood_warm2")
        m.fill(on & (Z < 8) & (np.mod(X, 3) < 0.6), "bark2")
        m.box(-27, 1, 20, 23, 3, 22.4, "bark2")
        m.block(-10, -14, 0, 4, -6, 11, "wood_warm2", 0.5)
        gable(m, -10, 4, -14, -6, 11, 4, ("gunmetal", "opt_iron"), 1)
        door(m, -3, -14, 7, 9, "teal2")
        pane(m, 11, -8, 2.4, 6, 4)
        flue(m, -14, 3, 17, 29, "opt_iron", 1.6)
    snow(m, 10, 131 + v, 0.5)
    return m


def lamplight(v):
    """Houseboats that never leave: a hull, a cabin, lanterns under the eaves."""
    m = Model(66, 42, 36)
    X, Y, Z = m._grid()
    half = 14.5 * np.sqrt(np.clip(1 - (np.abs(X) / 30.0) ** 3.2, 0, 1))
    on = (np.abs(Y) < half * (0.8 + Z / 30.0)) & (Z < 6)
    m.fill(on, ("teal2", "war_red2")[v])
    m.fill(on & (Z > 4.6), "ivory")
    m.fill((np.abs(Y) < half - 1) & (Z >= 5) & (Z < 6.2), "wood_warm")
    m.fill((np.abs(Y) < half - 1) & (Z >= 5) & (Z < 6.2) & (np.mod(X, 3) < 0.5), "bark2")
    if v == 0:
        m.block(-20, -8, 6, 14, 11, 18, "wood_warm2", 0.5)
        planks(m, -20, 14, -8, 6, 18, "bark2", 3)
        on = vault(m, -22, 16, 1.5, 12, 17, 8, "atlas_green")
        m.fill(on & (np.mod(X, 4) < 0.8), "atlas_green2")
        door(m, -11, -8, 7, 15, "ochre")
        for x in (0, 9):
            pane(m, x, -8, 9.6, 5.6, 5)
        for x, y in ((20, -3), (22, 3), (19, 8)):
            m.dot(x, y, 7.5, "bark2", 2.4)
            m.dot(x, y, 10, ("leaf1", "leaf3")[x % 2], 2.4)
    else:
        m.block(-18, -8, 6, 18, 11, 16, "ivory2", 0.5)
        m.box(-18.4, -8.4, 6, 18.4, 11.4, 8, "teal2")
        for i in range(7):                                    # eaves that turn up at the ends
            for x in range(-23, 23, 2):
                m.box(x, -11 + i * 1.9, 15.4 + i + (abs(x + 1) / 23.0) ** 4 * 3, x + 2, 14 - i * 1.9, 16.6 + i + (abs(x + 1) / 23.0) ** 4 * 3, "rust2" if i % 2 else "war_red2")
        door(m, 0, -8, 8, 14, "bark")
        pane(m, -11, -8, 9, 6, 5)
        pane(m, 11, -8, 9, 6, 5)
    for x in ((-18, -6, 5, 15) if v == 0 else (-20, -7, 7, 20)):         # paper lanterns
        m.bar((x, -10.6, 17), (x, -10.6, 14), 0.4, "bark2")
        m.dot(x, -10.8, 12.6, "lamp_amber", 1.7)
    return m


def carapace(v):
    """Vharr housing: one plate laid over the next, like the ground it stands on."""
    m = Model(66, 42, 32)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6.0, 170 + v)
    segs = [(-17, 11, 13), (-3, 13, 18), (12, 12, 15)] if v == 0 else [(-15, 13, 17), (4, 12, 14), (19, 9, 9)]
    for k, (cx, r, h) in enumerate(segs):                     # west to east, each over its neighbour
        q = np.abs((X - cx) / (r + 2)) ** 2.4 + np.abs((Y - 2) / 13.0) ** 2.4 + (Z / h) ** 2.4
        on = q < 1
        patch(m, on, ("umbra_black", "soot", "red_dark"), 171 + k, 7.0)
        rim = on & (q > 0.8) & (X > cx + r - 3.0)
        m.fill(rim, "red2")
        m.fill(on & (q > 0.86) & (X > cx + r - 1.0), "ivory2")
        m.fill(on & (q > 0.88) & (np.abs(np.mod(np.arctan2(Z, Y - 2) * 3.0, 1) - 0.5) < 0.07), "red_dark")
        m.fill(on & (q > 0.9) & (n > 0.8), "red2")
    dx = -3 if v == 0 else -15
    m.fill(((X - dx) ** 2 / 38 + Z ** 2 / 140 < 1) & (Y < -4) & (Y > -13), "ivory2")
    m.fill(((X - dx) ** 2 / 20 + Z ** 2 / 100 < 1) & (Y < -4.6), 0)
    m.fill(((X - dx) ** 2 / 20 + Z ** 2 / 100 < 1) & (Y < -4) & (Y > -5.4), "lamp_red_dim")
    for x in ((-17, 13) if v == 0 else (4, 19)):
        m.dot(x, -9.4 if x != 19 else -9.0, 4.6, "ivory2", 2.7)
        m.dot(x, -10.6 if x != 19 else -10.2, 4.8, "lamp_amber", 1.9)
    return m


# --------------------------------------------------------------- landmarks


def suntower(_s=0):
    """Fort Halo: every mirror on the field looks at the glowing head of it."""
    m = Model(58, 50, 92)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y)
    for r, z in ((24, 3), (20, 6)):
        m.fill((d < r) & (Z < z), "helix_white2")
        m.fill((d < r) & (d > r - 1.2) & (Z < z) & (Z > z - 1), "ochre")
    r = np.interp(Z, (6, 20, 56, 70), (10, 7, 5.4, 6.6))
    shaft = (d < r) & (Z >= 5) & (Z < 70)
    m.fill(shaft, "helix_white2")
    a = np.arctan2(Y, X)
    m.fill(shaft & (np.mod(a * 4 / math.pi, 1) < 0.09), "steel")
    m.fill(shaft & (np.mod(Z, 12) < 0.9), "steel2")
    for i in range(4):                                        # buttresses that carry the pipes up
        q = math.tau * (i + 0.5) / 4
        m.bar((math.cos(q) * 19, math.sin(q) * 17, 5), (math.cos(q) * 6, math.sin(q) * 6, 46), 1.7, "white")
        m.block(math.cos(q) * 19 - 3, math.sin(q) * 17 - 3, 4, math.cos(q) * 19 + 3, math.sin(q) * 17 + 3, 10, "gunmetal", 1)
        m.bar((math.cos(q + 0.5) * 7, math.sin(q + 0.5) * 7, 6), (math.cos(q + 0.5) * 6.4, math.sin(q + 0.5) * 6.4, 70), 0.9, "copper")
    drum(m, 0, 0, 62, 65, 11, "gunmetal")                     # the gallery
    m.fill((np.abs(d - 10.6) < 0.6) & (Z >= 65) & (Z < 69) & ((np.mod(a * 9 / math.pi, 1) < 0.2) | (Z > 68)), "ochre")
    head = (d < 8.6) & (Z >= 68) & (Z < 85)
    m.fill(head, "gold")
    m.fill(head & (np.mod(a * 10 / math.pi, 1) < 0.26), "copper")
    m.fill(head & (np.abs(Z - 76.5) < 5) & (np.mod(a * 10 / math.pi, 1) >= 0.26), "lamp_amber")
    m.fill(head & (np.abs(Z - 76.5) < 2.4), "lamp_white")
    drum(m, 0, 0, 85, 88, 10, "white2", 4)
    m.bar((0, 0, 88), (0, 0, 91.4), 0.7, "steel")
    door(m, 0, -20, 8, 11, "ochre")
    m.block(-7, -20, 5, 7, -8, 16, "white2", 1)
    m.box(-8, -21, 15.6, 8, -8, 17, "steel2")
    m.box(-4, -20.6, 0, 4, -19, 11, "ochre")
    for x in (-13, 13):
        m.dot(x, -18.6, 7, "lamp_amber", 1.4)
    return m


def belltower(step=0):
    """Vesper Waypoint: an open frame of dark timber with three bells in it."""
    m = Model(56, 48, 90)
    m.block(-22, -18, 0, 22, 18, 4, "rock4", 1.5)
    m.block(-19, -15, 4, 19, 15, 7, "rock1", 1)
    for i in range(3):
        m.box(-7, -23 + i * 2, 0, 7, -17 + i * 2, 1.4 + i * 1.6, "rock2")
    X, Y, Z = m._grid()
    m.block(-13, -10, 7, 13, 10, 28, "fabric_rust", 0.5)
    m.box(-13.4, -10.5, 7, 13.4, 10.5, 9.4, "rock4")
    for x in (-13, 13):
        m.box(x - 0.9, -10.6, 9, x + 0.9, 10.6, 28, "wood_warm2")
    door(m, 0, -10, 8, 18, "teal2")
    m.box(-4, -10.4, 7, 4, -9.4, 18, "teal2")
    hip(m, -13, 13, -10, 10, 28, 5, ("oru_stone3", "oru_stone"), 4)
    for sx in (-1, 1):                                        # four posts, leaning in a little
        for sy in (-1, 1):
            m.bar((sx * 17, sy * 9, 7), (sx * 15, sy * 7.6, 70), 1.7, "wood_warm")
    for z in (38, 69):
        for sy in (-1, 1):
            m.bar((-15.8, sy * 8, z), (15.8, sy * 8, z), 1.2, "wood_warm2")
        for sx in (-1, 1):
            m.bar((sx * 15.6, -8, z), (sx * 15.6, 8, z), 1.2, "wood_warm2")
    ph = math.tau * step / 4.0
    for k, (x, z, r) in enumerate(((0, 67, 7.0), (-10.6, 66, 3.7), (10.6, 66, 3.3))):
        sw = math.sin(ph + k * 1.7) * (0.26 if k else 0.18)      # each swings on its own beat
        u = np.array((math.sin(sw), 0.0, -math.cos(sw)))
        c = np.array((x, -2.0, z))
        for i in range(9):
            t = i / 8.0
            p = c + u * (2 + t * r * 1.75)
            m.bar(tuple(p), tuple(p + u * 0.9), r * (0.5 + 0.18 * t + 0.34 * t ** 4), "brass" if i % 4 else "corv_gold2")
        p = c + u * (r * 1.75 + 3.4)
        m.dot(p[0], p[1], p[2], "opt_iron", 1.3)
    for i in range(12):                                       # a roof that turns up at its corners
        w = 20.0 - i * 1.55
        for x in np.arange(-w, w, 1.0):
            lift = (abs(x) / 20.0) ** 3 * 2.6 if i < 4 else 0
            m.box(x, -w * 0.68, 70 + i * 1.2 + lift, x + 1, w * 0.68, 71.4 + i * 1.2 + lift, "oru_stone" if i % 2 else "oru_stone3")
    m.bar((0, 0, 83), (0, 0, 89), 0.8, "brass", 0.4)
    for sx in (-1, 1):
        m.dot(sx * 17, -11.4, 70, "lamp_amber", 1.6)
        lamp(m, sx * 19.6, -15.6, 16)
    return m


def observatory(shut=0):
    """Lyceum Depot: the great dome, its slit open and the glass looking out of it (the upper half with it
    shut too: giants/den_home.gd)."""
    m = Model(108, 58, 62)
    X, Y, Z = m._grid()
    m.block(-50, -18, 0, 50, 20, 3, "ivory2", 1)
    for s in (-1, 1):                                         # wings, with tall windows
        m.block(min(s * 20, s * 46), -12, 3, max(s * 20, s * 46), 15, 19, "ivory", 0.5)
        m.box(min(s * 20, s * 46.6), -12.6, 17, max(s * 20, s * 46.6), 15.6, 19.4, "ivory2")
        hip(m, min(s * 18, s * 46), max(s * 18, s * 46), -12, 15, 19.4, 7, ("corv_navy", "corv_navy2"), 0.8)
        for k in range(3):
            pane(m, s * (26 + k * 7.4), -12, 6, 4, 9)
        drum(m, s * 46, -12, 3, 26, 4.6, "ivory")
        drum(m, s * 46, -12, 26, 33, 5.4, "corv_navy", 0.6)
        m.dot(s * 46, -12, 33.6, "corv_gold", 1.2)
    d = np.hypot(X, Y)
    drum(m, 0, 0, 3, 26, 22, "ivory")
    m.fill((np.abs(d - 22) < 1.0) & ((np.abs(Z - 25) < 1.2) | (np.abs(Z - 4) < 1.2)), "corv_gold2")
    a = np.arctan2(Y, X)
    m.fill((np.abs(d - 22) < 0.8) & (np.mod(a * 10 / math.pi, 1) < 0.2) & (Z > 4) & (Z < 24), "ivory2")
    on = (d / 21.4) ** 2 + (np.maximum(Z - 27, 0) / 23.0) ** 2 < 1
    on &= Z >= 26
    inner = (d / 19.8) ** 2 + (np.maximum(Z - 27, 0) / 21.4) ** 2 < 1
    m.fill(on, "teal2")
    m.fill(on & (np.mod(a * 9 / math.pi + 0.5, 1) < 0.08), "corv_gold2")
    m.fill(on & (np.abs(Z - 34) < 0.5), "corv_gold2")
    m.fill(inner & (Z >= 27), 0)
    slit = (np.abs(X) < 6.0) & (Y < 4) & (Z > 28) & on
    m.fill(slit & (not shut), 0)
    m.fill(inner & (Z < 28.4) & (Z >= 26), "corv_navy")
    for s in (-1, 1):                                         # the shutters, drawn back
        r = np.sqrt((X / 22.4) ** 2 + (Y / 22.4) ** 2 + (np.maximum(Z - 27, 0) / 24.0) ** 2)
        m.fill((np.abs(X - s * (3.0 if shut else 8.6)) < (2.9 if shut else 2.6)) & (r < 1.0) & (r > 0.9) & (Y < 3) & (Z > 28), "steel2")
    p, q = np.array((0, 7.0, 33.0)), np.array((0, -19.0, 47.0))          # the telescope
    for t0, t1, w, c in ((0, 0.3, 4.6, "corv_gold2"), (0.28, 0.8, 3.8, "white2"), (0.78, 1.0, 5.0, "corv_gold")) * (not shut):
        m.bar(tuple(p + (q - p) * t0), tuple(p + (q - p) * t1), w, c)
    if not shut:
        m.bar(tuple(p + (q - p) * 1.0), tuple(p + (q - p) * 1.03), 4.0, "lamp_blue")
    m.block(-9, -27, 0, 9, -18, 17, "ivory", 0.5)               # a porch on four columns
    m.box(-7, -27.4, 3, 7, -20, 15, 0)
    m.box(-7, -20, 3, 7, -19.4, 15, "corv_navy2")
    m.box(-3, -20.6, 3, 3, -19.8, 13, "window")
    for x in (-8, -3.6, 3.6, 8):
        m.bar((x, -26, 0), (x, -26, 15), 1.1, "ivory2")
    for i in range(6):
        m.box(-10.6 + i * 1.7, -28, 17 + i, 10.6 - i * 1.7, -16, 18 + i, "corv_navy" if i % 2 else "corv_navy2")
    for s in (-1, 1):
        lamp(m, s * 14, -24, 12)
    return m


def vaultdoor(_s=0):
    """Coffer Depot: a hill of a building with one round door, and it is open a hand's width."""
    m = Model(108, 54, 50)
    X, Y, Z = m._grid()
    q = (np.abs(X) / 50.0) ** 2.6 + (np.abs(Y - 4) / 20.0) ** 2.6 + (Z / 40.0) ** 2.6
    body = q < 1
    m.fill(body, "atlas_cream2")
    m.fill(body & (np.mod(np.arctan2(Z, X) * 9 / math.pi, 1) < 0.05), "ochre2")
    top = body & (q > 0.8) & (Z > 21)                          # garden on its back
    patch(m, top, ("leaf2", "ter_moss", "leaf1"), 201, 6.0)
    m.fill(body & (q > 0.84) & (np.abs(Z - 21) < 1.0), "ivory")
    m.block(-25, -19, 0, 25, 0, 43, "atlas_cream", 2)           # the front
    m.box(-26, -20, 0, 26, 0, 3, "ivory2")
    m.box(-26, -20, 41, 26, 1, 44, "ivory2")
    for s in (-1, 1):
        m.block(s * 22 - 3, -21.4, 3, s * 22 + 3, -18, 41, "ivory", 1)
        m.block(s * 22 - 4, -22, 38, s * 22 + 4, -17, 42, "corv_gold2", 1)
        for x in (31, 39):
            pane(m, s * x, -14 + (x - 31) * 0.42, 7, 4.4, 7)
    c = (0.0, 21.0)
    ring(m, c, 0, 17.0, -20.4, -17, "gunmetal2")                # its frame
    ring(m, c, 15.0, 17.6, -21.4, -18, "corv_gold")
    for i in range(16):
        a = math.tau * i / 16
        m.dot(c[0] + math.cos(a) * 16.3, -21.6, c[1] + math.sin(a) * 16.3, "corv_gold2", 0.9)
    ring(m, c, 0, 14.0, -20.8, -20, "lamp_amber")                # light round the edge of the leaf
    dc = (2.6, 21.0)
    ring(m, dc, 0, 13.6, -25.4, -21.6, "steel2")
    ring(m, dc, 11.4, 12.4, -26, -25, "gunmetal")
    ring(m, dc, 6.0, 7.2, -26, -25, "corv_gold")
    ring(m, dc, 0, 2.6, -28, -25, "corv_gold2")
    for i in range(8):                                        # the wheel and the bolts
        a = math.tau * i / 8
        d = (math.cos(a), math.sin(a))
        m.bar((dc[0], -26.4, dc[1]), (dc[0] + d[0] * 6.6, -26.4, dc[1] + d[1] * 6.6), 0.7, "corv_gold")
        m.bar((dc[0] + d[0] * 8.6, -25.8, dc[1] + d[1] * 8.6), (dc[0] + d[0] * 13.2, -25.8, dc[1] + d[1] * 13.2), 1.1, "steel")
    for z in (13, 29):                                        # hinges
        m.block(14.6, -25.6, z - 2, 20, -19, z + 2, "gunmetal", 0.5)
    for s in (-1, 1):
        lamp(m, s * 30, -22, 14)
    m.bar((0, -6, 44), (0, -6, 48), 0.7, "corv_gold")
    m.dot(0, -6, 48.6, "lamp_amber", 1.4)
    return m


def windmill(step=0):
    """Redmarch Waypoint: a tower mill, four sails on it, turning a quarter in three steps."""
    m = Model(74, 44, 84)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y - 4)
    m.fill((d < 17) & (Z < 4), "rock2")
    footing(m, d[:, :, 0] < 17.4, 211, 5)
    r = np.interp(Z, (0, 24, 50), (14, 11.6, 9))
    body = (d < r) & (Z >= 3) & (Z < 50)
    m.fill(body, "atlas_cream")
    m.fill(body & (Z < 20), "rust2")
    m.fill(body & (Z < 20) & (np.mod(Z, 2.6) < 0.5), "rust")
    m.fill(body & (noise3(m.g.shape, 6.0, 212) > 0.68), "atlas_cream2")
    drum(m, 0, 4, 20, 22, 19, "wood_warm2")                    # the stage round it
    a = np.arctan2(Y - 4, X)
    m.fill((np.abs(d - 18.4) < 0.6) & (Z >= 22) & (Z < 27) & ((np.mod(a * 10 / math.pi, 1) < 0.14) | (Z > 26)), "bark2")
    for i in range(8):
        q = math.tau * (i + 0.5) / 8
        m.bar((math.cos(q) * 12, 4 + math.sin(q) * 12, 11), (math.cos(q) * 18, 4 + math.sin(q) * 18, 20), 0.9, "bark2")
    cap = (d / 11.4) ** 2 + (np.maximum(Z - 50, 0) / 12.0) ** 2 < 1
    cap &= Z >= 49
    m.fill(cap, "war_red2")
    m.fill(cap & (np.mod(a * 8 / math.pi, 1) < 0.12), "red_dark")
    m.fill((np.abs(d - 11) < 1) & (np.abs(Z - 50) < 1), "ivory")
    door(m, -3, -9.6, 7, 11, "teal2")
    pane(m, 7, -6.4, 7, 4, 5)
    for z, y in ((27, -6.6), (38, -5.4)):
        pane(m, 0, y, z, 4.4, 5)
    for x, y in ((14, -9), (18, -6), (16, -12)):
        m.dot(x, y, 2, ("ivory2", "ochre")[int(x) % 2], 2.6)    # sacks at the door
    c, y = (0.0, 50.0), -13.0
    m.bar((0, -4, 52), (0, y - 1, c[1]), 2.2, "bark2")
    turn = step * math.pi / 6 + 0.35
    for k in range(4):
        b = turn + k * math.pi / 2
        u = np.array((math.cos(b), math.sin(b)))
        w = np.array((-u[1], u[0]))
        m.bar((c[0], y, c[1]), (c[0] + u[0] * 33, y, c[1] + u[1] * 33), 1.1, "bark2")
        for t in np.arange(8, 33, 0.5):                       # lattice, cloth on two thirds of it
            for s in np.arange(-1.6, 7.6, 0.5):
                p = u * t + w * s
                bar = abs((t - 8) % 4) < 0.5 or s < -1.2 or s > 7
                m.dot(c[0] + p[0], y + 0.4 + s * 0.12, c[1] + p[1], "bark2" if bar else ("ivory" if s > 0.6 else "bark"), 0.5)
    m.bar((c[0], y - 2, c[1]), (c[0], y + 1, c[1]), 2.8, "opt_iron")
    return m


def bellowspair(step=0):
    """Bellows Rest: two great lungs of leather and brass, one full while the other empties."""
    m = Model(104, 46, 50)
    X, Y, Z = m._grid()
    m.block(-49, -16, 0, 49, 18, 4, "bark2", 1)
    for x in range(-48, 49, 5):
        m.box(x, -16.4, 0, x + 0.7, 18, 4.4, "wood_warm2")
    ph = (0.0, 0.5, 1.0, 0.5)[step]
    for s in (-1, 1):
        k = ph if s < 0 else 1 - ph
        top = 17 + k * 17                                     # how far this one is open
        cx = s * 28
        m.block(cx - 16, -12, 4, cx + 16, 14, 8, "wood_warm2", 3)
        for i in range(6):                                    # folds
            z0 = 8 + (top - 8) * i / 6.0
            z1 = 8 + (top - 8) * (i + 1) / 6.0
            f = np.abs(np.mod((Z - z0) / max(0.5, z1 - z0), 1) - 0.5) * 2
            w = 15.4 - f * 2.8
            on = (Z >= z0) & (Z < z1) & (np.abs(X - cx) < w) & (np.abs(Y - 1) < w * 0.82)
            m.fill(on, "rust2")
            m.fill(on & (f > 0.7), "bark")
            m.fill(on & (f < 0.2), "rust")
        m.block(cx - 16.4, -12.6, top, cx + 16.4, 14.6, top + 3.4, "wood_warm", 3)
        for x in (-11, 0, 11):
            m.box(cx + x - 1.2, -12.9, top - 0.4, cx + x + 1.2, 14.9, top + 4, "brass")
        m.block(cx - 4, -3, top + 3, cx + 4, 5, top + 6, "opt_iron", 1)
        m.bar((cx, 1, top + 5), (s * 11, 1, 42 + (k - 0.5) * 5 * 1), 1.5, "opt_iron")       # the beam's end lifts it
        for y in (-13, 15):                                   # guides
            for x in (-17, 17):
                m.bar((cx + x, y, 4), (cx + x, y, 41), 1.0, "opt_iron2")
        for y in (-13, 15):
            m.bar((cx - 17, y, 41), (cx + 17, y, 41), 1.0, "opt_iron2")
        m.bar((s * 47, 1, 11), (s * 51, 1, 11), 4.0, "copper")            # where the gas leaves
        m.dot(s * 45, -15, 6, "lamp_amber", 1.4)
    tilt = (ph - 0.5) * 5
    for y in (-6, 8):                                         # the frame in the middle, and the beam
        m.bar((-7, y, 4), (0, y, 42), 1.5, "opt_yellow2")
        m.bar((7, y, 4), (0, y, 42), 1.5, "opt_yellow2")
    m.bar((-13, 1, 42 + tilt), (13, 1, 42 - tilt), 2.4, "opt_yellow")
    rod(m, (0, -8, 42), (0, 10, 42), 2.0, "brass")
    m.block(-7, -10, 4, 7, 8, 19, "opt_iron", 1.5)               # the burner that drives it
    m.box(-4, -10.6, 7, 4, -9, 14, "furnace")
    m.box(-2.6, -10.8, 7, 2.6, -9.6, 11, "molten" if step % 2 else "fire_yellow")
    drum(m, 0, 11, 4, 47, 3.2, "rust2", 2.4)
    return m


def flare(step=0):
    """A gas flare at the end of a pipe."""
    m = Model(26, 22, 48)
    m.block(-7, -6, 0, 7, 7, 3, "rock2", 1)
    lattice(m, 0, 0, 5, 2.4, 3, 27, "opt_iron", 4, 0.6)
    m.bar((0, 0, 3), (0, 0, 30), 1.5, "copper")
    drum(m, 0, 0, 28, 32, 2.6, "opt_iron", 4.0)
    rnd = random.Random(7)
    for i in range(5):
        ph = math.tau * (step / 3.0 + rnd.random())
        a = i * 2.4
        x, y, h = math.cos(a) * i * 0.4, math.sin(a) * i * 0.35, (14 - i * 1.6) * (0.85 + 0.2 * math.sin(ph))
        m.bar((x, y, 31), (x + math.sin(ph) * 1.8, y, 31 + h), 2.6 - i * 0.2, "fire_orange", 0.4)
        m.bar((x, y - 1.2, 31), (x + math.sin(ph) * 0.8, y - 1.2, 31 + h * 0.55), 1.9 - i * 0.2, "fire_yellow", 0.4)
    m.dot(0, -7, 4.4, "lamp_amber", 1.2)
    return m


def trawler(_s=0):
    """Coldwake Outpost: the last boat in, held by the ice since the harbour froze."""
    m = Model(112, 44, 56)
    X, Y, Z = m._grid()
    lean = Y - Z * 0.07                                       # the ice has lifted one side of her
    k = np.clip((X + 6) / 56.0, 0, 1)                          # bow to the east
    half = 13.5 * np.sqrt(np.clip(1 - k ** 2.6, 0, 1)) * np.where(X < -44, 0.93, 1.0)
    sheer = 15 + np.clip((X - 8) / 42.0, 0, 1) ** 2 * 9 + np.clip((-X - 30) / 20.0, 0, 1) * 2
    hull = (np.abs(lean) < half * (0.76 + 0.24 * np.clip(Z / 14.0, 0, 1))) & (X > -50) & (X < 50) & (Z < sheer)
    m.fill(hull, "teal2")
    m.fill(hull & (Z < 5), "war_red2")
    m.fill(hull & (np.abs(Z - 5.4) < 0.8), "ivory")
    m.fill(hull & (Z > sheer - 1.6), "ivory")
    m.fill(hull & (noise3(m.g.shape, 7.0, 221) > 0.66), "rusty")
    deck = (np.abs(lean) < half - 1.8) & (X > -48) & (X < 46) & (Z >= sheer - 4)
    m.fill(deck, 0)
    m.fill((np.abs(lean) < half - 1.4) & (X > -48.4) & (X < 47) & (Z >= sheer - 5) & (Z < sheer - 4), "wood_warm2")
    m.fill((np.abs(lean) < half - 1.4) & (X > -48.4) & (X < 47) & (Z >= sheer - 5) & (Z < sheer - 4) & (np.mod(Y, 2.6) < 0.5), "bark2")
    m.block(-34, -8, 11, -8, 9.5, 25, "ivory", 1)               # the wheelhouse, aft
    m.box(-34.6, -8.6, 15, -7.4, 10, 16.4, "teal2")
    m.block(-26, -7, 25, -10, 8.5, 36, "ivory", 1)
    m.block(-28, -9, 36, -8, 10.4, 38, "teal2", 1)
    for x in (-23, -18, -13):
        m.box(x - 1.7, -7.5, 29, x + 1.7, -6.6, 33.6, "window")
    for y in (-3, 3):
        m.box(-10.2, y - 1.7, 29, -9.4, y + 1.7, 33.6, "window")
    for x in (-30, -14):
        m.dot(x, -8.2, 20, "window", 1.7)
    m.box(-24, -8.8, 11, -19, -7.8, 21.6, "teal2")
    drum(m, -31, 2, 25, 38, 3.4, "war_red2")
    m.fill((np.abs(np.hypot(X + 31, Y - 2) - 3.4) < 0.7) & (np.abs(Z - 34) < 1.2), "ivory")
    for x, h in ((8, 53), (-42, 40)):                          # masts, booms and rigging
        m.bar((x, 1, 11), (x, 1, h), 1.1, "ochre")
        m.dot(x, 1, h + 0.6, "lamp_amber", 1.4)
    m.bar((8, 1, 24), (32, -4, 40), 0.9, "ochre")
    m.bar((8, 1, 50), (32, -4, 40), 0.4, "gunmetal2")
    m.bar((8, 1, 52), (47, 0, 25), 0.4, "gunmetal2")
    m.bar((8, 1, 52), (-10, 1, 38), 0.4, "gunmetal2")
    m.bar((-42, 1, 39), (-28, 1, 38), 0.4, "gunmetal2")
    m.sag((8, 1, 50), (-42, 1, 40), 4, 0.35, "gunmetal2")
    for i in range(6):
        m.dot(8 - i * 8.4 - 4, 1, 47.4 - i * 1.5 - math.sin((i + 0.5) / 6 * math.pi) * 3.6, "lamp_amber", 1.1)
    m.bar((32, -4, 40), (32, -4, 24), 0.4, "gunmetal2")
    m.dot(32, -4, 22, "ochre2", 3.2)                          # a net, full once
    m.dot(32, -4, 19.5, "ochre2", 2.6)
    m.block(14, -5, 11, 26, 6, 15, "opt_iron", 0.5)               # the hold's hatch, fish boxes
    for x, y in ((29, 5), (35, 3), (0, -5), (0, 5)):
        m.block(x - 2.6, y - 2, 11, x + 2.6, y + 2, 15, "ochre", 0.3)
    drum(m, 40, 0, 17, 21, 2.4, "opt_iron")
    rnd = random.Random(22)
    for _ in range(58):                                       # slabs of ice shoved up round her
        x = rnd.uniform(-54, 53)
        s = rnd.choice((-1, -1, 1))
        kk = min(1.0, max(0.0, (x + 6) / 56.0))
        y = s * (12 * math.sqrt(1 - kk ** 2.6) + rnd.uniform(1.5, 4.5))
        w, h = rnd.uniform(1.8, 4.4), rnd.uniform(1.5, 6)
        m.bar((x - w, y, 0.2), (x + w * 0.4, y - s * 1.5, h), rnd.uniform(1.0, 2.0), rnd.choice(("rock_ice", "helix_white2", "white2")), 0.8)
    for x in range(-44, 44, 5):                                # icicles off her rail
        if rnd.random() < 0.8:
            kk = min(1.0, max(0.0, (x + 6) / 56.0))
            y = -13.6 * math.sqrt(1 - kk ** 2.6) + 0.6
            z = 14 + max(0, (x - 8) / 42.0) ** 2 * 9
            m.bar((x, y, z), (x, y, z - rnd.uniform(3, 7)), 0.9, "rock_ice", 0.3)
    snow(m, 11, 223, 0.52)
    return m


def icehut(_s=0):
    """A fisher's hut on the ice, with a hole and a rod by it."""
    m = Model(44, 28, 24)
    for y in (-6, 6):
        m.box(-16, y - 0.8, 0, 6, y + 0.8, 1.4, "opt_iron2")
    m.block(-14, -7, 1.4, 4, 8, 12, "orange2", 0.5)
    planks(m, -14, 4, -7, 1.4, 12, "rust2", 3)
    gable(m, -14, 4, -7, 8, 12, 5, ("gunmetal", "opt_iron"), 1.5)
    m.box(-8, -7.6, 1.4, -2, -6.6, 9.6, "ivory")
    m.box(0, -7.6, 5, 3, -6.6, 8.6, "window")
    flue(m, -10, 4, 13, 21, "opt_iron", 1.2)
    X, Y, Z = m._grid()
    d = np.hypot(X - 14, Y + 3)
    m.fill((d < 5.4) & (Z < 1.6), "white2")
    m.fill((d < 4) & (Z < 2), 0)
    m.fill((d < 4) & (Z < 0.6), "corv_navy")
    m.bar((19, -2, 0), (13, -3, 11), 0.5, "wood_warm")
    m.bar((13, -3, 11), (14, -3, 0.6), 0.25, "ivory")
    m.block(17, 3, 0, 21, 7, 4, "ochre", 0.3)
    snow(m, 10, 231, 0.45)
    return m


def lantern(_s=0):
    """Lamplight Waypoint: a frame over the road, hung with a lamp for every boat still out."""
    m = Model(84, 28, 78)
    for s in (-1, 1):
        x = s * 32
        m.block(x - 7, -8, 0, x + 7, 9, 5, "rock4", 1.5)
        m.block(x - 5, -6, 5, x + 5, 7, 8, "rock1", 1)
        for y in (-4, 5):
            m.bar((x, y, 8), (x - s * 3, y * 0.8, 62), 1.9, "war_red2", 1.5)
        for z in (18, 32, 46):
            m.bar((x - s * (z - 8) / 18, -4, z), (x - s * (z - 8) / 18, 5, z), 1.1, "red_dark")
        m.box(x - 3.4, -5.6, 8, x + 3.4, 6.6, 10, "corv_gold2")
    for z, w, t in ((50, 34, 1.8), (62, 37, 2.2)):               # two beams
        for y in (-3, 4):
            m.bar((-w, y, z), (w, y, z), t, "war_red2")
    for i in range(7):                                        # a little roof, ends turned up
        for x in np.arange(-41, 41, 1.0):
            m.box(x, -9 + i * 1.3, 65 + i + (abs(x) / 41.0) ** 4 * 4.5, x + 1, 10 - i * 1.3, 66.2 + i + (abs(x) / 41.0) ** 4 * 4.5, "teal2" if i % 2 else "bark2")
    rnd = random.Random(41)
    X, Y, Z = m._grid()

    def paper(x, y, z, r, mat):                               # a lantern: ribs, light, a tassel
        m.bar((x, y, z + r), (x, y, 62 if z > 50 else 50), 0.35, "bark2")
        q = ((X - x) ** 2 + (Y - y) ** 2) / (r * r) + (Z - z) ** 2 / (r * r * 0.82)
        m.fill(q < 1, "lamp_amber")
        m.fill((q < 1) & (q > 0.5) & (np.mod(np.arctan2(Y - y, X - x) * 4 / math.pi, 1) < 0.3), mat)
        m.fill((np.hypot(X - x, Y - y) < r * 0.55) & (np.abs(np.abs(Z - z) - r * 0.9) < 0.7), "bark2")
        m.bar((x, y, z - r), (x, y, z - r - 2.4), 0.5, "corv_gold")
    paper(0, 0.5, 38, 9.0, "war_red")
    for i, x in enumerate((-24, -17.6, -11.4, 11.4, 17.6, 24)):
        paper(x, -3, 43 - (i * 7) % 5 - (3 if i % 2 else 0), 3.5, ("orange", "ivory", "ochre")[i % 3])
    for i, x in enumerate((-28, -21, -14, -7, 0, 7, 14, 21, 28)):
        paper(x, 0.5, 57 - rnd.uniform(0, 1.0), 2.6, ("ivory", "orange", "war_red")[i % 3])
    return m


def greatshell(_s=0):
    """Carapace Depot: the head plate, big enough to hold a market under, lit from below."""
    m = Model(108, 60, 48)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8.0, 240)
    for k, (dy, ry, h, rx) in enumerate(((12, 13, 26, 40), (5, 15, 34, 46), (-4, 17, 42, 50))):       # three plates, the near one on top
        q = np.abs(X / rx) ** 2.3 + np.abs((Y - dy) / ry) ** 2.3 + (Z / h) ** 2.3
        q2 = np.abs(X / (rx - 3)) ** 2.3 + np.abs((Y - dy) / (ry - 2.4)) ** 2.3 + (Z / (h - 3)) ** 2.3
        on = (q < 1) & (q2 >= 1)
        patch(m, on, ("umbra_black", "red_dark", "soot"), 241 + k, 9.0)
        a = np.arctan2(Z, X)
        m.fill(on & (np.abs(np.mod(a * 7 / math.pi, 1) - 0.5) < 0.05), "red2")
        m.fill(on & (q > 0.93) & (n > 0.72), "red2")
        m.fill(on & (np.abs(Y - (dy - ry * 0.62)) < 1.6), "ivory2")
    q = np.abs(X / 47.0) ** 2.3 + (Z / 39.0) ** 2.3               # the mouth, wide open to the south
    m.fill((q < 0.80) & (Y < -3) & (Z > 0), 0)
    m.fill((q >= 0.80) & (q < 0.98) & (Y < -8) & (Y > -19.6), "ivory2")
    m.fill((q >= 0.86) & (q < 0.93) & (Y < -18.8) & (Y > -20.4), "ivory")
    for i in range(11):                                       # teeth along the lip
        a = math.pi * (0.1 + 0.8 * i / 10.0)
        s = (1 / (abs(math.cos(a) / 43.0) ** 2.3 + abs(math.sin(a) / 35.5) ** 2.3)) ** (1 / 2.3)
        x, z = math.cos(a) * s, math.sin(a) * s
        m.bar((x, -16, z), (x * 0.9, -17, z - 6), 1.6, "ivory", 0.3)
    patch(m, (np.abs(X / 44.0) ** 2 + ((Y + 2) / 19.0) ** 2 < 1) & (Z < 1.4), ("red_dark", "umbra_black", "red2"), 246, 6.0)
    for x, y, r in ((-24, 0, 5), (-9, 5, 6.4), (9, 5, 6.0), (25, 0, 4.6)):      # what they grow in the warm of it
        m.fill(((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - 2) / (r * 1.5)) ** 2 < 1, "red_glow_dim")
        m.fill((((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - 2) / (r * 1.5)) ** 2 < 1) & (np.mod(np.arctan2(Y - y, X - x) * 3 + Z * 0.2, 1.4) < 0.3), "red_glow")
        m.fill((np.abs(((X - x) / r) ** 2 + ((Y - y) / r) ** 2 - 1.1) < 0.3) & (Z < 3.5), "umbra_black")
    for i in range(13):                                       # horns along the crest
        x = -42 + i * 7
        z = 42 * (1 - abs(x / 50.0) ** 2.3) ** (1 / 2.3)
        m.bar((x, -4, z - 2), (x * 1.06, 0, z + 5.4 - abs(x) * 0.05), 1.8, "ivory", 0.3)
    for s in (-1, 1):
        for x in (16, 34):
            m.bar((s * x, -20 + (x > 20) * 3, 0), (s * x, -20 + (x > 20) * 3, 8), 1.4, "umbra_black", 0.9)
            m.dot(s * x, -20 + (x > 20) * 3, 10, "lamp_amber", 2.0)
    return m


# ------------------------------------------------ what lies over the ground

STEP = 32


def mirror(k):
    """A mirror on its post, turned one of eight ways (0 east, 2 south, 4 west, 6 north)."""
    a = -k * math.tau / 8                                     # the map's y runs the other way
    u = np.array((math.cos(a), math.sin(a), 0.75))
    u /= np.linalg.norm(u)
    side = np.array((-math.sin(a), math.cos(a), 0.0))
    up = np.cross(u, side)
    m = Model(28, 24, 22)
    X, Y, Z = m._grid()
    P = (X, Y, Z - 11.5)
    d, s, t = (P[0] * w[0] + P[1] * w[1] + P[2] * w[2] for w in (u, side, up))
    drum(m, 0, 0, 0, 1.6, 4, "gunmetal2")
    m.bar((0, 0, 0), (0, 0, 10), 1.1, "steel2")
    on = (np.abs(s) < 9.4) & (np.abs(t) < 7.4)
    m.fill(on & (d > -1.6) & (d <= 0), "gunmetal")
    m.fill(on & (d > 0) & (d < 0.9), "ochre")
    face = (np.abs(s) < 8.6) & (np.abs(t) < 6.6) & (d > 0) & (d < 1.1)
    m.fill(face, "helix_white2")
    m.fill(face & (np.mod(s + t * 0.8 + 3, 9) < 2.4), "white")   # the sky in it
    m.fill(face & (np.mod(s + t * 0.8 + 6, 9) < 1.4), "rock_ice")
    m.fill(face & ((np.abs(s) < 0.3) | (np.abs(t) < 0.3)), "steel2")
    m.soft = False
    return m


def post():
    """Lamplight's: a red post with a paper lantern, one every few steps."""
    m = Model(20, 16, 40)
    m.block(-4, -4, 0, 4, 4, 4, "rock4", 1)
    m.bar((-1, 0, 4), (-1, 0, 36), 1.3, "war_red2")
    m.bar((-3, 0, 33), (6, 0, 35), 0.9, "war_red2")
    m.dot(-1, 0, 36.5, "corv_gold", 1.4)
    m.bar((5, 0, 35), (5, 0, 31), 0.4, "bark2")
    X, Y, Z = m._grid()
    q = ((X - 5) ** 2 + Y ** 2) / 14.0 + (Z - 27) ** 2 / 20.0
    m.fill(q < 1, "lamp_amber")
    m.fill((q < 1) & (q > 0.5) & (np.mod(np.arctan2(Y, X - 5) * 4 / math.pi, 1) < 0.3), "orange")
    m.fill((np.hypot(X - 5, Y) < 2) & (np.abs(np.abs(Z - 27) - 4.2) < 0.7), "bark2")
    m.bar((5, 0, 22.6), (5, 0, 20), 0.5, "corv_gold")
    return m


def platelip(k):
    """One scale on the edge of Carapace's plates: round in front, dark, with a thin rim of bone. They overlap."""
    m = Model(STEP + 1, 30, 20)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6.0, 250 + k)
    front = -13 + 9.0 * np.abs(X / 17.0) ** 2.2 + (k - 1) * 0.6      # how far south it reaches here
    d = Y - front                                                    # in from the edge
    top = np.interp(d, (0, 1.5, 5, 9, 26), (3, 9, 13, 12, 2)) - np.abs(X / 17.0) ** 2 * 4.0
    on = (d >= 0) & (Z < top)
    patch(m, on, ("umbra_black", "red_dark", "soot"), 251 + k, 6.0)
    m.fill(on & (np.abs(np.mod(d, 5.0) - 2.5) < 0.5) & (d > 5) & (Z > top - 1.4), "soot")      # rings it grew by
    m.fill(on & (d > 4) & (n > 0.70) & (Z > top - 1.2), "red2")
    m.fill(on & (d < 1.6) & (Z < 2.6), "ivory2")
    m.fill(on & (np.abs(d - 2.2) < 0.9) & (Z > top - 1.2), "ivory2")
    m.soft = False
    return m


def grain(k):
    """Two metres of red grain, full in the ear."""
    m = Model(STEP + 2, 18, 15)
    rnd = random.Random(60 + k)
    m.box(-16, -7, 0, 16, 7, 0.6, "ter_dirt2")
    for _ in range(330):
        x, y = rnd.uniform(-16.4, 16.4), rnd.uniform(-7.4, 7.4)
        h = rnd.uniform(7, 10.5)
        lx = 1.2 + rnd.uniform(-0.6, 0.6)                      # it all leans one way
        m.bar((x, y, 0), (x + lx, y, h), 0.45, rnd.choice(("ochre", "rust", "ochre2")))
        m.bar((x + lx, y, h - 1), (x + lx * 1.5, y, h + 2.0), 0.8, rnd.choice(("war_red", "war_red2", "rust", "orange2")), 0.5)
    m.soft = False
    return m


def stubble(k):
    """The same, cut: short straw in lines, a sheaf now and then."""
    m = Model(STEP + 2, 18, 15)
    rnd = random.Random(70 + k)
    m.box(-16, -7, 0, 16, 7, 0.6, "ter_dirt2")
    for y in np.arange(-6, 7, 3.0):
        for x in np.arange(-16, 16, 1.4):
            m.bar((x, y + rnd.uniform(-0.5, 0.5), 0), (x + 0.2, y, rnd.uniform(1.4, 2.6)), 0.45, rnd.choice(("ochre", "ochre2")))
    if k == 1:
        for i in range(26):                                   # a stook
            a = i * 2.4
            r = 3.4 * math.sqrt(i / 26.0) + 0.6
            m.bar((math.cos(a) * r * 1.2, math.sin(a) * r, 0), (math.cos(a) * r * 0.5, math.sin(a) * r * 0.4, 9), 0.7, "ochre" if i % 3 else "ochre2")
            m.dot(math.cos(a) * r * 0.9, math.sin(a) * r * 0.7, 10.6, "war_red2" if i % 2 else "rust", 1.1)
    m.soft = False
    return m


def gaspipe():
    """Bellows' pipe: copper, a flange to a piece, wrapped where it once leaked."""
    m = Model(STEP, 14, 13)
    rod(m, (-16, 0, 6), (16, 0, 6), 3.6, "copper")
    rod(m, (-15.6, 0, 6), (-13, 0, 6), 4.7, "brass")
    for i in range(6):
        a = math.tau * i / 6
        m.dot(-12.6, math.cos(a) * 4, 6 + math.sin(a) * 4, "opt_iron", 0.6)
    rod(m, (2, 0, 6), (7, 0, 6), 4.0, "fabric_oat")
    rod(m, (4, 0, 6), (5, 0, 6), 4.3, "bark2")
    m.box(-1.5, -4, 0, 1.5, 4, 3, "opt_iron2")
    return m


TOWNS = {f.__name__: f for f in (halo, vesper, lyceum, coffer, redmarch, bellows, coldwake, lamplight, carapace)}
MARKS = {"suntower": (suntower, 1), "belltower": (belltower, 4), "observatory": (observatory, 1), "vault": (vaultdoor, 1), "windmill": (windmill, 3),
         "bellows": (bellowspair, 4), "flare": (flare, 3), "trawler": (trawler, 1), "icehut": (icehut, 1), "lantern": (lantern, 1), "greatshell": (greatshell, 1)}
PIECES = {"mirror": (mirror, 8), "platelip": (platelip, 3), "grain": (grain, 3), "stubble": (stubble, 3), "lamppost": (lambda _i: post(), 1), "gaspipe": (lambda _i: gaspipe(), 1)}

# Too tall and wide for one picture (finer.MAX_SHEET): cut at this height, the upper
# part is `<name>_top`. Kit.mark() puts it back with {"top": the same height}.
CUT = {"suntower": 46, "belltower": 45, "observatory": 28, "vault": 24, "windmill": 34, "bellows": 22, "trawler": 23, "lantern": 40, "greatshell": 23}


def halves(m, z):
    """The model below z and the model above it."""
    m.soften()
    out = []
    for part in (m.g[:, :, :z * 2], m.g[:, :, z * 2:]):
        h = Model(m.sx / 2, m.sy / 2, part.shape[2] / 2)
        h.g = part.copy()
        h.soft = False
        out.append(h)
    return out


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = []
    for n, fn in TOWNS.items():
        todo += [(n, "vx_oh_%s_%d" % (n, v), fn, v) for v in range(2)]
    for pre, table in (("vx_om_", MARKS), ("vx_ob_", PIECES)):
        for n, (fn, frames) in table.items():
            todo += [(n, pre + n + ("_%d" % i if frames > 1 else ""), fn, i) for i in range(frames)]
    for n, name, fn, i in todo:
        if not want or n in want or name in want:
            m = fn(i)
            if name.startswith("vx_om_") and n in CUT:
                m, top = halves(m, CUT[n])
                top.export(name.replace(n, n + "_top"), blend=False, preview=False)
                if n == "observatory":
                    halves(fn(1), CUT[n])[1].export(name + "_shut_top", blend=False, preview=False)
            m.export(name, blend=False, preview=False)
            print("built", name, flush=True)


if __name__ == "__main__":
    main()
