"""Where the people of each planet outpost live (`vx_oh_<town>_0`, `_1`): two
houses a town, built from what the land has, so no two outposts share a roof.

    python3 outpost_homes.py [town ...]     then import in Godot

The town names are those of `godot/src/planets/towns/` (which stands them).
Also the smith's hut of an outpost without a gun hall (`vx_oh_smith`).
Finished houses keep to 64 x 34 voxels, south face at about y = -12.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3
from flora import prism
from settlement import dome, door, footing, pane, patch, shell

Model = V.Model


def snow(m, z, seed, cut=0.4, mats=("helix_white2", "white2")):
    """Lying on every flat top above z."""
    on = m.g > 0
    top = on & ~np.roll(on, -1, axis=2)
    _X, _Y, Z = m._grid()
    n = noise3(m.g.shape, 6.0, seed)
    m.fill(top & (Z > z) & (n > cut), mats[0])
    m.fill(top & (Z > z) & (n > 0.62), mats[1])


def gable(m, x0, x1, y0, y1, z, rise, mats, over=2.0):
    """A pitched roof, ridge along x, in courses."""
    n = int(rise)
    d = (y1 - y0 + over * 2) / 2.0 / (n + 0.6)
    for i in range(n):
        m.box(x0 - over, y0 - over + d * i, z + i, x1 + over, y1 + over - d * i, z + i + 1, mats[i % len(mats)])


def planks(m, x0, x1, y, z0, z1, mat="bark2", step=3):
    for x in range(int(x0), int(x1), step):
        m.box(x, y - 0.2, z0, x + 0.5, y + 0.5, z1, mat)


# ---------------------------------------------------------------- the towns


def vulcan(v):
    m = Model(66, 38, 38)
    if v == 0:                                               # half sunk in the slope, iron over basalt
        m.block(-28, -10, 0, 28, 14, 11, "ter_basalt", 1.5)
        footing(m, (np.abs(m._grid()[0][:, :, 0]) < 29) & (np.abs(m._grid()[1][:, :, 0] - 2) < 13), 3, 4)
        shell(m, -30, 30, 2, 15, 10, ("opt_iron", "gunmetal", "rusty", "opt_iron2"), 4, 10.0, 10)
        for x in (-20, 20):
            m.block(x - 3, 4, 14, x + 3, 10, 30, "rock2", 1)
            m.box(x - 1.6, 5.5, 29, x + 1.6, 8.5, 30.4, "ember")
        door(m, 0, -10, 9, 10, "opt_iron")
        for x in (-19, -11, 11, 19):
            pane(m, x, -10, 4, 4, 4)
        m.box(-29, -11.4, 0.6, 29, -10.6, 1.4, "ember")       # the warm drain
    else:                                                    # a tower of slag brick
        for i, (w, d) in enumerate(((17, 13), (15, 11.5), (12, 10))):
            m.block(-w, -d + 2, i * 10, w, d + 2, i * 10 + 10, ("rock2", "ter_basalt", "rusty")[i], 1)
            for z in range(3):
                m.fill((m.g > 0) & (np.abs(m._grid()[2] - (i * 10 + 1.5 + z * 3.2)) < 0.4), "grime", only_solid=True)
            m.box(-w - 1, -d + 1, i * 10 + 9, w + 1, d + 3, i * 10 + 10, "opt_iron")
        door(m, -6, -11, 8, 9, "opt_iron")
        pane(m, 6, -11, 3.5, 5, 4)
        pane(m, -4, -9.5, 13, 5, 4)
        pane(m, 5, -9.5, 13, 5, 4)
        pane(m, 0, -8, 23, 9, 4)
        m.bar((18, 4, 0), (18, 4, 30), 2, "copper")
        m.bar((18, 4, 30), (12, 4, 33), 2, "copper")
        m.block(-20, -8, 0, -17, 8, 5, "rusty", 0.5)
    return m


def hoarfrost(v):
    m = Model(66, 40, 34)
    if v == 0:                                               # snow houses, grown together
        dome(m, -9, 3, 16, 19, ("rock_ice", "helix_white2", "white2"), 5, wall=3)
        dome(m, 14, 4, 11, 13, ("helix_white2", "rock_ice", "white2"), 6, wall=2)
        m.block(-15, -18, 0, -3, -8, 11, "rock_ice", 3)
        door(m, -9, -18, 7, 9, "war_red")
        pane(m, 14, -6.4, 3.5, 5, 4)
        m.block(3, 8, 10, 7, 12, 24, "opt_iron", 0.5)
        m.dot(5, 10, 24.5, "ember", 1.4)
        for i in range(5):
            m.bar((24 + i * 1.6, 0, 0), (25 + i * 1.6, 3, 15), 0.6, "wood_warm2")     # skis and poles
    else:                                                    # a cabin on runners: it moves when the ice does
        for y in (-9, 11):
            m.bar((-27, y, 1), (24, y, 1), 1.2, "opt_iron2")
            m.bar((24, y, 1), (30, y, 6), 1.2, "opt_iron2")
            for x in (-18, 0, 18):
                m.bar((x, y, 1), (x, y, 6), 1, "opt_iron2")
        m.block(-25, -11, 5, 23, 13, 20, "war_red", 1.5)
        planks(m, -24, 23, -11, 6, 19, "war_red2")
        m.box(-25.4, -11.4, 11, 23.4, -10.8, 12, "white2")
        gable(m, -25, 23, -11, 13, 20, 8, ("gunmetal", "opt_iron"), 3)
        door(m, 14, -11, 8, 17, "ivory")
        m.box(9, -16, 0, 19, -11, 5, "wood_warm2")
        for x in (-17, -4):
            pane(m, x, -11, 10, 7, 5)
        m.block(-16, 3, 25, -12, 7, 34, "opt_iron", 0.5)
    snow(m, 9, 20 + v, 0.36 if v else 0.55)
    return m


def tradewind(v):
    m = Model(66, 44, 34)
    for x in (-24, -8, 8, 24):                               # on stilts
        for y in (-10, 12):
            m.bar((x, y, 0), (x, y, 8), 1.2, "bark2")
    m.box(-28, -17, 7, 28, 15, 8.6, "wood_warm2")
    planks(m, -28, 28, -17, 7, 8.6)
    for x in range(-28, 29, 7):
        m.bar((x, -16.6, 8), (x, -16.6, 12.4), 0.4, "bark2")
    m.bar((-28, -16.6, 12.4), (8, -16.6, 12.4), 0.4, "brass")
    if v == 0:                                               # painted boards under a palm roof
        m.block(-22, -9, 8, 22, 13, 20, "teal", 1)
        planks(m, -22, 22, -9, 9, 20, "white2", 6)
        gable(m, -22, 22, -9, 13, 20, 10, ("ochre", "bark", "ochre", "wood_warm"), 4)
        door(m, 0, -9, 8, 18, "ivory")
        for x in (-13, 13):
            pane(m, x, -9, 12, 7, 5)
    else:                                                    # a boat turned over
        X, Y, Z = m._grid()
        w = 13 * np.sqrt(np.maximum(0, 1 - (X / 27.0) ** 2))
        on = (np.abs(X) < 27) & (Z >= 8) & (((Y - 2) / np.maximum(w, 0.1)) ** 2 + ((Z - 8) / 17.0) ** 2 < 1)
        m.fill(on, "war_red")
        m.fill(on & (Z < 16), "ivory")
        m.fill(on & (np.mod(Z, 3) < 0.5), "bark2")
        m.fill((np.abs(Y - 2) < 1) & (np.abs(X) < 26) & (Z > 8) & (Z < 8 + 18.2 * np.sqrt(np.maximum(0, 1 - (X / 27.0) ** 2))), "wood_warm2")
        door(m, -4, -11, 8, 17, "blue2")
        pane(m, 8, -10.4, 11, 6, 4)
        pane(m, -15, -9, 11, 5, 4)
        m.bar((18, 4, 8), (18, 4, 30), 0.7, "bark2")
        m.box(18.5, 3.6, 23, 27, 4.4, 29, "ochre")
    m.dot(25, -16, 14, "lamp_amber", 1.4)
    for i in range(5):                                       # steps down
        m.box(12, -18 - i, 6 - i * 1.4, 22, -17 - i, 7.4 - i * 1.4, "wood_warm2")
    return m


def nyx(v):
    m = Model(66, 42, 30)
    X, Y, Z = m._grid()
    if v == 0:                                               # under a blanket of dust
        n = noise3(m.g.shape, 7.0, 9)
        on = ((X / 29) ** 2 + ((Y - 5) / 15) ** 2 + (Z / 14) ** 2) < 0.85 + n * 0.35
        patch(m, on, ("rock1", "rock2", "ter_gravel"), 9, 7.0)
        dome(m, -4, 3, 13, 22, ("white2", "white", "helix_white2"), 9, wall=6)
        m.block(-10, -17, 0, 2, -6, 14, "white2", 2)
        door(m, -4, -17, 8, 11, "opt_yellow")
        pane(m, 16, -9.5, 4, 8, 5)
        m.bar((18, 8, 8), (18, 8, 24), 0.6, "steel")
        m.dot(18, 8, 24.5, "lamp_red", 1)
    else:                                                    # a long can with a sun sail
        shell(m, -26, 26, 2, 12, 17, ("white2", "white", "steel", "white2"), 12, 9.0, 3)
        m.block(-24, -9, 0, 24, 13, 3, "gunmetal", 0.5)
        for x in (-16, 0, 16):
            m.cylinder((x, -9.4, 9), 3.6, 3, "y", "opt_iron")
            m.cylinder((x, -10.6, 9), 2.5, 1.6, "y", "window")
        m.block(24, -6, 0, 31, 9, 13, "opt_yellow", 1.5)
        m.box(31, -3, 1, 31.8, 6, 11, "dark")
        for i in range(3):
            m.box(-24 + i * 14, 0, 21, -12 + i * 14, 12, 22, "corv_navy")
            m.box(-24 + i * 14, 5.6, 22, -12 + i * 14, 6.2, 22.4, "steel")
    return m


def helios(v):
    m = Model(68, 42, 36)
    if v == 0:                                               # boxes that came down full and stayed
        for x0, x1, y0, z, mat in ((-28, 14, -10, 0, "opt_yellow2"), (-14, 28, -7, 13, "rusty")):
            m.block(x0, y0, z, x1, y0 + 21, z + 13, mat, 0.6)
            for x in np.arange(x0 + 1.5, x1 - 1, 2.4):
                m.box(x, y0 - 0.3, z + 1.4, x + 0.8, y0 + 0.4, z + 11.6, "gunmetal2")
            m.box(x0, y0 - 0.4, z + 12, x1, y0 + 0.2, z + 13, "opt_iron")
        door(m, -20, -10, 8, 10, "opt_iron")
        pane(m, -7, -10, 4, 8, 5)
        pane(m, 2, -7, 17, 8, 5)
        door_x = 20
        m.box(door_x - 4, -7.6, 13, door_x + 4, -6.6, 23, "ivory")
        for i in range(9):                                   # outside stair
            m.box(14 + i * 1.5, -13, i * 1.5, 16 + i * 1.5, -8, i * 1.5 + 1, "steel2")
        m.box(14, -13, 12, 29, -7, 13, "steel2")
        m.bar((29, -13, 13), (29, -13, 18), 0.4, "opt_yellow")
        m.bar((15, -13, 18), (29, -13, 18), 0.4, "opt_yellow")
        m.cylinder((-20, 2, 18), 5, 8, "z", "steel2")
    else:                                                    # a tin shed with a porch
        m.block(-26, -8, 0, 26, 15, 15, "rusty", 0.5)
        for x in range(-25, 26, 3):
            m.box(x, -8.3, 0, x + 1, -7.6, 15, "copper" if x % 2 else "steel2")
        for i in range(12):                                  # one long slope
            m.box(-28, -11 + i * 2.4, 20.5 - i * 0.5, 28, -8.4 + i * 2.4, 21.7 - i * 0.5, "steel2" if i % 3 else "rusty")
        m.block(-26, -8, 15, 26, 0, 20, "wood_warm2", 0.5)
        for x in (-26, -9, 9, 26):
            m.bar((x, -10, 0), (x, -10, 20), 0.8, "opt_yellow2")
        m.box(-27, -15, 0, 27, -8, 1.4, "wood_warm2")
        door(m, -14, -8, 8, 10, "opt_yellow")
        pane(m, 2, -8, 4, 8, 5)
        pane(m, 15, -8, 4, 8, 5)
        m.box(-3, -14, 1, 6, -10.5, 4, "wood_warm2")
        m.block(16, 6, 20, 20, 10, 31, "opt_iron", 0.5)
    return m


def amethyst(v):
    m = Model(66, 42, 38)
    X, Y, Z = m._grid()
    gem = ("umbra_violet", "liq_violet", "blue2", "heat_blue")
    if v == 0:                                               # a cracked stone, lived in
        n = noise3(m.g.shape, 7.0, 31)
        d = ((X / 25) ** 2 + ((Y - 3) / 15) ** 2 + ((Z - 6) / 20) ** 2)
        patch(m, d < 0.8 + n * 0.4, ("rock3", "rock2", "rock4"), 31, 6.0)
        cut = ((X - 2) / 16) ** 2 + ((Z - 8) / 13) ** 2
        m.fill((cut < 1) & (Y < -4), 0)
        ring_ = (cut < 1) & (Y > -5) & (Y < -2) & (m.g > 0)
        m.fill(ring_, "umbra_violet")
        m.fill(ring_ & (cut < 0.72), "wood_warm2")
        m.fill((cut > 1) & (cut < 1.18) & (Y < -4) & (m.g > 0), "liq_violet")
        door(m, 2, -4, 8, 11, "ivory")
        for x in (-6, 10):
            pane(m, x, -4, 4, 4, 5)
        for x, y, h in ((-8, 4, 14), (6, 6, 18), (14, 3, 10)):
            prism(m, (x, y, 18), (x * 0.02, 0, 1), h, 2.6, gem)
    else:                                                    # white walls, roof of cut crystal
        m.block(-24, -9, 0, 24, 13, 14, "white2", 2)
        m.box(-24.4, -9.4, 0, 24.4, 13.4, 2.4, "rock3")
        for i, x in enumerate(range(-22, 23, 9)):
            prism(m, (x, 14, 13), (0, -1, 0.32), 27, 5.2, gem if i % 2 else (gem[1], gem[0], gem[2], gem[3]))
        door(m, -12, -9, 8, 11, "umbra_violet")
        pane(m, 2, -9, 4.5, 9, 5)
        pane(m, 15, -9, 4.5, 6, 5)
    return m


def ashfall(v):
    m = Model(66, 44, 34)
    if v == 0:                                               # mud domes round a doorstep
        for cx, cy, r, h, s in ((-13, 4, 14, 24, 3), (12, 6, 12, 18, 4), (27, 3, 5, 9, 5)):
            dome(m, cx, cy, r, h, ("ochre", "ivory2", "ochre"), s, wall=5, panes=5)
        door(m, -13, -9.4, 8, 12, "blue2")
        pane(m, 12, -5.4, 5, 5, 5)
        for i in range(5):                                   # poles that hold the mud
            a = i * math.tau / 5
            m.bar((-13 + math.cos(a) * 9, 4 + math.sin(a) * 9, 17), (-13 + math.cos(a) * 14, 4 + math.sin(a) * 14, 19), 0.5, "bark2")
        for y in range(-18, -6):                             # shade cloth
            m.box(2, y, 12 + (y + 18) * 0.25, 22, y + 1, 12.8 + (y + 18) * 0.25, "war_red" if (y // 3) % 2 else "ivory")
        for x in (3, 21):
            m.bar((x, -17.5, 0), (x, -17.5, 12), 0.6, "bark2")
        m.box(6, -14, 0, 17, -10, 3.4, "wood_warm2")
    else:                                                    # flat roofs, one above the other
        m.block(-26, -10, 0, 16, 14, 14, "ivory2", 1.5)
        m.block(-24, -2, 14, -2, 14, 25, "ochre", 1.5)
        m.block(16, -6, 0, 27, 14, 7, "ochre", 1.5)
        for x in range(-24, 16, 5):                          # beam ends
            m.box(x, -11.6, 11, x + 1.6, -10, 12.6, "bark2")
        for y0, z, x0, x1 in ((-10, 14, -1, 16), (-2, 25, -24, -2)):
            m.box(x0, y0, z, x1, y0 + 1.4, z + 2, "ivory2")
        door(m, -14, -10, 8, 11, "teal")
        pane(m, 0, -10, 4, 6, 5)
        pane(m, 9, -10, 4, 6, 5)
        pane(m, -13, -2, 17, 8, 5)
        for i in range(8):
            m.box(4 + i * 1.6, 3, i * 1.75, 6 + i * 1.6, 9, i * 1.75 + 1, "ochre")
        for i, x in enumerate((3, 7, 11)):
            m.dot(x, 4, 16, ("copper", "rusty", "brass")[i], 2.0)
        m.dot(22, 4, 8, "leaf2", 3.4)
    return m


def oblivion(v):
    m = Model(66, 46, 36)
    X, Y, Z = m._grid()
    if v == 0:                                               # a cap as wide as the house is high
        d = np.hypot(X, Y - 2)
        n = noise3(m.g.shape, 5.0, 41)
        m.fill((d < 12.5 + np.exp(-Z / 3) * 2) & (Z < 23), "ivory2")
        m.fill((d < 13) & (Z < 23) & (np.sin(np.arctan2(Y - 2, X) * 18) > 0.8), "wood_warm")
        cap = ((np.hypot(X, (Y - 5) * 1.25) / 22) ** 2 + ((Z - 21) / 12) ** 2 < 1) & (Z >= 21)
        patch(m, cap, ("umbra_violet", "liq_violet", "umbra_violet"), 42, 7.0)
        m.fill(cap & (n > 0.66) & (Z > 24), "ivory")
        m.fill(cap & (Z < 22.5), "ivory2")
        m.fill(cap & (Z < 22) & (np.mod(np.arctan2(Y - 2, X) * 12, 1) < 0.3), "lamp_amber")
        door(m, 0, -10, 8, 11, "leaf2")
        pane(m, -9, -6.8, 5, 4, 5)
        pane(m, 9, -6.8, 5, 4, 5)
        for x, y, h in ((-20, -8, 9), (22, -6, 7), (17, -13, 5)):
            m.bar((x, y, 0), (x, y, h), 1.2, "ivory2")
            m.ellipsoid((x, y, h), (4.6, 4.2, 2.6), "liq_violet")
    else:                                                    # logs under moss, roots over the roof
        for i in range(6):
            for y in (-9, 13):
                m.cylinder((0, y, 1.6 + i * 2.5), 1.5, 50, "x", "bark" if i % 2 else "wood_warm2")
        m.block(-23, -8, 0, 23, 12, 15, "bark2", 0.5)
        gable(m, -24, 24, -9, 13, 15, 9, ("ter_moss", "leaf2", "leaf1"), 3)
        on = (m.g > 0) & (Z > 15) & (noise3(m.g.shape, 4.0, 44) > 0.68)
        m.fill(on, "liq_lit")
        door(m, 8, -10, 8, 11, "wood_warm")
        pane(m, -6, -10, 5, 7, 5)
        pane(m, -17, -10, 5, 6, 5)
        for x in (-20, 2, 19):
            for i in range(9):
                k = i / 8.0
                m.dot(x + math.sin(i) * 1.6, 17 - 30 * k, 25 - abs(k - 0.4) * 17, "bark", 1.5)
        m.block(-12, 6, 20, -7, 11, 32, "rock2", 1)
    return m


def oathstone(v):
    m = Model(66, 42, 34)
    if v == 0:                                               # a war tent of hide and iron
        X, Y, Z = m._grid()
        d = np.hypot(X, (Y - 3) * 1.45)
        r = 24 - np.maximum(Z - 9, 0) * 1.35
        on = (d < r) & (Z < 24)
        patch(m, on, ("bark", "wood_warm2", "ochre"), 51, 8.0)
        m.fill(on & (np.abs(np.mod(np.arctan2((Y - 3) * 1.45, X) * 8 / math.pi, 1) - 0.5) < 0.08) & (d > r - 1.4), "opt_iron")
        m.fill(on & (np.abs(Z - 9) < 0.8) & (d > r - 1.4), "war_red")
        for i in range(5):
            a = i * math.tau / 5
            m.bar((math.cos(a) * 3, 3 + math.sin(a) * 2, 22), (math.cos(a) * 7, 3 + math.sin(a) * 5, 32), 0.6, "bark2")
        door(m, 0, -12, 9, 11, "war_red")
        for x in (-19, 19):
            m.bar((x, -11, 0), (x, -11, 25), 0.7, "bark2")
            m.box(x - 3.6, -11.8, 13, x + 3.6, -11, 25, "banner")
            m.box(x - 3.6, -12, 18, x + 3.6, -11.2, 20.5, "ochre")
    else:                                                    # a front of ship plate on a rock room
        X, Y, Z = m._grid()
        n = noise3(m.g.shape, 7.0, 54)
        patch(m, ((X / 30) ** 2 + ((Y - 8) / 14) ** 2 + (Z / 24) ** 2) < 0.8 + n * 0.4, ("rock1", "rock2", "rock4"), 54, 7.0)
        rnd = random.Random(5)
        for x in range(-21, 21, 7):
            for z in (0, 7, 14):
                m.block(x, -10 + rnd.uniform(-0.6, 0.6), z, x + 6.6, 2, z + 6.6, rnd.choice(("rusty", "gunmetal", "war_red2", "steel2", "opt_iron")), 0.5)
                m.dot(x + 1, -10.8, z + 5.6, "steel", 0.5)
        m.box(-23, -13, 20, 23, 2, 21.4, "opt_iron")
        door(m, -4, -11, 9, 12, "opt_yellow2")
        pane(m, 10, -11, 9, 8, 5)
        pane(m, -16, -11, 9, 5, 5)
        m.bar((16, -2, 21), (16, -2, 30), 1.6, "copper")
        for i in range(4):
            m.dot(-20 + i * 2, -10, 23.5, "ivory", 1.6)
    return m


def smith(_v=0):
    """The local workshop where there is no gun hall: an open forge under a tin roof."""
    m = Model(68, 44, 34)
    m.box(-30, -14, 0, 30, 16, 1.6, "rock4")
    m.block(-30, 12, 1, 30, 16, 20, "rock2", 0.5)
    m.block(-30, -6, 1, -26, 14, 20, "rock2", 0.5)
    m.block(-24, 1, 1, -8, 12, 12, "rock3", 1)                 # the hearth and its hood
    m.sink(-21, -11, 3, 9, 1, 6, "ember")
    m.box(-19, 1.5, 3, -13, 5, 5, "molten")
    m.block(-21, 3, 12, -11, 12, 32, "rusty", 1)
    for i in range(7):                                         # high in front, so you see in
        for x0, x1 in ((-32, -22), (-10, 32)):
            m.box(x0, -1 + i * 2.8, 26 - i * 0.8, x1, 2 + i * 2.8, 27.2 - i * 0.8, "steel2" if i % 3 else "rusty")
    for x in (-28, 28):
        m.bar((x, 0, 1), (x, 0, 26), 1.2, "opt_iron")
    m.block(0, 8, 1, 28, 12, 8, "wood_warm2", 0.5)             # the bench, guns on the wall over it
    for i in range(5):
        m.box(2 + i * 5.4, 11.2, 11 + (i % 2) * 3, 6 + i * 5.4, 12.2, 12.2 + (i % 2) * 3, "gunmetal")
        m.box(2 + i * 5.4, 11.2, 9.8 + (i % 2) * 3, 3 + i * 5.4, 12.2, 11 + (i % 2) * 3, "wood_warm2")
    m.block(-2, -5, 1, 5, -1, 4, "bark", 0.5)                 # anvil on its block
    m.block(-4, -5, 4, 8, -1, 6.4, "steel", 0.5)
    m.dot(20, 0, 24, "lamp_amber", 1.5)
    return m


TOWNS = {f.__name__: f for f in (vulcan, hoarfrost, tradewind, nyx, helios, amethyst, ashfall, oblivion, oathstone)}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in TOWNS.items():
        if want and n not in want:
            continue
        for v in range(2):
            fn(v).export("vx_oh_%s_%d" % (n, v), blend=False, preview=False)
        print("built", n, flush=True)
    if not want or "smith" in want:
        smith().export("vx_oh_smith", blend=False, preview=False)


if __name__ == "__main__":
    main()
