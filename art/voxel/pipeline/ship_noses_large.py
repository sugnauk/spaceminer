"""Galaxy at Large: SHIP NOSES (5): the large ships and the capital ones.
Where there is more hull ahead of the bridge the bay is plated, not glazed.
See ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| dreadminer | the drives of her drill jaws, and the rock scanner in the bank that runs them |
| tender | a turntable and the engine on it |
| monarch | two launch tubes worked by steam, the flight plot of her ten drones in the bank behind |
| condor | film, miles of it |
| warhammer | a rose window, lit from below |
"""
import math

import numpy as np

import bow_works as P
import kit_station as K
import voxlib as V
from nose_kit import PAL, flush, tray
from ship_cabin import DECK, S
from ship_noses import bay
from ship_noses_hull import console, shelf
from ship_noses_small import polar

M = V.M
TAU = math.tau


def noise(n, seed):
    return np.random.RandomState(seed).rand(*n.X.shape)


def dreadminer():
    """The drives of her two drill jaws: a motor, a train of gears and a
    shaft forward for each, dust drawn off between them. They are run from the
    bank: the next asteroid cast on the scanner's table, what is in it in
    columns to port, the load on each drill to starboard."""
    s, pal = S["opt"], PAL["opt"]
    n = bay("dreadminer", "step", 1.3, 24, 9, True)
    n.deck(s, ("opt_iron", "dark", "opt_iron2"), [(-3.0, -1.55, -0.6, -0.65), (0.6, -1.55, 3.0, -0.65)])
    for y in (-1.72, -0.68):
        P.frame(n, pal, y, 4, 16, 0.1)
    # dust: one fat duct up the middle, ribbed
    P.duct(n, pal, 0, -2.0, -0.9, 13, 14, "dark", 11, 5)
    for sx in (-1, 1):
        # motor, coupling, shaft through the bulkhead
        x = sx * 1.75
        P.duct(n, pal, x, -1.42, -0.66, 12, 13, "trim", None, 0)
        for k in range(6):
            n.barrel(x, -1.33 + k * 0.105, -1.28 + k * 0.105, 13, 13, "opt_yellow2")
        n.barrel(x, -2.0, -1.42, 5, 13, "steel")
        n.barrel(x, -1.72, -1.56, 8, 13, "opt_iron2")
        n.box(x - 0.14, -1.25, x + 0.14, -0.85, 25, 28, "dark")
        n.box(x - 0.09, -1.18, x + 0.09, -0.92, 28, 29, "lamp_amber")
        # the train of gears outboard of it
        a = sx * 2.62
        n.box(min(a - 0.5, a + 0.5), -1.62, max(a - 0.5, a + 0.5), -0.62, 0, 6, "opt_iron2")
        n.gear(a, -1.1, 0.42, 9, 14, "steel", 16, "opt_yellow", 5)
        n.gear(a + sx * 0.5, -0.78, 0.22, 7, 12, "copper", 10, "steel2", 4)
        n.gear(a - sx * 0.12, -1.6, 0.18, 10, 15, "copper", 8, "steel2", 4)
        # oil: a tank by the duct, pipes aft to the bank
        P.tank(n, pal, sx * 0.88, -1.6, -0.78, 6, "hot" if sx < 0 else "warm")
        n.pipe([(sx * 0.88, -1.2, 11), (sx * 1.3, -1.2, 13)], 1.6, "copper")
        P.run(n, pal, [(sx * 3.35, -1.0, 5), (sx * 3.45, -0.7, 5), (sx * 3.45, -0.3, 5)], ("warm", "hot"), 0.12, 1.5)
        P.valve(n, pal, sx * 0.62, -1.75, 16, 0.15)
    P.bank(n, pal, -0.6, 1.62, 9)
    n.glass(s, 22)
    cy = 0.42
    d, a = polar(n, 0, cy)
    n.m.g[d < 1.08, DECK:DECK + 7] = M["opt_iron2"]
    n.m.g[(d < 1.12) & (d > 0.97), DECK + 8:DECK + 11] = M["opt_yellow2"]
    n.m.g[(d < 1.12) & (d > 0.97) & (np.mod(a, 20) < 10), DECK + 8:DECK + 11] = M["hazard_k"]
    n.m.g[d < 0.97, DECK + 7:DECK + 12] = 0
    n.m.g[d < 0.97, DECK + 6] = M["dark"]
    n.m.g[np.abs(d - 0.9) < 0.022, DECK + 6] = M["lamp_amber"]
    n.m.g[(d < 0.88) & (d > 0.8) & (np.mod(a, 15) < 4), DECK + 6] = M["ochre"]
    # the rock: a cast of it, a line of light at every height, the ore showing
    gx, gy, gz = n.m._grid()
    x, y, z = gx - n.x(0), gy - n.y(cy) + 1, gz - DECK - 7
    lon = np.arctan2(y, x)
    rough = 1 + 0.09 * np.sin(lon * 2 + 0.6) + 0.07 * np.sin(lon * 3 + 2) + 0.04 * np.sin(lon * 7 + 1)
    r = np.hypot(x / 1.15, y) / rough
    high = np.floor(z / 5) * 5                                 # cut in steps, as the scanner reads it
    rock = (gz > DECK + 6) & (z < 25) & (r < 26 * np.sqrt(np.clip(1 - (high / 27.0) ** 2, 0, 1)))
    n.m.fill(rock, "rock2")
    n.m.fill(rock & (np.floor(z) % 5 == 4), "rock3")
    n.m.fill(rock & (np.floor(z) % 5 == 4) & (r > 26 * np.sqrt(np.clip(1 - (high / 27.0) ** 2, 0, 1)) - 1.4), "opt_yellow")
    for bx, by, br, c in ((-13, 5, 7, "gold"), (-5, 11, 5, "gold"), (12, -9, 7.5, "teal_glow"), (18, -1, 5, "teal_glow"), (-3, -14, 5.5, "neon_pink"), (3, 2, 3.4, "gold")):
        n.m.fill(rock & (np.abs(x - bx) + np.abs(y - by) + 2 * np.sin(x + y) < br), c)
    # the hoop that reads it, behind, on its two feet
    hy = cy - 0.66
    for sx in (-1, 1):
        n.box(sx * 1.1 - 0.12, hy - 0.17, sx * 1.1 + 0.12, hy + 0.17, 0, 15, "opt_yellow2")
        n.box(sx * 1.1 - 0.12, hy + 0.15, sx * 1.1 + 0.12, hy + 0.19, 9, 12, "lamp_amber")
    pts = [(1.1 * math.cos(math.pi * k / 24), hy, 14 + 19 * math.sin(math.pi * k / 24) ** 0.7) for k in range(25)]
    n.pipe(pts, 1.8, "opt_yellow")
    n.pipe([(p[0] * 0.95, p[1] + 0.06, p[2] - 0.6) for p in pts[2:-2]], 0.9, "lamp_red")
    # what is in it: a column for each ore
    flush(n, pal, -3.0, -0.35, -1.4, 0.8, 9)
    for k in range(4):
        n.box(-2.93, -0.18 + k * 0.23, -1.47, -0.155 + k * 0.23, 9, 9.9, "gunmetal")
    for k, (h, c) in enumerate(((0.94, "gold"), (0.66, "teal_glow"), (0.42, "copper"), (0.28, "neon_pink"), (0.54, "steel"))):
        q = -2.88 + k * 0.28
        n.box(q, 0.64 - h, q + 0.18, 0.64, 9, 11, c)
        n.box(q, 0.67, q + 0.18, 0.72, 9, 10, "ivory")
    tray(n, pal, -2.95, 0.98, -1.35, 1.5, 9)
    # each drill's load, and its lamps
    flush(n, pal, 1.4, -0.35, 3.0, 0.8, 9)
    for x0, load in ((1.8, 5), (2.6, 3)):
        e, t = polar(n, x0, 0.08)
        n.m.g[e < 0.36, DECK + 9:DECK + 11] = M["opt_yellow2"]
        n.m.g[e < 0.31, DECK + 10] = M["dark"]
        arc = (e < 0.3) & (e > 0.23)
        n.m.g[arc & (t > 140) & (t < 330), DECK + 10] = M["lamp_green"]
        n.m.g[arc & ((t >= 330) | (t < 40)), DECK + 10] = M["lamp_red"]
        q = math.radians(150 + load * 36)
        n.pipe([(x0, 0.08, 11.5), (x0 + 0.21 * math.cos(q), 0.08 + 0.21 * math.sin(q), 11.5)], 0.8, "ivory")
        n.drum(x0, 0.08, 1.8, 11, 13, "opt_yellow")
        for k in range(6):
            n.box(x0 - 0.33 + k * 0.115, 0.54, x0 - 0.25 + k * 0.115, 0.7, 9, 11, ("lamp_green" if k < 4 else "lamp_amber") if k <= load else "gunmetal")
    for k in range(4):                                           # the two throttles, and their guards
        x = 1.6 + k * 0.4
        n.box(x - 0.1, 1.02, x + 0.1, 1.46, 8, 10, "dark")
        n.pipe([(x, 1.24, 9), (x, 1.12 + (k % 2) * 0.22, 15)], 1.1, "steel")
        n.ball(x, 1.12 + (k % 2) * 0.22, 16, 2.4, "red2" if k in (1, 2) else "opt_yellow")
    return n.m


def tender():
    s = S["crv"]
    n = bay("tender", "box", 1.6, 26, 9, True)
    n.deck(s, ("ter_gravel", "ter_gravel", "corv_navy2"))
    n.on(n.room & (noise(n, 5) > 0.6), "ter_rego2")
    n.glass(s, 26)

    def rails(x0, y0, x1, y1, z=0):
        dx, dy = x1 - x0, y1 - y0
        long = math.hypot(dx, dy)
        u = ((n.X - x0) * dx + (n.Y - y0) * dy) / long
        v = (-(n.X - x0) * dy + (n.Y - y0) * dx) / long
        on = (u > 0) & (u < long) & n.room
        n.m.g[on & (np.abs(v) < 0.34) & (np.mod(u, 0.22) < 0.1), DECK + z:DECK + z + 2] = M["bark2"]
        n.m.g[on & (np.abs(np.abs(v) - 0.21) < 0.035), DECK + z:DECK + z + 4] = M["steel"]
    for t in (150, 180, 210, 330, 0, 30):                      # roads in to the table
        a = math.radians(t)
        rails(1.5 * math.cos(a), -0.35 + 1.4 * math.sin(a) * 0.9, 4.3 * math.cos(a), -0.35 + 3.4 * math.sin(a))
    d, _ = polar(n, 0, -0.35)
    n.on(d < 1.5, "corv_navy2", 4)
    n.on(d < 1.42, "bark2", 5)
    n.on((d < 1.42) & (np.mod(np.floor(n.X * 32), 6) == 0), "bark", 5)
    n.on((d < 1.5) & (d > 1.42), "corv_gold", 5)
    rails(-1.4, -0.35, 1.4, -0.35, 5)
    # the engine, side on: boiler, dome, funnel, cab
    for x in (-0.65, -0.2, 0.25):
        n.barrel(x, -0.62, -0.08, 6.5, 13, "red2")
        n.barrel(x, -0.09, -0.05, 2, 13, "gold")
    n.barrel(0.8, -0.6, -0.1, 4, 11, "red2")
    n.box(-0.95, -0.55, 1.05, -0.15, 13, 16, "corv_gold2")
    n.axle(-0.45, 0.98, -0.35, 9.5, 23, "corv_navy")
    for x in (-0.2, 0.2, 0.6, 0.95):
        n.axle(x, x + 0.06, -0.35, 10, 23, "corv_gold")
    n.drum(0.78, -0.35, 3.4, 31, 38, "corv_navy2", 4.4)
    n.drum(0.3, -0.35, 4, 31, 36, "gold")
    n.box(-1.0, -0.65, -0.42, -0.05, 14, 35, "corv_navy")
    n.box(-0.92, -0.06, -0.52, -0.02, 24, 31, "window")
    n.box(-1.06, -0.7, -0.38, 0.0, 34, 37, "corv_gold")
    for sx, c in ((-1, "lamp_green"), (1, "lamp_red")):        # signals, a coal stage, a barrow
        n.drum(sx * 2.3, 0.75, 1.6, 0, 30, "ivory2")
        n.box(min(sx * 2.3, sx * 2.75), 0.72, max(sx * 2.3, sx * 2.75), 0.78, 25, 29, "red2")
        n.ball(sx * 2.24, 0.8, 24, 2.4, c)
        n.box(sx * 3.3 - 0.4, 0.85, sx * 3.3 + 0.4, 1.4, 0, 8, "wood_warm2")
        for k in range(9):
            n.ball(sx * 3.3 - 0.28 + (k % 4) * 0.19, 0.98 + (k // 4) * 0.13, 9, 3.6, "umbra_black2" if k % 3 else "rock1")
    return n.m


def monarch():
    """The launch tubes: her drones go out over the bow, one from either
    side, off rails worked by steam. The bank behind has the flight plot let
    into it, her own hull in the middle and all ten over dark glass at the
    height they fly, and a lamp for every bay."""
    s, pal = S["crv"], PAL["crv"]
    n = bay("monarch", "box", 1.5, 26, 9, True)
    n.deck(s, ("corv_navy2", "gunmetal2", "corv_navy"), [(-0.75, -1.9, 0.75, -0.9)])
    for y in (-1.75, -0.85):
        P.frame(n, pal, y, 4, 15, 0.1)
    # steam: one receiver amidships, a main to either catapult
    P.duct(n, pal, 0, -1.85, -0.8, 12, 13, "warm", 12, 3)
    n.box(-0.05, -1.55, 0.05, -1.05, 24, 26, "teal_glow")
    for sx in (-1, 1):
        n.pipe([(sx * 0.3, -1.2, 13), (sx * 0.75, -1.2, 12), (sx * 0.95, -1.2, 9)], 3.2, "copper")
        n.pipe([(sx * 0.6, -1.2, 12.5), (sx * 0.66, -1.2, 12.5)], 4.6, "corv_gold")
        P.valve(n, pal, sx * 0.62, -1.52, 15, 0.17)
        # the tube: a cradle of ribs open on top, a drone on its rail
        x = sx * 1.75
        a0, a1 = x - 0.62, x + 0.62
        n.box(a0, -2.0, a1, -0.62, 0, 5, "gunmetal2")
        n.box(a0 + 0.1, -2.0, a1 - 0.1, -0.66, 4, 5, "dark")
        for q in (a0, a1 - 0.1):
            n.box(q, -2.0, q + 0.1, -0.62, 5, 15, "corv_navy")
            n.box(q, -2.0, q + 0.1, -0.62, 15, 17, "corv_gold")
        n.box(x - 0.06, -2.0, x + 0.06, -0.66, 5, 8, "steel")
        for k in range(7):
            n.box(a0 + 0.13, -1.93 + k * 0.18, a0 + 0.2, -1.86 + k * 0.18, 5, 6, "teal_glow")
            n.box(a1 - 0.2, -1.93 + k * 0.18, a1 - 0.13, -1.86 + k * 0.18, 5, 6, "teal_glow")
        n.ball(x, -1.3, 12, (6, 15, 5), "ivory")
        n.box(x - 0.4, -1.22, x + 0.4, -1.02, 11, 13, "ivory2")
        n.box(x - 0.4, -1.05, x + 0.4, -1.01, 11, 14, "corv_gold")
        n.ball(x, -1.52, 15, (3, 5, 3), "corv_navy")
        n.barrel(x, -0.86, -0.78, 4, 12, "teal_glow")
        # its ram, outboard, and the pipes aft
        P.ram(n, pal, (sx * 2.62, -0.78, 8), (sx * 2.5, -1.6, 9))
        P.tank(n, pal, sx * 2.98, -1.35, -0.72, 6, "line")
        P.run(n, pal, [(sx * 2.98, -1.0, 10), (sx * 3.35, -0.78, 6), (sx * 3.4, -0.5, 6)], ("warm", "hot"), 0.12, 1.5)
    P.bank(n, pal, -0.62, 1.62, 9)
    n.glass(s, 26)
    cy = 0.46
    X, Y = n.X, n.Y - cy
    top = np.maximum(np.maximum(np.abs(X) / 2.0, np.abs(Y) / 0.98), (np.abs(X) + np.abs(Y)) / 2.5)
    n.m.g[top < 1, DECK:DECK + 10] = M["corv_navy"]
    n.m.g[top < 1, DECK + 10] = M["corv_gold"]
    glass = top < 0.94
    n.m.g[glass, DECK + 9:DECK + 11] = 0
    n.m.g[glass, DECK + 8] = M["dark"]
    # rings of range, a cross of bearings
    e, t = np.hypot(X, Y * 1.9), np.degrees(np.arctan2(Y * 1.9, X)) % 360
    for r in (0.62, 1.16, 1.68):
        n.m.g[glass & (np.abs(e - r) < 0.028), DECK + 8] = M["blue2"]
    n.m.g[glass & (e < 1.68) & (e > 1.56) & (np.mod(t, 15) < 3), DECK + 8] = M["corv_gold"]
    n.m.g[glass & ((np.abs(X) < 0.016) | (np.abs(Y) < 0.016)) & (e > 0.62) & (np.mod(X + Y, 0.16) < 0.08), DECK + 8] = M["blue2"]
    # the Monarch herself, in gold
    hull = (np.abs(X) < 0.1 + 0.07 * (Y > 0.0)) & (np.abs(Y) < 0.27) | (np.abs(X) < 0.25) & (Y > 0.06) & (Y < 0.19)
    n.m.g[hull, DECK + 8:DECK + 12] = M["corv_gold"]
    n.m.g[K.erode(hull, 2), DECK + 12] = M["ivory"]
    # her ten: a dart on a thread of light, its track on the glass
    out = ((-1.6, -0.12, 11), (-1.2, -0.5, 17), (-0.95, 0.12, 9), (-0.6, -0.55, 14), (-0.52, 0.5, 8), (0.55, -0.6, 17), (0.66, 0.42, 9), (1.08, -0.3, 13), (1.28, 0.3, 9), (1.6, -0.18, 15))
    for k, (x, y, z) in enumerate(out):
        yy, late = y + cy, k in (3, 8)
        c = "lamp_amber" if late else "teal_glow"
        n.pipe([(x * 0.55, y * 0.55 + cy, 9), (x, yy, 9)], 0.6, "corv_gold2" if late else "teal2")
        n.pipe([(x, yy, 9), (x, yy, 9 + z)], 0.55, c)
        n.box(x - 0.04, yy - 0.11, x + 0.04, yy + 0.08, 9 + z, 12 + z, "ivory")
        n.box(x - 0.13, yy, x + 0.13, yy + 0.06, 9 + z, 11 + z, "ivory2")
        n.box(x - 0.03, yy + 0.07, x + 0.03, yy + 0.11, 9 + z, 12 + z, c)
    for sx in (-1, 1):                                           # one thing out there that is not hers
        n.pipe([(0.12 - sx * 0.08, cy - 0.86, 9.5), (0.12 + sx * 0.08, cy - 0.7, 9.5)], 0.9, "lamp_red")
    # the bays, five a side: a lamp, its number in pips; the tools below
    for sx in (-1, 1):
        a0, a1 = sorted((sx * 2.3, sx * 3.3))
        flush(n, pal, a0, -0.38, a1, 0.86, 9)
        for k in range(5):
            y, i = -0.22 + k * 0.23, k + (5 if sx > 0 else 0)
            n.box(a0 + 0.1, y - 0.06, a0 + 0.24, y + 0.06, 9, 11, "lamp_amber" if i in (3, 8) else "lamp_green")
            for p in range(k + 1):
                n.box(a0 + 0.36 + p * 0.11, y - 0.05, a0 + 0.42 + p * 0.11, y + 0.05, 9, 10, "ivory")
    tray(n, pal, -3.3, 1.02, -2.3, 1.5, 9)
    for k in range(3):
        P.gauge(n, pal, 2.45 + k * 0.36, 1.24, 0.17, 10, (0.8, 2.6, 4.4)[k])
    return n.m


def reel(n, x, y, r, z0, z1, full=0.8):
    n.drum(x, y, r, z0, z1, "bare_metal")
    n.drum(x, y, r * full, z0 + 1, z1 + 0.6, "umbra_black2")
    n.drum(x, y, r, z1, z1 + 1.4, "bare_metal")
    d, a = polar(n, x, y)
    d = d * 32
    q = (d < r * 0.86) & (d > r * 0.3) & (np.mod(a + 14, 60) > 20)
    n.m.g[q, DECK + int(z1):DECK + int(z1) + 2] = 0
    n.m.g[q, DECK + int(z1) - 1] = M["umbra_black2"]
    n.drum(x, y, r * 0.1, z1, z1 + 3, "red2")


def condor():
    s = S["hlx"]
    n = bay("condor", "bow", 1.3, 22, 7)
    n.deck(s, ("red_dark", "umbra_black2", "red2"))
    d0, a0 = polar(n, 0, 1.9)
    n.on(n.room & (np.mod(a0, 14) < 5), "red2")
    n.glass(s, 22)
    reel(n, -1.0, -0.65, 28, 5, 15)
    reel(n, 1.05, -0.75, 24, 5, 15)
    n.drum(-1.0, -0.65, 10, 0, 5, "gunmetal")
    n.drum(1.05, -0.75, 10, 0, 5, "gunmetal")
    # the strip between them, looping over the floor with its holes and frames
    pts = [(-0.35, -0.15), (-0.1, 0.2), (0.25, 0.35), (0.55, 0.2), (0.6, -0.05)]
    path = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        path += [(x0 + (x1 - x0) * k / 14.0, y0 + (y1 - y0) * k / 14.0) for k in range(14)]
    for k, (x, y) in enumerate(path):
        n.box(x - 0.025, y - 0.02, x + 0.03, y + 0.03, 1, 12, "umbra_black2")
        if k % 6 not in (0, 5):
            n.box(x - 0.025, y + 0.01, x + 0.03, y + 0.045, 4, 9, ("ochre", "teal", "neon_pink2", "ivory")[k // 6 % 4])
        if k % 2:
            for z in (2, 10):
                n.box(x - 0.012, y + 0.01, x + 0.02, y + 0.045, z, z + 1, "ivory")
    for sx in (-1, 1):                                         # tins in stacks, a slate, a lamp with its doors open
        for k in range(4):
            reel(n, sx * 2.15 + 0.02 * (k % 2), 0.35, 11 - (k == 3) * 2, k * 4, k * 4 + 2.6, 0.9)
        n.drum(sx * 2.3, -0.65, 1.4, 0, 24, "gunmetal")
        n.box(sx * 2.3 - 0.18, -0.8, sx * 2.3 + 0.18, -0.52, 22, 33, "umbra_black2")
        n.barrel(sx * 2.3, -0.55, -0.49, 4.4, 27, "fire_white")
        n.box(sx * 2.3 - 0.28, -0.52, sx * 2.3 - 0.22, -0.36, 22, 33, "umbra_black2")
        n.box(sx * 2.3 + 0.22, -0.52, sx * 2.3 + 0.28, -0.36, 22, 33, "umbra_black2")
    n.box(-0.35, 0.72, 0.3, 0.95, 0, 5, "ivory")
    n.box(-0.35, 0.62, 0.3, 0.72, 0, 8, "umbra_black2")
    for k in range(4):
        n.box(-0.33 + k * 0.17, 0.63, -0.25 + k * 0.17, 0.72, 7, 9, "ivory")
    return n.m


def warhammer():
    s = S["war"]
    n = bay("warhammer", "prow", 1.0, 22, 5)
    n.deck(s, ("ter_conc", "ter_conc2", "ter_conc2"))
    n.glass(s, 22)
    d, a = polar(n, 0, -0.45)
    n.on(d < 1.32, "ter_conc2", 6)
    n.on(d < 1.24, "umbra_black2", 7)
    cs = (("blue", "red"), ("ochre", "umbra_violet"), ("teal", "rust"), ("ivory", "ivory"))

    def pane(q, c):
        n.m.g[q, DECK + 7] = M[c]
    for k in range(12):                                        # petals, rounds between them, a ring, the heart
        t = math.radians(k * 30)
        u = n.X * math.cos(t) + (n.Y + 0.45) * math.sin(t)
        v = -n.X * math.sin(t) + (n.Y + 0.45) * math.cos(t)
        pane(((u - 0.62) / 0.24) ** 2 + (v / 0.105) ** 2 < 1, "blue" if k % 2 else "red")
        pane(((u - 0.62) / 0.13) ** 2 + (v / 0.05) ** 2 < 1, "teal_glow_dim" if k % 2 else "ochre")
        t += math.radians(15)
        x, y = math.cos(t) * 1.02, -0.45 + math.sin(t) * 1.02
        pane(n.spot(x, y, 0.15), "umbra_violet" if k % 2 else "leaf1")
        pane(n.spot(x, y, 0.07), "opt_yellow")
        x, y = math.cos(t) * 0.72, -0.45 + math.sin(t) * 0.72
        pane(n.spot(x, y, 0.07), "ivory")
    pane((d < 0.33) & (d > 0.24), "opt_yellow")
    pane((d < 0.2), "red")
    pane(d < 0.09, "ivory")
    for sx in (-1, 1):                                         # candles in tiers either side, a kneeler
        for k in range(3):
            y = 0.95 - k * 0.0
            n.box(sx * 1.75 - 0.3 + k * 0.0, 0.75 - k * 0.2, sx * 1.75 + 0.3, 1.2 - k * 0.2, 0, 4 + k * 4, "war_gun")
            for q in range(4):
                x = sx * 1.75 - 0.21 + q * 0.14
                h = 4 + (q * 3 + k) % 4
                n.drum(x, 1.1 - k * 0.2, 1.7, 4 + k * 4, 4 + k * 4 + h, "ivory")
                n.drum(x, 1.1 - k * 0.2, 0.8, 4 + k * 4 + h, 7 + k * 4 + h, "fire_yellow")
    return n.m


NOSES = {"dreadminer": dreadminer, "tender": tender, "monarch": monarch, "condor": condor, "warhammer": warhammer}


def _sides():
    """Desks for the wide bridges, a rail for the narrow ones, in the colours of what is ahead.
    None for the tender: her door is right by the wall."""
    out = {}
    tops = {"opt": ("opt_yellow2", "rusty"), "war": ("lamp_red_dim", "war_gun"), "hlx": ("cyan_dim", "helix_white2"), "atl": ("atlas_cream2", "ochre2"),
            "crv": ("corv_gold2", "blue2"), "umb": ("umbra_violet", "st_teal"), "tid": ("teal2", "copper"), "hal": ("gold2", "red2")}
    lit = {"opt": ("lamp_amber", "lamp_red", "ivory"), "war": ("lamp_red", "lamp_amber", "stencil"), "hlx": ("helix_glow", "helix_white"), "atl": ("lamp_amber", "lamp_green", "ivory"),
           "crv": ("lamp_amber", "lamp_green", "ivory"), "umb": ("umbra_seam", "ivory"), "tid": ("lamp_amber", "lamp_green"), "hal": ("lamp_amber", "ivory")}
    brand = {"dreadminer": "opt", "forge": "opt", "harrow": "war", "stevedore": "tid", "sojourn": "hal", "dray": "atl", "teamster": "atl",
             "dredger": "tid", "capstan": "tid", "dragline": "opt", "cauldron": "opt", "leviathan": "atl", "bastion": "opt", "monarch": "crv", "worldbreaker": "opt",
             "derrick": "opt", "clydesdale": "atl", "albatross": "hlx", "condor": "hlx", "seneschal": "crv", "palatine": "crv", "paragon": "crv",
             "poleaxe": "war", "culverin": "war", "nocturne": "umb", "cormorant": "umb"}
    for i, (k, b) in enumerate(brand.items()):
        out[k] = (b, 2.3, console(tops[b], lit[b], 40 + i + (i > 1)))
    out["warhammer"] = ("war", 2.3, shelf("wood_warm2", ("ivory", "red2", "gold", "war_gun"), 71, "lamp_red"))
    out["bombard"] = ("war", 2.3, shelf("wood_warm2", ("red2", "opt_yellow", "teal", "neon_pink2"), 72, "lamp_red"))
    return out


SIDES = _sides()
