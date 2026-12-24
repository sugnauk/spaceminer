"""Galaxy at Large: SHIP NOSES (5): the large ships and the capital ones.
Where there is more hull ahead of the bridge the bay is plated, not glazed.
See ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| dreadminer | the drives of her drill jaws, and the rock scanner in the bank that runs them |
| forge | a chandelier, laid out to be hung |
| tender | a turntable and the engine on it |
| harrow | base camp |
| stevedore | ten pins set up, a rack of balls |
| sojourn | the grand piano |
| dray | tulips by the row |
| teamster | an empty pool |
| dredger | gramophones |
| capstan | a koi pond |
| dragline | an ammonite as wide as a door |
| cauldron | spices |
| leviathan | the paddling pool |
| bastion | the castle, small, with a moat |
| monarch | two launch tubes worked by steam, the flight plot of her ten drones in the bank behind |
| worldbreaker | the cup, and everyone's scarves |
| derrick | the desert, and the water tower |
| clydesdale | turtles |
| albatross | the park |
| condor | film, miles of it |
| seneschal | teacups |
| palatine | the rack |
| paragon | a sculpture nobody will explain |
| warhammer | a rose window, lit from below |
| bombard | rockets by colour |
| poleaxe | the wood, in snow |
| culverin | the last hole |
| nocturne | the cards |
| cormorant | the hat |
"""
import math
import random

import numpy as np

import bow_works as P
import kit_station as K
import voxlib as V
from nose_kit import PAL, flush, tray
from ship_cabin import DECK, S, cushion
from ship_noses import bay
from ship_noses_hull import console, shelf
from ship_noses_small import lamp, polar

M = V.M
TAU = math.tau


def noise(n, seed):
    return np.random.RandomState(seed).rand(*n.X.shape)


def soil(n, q, z, edge="wood_warm"):
    """A raised bed."""
    n.m.g[q, DECK:DECK + z] = M[edge]
    n.m.g[K.erode(q, 2), DECK + z - 1] = M["ter_soil"]


def tree(n, x, y, r, high, seed, mats=("leaf1", "leaf2", "leaf3"), bloom=None):
    n.pipe([(x, y, 0), (x + 0.04, y - 0.02, high * 0.6), (x, y, high)], 2.6, "bark")
    n.bush([(x, y, high, (r, r * 0.8, r * 0.6)), (x - r / 50, y + 0.08, high - 3, (r * 0.6, r * 0.5, r * 0.4)), (x + r / 45, y - 0.05, high - 2, (r * 0.6, r * 0.5, r * 0.4))], seed, mats, 0.24, bloom)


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


def forge():
    s = S["opt"]
    n = bay("forge", "box", 1.7, 24, 9, True)
    n.deck(s, ("floor3", "dark", "opt_iron"))
    n.on(n.room & n.spot(0, -0.35, 1.85), "umbra_black2")
    n.glass(s, 26)
    cs = ("teal", "neon_pink2", "ochre", "blue", "oru_lilac", "leaf1", "rust")
    # rings of coloured drops, wider as they come down
    n.drum(0, -0.35, 5, 0, 30, "brass")
    n.ball(0, -0.35, 32, 4, "gold")
    for k, (r, z, m) in enumerate(((1.5, 9, 20), (1.05, 18, 14), (0.6, 26, 9))):
        for j in range(m):
            t = j * TAU / m + k * 0.2
            x, y = r * math.cos(t), -0.35 + r * 0.86 * math.sin(t)
            n.pipe([(0, -0.35, z + 2), (x * 0.6, -0.35 + (y + 0.35) * 0.6, z + 4), (x, y, z)], 0.8, "gold" if j % 2 else "brass")
            c = cs[(j + k * 2) % 7]
            n.drum(x, y, 1.2, z - 6, z - 1, c, 3)
            n.ball(x, y, z, (3, 3, 3), c)
            n.box(x - 0.02, y + 0.05, x + 0.02, y + 0.1, z, z + 2, "ivory")
    for sx in (-1, 1):                                         # floats in crates of straw, one lit bowl each side
        n.box(sx * 2.75 - 0.6, 0.2, sx * 2.75 + 0.6, 1.1, 0, 10, "wood_warm")
        n.box(sx * 2.75 - 0.54, 0.26, sx * 2.75 + 0.54, 1.04, 9, 11, "ochre2")
        for k in range(6):
            n.ball(sx * 2.75 - 0.36 + (k % 3) * 0.36, 0.44 + (k // 3) * 0.4, 13, 5, cs[(k + (sx > 0) * 3) % 7])
            n.ball(sx * 2.75 - 0.41 + (k % 3) * 0.36, 0.42 + (k // 3) * 0.4, 16, 1.4, "ivory")
        n.drum(sx * 2.6, -0.85, 9, 0, 5, "gunmetal")
        n.drum(sx * 2.6, -0.85, 4, 5, 13, cs[2 if sx < 0 else 0], 13)
        n.drum(sx * 2.6, -0.85, 9, 11, 13.4, "fire_yellow")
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


def harrow():
    s = S["war"]
    n = bay("harrow", "prow", 1.6, 24, 9, True)
    n.deck(s, ("st_slate", "st_slate", "war_gun2"))
    r = noise(n, 8)
    snow = n.room & (n.Y < 0.95 + 0.12 * np.sin(n.X * 3))
    n.on(snow, "helix_white2", 2)
    n.on(snow & (r > 0.8), "ivory", 2)
    n.glass(s, 22)
    gx, gy, gz = n.m._grid()

    def tent(x, y, w, l, h, c, c2):
        u, v, z = np.abs(gx - n.x(x)) / 32, (n.y(y) - gy) / 32, gz - DECK - 2
        roof = h * (1 - (u / w) ** 1.6) * np.where(np.abs(v) < l, 1, 0)
        n.m.fill((z >= 0) & (z < roof) & (u < w), c)
        n.m.fill((z >= 0) & (z >= roof - 2) & (z < roof) & (u < w) & (np.mod(v + 5, 0.4) < 0.06), c2)
        n.m.fill((u < w * 0.36 * (1 - z / h)) & (np.abs(v - l) < 0.05) & (z >= 0) & (z < h * 0.8), "window")
    tent(-2.0, -0.45, 0.85, 0.75, 25, "rust", "ochre")
    tent(2.0, -0.45, 0.85, 0.75, 25, "teal2", "ivory")
    tent(0, -1.05, 0.62, 0.5, 20, "opt_yellow", "gunmetal")
    n.drum(0, 0.1, 11, 2, 5, "st_ash")                         # stove, pot, and boxes to sit on
    n.drum(0, 0.1, 7, 5, 8, "ember")
    n.drum(0, 0.1, 6, 8, 14, "bare_metal")
    n.drum(0, 0.1, 5, 13, 14.5, "rusty")
    for x, y, c in ((-0.62, 0.05, "red2"), (0.62, 0.05, "blue2"), (-0.35, 0.62, "ochre2")):
        n.box(x - 0.18, y - 0.13, x + 0.18, y + 0.13, 2, 9, c)
    n.coil(-3.2, 0.55, 9, 2, 3, ("neon_pink2", "ivory"))
    n.coil(-2.55, 0.85, 7, 2, 2, ("teal", "ochre"))
    for k in range(4):                                         # axes in the snow, flags on a line, oxygen
        x = 2.7 + k * 0.24
        n.pipe([(x, 0.7, 2), (x + 0.05, 0.62, 17)], 0.9, "ochre" if k % 2 else "red2")
        n.pipe([(x - 0.08, 0.6, 17), (x + 0.16, 0.6, 16)], 0.9, "bare_metal")
    for k in range(23):
        t = k / 22.0
        x, z = -2.8 + 5.6 * t, 33 - 9 * math.sin(math.pi * ((t * 2) % 1.0))
        n.box(x - 0.07, -1.55, x + 0.07, -1.5, z - 5, z, ("blue2", "ivory", "red2", "leaf1", "ochre")[k % 5])
    for x in (3.4, 3.62):
        n.drum(x, 0.05, 3.4, 2, 16, "opt_yellow")
        n.drum(x, 0.05, 1.6, 16, 19, "bare_metal")
    return n.m


def stevedore():
    s = S["tid"]
    n = bay("stevedore", "bow", 1.5, 26, 9, True)
    n.deck(s, ("teal2", "gunmetal2", "teal2"))
    ln = n.room & (np.abs(n.X) < 1.35)
    b = np.floor(n.X * 32).astype(int) // 5
    n.on(ln, "wood_warm")
    n.on(ln & (b % 3 == 0), "ochre2")
    n.on(ln & (np.mod(np.floor(n.X * 32), 5) == 0), "wood_warm2")
    n.on(n.room & (np.abs(np.abs(n.X) - 1.47) < 0.12), "umbra_black2")
    n.glass(s, 26)
    for row in range(4):
        for k in range(4 - row):
            x, y = (k - (3 - row) / 2.0) * 0.56, -1.35 + row * 0.42
            n.drum(x, y, 3.2, 0, 5, "ivory", 5)
            n.drum(x, y, 5, 5, 13, "ivory", 2.6)
            n.drum(x, y, 2.5, 13, 18, "red2")
            n.drum(x, y, 2.4, 15, 16, "ivory")
            n.ball(x, y, 20, (3.6, 3.6, 4), "ivory")
    cs = ("red2", "blue2", "teal", "neon_pink2", "ochre", "umbra_violet", "leaf2", "rust", "ivory", "umbra_black2")
    for sx in (-1, 1):
        for row in range(3):
            y, z = 0.45 - row * 0.5, 4 + row * 6
            n.box(sx * 2.75 - 0.95, y - 0.24, sx * 2.75 + 0.95, y + 0.24, 0, z, "wood_warm2")
            n.box(sx * 2.75 - 0.95, y + 0.2, sx * 2.75 + 0.95, y + 0.25, z - 1, z + 2, "copper")
            for k in range(5):
                x = sx * 2.75 - 0.74 + k * 0.37
                if abs(x) < n.half(y) - 0.5:
                    n.ball(x, y - 0.02, z + 5, 5.4, cs[(k * 3 + row + (sx > 0) * 5) % 10])
                    for q in ((-0.03, 0.02), (0.03, 0.02), (0.0, 0.08)):
                        n.box(x + q[0] - 0.012, y + q[1] - 0.012, x + q[0] + 0.02, y + q[1] + 0.02, z + 8, z + 11, "dark")
        for k in range(3):                                     # shoes, in pairs
            for q in (-0.07, 0.07):
                n.box(sx * 2.5 - 0.5 + k * 0.45 + q - 0.05, 1.0, sx * 2.5 - 0.5 + k * 0.45 + q + 0.05, 1.28, 0, 4, ("red2", "ivory2", "blue2")[k])
    n.ball(0.1, 0.62, 6, 6, "blue2")
    return n.m


def sojourn():
    s = S["hal"]
    n = bay("sojourn", "bow", 1.4, 22, 7)
    n.deck(s, ("ivory2", "gold2", "ivory"))
    n.on(n.room & ((np.floor(n.X * 2) + np.floor(n.Y * 2)) % 2 == 0), "umbra_black2")
    n.on(n.spot(0, -0.35, 1.45), "red2")
    n.on(n.spot(0, -0.35, 1.45) & ~n.spot(0, -0.35, 1.36), "gold2")
    n.glass(s, 22)
    # the lid's curve: straight down the bass side, waisted on the treble
    y = n.Y + 0.35
    right = 0.72 - 0.62 * np.clip((0.35 - y) / 1.3, 0, 1) ** 1.5 + 0.07 * np.sin(y * 4)
    body = (n.X > -0.75) & (n.X < right) & (y > -1.05) & (y < 0.42)
    n.m.g[body, DECK + 10:DECK + 18] = M["umbra_black2"]
    inner = K.erode(body, 3) & (y < 0.2)
    n.m.g[inner, DECK + 14:DECK + 18] = 0
    n.m.g[inner, DECK + 14] = M["gold"]
    n.m.g[inner & (np.mod(np.floor(n.X * 32 + y * 6), 3) == 0), DECK + 15] = M["ivory2"]
    n.m.g[inner & (np.abs(y + 0.1 + n.X * 0.3) < 0.05), DECK + 15] = M["red2"]
    n.pipe([(0.55, -0.35, 17), (0.4, -0.5, 30)], 0.9, "umbra_black2")   # the lid, propped on the far side
    lid = (n.X > -0.8) & (n.X < -0.72) & body
    for k in range(18):
        n.box(-0.8 + k * 0.012, -1.35, -0.74 + k * 0.012, 0.0, 17 + k, 18 + k, "umbra_black2")
    n.box(-0.78, 0.05, 0.76, 0.32, 10, 14, "umbra_black2")
    n.box(-0.7, 0.12, 0.68, 0.32, 13, 15, "ivory")
    for k in range(20):
        if k % 7 not in (2, 6):
            n.box(-0.67 + k * 0.068, 0.12, -0.635 + k * 0.068, 0.24, 14, 16, "umbra_black2")
    n.box(-0.22, -0.02, 0.22, 0.04, 17, 23, "ivory")
    for x, yy in ((-0.65, 0.0), (0.62, 0.0), (-0.5, -1.2)):
        n.drum(x, yy, 2, 0, 10, "umbra_black2")
    n.box(-0.4, 0.5, 0.4, 0.75, 7, 10, "umbra_black2")
    n.box(-0.37, 0.52, 0.37, 0.73, 10, 11.5, "red2")
    for sx in (-1, 1):                                         # palms in brass, a settee each side
        n.drum(sx * 1.95, -0.7, 8, 0, 11, "brass", 9)
        n.pipe([(sx * 1.95, -0.7, 10), (sx * 1.93, -0.72, 24)], 1.8, "bark")
        for k in range(9):
            t = k * TAU / 9
            n.pipe([(sx * 1.93, -0.72, 25), (sx * 1.93 + 0.3 * math.cos(t), -0.72 + 0.26 * math.sin(t), 30), (sx * 1.93 + 0.56 * math.cos(t), -0.72 + 0.46 * math.sin(t), 24)], 1.5, "leaf2" if k % 2 else "leaf1")
        n.box(sx * 2.4 - 0.4, 0.35, sx * 2.4 + 0.4, 0.95, 0, 7, "wood_warm2")
        cushion(n.m, n.x(sx * 2.4 - 0.38), n.y(0.92), n.x(sx * 2.4 + 0.38), n.y(0.5), DECK + 7, DECK + 11, "red2", "gold2")
        cushion(n.m, n.x(sx * 2.4 - 0.4), n.y(0.52), n.x(sx * 2.4 + 0.4), n.y(0.32), DECK + 7, DECK + 18, "red2", "gold2")
    return n.m


def dray():
    s = S["atl"]
    n = bay("dray", "box", 1.7, 24, 9)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("wood_warm2", "bark"), "bark2", 8)
    n.glass(s, 24)
    r = noise(n, 14)
    cs = ("red", "opt_yellow", "neon_pink", "ivory", "umbra_violet", "rust", "red2")
    for k, c in enumerate(cs):                                 # one colour a row, furthest highest
        y = 0.72 - k * 0.36
        w = min(n.half(y - 0.15), n.half(y)) - 0.42
        z = 5 + k * 2
        q = (np.abs(n.X) < w) & (np.abs(n.Y - y) < 0.15)
        if k < 2:
            q &= np.abs(n.X) > 1.5 - k * 0.3
        soil(n, q, z)
        for i in range(int(w * 2 / 0.13)):
            x = -w + 0.1 + i * 0.13
            if k < 2 and abs(x) < 1.6 - k * 0.3:
                continue
            j = 0.05 * math.sin(i * 2.4 + k)
            hh = 7 + (i * 5 + k * 3) % 4
            n.drum(x, y + j, 0.7, z, z + hh, "leaf1")
            n.box(x - 0.045, y + j - 0.01, x + 0.045, y + j + 0.02, z, z + 4, "leaf2")
            n.ball(x, y + j, z + hh + 2, (2.0, 2.0, 2.7), c)
    for sx in (-1, 1):                                         # cans, a barrow of what's been cut
        n.drum(sx * 1.0, 0.75, 5, 0, 9, "teal2")
        n.pipe([(sx * 1.0 + 0.14, 0.75, 4), (sx * 1.0 + 0.36, 0.7, 11)], 1.1, "teal2")
        n.box(sx * 3.2 - 0.4, 1.15, sx * 3.2 + 0.4, 1.6, 3, 10, "atlas_green2")
        for k in range(12):
            n.ball(sx * 3.2 - 0.3 + (k % 6) * 0.12, 1.25 + (k // 6) * 0.2, 12, 2.4, cs[(k * 3) % 7])
    return n.m


def teamster():
    s = S["atl"]
    n = bay("teamster", "step", 1.2, 24, 9)
    n.deck(s, ("ter_conc", "ter_conc2", "ter_conc2"))
    n.glass(s, 24)
    # the pool: a kidney, tiled at the lip, drained
    X, Y = n.X, n.Y + 0.35
    f = np.minimum(np.hypot((X + 1.05) / 1.75, Y / 1.12), np.hypot((X - 1.35) / 1.45, (Y - 0.05) / 1.0))
    f = np.minimum(f, np.hypot(X / 1.6, (Y + 0.12) / 0.85))
    lip = f < 1.1
    n.m.g[lip, DECK:DECK + 14] = M["ter_conc"]
    n.m.g[lip & (f > 1.02), DECK + 13:DECK + 15] = M["ivory"]
    deep = np.clip((1.0 - f) * 24, 0, 13).astype(int)
    tile = (np.mod(np.floor(X * 32), 4) == 0) | (np.mod(np.floor(Y * 32), 4) == 0)
    for i, j in zip(*np.nonzero(f < 1.0)):
        z = 13 - deep[i, j]
        n.m.g[i, j, DECK + z:DECK + 15] = 0
        c = "blue2" if deep[i, j] < 2 else ("st_haze2" if deep[i, j] < 12 else "helix_white2")
        if deep[i, j] < 2 and tile[i, j]:
            c = "ivory"
        n.m.g[i, j, DECK + max(z - 1, 0)] = M[c]
    for x0, y0, a in ((-1.6, -0.6, 0.4), (0.4, -0.1, -0.5), (1.3, -0.5, 0.2)):   # where the wheels go
        for k in range(24):
            x, y = x0 + k * 0.035, y0 + a * math.sin(k * 0.13)
            i, j = int(n.x(x) + n.m.sx / 2), int(n.y(y) + n.m.sy / 2)
            z = max(12 - int(deep[i, j]), 0)
            n.m.g[i:i + 2, j, DECK + z] = M["st_slate"]
    for sx in (-1, 1):                                         # the ladder nobody took out; boards stood against the rail
        n.pipe([(sx * 0.14 - 0.9, 0.95, 14), (sx * 0.14 - 0.9, 0.9, 21), (sx * 0.14 - 0.9, 0.62, 21), (sx * 0.14 - 0.9, 0.6, 10)], 0.9, "bare_metal")
        for k, c in enumerate(("red2", "teal", "opt_yellow", "neon_pink2")):
            x = sx * (2.55 + k * 0.32)
            n.box(x - 0.11, 0.92, x + 0.11, 0.98, 1, 25, c)
            n.box(x - 0.06, 0.97, x + 0.06, 1.0, 6, 19, ("ivory", "umbra_black2")[k % 2])
            for z in (5, 20):
                n.box(x - 0.13, 0.98, x + 0.13, 1.04, z, z + 2, "bare_metal")
        n.box(min(sx * 2.4, sx * 3.7), 0.86, max(sx * 2.4, sx * 3.7), 0.91, 14, 16, "atlas_green")
    n.drum(1.0, 0.98, 4, 14, 20, "red2")
    return n.m


def dredger():
    s = S["tid"]
    n = bay("dredger", "bow", 1.4, 26, 9, True)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("wood_warm2", "bark"), "bark2", 8, False)
    for x, a, b in ((-2.3, "red2", "ochre"), (2.3, "blue2", "ivory2"), (0, "fabric_rust", "teal2")):
        q = (np.abs(n.X - x) < 1.0) & (np.abs(n.Y + 0.3) < 1.05) & n.room
        n.on(q, a)
        n.on(q & ((np.abs(np.abs(n.X - x) - 0.85) < 0.04) | (np.abs(np.abs(n.Y + 0.3) - 0.9) < 0.04)), b)
        n.on(q & (np.abs(np.abs(n.X - x) * 1.2 + np.abs(n.Y + 0.3) - 0.5) < 0.05), b)
    n.glass(s, 26)

    def horn(x, y, w, c, c2, k):
        n.box(x - 0.34 * k, y - 0.3 * k, x + 0.34 * k, y + 0.3 * k, 0, 13 * k, "wood_warm2")
        n.box(x - 0.37 * k, y - 0.33 * k, x + 0.37 * k, y + 0.33 * k, 12 * k, 14 * k, "wood_warm")
        n.drum(x, y + 0.02, 8 * k, 14 * k, 15 * k + 0.6, "umbra_black2")
        n.drum(x, y + 0.02, 2.6 * k, 15 * k, 16 * k + 0.6, "red2")
        # the bell: a flower turned up to the room, dark down its throat
        n.pipe([(x, y - 0.25 * k, 15 * k), (x, y - 0.3 * k, 20 * k), (x, y - 0.1 * k, 21 * k)], 2.2 * k, "brass")
        m = int(14 * k)
        for q in range(m):
            cy = y - 0.1 * k + q * 0.02
            t = q / (m - 1.0)
            d, a = polar(n, x, cy)
            r = w * (0.2 + 0.8 * t ** 1.4) * (1 + 0.08 * np.cos(np.radians(a * 8)) * t) / 32
            z = DECK + int(21 * k) + q
            n.m.g[d < r, z] = M["dark" if t < 0.3 else (c2 if t < 0.6 else c)]
            n.m.g[(d < r) & (np.cos(np.radians(a * 8)) < -0.75) & (t >= 0.3), z] = M[c2]
            n.m.g[d < r - 3.0 / 32, z] = 0
        n.m.g[polar(n, x, y - 0.1 * k)[0] < w * 0.3 / 32, DECK + int(21 * k)] = M["dark"]
    horn(0, -0.45, 23, "gold", "brass", 1.0)
    horn(-2.2, -0.5, 20, "copper", "rusty", 0.85)
    horn(2.2, -0.5, 20, "red2", "red_dark", 0.85)
    for sx in (-1, 1):                                         # clocks stopped at different times, records
        x = sx * 3.35
        n.box(x - 0.2, 0.0, x + 0.2, 0.32, 0, 35, "bark")
        n.box(x - 0.24, -0.04, x + 0.24, 0.36, 34, 37, "wood_warm2")
        n.barrel(x, 0.3, 0.35, 5, 28, "ivory")
        n.box(x - 0.01, 0.34, x + 0.02, 0.38, 28, 32, "dark")
        n.box(x if sx > 0 else x - 0.09, 0.34, x + 0.09 if sx > 0 else x, 0.38, 27.5, 28.6, "dark")
        n.box(x - 0.1, 0.3, x + 0.1, 0.34, 6, 21, "dark")
        n.barrel(x, 0.33, 0.37, 2.4, 10, "gold")
        for k in range(6):
            n.box(sx * 1.35 - 0.24, 0.72 + k * 0.07, sx * 1.35 + 0.24, 0.755 + k * 0.07, 0, 14, ("red2", "ivory2", "teal2", "ochre", "blue2", "bark")[k])
    return n.m


def fish(n, x, y, t, z, c, c2, k=1.0):
    dx, dy = math.cos(t), math.sin(t)
    for q in range(int(17 * k)):
        u = q / (17.0 * k)
        w = 3.2 * k * math.sin(math.pi * min(u * 1.25 + 0.1, 1.0)) + 0.4
        px, py = x + dx * (0.5 - u) * 0.6 * k - dy * 0.05 * math.sin(u * 5), y + dy * (0.5 - u) * 0.6 * k + dx * 0.05 * math.sin(u * 5)
        n.drum(px, py, w, z, z + 1, c2 if (q // 3) % 3 == 1 else c)
    for s in (-1, 1):
        px, py = x - dx * 0.3 * k, y - dy * 0.3 * k
        n.pipe([(px, py, z + 0.4), (px - dx * 0.12 * k - dy * 0.08 * s, py - dy * 0.12 * k + dx * 0.08 * s, z + 0.4)], 1.0, c)


def pond(n, d, water="st_teal2", rim=("rock2", "rock3"), high=9, seed=3):
    """A pool edged in stone: d under 1 is rim, under 0.86 water."""
    r = noise(n, seed)
    n.m.g[d < 1, DECK:DECK + high] = M[rim[0]]
    n.m.g[(d < 1) & (np.kron(r[::5, ::5], np.ones((5, 5)))[:d.shape[0], :d.shape[1]] > 0.5), DECK + high - 1:DECK + high + 1] = M[rim[1]]
    w = d < 0.86
    n.m.g[w, DECK + high - 3:DECK + high + 2] = 0
    n.m.g[w, DECK + high - 3] = M[water]
    return w, high - 2


def capstan():
    s = S["tid"]
    n = bay("capstan", "bow", 1.3, 22, 7)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("bark", "wood_warm2"), "bark2", 7)
    n.glass(s, 22)
    d = np.hypot(n.X / 2.45, (n.Y + 0.4) / 1.3) + 0.05 * np.sin(np.arctan2(n.Y + 0.4, n.X) * 5)
    w, z = pond(n, d)
    n.m.g[w & (np.abs(np.mod(d * 6 + 0.3 * np.sin(n.X * 5), 1)) < 0.05), DECK + z - 1] = M["st_haze2"]
    for x, y, t, c, c2, k in ((-1.2, -0.6, 0.4, "rust", "ivory", 1.5), (0.5, -0.75, 2.9, "ivory", "red2", 1.5), (1.3, -0.15, -0.8, "opt_yellow", "opt_yellow", 1.3), (-0.45, 0.05, 3.5, "ivory", "rust", 1.3), (-1.5, 0.05, 1.3, "st_ink", "ivory2", 1.1)):
        fish(n, x, y, t, z, c, c2, k)
    for x, y, r in ((-1.75, -0.35, 7), (1.7, -0.6, 8), (0.15, -1.3, 7), (0.75, 0.2, 5)):
        q = n.spot(x, y, r / 32) & ~((np.abs(n.Y - y) < 0.03) & (n.X > x))
        n.m.g[q, DECK + z] = M["leaf1"]
    for x, y in ((1.72, -0.62), (0.15, -1.3)):
        n.drum(x, y, 1.5, z + 1, z + 3, "neon_pink2", 3.4)
        n.drum(x, y, 1, z + 2, z + 4, "opt_yellow")
    # the bridge over one end
    gx, gy, gz = n.m._grid()
    for k in range(46):
        x = -0.72 + k * 1.44 / 45
        h = 14 + 7 * math.sin(math.pi * k / 45)
        n.box(x - 0.02, 0.32, x + 0.03, 0.78, h - 2, h, "red2" if k % 4 else "red_dark")
        for y in (0.32, 0.76):
            n.box(x - 0.02, y, x + 0.03, y + 0.04, h + 5, h + 7, "red2")
            if k % 11 == 0:
                n.box(x - 0.03, y, x + 0.04, y + 0.05, 0, h + 8, "red2")
    for sx in (-1, 1):
        n.box(sx * 2.4 - 0.16, 0.7, sx * 2.4 + 0.16, 1.0, 0, 5, "st_ash")
        n.box(sx * 2.4 - 0.12, 0.73, sx * 2.4 + 0.12, 0.97, 5, 13, "window")
        n.box(sx * 2.4 - 0.2, 0.66, sx * 2.4 + 0.2, 1.04, 13, 16, "st_ash")
    n.bush([(-2.35, 0.2, 5, (7, 8, 7)), (2.35, 0.2, 5, (7, 8, 7)), (-1.6, -1.5, 5, (9, 6, 7)), (1.55, -1.5, 5, (9, 6, 7))], 6, ("pine1", "leaf2", "pine2"), 0.25, "oru_lilac")
    return n.m


def dragline():
    s = S["opt"]
    n = bay("dragline", "box", 1.7, 24, 9)
    n.deck(s, ("ter_dust", "ter_dust", "opt_iron"))
    r = noise(n, 12)
    n.on(n.room & (r > 0.7), "ter_sand")
    n.on(n.room & (r > 0.95), "ter_dirt")
    n.glass(s, 24)
    n.box(-1.75, -1.7, 1.75, 0.5, 0, 6, "wood_warm2")          # the slab, chocked up; the coil coming out of it
    slab = (np.abs(n.X) < 1.68) & (n.Y > -1.63) & (n.Y < 0.43)
    n.m.g[slab, DECK + 6:DECK + 10] = M["rock3"]
    n.m.g[slab & (r > 0.7), DECK + 9] = M["rock4"]
    d, a = polar(n, 0.05, -0.62)
    lnr = np.log(np.maximum(d, 0.02) / 1.02) / 0.19            # turns in from the mouth
    t = np.radians(a) / TAU
    f = np.mod(-lnr * 0.19 / 0.62 - t, 1.0)
    turn = d * 1.0
    shell = d < 0.98 * np.exp(-0.0 * t) * (0.86 + 0.14 * t)
    prof = np.sin(np.pi * f)
    h = np.where(shell, 3 + np.floor(8 * np.sqrt(np.clip(prof, 0, 1)) * (0.45 + d * 0.6)), 0).astype(int)
    rib = np.mod(a / 360 * 34 + f * 1.1, 1) < 0.34
    for i, j in zip(*np.nonzero(shell)):
        n.m.g[i, j, DECK + 9:DECK + 10 + h[i, j]] = M["rusty" if f[i, j] < 0.1 or f[i, j] > 0.9 else ("ochre2" if rib[i, j] else "fabric_oat")]
    for x, y, q in ((-1.3, -1.25, 0.24), (1.32, 0.05, 0.22), (1.25, -1.3, 0.17)):   # three small ones that came with it
        dd, aa = polar(n, x, y)
        g = np.mod(dd / q * 2.2 - aa / 360, 1)
        n.m.g[(dd < q) & (g > 0.25), DECK + 9:DECK + 13] = M["fabric_oat2"]
    for sx in (-1, 1):                                         # lamps on stands, trays, brushes, plaster
        n.drum(sx * 2.15, -1.05, 1.4, 0, 27, "gunmetal")
        n.box(sx * 2.15 - 0.17, -1.12, sx * 2.15 + 0.17, -0.95, 25, 32, "opt_yellow")
        n.box(sx * 2.15 - 0.13, -0.96, sx * 2.15 + 0.13, -0.92, 26, 31, "lamp_white")
        n.box(sx * 2.85 - 0.6, 0.15, sx * 2.85 + 0.6, 0.95, 0, 11, "wood_warm2")
        n.box(sx * 2.85 - 0.63, 0.12, sx * 2.85 + 0.63, 0.98, 10, 12, "wood_warm")
    for k in range(8):
        n.ball(-3.3 + (k % 4) * 0.3, 0.38 + (k // 4) * 0.35, 13, (3.5, 2.6, 2), ("fabric_oat", "rock4", "ochre2", "ivory2")[(k * 3) % 4])
        n.box(-3.38 + (k % 4) * 0.3, 0.49 + (k // 4) * 0.35, -3.24 + (k % 4) * 0.3, 0.52 + (k // 4) * 0.35, 12, 13, "ivory")
    for k, c in enumerate(("red2", "wood_warm", "teal2", "ochre")):
        n.pipe([(2.42 + k * 0.2, 0.35, 13), (2.46 + k * 0.2, 0.62, 13)], 0.9, c)
        n.box(2.42 + k * 0.2, 0.62, 2.52 + k * 0.2, 0.74, 12, 14, "fabric_oat")
    n.drum(3.3, 0.55, 5, 12, 19, "ivory")
    n.pipe([(-1.0, 0.78, 2), (-0.55, 0.85, 2)], 1.1, "wood_warm")
    n.pipe([(-1.1, 0.68, 2), (-0.98, 0.88, 2)], 1.4, "gunmetal")
    return n.m


def cauldron():
    s = S["opt"]
    n = bay("cauldron", "box", 1.7, 24, 9)
    n.deck(s, ("rusty", "bark2", "opt_iron"))
    u = np.floor(n.X * 3).astype(int) + np.floor(n.Y * 3).astype(int)
    n.on(n.room & (u % 2 == 0), "ochre2")
    n.on(n.room & (u % 4 == 1), "teal2")
    n.glass(s, 24)
    cs = ("red", "ochre", "rust", "opt_yellow", "leaf2", "bark", "red2", "fire_orange", "ivory2", "ember", "ter_grass3", "oru_plum2")
    i = 0
    for row, (y, z, w) in enumerate(((0.35, 6, 3.75), (-0.42, 12, 3.4), (-1.2, 18, 2.75))):   # sacks on steps, a hill in each
        n.box(-w, y - 0.38, w, y + 0.38, 0, z, "wood_warm2")
        n.box(-w, y + 0.34, w, y + 0.4, z - 2, z, "wood_warm")
        m = int(w * 2 / 0.68)
        for k in range(m):
            x = (k - (m - 1) / 2.0) * 0.68
            c = cs[(i * 5) % 12]
            i += 1
            n.drum(x, y, 9.5, z, z + 6, "fabric_oat", 10)
            n.drum(x, y, 10.6, z + 5, z + 7.5, "fabric_oat2")
            n.drum(x, y, 9, z + 6, z + 14, c, 0.6)
            if (i % 3) == 0:
                n.pipe([(x + 0.08, y + 0.05, z + 9), (x + 0.2, y - 0.08, z + 15)], 1, "wood_warm")
    for sx in (-1, 1):                                         # strings of chilies off the corner posts, a scale
        n.drum(sx * 3.05, -1.35, 1.6, 0, 36, "wood_warm2")
        for k in range(18):
            t = k * 1.9
            n.ball(sx * 3.05 + 0.1 * math.cos(t), -1.25 + 0.08 * math.sin(t), 32 - k * 1.3, (1.6, 1.6, 2.6), "red" if k % 3 else "red2")
        n.drum(sx * 2.4, 1.2, 8, 0, 9, "copper", 9)
        n.drum(sx * 2.4, 1.2, 7.4, 8, 9.6, "ember" if sx < 0 else "ochre")
    return n.m


def leviathan():
    s = S["atl"]
    n = bay("leviathan", "bow", 1.4, 26, 9, True)
    n.deck(s, ("ivory2", "teal2", "ivory"))
    n.on(n.room & ((np.mod(np.floor(n.X * 32), 8) == 0) | (np.mod(np.floor(n.Y * 32), 8) == 0)), "st_haze2")
    n.glass(s, 26)
    d = np.maximum(np.hypot((n.X + 0.35) / 2.6, (n.Y + 0.35) / 1.25), 0)
    n.m.g[d < 1.0, DECK:DECK + 9] = M["ivory"]
    n.m.g[(d < 1.0) & (d > 0.93), DECK + 8:DECK + 10] = M["blue2"]
    n.m.g[(d < 1.0) & (d > 0.93) & (np.mod(np.arctan2(n.Y + 0.35, n.X + 0.35) * 14, 1) < 0.5), DECK + 8:DECK + 10] = M["ivory"]
    w = d < 0.9
    n.m.g[w, DECK + 6:DECK + 10] = 0
    n.m.g[w, DECK + 6] = M["jet_blue"]
    n.m.g[w & (np.abs(np.sin(n.X * 6 + 2 * np.sin(n.Y * 5)) + np.sin(n.Y * 9)) < 0.13), DECK + 6] = M["ivory"]
    # the duck
    n.ball(-0.9, -0.5, 13, (17, 13, 9), "opt_yellow")
    n.ball(-0.55, -0.42, 25, 8.5, "opt_yellow")
    n.box(-0.36, -0.35, -0.2, -0.13, 22, 25, "rust")
    n.ball(-0.45, -0.2, 27, 1.7, "dark")
    n.pipe([(-1.35, -0.5, 16), (-1.5, -0.55, 21)], 3, "opt_yellow")
    n.ball(0.75, 0.05, 11, 8, "ivory")                         # a ball in its colours, a ring, small ducks
    d2, a2 = polar(n, 0.75, 0.05)
    for k, c in enumerate(("red2", "blue2", "opt_yellow")):
        q = (d2 < 0.27) & (np.floor(a2 / 60) == k * 2)
        for i, j in zip(*np.nonzero(q)):
            col = np.nonzero(n.m.g[i, j])[0]
            n.m.g[i, j, col[-1]] = M[c]
    gx, gy, gz = n.m._grid()
    q = np.hypot(np.hypot(gx - n.x(0.55), gy - n.y(-0.85)) - 9, gz - DECK - 9) < 3.6
    n.m.fill(q, "neon_pink2")
    n.m.fill(q & (np.mod(np.arctan2(gy - n.y(-0.85), gx - n.x(0.55)) * 3 / math.pi, 1) < 0.5), "ivory")
    for x, y in ((-0.1, 0.3), (0.1, 0.42), (-1.9, -0.15)):
        n.ball(x, y, 8.5, (4, 3, 2.6), "opt_yellow")
        n.ball(x + 0.08, y, 12, 2, "opt_yellow")
        n.box(x + 0.13, y - 0.02, x + 0.18, y + 0.03, 11, 12, "rust")
    # a small slide, whale-shaped once
    for k in range(20):
        t = k / 19.0
        n.box(2.9 - t * 1.0, -0.75, 2.97 - t * 1.0, -0.35, 26 - 18 * t ** 0.8 - 1, 27 - 18 * t ** 0.8, "red2")
        for y in (-0.8, -0.35):
            n.box(2.9 - t * 1.0, y, 2.97 - t * 1.0, y + 0.05, 26 - 18 * t ** 0.8, 30 - 18 * t ** 0.8, "ivory")
    for k in range(5):
        n.box(3.0, -0.78, 3.12 + (4 - k) * 0.08, -0.32, k * 5, k * 5 + 4, "teal2")
    for sx in (-1, 1):
        for k in range(3):
            n.box(sx * 2.9 - 0.5 + k * 0.34, 0.85, sx * 2.9 - 0.24 + k * 0.34, 1.3, 0, 4 + k, ("teal2", "red2", "ochre")[k])
            n.box(sx * 2.9 - 0.5 + k * 0.34, 1.0, sx * 2.9 - 0.24 + k * 0.34, 1.08, 1, 5 + k, "ivory")
    return n.m


def bastion():
    s = S["opt"]
    n = bay("bastion", "step", 1.2, 24, 9, True)
    n.deck(s, ("st_ash", "st_ink", "st_slate"))
    n.glass(s, 24)
    X, Y = n.X, n.Y + 0.45
    # moat and green, then curtain wall, towers, keep
    d = np.maximum(np.abs(X) / 2.3, np.abs(Y) / 1.25)
    r = np.hypot(np.maximum(np.abs(X) - 1.9, 0), np.maximum(np.abs(Y) - 0.85, 0))
    n.on(r < 0.62, "wood_warm2", 6)
    n.on(r < 0.55, "ter_grass3", 7)
    n.m.g[(r < 0.34), DECK + 5:DECK + 7] = 0
    n.m.g[(r < 0.34), DECK + 5] = M["st_teal2"]
    n.m.g[(r < 0.34) & (np.abs(np.mod(r, 0.12) - 0.06) < 0.01), DECK + 5] = M["st_haze2"]
    n.on((np.abs(X) < 1.8) & (np.abs(Y) < 0.75), "ter_grass1", 8)

    def tower(x, y, w, h, roof=None, base=6):
        n.drum(x, y - 0.45, w, base, h, "ter_conc")
        n.drum(x, y - 0.45, w + 1.2, h, h + 2, "ter_conc2")
        for k in range(8):
            t = k * TAU / 8
            n.drum(x + math.cos(t) * w / 32, y - 0.45 + math.sin(t) * w / 32, 1.3, h + 2, h + 4, "ter_conc2")
        n.box(x - 0.03, y - 0.45 + w / 32 - 0.03, x + 0.03, y - 0.45 + w / 32 + 0.02, h - 8, h - 4, "window")
        if roof:
            n.drum(x, y - 0.45, w, h + 2, h + 11, roof, 0.5)
    for (x0, y0), (x1, y1) in (((-1.65, -0.62), (1.65, -0.62)), ((-1.65, 0.62), (1.65, 0.62)), ((-1.65, -0.62), (-1.65, 0.62)), ((1.65, -0.62), (1.65, 0.62))):
        q = (X > min(x0, x1) - 0.08) & (X < max(x0, x1) + 0.08) & (Y > min(y0, y1) - 0.08) & (Y < max(y0, y1) + 0.08)
        n.m.g[q, DECK + 6:DECK + 16] = M["ter_conc"]
        n.m.g[q & (np.mod(np.floor(X * 32) + np.floor(Y * 32), 6) < 3), DECK + 16:DECK + 18] = M["ter_conc2"]
    for x in (-1.65, 1.65):
        for y in (-0.62, 0.62):
            tower(x, y, 7, 20, "red2" if x * y > 0 else "blue2")
    n.box(-0.55, -0.85, 0.55, -0.3, 8, 25, "ter_conc")
    n.box(-0.6, -0.9, 0.6, -0.25, 25, 27, "ter_conc2")
    for x in (-0.36, 0.0, 0.36):
        n.box(x - 0.05, -0.3, x + 0.05, -0.27, 16, 21, "window")
    tower(-0.55, 0.12, 5, 28, "red2", 8)
    tower(0.55, 0.12, 5, 28, "red2", 8)
    n.pipe([(0, -0.6, 27), (0, -0.6, 37)], 0.8, "bark2")
    n.box(0.02, -0.62, 0.32, -0.58, 32, 37, "opt_yellow")
    n.box(-0.24, 0.02, 0.24, 0.3, 6, 18, "ter_conc2")          # the gate, down over the water
    n.box(-0.15, 0.28, 0.15, 0.33, 7, 15, "bark2")
    n.box(-0.15, 0.3, 0.15, 0.72, 6, 8, "wood_warm")
    rnd = random.Random(2)
    for k in range(26):
        x, y = rnd.uniform(-1.4, 1.4), rnd.uniform(-0.05, 0.42)
        if abs(x) > 0.75:
            n.drum(x, y - 0.45 + 0.1, 2, 8, 14, rnd.choice(("pine1", "leaf2")), 0.6)
    for k in range(12):                                        # both armies
        n.box(-2.75 + (k % 6) * 0.1, 0.62 + (k // 6) * 0.14, -2.7 + (k % 6) * 0.1, 0.67 + (k // 6) * 0.14, 0, 6, "red2")
        n.box(2.25 + (k % 6) * 0.1, 0.62 + (k // 6) * 0.14, 2.3 + (k % 6) * 0.1, 0.67 + (k // 6) * 0.14, 0, 6, "blue2")
    for sx in (-1, 1):
        n.box(sx * 3.3 - 0.3, -0.35, sx * 3.3 + 0.3, 0.35, 0, 13, "wood_warm2")
        n.box(sx * 3.3 - 0.34, -0.39, sx * 3.3 + 0.34, 0.39, 13, 15, "wood_warm")
        n.drum(sx * 3.3, -0.05, 3, 15, 19, "ivory")
        n.drum(sx * 3.3, -0.05, 1, 19, 22, "fire_yellow")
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


def worldbreaker():
    s = S["opt"]
    n = bay("worldbreaker", "box", 1.4, 24, 9, True)
    n.deck(s, ("leaf2", "leaf2", "opt_iron"))
    n.on(n.room & (np.mod(np.floor(n.X * 1.5), 2) == 0), "ter_grass3")
    d, a = polar(n, 0, -0.35)
    n.on(n.room & (np.abs(d - 1.5) < 0.035), "ivory")
    n.on(n.room & (np.abs(n.X) < 0.03), "ivory")
    n.glass(s, 24)
    for k, r in enumerate((30, 24, 18)):                       # the cup
        n.drum(0, -0.4, r, k * 4, k * 4 + 4, "bark2" if k % 2 else "wood_warm2")
        n.drum(0, -0.4, r + 0.6, k * 4 + 3, k * 4 + 4, "gold2")
    n.drum(0, -0.4, 9, 12, 15, "gold", 4)
    n.drum(0, -0.4, 3.4, 15, 19, "gold")
    n.drum(0, -0.4, 7, 19, 34, "gold", 17)
    n.drum(0, -0.4, 17.6, 33, 35, "gold2")
    n.drum(0, -0.4, 15, 34, 36, "dark")
    n.barrel(0, -0.12, -0.02, 5, 27, "gold2")
    for sx in (-1, 1):
        n.pipe([(sx * 0.48, -0.4, 32), (sx * 0.85, -0.4, 31), (sx * 0.85, -0.4, 24), (sx * 0.35, -0.4, 21)], 1.8, "gold")
        n.box(min(sx * 0.5, sx * 0.62), -0.22, max(sx * 0.5, sx * 0.62), -0.12, 4, 22, "red2" if sx < 0 else "blue2")
        # scarves over a rail, balls in a net, a corner flag, boots
        n.box(min(sx * 1.7, sx * 3.5), -0.92, max(sx * 1.7, sx * 3.5), -0.85, 25, 27, "bare_metal")
        for k in range(6):
            x = sx * (1.85 + k * 0.3)
            c, c2 = (("red2", "ivory"), ("blue2", "opt_yellow"), ("leaf1", "ivory"), ("umbra_black2", "ochre"), ("teal", "umbra_violet"), ("ivory", "red2"))[(k + (sx > 0) * 3) % 6]
            for z in range(9):
                n.box(x - 0.11, -0.95, x + 0.11, -0.8, 5 + z * 2.5 - (k % 3) * 2, 7.5 + z * 2.5 - (k % 3) * 2, c if z % 2 else c2)
        n.drum(sx * 3.45, 0.5, 1.2, 0, 27, "ivory2")
        n.box(min(sx * 3.45, sx * 3.05), 0.48, max(sx * 3.45, sx * 3.05), 0.52, 19, 27, "red2" if sx < 0 else "opt_yellow")
        for k, (x, y, z) in enumerate(((2.05, 0.35, 5), (2.42, 0.3, 5), (2.22, 0.62, 5), (2.24, 0.42, 13))):
            n.ball(sx * x, y, z, 6, "ivory")
            for q in range(5):
                t = q * TAU / 5 + k
                n.ball(sx * x + 0.1 * math.cos(t), y + 0.1 * math.sin(t), z + 4, 1.4, "umbra_black2")
            n.ball(sx * x, y, z + 5.4, 1.5, "umbra_black2")
        for k in range(3):
            n.box(sx * 2.7 - 0.45 + k * 0.32, 1.15, sx * 2.7 - 0.33 + k * 0.32, 1.45, 0, 5, ("red2", "umbra_black2", "ivory")[k])
            n.box(sx * 2.7 - 0.31 + k * 0.32, 1.12, sx * 2.7 - 0.19 + k * 0.32, 1.42, 0, 5, ("red2", "umbra_black2", "ivory")[k])
    return n.m


def cactus(n, x, y, h, c="leaf2", arms=2, bloom=None):
    n.pipe([(x, y, 0), (x, y, h)], 3.4, c)
    n.pipe([(x + 0.03, y + 0.09, 1), (x + 0.03, y + 0.09, h - 1)], 0.7, "ter_grass1")
    for k in range(arms):
        q = 1 if k % 2 else -1
        n.pipe([(x, y, h * (0.35 + k * 0.15)), (x + q * 0.24, y, h * (0.4 + k * 0.15)), (x + q * 0.24, y, h * (0.75 + k * 0.1))], 2.3, c)
    if bloom:
        n.ball(x, y, h + 3, 2.4, bloom)


def derrick():
    s = S["opt"]
    n = bay("derrick", "box", 1.6, 24, 9, True)
    n.deck(s, ("ter_sand", "ter_sand", "opt_iron"))
    r = noise(n, 21)
    n.on(n.room & (r > 0.75), "ter_dust")
    n.on(n.room & (np.abs(np.mod(n.Y * 3.2 + 0.35 * np.sin(n.X * 2.2), 1) - 0.5) < 0.05), "ochre2")
    n.glass(s, 24)
    for x in (-0.42, 0.42):                                    # the water tower
        for y in (-0.8, 0.0):
            n.pipe([(x * 1.25, y * 1.15, 0), (x, y, 17)], 1.6, "wood_warm2")
    for y in (-0.8, 0.02):
        n.pipe([(-0.5, y, 3), (0.42, y, 15)], 0.9, "bark")
        n.pipe([(0.5, y, 3), (-0.42, y, 15)], 0.9, "bark")
    n.box(-0.62, -1.02, 0.62, 0.22, 16, 18, "wood_warm")
    gx, gy, gz = n.m._grid()
    d = np.hypot(gx, gy - n.y(-0.4))
    a = np.degrees(np.arctan2(gy - n.y(-0.4), gx))
    n.m.fill((d < 18) & (gz >= DECK + 18) & (gz < DECK + 32), "wood_warm2")
    n.m.fill((d < 18) & (d > 16.5) & (gz >= DECK + 18) & (gz < DECK + 32) & (np.mod(a, 20) < 3), "bark2")
    for z in (20, 28):
        n.m.fill((d < 18.8) & (gz >= DECK + z) & (gz < DECK + z + 1.5), "gunmetal")
    n.drum(0, -0.4, 19.5, 32, 38, "rusty", 3)
    n.pipe([(0.35, 0.1, 19), (0.55, 0.42, 16), (0.55, 0.45, 9)], 1.7, "copper")
    n.box(0.32, 0.3, 0.8, 0.72, 0, 6, "wood_warm2")
    n.box(0.36, 0.34, 0.76, 0.68, 5, 6.4, "st_teal2")
    for x, y, h, m, b in ((-1.5, -0.7, 24, 2, "neon_pink2"), (1.7, -0.95, 27, 2, None), (-2.6, -0.1, 18, 2, None), (2.7, 0.1, 20, 1, "opt_yellow"), (-3.3, 0.7, 12, 0, "neon_pink"), (3.4, 0.9, 11, 0, None), (-1.15, 0.35, 8, 0, "red")):
        cactus(n, x, y, h, "leaf2" if x < 0 else "pine2", m, b)
    for x, y, w in ((-2.05, 0.55, 7), (2.2, 0.75, 6), (1.3, 0.1, 5)):   # barrel cactus, stones
        n.ball(x, y, w * 0.8, (w, w, w), "leaf1")
        for k in range(8):
            t = k * TAU / 8
            n.pipe([(x + math.cos(t) * w / 34, y + math.sin(t) * w / 34, w * 0.8), (x, y, w * 1.75)], 0.7, "ter_grass1")
        n.ball(x, y, w * 1.75, 1.8, "red")
    for x, y, w in ((-0.95, -1.3, 8), (2.35, -0.75, 9), (-3.0, -0.6, 7), (3.2, 0.45, 5), (-2.6, 1.1, 5)):
        n.ball(x, y, 2, (w, w * 0.7, w * 0.6), "rusty")
        n.ball(x, y - 0.05, 4, (w * 0.7, w * 0.5, w * 0.5), "rust2")
    return n.m


def turtle(n, x, y, t, z, k=1.0):
    dx, dy = math.cos(t), math.sin(t)
    for q, (u, v) in enumerate(((0.26, 0.24), (0.26, -0.24), (-0.22, 0.2), (-0.22, -0.2))):
        px, py = x + (dx * u - dy * v) * k, y + (dy * u + dx * v) * k
        qx, qy = x + (dx * u * 0.7 - dy * v * 2.1) * k, y + (dy * u * 0.7 + dx * v * 2.1) * k
        n.pipe([(px, py, z), (qx, qy, z)], 2.4 * k, "ter_grass3")
    n.ball(x + dx * 0.42 * k, y + dy * 0.42 * k, z + 1, (4 * k, 4 * k, 3 * k), "ter_grass3")
    n.ball(x, y, z, (11 * k, 11 * k, 7 * k), "olive2")
    d, a = polar(n, x, y)
    q = d < 0.33 * k
    line = (np.abs(d - 0.17 * k) < 0.02) | ((d > 0.17 * k) & (np.mod(a - math.degrees(t) + 8, 60) < 8))
    for i, j in zip(*np.nonzero(q & line)):
        col = np.nonzero(n.m.g[i, j])[0]
        n.m.g[i, j, col[-1]] = M["ochre2"]


def clydesdale():
    s = S["atl"]
    n = bay("clydesdale", "bow", 1.4, 26, 9, True)
    n.deck(s, ("floor3", "dark", "blue2"))
    n.on(n.room & (np.mod(np.floor(n.X * 32), 16) == 0), "teal2")
    n.glass(s, 26)
    d = np.hypot(n.X / 3.6, (n.Y + 0.35) / 1.4) + 0.03 * np.sin(np.arctan2(n.Y + 0.35, n.X) * 6)
    w, z = pond(n, d, "st_teal2", ("rock2", "rock4"), 10, 9)
    n.m.g[w & (d > 0.7), DECK + z - 1] = M["teal_glow_dim"]
    n.m.g[w & (np.abs(np.sin(n.X * 5 + 2 * np.sin(n.Y * 4)) + np.sin(n.Y * 8)) < 0.1), DECK + z - 1] = M["st_haze2"]
    isle = np.hypot((n.X - 1.3) / 1.0, (n.Y + 0.5) / 0.62) + 0.07 * np.sin(np.arctan2(n.Y + 0.5, n.X - 1.3) * 4)
    n.m.g[isle < 1, DECK + z - 1:DECK + 11] = M["ter_sand"]
    n.m.g[isle < 0.6, DECK + 11:DECK + 13] = M["ter_dust"]
    turtle(n, -1.35, -0.45, 0.5, z + 2, 1.45)
    turtle(n, 0.0, 0.15, 2.7, z + 1, 0.85)
    turtle(n, -0.35, -0.95, 3.6, z + 1, 0.8)
    turtle(n, 1.25, -0.25, 0.2, 13, 0.75)
    n.pipe([(1.75, -0.75, 11), (1.85, -0.78, 22), (1.72, -0.8, 31)], 2, "bark")
    for k in range(8):
        t = k * TAU / 8 + 0.2
        n.pipe([(1.72, -0.8, 31), (1.72 + 0.32 * math.cos(t), -0.8 + 0.26 * math.sin(t), 34), (1.72 + 0.6 * math.cos(t), -0.8 + 0.44 * math.sin(t), 28)], 1.7, "leaf2" if k % 2 else "leaf1")
    r = random.Random(5)
    for x, y, c in ((-2.65, -0.2, "neon_pink2"), (-2.4, -0.75, "rust"), (2.75, 0.05, "umbra_violet"), (-0.75, 0.42, "ochre"), (2.6, -0.65, "neon_pink")):
        for k in range(8):
            a = r.uniform(0, TAU)
            n.pipe([(x, y, z - 1), (x + 0.16 * math.cos(a), y + 0.12 * math.sin(a), z + r.uniform(4, 9))], 1.2, c)
    for x, y, t in ((0.55, 0.35, 0.3), (0.75, 0.45, 0.2), (-2.0, 0.25, 3.0)):
        fish(n, x, y, t, z, "opt_yellow", "blue", 0.6)
    for sx in (-1, 1):                                         # lettuces, breakfast; a step for short visitors
        n.box(sx * 2.6 - 0.45, 1.15, sx * 2.6 + 0.45, 1.6, 0, 7, "wood_warm")
        for k in range(4):
            n.ball(sx * 2.6 - 0.3 + k * 0.2, 1.38, 8, (3.6, 4, 3), "ter_grass1" if k % 2 else "leaf1")
    return n.m


def albatross():
    s = S["hlx"]
    n = bay("albatross", "bow", 1.5, 26, 9)
    n.deck(s, ("ter_grass3", "ter_grass3", "ter_grass3"))
    r = noise(n, 31)
    n.on(n.room & (r > 0.6), "ter_grass1")
    n.on(n.room & (r > 0.98), "ivory")
    path = np.abs(np.hypot(n.X / 2.35, (n.Y + 0.25) / 0.9) - 1) < 0.17
    path |= (np.abs(n.X) < 0.3) & (n.Y > 0.5)
    n.on(n.room & path, "ter_path")
    n.on(n.room & path & (r > 0.7), "ter_gravel")
    n.glass(s, 26)
    d, a = polar(n, 0, -0.4)                                   # the bandstand
    n.drum(0, -0.4, 24, 0, 5, "helix_white")
    n.drum(0, -0.4, 22.5, 4, 6, "wood_warm2")
    for k in range(8):
        t = k * TAU / 8 + TAU / 16
        n.drum(0.62 * math.cos(t), -0.4 + 0.62 * math.sin(t), 1.2, 5, 26, "helix_white")
        n.pipe([(0.62 * math.cos(t), -0.4 + 0.62 * math.sin(t), 11), (0.62 * math.cos(t + TAU / 8), -0.4 + 0.62 * math.sin(t + TAU / 8), 11)], 0.8, "helix_white2") if k != 1 else None
    for z in range(11):
        rr = 0.8 - z * 0.07
        q = d < rr
        n.m.g[q, DECK + 25 + z] = M["teal2"]
        n.m.g[q & (np.mod(a, 45) < 6), DECK + 25 + z] = M["helix_white"]
    n.ball(0, -0.4, 37, 2, "gold")
    for x, y, rr, h, m, b in ((-3.1, -0.45, 15, 24, ("leaf1", "leaf2", "leaf3"), None), (3.1, -0.45, 15, 24, ("oru_orchid", "oru_lilac", "neon_pink2"), None), (-1.7, -1.4, 12, 21, ("pine1", "leaf2", "pine2"), None), (1.7, -1.4, 12, 21, ("leaf1", "leaf2", "leaf3"), "ivory")):
        tree(n, x, y, rr, h, int(x * 10) + 50, m, b)
    for sx in (-1, 1):                                         # benches, bins, a kite in the branches
        x = sx * 1.6
        n.box(x - 0.42, 0.05, x + 0.42, 0.28, 5, 7, "wood_warm")
        n.box(x - 0.42, 0.0, x + 0.42, 0.05, 7, 14, "wood_warm2")
        for q in (-0.36, 0.36):
            n.box(x + q - 0.03, 0.02, x + q + 0.03, 0.26, 0, 5, "gunmetal")
        lamp(n, sx * 2.45, 0.75, 24, "gunmetal", "window")
        n.box(sx * 3.3 - 0.35, 0.75, sx * 3.3 + 0.35, 1.25, 0, 4, "wood_warm2")
        for k in range(10):
            n.ball(sx * 3.3 - 0.27 + (k % 5) * 0.13, 0.88 + (k // 5) * 0.22, 6, 2.6, ("red", "opt_yellow", "ivory", "neon_pink2")[k % 4])
    for x, y in ((0.75, 0.72), (0.92, 0.85), (-0.8, 0.8)):
        n.ball(x, y, 3, (3, 2.2, 2.2), "st_haze")
        n.ball(x + 0.08, y, 5, 1.4, "st_slate")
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


def seneschal():
    s = S["crv"]
    n = bay("seneschal", "bow", 1.3, 22, 7, True)
    n.deck(s, ("corv_navy", "corv_navy2", "corv_navy2"))
    n.glass(s, 22)
    d, a = polar(n, 0, -0.45)
    n.on(d < 1.62, "corv_gold", 4)
    n.on(d < 1.55, "ivory", 5)
    n.on((d < 1.55) & (np.mod(a, 40) < 20), "red2", 5)
    n.on(np.abs(d - 0.5) < 0.03, "corv_gold", 6)
    for k in range(32):                                        # bulbs round the edge
        t = k * TAU / 32
        n.ball(1.585 * math.cos(t), -0.45 + 1.585 * math.sin(t), 4.5, 1.5, "window" if k % 2 else "neon_amber")
    n.drum(0, -0.45, 10, 5, 8, "corv_gold")
    n.drum(0, -0.45, 8, 8, 18, "ivory", 9)                     # the pot in the middle
    n.drum(0, -0.45, 9, 18, 21, "ivory", 5)
    n.drum(0, -0.45, 9.4, 12, 14, "corv_navy")
    n.ball(0, -0.45, 23, 2.2, "corv_gold")
    n.pipe([(0.25, -0.45, 10), (0.42, -0.45, 14), (0.52, -0.42, 20)], 1.7, "ivory")
    n.pipe([(-0.27, -0.45, 18), (-0.5, -0.45, 17), (-0.48, -0.45, 11), (-0.26, -0.45, 10)], 1.2, "corv_gold")
    for k, c in enumerate(("neon_pink2", "teal", "opt_yellow", "blue2", "leaf1", "umbra_violet")):
        t = k * TAU / 6 + 0.26
        x, y = 1.06 * math.cos(t), -0.45 + 1.06 * math.sin(t)
        n.drum(x, y, 12, 5, 7, "ivory2", 13)
        n.drum(x, y, 7, 7, 17, c, 11)
        n.drum(x, y, 11.2, 15, 17, "ivory")
        n.drum(x, y, 9, 10, 17.5, 0)
        n.drum(x, y, 9, 9, 10, "bark2")
        n.drum(x, y, 9, 10, 12, "red_dark")
        n.drum(x, y, 5.5, 10, 12.5, "bark2")
        n.drum(x, y, 3, 11, 15, "corv_gold")
        h = t * 2.3
        n.pipe([(x + 0.33 * math.cos(h), y + 0.33 * math.sin(h), 15), (x + 0.47 * math.cos(h), y + 0.47 * math.sin(h), 13), (x + 0.32 * math.cos(h), y + 0.32 * math.sin(h), 9)], 1.1, c)
    for sx in (-1, 1):                                         # ticket booth, prizes
        n.box(sx * 2.3 - 0.35, 0.55, sx * 2.3 + 0.35, 1.15, 0, 16, "red2")
        for k in range(4):
            n.box(sx * 2.3 - 0.35 + k * 0.175, 1.13, sx * 2.3 - 0.26 + k * 0.175, 1.18, 0, 9, "ivory")
        n.box(sx * 2.3 - 0.4, 0.5, sx * 2.3 + 0.4, 1.2, 16, 18, "corv_gold")
        for k in range(3):
            n.ball(sx * 2.3 - 0.2 + k * 0.2, 0.85, 21, 3.4, ("bark", "neon_pink2", "teal")[k])
    return n.m


def palatine():
    s = S["crv"]
    n = bay("palatine", "box", 1.3, 22, 7)
    n.deck(s, ("bark2", "bark2", "bark"))
    n.planks(("bark", "wood_warm2"), "bark2", 9)
    n.glass(s, 22)
    n.box(-1.95, -1.6, 1.95, 0.6, 0, 9, "wood_warm2")
    n.box(-2.02, -1.67, 2.02, 0.67, 8, 12, "wood_warm")
    n.box(-1.82, -1.48, 1.82, 0.48, 9, 13, 0)
    n.box(-1.82, -1.48, 1.82, 0.48, 8, 10, "leaf2")
    q = (np.abs(n.X) < 1.82) & (n.Y > -1.48) & (n.Y < 0.48)
    n.m.g[q & (noise(n, 2) > 0.8), DECK + 9] = M["leaf3"]
    n.m.g[q & (np.abs(n.X + 1.15) < 0.015), DECK + 9] = M["ivory2"]
    for x in (-1.82, 0.0, 1.82):
        for y in (-1.5, 0.5):
            n.drum(x, y, 5, 8, 13, "umbra_black2")
    cs = ("opt_yellow", "blue2", "red", "umbra_violet", "rust", "leaf1", "red_dark", "umbra_black2", "opt_yellow", "blue2", "red", "umbra_violet", "rust", "leaf1", "red_dark")
    i = 0
    for col in range(5):                                       # fifteen of them, bigger than they should be
        for k in range(col + 1):
            x, y = 0.2 + col * 0.3, -0.5 + (k - col / 2.0) * 0.345
            n.ball(x, y, 15, 5.4, cs[i])
            if i > 7:
                n.box(x - 0.17, y - 0.05, x + 0.17, y + 0.05, 18, 20.4, "ivory") if False else None
                n.ball(x - 0.12, y, 16.5, (2, 3.4, 3), "ivory")
                n.ball(x + 0.12, y, 16.5, (2, 3.4, 3), "ivory")
            n.drum(x, y, 1.8, 19, 20.6, "ivory")
            i += 1
    for a, b in (((0.0, -0.5), (1.62, -1.42)), ((1.62, -1.42), (1.62, 0.42)), ((1.62, 0.42), (0.0, -0.5))):
        n.pipe([(a[0], a[1], 12), (b[0], b[1], 12)], 2.0, "wood_warm")
    n.ball(-1.0, -0.42, 15, 5.4, "ivory")
    n.pipe([(-1.25, -0.4, 16), (-2.15, -0.1, 20)], 1.5, "wood_warm")
    for sx in (-1, 1):
        for k in range(4):
            n.pipe([(sx * 2.35 + k * 0.08, -1.0, 2), (sx * 2.35 + k * 0.08, -1.2, 34)], 1, "wood_warm" if k % 2 else "bark")
        n.box(sx * 2.4 - 0.3, 0.8, sx * 2.4 + 0.3, 1.25, 0, 8, "wood_warm2")
        for k in range(3):
            n.box(sx * 2.4 - 0.2 + k * 0.16, 0.95, sx * 2.4 - 0.1 + k * 0.16, 1.06, 8, 11, "blue")
    return n.m


def paragon():
    s = S["crv"]
    n = bay("paragon", "bow", 1.6, 26, 9)
    n.deck(s, ("ivory2", "ter_conc2", "ivory"))
    for x, y, r, c in ((-1.4, -0.3, 1.0, "blue2"), (1.0, -0.7, 0.8, "opt_yellow"), (2.5, 0.0, 0.65, "red2"), (-2.9, 0.1, 0.5, "umbra_black2"), (0.1, 0.35, 0.45, "fabric_rust")):
        n.on(n.room & n.spot(x, y, r), c)
        n.on(n.room & n.spot(x, y, r * 0.6), "ivory2" if c != "umbra_black2" else "red2")
        n.on(n.room & n.spot(x, y, r * 0.35), c)
    for x0, y0, x1, y1 in ((-3.6, 0.6, 0.8, -1.7), (-0.6, 1.0, 3.2, -1.2), (-2.6, -1.4, -0.4, 1.2)):
        t = ((n.X - x0) * (y1 - y0) - (n.Y - y0) * (x1 - x0)) / math.hypot(x1 - x0, y1 - y0)
        n.on(n.room & (np.abs(t) < 0.03), "umbra_black2")
    n.glass(s, 26)
    # the piece itself: one ribbon of red plate, tied in a knot it can't get out of
    n.drum(0, -0.45, 30, 0, 5, "umbra_black2")
    pts = []
    for k in range(61):
        t = k * TAU / 60
        pts.append((0.29 * (math.sin(t) + 2 * math.sin(2 * t)), -0.45 + 0.27 * (math.cos(t) - 2 * math.cos(2 * t)), 20 - 9 * math.sin(3 * t)))
    n.pipe(pts, 4.0, "red2")
    n.pipe([(x, y - 0.02, z + 2.6) for x, y, z in pts], 2.2, "red")
    n.drum(0, -0.45, 3, 5, 14, "bare_metal")
    for x, y, h, k in ((-2.4, -0.6, 14, 0), (2.4, -0.6, 14, 1), (-3.3, 0.55, 12, 2), (3.3, 0.55, 12, 3)):   # four plinths
        n.box(x - 0.27, y - 0.27, x + 0.27, y + 0.27, 0, h, "ivory")
        n.box(x - 0.08, y + 0.27, x + 0.08, y + 0.29, h - 6, h - 4, "corv_gold")
        if k == 0:
            for q in range(4):
                n.box(x - 0.2 + q * 0.05, y - 0.2 + q * 0.05, x + 0.2 - q * 0.05, y + 0.2 - q * 0.05, h + q * 5, h + q * 5 + 5, ("blue2", "opt_yellow", "red2", "umbra_black2")[q])
        elif k == 1:
            n.ball(x, y, h + 9, 9, "gold")
            n.ball(x, y + 0.08, h + 9, (4, 12, 4), 0)
            n.ball(x - 0.12, y - 0.1, h + 14, 3, "gold2")
        elif k == 2:
            n.drum(x, y, 6, h, h + 12, "st_teal2", 2)
            n.drum(x, y, 2, h + 12, h + 18, "st_teal2", 6)
        else:
            for q in range(5):
                n.box(x - 0.2 + q * 0.09, y - 0.03, x - 0.15 + q * 0.09, y + 0.03, h, h + 7 + (q * 5) % 11, ("copper", "brass")[q % 2])
    for sx in (-1, 1):
        n.box(sx * 1.95 - 0.35, 1.0, sx * 1.95 + 0.35, 1.3, 4, 7, "umbra_black2")
        n.box(sx * 1.95 - 0.3, 1.05, sx * 1.95 - 0.25, 1.25, 0, 4, "bare_metal")
        n.box(sx * 1.95 + 0.25, 1.05, sx * 1.95 + 0.3, 1.25, 0, 4, "bare_metal")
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


def bombard():
    s = S["war"]
    n = bay("bombard", "box", 0.9, 22, 5)
    n.deck(s, ("umbra_black2", "dark", "war_gun2"))
    rnd = random.Random(16)
    for x, y, c in ((-1.55, 0.75, "neon_pink"), (1.55, 0.8, "teal"), (0.0, 0.85, "ochre")):   # bursts painted on the plate
        for k in range(16):
            t = k * TAU / 16
            u = (n.X - x) * math.cos(t) + (n.Y - y) * math.sin(t)
            v = -(n.X - x) * math.sin(t) + (n.Y - y) * math.cos(t)
            n.on(n.room & (u > 0.1) & (u < 0.42 + 0.12 * (k % 2)) & (np.abs(v) < 0.018), c)
    n.glass(s, 22)
    cs = ("red2", "opt_yellow", "teal", "neon_pink2", "blue2", "leaf1", "umbra_violet", "rust")
    for row, (y, z, w) in enumerate(((0.2, 5, 1.95), (-0.5, 10, 1.75), (-1.2, 15, 1.4))):
        n.box(-w, y - 0.26, w, y + 0.26, 0, z, "wood_warm2")
        n.box(-w, y + 0.22, w, y + 0.28, z - 2, z, "war_red")
        m = int(w * 2 / 0.4)
        for k in range(m):
            x = (k - (m - 1) / 2.0) * 0.4
            c = cs[(k + row * 3) % 8]
            h = 12 + (k * 5 + row) % 5
            n.drum(x, y, 3.6, z, z + h, c)
            n.drum(x, y, 3.8, z + 3, z + 5, "ivory")
            n.drum(x, y, 3.8, z + h - 3, z + h - 2, "gold")
            n.drum(x, y, 4.4, z + h, z + h + 6, cs[(k + row * 3 + 3) % 8], 0.5)
            n.pipe([(x + 0.12, y + 0.08, z), (x + 0.12, y + 0.08, z + h * 0.7)], 0.7, "wood_warm")
    for sx in (-1, 1):
        n.drum(sx * 1.0, 0.85, 6, 0, 3, "war_red2")
        n.drum(sx * 1.0, 0.85, 6, 3, 13, "gold2", 1)
        n.drum(sx * 1.0, 0.85, 1, 13, 15, "ivory")
    return n.m


def poleaxe():
    s = S["war"]
    n = bay("poleaxe", "bow", 1.6, 24, 9)
    n.deck(s, ("helix_white2", "helix_white2", "st_haze2"))
    r = noise(n, 41)
    n.on(n.room & (r > 0.8), "ivory")
    brook = np.abs(n.Y - 0.35 - 0.3 * np.sin(n.X * 1.2)) < 0.13
    n.on(n.room & brook & (np.abs(n.X) > 0.2), "st_haze2")
    n.on(n.room & (np.abs(n.Y - 0.35 - 0.3 * np.sin(n.X * 1.2)) < 0.07) & (np.abs(n.X) > 0.2), "st_teal2")
    n.glass(s, 24)
    rnd = random.Random(6)

    def pine(x, y, h, w):
        n.drum(x, y, 1.6, 0, h * 0.3, "bark")
        for k in range(4):
            z = h * (0.18 + k * 0.2)
            ww = w * (1 - k * 0.2)
            n.drum(x, y, ww, z, z + h * 0.24, "pine2" if k % 2 else "pine1", ww * 0.35)
            n.drum(x, y, ww * 0.62, z + h * 0.15, z + h * 0.2, "ivory", ww * 0.4)
        n.drum(x, y, w * 0.18, h * 0.92, h, "ivory", 0.5)
    for x, y, h, w in ((-3.2, -0.5, 33, 13), (-2.35, -1.05, 36, 13), (-1.5, -1.45, 32, 11), (3.2, -0.5, 34, 13), (2.4, -1.0, 36, 13), (1.55, -1.45, 31, 11), (-3.55, 0.45, 25, 10), (3.55, 0.5, 24, 10), (0.5, -1.65, 27, 9), (-0.55, -1.65, 28, 9)):
        pine(x, y, h, w)
    # someone has been out with an axe, and stopped for soup
    n.drum(-0.65, -0.3, 9, 0, 9, "bark")
    n.drum(-0.65, -0.3, 8, 8, 9.6, "fabric_oat")
    n.pipe([(-0.65, -0.3, 11), (-0.25, -0.42, 19)], 1.2, "wood_warm")
    n.box(-0.78, -0.35, -0.58, -0.25, 8, 13, "bare_metal")
    for k in range(6):
        n.barrel(0.35 + (k % 3) * 0.24 + (k // 3) * 0.12, -0.75, 0.05, 3.7, 4 + (k // 3) * 7, "bark")
        n.barrel(0.35 + (k % 3) * 0.24 + (k // 3) * 0.12, 0.04, 0.1, 3.1, 4 + (k // 3) * 7, "fabric_oat")
    n.barrel(0.0, -0.95, -0.85, 1, 1, "bark")
    for x, y in ((-1.7, 0.0), (-1.35, 0.12), (-1.0, 0.02), (1.5, 0.1), (1.85, 0.0)):   # prints
        n.on(n.spot(x, y, 0.05), "st_haze")
        n.on(n.spot(x + 0.12, y + 0.08, 0.05), "st_haze")
    n.ball(2.1, 0.05, 6, (7, 4, 5), "rusty")                   # a fox, keeping its distance
    n.ball(1.87, 0.08, 11, 3.4, "rusty")
    n.box(1.76, 0.07, 1.82, 0.15, 9, 11, "ivory")
    for x in (1.83, 1.93):
        n.drum(x, 0.05, 1, 13, 16, "bark2", 0.3)
    n.pipe([(2.3, 0.05, 6), (2.55, 0.08, 5)], 2.6, "rusty")
    n.ball(2.6, 0.08, 5, 2.2, "ivory")
    for x, y in ((-2.4, 1.0), (2.5, 1.1), (-3.2, 1.2)):
        n.ball(x, y, 2, (8, 6, 5), "ivory")
        n.ball(x, y + 0.05, 1, (9, 7, 4), "st_ash")
    return n.m


def culverin():
    s = S["war"]
    n = bay("culverin", "step", 1.2, 24, 9)
    n.deck(s, ("st_teal2", "st_teal2", "war_gun2"))
    n.on(n.room & (np.abs(np.sin(n.X * 4 + 1.5 * np.sin(n.Y * 4)) + np.sin(n.Y * 9)) < 0.1), "st_haze2")
    n.glass(s, 24)
    X, Y = n.X, n.Y + 0.3
    f = np.minimum(np.hypot((X - 0.5) / 2.1, Y / 1.0), np.hypot((X + 1.9) / 1.35, (Y + 0.05) / 0.95))
    n.on(f < 1.06, "rock3", 5)
    n.on(f < 1.0, "leaf2", 6)
    fair = np.minimum(np.hypot((X - 0.7) / 1.5, (Y - 0.05) / 0.62), np.hypot((X + 1.5) / 1.0, (Y - 0.1) / 0.5))
    n.on(fair < 1.0, "leaf1", 7)
    n.on((fair < 1.0) & (np.mod(np.floor(X * 5), 2) == 0), "ter_grass1", 7)
    sand = np.hypot((X + 0.45) / 0.5, (Y + 0.6) / 0.24)
    n.on(sand < 1.0, "ter_sand", 6)
    n.m.g[sand < 1.0, DECK + 6] = 0
    # the lighthouse you have to go through
    n.drum(-2.05, -0.55, 15, 6, 9, "rock3")
    for k in range(6):
        n.drum(-2.05, -0.55, 11 - k * 0.9, 9 + k * 3.6, 9 + (k + 1) * 3.6 + 0.5, "ivory" if k % 2 else "red2", 11 - (k + 1) * 0.9)
    n.drum(-2.05, -0.55, 8, 30, 32, "war_gun")
    n.drum(-2.05, -0.55, 4, 32, 36, "fire_yellow")
    n.drum(-2.05, -0.55, 6, 36, 39, "red2", 1)
    n.box(-2.2, -0.35, -1.9, -0.15, 7, 14, "dark")
    n.on(n.spot(1.35, -0.25, 0.07), "dark", 7)
    n.drum(1.35, -0.32, 0.9, 7, 30, "ivory")
    n.box(1.37, -0.34, 1.75, -0.3, 22, 30, "opt_yellow")
    n.ball(-1.45, 0.0, 8.5, 1.8, "ivory")
    n.ball(0.55, -0.05, 8.5, 1.8, "neon_pink")
    for k in range(9):                                         # a plank bridge back to dry land; clubs; a rowing boat
        n.box(-0.35, 0.72 + k * 0.12, 0.35, 0.81 + k * 0.12, 3, 5, "wood_warm")
    for k, c in enumerate(("red2", "teal", "ochre")):
        n.pipe([(2.6 + k * 0.14, 0.75, 1), (2.6 + k * 0.14, 0.6, 19)], 0.8, "bare_metal")
        n.box(2.55 + k * 0.14, 0.72, 2.68 + k * 0.14, 0.8, 0, 3, c)
    yy = (n.X + 2.9) / 0.6
    beam = 0.24 * np.sqrt(np.clip(1 - np.abs(yy) ** 2.4, 0, 1))
    boat = (np.abs(yy) < 1) & (np.abs(n.Y - 0.95) < beam)
    n.m.g[boat, DECK:DECK + 7] = M["blue2"]
    n.m.g[(np.abs(yy) < 0.9) & (np.abs(n.Y - 0.95) < beam - 0.06), DECK + 2:DECK + 7] = 0
    n.m.g[(np.abs(yy) < 0.9) & (np.abs(n.Y - 0.95) < beam - 0.06), DECK + 1] = M["wood_warm"]
    n.box(-2.98, 0.76, -2.86, 1.14, 4, 6, "wood_warm")
    n.bush([(2.35, -0.55, 8, (7, 6, 6)), (-0.35, -1.12, 8, (7, 5, 5)), (0.75, -1.12, 8, (7, 5, 5))], 5, bloom="neon_pink2")
    return n.m


def card(n, x, y, t, z, kind, w=0.27, l=0.42):
    u = (n.X - x) * math.cos(t) + (n.Y - y) * math.sin(t)
    v = -(n.X - x) * math.sin(t) + (n.Y - y) * math.cos(t)
    q = (np.abs(u) < w) & (np.abs(v) < l)

    def p(m, c):
        n.m.g[q & m, DECK + z] = M[c]
    n.m.g[q, DECK:DECK + z] = M["umbra_black2"]
    p(q, "ivory")
    e = np.maximum(np.abs(u) / w, np.abs(v) / l)
    p(np.abs(e - 0.85) < 0.035, "gold2")
    d = np.hypot(u, v)
    a = np.degrees(np.arctan2(v, u)) % 360
    if kind == "sun":
        p(e < 0.8, "blue2")
        p((d < 0.2) & (np.mod(a, 30) < 14), "gold")
        p(d < 0.12, "opt_yellow")
    elif kind == "moon":
        p(e < 0.8, "st_ink")
        p((d < 0.16) & (np.hypot(u - 0.08, v) > 0.13), "ivory")
        for sx, sy in ((0.1, 0.0), (-0.1, 0.24), (0.12, -0.22), (0.08, 0.26)):
            p(np.hypot(u - sx, v - sy) < 0.022, "gold")
    elif kind == "star":
        p(e < 0.8, "umbra_violet")
        p(d < 0.09 + 0.1 * np.abs(np.mod(a, 72) / 36 - 1) ** 1.5, "gold")
    elif kind == "tower":
        p(e < 0.8, "st_slate")
        p((np.abs(u) < 0.08) & (v > -0.16) & (e < 0.8), "ivory2")
        p((np.abs(u) < 0.11) & (np.abs(v + 0.18) < 0.04), "ivory2")
        p((np.abs(u - 0.5 * (v + 0.3) + 0.0) < 0.02) & (v < -0.05), "opt_yellow")
    elif kind == "cup":
        p(e < 0.8, "red2")
        p((d < 0.14) & (v < 0.02), "gold")
        p((np.abs(u) < 0.025) & (v > 0) & (v < 0.16), "gold")
        p((np.abs(u) < 0.09) & (np.abs(v - 0.17) < 0.02), "gold")
    else:
        p(e < 0.8, "umbra_violet")
        p((e < 0.8) & (np.mod((u + v) * 12, 1) < 0.3), "gold2")


def nocturne():
    s = S["umb"]
    n = bay("nocturne", "bow", 0.9, 22, 5)
    n.deck(s, ("umbra_black", "umbra_black2", "umbra_black2"))
    d, a = polar(n, 0, -0.35)
    cloth = d < 1.62 + 0.04 * np.cos(np.radians(a * 20))
    n.on(n.room & cloth, "st_wine")
    n.on(n.room & cloth & (d > 1.5), "gold2")
    n.on(n.room & (np.abs(d - 1.36) < 0.025), "gold2")
    n.glass(s, 22)
    for k, kind in enumerate(("moon", "star", "sun", "tower", "cup")):   # five of them, face up
        t = math.radians(-64 + k * 32)
        card(n, 1.12 * math.sin(t), 0.48 - 1.12 * math.cos(t) - 0.02, t, 2 + (k % 2), kind)
    for k in range(3):
        card(n, -0.02 + k * 0.03, 0.33 - k * 0.02, 0.1 * k - 0.1, 1 + k, "back", 0.24, 0.36)
    for x, y in ((-1.6, 0.3), (1.6, 0.3), (-1.25, -1.35), (1.25, -1.35), (0, -1.65)):
        n.drum(x, y, 5, 0, 2, "gold2")
        n.drum(x, y, 2.8, 2, 13, "ivory")
        n.drum(x, y, 1, 13, 17, "fire_yellow")
    n.ball(-1.45, 0.85, 4, (6, 5, 4), "umbra_violet")
    n.ball(1.45, 0.85, 4, (6, 5, 4), "st_teal")
    return n.m


def cormorant():
    s = S["umb"]
    n = bay("cormorant", "prow", 1.4, 22, 7)
    n.deck(s, ("umbra_black2", "umbra_black", "umbra_violet"))
    d, a = polar(n, 0, -0.45)
    star = d < 1.75 * (0.45 + 0.55 * np.abs(np.mod(a - 18, 72) / 36 - 1))
    n.on(n.room & (d < 1.85), "umbra_violet")
    n.on(n.room & star, "gold2")
    n.on(n.room & (np.abs(d - 1.8) < 0.04), "gold2")
    n.glass(s, 22)
    # a round table, a cloth with a fringe, the hat brim up
    n.drum(0, -0.45, 23, 2, 13, "red2")
    n.drum(0, -0.45, 24, 0, 2, "gold2")
    n.drum(0, -0.45, 23.6, 12, 14, "gold2")
    n.drum(0, -0.45, 22, 13, 14.4, "red2")
    n.drum(0, -0.45, 11.5, 14, 29, "umbra_black2", 13)
    n.drum(0, -0.45, 12.6, 24, 27, "red2", 13)
    n.drum(0, -0.45, 20, 29, 31, "umbra_black2")
    n.drum(0, -0.45, 20.4, 29.4, 30.4, "umbra_violet")
    n.drum(0, -0.45, 12, 29, 31.4, "dark")
    for x in (-0.12, 0.12):                                    # two ears, no more than that
        n.pipe([(x, -0.42, 30), (x * 1.5, -0.45, 37)], 2.0, "ivory")
        n.box(x * 1.3 - 0.02, -0.37, x * 1.3 + 0.03, -0.34, 32, 36, "neon_pink2")
    n.pipe([(0.35, -0.02, 15), (0.6, -0.4, 15)], 1.1, "umbra_black2")
    n.ball(0.6, -0.4, 15, 1.6, "ivory")
    for sx in (-1, 1):                                         # rings linked, doves in a cage, scarves out of a sleeve
        gx, gy, gz = n.m._grid()
        for k in range(3):
            q = np.abs(np.hypot(gx - n.x(sx * (1.55 + k * 0.3)), gy - n.y(0.55 - (k % 2) * 0.12)) - 8) < 1.2
            n.m.fill(q & (np.abs(gz - DECK - 1.5 - (k % 2)) < 1.1), "bare_metal" if sx < 0 else "gold")
    n.drum(-1.75, -0.45, 9, 0, 3, "gold2")
    gx, gy, gz = n.m._grid()
    q = np.abs(np.hypot(np.hypot(gx - n.x(-1.75), gy - n.y(-0.45)), np.maximum(gz - DECK - 15, 0)) - 9) < 0.9
    an = np.degrees(np.arctan2(gy - n.y(-0.45), gx - n.x(-1.75)))
    n.m.fill(q & (np.mod(an, 30) < 7) & (gz > DECK + 2), "gold")
    n.ball(-1.8, -0.42, 8, (4, 3, 3), "ivory")
    n.ball(-1.7, -0.38, 11, 2, "ivory")
    for k in range(9):
        t = k * 0.55
        n.box(1.45 + k * 0.09, -0.75 + 0.18 * math.sin(t), 1.55 + k * 0.09, -0.55 + 0.18 * math.sin(t), 0, 3 + k % 2, ("red", "opt_yellow", "teal", "neon_pink2", "blue2")[k % 5])
    return n.m


NOSES = {"dreadminer": dreadminer, "forge": forge, "tender": tender, "harrow": harrow, "stevedore": stevedore, "sojourn": sojourn,
         "dray": dray, "teamster": teamster, "dredger": dredger, "capstan": capstan, "dragline": dragline, "cauldron": cauldron,
         "leviathan": leviathan, "bastion": bastion, "monarch": monarch, "worldbreaker": worldbreaker, "derrick": derrick,
         "clydesdale": clydesdale, "albatross": albatross, "condor": condor, "seneschal": seneschal, "palatine": palatine,
         "paragon": paragon, "warhammer": warhammer, "bombard": bombard, "poleaxe": poleaxe, "culverin": culverin,
         "nocturne": nocturne, "cormorant": cormorant}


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
