"""Galaxy at Large: SHIP NOSES (6): the Thessil's two ships. Both hulls are
opened right to the tip, so nothing of the bow hangs over the screens. See
ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| samara | the star pool: a chart of lights lying in dark water, copper rings over it |
| arbour | plain flying kit: a small compass dial, a row of screens, panel lights |
"""
import math
import random

import numpy as np

import kit_station as K
import voxlib as V
from ship_cabin import DECK, S, thessil
from ship_noses import Nose, desk

M = V.M
TAU = math.tau


def fern(n, x, y, z, r, seed, bloom=None):
    n.bush([(x, y, z, (r, r * 0.8, r * 0.6)), (x + 0.12, y + 0.1, z - 2, (r * 0.6, r * 0.5, r * 0.4))], seed, ("th_deep", "th_deep2", "th_lime2"), 0.3, bloom)


def lantern(n, x, y, high):
    n.pipe([(x, y, 0), (x, y, high)], 1.1, "th_copper")
    n.ball(x, y, high + 2, (3, 3, 3.6), "th_copper2")
    n.ball(x, y, high + 1.6, (2.8, 3.4, 2.6), "th_bloom")


def rim(n, deep, high, mats):
    """A shelf along the inside of the hull, `deep` tiles wide. Its mask."""
    q = n.full & ~K.erode(n.full | (n.Y > 1.9), int(deep * 32))
    n.m.g[q, DECK:DECK + high] = M[mats[0]]
    n.m.g[q, DECK + high] = M[mats[1]]
    n.m.g[q & K.erode(n.full, int(deep * 32) - 2), DECK + high] = M[mats[2]]
    return q


def samara():
    """The star pool. She finds her way by it: the stars about her float as
    lights in still water, and the rings over it turn as she does. A planted
    sill runs round the bow under the window."""
    s = S["ths"]
    n = Nose("samara", tiles=7, size=(7, 13))
    n.deck(s, ("wood_warm2", "th_bark2", "wood_warm"))
    n.planks(("wood_warm", "wood_warm2", "wood_warm"), "th_bark2", 8)
    sill = rim(n, 0.42, 9, ("th_dark2", "th_bark2", "th_copper"))
    h = np.random.RandomState(4).rand(*n.X.shape)
    n.m.g[sill & (h > 0.5), DECK + 9] = M["th_deep"]
    for k, (x, y) in enumerate(((0.0, -1.12), (-0.62, -0.98), (0.62, -0.98), (-1.12, -0.6), (1.12, -0.6), (-2.95, 1.5), (2.95, 1.5), (-1.75, 1.25), (1.75, 1.25))):
        fern(n, x, y, 12, 8, 60 + k, (None, "th_petal", "th_cream")[k % 3])
    n.m.g[~n.room, DECK + 10:] = 0
    # the pool: a copper rim, black water, a chart lying in it
    d = np.hypot(n.X, n.Y - 0.42)
    n.m.g[d < 1.22, DECK:DECK + 9] = M["th_dark2"]
    n.m.g[(d < 1.22) & (np.mod(np.arctan2(n.Y - 0.42, n.X) * 12 / math.pi, 1) < 0.12), DECK:DECK + 8] = M["th_copper2"]
    n.m.g[(d < 1.24) & (d > 1.08), DECK + 9] = M["th_copper"]
    n.m.g[d < 1.08, DECK + 7:DECK + 10] = 0
    n.m.g[d < 1.08, DECK + 6] = M["dark"]
    for r in (0.36, 0.66, 0.93):
        n.m.g[np.abs(d - r) < 0.02, DECK + 6] = M["th_sage2"]
    rnd = random.Random(8)
    stars = []
    for k in range(17):
        a, r = rnd.uniform(0, TAU), math.sqrt(rnd.uniform(0.02, 0.92))
        stars.append((math.cos(a) * r, 0.42 + math.sin(a) * r))
        n.drum(*stars[-1], (1.0, 1.4, 2.1)[k % 3], 6, 8.5, ("lamp_white", "th_bloom", "th_eye")[k % 3])
    way = [(-0.75, 0.75), (-0.35, 0.35), (0.12, 0.5), (0.45, 0.02), (0.72, 0.1)]                 # the road she is on
    for a, b in zip(way, way[1:]):
        n.pipe([(*a, 7), (*b, 7)], 0.7, "th_petal")
    for p in way:
        n.drum(*p, 2.2, 6, 9.5, "th_petal")
    # the rings over it, and what they turn on
    for tilt, r, c, w in ((0.35, 1.12, "th_copper", 1.5), (-0.6, 0.94, "th_oat", 1.2), (1.05, 0.76, "th_copper", 1.2)):
        pts = []
        for k in range(41):
            t = math.pi * k / 40
            pts.append((math.cos(t) * r, 0.42 - math.sin(t) * r * 0.5 * math.sin(tilt), 10 + math.sin(t) * r * 25))
        n.pipe(pts, w, c)
        n.ball(*pts[12 + int(r * 14)], 3.0, "th_bloom" if c == "th_oat" else "th_eye")
    for sx in (-1, 1):
        n.box(sx * 1.14 - 0.1, 0.32, sx * 1.14 + 0.1, 0.52, 0, 13, "th_copper2")
        n.ball(sx * 1.14, 0.42, 14, 3.2, "th_copper")
    # a cushion to look out from at either hand
    for sx in (-1, 1):
        n.drum(sx * 2.35, 1.35, 10, 0, 5, "th_teal" if sx > 0 else "th_petal2")
        n.drum(sx * 2.35, 1.35, 8, 5, 6.5, "th_sage" if sx > 0 else "th_petal")
        lantern(n, sx * 1.72, 0.05 + 0.75, 22)
    return thessil(n.m)


def arbour():
    """Plain flying kit, as the Oruun ships have it: a small compass dial set in
    the deck, a row of screens beyond it and panel lights along the sides."""
    s = S["ths"]
    n = Nose("arbour", tiles=7, size=(9, 23))
    n.deck(s, ("th_dark2", "th_dark", "th_deep2"), [])
    n.step(s)
    n.ribs(s, (-4.6, -3.0, -1.4), "th_bloom", 20)
    # the dial: a low rim, dark glass, four marks and one needle
    cy = 0.35
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    n.m.g[d < 0.72, DECK:DECK + 3] = M["th_dark"]
    n.m.g[(d < 0.72) & (d > 0.6), DECK + 3] = M["th_copper"]
    n.m.g[d < 0.6, DECK + 2] = M["dark"]
    n.m.g[np.abs(d - 0.34) < 0.025, DECK + 2] = M["th_sage2"]
    n.m.g[(d < 0.58) & (d > 0.46) & (np.mod(a / TAU * 4 + 0.5, 1) < 0.07), DECK + 2] = M["th_eye"]
    lean = math.radians(-62)
    n.pipe([(0, cy, 4), (math.cos(lean) * 0.5, cy + math.sin(lean) * 0.5, 4)], 1.0, "th_bloom")
    n.drum(0, cy, 2, 3, 6, "th_copper")
    # the screens: three on one low desk, facing back to the pilot
    n.box(-1.75, -1.15, 1.75, -0.7, 0, 9, "th_dark")
    n.box(-1.75, -0.74, 1.75, -0.7, 7, 9, "th_copper")
    for k, x in enumerate((-1.15, 0, 1.15)):
        n.box(x - 0.5, -1.1, x + 0.5, -0.78, 9, 10, "dark")
        for r, w in enumerate(((0.7, 0.4), (0.35, 0.75), (0.6, 0.5))[k]):
            y = -1.02 + r * 0.12
            n.box(x - 0.42, y, x - 0.42 + w, y + 0.04, 10, 11, "th_sage" if r else "th_petal2")
    # small lights let into the deck, following the hull in to the tip
    for y, x in ((0.9, 2.5), (0.1, 2.3), (-0.7, 2.1), (-2.2, 1.6), (-3.8, 1.15), (-5.4, 0.7)):
        for sx in (-1, 1):
            n.box(sx * x - 0.08, y - 0.14, sx * x + 0.08, y + 0.14, 0, 1, "th_copper2")
            n.box(sx * x - 0.04, y - 0.1, sx * x + 0.04, y + 0.1, 1, 2, "lamp_white")
    return thessil(n.m)


def arbour_side(m, s):
    """Seed trays under small lamps, the length of the wall."""
    desk(m, s, ("th_petal2", "th_bloom"), ("th_petal", "th_eye", "th_lime"), 21)
    thessil(m)


NOSES = {"samara": samara, "arbour": arbour}
SIDES = {"arbour": ("ths", 2.3, arbour_side)}
