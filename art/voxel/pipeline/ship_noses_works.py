"""Galaxy at Large: SHIP NOSES (8): machinery in place of scenery. Each of
these is one machine built into the hull for what the ship does, its pipes
running aft to a bank with the pilot's main instrument let into it. Parts from
bow_works.py and nose_kit.py; see ship_noses.py for how a nose is built.

| Ship | The machine, and the instrument it is run by |
|---|---|
| pilgrim | two drones held in their cradles; a docking sight for each |
| vesper | the cold finger that hides her heat; how far off she is seen, all round |
| barnacle | her two grabbing arms, folded; the wreck she lies over, what is worth having lit |
| petrel | the lens that takes in the sun; a sun compass |
| badger | six beams on one turning frame; the scope that brings them to a point |
| nomad | eight long tanks on a manifold; a chart on rollers, the way she has come |
| wraith | a weight hung on springs that swallows the drill's noise; what can be heard of it |
| lodestar | the coil of the tractor ring; its hoppers, by ore |
| hawkmoth | bombs in their racks either side of the sight's long tube; the bombsight |
| harrow | two braking motors and four legs; the way down, square in square |
| dray | the crane's gantry and its chain drive; a level for the load |
| capstan | the capstan; the pull on her line |
| dragline | the bucket wheel and its belt; the pit, terrace by terrace |
| albatross | air and water, going round; the voyage clock |
| poleaxe | three bare reactors; every launch cell and what stands in it |
| culverin | the breech of the coil gun between its capacitors; the shot, plotted |
| leviathan | two docking collars; the container yard from above |
| bastion | the rings two of her turrets turn on, a hoist between; the ground each one covers |
| derrick | rods in their racks, the turntable that drives them; the asteroid cut through |
| clydesdale | eight mains off one pump; a sight glass for each tank |
| cruiser | the scanner's drum and a rack with a slot for each part she is given; a turning compass |
"""
import math
import random

import numpy as np

import bow_works as P
import kit_station as K
import voxlib as V
from nose_kit import PAL, flush, tray
from ship_cabin import DECK, S
from ship_noses import FORE, Nose, bay

M = V.M
TAU = math.tau


# ---------------------------------------------------------------- shared


def begin(key, brand, shape, by, bars=24, tiles=0, dark=False, floor=None, grate=()):
    s = S[brand]
    n = bay(key, shape, by, bars, tiles, dark)
    n.deck(s, floor or (s["a2"], s["k2"], s["k"]), grate)
    return s, PAL[brand], n


def finish(n, s, bars=24):
    """Nothing through the hull, then the window over it all."""
    n.m.g[~n.full] = 0
    n.m.g[n.full & ~n.room & (n.Y < FORE), DECK + 9:] = 0
    n.glass(s, bars)
    return n.m


def ink(n, q, z, mat, up=1):
    n.m.g[q, DECK + z:DECK + z + up] = M[mat]


def pane(n, pal, x0, y0, x1, y1, z=9):
    """flush(), and the mask of its glass."""
    flush(n, pal, x0, y0, x1, y1, z)
    return (n.X > x0 + 0.05) & (n.X < x1 - 0.05) & (n.Y > y0 + 0.05) & (n.Y < y1 - 0.05)


def ladder(n, pal, x0, y0, x1, y1, fill, mat, z=9):
    """A level: a pane, marks up one side, how full it is."""
    pane(n, pal, x0, y0, x1, y1, z)
    long = y1 - y0 - 0.16
    n.box(x0 + 0.14, y1 - 0.08 - long * fill, x1 - 0.08, y1 - 0.08, z - 1, z + 1, mat)
    k = 0
    while k * 0.12 < long:
        n.box(x0 + 0.06, y1 - 0.1 - k * 0.12, x0 + 0.11, y1 - 0.07 - k * 0.12, z - 1, z, pal["face"])
        k += 1


def lamps(n, x, y, mats, z=8, gap=0.16):
    for k, c in enumerate(mats):
        n.box(x + k * gap, y, x + k * gap + 0.1, y + 0.08, z, z + 2, c)


def sight(n, pal, x, y, r, high, rings, mat, edge=0.12):
    """A round glass ruled with rings. Its distances, angles, glass."""
    d, a = P._dish(n, pal, x, y, r, high, edge)
    g = d < r - edge
    for q in rings:
        ink(n, g & (np.abs(d - q * r) < 0.02), high - 1, mat)
    return d, a, g


def needle(n, x, y, long, turn, z, mat, hub):
    n.pipe([(x, y, z), (x + math.cos(turn) * long, y + math.sin(turn) * long, z)], 1.0, mat)
    n.drum(x, y, 2.4, z - 1, z + 2, hub)


def feeds(n, pal, x, y0, y1, mats=("trim2", "hot")):
    """The pipes that run aft from the machine to the bank, both sides."""
    for sx in (-1, 1):
        P.run(n, pal, [(sx * x, y0, 5), (sx * x, (y0 + y1) / 2, 5), (sx * x, y1, 5)], mats, 0.12, 1.5)


def slab(n, x0, y0, x1, y1, z0, z1, mat):
    """A box whose ends may be given either way round."""
    n.box(min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1), z0, z1, mat)


# ---------------------------------------------------------------- small


def pilgrim():
    s, pal, n = begin("pilgrim", "crv", "bow", 0.8, grate=[(-1.2, -1.7, 1.2, -0.4)])
    P.frame(n, pal, -1.6, 4, 12, 0.1)
    P.duct(n, pal, 0, -1.8, -0.5, 5, 7, "warm", None, 2)
    for sx in (-1, 1):
        x = sx * 0.66
        for y in (-1.25, -0.62):                                # a cradle: two hoops
            n.pipe([(x + math.cos(t * math.pi / 8) * 0.36, y, 12 - math.sin(t * math.pi / 8) * 9) for t in range(9)], 1.7, "corv_gold")
        n.ball(x, -0.95, 14, (7, 17, 6), "ivory")               # and the drone in it
        n.box(x - 0.42, -0.9, x + 0.42, -0.72, 13, 15, "ivory2")
        n.box(x - 0.42, -0.75, x + 0.42, -0.71, 13, 16, "corv_gold")
        n.ball(x, -1.2, 18, (3.4, 6, 3), "corv_navy2")
        n.barrel(x, -0.46, -0.38, 4.5, 14, "teal_glow")
        P.ram(n, pal, (sx * 0.14, -1.45, 14), (x - sx * 0.18, -1.02, 15))
        n.pipe([(sx * 0.14, -0.7, 10), (x - sx * 0.25, -0.62, 11)], 1.5, "red2")
    P.bank(n, pal, -0.32, 1.62, 9)
    for sx, ox, oy in ((-1, 0.0, 0.0), (1, 0.12, -0.1)):
        x, y = sx * 0.72, 0.42
        _d, _a, g = sight(n, pal, x, y, 0.56, 11, (0.34, 0.66), "blue2", 0.1)
        ink(n, g & (np.minimum(np.abs(n.X - x), np.abs(n.Y - y)) < 0.016), 10, "blue2")
        u, v = np.abs(n.X - x - ox), np.abs(n.Y - y - oy)
        near = np.maximum(u, v)
        ink(n, g & (near < 0.24) & (near > 0.19) & (np.minimum(u, v) > 0.08), 10, "lamp_green" if sx < 0 else "lamp_amber", 2)
        ink(n, g & (near < 0.05), 10, "ivory", 2)
        P.gauge(n, pal, sx * 1.42, 1.18, 0.17, 10, 2.0 + sx)
        lamps(n, x - 0.21, 1.16, ("lamp_green",) * 3 if sx < 0 else ("lamp_green", "lamp_amber", "gunmetal"))
    return finish(n, s)


def vesper():
    s, pal = S["umb"], PAL["umb"]
    n = Nose("vesper")
    n.deck(s, ("war_gun2", "umbra_black", "gunmetal2"), [(-0.8, -2.3, 0.8, -0.6)])
    n.close(s, 26)
    n.step(s)
    for y in (-2.6, -1.6, -0.65):
        P.frame(n, pal, y, 4, 13, 0.02)
    # the cold finger: fins all the way down it, frost at the tip
    n.barrel(0, -3.4, -0.6, 5, 13, "gunmetal")
    for k in range(17):
        y = -3.2 + k * 0.15
        n.barrel(0, y, y + 0.055, 10.5 - (16 - k) * 0.2, 13, "ice_white" if k < 4 else ("rock_ice" if k < 8 else ("umbra_violet" if k % 4 == 0 else "gunmetal")))
    n.box(-0.05, -2.3, 0.05, -0.7, 22, 25, "umbra_seam")
    for sx in (-1, 1):
        P.tank(n, pal, sx * 0.62, -1.45, -0.8, 5, "trim")
        n.pipe([(sx * 0.62, -1.1, 9), (sx * 0.35, -1.1, 13)], 1.6, "copper")
        P.valve(n, pal, sx * 0.5, -1.85, 13, 0.13)
        n.pipe([(sx * 0.5, -2.7, 6), (sx * 0.6, -1.9, 6), (sx * 0.86, -1.3, 6), (sx * 0.9, -0.5, 6)], 1.5, "rock_ice")
    P.bank(n, pal, -0.5, 1.62, 9)
    # how far off she is seen, from every side of her
    x, y = 0.0, 0.5
    d, _a, g = sight(n, pal, x, y, 0.84, 11, (0.4, 0.64), "gunmetal")
    b = np.arctan2(n.X, y - n.Y)                                 # 0 dead ahead
    lobe = 0.2 + 0.09 * np.abs(np.sin(b)) + 0.28 * np.exp(-((np.abs(b) - math.pi) / 0.5) ** 2) + 0.05 * np.exp(-((np.abs(b) - 1.2) / 0.22) ** 2)
    ink(n, g & (d < lobe), 10, "umbra_violet")
    ink(n, g & (np.abs(d - lobe) < 0.028), 10, "umbra_seam", 2)
    ink(n, g & (d < 0.055 + 0.08 * (n.Y > y)) & (np.abs(n.X) < 0.09), 10, "ivory", 3)
    n.drum(0.34, 0.12, 2, 10, 12, "lamp_red")
    n.drum(-0.5, 0.36, 2, 10, 12, "lamp_red")
    for sx, f in ((-1, 0.3), (1, 0.55)):                         # heat, and noise
        a0, a1 = sorted((sx * 0.96, sx * 1.24))
        ladder(n, pal, a0, 0.1, a1, 1.1, f, "umbra_seam" if sx < 0 else "neon_pink2")
        P.gauge(n, pal, sx * 1.18, 1.35, 0.15, 10, 1 + sx)
    return n.m


def barnacle():
    s, pal, n = begin("barnacle", "tid", "bow", 1.2, grate=[(-1.9, -1.7, 1.9, -0.45)])
    P.frame(n, pal, -1.72, 4, 13, 0.1)
    # one pump between the arms, that moves both
    P.duct(n, pal, 0, -1.5, -0.55, 11, 12, "line", None, 3)
    n.gear(0, -1.05, 0.22, 24, 26, "red2", 0, "copper", 4)
    for sx in (-1, 1):
        n.drum(sx * 1.75, -0.75, 11, 0, 13, "teal2")            # shoulder, elbow, wrist
        n.drum(sx * 1.75, -0.75, 7, 13, 16, "copper")
        n.pipe([(sx * 1.75, -0.75, 11), (sx * 1.33, -1.47, 11)], 3.8, "ochre")
        n.drum(sx * 1.33, -1.47, 7, 6, 17, "copper")
        n.pipe([(sx * 1.33, -1.47, 13), (sx * 0.72, -1.32, 13)], 3.2, "ochre")
        for t in (-1, 1):                                        # the claw
            n.pipe([(sx * 0.76, -1.32, 13), (sx * 0.62, -1.32 + t * 0.2, 13), (sx * 0.44, -1.32 + t * 0.12, 13)], 2.0, "steel")
        P.ram(n, pal, (sx * 1.3, -0.62, 12), (sx * 1.4, -1.22, 18))
        n.pipe([(sx * 0.35, -0.75, 13), (sx * 0.8, -0.65, 9), (sx * 1.4, -0.7, 8)], 1.6, ("red2", "red2", "dark"))
    P.bank(n, pal, -0.38, 1.62, 9)
    # the wreck: her plating, her decks, where she is broken, what is in her
    q = pane(n, pal, -1.25, -0.15, 1.25, 1.12)
    u, v = n.X / 1.1, (n.Y - 0.48) / 0.5
    w = 0.72 * np.sqrt(np.clip(1 - np.abs(u) ** 3, 0, 1)) - 0.18 * (u > 0.5)
    hull = (np.abs(v) < w) & ~(np.abs(u - 0.18 - 0.1 * np.sin(v * 9)) < 0.07)
    ink(n, q & (np.mod(n.X, 0.25) < 0.03) & (np.mod(n.Y, 0.12) < 0.04), 8, "st_teal2")
    ink(n, q & hull, 8, "st_teal2")
    ink(n, q & hull & ~K.erode(hull, 2), 8, "teal_glow")
    ink(n, q & hull & ((np.abs(v) < 0.045) | (np.abs(np.mod(u + 0.1, 0.36) - 0.18) < 0.014)), 8, "teal2")
    for x, y, c in ((-0.72, 0.32, "gold"), (-0.28, 0.62, "lamp_amber"), (0.62, 0.36, "gold"), (0.5, 0.64, "neon_pink")):
        n.box(x - 0.06, y - 0.05, x + 0.06, y + 0.05, 8, 11, c)
    # a stick and its gauge for either arm
    for sx in (-1, 1):
        n.drum(sx * 1.72, 0.2, 8, 8, 10, "gunmetal2")
        n.pipe([(sx * 1.72, 0.2, 10), (sx * 1.66, 0.1, 19)], 1.5, "steel")
        n.ball(sx * 1.66, 0.08, 21, 3.4, "red2")
        P.gauge(n, pal, sx * 1.75, 0.85, 0.24, 11, 3.4 + sx)
    lamps(n, -0.4, 1.32, ("lamp_green", "lamp_green", "lamp_amber", "lamp_amber", "gunmetal"))
    return finish(n, s)


def petrel():
    s, pal, n = begin("petrel", "hlx", "bow", 0.8, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.2, -1.6, 1.2, -0.4)])
    P.frame(n, pal, -1.55, 4, 12, 0.1)
    # the lens at the tip, its barrel stepping down to the prism over the bank
    for y0, y1, r, c in ((-1.8, -1.4, 15, "helix_white2"), (-1.4, -1.0, 12, "ivory2"), (-1.0, -0.68, 9, "helix_white2")):
        n.barrel(0, y0, y1, r, 13, c)
        n.barrel(0, y1 - 0.08, y1, r + 1.4, 13, "helix_cyan")
    n.box(-0.1, -1.72, 0.1, -0.8, 21, 31, "empty")               # cut open along the top: the light in it
    n.box(-0.1, -1.72, 0.1, -0.8, 12, 22, "opt_yellow")
    n.box(-0.04, -1.72, 0.04, -0.8, 22, 23, "lamp_white")
    n.box(-0.2, -0.66, 0.2, -0.4, 0, 20, "helix_glow")
    n.box(-0.23, -0.69, 0.23, -0.37, 0, 5, "gunmetal2")
    n.box(-0.05, -0.6, 0.05, -0.1, 18, 21, "opt_yellow")
    for sx in (-1, 1):                                           # the rams that spread her wings, cells for what she gathers
        P.ram(n, pal, (sx * 0.72, -1.4, 8), (sx * 1.25, -0.7, 9))
        P.tank(n, pal, sx * 0.72, -1.05, -0.45, 5, "warm")
        n.pipe([(sx * 0.72, -0.8, 9), (sx * 0.2, -0.5, 9)], 1.6, "copper")
    P.bank(n, pal, -0.32, 1.62, 9)
    # the sun compass: a blade, its shadow, the hours round it
    x, y, r = 0.0, 0.58, 0.8
    d, a, g = sight(n, pal, x, y, r, 11, (), "blue2")
    ink(n, g, 10, "helix_white")
    deg = np.degrees(a) % 360
    ink(n, g & (d > 0.52) & (np.mod(deg + 1.5, 15) < 3), 10, "gunmetal2")
    ink(n, g & (d > 0.44) & (np.mod(deg + 2, 45) < 4), 10, "blue2")
    ink(n, g & (np.abs(d - 0.42) < 0.018), 10, "blue2")
    turn = math.radians(62)
    off = np.abs(np.angle(np.exp(1j * (a - turn))))
    ink(n, g & (d < 0.6) & (off * d < 0.07) & (off < 1.5), 10, "blue2")
    n.pipe([(x - 0.02, y - 0.04, 11), (x - 0.1, y - 0.18, 21)], 1.4, "helix_cyan")
    n.ball(x - math.cos(turn) * 0.74, y - math.sin(turn) * 0.74, 14, 3.6, "opt_yellow")
    for sx, f in ((-1, 0.8), (1, 0.45)):                         # what the cells hold, how far the wings are out
        a0, a1 = sorted((sx * 1.05, sx * 1.4))
        ladder(n, pal, a0, 0.0, a1, 0.95, f, "opt_yellow" if sx < 0 else "helix_glow")
        P.gauge(n, pal, sx * 1.25, 1.25, 0.17, 10, 3 + sx)
    return finish(n, s, 18)


def badger():
    s, pal, n = begin("badger", "opt", "bow", 0.8, grate=[(-1.2, -1.6, 1.2, -0.4)])
    P.frame(n, pal, -1.6, 4, 12, 0.1)
    # six tubes in a turning frame, a pinion on its rim
    for k in range(6):
        t = (k + 0.5) * TAU / 6
        x, z = math.cos(t) * 9.5 / 32, 17 + math.sin(t) * 9.5
        n.barrel(x, -1.85, -0.6, 3.6, z, "steel")
        n.barrel(x, -0.6, -0.5, 2.6, z, "lamp_red")
        for y in (-1.72, -1.6):
            n.barrel(x, y, y + 0.05, 4.4, z, "copper")
    for y, r, c in ((-1.42, 15, "opt_yellow2"), (-0.72, 15, "opt_yellow2"), (-1.12, 14, "opt_iron")):
        n.barrel(0, y, y + 0.13, r, 17, c)
        n.barrel(0, y - 0.03, y, r - 1.6, 17, "opt_yellow")
    for k in range(9):                                           # its teeth
        t = math.pi * k / 8
        n.box(math.cos(t) * 0.46 - 0.04, -1.1, math.cos(t) * 0.46 + 0.04, -1.0, 17 + math.sin(t) * 14, 19 + math.sin(t) * 14, "steel")
    for sx in (-1, 1):
        P.duct(n, pal, sx * 0.86, -1.3, -0.65, 6, 8, "trim" if sx > 0 else "line", None, 2)
        n.gear(sx * 0.68, -1.1, 0.16, 15, 18, "copper", 9, "steel2", 4)
        n.pipe([(sx * 0.86, -0.6, 8), (sx * 1.1, -0.45, 6), (sx * 1.1, -0.2, 6)], 1.7, "red2" if sx > 0 else "copper")
    P.bank(n, pal, -0.34, 1.62, 9)
    # where the six meet
    x, y = 0.0, 0.56
    sight(n, pal, x, y, 0.82, 11, (0.3, 0.56), "ochre2")
    for k in range(6):
        t = (k + 0.5) * TAU / 6
        n.pipe([(x + math.cos(t) * 0.6, y + math.sin(t) * 0.6, 10.5), (x + 0.05, y - 0.02, 10.5)], 0.7, "lamp_red_dim")
        n.drum(x + math.cos(t) * 0.6, y + math.sin(t) * 0.6, 2.4, 10, 13, "lamp_red")
    n.drum(x + 0.05, y - 0.02, 5, 10, 12, "lamp_amber")
    n.drum(x + 0.05, y - 0.02, 2.4, 12, 13, "lamp_white")
    for sx, f in ((-1, 0.72), (1, 0.4)):
        a0, a1 = sorted((sx * 1.06, sx * 1.4))
        ladder(n, pal, a0, 0.0, a1, 0.95, f, "ember" if sx < 0 else "lamp_green")
        P.gauge(n, pal, sx * 1.25, 1.25, 0.17, 10, 1.5 - sx)
    return finish(n, s)


# ---------------------------------------------------------------- medium


def nomad():
    s, pal = S["hlx"], PAL["hlx"]
    n = Nose("nomad", lambda y: 4.8 - 2.0 * min(max((1.5 - y) / 2.25, 0.0), 1.0) ** 2.0)
    n.deck(s, ("gunmetal", "gunmetal2", "steel2"))
    # her long tanks, four a side, on one pipe across
    for sx in (-1, 1):
        for k in range(4):
            x = sx * (0.42 + k * 0.62)
            P.tank(n, pal, x, -0.62 + 0.09 * k, 0.12, 8, "body" if k % 2 == 0 else "line", 9)
            n.pipe([(x, 0.08, 9), (x, 0.3, 9)], 2.0, "copper")
            P.valve(n, pal, x + sx * 0.31, 0.24, 15, 0.13)
        n.pipe([(sx * 0.1, 0.3, 9), (sx * 2.9, 0.3, 9)], 3.0, "helix_cyan")
        n.pipe([(sx * 2.9, 0.3, 9), (sx * 3.2, 0.5, 7), (sx * 3.2, 0.7, 7)], 2.4, "copper")
    P.duct(n, pal, 0, 0.1, 0.46, 7, 9, "warm", None, 0)
    P.bank(n, pal, 0.46, 1.66, 9)
    # the chart, wound from one roller to the other
    q = pane(n, pal, -1.55, 0.6, 1.55, 1.52)
    ink(n, q, 8, "blue2")
    ink(n, q & ((np.mod(n.X + 0.02, 0.3) < 0.03) | (np.mod(n.Y, 0.22) < 0.03)), 8, "corv_navy")
    rnd = random.Random(12)
    for _k in range(26):
        n.drum(rnd.uniform(-1.4, 1.4), rnd.uniform(0.7, 1.42), rnd.choice((0.8, 1.0, 1.5)), 8, 9.5, rnd.choice(("lamp_white", "helix_glow", "opt_yellow")))
    way = [(-1.4, 1.3), (-0.95, 0.95), (-0.45, 1.15), (0.1, 0.8), (0.5, 1.0)]
    for a, b in zip(way, way[1:]):
        n.pipe([(*a, 9), (*b, 9)], 0.8, "opt_yellow")
    for p in way:
        n.drum(*p, 2.2, 8, 11, "red2")
    n.pipe([(0.5, 1.0, 9), (1.3, 0.78, 9)], 0.6, ("helix_white", "blue2"))
    for sx in (-1, 1):
        n.barrel(sx * 1.72, 0.58, 1.54, 5.5, 11, "ivory2")
        for y in (0.56, 1.5):
            n.barrel(sx * 1.72, y, y + 0.06, 6.6, 11, "helix_cyan")
        n.gear(sx * 1.72, 1.05, 0.13, 17, 19, "red2", 0, "steel2", 4)
        # a level for each tank, and how far they will take her
        for k in range(4):
            x = sx * (2.12 + k * 0.27)
            ladder(n, pal, x - 0.13, 0.66, x + 0.13, 1.34, ((0.9, 0.75, 0.5, 0.2), (0.9, 0.8, 0.6, 0.35))[sx > 0][k], "helix_glow")
        P.gauge(n, pal, sx * 3.45, 1.05, 0.26, 11, 1.5 + 2 * sx)
    tray(n, pal, 3.82, 0.95, 4.4, 1.52, 9)
    lamps(n, -4.35, 1.3, ("lamp_green", "lamp_green", "lamp_amber", "gunmetal"))
    return finish(n, s, 28)


def wraith():
    s, pal, n = begin("wraith", "umb", "step", 1.2, grate=[(-2.3, -1.65, 2.3, -0.6)])
    P.frame(n, pal, -1.7, 4, 14, 0.1)
    # the weight, and the springs it hangs on
    n.drum(0, -1.12, 17, 3, 18, "gunmetal")
    n.drum(0, -1.12, 18, 8, 11, "umbra_violet")
    n.drum(0, -1.12, 12, 18, 20, "steel2")
    n.drum(0, -1.12, 5, 20, 22, "umbra_seam")
    for sx in (-1, 1):
        for y, ey in ((-1.62, -1.35), (-0.68, -0.9)):
            n.drum(sx * 1.2, y, 4, 0, 18, "umbra_black2")
            n.drum(sx * 1.2, y, 4.6, 15, 18, "umbra_violet")
            pts = []
            for k in range(49):                                  # a spring
                q = k / 48.0
                w = 0.075 * math.sin(k * TAU / 6)
                pts.append((sx * (1.2 - 0.7 * q) + w * 0.4, y + (ey - y) * q + w, 13 + 2.4 * math.cos(k * TAU / 6)))
            n.pipe(pts, 0.8, "steel")
        P.duct(n, pal, sx * 1.95, -1.62, -0.65, 11, 12, "line", 9, 3)     # what is left goes through these
        n.box(sx * 1.95 - 0.04, -1.4, sx * 1.95 + 0.04, -0.85, 22, 24, "umbra_seam")
    P.bank(n, pal, -0.5, 1.62, 9)
    # what can be heard: four pens on one strip
    q = pane(n, pal, -1.8, -0.28, 1.8, 0.98)
    ink(n, q & (np.mod(n.X, 0.2) < 0.02), 8, "gunmetal2")
    for k, (c, loud) in enumerate((("umbra_seam", 0.05), ("neon_cyan", 0.03), ("neon_pink2", 0.1), ("ivory2", 0.025))):
        y0 = -0.08 + k * 0.29
        ink(n, q & (np.abs(np.abs(n.Y - y0) - 0.125) < 0.012) & (np.mod(n.X, 0.12) < 0.06), 8, "umbra_violet")
        rnd = random.Random(40 + k)
        x, old = -1.7, y0
        while x < 1.3:
            e = math.exp(-((x + 0.5 - k * 0.12) / 0.3) ** 2) + 0.8 * math.exp(-((x - 0.7) / 0.18) ** 2) + 0.12
            y = y0 + rnd.uniform(-1, 1) * loud * 1.15 * e
            n.pipe([(x, old, 9), (x + 0.04, y, 9)], 0.6, c)
            x, old = x + 0.04, y
        n.pipe([(1.32, old, 9), (1.68, y0, 13)], 0.9, "steel")
        n.box(1.6, y0 - 0.05, 1.74, y0 + 0.05, 8, 15, "gunmetal2")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.3, 0.12, 0.32, 11, 2.2 + sx)
        P.gauge(n, pal, sx * 2.95, 0.5, 0.24, 11, 4 - sx)
    tray(n, pal, -2.75, 0.82, -1.95, 1.45, 9)
    ladder(n, pal, 2.05, 0.7, 2.35, 1.45, 0.35, "umbra_seam")
    ladder(n, pal, 2.4, 0.7, 2.7, 1.45, 0.6, "neon_pink2")
    lamps(n, -0.4, 1.24, ("umbra_seam", "umbra_seam", "umbra_seam", "gunmetal", "gunmetal"))
    return finish(n, s, 32)


def lodestar():
    s, pal, n = begin("lodestar", "atl", "prow", 2.2, 30, grate=[(-2.6, -1.9, 2.6, 0.1)])
    for y in (-2.1, 0.12):
        P.frame(n, pal, y, 4, 15, 0.15)
    # the coil
    cy, big, z0 = -0.98, 1.02, 13
    gx, gy, gz = n.m._grid()
    x, y = gx - n.x(0), gy - n.y(cy)
    a = np.degrees(np.arctan2(y, x)) % 360
    tube = np.hypot(np.hypot(x, y) - big * 32, gz - DECK - z0)
    part = np.mod(a + 7, 60)
    n.m.fill(tube < 8.5, "copper")
    n.m.fill((tube < 8.5) & (np.mod(a, 7.5) < 2.4), "rusty")
    n.m.fill((tube < 10.5) & (part < 14), "atlas_green")
    n.m.fill((tube < 10.5) & (part < 14) & ((part < 2.5) | (part > 11.5)), "atlas_cream")
    d = np.hypot(n.X, n.Y - cy)
    ink(n, d < 0.72, 0, "atlas_green2", 3)
    for r, c in ((0.66, "tractor_dim"), (0.5, "teal2"), (0.34, "tractor_dim")):
        ink(n, (d < r) & (d > r - 0.07), 3, c)
    n.drum(0, cy, 6, 3, 9, "gunmetal2")
    n.ball(0, cy, 14, 6.5, "tractor")
    n.ball(0.03, cy + 0.03, 17, 3.6, "lamp_white")
    for sx in (-1, 1):                                           # its supply, port and starboard
        P.tank(n, pal, sx * 2.35, -1.25, -0.35, 8, "warm" if sx > 0 else "line")
        for k in range(3):
            n.pipe([(sx * 2.3, -1.05 + k * 0.25, 13), (sx * 1.75, -1.15 + k * 0.17, 17), (sx * 1.32, -1.15 + k * 0.17, 13)], 1.5, ("red2", "ochre", "gunmetal2")[k])
        P.ram(n, pal, (sx * 2.2, -0.05, 8), (sx * 1.2, -0.12, 9))
        P.valve(n, pal, sx * 1.72, -1.65, 14, 0.17)
    P.bank(n, pal, 0.26, 1.66, 9)
    # the pull, amidships; a glass for each hopper
    sight(n, pal, 0, 0.98, 0.56, 11, (0.6,), "teal2", 0.1)
    for k in range(10):
        t = math.radians(150 + k * 24)
        px, py = math.cos(t) * 0.36, 0.98 + math.sin(t) * 0.36
        n.box(px - 0.03, py - 0.03, px + 0.03, py + 0.03, 10, 12, "tractor" if k < 7 else "tractor_dim")
    needle(n, 0, 0.98, 0.28, math.radians(296), 11.5, "ivory", "atlas_cream")
    for sx, ores in ((-1, (("gold", 0.8), ("copper", 0.5), ("steel", 0.9))), (1, (("teal_glow", 0.35), ("neon_pink", 0.2), ("rock_ice", 0.6)))):
        for k, (c, f) in enumerate(ores):
            px = sx * (0.98 + k * 0.42)
            ladder(n, pal, px - 0.18, 0.42, px + 0.18, 1.46, f, c)
        P.gauge(n, pal, sx * 2.35, 0.75, 0.25, 11, 2 - sx)
        P.gauge(n, pal, sx * 2.9, 1.0, 0.25, 11, 4 + sx)
    tray(n, pal, -3.95, 0.95, -3.25, 1.5, 9)
    lamps(n, 3.3, 1.25, ("lamp_green", "lamp_green", "lamp_amber", "lamp_red_dim"))
    return finish(n, s, 30)


def hawkmoth():
    s, pal = S["umb"], PAL["umb"]
    n = Nose("hawkmoth")
    n.deck(s, ("war_gun2", "umbra_black", "gunmetal2"), [(-0.45, -3.6, 0.45, -0.7)])
    n.close(s, 26)
    n.step(s)
    for y in (-3.5, -2.2, -0.9):
        P.frame(n, pal, y, 4, 15, 0.05)
    # the sight's tube, from the window at the tip back to the pilot
    P.duct(n, pal, 0, -4.0, -2.9, 6, 12, "line", None, 2)
    P.duct(n, pal, 0, -2.9, -1.6, 8, 12, "body", 7, 3)
    P.duct(n, pal, 0, -1.6, -0.55, 10, 12, "line", 8, 2)
    n.box(-0.04, -2.7, 0.04, -1.8, 19, 21, "umbra_seam")
    n.gear(0.0, -1.05, 0.17, 22, 24, "neon_pink2", 0, "ivory2", 4)
    for sx in (-1, 1):                                           # three bombs a side, nose to tail on a rail
        n.pipe([(sx * 0.78, -3.3, 6), (sx * 1.45, -0.75, 6)], 2.2, "steel2")
        for k, y in enumerate((-2.85, -2.0, -1.15)):
            x = sx * (0.9 + 0.24 * k)
            n.ball(x, y, 14, (6.5, 12, 6.5), "gunmetal")
            n.ball(x, y - 0.24, 14, (4.6, 6, 4.6), "neon_pink2" if k else "opt_yellow")
            n.barrel(x, y + 0.02, y + 0.08, 7.2, 14, "umbra_violet")
            n.box(x - 0.22, y + 0.28, x + 0.22, y + 0.38, 13, 15, "steel2")
            n.box(x - 0.03, y + 0.26, x + 0.03, y + 0.38, 8, 21, "steel2")
            for q in (-0.27, 0.21):
                n.box(x + q, y - 0.05, x + q + 0.06, y + 0.12, 0, 16, "umbra_black2")
        P.run(n, pal, [(sx * 0.38, -3.2, 5), (sx * 0.42, -1.9, 5), (sx * 0.52, -0.6, 5)], ("warm",))
    P.bank(n, pal, -0.52, 1.62, 9)
    # the ground going by under the cross
    x, y = 0.0, 0.52
    _d, _a, g = sight(n, pal, x, y, 0.95, 11, (), "gunmetal")
    land = np.sin(n.X * 3.1 + 1) + np.sin(n.Y * 4.3 + n.X * 1.7) + 0.6 * np.sin(n.X * 7 - n.Y * 5)
    ink(n, g & (np.mod(land * 1.6, 1) < 0.13), 10, "umbra_violet")
    ink(n, g & (np.abs(n.X - 0.3 - (n.Y - y) * 0.2) < 0.035), 10, "gunmetal")
    for bx, by in ((0.2, 0.2), (0.44, 0.34), (0.22, 0.42), (0.42, 0.12)):
        n.box(bx - 0.05, by - 0.04, bx + 0.05, by + 0.04, 10, 12, "lamp_amber")
    aim = np.hypot(n.X - 0.05, n.Y - 0.42)
    ink(n, g & (np.minimum(np.abs(n.X - 0.05), np.abs(n.Y - 0.42)) < 0.014) & (aim > 0.1), 10, "ivory2")
    ink(n, g & (np.abs(aim - 0.26) < 0.02), 10, "neon_pink2")
    n.pipe([(0.05, 0.42, 10.5), (-0.12, 1.2, 10.5)], 0.6, "neon_cyan")
    for sx in (-1, 1):                                           # a lamp for each bomb and its catch; speed and height
        q = sx * 1.52
        pane(n, pal, q - 0.36, -0.28, q + 0.36, 0.5)
        for k in range(3):
            v = -0.18 + k * 0.23
            n.box(q - 0.26, v, q - 0.14, v + 0.12, 8, 10, "lamp_amber" if k == 0 else "lamp_green")
            n.box(q - 0.04, v + 0.03, q + 0.26, v + 0.09, 8, 9, "gunmetal")
            u = q + 0.06 + 0.12 * (k == 0)
            n.box(u, v, u + 0.07, v + 0.12, 8, 11, "ivory2")
        P.gauge(n, pal, q - 0.18, 0.86, 0.22, 11, 2 + sx)
        P.gauge(n, pal, q + 0.28, 1.05, 0.22, 11, 4 - sx)
    lamps(n, 1.3, 1.36, ("lamp_red", "lamp_amber", "gunmetal"))
    return n.m


# ---------------------------------------------------------------- large


def harrow():
    s, pal, n = begin("harrow", "war", "prow", 1.6, 24, 9, True, grate=[(-0.7, -1.8, 0.7, -0.7), (1.9, -1.8, 3.3, -0.7), (-3.3, -1.8, -1.9, -0.7)])
    for y in (-1.9, -0.68):
        P.frame(n, pal, y, 4, 16, 0.1)
    for sx in (-1, 1):
        # a braking motor: the bell forward, the chamber, its turbine
        x = sx * 1.25
        n.barrel(x, -2.15, -1.55, 7, 14, "steel2", 14)
        n.barrel(x, -2.17, -2.1, 11, 14, "ember")
        for k in range(4):
            n.barrel(x, -2.05 + k * 0.14, -2.01 + k * 0.14, 14 - k * 1.6, 14, "war_red2")
        P.duct(n, pal, x, -1.5, -0.72, 11, 14, "body", 9, 3)
        n.box(x - 0.05, -1.35, x + 0.05, -0.9, 24, 27, "ember")
        # two legs, folded, their rams
        for y in (-1.55, -1.0):
            slab(n, sx * 2.0, y - 0.09, sx * 3.1, y + 0.09, 6, 11, "gunmetal")
            n.drum(sx * 2.05, y, 5, 0, 13, "war_gun2")
            n.drum(sx * 3.05, y, 6.5, 5, 9, "hazard")
            P.ram(n, pal, (sx * 2.2, y + 0.24, 10), (sx * 2.85, y + 0.04, 14))
        n.pipe([(sx * 0.3, -1.2, 12), (sx * 0.9, -1.2, 14)], 2.2, "brass")
        P.valve(n, pal, sx * 0.62, -0.92, 17, 0.17, "warm")
    P.tank(n, pal, 0, -1.75, -0.75, 10, "trim2", 11)
    feeds(n, pal, 3.3, -0.85, -0.45)
    P.bank(n, pal, -0.56, 1.62, 9)
    # the way down: each square nearer the ground, the pad at the end of them
    x, y = 0.0, 0.5
    _d, _a, g = sight(n, pal, x, y, 1.0, 11, (), "war_gun")
    for k, r in enumerate((0.6, 0.44, 0.31, 0.21)):
        q = np.maximum(np.abs(n.X - 0.05 * k), np.abs(n.Y - y + 0.035 * k))
        ink(n, g & (np.abs(q - r) < 0.02), 10, ("lamp_red_dim", "war_red", "ember", "lamp_amber")[k], 1 + k)
    for cx in (-1, 1):
        for q in (-1, 1):
            n.pipe([(cx * 0.6, y + q * 0.6, 10), (0.15 + cx * 0.21, y - 0.105 + q * 0.21, 13)], 0.6, "gunmetal")
    ink(n, g & (np.hypot(n.X - 0.15, n.Y - y + 0.105) < 0.1), 10, "lamp_green", 4)
    ink(n, g & (np.minimum(np.abs(n.X), np.abs(n.Y - y)) < 0.014) & (np.hypot(n.X, n.Y - y) > 0.64), 10, "ivory2")
    # height, speed; the green light for whoever is going out of the back
    P.gauge(n, pal, -1.62, 0.3, 0.46, 11, 4.4)
    n.pipe([(-1.62, 0.3, 11), (-1.42, 0.42, 11)], 0.8, "dark")
    ladder(n, pal, 1.2, -0.25, 1.55, 0.95, 0.42, "ember")
    ladder(n, pal, 1.65, -0.25, 2.0, 0.95, 0.7, "lamp_amber")
    for sx in (-1, 1):
        q = sx * 2.75
        pane(n, pal, q - 0.5, -0.2, q + 0.5, 0.62)
        for k in range(8):
            u, v = q - 0.38 + (k % 4) * 0.21, -0.05 + (k // 4) * 0.3
            n.box(u, v, u + 0.12, v + 0.15, 8, 11, "lamp_green" if k < 6 or sx < 0 else "lamp_red")
    tray(n, pal, -3.2, 0.88, -2.3, 1.45, 9)
    for k in range(3):
        P.gauge(n, pal, 2.4 + k * 0.4, 1.15, 0.18, 10, 1 + k * 1.5)
    return finish(n, s)


def dray():
    s, pal, n = begin("dray", "atl", "box", 1.7, 24, 9, floor=("gunmetal", "dark", "gunmetal2"))
    # two rails across, the bridge that rolls on them, the hoist on the bridge
    for y in (-1.8, -0.75):
        n.box(-3.3, y - 0.1, 3.3, y + 0.1, 0, 9, "atlas_green2")
        n.box(-3.3, y - 0.05, 3.3, y + 0.05, 9, 12, "steel")
        for k in range(-7, 8):
            n.box(k * 0.44 - 0.03, y + 0.09, k * 0.44 + 0.03, y + 0.12, 3, 6, "atlas_cream2")
    bx = -0.55
    for q in (-0.36, 0.36):
        n.box(bx + q - 0.09, -1.95, bx + q + 0.09, -0.6, 14, 20, "ochre")
        n.box(bx + q - 0.09, -1.95, bx + q + 0.09, -0.6, 20, 21, "ochre2")
        for y in (-1.8, -0.75):
            n.axle(bx + q - 0.12, bx + q + 0.12, y, 4, 15, "gunmetal2")
    n.box(bx - 0.3, -1.52, bx + 0.3, -1.0, 21, 26, "atlas_green")
    n.axle(bx - 0.24, bx + 0.24, -1.26, 7, 27, "steel2")
    for k in range(5):
        n.axle(bx - 0.2 + k * 0.09, bx - 0.16 + k * 0.09, -1.26, 7.8, 27, "gunmetal2")
    n.box(bx - 0.06, -0.98, bx + 0.06, -0.9, 21, 25, "lamp_amber")
    for sx in (-1, 1):                                           # what rolls it: motor, sprockets, chain
        P.duct(n, pal, sx * 2.72, -1.6, -0.95, 8, 9, "warm" if sx < 0 else "body", None, 2)
        n.gear(sx * 2.05, -1.28, 0.28, 4, 9, "steel", 12, "atlas_cream", 4)
        n.pipe([(sx * 2.05, -1.28, 9), (sx * 2.6, -1.28, 9)], 1.8, "steel2")
        for y in (-1.46, -1.1):
            n.pipe([(sx * 1.9, y, 6), (bx + sx * 0.42, y, 6)], 1.4, ("gunmetal2", "brass"))
    feeds(n, pal, 3.5, -1.0, -0.42)
    P.bank(n, pal, -0.55, 1.62, 9)
    # the load, from above: is it level?
    x, y = 0.0, 0.5
    d, _a, g = sight(n, pal, x, y, 0.96, 11, (), "dark", 0.14)
    ink(n, g, 10, "atlas_green2")
    for r, c in ((0.2, "ivory"), (0.44, "atlas_cream2"), (0.68, "atlas_cream2")):
        ink(n, g & (np.abs(d - r) < 0.018), 10, c)
    ink(n, g & (np.minimum(np.abs(n.X), np.abs(n.Y - y)) < 0.014) & (d > 0.2), 10, "atlas_cream2")
    n.ball(0.12, y - 0.09, 11, (6, 6, 2.6), "lamp_green")
    n.ball(0.08, y - 0.13, 12.4, (2, 2, 1.6), "lamp_white")
    for sx in (-1, 1):                                           # and what each corner of the bed carries
        for k in range(2):
            q = sx * (1.4 + k * 0.42)
            ladder(n, pal, q - 0.18, -0.3, q + 0.18, 0.98, ((0.62, 0.55), (0.7, 0.48))[sx > 0][k], ("lamp_amber", "lamp_green")[k])
        P.gauge(n, pal, sx * 2.5, 0.2, 0.34, 11, 3.2 + sx)
        P.gauge(n, pal, sx * 3.2, 0.5, 0.26, 11, 1.2 - sx)
    tray(n, pal, -3.0, 0.88, -1.95, 1.45, 9)
    for k in range(3):                                           # travel, trolley, hoist
        x = 2.15 + k * 0.38
        n.box(x - 0.1, 0.92, x + 0.1, 1.44, 8, 10, "dark")
        n.pipe([(x, 1.18, 9), (x, 1.05 + k * 0.13, 16)], 1.2, "steel")
        n.ball(x, 1.05 + k * 0.13, 17, 2.6, ("red2", "ochre", "atlas_cream")[k])
    return finish(n, s)


def capstan():
    s, pal, n = begin("capstan", "tid", "bow", 1.3, 22, 7, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-2.6, -1.8, 2.6, -0.35)])
    P.frame(n, pal, -2.0, 4, 14, 0.1)
    # the drum on its toothed ring, turns of line on it, its head
    cy = -1.12
    n.drum(0, cy, 30, 0, 4, "teal2")
    n.gear(0, cy, 0.95, 4, 8, "steel2", 36, "copper", 0)
    n.drum(0, cy, 25, 4, 9, "gunmetal2")
    n.drum(0, cy, 17, 8, 24, "copper")
    n.coil(0, cy, 20, 9, 4, ("fabric_oat", "fabric_oat2"))
    n.drum(0, cy, 21, 24, 28, "copper")
    n.drum(0, cy, 16, 28, 30, "teal2")
    n.drum(0, cy, 6, 30, 33, "copper")
    for k in range(8):
        t = (k + 0.5) * TAU / 8
        n.drum(math.cos(t) * 0.57, cy + math.sin(t) * 0.57, 2, 27, 29, "dark")
    # the line away over the bow, and back down to the locker
    n.box(-0.86, -2.1, -0.34, -1.95, 0, 14, "gunmetal2")
    for x in (-0.8, -0.44):
        n.drum(x, -1.98, 3, 13, 20, "copper")
    rope = ("fabric_oat", "fabric_oat2")
    n.pipe([(-0.6, cy - 0.1, 14), (-0.62, -1.9, 16), (-0.62, -2.2, 16)], 2.2, rope)
    n.pipe([(0.62, cy + 0.1, 11), (1.3, -0.62, 8), (1.6, -0.55, 4)], 2.2, rope)
    n.coil(1.95, -0.72, 8, 0, 3, rope)
    for sx in (-1, 1):
        P.duct(n, pal, sx * 1.72, -1.75, -1.05, 9, 10, "line", None, 2)
        n.gear(sx * 1.16, -1.32, 0.21, 4, 10, "steel", 10, "copper", 4)
        n.pipe([(sx * 1.25, -1.32, 12), (sx * 1.6, -1.32, 12)], 2, "steel2")
        P.valve(n, pal, sx * 2.25, -1.1, 14, 0.17)
    n.pipe([(-0.9, -0.6, 10), (-0.72, -0.86, 7)], 2.0, "red2")     # the pawl that holds it
    n.drum(-0.92, -0.58, 4, 0, 12, "red2")
    P.tank(n, pal, -1.75, -0.95, -0.4, 6, "hot")
    P.bank(n, pal, -0.32, 1.62, 9)
    # the pull on the line
    y, r = 1.3, 1.36
    d = np.hypot(n.X, n.Y - y)
    a = np.degrees(np.arctan2(n.X, y - n.Y))
    half = (d < r) & (n.Y < y + 0.16)
    n.m.g[half, DECK:DECK + 11] = M["teal2"]
    ink(n, half, 11, "copper")
    g = K.erode(half, 3)
    n.m.g[g, DECK + 10:DECK + 12] = 0
    ink(n, g, 9, "ivory")
    arc = g & (np.abs(a) < 82)
    band = arc & (d > 0.96) & (d < 1.14)
    ink(n, band, 9, "lamp_green")
    ink(n, band & (a > 15), 9, "ochre")
    ink(n, band & (a > 50), 9, "red2")
    ink(n, arc & (d > 0.86) & (d < 1.2) & (np.mod(a + 1.2, 16.4) < 2.4), 9, "dark")
    ink(n, arc & (d > 0.92) & (d < 0.97), 9, "dark")
    needle(n, 0, y, 0.98, math.radians(-62), 11, "red2", "copper")
    n.drum(0, y, 5, 9, 13, "copper")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 1.75, 0.2, 0.32, 11, 3 + sx)
        lamps(n, sx * 2.55 - 0.26, 0.12, ("lamp_green", "lamp_green", "lamp_amber" if sx > 0 else "lamp_green"), 8, 0.2)
    tray(n, pal, -2.75, 0.72, -1.7, 1.42, 9)
    pane(n, pal, 1.7, 0.8, 2.75, 1.3)                             # line out
    for k in range(5):
        n.box(1.79 + k * 0.185, 0.89, 1.93 + k * 0.185, 1.21, 8, 10, "ivory" if k < 4 else "lamp_red")
        n.box(1.84 + k * 0.185, 0.96, 1.88 + k * 0.185, 1.14, 10, 11, "dark")
    return finish(n, s, 22)


def dragline():
    s, pal, n = begin("dragline", "opt", "box", 1.7, 24, 9, grate=[(-3.0, -1.8, 3.0, -0.65)])
    P.frame(n, pal, -1.95, 4, 16, 0.1)
    # the wheel, its buckets round it
    wx, wy = -1.75, -1.25
    n.drum(wx, wy, 6, 0, 16, "opt_iron2")
    n.gear(wx, wy, 0.62, 9, 15, "opt_yellow", 0, "steel", 6)
    n.drum(wx, wy, 9, 9, 17, "opt_yellow2")
    n.drum(wx, wy, 4, 17, 20, "steel")
    for k in range(10):
        t = k * TAU / 10 + 0.2
        px, py = wx + math.cos(t) * 0.7, wy + math.sin(t) * 0.7
        n.drum(px, py, 5.4, 6, 16, "opt_iron2")
        n.drum(px, py, 3.8, 12, 16, "dark")
        n.drum(px, py, 3.6, 11, 14.5, ("rock2", "gold", "rock3")[k % 3])
        n.pipe([(px + math.cos(t + q) * 0.15, py + math.sin(t + q) * 0.15, 16) for q in (0.5, -0.5)], 1.0, "steel")
    # the belt away to the hopper
    n.box(-1.0, -1.5, 2.1, -1.0, 0, 9, "opt_iron2")
    n.box(-1.0, -1.45, 2.1, -1.05, 9, 11, "dark")
    for y in (-1.53, -1.0):
        n.box(-1.0, y, 2.1, y + 0.05, 7, 13, "opt_yellow")
    for k in range(13):
        n.box(-0.95 + k * 0.24, -1.45, -0.91 + k * 0.24, -1.05, 11, 11.8, "gunmetal")
    rnd = random.Random(9)
    ore = ("rock2", "rock3", "rock2", "gold", "copper")
    for k in range(22):
        n.ball(-0.85 + k * 0.13, -1.25 + rnd.uniform(-0.12, 0.12), 12, rnd.uniform(1.8, 3.2), rnd.choice(ore))
    n.box(2.1, -1.68, 2.95, -0.82, 0, 17, "opt_yellow2")
    n.box(2.18, -1.6, 2.87, -0.9, 12, 17, "empty")
    n.box(2.18, -1.6, 2.87, -0.9, 9, 12, "dark")
    for _k in range(14):
        n.ball(rnd.uniform(2.3, 2.75), rnd.uniform(-1.5, -1.0), 12, rnd.uniform(2.5, 4), rnd.choice(ore))
    P.duct(n, pal, 0.55, -0.98, -0.62, 6, 7, "trim", None, 0)
    n.gear(0.1, -0.8, 0.17, 5, 10, "copper", 9, "steel2", 4)
    P.tank(n, pal, 1.5, -0.95, -0.58, 5, "hot")
    P.ram(n, pal, (-0.62, -0.72, 8), (-1.2, -0.85, 12))
    P.valve(n, pal, -0.4, -1.75, 13, 0.16)
    P.bank(n, pal, -0.52, 1.62, 9)
    # the pit, terrace under terrace, and where the wheel stands in it
    q = pane(n, pal, -1.7, -0.3, 1.7, 1.3)
    a = np.arctan2(n.Y - 0.5, n.X)
    d = np.hypot(n.X / 1.5, (n.Y - 0.5) / 0.68) * (1 + 0.07 * np.sin(3 * a + 1) + 0.04 * np.sin(5 * a))
    for k, (r, c) in enumerate(((9.0, "rock3"), (0.98, "ochre2"), (0.8, "rusty"), (0.62, "rock2"), (0.45, "rock1"), (0.28, "gold"))):
        z = 13 - k
        n.m.g[q & (d < r), DECK + z:DECK + 15] = 0
        n.m.g[q & (d < r), DECK + 7:DECK + z] = M[c]
        if k:
            ink(n, q & (d < r) & (d > r - 0.03), z - 1, "opt_yellow")
    n.pipe([(1.45, -0.1, 14), (1.05, 0.12, 13), (0.8, 0.62, 12), (0.2, 0.86, 11), (-0.35, 0.72, 10)], 0.8, "ivory")
    n.gear(-0.45, 0.62, 0.12, 10, 14, "lamp_red", 8, "lamp_white", 4)
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.2, 0.1, 0.34, 11, 3 - sx)
        ladder(n, pal, sx * 2.9 - 0.18, -0.25, sx * 2.9 + 0.18, 0.75, 0.75 if sx > 0 else 0.4, "lamp_amber" if sx > 0 else "lamp_green")
    tray(n, pal, -3.0, 0.92, -1.95, 1.45, 9)
    lamps(n, 2.0, 1.1, ("lamp_green", "lamp_green", "lamp_amber", "lamp_amber", "lamp_red_dim"), 8, 0.2)
    return finish(n, s)


def albatross():
    s, pal, n = begin("albatross", "hlx", "bow", 1.5, 26, 9, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-3.0, -1.7, 3.0, -0.65)])
    P.frame(n, pal, -1.95, 4, 16, 0.1)
    # the fan that keeps the air moving, in its ring
    cy = -1.2
    d, a = np.hypot(n.X, n.Y - cy), np.arctan2(n.Y - cy, n.X)
    ink(n, d < 0.8, 0, "helix_white2", 14)
    n.m.g[d < 0.66, DECK + 3:DECK + 14] = 0
    ink(n, d < 0.66, 2, "dark")
    ink(n, (d < 0.8) & (d > 0.7), 14, "helix_cyan")
    blade = np.mod(a / TAU * 7 + d * 0.7, 1)
    ink(n, (d < 0.64) & (blade < 0.5), 7, "steel", 3)
    ink(n, (d < 0.64) & (blade < 0.1), 10, "helix_white")
    n.drum(0, cy, 6, 3, 14, "helix_white2")
    n.drum(0, cy, 3, 14, 16, "helix_cyan")
    for sx in (-1, 1):
        n.pipe([(sx * 0.75, cy, 9), (sx * 1.1, cy, 9)], 5, "helix_white2")
        # three columns a side: air through water, up and round again
        for k in range(3):
            x, y = sx * (1.42 + k * 0.56), -1.42 + 0.07 * k
            n.drum(x, y, 8, 0, 4, "helix_white2")
            n.drum(x, y, 6.6, 4, 22, ("helix_glow", "blue2", "teal_glow")[k])
            for z in (8, 12, 16):
                n.drum(x, y, 7.1, z, z + 1, "helix_white")
            n.drum(x, y, 8, 22, 25, "helix_white2")
            n.drum(x, y, 4, 25, 26, "helix_cyan")
            n.pipe([(x, y, 25), (x, y + 0.3, 22), (x, y + 0.42, 9)], 1.8, "copper")
        n.pipe([(sx * 1.1, -0.9, 9), (sx * 2.9, -0.86, 9)], 2.8, "steel")
        P.valve(n, pal, sx * 1.14, -0.78, 15, 0.15)
        P.valve(n, pal, sx * 2.0, -0.75, 15, 0.15)
        P.run(n, pal, [(sx * 2.95, -0.95, 7), (sx * 3.15, -0.7, 6), (sx * 3.2, -0.4, 6)], ("line", "warm"), 0.13, 1.6)
    P.bank(n, pal, -0.55, 1.62, 9)
    # the voyage: years round the rim, months inside them, the ship's own day in the middle
    x, y = 0.0, 0.5
    d, a, g = sight(n, pal, x, y, 1.02, 11, (), "blue2")
    t = np.mod(np.degrees(np.arctan2(n.X, y - n.Y)), 360)         # clockwise from the top
    ring = g & (d > 0.72) & (np.mod(t, 36) > 4)
    ink(n, ring, 10, "gunmetal2")
    ink(n, ring & (t < 226), 10, "helix_glow")
    ring = g & (d > 0.52) & (d < 0.66) & (np.mod(t, 30) > 5)
    ink(n, ring, 10, "gunmetal2")
    ink(n, ring & (t < 150), 10, "opt_yellow")
    ink(n, d < 0.44, 10, "blue2")
    ink(n, (d < 0.44) & (n.Y < y), 10, "helix_white")
    ink(n, (d < 0.44) & (d > 0.36) & (np.mod(t + 2.5, 30) < 5), 10, "gunmetal")
    needle(n, x, y, 0.36, math.radians(-38), 11.5, "red2", "helix_cyan")
    # what is left: air, water, food
    for sx in (-1, 1):
        for k in range(3):
            q = sx * (1.36 + k * 0.4)
            ladder(n, pal, q - 0.17, -0.25, q + 0.17, 0.95, ((0.85, 0.7, 0.6), (0.9, 0.45, 0.75))[sx > 0][k], ("helix_glow", "blue2", "opt_yellow")[k])
        P.gauge(n, pal, sx * 2.8, 0.2, 0.3, 11, 2 + 2 * sx)
    tray(n, pal, -2.35, 1.08, -1.25, 1.52, 9)
    for k in range(4):
        P.gauge(n, pal, 1.4 + k * 0.38, 1.28, 0.17, 10, 1 + k * 1.3)
    return finish(n, s, 26)


def poleaxe():
    s, pal, n = begin("poleaxe", "war", "bow", 1.6, 24, 9, grate=[(-3.0, -1.8, 3.0, -0.65)])
    for y in (-1.95, -0.66):
        P.frame(n, pal, y, 4, 15, 0.1)
    # three reactors with nothing over them, geared to one another
    for k, x in enumerate((-1.85, 0.0, 1.85)):
        y = -1.28
        n.drum(x, y, 21, 0, 6, "war_gun2")
        d, a = np.hypot(n.X - x, n.Y - y), np.arctan2(n.Y - y, n.X - x)
        ink(n, (d < 0.66) & (d > 0.55), 6, "war_red2", 3)
        fins = (d < 0.55) & (d > 0.24) & (np.mod(a / TAU * 9 + d * 0.9 + k * 0.3, 1) < 0.42)
        ink(n, d < 0.55, 6, "fire_deep")
        ink(n, fins, 6, "gunmetal", 8)
        ink(n, fins & (d > 0.46), 14, "steel")
        n.drum(x, y, 7.5, 6, 17, "fire_orange")
        n.drum(x, y, 5, 17, 20, "fire_yellow")
        n.drum(x, y, 2.6, 20, 22, "lamp_white")
        for t in range(3):                                       # the cage
            q = t * TAU / 3 + 0.5
            n.pipe([(x + math.cos(q) * r, y + math.sin(q) * r, z) for r, z in ((0.62, 8), (0.5, 20), (0.2, 23))], 1.5, "war_red")
    for sx in (-1, 1):
        n.pipe([(sx * 0.66, -1.5, 9), (sx * 1.2, -1.5, 9)], 3, "steel2")
        n.pipe([(sx * 0.66, -1.1, 8), (sx * 1.2, -1.1, 8)], 2.2, "brass")
        slab(n, sx * 0.86, -1.62, sx * 1.0, -0.98, 4, 13, "war_red2")
        P.tank(n, pal, sx * 2.92, -1.5, -0.8, 7, "line")
        n.pipe([(sx * 2.92, -1.15, 12), (sx * 2.5, -1.2, 9)], 1.8, "brass")
        P.valve(n, pal, sx * 0.92, -0.78, 14, 0.15, "warm")
    P.bank(n, pal, -0.55, 1.62, 9)
    # every cell of the hammerhead: what stands in it, whether it is live
    for sx in (-1, 1):
        q = sx * 1.85
        pane(n, pal, q - 0.92, -0.32, q + 0.92, 0.92)
        for r in range(3):
            for c in range(5):
                x, y = q - 0.68 + c * 0.34, -0.1 + r * 0.38
                gone = (r, c) in (((0, 4), (1, 4)) if sx < 0 else ((0, 0),))
                n.box(x - 0.13, y - 0.14, x + 0.13, y + 0.14, 8, 10, "war_gun")
                n.box(x - 0.1, y - 0.11, x + 0.1, y + 0.11, 9, 10, "dark")
                if not gone:
                    n.drum(x, y - 0.02, 2.6, 9, 13, "ivory2" if r else "war_red")
                    n.drum(x, y - 0.02, 1.4, 13, 15, "war_red" if r else "ivory2")
                n.box(x - 0.09, y + 0.14, x + 0.09, y + 0.17, 9, 11, "gunmetal" if gone else ("lamp_red" if r == 0 else "lamp_amber"))
    # the salvo, spread
    sight(n, pal, 0, 0.42, 0.72, 11, (0.45, 0.72), "war_red2")
    for k in range(5):
        t = math.radians(-90 + (k - 2) * 13)
        n.pipe([(0, 0.95, 10.5), (math.cos(t) * 0.95, 0.95 + math.sin(t) * 0.95, 10.5)], 0.6, "ember")
        far = 0.8 + 0.05 * (k % 2)
        n.drum(math.cos(t) * far, 0.95 + math.sin(t) * far, 1.6, 10, 12, "lamp_white")
    n.box(-0.12, -0.04, 0.12, 0.04, 10, 12, "lamp_red")
    tray(n, pal, -2.6, 1.08, -1.2, 1.52, 9)
    lamps(n, -0.62, 1.32, ("lamp_red", "lamp_red", "lamp_amber", "lamp_amber", "lamp_green", "lamp_green", "lamp_green"), 8, 0.18)
    for k in range(3):                                           # one gauge a reactor
        P.gauge(n, pal, 1.35 + k * 0.46, 1.28, 0.2, 10, 1 + k)
    return finish(n, s)


def culverin():
    s, pal, n = begin("culverin", "war", "step", 1.2, 24, 9, grate=[(-1.2, -2.0, 1.2, -0.6)])
    P.frame(n, pal, -2.0, 4, 16, 0.1)
    # the gun: coils lit from the breech forward, then the breech itself, open
    n.barrel(0, -2.2, -0.75, 9, 15, "gunmetal")
    for k in range(4):
        y = -2.1 + k * 0.31
        n.barrel(0, y, y + 0.19, 15, 15, "copper")
        n.barrel(0, y + 0.19, y + 0.24, 13, 15, ("lamp_red_dim", "ember", "lamp_amber", "lamp_white")[k])
        n.box(-0.52, y + 0.02, 0.52, y + 0.16, 0, 7, "war_gun2")
    n.box(-0.5, -0.86, 0.5, -0.5, 0, 24, "war_gun")
    n.box(-0.5, -0.56, 0.5, -0.5, 22, 25, "war_red")
    n.box(-0.2, -0.8, 0.2, -0.5, 19, 25, "empty")
    n.barrel(0, -0.8, -0.5, 5, 19, "brass")
    # the next shell on its tray, the rammer across from it
    n.box(0.72, -1.9, 1.12, -0.7, 0, 8, "war_gun2")
    n.barrel(0.92, -1.5, -0.85, 5.6, 14, "steel")
    n.barrel(0.92, -1.85, -1.5, 5.6, 14, "war_red", 1.5)
    n.barrel(0.92, -1.0, -0.94, 6.2, 14, "brass")
    P.ram(n, pal, (-0.86, -0.8, 8), (-0.86, -1.7, 8))
    for sx in (-1, 1):                                           # capacitors, and the bus bar over them
        for r in range(2):
            for c in range(3):
                x, y = sx * (1.62 + c * 0.55), -1.62 + r * 0.56
                n.drum(x, y, 7.4, 0, 17, "gunmetal")
                n.drum(x, y, 7.8, 11, 13, "war_red2")
                n.drum(x, y, 5, 17, 18.4, "dark")
                n.drum(x, y, 2.4, 17, 20, "lamp_amber" if r else "ember")
            y = -1.49 + r * 0.56
            n.pipe([(sx * 1.5, y, 20), (sx * 2.75, y, 20)], 1.2, "copper")
        n.pipe([(sx * 1.5, -1.2, 20), (sx * 1.2, -0.9, 20), (sx * 0.5, -0.7, 18)], 1.8, ("red2", "red2", "dark"))
    P.bank(n, pal, -0.5, 1.62, 9)
    # the shot: over the hill and down on it
    q = pane(n, pal, -1.8, -0.28, 1.8, 1.05)
    ink(n, q & ((np.mod(n.X + 0.01, 0.3) < 0.025) | (np.mod(n.Y, 0.22) < 0.025)), 8, "war_gun")
    ground = 0.82 - 0.38 * np.exp(-((n.X - 0.2) / 0.33) ** 2) - 0.06 * np.sin(n.X * 4)
    ink(n, q & (n.Y > ground), 8, "war_red2")
    ink(n, q & (np.abs(n.Y - ground) < 0.022), 8, "war_red")
    pts = [(-1.55 + 2.95 * k / 30, 0.78 - 0.9 * math.sin(math.pi * k / 30), 9) for k in range(31)]
    for k in range(0, 30, 2):
        n.pipe([pts[k], pts[k + 1]], 0.9, "lamp_amber")
    n.drum(*pts[13][:2], 2.6, 8, 12, "lamp_white")
    n.box(-1.64, 0.7, -1.46, 0.84, 8, 11, "ivory2")
    for r in (0.1, 0.19):
        ink(n, q & (np.abs(np.hypot(n.X - 1.4, n.Y - 0.78) - r) < 0.018), 8, "lamp_red", 2)
    for k in range(6):                                           # a lamp a coil
        x = -0.75 + k * 0.3
        n.drum(x, 1.32, 3.6, 8, 10, "copper")
        n.drum(x, 1.32, 2.4, 10, 11, ("lamp_white", "lamp_amber", "lamp_amber", "ember", "lamp_red_dim", "gunmetal")[k])
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.35, 0.1, 0.36, 11, 2 + sx)
        ladder(n, pal, sx * 3.0 - 0.18, -0.2, sx * 3.0 + 0.18, 0.85, 0.8 if sx < 0 else 0.55, "ember")
    tray(n, pal, -2.7, 0.8, -1.95, 1.45, 9)
    P.gauge(n, pal, 2.15, 1.05, 0.22, 10, 1)
    P.gauge(n, pal, 2.62, 1.05, 0.22, 10, 4)
    return finish(n, s)


# ---------------------------------------------------------------- the biggest


def leviathan():
    s, pal, n = begin("leviathan", "atl", "bow", 1.4, 26, 9, True, floor=("gunmetal", "dark", "gunmetal2"), grate=[(-0.8, -1.8, 0.8, -0.65)])
    for y in (-2.0, -0.62):
        P.frame(n, pal, y, 4, 15, 0.1)
    for sx in (-1, 1):
        # a collar: a hauler's nose comes up through it, eight clamps take hold
        x, y = sx * 1.95, -1.32
        n.drum(x, y, 23, 0, 8, "atlas_green")
        n.drum(x, y, 20, 8, 12, "atlas_cream")
        n.drum(x, y, 16, 5, 13, "empty")
        n.drum(x, y, 16, 0, 5, "dark")
        d = np.hypot(n.X - x, n.Y - y)
        ink(n, np.abs(d - 0.4) < 0.03, 5, "lamp_green" if sx < 0 else "lamp_amber")
        ink(n, (d < 0.3) & (np.minimum(np.abs(n.X - x), np.abs(n.Y - y)) < 0.03), 5, "atlas_cream2")
        for k in range(8):
            t = (k + 0.5) * TAU / 8
            px, py = x + math.cos(t) * 0.62, y + math.sin(t) * 0.62
            n.box(px - 0.08, py - 0.08, px + 0.08, py + 0.08, 8, 17, "ochre")
            n.pipe([(px, py, 16), (x + math.cos(t) * 0.46, y + math.sin(t) * 0.46, 14)], 1.8, "steel")
        n.pipe([(sx * 1.24, -1.3, 7), (sx * 0.7, -1.3, 9), (sx * 0.4, -1.3, 11)], 2.6, "copper")
        P.valve(n, pal, sx * 0.92, -0.85, 14, 0.17)
        P.valve(n, pal, sx * 0.92, -1.75, 14, 0.17)
    P.duct(n, pal, 0, -1.95, -0.7, 11, 12, "body", None, 4)       # the pump that works them
    n.box(-0.05, -1.65, 0.05, -1.0, 22, 25, "lamp_amber")
    feeds(n, pal, 3.05, -1.0, -0.45)
    P.bank(n, pal, -0.55, 1.62, 9)
    # the yard: every stack, as high as it stands, and two haulers alongside
    q = pane(n, pal, -2.05, -0.33, 2.05, 1.13)
    ink(n, q & (np.mod(n.X + 0.075, 0.3) < 0.02), 8, "atlas_green2")
    rnd = random.Random(21)
    cols = ("rust", "blue2", "ochre", "atlas_cream", "teal2", "red2", "atlas_green")
    for r in range(3):
        for c in range(11):
            x, y = -1.5 + c * 0.3, 0.05 + r * 0.33
            for z in range(rnd.choice((0, 1, 1, 2, 2, 3))):
                n.box(x - 0.12, y - 0.13, x + 0.12, y + 0.13, 8 + z * 3, 11 + z * 3, rnd.choice(cols))
                n.box(x - 0.12, y - 0.02, x + 0.12, y + 0.02, 10 + z * 3, 11 + z * 3, "gunmetal2")
    n.box(0.52, -0.24, 0.58, 1.02, 18, 20, "lamp_amber")          # the crane over them
    n.box(0.44, 0.3, 0.66, 0.46, 18, 22, "atlas_cream")
    for y in (-0.24, 1.0):
        n.box(0.5, y - 0.03, 0.6, y + 0.03, 8, 20, "atlas_cream2")
    for sx, y in ((-1, 0.1), (1, 0.62)):
        x = sx * 1.86
        n.box(x - 0.08, y - 0.18, x + 0.08, y + 0.18, 8, 12, "ivory")
        n.box(x - 0.05, y + 0.18, x + 0.05, y + 0.23, 8, 11, "lamp_green" if sx < 0 else "lamp_amber")
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 2.55, 0.05, 0.34, 11, 2 - sx)
        P.gauge(n, pal, sx * 3.25, 0.35, 0.26, 11, 4 + sx)
    tray(n, pal, -3.2, 0.82, -2.2, 1.45, 9)
    for k in range(2):
        ladder(n, pal, 2.25 + k * 0.42, 0.62, 2.6 + k * 0.42, 1.48, 0.7 - 0.3 * k, "lamp_amber")
    lamps(n, -0.55, 1.36, ("lamp_green",) * 5 + ("lamp_amber", "gunmetal"))
    return finish(n, s, 26)


def bastion():
    s, pal, n = begin("bastion", "opt", "step", 1.2, 24, 9, True, grate=[(-0.7, -1.9, 0.7, -0.6)])
    P.frame(n, pal, -2.0, 4, 16, 0.1)
    for sx in (-1, 1):
        # the ring a turret turns on, seen from under its guns
        x, y = sx * 1.85, -1.3
        n.drum(x, y, 24, 0, 5, "opt_iron2")
        d, a = np.hypot(n.X - x, n.Y - y), np.arctan2(n.Y - y, n.X - x)
        ink(n, (d < 0.76) & (d > 0.6), 5, "steel", 5)
        ink(n, (d < 0.6) & (d > 0.54) & (np.mod(a / TAU * 34, 1) < 0.5), 5, "steel", 5)
        ink(n, d < 0.5, 5, "war_gun", 7)
        ink(n, (d < 0.5) & (d > 0.44), 12, "opt_yellow")
        ink(n, (d < 0.76) & (d > 0.69) & (np.mod(a / TAU * 12, 1) < 0.5), 10, "opt_yellow2")
        for q in (-0.15, 0.15):                                  # two breeches
            n.barrel(x + q, y - 0.42, y + 0.2, 4.4, 17, "steel2")
            n.box(x + q - 0.12, y + 0.12, x + q + 0.12, y + 0.4, 10, 23, "war_gun2")
            n.box(x + q - 0.12, y + 0.36, x + q + 0.12, y + 0.41, 20, 24, "war_red")
        n.gear(x - sx * 0.9, y + 0.36, 0.2, 5, 10, "copper", 10, "steel2", 4)     # what turns it
        n.drum(x - sx * 0.9, y + 0.36, 4, 10, 18, "opt_yellow2")
        P.ram(n, pal, (x + sx * 0.95, -0.72, 8), (x + sx * 0.88, -1.6, 8))
        n.pipe([(x - sx * 0.88, y - 0.05, 12), (sx * 0.4, -1.4, 13)], 1.8, "copper")
    # the hoist: shells coming up between them on a chain
    n.box(-0.42, -1.95, 0.42, -0.6, 0, 7, "opt_iron2")
    for q in (-0.42, 0.36):
        n.box(q, -1.95, q + 0.06, -0.6, 7, 18, "opt_yellow")
    for k in range(6):
        y = -1.84 + k * 0.22
        n.axle(-0.3, 0.14, y, 3, 11, "brass")
        n.axle(0.14, 0.3, y, 2.2, 11, "war_red")
        n.box(-0.36, y - 0.02, 0.36, y + 0.02, 7, 9, "steel2")
    P.bank(n, pal, -0.52, 1.62, 9)
    # the fort, and what each of the four can reach
    q = pane(n, pal, -1.35, -0.3, 1.35, 1.35)
    for cx, cy, turn, c, c2 in ((-0.24, 0.32, -140, "lamp_red_dim", "lamp_red"), (0.24, 0.32, -50, "ochre2", "lamp_amber"), (-0.24, 0.72, 150, "ochre2", "lamp_amber"), (0.24, 0.72, 35, "teal2", "teal_glow")):
        d = np.hypot(n.X - cx, n.Y - cy)
        a = np.abs(np.mod(np.degrees(np.arctan2(n.Y - cy, n.X - cx)) - turn + 180, 360) - 180)
        ink(n, q & (d < 0.92) & (a < 34) & ((np.floor(n.X * 32) + np.floor(n.Y * 32)) % 2 == 0), 8, c)
        ink(n, q & (np.abs(d - 0.9) < 0.022) & (a < 34), 8, c2)
    n.box(-0.3, 0.26, 0.3, 0.78, 8, 10, "opt_yellow2")
    n.box(-0.22, 0.34, 0.22, 0.7, 10, 11, "opt_iron")
    for cx, cy, turn in ((-0.24, 0.32, -140), (0.24, 0.32, -50), (-0.24, 0.72, 150), (0.24, 0.72, 35)):
        n.drum(cx, cy, 3.6, 8, 12, "opt_yellow")
        needle(n, cx, cy, 0.3, math.radians(turn), 12, "ivory", "opt_yellow")
    for x, y in ((-0.85, -0.02), (-1.0, 0.12), (0.8, -0.05)):
        n.box(x - 0.04, y - 0.04, x + 0.04, y + 0.04, 8, 11, "lamp_white")
    for sx in (-1, 1):                                           # rounds left for each, heat of each
        for k in range(2):
            u = sx * (1.75 + k * 0.4)
            ladder(n, pal, u - 0.17, -0.25, u + 0.17, 0.8, ((0.9, 0.5), (0.7, 0.3))[sx > 0][k], "brass" if k == 0 else "ember")
        P.gauge(n, pal, sx * 2.75, 0.15, 0.32, 11, 3 + sx)
    tray(n, pal, -2.75, 0.95, -1.6, 1.48, 9)
    lamps(n, 1.65, 1.1, ("lamp_green", "lamp_green", "lamp_amber", "lamp_red"), 8, 0.24)
    return finish(n, s)


def derrick():
    s, pal, n = begin("derrick", "opt", "box", 1.6, 24, 9, True, grate=[(-1.0, -1.9, 1.0, -0.65)])
    P.frame(n, pal, -2.02, 4, 16, 0.1)
    # the turntable, the rod down through it, the head that grips it
    y = -1.3
    n.drum(0, y, 26, 0, 5, "opt_iron2")
    n.gear(0, y, 0.74, 5, 9, "steel2", 28, "steel", 0)
    n.drum(0, y, 17, 5, 13, "opt_yellow2")
    n.drum(0, y, 13, 13, 14, "opt_iron")
    n.drum(0, y, 5, 13, 30, "steel")
    n.drum(0, y, 3, 30, 31, "dark")
    for k in range(3):
        t = k * TAU / 3 + 0.5
        n.pipe([(math.cos(t) * 0.36, y + math.sin(t) * 0.36, 15), (math.cos(t) * 0.17, y + math.sin(t) * 0.17, 18)], 2.8, "red2")
        n.drum(math.cos(t) * 0.4, y + math.sin(t) * 0.4, 3, 13, 17, "copper")
    for sx in (-1, 1):
        n.gear(sx * 1.0, y + 0.1, 0.24, 5, 10, "copper", 11, "steel2", 4)
        n.drum(sx * 1.0, y + 0.1, 5, 10, 21, "opt_yellow")
        n.drum(sx * 1.0, y + 0.1, 3, 21, 22, "lamp_amber")
        # rods, racked: a collar at each end
        for r in range(3):
            for k in range(5 - r):
                x = sx * (1.62 + (k + r * 0.5) * 0.27)
                n.barrel(x, -1.95, -0.72, 3.8, 5 + r * 7, "steel" if (k + r) % 2 else "steel2")
                n.barrel(x, -0.78, -0.68, 4.2, 5 + r * 7, "copper")
                n.barrel(x, -0.69, -0.66, 2, 5 + r * 7, "dark")
        for q in (-1.7, -1.0):
            slab(n, sx * 1.45, q - 0.05, sx * 2.85, q + 0.05, 22, 25, "opt_yellow2")
            for x in (1.47, 2.85):
                n.box(sx * x - 0.05, q - 0.05, sx * x + 0.05, q + 0.05, 0, 25, "opt_yellow2")
        n.pipe([(sx * 0.5, -0.75, 7), (sx * 0.95, -0.66, 7), (sx * 1.2, -0.5, 7)], 2.0, "red2" if sx < 0 else "copper")
    P.bank(n, pal, -0.52, 1.62, 9)
    # the asteroid cut through, shell by shell, and how far in she is
    y0 = 0.5
    d, a, _g = sight(n, pal, 0, y0, 1.06, 11, (), "dark", 0.08)
    rough = d / (1 + 0.06 * np.sin(a * 3 + 1) + 0.04 * np.sin(a * 7))
    for r, c in ((0.86, "rock3"), (0.7, "rock2"), (0.55, "rock1"), (0.4, "rusty"), (0.27, "ember"), (0.15, "fire_yellow")):
        ink(n, rough < r, 10, c)
        ink(n, (rough < r) & (rough > r - 0.03), 10, "dark")
    for t, r, c in ((0.4, 0.62, "gold"), (2.5, 0.48, "teal_glow"), (3.6, 0.76, "copper"), (5.4, 0.6, "gold")):
        n.ball(math.cos(t) * r, y0 + math.sin(t) * r, 10.6, (3.6, 2.6, 1.6), c)
    n.box(-0.05, y0 - 0.98, 0.05, y0 - 0.34, 10, 13, "steel")
    n.box(-0.08, y0 - 0.38, 0.08, y0 - 0.28, 10, 14, "lamp_white")
    for k in range(6):
        n.box(0.1, y0 - 0.86 + k * 0.1, 0.18 if k % 2 else 0.24, y0 - 0.84 + k * 0.1, 11, 12, "ivory")
    # depth, turns, weight on the bit
    pane(n, pal, -2.75, -0.22, -1.35, 0.34)
    for k in range(6):
        n.box(-2.65 + k * 0.21, -0.12, -2.49 + k * 0.21, 0.24, 8, 10, "ivory" if k < 5 else "lamp_red")
        n.box(-2.59 + k * 0.21, -0.03, -2.55 + k * 0.21, 0.15, 10, 11, "dark")
    tray(n, pal, -2.6, 0.7, -1.35, 1.4, 9)
    P.gauge(n, pal, 1.68, 0.12, 0.36, 11, 0.5)
    P.gauge(n, pal, 2.5, 0.12, 0.36, 11, 3.8)
    for k in range(3):
        ladder(n, pal, 1.4 + k * 0.42, 0.68, 1.75 + k * 0.42, 1.45, (0.8, 0.5, 0.3)[k], ("lamp_amber", "ember", "lamp_green")[k])
    return finish(n, s)


def clydesdale():
    s, pal, n = begin("clydesdale", "atl", "bow", 1.4, 26, 9, True, floor=("gunmetal", "dark", "gunmetal2"), grate=[(-3.2, -1.0, 3.2, -0.62)])
    P.frame(n, pal, -2.02, 4, 15, 0.1)
    # one pump, one main across, eight ways off it
    P.duct(n, pal, 0, -1.95, -0.72, 13, 14, "warm", None, 4)
    n.box(-0.06, -1.6, 0.06, -1.05, 26, 29, "lamp_amber")
    tanks = ("rust", "blue2", "ochre", "teal2")
    for sx in (-1, 1):
        a, b = sorted((sx * 0.4, sx * 3.25))
        n.axle(a, b, -1.35, 6.5, 12, "atlas_green")
        for k in range(4):
            x = sx * (0.88 + k * 0.62)
            n.axle(x - 0.33, x - 0.28, -1.35, 8, 12, "atlas_cream")
            n.barrel(x, -2.05, -1.35, 5, 12, tanks[k])            # out to the tank
            n.barrel(x, -1.72, -1.64, 6.6, 12, "atlas_cream")
            n.drum(x, -1.35, 5, 12, 20, "atlas_green2")
            n.gear(x, -1.35, 0.24, 21, 24, "red2", 0, "atlas_cream", 5)
            n.pipe([(x, -1.2, 11), (x, -0.95, 9), (x, -0.5, 6)], 2.0, tanks[k])       # back to its glass
            n.box(x - 0.1, -0.9, x + 0.1, -0.82, 0, 11, "gunmetal2")
    P.bank(n, pal, -0.55, 1.62, 9)
    # the glasses, as the tanks hang
    for sx in (-1, 1):
        for k in range(4):
            x = sx * (0.88 + k * 0.55)
            f = ((0.9, 0.85, 0.6, 0.35), (0.88, 0.7, 0.75, 0.2))[sx > 0][k]
            n.box(x - 0.2, -0.32, x + 0.2, 1.02, 8, 11, "atlas_cream")
            n.box(x - 0.14, -0.25, x + 0.14, 0.95, 8, 12, "empty")
            n.box(x - 0.14, -0.25, x + 0.14, 0.95, 7, 9, "dark")
            n.box(x - 0.14, 0.95 - 1.2 * f, x + 0.14, 0.95, 8, 10, tanks[k])
            n.box(x - 0.14, 0.93 - 1.2 * f, x + 0.14, 0.97 - 1.2 * f, 9, 11, "lamp_white")
            for q in range(6):
                n.box(x + 0.05, 0.75 - q * 0.19, x + 0.14, 0.77 - q * 0.19, 10, 11, "ivory")
            n.box(x - 0.08, 1.1, x + 0.08, 1.18, 8, 10, "lamp_amber" if f < 0.4 else "lamp_green")
    # amidships: the pump's pressure, and whether she hangs true
    P.gauge(n, pal, 0, 0.05, 0.42, 12, 5.2)
    pane(n, pal, -0.52, 0.72, 0.52, 1.02)
    n.box(-0.42, 0.79, 0.42, 0.95, 8, 9, "atlas_green2")
    n.ball(0.08, 0.87, 10, (5, 2.4, 1.6), "lamp_green")
    for x in (-0.16, 0.16):
        n.box(x - 0.015, 0.79, x + 0.015, 0.95, 9, 11, "ivory")
    tray(n, pal, -3.65, 0.95, -2.85, 1.5, 9)
    for sx in (-1, 1):
        P.gauge(n, pal, sx * 3.1, 0.35, 0.24, 11, 3 + sx)
    P.gauge(n, pal, 3.1, 1.15, 0.24, 11, 0.6)
    lamps(n, -0.42, 1.3, ("lamp_green", "lamp_green", "lamp_green", "lamp_amber", "gunmetal", "gunmetal"))
    return finish(n, s, 26)


def cruiser():
    s, pal, n = begin("cruiser", "hlx", "bow", 0.8, floor=("gunmetal", "gunmetal2", "steel2"), grate=[(-1.2, -1.6, 1.2, -0.4)])
    P.frame(n, pal, -1.6, 4, 12, 0.1)
    # the scanner's drum at the tip, in its yoke
    n.barrel(0, -1.85, -1.25, 9, 13, "helix_white2")
    n.barrel(0, -1.62, -1.5, 10.4, 13, "helix_cyan")
    n.box(-0.36, -1.25, 0.36, -1.12, 0, 15, "gunmetal2")
    n.pipe([(0, -1.12, 12), (0, -0.7, 9), (0, -0.4, 8)], 2.2, "copper")
    # the rack: a drawer for each part, its handle and its light
    for k, x in enumerate((-0.9, -0.3, 0.3, 0.9)):
        n.box(x - 0.24, -0.92, x + 0.24, -0.42, 0, 12, "helix_white2" if k % 2 else "ivory2")
        n.box(x - 0.2, -0.88, x + 0.2, -0.62, 11, 13, "gunmetal2")
        n.box(x - 0.12, -0.54, x + 0.12, -0.49, 12, 14, "steel")
        n.box(x - 0.15, -0.8, x + 0.15, -0.72, 13, 14, "helix_glow")
    P.bank(n, pal, -0.32, 1.62, 9)
    # the compass: a turning card under glass, north in red
    x, y = 0.0, 0.55
    d, a, g = sight(n, pal, x, y, 0.72, 11, (), "corv_navy")
    ink(n, g, 10, "corv_navy")
    deg = np.degrees(a) % 360
    ink(n, g & (d > 0.48) & (np.mod(deg + 2, 30) < 4), 10, "ivory")
    ink(n, g & (np.abs(d - 0.4) < 0.018), 10, "helix_cyan")
    needle(n, x, y, 0.42, math.radians(-68), 12, "red2", "steel")
    needle(n, x, y, 0.3, math.radians(112), 12, "ivory", "steel")
    for sx, f in ((-1, 0.85), (1, 0.6)):                         # fuel, and what is in the hold
        a0, a1 = sorted((sx * 0.98, sx * 1.34))
        ladder(n, pal, a0, 0.0, a1, 0.95, f, "helix_glow" if sx < 0 else "opt_yellow")
        P.gauge(n, pal, sx * 1.2, 1.25, 0.17, 10, 3 + sx)
    lamps(n, -0.27, 1.4, ("lamp_green", "lamp_green", "lamp_amber", "gunmetal"))
    return finish(n, s, 18)


NOSES = {f.__name__: f for f in (pilgrim, vesper, barnacle, petrel, badger, nomad, wraith, lodestar, hawkmoth, harrow, dray, capstan,
                                 dragline, albatross, poleaxe, culverin, leviathan, bastion, derrick, clydesdale, cruiser)}
SIDES = {}
