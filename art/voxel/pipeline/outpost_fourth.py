"""The fourth nine planet outposts: two houses each (`vx_oh_<town>_0`, `_1`), their
landmarks (`vx_om_*`), and the pieces laid out over their ground (`vx_ob_*`: the
lips of hot pools, lightning rods, the skirts of steel decks, a company wall, ribs).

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


def chorus(v):
    """Vharr housing for singers: a skin of plates, throats of bone out of the back."""
    m = Model(66, 42, 40)
    X, Y, Z = m._grid()
    cx = -6 if v == 0 else 6
    q = (np.abs(X - cx) / 20.0) ** 2.3 + (np.abs(Y - 2) / 12.0) ** 2.3 + (Z / (15.0 + 3 * v)) ** 2.3
    on = q < 1
    patch(m, on, ("umbra_black", "red_dark", "st_wine"), 331 + v, 7.0)
    m.fill(on & (np.abs(np.mod((X - cx) / 7.0, 1) - 0.5) < 0.07) & (q > 0.82), "ivory2")
    s = 1 if v == 0 else -1
    for i, (h, r) in enumerate(((34, 3.4), (28, 2.9), (22, 2.5), (17, 2.1))):       # its own small organ
        x = cx + s * (14 + i * 4.8)
        m.bar((x, 4, 0), (x + s * 1.0, 5, h), r * 0.8, "ivory2", r)
        drum(m, x + s, 5, h - 2, h + 2.4, r + 0.6, "ivory")
        drum(m, x + s, 5, h + 1, h + 2.5, r - 0.6, "red_dark")
        m.box(x - 0.9, 0, h * 0.42, x + 0.9, 4, h * 0.42 + 2.4, "red_glow_dim")
    m.fill(((X - cx) ** 2 / 40 + Z ** 2 / 130 < 1) & (Y < -4) & (Y > -12), "ivory2")
    m.fill(((X - cx) ** 2 / 22 + Z ** 2 / 90 < 1) & (Y < -4.4), 0)
    m.fill(((X - cx) ** 2 / 22 + Z ** 2 / 90 < 1) & (Y < -4) & (Y > -5.4), "lamp_red_dim")
    for x in (cx - 11, cx + 11):
        m.dot(x, -7.6, 6, "ivory2", 2.6)
        m.dot(x, -8.8, 6.2, "lamp_amber", 1.8)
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
    """Bone and brick: walls of baked dust, and rafters nobody had to cut."""
    m = Model(66, 40, 36)
    X, Y, Z = m._grid()
    if v == 0:
        m.block(-24, -8, 0, 24, 13, 11, "rock4", 1)
        courses(m, -24, 24, -8, 0, 11, "rock2", 2.8)
        on = vault(m, -25, 25, 2.5, 12.4, 10, 12, "fabric_oat2")          # hide over ribs
        m.fill(on & (noise3(m.g.shape, 8.0, 351) > 0.62), "fabric_oat")
        for x in range(-25, 26, 10):
            for i in range(17):
                q = math.pi * i / 16
                m.dot(x, 2.5 + math.cos(q) * 13, 9.6 + math.sin(q) * 13, "ivory", 1.5)
        door(m, -5, -8, 8, 9, "rust2")
        for x in (-15, 5, 15):
            pane(m, x, -8, 3.6, 5, 4.4)
    else:
        m.block(-20, -9, 0, 14, 13, 16, "rock1", 1)
        courses(m, -20, 14, -9, 0, 16, "rock3", 2.8)
        m.block(-21, -10, 15.4, 15, 14, 17.4, "rock4", 1)
        for x in (-17, -9, -1, 7, 12):                        # beam ends
            rod(m, (x, -12, 14), (x, -8, 14), 1.3, "ivory")
        door(m, -11, -9, 8, 10, "teal2")
        pane(m, 5, -9, 5, 6, 5)
        dome(m, 21, 3, 9, 11, ("fabric_oat2", "fabric_oat", "ochre2"), 352, wall=3)
        for s in (-1, 1):                                     # tusks beside the door
            for i in range(9):
                t = i / 8.0
                m.dot(-11 + s * (7.4 - t * t * 4), -11.6, t * 17, "ivory" if i % 3 else "ivory2", 1.7 - t * 0.9)
        m.dot(-14, 5, 18, "leaf1", 2.4)
        m.dot(-8, 7, 18, "leaf3", 2.0)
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


def boneorgan(_s=0):
    """Camp Chorus: a fan of throats taller than houses. The wind plays it; they only choose the note."""
    m = Model(104, 52, 78)
    X, Y, Z = m._grid()
    q = (np.abs(X) / 50.0) ** 2.2 + (np.abs(Y - 2) / 19.0) ** 2.2 + (Z / 20.0) ** 2.2
    on = q < 1
    patch(m, on, ("umbra_black", "red_dark", "st_wine"), 391, 9.0)
    m.fill(on & (np.abs(np.mod(np.arctan2(Z, X) * 8 / math.pi, 1) - 0.5) < 0.05) & (q > 0.8), "red2")
    pipes = []
    for i in range(13):
        t = (i - 6) / 6.0
        pipes.append((t * 40, 6.0, 68 - abs(t) ** 1.5 * 40, 4.4 - abs(t) * 1.4, t))
    for i in range(10):
        t = (i - 4.5) / 4.5
        pipes.append((t * 34, -3.0, 40 - abs(t) ** 1.6 * 20, 3.4 - abs(t) * 0.9, t))
    for x, y, h, r, t in pipes:                               # every one leans out of the middle
        top = (x * 1.16, y + 1.5, h)
        foot = (x * 0.84, y, 8)
        n = 9
        for k in range(n):
            a, b = k / n, (k + 1) / n
            p, s = ([foot[j] + (top[j] - foot[j]) * w for j in range(3)] for w in (a, b))
            m.bar(p, s, r * (0.72 + 0.28 * a) + (0.45 if k % 3 == 0 else 0), "ivory2" if k % 3 == 0 else "ivory", r * (0.72 + 0.28 * b))
        drum(m, top[0], top[1], h - 2, h + r + 1.2, r + 0.9, "ivory2")
        drum(m, top[0], top[1], h + r - 0.4, h + r + 1.3, r - 0.5, "red_dark")
        k = 0.36                                              # its mouth, lit from inside
        p = [foot[j] + (top[j] - foot[j]) * k for j in range(3)]
        m.bar((p[0] - r * 0.4, p[1] - r * 0.9, p[2]), (p[0] + r * 0.4, p[1] - r * 0.9, p[2]), 1.5, "red_dark")
        m.bar((p[0] - r * 0.3, p[1] - r * 1.05, p[2] - 0.3), (p[0] + r * 0.3, p[1] - r * 1.05, p[2] - 0.3), 0.8, "red_glow")
    m.fill((X ** 2 / 90 + Z ** 2 / 190 < 1) & (Y < -10) & (Y > -20), "ivory2")          # a way in under it
    m.fill((X ** 2 / 58 + Z ** 2 / 140 < 1) & (Y < -10), 0)
    m.fill((X ** 2 / 58 + Z ** 2 / 140 < 1) & (Y < -9.6) & (Y > -11), "red_glow_dim")
    for s in (-1, 1):
        for x in (17, 32, 45):
            y = -19 + (x - 17) * 0.34
            m.bar((s * x, y, 0), (s * x, y, 8), 1.5, "umbra_black", 0.9)
            m.dot(s * x, y, 10, "lamp_amber", 2.1)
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


def driftskull(_s=0):
    """Fort Driftbone: the head of it. People have lived behind the teeth since before the fort."""
    m = Model(108, 60, 60)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7.0, 411)
    back = (np.abs(X) / (41 - np.clip(Z - 26, 0, 40) * 0.12)) ** 2.4 + (np.abs(Y - 9) / 18.0) ** 2.4 + (np.abs(Z - 27) / 27.0) ** 2.4 < 1
    m.fill(back, "ivory")
    w = np.interp(Y, (-28, -20, -4, 8), (15, 21, 28, 30))
    top = np.interp(Y, (-28, -18, 0, 8), (17, 25, 40, 46))
    snout = (np.abs(X) < w) & (Y > -27) & (Y < 9) & (Z < top - (np.abs(X) / w) ** 3 * 9) & (Z > 9)
    m.fill(snout, "ivory")
    bone = m.g > 0
    m.fill(bone & (n > 0.6), "ivory2")
    m.fill(bone & (n < 0.3), "fabric_oat")
    m.fill(bone & (np.abs(X + 6 * np.sin(Y * 0.3) + 4 * np.sin(Z * 0.4)) < 0.5) & (Z > 24), "fabric_oat2")      # sutures
    for s in (-1, 1):
        c = (s * 25.0, -3.0, 32.0)                             # the sockets, a lamp far in
        e = ((X - c[0]) / 8.4) ** 2 + ((Y - c[1] - 1) / 13.0) ** 2 + ((Z - c[2] + 1) / 7.4) ** 2
        m.fill(e < 1, 0)
        m.fill((e >= 1) & (e < 1.7) & bone, "fabric_oat2")
        m.fill((e >= 1) & (e < 1.4) & bone, "bark2")
        m.fill((e < 1.08) & (Y > 6) & (Y < 9), "window_dim")
        m.dot(c[0], 6.6, 31, "lamp_amber", 2.6)
        for i in range(10):                                   # brow and cheek
            t = i / 9.0
            m.dot(s * (13 + t * 25), -10 + t * 12, 40.5 + math.sin(t * math.pi) * 2.6 - t * 3, "ivory", 2.4)
            m.dot(s * (19 + t * 20), -15 + t * 20, 19 - t * 3, "ivory2", 2.8)
        for i in range(15):                                   # horns that curl round beside the cheek
            q = 1.7 - i * 0.25
            m.dot(s * (38 + math.cos(q) * 11), 8 - i * 0.5, 33 + math.sin(q) * 12, "ochre2" if i % 3 == 0 else "fabric_oat2", 5.2 - i * 0.29)
        e = ((X - s * 5.4) / 2.6) ** 2 + ((Y + 24) / 6.0) ** 2 + ((Z - 18.6) / 2.8) ** 2
        m.fill(e < 1, 0)
    jaw = (np.abs(X) < w + 1) & (np.abs(X) > w - 5) & (Y > -25) & (Y < 6) & (Z < 5)
    m.fill(jaw, "ivory2")
    m.fill((np.abs(X) < 15) & (Y > -27) & (Y < -21) & (Z < 4) & (np.abs(X) > 7), "ivory2")
    m.fill((np.abs(X) < 20) & (Y > -20) & (Z < 9), 0)
    m.fill((np.abs(X) < 20) & (Y > -9) & (Y < -7) & (Z < 9.4), "wood_warm2")      # a front wall behind the teeth
    m.fill((np.abs(X) < 20) & (Y > -9.4) & (Y < -8.6) & (Z < 9.4) & (np.mod(X, 3) < 0.5), "bark2")
    m.box(-3.4, -10, 0, 3.4, -8.6, 8.4, "teal2")
    for x in (-12, 12):
        m.box(x - 3, -10, 3, x + 3, -8.8, 7, "window")
    for i in range(12):                                       # teeth, a gap where the road goes in
        x = -13.6 + i * 2.5
        if abs(x) > 4.4:
            m.bar((x, -25 + abs(x) * 0.06, 11), (x, -25.6, 3.4 + (i % 3) * 0.8), 1.35, "ivory", 0.5)
    for s in (-1, 1):
        for y in (-18, -12, -6, 0):
            m.bar((s * (w[0, int((y + 30) * 2), 0] - 1.6), y, 11), (s * (w[0, int((y + 30) * 2), 0] - 1.8), y, 3.6), 1.5, "ivory", 0.6)
    for x, y, r in ((-39, -4, 4), (40, -2, 5), (-44, 6, 5), (45, 8, 4), (31, -10, 3)):        # half buried
        patch(m, ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + (Z / (r * 0.7)) ** 2 < 1, ("ter_rego2", "ter_rego1", "ter_basalt"), 414, 4.0)
    for s in (-1, 1):
        lamp(m, s * 9, -28.4, 9)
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


def ribarch(k):
    """A pair of the giant's ribs with the bone they hang from; you walk between them. 0 the widest."""
    w, h = ((40, 60), (35, 50), (29, 40), (22, 29))[k]
    m = Model(w * 2 + 14, 22, h + 12)
    for s in (-1, 1):
        n = 26
        last = None
        for i in range(n + 1):
            t = i / n                                         # from the spine out, round and down
            q = math.pi * 0.5 - t * math.pi * 0.60
            x = s * w * math.cos(q) * (1.0 if t < 0.8 else 1.0 - (t - 0.8) * 0.35)
            z = h * (0.18 + 0.82 * math.sin(q)) if q > 0 else h * 0.18 * (1 - (t - 0.8333) / 0.1667)
            p = (x, -1.5 + 3 * math.sin(t * 3), max(0, z))
            if last:
                m.bar(last, p, 3.0 - 1.1 * t, "ivory" if i % 5 else "ivory2", 3.0 - 1.1 * (t + 1 / n))
            last = p
        for i in range(5):                                    # dust banked round the foot
            m.dot(last[0] + math.cos(i * 1.3) * 3, last[1] + math.sin(i * 1.3) * 3, 0, ("ter_rego2", "ter_rego1")[i % 2], 2.6)
    m.block(-6, -7, h - 3, 6, 7, h + 4, "ivory", 2)
    m.block(-7, -8, h - 1, 7, -5.4, h + 5, "ivory2", 2)
    m.block(-7, 5.4, h - 1, 7, 8, h + 5, "ivory2", 2)
    m.bar((0, 0, h + 3), (0, 3, h + 10), 2.2, "ivory", 1.0)
    m.sag((-w * 0.72, -2, h * 0.76), (w * 0.72, -2, h * 0.76), 5, 0.4, "bark2")     # somebody hung lamps in it
    for i in range(1, 6):
        t = i / 6.0
        m.dot((t * 2 - 1) * w * 0.72, -2, h * 0.76 - 20 * t * (1 - t) - 1.8, "lamp_amber", 1.5)
    return m


def tailbone(k):
    """One bone of the tail, half in the dust."""
    m = Model(24, 20, 16)
    r = 7.0 - k * 1.4
    m.block(-r, -r * 0.6, 0, r, r * 0.6, r * 0.9, "ivory", 2)
    m.fill((m.g > 0) & (noise3(m.g.shape, 4.0, 451 + k) > 0.6), "ivory2")
    for s in (-1, 1):
        m.bar((s * r * 0.8, 0, r * 0.5), (s * (r + 4), 1, r * 0.2), r * 0.3, "ivory2", r * 0.14)
    m.bar((0, 0, r * 0.7), (0, 2, r * 1.7), r * 0.3, "ivory", r * 0.15)
    return m


lattice_house.__name__ = "lattice"
TOWNS = {f.__name__: f for f in (brimstone, tempest, paradox, rivet, chorus, lattice_house, pithead, severance, driftbone)}
MARKS = {"bathhouse": (bathhouse, 1), "stormcoil": (stormcoil, 4), "twistring": (twistring, 1), "rivetpress": (rivetpress, 3), "boneorgan": (boneorgan, 1),
         "combtower": (combtower, 1), "headframe": (headframe, 3), "clockgate": (clockgate, 1), "driftskull": (driftskull, 1)}
PIECES = {"poollip": (poollip, 3), "stormrod": (lambda _i: stormrod(), 1), "deckskirt": (deckskirt, 3), "cowall": (cowall, 3), "ribarch": (ribarch, 4), "tailbone": (tailbone, 3)}

# Cut in two at this height, as in outpost_third.py: Kit.mark() needs the same number as `top`.
# A piece with a number of its own (ribarch_0) is `<name>_0_top`.
CUT = {"bathhouse": 29, "stormcoil": 45, "twistring": 43, "rivetpress": 41, "boneorgan": 37, "combtower": 45, "headframe": 44, "clockgate": 44, "driftskull": 30, "ribarch_0": 36, "ribarch_1": 36}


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
