"""The fourth nine planet outposts: two houses each (`vx_oh_<town>_0`, `_1`), their
landmarks (`vx_om_*`), and the pieces laid out over their ground (`vx_ob_*`: the
lips of hot pools, lightning rods, the skirts of steel decks, a company wall, bottle kilns,
lift nets, reed).

    python3 outpost_fourth.py [name ...]     then import in Godot

Same rules as outpost_third.py, whose helpers and `CUT` it shares. The plans are
in godot/src/planets/towns/.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3
from outpost_homes import gable, planks
from outpost_marks import lattice, ring
from outpost_second import courses, drum, flue, lamp, ribs, rod
from outpost_third import halves, hip, vault
from settlement import dome, door, pane, patch

Model = V.Model
STEP = 32


# ------------------------------------------------------------------ houses


def brimstone(v):
    """Bath keepers: thick plaster stained by the springs, copper roofs gone green."""
    m = Model(66, 40, 36)
    if v == 0:
        m.block(-26, -8, 0, 26, 13, 13, "fabric_oat", 1)
        m.fill((m.g > 0) & (noise3(m.g.shape, 7.0, 301) > 0.62), "ochre")
        m.box(-26.5, -8.6, 0, 26.5, 13.6, 2.4, "rock4")
        hip(m, -26, 26, -8, 13, 13, 8, ("teal2", "st_beetle2", "teal2"), 3)
        for x in (-24, -8, 8, 24):
            m.bar((x, -11, 0), (x, -11, 13), 0.9, "bark2")
        door(m, -16, -8, 8, 9, "rust2")
        for x in (0, 15):
            pane(m, x, -8, 4, 7, 5)
        flue(m, 8, 5, 16, 29, "copper", 1.7)
        drum(m, 28, -4, 0, 7, 4, "wood_warm2")                 # a tub that steams at the door
        drum(m, 28, -4, 6, 7.4, 3.2, "liq_lit")
    else:
        m.block(-21, -8, 0, 9, 13, 20, "ochre2", 1)
        m.box(-21.5, -8.6, 9.6, 9.5, 13.4, 11, "bark2")
        hip(m, -21, 9, -8, 13, 20, 8, ("copper", "rust2", "copper"), 2.5)
        m.block(9, -5, 0, 25, 13, 10, "fabric_oat", 1)
        hip(m, 9, 25, -5, 13, 10, 5, ("teal2", "st_beetle2"), 2)
        door(m, -12, -8, 8, 9, "teal2")
        pane(m, 1, -8, 3, 6, 4.6)
        for x in (-14, -3):
            pane(m, x, -8, 13, 6, 4.6)
        pane(m, 17, -5, 3.4, 7, 4)
        flue(m, -13, 5, 22, 33, "rock4")
    return m


def tempest(v):
    """Storm watchers: low, dark and earthed. The rod on the roof is not for show."""
    m = Model(66, 38, 44)
    if v == 0:
        m.block(-27, -9, 0, 27, 13, 10, "st_ash", 3)
        m.block(-25, -7, 10, 25, 11, 13, "gunmetal", 4)
        m.box(-27.3, -9.3, 7.4, 27.3, -8.4, 8.4, "opt_yellow2")
        for x in range(-22, 23, 9):
            m.box(x, -7.4, 10, x + 1.4, 11.4, 14, "gunmetal2")
        door(m, -15, -9, 8, 8, "opt_yellow2")
        for x in (-2, 9, 20):
            pane(m, x, -9, 3.4, 6, 3.4)
        x0, y0 = 14, 3
    else:
        m.block(-24, -9, 0, 6, 13, 14, "gunmetal", 2)
        m.block(-25, -10, 13.6, 7, 14, 16, "st_ash", 3)
        dome(m, 17, 3, 10.5, 13, ("st_ash", "gunmetal", "st_slate"), 311, wall=4)
        m.box(-24.3, -9.4, 10.6, 6, -8.6, 11.6, "opt_yellow2")
        door(m, -14, -9, 8, 9, "opt_yellow2")
        pane(m, -2, -9, 4, 6, 4.4)
        pane(m, 17, -7.6, 3, 6, 4)
        x0, y0 = -16, 4
    m.bar((x0, y0, 12), (x0, y0, 38), 0.8, "copper")           # rod, insulators, a wire to the ground
    for z in (18, 21, 24):
        m.dot(x0, y0, z, "ivory", 2.0)
    m.dot(x0, y0, 39, "corv_gold", 1.5)
    m.bar((x0, y0, 30), (x0 + 11, -8, 11), 0.35, "copper")
    m.bar((x0 + 11, -9.6, 11), (x0 + 11, -9.6, 0), 0.5, "copper")
    return m


def paradox(v):
    """One house and its reflection: the same rooms, the same lamp, the other way round."""
    m = Model(66, 40, 38)
    a, b = ("oru_pale", "teal2") if v == 0 else ("oru_plum", "corv_gold2")
    m.block(-25, -8, 0, 3, 13, 18, a, 0.5)
    m.block(3, -8, 0, 25, 13, 10, "oru_stone3", 0.5)
    for x, w in ((-25.4, 28.8), (3, 22.4)):
        m.box(x, -8.6, 0, x + w, 13.4, 2, "oru_stone2")
    for i in range(9):                                        # one roof pitched to the west, one to the east
        m.box(-28 + i * 1.2, -11, 17 + i, 4.5, 15, 18 + i, b if i % 3 else "oru_stone2")
    for i in range(6):
        m.box(3, -11, 10 + i, 28 - i * 2.4, 15, 11 + i, "oru_stone2" if i % 3 else b)
    m.box(-25.3, -8.7, 10, 3, -7.8, 11.2, b)
    door(m, 12, -8, 8, 9, b)
    pane(m, 21, -8, 3.4, 4.6, 4.6)
    for x in (-18, -5):
        pane(m, x, -8, 3.4, 6, 4.6)
        pane(m, x, -8, 12.4, 6, 3.8)
    flue(m, -4, 6, 24, 35, "oru_stone2")
    if v:
        m.g = m.g[::-1].copy()
    return m


def rivet(v):
    """Tank houses: what was a drum of plate has a door in it now."""
    m = Model(66, 40, 34)
    X, Y, Z = m._grid()
    if v == 0:
        for x in (-19, 0, 19):
            m.block(x - 3, -7, 0, x + 3, 11, 5, "opt_iron", 0.5)
        on = ((Y - 2) / 10.6) ** 2 + ((Z - 12.4) / 11) ** 2 < 1
        on = on & (np.abs(X) < 27 - np.clip(np.hypot(Y - 2, Z - 12.4) - 6, 0, 9) * 0.5)
        m.fill(on, "rust2")
        m.fill(on & (noise3(m.g.shape, 7.0, 321) > 0.6), "rusty")
        for x in (-22, -7.4, 7.4, 22):                         # straps, and heads all the way round them
            m.fill((((Y - 2) / 11.3) ** 2 + ((Z - 12.4) / 11.7) ** 2 < 1) & (np.abs(X - x) < 1.6), "opt_iron")
            for i in range(9):
                q = math.pi * (0.95 + i / 8.0 * 1.1)
                m.dot(x, 2 + math.cos(q) * 11.4, 12.4 - math.sin(q) * 11.8, "steel", 0.8)
        m.block(-6, -12, 0, 6, 0, 14, "opt_yellow2", 0.5)
        m.box(-7, -13, 13.6, 7, 0, 15, "opt_iron")
        door(m, 0, -12, 8, 10, "teal2")
        for x in (-15, 15):
            m.dot(x, -8.2, 13, "opt_iron", 4.0)
            m.dot(x, -9.6, 13, "window", 2.9)
        flue(m, 16, 3, 20, 32, "opt_iron", 1.6)
    else:
        m.block(-24, -9, 0, 24, 13, 15, "steel2", 0.5)
        m.fill((m.g > 0) & (noise3(m.g.shape, 7.0, 322) > 0.6), "rusty")
        for x in (-24, -12, 0, 12, 24):
            m.box(x - 0.9, -9.6, 0, x + 0.9, -8.6, 15, "opt_iron")
            for z in np.arange(1.6, 15, 2.6):
                m.dot(x, -9.8, z, "steel", 0.7)
        on = vault(m, -26, 26, 2, 13, 14, 8, "rust2")
        m.fill(on & (np.mod(X, 2.6) < 0.9), "rusty")
        door(m, -6, -9, 8, 10, "opt_yellow2")
        for x in (-18, 6, 18):
            pane(m, x, -9, 4.4, 6, 4.6)
        drum(m, 14, 6, 18, 28, 4, "opt_iron")
        m.fill((np.abs(np.hypot(X - 14, Y - 6) - 4) < 0.7) & (np.abs(Z - 24) < 0.8), "opt_yellow2")
    return m


def shingles(m, x0, x1, cy, ry, z0, rise, seed, mats=("st_wine", "red_dark", "gb_hide"), over=3.0):
    """A Vharr roof: rows of shell laid like slates over a bowed frame, a bone ridge with a horn at each end."""
    X, Y, Z = m._grid()
    u = np.abs(Y - cy) / ry                                   # 0 at the ridge, 1 at the eaves
    mid, half = (x0 + x1) / 2.0, (x1 - x0) / 2.0 + over
    lift = 2.6 * (np.abs(X - mid) / half) ** 3                # its ends turn up a little
    top = z0 + rise * (1 - np.clip(u, 0, 1)) ** 1.3 + lift
    on = (u <= 1) & (np.abs(X - mid) <= half - 2.5 * u) & (Z < top) & (Z >= top - 5) & (Z > z0 - 1.6)
    row = np.floor(np.abs(Y - cy) / 2.7)
    col = np.floor((X + 1.7 * np.mod(row, 2)) / 3.4)
    tone = np.mod(np.sin(row * 12.9 + col * 78.2 + seed) * 437.5, 1)
    m.fill(on, mats[0])
    m.fill(on & (tone < 0.34), mats[1])
    m.fill(on & (tone > 0.86), mats[2])
    m.fill(on & (np.mod(np.abs(Y - cy), 2.7) > 2.1), "umbra_black")
    m.fill(on & (np.mod(np.abs(Y - cy), 2.7) < 0.6) & (tone > 0.5), mats[2])
    m.fill((np.abs(Z - z0 - 0.4 - lift) < 1.0) & (np.abs(u - 0.97) < 0.05) & (np.abs(X - mid) <= half - 2.4), "bark2")
    m.bar((x0 - over, cy, z0 + rise + 2.2), (x0 + 3, cy, z0 + rise + 0.6), 1.0, "ivory2")
    m.bar((x0 + 3, cy, z0 + rise + 0.6), (x1 - 3, cy, z0 + rise + 0.6), 1.0, "ivory2")
    m.bar((x1 - 3, cy, z0 + rise + 0.6), (x1 + over, cy, z0 + rise + 2.2), 1.0, "ivory2")
    for s, x in ((-1, x0 - over), (1, x1 + over)):
        m.bar((x, cy, z0 + rise + 2.2), (x + s * 2.4, cy, z0 + rise + 6), 1.0, "ivory", 0.4)


def reedwall(m, x0, x1, y0, y1, z0, z1, seed):
    """Mats of mire reed between dark posts."""
    X, Y, Z = m._grid()
    m.block(x0, y0, z0, x1, y1, z1, "wood_warm2", 0.5)
    on = (X > x0) & (X < x1) & (Y > y0 - 1) & (Y < y0 + 1.2) & (Z > z0) & (Z < z1) & (m.g > 0)
    weave = np.mod(np.floor(X / 2.0) + np.floor(Z / 1.5), 2) < 1
    m.fill(on & weave, "fabric_oat2")
    m.fill(on & (noise3(m.g.shape, 7.0, seed) > 0.66), "wood_warm2")
    for x in np.linspace(x0, x1, max(2, int((x1 - x0) / 11) + 1)):
        m.box(x - 0.9, y0 - 1.0, 0, x + 0.9, y0 + 0.6, z1, "bark2")
    m.box(x0 - 0.6, y0 - 1.2, z0 - 1.2, x1 + 0.6, y1 + 0.6, z0 + 0.4, "bark2")


def stilts(m, x0, x1, y0, y1, z, n=4):
    for x in np.linspace(x0 + 1.5, x1 - 1.5, n):
        for y in (y0 + 1, y1 - 1):
            m.bar((x, y, 0), (x, y, z), 1.2, "bark2")


def chorus(v):
    """Mire folk: reed walls up off the wet, a roof of old shell, the catch hung out to dry."""
    m = Model(66, 42, 40)
    if v == 0:
        stilts(m, -25, 25, -9, 13, 5)
        m.box(-26, -15, 4.4, 26, 13, 6, "bark")                 # the porch runs along the front
        planks(m, -26, 26, -15.2, 4.4, 6, "bark2", 4)
        reedwall(m, -23, 23, -7, 12, 6, 16, 331)
        shingles(m, -23, 23, 4.5, 11.5, 15.5, 12, 1.0)
        m.box(-4, -8.4, 6, 4, -7, 14.4, "bark2")
        m.box(-3, -8.8, 6, 3, -7.6, 13.6, "st_wine")
        for x in (-15, 13):
            pane(m, x, -7.6, 8.4, 7, 4.4)
        for i in range(3):
            m.box(-4, -19 + i * 1.6, 0, 4, -15 + i, 1.5 + i * 1.5, "bark")
        for x in (-25, 25):
            m.bar((x, -14, 6), (x, -14, 14), 0.8, "bark2")
        m.dot(-25, -14, 14.6, "lamp_amber", 1.5)
        m.sag((8, -13.6, 13), (25, -13.6, 13), 1.0, 0.4, "bark2")   # fish on a line
        for i in range(5):
            m.bar((10 + i * 3, -13.6, 12), (10 + i * 3, -13.6, 8.6), 0.8, ("vapour2", "copper", "steel2")[i % 3], 0.4)
        m.bar((8, -13.6, 6), (8, -13.6, 13), 0.7, "bark2")
    else:
        stilts(m, -17, 13, -7, 13, 5, 3)
        m.box(-18, -13, 4.4, 28, 13, 6, "bark")
        planks(m, -18, 28, -13.2, 4.4, 6, "bark2", 4)
        stilts(m, 15, 27, -11, 12, 5, 2)
        reedwall(m, -15, 11, -6, 12, 6, 18, 332)
        shingles(m, -15, 11, 5, 10.5, 17.5, 11, 2.0, ("red_dark", "st_wine", "gb_hide"))
        m.box(-11, -7.4, 6, -3, -6, 15, "bark2")
        m.box(-10, -7.8, 6, -4, -6.6, 14, "gb_hide")
        pane(m, 5, -6.6, 9, 6, 5)
        for i in range(3):
            m.box(-11, -17 + i * 1.6, 0, -3, -13 + i, 1.5 + i * 1.5, "bark")
        for x in (15, 27):                                    # an open side for barrels and nets
            m.bar((x, -10, 6), (x, -10, 17), 0.9, "bark2")
        for i in range(9):
            m.box(12, -12 + i * 2.8, 17 + i * 0.4, 29, -9.4 + i * 2.8, 18 + i * 0.4, "wood_warm2" if i % 2 else "fabric_oat2")
        drum(m, 19, 4, 6, 12, 3.4, "wood_warm2")
        drum(m, 19, 4, 8, 9, 3.7, "gunmetal")
        drum(m, 25, 0, 6, 11, 3.0, "wood_warm")
        m.dot(21, -10, 15.4, "lamp_amber", 1.5)
    return m


def _hex(X, Z, cx, cz, r):
    """How far out of a flat-topped hexagon's middle (1 at its edge)."""
    x, z = np.abs(X - cx), np.abs(Z - cz)
    return np.maximum(z / (r * 0.866), (x * 0.866 + z * 0.5) / (r * 0.866))


def lattice_house(v):
    """Vharr housing out of one mould: six-sided cells stacked where there was room."""
    m = Model(66, 40, 40)
    X, Y, Z = m._grid()
    r = 10.4
    dx, dz = r * 1.5, r * 0.866
    cells = [(-1, 1, "door"), (0, 0, None), (0, 2, "on"), (1, 1, "on")] if v == 0 else [(-1, 0, None), (0, 1, "door"), (1, 0, "on"), (1, 2, "on"), (-1, 2, None)]
    for i, (a, b, what) in enumerate(cells):
        cx, cz = a * dx, b * dz + 1
        h = _hex(X, Z, cx, cz, r)
        y0 = -8.5 + (i % 3) * 1.6
        deep = (Y > y0) & (Y < 12 - (i % 2) * 2)
        m.fill((h < 1) & deep, ("oru_plum3", "umbra_black", "oru_plum2")[i % 3])
        m.fill((h < 1.02) & (h > 0.84) & (Y > y0 - 1) & (Y < y0 + 2), "ivory2")
        m.fill((h < 1.03) & (h > 0.93) & (np.abs(np.mod(Y, 6) - 3) < 0.6) & deep, "red2")
        if what == "on":                                      # lit wax behind a skin
            m.fill((h < 0.8) & (Y > y0) & (Y < y0 + 1.4), "lamp_amber" if i % 2 else "window")
            for q in (_hex(X, Z, cx + 3.4, cz, 4.4), _hex(X, Z, cx - 3.4, cz + 3, 4.4)):
                m.fill((np.abs(q - 1) < 0.10) & (h < 0.84) & (Y > y0 - 0.4) & (Y < y0 + 0.6), "oru_plum3")
        elif what == "door":
            m.fill((h < 0.8) & (Y > y0 - 1) & (Y < y0 + 5), 0)
            m.fill((h < 0.8) & (Y > y0 + 4) & (Y < y0 + 5.2), "lamp_red_dim")
        else:
            m.fill((h < 0.8) & (Y > y0) & (Y < y0 + 1.2), "oru_plum2")
    for x in (-24, 24):
        m.bar((x, -8, 0), (x, -8, 9), 1.2, "umbra_black", 0.8)
        m.dot(x, -8, 11, "lamp_amber", 1.9)
    return m


def pithead(v):
    """Pitmen's rows: brick below, whitewash above, a coal hole and a bench."""
    m = Model(66, 40, 38)
    if v == 0:
        m.block(-28, -8, 0, 28, 13, 13, "rust2", 0.5)
        courses(m, -28, 28, -8, 0, 13, "rust", 2.4)
        m.box(-28.4, -8.5, 6.6, 28.4, 13.4, 13.4, "atlas_cream")
        gable(m, -28, 28, -8, 13, 13.4, 9, ("rust", "rust2", "rust"), 2)
        for s in (-1, 1):                                     # two front doors, one roof
            door(m, s * 7, -8, 7, 10, ("banner", "corv_navy")[s > 0])
            pane(m, s * 18, -8, 4.4, 8, 5)
        for x in (-14, 14):
            flue(m, x, 5, 18, 32, "rust2")
        m.box(-3, -12, 0, 3, -9.6, 3, "wood_warm2")
    else:
        m.block(-24, -8, 0, 12, 13, 12, "wood_warm2", 0.5)
        planks(m, -24, 12, -8, 0, 12, "bark2", 3)
        gable(m, -24, 12, -8, 13, 12, 10, ("bark2", "rust2", "rust2"), 3)
        m.block(12, -4, 0, 27, 12, 9, "rust2", 0.5)
        courses(m, 12, 27, -4, 0, 9, "rust", 2.4)
        for i in range(5):
            m.box(11.6, -6 + i * 4, 9 + i * 0.5, 28, -2 + i * 4, 10 + i * 0.5, "opt_iron" if i % 2 else "gunmetal")
        door(m, -5, -8, 8, 9, "banner")
        pane(m, -16, -8, 4, 7, 5)
        pane(m, 5, -8, 4, 5, 5)
        pane(m, 19, -4, 3, 6, 4)
        flue(m, -16, 6, 16, 32, "rust2")
        for i in range(12):                                   # coal by the wall
            m.dot(22 + math.cos(i * 2.4) * i * 0.32, -8 + math.sin(i * 2.4) * i * 0.2, 1.2 + (12 - i) * 0.12, "dark", 1.5)
    return m


def severance(v):
    """Either side of the wall: a company block with a number on it, and what people built without one."""
    m = Model(66, 40, 34)
    if v == 0:
        m.block(-27, -9, 0, 27, 13, 13, "st_belly", 0.5)
        m.box(-27.4, -9.4, 0, 27.4, 13.4, 2.4, "st_belly2")
        for x in range(-27, 28, 9):
            m.box(x - 0.5, -9.5, 0, x + 0.5, -8.6, 13, "st_belly2")
        m.box(-27.4, -9.5, 10, 27.4, -8.6, 11.6, "orange")
        m.block(-28, -10, 13, 28, 14, 15, "vapour2", 0.5)
        for x in (-18, 0, 18):
            m.block(x - 5, 0, 15, x + 5, 8, 18.4, "st_belly2", 0.5)
            m.box(x - 4, -0.6, 16, x + 4, 0.4, 17.6, "dark")
        door(m, -22.5, -9, 6.5, 9, "orange2")
        for x in (-13.5, -4.5, 4.5, 13.5):
            pane(m, x, -9, 4, 5, 4.4)
        m.box(19, -9.8, 3, 26, -8.8, 9, "stencil")             # its number
        for x in (20.6, 23.4):
            m.box(x, -10.2, 4, x + 0.9, -9.6, 8, "corv_navy")
        m.box(21, -10.2, 6, 24, -9.6, 6.8, "corv_navy")
    else:
        rnd = random.Random(341)
        m.block(-21, -8, 0, 13, 12, 12, "wood_warm2", 0.5)
        for i in range(12):                                   # sheets of whatever the works threw out
            x = -21 + i * 2.9
            m.box(x, -8.8, 0, x + 2.7, -7.8, 12 - rnd.uniform(0, 1.6), rnd.choice(("rusty", "wood_warm", "st_belly2", "fabric_rust", "opt_yellow2", "wood_warm2", "banner")))
        for i in range(8):                                    # one slope of roof, stones to hold it
            m.box(-24, -11 + i * 3.1, 11 + i * 0.7, 16, -7.8 + i * 3.1, 12.2 + i * 0.7, ("rusty", "opt_iron", "rust2")[i % 3])
        for x, y in ((-18, -5), (-6, 1), (6, -4), (12, 6), (-14, 8)):
            m.dot(x, y, 14 + (y + 8) * 0.22, "rock4", 1.7)
        door(m, -9, -8.8, 7, 9, "blue2")
        pane(m, 3, -8.8, 4, 6, 4.4)
        for x in (15, 27):
            m.bar((x, -8, 0), (x, -8, 12), 0.7, "bark2")
        for i in range(6):                                    # a striped cloth to sit under
            m.box(13 + i * 2.6, -10, 12 - i * 0.25, 15.6 + i * 2.6, 8, 13 - i * 0.25, "fabric_oat" if i % 2 else "fabric_rust")
        drum(m, 21, -3, 0, 6, 2.6, "rusty")
        m.dot(21, -3, 6.6, "fire_orange", 1.7)
        flue(m, -16, 5, 15, 27, "opt_iron", 1.5)
    return m


def driftbone(v):
    """Potters: brick from their own clay, slate, and shelves of ware by the door."""
    m = Model(66, 40, 36)
    if v == 0:                                               # a low pair of cottages
        m.block(-26, -8, 0, 26, 13, 13, "rust", 0.5)
        m.fill((m.g > 0) & (noise3(m.g.shape, 6.0, 351) > 0.62), "rust2")
        courses(m, -26, 26, -8, 0, 13, "rust2", 2.4)
        m.box(-26.6, -8.8, 0, 26.6, 13.6, 2, "rock3")
        gable(m, -26, 26, -8, 13, 13, 9, ("st_belly2", "gunmetal", "st_belly2"), 2)
        door(m, -5, -8, 7, 9, "teal2")
        door(m, 5, -8, 7, 9, "blue2")
        for x in (-18, 18):
            pane(m, x, -8, 4, 8, 5)
        flue(m, 0, 4, 18, 29, "rust2", 2.6)
        for x in (-1.2, 1.2):
            drum(m, x, 4, 28.6, 31.4, 0.9, "rust")
    else:                                                    # a shop with its room over it
        m.block(-20, -8, 0, 10, 13, 21, "rust", 0.5)
        m.fill((m.g > 0) & (noise3(m.g.shape, 6.0, 352) > 0.6), "rust2")
        courses(m, -20, 10, -8, 0, 21, "rust2", 2.4)
        m.box(-20.6, -8.8, 0, 10.6, 13.6, 2, "rock3")
        m.box(-20.6, -8.6, 11, 10.6, -7, 12.4, "fabric_oat")
        gable(m, -20, 10, -8, 13, 21, 8, ("st_belly2", "gunmetal", "st_belly2"), 2)
        door(m, -13, -8, 7, 9, "teal2")
        pane(m, 1, -8, 3.4, 11, 6)
        for x in (-13, 2):
            pane(m, x, -8, 14, 6, 4.6)
        flue(m, 6, 6, 24, 33, "rust2", 2.0)
        m.block(10, -3, 0, 27, 13, 9, "rock4", 0.5)
        for i in range(8):
            m.box(9, -5 + i * 2.4, 9 + i * 0.7, 28, -2.4 + i * 2.4, 10 + i * 0.7, "rusty" if i % 3 else "opt_iron")
        pane(m, 19, -3, 3, 7, 4)
        for z in (3, 7):                                     # ware for sale
            m.box(12, -8, z, 27, -5, z + 0.8, "wood_warm2")
        for x in (12, 26):
            m.box(x, -8, 0, x + 1, -5, 8, "bark2")
        for i in range(10):
            m.dot(13.8 + (i % 5) * 2.8, -6.6, (4.8, 8.8)[i // 5], ("fabric_oat", "teal2", "rust", "ivory", "blue2")[(i * 3) % 5], 1.15)
    return m


# --------------------------------------------------------------- landmarks


def bathhouse(_s=0):
    """Brimstone Outpost: domes over the hottest spring, open in front so the water can get out."""
    m = Model(108, 56, 58)
    X, Y, Z = m._grid()
    m.block(-50, -16, 0, 50, 20, 4, "rock4", 2)
    for s in (-1, 1):
        a, b = sorted((s * 17, s * 47))
        m.block(a, -11, 4, b, 17, 20, "fabric_oat", 1)
        m.box(a - 0.6, -11.6, 4, b + 0.6, 17.6, 7, "teal2")
        m.box(a - 0.8, -12, 18.6, b + 0.8, 18, 20.6, "ochre")
        dome(m, s * 32, 3, 13.4, 15, ("teal2", "st_beetle2", "teal2"), 361 + s, z0=20.0, wall=1.5)
        m.bar((s * 32, 3, 34), (s * 32, 3, 39), 0.9, "corv_gold", 0.4)
        for x in (23, 32, 41):
            m.fill((np.abs(X - s * x) < 2.8) & (np.abs(Y + 11) < 1) & (Z > 8) & (Z < 13), "window")
            m.fill((np.hypot(X - s * x, Z - 13) < 2.8) & (np.abs(Y + 11) < 1) & (Z >= 13), "window")
            m.fill((np.abs(np.hypot(X - s * x, np.maximum(Z - 13, 0)) - 3.4) < 0.7) & (np.abs(Y + 11.4) < 0.9) & (Z > 7.4), "ochre2")
        lamp(m, s * 46, -14.6, 14)
    m.block(-19, -13, 4, 19, 18, 30, "fabric_oat", 1)            # the middle hall and its great arch
    m.box(-19.8, -13.8, 28.4, 19.8, 18.8, 30.6, "ochre")
    arch = (np.abs(X) < 12) & (Z > 4) & (np.hypot(X, np.maximum(Z - 13, 0)) < 12)
    m.fill(arch & (Y < 9), 0)
    m.fill((np.abs(np.hypot(X, np.maximum(Z - 13, 0)) - 13) < 1.1) & (np.abs(Y + 13.6) < 1.4) & (Z > 4), "teal2")
    m.fill(arch & (Y >= 8) & (Y < 9.4), "st_teal")
    m.fill(arch & (Y >= 7.6) & (Y < 9) & (np.mod(X + Z, 4) < 0.6), "ochre2")
    m.fill((np.abs(X) < 11) & (Y < 8) & (Y > -20) & (Z > 1) & (Z < 5), "liq_lit")            # the spring
    m.fill((np.abs(X) < 11) & (Y < -14) & (Z < 5), "liq_lit")
    for s in (-1, 1):
        m.block(s * 12.6 - 1.8, -22, 0, s * 12.6 + 1.8, -13, 6.4, "rock4", 0.5)
        m.dot(s * 8, 4, 16, "lamp_amber", 1.8)
    dome(m, 0, 2, 17, 20, ("teal2", "st_beetle2", "teal2"), 363, z0=30.0, wall=2)
    X2 = np.arctan2(Y - 2, X)
    m.fill((np.abs(np.hypot(X, Y - 2) - 17) < 1.2) & (np.abs(Z - 31) < 1.3), "corv_gold2")
    m.fill((np.hypot(X, Y - 2) < 5) & (Z > 48) & (Z < 53), "ochre")                       # where the steam leaves
    m.fill((np.hypot(X, Y - 2) < 5.2) & (Z > 49) & (Z < 52) & (np.mod(X2 * 4 / math.pi, 1) < 0.5), "dark")
    dome(m, 0, 2, 5.6, 4, ("teal2", "teal2", "teal2"), 364, z0=52.6)
    return m


def stormcoil(step=0):
    """Camp Tempest: a coil that catches the lightning, and what jumps off it while it waits."""
    m = Model(76, 50, 92)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.block(-25, -20, 0, 25, 20, 4, "gunmetal", 5)
    m.fill((d < 19) & (Z < 9), "st_ash")
    m.fill((d < 19) & (d > 17.4) & (np.abs(Z - 8) < 0.9), "opt_yellow2")
    for i in range(6):                                        # insulators it stands on
        q = math.tau * (i + 0.5) / 6
        for z in range(9, 20, 3):
            drum(m, math.cos(q) * 12, math.sin(q) * 12, z, z + 1.8, 3.0, "ivory")
            drum(m, math.cos(q) * 12, math.sin(q) * 12, z + 1.8, z + 3, 2.0, "ivory2")
    drum(m, 0, 0, 20, 23, 16, "gunmetal2")
    r = np.interp(Z, (23, 62), (12, 7.4))
    core = (d < r) & (Z >= 23) & (Z < 62)
    m.fill(core, "copper")
    m.fill(core & (np.mod(Z + a / math.tau * 2.4, 2.4) < 0.8), "rust2")       # a few thousand turns of wire
    for i in range(4):
        q = math.tau * i / 4 + 0.6
        m.bar((math.cos(q) * 14, math.sin(q) * 14, 22), (math.cos(q) * 9, math.sin(q) * 9, 63), 1.0, "opt_iron2")
    drum(m, 0, 0, 62, 65, 9, "ivory")
    R = np.hypot(d - 15, (Z - 70) * 1.05)                      # the great ring on top
    m.fill(R < 6.4, "vapour2")
    m.fill((R < 6.4) & (np.mod(a * 12 / math.pi, 1) < 0.08), "steel2")
    m.fill((R < 6.4) & (np.abs(Z - 70) < 0.8), "opt_yellow2")
    m.fill((d < 11) & (np.abs(Z - 70) < 2), "steel2")
    m.bar((0, 0, 70), (0, 0, 88), 1.6, "copper", 0.6)
    m.dot(0, 0, 88.6, "jet_white", 2.0)
    rnd = random.Random(370 + step)
    for k in range(4):                                        # arcs, somewhere else every frame
        q = -math.pi * rnd.uniform(0.02, 0.98)
        p = np.array((math.cos(q) * 21, math.sin(q) * 18, 70 + rnd.uniform(-3, 3)))
        e = np.array((math.cos(q) * rnd.uniform(24, 32), math.sin(q) * rnd.uniform(17, 21), rnd.uniform(6, 40)))
        n = 8
        last = p
        for i in range(1, n + 1):
            t = i / n
            nxt = p + (e - p) * t + np.array((rnd.uniform(-3.4, 3.4), rnd.uniform(-2, 2), rnd.uniform(-2.4, 2.4))) * (1 if i < n else 0)
            m.bar(tuple(last), tuple(nxt), 0.75, "jet_pale" if i % 3 else "jet_white")
            if rnd.random() < 0.3:
                m.bar(tuple(nxt), tuple(nxt + np.array((rnd.uniform(-7, 7), 0, rnd.uniform(-8, 1)))), 0.45, "jet_blue")
            last = nxt
    door(m, 0, -20, 8, 8, "opt_yellow2")
    m.block(-7, -21, 0, 7, -15, 11, "st_ash", 0.5)
    m.box(-4, -21.6, 0, 4, -20.6, 8, "opt_yellow2")
    m.box(-3, -21.8, 9, 3, -20.8, 10.2, "jet_blue")
    return m


def twistring(_s=0):
    """Camp Paradox: a band with one side and one edge. Walk round it once and you come back left-handed."""
    m = Model(90, 44, 86)
    X, Y, Z = m._grid()
    m.block(-24, -14, 0, 24, 16, 4, "oru_stone", 5)
    m.block(-17, -10, 4, 17, 12, 8, "oru_stone3", 4)
    R = 33.0
    c = np.array((0.0, 1.0, 46.0))
    x, y, z = X - c[0], Y - c[1], Z - c[2]
    th = np.arctan2(z, x)
    rr = np.hypot(x, z) - R                                    # out along the band's own circle
    half = (th + math.pi / 2) / 2                              # half a turn on the way round
    u = rr * np.cos(half) + y * np.sin(half)                   # across its width
    w = -rr * np.sin(half) + y * np.cos(half)                  # through its thickness
    on = (np.abs(u) < 9.4) & (np.abs(w) < 1.7)
    m.fill(on, "oru_plum")
    m.fill(on & (w > 0.2), "oru_lilac")
    m.fill(on & (np.abs(np.mod(th * 14 / math.pi, 1) - 0.5) < 0.05), "oru_indigo")
    m.fill((np.abs(np.abs(u) - 9.2) < 1.2) & (np.abs(w) < 2.3), "corv_gold2")
    m.fill((np.abs(u) < 1.1) & (np.abs(w) < 2.1), "neon_cyan")  # one line, on both sides of it
    m.fill((np.abs(u) < 1.1) & (np.abs(w) < 2.1) & (np.mod(th * 14 / math.pi, 1) < 0.2), "oru_indigo")
    for s in (-1, 1):                                         # held by two claws of stone
        m.bar((s * 13, 1, 7), (s * 9, 1, 19), 3.0, "oru_stone2", 1.8)
        m.block(s * 20 - 2.4, -12, 4, s * 20 + 2.4, -7, 12, "oru_stone2", 1)
        m.dot(s * 20, -9.6, 13.6, "neon_cyan", 1.9)
    for i, (px, pz, k) in enumerate(((-13, 50, 3.6), (9, 58, 2.8), (4, 38, 3.0), (-4, 66, 2.0), (16, 44, 1.9))):   # chips that hang in the middle
        on = np.abs(X - px) + np.abs(Y - 1) * 1.1 + np.abs(Z - pz) * 0.6 < k * 1.5
        m.fill(on, ("oru_lilac", "oru_pale")[i % 2])
        m.fill(on & (X > px), ("oru_plum", "oru_lilac2")[i % 2])
    return m


def rivetpress(step=0):
    """Rivet Rest: the hammer that closed every deck in town, still closing."""
    m = Model(92, 48, 82)
    m.block(-43, -18, 0, 43, 20, 5, "opt_iron2", 2)
    for x in range(-39, 40, 6):
        m.dot(x, -18.4, 2.6, "steel", 1.0)
    m.block(-36, -9, 5, -14, 14, 62, "opt_yellow2", 2)           # a C of cast iron
    m.block(-36, -9, 50, -12, 14, 70, "opt_yellow2", 3)
    m.block(-14, 0, 50, 22, 14, 70, "opt_yellow2", 3)
    m.block(-36, -9, 5, 30, 14, 16, "opt_yellow2", 2)
    m.bar((-14, 2, 16), (-14, 2, 50), 5.0, "opt_yellow2")
    m.fill((m.g > 0) & (noise3(m.g.shape, 6.0, 381) > 0.66) & (m._grid()[2] > 5), "ochre2")
    m.block(-31, -9.8, 11, -19, -8, 46, "opt_iron", 1)           # a panel, ribs, heads
    for z in range(14, 46, 6):
        for x in (-29, -21):
            m.dot(x, -10, z, "steel", 1.2)
    for x in range(-32, 20, 7):
        for z in (53, 67):
            m.dot(x, -9.4 if x < -12 else -0.4, z, "steel", 1.3)
    m.box(-34, -9.8, 57, -14, -8.6, 63, "hazard_k")
    for i in range(4):
        for k in range(12):
            m.box(-33 + i * 5 + k * 0.25, -10.2, 57.4 + k * 0.45, -30.6 + i * 5 + k * 0.25, -9.4, 57.9 + k * 0.45, "opt_yellow")
    lift = (13.0, 2.0, 0.0)[step]
    x0 = 12.0
    rod(m, (x0, -5, 66), (x0, -5, 80), 7.4, "opt_iron")            # cylinder, ram and head
    rod(m, (x0, -5, 78), (x0, -5, 81), 8.6, "rusty")
    rod(m, (x0, -5, 38 + lift), (x0, -5, 66), 4.0, "steel")
    m.block(x0 - 8, -12, 30 + lift, x0 + 8, 3, 40 + lift, "opt_iron", 1.5)
    rod(m, (x0, -5, 26.6 + lift), (x0, -5, 30 + lift), 5.0, "steel2")
    m.block(x0 - 13, -15, 5, x0 + 13, 6, 21, "opt_iron", 1)
    m.box(x0 - 14, -16, 20, x0 + 14, 7, 22, "steel2")
    rod(m, (x0, -5, 22), (x0, -5, 26.4), 3.4 if step < 2 else 4.8, "furnace" if step else "ember")
    if step == 2:
        rnd = random.Random(5)
        for _ in range(16):
            q = rnd.uniform(-math.pi, 0.2)
            k = rnd.uniform(9, 19)
            m.dot(x0 + math.cos(q) * k, -5 + math.sin(q) * k * 0.6, 24 + rnd.uniform(-1, 8), "molten" if rnd.random() < 0.5 else "fire_orange", 0.8)
    for i in range(5):                                        # finished ones, cooling
        m.dot(33 + (i % 2) * 5, -8 + i * 5, 6, ("ember", "rusty", "opt_iron")[i % 3], 2.8)
        m.bar((33 + (i % 2) * 5, -8 + i * 5, 6), (33 + (i % 2) * 5, -8 + i * 5, 11), 1.3, ("furnace", "rusty", "opt_iron")[i % 3])
    m.bar((-32, 6, 70), (-32, 6, 79), 2.6, "rusty")
    m.bar((-32, 6, 74), (8, 0, 75), 1.4, "copper")
    for x in (-38, 38):
        lamp(m, x, -15, 17)
    return m


def smokehouse(_s=0):
    """Camp Chorus: where the whole camp's catch is hung and smoked. Open along the front, warm inside."""
    m = Model(116, 60, 60)
    X, Y, Z = m._grid()
    stilts(m, -50, 50, -17, 22, 6, 9)
    m.box(-53, -24, 5, 53, 23, 7, "bark")                       # deck
    planks(m, -53, 53, -24.2, 5, 7, "bark2", 4)
    m.fill((np.abs(X) < 53) & (Y > -24) & (Y < 23) & (Z >= 6.4) & (Z < 7) & (np.mod(X, 4) < 0.6), "bark2")
    m.block(-48, 14, 7, 48, 19, 24, "wood_warm2", 0.5)          # back wall; the ends in reed
    reedwall(m, -48, -31, -11, 19, 7, 24, 391)
    reedwall(m, 31, 48, -11, 19, 7, 24, 392)
    for x in range(-24, 25, 12):                              # posts of the open middle
        m.bar((x, -12, 7), (x, -12, 25), 1.5, "bark2")
        m.bar((x, -12, 19), (x - 5, -12, 25), 0.8, "bark2")
        m.bar((x, -12, 19), (x + 5, -12, 25), 0.8, "bark2")
    m.fill((np.abs(X) < 30) & (Y > -9) & (Y < -6.4) & (Z > 7) & (Z < 9), "ember")           # the long bed of coals
    m.fill((np.abs(X) < 30) & (Y > -9) & (Y < -7) & (Z >= 8) & (Z < 10) & (noise3(m.g.shape, 3.0, 393) > 0.6), "fire_orange")
    for y, z in ((-19, 17), (-13, 21)):                            # rows of eel and flatfish
        m.bar((-30, y, z), (30, y, z), 0.7, "bark2")
        for x in (-30, -11, 11, 30):
            m.bar((x, y, 7), (x, y, z), 0.9, "bark2")
        for i in range(23):
            x = -28 + i * 2.55 + (y > -15) * 1.1
            if abs(x) < 11:                                   # the way in stays clear
                continue
            n = 5.5 + (i * 7 % 5) * 0.8
            m.bar((x, y, z - 0.6), (x, y, z - n), 0.9, ("copper", "rust", "vapour2", "rust2")[(i * 3 + int(y)) % 4], 0.45)
    shingles(m, -48, 48, 7, 17, 24, 19, 3.0, over=5.0)
    for x in (-26, 0, 26):                                    # smoke lofts along the ridge
        m.block(x - 7, 1, 38, x + 7, 12, 47, "bark", 0.5)
        for z in (39, 41.4, 43.8):
            m.box(x - 6, 0.4, z, x + 6, 1.6, z + 1.2, "ember" if z < 43 else "bark2")
        gable(m, x - 7, x + 7, 1, 12, 47, 5, ("red_dark", "st_wine"), 1.6)
    for s in (-1, 1):                                         # doors, windows, barrels
        m.box(s * 39 - 4, -12.6, 7, s * 39 + 4, -11, 18, "bark2")
        m.box(s * 39 - 3, -13, 7, s * 39 + 3, -11.6, 17, "st_wine")
        m.dot(s * 32.6, -14, 17, "lamp_amber", 1.7)
        m.dot(s * 46.6, -14, 17, "lamp_amber", 1.7)
        for i, (x, y) in enumerate(((36, -21), (34, -15), (49, -13))):
            drum(m, s * x, y, 7, 13 + i % 2, 3.0, ("wood_warm2", "wood_warm")[i % 2])
            drum(m, s * x, y, 9, 10, 3.3, "gunmetal")
    for i in range(4):                                        # broad steps up from the landing
        m.box(-10, -30 + i * 1.7, 0, 10, -23, 1.6 + i * 1.6, "bark")
        m.box(-10, -30.2 + i * 1.7, 0.8 + i * 1.6, 10, -29.4 + i * 1.7, 1.6 + i * 1.6, "bark2")
    m.box(-49, -23, 7, -40, -18, 11, "wood_warm2")              # the gutting bench
    m.box(-49.6, -23.6, 11, -39.4, -17.4, 12, "steel2")
    for i in range(3):
        m.bar((-47.5 + i * 3, -22, 12.6), (-46.5 + i * 3, -18.6, 12.6), 0.8, "vapour2", 0.4)
    m.box(40, -23, 7, 49, -17, 10.5, "wood_warm")               # and a crate of ice
    m.box(41, -22, 10, 48, -18, 11.4, "rock_ice")
    return m


def combtower(_s=0):
    """Lattice Waypoint: the first cell anyone built here, and all the ones on top of it."""
    m = Model(80, 48, 90)
    X, Y, Z = m._grid()
    patch(m, (np.hypot(X / 36.0, Y / 20.0) < 1) & (Z < 4), ("umbra_black", "oru_plum3", "red_dark"), 401, 7.0)
    r = 7.2
    dx, dz = r * 1.5, r * 0.866
    rnd = random.Random(402)
    for a in range(-4, 5):                                     # a hive of cells, narrower as it climbs, one lean to it
        for b in range(0, 14):
            if (a + b) % 2:
                continue
            cx, cz = a * dx, b * dz + 6
            w = np.interp(cz, (0, 16, 40, 60, 86), (31, 33, 25, 18, 7)) * (1.0 if a < 1 else 0.86)
            if abs(cx + 2) > w:
                continue
            h = _hex(X, Z, cx, cz, r)
            back = 17 - cz * 0.10
            y0 = -14 + abs(cx) * 0.24 + cz * 0.10 + rnd.uniform(-1.2, 1.2)
            deep = (Y > y0) & (Y < back)
            m.fill((h < 1.02) & deep, rnd.choice(("oru_plum3", "umbra_black", "oru_plum2")))
            m.fill((h < 1.03) & (h > 0.80) & (Y > y0 - 1.2) & (Y < y0 + 1.6), "ivory2" if rnd.random() < 0.7 else "ivory")
            k = rnd.random()
            if k < 0.52:
                m.fill((h < 0.80) & (Y > y0 + 0.4) & (Y < y0 + 1.8), "lamp_amber" if k < 0.26 else "window")
                m.fill((h < 0.80) & (Z < cz - 2.6) & (Y > y0 - 0.2) & (Y < y0 + 1.8), "ochre")
            elif k < 0.74:
                m.fill((h < 0.80) & (Y > y0 - 1) & (Y < y0 + 5), 0)
                m.fill((h < 0.80) & (Y > y0 + 4.4) & (Y < y0 + 5.4), "red_glow_dim")
            else:
                m.fill((h < 0.80) & (Y > y0) & (Y < y0 + 1.2), "fabric_oat2")
    for i, (x, z, k) in enumerate(((-22, 30, 9), (19, 36, 11), (-9, 60, 7), (12, 14, 6), (-29, 14, 5))):     # what runs over
        m.bar((x, -13 + abs(x) * 0.22 + z * 0.1, z), (x, -13.6 + abs(x) * 0.22 + z * 0.1, z - k), 1.2, "ochre", 0.7)
        m.dot(x, -13.6 + abs(x) * 0.22 + z * 0.1, z - k, "lamp_amber", 1.4)
    for s in (-1, 1):
        for x, h in ((36, 26), (30, 15)):
            m.bar((s * x, -9, 0), (s * (x - 2), -8, h), 1.6, "umbra_black", 0.7)
            m.dot(s * (x - 2), -8, h + 1, "neon_violet", 1.8)
    return m


def headframe(step=0):
    """Pithead Depot: two wheels over the deep shaft, one winding up while the other lets down."""
    m = Model(90, 46, 88)
    X, Y, Z = m._grid()
    m.block(-20, -15, 0, 20, 16, 4, "rock4", 1)                 # the shaft's collar
    m.fill((np.abs(X) < 9) & (np.abs(Y) < 7) & (Z > 2), "dark")
    m.fill((np.abs(X) < 1) & (np.abs(Y) < 7) & (Z > 2) & (Z < 5), "opt_iron")
    for sy in (-1, 1):                                        # four legs, and the long stays behind them
        for sx in (-1, 1):
            m.bar((sx * 14, sy * 11, 3), (sx * 8, sy * 8, 66), 1.9, "war_red2")
        m.bar((14, sy * 11, 4), (38, sy * 13, 3), 1.6, "war_red2")
        m.bar((9, sy * 8, 62), (40, sy * 13, 3), 2.0, "war_red2")
        for z in range(14, 62, 12):
            w0, w1 = 14 - 6 * (z - 3) / 63.0, 14 - 6 * (z + 9) / 63.0
            y = sy * (11 - 3 * (z - 3) / 63.0)
            m.bar((-w0, y, z), (w0, y, z), 1.1, "red_dark")
            m.bar((-w0, y, z), (w1, y, z + 12), 0.8, "red_dark")
            m.bar((w0, y, z), (-w1, y, z + 12), 0.8, "red_dark")
    for z in (38, 64):
        for sx in (-1, 1):
            m.bar((sx * 10, -9, z), (sx * 10, 9, z), 1.1, "red_dark")
    m.box(-13, -12, 64, 13, 12, 66.4, "wood_warm2")
    for x in range(-13, 14, 4):
        m.bar((x, -12, 66), (x, -12, 71), 0.5, "opt_iron")
    m.box(-13, -12.4, 70.6, 13, -11.6, 71.6, "opt_iron")
    for y, way in ((-6, 1), (5, -1)):                           # the wheels
        c = (0.0, 76.0)
        ring(m, c, 9.6, 11.6, y - 1.2, y + 1.2, "opt_iron")
        ring(m, c, 11.0, 11.8, y - 0.5, y + 0.5, "steel")
        ring(m, c, 0, 2.4, y - 1.8, y + 1.8, "opt_yellow2")
        for i in range(6):
            q = math.tau * (i / 6.0 + way * step / 18.0)
            m.bar((c[0], y, c[1]), (math.cos(q) * 10, y, c[1] + math.sin(q) * 10), 0.7, "steel2")
        m.bar((-11, y, 75), (-5, y, 4), 0.45, "gunmetal2")       # one rope down the shaft, one to the engine
        m.bar((11, y, 78), (41, y, 14), 0.45, "gunmetal2")
    lift = (0, 9, 18)[step]
    m.block(-9, -5, 6 + lift, -1.4, 5, 19 + lift, "opt_yellow2", 0.5)          # a cage on its way
    m.box(-8, -5.6, 8 + lift, -2.4, -4.6, 17 + lift, "window")
    m.block(1.4, -5, 28 - lift, 9, 5, 41 - lift, "opt_yellow2", 0.5)
    m.box(2.4, -5.6, 30 - lift, 8, -4.6, 39 - lift, "dark")
    m.block(32, -14, 0, 45, 14, 15, "rust2", 0.5)                # the winding engine's house
    courses(m, 32, 45, -14, 0, 15, "rust", 2.4)
    for i in range(6):
        m.box(31 + i * 1.1, -15.6, 15 + i, 46 - i * 1.1, 15.6, 16 + i, "opt_iron" if i % 2 else "gunmetal")
    pane(m, 38.5, -14, 4, 6, 6)
    m.block(-44, -9, 0, -24, 8, 12, "wood_warm2", 0.5)            # the lamp room
    planks(m, -44, -24, -9, 0, 12, "bark2", 3)
    hip(m, -44, -24, -9, 8, 12, 6, ("opt_iron", "gunmetal"), 1.6)
    door(m, -34, -9, 7, 9, "banner")
    for s in (-1, 1):
        lamp(m, s * 18, -14, 13)
    m.bar((-24, -4, 10), (-13, -10, 8), 0.4, "bark2")
    return m


def clockgate(_s=0):
    """Severance Outpost: the only gate, and the clock that said when your day was over."""
    m = Model(90, 40, 84)
    X, Y, Z = m._grid()
    for s in (-1, 1):
        a, b = sorted((s * 14, s * 43))
        m.block(a, -11, 0, b, 13, 25, "st_belly", 1)
        m.box(a - 0.5, -11.6, 0, b + 0.5, 13.6, 3, "st_belly2")
        m.box(a - 0.6, -11.8, 19.4, b + 0.6, 13.8, 21.4, "orange2")
        m.block(a - 1, -12, 25, b + 1, 14, 27.6, "vapour2", 1)
        for x in (21, 29, 37):
            pane(m, s * x, -11, 8, 5, 7)
        for x in (18, 25, 32, 39):
            m.box(s * x - 1, -8, 27.6, s * x + 1, 8, 29, "st_belly2")
        m.block(s * 38 - 3, 2, 27, s * 38 + 3, 8, 38, "rusty", 0.5)
        lamp(m, s * 16, -14, 17)
    m.block(-15, -11, 21, 15, 13, 62, "st_belly", 1)              # the tower stands over the road
    m.block(-15, -11, 0, -11, 13, 22, "st_belly2", 0.5)
    m.block(11, -11, 0, 15, 13, 22, "st_belly2", 0.5)
    for x in (-15, -5, 5, 15):
        m.box(x - 0.8, -11.8, 22, x + 0.8, -10.6, 62, "st_belly2")
    m.box(-15.8, -11.9, 21, 15.8, 13.8, 23.4, "orange2")
    m.block(-17, -13, 61, 17, 15, 64, "vapour2", 1)
    m.box(-10.8, -11.4, 24.6, 10.8, -10.6, 31, "corv_navy2")       # what the board over the gate says
    for i, w in enumerate((3, 2, 4, 2.4, 3.2)):
        m.box(-9 + i * 3.8, -12, 26, -9 + i * 3.8 + w * 0.7, -11.2, 29.6, "lamp_amber")
    c = (0.0, 47.0)
    ring(m, c, 0, 12.4, -13.4, -11, "opt_iron")
    ring(m, c, 0, 11.0, -13.9, -13, "stencil")
    for i in range(12):
        q = math.tau * i / 12
        m.bar((math.cos(q) * 8.6, -14, c[1] + math.sin(q) * 8.6), (math.cos(q) * 10, -14, c[1] + math.sin(q) * 10), 0.6 if i % 3 else 0.9, "corv_navy")
    m.bar((0, -14.4, c[1]), (3.2, -14.4, c[1] - 5.4), 1.0, "orange2")             # five o'clock, for good
    m.bar((0, -14.8, c[1]), (0, -14.8, c[1] + 8.4), 0.7, "corv_navy")
    ring(m, c, 0, 1.4, -15.2, -13, "orange2")
    hip(m, -13, 13, -8, 11, 64, 7, ("st_slate", "st_ash"), 1.4)
    m.bar((0, 1, 71), (0, 1, 80), 0.8, "opt_iron")
    m.block(-4, -2, 73, 4, 4, 76, "orange2", 1)                   # the siren
    for s in (-1, 1):
        m.bar((s * 3, 1, 74.6), (s * 8.6, 1, 74.6), 1.0, "opt_iron", 2.8)
    m.dot(0, 1, 81, "lamp_red", 1.5)
    m.bar((-11, -12, 20), (-7, -12, 20), 0.6, "opt_iron")
    m.bar((-9, -13, 19), (10, -13, 26), 0.9, "white2")            # the barrier, up since the last shift
    for i in range(5):
        k = i / 5.0 + 0.05
        m.bar((-9 + 19 * k, -13, 19 + 7 * k), (-9 + 19 * (k + 0.08), -13, 19 + 7 * (k + 0.08)), 1.1, "war_red")
    return m


def potbank(_s=0):
    """Fort Driftbone: the works. Throwing below, painting above, and a cart way through the middle."""
    m = Model(124, 52, 58)
    X, Y, Z = m._grid()
    m.block(-56, -10, 0, 56, 18, 28, "rust", 0.5)
    m.block(-14, -13, 0, 14, 18, 35, "rust", 0.5)               # the middle stands forward
    brick = m.g > 0
    m.fill(brick & (noise3(m.g.shape, 7.0, 411) > 0.6), "rust2")
    m.fill(brick & (noise3(m.g.shape, 5.0, 412) > 0.8), "rusty")
    m.fill(brick & (np.mod(Z, 2.4) < 0.5) & (noise3(m.g.shape, 2.0, 413) > 0.3), "rust2")
    m.fill(brick & (Z < 3), "rock3")
    for z in (15, 27):
        m.box(-56.6, -10.6, z, 56.6, -9, z + 1.3, "fabric_oat2")
    m.box(-14.6, -13.6, 27, 14.6, -12, 28.3, "fabric_oat2")
    gable(m, -56, 56, -10, 18, 28, 12, ("st_belly2", "gunmetal", "st_belly2", "gunmetal2"), 2)
    for i in range(12):                                       # the middle's own gable faces the yard
        m.box(-15.6 + i * 1.32, -14, 35 + i, 15.6 - i * 1.32, 6, 36 + i, "rust" if i % 3 else "rust2")
        for s in (-1, 1):
            x = s * (15.8 - i * 1.32)
            m.box(min(x, x + s * 1.8), -15, 35 + i, max(x, x + s * 1.8), 6, 36.6 + i, "gunmetal")
    arch = (np.abs(X) < 6.4) & (np.hypot(X, np.maximum(Z - 9, 0)) < 6.4)
    m.fill((np.hypot(X, np.maximum(Z - 9, 0)) < 8) & (Y < -12) & (Y > -14), "fabric_oat2")
    m.fill(arch & (Y < 6), 0)
    m.fill(arch & (Y >= 5) & (Y < 6.5), "window_dim")
    m.dot(0, -2, 14, "lamp_amber", 1.6)
    ring(m, (0.0, 40.0), 0, 3.4, -14.8, -13, "ivory")            # a clock, going
    ring(m, (0.0, 40.0), 3.2, 4.2, -15, -13, "bark2")
    m.bar((0, -15.2, 40), (0, -15.2, 42.6), 0.5, "bark2")
    m.bar((0, -15.2, 40), (1.8, -15.2, 39.4), 0.5, "bark2")
    for x in (-8, 0, 8):
        pane(m, x, -13, 19, 5, 6)
    for s in (-1, 1):
        for i in range(4):
            x = s * (20.5 + i * 10)
            pane(m, x, -10, 18.4, 6, 6)
            if i != 2:
                pane(m, x, -10, 5, 6, 7)
        door(m, s * 40.5, -10, 8, 11, "teal2")
        for x in (24, 48):
            flue(m, s * x, 8, 32, 47, "rust2", 2.4)
            drum(m, s * x, 8, 46.4, 50, 1.3, "rust")
        for z in (0, 4):                                      # boards of drying ware along the wall
            m.box(s * 25 - 8, -16, z + 2.6, s * 25 + 8, -12.4, z + 3.4, "wood_warm2")
        for x in (-8, 7):
            m.box(s * 25 + x, -16, 0, s * 25 + x + 1, -12.4, 8, "bark2")
        for i in range(12):
            m.dot(s * 25 - 6.4 + (i % 6) * 2.6, -14.4, 4.6 + (i // 6) * 4, ("fabric_oat", "ivory", "rust", "fabric_oat")[(i * 5) % 4], 1.2)
        lamp(m, s * 17.4, -17, 13)
    return m


# ------------------------------------------------ what lies over the ground


def poollip(k):
    """The edge of a hot pool: a fat round lip the water built itself, and what has dripped off it."""
    m = Model(STEP + 1, 20, 17)
    X, Y, Z = m._grid()
    rnd = random.Random(420 + k)
    front = -6.4 + 3.6 * np.abs(X / 17.0) ** 2.2
    t = np.interp(Y - front, (0, 2, 5, 9, 14), (5, 10, 12, 9.4, 3)) - np.abs(X / 17.0) ** 2 * 1.6
    on = (Y > front) & (Z < t)
    patch(m, on, ("fabric_oat", "ivory", "ochre"), 421 + k, 5.0, (0.3, 0.74))
    m.fill(on & (Z < 4) & (noise3(m.g.shape, 3.0, 424 + k) > 0.45), "copper")
    m.fill(on & (np.abs(np.mod(Z + np.sin(X * 0.5) * 0.7, 3.4)) < 0.6), "ochre2")
    for _ in range(9):                                        # drips
        x = rnd.uniform(-14, 14)
        y = -6.6 + 3.6 * abs(x / 17.0) ** 2.2
        m.bar((x, y + 0.6, rnd.uniform(6, 9)), (x, y, rnd.uniform(0, 3)), 1.2, rnd.choice(("ivory", "fabric_oat", "ochre")), 0.6)
    m.soft = False
    return m


def stormrod():
    """Tempest's: a mast that would rather it hit here than the roof."""
    m = Model(22, 20, 62)
    m.block(-6, -5, 0, 6, 6, 3, "st_ash", 1)
    lattice(m, 0, 0, 4, 1.4, 3, 34, "opt_iron", 4, 0.6)
    for z in (35, 38, 41):
        drum(m, 0, 0, z, z + 1.6, 3.0, "ivory")
    m.bar((0, 0, 34), (0, 0, 58), 0.9, "copper", 0.5)
    m.dot(0, 0, 58.6, "jet_pale", 1.6)
    m.bar((0, -5.4, 3), (0, -5.4, 0), 0.7, "copper")
    m.dot(0, -5.6, 4.4, "opt_yellow", 1.3)
    return m


def deckskirt(k):
    """The side of one of Rivet Rest's round decks: plate, a rolled edge, and a head as big as yours."""
    m = Model(STEP + 1, 14, 44)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 16.4) & (Y > -3) & (Y < 4) & (Z < 37), "rust2")
    m.fill((np.abs(X) < 16.4) & (Y > -3) & (Y < 4) & (Z < 37) & (noise3(m.g.shape, 6.0, 431 + k) > 0.58), "rusty")
    m.fill((np.abs(X) < 16.4) & (Y > -3) & (Y < 4) & (Z < 5) & (noise3(m.g.shape, 3.0, 434 + k) > 0.4), "ter_sand")
    for z0, z1 in ((33, 39.6), (3, 6)):
        m.fill((np.abs(X) < 16.4) & (Y > -4.6) & (Y < 5) & (Z >= z0) & (Z < z1), "opt_iron")
    m.fill((np.abs(X) < 16.4) & (Y > -4.8) & (Y < -3) & (np.abs(Z - 38.6) < 0.8), "opt_yellow2")
    m.box(-1.6, -4, 5, 1.6, -2.6, 33, "opt_iron")
    for z in (10, 19, 28):
        for x in (-8.4, 8.4):
            m.fill(((X - x) / 3.0) ** 2 + ((Y + 3) / 2.4) ** 2 + ((Z - z) / 3.0) ** 2 < 1, "steel" if (k + z) % 4 else "rusty")
    for x in np.arange(-14, 15, 4):
        m.dot(x, -4.8, 36, "steel", 1.0)
    if k == 1:
        m.dot(0, -5, 30, "lamp_amber", 1.8)
    m.soft = False
    return m


def cowall(k):
    """The company's wall: grey panels between posts, wire on top. 1 has been painted on, 2 has a lamp."""
    m = Model(STEP + 1, 18, 40)
    m.box(-16.4, -2.4, 0, 16.4, 2.4, 28, "st_belly")
    m.fill((m.g > 0) & (noise3(m.g.shape, 6.0, 441 + k) > 0.62), "vapour2")
    m.box(-16.4, -3.4, 0, 16.4, 3.4, 4, "st_belly2")
    m.box(-16.4, -3.2, 26, 16.4, 3.2, 28.6, "st_belly2")
    m.box(-16.4, -2.8, 21, 16.4, 2.8, 22.6, "orange2")
    m.block(-16.4, -4.4, 0, -11.6, 4.4, 31, "st_belly2", 0.5)
    for y in (-3.4, 3.4):
        m.bar((-14, y * 0.5, 30), (-14, y * 1.5, 37), 0.7, "opt_iron")
        for z in (0, 1):
            m.bar((-16.4, y * (0.9 + z * 0.5), 32.6 + z * 3.6), (16.4, y * (0.9 + z * 0.5), 32.6 + z * 3.6), 0.4, "steel2")
    if k == 1:                                                # crossed out, and a hand's width of colour
        m.box(-7, -3, 8, 11, -2.2, 18, "fabric_rust")
        for a, b in (((-6, 9), (2, 17)), ((2, 9), (-6, 17)), ((4, 9), (10, 17))):
            m.bar((a[0], -3, a[1]), (b[0], -3, b[1]), 0.9, "ivory")
    if k == 2:
        m.bar((-14, -3, 29), (-14, -7, 33), 0.6, "opt_iron")
        m.dot(-14, -7, 31.6, "lamp_white", 1.8)
    m.soft = False
    return m


def kiln(k):
    """A bottle kiln: brick, iron hoops, eight fires round its foot. 0 tall, 1 fat, 2 small."""
    r0, h, neck = ((15.5, 62, 4.6), (18.5, 50, 6.2), (12.0, 40, 4.0))[k]
    m = Model(int(r0 * 2) + 14, int(r0 * 2) + 14, h + 6)
    X, Y, Z = m._grid()
    d = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    r = np.interp(Z / h, (0, 0.10, 0.26, 0.40, 0.55, 0.72, 0.92, 1.0), (r0, r0 * 1.02, r0 * 0.98, r0 * 0.86, r0 * 0.62, neck * 1.2, neck, neck * 1.12))
    on = (d < r) & (Z < h)
    m.fill(on, "rust2")
    m.fill(on & (noise3(m.g.shape, 6.0, 421 + k) > 0.6), "rusty")
    row = np.floor(Z / 2.0)
    m.fill(on & (d > r - 1) & (np.mod(Z, 2.0) < 0.5) & (noise3(m.g.shape, 2.0, 424) > 0.28), "rock2")
    m.fill(on & (d > r - 1) & (np.mod(a * r0 / 3.4 + 0.5 * np.mod(row, 2), 1) < 0.13), "rock2")
    m.fill(on & (Z > h * 0.70) & (noise3(m.g.shape, 4.0, 427 + k) > 0.95 - (Z / h - 0.6) * 1.6), "soot")    # years of it
    m.fill((d < neck * 0.72) & (Z > h - 5), 0)
    m.fill((d < neck * 0.72) & (Z > h - 6) & (Z <= h - 5), "ember")
    m.fill((d < r + 0.8) & (d > r - 1) & (Z > h - 3) & (Z < h), "rock3")
    for q in (0.12, 0.27, 0.41):
        m.fill((np.abs(d - r) < 0.8) & (np.abs(Z - h * q) < 0.8), "opt_iron2")
    m.fill((d < r0 + 1.6) & (Z < 2), "rock3")
    for i in range(8):                                        # fire mouths
        q = math.tau * (i + 0.5) / 8
        if math.sin(q) > 0.5:
            continue
        x, y = math.cos(q) * r0, math.sin(q) * r0
        m.block(x - 2.6, y - 2.2, 0, x + 2.6, y + 2.2, 6.4, "rock4", 0.7)
        m.box(x - 1.5, y - 3, 1, x + 1.5, y, 4.6, "furnace")
        m.box(x - 0.9, y - 3.2, 1, x + 0.9, y, 2.6, "molten")
    m.block(-4.4, -r0 - 1.6, 0, 4.4, -r0 + 5, 13, "rock4", 0.7)       # the way in, bricked up while it burns
    m.box(-3, -r0 - 2.2, 0, 3, -r0, 11, "rust")
    for z in range(2, 11, 2):
        m.box(-3, -r0 - 2.4, z, 3, -r0 - 1.8, z + 0.5, "rock2")
    m.box(-0.8, -r0 - 2.6, 6, 0.8, -r0 - 1.6, 7.6, "molten")            # the hole you watch the colour through
    return m


def potrack(k):
    """Boards of ware out in the air: 0 raw, 1 fired and stacked in crates of straw."""
    m = Model(44, 22, 22)
    if k == 0:
        for x in (-18, -6, 6, 18):
            for y in (-4, 4):
                m.box(x - 0.6, y - 0.6, 0, x + 0.6, y + 0.6, 15 if y < 0 else 18, "bark2")
        for z in (3, 8, 13):
            m.box(-19, -5, z, 19, 5, z + 1, "wood_warm")
            for i in range(11):
                for y in (-3, 2.6):
                    t = (i * 3 + z + int(y)) % 5
                    x = -16.6 + i * 3.3
                    if t < 4:
                        drum(m, x, y, z + 1, z + 3 + t % 2, 1.2, "fabric_oat" if t else "vapour2", 1.5 if t % 2 else 0.9)
        m.box(-20, 0.5, 18, 20, 7, 19, "fabric_oat2")
    else:
        for x, y, z in ((-12, 1, 0), (1, 3, 0), (13, 0, 0), (-5, 2, 8)):
            m.block(x - 5.6, y - 5, z, x + 5.6, y + 5, z + 7, "wood_warm2", 0.5)
            for q in (1.5, 4.2):
                m.box(x - 5.9, y - 5.4, z + q, x + 5.9, y + 5.4, z + q + 1.6, "wood_warm")
            m.box(x - 4.8, y - 4.2, z + 6, x + 4.8, y + 4.2, z + 7.6, "ter_sand")
            for i in range(6):
                m.dot(x - 3.2 + (i % 3) * 3.2, y - 2 + (i // 3) * 4, z + 8, ("ivory", "teal2", "blue2", "ivory", "rust")[(i + int(x)) % 5], 1.5)
    return m


def claycart():
    """A tub of wet clay on rails nobody bothered to finish."""
    m = Model(34, 22, 16)
    for s in (-1, 1):
        for x in (-7, 7):
            rod(m, (x, s * 6 - 1, 3), (x, s * 6 + 1, 3), 3, "opt_iron2")
    m.block(-12, -7, 4, 12, 7, 11, "opt_iron", 1)
    m.box(-12.4, -7.4, 10, 12.4, 7.4, 11.4, "rusty")
    patch(m, (((m._grid()[0]) / 11) ** 2 + (m._grid()[1] / 6.4) ** 2 + ((m._grid()[2] - 10.6) / 4.4) ** 2 < 1) & (m._grid()[2] > 10.6), ("wood_warm", "rust2", "fabric_rust"), 429, 4.0)
    m.bar((12, 0, 7), (16, 0, 9), 0.8, "opt_iron2")
    return m


LIFT = (0.0, 0.0, 0.0, 0.12, 0.35, 0.65, 0.9, 1.0, 1.0, 1.0, 0.65, 0.25)


def liftnet(step=0):
    """A net on four bent poles, let down into the mire and hauled up again: it waits at both ends."""
    up = LIFT[step]
    m = Model(76, 52, 62)
    m.box(-34, 6, 6, -14, 20, 7.6, "bark")                     # the platform it is worked from
    planks(m, -34, -14, 5.8, 6, 7.6, "bark2", 3)
    for x in (-32, -16):
        for y in (8, 18):
            m.bar((x, y, 0), (x, y, 7), 1.1, "bark2")
    m.block(-32, 11, 7.6, -23, 19, 16, "wood_warm2", 0.5)         # a hut one person fits in
    gable(m, -32, -23, 11, 19, 16, 4, ("st_wine", "red_dark"), 1.4)
    m.box(-29.6, 10.4, 7.6, -25.6, 11.6, 14, "window_dim")
    c = np.array((10.0, 2.0, 0.0))
    top = np.array((c[0] - 3 + up * 1.5, c[1] + 2, 30 + up * 20))
    m.bar((-17, 13, 7), (-17, 13, 26), 1.2, "bark2")               # mast, boom and a stone to balance it
    m.bar((-27, 14.6, 26 - up * 9), tuple(top), 1.2, "bark", 0.8)
    m.dot(-27, 14.6, 23 - up * 9, "rock3", 3.0)
    z = 1.5 + up * 21
    rim = [np.array((c[0] + sx * 20, c[1] + sy * 14, z + 1.5)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for p in rim:                                            # the poles bow out to its corners
        mid = (top + p) / 2 + np.array(((p[0] - c[0]) * 0.22, (p[1] - c[1]) * 0.22, 3.0))
        last = top
        for i in range(1, 9):
            t = i / 8.0
            q = top * (1 - t) ** 2 + mid * 2 * t * (1 - t) + p * t * t
            m.bar(tuple(last), tuple(q), 0.8, "wood_warm", 0.7)
            last = q
    X, Y, Z = m._grid()
    u, v = (X - c[0]) / 20.0, (Y - c[1]) / 14.0
    sag = z + 1.5 - 5.5 * up * (1 - u * u) * (1 - v * v)
    net = (np.abs(u) <= 1) & (np.abs(v) <= 1) & (np.abs(Z - sag) < 0.6)
    mesh = (np.mod(X + Y, 5.0) < 0.75) | (np.mod(X - Y, 5.0) < 0.75) | (np.abs(u) > 0.96) | (np.abs(v) > 0.95)
    m.fill(net & mesh, "fabric_oat")
    if up > 0.4:                                              # what was in the way
        rnd = random.Random(12)
        for i in range(9):
            x, y = c[0] + rnd.uniform(-6, 6), c[1] + rnd.uniform(-4, 4)
            m.bar((x - 1.4, y, z - 5.0 * up + 2.4), (x + 1.4, y + rnd.uniform(-1, 1), z - 5.0 * up + 2.4 + (step + i) % 2), 0.9, ("vapour", "copper", "steel")[i % 3], 0.5)
        for i in range(10):
            x, y = c[0] + rnd.uniform(-9, 9), c[1] + rnd.uniform(-6, 6)
            m.box(x, y, max(0, z - 12 + i % 5), x + 0.5, y + 0.5, max(0.5, z - 10 + i % 5), "vapour")
    m.dot(-17, 13, 27.4, "lamp_amber", 1.6)
    m.soft = False
    return m


def fishrack(k):
    """Rows of the catch out to dry: 0 whole, 1 split."""
    m = Model(48, 22, 24)
    for x in (-20, 0, 20):
        m.bar((x, -6, 0), (x, 0, 19), 0.9, "bark2")
        m.bar((x, 6, 0), (x, 0, 19), 0.9, "bark2")
    for y, z in ((-3.4, 9), (0, 18.6), (3.4, 9)):
        m.bar((-22, y, z), (22, y, z), 0.7, "bark")
        for i in range(14):
            x = -19.6 + i * 3
            if abs(x) > 1.4 and (i * 5 + int(z)) % 7:
                n = 5.4 + (i * 3 % 4) * 0.6
                c = ("copper", "rust", "vapour2")[(i + int(z)) % 3] if k == 0 else ("rust", "rust2", "copper")[(i + int(z)) % 3]
                m.bar((x, y, z - 0.6), (x, y - 0.4, z - n), 0.9 + k * 0.3, c, 0.5)
    return m


def reedbed(k):
    """Mire reed in its row, standing in the water it grows in."""
    m = Model(36, 18, 24)
    rnd = random.Random(450 + k)
    for i in range(34):
        x, y = rnd.uniform(-15, 15), rnd.uniform(-5, 5)
        h = rnd.uniform(9, 17)
        tip = (x + rnd.uniform(-2.4, 2.4), y + rnd.uniform(-1, 1), h)
        m.bar((x, y, 0), tip, 0.6, ("leaf2", "st_moss3", "leaf1", "olive")[i % 4], 0.4)
        if i % 3 == 0:
            m.bar(tip, (tip[0], tip[1], h + 3.4), 1.0, ("gb_hide", "st_wine", "rust2")[i % 9 // 3], 0.8)
    m.soft = False
    return m


def punt():
    """A flat boat, a pole and a basket."""
    m = Model(56, 22, 14)
    X, Y, Z = m._grid()
    w = 6.6 * np.clip(1.15 - (np.abs(X) / 26.0) ** 4, 0, 1)
    keel = 2.6 * (np.abs(X) / 26.0) ** 3
    hull = (np.abs(X) < 25) & (np.abs(Y) < w) & (Z >= keel) & (Z < 4.6 + keel)
    m.fill(hull, "bark")
    m.fill(hull & (np.abs(Y) < w - 1.3) & (np.abs(X) < 23) & (Z > keel + 1.4), 0)
    m.fill(hull & (np.abs(Y) >= w - 1.4) & (Z > 3.6 + keel), "st_wine")
    for x in (-13, 3, 14):
        m.box(x - 1.4, -6, 3, x + 1.4, 6, 4, "wood_warm2")
    drum(m, -5, 0, 1.4, 5.6, 3.2, "fabric_oat2")
    for i in range(4):
        m.dot(-6.4 + i * 1.1, -1 + i % 2 * 1.6, 5.8, ("vapour2", "copper")[i % 2], 0.9)
    m.bar((-18, -3, 5), (22, 2, 6), 0.6, "wood_warm")
    m.bar((22, 0, 6), (22, 0, 10), 0.5, "bark2")
    m.dot(22, 0, 10.6, "lamp_amber", 1.2)
    return m


lattice_house.__name__ = "lattice"
TOWNS = {f.__name__: f for f in (brimstone, tempest, paradox, rivet, chorus, lattice_house, pithead, severance, driftbone)}
MARKS = {"bathhouse": (bathhouse, 1), "stormcoil": (stormcoil, 4), "twistring": (twistring, 1), "rivetpress": (rivetpress, 3), "smokehouse": (smokehouse, 1),
         "combtower": (combtower, 1), "headframe": (headframe, 3), "clockgate": (clockgate, 1), "potbank": (potbank, 1)}
PIECES = {"poollip": (poollip, 3), "stormrod": (lambda _i: stormrod(), 1), "deckskirt": (deckskirt, 3), "cowall": (cowall, 3), "kiln": (kiln, 3), "potrack": (potrack, 2),
          "claycart": (lambda _i: claycart(), 1), "liftnet": (liftnet, len(LIFT)), "fishrack": (fishrack, 2), "reedbed": (reedbed, 3), "punt": (lambda _i: punt(), 1)}

# Cut in two at this height, as in outpost_third.py: Kit.mark() needs the same number as `top`.
# A piece with a number of its own (kiln_0) is `<name>_0_top`.
CUT = {"bathhouse": 29, "stormcoil": 45, "twistring": 43, "rivetpress": 41, "smokehouse": 30, "combtower": 45, "headframe": 44, "clockgate": 44, "potbank": 28, "kiln_0": 32, "kiln_1": 26}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = []
    for n, fn in TOWNS.items():
        todo += [(n, "vx_oh_%s_%d" % (n, v), fn, v) for v in range(2)]
    for pre, table in (("vx_om_", MARKS), ("vx_ob_", PIECES)):
        for n, (fn, frames) in table.items():
            todo += [(n, pre + n + ("_%d" % i if frames > 1 else ""), fn, i) for i in range(frames)]
    for n, name, fn, i in todo:
        if want and n not in want and name not in want:
            continue
        m = fn(i)
        key = n if n in CUT else "%s_%d" % (n, i)
        if key in CUT:
            m, top = halves(m, CUT[key])
            top.export(name.replace(n, n + "_top") if key == n else name + "_top", blend=False, preview=False)
        m.export(name, blend=False, preview=False)
        print("built", name, flush=True)


if __name__ == "__main__":
    main()
