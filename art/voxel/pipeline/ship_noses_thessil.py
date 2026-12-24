"""Galaxy at Large: SHIP NOSES (6): the Thessil's two ships. Both hulls are
opened right to the tip, so nothing of the bow hangs over the screens. See
ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| samara | the star pool: a chart of lights lying in dark water, copper rings over it |
| arbour | the spring: where the water of her garden starts, falling pool to pool |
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
    """The spring. Her water is lifted to the bow and falls back pool to pool
    toward the garden, cleaned by what grows beside it. A walk either side."""
    s = S["ths"]
    n = Nose("arbour", tiles=7, size=(9, 23))
    n.deck(s, ("wood_warm2", "th_bark2", "wood_warm"))
    n.planks(("wood_warm", "wood_warm2", "wood_warm"), "th_bark2", 8)
    n.step(s)
    n.ribs(s, (-4.6, -3.2, -1.8, -0.4), "th_bloom", 20)
    rnd = np.random.RandomState(12).rand(*n.X.shape)
    # the bow is all fern, the pipe that feeds the spring comes up through it
    bow = n.room & (n.Y < -5.2)
    n.m.g[bow, DECK:DECK + 22] = M["th_oat2"]
    n.m.g[bow & (rnd > 0.4), DECK + 21] = M["th_deep2"]
    edges = np.array([n.half(y) for y in n.Y[0]])[None, :]
    # pools: from row, to row, how high the water stands
    pools = ((-5.6, -4.3, 21), (-4.3, -3.0, 17), (-3.0, -1.7, 13), (-1.7, -0.3, 9), (-0.3, 1.35, 5))
    for k, (y0, y1, z) in enumerate(pools):
        bulge = 0.16 * np.sin((n.Y - y0) / (y1 - y0) * math.pi)
        w = np.minimum(edges - 0.5, 0.72 + k * 0.17) + bulge
        q = (np.abs(n.X) < w) & (n.Y > y0) & (n.Y < y1)
        n.m.g[q, DECK:DECK + z + 2] = M["th_oat2"]
        n.m.g[q & (rnd > 0.72), DECK + z + 1] = M["th_oat"]
        n.m.g[q & (np.mod(n.X * 3 + k * 0.5, 1) < 0.08), DECK:DECK + z] = M["th_bark2"]
        wet = K.erode(q, 4)
        n.m.g[wet, DECK + z:DECK + z + 2] = 0
        n.m.g[wet, DECK + z - 1] = M["th_teal"]
        n.m.g[wet & (np.mod(np.hypot(n.X, (n.Y - y0) * 1.1) * 4.5, 1) < 0.16), DECK + z - 1] = M["th_sage"]
        # the lip, and the water going over it
        gap = np.abs(n.X) < 0.26 + 0.03 * k
        lip = q & gap & (n.Y > y1 - 0.15)
        n.m.g[lip, DECK + z:DECK + z + 2] = 0
        n.m.g[lip, DECK + z - 1] = M["th_sage"]
        if k < len(pools) - 1:
            n.box(-0.26 - 0.03 * k, y1 - 0.02, 0.26 + 0.03 * k, y1 + 0.07, pools[k + 1][2] - 2, z, "th_sage")
            for x in (-0.18, -0.04, 0.11, 0.2):
                n.box(x, y1 + 0.03, x + 0.05, y1 + 0.09, pools[k + 1][2] - 2, z, "lamp_white")
            foam = (np.abs(n.X) < 0.34) & (n.Y > y1 + 0.07) & (n.Y < y1 + 0.24) & (rnd > 0.45)
            n.m.g[foam, DECK + pools[k + 1][2] - 1] = M["th_cream"]
    # lilies on the last two
    for k, (x, y, z, r) in enumerate(((-0.55, -1.2, 9, 5), (0.6, -0.8, 9, 4.4), (-0.7, 0.4, 5, 6), (0.75, 0.15, 5, 5), (0.5, 0.85, 5, 5.4), (-0.35, 0.95, 5, 4))):
        n.drum(x, y, r, z - 1, z, ("th_lime2", "th_deep")[k % 2])
        if k % 2 == 0:
            n.ball(x - 0.03, y, z + 1, (2.4, 2.4, 1.8), "th_petal")
    # the pipe up, and its copper mouth
    n.barrel(0, -6.6, -5.5, 7, 25, "th_copper")
    for y in (-6.3, -5.9, -5.55):
        n.barrel(0, y, y + 0.09, 8.4, 25, "th_copper2")
    n.barrel(0, -5.52, -5.46, 5.4, 25, "th_sage")
    n.box(-0.14, -5.48, 0.14, -5.36, 19, 25, "lamp_white")
    # ferns and flowers down both banks, lanterns between, a bench to sit by it
    for sx in (-1, 1):
        for k, y in enumerate((-5.9, -5.0, -4.0, -2.6, -1.1)):
            x = sx * max(n.half(y) - 0.62, 0.35)
            if y > -5:
                n.drum(x, y, 9, 0, 9, "th_copper2", 10)
                n.drum(x, y, 8, 8, 10, "th_bark2")
            fern(n, x, y, 27 if y < -5.2 else 24 if y < -4.5 else 17, 11, 30 + k * 3 + sx, ("th_petal", None, "th_cream", None, "th_petal")[k])
        lantern(n, sx * 1.55, -3.3, 24)
        lantern(n, sx * 1.95, -0.1, 24)
        a, b = sorted((sx * 2.25, sx * 3.0))
        n.box(a, 0.15, b, 1.45, 0, 7, "wood_warm2")
        n.box(a + 0.04, 0.19, b - 0.04, 1.41, 7, 10, ("th_petal2", "th_teal")[sx > 0])
        n.box(a + 0.12, 0.3, b - 0.12, 0.6, 10, 14, ("th_oat", "th_eye2")[sx > 0])
    return thessil(n.m)


def arbour_side(m, s):
    """Seed trays under small lamps, the length of the wall."""
    desk(m, s, ("th_petal2", "th_bloom"), ("th_petal", "th_eye", "th_lime"), 21)
    thessil(m)


NOSES = {"samara": samara, "arbour": arbour}
SIDES = {"arbour": ("ths", 2.3, arbour_side)}
