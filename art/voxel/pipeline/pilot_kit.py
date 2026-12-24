"""Galaxy at Large: PILOT'S INSTRUMENTS to set out in a ship's nose, ahead of
the screens. Each is a thing a pilot would use, drawn to be told apart from
above. They take a `ship_noses.Nose`, a place in tiles and a palette, so any
maker's ship can have them:

    pal = dict(body=, dark=, trim=, trim2=, line=, glow=, hot=, warm=, face=)

| Function | What it is |
|---|---|
| orrery | the system she is in: a sun, planets on their rings, a gimbal over it |
| lander | the landing scanner: the ground below, a pad on it |
| stormglass | the weather in space: a storm and where she lies to it |
| tubes | fuel, air and coolant, standing in glass columns |
| radio | a signal set: dish, speaker, dials, a handset on its cord |
| shipglass | a small model of the ship on a lit table, for damage |
| clock | a ship's clock |
| telescope | a brass telescope on its mount |
| charts | rolled charts in a rack, one open on top |
| recorder | the flight recorder, bright so it is found |
"""
import math
import random

import numpy as np

import voxlib as V
from ship_cabin import DECK

M = V.M
TAU = math.tau


def _around(n, x, y):
    return np.hypot(n.X - x, n.Y - y), np.arctan2(n.Y - y, n.X - x)


def _dish(n, pal, x, y, r, high, rim=0.12):
    """A drum with a trimmed rim and dark glass sunk in it. Its distances and angles."""
    d, a = _around(n, x, y)
    n.m.g[d < r, DECK:DECK + high] = M[pal["body"]]
    n.m.g[(d < r) & (d > r - rim), DECK + high] = M[pal["trim"]]
    n.m.g[(d < r + 0.04) & (d > r - rim), DECK + 1:DECK + 3] = M[pal["trim2"]]
    n.m.g[d < r - rim, DECK + high - 1] = M["dark"]
    return d, a


def orrery(n, pal, x, y, r):
    high = 9
    d, a = _dish(n, pal, x, y, r, high, 0.14)
    n.m.g[(d < r) & (d > r - 0.14) & (np.mod(a / TAU * 24, 1) < 0.16), DECK + high] = M[pal["dark"]]
    rnd = random.Random(5)
    for k in range(14):
        t, q = rnd.uniform(0, TAU), math.sqrt(rnd.uniform(0.05, 0.9)) * (r - 0.18)
        n.drum(x + math.cos(t) * q, y + math.sin(t) * q, 0.9, high - 1, high, "lamp_white")
    # the planets, each on its ring
    worlds = ((0.36, 0.7, 2.6, pal["hot"], 0), (0.58, 2.5, 3.6, pal["line"], 1), (0.8, 5.3, 4.6, pal["glow"], 0))
    for q, t, size, mat, moon in worlds:
        n.m.g[np.abs(d - q * r) < 0.022, DECK + high] = M[pal["trim2"]]
        px, py = x + math.cos(t) * q * r, y + math.sin(t) * q * r
        n.pipe([(px, py, high - 1), (px, py, high + 4)], 0.8, pal["trim"])
        n.ball(px, py, high + 6, size, mat)
        if moon:
            n.ball(px + 0.17, py - 0.1, high + 8, 1.4, "lamp_white")
    px, py = [(x + math.cos(t) * q * r, y + math.sin(t) * q * r) for q, t, _s, _m, _o in worlds][2]
    n.pipe([(px, py, high + 6), (px, py - 0.02, high + 6)], 1, pal["glow"])
    gx, gy, gz = n.m._grid()                                    # the big one wears a ring
    e = np.hypot(gx - n.x(px), gy - n.y(py))
    n.m.fill((e < 8) & (e > 6) & (np.abs(gz - DECK - high - 6) < 0.8), pal["trim"])
    n.drum(x, y, 2, high - 1, high + 5, pal["trim"])
    n.ball(x, y, high + 8, 5.4, pal["warm"])
    # the gimbal over it, on two posts
    pts = [(x + math.cos(math.pi * k / 40) * r, y - math.sin(math.pi * k / 40) * r * 0.45, high + 2 + math.sin(math.pi * k / 40) * 8) for k in range(41)]
    n.pipe(pts, 1.3, pal["trim"])
    for sx in (-1, 1):
        n.box(x + sx * r - 0.09, y - 0.1, x + sx * r + 0.09, y + 0.1, 0, high + 3, pal["trim2"])
        n.ball(x + sx * r, y, high + 4, 2.6, pal["trim"])


def lander(n, pal, x, y, r):
    """The ground below in steps of height, a pad on it and the way down."""
    high = 6
    d, _a = _dish(n, pal, x, y, r, high, 0.1)
    glass = d < r - 0.1
    u, v = (n.X - x) / r, (n.Y - y) / r
    land = np.exp(-((u + 0.45) ** 2 + (v + 0.4) ** 2) * 5) * 1.1 + np.exp(-((u - 0.55) ** 2 + (v + 0.25) ** 2) * 7) * 0.8 + 0.12 * np.sin(u * 7 + v * 4)
    pad = np.hypot(u - 0.08, v - 0.38) < 0.27
    for k, mat in enumerate(("dark", "body", "line", "line", "face", "face")):
        q = glass & ~pad & (land > k * 0.17 - 0.05)
        n.m.g[q, DECK + high - 1 + k] = M[pal[mat]]
    n.m.g[pad, DECK + high - 1:DECK + high + 1] = M[pal["trim2"]]
    n.m.g[pad & (np.hypot(u - 0.08, v - 0.38) > 0.19), DECK + high] = M[pal["glow"]]
    n.drum(x + 0.08 * r, y + 0.38 * r, 1.3, high, high + 2, pal["hot"])


def stormglass(n, pal, x, y, r):
    """The weather between the stars: a storm winding in on its eye, and her
    own mark at the edge of it."""
    high = 7
    d, a = _dish(n, pal, x, y, r, high)
    glass = d < r - 0.12
    wind = np.mod(a + 5.2 * d / r, TAU / 2)                     # two arms
    n.m.g[glass & (wind < 1.25), DECK + high - 1] = M[pal["dark"]]
    n.m.g[glass & (wind < 0.8) & (d < r * 0.72), DECK + high - 1:DECK + high + 1] = M[pal["hot"]]
    n.m.g[glass & (wind < 0.35) & (d < r * 0.6), DECK + high - 1:DECK + high + 2] = M[pal["glow"]]
    n.drum(x, y, 2.4, high - 1, high + 3, pal["warm"])
    n.drum(x + r * 0.42, y + r * 0.55, 1.5, high - 1, high + 2, "lamp_white")
    for t in range(8):
        n.box(x + math.cos(t * TAU / 8) * (r - 0.06) - 0.02, y + math.sin(t * TAU / 8) * (r - 0.06) - 0.02,
              x + math.cos(t * TAU / 8) * (r - 0.06) + 0.02, y + math.sin(t * TAU / 8) * (r - 0.06) + 0.02, high, high + 2, pal["dark"])


def tubes(n, pal, x, y, levels=(0.85, 0.55, 0.7)):
    """Lying back towards the pilot, so how full they are is seen from above."""
    mats = (pal["glow"], pal["line"], pal["warm"])
    w = 0.26 * len(levels) / 2
    n.box(x - w - 0.08, y - 0.55, x + w + 0.08, y + 0.55, 0, 6, pal["body"])
    for sy in (-0.55, 0.47):
        n.box(x - w - 0.08, y + sy, x + w + 0.08, y + sy + 0.08, 0, 13, pal["trim"])
    for k, full in enumerate(levels):
        cx = x - w + 0.13 + k * 0.26
        n.barrel(cx, y - 0.47, y + 0.47, 3.2, 9, "dark")
        n.barrel(cx, y + 0.47 - 0.94 * full, y + 0.47, 3.2, 9, mats[k])
        for q in range(1, 5):
            n.box(cx - 0.1, y + 0.47 - q * 0.19, cx - 0.02, y + 0.49 - q * 0.19, 11, 13, pal["dark"])


def radio(n, pal, x, y):
    n.box(x - 0.5, y - 0.35, x + 0.5, y + 0.4, 0, 12, pal["body"])
    n.box(x - 0.5, y + 0.36, x + 0.5, y + 0.4, 10, 13, pal["trim"])
    for k in range(4):                                          # the speaker
        n.box(x - 0.42, y - 0.02 + k * 0.09, x - 0.1, y + 0.02 + k * 0.09, 12, 13, "dark")
    for k, mat in enumerate((pal["hot"], pal["glow"], pal["warm"])):
        n.drum(x + 0.02 + k * 0.17, y + 0.22, 1.7, 12, 14, mat)
    n.box(x + 0.0, y - 0.04, x + 0.42, y + 0.1, 12, 13, "dark")
    n.pipe([(x + 0.03, y + 0.02, 13), (x + 0.12, y + 0.06, 13), (x + 0.2, y - 0.01, 13), (x + 0.28, y + 0.06, 13), (x + 0.39, y + 0.02, 13)], 0.6, pal["line"])
    n.drum(x + 0.18, y - 0.22, 1.4, 12, 17, pal["trim2"])        # the dish
    n.drum(x + 0.18, y - 0.22, 4, 17, 20, pal["trim"], 9)
    n.drum(x + 0.18, y - 0.22, 3, 18, 20.5, pal["face"], 7)
    n.pipe([(x + 0.18, y - 0.22, 19), (x + 0.18, y - 0.22, 23)], 1.4, pal["hot"])
    n.pipe([(x - 0.42, y - 0.2, 14), (x - 0.14, y - 0.2, 14)], 1.7, pal["dark"])      # the handset
    for e in (-0.42, -0.14):
        n.ball(x + e, y - 0.2, 14, 2.4, pal["trim2"])
    n.pipe([(x - 0.42, y - 0.2, 13), (x - 0.58, y - 0.05, 4), (x - 0.62, y + 0.2, 2), (x - 0.5, y + 0.3, 5)], 0.9, pal["dark"])


def shipglass(n, pal, x, y, shape):
    """shape: the ship from above, rows nose first, '#' whole, '!' hurt, '*' engine."""
    wide, deep = max(len(r) for r in shape), len(shape)
    c = 2 / 32.0
    w, h = wide * c / 2 + 0.14, deep * c / 2 + 0.12
    n.box(x - w, y - h, x + w, y + h, 0, 9, pal["body"])
    n.box(x - w, y - h, x + w, y + h, 9, 10, pal["trim"])
    n.box(x - w + 0.06, y - h + 0.06, x + w - 0.06, y + h - 0.06, 9, 10, "dark")
    for k in range(1, 6):
        n.box(x - w + 0.06, y - h + k * h / 3, x + w - 0.06, y - h + k * h / 3 + 0.03, 9, 10, pal["dark"])
    for i, row in enumerate(shape):
        for j, s in enumerate(row):
            if s in "#!*":
                px, py = x + (j - wide / 2) * c, y + (i - deep / 2) * c
                n.box(px, py, px + c, py + c, 11, 14 if abs(j - wide / 2 + 0.5) < 2 else 13, pal[{"#": "line", "!": "warm", "*": "glow"}[s]])


def clock(n, pal, x, y, r):
    high = 8
    d, a = _dish(n, pal, x, y, r, high, 0.09)
    n.m.g[d < r - 0.09, DECK + high - 1] = M[pal["face"]]
    n.m.g[(d < r - 0.11) & (d > r - 0.2) & (np.mod(a / TAU * 12 + 0.5, 1) < 0.22), DECK + high - 1] = M["dark"]
    for t, q in ((-math.pi / 2, 0.62), (0.45, 0.42)):
        n.pipe([(x, y, high), (x + math.cos(t) * q * r, y + math.sin(t) * q * r, high)], 0.9, "dark")
    n.drum(x, y, 1.6, high - 1, high + 2, pal["hot"])
    n.drum(x, y - r - 0.03, 2, high - 3, high + 1, pal["trim"])


def telescope(n, pal, x, y0, y1):
    """Pointing out ahead: y1 is the eyepiece, y0 the lens."""
    for sx, sy in ((-0.34, 0.25), (0.34, 0.25), (0, -0.4)):
        n.pipe([(x + sx, (y0 + y1) / 2 + sy, 0), (x, (y0 + y1) / 2, 9)], 1.5, pal["trim2"])
    n.drum(x, (y0 + y1) / 2, 4, 7, 11, pal["trim"])
    mid, long = (y0 + y1) / 2, y1 - y0
    n.barrel(x, y1 - long * 0.18, y1, 2.6, 15, pal["trim2"])
    n.barrel(x, mid, y1 - long * 0.18, 4.2, 15, pal["dark"])
    n.barrel(x, y0, mid, 6, 15, pal["body"])
    for y, r in ((y1, 3.6), (y1 - long * 0.18, 5), (mid, 6.8), (mid - long * 0.3, 6.8), (y0 + 0.05, 7.4)):
        n.barrel(x, y - 0.05, y + 0.05, r, 15, pal["trim"])
    n.barrel(x, y0 - 0.03, y0, 5.6, 15, pal["glow"])
    n.barrel(x + 0.2, mid - 0.1, y1 - long * 0.15, 1.5, 21, pal["trim"])                 # the finder
    n.drum(x - 0.2, mid + 0.12, 2.4, 13, 17, pal["warm"])


def charts(n, pal, x, y):
    n.box(x - 0.42, y - 0.42, x + 0.42, y + 0.42, 0, 7, pal["trim2"])
    n.box(x - 0.42, y + 0.38, x + 0.42, y + 0.42, 5, 8, pal["trim"])
    for k in range(3):                                          # rolled, each tied with its own band
        cy, long = y - 0.33 + k * 0.17, (0.36, 0.28, 0.33)[k]
        n.axle(x - long, x + long, cy, 2.1, 9, pal["face"])
        n.axle(x - 0.06, x + 0.03, cy, 2.6, 9, (pal["hot"], pal["line"], pal["trim"])[k])
        for e in (-long, long - 0.04):
            n.axle(x + e, x + e + 0.04, cy, 1.2, 9, pal["trim2"])
    n.box(x - 0.36, y + 0.12, x + 0.36, y + 0.37, 7, 8, pal["face"])
    way = [(-0.28, 0.32), (-0.1, 0.19), (0.08, 0.29), (0.26, 0.18)]
    n.pipe([(x + a, y + b, 8.5) for a, b in way], 0.9, pal["hot"])
    n.drum(x + 0.26, y + 0.18, 1.6, 8, 11, pal["trim"])


def recorder(n, x, y):
    n.box(x - 0.26, y - 0.2, x + 0.26, y + 0.2, 0, 9, "fire_orange")
    for k in (-0.17, 0.11):
        n.box(x + k, y - 0.21, x + k + 0.06, y + 0.21, 0, 10, "lamp_white")
    n.pipe([(x - 0.1, y, 9), (x - 0.1, y, 12), (x + 0.1, y, 12), (x + 0.1, y, 9)], 1.0, "dark")
