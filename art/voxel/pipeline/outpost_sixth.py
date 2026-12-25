"""Seven more working outposts, as outpost_fifth.py: two houses each (`vx_oh_<town>_0`, `_1`),
the works (`vx_om_*`) and what the trade leaves lying about (`vx_ob_*`).

    scoria      a stone quarry              emberlode   power from hot ground
    soot        charcoal burners            weld        chain and anchor smiths
    hullmark    a freight yard              echo        a relay station
    shard       a vineyard

    python3 outpost_sixth.py [name ...]     then import in Godot

The plans are in godot/src/planets/towns/makers.gd.
"""
import math
import random

import numpy as np

import outpost_fifth
from finer import V, noise3
from outpost_fifth import ONE, ladder, lean, railing, weather
from outpost_homes import gable, planks, snow
from outpost_marks import lattice, ring
from outpost_second import courses, drum, flue, lamp, ribs, rod
from outpost_third import hip, vault
from settlement import door, pane, patch

Model = V.Model


def masonry(m, x0, y0, z0, x1, y1, z1, mats, seed, w=6.0, h=3.0, joint=None):
    """Laid stone: courses of blocks in three tones, half a block over from row to row."""
    X, Y, Z = m._grid()
    on = (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1) & (Z >= z0) & (Z <= z1)
    row = np.floor((Z - z0) / h)
    along = X + Y + w * 0.5 * np.mod(row, 2)
    tone = np.mod(np.sin(row * 12.9 + np.floor(along / w) * 78.2 + seed) * 437.5, 1)
    m.fill(on, mats[0])
    m.fill(on & (tone < 0.33), mats[1])
    m.fill(on & (tone > 0.78), mats[2])
    if joint:
        m.fill(on & ((np.mod(Z - z0, h) < 0.5) | (np.mod(along, w) < 0.5)), joint)


def tyre(m, x, y, r=3.0, w=1.6):
    rod(m, (x, y - w, r), (x, y + w, r), r, "opt_iron2")
    rod(m, (x, y - w - 0.4, r), (x, y - w, r), r * 0.45, "steel")


BASALT = ("rock3", "rock2", "rock4")
BRICK = ("rust2", "rusty", "red_dark")

# ------------------------------------------------------------------ houses


def scoria(v):
    """Quarrymen: they build out of what the saw spoils, and lay it well."""
    m = Model(66, 40, 36)
    if v == 0:
        masonry(m, -25, -8, 0, 25, 13, 13, ("ter_conc2", "rock4", "ter_conc"), 1, 7, 3.2, "rock3")
        masonry(m, -26, -9, 0, 26, 14, 2.6, BASALT, 2, 8, 2.6)
        gable(m, -25, 25, -8, 13, 13, 8, ("opt_iron", "gunmetal", "opt_iron", "hdeck3"), 2.2)
        door(m, -4, -8, 8, 9.5, "war_red2")
        for x in (-17, 8, 18):
            pane(m, x, -8, 4.4, 6, 5)
            m.box(x - 5, -9, 10.4, x + 5, -7.6, 12, "stencil")            # a dressed lintel
        m.box(-9.6, -9.2, 10.8, 1.6, -7.6, 12.6, "stencil")
        masonry(m, 13, 3, 14, 19, 8, 27, BASALT, 3, 3, 2)
        for i in range(3):
            m.block(-24 + i * 5.4, -14, 0, -19.4 + i * 5.4, -10, 3 - i % 2, "ter_conc", 0.5)
    else:
        masonry(m, -20, -8, 0, 6, 13, 20, ("ter_conc2", "rock4", "ter_conc"), 4, 7, 3.2, "rock3")
        masonry(m, -21, -9, 0, 7, 14, 2.6, BASALT, 5, 8, 2.6)
        gable(m, -20, 6, -8, 13, 20, 8, ("opt_iron", "hdeck3", "gunmetal"), 2.2)
        door(m, -13, -8, 8, 9.5, "blue2")
        pane(m, 0, -8, 4, 6, 5)
        for x in (-13, 0):
            pane(m, x, -8, 13.6, 6, 4)
        masonry(m, 6, -4, 0, 27, 12, 8, BASALT, 6, 6, 2.6)                 # a yard shed with a stone front
        lean(m, 6, 28.6, -7, 13, 8, 13, ("rusty", "rust2", "opt_iron"))
        m.box(10, -5, 0, 23, -3, 7, "bark2")
        for x in (10, 14.4, 18.8):
            m.box(x, -5.4, 0, x + 3.8, -4.6, 6.6, "wood_warm2")
        masonry(m, -5, 5, 21, 1, 10, 33, BASALT, 7, 3, 2)
    return m


def emberlode(v):
    """Steam hands: round-shouldered brick, pipes in at one side, never a cold floor."""
    m = Model(66, 40, 34)
    X, Y, Z = m._grid()
    if v == 0:
        masonry(m, -25, -8, 0, 25, 13, 11, BRICK, 11, 4, 2, "rock3")
        on = vault(m, -26, 26, 2.5, 12, 11, 9, "hdeck3")
        m.fill(on & (np.mod(X, 6.5) < 0.8), "opt_iron")
        weather(m, "hdeck", 701, 0.62, on=("hdeck3",))
        for s in (-1, 1):
            door(m, s * 5.4, -8, 7, 9, "opt_yellow2")
            pane(m, s * 18, -8, 4, 7, 4.6)
        rod(m, (-29, -10, 3), (-10.6, -10, 3), 1.3, "copper")               # the heating
        rod(m, (-29, -10, 3), (-29, -10, 13), 1.3, "copper")
        rod(m, (-29, -10, 13), (-29, 2, 13), 1.3, "copper")
        rod(m, (-29, 2, 13), (-24, 2, 13), 1.3, "copper")
        m.dot(-29, -11.6, 8, "war_red", 1.7)
        drum(m, 14, 3, 18, 25, 2.2, "opt_iron")
        drum(m, 14, 3, 24, 25.4, 3.0, "rust2")
    else:
        masonry(m, -22, -8, 0, 4, 13, 18, BRICK, 12, 4, 2, "rock3")
        on = vault(m, -23, 5, 2.5, 12, 18, 8, "hdeck3")
        m.fill(on & (np.mod(X, 6.5) < 0.8), "opt_iron")
        weather(m, "hdeck", 702, 0.62, on=("hdeck3",))
        door(m, -15, -8, 7, 9, "teal2")
        pane(m, -3, -8, 4, 7, 4.6)
        for x in (-15, -3):
            pane(m, x, -8, 12, 6, 4.4)
        rod(m, (17, 3, 0.5), (17, 3, 11), 7.6, "steel2")                    # its own hot tank
        for z in (2, 6, 10):
            rod(m, (17, 3, z), (17, 3, z + 0.8), 8.0, "opt_iron")
        m.ellipsoid((17, 3, 11), (7.4, 7.4, 3.4), "steel2")
        rod(m, (4, 3, 8), (10, 3, 8), 1.4, "copper")
        rod(m, (12, -7, 2.4), (28, -7, 2.4), 1.3, "copper")
        m.dot(20, -8.6, 2.6, "war_red", 1.6)
        drum(m, -8, 3, 25, 31, 2.0, "opt_iron")
    return m


def soot(v):
    """Burners: split logs, everything tarred, a turf-banked chimney."""
    m = Model(66, 40, 36)
    X, Y, Z = m._grid()

    def logs(x0, y0, z0, x1, y1, z1):
        m.box(x0, y0, z0, x1, y1, z1, "bark2")
        for z in np.arange(z0 + 1.2, z1, 2.5):
            for y in (y0, y1):
                rod(m, (x0 - 1.6, y, z), (x1 + 1.6, y, z), 1.25, "bark" if int(z * 2) % 3 else "gb_hide2")
            for x in (x0, x1):
                rod(m, (x, y0 - 1.6, z), (x, y1 + 1.6, z), 1.25, "gb_hide")
    if v == 0:
        logs(-24, -7, 0, 24, 13, 13)
        gable(m, -24, 24, -7, 13, 13, 10, ("umbra_black2", "gb_hide", "opt_iron2"), 3)
        door(m, 5, -8.4, 8, 9, "rust2")
        for x in (-16, -6, 17):
            pane(m, x, -8.4, 4.4, 6, 4.6)
        masonry(m, -29, 0, 0, -24, 8, 27, BASALT, 21, 4, 2.4)
    else:
        logs(-20, -7, 0, 6, 13, 12)
        for i in range(11):                                                # the gable end to the front
            m.box(-21 + i * 1.3, -8, 12.4 + i, 7 - i * 1.3, 13, 13.4 + i, "gb_hide2" if i % 2 else "bark")
        for i in range(13):
            for s in (-1, 1):
                x = -7 + s * (17 - i * 1.32)
                m.box(min(x, x + s * 2), -11, 11.4 + i, max(x, x + s * 2), 15, 13.6 + i, "umbra_black2" if i % 2 else "opt_iron2")
        m.box(-8, -11, 23, -6, 15, 25.4, "gb_hide")
        door(m, -13, -8.4, 8, 9, "olive")
        pane(m, 0, -8.4, 4.4, 6, 4.6)
        pane(m, -7, -8, 14.6, 5, 4)
        for x in (11, 27):                                                  # a lean-to of split wood
            for y in (-6, 10):
                m.bar((x, y, 0), (x, y, 11 if y < 0 else 14), 0.9, "bark2")
        lean(m, 9, 29, -8, 12, 11, 15, ("umbra_black2", "gb_hide", "opt_iron2"))
        rnd = random.Random(703)
        for z in range(4):
            for i in range(6):
                rod(m, (12.6 + i * 2.6, -5, 1.4 + z * 2.4), (12.6 + i * 2.6, 6, 1.4 + z * 2.4), 1.2, rnd.choice(("bark", "wood_warm2", "gb_hide2")))
        flue(m, 0, 6, 16, 30, "rock3", 2.0)
    return m


def weld(v):
    """Smiths: black timber frame, brick between, a chain hung over the door."""
    m = Model(66, 40, 38)

    def frame(x0, x1, y, z0, z1, n):
        for x in np.linspace(x0, x1, n):
            m.box(x - 0.9, y - 0.8, z0, x + 0.9, y + 1, z1, "bark2")
        for z in (z0 + 0.6, z1 - 0.8):
            m.box(x0 - 0.9, y - 0.8, z - 0.8, x1 + 0.9, y + 1, z + 0.8, "bark2")
    if v == 0:
        masonry(m, -24, -8, 0, 24, 13, 14, BRICK, 31, 4, 2, "rock3")
        frame(-24, 24, -8, 0, 14, 7)
        gable(m, -24, 24, -8, 13, 14, 11, ("st_slate", "opt_iron", "st_ink2"), 2.4)
        door(m, 0, -8, 8, 9, "opt_iron")
        for x in (-20, -12, 12, 20):
            pane(m, x, -8, 4.4, 4.4, 5)
        for i in range(7):                                                  # links
            m.dot(-6 + i * 2, -9.6, 13 - (3 - abs(3 - i)) * 0.6, "steel" if i % 2 else "opt_iron", 0.9)
        masonry(m, 13, 4, 17, 20, 9, 32, BRICK, 32, 3, 2)
        m.box(12.4, 3.4, 30, 20.6, 9.6, 31, "rock3")
    else:
        masonry(m, -22, -6, 0, 4, 13, 11, BRICK, 33, 4, 2, "rock3")
        m.block(-23, -9, 11, 5, 13, 21, "fabric_oat2", 0.5)                  # an upper floor that leans out
        frame(-22, 4, -6, 0, 11, 4)
        frame(-23, 5, -9, 11, 21, 5)
        gable(m, -23, 5, -9, 13, 21, 10, ("st_slate", "opt_iron", "st_ink2"), 2.2)
        door(m, -14, -6, 8, 9, "opt_iron")
        pane(m, -2, -6, 4, 6, 4.4)
        for x in (-16, -2):
            pane(m, x, -9, 13.6, 6, 4.4)
        masonry(m, 5, -3, 0, 26, 12, 9, BRICK, 34, 4, 2, "rock3")            # a forge of their own
        lean(m, 5, 27.6, -6, 13, 9, 13.4, ("opt_iron", "gunmetal", "rusty"))
        m.box(10, -4, 0, 21, -2, 7.6, "opt_iron2")
        m.box(11, -4.4, 0, 20, -3, 6.6, "furnace")
        m.box(11, -4.8, 0, 20, -4, 2.4, "rock3")
        flue(m, 21, 7, 12, 27, "rust2", 2.0)
    return m


def hullmark(v):
    """Freight clerks and riggers: old containers, cut open, stacked and lived in."""
    m = Model(66, 40, 34)

    def can(x0, x1, y0, y1, z, mat, dark, h=11):
        m.box(x0, y0, z, x1, y1, z + h, mat)
        ribs(m, x0 + 1, x1 - 1, y0, z + 1.4, z + h - 1.2, dark, 2.6)
        for zz in (z, z + h - 1):
            m.box(x0 - 0.3, y0 - 0.6, zz, x1 + 0.3, y1 + 0.3, zz + 1.2, dark)
        for x in (x0, x1):
            m.box(x - 0.8, y0 - 0.7, z, x + 0.8, y0 + 0.8, z + h, dark)
    if v == 0:
        can(-26, 24, -7, 11, 1, "war_red", "war_red2")
        m.box(-27, -8, 0, 25, 12, 1.2, "ter_conc2")
        door(m, -14, -7, 8, 10, "ivory2")
        for x in (-2, 13):
            pane(m, x, -7, 4.6, 8, 5)
        lean(m, -21, -7, -13, -6.6, 11, 13, ("opt_iron", "gunmetal"), 4)
        for x in (-20, -8):
            m.bar((x, -12.4, 0), (x, -12.4, 11), 0.6, "opt_iron")
        m.block(12, 0, 12, 20, 7, 16, "steel2", 0.5)
        flue(m, -4, 4, 12, 21, "opt_iron", 1.5)
        for i in range(2):
            m.block(19 + i * 1, -13, i * 3.6, 26, -8.6, 3.4 + i * 3.6, ("wood_warm", "wood_warm2")[i], 0.5)
        snow(m, 11, 721, 0.44)
    else:
        can(-24, 8, -7, 11, 1, "blue", "blue2")
        can(-14, 24, -5, 11, 12.4, "opt_yellow", "opt_yellow2")
        m.box(-25, -8, 0, 9, 12, 1.2, "ter_conc2")
        for x in (12, 23):
            for y in (-4, 10):
                m.bar((x, y, 0), (x, y, 12.4), 1.2, "opt_iron")
        door(m, -17, -7, 8, 10, "ivory2")
        pane(m, -3, -7, 4.6, 8, 5)
        for x in (-6, 6, 17):
            pane(m, x, -5, 16, 6.4, 5)
        for i in range(8):                                                  # outside stair
            m.box(10 + i * 0.2, -9.6 + i * 0.1, i * 1.6, 15, -8 + i * 1.2, i * 1.6 + 1, "opt_iron")
        railing(m, 8, 24, -7.4, 12.4, "ivory2")
        m.box(8, -7.6, 11.6, 24, -5, 12.6, "opt_iron")
        flue(m, 19, 6, 23, 31, "opt_iron", 1.4)
        drum(m, 19, -1, 0, 6.4, 3, "teal2")
        snow(m, 11.4, 722, 0.44)
    return m


def echo(v):
    """Technicians: a clean prefabricated hut on short legs, every roof a shelf for aerials."""
    m = Model(66, 40, 38)
    X, Y, Z = m._grid()
    if v == 0:
        for x in (-22, -8, 8, 22):
            for y in (-6, 11):
                m.block(x - 1.6, y - 1.6, 0, x + 1.6, y + 1.6, 3, "opt_iron", 0.5)
        m.block(-26, -8, 3, 26, 13, 15, "vapour2", 2)
        m.box(-26.4, -8.4, 7.4, 26.4, 13.4, 8.6, "blue2")
        m.block(-25, -7, 15, 25, 12, 16.6, "steel2", 1)
        for x in (-13, 13):
            m.box(x - 0.4, -8.3, 3, x + 0.4, -7.8, 15, "steel2")
        door(m, 0, -8, 7, 12, "blue2")
        m.box(-5.4, -9.6, 0, 5.4, -7, 3, 0)
        for i in range(3):
            m.box(-4.4, -13 + i * 1.8, 0, 4.4, -8, 1 + i, "opt_iron")
        for x in (-19, 19):
            pane(m, x, -8, 6.4, 8, 5)
        for x, r in ((-17, 4.6), (-7, 3.2)):                                 # dishes
            m.bar((x, 4, 16), (x, 4, 20), 0.7, "opt_iron")
            d = np.sqrt((X - x) ** 2 + (Z - 22) ** 2)
            m.fill((d < r) & (np.abs(Y - (1.6 + d * d * 0.05 * -1 + r * 0.2)) < 0.9), "ivory")
            m.bar((x, 3, 22), (x, -2, 22), 0.4, "opt_iron")
        m.bar((14, 5, 16), (14, 5, 34), 0.6, "opt_iron")
        for z in (24, 27.6, 31):
            m.bar((9.6, 5, z), (18.4, 5, z), 0.4, "steel")
        m.dot(14, 5, 34.6, "lamp_red", 1.1)
        m.block(17, 2, 16.4, 23, 9, 20, "hdeck3", 0.5)
    else:
        for x in (-19, -4, 6):
            for y in (-6, 11):
                m.block(x - 1.6, y - 1.6, 0, x + 1.6, y + 1.6, 3, "opt_iron", 0.5)
        m.block(-22, -8, 3, 9, 13, 14, "vapour2", 2)
        m.block(-18, -5, 14, 5, 12, 24, "vapour2", 2)
        m.box(-22.4, -8.4, 7.4, 9.4, 13.4, 8.6, "teal2")
        m.block(-17, -4, 24, 4, 11, 25.6, "steel2", 1)
        door(m, -14, -8, 7, 12, "teal2")
        m.box(-19, -9.6, 0, -9, -7, 3, 0)
        for i in range(3):
            m.box(-18.4, -13 + i * 1.8, 0, -9.6, -8, 1 + i, "opt_iron")
        pane(m, 1, -8, 6.4, 8, 5)
        pane(m, -6.5, -5, 16.6, 14, 5)
        for x in (12, 20):                                                  # sun racks on the ground
            for i in range(10):
                m.box(x, -8 + i * 1.5, 3 + i * 0.9, x + 7, -6.4 + i * 1.5, 4 + i * 0.9, "solar" if i % 3 else "solar_line")
            m.bar((x + 3.4, 5, 0), (x + 3.4, 5, 11), 0.7, "opt_iron")
            m.bar((x + 3.4, -6, 0), (x + 3.4, -6, 4), 0.7, "opt_iron")
        m.ellipsoid((-6.5, 4, 28.6), (5, 5, 5), "ivory")                     # a radome
        m.bar((2, 9, 25), (2, 9, 35), 0.5, "opt_iron")
        m.dot(2, 9, 35.4, "lamp_red", 1.0)
    weather(m, "st_haze", 731 + v, 0.68, on=("vapour2",))
    return m


def shard(v):
    """Growers of wine: pale stone, clay tiles, shutters, a vine up the wall."""
    m = Model(66, 40, 36)
    X, Y, Z = m._grid()
    tiles = ("fabric_rust", "rust2", "fabric_rust", "rusty")
    if v == 0:
        masonry(m, -25, -8, 0, 25, 13, 14, ("fabric_oat", "fabric_oat2", "ivory2"), 41, 5, 2.6)
        gable(m, -25, 25, -8, 13, 14, 8, tiles, 2.6)
        m.fill(np.isin(m.g, [V.M[t] for t in tiles]) & (np.mod(X, 3) < 0.6), "red_dark")
        door(m, -8, -8, 8, 9.5, "oru_plum")
        for x in (-19, 5, 18):
            pane(m, x, -8, 4.6, 5, 5.4)
            for s in (-1, 1):
                a, b = sorted((x + s * 3.4, x + s * 6))
                m.box(a, -9, 4.2, b, -7.8, 10.6, "oru_indigo")
        vx = -8
        flue(m, 15, 6, 17, 28, "fabric_oat2", 2.0)
        rod(m, (22, -13, 3), (22, -8.8, 3), 3.0, "wood_warm")
        for y in (-12, -9.8):
            rod(m, (22, y, 3), (22, y + 0.6, 3), 3.2, "opt_iron")
    else:
        masonry(m, -21, -8, 0, 5, 13, 21, ("fabric_oat", "fabric_oat2", "ivory2"), 42, 5, 2.6)
        hip(m, -21, 5, -8, 13, 21, 7, tiles, 2.4)
        door(m, -14, -8, 8, 9.5, "oru_indigo")
        pane(m, -1, -8, 4.4, 5, 5.4)
        for x in (-14, -1):
            pane(m, x, -8, 14, 5, 4.8)
            for s in (-1, 1):
                a, b = sorted((x + s * 3.4, x + s * 6))
                m.box(a, -9, 13.6, b, -7.8, 19.4, "oru_plum")
        for x in (9, 27):                                                   # tables under the leaves
            for y in (-9, 9):
                m.bar((x, y, 0), (x, y, 11), 0.8, "bark2")
        for i in range(9):
            m.box(7, -10 + i * 2.4, 11, 29, -9.2 + i * 2.4, 12, "bark")
        k = (X > 6.4) & (X < 29.6) & (np.abs(Z - 12.6) < 1.5) & (np.abs(Y) < 10.5) & (noise3(m.g.shape, 2.6, 741) > 0.47)
        m.fill(k, "leaf2")
        m.fill(k & (noise3(m.g.shape, 2.0, 742) > 0.62), "oru_plum")
        m.box(13, -2, 4, 24, 3, 5, "wood_warm")
        for x in (14, 23):
            m.box(x - 0.6, -1, 0, x + 0.6, 2, 4, "bark2")
        vx = 5
    k = (np.abs(Y + 8.6) < 0.9) & (np.abs(X - vx - 7 + 0.6 * Z * (1 if v == 0 else 0.4)) < 3.6) & (Z < 13) & (noise3(m.g.shape, 2.4, 743 + v) > 0.5)
    m.fill(k, "leaf2")
    m.fill(k & (noise3(m.g.shape, 2.0, 745) > 0.62), "leaf3")
    return m


# --------------------------------------------------------- Scoria: the quarry


def sawhall(_s=0):
    """Scoria Outpost: a gang saw as wide as a house. A block goes in under the frame and comes out as slabs."""
    m = Model(118, 54, 60)
    X, Y, Z = m._grid()
    m.block(-55, -19, 0, 55, 22, 2, "ter_conc2", 1)
    masonry(m, -53, 14, 2, 53, 20, 24, BASALT, 51, 7, 3, "rock2")
    masonry(m, 20, -10, 2, 53, 20, 24, BASALT, 52, 7, 3, "rock2")            # the engine house
    for x in (-52, -29, -5, 18):                                           # an open front on steel legs
        lattice(m, x, -11, 1.6, 1.6, 2, 24, "opt_yellow2", 4, 0.5)
    m.box(-53, -12.4, 23, 54, -10, 26, "opt_yellow2")
    for x in np.arange(-52, 53, 5):
        m.box(x, -12.8, 23.6, x + 2.4, -12.2, 25.4, "opt_iron2")
    gable(m, -53, 53, -11, 20, 25.6, 13, ("rusty", "rust2", "opt_iron", "rusty"), 2.4)
    m.block(-34, 1, 36, 34, 8, 41, "opt_iron", 0.5)                          # roof light
    for x in range(-32, 33, 5):
        m.box(x, 0.4, 37, x + 3.4, 1.4, 40, "window_dim")
    gable(m, -34, 34, 1, 8, 41, 3, ("rusty", "rust2"), 1.6)
    for x in (-40, -17):                                                   # two saws
        for s in (-1, 1):
            m.box(x + s * 9 - 1, -6, 2, x + s * 9 + 1, 6, 21, "blue2")
        m.box(x - 10, -4, 19, x + 10, 4, 21.4, "blue2")
        m.block(x - 7, -6.6, 2, x + 7, 6, 12, "stencil", 0.5)
        for q in np.arange(-6, 7, 2.4):
            m.box(x + q, -7, 3, x + q + 0.6, 6.4, 19, "steel")
            m.box(x + q - 0.1, -7.4, 2.4, x + q + 0.7, -6.4, 12.2, 0)
        m.dot(x, -9, 22, "lamp_amber", 1.6)
    for x in (-48, -32, -25, -9):                                               # rails in from the yard
        m.box(x - 0.5, -26, 0, x + 0.5, 4, 1, "opt_iron")
    door(m, 29, -10, 9, 13, "opt_yellow2")
    for x in (40, 48):
        pane(m, x, -10, 8, 5, 7)
    rod(m, (45, 4, 30), (45, 4, 56), 3.0, "opt_iron2")
    rod(m, (45, 4, 53), (45, 4, 54.4), 3.6, "rust2")
    for i in range(5):                                                      # slabs leaning in their rack
        m.box(6 + i * 2.2, -19, 2, 7.4 + i * 2.2, -13, 13 - i * 0.6, ("stencil", "ter_conc")[i % 2])
    m.box(4, -19.6, 2, 17.4, -18.6, 4, "opt_iron")
    weather(m, "rust_streak", 751, 0.68, on=("rusty",))
    for x in (-54, 19, 54):
        lamp(m, x, -20, 17)
    return m


def derrick(_s=0):
    """A mast and a jib with a block in the slings."""
    m = Model(80, 34, 84)
    lattice(m, -16, 2, 3.4, 1.6, 2, 70, "opt_yellow2", 7, 0.6)
    masonry(m, -23, -5, 0, -9, 9, 4, BASALT, 53, 5, 2)
    tip = (28, 2, 62)
    for y, z in ((0.6, 0), (3.4, 0), (2, 2.6)):
        m.bar((-14, y, 12 + z), (tip[0], tip[1], tip[2] + z * 0.4), 0.7, "opt_yellow2")
    for i in range(1, 8):
        t = i / 8.0
        p = [-14 + 42 * t, 0, 12 + 50 * t]
        m.bar((p[0], 0.8, p[2]), (p[0], 3.2, p[2]), 0.4, "opt_iron")
        m.bar((p[0], 2, p[2] + 2.4), (p[0] + 4, 1, p[2] + 6), 0.4, "opt_iron")
    m.bar((-16, 2, 70), tip, 0.4, "steel")
    m.bar((-16, 2, 70), (-36, 8, 1), 0.4, "steel")
    m.bar((-16, 2, 70), (4, 14, 1), 0.4, "steel")
    m.bar(tip, (28, 2, 27), 0.4, "steel")
    m.block(26.4, 0.4, 25, 29.6, 3.6, 28.4, "opt_iron2", 0.5)
    for s in (-1, 1):
        m.bar((28, 2, 26), (28 + s * 6, 2, 18), 0.4, "steel")
    m.block(20, -3, 8, 36, 7, 18, "stencil", 0.5)
    weather(m, "ter_conc", 754, 0.6, 5.0, on=("stencil",))
    m.box(23, -3.4, 7.6, 24, 7.4, 18.4, "opt_iron")
    m.box(32, -3.4, 7.6, 33, 7.4, 18.4, "opt_iron")
    m.block(-9, -7, 0, 2, 1, 9, "blue2", 0.5)                               # the winch cab
    m.box(-7.6, -7.6, 4, 0.6, -6.6, 7.6, "window")
    m.block(-10, -8, 9, 3, 2, 10, "opt_iron", 0.5)
    m.dot(-16, 2, 71, "lamp_red", 1.4)
    m.soft = False
    return m


def stoneblock(k):
    """Sawn stone waiting for a ship: 0 three blocks, 1 a wall of them, 2 slabs on edge."""
    m = Model(52, 28, 22)
    X, Y, Z = m._grid()
    sets = (((-22, -8, 0, -7, 6, 8), (-5, -9, 0, 9, 5, 9), (12, -6, 0, 23, 7, 7)),
            ((-23, -8, 0, -9, 6, 8), (-7, -8, 0, 7, 6, 8), (9, -8, 0, 23, 6, 8), (-16, -7, 8.6, -2, 5, 16), (1, -7, 8.6, 14, 5, 15)), ())[k]
    for i, b in enumerate(sets):
        m.block(*b, ("stencil", "ter_conc", "ivory2")[i % 3], 0.5)
        m.box(b[0] + 3, b[1] - 0.4, b[2], b[0] + 3.6, b[4], b[5] - 0.6, "ter_conc2")       # the drill marks down its side
        m.box(b[3] - 4, b[1] - 0.4, b[2], b[3] - 3.4, b[4], b[5] - 0.6, "ter_conc2")
        if b[2] > 1:
            m.box(b[0], b[1], 8, b[3], b[4], 8.8, "bark2")
    if k == 2:
        for s in (-1, 1):
            m.bar((s * 20, -6, 0), (s * 20, 0, 15), 0.9, "opt_iron")
            m.bar((s * 20, 6, 0), (s * 20, 0, 15), 0.9, "opt_iron")
        m.box(-22, -8, 0, 22, 8, 1.4, "bark2")
        for i in range(5):
            m.box(-18 + i, -7 + i * 1.5, 1.4, 18 - i, -6 + i * 1.5, 13, ("stencil", "ter_conc", "ivory2")[i % 3])
    weather(m, "ter_conc", 755 + k, 0.62, 4.0, on=("stencil", "ivory2"))
    m.soft = False
    return m


# ------------------------------------------------------ Emberlode: hot ground


def turbine(_s=0):
    """Emberlode Outpost: two turbines behind tall glass, and all the steam in the district coming to them."""
    m = Model(118, 52, 58)
    X, Y, Z = m._grid()
    m.block(-56, -19, 0, 56, 21, 2, "ter_conc2", 1)
    masonry(m, -52, -9, 2, 30, 19, 26, BRICK, 61, 4, 2, "rock3")
    m.box(-52.6, -9.6, 2, 30.6, 19.6, 5, "ter_conc")
    m.box(-52.6, -9.8, 24.6, 30.6, 19.8, 27, "ter_conc")
    for i in range(6):                                                      # round-headed windows as tall as the wall
        x = -45 + i * 13.6
        a = (np.hypot(X - x, np.maximum(Z - 17, 0)) < 4.6) & (Z > 6)
        m.fill(a & (Y < -7) & (Y > -10.4), "opt_iron2")
        a = (np.hypot(X - x, np.maximum(Z - 17, 0)) < 3.8) & (Z > 6.6)
        m.fill(a & (Y < -9) & (Y > -10.6), 0)
        m.fill(a & (np.abs(Y + 8.6) < 0.6), "window" if i % 3 else "window_dim")
        m.fill(a & (np.abs(Y + 9) < 0.5) & ((np.mod(X - x, 2.6) < 0.5) | (np.mod(Z, 3.2) < 0.5)), "opt_iron2")
        m.box(x - 7.6, -10.6, 2, x - 6, -8, 25, "rust2")
    on = vault(m, -53, 31, 5, 15, 27, 13, "hdeck3")
    m.fill(on & (np.mod(X, 7) < 0.9), "opt_iron")
    weather(m, "hdeck", 761, 0.62, on=("hdeck3",))
    for x in (-38, -11, 16):
        drum(m, x, 5, 38, 45, 3.4, "opt_iron")
        drum(m, x, 5, 44, 45.8, 4.4, "rust2")
    for i, x in enumerate((38, 50)):                                        # separators
        rod(m, (x, 6, 2), (x, 6, 34), 5.4, "steel2")
        m.ellipsoid((x, 6, 34), (5.4, 5.4, 4), "steel2")
        for z in (8, 18, 28):
            rod(m, (x, 6, z), (x, 6, z + 0.9), 5.8, "opt_yellow2")
        ladder(m, x, -0.4, 2, 34)
        rod(m, (30, 6, 22 + i * 6), (x, 6, 22 + i * 6), 2.0, "copper")
    for z, y in ((5, -15), (10, -15)):                                      # the mains come in along the front
        rod(m, (31, y, z), (57, y, z), 2.0, "copper" if z < 8 else "steel")
        rod(m, (31, y, z), (31, -8, z), 2.0, "copper" if z < 8 else "steel")
    for x in (36, 46, 56):
        m.box(x - 0.8, -17, 0, x + 0.8, -13, 12.6, "opt_iron2")
    for x in (41, 51):
        rod(m, (x - 1, -15, 5), (x + 1, -15, 5), 3.0, "opt_iron")
        ring(m, (x, 15.4), 1.8, 3.0, -16, -15, "war_red")
        m.bar((x, -15, 7), (x, -15, 15), 0.6, "steel")
    for x in (-54, 33):
        lamp(m, x, -17, 17)
    return m


def wellhead(_s=0):
    """A bore with its tree of valves, on a square of gravel."""
    m = Model(36, 28, 34)
    X, Y, Z = m._grid()
    m.block(-13, -10, 0, 13, 10, 1.4, "ter_conc2", 1)
    rod(m, (0, 0, 1), (0, 0, 22), 2.4, "steel2")
    for z, r in ((3, 4.6), (9, 3.8), (15, 3.8), (21, 3.4)):
        rod(m, (0, 0, z), (0, 0, z + 1.6), r, "opt_iron")
    ring(m, (0, 7), 2.4, 3.8, -5, -4, "war_red")
    m.bar((-3, -4.6, 7), (3, -4.6, 7), 0.4, "war_red")
    m.bar((0, -4.6, 4), (0, -4.6, 10), 0.4, "war_red")
    m.bar((0, -4.6, 7), (0, 0, 7), 0.6, "steel")
    rod(m, (0, 0, 13), (12, 0, 13), 1.7, "copper")
    rod(m, (12, 0, 1), (12, 0, 13), 1.7, "copper")
    rod(m, (-10, 0, 18), (0, 0, 18), 1.4, "steel")
    ring(m, (-6, 18), 1.4, 2.6, -2.4, -1.4, "war_red")
    rod(m, (0, 0, 22), (0, 0, 29), 1.6, "opt_iron2")
    rod(m, (0, 0, 28), (0, 0, 30), 2.6, "rust2")
    for s in (-1, 1):
        for y in (-9, 9):
            m.bar((s * 12, y, 1), (s * 12, y, 6), 0.5, "opt_yellow2")
        m.bar((-12, s * 9, 6), (12, s * 9, 6), 0.4, "opt_yellow2")
    m.soft = False
    return m


def cooler(_s=0):
    """A cooling tower: drawn in at the waist, open at the top, dripping at the foot."""
    m = Model(52, 52, 58)
    X, Y, Z = m._grid()
    r = np.interp(Z, (0, 5, 20, 36, 52), (23.5, 22.5, 17.5, 14.6, 16.2))
    d = np.hypot(X, Y)
    m.fill((d < r) & (d > r - 1.8) & (Z > 5) & (Z < 52), "ter_conc")
    m.fill((d < r) & (d > r - 1.8) & (Z > 5) & (Z < 52) & (np.mod(np.arctan2(Y, X) * 24 / math.pi, 1) < 0.10), "ter_conc2")
    m.fill((d < r + 0.6) & (d > r - 2.2) & ((np.abs(Z - 51.4) < 0.9) | (np.abs(Z - 6) < 0.9)), "ter_conc2")
    weather(m, "hdeck3", 763, 0.62, 9.0, on=("ter_conc",))
    k = (d < r) & (d > r - 1) & (noise3((m.g.shape[0], m.g.shape[1], 1), 2.4, 764) > 0.6) & (Z > 30) & (Z < 51)
    m.fill(k & (Z > 51 - 26 * noise3((m.g.shape[0], m.g.shape[1], 1), 3.0, 765)), "grime")
    for a in range(20):
        t = math.tau * a / 20
        m.bar((math.cos(t) * 24, math.sin(t) * 24, 0), (math.cos(t + 0.15) * 22, math.sin(t + 0.15) * 22, 6), 0.8, "ter_conc2")
    m.fill((d < 25) & (Z < 1.2), "ter_conc2")
    m.fill((d < 21) & (Z > 0.8) & (Z < 1.6), "blue2")
    m.fill((d < 13) & (Z > 44) & (Z < 45), "vapour2")
    m.soft = False
    return m


def hothouse(k):
    """A lean glasshouse warmed from underneath: 0 peppers and melons, 1 flowers and greens."""
    m = Model(64, 34, 24)
    X, Y, Z = m._grid()
    masonry(m, -29, -13, 0, 29, 13, 3.4, BRICK, 63 + k, 4, 1.7)
    m.box(-27.4, -11.6, 0.6, 27.4, 11.6, 4, "ter_soil")
    m.box(-28, -1.6, 0.6, 28, 1.6, 4, "ter_conc2")
    rnd = random.Random(766 + k)
    for y in (-8.4, -5, 5, 8.4):
        for i in range(17):
            x = -25.6 + i * 3.2
            m.bar((x, y, 4), (x, y, 6.6 + rnd.uniform(0, 2.4)), 0.7, "leaf2", 1.5)
            c = rnd.choice((("war_red", "opt_yellow", None), ("neon_pink2", "ivory", None))[k])
            if c:
                m.dot(x + 0.6, y - 1.2, 6.4 + rnd.uniform(0, 1.6), c, 1.0)
    roof = lambda y: 9 + (13 - np.abs(y)) * 0.75  # noqa: E731
    for x in np.linspace(-29, 29, 9):
        for s in (-1, 1):
            m.bar((x, s * 13, 3), (x, s * 13, 9), 0.5, "ivory2")
            m.bar((x, s * 13, 9), (x, 0, 18.6), 0.5, "ivory2")
    m.bar((-29, 0, 18.8), (29, 0, 18.8), 0.7, "ivory2")
    for s in (-1, 1):
        m.bar((-29, s * 13, 9), (29, s * 13, 9), 0.6, "ivory2")
        m.bar((-29, s * 6.5, 13.8), (29, s * 6.5, 13.8), 0.4, "ivory2")
    for x in (-18, 0, 18):
        m.dot(x, 0, 16.6, "lamp_amber", 1.3)
    rod(m, (-31, -14.6, 1.6), (31, -14.6, 1.6), 1.1, "copper")
    m.soft = False
    return m


# -------------------------------------------------------- Soot: slow fires


def retorts(_s=0):
    """Soot Outpost: five brick ovens under one long roof, their doors black and warm, a tar still on the end."""
    m = Model(118, 52, 62)
    X, Y, Z = m._grid()
    m.block(-56, -20, 0, 56, 20, 2, "rock3", 1)
    masonry(m, -50, -6, 2, 34, 18, 20, BRICK, 71, 4, 2, "umbra_black2")
    for i in range(5):
        x = -42 + i * 17
        a = np.hypot(X - x, np.maximum(Z - 9, 0) * 1.0)
        m.fill((a < 7) & (Z > 2) & (Y < -5) & (Y > -8.4), "rock4")
        m.fill((a < 5.8) & (Z > 2) & (Y < -5) & (Y > -8.8), "umbra_black2")
        if i in (1, 3):                                                      # one is drawn, one is lit
            m.fill((a < 4.8) & (Z > 2.6) & (Y < -6) & (Y > -9.4), "furnace" if i == 3 else "umbra_black")
        else:
            m.box(x - 4.4, -9.4, 4, x + 4.4, -8.6, 5, "opt_iron")
            m.box(x - 4.4, -9.4, 10, x + 4.4, -8.6, 11, "opt_iron")
            m.dot(x + 3.4, -9.4, 7.6, "ember", 0.9)
    for x in (-51, -33.5, -16.5, 0.5, 17.5, 35):
        m.bar((x, -17, 2), (x, -17, 24), 1.3, "bark2")
        m.bar((x, -17, 18), (x, -10, 24), 0.8, "bark2")
    gable(m, -51, 35, -17, 18, 23.6, 12, ("umbra_black2", "rusty", "opt_iron2", "rust2"), 2.2)
    m.box(-52, -18.4, 22.4, 36, -16.4, 24, "bark2")
    for x in (-33.5, 0.5):                                                 # two stacks for five ovens
        masonry(m, x - 3.4, 3, 20, x + 3.4, 10, 52, BRICK, 72 + int(x), 3, 2, "umbra_black2")
        m.box(x - 4, 2.4, 49, x + 4, 10.6, 51, "rock3")
        m.fill((np.abs(X - x) < 3.6) & (Y > 2.8) & (Y < 10.2) & (Z > 43) & (noise3(m.g.shape, 4.0, 771) > 0.4) & (m.g > 0), "soot")
    rod(m, (46, 3, 2), (46, 3, 24), 7.6, "copper")                            # the still
    for z in (4, 12, 20):
        rod(m, (46, 3, z), (46, 3, z + 1), 8.0, "brass")
    m.ellipsoid((46, 3, 24), (7.4, 7.4, 6), "copper")
    rod(m, (46, 3, 28), (46, 3, 36), 1.8, "copper")
    rod(m, (35, 3, 35), (46, 3, 35), 1.6, "copper")
    m.block(39, -9, 2, 53, -4, 6, "rock4", 0.5)
    m.box(43, -9.6, 2.4, 49, -8.6, 5.4, "furnace")
    for i, x in enumerate((38, 44, 50)):
        drum(m, x, -14, 2, 8.4, 2.7, ("umbra_black2", "gb_hide", "umbra_black2")[i])
        drum(m, x, -14, 4.6, 5.4, 3.0, "opt_iron")
    rnd = random.Random(772)
    for x in (-25, 9):                                                    # a barrow load, raked out to cool
        for _ in range(40):
            m.dot(x + rnd.uniform(-5, 5), -13 + rnd.uniform(-3, 3), 2.6 + rnd.uniform(0, 1.8), rnd.choice(("umbra_black", "umbra_black2", "soot")), rnd.uniform(0.7, 1.4))
    for x in (-54, 36, 55):
        lamp(m, x, -19, 16)
    return m


def clamp(k):
    """A charcoal clamp: 0 cordwood stood on end and half covered, 1 sealed and smoking, 2 raked open and black."""
    m = Model(48, 42, 24)
    X, Y, Z = m._grid()
    r = np.hypot(X / 1.1, Y) + 1.2 * noise3(m.g.shape, 5.0, 775 + k)
    h = 17 * np.clip(1 - (r / 18.0) ** 2.4, 0, 1)
    rnd = random.Random(776 + k)
    if k == 0:
        for ringn, (rad, n, top) in enumerate(((4, 9, 15), (8.4, 18, 13.4), (12.8, 27, 11))):
            for i in range(n):
                a = math.tau * i / n
                m.bar((math.cos(a) * (rad + 2) * 1.1, math.sin(a) * (rad + 2), 0), (math.cos(a) * rad * 0.8, math.sin(a) * rad * 0.75, top), 1.3, rnd.choice(("bark", "wood_warm2", "gb_hide2")))
        m.fill((Z < h) & (X < -1 + 2 * noise3(m.g.shape, 4.0, 777)) & (Y > -30), "ter_soil")
    else:
        on = Z < h
        m.fill(on, "ter_soil")
        m.fill(on & (noise3(m.g.shape, 4.0, 778) > 0.55), "gb_hide")
        m.fill(on & (noise3(m.g.shape, 3.0, 779) > 0.66), "st_moss3")
        for i in range(9):                                                  # vents round the foot
            a = math.tau * i / 9 + 0.3
            m.dot(math.cos(a) * 16.4 * 1.1, math.sin(a) * 16.4, 2.6, "umbra_black", 1.4)
            if k == 1 and i % 2:
                m.dot(math.cos(a) * 16.8 * 1.1, math.sin(a) * 16.8, 2.4, "ember", 0.8)
        if k == 1:
            m.dot(0, 0, 17, "ember", 2.0)
            m.fill((np.hypot(X, Y) < 4) & (np.hypot(X, Y) > 2.2) & (Z > 15) & (Z < 18), "rock3")
            for i in range(9):
                m.box(19, -9 + i * 0.4, i * 1.7, 22, -8 + i * 0.4, i * 1.7 + 0.6, "bark")
            m.bar((19, -9.4, 0), (15, -5, 15), 0.6, "bark2")
        else:
            bite = (Y < -2 + 5 * (noise3(m.g.shape, 5.0, 780) - 0.5)) & (np.abs(X) < 13)
            m.fill(bite, 0)
            m.fill(bite & (Z < np.clip(h * 0.5, 0, 7)), "umbra_black2")
            for _ in range(90):
                m.dot(rnd.uniform(-13, 13), rnd.uniform(-17, -1), rnd.uniform(0.6, 4.4), rnd.choice(("umbra_black", "umbra_black2", "soot")), rnd.uniform(0.8, 1.7))
            m.bar((10, -16, 0), (15, -8, 11), 0.5, "bark")
    m.soft = False
    return m


def cordwood(k):
    """Split wood, stacked and seasoning: 0 a long rick, 1 two short ones."""
    m = Model(60, 22, 18)
    rnd = random.Random(781 + k)
    runs = ((-27, 27),) if k == 0 else ((-27, -3), (3, 25))
    for a, b in runs:
        for x in (a - 0.4, b + 0.4):
            for y in (-5, 5):
                m.bar((x, y, 0), (x, y, 15), 0.8, "bark2")
        for z in range(5 if k == 0 else 4):
            for i in range(int((b - a) / 2.7)):
                x = a + 1.4 + i * 2.7 + (z % 2) * 0.9
                rod(m, (x, -7 + rnd.uniform(-0.6, 0.6), 1.5 + z * 2.6), (x, 7, 1.5 + z * 2.6), 1.35, rnd.choice(("wood_warm", "wood_warm2", "fabric_oat2", "wood_warm2")))
                m.dot(x, 7, 1.5 + z * 2.6, "bark", 1.3)
        top = 14.6 if k == 0 else 12
        m.box(a - 1.4, -7.4, top, b + 1.4, 7.6, top + 0.9, "opt_iron2")
        m.box(a + 4, -7.6, top + 0.8, a + 6, 7.6, top + 1.6, "rusty")
    m.soft = False
    return m


def coalsacks():
    m = Model(44, 26, 14)
    rnd = random.Random(783)
    m.box(-18, -8, 0, 18, 8, 1.4, "bark2")
    for z in range(2):
        for i in range(5 - z):
            for y in (-4, 4):
                x = -14 + i * 7 + z * 3.4
                m.ellipsoid((x, y, 4 + z * 4), (3.6, 3.8, 2.8), rnd.choice(("fabric_oat2", "gb_hide2", "fabric_oat2")))
                m.dot(x, y - 3.4, 5.4 + z * 4, "umbra_black2", 1.0)
    m.soft = False
    return m


# -------------------------------------------------- Weld: chain and anchor


def chainforge(_s=0):
    """Weld Outpost: a hearth, a drop hammer and a tail of red-hot links across the floor."""
    m = Model(118, 54, 62)
    X, Y, Z = m._grid()
    m.block(-56, -20, 0, 56, 22, 2, "rock3", 1)
    masonry(m, -53, 13, 2, 53, 20, 26, BRICK, 81, 4, 2, "rock3")
    for a, b, q in ((-53, -36, 82), (36, 53, 83)):
        masonry(m, a, -12, 2, b, 20, 26, BRICK, q, 4, 2, "rock3")
        m.box(a - 0.6, -12.6, 2, b + 0.6, 20, 4.6, "ter_conc2")
    for x in (-44.5, 44.5):
        door(m, x, -12, 9, 13, "opt_iron")
        pane(m, x, -12, 18, 9, 5)
    m.box(-36, -13, 23, 36, -10, 27, "opt_iron")
    for x in np.arange(-34, 35, 4):
        m.dot(x, -13.2, 25, "steel2", 0.7)
    for x in (-36, -12, 12, 36):
        m.box(x - 1.2, -12.6, 2, x + 1.2, -10.2, 24, "opt_iron2")
    gable(m, -54, 54, -13, 20, 26.6, 13, ("st_slate", "st_ink2", "gunmetal", "opt_iron2"), 2.4)
    m.block(-30, 0, 38, 30, 7, 43, "opt_iron2", 0.5)                          # the smoke goes out here
    for x in range(-28, 29, 5):
        m.box(x, -0.6, 39, x + 3.4, 0.4, 42, "ember" if x % 3 else "furnace")
    gable(m, -30, 30, 0, 7, 43, 3, ("st_slate", "st_ink2"), 1.6)
    masonry(m, -32, 0, 2, -14, 13, 10, BASALT, 84, 4, 2)                      # hearth
    m.box(-30, -0.6, 8, -16, 10, 11, "furnace")
    m.fill((X > -30) & (X < -16) & (Y > 0) & (Y < 10) & (Z > 9) & (Z < 12) & (noise3(m.g.shape, 2.4, 791) > 0.55), "fire_yellow")
    for i in range(6):
        m.box(-33 + i * 1.4, -1 + i, 16 + i * 1.3, -13 - i * 1.4, 13, 17.4 + i * 1.3, "copper")
    for s in (-1, 1):                                                       # the hammer
        m.box(s * 8 - 1.6, -4, 2, s * 8 + 1.6, 4, 24, "atlas_green2")
    m.box(-9.6, -4, 21, 9.6, 4, 24, "atlas_green2")
    m.block(-4.4, -3.4, 11, 4.4, 3.4, 19, "steel2", 0.5)
    m.box(-1, -1, 18, 1, 1, 24, "steel")
    m.block(-5, -4, 2, 5, 4, 7, "opt_iron2", 0.5)
    m.box(-3, -3, 7, 3, 3, 9, "fire_orange")
    for i in range(12):                                                     # links, cooling as they go
        c = ("fire_yellow", "fire_orange", "fire_deep", "ember", "rusty", "opt_iron")[min(5, i // 2)]
        x, y = 8 + i * 2.3, -7 - i * 0.55
        m.ellipsoid((x, y, 4), (2.2, 1.3, 1.7 if i % 2 else 1.0), c)
        m.dot(x, y, 4, 0, 0.6)
    masonry(m, 41, 3, 30, 49, 11, 54, BRICK, 85, 3, 2, "rock3")
    m.box(40.4, 2.4, 51, 49.6, 11.6, 53, "rock3")
    for x in (-27, 0, 27):
        m.dot(x, -9, 21.6, "lamp_amber", 1.6)
    for x in (-55, 55):
        lamp(m, x, -19, 16)
    return m


def _link(m, x, y, z, flat, mat, r=3.4):
    X, Y, Z = m._grid()
    q = np.hypot(np.maximum(np.abs(X - x) - 1.8, 0), (Y - y) if flat else (Z - z))
    d = np.abs(q - r * 0.62)
    o = np.abs((Z - z) if flat else (Y - y))
    m.fill(np.hypot(d, o) < 1.0, mat)


def anchor(k):
    """Anchors off the anvil: 0 one standing, 1 three laid down in a row and tarred."""
    m = Model(64, 34, 46)
    X, Y, Z = m._grid()
    if k == 0:
        m.block(-9, -6, 0, 9, 6, 3, "ter_conc2", 0.5)
        m.bar((0, 0, 3), (0, 0, 38), 1.9, "opt_iron")
        d = np.hypot(X, Z - 20)
        m.fill((d < 17.5) & (d > 13.6) & (np.abs(Y) < 1.9) & (Z < 13), "opt_iron")
        for s in (-1, 1):
            m.bar((s * 15.6, 0, 12), (s * 11, 0, 18), 3.0, "opt_iron", 0.6)
        m.bar((-11, 0, 33), (11, 0, 33), 1.5, "bark2")
        for s in (-1, 1):
            m.dot(s * 11, 0, 33, "opt_iron", 1.9)
        ring(m, (0, 40), 2.2, 4.0, -0.9, 0.9, "steel")
        weather(m, "rusty", 792, 0.66, 4.0, on=("opt_iron",))
    else:
        m.box(-29, -11, 0, 29, -9, 2, "bark2")
        m.box(-29, 7, 0, 29, 9, 2, "bark2")
        for i, c in enumerate(("umbra_black2", "opt_iron2", "war_red2")):
            x = -19 + i * 19
            m.bar((x, -13, 3.4), (x, 13, 3.4), 1.6, c)
            d = np.hypot(X - x, Y - 1)
            m.fill((d < 13) & (d > 10) & (np.abs(Z - 3.4) < 1.6) & (Y > 5), c)
            for s in (-1, 1):
                m.bar((x + s * 9, 7.6, 3.4), (x + s * 6, 3, 3.4), 2.2, c, 0.5)
            m.bar((x - 6, -10, 3.6), (x + 6, -10, 3.6), 1.1, "bark")
    m.soft = False
    return m


def chainheap(k):
    """Chain by the ton: 0 flaked down in rows, 1 a heap with a tail."""
    m = Model(56, 32, 16)
    rnd = random.Random(793 + k)
    if k == 0:
        for r in range(4):
            for i in range(10):
                _link(m, -21 + i * 4.6 + r % 2 * 2, -9 + r * 6, 2.6 + (1.4 if r in (1, 2) else 0), i % 2 == 0, ("opt_iron", "rusty", "steel2", "opt_iron")[(i + r) % 4])
        m.box(-24, -12, 0, 24, 12, 1.2, "bark2")
    else:
        for _ in range(46):
            a, q = rnd.uniform(0, math.tau), rnd.uniform(0, 1) ** 0.6
            x, y = math.cos(a) * q * 15 - 6, math.sin(a) * q * 10
            _link(m, x, y, 1.6 + 8 * (1 - q) + rnd.uniform(0, 1), rnd.random() < 0.6, rnd.choice(("opt_iron", "rusty", "steel2", "opt_iron2")))
        for i in range(6):
            _link(m, 9 + i * 3.4, -6 - i * 0.7, 1.6, i % 2 == 0, "steel2" if i % 2 else "opt_iron")
    m.soft = False
    return m


def chainbed():
    """The test bed: a chain pulled straight between two heads until it proves itself. Laid end to end as a track."""
    m = Model(40, 26, 12)
    for y in (-9, 9):
        m.box(-16.4, y - 2, 0, 16.4, y + 2, 5, "opt_yellow2")
        m.box(-16.4, y - 2.4, 4.4, 16.4, y + 2.4, 5.6, "opt_iron")
    m.box(-16.4, -8, 0, 16.4, 8, 1.2, "ter_conc2")
    for i in range(7):
        _link(m, -13.8 + i * 4.6, 0, 4, i % 2 == 0, "steel" if i % 2 else "steel2", 4.2)
    for x in (-15, 0, 15):
        m.box(x - 0.8, -8, 1, x + 0.8, 8, 1.8, "opt_iron")
    m.soft = False
    return m


# ------------------------------------------------ Hullmark: the freight yard


def freightcrane(part):
    """Hullmark Outpost: a rail gantry over the stacks: 0 and 1 its two legs, 2 a length of the bridge, 3 the trolley with a box on the hook."""
    if part < 2:
        m = Model(34, 56, 84)
        for y in (-20, 20):
            m.bar((0, y, 5), (0, y * 0.45, 74), 2.2, "opt_yellow")
            m.box(-8, y - 3, 1.6, 8, y + 3, 6, "opt_iron")
            for x in (-5, 5):
                rod(m, (x, y - 2, 2.4), (x, y + 2, 2.4), 2.4, "steel2")
            m.box(-8.6, y - 3.4, 3, -8, y + 3.4, 5, "hazard")
        for i in range(5):
            a, b = i / 5.0, (i + 1) / 5.0
            ya, yb = 20 - 11 * a, 20 - 11 * b
            m.bar((0, -ya, 5 + 69 * a), (0, yb, 5 + 69 * b), 0.9, "opt_yellow2")
            m.bar((0, ya, 5 + 69 * a), (0, -yb, 5 + 69 * b), 0.9, "opt_yellow2")
            m.bar((0, -yb, 5 + 69 * b), (0, yb, 5 + 69 * b), 1.1, "opt_yellow")
        m.box(-4, -14, 72, 4, 14, 78, "opt_yellow")
        m.box(-4.4, -14.4, 74, 4.4, 14.4, 75, "opt_yellow2")
        if part == 0:                                                       # the driver sits up here
            m.block(-5, -17, 58, 7, -7, 70, "ivory2", 0.5)
            m.box(-4, -17.6, 61, 6, -16.6, 67, "window")
            m.box(6.6, -16, 61, 7.6, -8, 67, "window")
            ladder(m, 0, -20.6, 5, 60, "opt_iron")
        m.dot(0, 0, 80, "lamp_red", 1.6)
    elif part == 2:
        m = Model(84, 34, 12)
        for y in (-9, 9):
            m.box(-40, y - 1.6, 0, 40, y + 1.6, 7, "opt_yellow")
            for x in range(-38, 40, 8):
                m.bar((x, y - 1.8, 0.6), (x + 4, y - 1.8, 6.4), 0.6, "opt_yellow2")
                m.bar((x + 4, y - 1.8, 6.4), (x + 8, y - 1.8, 0.6), 0.6, "opt_yellow2")
            m.box(-40, y - 0.6, 7, 40, y + 0.6, 8, "steel2")
        for x in (-38, 0, 38):
            m.box(x - 1, -9, 2, x + 1, 9, 5, "opt_yellow2")
        railing(m, -40, 40, -12.4, 6, "opt_iron")
        m.box(-40, -13, 5.4, 40, -10.6, 6.2, "opt_iron")
    else:
        m = Model(60, 30, 62)
        m.block(-9, -11, 52, 9, 11, 59, "opt_iron", 0.5)
        m.block(-6, -7, 58, 6, 7, 61, "blue2", 0.5)
        for s in (-1, 1):
            for y in (-5, 5):
                m.bar((s * 6, y, 52), (s * 10, y, 23), 0.4, "steel")
        m.box(-25, -7, 20.6, 25, 7, 23, "opt_yellow2")
        box(m, 0, 0, 5, "war_red", "war_red2")
    m.soft = False
    return m


def box(m, x, y, z, mat, dark, w=26.0, d=9.0, h=15.4, sign=None):
    """A freight container, doors at the west end."""
    m.box(x - w, y - d, z, x + w, y + d, z + h, mat)
    ribs(m, x - w + 1.4, x + w - 1.4, y - d, z + 1.6, z + h - 1.4, dark, 2.7)
    for zz in (z, z + h - 1.2):
        for yy in (y - d, y + d):
            m.box(x - w, yy - 0.5, zz, x + w, yy + 0.5, zz + 1.4, dark)
        for xx in (x - w, x + w):
            m.box(xx - 0.5, y - d, zz, xx + 0.5, y + d, zz + 1.4, dark)
    for xx in (x - w, x + w):
        for yy in (y - d, y + d):
            m.box(xx - 0.9, yy - 0.9, z, xx + 0.9, yy + 0.9, z + h, dark)
    for i in range(int(w * 2 / 5)):
        m.box(x - w + 2 + i * 5, y - d + 1, z + h - 0.2, x - w + 4 + i * 5, y + d - 1, z + h + 0.4, dark)
    if sign:
        m.box(x + w * 0.1, y - d - 0.7, z + 5, x + w * 0.72, y - d - 0.2, z + 11, sign)


CANS = (("war_red", "war_red2", "ivory"), ("blue", "blue2", "ivory"), ("opt_yellow", "opt_yellow2", "corv_navy"), ("atlas_green", "atlas_green2", "ivory2"), ("ivory", "ivory2", "war_red"), ("orange", "orange2", "ivory"))


def boxstack(k):
    """Containers: 0 one, 1 two high, 2 two high the other way about, 3 three."""
    n = (1, 2, 2, 3)[k]
    m = Model(58, 24, 18 * n + 2)
    for i in range(n):
        c = CANS[(k * 2 + i * 3 + i // 2) % 6]
        box(m, (0, 0.6, -0.8)[i], 0, i * 16.0, c[0], c[1], sign=c[2] if (i + k) % 2 == 0 else None)
    weather(m, "rusty", 801 + k, 0.76, 4.0)
    snow(m, 16.0 * n - 1, 805 + k, 0.42)
    return m


def roadtruck(k):
    """A yard tractor: 0 with a box behind it, 1 on its own."""
    m = Model(84, 26, 30)
    x = -30 if k == 0 else 0
    m.box(x - 8, -7, 3.6, x + 14, 7, 5.6, "opt_iron2")
    m.block(x - 9, -8, 5, x + 3, 8, 17, "opt_yellow", 1)
    m.box(x - 9.6, -7, 10.6, x - 8.4, 7, 15.4, "glass")
    m.box(x - 7, -8.6, 10.4, x + 0.6, -7.6, 15, "glass")
    m.box(x - 10, -8, 3.6, x - 8, 8, 6, "opt_iron")
    for y in (-6, 6):
        m.dot(x - 10, y, 7.6, "lamp_amber", 1.1)
    m.dot(x - 3, 0, 18, "lamp_amber", 1.2)
    drum(m, x + 5, -6, 5, 18, 1.1, "steel")
    for wx in (-5, 10):
        for y in (-7, 7):
            tyre(m, x + wx, y, 3.6)
    if k == 0:
        m.box(-22, -5, 5, 38, 5, 6.6, "opt_iron")
        for wx in (24, 32):
            for y in (-7, 7):
                tyre(m, wx, y, 3.4)
        box(m, 11, 0, 7, "blue", "blue2", 26.0, 8.6, 14, "ivory")
        snow(m, 20, 809, 0.45)
    m.soft = False
    return m


def yardlight():
    """Four floodlights on a pole, so that night shift can read the numbers."""
    m = Model(22, 14, 62)
    m.block(-3, -3, 0, 3, 3, 4, "ter_conc2", 0.5)
    m.bar((0, 0, 4), (0, 0, 54), 1.2, "steel2", 0.8)
    m.box(-8, -1, 53, 8, 1, 55, "opt_iron")
    for x in (-7, -2.4, 2.4, 7):
        m.block(x - 2, -3.4, 52.6, x + 2, 0, 57, "opt_iron", 0.5)
        m.box(x - 1.5, -4, 53.2, x + 1.5, -3.2, 56.4, "lamp_white")
    ladder(m, 0, -1.6, 4, 52)
    return m


def scalehouse():
    """The weighbridge: a plate in the road and a window to argue at."""
    m = Model(84, 40, 24)
    m.box(-38, -14, 0, 22, 4, 1.2, "opt_iron2")
    m.box(-36, -12.6, 0.8, 20, 2.6, 1.8, "steel2")
    for x in range(-34, 20, 6):
        m.box(x, -12, 1.6, x + 0.8, 2, 2.2, "opt_iron")
    for y in (-14, 4):
        m.box(-38, y - 0.6, 1, 22, y + 0.6, 2.2, "opt_yellow2")
    m.block(26, -8, 0, 40, 10, 13, "ivory2", 0.5)
    m.box(25.6, -8.4, 0, 40.4, 10.4, 2.4, "war_red2")
    m.box(25.2, -4, 6, 26.6, 6, 11, "window")
    pane(m, 33, -8, 5, 8, 5)
    m.block(24, -10, 13, 42, 12, 14.6, "war_red2", 0.5)
    m.block(27, 11, 14, 39, 13, 21, "opt_iron2", 0.5)
    m.box(28, 10.4, 15.4, 38, 11.2, 19.6, "lamp_amber")
    snow(m, 13.6, 811, 0.45)
    m.soft = False
    return m


# -------------------------------------------------------- Echo: the relay


def relayhall(_s=0):
    """Echo Outpost: the exchange. Every call for three systems goes through the racks behind that glass."""
    m = Model(118, 50, 54)
    X, Y, Z = m._grid()
    m.block(-55, -18, 0, 55, 20, 2.4, "hdeck3", 1)
    m.block(-52, -8, 2, 52, 18, 20, "vapour2", 2)
    m.box(-52.5, -8.5, 2, 52.5, 18.5, 4.6, "hdeck")
    m.box(-52.4, -8.4, 17, 52.4, 18.4, 18.4, "blue2")
    m.box(-46, -9, 6, -10, -5, 16, 0)                                        # one long window
    m.box(-46, -5.6, 6, -10, -4.6, 16, "corv_navy")
    rnd = random.Random(821)
    for x in np.arange(-45, -11, 4.4):
        m.box(x, -6.6, 6, x + 3.6, -5, 15.4, "opt_iron2")
        for z in np.arange(7, 15, 1.5):
            for q in (0.7, 1.9):
                m.box(x + q, -7, z, x + q + 0.6, -6.4, z + 0.6, rnd.choice(("lamp_green", "cyan", "lamp_amber", "blue2", "lamp_green")))
    for x in np.linspace(-46, -10, 6):
        m.box(x - 0.4, -8.8, 6, x + 0.4, -8, 16, "steel2")
    door(m, 0, -8, 10, 12.4, "blue2")
    m.block(-9, -14, 15, 9, -7, 16.6, "blue2", 0.5)
    for x in (18, 30, 42):
        pane(m, x, -8, 8, 8, 6)
    m.block(-50, -6, 20, 50, 16, 21.6, "steel2", 1)
    for x in (-44, -34, -24):                                              # chillers
        m.block(x - 4, 4, 21, x + 4, 13, 27, "hdeck3", 0.5)
        ribs(m, x - 4, x + 4, 4, 22, 26, "opt_iron", 1.6)
        rod(m, (x, 8.5, 27), (x, 8.5, 28), 3.2, "opt_iron2")
    m.block(-12, -4, 21, 14, 14, 33, "vapour2", 1.5)                           # the watch room
    m.box(-11, -4.6, 25, 13, -3.4, 31, "window")
    for x in np.linspace(-11, 13, 7):
        m.box(x - 0.4, -5, 25, x + 0.4, -3.6, 31, "steel2")
    m.block(-13, -6, 33, 15, 15, 34.6, "blue2", 1)
    m.ellipsoid((1, 5, 41), (9, 9, 9), "ivory")                               # and its radome
    d = np.sqrt((X - 1) ** 2 + (Y - 5) ** 2 + (Z - 41) ** 2)
    a = np.arctan2(Y - 5, X - 1)
    m.fill((d < 9) & (d > 8) & ((np.abs(np.mod(a * 6 / math.pi, 1) - 0.5) < 0.05) | (np.abs(np.mod(Z - 41, 5) - 2.5) < 0.3)), "st_haze")
    X2 = 34
    m.bar((X2, 6, 21), (X2, 6, 28), 1.6, "opt_iron")
    d = np.sqrt((X - X2) ** 2 + (Z - 36) ** 2)                               # a dish that looks at the horizon
    m.fill((d < 13) & (np.abs(Y - (6 - (d / 13) ** 2 * 6)) < 1.1), "ivory")
    m.fill((d < 13) & (d > 12) & (np.abs(Y - 0.6) < 1.4), "steel2")
    for s in (-1, 1):
        m.bar((X2 + s * 8, 3, 30), (X2, -7, 36), 0.4, "opt_iron")
    m.bar((X2, 3, 47), (X2, -7, 36), 0.4, "opt_iron")
    m.dot(X2, -7, 36, "lamp_red", 1.6)
    weather(m, "st_haze", 822, 0.68, on=("vapour2",))
    for x in (-54, 12, 54):
        lamp(m, x, -16, 15)
    return m


def mast(k):
    """A relay tower, red and white, wide in the foot. 0 the tall one with its drums, 1 a shorter one with panels."""
    h = (132, 96)[k]
    m = Model(48, 34, h + 6)
    n = h // 12
    w = lambda z: 11.0 - 8.4 * min(1.0, z / (h * 0.8)) ** 0.8  # noqa: E731
    for i in range(n):
        z0, z1 = 3 + i * 12, 3 + (i + 1) * 12 - 0.1
        lattice(m, 0, 0, w(z0), w(z1), z0, z1, "war_red" if i % 2 else "ivory", 2 if i > 2 else 1, 0.55)
    for x in (-11, 11):
        for y in (-11, 11):
            m.block(x - 3, y - 3, 0, x + 3, y + 3, 4, "ter_conc2", 0.5)
    for j, (z, s) in enumerate(((h * 0.5, -1), (h * 0.62, 1), (h * 0.76, -1), (h * 0.88, 1))):
        if k == 0:
            m.bar((0, 0, z), (s * 8, -2, z), 0.8, "opt_iron")
            rod(m, (s * 10, -5, z), (s * 10, 1, z), 4.4, "ivory2")
            rod(m, (s * 10, -5.6, z), (s * 10, -5, z), 3.8, "st_haze")
        elif j > 0:
            for q in (-1, 1):
                m.block(q * 8 - 1.8, -3, z - 5, q * 8 + 1.8, 0, z + 5, "ivory", 0.5)
                m.bar((0, 0, z), (q * 8, 0, z), 0.6, "opt_iron")
    for z in (h * 0.5, h * 0.97):
        for s in (-1, 1):
            m.dot(s * (w(z) + 0.6), -w(z), z, "lamp_red", 1.4)
    m.bar((0, 0, h), (0, 0, h + 5), 0.6, "opt_iron")
    m.block(-6, -4, 0, 6, 7, 9, "vapour2", 0.5)
    m.box(-2.6, -4.6, 0, 2.6, -3.6, 7, "blue2")
    m.soft = False
    return m


def dish(k):
    """A dish on the ground: 0 looking up to the left, 1 to the right."""
    m = Model(48, 40, 46)
    X, Y, Z = m._grid()
    s = (-1, 1)[k]
    m.block(-10, -8, 0, 10, 10, 3, "ter_conc2", 0.5)
    m.block(-5, -3, 3, 5, 6, 12, "hdeck3", 0.5)
    m.bar((-7, 6, 3), (0, 3, 20), 1.0, "opt_iron")
    m.bar((7, 6, 3), (0, 3, 20), 1.0, "opt_iron")
    n = np.array([s * 0.42, -0.62, 0.66])
    n = n / np.linalg.norm(n)
    c = np.array([0, 1, 24.0])
    a = (X - c[0]) * n[0] + (Y - c[1]) * n[1] + (Z - c[2]) * n[2]
    r = np.sqrt(np.maximum((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2 - a * a, 0))
    f = (r / 17.0) ** 2 * 6
    m.fill((r < 17) & (np.abs(a - f) < 1.0), "ivory")
    m.fill((r < 17) & (r > 15.8) & (np.abs(a - f) < 1.4), "blue2")
    m.fill((r < 16) & (a - f > 0.1) & (a - f < 1.0) & (np.abs(np.mod(r, 5.4) - 2.7) < 0.25), "st_haze")
    m.fill((r < 5) & (a < 0) & (a > -5), "opt_iron")
    tip = c + n * 13
    for q in ((1, 0, 0), (-0.5, 0.6, 0.6), (-0.5, -0.6, -0.6)):
        e = np.array(q) - n * np.dot(n, q)
        e = e / np.linalg.norm(e)
        m.bar(tuple(c + e * 13 + n * 3.5), tuple(tip), 0.4, "opt_iron")
    m.dot(tip[0], tip[1], tip[2], "opt_iron2", 1.8)
    m.block(12, -4, 0, 18, 3, 9, "vapour2", 0.5)
    m.dot(13.6, -4.4, 7, "lamp_green", 0.8)
    m.soft = False
    return m


# ------------------------------------------------------- Shard: the vineyard


def presshouse(_s=0):
    """Shard Outpost: grapes in at the top, barrels out at the bottom, and a bell for when lunch is over."""
    m = Model(118, 54, 60)
    X, Y, Z = m._grid()
    stone = ("fabric_oat", "fabric_oat2", "ivory2")
    tiles = ("fabric_rust", "rust2", "fabric_rust", "rusty")
    m.block(-56, -20, 0, 56, 22, 2, "ter_conc2", 1)
    masonry(m, -52, -8, 2, 52, 20, 21, stone, 91, 6, 3)
    gable(m, -52, 52, -8, 20, 21, 13, tiles, 3)
    m.fill(np.isin(m.g, [V.M[t] for t in tiles]) & (np.mod(X, 3) < 0.6), "red_dark")
    for i, x in enumerate((-41, -24, -7)):                                  # three cellar arches
        a = np.hypot(X - x, np.maximum(Z - 9, 0))
        m.fill((a < 7.4) & (Z > 2) & (Y < -7) & (Y > -9.6), "ivory")
        m.fill((a < 6) & (Z > 2) & (Y < -1) & (Y > -10), 0)
        m.fill((a < 6) & (Z > 2) & (np.abs(Y + 1) < 0.6), "bark2")
        if i < 2:
            for (bx, bz) in ((-3.2, 5), (3.2, 5), (0, 10.6)):                   # barrels racked inside
                rod(m, (x + bx, -7, bz), (x + bx, -1, bz), 3.0, "wood_warm")
                rod(m, (x + bx, -7.4, bz), (x + bx, -7, bz), 2.4, "wood_warm2")
                for y in (-6.4, -3):
                    rod(m, (x + bx, y, bz), (x + bx, y + 0.6, bz), 3.2, "opt_iron")
        else:
            m.box(x - 4, -5, 2, x + 4, -2, 5, "wood_warm2")                    # the press
            rod(m, (x, -4, 5), (x, -4, 10), 3.6, "wood_warm")
            rod(m, (x, -4, 9.4), (x, -4, 11), 4.0, "oru_plum")
            m.bar((x, -4, 10), (x, -4, 15), 0.8, "steel")
        m.dot(x, -9.8, 17.4, "lamp_amber", 1.3)
    masonry(m, 12, -12, 2, 32, 16, 40, stone, 92, 6, 3)                         # the bell tower
    hip(m, 12, 32, -12, 16, 40, 8, tiles, 2.6)
    m.fill(np.isin(m.g, [V.M[t] for t in tiles]) & (np.mod(X, 3) < 0.6), "red_dark")
    for (x, w) in ((22, 5.4),):
        a = np.hypot(X - x, np.maximum(Z - 33, 0))
        m.fill((a < w) & (Z > 27) & (Y < -4), 0)
        m.fill((a < w) & (Z > 27) & (np.abs(Y + 4) < 0.6), "bark2")
        rod(m, (x, -8, 29.4), (x, -8, 30.6), 3.6, "brass")
        drum(m, x, -8, 30.4, 35, 3.0, "brass", 1.6)
        m.bar((x - 5, -8, 36), (x + 5, -8, 36), 0.7, "bark2")
    m.box(11.4, -12.6, 24, 32.6, -11, 25.6, "ivory")
    door(m, 22, -12, 9, 12, "oru_plum")
    pane(m, 22, -12, 17, 6, 5)
    for x in (39, 47):
        pane(m, x, -8, 7, 5, 6)
        for s in (-1, 1):
            a, b = sorted((x + s * 3.2, x + s * 5))
            m.box(a, -9, 6.6, b, -7.8, 13.6, "oru_indigo")
    k = (np.abs(Y + 9) < 1.0) & (X > 33) & (X < 52) & (Z > 3) & (np.abs(Z - 15.6) < 2.6) & (noise3(m.g.shape, 2.6, 831) > 0.46)
    m.fill(k, "leaf2")
    m.fill(k & (noise3(m.g.shape, 2.0, 832) > 0.62), "oru_plum")
    for i, x in enumerate((36, 43, 50)):                                     # empties, rolled out to air
        rod(m, (x, -18, 5), (x, -12.4, 5), 3.0, "wood_warm")
        for y in (-17, -14):
            rod(m, (x, y, 5), (x, y + 0.7, 5), 3.2, "opt_iron")
        rod(m, (x, -18.4, 5), (x, -18, 5), 2.4, ("wood_warm2", "oru_plum")[i % 2])
    for x in (-54, 9, 55):
        lamp(m, x, -19, 15)
    return m


def vinerow(k):
    """A length of vines on wires: 0 heavy with dark fruit, 1 green fruit, 2 just pruned."""
    m = Model(56, 16, 20)
    X, Y, Z = m._grid()
    rnd = random.Random(841 + k)
    m.fill((np.abs(X) < 24.4) & (np.abs(Y) < 4 + noise3(m.g.shape, 3.0, 842)) & (Z < 1.4), "ter_soil")
    for x in (-24, -8, 8, 24):
        m.bar((x, 0, 0), (x, 0, 15), 0.8, "bark2")
    for z in (8, 13):
        m.bar((-24, 0, z), (24, 0, z), 0.3, "steel2")
    for i in range(9):
        x = -21.6 + i * 5.4
        m.bar((x, 0, 0), (x + rnd.uniform(-1, 1), 0, 8), 0.9, "bark")
        for s in (-1, 1):
            m.bar((x, 0, 8), (x + s * 2.7, 0, 9 + rnd.uniform(0, 1)), 0.6, "bark")
    if k < 2:
        n = noise3(m.g.shape, 2.8, 843 + k)
        on = (np.abs(X) < 25) & (np.hypot(Y / 4.6, (Z - 11) / 5.4) < 0.72 + 0.5 * n)
        m.fill(on & (n > 0.3), "st_moss2")
        m.fill(on & (n > 0.6), "hb_tip")
        m.fill(on & (noise3(m.g.shape, 2.0, 845) > 0.68), "st_moss")
        for i in range(17):
            x, z = -23.4 + i * 2.9, 6.6 + rnd.uniform(0, 2.4)
            for q in range(3):
                m.dot(x + (q == 1) * 1.0, -4.4, z - q * 1.1, ("oru_plum", "st_acid")[k] if q % 2 == 0 else ("oru_orchid", "hb_tip")[k], 1.0)
    else:
        for i in range(24):
            x = -23 + i * 2
            m.dot(x, rnd.uniform(-1, 1), 9 + rnd.uniform(-1, 4), "hb_tip", 1.0)
    m.soft = False
    return m


def barrels(k):
    """0 a rick of full barrels, 1 a cart with crates of grapes."""
    m = Model(48, 28, 22)
    if k == 0:
        m.box(-21, -7, 0, 21, -5, 1.6, "bark2")
        m.box(-21, 5, 0, 21, 7, 1.6, "bark2")
        for z, n in ((5.4, 4), (13.4, 3)):
            for i in range(n):
                x = -(n - 1) * 4.8 + i * 9.6
                rod(m, (x, -8, z), (x, 8, z), 4.4, "wood_warm")
                for y in (-7, -3, 3, 6.4):
                    rod(m, (x, y, z), (x, y + 0.7, z), 4.7, "opt_iron")
                rod(m, (x, -8.4, z), (x, -8, z), 3.6, "wood_warm2")
                m.dot(x, -8.6, z - 1.4, "oru_plum", 0.8)
    else:
        m.box(-18, -8, 6, 18, 8, 7.4, "wood_warm2")
        for x in (-11, 11):
            for y in (-8, 8):
                ringy = (x, 5)
                ring(m, ringy, 3.6, 5.0, y - 0.6, y + 0.6, "bark2")
                for a in range(4):
                    t = math.pi * a / 4
                    m.bar((x - math.cos(t) * 4, y, 5 - math.sin(t) * 4), (x + math.cos(t) * 4, y, 5 + math.sin(t) * 4), 0.4, "bark")
        m.bar((18, 0, 6.6), (23, 0, 3), 0.8, "bark2")
        for i in range(3):
            for y in (-4, 4):
                x = -11 + i * 11
                m.block(x - 4.8, y - 3.4, 7.4, x + 4.8, y + 3.4, 11.4, "wood_warm", 0.5)
                m.ellipsoid((x, y, 11.4), (4, 2.8, 2), ("oru_plum", "st_acid", "oru_orchid")[(i + (y > 0)) % 3])
    m.soft = False
    return m


TOWNS = {f.__name__: f for f in (scoria, emberlode, soot, weld, hullmark, echo, shard)}
MARKS = {f.__name__: (f, 1) for f in (sawhall, turbine, retorts, chainforge, relayhall, presshouse)}
PIECES = {"derrick": ONE(derrick), "stoneblock": (stoneblock, 3), "wellhead": ONE(wellhead), "cooler": ONE(cooler), "hothouse": (hothouse, 2), "clamp": (clamp, 3), "cordwood": (cordwood, 2),
          "coalsacks": ONE(coalsacks), "anchor": (anchor, 2), "chainheap": (chainheap, 2), "chainbed": ONE(chainbed), "freightcrane": (freightcrane, 4), "boxstack": (boxstack, 4), "roadtruck": (roadtruck, 2),
          "yardlight": ONE(yardlight), "scalehouse": ONE(scalehouse), "masttall": ONE(lambda: mast(0)), "mastlow": ONE(lambda: mast(1)), "dish": (dish, 2), "vinerow": (vinerow, 3), "barrels": (barrels, 2)}
CUT = {"derrick": 38, "masttall": 69, "mastlow": 50, "sawhall": 28, "turbine": 27, "retorts": 27, "chainforge": 30, "relayhall": 25, "presshouse": 28}

if __name__ == "__main__":
    outpost_fifth.main(TOWNS, MARKS, PIECES, CUT)
