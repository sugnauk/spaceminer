"""Galaxy at Large: BOW WORKS: the built-in equipment ahead of a ship's screens.
Machinery first (frames, a main duct, tanks, valves, rams, pipe runs), and the
pilot's instruments let into one bank that belongs to it. Everything takes a
`ship_noses.Nose`, places in tiles, heights in voxels and a palette, so any
maker's ship can be fitted out with it:

    pal = dict(body=, dark=, trim=, trim2=, line=, glow=, hot=, warm=, face=)

| Function | What it is |
|---|---|
| bank | the instrument bank: one desk from hull to hull, to let dials into |
| orrery | the system she is in: a sun, planets on their rings, a gimbal over it |
| lander | the landing scanner: the ground below, a pad on it |
| stormglass | the weather in space: a storm and where she lies to it |
| gauge | a small round gauge with a needle |
| frame | a hull frame across the deck, thick where it meets the skin |
| duct | a length of the main duct, flanged and bolted at its ends |
| tank | a pressure tank strapped down fore and aft |
| valve | a hand wheel on its stem |
| ram | a hydraulic ram between two points |
| run | pipes side by side along a path, clamped down |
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


def orrery(n, pal, x, y, r, high=9):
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


def lander(n, pal, x, y, r, high=6):
    """The ground below in steps of height, a pad on it and the way down."""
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


def stormglass(n, pal, x, y, r, high=7):
    """The weather between the stars: a storm winding in on its eye, and her
    own mark at the edge of it."""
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


def gauge(n, pal, x, y, r, high, turn, mat="face"):
    d, a = _dish(n, pal, x, y, r, high, 0.05)
    n.m.g[d < r - 0.05, DECK + high - 1] = M[pal[mat]]
    n.m.g[(d < r - 0.06) & (d > r * 0.6) & (np.mod(a / TAU * 8, 1) < 0.2), DECK + high - 1] = M["dark"]
    n.pipe([(x, y, high - 0.5), (x + math.cos(turn) * r * 0.6, y + math.sin(turn) * r * 0.6, high - 0.5)], 0.6, pal["hot"])


def bank(n, pal, y0, y1, high):
    """One desk right across, plated and bolted, with a lip along its after edge."""
    q = n.full & (n.Y > y0) & (n.Y < y1)
    n.m.g[q, DECK:DECK + high - 1] = M[pal["dark"]]
    n.m.g[q, DECK + high - 1] = M[pal["body"]]
    seam = np.abs(np.mod(n.X + 0.4, 0.8) - 0.4) < 0.016
    n.m.g[q & seam, DECK + high - 1] = M[pal["dark"]]
    for y in (y0, y1 - 0.07):
        n.m.g[n.full & (n.Y > y) & (n.Y < y + 0.07), DECK + high - 1:DECK + high + 1] = M[pal["trim"]]
    bolt = (np.mod(n.X + 0.32, 0.4) < 0.06) & ((np.abs(n.Y - y0 - 0.17) < 0.03) | (np.abs(n.Y - y1 + 0.17) < 0.03))
    n.m.g[q & bolt, DECK + high] = M[pal["trim2"]]


def frame(n, pal, y, low=4, high=15, deep=0.3):
    """Its foot runs across under everything; its shoulders stand up the hull."""
    q = n.full & (np.abs(n.Y - y) < 0.09)
    n.m.g[q, DECK:DECK + low] = M[pal["body"]]
    n.m.g[q & (np.abs(n.Y - y) < 0.03), DECK + low] = M[pal["trim"]]
    edge = n.half(y)
    for sx in (-1, 1):
        for k in range(6):                                      # a stepped knee
            x0, x1 = sorted((sx * edge, sx * (edge - deep - 0.3 + k * 0.07)))
            z0, z1 = low + (high - low) * k // 6, low + (high - low) * (k + 1) // 6
            n.box(x0, y - 0.09, x1, y + 0.09, z0, z1, pal["body"])
            n.box(x0, y + 0.05, x1, y + 0.09, z1 - 1, z1, pal["trim"])


def duct(n, pal, x, y0, y1, r, z, mat=None, r1=None, bands=1):
    """y1 is the after end, radius r; it narrows to r1 forward."""
    r1 = r1 or r
    n.barrel(x, y0, y1, r, z, pal[mat or "body"], r1)
    for k in range(bands):
        t = (k + 1) / (bands + 1)
        n.barrel(x, y1 - (y1 - y0) * t - 0.03, y1 - (y1 - y0) * t + 0.03, r + (r1 - r) * t + 0.7, z, pal["dark"])
    for y, q in ((y1, r), (y0, r1)):
        n.barrel(x, y - 0.06, y + 0.06, q + 2, z, pal["trim"])
        for k in range(9):
            t = math.pi * k / 8
            n.pipe([(x + math.cos(t) * (q + 1.4) / 32, y - 0.09, z + math.sin(t) * (q + 1.4)), (x + math.cos(t) * (q + 1.4) / 32, y + 0.09, z + math.sin(t) * (q + 1.4))], 0.7, pal["trim2"])


def tank(n, pal, x, y0, y1, r, mat, z=None):
    z = r if z is None else z
    n.barrel(x, y0 + r / 48, y1 - r / 48, r, z, pal[mat])
    for y in (y0 + r / 48, y1 - r / 48):
        n.ball(x, y, z, (r, r * 0.66, r), pal[mat])
    for t in (0.25, 0.75):
        y = y0 + (y1 - y0) * t
        n.barrel(x, y - 0.035, y + 0.035, r + 1, z, pal["trim2"])
    mid = (y0 + y1) / 2
    n.box(x - 0.035, mid - 0.14, x + 0.035, mid + 0.14, z + r - 1, z + r + 1, pal["glow"])


def valve(n, pal, x, y, high, r=0.17, mat="hot"):
    n.drum(x, y, 1.5, 0, high, pal["trim2"])
    n.gear(x, y, r, high, high + 2, pal[mat], 0, pal["trim"], 4)


def ram(n, pal, a, b):
    """a: the cylinder's end, b: where its rod is pinned."""
    mid = tuple(a[k] + (b[k] - a[k]) * 0.58 for k in range(3))
    n.pipe([a, b], 1.2, pal["face"])
    n.pipe([a, mid], 2.6, pal["dark"])
    for p in (mid, a):
        n.ball(*p, 3.1, pal["trim"])
    n.ball(*b, 2.4, pal["trim2"])


def run(n, pal, pts, mats, gap=0.13, r=1.6):
    """Pipes side by side, `gap` tiles apart sideways, a clamp at every bend."""
    for k, mat in enumerate(mats):
        n.pipe([(px + (k * gap if px > 0 else -k * gap), py, pz) for px, py, pz in pts], r, pal[mat])
    for px, py, pz in pts[1:-1]:
        x0, x1 = sorted((px - math.copysign(0.09, px), px + math.copysign((len(mats) - 1) * gap + 0.09, px)))
        n.box(x0, py - 0.035, x1, py + 0.035, 0, pz + 3, pal["dark"])
