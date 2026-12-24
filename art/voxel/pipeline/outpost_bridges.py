"""Bridges of the planet outposts (`vx_ob_*`, put up by godot/src/planets/towns/bridges.gd).

    python3 outpost_bridges.py [kind ...]     then import in Godot

A bridge is laid piece by piece, each piece STEP voxels long along x:
    <kind>_deck[_v2]      what you walk on, top at TOP; everything under it hangs below
    <kind>_side_<n>       one side of piece n, standing on the edge of the deck
    <kind>_gate           what stands at either end
The side is a model of its own, so that you walk between the near and the far one.
"""
import math
import random
import sys

import numpy as np

from finer import V, noise3

Model = V.Model
STEP = 32                       # voxels a piece
HALF = 20                       # voxels from the middle to the edge
TOP = 16                        # height of the deck's top in its model


def deck(kind, v=0):
    m = Model(STEP, 2 * HALF + 8, TOP + 4)
    rnd = random.Random(7 + v)
    h = STEP / 2
    if kind == "pier":                                       # planks over tarred piles
        for i in range(8):
            x = -h + i * 4
            dy = rnd.uniform(0, 2.4)
            m.box(x, -HALF + dy, TOP - 3, x + 3.4, HALF - rnd.uniform(0, 2.4), TOP, rnd.choice(("wood_warm", "wood_warm2", "wood_warm", "bark")))
        for y in (-13, 13):
            m.box(-h, y - 1.6, TOP - 7, h, y + 1.6, TOP - 3, "bark2")
        if v == 0:
            for y in (-15, 15):
                m.cylinder((0, y, (TOP - 3) / 2), 2.6, TOP - 3, "z", "bark2")
                m.cylinder((0, y, 5), 3.1, 1.6, "z", "opt_iron")
    elif kind == "boats":                                    # planks across moored hulls
        for i in range(8):
            x = -h + i * 4
            m.box(x, -HALF + 3 + rnd.uniform(0, 2), TOP - 2, x + 3.4, HALF - 3 - rnd.uniform(0, 2), TOP, rnd.choice(("wood_warm", "wood_warm2")))
        X, Y, Z = m._grid()
        w = 8.5 * np.sqrt(np.maximum(0, 1 - (Y / 24.0) ** 2))
        hull = (np.abs(X) < w * (0.55 + Z / 26)) & (Z < TOP - 2) & (Z >= 2) & (np.abs(Y) < 24)
        m.fill(hull, ("war_red", "corv_navy")[v])
        m.fill(hull & (Z > TOP - 5), "ivory")
        m.fill(hull & (Z < 5), "bark2")
    elif kind == "truss":                                    # steel over the ice
        m.box(-h, -HALF, TOP - 3, h, HALF, TOP, "gunmetal")
        for x in range(-16, 16, 4):
            m.box(x, -HALF + 3, TOP - 0.9, x + 2.8, HALF - 3, TOP, "steel2")
        for y in (-HALF + 1.5, HALF - 1.5):
            m.box(-h, y - 1.5, TOP - 0.9, h, y + 1.5, TOP, "opt_yellow2")
        for y in (-15, 0, 15):
            m.box(-h, y - 1.4, TOP - 8, h, y + 1.4, TOP - 3, "opt_iron")
        m.bar((-h, -15, TOP - 7), (h, 15, TOP - 7), 1, "opt_iron2")
        m.bar((-h, 15, TOP - 7), (h, -15, TOP - 7), 1, "opt_iron2")
        for _ in range(6):
            x = rnd.uniform(-14, 14)
            m.bar((x, -HALF + 1, TOP - 3), (x, -HALF + 1, TOP - rnd.uniform(6, 12)), 0.9, "rock_ice", 0.3)
    elif kind == "iron":                                     # plate and grating over the lava
        m.box(-h, -HALF, TOP - 4, h, HALF, TOP, "opt_iron")
        m.box(-h + 3, -HALF + 7, TOP - 4, h - 3, HALF - 7, TOP, 0)
        for x in range(-11, 13, 4):
            m.box(x, -HALF + 7, TOP - 2, x + 1.2, HALF - 7, TOP, "gunmetal")
        for y in (-4.5, 4.5):
            m.box(-h + 3, y - 0.6, TOP - 2, h - 3, y + 0.6, TOP, "gunmetal")
        for x in range(-14, 15, 7):
            for y in (-HALF + 2, HALF - 2):
                m.dot(x, y, TOP - 0.4, "steel2", 0.8)
        for y in (-15, 15):
            m.box(-h, y - 2, 2, h, y + 2, TOP - 4, "rusty" if v else "opt_iron2")
            m.box(-h, y - 2.4, 1, h, y + 2.4, 3, "rusty")
    elif kind == "timber":                                   # round logs, worn in the middle
        for i in range(8):
            m.cylinder((-h + 2 + i * 4, 0, TOP - 2), 2.0, 2 * HALF - rnd.uniform(0, 3), "y", "bark" if i % 3 else "wood_warm2")
        m.box(-h, -14, TOP - 1, h, 14, TOP, "wood_warm")
        for x in range(-14, 16, 6):
            m.box(x, -14, TOP - 0.8, x + 0.6, 14, TOP, "bark2")
        for y in (-14, 14):
            m.cylinder((0, y, TOP - 6), 2.6, STEP, "x", "bark2")
    elif kind == "rope":                                     # slats on two cables, a few gone, creepers under it
        for i in range(8):
            x = -h + i * 4
            if v and i == 5:
                continue
            m.box(x, -14 + rnd.uniform(-2, 1), TOP - 1.8, x + 2.7, 14 + rnd.uniform(-1, 2), TOP - rnd.uniform(0, 0.8), rnd.choice(("wood_warm", "wood_warm2", "bark", "wood_warm")))
        for y in (-12, 12):
            m.bar((-h, y, TOP - 2.6), (h, y, TOP - 2.6), 1.1, "ochre2")
        for _ in range(5):
            x, y = rnd.uniform(-14, 14), rnd.choice((-13, 13))
            z = rnd.uniform(4, 9)
            m.bar((x, y, TOP - 3), (x + rnd.uniform(-1.5, 1.5), y, z), 0.8, "leaf2")
            m.dot(x, y, z, rnd.choice(("leaf1", "leaf3")), 1.6)
    elif kind == "brass":                                    # green plate, a brass seam, an arch of iron below
        m.box(-h, -HALF, TOP - 3, h, HALF, TOP, "atlas_green2")
        for x in (-16, -5.3, 5.3):
            m.box(x, -HALF + 3, TOP - 0.6, x + 0.7, HALF - 3, TOP, "gunmetal2")
        for y in (-HALF + 2, 0, HALF - 2):
            m.box(-h, y - 1, TOP - 0.6, h, y + 1, TOP, "corv_gold2")
        for x in range(-14, 16, 4):
            for y in (-15, -3, 3, 15):
                m.dot(x, y, TOP, "corv_gold2", 0.7)
        for y in (-16, 16):
            for x in np.arange(-h, h, 0.5):
                z = 10 - 7 * (x / h) ** 2
                m.box(x, y - 1.6, z - 1.5, x + 0.5, y + 1.6, z + 1.5, "opt_iron")
            for x in (-16, -8, 0, 8, 15):
                m.box(x, y - 0.8, 10 - 7 * (x / h) ** 2, x + 1, y + 0.8, TOP - 3, "opt_iron")
    m.soft = False
    return m


def side(kind, n=0):
    """One edge of a piece, x along the bridge."""
    h = STEP / 2
    if kind in ("pier", "boats"):
        m = Model(STEP, 8, 26)
        m.bar((-h + 1, 0, 0), (-h + 1, 0, 13), 1.3, "bark2")
        m.dot(-h + 1, 0, 13, "wood_warm2", 1.7)
        for z0, d in ((12, 4), (6.5, 2.5)):
            m.sag((-h + 1, 0, z0), (h, 0, z0), d, 0.7, "ivory2")
        if n % 2 == 0:                                       # a lamp on every other post
            m.bar((-h + 1, 0, 13), (-h + 1, 0, 23), 0.7, "bark2")
            m.bar((-h + 1, 0, 23), (-h + 5, 0, 23), 0.5, "bark2")
            m.dot(-h + 5, 0, 20.5, "lamp_amber", 1.7)
        return m
    if kind == "truss":                                      # an arch of steel, higher to the middle
        top = [9 + 15 * math.sin(math.pi * k / 8.0) for k in range(9)]
        a, b = (top[4], top[4]) if n == 8 else (top[n], top[n + 1])     # 8: a level piece for a long one
        m = Model(STEP, 6, 32)
        m.box(-h, -1, 0, h, 1, 2, "opt_yellow2")
        m.bar((-h, 0, a), (h, 0, b), 1.5, "opt_yellow")
        m.bar((-h + 1, 0, 0), (-h + 1, 0, a), 1.2, "opt_yellow")
        m.bar((0, 0, 0), (0, 0, (a + b) / 2), 1.0, "opt_yellow2")
        if n < 4:
            m.bar((-h, 0, a), (0, 0, 1), 0.8, "opt_iron")
            m.bar((0, 0, (a + b) / 2), (h, 0, 1), 0.8, "opt_iron")
        else:
            m.bar((-h, 0, 1), (0, 0, (a + b) / 2), 0.8, "opt_iron")
            m.bar((0, 0, 1), (h, 0, b), 0.8, "opt_iron")
        m.bar((-h, 0, 7), (h, 0, 7), 0.6, "steel2")
        m.box(-h + 3, -0.6, b if n < 4 else a, h - 3, 0.6, (b if n < 4 else a) + 0.9, "white2") if n in (3, 4, 8) else None
        if n % 2:
            m.dot(0, 0, (a + b) / 2 + 2, "lamp_amber", 1.4)
        return m
    if kind == "iron":                                       # chains between heavy posts
        m = Model(STEP, 8, 24)
        m.block(-h, -2.4, 0, -h + 5, 2.4, 16, "opt_iron", 0.5)
        m.block(-h - 0.4, -3, 14, -h + 5.6, 3, 17, "rusty", 0.5)
        m.box(-h + 1.2, -2.8, 5, -h + 3.8, 2.8, 11, "ember")
        for z, d in ((14, 5), (8, 4)):
            for i in range(20):
                k = i / 19.0
                m.dot(-h + 5 + k * (STEP - 5), 0, z - math.sin(k * math.pi) * d, "steel2" if i % 2 else "opt_iron2", 1.1)
        return m
    if kind == "rope":
        m = Model(STEP, 14, 26)
        for z, d in ((14, 2.5), (8, 1.5)):
            m.sag((-h, 0, z), (h, 0, z), d, 0.8, "ochre")
        for x in range(-16, 16, 4):
            m.bar((x + 1, 0, 0), (x + 1 + (2 if x % 8 else -2), 0, 12), 0.45, "ochre2")
        rnd = random.Random(30 + n)
        for _ in range(4):
            x = rnd.uniform(-14, 14)
            m.dot(x, 0, 12, rnd.choice(("leaf1", "leaf2", "leaf3")), rnd.uniform(1.3, 2.2))
        if n % 2 == 0:
            m.bar((-h + 2, 0, 12), (-h + 2, 0, 9), 0.5, "gunmetal")
            m.dot(-h + 2, -0.5, 7.5, "lamp_amber", 1.8)
        return m
    if kind == "brass":                                      # turned balusters, a globe on every other post
        m = Model(STEP, 9, 28)
        m.box(-h, -1.2, 0, h, 1.2, 1.6, "atlas_green2")
        for x in np.arange(-h + 6, h, 3.2):
            m.bar((x, 0, 1), (x, 0, 11), 0.6, "corv_gold2")
            m.dot(x, 0, 5, "corv_gold", 1.0)
        m.box(-h, -1.3, 11, h, 1.3, 12.8, "corv_gold2")
        m.block(-h, -2.2, 0, -h + 4, 2.2, 14.5, "atlas_cream", 0.5)
        if n % 2 == 0:
            m.bar((-h + 2, 0, 14), (-h + 2, 0, 20), 0.7, "opt_iron")
            m.dot(-h + 2, 0, 22, "lamp_amber", 2.4)
            m.dot(-h + 2, 0, 24.6, "corv_gold2", 0.9)
        return m
    m = Model(STEP, 8, 30)                                   # timber: a plain rail, crossed
    m.bar((-h + 1, 0, 0), (-h + 1, 0, 14), 1.6, "bark2")
    m.bar((-h, 0, 12.5), (h, 0, 12.5), 1.3, "bark")
    m.bar((-h, 0, 2), (h, 0, 11.5), 0.8, "wood_warm2")
    m.bar((-h, 0, 11.5), (h, 0, 2), 0.8, "wood_warm2")
    if n % 2 == 0:
        m.bar((-h + 1, 0, 14), (-h + 1, 0, 25), 0.8, "bark2")
        m.bar((-h + 1, 0, 25), (-h + 6, 0, 25), 0.6, "bark2")
        m.block(-h + 4, -1.5, 19, -h + 7, 1.5, 23, "lamp_amber", 0.5)
    return m


def gate(kind):
    """One post of the pair at an end (a post stands on either edge)."""
    m = Model(16, 16, 46)
    if kind in ("pier", "boats"):
        m.cylinder((0, 0, 11), 3, 22, "z", "bark2")
        m.cylinder((0, 0, 6), 3.8, 3, "z", "ivory2")
        m.cylinder((0, 0, 14), 3.8, 3, "z", "ivory2")
        m.dot(0, 0, 23.5, "lamp_amber", 2.2)
        m.dot(0, 0, 22, "ivory", 2.6)
    elif kind == "truss":
        for x in (-3, 3):
            m.box(x - 1.2, -3, 0, x + 1.2, 3, 34, "opt_yellow")
        for z in range(3, 34, 6):
            m.bar((-3, 0, z), (3, 0, z + 5), 0.8, "opt_yellow2")
        m.block(-5, -4.5, 0, 5, 4.5, 6, "deck2", 0.5)
        m.box(-4.5, -3.4, 33, 4.5, 3.4, 36, "opt_iron")
        m.dot(0, 0, 37, "lamp_red", 1.5)
        for z in (12, 16, 20):
            m.box(-4.4, -3.2, z, 4.4, 3.2, z + 2, "hazard_k")
    elif kind == "iron":
        m.block(-6, -6, 0, 6, 6, 7, "rock2", 1)
        m.block(-4.5, -4.5, 7, 4.5, 4.5, 26, "ter_basalt", 1)
        m.block(-5.5, -5.5, 24, 5.5, 5.5, 28, "opt_iron", 1)
        m.box(-2, -4.8, 11, 2, 4.8, 21, "ember")
        m.dot(0, 0, 30, "furnace", 2.6)
        m.dot(0, 0, 32, "lamp_amber", 1.6)
    elif kind == "rope":                                     # a carved trunk, roots and all
        m.bar((0, 0, 0), (0, 0, 32), 4, "bark", 3)
        for i in range(5):
            a = i * math.tau / 5
            m.bar((0, 0, 6), (math.cos(a) * 6.5, math.sin(a) * 6.5, 0), 1.7, "bark2", 1)
        for z in (14, 25):
            m.bar((0, 0, z), (0, 0, z + 2), 4.3, "ochre")
        m.dot(0, 0, 33, "leaf2", 4.5)
        m.dot(2, -2, 35, "leaf3", 2.8)
        m.dot(0, -4.6, 20, "lamp_amber", 2)
    elif kind == "brass":                                    # a pier of pale stone with a strong box on it
        m.block(-6.4, -6.4, 0, 6.4, 6.4, 5, "ivory2", 1)
        m.block(-5, -5, 5, 5, 5, 27, "atlas_cream", 1)
        m.block(-6.2, -6.2, 26, 6.2, 6.2, 29, "corv_gold2", 1)
        m.block(-4.4, -4, 29, 4.4, 4, 36, "atlas_green2", 1)
        for x in (-3, 3):
            m.box(x - 0.6, -4.3, 29, x + 0.6, 4.3, 36.4, "corv_gold2")
        m.dot(0, -4.3, 32.6, "corv_gold", 1.2)
        m.dot(0, -5.6, 19, "lamp_amber", 2.0)
    else:
        m.cylinder((0, 0, 14), 3, 28, "z", "bark")
        m.block(-5, -5, 0, 5, 5, 5, "rock4", 1)
        for i in range(4):
            m.box(-6 + i * 1.4, -5 + i, 28 + i, 6 - i * 1.4, 5 - i, 29 + i, "leaf2" if i % 2 else "ter_moss")
        m.block(-1.8, -5, 20, 1.8, -2.4, 25, "lamp_amber", 0.5)
    return m


KINDS = {"pier": (2, 2), "boats": (2, 2), "truss": (1, 9), "iron": (2, 1), "timber": (1, 2), "rope": (2, 2), "brass": (1, 2)}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for k, (decks, sides) in KINDS.items():
        if want and k not in want:
            continue
        for v in range(decks):
            deck(k, v).export("vx_ob_%s_deck%s" % (k, "_v2" if v else ""), blend=False, preview=False)
        for n in range(sides):
            side(k, n).export("vx_ob_%s_side_%d" % (k, n), blend=False, preview=False)
        gate(k).export("vx_ob_%s_gate" % k, blend=False, preview=False)
        print("built", k, flush=True)


if __name__ == "__main__":
    main()
