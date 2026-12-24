"""Galaxy at Large: SHIP NOSES (2): the medium ships whose own hull runs on
ahead of the cockpit. See ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| halberd | two torpedo tubes, a torpedo half home in each, a hoist over them |
| lancer | a racing engine out of its bike, chrome pipes the length of the nose |
| heron | the map plotter: a pen on a gantry over a coast it is half way round |
| blackcap | one very large camera: bellows, plate holder, red lamps |
| hawkmoth | a moth house: a lamp under gauze among flowers that open at night |
| duskwing | a canoe on its rack, paddles, lanterns, split logs |
| strix | a model railway up a hill, through it, and round again |
| ghostrunner | a vault door that isn't quite shut, and what is behind it |
| eclipse | a black sphere, and the ring of light round it |
"""
import math
import random

import numpy as np

import voxlib as V
from atelier import leaves  # noqa: F401
from ship_cabin import DECK, S, front
from ship_noses import Nose, desk, rack, slim

M = V.M


def halberd():
    s = S["war"]
    n = Nose("halberd")
    n.deck(s, ("floor3", "dark", "hdeck2"), [(-0.32, -5.0, 0.32, 0.9)])
    n.close(s, 32)
    n.ribs(s, (-4.4, -2.9, -1.4), "lamp_red", 20)
    n.step(s)
    for sx in (-1, 1):
        x = sx * 1.02
        # the tube: a long drum with a hinged door thrown back
        for y in (-5.0, -3.5, -2.1):
            n.box(x - 0.56, y, x + 0.56, y + 0.2, 0, 9, "war_gun2")
        n.barrel(x, -6.2, -1.6, 17, 19, "war_gun")
        for y in (-5.3, -4.2, -3.1, -2.0):
            n.barrel(x, y, y + 0.12, 19, 19, "gunmetal")
        n.barrel(x, -1.75, -1.55, 20, 19, "war_red")
        n.barrel(x, -1.6, -1.5, 15, 19, "dark")
        n.drum(x + sx * 0.92, -1.5, 15, 14, 17, "gunmetal")
        n.drum(x + sx * 0.92, -1.5, 9, 17, 19, "war_red2")
        # the torpedo, its tail on a trolley
        n.barrel(x, -1.9, 0.5, 11, 19, "bare_metal")
        n.barrel(x, 0.45, 0.95, 5, 19, "gunmetal", 11)
        n.barrel(x, -0.85, -0.65, 12, 19, "war_red")
        n.barrel(x, 0.0, 0.1, 12, 19, "ochre")
        n.box(x - 0.05, -0.55, x + 0.05, -0.15, 29, 31, "stencil")
        for a in range(4):
            t = a * math.pi / 2 + 0.78
            n.pipe([(x + math.cos(t) * 0.12, 0.72, 19 + math.sin(t) * 4), (x + math.cos(t) * 0.42, 0.95, 19 + math.sin(t) * 13)], 1.6, "war_red2")
        for y in (-1.2, 0.25):
            n.box(x - 0.42, y, x + 0.42, y + 0.14, 2, 9, "steel2")
            n.drum(x - 0.34, y + 0.07, 3, 0, 3, "dark")
            n.drum(x + 0.34, y + 0.07, 3, 0, 3, "dark")
        # spare torpedoes stacked against the hull
        for k in range(2):
            y0 = -1.2 + k * 0.16
            n.barrel(sx * 2.55, y0, 1.2 - k * 0.1, 7, 8 + k * 13, "war_gun" if k else "bare_metal")
            n.barrel(sx * 2.55, y0 - 0.32, y0, 7, 8 + k * 13, "war_red", 1)
            n.barrel(sx * 2.55, 0.2, 0.3, 8, 8 + k * 13, "ochre")
        n.box(min(sx * 2.25, sx * 2.85), 0.75, max(sx * 2.25, sx * 2.85), 0.87, 0, 24, "gunmetal")
    # the hoist rail down the middle, its hook and chain
    n.box(-0.07, -4.8, 0.07, 1.0, 34, 37, "ochre")
    for y in (-4.6, -1.0):
        n.box(-0.05, y, 0.05, y + 0.1, 0, 34, "gunmetal")
    n.box(-0.18, -0.2, 0.18, 0.15, 30, 38, "war_red")
    for z in range(10, 30, 3):
        n.ball(0, 0.0, z, 1.6, "steel" if z % 2 else "bare_metal")
    n.barrel(0, 0.0, 0.12, 4, 8, "steel")
    return n.m


def lancer():
    s = S["war"]
    n = Nose("lancer")
    n.deck(s, ("floor2", "dark", "floor3"))
    chk = n.full & (np.abs(n.X) < 0.75) & (n.Y > -0.9) & (n.Y < 1.2)
    n.on(chk, "stencil")
    n.on(chk & ((np.floor(n.X * 8) + np.floor(n.Y * 8)) % 2 == 0), "dark")
    n.close(s, 30)
    n.ribs(s, (-2.8, -1.3), "lamp_red", 18)
    n.step(s)
    # the engine on its stand: crankcase, two finned pots, a carburettor each
    n.box(-0.5, -0.75, 0.5, 0.85, 0, 3, "war_red2")
    for x in (-0.42, 0.42):
        for y in (-0.65, 0.7):
            n.drum(x, y, 2.4, 0, 9, "gunmetal")
    n.barrel(0, -0.55, 0.65, 11, 14, "bare_metal")
    n.barrel(0, 0.62, 0.72, 9, 14, "gunmetal")
    n.barrel(0, 0.7, 0.76, 5, 14, "gold")
    for sx in (-1, 1):
        for k in range(7):
            n.box(min(sx * (0.2 + k * 0.055), sx * (0.23 + k * 0.055)), -0.42, max(sx * (0.2 + k * 0.055), sx * (0.23 + k * 0.055)), 0.12, 17 + k, 33 - k, "steel" if k % 2 else "steel2")
        n.box(min(sx * 0.56, sx * 0.66), -0.4, max(sx * 0.56, sx * 0.66), 0.1, 19, 30, "war_red")
        n.drum(sx * 0.32, 0.33, 4.5, 20, 30, "brass")
        n.drum(sx * 0.32, 0.33, 5.5, 30, 32, "dark")
        # its pipe, bright and long, up into the nose
        n.pipe([(sx * 0.6, -0.3, 22), (sx * 0.85, -0.65, 18), (sx * 0.62, -1.2, 13), (sx * 0.5, -3.2, 13)], 3.2, "bare_metal")
        n.pipe([(sx * 0.5, -2.0, 13), (sx * 0.46, -3.6, 13)], 5.5, "steel")
        n.barrel(sx * 0.46, -3.75, -3.55, 6.5, 13, "gold")
        for y in (-1.5, -2.3):
            n.barrel(sx * 0.53, y, y + 0.08, 4.4, 13, "heat_blue")
    # a wheel leaning each side, tyres stacked, a can, a tool roll
    for k in range(3):
        n.drum(-1.3, 0.9, 11, k * 6, k * 6 + 5, "dark")
        n.drum(-1.3, 0.9, 9.5, k * 6 + 5, k * 6 + 6, "gunmetal2")
    n.drum(-1.3, 0.9, 5, 12, 18, "umbra_black2")
    n.axle(1.2, 1.36, 0.75, 13, 14, "dark")
    n.axle(1.17, 1.39, 0.75, 9, 14, "war_red")
    n.axle(1.15, 1.41, 0.75, 3, 14, "bare_metal")
    n.box(1.05, 1.4, 1.5, 1.68, 0, 14, "war_red")
    n.box(1.12, 1.5, 1.24, 1.6, 14, 17, "dark")
    n.box(1.05, 1.67, 1.5, 1.7, 6, 8, "stencil")
    n.box(-1.62, -0.35, -1.18, 0.35, 0, 4, "rusty")
    for k in range(6):
        n.box(-1.56, -0.3 + k * 0.1, -1.24 - 0.02 * k, -0.26 + k * 0.1, 4, 5, "bare_metal")
    n.box(1.12, -0.95, 1.4, -0.35, 0, 9, "war_gun")
    n.box(1.12, -0.95, 1.4, -0.35, 8, 10, "ochre")
    return n.m


def heron():
    s = S["hlx"]
    n = Nose("heron")
    n.deck(s, ("wood_warm2", "bark2", "wood_warm"))
    n.planks(("wood_warm2", "wood_warm"), "bark", 8)
    n.close(s, 34)
    n.step(s)
    # the table, and the sheet on it: sea, a coast, hills in steps
    n.box(-1.85, -2.9, 1.85, 0.35, 0, 9, "wood_warm")
    n.box(-1.95, -3.0, 1.95, 0.45, 9, 11, "helix_white2")
    sheet = (np.abs(n.X) < 1.7) & (n.Y > -2.75) & (n.Y < 0.2)
    n.m.g[sheet, DECK + 11] = M["ivory"]
    c = n.X * 0.9 + 0.35 * np.sin(n.Y * 2.6) + 0.22 * np.sin(n.X * 5 + n.Y * 4) + n.Y * 0.35 + 0.35
    drawn = sheet & (np.abs(n.X) < 1.55) & (n.Y > -2.6) & (n.Y < 0.05)
    n.m.g[drawn & (c > 0), DECK + 11] = M["st_haze2"]
    for lo, mt in ((-9, "ter_grass3"), (-0.0, "ter_sand")):
        n.m.g[drawn & (c <= (0 if lo < -1 else 0)) & (c > (lo if lo < -1 else -0.09)), DECK + 11] = M[mt]
    for k, mt in ((0.55, "ter_grass1"), (0.9, "ter_moss"), (1.25, "ter_path"), (1.55, "ivory")):
        q = drawn & (c < -k)
        n.m.g[q, DECK + 11:DECK + 11 + int(k * 4)] = M[mt]
    undone = drawn & (n.X + n.Y * 0.4 > 0.75)                 # not reached yet: pencil lines
    n.m.g[undone, DECK + 11:DECK + 20] = 0
    n.m.g[undone, DECK + 11] = M["ivory"]
    n.m.g[undone & (np.abs(np.mod(c * 3.0, 1.0)) < 0.12), DECK + 11] = M["st_haze"]
    n.m.g[drawn & ((np.floor(n.X * 32) % 16 == 0) | (np.floor(n.Y * 32) % 16 == 0)) & (c > 0), DECK + 11] = M["st_haze"]
    # the gantry and its pen
    for x in (-1.82, 1.82):
        n.box(x - 0.06, -2.9, x + 0.06, 0.35, 11, 14, "steel2")
    n.box(-1.9, -1.15, 1.9, -0.95, 20, 25, "helix_white")
    n.box(-1.9, -0.96, 1.9, -0.93, 22, 24, "helix_cyan")
    for x in (-1.82, 1.82):
        n.box(x - 0.1, -1.2, x + 0.1, -0.9, 14, 26, "helix_cyan")
    n.box(0.55, -1.25, 0.95, -0.85, 18, 29, "gunmetal2")
    n.drum(0.75, -0.82, 1.6, 12, 20, "red2")
    n.drum(0.75, -1.05, 4, 29, 31, "helix_glow")
    # finished maps, rolled, in bins at either hand; ink in jars along the edge
    for sx in (-1, 1):
        n.chest(sx * 1.6 - 0.42, 0.85, sx * 1.6 + 0.42, 1.55, 0, 11, "wood_warm2", "brass")
        for k in range(9):
            n.drum(sx * 1.6 - 0.28 + (k % 3) * 0.28, 1.02 + (k // 3) * 0.18, 2.6, 6, 17 + (k * 5) % 9, ("ivory", "ivory2", "fabric_oat")[k % 3])
            n.drum(sx * 1.6 - 0.28 + (k % 3) * 0.28, 1.02 + (k // 3) * 0.18, 1.2, 16 + (k * 5) % 9, 17.5 + (k * 5) % 9, "bark")
    for k, c2 in enumerate(("blue2", "red2", "leaf1", "ochre", "umbra_violet")):
        n.drum(-0.5 + k * 0.25, 0.36, 2.6, 11, 15, "glass")
        n.drum(-0.5 + k * 0.25, 0.36, 2, 15, 16, c2)
    # a globe light over the far corners
    for sx in (-1, 1):
        n.drum(sx * 1.7, -3.35, 2, 0, 20, "brass")
        n.ball(sx * 1.7, -3.35, 24, 5, "window")
    return n.m


def blackcap():
    s = S["umb"]
    n = Nose("blackcap")
    n.deck(s, ("floor2", "umbra_black", "floor"))
    n.close(s, 30)
    n.ribs(s, (-2.6, -1.5, -0.3), "lamp_red", 18)
    n.step(s)
    for x in (-0.42, 0.42):                                    # the rails she focuses on
        n.box(x - 0.05, -3.9, x + 0.05, 0.9, 0, 5, "brass")
    # the bellows: square folds, smaller to the front
    for k in range(17):
        y = 0.1 - k * 0.17
        w = 0.78 - k * 0.022
        big = 0.05 if k % 2 else 0.0
        n.box(-w - big, y - 0.17, w + big, y, 6 + k * 0.3, 33 - k * 0.5 + (2 if k % 2 else 0), "red2" if k % 2 else "bark2")
    # the lens
    n.box(-0.5, -3.2, 0.5, -2.75, 6, 28, "wood_warm2")
    n.barrel(0, -3.65, -3.2, 9, 17, "brass")
    n.barrel(0, -3.75, -3.6, 11, 17, "gold")
    n.barrel(0, -3.3, -3.18, 11, 17, "gold2")
    # the back of it: wood and brass, a ground glass with the picture upside down
    n.box(-0.95, 0.08, 0.95, 0.5, 3, 37, "wood_warm")
    n.box(-1.0, 0.1, 1.0, 0.46, 35, 38, "brass")
    n.box(-0.76, 0.48, 0.76, 0.54, 8, 33, "dark")
    n.box(-0.7, 0.53, 0.7, 0.57, 10, 31, "st_haze")
    for x, w, z in ((-0.45, 0.2, 19), (-0.1, 0.12, 14), (0.2, 0.25, 22), (0.5, 0.12, 17)):
        n.box(x - w, 0.56, x + w, 0.59, z, 31, "st_slate")
    n.box(0.32, 0.56, 0.44, 0.59, 12, 15, "ivory")
    for x in (-0.86, 0.86):
        n.drum(x, 0.58, 2.6, 18, 22, "gold")
    # prints pegged on a line up either side
    for sx in (-1, 1):
        n.pipe([(sx * 0.98, 0.3, 30), (sx * 0.85, -2.6, 27)], 0.8, "ivory2")
        for k in range(6):
            y = 0.0 - k * 0.42
            x = sx * (0.98 - k * 0.022)
            n.box(x - 0.03, y - 0.14, x + 0.03, y + 0.14, 17, 28, "ivory")
            n.box(x - 0.045, y - 0.1, x + 0.045, y + 0.1, 19, 26, ("st_haze", "st_ink", "st_slate")[k % 3])
        # trays and bottles by the screens
        n.box(sx * 1.32 - 0.24, 0.75, sx * 1.32 + 0.24, 1.65, 0, 9, "gunmetal2")
        for k, c in enumerate(("fire_deep", "ember")):
            n.box(sx * 1.32 - 0.2, 0.8 + k * 0.42, sx * 1.32 + 0.2, 1.15 + k * 0.42, 9, 12, "ivory2")
            n.box(sx * 1.32 - 0.16, 0.84 + k * 0.42, sx * 1.32 + 0.16, 1.11 + k * 0.42, 11, 12, c)
            n.box(sx * 1.32 - 0.16, 0.84 + k * 0.42, sx * 1.32 + 0.16, 1.11 + k * 0.42, 12, 13, 0)
    return n.m


def hawkmoth():
    s = S["umb"]
    n = Nose("hawkmoth")
    n.deck(s, ("ter_soil", "ter_soil", "umbra_black2"))
    r = np.random.RandomState(3).rand(*n.X.shape)
    n.on(n.full & (r > 0.72), "st_moss2")
    n.on(n.full & (r > 0.93), "st_moss3")
    n.close(s, 26)
    n.step(s)
    path = n.full & (np.abs(n.X - 0.3 * np.sin(n.Y * 1.4)) < 0.26) & (n.Y > -2.9)
    n.on(path & (np.mod(n.Y * 2.2, 1) < 0.8), "st_slate", 2)
    # the lamp, gauze round it, moths at the gauze
    n.drum(0, -2.1, 10, 0, 6, "gunmetal2")
    n.drum(0, -2.1, 5, 6, 30, "window")
    n.drum(0, -2.1, 3, 8, 31, "fire_white")
    gx, gy, gz = n.m._grid()
    d = np.hypot(gx, gy - n.y(-2.1))
    a = np.degrees(np.arctan2(gy - n.y(-2.1), gx))
    z = gz - DECK
    n.m.fill((np.abs(d - 19) < 0.8) & (z > 0) & (z < 33) & ((np.mod(a, 30) < 4) | (np.mod(z, 8) < 1)), "steel2")
    n.m.fill((d < 20) & (z >= 33) & (z < 35) & (d > 14), "umbra_violet")
    rnd = random.Random(9)
    for k in range(17):
        t, h = rnd.uniform(0, math.tau), rnd.randint(8, 34)
        x, y = math.cos(t) * 0.66, -2.1 + math.sin(t) * 0.66
        c = rnd.choice(("ivory", "fabric_oat", "oru_lilac", "ter_dust"))
        for q in (-1, 1):
            n.box(x - 0.09 if q < 0 else x + 0.02, y - 0.05, x - 0.02 if q < 0 else x + 0.09, y + 0.05, h, h + 2, c)
        n.box(x - 0.02, y - 0.06, x + 0.02, y + 0.06, h, h + 2, "bark")
    # flowers that open at night: great pale trumpets, violet heads, fern
    for i, (x, y, hh) in enumerate(((-0.95, -3.4, 17), (0.95, -3.5, 20), (-1.6, -1.9, 23), (1.55, -1.5, 19), (-1.9, -0.2, 21), (1.95, 0.0, 24), (-1.2, -0.75, 15), (1.15, -0.4, 14))):
        n.pipe([(x, y, 0), (x + 0.05, y + 0.03, hh)], 1.3, "pine1")
        n.drum(x + 0.05, y + 0.05, 2, hh, hh + 5, "oru_pale", 7)
        n.drum(x + 0.05, y + 0.05, 2.4, hh + 4, hh + 6, "neon_violet" if i % 2 else "helix_glow")
    n.bush([(-1.75, -1.1, 4, (8, 8, 6)), (1.75, -0.8, 4, (8, 8, 6)), (-1.35, -2.8, 3, (7, 7, 5)), (1.4, -2.5, 3, (7, 8, 5)), (-2.0, 0.75, 4, (9, 8, 6)), (2.05, 0.8, 4, (9, 8, 6))],
           11, ("pine1", "pine2", "teal2"), 0.3, "oru_lilac")
    n.bush([(-0.75, 0.4, 3, (7, 6, 5)), (0.8, 0.5, 3, (7, 6, 5))], 12, ("pine2", "pine1", "st_moss3"), 0.3, "neon_pink")
    for x, y in ((-0.4, 1.0), (0.55, -0.3), (-0.5, -0.9)):
        n.ball(x, y, 3, 2.4, "lamp_blue")
    # a stool and a notebook, where someone sits up with them
    n.drum(-1.35, 1.35, 7, 8, 10, "wood_warm2")
    n.drum(-1.35, 1.35, 2, 0, 8, "bark")
    n.box(1.15, 1.2, 1.55, 1.55, 0, 7, "wood_warm2")
    n.box(1.2, 1.25, 1.48, 1.48, 7, 9, "ivory")
    return n.m


def duskwing():
    s = S["umb"]
    n = Nose("duskwing")
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("bark", "wood_warm2"), "bark2", 8, False)
    n.close(s, 30)
    n.ribs(s, (-4.6, -2.6, -0.7), "lamp_amber", 18)
    n.step(s)
    # the canoe, bow up the nose
    gx, gy, gz = n.m._grid()
    yy = (n.y(-2.55) - gy) / (3.35 * 32)                       # -1 bow .. 1 stern
    z = gz - DECK
    beam = 0.68 * 32 * np.sqrt(np.clip(1 - np.abs(yy) ** 2.6, 0, 1))
    sheer = 21 + 8 * np.abs(yy) ** 3
    low = 5 + 5 * np.abs(yy) ** 4
    t = np.clip((z - low) / np.maximum(sheer - low, 1), 0, 1)
    skin = beam * np.sqrt(np.clip(t * 1.6, 0, 1))
    hull = (np.abs(yy) < 1) & (z >= low) & (z < sheer) & (np.abs(gx) < skin)
    hollow = (np.abs(yy) < 0.97) & (z >= low + 2.5) & (np.abs(gx) < skin - 2)
    n.m.fill(hull & ~hollow, "rusty")
    n.m.fill(hull & ~hollow & (z >= sheer - 2), "wood_warm")
    n.m.fill(hull & hollow & (z < low + 3.5), "wood_warm")
    n.m.fill(hull & hollow & (np.mod(gy, 9) < 2) & (t < 0.8) & (np.abs(gx) > skin - 3.2), "fabric_oat2")
    for y in (-4.1, -2.6, -1.1):                               # the thwarts
        n.box(-0.56, y - 0.09, 0.56, y + 0.09, 18, 20, "fabric_oat")
    n.box(-0.3, -3.6, 0.3, -3.1, 10, 17, "olive")              # a rolled tent, a pack, rope
    n.box(-0.32, -3.4, 0.32, -3.34, 10, 18, "ochre")
    n.axle(-0.4, 0.4, -2.0, 5, 15, "fabric_sage")
    n.coil(0.05, -1.6, 7, 12, 2, ("fabric_oat", "fabric_oat2"))
    for x, y in ((-0.45, -4.4), (0.45, -4.4), (-0.6, -0.9), (0.6, -0.9)):
        n.box(x - 0.08, y - 0.06, x + 0.08, y + 0.06, 0, 9, "bark")
    # a paddle down each gunwale
    for sx in (-1, 1):
        n.pipe([(sx * 0.95, -2.4, 13), (sx * 1.05, 0.0, 13)], 1.5, "wood_warm")
        n.box(sx * 1.05 - 0.11, 0.0, sx * 1.05 + 0.11, 0.6, 12, 14, "red2" if sx < 0 else "teal2")
        # lanterns, and split logs nearest the pilot
        n.drum(sx * 1.35, -0.2, 5, 0, 3, "gunmetal2")
        n.drum(sx * 1.35, -0.2, 3.4, 3, 11, "window")
        n.drum(sx * 1.35, -0.2, 4.6, 11, 13, "gunmetal2")
        for k in range(9):
            r, c = divmod(k, 4) if k < 8 else (2, 1)
            n.barrel(sx * 1.36 - 0.24 + c * 0.16 + (r % 2) * 0.06, 0.9, 1.6, 2.7, 3 + r * 5, "rusty")
            n.barrel(sx * 1.36 - 0.24 + c * 0.16 + (r % 2) * 0.06, 1.58, 1.64, 2.2, 3 + r * 5, "fabric_oat")
    return n.m


def strix():
    s = S["umb"]
    n = Nose("strix")
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.close(s, 30)
    n.step(s)
    X, Y = n.X, n.Y
    # the baseboard, and a hill that climbs to the front
    board = (np.abs(X) < np.array([n.half(y) - 0.42 for y in Y[0]])[None, :]) & (Y > -4.4) & (Y < 1.0)
    noise = np.kron(np.random.RandomState(5).rand(X.shape[0] // 4 + 1, X.shape[1] // 4 + 1), np.ones((4, 4)))[:X.shape[0], :X.shape[1]]
    rise = np.clip((0.1 - Y) * 5.2, 0, 24) * (1 - 0.35 * np.clip(np.abs(X), 0, 1.4)) + noise * 2.2
    h = np.where(board, 7 + np.floor(np.clip(rise, 0, 26)), 0).astype(int)
    track = np.zeros(X.shape, bool)
    lane = np.zeros(X.shape, int)
    for k in range(700):                                        # one line: round the village, then up in a spiral
        t = k / 700.0
        a = t * math.tau * 2.5 + 1.2
        y = 0.25 - t * 3.6 + 0.42 * math.sin(a)
        w = max(0.3, float(n.half(min(max(y, -4), 1.0))) - 0.95)
        q = np.hypot(X - math.cos(a) * w, Y - y) < 0.12
        track |= q
        lane[q] = 8 + int(t * 19)
    h = np.where(track & board, lane, h)
    for i, j in zip(*np.nonzero(h)):
        c = "leaf1" if noise[i, j] > 0.6 else ("ter_grass3" if noise[i, j] > 0.25 else "ter_moss")
        if h[i, j] > 24:
            c = "ter_dust" if noise[i, j] > 0.4 else "rock4"
        n.m.g[i, j, DECK:DECK + 5] = M["wood_warm"]
        n.m.g[i, j, DECK + 5:DECK + h[i, j]] = M["ter_dirt"]
        n.m.g[i, j, DECK + h[i, j] - 1] = M["ter_gravel" if track[i, j] else c]
    ties = track & board & (np.mod(np.floor(X * 32) + np.floor(Y * 32), 5) < 2)
    for i, j in zip(*np.nonzero(ties)):
        n.m.g[i, j, DECK + h[i, j] - 1] = M["bark2"]

    def top(x, y):
        i, j = int(x * 32 + n.m.sx / 2), int(n.y(y) + n.m.sy / 2)
        return int(h[i, j])
    # the train: an engine and four trucks, somewhere on the way up
    for k, c in enumerate(("red2", "bark2", "teal2", "ochre2", "gunmetal")):
        t = 0.215 - k * 0.017
        a = t * math.tau * 2.5 + 1.2
        y = 0.25 - t * 3.6 + 0.42 * math.sin(a)
        w = max(0.3, float(n.half(y)) - 0.95)
        x, z = math.cos(a) * w, 8 + int(t * 19)
        n.box(x - 0.1, y - 0.09, x + 0.1, y + 0.09, z, z + 6 + (k == 0) * 2, c)
        n.box(x - 0.06, y - 0.05, x + 0.06, y + 0.05, z + 6, z + 8 + (k == 0) * 3, ("brass", "ter_grass1", "ivory2", "dark", "red2")[k])
    # a viaduct arch, houses, a church, trees
    for i, (x, y, c) in enumerate(((-0.5, 0.45, "ivory"), (-0.2, 0.6, "fabric_oat"), (0.15, 0.48, "ivory2"), (0.45, 0.62, "fabric_rust"), (0.1, 0.1, "ivory"), (-0.35, 0.05, "fabric_oat"))):
        z = top(x, y)
        n.box(x - 0.09, y - 0.08, x + 0.09, y + 0.08, z, z + 6, c)
        for q in range(4):
            n.box(x - 0.11 + q * 0.028, y - 0.1, x + 0.11 - q * 0.028, y + 0.1, z + 6 + q, z + 7 + q, "red2" if i % 2 else "rusty")
        n.box(x - 0.03, y + 0.08, x + 0.03, y + 0.1, z + 2, z + 4, "window")
    z = top(0.55, 0.15)
    n.box(0.47, 0.05, 0.63, 0.3, z, z + 7, "ter_conc")
    n.box(0.5, 0.0, 0.6, 0.1, z, z + 14, "ter_conc")
    n.drum(0.55, 0.05, 2.6, z + 14, z + 20, "teal2", 0.4)
    rnd = random.Random(4)
    for _ in range(46):
        y = rnd.uniform(-3.9, 0.8)
        x = rnd.uniform(-1, 1) * (n.half(y) - 0.5)
        i, j = int(x * 32 + n.m.sx / 2), int(n.y(y) + n.m.sy / 2)
        if board[i, j] and not track[max(i - 3, 0):i + 4, max(j - 3, 0):j + 4].any():
            z = h[i, j]
            n.drum(x, y, 0.8, z, z + 2, "bark")
            n.drum(x, y, 2.8, z + 1, z + 9, "pine1" if rnd.random() < 0.6 else "pine2", 0.5)
    # the controller, and a chair-high stool
    n.box(-1.75, 1.2, -1.1, 1.65, 0, 12, "wood_warm2")
    n.box(-1.7, 1.24, -1.15, 1.6, 12, 14, "gunmetal2")
    n.drum(-1.3, 1.42, 4, 14, 17, "red2")
    n.box(-1.65, 1.3, -1.5, 1.4, 14, 16, "lamp_green")
    n.drum(1.45, 1.4, 7, 9, 12, "fabric_rust")
    n.drum(1.45, 1.4, 2, 0, 9, "bark")
    return n.m


def ghostrunner():
    s = S["umb"]
    n = Nose("ghostrunner")
    n.deck(s, ("umbra_black", "umbra_black2", "floor2"))
    n.close(s, 26)
    n.step(s)
    rug = n.full & (np.abs(n.X) < 0.72) & (n.Y > -2.6) & (n.Y < 1.3)
    n.on(rug, "red2")
    n.on(rug & (np.abs(n.X) > 0.62), "gold2")
    n.on(rug & (np.abs(np.abs(n.X) * 1.3 + np.abs(np.mod(n.Y, 1.0) - 0.5) - 0.42) < 0.05), "gold")
    # the vault: a wall across the nose, its round door swung out
    w = n.half(-1.35) - 0.1
    n.box(-w, -1.5, w, -1.15, 0, 34, "gunmetal2")
    n.box(-w, -1.16, w, -1.1, 30, 33, "steel2")
    gx, gy, gz = n.m._grid()
    hole = (np.hypot(gx, gz - DECK - 14) < 15) & (np.abs(gy - n.y(-1.3)) < 9)
    n.m.g[np.broadcast_to(hole & (gz > DECK), n.m.g.shape)] = 0
    ring = (np.hypot(gx, gz - DECK - 14) >= 15) & (np.hypot(gx, gz - DECK - 14) < 18) & (gy < n.y(-1.14)) & (gy > n.y(-1.05)) & (gz > DECK)
    n.m.fill(ring, "brass")
    n.axle(0.72, 1.0, -0.62, 15, 15, "steel")                  # the door edge on, bolts out all round
    n.axle(0.66, 0.74, -0.62, 12, 15, "bare_metal")
    n.axle(0.98, 1.06, -0.62, 12, 15, "gunmetal")
    for k in range(8):
        a = k * math.tau / 8
        y, z = -0.62 + math.cos(a) * 0.36, 15 + math.sin(a) * 11.5
        n.axle(0.6, 0.7, y, 1.7, z, "gold")
    n.axle(0.54, 0.66, -0.62, 5, 15, "gold")
    # behind it: bars stacked like bricks, coin, a painting or two
    for k in range(4):
        for j in range(5 - k):
            for r in range(4):
                y = -1.85 - r * 0.24
                x = -0.42 + j * 0.2 + k * 0.1
                n.box(x - 0.08, y - 0.1, x + 0.08, y + 0.1, k * 5, k * 5 + 4, "gold" if (j + r + k) % 3 else "brass")
    n.drum(-1.05, -1.9, 10, 0, 9, "gold", 2)
    n.drum(1.0, -2.0, 9, 0, 7, "bare_metal", 2)
    n.box(-0.95, -2.95, 0.95, -2.85, 4, 24, "gold2")
    n.box(-0.88, -2.86, 0.88, -2.82, 6, 22, "blue2")
    n.box(-0.88, -2.86, 0.88, -2.81, 6, 12, "ter_grass3")
    n.barrel(0.45, -2.84, -2.8, 3, 17, "ter_flower")
    # this side: what hasn't been put away. Crates with someone else's seals, a statue under a sheet
    n.chest(-2.05, -0.75, -1.2, -0.05, 0, 14, "olive2", "gunmetal", "lamp_red")
    n.chest(-1.95, -0.7, -1.4, -0.2, 14, 24, "teal2", "steel2")
    n.chest(-1.65, 0.35, -1.0, 1.0, 0, 12, "rusty", "bark2")
    n.box(-1.6, 0.4, -1.05, 0.9, 12, 13, "fabric_oat")
    for k in range(4):
        n.drum(-1.5 + k * 0.13, 0.65, 1.9, 12, 19, "leaf2")
        n.drum(-1.5 + k * 0.13, 0.65, 0.9, 19, 23, "gold2")
    n.drum(1.75, 0.0, 9, 0, 12, "ivory2", 7)
    n.drum(1.75, 0.0, 7, 12, 22, "ivory", 5)
    n.ball(1.75, 0.0, 26, 5, "ivory")
    n.coil(1.75, 0.0, 9, 5, 1, ("gold",))
    n.chest(1.1, 0.75, 1.75, 1.45, 0, 11, "bark", "brass")
    n.box(1.15, 0.8, 1.7, 1.4, 10, 12, "gold")
    n.box(1.2, 0.9, 1.35, 1.05, 12, 14, "neon_pink")
    n.box(1.45, 1.1, 1.6, 1.25, 12, 14, "helix_cyan")
    return n.m


def eclipse():
    s = S["hlx"]
    n = Nose("eclipse")
    n.deck(s, ("umbra_black", "umbra_black2", "umbra_black"))
    n.close(s, 26)
    n.step(s)
    X, Y = n.X, n.Y
    d = np.hypot(X, (Y + 1.75))
    a = np.degrees(np.arctan2(Y + 1.75, X))
    # rays drawn in the floor, long and short
    ray = n.full & (d > 1.35) & (np.abs(np.mod(a, 15) - 7.5) * d < 1.0) & (np.floor(a / 15) % 2 == 0)
    n.on(ray, "cyan_dim")
    ray2 = n.full & (d > 1.35) & (d < 2.1) & (np.abs(np.mod(a, 15) - 7.5) * d < 1.0) & (np.floor(a / 15) % 2 == 1)
    n.on(ray2, "helix_white2")
    for r, c in ((2.35, "helix_white2"), (3.1, "umbra_violet")):
        n.on(n.full & (np.abs(d - r) < 0.03), c)
    # the well, the ring, and the sphere that hides it
    n.on(n.full & (d < 1.28), "gunmetal2", 4)
    n.on(n.full & (d < 1.2), "umbra_black", 6)
    gx, gy, gz = n.m._grid()
    cy = n.y(-1.75)
    rr = np.hypot(gx, gy - cy)
    z = gz - DECK
    n.m.fill(np.hypot(rr - 33, z - 14) < 2.6, "helix_white")
    n.m.fill((np.hypot(rr - 33, z - 14) < 2.7) & (rr > 34), "helix_glow")
    n.m.fill(np.hypot(rr, (z - 16) * 1.08) < 24, "umbra_black2")
    n.m.fill((np.hypot(rr, (z - 16) * 1.08) < 24) & (np.hypot(rr, (z - 16) * 1.08) > 22.5) & (np.hypot(gx + 9, gy - cy - 9) < 5), "st_slate")
    for k in range(4):                                         # what holds the ring up
        t = math.pi / 4 + k * math.pi / 2
        n.pipe([(math.cos(t) * 1.03, -1.75 + math.sin(t) * 1.03, 4), (math.cos(t) * 1.03, -1.75 + math.sin(t) * 1.03, 13)], 1.6, "helix_white2")
    # low ash benches following it, one cushion, one cup
    for sx in (-1, 1):
        q = (d > 1.95) & (d < 2.25) & (Y > -0.7) & (X * sx > 0.75) & n.room
        n.m.g[q, DECK:DECK + 7] = M["bark2"]
        n.m.g[q, DECK + 7:DECK + 9] = M["fabric_oat"]
    for sx in (-1, 1):                                         # and a black glass table each side of the screens
        n.drum(sx * 2.25, 1.2, 13, 0, 3, "umbra_black2")
        n.drum(sx * 2.25, 1.2, 3, 3, 9, "gunmetal2")
        n.drum(sx * 2.25, 1.2, 14, 9, 11, "st_ink")
        n.drum(sx * 2.25, 1.2, 14.6, 9.4, 10.4, "helix_white2")
        n.drum(sx * 2.25, 1.2, 14, 9, 11, "st_ink")
    n.drum(-2.15, 1.15, 2.6, 11, 15, "helix_white")
    n.ball(2.25, 1.2, 14, 4, "helix_glow")
    return n.m


NOSES = {"halberd": halberd, "lancer": lancer, "heron": heron, "blackcap": blackcap, "hawkmoth": hawkmoth, "duskwing": duskwing,
         "strix": strix, "ghostrunner": ghostrunner, "eclipse": eclipse}


def shelf(back, things, seed, lamp="lamp_amber"):
    return lambda m, s: slim(m, s, back, lamp, things, seed)


def console(tops, lights, seed):
    return lambda m, s: desk(m, s, tops, lights, seed)


SIDES = {
    "lancer": ("war", 2.3, console(("lamp_red_dim", "lamp_red"), ("lamp_red", "lamp_amber", "stencil"), 4)),
    "heron": ("hlx", 2.3, shelf("wood_warm", ("ivory", "ivory2", "blue2", "brass", "red2"), 2)),
    "blackcap": ("umb", 2.3, console(("lamp_red_dim", "ember"), ("lamp_red", "ivory", "lamp_amber"), 6)),
    "hawkmoth": ("umb", 2.3, console(("teal2", "umbra_seam"), ("umbra_seam", "lamp_blue", "teal"), 7)),
    "duskwing": ("umb", 2.3, console(("lamp_green_dim", "ochre"), ("lamp_amber", "lamp_green", "ivory"), 8)),
    "strix": ("umb", 2.3, console(("lamp_green_dim", "umbra_violet"), ("lamp_green", "lamp_red", "umbra_seam"), 9)),
    "ghostrunner": ("umb", 2.3, shelf("wood_warm2", ("gold", "leaf2", "red2", "ivory2", "umbra_violet"), 3)),
    "eclipse": ("umb", 2.3, console(("helix_white2", "cyan_dim"), ("helix_glow", "helix_white"), 10)),
}
