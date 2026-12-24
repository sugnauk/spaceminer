"""Galaxy at Large: SHIP NOSES (7): the two ships in fine_classics.py. Ahead of
the pilot is one built-in machine, wall to wall: a main instrument, and the
pipes, cables and valves that run it (Angus, Dec 2026: the finish of the
Samara's chart, no scenery, no loose collection of things). See ship_noses.py
for how a nose is built.

| Ship | What is in her nose |
|---|---|
| margrave | fire control: a battle table coupled to the breech of the long gun |
| turbot | the scanner: a round scope in a bank of plumbing off three other ships |
"""
import math

import numpy as np

import voxlib as V
from ship_cabin import DECK, S
from ship_noses import bay
from ship_noses_hull import console
from ship_noses_small import polar

M = V.M


def bank(n, deep, high, body, rail, panel):
    """Machinery built in along both sides and across the front, `deep` tiles
    from the glass. Its mask."""
    edge = np.array([n.half(y) for y in n.Y[0]])[None, :]
    inset = np.minimum(edge - np.abs(n.X), n.Y - n.top) - 0.34
    q = n.room & (inset < deep) & (n.Y < 1.72)
    n.m.g[q, DECK:DECK + high] = M[body]
    along = np.where(edge - np.abs(n.X) < n.Y - n.top, n.Y, np.abs(n.X))
    n.m.g[q & (inset > deep - 0.05) & (np.mod(along, 0.5) < 0.36), DECK + 3:DECK + high - 4] = M[panel]
    n.m.g[q & (inset > deep - 0.05) & (np.mod(along, 0.12) < 0.05) & (np.mod(along, 0.5) < 0.36), DECK + 3:DECK + high - 4] = M["dark"]
    n.m.g[q & (np.abs(inset - deep + 0.05) < 0.05), DECK + high - 1:DECK + high + 1] = M[rail]
    n.m.g[q & (np.mod(along, 0.75) < 0.035), DECK + high - 1] = M["dark"]
    return q


def run(n, inset, z, r, mat, flange, step=0.7, aft=1.65):
    """A pipe the whole way round at `inset` tiles from the glass, flanged."""
    front_y = n.top + 0.34 + inset
    side = [(n.half(y) - 0.34 - inset, y) for y in np.linspace(aft, front_y, 9)]
    pts = [(-x, y, z) for x, y in side] + [(x, y, z) for x, y in side[::-1]]
    n.pipe(pts, r, mat)
    left = 0.0
    for a, b in zip(pts, pts[1:]):
        long = math.dist(a, b)
        while left < long:
            t = left / long
            n.ball(*[a[k] + (b[k] - a[k]) * t for k in range(3)], r + 0.9, flange)
            left += step
        left -= long


def gauge(n, x, y, z, r=4.4, lamp=None):
    n.drum(x, y, r, z, z + 2, "steel2")
    n.drum(x, y, r - 1.2, z + 1, z + 2.4, lamp or "ivory")
    n.pipe([(x, y, z + 2.6), (x + 0.06, y - 0.06, z + 2.6)], 0.5, "red2")


def valve(n, x, y, z, mat):
    """A hand wheel."""
    n.drum(x, y, 1.2, z - 4, z + 1, "steel2")
    d, a = polar(n, x, y)
    q = ((d < 0.16) & (d > 0.11)) | ((d < 0.13) & (np.mod(a, 90) < 16))
    n.m.g[q, DECK + z:DECK + z + 2] = M[mat]


def spanner(n, x, y, z, long=0.42):
    """Clipped down, where the last engineer left it."""
    n.box(x - long / 2, y - 0.025, x + long / 2, y + 0.025, z, z + 1, "steel")
    for sx in (-1, 1):
        n.drum(x + sx * long / 2, y, 2.4, z, z + 1, "steel")
        n.drum(x + sx * (long / 2 + 0.04), y, 1, z, z + 1.2, "dark")
        n.box(x + sx * 0.1 - 0.03, y - 0.05, x + sx * 0.1 + 0.03, y + 0.05, z, z + 2, "red2")


def small_ship(n, x, y, z, k, mat, trim, back=1):
    """A ship the size of a hand. back: 1 with its stern to the pilot."""
    for i in range(int(9 * k)):
        w = 0.022 * k + 0.016 * i
        n.box(x - w, y + back * (i / 32.0 - 0.14 * k), x + w, y + back * (i / 32.0 - 0.14 * k) + 0.04, z, z + 2, mat)
    n.box(x - 0.04, y - 0.05, x + 0.04, y + 0.08, z + 2, z + 3.4, trim)


def margrave():
    s = S["crv"]
    n = bay("margrave", "box", 1.3, 24, 9, True)
    n.deck(s, ("corv_navy", "umbra_black2", "blue2"), [(-2.4, 1.0, 2.4, 1.6)])
    n.glass(s)
    X, Y = n.X, n.Y
    bank(n, 0.95, 13, "corv_navy", "gold2", "gunmetal")
    run(n, 0.2, 16, 2.6, "gunmetal", "gold2")
    run(n, 0.44, 15, 1.5, "copper", "steel2", 0.9)
    y0, a, b = 0.32, 2.3, 1.02                                                 # the table, grown out of the bank
    ring = np.maximum(np.maximum(np.abs(X) / a, np.abs(Y - y0) / b), (np.abs(X) / a + np.abs(Y - y0) / b) * 0.72)
    n.box(-1.5, n.top + 0.4, 1.5, y0, 0, 13, "corv_navy")
    n.box(-2.9, y0 - 0.34, 2.9, y0 + 0.2, 0, 11, "gunmetal2")
    n.m.g[ring < 0.93, DECK:DECK + 10] = M["corv_navy"]
    n.m.g[(ring < 0.93) & (ring > 0.88) & (np.mod(X, 0.34) < 0.2), DECK + 2:DECK + 8] = M["gunmetal"]
    n.m.g[ring < 1, DECK + 9:DECK + 14] = M["gold2"]
    n.m.g[ring < 0.9, DECK + 12:] = 0
    face = ring < 0.9
    n.m.g[face, DECK + 11] = M["umbra_black"]
    n.m.g[face & ((np.mod(X + 0.012, 0.3) < 0.032) | (np.mod(Y - y0 + 0.012, 0.3) < 0.032)), DECK + 11] = M["blue2"]
    d, _ = polar(n, 0, y0 + 0.7)
    for r in (0.55, 1.1, 1.65):
        n.m.g[face & (np.abs(d - r) < 0.018), DECK + 11] = M["helix_glow"]
    n.m.g[face & (np.abs(X) < 0.035) & (Y < y0 + 0.5), DECK + 11] = M["gold"]                 # her line of fire
    small_ship(n, 0, y0 + 0.6, 12, 1.4, "ivory", "gold2")
    for x, y in ((-0.7, 0.55), (0.7, 0.55), (-1.25, 0.32), (1.25, 0.32)):
        small_ship(n, x, y0 + y, 12, 1.0, "ivory2", "gold2")
    for x, y, k in ((0.0, -0.6, 1.3), (-0.6, -0.42, 1.0), (0.66, -0.5, 1.0), (1.2, -0.2, 0.9), (-1.3, -0.32, 0.9)):
        small_ship(n, x, y0 + y, 12, k, "war_red2", "lamp_red", -1)
    # the breech of the long gun, coming in through the bow, coupled to the table
    f = n.top + 0.1
    n.barrel(0, f, f + 0.75, 17, 17, "gunmetal")
    for y, r, c in ((0.12, 18.6, "gold2"), (0.4, 18.6, "gold2"), (0.66, 19, "steel2")):
        n.barrel(0, f + y, f + y + 0.1, r, 17, c)
    n.barrel(0, f + 0.75, f + 0.82, 12, 17, "gunmetal2")
    n.barrel(0, f + 0.82, f + 0.85, 6, 17, "helix_glow")
    for sx in (-1, 1):
        n.hose((sx * 0.62, f + 0.45, 20), (sx * 1.35, y0 - 0.75, 14), -3, 2.2, ("copper", "copper", "gunmetal2"))
        n.hose((sx * 0.5, f + 0.7, 9), (sx * 2.1, y0 - 0.5, 12), -2, 1.6, ("red2", "red2", "dark"))
        n.box(sx * 1.15 - 0.2, f + 0.15, sx * 1.15 + 0.2, f + 0.55, 13, 21, "gunmetal2")              # rams that lay it
        n.pipe([(sx * 1.15, f + 0.35, 17), (sx * 0.55, f + 0.35, 17)], 2.4, "steel")
        for k in range(3):
            x = n.half(1.2 - k * 0.42) - 1.06
            gauge(n, sx * x, 1.42 - k * 0.42, 13, 4, ("lamp_green", "ivory", "lamp_amber")[k])
        valve(n, sx * (n.half(0.0) - 0.98), 0.02, 18, "red2")
    spanner(n, -2.35, f + 0.62, 13)
    return n.m


def panels(n):
    """The scanner's two boards."""
    # port of it the hold, a lamp a box; starboard what it hears
    n.box(-2.35, 0.86, -0.9, 1.5, 0, 12, "ivory2")
    n.box(-2.35, 1.45, -1.0, 1.5, 10, 12, "rusty")
    n.box(-1.92, 0.92, -1.28, 1.44, 12, 13, "dark")
    for i in range(4):
        for j in range(3):
            n.box(-1.87 + i * 0.15, 0.97 + j * 0.15, -1.77 + i * 0.15, 1.07 + j * 0.15, 13, 14, "umbra_seam" if (i, j) == (3, 0) else ("teal_glow", "lamp_amber", "teal2")[(i + j * 2) % 3])
    n.box(0.9, 0.86, 2.35, 1.5, 0, 12, "ivory2")
    n.box(1.0, 1.45, 2.35, 1.5, 10, 12, "rusty")
    n.box(1.28, 0.92, 1.92, 1.44, 12, 13, "dark")
    for k in range(6):
        n.box(1.33 + k * 0.095, 1.38 - (0.12 + (k * 5) % 4 * 0.09), 1.39 + k * 0.095, 1.38, 13, 14, "lamp_green" if k != 3 else "lamp_red")


def turbot():
    s = S["tid"]
    n = bay("turbot", "bow", 1.2, 24, 7)
    n.deck(s, ("floor3", "dark", "hdeck2"), [(-1.6, 1.3, 1.6, 1.7)])
    n.glass(s)
    q = bank(n, 0.98, 12, "ivory2", "rusty", "gunmetal2")
    n.on(q & (n.X < -1.9) & (n.Y > 0.2) & (n.Y < 0.75), "teal2", 12)               # panels off three other ships
    n.on(q & (n.X > 1.2) & (n.Y < 0.2), "red2", 12)
    run(n, 0.18, 15, 2.4, "copper", "gunmetal2", 0.6)
    run(n, 0.4, 14, 1.4, "steel2", "rusty", 0.85)
    y0, r = 0.42, 1.06                                                         # the scope, let into the bank
    n.box(-1.3, n.top + 0.4, 1.3, y0, 0, 12, "ivory2")
    n.box(-2.2, y0 - 0.5, 2.2, y0 + 0.1, 0, 12, "ivory2")
    d, a = polar(n, 0, y0)
    panels(n)
    n.m.g[d < r + 0.1, DECK:DECK + 13] = M["gunmetal2"]
    n.m.g[(d < r + 0.1) & (np.mod(a, 30) < 8), DECK + 12] = M["steel"]
    n.m.g[(d < r) & (d > r - 0.13), DECK + 12:DECK + 15] = M["copper"]
    face = d < r - 0.13
    n.m.g[face, DECK + 12:] = 0
    n.m.g[face, DECK + 11] = M["dark"]
    n.m.g[face & (np.mod(a + 75, 360) < 40) & (d > 0.06), DECK + 11] = M["teal2"]
    for k in (0.3, 0.6, 0.88):
        n.m.g[np.abs(d - k) < 0.018, DECK + 11] = M["teal_glow"]
    n.m.g[face & (d > r - 0.24) & (np.mod(a + 1.5, 30) < 3), DECK + 11] = M["ivory"]
    n.pipe([(0, y0, 12), (0.3, y0 - 0.82, 12)], 0.7, "teal_glow")
    for x, y, c in ((-0.45, -0.3, "lamp_red"), (-0.3, 0.42, "lamp_red"), (0.5, 0.2, "lamp_red"), (0.18, -0.33, "lamp_amber")):   # patrols, and a customer
        n.drum(x, y0 + y, 2, 11, 13, c)
    for sx in (-1, 1):
        n.hose((sx * 0.75, y0 - 0.85, 14), (sx * 1.75, y0 - 0.62, 13), -3, 2, ("copper", "copper", "dark"))
        n.hose((sx * 1.0, y0 + 0.4, 9), (sx * 1.35, 1.0, 6), 1, 1.6, ("red2", "red2", "dark"))
    x = n.half(1.2) - 1.1
    for k in range(3):
        gauge(n, -(n.half(1.4 - k * 0.4) - 1.08), 1.4 - k * 0.4, 12, 4, ("lamp_green", "ivory", "lamp_amber")[k])
    valve(n, x, 1.35, 17, "red2")
    valve(n, n.half(0.8) - 1.08, 0.88, 17, "opt_yellow")
    n.box(-1.75, n.top + 0.9, -1.35, n.top + 1.2, 12, 14, "hazard")               # a patch, and what was used to put it on
    spanner(n, 1.65, n.top + 1.12, 12)
    return n.m


NOSES = {"margrave": margrave, "turbot": turbot}
SIDES = {
    "margrave": ("crv", 2.3, console(("lamp_blue", "gold2"), ("lamp_blue", "ivory", "lamp_amber"), 51)),
    "turbot": ("tid", 2.3, console(("teal2", "lamp_green_dim"), ("lamp_green", "lamp_amber", "stencil"), 52)),
}
