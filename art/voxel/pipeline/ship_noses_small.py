"""Galaxy at Large: SHIP NOSES (4): the small ships. A bay of glass three
tiles wide for most of them, so one good thing in each. See ship_noses.py for
how a nose is built.

| Ship | What is in her nose |
|---|---|
| prospector | a mine cart on its last yard of rail |
| mule | air horns, eleven of them, and the road atlas |
| cutter | core samples in their trays |
| sparrow | cups |
| pilgrim | a cairn, a stone from every stop, and paper flags |
| kestrel | two drums of shells, feeding forward |
| hound | the tracking scope |
| talon | every colour of paint there is |
| swift | the attitude ball in its bank, the air duct that feeds it, rams for the canards |
| vesper | a water basin in a moss garden |
| gemini | a table tennis table, down the middle of course |
| skiff | washing on a line over a window box |
| barnacle | a rock pool |
| outrider | the beacon |
| gaff | somebody's brass cannon |
| tusker | the gong |
| stiletto | one dart, very large |
| partisan | a storm in a bottle |
| halyard | pneumatic post |
| petrel | a bird bath with company |
| tern | three tubs, churning |
| starling | a floor that lights up |
| flint | the good armchair |
| badger | honeycomb |
| drover | dough, and what it turns into |
| limpet | pots drying after the glaze |
| cuttle | ink in four colours, paper by the roll |
| mistral | the roulette wheel |
"""
import math
import random

import numpy as np

import bow_works as P
import voxlib as V
from nose_kit import PAL, flush
from ship_cabin import DECK, S, cushion
from ship_noses import Nose, bay
from ship_noses_hull import shelf

M = V.M
TAU = math.tau


def polar(n, x, y):
    return np.hypot(n.X - x, n.Y - y), np.degrees(np.arctan2(n.Y - y, n.X - x)) % 360


def lamp(n, x, y, high=12, post="gunmetal2", light="window"):
    n.drum(x, y, 4, 0, 2, post)
    n.drum(x, y, 1.2, 2, high, post)
    n.ball(x, y, high + 3, 3.6, light)


def prospector():
    s = S["opt"]
    n = bay("prospector", "box", 0.5)
    n.deck(s, ("ter_gravel", "ter_gravel", "opt_iron"))
    r = np.random.RandomState(2).rand(*n.X.shape)
    n.on(n.room & (r > 0.75), "ter_dirt")
    n.on(n.room & (r > 0.985), "gold")
    n.glass(s)
    for k in range(9):                                         # ties, rails, the stop
        n.box(-0.62, -1.3 + k * 0.28, 0.62, -1.17 + k * 0.28, 0, 2, "bark")
    for sx in (-1, 1):
        n.box(sx * 0.42 - 0.04, -1.35, sx * 0.42 + 0.04, 1.2, 2, 4, "steel2")
        for y in (-0.75, 0.1):
            n.axle(sx * 0.42 - 0.06, sx * 0.42 + 0.06, y, 5, 8, "gunmetal")
            n.axle(sx * 0.42 - 0.08, sx * 0.42 + 0.08, y, 2, 8, "steel")
    n.box(-0.55, -1.42, 0.55, -1.28, 0, 12, "hazard")
    n.box(-0.58, -1.05, 0.58, 0.4, 8, 24, "opt_iron")          # the cart, its load
    n.box(-0.62, -1.09, 0.62, 0.44, 22, 25, "opt_yellow2")
    for x in (-0.35, 0.0, 0.35):
        n.box(x - 0.03, 0.38, x + 0.03, 0.44, 8, 23, "opt_yellow2")
    rnd = random.Random(4)
    for k in range(34):
        n.ball(rnd.uniform(-0.45, 0.45), rnd.uniform(-0.92, 0.28), rnd.uniform(22, 27), rnd.uniform(3, 5.5), ("rock3", "rock4", "rock2", "gold", "gold2", "brass")[k % 6])
    n.pipe([(1.05, -0.9, 3), (1.05, 0.05, 6)], 1.3, "wood_warm")
    n.pipe([(0.8, 0.0, 5), (1.05, 0.08, 7), (1.3, 0.0, 5)], 1.6, "bare_metal")
    lamp(n, -1.05, -0.2, 8)
    n.drum(-1.05, 0.65, 8, 0, 3, "steel2", 11)
    n.drum(-1.05, 0.65, 7, 2, 3.4, "ter_gravel")
    for k in range(5):
        n.drum(-1.05 + 0.12 * math.cos(k * 1.3), 0.65 + 0.12 * math.sin(k * 1.3), 1, 3, 4.4, "gold")
    return n.m


def mule():
    s = S["atl"]
    n = Nose("mule")
    n.deck(s, ("floor3", "dark", "floor2"))
    n.close(s, 28)
    n.step(s)
    # the horns, longest in the middle
    n.box(-1.35, -0.2, 1.35, 0.1, 0, 12, "atlas_green2")
    n.box(-1.4, -0.24, 1.4, 0.14, 11, 13, "atlas_cream")
    for k in range(11):
        x = -1.2 + k * 0.24
        long = 1.45 - abs(k - 5) * 0.17
        n.barrel(x, -0.1 - long * 0.0, 0.55, 2.0, 17, "bare_metal")
        n.barrel(x, 0.35, 0.7, 5 - abs(k - 5) * 0.25, 17, "gold" if k % 2 == 0 else "bare_metal", 1.6)
        n.barrel(x, 0.66, 0.71, 3.4 - abs(k - 5) * 0.2, 17, "dark")
        n.pipe([(x, -0.1, 17), (x, -0.15 - long * 0.45, 13)], 1.3, "brass" if k % 2 else "copper")
    n.barrel(0, -1.5, -0.45, 9, 11, "red2")                    # the air tank they share
    for y in (-1.3, -0.7):
        n.barrel(0, y, y + 0.08, 9.8, 11, "steel2")
    n.barrel(0, -0.5, -0.42, 4, 11, "ivory")
    for sx in (-1, 1):                                         # atlas on one side, plates from everywhere on the other
        n.box(sx * 1.45 - 0.35, 0.85, sx * 1.45 + 0.35, 1.45, 0, 9, "wood_warm2")
    n.box(-1.78, 0.9, -1.46, 1.4, 9, 11, "ivory")
    n.box(-1.44, 0.9, -1.12, 1.4, 9, 11, "ivory2")
    n.pipe([(-1.7, 1.3, 11), (-1.5, 1.05, 11), (-1.3, 1.15, 11), (-1.18, 0.95, 11)], 0.7, "red2")
    for k, c in enumerate(("opt_yellow2", "blue2", "ivory2", "leaf2")):
        n.box(1.15 + k * 0.06, 0.92 + k * 0.1, 1.55 + k * 0.06, 1.08 + k * 0.1, 9 + k, 10 + k, c)
    return n.m


def cutter():
    s = S["opt"]
    n = bay("cutter", "box", 0.5)
    n.deck(s, ("opt_iron", "dark", "opt_iron2"))
    n.glass(s)
    rnd = random.Random(8)
    bands = ("rock2", "rock3", "ter_sand", "rock4", "rusty", "ivory2", "st_slate", "ter_dirt", "st_haze2", "teal2", "gold", "ember")
    for t, y0 in enumerate((-1.25, -0.4, 0.45)):              # three trays, a step down each
        z = 12 - t * 5
        n.box(-1.1, y0, 1.1, y0 + 0.78, 0, z, "wood_warm2")
        n.box(-1.13, y0 + 0.74, 1.13, y0 + 0.8, 0, z + 3, "wood_warm")
        for k in range(4):
            y = y0 + 0.1 + k * 0.17
            x = -1.05
            while x < 1.02:
                w = min(rnd.uniform(0.1, 0.42), 1.05 - x)
                n.axle(x, x + w, y, 2.6, z + 2.6, rnd.choice(bands))
                x += w
                if rnd.random() < 0.3:
                    x += 0.04
        n.box(-0.14, y0 + 0.79, 0.14, y0 + 0.82, z - 3, z + 1, "ivory")
    n.drum(1.25, -0.9, 4, 0, 16, "opt_yellow", 4)              # one that came up with the bit still on
    n.drum(1.25, -0.9, 5, 14, 20, "bare_metal", 2)
    n.box(-1.36, 0.3, -1.16, 0.6, 0, 4, "ivory")
    return n.m


def sparrow():
    s = S["hlx"]
    n = bay("sparrow", "prow", 0.8)
    n.deck(s, ("umbra_black2", "umbra_black2", "steel2"))
    n.on(n.room & ((np.floor(n.X * 5) + np.floor(n.Y * 5)) % 2 == 0), "helix_white2")
    n.glass(s)

    def cup(x, y, z, r, c, hi=16):
        n.drum(x, y, r * 0.9, z, z + 2, "wood_warm2")
        n.drum(x, y, r * 0.55, z + 2, z + 3, c)
        n.drum(x, y, 1.3, z + 3, z + hi * 0.45, c)
        n.drum(x, y, r * 0.45, z + hi * 0.45, z + hi, c, r)
        n.drum(x, y, r * 0.75, z + hi - 1, z + hi + 0.5, "dark")
        for sx in (-1, 1):
            n.pipe([(x + sx * r / 34, y, z + hi - 1), (x + sx * (r + 4) / 32, y, z + hi - 3), (x + sx * r * 0.6 / 32, y, z + hi * 0.55)], 0.9, c)
    for k, (w, y0) in enumerate(((1.0, -0.75), (0.68, -0.95), (0.36, -1.12))):
        n.box(-w, y0 - 0.2, w, 0.55 - k * 0.45, k * 6, k * 6 + 6, "helix_white")
        n.box(-w, 0.52 - k * 0.45, w, 0.56 - k * 0.45, k * 6 + 3, k * 6 + 5, "helix_cyan")
    cup(0, -0.75, 18, 9, "gold", 19)
    cup(-0.5, -0.1, 12, 5.5, "bare_metal", 14)
    cup(0.5, -0.1, 12, 5.5, "copper", 14)
    for x, c in ((-0.8, "gold"), (-0.38, "copper"), (0.0, "gold2"), (0.4, "bare_metal"), (0.8, "gold")):
        cup(x, 0.35, 6, 4, c, 10)
    for sx, c in ((-1, "red2"), (1, "blue2")):                 # rosettes, a helmet
        n.drum(sx * 1.15, 0.75, 5, 0, 2, c)
        n.drum(sx * 1.15, 0.75, 3, 2, 3, "ivory")
    return n.m


def pilgrim():
    s = S["crv"]
    n = bay("pilgrim", "bow", 0.8)
    n.deck(s, ("bark2", "bark", "bark"))
    n.planks(("wood_warm2", "bark2"), "bark", 8)
    q = n.spot(0, -0.35, 1.02)
    n.on(q, "ter_gravel", 2)
    n.on(q & (np.random.RandomState(3).rand(*q.shape) > 0.7), "ter_rego2", 2)
    n.glass(s, 18)
    z = 1.0
    for k, (r, c) in enumerate(((17, "rock3"), (14, "st_haze"), (13, "ter_sand"), (10, "rock2"), (9, "rusty"), (6.5, "st_haze2"), (4.5, "oru_lilac2"), (3, "ivory"))):
        n.ball(0.03 * math.sin(k * 2.2), -0.4 + 0.03 * math.cos(k * 1.7), z + r * 0.35, (r, r * 0.85, r * 0.42), c)
        z += r * 0.68
    for k in range(13):                                        # smaller ones round it, still being sorted
        a = k * TAU / 13
        n.ball(0.86 * math.cos(a), -0.35 + 0.86 * math.sin(a), 3, (2.6 + k % 3, 2.4 + k % 2, 2.4), ("rock4", "teal2", "ter_dust", "ember", "st_slate", "oru_orchid")[k % 6])
    for sx in (-1, 1):                                         # flags from the poles to the point of the bow
        n.drum(sx * 1.2, 0.6, 1.3, 0, 32, "wood_warm")
        n.drum(sx * 0.62, -1.3, 1.3, 0, 32, "wood_warm")
        for k in range(9):
            t = k / 8.0
            x, y, zz = sx * (1.2 - 0.58 * t), 0.6 - 1.9 * t, 31 - 6 * math.sin(math.pi * t)
            n.box(x - 0.03, y - 0.1, x + 0.03, y + 0.08, zz - 7, zz, ("blue2", "ivory", "red2", "leaf1", "ochre")[k % 5])
    n.drum(-1.0, 0.95, 5, 0, 4, "corv_gold", 6)
    n.pipe([(-1.0, 0.95, 3), (-0.95, 0.9, 12)], 0.8, "bark2")
    n.drum(1.0, 0.95, 5, 0, 8, "ivory")
    n.pipe([(1.0, 0.95, 8), (1.0, 0.95, 11)], 0.8, "ember")
    return n.m


def kestrel():
    s = S["war"]
    n = bay("kestrel", "prow", 0.6)
    n.deck(s, ("floor3", "dark", "hdeck2"), [(-0.3, -1.4, 0.3, 1.0)])
    n.glass(s)
    d = None
    for sx in (-1, 1):
        x = sx * 0.72
        n.drum(x, -0.1, 19, 0, 9, "war_gun2")
        n.drum(x, -0.1, 17, 8, 10, "dark")
        d, a = polar(n, x, -0.1)
        for k in range(150):                                   # shells laid nose out, round and round
            t = k * 0.21
            r = 0.13 + t * 0.0125
            if r > 0.5:
                break
            n.drum(x + r * math.cos(t), -0.1 + r * math.sin(t), 1.7, 9, 14, "brass")
            n.drum(x + r * math.cos(t), -0.1 + r * math.sin(t), 0.9, 14, 16, "copper")
        n.drum(x, -0.1, 3.4, 9, 18, "war_red")
        q = (d < 0.62) & (d > 0.56)
        n.m.g[q, DECK + 9:DECK + 12] = M["war_red2"]
        for k in range(11):                                    # the belt up to the gun
            y = -0.62 - k * 0.075
            xx = x - sx * 0.02 * k
            n.box(xx - 0.14, y - 0.03, xx + 0.06, y + 0.025, 11, 14, "brass")
            n.box(xx + 0.06, y - 0.02, xx + 0.13, y + 0.02, 11.5, 13.5, "copper")
        n.barrel(sx * 0.52, -1.6, -1.05, 5, 12, "war_gun")
    n.box(-0.22, 0.2, 0.22, 0.75, 0, 11, "war_gun")            # rounds counter
    n.box(-0.18, 0.74, 0.18, 0.78, 4, 9, "lamp_red_dim")
    for sx in (-1, 1):
        n.box(sx * 1.12 - 0.2, 0.7, sx * 1.12 + 0.2, 1.15, 0, 9, "olive2")
        n.box(sx * 1.12 - 0.05, 1.14, sx * 1.12 + 0.05, 1.18, 3, 6, "stencil")
    return n.m


def hound():
    s = S["war"]
    n = bay("hound", "box", 0.5)
    n.deck(s, ("floor2", "dark", "umbra_black"))
    n.glass(s)
    n.drum(0, -0.3, 33, 0, 9, "war_gun")
    n.drum(0, -0.3, 34, 8, 11, "war_gun2")
    d, a = polar(n, 0, -0.3)
    scope = d < 0.96
    n.m.g[scope, DECK + 10:DECK + 12] = 0
    n.m.g[scope, DECK + 9] = M["pine2"]
    n.m.g[scope & (np.abs(a - 300) < 24), DECK + 9] = M["leaf2"]
    n.m.g[scope & (np.abs(a - 318) < 8), DECK + 9] = M["leaf1"]
    n.m.g[scope & ((np.abs(np.mod(d, 0.3) - 0.15) < 0.018) | (np.abs(n.X) < 0.018) | (np.abs(n.Y + 0.3) < 0.018)), DECK + 9] = M["lamp_green_dim"]
    n.m.g[scope & (np.abs(a - 326) * d < 1.6), DECK + 9] = M["lamp_green"]
    for x, y, c in ((0.42, -0.72, "lamp_red"), (-0.35, -0.6, "ivory"), (-0.5, 0.05, "ivory"), (0.2, 0.2, "ivory"), (0.62, -0.1, "ivory")):
        n.drum(x, y, 1.9, 9, 11, c)
    dd, _ = polar(n, 0.42, -0.72)
    n.m.g[(np.abs(dd - 0.13) < 0.02), DECK + 9] = M["lamp_red"]
    for k in range(16):
        t = k * TAU / 16
        n.box(math.cos(t) * 1.02 - 0.03, -0.3 + math.sin(t) * 1.02 - 0.03, math.cos(t) * 1.02 + 0.03, -0.3 + math.sin(t) * 1.02 + 0.03, 11, 12, "war_red")
    for sx in (-1, 1):                                         # posters rolled, handcuffs, cold coffee
        n.box(sx * 1.12 - 0.22, 0.85, sx * 1.12 + 0.22, 1.3, 0, 8, "olive2")
        n.drum(sx * 1.12, 1.05, 2.6, 8, 12, "ivory" if sx > 0 else "steel")
    return n.m


def talon():
    s = S["war"]
    n = Nose("talon")
    n.deck(s, ("war_gun2", "hdeck", "war_gun"))
    n.close(s, 26)
    n.step(s)
    rnd = np.random.RandomState(12)
    cs = ("red2", "rust", "ochre", "opt_yellow", "leaf1", "teal", "blue2", "umbra_violet", "neon_pink2", "ivory")
    for k in range(60):
        x, y = rnd.uniform(-2, 2), rnd.uniform(-2, 1.5)
        n.on(n.spot(x, y, rnd.uniform(0.02, 0.09)) & n.full, cs[k % 10])
    big = n.full & (np.hypot((n.X + 0.1) * 0.8, n.Y - 0.6) + 0.06 * np.sin(n.X * 9) + 0.05 * np.sin(n.Y * 12) < 0.45)
    n.on(big, "teal")
    # tins on steps, the colours in order
    for row in range(3):
        y, z = -0.35 - row * 0.42, 5 + row * 7
        w = min(n.half(y) - 0.42, 1.45)
        n.box(-w, y - 0.2, w, y + 0.2, 0, z, "wood_warm2")
        k, x = 0, -w + 0.16
        while x < w - 0.08:
            c = cs[(k + row * 3) % 10]
            n.drum(x, y, 4.2, z, z + 8, "bare_metal")
            n.drum(x, y, 4.5, z + 2, z + 6, c)
            n.drum(x, y, 3.4, z + 7, z + 9, c)
            x += 0.31
            k += 1
    n.drum(-0.45, 0.62, 5, 0, 8, "bare_metal")                 # the one that went over
    n.drum(-0.45, 0.62, 4, 7, 9, "teal")
    for k, c in enumerate(("red2", "ochre", "ivory")):
        n.pipe([(0.35 + k * 0.17, 0.3, 1.5), (0.45 + k * 0.17, 0.75, 1.5)], 1, "wood_warm")
        n.box(0.3 + k * 0.17, 0.12, 0.4 + k * 0.17, 0.32, 0.5, 3, c)
    return n.m


def swift():
    """The attitude ball, and what tells it which way is up. Air comes in at
    the tip, one duct brings it aft and forks round the ball; rams work the
    canards off the same frames. Speed to port of it, load to starboard."""
    s, pal = S["hlx"], PAL["hlx"]
    n = bay("swift", "bow", 0.7)
    n.deck(s, ("gunmetal", "gunmetal2", "steel2"), [(-1.1, -1.35, 1.1, -0.5)])
    for y in (-1.4, -0.75):
        P.frame(n, pal, y, 4, 12, 0.1)
    # the air: in at the tip, a filter, a fork to either side of the ball
    P.duct(n, pal, 0, -1.62, -0.95, 8, 10, None, 7, 1)
    n.barrel(0, -0.95, -0.6, 10.5, 10, "blue2")
    for y in (-0.9, -0.8, -0.7):
        n.barrel(0, y, y + 0.04, 11.2, 10, "helix_glow")
    for sx in (-1, 1):
        n.pipe([(sx * 0.2, -0.72, 10), (sx * 0.62, -0.66, 10), (sx * 0.95, -0.42, 9), (sx * 1.02, -0.2, 8)], 4.2, "helix_white2")
        n.pipe([(sx * 0.62, -0.66, 10), (sx * 0.68, -0.64, 10)], 5.4, "helix_cyan")
        P.tank(n, pal, sx * 0.72, -1.45, -0.92, 5, "line")
        n.pipe([(sx * 0.72, -1.2, 9), (sx * 0.25, -1.15, 13)], 1.5, "copper")
        P.ram(n, pal, (sx * 1.0, -0.88, 8), (sx * 1.28, -0.5, 8))
        P.valve(n, pal, sx * 0.46, -1.22, 14, 0.13)
    # the bank, and the ball in the middle of it
    P.bank(n, pal, -0.3, 1.62, 8)
    n.glass(s, 18)
    x0, y0, z0 = 0.0, 0.6, 12
    d, a = polar(n, x0, y0)
    n.m.g[d < 0.98, DECK:DECK + 11] = M["steel2"]
    n.m.g[(d < 0.98) & (d > 0.93), DECK + 7:DECK + 9] = M["helix_cyan"]
    n.m.g[d < 0.95, DECK + 11] = M["helix_white2"]
    n.m.g[d < 0.8, DECK + 1:DECK + 12] = M["dark"]
    for k in range(-6, 7):
        t = math.radians(270 + k * 15)
        big = k % 2 == 0
        n.pipe([(0.9 * math.cos(t), y0 + 0.9 * math.sin(t), 12), ((0.82 if big else 0.86) * math.cos(t), y0 + (0.82 if big else 0.86) * math.sin(t), 12)], 0.9 if big else 0.6, "gunmetal2")
    # the ball: sky over ground, banked, a ladder of pitch lines
    gx, gy, gz = n.m._grid()
    bx, by, bz = (gx - n.x(x0)) / 23.0, (gy - n.y(y0)) / 23.0, (gz - DECK - z0) / 23.0
    ball = bx ** 2 + by ** 2 + bz ** 2 < 1
    bank = math.radians(14)
    up = -bx * math.sin(bank) + by * math.cos(bank)
    along = bx * math.cos(bank) + by * math.sin(bank)
    n.m.fill(ball, "blue2")
    n.m.fill(ball & (up > 0.0), "helix_cyan")
    n.m.fill(ball & (up < -0.1), "opt_iron")
    n.m.fill(ball & (np.abs(up + 0.05) < 0.05), "helix_white")
    for k, w in ((-0.68, 0.3), (-0.48, 0.18), (-0.28, 0.3), (0.2, 0.18), (0.42, 0.3), (0.64, 0.18)):
        n.m.fill(ball & (np.abs(up - k) < 0.042) & (np.abs(along) < w), "helix_white" if k > 0 else "ochre")
    # her own wings, fixed over it, and the bearings it turns in
    for sx in (-1, 1):
        n.box(sx * 0.86 - 0.1, y0 - 0.14, sx * 0.86 + 0.1, y0 + 0.14, 11, 25, "steel2")
        n.box(sx * 0.86 - 0.1, y0 - 0.14, sx * 0.86 + 0.1, y0 + 0.14, 25, 27, "helix_cyan")
        n.pipe([(sx * 0.8, y0 + 0.06, 27), (sx * 0.62, y0 + 0.06, 33), (sx * 0.36, y0 + 0.06, 36), (sx * 0.27, y0 + 0.15, 35)], 1.2, "lamp_amber")
        # a ladder let into the bank either side, a small gauge under it
        at, c = ((0.62, "lamp_green"), (0.38, "lamp_amber"))[sx > 0]
        a0, a1 = sorted((sx * 1.05, sx * 1.42))
        flush(n, pal, a0, -0.12, a1, 0.98, 8)
        for k in range(9):
            b0, b1 = sorted((sx * 1.11, sx * (1.23 if k % 2 == 0 else 1.17)))
            n.box(b0, 0.88 - k * 0.11, b1, 0.91 - k * 0.11, 8, 9, "helix_white")
        b0, b1 = sorted((sx * 1.27, sx * 1.35))
        n.box(b0, 0.9 - at * 0.95, b1, 0.92, 8, 9, c)
        n.box(sx * 1.3 - 0.07, 0.86 - at * 0.95, sx * 1.3 + 0.07, 0.92 - at * 0.95, 8, 11, "helix_white")
        P.gauge(n, pal, sx * 1.24, 1.24, 0.17, 9, 2.2 if sx > 0 else 4.4)
    n.ball(0, y0 + 0.06, 37, 1.6, "lamp_amber")
    return n.m


def vesper():
    s = S["umb"]
    n = Nose("vesper")
    n.deck(s, ("st_moss2", "st_moss2", "st_moss"))
    r = np.random.RandomState(9).rand(*n.X.shape)
    n.on(n.full & (r > 0.6), "st_moss3")
    n.on(n.full & (r > 0.9), "ter_moss")
    n.close(s, 26)
    n.step(s)
    for x, y, w in ((0.15, 1.15, 0.26), (-0.2, 0.55, 0.24), (0.2, 0.0, 0.22)):
        n.on(n.spot(x, y, w), "st_slate", 2)
        n.on(n.spot(x, y, w * 0.8), "st_ash", 2)
    n.ball(0, -1.05, 5, (18, 17, 11), "st_ash")                # the basin
    q = n.spot(0, -1.05, 0.38)
    n.m.g[q, DECK + 11:DECK + 20] = 0
    n.m.g[q, DECK + 11] = M["st_teal2"]
    d, _ = polar(n, 0.08, -1.0)
    n.m.g[q & (np.abs(np.mod(d, 0.13) - 0.06) < 0.02), DECK + 11] = M["st_haze2"]
    for k in range(6):                                         # the bamboo that fills it
        n.barrel(-0.5 + k * 0.0, -2.35 + k * 0.2, -2.17 + k * 0.2, 2.6, 22 - k * 0.8, "leaf1" if k % 2 else "ter_grass1")
    n.pipe([(-0.5, -1.2, 18), (-0.22, -1.08, 16)], 2.0, "ter_grass1")
    n.drum(-0.2, -1.07, 1, 11, 16, "st_haze2")
    n.pipe([(0.35, -0.75, 15), (0.55, -0.35, 17)], 0.9, "wood_warm")   # the ladle
    n.drum(0.33, -0.8, 2.6, 13, 17, "wood_warm")
    n.box(0.72, -0.35, 1.0, -0.07, 0, 4, "st_slate")           # a stone lantern
    n.box(0.76, -0.31, 0.96, -0.11, 4, 12, "window")
    n.box(0.68, -0.39, 1.04, -0.03, 12, 15, "st_slate")
    n.drum(0.86, -0.21, 3, 15, 18, "st_slate")
    n.bush([(-0.85, -0.1, 4, (8, 8, 6)), (-0.6, -1.75, 4, (6, 7, 6)), (0.5, -1.95, 4, (6, 7, 6)), (-1.1, 0.75, 4, (8, 8, 6)), (1.1, 0.75, 4, (8, 8, 6))], 7, ("pine1", "pine2", "leaf2"), 0.25, "oru_lilac")
    n.box(-1.1, 1.25, -0.6, 1.6, 0, 5, "wood_warm2")
    return n.m


def gemini():
    s = S["war"]
    n = bay("gemini", "box", 1.0)
    n.deck(s, ("floor3", "dark", "hdeck2"))
    n.on(n.room & (n.X < 0), "blue2")
    n.on(n.room & (n.X >= 0), "red2")
    n.on(n.room & (np.abs(n.X) < 0.035), "ivory")
    n.on(n.room & (np.abs(np.abs(n.X) - 1.95) < 0.03) & (n.Y > -1.3), "ivory")
    n.glass(s)
    for x in (-1.1, 1.1):
        for y in (-1.0, 0.45):
            n.box(x - 0.05, y - 0.05, x + 0.05, y + 0.05, 0, 14, "gunmetal")
    n.box(-1.35, -1.1, 1.35, 0.6, 13, 16, "teal2")
    top = (np.abs(n.X) < 1.35) & (n.Y > -1.1) & (n.Y < 0.6)
    n.m.g[top & ((np.abs(n.X) > 1.3) | (n.Y < -1.05) | (n.Y > 0.55) | (np.abs(n.Y + 0.25) < 0.018)), DECK + 15] = M["ivory"]
    for k in range(23):                                        # the net
        y = -1.18 + k * 0.081
        n.box(-0.02, y, 0.02, y + 0.03, 16, 22, "ivory2")
    n.box(-0.025, -1.2, 0.025, 0.7, 21, 23, "ivory")
    for x, y, c in ((-1.0, 0.1, "blue"), (0.95, -0.65, "red")):
        n.drum(x, y, 4.6, 16, 18, c)
        n.pipe([(x, y + 0.12, 17), (x, y + 0.34, 17)], 1.1, "wood_warm")
    n.ball(0.45, -0.1, 22, 1.8, "ivory")
    for sx, c in ((-1, "blue"), (1, "red")):                   # the score, on two boards that don't agree
        n.box(sx * 1.75 - 0.22, -1.15, sx * 1.75 + 0.22, -1.05, 4, 20, "umbra_black2")
        for k in range(3 if sx < 0 else 5):
            n.box(sx * 1.75 - 0.16 + k * 0.07, -1.06, sx * 1.75 - 0.13 + k * 0.07, -1.02, 9, 15, c)
    # her side squared away; his not
    for k in range(3):
        n.box(-2.1, 0.0 + k * 0.4, -1.75, 0.3 + k * 0.4, 0, 9, "helix_white2")
        n.box(-2.08, 0.28 + k * 0.4, -1.77, 0.32 + k * 0.4, 3, 6, "blue2")
    rnd = random.Random(3)
    for k in range(12):
        x, y = rnd.uniform(1.55, 2.1), rnd.uniform(-0.3, 1.2)
        n.ball(x, y, 2, (rnd.uniform(3, 6), rnd.uniform(2, 4), 2.4), ("fabric_rust", "ochre", "ivory2", "teal2", "bark2", "red")[k % 6])
    return n.m


def skiff():
    s = S["opt"]
    n = bay("skiff", "step", 0.6)
    n.deck(s, ("opt_iron", "dark", "rusty"))
    n.planks(("wood_warm2", "rusty", "bark"), "bark2", 9)
    n.glass(s, 20)
    for sx in (-1, 1):
        n.drum(sx * 1.15, -0.0, 1.4, 0, 32, "gunmetal")
    n.pipe([(-1.15, -0.0, 31), (0, -0.0, 29), (1.15, -0.0, 31)], 0.7, "ivory2")
    for k, (x, w, h, c) in enumerate(((-0.92, 0.1, 10, "ivory"), (-0.68, 0.1, 10, "fabric_rust"), (-0.3, 0.22, 15, "teal2"), (0.2, 0.2, 13, "red2"), (0.55, 0.08, 8, "ochre"), (0.75, 0.08, 8, "ochre"), (0.96, 0.1, 11, "fabric_oat"))):
        n.box(x - w, -0.03, x + w, 0.03, 29 - h, 29, c)
        n.box(x - 0.02, -0.04, x + 0.02, 0.05, 28, 31, "wood_warm")
    n.box(-0.95, -1.5, 0.95, -0.95, 0, 9, "wood_warm")         # tomatoes, doing better than expected
    n.box(-0.9, -1.45, 0.9, -1.0, 8, 10, "ter_soil")
    n.bush([(-0.65, -1.2, 14, (7, 6, 7)), (0.0, -1.22, 16, (7, 6, 8)), (0.65, -1.2, 14, (7, 6, 7))], 5, ("leaf1", "leaf2", "leaf3"), 0.25)
    for x, y, z in ((-0.7, -1.0, 13), (-0.5, -1.02, 18), (0.05, -1.0, 15), (0.2, -1.02, 20), (0.6, -1.0, 12), (0.75, -1.02, 17), (-0.12, -1.0, 11)):
        n.ball(x, y, z, 2.5, "red")
    n.drum(-0.7, 0.55, 10, 0, 8, "bare_metal", 11)
    n.drum(-0.7, 0.55, 9, 7, 8.6, "st_haze2")
    for x, y in ((-0.8, 0.5), (-0.62, 0.62), (-0.7, 0.4)):
        n.ball(x, y, 9, 2.6, "ivory")
    n.box(0.45, 0.35, 1.1, 0.8, 0, 9, "ochre2")
    n.box(0.5, 0.4, 1.05, 0.75, 9, 11, "ivory2")
    return n.m


def barnacle():
    s = S["tid"]
    n = bay("barnacle", "bow", 1.2)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("wood_warm2", "wood_warm"), "bark2", 8)
    n.glass(s)
    d = np.hypot(n.X / 1.7, (n.Y + 0.25) / 1.1) + 0.05 * np.sin(np.arctan2(n.Y + 0.25, n.X) * 7)
    rnd = np.random.RandomState(6).rand(*d.shape)
    stone = d < 1.0
    n.m.g[stone, DECK:DECK + 9] = M["rock2"]
    n.m.g[stone & (rnd > 0.55), DECK + 8:DECK + 10] = M["rock3"]
    pool = d < 0.8
    n.m.g[pool, DECK + 6:DECK + 11] = 0
    n.m.g[pool, DECK + 5] = M["st_teal2"]
    n.m.g[pool & (d > 0.62), DECK + 5] = M["teal_glow_dim"]
    n.m.g[pool & (d > 0.73), DECK + 5] = M["ter_sand"]
    n.m.g[pool & (np.abs(np.mod(d * 9 + 0.4 * np.sin(n.X * 7), 1)) < 0.09), DECK + 5] = M["st_haze2"]
    r = random.Random(5)
    for x, y, c, hh in ((-0.85, -0.45, "neon_pink2", 11), (0.8, -0.5, "rust", 12), (-0.35, -0.75, "umbra_violet", 9), (0.35, 0.1, "ochre", 8), (1.0, 0.05, "neon_pink", 7), (-1.0, 0.1, "oru_lilac", 8)):
        for k in range(9):                                     # coral, branch by branch
            a = r.uniform(0, TAU)
            n.pipe([(x, y, 5), (x + 0.06 * math.cos(a), y + 0.05 * math.sin(a), 5 + hh * 0.5), (x + 0.17 * math.cos(a), y + 0.13 * math.sin(a), 5 + hh)], 1.1, c)
    for x, y, c in ((0.1, -0.35, "rust"), (-0.45, 0.25, "ochre")):  # starfish
        for k in range(5):
            a = k * TAU / 5
            n.pipe([(x, y, 6), (x + 0.15 * math.cos(a), y + 0.15 * math.sin(a), 6)], 1.4, c)
    for x, y in ((0.0, -0.7), (0.15, -0.62), (0.55, -0.15)):
        n.pipe([(x, y, 7), (x + 0.12, y, 7)], 1.2, "opt_yellow")
    n.drum(-1.75, 1.05, 9, 0, 6, "copper", 8)                  # the helmet, a net bag
    n.ball(-1.75, 1.05, 12, 8.5, "copper")
    n.barrel(-1.75, 1.2, 1.34, 4.4, 12, "brass")
    n.barrel(-1.75, 1.3, 1.36, 3.2, 12, "st_ink")
    n.coil(1.75, 1.0, 8, 0, 4, ("ochre", "ochre2"))
    return n.m


def outrider():
    s = S["hlx"]
    n = Nose("outrider")
    n.deck(s, ("floor2", "dark", "blue2"))
    n.close(s, 28)
    n.step(s)
    n.on(n.full & (n.Y > -0.1) & (n.Y < 1.2) & (np.mod(np.floor((n.X + n.Y) * 32), 14) < 7) & (np.abs(n.X) > 0.85), "opt_yellow")
    # the beacon: two lenses back to back on a turntable, under a cage
    n.drum(0, -0.45, 24, 0, 5, "helix_white2")
    n.drum(0, -0.45, 24.6, 3, 4, "blue2")
    n.gear(0, -0.45, 0.6, 5, 7, "gunmetal", 30, "steel", 6)
    n.box(-0.12, -0.75, 0.12, -0.15, 7, 26, "gunmetal2")
    for sx, c, c2 in ((-1, "lamp_blue", "blue"), (1, "lamp_red", "red2")):
        a, b = sorted((sx * 0.12, sx * 0.42))
        n.axle(a, b, -0.45, 9, 17, c2)
        a, b = sorted((sx * 0.4, sx * 0.48))
        n.axle(a, b, -0.45, 10.5, 17, "bare_metal")
        a, b = sorted((sx * 0.46, sx * 0.55))
        n.axle(a, b, -0.45, 8.5, 17, c)
        n.drum(sx * 0.3, -0.45, 5, 25, 27, c)
    for k in range(6):
        t = k * TAU / 6 + 0.5
        n.pipe([(0.72 * math.cos(t), -0.45 + 0.72 * math.sin(t), 5), (0.72 * math.cos(t), -0.45 + 0.72 * math.sin(t), 26), (0, -0.45, 33)], 0.9, "steel2")
    n.barrel(0, -1.9, -1.3, 7, 12, "gunmetal", 7)              # the siren, facing out
    n.barrel(0, -1.45, -1.2, 5, 12, "blue2")
    for x, y in ((-0.95, 0.65), (-1.15, 0.85), (1.05, 0.75)):
        n.drum(x, y, 5, 0, 2, "rust")
        n.drum(x, y, 3.6, 2, 14, "rust", 1)
        n.drum(x, y, 2.8, 6, 9, "ivory", 2.2)
    n.box(0.55, 0.65, 0.85, 0.95, 0, 7, "ivory2")
    return n.m


def gaff():
    s = S["opt"]
    n = bay("gaff", "step", 1.1)
    n.deck(s, ("rusty", "dark", "opt_iron"))
    n.planks(("bark", "wood_warm2", "bark2"), "umbra_black2", 9, False)
    n.glass(s, 22)
    # the cannon on its truck, run out
    n.box(-0.45, -0.75, 0.45, 0.35, 4, 9, "wood_warm2")
    for sx in (-1, 1):
        n.box(sx * 0.42 - 0.06, -0.8, sx * 0.42 + 0.06, 0.4, 4, 16, "wood_warm")
        for y in (-0.6, 0.2):
            n.axle(sx * 0.55 - 0.05, sx * 0.55 + 0.05, y, 5, 5, "bark")
            n.axle(sx * 0.55 - 0.07, sx * 0.55 + 0.07, y, 2, 5, "gunmetal")
    n.barrel(0, -1.75, 0.45, 10.5, 18, "gold", 7)
    for y, r in ((-1.75, 9), (-1.1, 9.4), (-0.45, 10.8), (0.1, 11.4)):
        n.barrel(0, y, y + 0.09, r, 18, "brass")
    n.barrel(0, 0.45, 0.6, 7, 18, "gold", 10)
    n.ball(0, 0.68, 18, 3.6, "brass")
    n.drum(0, 0.2, 1.3, 27, 31, "ember")
    # balls in a stand, powder, a rammer, a chest that won't shut
    for k in range(10):
        r, c = (0, k) if k < 4 else ((1, k - 4) if k < 7 else ((2, k - 7) if k < 9 else (3, 0)))
        n.ball(-1.55 + (c + r * 0.5) * 0.24, 0.05, 4 + r * 6, 4, "gunmetal" if k % 3 else "umbra_black2")
    n.keg(1.35, -0.7, 8, 16, "wood_warm2", "gunmetal", "umbra_black2")
    n.keg(1.7, -0.2, 8, 16, "wood_warm2", "gunmetal")
    n.pipe([(-0.95, -1.3, 2), (-0.95, 0.35, 2)], 1.2, "wood_warm")
    n.barrel(-0.95, -1.5, -1.25, 3.4, 3, "fabric_oat")
    n.chest(1.1, 0.4, 1.95, 1.0, 0, 9, "bark", "brass")
    n.drum(1.52, 0.68, 9, 8, 11, "gold", 4)
    for x, y, c in ((1.3, 0.6, "red"), (1.7, 0.75, "teal"), (1.5, 0.85, "ivory")):
        n.ball(x, y, 11, 1.8, c)
    n.box(-1.95, 0.75, -1.15, 0.8, 2, 20, "umbra_black2")      # a flag nobody signed for
    n.box(-1.7, 0.79, -1.4, 0.82, 8, 14, "red2")
    n.drum(-2.0, 0.77, 1.3, 0, 26, "wood_warm")
    return n.m


def tusker():
    s = S["war"]
    n = bay("tusker", "box", 0.5)
    n.deck(s, ("fabric_oat2", "fabric_oat2", "fabric_oat"))
    d, a = polar(n, 0, -0.2)
    n.on(n.room & (np.abs(d - 0.95) < 0.05), "red2")
    n.on(n.room & (np.abs(d - 0.8) < 0.025), "blue2")
    n.glass(s)
    for sx in (-1, 1):                                         # the gong in its frame
        n.box(sx * 0.82 - 0.07, -0.85, sx * 0.82 + 0.07, -0.65, 0, 36, "red2")
        n.box(sx * 0.82 - 0.12, -1.0, sx * 0.82 + 0.12, -0.5, 0, 3, "war_red2")
    n.box(-0.98, -0.86, 0.98, -0.64, 33, 37, "red2")
    n.barrel(0, -0.8, -0.7, 17, 17, "brass")
    n.barrel(0, -0.72, -0.64, 14, 17, "gold")
    n.barrel(0, -0.67, -0.58, 5, 17, "brass")
    gx, gy, gz = n.m._grid()
    face = (np.hypot(gx, gz - DECK - 17) < 10) & (np.hypot(gx, gz - DECK - 17) > 9)
    n.m.fill(face & (np.abs(gy - n.y(-0.65)) < 2.5), "ochre2")
    n.pipe([(0.45, 0.1, 6), (0.75, 0.35, 3)], 1.2, "wood_warm")
    n.ball(0.4, 0.06, 6, 4, "ivory")
    for x, c in ((-0.85, "red"), (-0.55, "red2")):             # gloves, a belt with too much gold on it
        n.ball(x, 0.25, 4, (4.6, 5.5, 4.5), c)
        n.box(x - 0.1, 0.38, x + 0.1, 0.55, 1, 6, "ivory")
    n.box(-0.35, 0.62, 0.6, 0.85, 0, 7, "umbra_black2")
    n.box(-0.32, 0.65, 0.57, 0.82, 7, 9, "red2")
    n.box(-0.02, 0.62, 0.27, 0.85, 8, 10, "gold")
    for x in (-0.2, 0.45):
        n.drum(x, 0.73, 2.4, 8, 10, "gold2")
    n.drum(1.15, 0.7, 6, 0, 10, "bare_metal")
    n.drum(1.15, 0.7, 5, 9, 11, "st_haze2")
    return n.m


def stiletto():
    s = S["war"]
    n = bay("stiletto", "prow", 0.95)
    n.deck(s, ("floor3", "dark", "umbra_black"))
    n.on(n.room & (np.abs(n.Y - 0.85) < 0.04), "ivory")
    n.glass(s)
    # a target painted right up in the point
    d, a = polar(n, 0, -1.35)
    q = n.room & (d < 0.62)
    n.on(q, "umbra_black")
    seg = np.floor((a + 9) / 18).astype(int) % 2 == 0
    n.on(q & (d < 0.55), "ivory2")
    n.on(q & (d < 0.55) & seg, "umbra_black2")
    n.on(q & (np.abs(d - 0.52) < 0.03), "red2")
    n.on(q & (np.abs(d - 0.52) < 0.03) & seg, "leaf2")
    n.on(q & (d < 0.1), "red")
    # and the dart, on a cradle
    n.barrel(0, -1.3, -0.75, 1.4, 16, "bare_metal", 0.8)
    n.barrel(0, -0.78, 0.05, 6, 16, "brass", 4)
    for k in range(7):
        n.barrel(0, -0.6 + k * 0.09, -0.56 + k * 0.09, 6.4, 16, "ochre2")
    n.barrel(0, 0.05, 0.5, 2.4, 16, "umbra_black2")
    for k in range(4):
        t = k * TAU / 4 + TAU / 8
        for q2 in range(13):
            r = q2 / 32.0
            n.box(r * math.cos(t) - 0.03, 0.42 + abs(q2 - 6) * 0.012, r * math.cos(t) + 0.03, 0.98 - abs(q2 - 9) * 0.02, 16 + r * math.sin(t) * 32 - 1, 16 + r * math.sin(t) * 32 + 1, "red2" if k % 2 else "ivory")
    for y in (-0.55, 0.1):
        n.box(-0.32, y - 0.06, 0.32, y + 0.06, 0, 10, "gunmetal")
        n.box(-0.36, y - 0.08, -0.2, y + 0.08, 10, 14, "war_red2", True)
    for sx in (-1, 1):
        n.box(sx * 0.98 - 0.16, 0.15, sx * 0.98 + 0.16, 0.7, 0, 8, "wood_warm2")
        for k in range(3):
            n.drum(sx * 0.98, 0.25 + k * 0.17, 1.6, 8, 13, ("red2", "ivory", "blue2")[k])
    return n.m


def partisan():
    s = S["war"]
    n = bay("partisan", "bow", 0.8)
    n.deck(s, ("st_ink", "st_ink2", "st_ink2"))
    d, a = polar(n, 0, -0.4)
    n.on(n.room & (np.abs(np.mod(d * 2.4 + a / 360.0, 1.0) - 0.5) < 0.09) & (d < 1.6), "st_slate")
    n.glass(s, 18)
    n.drum(0, -0.4, 18, 0, 6, "wood_warm2")                    # the jar: cloud above, sea below
    n.drum(0, -0.4, 19, 5, 7, "brass")
    gx, gy, gz = n.m._grid()
    q = np.hypot(np.hypot(gx, gy - n.y(-0.4)), (gz - DECK - 21) * 1.05)
    n.m.fill(q < 15.5, "st_slate")
    n.m.fill((q < 15.5) & (gz - DECK < 13), "st_teal")
    r = random.Random(11)
    for k in range(26):
        t, h = r.uniform(0, TAU), r.uniform(0.0, 0.42)
        n.ball(h * math.cos(t), -0.4 + h * math.sin(t), 33 - h * 22 + r.uniform(-2, 1), r.uniform(3, 5), r.choice(("st_haze", "st_haze2", "st_slate", "st_haze")))
    for pts in (((0.05, 28), (-0.12, 23), (0.03, 21), (-0.1, 14)), ((0.2, 26), (0.3, 21), (0.2, 19), (0.28, 14))):
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            n.pipe([(x0, 0.08 - abs(x0) * 0.3, z0), (x1, 0.08 - abs(x1) * 0.3, z1)], 1.0, "neon_cyan")
    for k in range(4):
        t = k * TAU / 4 + 0.78
        n.pipe([(0.55 * math.cos(t), -0.4 + 0.55 * math.sin(t), 6), (0.5 * math.cos(t), -0.4 + 0.5 * math.sin(t), 24)], 1.2, "brass")
    for sx in (-1, 1):                                         # cups turning in a wind of their own, a vane
        n.drum(sx * 1.05, 0.45, 1.2, 0, 24, "steel2")
    for k in range(3):
        t = k * TAU / 3
        n.pipe([(-1.05, 0.45, 24), (-1.05 + 0.24 * math.cos(t), 0.45 + 0.2 * math.sin(t), 24)], 0.8, "steel")
        n.ball(-1.05 + 0.26 * math.cos(t), 0.45 + 0.22 * math.sin(t), 24, 2.8, "red2")
    n.box(0.78, 0.42, 1.32, 0.48, 24, 26, "brass")
    n.box(1.2, 0.42, 1.34, 0.48, 22, 28, "brass")
    n.box(-0.3, 0.7, 0.3, 1.0, 0, 7, "wood_warm")
    n.drum(0, 0.85, 4, 7, 9, "ivory")
    return n.m


def halyard():
    s = S["crv"]
    n = bay("halyard", "bow", 0.8)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("wood_warm2", "wood_warm"), "bark2", 7)
    n.glass(s, 18)
    # tubes: down from the bow, looping, into a brass bank of flaps
    n.box(-0.95, -0.15, 0.95, 0.2, 0, 16, "corv_navy")
    n.box(-0.99, -0.19, 0.99, 0.24, 15, 18, "corv_gold")
    for k in range(5):
        x = -0.72 + k * 0.36
        r = 0.5 - abs(k - 2) * 0.07
        n.pipe([(x, 0.05, 17), (x, -0.1, 24), (x * 1.0, -0.45, 27), (x * 0.95, -0.9, 24 - abs(k - 2)), (x * 0.8, -1.35, 16)], 3.4, "brass" if k % 2 else "copper")
        for y, z in ((-0.45, 27), (-0.9, 24 - abs(k - 2))):
            n.barrel(x * (1.0 if y > -0.5 else 0.95), y - 0.04, y + 0.04, 4.3, z, "gold")
        n.barrel(x, 0.2, 0.27, 4, 9, "gold")
        n.barrel(x, 0.25, 0.29, 3, 9, ("lamp_amber", "dark", "lamp_green", "dark", "dark")[k])
    for x, y, c in ((-0.6, 0.5, "red2"), (-0.35, 0.62, "ivory"), (0.35, 0.55, "blue2")):   # capsules
        n.axle(x - 0.12, x + 0.12, y, 3, 3, c)
        n.axle(x - 0.15, x - 0.11, y, 3.3, 3, "brass")
        n.axle(x + 0.11, x + 0.15, y, 3.3, 3, "brass")
    for sx in (-1, 1):
        n.box(sx * 1.12 - 0.17, 0.4, sx * 1.12 + 0.17, 0.9, 0, 8, "wood_warm")
        for k in range(4):
            n.box(sx * 1.12 - 0.12, 0.46 + k * 0.1, sx * 1.12 + 0.12, 0.49 + k * 0.1, 8, 12, "ivory" if k % 2 else "fabric_oat")
    return n.m


def bird(n, x, y, z, c, belly="ivory", face=1):
    n.ball(x, y, z + 2.6, (3.4, 2.4, 2.4), c)
    n.ball(x + face * 0.09, y + 0.02, z + 4.8, 1.8, c)
    n.box(x + face * 0.14 - 0.02, y, x + face * 0.14 + 0.03, y + 0.04, z + 4, z + 5, "ochre")
    n.pipe([(x - face * 0.08, y, z + 2.5), (x - face * 0.2, y - 0.02, z + 3.5)], 0.9, c)
    n.box(x - 0.03, y + 0.05, x + 0.06, y + 0.08, z + 1, z + 3, belly)


def petrel():
    s = S["hlx"]
    n = bay("petrel", "bow", 0.8)
    n.deck(s, ("ter_grass3", "ter_grass3", "ter_moss"))
    r = np.random.RandomState(4).rand(*n.X.shape)
    n.on(n.room & (r > 0.6), "ter_grass1")
    n.on(n.room & (r > 0.985), "ter_flower")
    n.on(n.room & (n.Y > 0.75), "ter_gravel")
    n.glass(s, 18)
    n.drum(0, -0.35, 11, 0, 3, "ter_conc")
    n.drum(0, -0.35, 5, 3, 14, "ter_conc2", 6)
    n.drum(0, -0.35, 14, 14, 18, "ter_conc", 21)
    n.drum(0, -0.35, 18, 16, 18, "st_teal2")
    d, _ = polar(n, 0.12, -0.3)
    q = (np.hypot(n.X, n.Y + 0.35) < 0.55)
    n.m.g[q & (np.abs(np.mod(d, 0.16) - 0.08) < 0.02), DECK + 17] = M["st_haze2"]
    bird(n, -0.45, -0.25, 18, "red2", "ivory", 1)
    bird(n, 0.5, -0.45, 18, "blue2", "ochre", -1)
    bird(n, 0.12, -0.15, 16, "opt_yellow", "ivory", -1)
    bird(n, -0.1, -0.9, 18, "bark2", "fabric_rust", 1)
    bird(n, -0.85, 0.5, 0, "gunmetal2", "ivory", 1)
    bird(n, 0.8, 0.55, 0, "fabric_rust", "ivory", -1)
    n.pipe([(1.0, -0.6, 0), (1.0, -0.6, 26)], 1.4, "bark")     # a feeder house
    n.box(0.72, -0.82, 1.28, -0.38, 24, 26, "wood_warm")
    n.box(0.8, -0.75, 1.2, -0.45, 26, 31, "wood_warm2")
    for k in range(4):
        n.box(0.7 + k * 0.05, -0.84 + k * 0.02, 1.3 - k * 0.05, -0.36, 31 + k, 32 + k, "red2")
    n.bush([(-1.05, -0.55, 5, (8, 9, 8)), (-0.6, -1.3, 4, (8, 6, 6)), (0.55, -1.35, 4, (8, 6, 6))], 3, bloom="ivory")
    return n.m


def tern():
    s = S["hlx"]
    n = bay("tern", "box", 0.5)
    n.deck(s, ("ivory", "neon_pink2", "ivory2"))
    n.on(n.room & ((np.floor(n.X * 4) + np.floor(n.Y * 4)) % 2 == 0), "teal2")
    n.glass(s)
    n.box(-1.15, -1.3, 1.15, 0.45, 0, 12, "helix_white2")
    n.box(-1.18, -1.33, 1.18, 0.48, 11, 14, "bare_metal")
    for x, y, r, c1, c2, c3 in ((-0.55, -0.72, 0.42, "neon_pink2", "ivory", "red2"), (0.55, -0.72, 0.42, "teal", "ivory", "leaf1"), (0.0, 0.0, 0.4, "fabric_oat", "bark2", "ivory")):
        d, a = polar(n, x, y)
        t = np.mod(a / 360 * 3 + d * 5.5, 1)
        q = d < r
        n.m.g[q, DECK + 12:DECK + 14] = 0
        z = 13 + np.floor((r - d) * 14).astype(int)
        for lo, hi, c in ((0, 0.55, c1), (0.55, 0.86, c2), (0.86, 1.01, c3)):
            for i, j in zip(*np.nonzero(q & (t >= lo) & (t < hi))):
                n.m.g[i, j, DECK + 11:DECK + z[i, j]] = M[c]
        n.m.g[(d >= r) & (d < r + 0.05), DECK + 13:DECK + 16] = M["bare_metal"]
        n.pipe([(x, y, 14), (x, y, 26)], 1.3, "steel2")        # the paddle's shaft, up to the beam
        n.ball(x, y, 26, 3, "red2")
    n.box(-0.62, -0.77, 0.62, -0.67, 25, 28, "helix_white")
    n.box(-0.05, -0.77, 0.05, 0.05, 25, 28, "helix_white")
    for k in range(7):                                         # cones in a stack each side
        for sx in (-1, 1):
            n.drum(sx * 1.05, 0.75, 1.5 + k * 0.05, k * 2, k * 2 + 3, "ochre2", 3.4)
    for k, c in enumerate(("red2", "neon_pink2", "bark2", "opt_yellow", "leaf1")):
        n.drum(-0.5 + k * 0.25, 0.72, 2.8, 0, 9, c)
        n.drum(-0.5 + k * 0.25, 0.72, 1.3, 9, 12, "ivory")
    return n.m


def starling():
    s = S["umb"]
    n = bay("starling", "bow", 0.8)
    n.deck(s, ("umbra_black", "umbra_black2", "umbra_black2"))
    cs = ("neon_pink2", "umbra_violet", "cyan_dim", "neon_violet", "neon_cyan2", "neon_amber2")
    u, v = np.floor(n.X * 2.6 + 50).astype(int), np.floor(n.Y * 2.6 + 50).astype(int)
    fu, fv = np.mod(n.X * 2.6 + 50, 1), np.mod(n.Y * 2.6 + 50, 1)
    tile = n.room & (n.Y < 1.0) & (fu > 0.09) & (fu < 0.91) & (fv > 0.09) & (fv < 0.91)
    k = (u * 7 + v * 5 + u * v) % 9
    for i, c in enumerate(cs):
        n.on(tile & (k == i), c, 1)
        n.on(tile & (k == i) & (np.abs(fu - 0.5) < 0.22) & (np.abs(fv - 0.5) < 0.22), "ivory" if i in (0, 2) else c, 1)
    n.glass(s, 18)
    for sx in (-1, 1):                                         # stacks that nobody outside can hear
        n.box(sx * 0.95 - 0.27, -0.9, sx * 0.95 + 0.27, -0.45, 0, 32, "umbra_black2")
        n.box(sx * 0.95 - 0.29, -0.92, sx * 0.95 + 0.29, -0.43, 31, 33, "umbra_violet")
        for z, r in ((9, 7), (23, 5.5)):
            n.barrel(sx * 0.95, -0.46, -0.41, r, z, "gunmetal")
            n.barrel(sx * 0.95, -0.43, -0.39, r - 2, z, "umbra_black")
            n.barrel(sx * 0.95, -0.41, -0.37, 2, z, "neon_pink" if z < 12 else "neon_cyan")
        n.box(sx * 1.05 - 0.16, 0.45, sx * 1.05 + 0.16, 0.75, 0, 5, "umbra_black2")
        n.pipe([(sx * 1.05 - 0.13, 0.6, 6), (sx * 1.05, 0.55, 11), (sx * 1.05 + 0.13, 0.6, 6)], 1, "ivory")
        for q in (-0.13, 0.13):
            n.ball(sx * 1.05 + q, 0.6, 6, 2.6, "neon_cyan" if sx < 0 else "neon_pink")
    n.drum(0, -1.0, 9, 0, 2, "umbra_black2")
    for k in range(7):                                         # a tower of light, no two rings the same
        n.drum(0, -1.0, 7 - k * 0.5, 2 + k * 4, 5 + k * 4, cs[k % 6])
        n.drum(0, -1.0, 3, 5 + k * 4, 6 + k * 4, "umbra_black2")
    return n.m


def flint():
    s = S["umb"]
    n = bay("flint", "bow", 1.2)
    n.deck(s, ("bark", "bark2", "bark2"))
    n.planks(("bark", "wood_warm2"), "bark2", 8)
    rug = np.hypot(n.X / 1.45, (n.Y + 0.15) / 1.0)
    n.on(rug < 1, "umbra_violet")
    n.on((rug < 0.93) & (rug > 0.86), "gold2")
    n.on((rug < 0.6) & (rug > 0.55), "gold2")
    n.glass(s, 22)
    rnd = random.Random(3)
    bk = ("red2", "teal2", "ochre2", "blue2", "leaf2", "bark2", "oru_plum2", "fabric_rust", "ivory2")
    # low shelves along the glass, every one full
    for x, y, w in ((-1.6, -0.3, 0.38), (1.6, -0.3, 0.38), (-1.1, -1.15, 0.42), (1.1, -1.15, 0.42), (0, -1.4, 0.5)):
        n.box(x - w, y - 0.17, x + w, y + 0.1, 0, 26, "wood_warm2")
        for z in (2, 10, 18):
            n.box(x - w + 0.04, y + 0.08, x + w - 0.04, y + 0.12, z, z + 7, "umbra_black2")
            q = x - w + 0.05
            while q < x + w - 0.09:
                b = rnd.choice((0.05, 0.065, 0.09))
                n.box(q, y + 0.04, q + b - 0.012, y + 0.14, z, z + rnd.choice((5, 6, 6.6)), rnd.choice(bk))
                q += b
        n.box(x - w - 0.03, y - 0.2, x + w + 0.03, y + 0.14, 25, 27, "wood_warm")
    # the chair, turned to the light; a lamp over its shoulder; what is being read
    n.box(-0.5, -0.6, 0.42, 0.3, 0, 9, "bark2")
    cushion(n.m, n.x(-0.36), n.y(0.28), n.x(0.28), n.y(-0.42), DECK + 9, DECK + 14, "leaf2", "leaf3")
    cushion(n.m, n.x(-0.5), n.y(-0.36), n.x(0.42), n.y(-0.66), DECK + 9, DECK + 27, "pine1", "leaf2")
    for x in (-0.5, 0.26):
        cushion(n.m, n.x(x), n.y(0.3), n.x(x + 0.17), n.y(-0.45), DECK + 9, DECK + 19, "pine1", "leaf2")
    n.box(-0.22, -0.15, 0.12, 0.1, 14, 15.5, "ivory")
    n.box(-0.06, -0.15, -0.03, 0.1, 15, 16, "bark2")
    n.drum(0.75, -0.55, 1.2, 0, 27, "brass")
    n.drum(0.75, -0.55, 7, 27, 33, "gold2", 4)
    n.drum(0.75, -0.55, 6, 26, 27, "window")
    n.drum(0.82, 0.15, 7, 9, 11, "wood_warm")
    n.drum(0.82, 0.15, 1.6, 0, 9, "bark2")
    n.drum(0.82, 0.12, 2.4, 11, 15, "ivory")
    for x, y, k in ((-1.0, 0.3, 6), (-0.8, 0.65, 4), (1.3, 0.55, 7), (1.65, 0.7, 5)):
        for q in range(k):
            o = 0.025 * ((q * 5) % 3 - 1)
            n.box(x - 0.15 + o, y - 0.1 - o, x + 0.13 + o, y + 0.1 - o, q * 2, q * 2 + 2, bk[(q * 3 + int(x * 7)) % 9])
    return n.m


def badger():
    s = S["opt"]
    n = bay("badger", "bow", 0.8)
    n.deck(s, ("wood_warm", "bark2", "wood_warm2"))
    n.planks(("wood_warm", "wood_warm2"), "bark2", 8)
    n.glass(s, 18)
    # comb, cell by cell: some capped, some full, some with an owner in
    rnd = random.Random(7)
    for r in range(8):
        for c in range(9):
            x = -0.98 + c * 0.235 + (r % 2) * 0.117
            y = -1.12 + r * 0.205
            if np.hypot(x / 1.08, (y + 0.4) / 0.95) > 1:
                continue
            q = (np.abs(n.X - x) < 0.115) & (np.abs(n.X - x) * 0.58 + np.abs(n.Y - y) < 0.137)
            n.m.g[q, DECK:DECK + 11] = M["ochre2"]
            i = (np.abs(n.X - x) < 0.085) & (np.abs(n.X - x) * 0.58 + np.abs(n.Y - y) < 0.1)
            k = rnd.random()
            if k < 0.25:
                n.m.g[i, DECK + 11] = M["fabric_oat"]
            else:
                n.m.g[i, DECK + 8:DECK + 11] = 0
                n.m.g[i, DECK + 8] = M["fire_orange" if k < 0.6 else ("gold" if k < 0.85 else "bark2")]
    for x, y, z in ((-0.4, -0.3, 11), (0.3, -0.75, 11), (0.55, -0.1, 11), (-0.1, 0.15, 16), (0.85, -1.0, 19), (-0.8, -0.95, 18), (0.1, -0.5, 22)):
        n.ball(x, y, z + 1.5, (2.6, 1.8, 1.7), "opt_yellow")
        n.box(x - 0.012, y - 0.07, x + 0.025, y + 0.07, z, z + 3.4, "umbra_black2")
        n.box(x - 0.05, y - 0.12, x + 0.01, y - 0.03, z + 3, z + 4, "ivory")
        n.box(x - 0.05, y + 0.03, x + 0.01, y + 0.12, z + 3, z + 4, "ivory")
    for sx in (-1, 1):
        for k in range(3):
            n.drum(sx * (1.1 - (k == 2) * 0.05), 0.55 + (k % 2) * 0.25, 3.4, 0, 7, "ochre" if k % 2 else "fire_orange")
            n.drum(sx * (1.1 - (k == 2) * 0.05), 0.55 + (k % 2) * 0.25, 3.7, 7, 9, "red2")
    n.pipe([(-0.35, 0.72, 2), (0.15, 0.72, 2)], 1.1, "wood_warm")
    n.ball(0.24, 0.72, 3, (3.6, 2.8, 2.8), "ochre")
    return n.m


def drover():
    s = S["atl"]
    n = bay("drover", "box", 0.5)
    n.deck(s, ("ivory2", "fabric_oat2", "ivory2"))
    n.on(n.room & ((np.floor(n.X * 3.5) + np.floor(n.Y * 3.5)) % 2 == 0), "rusty")
    n.glass(s)
    n.drum(0, -0.65, 9, 0, 5, "atlas_green2")                  # the mixer
    n.drum(0, -0.65, 13, 5, 19, "bare_metal", 18)
    n.drum(0, -0.65, 16, 17, 19.5, "dark")
    n.ball(0, -0.65, 17, (15.5, 15.5, 6), "ivory2")
    n.ball(-0.12, -0.7, 20, (8, 7, 4), "ivory")
    n.pipe([(0.05, -0.65, 33), (0.05, -0.62, 25), (0.18, -0.55, 21), (0.02, -0.45, 20)], 1.7, "steel2")
    n.box(-0.22, -1.42, 0.22, -0.55, 31, 38, "atlas_green")
    n.box(-0.2, -1.42, 0.2, -1.22, 0, 33, "atlas_green")
    n.box(-0.23, -0.6, 0.23, -0.54, 32, 34, "atlas_cream")
    # the board: rounds, a plait, three long ones, flour everywhere
    n.box(-1.15, 0.2, 1.15, 0.85, 0, 10, "wood_warm2")
    n.box(-1.18, 0.17, 1.18, 0.88, 10, 12, "wood_warm")
    r = np.random.RandomState(2).rand(*n.X.shape)
    n.m.g[(np.abs(n.X) < 1.15) & (n.Y > 0.2) & (n.Y < 0.85) & (r > 0.86), DECK + 11] = M["ivory"]
    for x in (-0.9, -0.58):
        n.ball(x, 0.45, 13, (5, 5, 4), "ochre2")
        n.box(x - 0.09, 0.44, x + 0.09, 0.47, 15.5, 17.4, "ivory2")
        n.box(x - 0.015, 0.36, x + 0.015, 0.55, 15.5, 17.4, "ivory2")
    for k in range(6):
        n.ball(-0.3 + k * 0.1, 0.45 + (0.05 if k % 2 else -0.05), 13.5, (3.2, 3.2, 3), "rusty" if k % 2 else "ochre2")
    for k in range(3):
        n.ball(0.72, 0.32 + k * 0.17, 13, (11, 2.4, 2.8), "ochre2")
        for q in range(4):
            n.box(0.5 + q * 0.13, 0.29 + k * 0.17, 0.54 + q * 0.13, 0.35 + k * 0.17, 15, 16, "ivory2")
    for sx in (-1, 1):
        n.ball(sx * 1.08, -0.75, 7, (6.5, 7, 9), "fabric_oat")
        n.box(sx * 1.08 - 0.1, -0.55, sx * 1.08 + 0.1, -0.51, 6, 11, "red2")
        n.ball(sx * 1.08, -0.75, 16, (4, 4, 2), "ivory")
    return n.m


def limpet():
    s = S["tid"]
    n = bay("limpet", "bow", 0.8)
    n.deck(s, ("ter_dirt2", "bark2", "bark"))
    n.planks(("wood_warm2", "bark"), "bark2", 8)
    n.glass(s, 18)
    rnd = random.Random(12)
    glaze = ("st_teal2", "teal", "blue2", "ivory", "rust", "ochre", "leaf2", "oru_plum2", "st_haze2", "copper", "red2")
    # three curved steps, and a pot anywhere one fits
    d = np.hypot(n.X, n.Y - 1.0)
    for r0, r1, z in ((1.0, 1.4, 5), (1.4, 1.82, 11), (1.82, 2.5, 17)):
        q = n.room & (d >= r0) & (d < r1) & (n.Y < 0.75)
        n.m.g[q, DECK:DECK + z] = M["wood_warm2"]
        n.m.g[q, DECK + z] = M["wood_warm"]
        n.m.g[q & (d < r0 + 0.04), DECK + z - 2:DECK + z + 1] = M["fabric_oat"]
        k = 0
        rm = (r0 + min(r1, 2.24)) / 2
        t = 0.25
        while t < math.pi - 0.2:
            x, y = rm * math.cos(t), 1.0 - rm * math.sin(t)
            w = rnd.uniform(3.4, 5.6)
            if abs(x) + w / 32 < n.half(y) - 0.32 and y < 0.7:
                c, hh, sh = glaze[rnd.randrange(11)], rnd.randint(6, 13), rnd.randrange(3)
                zz = z + 1
                if sh == 0:                                    # a jar with shoulders
                    n.drum(x, y, w * 0.6, zz, zz + hh * 0.6, c, w)
                    n.drum(x, y, w, zz + hh * 0.6, zz + hh, c, w * 0.45)
                    n.drum(x, y, w * 0.5, zz + hh, zz + hh + 1, "bark2")
                elif sh == 1:                                  # a bowl
                    n.drum(x, y, w * 0.45, zz, zz + 5, c, w)
                    n.drum(x, y, w * 0.8, zz + 4, zz + 5.4, "ivory2")
                else:
                    n.drum(x, y, w * 0.75, zz, zz + hh, c)
                    n.drum(x, y, w * 0.5, zz + hh - 1, zz + hh + 0.4, "dark")
                    n.drum(x, y, w * 0.8, zz + 2, zz + 4, "ivory")
            t += (w * 2 + 1.5) / 32 / rm
            k += 1
    n.drum(-0.3, 0.55, 7, 0, 7, "bare_metal", 8)               # slip, sponge, a block of clay
    n.drum(-0.3, 0.55, 6.5, 6, 7.5, "ter_dirt2")
    n.box(0.15, 0.4, 0.55, 0.75, 0, 8, "ter_dirt2")
    n.box(0.12, 0.55, 0.58, 0.57, 0, 8.6, "steel")
    return n.m


def cuttle():
    s = S["tid"]
    n = bay("cuttle", "box", 0.5)
    n.deck(s, ("floor3", "dark", "floor2"))
    n.on(n.room & (np.random.RandomState(5).rand(*n.X.shape) > 0.985), "ivory")
    n.glass(s)
    # paper on its reels, one running down through the rollers
    for x in (-0.62, 0.62):
        n.axle(x - 0.5, x + 0.5, -0.95, 13, 14, "ivory")
        n.axle(x - 0.51, x - 0.45, -0.95, 4, 14, "bark2")
        n.axle(x + 0.45, x + 0.51, -0.95, 4, 14, "bark2")
        n.box(x - 0.56, -1.05, x - 0.52, -0.85, 0, 18, "teal2")
        n.box(x + 0.52, -1.05, x + 0.56, -0.85, 0, 18, "teal2")
    gx, gy, gz = n.m._grid()
    for k in range(20):                                        # the sheet, with the news on it
        y, z = -0.55 + k * 0.05, 17 - k * 0.55
        n.box(-1.02, y, -0.22, y + 0.055, z - 1, z, "ivory")
        if k % 3 and 3 < k < 18:
            for x0 in (-0.96, -0.68, -0.44):
                n.box(x0, y, x0 + 0.2, y + 0.055, z - 1, z + 0.1, "st_slate" if k % 3 == 1 else "ivory2")
    n.box(-0.9, -0.4, -0.35, -0.3, 14, 16, "red2")
    n.axle(-1.08, -0.16, 0.45, 4, 6, "gunmetal")
    # ink
    for k, (c, x, y) in enumerate((("cyan", 0.3, -0.25), ("neon_pink", 0.82, -0.25), ("opt_yellow", 0.3, 0.3), ("umbra_black2", 0.82, 0.3))):
        n.drum(x, y, 7.4, 0, 13, "steel2")
        n.drum(x, y, 7.8, 3, 9, c)
        n.drum(x, y, 6.4, 12, 13.6, c)
        n.ball(x + 0.12, y - 0.05, 13, 2, c)
    n.box(-1.1, 0.68, 1.1, 0.98, 0, 5, "wood_warm2")           # a tray of big type
    for k, c in enumerate(("red2", "wood_warm", "teal2", "wood_warm", "ochre", "wood_warm", "blue2")):
        n.box(-1.0 + k * 0.3, 0.72, -0.8 + k * 0.3, 0.94, 5, 8, c)
        n.box(-0.95 + k * 0.3, 0.76, -0.85 + k * 0.3, 0.9, 7, 9, "umbra_black2")
    return n.m


def mistral():
    s = S["hal"]
    n = bay("mistral", "bow", 0.8)
    n.deck(s, ("red2", "red_dark", "red_dark"))
    u = np.abs(np.mod(n.X * 2, 1) - 0.5) + np.abs(np.mod(n.Y * 2, 1) - 0.5)
    n.on(n.room & (u < 0.14), "gold2")
    n.glass(s, 18)
    d, a = polar(n, 0, -0.35)
    n.drum(0, -0.35, 9, 0, 6, "bark2")
    n.drum(0, -0.35, 28, 6, 15, "wood_warm2", 32)
    for r0, z, c in ((1.0, 16, "wood_warm"), (0.93, 14, "bark2"), (0.86, 13, "gold")):
        n.m.g[d < r0, DECK + z - 1:DECK + 18] = 0
        n.m.g[d < r0, DECK + z - 1] = M[c]
    pocket = (d < 0.83) & (d > 0.5)
    k = np.floor(a / (360 / 26)).astype(int)
    n.m.g[pocket, DECK + 11:DECK + 13] = 0
    n.m.g[pocket & (k % 2 == 0), DECK + 11] = M["red"]
    n.m.g[pocket & (k % 2 == 1), DECK + 11] = M["umbra_black2"]
    n.m.g[pocket & (k == 0), DECK + 11] = M["leaf1"]
    n.m.g[pocket & (np.abs(d - 0.68) < 0.02), DECK + 11] = M["gold"]
    n.m.g[pocket & (np.mod(a, 360 / 26) * d < 1.0), DECK + 11] = M["gold"]
    n.drum(0, -0.35, 15.5, 11, 17, "wood_warm", 5)
    n.drum(0, -0.35, 4, 16, 24, "gold", 2)
    for t in range(4):
        n.pipe([(0, -0.35, 20), (0.2 * math.cos(t * TAU / 4 + 0.4), -0.35 + 0.2 * math.sin(t * TAU / 4 + 0.4), 20)], 1.1, "gold")
        n.ball(0.22 * math.cos(t * TAU / 4 + 0.4), -0.35 + 0.22 * math.sin(t * TAU / 4 + 0.4), 20, 1.9, "gold2")
    n.ball(0.52, 0.02, 13, 1.9, "ivory")
    for i, (x, c) in enumerate(((-1.05, "red"), (-0.87, "blue2"), (0.87, "leaf1"), (1.05, "umbra_black2"))):
        for q in range(5 - i % 3):
            n.drum(x, 0.82, 2.9, q * 2, q * 2 + 2, c if q % 2 == 0 else "ivory")
    for k, x in enumerate((-0.35, -0.12, 0.11)):               # a hand someone has folded
        n.box(x, 0.8 + 0.02 * k, x + 0.2, 1.06 + 0.02 * k, 0, 1.4 + k * 0.3, "ivory")
        n.box(x + 0.06, 0.88 + 0.02 * k, x + 0.13, 0.96 + 0.02 * k, 1, 2.4 + k * 0.3, "red2" if k % 2 else "umbra_black2")
    return n.m


NOSES = {"prospector": prospector, "mule": mule, "cutter": cutter, "sparrow": sparrow, "pilgrim": pilgrim, "kestrel": kestrel,
         "hound": hound, "talon": talon, "swift": swift, "vesper": vesper, "gemini": gemini, "skiff": skiff, "barnacle": barnacle,
         "outrider": outrider, "gaff": gaff, "tusker": tusker, "stiletto": stiletto, "partisan": partisan, "halyard": halyard,
         "petrel": petrel, "tern": tern, "starling": starling, "flint": flint, "badger": badger, "drover": drover, "limpet": limpet,
         "cuttle": cuttle, "mistral": mistral}
SIDES = {
    "mule": ("atl", 2.3, shelf("wood_warm", ("ivory2", "red2", "atlas_green", "ochre"), 31)),
    "talon": ("war", 2.3, shelf("wood_warm2", ("red2", "teal", "opt_yellow", "blue2", "neon_pink2", "ivory"), 32)),
    "vesper": ("umb", 2.3, shelf("bark2", ("ivory", "st_teal2", "bark", "leaf2"), 33)),
    "gemini": ("war", 2.3, shelf("war_gun2", ("blue2", "red2", "ivory2"), 34, "lamp_red")),
    "barnacle": ("tid", 2.3, shelf("wood_warm", ("copper", "ivory", "neon_pink2", "teal2"), 35)),
    "outrider": ("hlx", 2.3, shelf("helix_white2", ("blue2", "ivory2", "rust", "opt_yellow"), 36, "lamp_blue")),
    "gaff": ("opt", 2.3, shelf("bark2", ("gold", "umbra_black2", "red2", "leaf2"), 37)),
    "flint": ("umb", 2.3, shelf("wood_warm2", ("red2", "teal2", "ochre2", "blue2", "oru_plum2", "ivory2"), 38)),
}
