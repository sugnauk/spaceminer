"""Galaxy at Large: SHIP NOSES (6): the Thessil's two ships. Both hulls are
opened right to the tip, so nothing of the bow hangs over the screens. See
ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| samara | the star pool: a chart of lights lying in dark water, copper rings over it |
| arbour | the bow works (bow_works.py): duct, turbine, tanks and pipes, feeding the pilot's instrument bank |
"""
import math
import random

import numpy as np

import kit_station as K
import bow_works as P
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


PILOT = dict(body="th_dark", dark="th_dark2", trim="th_copper", trim2="th_copper2", line="th_sage", glow="th_bloom", hot="th_petal", warm="th_eye", face="th_cream")


def arbour():
    """The bow works. Air and light come in at the tip and run aft down one
    main duct to the turbine; its pipes feed the tanks along both sides and the
    instrument bank the pilot reads. Hull frames cross under all of it."""
    s = S["ths"]
    n = Nose("arbour", tiles=7, size=(9, 23))
    n.deck(s, ("th_dark2", "th_dark", "th_deep2"), [(sx * 1.0 - 0.45, y, sx * 1.0 + 0.45, y + 0.95) for sx in (-1, 1) for y in (-2.3, -3.5)])
    n.step(s)
    for y in (-1.2, -2.4, -3.6, -4.8, -6.0):
        P.frame(n, PILOT, y)
    # the turbine, then the duct going forward from it to the intake
    P.duct(n, PILOT, 0, -3.25, -1.42, 15, 9, None, 12, 3)
    P.duct(n, PILOT, 0, -4.8, -3.25, 9, 9, "dark", 8, 2)
    P.duct(n, PILOT, 0, -6.5, -4.8, 7, 9, "body", 5, 3)
    n.barrel(0, -6.72, -6.55, 7, 9, "th_copper", 9)
    n.barrel(0, -6.76, -6.7, 6, 9, "th_bloom")
    for k in range(5):                                           # its blades, seen through a slot in the case
        y = -2.9 + k * 0.26
        n.box(-0.2, y, 0.2, y + 0.2, 20, 24, "dark")
        n.box(-0.2, y + 0.05, 0.2, y + 0.13, 24, 25, "th_bloom" if k % 2 else "th_petal")
    n.box(-0.26, -2.98, -0.2, -1.62, 20, 26, "th_copper")
    n.box(0.2, -2.98, 0.26, -1.62, 20, 26, "th_copper")
    for q, c in ((14, "th_dark2"), (11, "th_copper2"), (9.5, "dark"), (5, "th_petal"), (3, "th_bloom")):      # its after end
        n.barrel(0, -1.37, -1.35 + (14 - q) * 0.004, q, 9, c)
    for sx in (-1, 1):
        # tanks along the hull between the frames, each piped to the turbine
        P.tank(n, PILOT, sx * 1.62, -2.28, -1.32, 7, "line")
        P.tank(n, PILOT, sx * 1.2, -3.48, -2.52, 6, "warm" if sx > 0 else "line")
        n.pipe([(sx * 1.62, -1.8, 8), (sx * 1.0, -1.8, 9), (sx * 0.4, -1.8, 12)], 2.2, "th_copper")
        n.pipe([(sx * 1.2, -3.0, 7), (sx * 0.8, -3.0, 9), (sx * 0.34, -3.0, 11)], 2.0, "th_copper")
        P.valve(n, PILOT, sx * 0.98, -1.8, 15)
        P.valve(n, PILOT, sx * 0.78, -3.0, 13, 0.17, "trim")
        # rams that swing the duct's head, pinned to the frames
        P.ram(n, PILOT, (sx * 0.98, -3.72, 8), (sx * 0.28, -4.6, 11))
        P.ram(n, PILOT, (sx * 0.68, -4.95, 8), (sx * 0.2, -5.8, 11))
        # and the pipes that come back down the sides to the bank
        P.run(n, PILOT, [(sx * 0.42, -5.9, 7), (sx * 0.5, -4.4, 7), (sx * 0.62, -3.4, 7), (sx * 0.62, -2.6, 7), (sx * 0.72, -1.4, 7), (sx * 0.72, -0.85, 7)], ("trim2", "hot"))
        P.run(n, PILOT, [(sx * 1.95, -2.2, 7), (sx * 2.02, -1.5, 7), (sx * 1.95, -0.85, 7)], ("trim2",))
    # the bank, with her instruments let into it
    P.bank(n, PILOT, -0.98, 1.22, 8)
    P.orrery(n, PILOT, 0, 0.14, 0.98)
    P.lander(n, PILOT, -1.72, 0.32, 0.5, 9)
    P.stormglass(n, PILOT, 1.72, 0.32, 0.5, 9)
    for sx in (-1, 1):
        for k in range(3):
            P.gauge(n, PILOT, sx * (1.2 + k * 0.36), -0.55, 0.15, 9, (0.6, 2.4, 4.0)[k] * sx)
        for k in range(4):
            n.box(sx * (1.3 + k * 0.17) - 0.05, 0.94, sx * (1.3 + k * 0.17) + 0.05, 1.03, 8, 9, ("lamp_white", "th_petal", "th_eye", "th_sage")[k])
    return thessil(n.m)


def arbour_side(m, s):
    """Seed trays under small lamps, the length of the wall."""
    desk(m, s, ("th_petal2", "th_bloom"), ("th_petal", "th_eye", "th_lime"), 21)
    thessil(m)


NOSES = {"samara": samara, "arbour": arbour}
SIDES = {"arbour": ("ths", 2.3, arbour_side)}
