"""Galaxy at Large: SHIP NOSES (10): the second half of ship_noses_gear.py.

| Ship | The machine, and the instrument it is run by |
|---|---|
| sparrow | the gas for her little jets and the block that shares it out; herself, and which jets are lit |
| talon | the motors that hold her canards; her wings from ahead, and how far they bend |
| tern | the lance: a rod between four flash lamps; the iris, and what waits behind it |
| drover | the drum, six canisters round it, the wheel that moves it on one; which is at the door |
| limpet | her ring of cutters and the motor in the middle; the cut, how far round, how deep |
| consul | the gold vanes and the rams that open them; who answers to her |
| cauldron | the crucible, its burners, the moulds; what is in the pot, layer by layer |
| seneschal | the revolver and the trough it feeds; the chambers, and the way out |
| forge | hot coils either side of one pump; heat in against heat out |
| dredger | the crane's turning foot and its claw; how far it reaches over the two hulls |
| mattock | the lance between two sprung cheeks; the rock, and where it will crack |
| paragon | two great breeches on their recoil springs; two lines of sight that meet on the enemy |
| nocturne | two engines breathing out through cold mixers; the way through other people's radar |
| cormorant | six pumps off one pipe, an engine to each; six tapes in line |
| bombard | a missile on its loading arms; six hatches, two keys |
| duskwing | the long tanks that bring her home; where the fuel lies in her |
"""
import math
import random

import numpy as np

import bow_works as P
import kit_station as K
from nose_kit import tray
from ship_cabin import DECK
from ship_noses_gear import clockwise, inside
from ship_noses_works import TAU, begin, feeds, finish, ink, ladder, lamps, needle, pane, sight


def spring(n, x, y0, y1, r, z, mat, turns=6, thick=1.1):
    """A coil lying fore and aft; r in voxels."""
    pts = [(x + math.cos(k * TAU / 12) * r / 32, y0 + (y1 - y0) * k / (12 * turns), z + math.sin(k * TAU / 12) * r) for k in range(12 * turns + 1)]
    n.pipe(pts, thick, mat)


def shape(n, pts):
    """The mask of a polygon, its corners in tiles."""
    q = np.zeros(n.X.shape, bool)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        if y0 != y1:
            q ^= ((n.Y < y0) != (n.Y < y1)) & (n.X < x0 + (n.Y - y0) * (x1 - x0) / (y1 - y0))
    return q


def both(pts):
    """The left half of an outline, bow to stern, made whole."""
    return pts + [(-x, y) for x, y in reversed(pts)]


# ---------------------------------------------------------------- small


def sparrow():
    s, pal, n = begin("sparrow", "hlx", "prow", 0.8, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.2, -1.6, 1.2, -0.4)])
    P.frame(n, pal, -1.6, 4, 12, 0.1)
    # two bottles, the block between them, a pipe to each corner of her
    n.drum(0, -1.0, 11, 0, 11, "helix_white2")
    n.drum(0, -1.0, 9, 11, 13, "helix_cyan")
    n.drum(0, -1.0, 6.5, 13, 16, "steel2")
    n.drum(0, -1.0, 2.6, 16, 18, "opt_yellow")
    for k in range(8):
        t = (k + 0.5) * TAU / 8
        x, y = math.cos(t), math.sin(t)
        n.pipe([(x * 0.28, -1.0 + y * 0.28, 8), (x * 0.52, -1.0 + y * 0.44, 8)], 1.7, "copper" if k % 2 else "blue2")
        n.drum(x * 0.44, -1.0 + y * 0.38, 2.6, 0, 13, "red2" if k % 2 else "opt_yellow")
    for sx in (-1, 1):
        n.ball(sx * 0.8, -1.05, 10, (8, 12, 8), "opt_yellow" if sx < 0 else "helix_white2")
        n.barrel(sx * 0.8, -1.08, -1.0, 8.8, 10, "steel2")
        n.pipe([(sx * 0.62, -1.0, 9), (sx * 0.4, -1.0, 9)], 1.8, "steel")
        for y in (-1.72, -0.5):                                  # a cluster of jets, seen from behind
            x = sx * (0.5 if y < -1 else 0.62)
            n.box(x - 0.14, y - 0.08, x + 0.14, y + 0.08, 0, 9, "helix_white2")
            for q in (-0.07, 0.07):
                n.drum(x + q, y, 2, 9, 12, "gunmetal2", 3)
    P.bank(n, pal, -0.32, 1.62, 9)
    x, y = 0.0, 0.56
    d, a, g = sight(n, pal, x, y, 0.84, 11, (), "blue2", 0.1)
    ink(n, g & (np.abs(d - 0.66) < 0.016), 10, "blue2")
    ink(n, g & (d > 0.6) & (np.mod(np.degrees(a) + 2, 45) < 4), 10, "helix_cyan")
    body = shape(n, both([(-0.02, 0.1), (-0.11, 0.3), (-0.17, 0.62), (-0.36, 0.82), (-0.34, 0.94), (-0.12, 0.92)]))
    ink(n, g & body, 10, "helix_white", 2)
    ink(n, g & body & (np.abs(n.X) < 0.05) & (np.abs(n.Y - 0.42) < 0.09), 12, "blue2")
    for jx, jy, dx, dy, on in ((-0.13, 0.24, -1, 0, 1), (0.13, 0.24, 1, 0, 0), (-0.36, 0.86, -1, 0, 0), (0.36, 0.86, 1, 0, 1), (-0.07, 0.96, 0, 1, 1), (0.07, 0.96, 0, 1, 1)):
        n.pipe([(jx + dx * 0.05, jy + dy * 0.03, 11), (jx + dx * (0.2 if on else 0.08), jy + dy * (0.17 if on else 0.06), 11)], 1.3, "lamp_amber" if on else "gunmetal")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 0.92, -0.02, 0.17, 11, 4 + sx)
        ladder(n, pal, sx * 1.13 - 0.14, 0.5, sx * 1.13 + 0.14, 1.42, 0.8 if sx < 0 else 0.6, "opt_yellow" if sx < 0 else "helix_glow")
    return finish(n, s, 18)


def talon():
    s, pal, n = inside("talon", "war", (-1.95, -0.7), [(-0.8, -1.8, 0.8, -0.5)])
    # a motor a side on one gearbox, the rods out to her canards
    n.box(-0.24, -1.55, 0.24, -0.75, 0, 15, "war_red2")
    n.gear(0, -1.15, 0.19, 15, 18, "brass", 12, "steel", 5)
    for sx in (-1, 1):
        P.duct(n, pal, sx * 0.55, -1.75, -1.15, 6, 9, "line", None, 2)
        n.gear(sx * 0.55, -0.86, 0.2, 6, 11, "steel", 10, "war_red", 4)
        n.pipe([(sx * 0.55, -1.1, 9), (sx * 0.55, -0.9, 9)], 2, "steel2")
        P.ram(n, pal, (sx * 0.55, -0.86, 14), (sx * 1.02, -1.45, 14))
        n.pipe([(sx * 0.26, -1.4, 6), (sx * 0.42, -1.4, 7)], 1.6, "brass")
        n.pipe([(sx * 1.0, -0.95, 5), (sx * 1.05, -0.5, 5)], 1.5, ("ember", "dark"))
    P.duct(n, pal, 0, -2.2, -1.6, 5, 11, "body", 4, 1)
    P.bank(n, pal, -0.48, 1.62, 9)
    # from ahead: the wings, straight at rest, and the curve they are in
    q = pane(n, pal, -0.92, -0.26, 0.92, 0.72)
    for v in range(-2, 3):
        ink(n, q & (np.abs(n.Y - 0.26 - v * 0.17) < 0.012) & (np.mod(n.X, 0.1) < 0.05), 8, "war_gun")
    n.pipe([(-0.8, 0.36, 8.5), (0.8, 0.36, 8.5)], 0.7, "war_red2")
    pts = [(-0.8 + 0.08 * k, 0.36 - 0.42 * abs((k - 10) / 10.0) ** 2.2, 9.5) for k in range(21)]
    n.pipe(pts, 1.5, "ivory2")
    n.ball(0, 0.35, 10, (5, 4, 3.4), "war_red")
    for k in (0, 20):
        n.drum(*pts[k][:2], 2.2, 9, 13, "lamp_amber")
    for sx in (-1, 1):
        n.pipe([(sx * 0.1, 0.44, 9), (sx * 0.3, 0.58, 9)], 1.0, "steel")
    P.gauge(n, pal, 0, 1.1, 0.33, 11, 5.3)
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 0.62, 1.05, 0.23, 11, 3 + sx)
        ladder(n, pal, sx * 1.08 - 0.12, -0.18, sx * 1.08 + 0.12, 0.62, 0.7 if sx < 0 else 0.45, "ember")
    lamps(n, -0.97, 1.42, ("lamp_green", "lamp_green", "lamp_amber"))
    lamps(n, 0.55, 1.42, ("lamp_green", "lamp_red_dim", "gunmetal"))
    return n.m


def tern():
    s, pal, n = begin("tern", "hlx", "box", 0.5, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.3, -1.6, 1.3, -0.4)])
    P.frame(n, pal, -1.7, 4, 12, 0.1)
    # the rod, mirrors at its ends, two flash lamps either side of it
    n.box(-0.7, -1.62, 0.7, -0.55, 0, 6, "steel2")
    n.barrel(0, -1.62, -0.6, 5, 14, "neon_pink")
    n.barrel(0, -1.62, -0.6, 2.2, 17.5, "lamp_white")
    for y in (-1.72, -0.64):
        n.box(-0.42, y, 0.42, y + 0.12, 0, 22, "helix_white2")
        n.box(-0.42, y + 0.08, 0.42, y + 0.12, 20, 23, "helix_cyan")
    for sx in (-1, 1):
        for x, z in ((0.27, 9), (0.33, 17)):
            n.barrel(sx * x, -1.58, -0.66, 2.8, z, "helix_glow")
            for y in (-1.3, -0.95):
                n.barrel(sx * x, y, y + 0.05, 3.8, z, "copper")
        for k in range(2):                                       # what charges the lamps
            y = -1.38 + k * 0.5
            n.drum(sx * 0.98, y, 7, 0, 13, "blue2")
            n.drum(sx * 0.98, y, 7.6, 9, 11, "helix_cyan")
            n.drum(sx * 0.98, y, 3, 13, 15, "opt_yellow")
            n.pipe([(sx * 0.98, y, 15), (sx * 0.66, y + 0.02, 19), (sx * 0.36, y + 0.04, 19)], 1.2, "red2")
    n.barrel(0, -2.0, -1.7, 8, 14, "steel2", 5)
    P.bank(n, pal, -0.34, 1.62, 9)
    # the iris in her nose, half open
    x, y = 0.0, 0.56
    d, a, g = sight(n, pal, x, y, 0.86, 11, (), "dark", 0.1)
    twist = np.mod(np.degrees(a) + d * 95, 45)
    ink(n, g, 10, "steel2")
    ink(n, g & (twist < 22.5), 10, "steel")
    ink(n, g & (twist < 3.5), 10, "gunmetal2")
    ink(n, g & (d > 0.7), 10, "helix_white2")
    ink(n, g & (d > 0.7) & (np.mod(np.degrees(a) + 2, 22.5) < 4), 10, "gunmetal2")
    n.m.g[d < 0.34, DECK + 10] = 0
    ink(n, d < 0.34, 9, "neon_pink2")
    ink(n, d < 0.24, 9, "neon_pink", 2)
    ink(n, d < 0.11, 9, "lamp_white", 3)
    for sx in (-1, 1):
        ladder(n, pal, sx * 1.15 - 0.15, -0.1, sx * 1.15 + 0.15, 0.96, 0.88 if sx < 0 else 0.4, "neon_pink" if sx < 0 else "helix_glow")
        P.gauge(n, pal, sx * 1.14, 1.26, 0.18, 10, 2 + sx)
    return finish(n, s, 18)


PIPS = (((0, 0),), ((-1, 0), (1, 0)), ((-1, 1), (0, 0), (1, -1)), ((-1, -1), (1, -1), (-1, 1), (1, 1)),
        ((-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)), ((-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)))


def drover():
    s, pal, n = begin("drover", "atl", "box", 0.5, floor=("gunmetal", "dark", "gunmetal2"), grate=[(-1.4, -1.6, 1.4, -0.4)])
    P.frame(n, pal, -1.8, 4, 12, 0.1)
    # the drum from over it
    cx, cy = -0.36, -1.12
    n.drum(cx, cy, 25, 0, 5, "atlas_green2")
    n.drum(cx, cy, 25, 5, 7, "atlas_cream")
    n.drum(cx, cy, 22, 6, 8, "gunmetal2")
    for k in range(6):
        t = k * TAU / 6 + 0.26
        x, y = cx + math.cos(t) * 0.48, cy + math.sin(t) * 0.48
        c = ("ochre", "atlas_green", "blue2", "red2", "atlas_green", "ochre")[k]
        n.drum(x, y, 6.6, 7, 19, c)
        n.drum(x, y, 7, 12, 14, "atlas_cream2")
        n.drum(x, y, 4.8, 19, 21, "atlas_cream")
        n.box(x - 0.1, y - 0.03, x + 0.1, y + 0.03, 21, 23, "steel2")
    n.drum(cx, cy, 5, 7, 17, "steel2")
    n.drum(cx, cy, 2.6, 17, 20, "red2")
    # a slotted wheel, and the pin that moves it on by a sixth
    gx, gy = 0.86, -1.3
    d, a = np.hypot(n.X - gx, n.Y - gy), np.arctan2(n.Y - gy, n.X - gx)
    star = (d < 0.36) & ~((np.abs(np.mod(np.degrees(a), 60) - 30) < 9) & (d > 0.16))
    ink(n, star, 5, "steel", 5)
    n.drum(gx, gy, 3, 10, 13, "ochre")
    n.drum(gx - 0.04, gy + 0.55, 8, 4, 8, "ochre")
    n.drum(gx + 0.02, gy + 0.36, 2.2, 8, 13, "red2")
    n.drum(gx - 0.04, gy + 0.55, 3, 8, 15, "gunmetal2")
    n.pipe([(cx + 0.7, cy - 0.1, 7), (gx - 0.34, gy, 7)], 2, "steel2")
    n.pipe([(1.24, -1.4, 5), (1.3, -0.8, 5), (1.25, -0.4, 5)], 1.6, "red2")
    P.bank(n, pal, -0.32, 1.62, 9)
    # six windows; the one at the door is lit, the one you want is not it
    x, y = 0.0, 0.58
    _d, _a, _g = sight(n, pal, x, y, 0.86, 11, (), "dark", 0.1)
    for k in range(6):
        t = math.radians(-90 + k * 60)
        u, v = x + math.cos(t) * 0.48, y + math.sin(t) * 0.48
        n.drum(u, v, 6.4, 10, 12, "atlas_cream" if k else "lamp_amber")
        n.drum(u, v, 4.8, 11, 12.5, "gunmetal2")
        for px, py in PIPS[k]:
            n.box(u + px * 0.07 - 0.025, v + py * 0.07 - 0.025, u + px * 0.07 + 0.025, v + py * 0.07 + 0.025, 12, 14, "lamp_white" if k else "lamp_amber")
    needle(n, x, y, 0.24, math.radians(210), 12, "red2", "atlas_cream")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.12, 0.12, 0.22, 11, 3 + sx)
        ladder(n, pal, sx * 1.16 - 0.14, 0.5, sx * 1.16 + 0.14, 1.4, 0.7 if sx < 0 else 0.5, "lamp_amber" if sx < 0 else "lamp_green")
    return finish(n, s)


def limpet():
    s, pal, n = begin("limpet", "tid", "bow", 0.8, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.4, -1.7, 1.4, -0.4)])
    P.frame(n, pal, -1.75, 4, 12, 0.1)
    cy = -1.12
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    ink(n, d < 0.86, 0, "teal2", 5)
    ink(n, (d < 0.8) & (d > 0.62), 5, "steel2", 5)
    ink(n, (d < 0.62) & (d > 0.55) & (np.mod(a / TAU * 30, 1) < 0.5), 5, "steel", 5)
    ink(n, (d < 0.55), 3, "dark", 2)
    for k in range(8):                                           # the cutters on it, each a toothed disc on edge
        t = k * TAU / 8 + 0.2
        x, y = math.cos(t) * 0.72, cy + math.sin(t) * 0.72
        n.gear(x, y, 0.13, 10, 13, "copper", 8, "ivory", 0)
        n.drum(x, y, 1.8, 13, 16, "red2")
    P.duct(n, pal, 0, -1.4, -0.85, 8, 11, "warm", None, 2)
    for sx in (-1, 1):
        n.gear(sx * 0.36, cy + 0.02, 0.15, 5, 10, "copper", 9, "steel", 4)
        P.ram(n, pal, (sx * 1.12, -0.5, 7), (sx * 0.96, -1.35, 9))
        n.pipe([(sx * 0.3, -0.9, 14), (sx * 0.7, -0.45, 14), (sx * 0.95, -0.38, 7)], 1.5, "red2")
    P.bank(n, pal, -0.32, 1.62, 9)
    # the cut
    x, y = 0.0, 0.57
    d, _a, g = sight(n, pal, x, y, 0.86, 11, (), "dark", 0.1)
    t = clockwise(n, x, y)
    plate = g & (d < 0.7)
    ink(n, plate, 10, "steel2")
    ink(n, plate & ((np.abs(np.mod(n.X + 0.15, 0.3) - 0.15) < 0.012) | (np.abs(np.mod(n.Y, 0.24) - 0.12) < 0.012)), 10, "gunmetal")
    kerf = plate & (np.abs(d - 0.5) < 0.05)
    ink(n, kerf & (t < 248), 10, "ember")
    ink(n, kerf & (t >= 248) & (np.mod(t, 16) < 8), 10, "ivory")
    q = math.radians(248 - 90)
    n.ball(x + math.cos(q) * 0.5, y + math.sin(q) * 0.5, 11, 3.6, "lamp_amber")
    n.ball(x + math.cos(q) * 0.5, y + math.sin(q) * 0.5, 13, 2, "lamp_white")
    n.box(-0.05, y - 0.05, 0.05, y + 0.05, 10, 12, "teal_glow")
    for sx in (-1, 1):
        ladder(n, pal, sx * 1.12 - 0.14, 0.0, sx * 1.12 + 0.14, 0.94, 0.55 if sx < 0 else 0.8, "ember" if sx < 0 else "teal_glow")
        P.gauge(n, pal, sx * 1.14, 1.25, 0.18, 10, 4 + sx)
    return finish(n, s)


# ---------------------------------------------------------------- medium


def consul():
    s, pal, n = begin("consul", "crv", "bow", 1.5, grate=[(-1.9, -2.0, 1.9, -0.45)])
    P.frame(n, pal, -2.05, 4, 13, 0.1)
    # the vanes, half open on one hub, a ram under the outermost
    cy = -0.62
    for k in range(9):
        t = math.radians(-90 + (k - 4) * 17)
        far = 1.32 - 0.06 * abs(k - 4)
        dx, dy = math.cos(t), math.sin(t)
        u = (n.X * dx + (n.Y - cy) * dy)
        v = np.abs(-n.X * dy + (n.Y - cy) * dx)
        z = 9 + 2 * (4 - abs(k - 4))
        blade = (u > 0.2) & (u < far) & (v < 0.04 + 0.085 * u / far) & n.room
        ink(n, blade, z, "corv_gold" if k % 2 == 0 else "corv_gold2", 2)
        ink(n, blade & (v < 0.014), z + 2, "ivory")
        ink(n, blade & (u > far - 0.07), z + 2, "teal_glow")
    n.drum(0, cy, 9, 0, 19, "corv_navy")
    n.drum(0, cy, 7, 19, 21, "corv_gold")
    n.drum(0, cy, 3, 21, 23, "teal_glow")
    for sx in (-1, 1):
        P.ram(n, pal, (sx * 1.6, -0.6, 8), (sx * 1.0, -1.05, 10))
        P.tank(n, pal, sx * 1.62, -1.5, -0.85, 7, "warm" if sx < 0 else "line")
        n.pipe([(sx * 1.55, -0.52, 6), (sx * 0.9, -0.5, 6), (sx * 0.28, -0.55, 8)], 1.7, "copper")
    P.bank(n, pal, -0.42, 1.62, 9)
    # who answers: her, two wings, three ships to each
    q = pane(n, pal, -1.3, -0.24, 1.3, 1.24)
    ink(n, q & (np.mod(n.X + 0.01, 0.26) < 0.02) & (np.mod(n.Y, 0.18) < 0.03), 8, "blue2")
    links = []
    for sx in (-1, 1):
        links.append(((0, 0.02), (sx * 0.62, 0.42)))
        for k in range(3):
            links.append(((sx * 0.62, 0.42), (sx * (0.26 + k * 0.36), 0.96)))
    for i, (a, b) in enumerate(links):
        n.pipe([(*a, 8.6), (*b, 8.6)], 0.8, "gunmetal" if i == 7 else "corv_gold")
    n.drum(0, 0.04, 6, 8, 11, "corv_gold")
    n.drum(0, 0.04, 3.4, 11, 13, "lamp_amber")
    for i, (a, b) in enumerate(links):
        if i % 4 == 0:
            n.drum(*b, 4.6, 8, 11, "corv_gold2")
            n.drum(*b, 2.6, 11, 12, "teal_glow")
        else:
            c = "lamp_red" if i == 7 else "lamp_green"
            n.box(b[0] - 0.09, b[1] - 0.08, b[0] + 0.09, b[1] + 0.08, 8, 10, "corv_navy")
            n.box(b[0] - 0.05, b[1] - 0.04, b[0] + 0.05, b[1] + 0.04, 10, 12, c)
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.72, 0.18, 0.28, 11, 3 + sx)
        P.gauge(n, pal, sx * 2.2, 0.62, 0.2, 11, 5 - sx)
        for k in range(3):                                       # a talk key for each ship
            x = sx * (1.52 + k * 0.24)
            n.box(x - 0.08, 0.95, x + 0.08, 1.3, 8, 11 if k else 10, ("lamp_amber", "ivory2", "ivory2")[k])
    return finish(n, s)


def mattock():
    s, pal, n = begin("mattock", "opt", "box", 1.3, grate=[(-1.9, -1.9, 1.9, -0.45)])
    P.frame(n, pal, -1.95, 4, 13, 0.1)
    # the lance
    n.barrel(0, -2.2, -1.75, 7, 15, "steel", 4)
    n.barrel(0, -2.24, -2.16, 3, 15, "lamp_red")
    P.duct(n, pal, 0, -1.75, -0.6, 10, 15, "body", 8, 3)
    n.box(-0.05, -1.5, 0.05, -0.85, 24, 27, "lamp_red")
    for sx in (-1, 1):
        # a cheek of plate on two springs, so that the rock can hit it
        a, b = sorted((sx * 1.18, sx * 1.62))
        n.box(a, -1.85, b, -0.62, 0, 19, "opt_yellow2")
        n.box(a, -1.85, b, -0.62, 19, 20, "opt_yellow")
        n.box(a + 0.08, -1.75, b - 0.08, -0.72, 20, 21, "opt_iron")
        for k in range(4):
            n.drum((a + b) / 2, -1.6 + k * 0.25, 2, 20, 22, "steel")
        for y in (-1.5, -0.92):
            pts = [(sx * (0.42 + 0.72 * k / 60), y + math.cos(k * TAU / 12) * 0.12, 13 + math.sin(k * TAU / 12) * 4) for k in range(61)]
            n.pipe(pts, 1.1, "steel" if y < -1 else "red2")
            n.pipe([(sx * 0.36, y, 13), (sx * 1.18, y, 13)], 1.3, "gunmetal")
        n.pipe([(sx * 0.32, -0.7, 8), (sx * 0.8, -0.55, 6), (sx * 1.3, -0.5, 6)], 1.8, "copper")
    P.bank(n, pal, -0.42, 1.62, 9)
    # the rock, the lines it will part along, the spot that is hot enough
    x, y = 0.0, 0.5
    d, a, g = sight(n, pal, x, y, 0.96, 11, (), "dark", 0.12)
    edge = 0.66 + 0.06 * np.sin(3 * a + 0.6) + 0.045 * np.sin(5 * a + 2)
    ink(n, g & (d < edge), 10, "rock2")
    ink(n, g & (d < edge - 0.1) & (np.sin(n.X * 9) + np.sin(n.Y * 11 + 1) > 0.3), 10, "rock3", 2)
    ink(n, g & (np.abs(d - edge) < 0.025), 10, "opt_yellow2", 2)
    for turn, wob, c in ((20, 0.09, "lamp_amber"), (140, -0.08, "ember"), (255, 0.07, "ember")):
        t = math.radians(turn)
        pts = [(x + 0.08 + math.cos(t) * r + math.sin(r * 14) * wob * -math.sin(t), y - 0.05 + math.sin(t) * r + math.sin(r * 14) * wob * math.cos(t), 12) for r in [i * 0.06 for i in range(10)]]
        n.pipe(pts, 0.9, c)
    n.drum(x + 0.08, y - 0.05, 4.4, 10, 13, "lamp_red")
    n.drum(x + 0.08, y - 0.05, 2.4, 13, 14, "lamp_white")
    for sx in (-1, 1):                                           # the lance's heat; how hard each cheek has been hit
        ladder(n, pal, sx * 1.27 - 0.16, -0.18, sx * 1.27 + 0.16, 0.92, 0.75 if sx < 0 else 0.35, "ember" if sx < 0 else "lamp_green")
        P.gauge(n, pal, sx * 1.82, 0.3, 0.3, 11, 4 + sx)
    tray(n, pal, -2.15, 0.96, -1.2, 1.46, 9)
    lamps(n, 1.3, 1.16, ("lamp_green", "lamp_amber", "lamp_red", "gunmetal"), 8, 0.2)
    return finish(n, s)


def bombard():
    s, pal, n = begin("bombard", "war", "box", 0.9, 22, 5, grate=[(-1.9, -1.9, 1.9, -0.45)])
    P.frame(n, pal, -2.0, 4, 13, 0.1)
    # the next one, lying across the ship in four arms
    y = -1.2
    for k in range(4):
        x = -1.05 + k * 0.62
        n.box(x - 0.07, y - 0.5, x + 0.07, y + 0.5, 0, 6, "war_gun2")
        pts = [(x, y + math.cos(t) * 0.42, 15 - math.sin(t) * 13) for t in [i * math.pi / 10 for i in range(11)]]
        n.pipe(pts, 1.9, "war_red")
    n.axle(-1.55, 1.1, y, 9.5, 15, "steel2")
    n.axle(-1.3, -1.22, y, 10.2, 15, "war_red2")
    n.axle(0.5, 0.95, y, 9.9, 15, "ivory2")
    n.axle(0.66, 0.78, y, 10.3, 15, "war_red")
    for k in range(11):                                          # its nose
        n.axle(1.1 + k * 0.05, 1.15 + k * 0.05, y, 9.4 * math.sqrt(1 - (k / 11.0) ** 2), 15, "war_red")
    n.axle(-1.72, -1.55, y, 6, 15, "gunmetal2")
    for dy in (-1, 1):
        n.box(-1.6, y + dy * 0.28 - 0.14, -1.25, y + dy * 0.28 + 0.14, 14, 16, "war_red2")
    n.box(-1.6, y - 0.03, -1.25, y + 0.03, 24, 31, "war_red2")
    for sx in (-1, 1):
        P.ram(n, pal, (sx * 0.35, -0.55, 7), (sx * 0.95, -0.62, 7))
        P.valve(n, pal, sx * 1.55, -0.62, 13, 0.14, "warm")
    P.bank(n, pal, -0.42, 1.62, 9)
    # six hatches on her back
    q = pane(n, pal, -1.12, -0.24, 1.12, 1.26)
    ink(n, q & (np.abs(n.X) < 0.05), 8, "war_gun")
    for sx in (-1, 1):
        for k in range(3):
            x, v = sx * 0.55, 0.04 + k * 0.47
            gone, up = (sx, k) == (-1, 0), (sx, k) == (1, 0)
            n.drum(x, v, 6.8, 8, 10, "war_gun")
            n.drum(x, v, 5.6, 9, 10.5, "dark")
            if not gone:
                n.drum(x, v, 4.4, 9, 13, "ivory2", 3)
                n.drum(x, v, 2.4, 13, 15, "war_red", 1)
            if gone or up:                                       # its lid, thrown back
                n.box(x + sx * 0.255 - 0.025, v - 0.14, x + sx * 0.255 + 0.025, v + 0.14, 8, 15, "war_red")
            n.box(x - sx * 0.32 - 0.05, v - 0.04, x - sx * 0.32 + 0.05, v + 0.04, 8, 10, "gunmetal" if gone else ("lamp_red" if up else "lamp_green"))
    for sx in (-1, 1):
        # two keys, too far apart for one pair of hands
        x = sx * 1.72
        pane(n, pal, x - 0.3, -0.16, x + 0.3, 0.46)
        n.drum(x, 0.15, 6, 8, 11, "steel2")
        kx, ky = (0.025, 0.13) if sx < 0 else (0.13, 0.025)       # one is turned already
        n.box(x - kx, 0.15 - ky, x + kx, 0.15 + ky, 11, 15, "brass")
        n.box(x - 0.2, -0.1, x - 0.1, -0.04, 8, 10, "lamp_red" if sx > 0 else "gunmetal")
        P.gauge(n, pal, sx * 1.52, 0.84, 0.22, 11, 3 + sx)
        P.gauge(n, pal, sx * 2.02, 0.95, 0.22, 11, 5 - sx)
        lamps(n, x - 0.24, 1.34, ("lamp_red", "lamp_amber", "lamp_green", "gunmetal"))
    return finish(n, s, 22)


def nocturne():
    s, pal, n = begin("nocturne", "umb", "bow", 0.9, 22, 5, grate=[(-0.6, -1.9, 0.6, -0.5)])
    P.frame(n, pal, -2.0, 4, 13, 0.1)
    for sx in (-1, 1):
        # an engine, and the lobes behind it that fold cold air into its breath
        x = sx * 1.08
        P.duct(n, pal, x, -2.0, -1.35, 12, 13, "line", 10, 2)
        d, a = np.hypot(n.X - x, n.Y + 0.92), np.arctan2(n.Y + 0.92, n.X - x)
        lobe = 0.36 + 0.09 * np.cos(a * 9)
        n.drum(x, -0.92, 17, 0, 6, "war_gun2")
        ink(n, d < lobe, 6, "gunmetal", 9)
        ink(n, d < lobe - 0.05, 14, "umbra_violet")
        ink(n, d < lobe - 0.11, 13, "umbra_seam", 2)
        ink(n, d < 0.15, 15, "war_gun2", 3)
        n.pipe([(sx * 0.42, -1.65, 9), (sx * 0.62, -1.2, 9), (sx * 0.72, -0.95, 9)], 2.0, "rock_ice")
        P.valve(n, pal, sx * 1.72, -1.2, 13, 0.14)
    P.tank(n, pal, 0, -1.75, -0.65, 9, "trim", 11)
    P.bank(n, pal, -0.42, 1.62, 9)
    # their radar, ring by ring, and a thread between
    q = pane(n, pal, -1.4, -0.24, 1.4, 1.26)
    ink(n, q & ((np.mod(n.X + 0.01, 0.28) < 0.02) & (np.mod(n.Y, 0.1) < 0.05)), 8, "gunmetal2")
    seen = np.zeros(n.X.shape, bool)
    posts = ((-0.85, 0.2, 0.42), (-0.1, 0.95, 0.48), (0.42, 0.02, 0.36), (1.05, 0.72, 0.4))
    for x, y, r in posts:
        d = np.hypot(n.X - x, n.Y - y)
        seen |= d < r
        ink(n, q & (d < r) & ((np.floor(n.X * 32) + np.floor(n.Y * 32)) % 3 == 0), 8, "neon_pink2")
    ink(n, q & seen & ~K.erode(seen, 1), 8, "neon_pink2", 2)
    for x, y, _r in posts:
        n.drum(x, y, 2, 8, 11, "neon_pink")
    way = [(-1.3, 1.05), (-0.85, 0.92), (-0.5, 0.62), (-0.18, 0.36), (0.3, 0.44), (0.56, 0.5), (0.82, 0.24), (1.3, 0.04)]
    for a, b in zip(way, way[1:]):
        n.pipe([(*a, 9), (*b, 9)], 1.0, "umbra_seam")
    n.drum(*way[2], 3, 8, 13, "ivory2")
    for sx in (-1, 1):
        ladder(n, pal, sx * 1.66 - 0.15, -0.16, sx * 1.66 + 0.15, 0.76, 0.25 if sx < 0 else 0.6, "umbra_seam" if sx < 0 else "neon_pink2")
        P.gauge(n, pal, sx * 2.12, 0.4, 0.24, 11, 2 + sx)
        P.gauge(n, pal, sx * 1.78, 1.14, 0.24, 11, 4 + sx)
    return finish(n, s, 22)


def duskwing():
    s, pal, n = inside("duskwing", "umb", (-5.2, -3.9, -2.5, -1.0), [(-1.2, -4.9, 1.2, -0.8)])
    # five tanks, nose to tail and side by side; one pipe, one pump
    P.tank(n, pal, 0, -5.5, -4.0, 14, "line", 15)
    for sx in (-1, 1):
        P.tank(n, pal, sx * 0.62, -3.85, -2.35, 11, "trim" if sx < 0 else "body", 13)
        P.tank(n, pal, sx * 0.98, -2.2, -0.95, 9, "line" if sx < 0 else "trim", 11)
        n.pipe([(sx * 0.62, -2.4, 9), (sx * 0.4, -2.2, 9), (sx * 0.14, -2.0, 9)], 2.0, "copper")
        n.pipe([(sx * 0.98, -0.98, 7), (sx * 0.7, -0.8, 7), (sx * 0.2, -0.85, 9)], 2.0, "copper")
        P.valve(n, pal, sx * 0.44, -1.85, 15, 0.13)
        n.pipe([(sx * 1.05, -5.0, 5), (sx * 1.2, -3.6, 5), (sx * 1.38, -2.4, 5), (sx * 1.42, -0.7, 5)], 1.5, ("gunmetal", "gunmetal2"))
    n.pipe([(0, -4.05, 9), (0, -1.6, 9)], 2.6, "copper")
    P.duct(n, pal, 0, -1.7, -0.8, 9, 11, "warm", None, 2)
    n.box(-0.04, -1.45, 0.04, -1.05, 20, 22, "umbra_seam")
    P.bank(n, pal, -0.6, 1.62, 9)
    # herself, and the fuel in her; the cross is where she balances
    q = pane(n, pal, -1.3, -0.4, 1.3, 1.1)
    plan = shape(n, both([(-0.02, -0.3), (-0.13, 0.0), (-0.15, 0.3), (-1.18, 0.62), (-1.18, 0.7), (-0.16, 0.62), (-0.13, 0.9), (-0.28, 1.0), (-0.05, 0.98)]))
    ink(n, q & plan, 8, "gunmetal2")
    ink(n, q & plan & ~K.erode(plan, 1), 8, "umbra_violet", 2)
    for x0, y0, x1, y1, f in ((-0.07, -0.08, 0.07, 0.2, 0.3), (-0.07, 0.26, 0.07, 0.52, 0.9), (-0.07, 0.58, 0.07, 0.84, 1.0)):
        n.box(x0, y0, x1, y1, 9, 10, "dark")
        n.box(x0, y1 - (y1 - y0) * f, x1, y1, 9, 11, "umbra_seam")
    for sx in (-1, 1):
        for k in range(4):
            x = sx * (0.28 + k * 0.21)
            n.box(x - 0.07, 0.42 + k * 0.05, x + 0.07, 0.56 + k * 0.045, 9, 11, "umbra_seam" if k < 3 - (sx > 0) else "gunmetal")
    n.pipe([(-0.16, 0.55, 12), (0.16, 0.55, 12)], 0.8, "lamp_amber")
    n.pipe([(0, 0.4, 12), (0, 0.7, 12)], 0.8, "lamp_amber")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.1, 1.34, 0.17, 10, 4 + sx)
    lamps(n, -0.7, 1.3, ("umbra_seam",) * 5 + ("lamp_amber", "lamp_amber", "gunmetal"), 8, 0.18)
    return n.m


# ---------------------------------------------------------------- large


def cauldron():
    s, pal, n = begin("cauldron", "opt", "box", 1.7, 24, 9, grate=[(-3.0, -1.8, 3.0, -0.6)])
    P.frame(n, pal, -2.0, 4, 16, 0.1)
    # the pot in its yoke, the lip it pours from
    cy = -1.28
    n.drum(0, cy, 24, 0, 6, "opt_iron2")
    n.drum(0, cy, 20, 6, 21, "opt_iron", 22)
    n.drum(0, cy, 23, 18, 22, "opt_yellow2")
    n.drum(0, cy, 19, 15, 23, "empty")
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    ink(n, d < 0.6, 14, "fire_orange", 3)
    ink(n, d < 0.42 + 0.06 * np.sin(a * 5), 17, "fire_yellow")
    ink(n, d < 0.2 + 0.05 * np.sin(a * 3), 18, "fire_white")
    ink(n, (d < 0.6) & (np.sin(n.X * 13 + 1) + np.sin(n.Y * 15) > 1.45), 17, "fire_red")
    n.box(-0.13, -0.68, 0.13, -0.5, 8, 17, "opt_yellow2")
    n.box(-0.07, -0.74, 0.07, -0.5, 14, 17, "fire_orange")
    for sx in (-1, 1):
        n.axle(*sorted((sx * 0.72, sx * 1.0)), cy, 4, 16, "steel")
        n.box(sx * 0.95 - 0.1, cy - 0.22, sx * 0.95 + 0.1, cy + 0.22, 0, 23, "opt_yellow")
        # a burner blowing in from the side, the air to it
        n.axle(*sorted((sx * 1.08, sx * 1.45)), -1.62, 5, 9, "copper")
        P.duct(n, pal, sx * 1.72, -1.95, -1.25, 9, 11, "body", None, 2)
        n.barrel(sx * 1.72, -1.2, -1.14, 6, 11, "ember")
        # ingots going out on their rollers
        n.box(sx * 2.05 if sx > 0 else -3.05, -1.62, 3.05 if sx > 0 else sx * 2.05, -1.05, 0, 6, "opt_iron2")
        for k in range(7):
            n.barrel(sx * (2.12 + k * 0.15), -1.6, -1.07, 2, 7, "steel2")
        for k in range(3):
            x = sx * (2.22 + k * 0.33)
            n.box(x - 0.12, -1.5, x + 0.12, -1.17, 9, 14, ("fire_deep", "gold", "gold2")[k])
            n.box(x - 0.08, -1.45, x + 0.08, -1.22, 14, 15, ("fire_orange", "gold", "gold")[k])
        P.valve(n, pal, sx * 1.32, -0.78, 14, 0.17)
        n.pipe([(sx * 1.72, -1.1, 8), (sx * 1.8, -0.8, 7), (sx * 2.7, -0.75, 7)], 2.0, "copper")
    feeds(n, pal, 3.2, -0.95, -0.42)
    P.bank(n, pal, -0.52, 1.62, 9)
    # the pot cut through: slag, the metal under it, what has sunk
    x, y = 0.0, 0.52
    d, _a, g = sight(n, pal, x, y, 1.02, 11, (), "dark", 0.12)
    u, v = n.X / 0.62, (n.Y - y + 0.05)
    pot = g & (v > -0.5) & (v < 0.62) & (np.abs(u) < np.sqrt(np.clip(1 - np.clip((v - 0.1) / 0.54, 0, 1) ** 2, 0, 1)))
    ink(n, pot & ~K.erode(pot, 2), 10, "steel", 3)
    core = K.erode(pot, 2)
    for v0, c, up in ((-0.3, "rock3", 2), (-0.12, "fire_deep", 2), (0.08, "fire_orange", 2), (0.28, "fire_yellow", 2), (0.46, "gold", 2)):
        ink(n, core & (v > v0 + 0.02 * np.sin(n.X * 12)), 10, c, up)
    n.pipe([(0.12, y - 0.8, 14), (0.12, y + 0.2, 13)], 1.1, "ivory")
    n.ball(0.12, y - 0.8, 14, 2.6, "red2")
    for k in range(5):
        n.box(-0.84, y - 0.36 + k * 0.17, -0.74, y - 0.33 + k * 0.17, 10, 11, "ivory2")
    for sx in (-1, 1):
        for k in range(2):
            q = sx * (1.36 + k * 0.42)
            ladder(n, pal, q - 0.17, -0.26, q + 0.17, 0.9, ((0.85, 0.6), (0.7, 0.4))[sx > 0][k], ("ember", "lamp_amber")[k])
        P.gauge(n, pal, sx * 2.4, 0.12, 0.33, 11, 3 + sx)
        P.gauge(n, pal, sx * 3.0, 0.5, 0.24, 11, 5 - sx)
    tray(n, pal, -2.75, 0.96, -1.6, 1.47, 9)
    lamps(n, 1.6, 1.18, ("lamp_amber", "lamp_amber", "lamp_red", "gunmetal", "gunmetal"), 8, 0.22)
    return finish(n, s)


def forge():
    s, pal, n = begin("forge", "opt", "box", 1.7, 24, 9, True, grate=[(-3.0, -1.8, 3.0, -0.6)])
    P.frame(n, pal, -2.0, 4, 16, 0.1)
    P.duct(n, pal, 0, -1.95, -0.65, 13, 14, "trim", None, 3)
    n.box(-0.05, -1.6, 0.05, -1.0, 26, 29, "ember")
    for sx in (-1, 1):
        # one long pipe there and back through its fins, red where it goes in
        hot = ("fire_yellow", "fire_orange", "fire_deep", "rusty", "copper", "steel2")
        for k in range(12):
            x = sx * (0.72 + k * 0.2)
            n.box(x - 0.025, -1.86, x + 0.025, -0.78, 0, 11, "opt_iron")
        for k in range(6):
            y = -1.75 + k * 0.175
            n.pipe([(sx * 0.62, y, 11), (sx * 2.98, y, 11)], 2.2, hot[k])
            end = 2.98 if k % 2 == 0 else 0.62
            if k < 5:
                n.pipe([(sx * end, y, 11), (sx * (end + (0.08 if k % 2 == 0 else -0.06)), y + 0.09, 11), (sx * end, y + 0.175, 11)], 2.2, hot[k + 1])
        n.box(sx * 1.8 - 0.06, -1.9, sx * 1.8 + 0.06, -0.74, 11, 16, "opt_yellow2")
        P.valve(n, pal, sx * 0.62, -0.7, 16, 0.15)
    feeds(n, pal, 3.15, -0.95, -0.42)
    P.bank(n, pal, -0.52, 1.62, 9)
    # what comes in through the skin, what goes out by the fins
    x, y = 0.0, 0.52
    d, _a, g = sight(n, pal, x, y, 1.02, 11, (), "dark", 0.12)
    t = clockwise(n, x, y)
    ring = g & (d > 0.6) & (d < 0.84) & (np.mod(t, 15) > 4) & (np.minimum(t, 360 - t) > 12) & (np.abs(t - 180) > 12)
    left = np.where(t > 180, 360 - t, t)                         # up both sides from the foot
    up = 180 - left
    for f0, c in ((0, "ochre2"), (60, "ember"), (105, "fire_orange")):
        ink(n, ring & (t > 180) & (up > f0) & (up < 135), 10, c, 1 + (f0 > 60))
    for f0, c in ((0, "st_teal"), (50, "blue2"), (90, "rock_ice")):
        ink(n, ring & (t < 180) & (up > f0) & (up < 112), 10, c, 1 + (f0 > 60))
    ink(n, ring & (((t > 180) & (up >= 135)) | ((t < 180) & (up >= 112))), 10, "gunmetal2")
    ship = shape(n, both([(-0.06, 0.12), (-0.16, 0.26), (-0.28, 0.36), (-0.28, 0.76), (-0.18, 0.86), (-0.1, 0.92)]))
    ink(n, g & ship, 10, "rusty")
    ink(n, g & K.erode(ship, 3), 10, "opt_iron")
    ink(n, g & K.erode(ship, 6), 10, "lamp_green")
    for sx in (-1, 1):
        for k in range(3):
            q = sx * (1.34 + k * 0.36)
            ladder(n, pal, q - 0.15, -0.26, q + 0.15, 0.84, ((0.9, 0.7, 0.5), (0.3, 0.5, 0.65))[sx > 0][k], ("ember", "lamp_amber", "copper")[k] if sx < 0 else "rock_ice")
        P.gauge(n, pal, sx * 2.6, 0.15, 0.34, 11, 3 + sx)
        P.gauge(n, pal, sx * 3.15, 0.62, 0.23, 11, 5 - sx)
    tray(n, pal, -2.6, 0.96, -1.45, 1.47, 9)
    for k in range(3):
        P.gauge(n, pal, 1.5 + k * 0.45, 1.22, 0.2, 10, 1 + 1.4 * k)
    return finish(n, s)


def dredger():
    s, pal, n = begin("dredger", "tid", "bow", 1.4, 26, 9, True, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-3.1, -1.8, 3.1, -0.6)])
    P.frame(n, pal, -2.0, 4, 15, 0.1)
    # the crane: its foot, the boom folded across, the claw at the end of it
    fx, cy = 1.15, -1.28
    n.drum(fx, cy, 24, 0, 6, "teal2")
    n.gear(fx, cy, 0.68, 6, 10, "steel2", 30, "copper", 0)
    n.drum(fx, cy, 18, 10, 14, "ochre")
    n.box(fx - 0.3, cy - 0.3, fx + 0.36, cy + 0.3, 14, 22, "ochre")
    n.box(fx - 0.02, cy - 0.2, fx + 0.28, cy + 0.2, 22, 23, "gunmetal2")
    for dy in (-0.2, 0.2):
        n.pipe([(fx - 0.2, cy + dy, 20), (-1.05, cy + dy * 0.55, 20)], 2.4, "ochre")
    for k in range(8):
        a, b = fx - 0.3 - k * 0.24, fx - 0.42 - k * 0.24
        side = 1 if k % 2 else -1
        n.pipe([(a, cy + side * 0.17, 20), (b - 0.1, cy - side * 0.15, 20)], 1.3, "ochre2")
    n.drum(-1.05, cy, 6, 14, 23, "copper")
    n.pipe([(fx - 0.1, cy, 24), (-1.05, cy, 24)], 1.0, "steel")
    d = (-1.75, cy)
    n.pipe([(-1.05, cy, 18), (d[0], d[1], 16)], 2.6, "steel2")
    n.drum(*d, 8, 6, 15, "gunmetal")
    n.drum(*d, 5, 15, 18, "red2")
    for k in range(5):
        t = k * TAU / 5 + 0.3
        n.pipe([(d[0] + math.cos(t) * r, d[1] + math.sin(t) * r, z) for r, z in ((0.2, 12), (0.5, 12), (0.58, 6), (0.44, 2))], 2.5, "steel")
        n.drum(d[0] + math.cos(t) * 0.5, d[1] + math.sin(t) * 0.5, 2.8, 10, 16, "copper")
    P.duct(n, pal, 2.55, -1.7, -0.85, 9, 10, "body", None, 2)
    n.gear(1.98, -0.92, 0.18, 6, 11, "copper", 10, "steel", 4)
    n.pipe([(2.5, -0.95, 14), (2.1, -0.92, 14)], 1.6, "steel2")
    P.tank(n, pal, -2.75, -1.6, -0.8, 8, "hot")
    P.valve(n, pal, 0.0, -0.78, 14, 0.16)
    P.valve(n, pal, -0.62, -0.78, 14, 0.16)
    feeds(n, pal, 3.15, -0.95, -0.42)
    P.bank(n, pal, -0.52, 1.62, 9)
    # herself from above: hull, bin, hull; the arc is how far the claw will go
    q = pane(n, pal, -1.75, -0.3, 1.75, 1.3)
    ink(n, q & (np.mod(n.X, 0.25) < 0.025) & (np.mod(n.Y, 0.16) < 0.05), 8, "st_teal2")
    rd = np.hypot(n.X - 0.5, n.Y - 0.56)
    ink(n, q & (rd < 1.4) & (n.X < 0.6) & ((np.floor(n.X * 32) + np.floor(n.Y * 32)) % 3 == 0), 8, "teal2")
    ink(n, q & (np.abs(rd - 1.4) < 0.022) & (n.X < 0.75), 8, "teal_glow", 2)
    for sx in (-1, 1):
        ship = shape(n, [(sx * 0.42, -0.02), (sx * 0.58, -0.2), (sx * 0.74, -0.02), (sx * 0.74, 1.12), (sx * 0.42, 1.12)])
        ink(n, q & ship, 8, "teal", 3)
        ink(n, q & ship & ~K.erode(ship, 1), 11, "copper")
    n.box(-0.36, 0.14, 0.36, 1.04, 8, 10, "gunmetal2")
    rnd = random.Random(8)
    for _k in range(22):
        n.ball(rnd.uniform(-0.28, 0.28), rnd.uniform(0.4, 0.96), 10, rnd.uniform(1.4, 2.6), rnd.choice(("rust", "steel", "steel2", "rusty", "copper")))
    n.drum(0.58, 0.56, 3.4, 11, 14, "ochre")
    n.pipe([(0.58, 0.56, 14), (-0.3, 0.06, 14)], 1.4, "ochre")
    n.drum(-0.3, 0.06, 3, 11, 15, "lamp_amber")
    lx, ly = -1.3, 0.4
    wreck = shape(n, [(lx - 0.16, ly - 0.4), (lx + 0.16, ly - 0.25), (lx + 0.1, ly), (lx + 0.22, ly + 0.2), (lx, ly + 0.42), (lx - 0.2, ly + 0.2)])
    ink(n, q & wreck, 8, "rusty", 2)
    ink(n, q & wreck & ~K.erode(wreck, 1), 10, "lamp_red_dim")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.2, 0.1, 0.34, 11, 3 + sx)
        ladder(n, pal, sx * 2.85 - 0.17, -0.2, sx * 2.85 + 0.17, 0.78, 0.75 if sx < 0 else 0.5, "lamp_amber" if sx < 0 else "teal_glow")
    tray(n, pal, -3.0, 0.92, -1.95, 1.46, 9)
    for sx, x in ((0, 2.05), (1, 2.45)):                           # one stick swings, one closes
        n.drum(x, 1.15, 7, 8, 10, "gunmetal2")
        n.pipe([(x, 1.15, 10), (x + 0.07 - 0.12 * sx, 1.03, 20)], 1.5, "steel")
        n.ball(x + 0.07 - 0.12 * sx, 1.01, 22, 3.6, "red2" if sx else "ochre")
    return finish(n, s, 26)


def seneschal():
    s, pal, n = begin("seneschal", "crv", "bow", 1.3, 22, 7, True, grate=[(-2.7, -1.8, 2.7, -0.55)])
    P.frame(n, pal, -2.0, 4, 14, 0.1)
    # the revolver, half of it in sight, and a drone in every chamber; the trough takes the one at the foot
    cy = -1.62
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    on = n.room & (n.Y < -0.56)
    ink(n, on & (d < 1.04), 0, "corv_navy", 7)
    ink(n, on & (d < 1.04) & (d > 0.96), 7, "corv_gold", 3)
    ink(n, on & (d < 1.13) & (d >= 1.04) & (np.mod(a / TAU * 40, 1) < 0.5), 2, "steel", 6)
    ink(n, on & (d < 0.32), 7, "corv_gold2", 6)
    ink(n, on & (d < 0.2), 13, "corv_gold", 2)
    for k in range(6):
        t = math.radians(-30 + k * 60)
        x, y = math.cos(t) * 0.64, cy + math.sin(t) * 0.64
        if y > -2.05:
            n.drum(x, y, 9.4, 7, 9, "dark")
            n.ball(x, y, 13, (6, 6, 4), "ivory")
            n.box(x - 0.24, y - 0.05, x + 0.24, y + 0.05, 12, 14, "ivory2")
            n.box(x - 0.05, y - 0.24, x + 0.05, y + 0.24, 12, 14, "ivory2")
            n.drum(x, y, 2, 16, 18, "teal_glow" if k != 2 else "lamp_amber")
    for sx in (-1, 1):
        n.gear(sx * 1.32, -1.28, 0.25, 2, 8, "copper", 12, "corv_gold", 5)
        P.duct(n, pal, sx * 1.95, -1.65, -0.95, 9, 11, "body", None, 2)
        n.pipe([(sx * 1.32, -1.28, 11), (sx * 1.7, -1.3, 11)], 2.0, "steel2")
        P.ram(n, pal, (sx * 0.85, -0.68, 7), (sx * 0.32, -0.75, 10))
        P.valve(n, pal, sx * 1.4, -0.72, 13, 0.15)
        P.run(n, pal, [(sx * 2.45, -1.3, 6), (sx * 2.55, -0.9, 6), (sx * 2.6, -0.4, 6)], ("hot", "line"), 0.12, 1.6)
    P.bank(n, pal, -0.42, 1.62, 9)
    # which chamber is next, and the lane out of her
    x, y = 0.0, 0.56
    sight(n, pal, x, y, 0.94, 11, (), "dark", 0.12)
    n.box(-0.13, y - 0.8, 0.13, y - 0.1, 10, 11, "corv_navy")
    for k in range(4):
        n.pipe([(-0.08, y - 0.42 - k * 0.11, 11), (0, y - 0.5 - k * 0.11, 11), (0.08, y - 0.42 - k * 0.11, 11)], 0.8, "teal_glow" if k < 3 else "gunmetal")
    for k in range(6):
        t = math.radians(-90 + k * 60)
        u, v = math.cos(t) * 0.42, y + 0.18 + math.sin(t) * 0.42
        n.drum(u, v, 5.6, 10, 12, "corv_gold" if k == 0 else "corv_gold2")
        n.drum(u, v, 4, 11, 13, ("lamp_amber", "teal_glow", "teal_glow", "gunmetal2", "lamp_red", "teal_glow")[k])
    n.drum(0, y + 0.18, 5, 10, 13, "corv_navy2")
    n.drum(0, y + 0.18, 2.4, 13, 15, "corv_gold")
    for sx in (-1, 1):
        for k in range(2):
            q = sx * (1.26 + k * 0.38)
            ladder(n, pal, q - 0.15, -0.16, q + 0.15, 0.82, ((0.8, 0.6), (0.9, 0.35))[sx > 0][k], ("teal_glow", "lamp_amber")[k])
        P.gauge(n, pal, sx * 2.2, 0.22, 0.3, 11, 3 + sx)
        P.gauge(n, pal, sx * 2.78, 0.6, 0.23, 11, 5 - sx)
    tray(n, pal, -2.35, 0.98, -1.3, 1.48, 9)
    pane(n, pal, 1.25, 0.98, 2.4, 1.48)                           # away, back, lost
    for k in range(6):
        n.box(1.36 + k * 0.17, 1.1, 1.46 + k * 0.17, 1.36, 8, 11, ("lamp_green", "lamp_green", "lamp_green", "ivory2", "ivory2", "lamp_red")[k])
    return finish(n, s, 22)


def paragon():
    s, pal, n = begin("paragon", "crv", "bow", 1.6, 26, 9, grate=[(-3.0, -1.9, 3.0, -0.6)])
    P.frame(n, pal, -2.05, 4, 16, 0.1)
    for sx in (-1, 1):
        # a gun you could walk down, run back against its springs
        x = sx * 1.35
        n.barrel(x, -2.2, -1.3, 11, 16, "steel2")
        n.barrel(x, -2.1, -2.0, 12.5, 16, "corv_gold")
        n.box(x - 0.48, -1.35, x + 0.48, -0.6, 0, 27, "war_gun")
        n.box(x - 0.48, -0.67, x + 0.48, -0.6, 25, 29, "war_red")
        n.box(x - 0.48, -1.35, x + 0.48, -1.28, 25, 29, "war_red")
        n.box(x - 0.24, -1.2, x + 0.24, -0.74, 27, 29, "war_gun2")
        n.drum(x, -0.97, 5.4, 27, 31, "brass")
        n.drum(x, -0.97, 2.4, 31, 32, "lamp_red" if sx > 0 else "lamp_green")
        for q in (-0.6, 0.6):
            n.pipe([(x + q, -2.0, 10), (x + q, -0.8, 10)], 1.8, "steel")
            spring(n, x + q, -1.9, -1.15, 4, 10, "war_red", 6)
            n.box(x + q - 0.12, -1.1, x + q + 0.12, -0.7, 0, 16, "corv_navy")
        P.tank(n, pal, sx * 2.55, -1.6, -0.8, 8, "warm")
        n.pipe([(sx * 2.55, -1.2, 13), (sx * 2.1, -1.0, 13)], 1.8, "copper")
    n.box(-0.34, -1.75, 0.34, -0.62, 0, 14, "corv_navy")          # what lays them both
    n.box(-0.34, -0.68, 0.34, -0.62, 12, 16, "corv_gold")
    n.gear(0, -1.42, 0.22, 14, 17, "brass", 14, "steel", 5)
    n.gear(0.0, -0.98, 0.17, 14, 17, "steel", 11, "copper", 4)
    feeds(n, pal, 3.1, -1.0, -0.42)
    P.bank(n, pal, -0.52, 1.62, 9)
    # two eyes, wide apart; where their lines cross is how far off it is
    q = pane(n, pal, -1.85, -0.3, 1.85, 1.0)
    for k in range(6):
        v = 0.84 - k * 0.19
        ink(n, q & (np.abs(n.Y - v) < 0.012) & (np.mod(n.X, 0.12) < 0.05), 8, "blue2")
        n.box(-1.76, v - 0.02, -1.66 + 0.05 * (k % 2), v + 0.02, 8, 10, "ivory2")
    for sx, c in ((-1, "teal_glow"), (1, "lamp_amber")):
        n.box(sx * 1.4 - 0.12, 0.8, sx * 1.4 + 0.12, 0.94, 8, 12, "corv_gold")
        n.pipe([(sx * 1.4, 0.8, 9.5), (0.2 - sx * 0.16, -0.12, 9.5)], 0.9, c)
    u, v = 0.2, 0.02
    ship = shape(n, [(u + a, v + b) for a, b in ((-0.3, 0.0), (-0.12, -0.1), (0.2, -0.09), (0.32, 0.0), (0.2, 0.09), (-0.12, 0.1))])
    ink(n, q & ship, 10, "war_red", 2)
    for a, b in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        n.pipe([(u + a * 0.4, v + b * 0.1, 10), (u + a * 0.4, v + b * 0.2, 10), (u + a * 0.3, v + b * 0.2, 10)], 0.8, "lamp_white")
    pane(n, pal, -0.55, 1.12, 0.55, 1.5)                          # the range, read off
    for k in range(4):
        n.box(-0.45 + k * 0.23, 1.2, -0.26 + k * 0.23, 1.42, 8, 11, "ivory")
        n.box(-0.39 + k * 0.23, 1.25, -0.33 + k * 0.23 + 0.03 * (k % 2), 1.37, 11, 12, "dark")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.3, 0.1, 0.35, 11, 3 + sx)
        ladder(n, pal, sx * 2.92 - 0.17, -0.18, sx * 2.92 + 0.17, 0.78, 0.8 if sx < 0 else 0.45, "teal_glow" if sx < 0 else "lamp_red_dim")
        P.gauge(n, pal, sx * 1.0, 1.31, 0.18, 10, 2 + sx)
    tray(n, pal, -3.05, 0.94, -1.95, 1.47, 9)
    for k in range(4):                                           # a trigger for each gun, guards on the big two
        x = 2.08 + k * 0.3
        n.box(x - 0.11, 1.0, x + 0.11, 1.42, 8, 10, "dark")
        n.box(x - 0.07, 1.1, x + 0.07, 1.34, 9, 13, "war_red" if k in (0, 3) else "corv_gold")
        if k in (0, 3):
            n.box(x - 0.11, 1.0, x + 0.11, 1.05, 10, 18, "ivory2")
    return finish(n, s, 26)


def cormorant():
    s, pal, n = begin("cormorant", "umb", "prow", 1.4, 22, 7, grate=[(-2.6, -1.8, 2.6, -0.5)])
    P.frame(n, pal, -2.0, 4, 14, 0.1)
    # one pipe across, six pumps on it, six feeds away aft
    n.pipe([(-2.05, -1.72, 11), (2.05, -1.72, 11)], 4.6, "umbra_violet")
    for k in range(6):
        x = (k - 2.5) * 0.76
        n.barrel(x, -1.8, -1.64, 6.4, 11, "gunmetal2")
        n.pipe([(x, -1.7, 11), (x, -1.38, 10)], 2.6, "steel2")
        n.drum(x, -1.12, 9.4, 0, 10, "war_gun2")
        d, a = np.hypot(n.X - x, n.Y + 1.12), np.arctan2(n.Y + 1.12, n.X - x)
        ink(n, d < 0.25, 10, "gunmetal", 2)
        ink(n, (d < 0.23) & (np.mod(a / TAU * 7 + d * 2.4, 1) < 0.45), 12, "steel")
        n.drum(x, -1.12, 2.4, 12, 16, "neon_pink2" if k != 4 else "lamp_amber")
        ink(n, (d < 0.3) & (d > 0.25), 10, "umbra_violet")
        n.pipe([(x, -0.86, 7), (x, -0.44, 6)], 2.4, "copper")
        n.box(x - 0.11, -0.7, x + 0.11, -0.62, 0, 11, "umbra_black2")
    P.bank(n, pal, -0.46, 1.62, 9)
    # six tapes, and the bar that pushes them all
    q = pane(n, pal, -1.5, -0.28, 1.5, 1.2)
    ink(n, q & (np.mod(n.Y + 0.04, 0.16) < 0.02), 8, "gunmetal2")
    for k in range(6):
        x = (k - 2.5) * 0.46
        top = (0.16, 0.13, 0.15, 0.14, 0.36, 0.15)[k]
        n.box(x - 0.13, -0.18, x + 0.13, 1.1, 8, 9, "umbra_black")
        n.box(x - 0.1, top, x + 0.1, 1.08, 8, 11, "umbra_violet")
        n.box(x - 0.1, top, x + 0.1, top + 0.3, 8, 11, "umbra_seam" if k != 4 else "lamp_amber")
        n.box(x - 0.13, -0.18, x + 0.13, -0.08, 8, 10, "neon_pink2")
    n.pipe([(-1.42, 0.14, 13), (1.42, 0.14, 13)], 1.0, "ivory2")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.88, 0.18, 0.3, 11, 3 + sx)
        P.gauge(n, pal, sx * 2.45, 0.55, 0.24, 11, 5 - sx)
        ladder(n, pal, sx * 1.75 - 0.15, 0.66, sx * 1.75 + 0.15, 1.46, 0.6 if sx < 0 else 0.4, "neon_pink2")
    tray(n, pal, -2.9, 1.0, -2.05, 1.48, 9)
    n.box(2.05, 0.96, 2.95, 1.48, 8, 10, "dark")                  # and the six levers, one hand wide
    for k in range(6):
        x = 2.14 + k * 0.14
        back = 0.14 if k == 4 else 0.0
        n.pipe([(x, 1.28, 9), (x, 1.12 + back, 17)], 1.0, "steel")
        n.ball(x, 1.11 + back, 18, 2, "neon_pink2" if k == 4 else "ivory2")
    return finish(n, s, 22)


NOSES = {f.__name__: f for f in (sparrow, talon, tern, drover, limpet, consul, cauldron, seneschal, forge, dredger, mattock, paragon, nocturne,
                                 cormorant, bombard, duskwing)}
SIDES = {}
