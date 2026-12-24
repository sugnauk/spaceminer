"""Galaxy at Large: SHIP NOSES (3): the medium ships whose hull ends at the
cockpit. They get a bay of glass built on ahead of it. See ship_noses.py for
how a nose is built.

| Ship | What is in her nose |
|---|---|
| trawler | the anchor windlass: chain, anchor, bell, lobster pots |
| castellan | the works of a tower clock, going round flat on the floor |
| consul | a cellar: racks of bottles, and a trolley with one on ice |
| kingfisher | an orange dinghy ready to go, rings, flares |
| floe | the harpoon's winch across the bow, the ice radar in the bank behind it |
| aurelia | a spinning wheel among baskets of wool |
| bullock | a copper still and its barrels |
| percheron | tack room: saddle, bales, a wagon wheel |
| mattock | the band's brass, left out ready |
| cataphract | the dog's basket |
| chamberlain | small drones in their cradles, one opened up |
| lifeline | the oxygen garden: green water, bubbling |
| wraith | raked sand, three stones and a small tree |
| quarryman | marble, half cut, and the arch it is for |
| packhorse | the parcel belt, coming round from the chute |
| lodestar | the inside of one enormous geode |
| scrapjaw | traffic lights, hubcaps and other people's signs |
"""
import math
import random

import numpy as np

import bow_works as P
import kit_station as K
import voxlib as V
from nose_kit import PAL, flush, tray, winch
from ship_cabin import DECK, S, cushion
from ship_noses import bay
from ship_noses_hull import console, shelf

M = V.M


def trawler():
    s = S["tid"]
    n = bay("trawler", "bow", 1.3)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("wood_warm2", "wood_warm"), "bark2", 7, False)
    n.glass(s)
    # the windlass across her: drum of chain, cogs, brake lever
    for sx in (-1, 1):
        n.box(sx * 0.85 - 0.09, -0.55, sx * 0.85 + 0.09, 0.35, 0, 20, "teal2")
        n.axle(sx * 0.85 - 0.14, sx * 0.85 + 0.14, -0.1, 13, 15, "rusty")
        n.axle(sx * 0.85 - 0.17, sx * 0.85 + 0.17, -0.1, 4, 15, "brass")
        n.axle(min(sx * 1.0, sx * 1.4), max(sx * 1.0, sx * 1.4), -0.1, 7, 15, "gunmetal")
        n.axle(sx * 1.38 - 0.03, sx * 1.38 + 0.05, -0.1, 9, 15, "brass")
    n.axle(-0.8, 0.8, -0.1, 7, 15, "gunmetal2")
    for k in range(12):
        n.axle(-0.72 + k * 0.125, -0.65 + k * 0.125, -0.1, 9, 15, "steel" if k % 2 else "steel2")
    n.pipe([(1.0, 0.25, 14), (1.05, 0.7, 24)], 1.5, "red2")
    n.ball(1.05, 0.72, 25, 2.6, "dark")
    # the chain over the bow roller to the anchor, hung in the point of the bow
    for k in range(13):
        y, z = -0.4 - k * 0.075, 18 + (3 * math.sin(k * 0.5) if k < 7 else 0)
        n.box(-0.05 - 0.05 * (k % 2), y - 0.05, 0.05 + 0.05 * (k % 2), y + 0.03, z, z + 3, "steel" if k % 2 else "steel2")
    n.box(-0.09, -1.5, 0.09, -0.85, 6, 12, "gunmetal")
    n.box(-0.55, -1.0, 0.55, -0.86, 7, 12, "gunmetal")
    n.pipe([(-0.75, -1.05, 9), (-0.55, -1.42, 9), (0, -1.58, 9), (0.55, -1.42, 9), (0.75, -1.05, 9)], 3, "gunmetal")
    for sx in (-1, 1):
        n.ball(sx * 0.76, -1.04, 10, 4, "steel2")
    # the bell on its post
    n.box(-1.62, -0.92, -1.54, -0.84, 0, 27, "wood_warm")
    n.box(-1.62, -0.92, -1.2, -0.84, 25, 28, "wood_warm")
    n.drum(-1.25, -0.88, 6, 15, 23, "gold", 3)
    n.drum(-1.25, -0.88, 7, 14, 16, "brass")
    n.pipe([(-1.25, -0.88, 14), (-1.23, -0.82, 8)], 0.9, "red2")
    # pots, floats, a coil
    for x, y, z in ((1.72, -0.35, 0), (1.72, -0.35, 11), (1.66, 0.45, 0)):
        gx, gy, gz = n.m._grid()
        u, v, w = np.abs(gx - n.x(x)), np.abs(gy - n.y(y)), gz - DECK - z
        shell = (u < 11) & (v < 9) & (w >= 0) & (w < 10) & ((u > 9.6) | (v > 7.6) | (w >= 9) | (w < 1))
        n.m.fill(shell & ((np.mod(gx, 4) < 1.2) | (np.mod(gy, 4) < 1.2) | (np.mod(w, 5) < 1)), "wood_warm")
        n.m.fill((u < 8) & (v < 6) & (w < 3) & (w >= 1), "red2")
    n.coil(-1.72, 0.35, 9, 0, 4, ("fabric_oat", "fabric_oat2"))
    for x, y, c in ((-1.85, -0.35, "red2"), (-1.6, -0.45, "ivory2"), (-1.95, 0.95, "ochre")):
        n.ball(x, y, 5, 5, c)
        n.drum(x, y, 1.6, 9, 12, "blue2")
    return n.m


def castellan():
    s = S["crv"]
    n = bay("castellan", "box", 1.4)
    n.deck(s, ("corv_navy", "corv_navy2", "corv_navy2"))
    n.glass(s, 20)
    d = np.hypot(n.X, n.Y + 0.45)
    a = np.degrees(np.arctan2(n.X, -(n.Y + 0.45))) % 360
    dial = n.room & (d < 1.62)
    n.on(dial, "ivory", 2)
    n.on(dial & (d > 1.54), "corv_gold", 3)
    n.m.g[dial & (d > 1.2) & (d < 1.48) & (np.abs(np.mod(a + 15, 30) - 15) * d < 2.4 + 2.2 * (np.abs(np.mod(a + 45, 90) - 45) < 8)), DECK + 1] = M["corv_navy"]
    n.m.g[dial & (d > 1.46) & (d < 1.52) & (np.mod(a, 6) < 2), DECK + 1] = M["corv_navy"]
    # the train standing on the dial, a wheel over a wheel
    n.gear(0.0, -0.45, 0.62, 5, 8, "brass", 28, "ivory2", 6)
    n.gear(-0.72, -0.05, 0.36, 9, 12, "corv_gold", 16, "red2", 4)
    n.gear(0.7, -0.82, 0.4, 9, 12, "copper", 18, "red2", 5)
    n.gear(0.62, 0.12, 0.26, 5, 8, "steel", 12, "red2", 4)
    n.gear(-0.52, -0.98, 0.28, 13, 16, "corv_gold", 12, "red2", 4)
    # hands, over it all
    for t, l, w in ((58, 1.02, 0.07), (-52, 1.36, 0.045)):
        t = math.radians(t)
        q = np.abs(n.X * math.cos(t) + (n.Y + 0.45) * math.sin(t))
        r = n.X * math.sin(t) - (n.Y + 0.45) * math.cos(t)
        n.m.g[(q < w * (1.5 - r / l)) & (r > -0.3) & (r < l), DECK + 18:DECK + 20] = M["corv_navy2"]
    n.drum(0, -0.45, 4, 8, 22, "corv_gold")
    # weights on chains, a pendulum in its case, an oil can
    for sx in (-1, 1):
        n.box(sx * 1.95 - 0.16, -1.05, sx * 1.95 + 0.16, 0.75, 0, 4, "wood_warm2")
        for k in range(3):
            y = -0.8 + k * 0.6
            n.drum(sx * 1.95, y, 4.6, 4, 17 + k * 3, "corv_gold" if k % 2 == 0 else "brass")
            n.drum(sx * 1.95, y, 1.2, 17 + k * 3, 29, "steel")
        n.box(sx * 1.95 - 0.1, -1.05, sx * 1.95 + 0.1, 0.75, 29, 31, "wood_warm")
    n.box(-1.95, 0.95, -1.35, 1.5, 0, 10, "wood_warm2")
    n.box(-1.9, 1.0, -1.4, 1.45, 10, 11, "fabric_sage")
    for k, c in enumerate(("steel", "brass", "red2")):
        n.box(-1.85 + k * 0.16, 1.05, -1.78 + k * 0.16, 1.4, 11, 12, c)
    n.drum(1.65, 1.2, 6, 0, 10, "copper", 3)
    n.pipe([(1.65, 1.2, 10), (1.9, 1.05, 15)], 0.9, "copper")
    return n.m


def bottle(n, x, y, z, c, along=True):
    if along:
        n.barrel(x, y - 0.14, y + 0.02, 2.2, z, c)
        n.barrel(x, y + 0.02, y + 0.14, 1, z, "gold")
    else:
        n.drum(x, y, 2.4, z, z + 7, c)
        n.drum(x, y, 1, z + 7, z + 11, "gold")


def consul():
    s = S["crv"]
    n = bay("consul", "bow", 1.5)
    n.deck(s, ("bark2", "bark", "bark"))
    n.planks(("wood_warm2", "bark"), "bark2", 9, False)
    n.glass(s, 20)
    rug = n.spot(0, -0.35, 0.95)
    n.on(rug, "corv_navy")
    n.on(rug & ~n.spot(0, -0.35, 0.86), "corv_gold")
    n.on(n.spot(0, -0.35, 0.5) & ~n.spot(0, -0.35, 0.45), "corv_gold")
    rnd = random.Random(2)
    # racks following the glass: lattice, and a neck in most of the holes
    for x, y, w in ((-1.72, 0.55, 0.36), (1.72, 0.55, 0.36), (-1.5, -0.45, 0.34), (1.5, -0.45, 0.34), (-1.0, -1.25, 0.34), (1.0, -1.25, 0.34), (0.0, -1.55, 0.6)):
        n.box(x - w, y - 0.2, x + w, y + 0.18, 0, 25, "wood_warm2")
        n.box(x - w - 0.04, y - 0.24, x + w + 0.04, y + 0.22, 25, 27, "wood_warm")
        k = x - w + 0.1
        while k < x + w - 0.05:
            for r in range(4):
                n.box(k - 0.06, y + 0.15, k + 0.06, y + 0.19, 2 + r * 6, 7 + r * 6, "dark")
                if rnd.random() < 0.82:
                    n.barrel(k, y + 0.15, y + 0.26, 1.4, 4.5 + r * 6, rnd.choice(("st_wine", "leaf2", "gold", "red2", "corv_gold")))
            k += 0.17
        for q in range(2):
            bottle(n, x - w / 2 + q * w, y, 27, ("leaf2", "st_wine", "ochre2")[int(x * 10 + q) % 3], False)
    # the trolley: a bucket of ice, glasses, a cake stand
    for z in (4, 15):
        n.box(-0.5, -0.65, 0.5, -0.1, z, z + 2, "corv_gold")
        n.box(-0.46, -0.61, 0.46, -0.14, z + 1, z + 2, "ivory")
    for x in (-0.47, 0.47):
        for y in (-0.62, -0.13):
            n.box(x - 0.03, y - 0.03, x + 0.03, y + 0.03, 2, 20, "corv_gold")
            n.axle(x - 0.03, x + 0.03, y, 2.4, 2, "dark")
    n.drum(-0.24, -0.38, 4.6, 17, 25, "bare_metal", 5.6)
    n.drum(-0.24, -0.38, 4.6, 24, 25.5, "ivory")
    n.pipe([(-0.26, -0.38, 22), (-0.2, -0.3, 32)], 1.9, "leaf2")
    n.pipe([(-0.21, -0.32, 30), (-0.19, -0.28, 34)], 1.6, "gold")
    for x, y in ((0.12, -0.48), (0.27, -0.3), (0.38, -0.5), (0.1, -0.24)):
        n.drum(x, y, 0.6, 17, 21, "ivory")
        n.drum(x, y, 1.7, 21, 25, "gold2")
    # crates of straw
    for sx in (-1, 1):
        n.box(sx * 1.8 - 0.3, 1.05, sx * 1.8 + 0.3, 1.6, 0, 9, "wood_warm")
        n.box(sx * 1.8 - 0.25, 1.1, sx * 1.8 + 0.25, 1.55, 8, 10, "ochre2")
        for q in range(3):
            n.box(sx * 1.8 - 0.2, 1.14 + q * 0.15, sx * 1.8 + 0.12, 1.21 + q * 0.15, 10, 12, "leaf2" if q % 2 else "st_wine")
    return n.m


def ring_buoy(n, x, y, z, r=10):
    gx, gy, gz = n.m._grid()
    q = np.hypot(np.hypot(gx - n.x(x), gy - n.y(y)) - r, gz - DECK - z) < 3.4
    a = np.degrees(np.arctan2(gy - n.y(y), gx - n.x(x)))
    n.m.fill(q, "ivory")
    n.m.fill(q & (np.mod(a + 22, 90) < 30), "rust")


def kingfisher():
    s = S["hlx"]
    n = bay("kingfisher", "prow", 1.5)
    n.deck(s, ("helix_white2", "steel2", "st_haze2"), [(-1.2, -1.6, 1.2, 1.0)])
    for y in (-1.6, 1.0):
        n.on(n.room & (np.abs(n.Y - y) < 0.06) & (np.abs(n.X) < 1.3) & (np.mod(np.floor(n.X * 32), 10) < 5), "ochre")
    n.on(n.room & (np.abs(np.abs(n.X) - 1.26) < 0.06) & (n.Y > -1.6) & (n.Y < 1.0) & (np.mod(np.floor(n.Y * 32), 10) < 5), "ochre")
    n.glass(s)
    # the dinghy: a fat tube bent round a bow, boards, an engine tipped up
    side = [(0.78, 0.85, 12), (0.78, -0.45, 12), (0.6, -1.0, 13), (0.3, -1.35, 15), (0.0, -1.48, 16)]
    n.pipe(side, 7.5, "rust", True)
    n.pipe([(x, y, z + 5.5) for x, y, z in side], 3, "engine_rim", True)
    for y in (-0.1, 0.55):
        for sx in (-1, 1):
            n.axle(sx * 0.78 - 0.24, sx * 0.78 + 0.24, y, 8, 12, "ivory")
    n.m.fill((np.abs(n.X) < 0.62)[:, :, None] & ((n.Y > -0.95) & (n.Y < 0.7))[:, :, None] & (np.abs(n.m._grid()[2] - DECK - 6) < 1.6), "gunmetal2")
    for y in (-0.55, 0.05):
        n.box(-0.56, y - 0.1, 0.56, y + 0.1, 11, 13, "fabric_oat")
    n.box(-0.56, 0.7, 0.56, 0.8, 5, 18, "gunmetal")
    n.box(-0.18, 0.72, 0.18, 1.05, 14, 28, "helix_white")
    n.box(-0.19, 0.72, 0.19, 1.06, 22, 24, "helix_cyan")
    n.box(-0.3, -0.92, 0.3, -0.7, 8, 13, "red2")
    n.box(-0.06, -0.9, 0.06, -0.69, 13, 14, "ivory")
    n.box(-0.18, -0.84, 0.18, -0.78, 13, 14, "ivory")
    for sx in (-1, 1):
        n.pipe([(sx * 0.5, -0.65, 14), (sx * 0.38, 0.5, 14)], 1.1, "wood_warm")
        n.box(sx * 0.38 - 0.08, 0.35, sx * 0.38 + 0.08, 0.68, 13, 15, "ochre")
        n.box(min(sx * 1.05, sx * 1.2), -0.9, max(sx * 1.05, sx * 1.2), 0.9, 0, 5, "helix_cyan")   # its slide
    # rings, flares, jackets, a coil of throwing line
    ring_buoy(n, -1.72, 0.25, 4)
    ring_buoy(n, -1.72, 0.25, 11)
    ring_buoy(n, 1.72, 0.25, 4)
    n.coil(1.72, 0.25, 5, 7, 2, ("ochre", "ivory"))
    for sx in (-1, 1):
        n.box(sx * 1.95 - 0.3, 0.85, sx * 1.95 + 0.3, 1.5, 0, 11, "red2")
        n.box(sx * 1.95 - 0.26, 0.89, sx * 1.95 + 0.26, 1.46, 10, 12, "dark")
        for k in range(8):
            n.drum(sx * 1.95 - 0.18 + (k % 4) * 0.12, 1.03 + (k // 4) * 0.25, 1.5, 11, 17, ("ochre", "red2")[k % 2])
            n.drum(sx * 1.95 - 0.18 + (k % 4) * 0.12, 1.03 + (k // 4) * 0.25, 1.5, 17, 19, "ivory")
        n.drum(sx * 1.45, -0.75, 2, 0, 20, "steel2")
        n.ball(sx * 1.45, -0.75, 23, 4, "lamp_amber")
    return n.m


def floe():
    """The harpoon's winch, built right across her bow: the line runs out
    through the fairlead at the tip, rams hold it down, its oil comes aft in
    pipes. In the bank behind it the ice radar, a fan of glass that looks only
    ahead, with the harpoon's mark on it; line out to port, strain to starboard."""
    s, pal = S["tid"], PAL["tid"]
    n = bay("floe", "bow", 1.3)
    n.deck(s, ("gunmetal", "gunmetal2", "steel2"), [(-1.7, -1.7, 1.7, -0.35)])
    for y in (-1.75, -0.42):
        P.frame(n, pal, y, 5, 14, 0.15)
    winch(n, pal, 0, -0.92, 15, 1.9)
    # the line, up through the fairlead
    n.box(-0.32, -1.98, 0.32, -1.62, 0, 13, "gunmetal2")
    n.box(-0.32, -1.66, 0.32, -1.6, 11, 15, "copper", False)
    for x in (-0.22, 0.22):
        n.drum(x, -1.7, 3.4, 12, 22, "copper")
    n.pipe([(0.1, -0.95, 31), (0.05, -1.4, 23), (0.0, -1.98, 16)], 1.5, "fabric_oat")
    # her motor to port, the brake to starboard, tanks and pipes along the hull
    P.duct(n, pal, -1.72, -1.2, -0.55, 8, 9, "line", None, 2)
    P.duct(n, pal, 1.72, -1.2, -0.55, 8, 9, "warm", None, 2)
    n.gear(1.72, -0.88, 0.2, 18, 20, "red2", 0, "copper", 4)
    for k in range(4):
        n.box(-1.86, -1.08 + k * 0.12, -1.58, -1.03 + k * 0.12, 16, 18.5, "gunmetal2")
    for sx in (-1, 1):
        P.ram(n, pal, (sx * 0.98, -1.82, 8), (sx * 0.42, -1.66, 12))
        P.run(n, pal, [(sx * 1.28, -1.62, 5), (sx * 2.0, -1.35, 5), (sx * 2.12, -0.75, 5), (sx * 2.18, -0.3, 5)], ("trim2", "hot"), 0.12, 1.5)
    P.bank(n, pal, -0.32, 1.62, 9)
    n.glass(s)
    ax, ay = 0.0, 1.42
    d = np.hypot(n.X - ax, n.Y - ay)
    a = np.degrees(np.arctan2(n.X - ax, ay - n.Y))                # 0 dead ahead, + to starboard

    def fan(r0, r1, w):
        return (d > r0) & (d < r1) & (np.abs(a) < w) & n.room
    body = (fan(0.0, 1.78, 53) | (np.hypot(n.X - ax, n.Y - ay + 0.04) < 0.2)) & (n.Y < 1.6)
    n.m.g[body, DECK:DECK + 11] = M["gunmetal2"]
    n.m.g[body, DECK + 11] = M["copper"]
    n.m.g[K.erode(body, 2), DECK + 11] = M["rusty"]
    face = fan(0.24, 1.66, 48.5)
    n.m.g[face, DECK + 10:DECK + 12] = 0
    n.m.g[face, DECK + 9] = M["dark"]
    # range arcs, bearings, the beam and what it leaves behind it
    beam = 19.0
    n.m.g[face & (a < beam) & (a > beam - 14) & ((np.floor(n.X * 32) + np.floor(n.Y * 32)) % 2 == 0), DECK + 9] = M["teal2"]
    for r in (0.62, 0.98, 1.34):
        n.m.g[face & (np.abs(d - r) < 0.02), DECK + 9] = M["st_teal2"]
    for b in (-32, -16, 0, 16, 32):
        n.m.g[face & (np.abs(np.radians(a - b)) * d < 0.016) & (np.mod(d, 0.18) < 0.09), DECK + 9] = M["st_teal2"]
    n.m.g[face & (np.abs(np.radians(a - beam)) * d < 0.03), DECK + 9] = M["teal_glow"]
    for x, y, r, k in ((-0.55, 0.38, 0.17, 1), (-0.14, 0.1, 0.11, 2), (0.3, 0.52, 0.13, 3), (0.74, 0.3, 0.12, 4), (-0.98, 0.42, 0.09, 5), (0.02, 0.8, 0.07, 6), (0.36, 0.02, 0.08, 7)):
        t = np.arctan2(n.Y - y, n.X - x)
        e = np.hypot(n.X - x, (n.Y - y) * 1.25) / (1 + 0.16 * np.sin(t * 2 + k) + 0.13 * np.sin(t * 5 + k * 2))
        n.m.g[face & (e < r), DECK + 9:DECK + 11] = M["rock_ice"]
        n.m.g[face & (e < r * 0.55), DECK + 11] = M["ivory"]
    u, v = np.abs(n.X + 0.55), np.abs(n.Y - 0.38)
    corner = (np.maximum(u, v) < 0.28) & (np.maximum(u, v) > 0.235) & (np.minimum(u, v) > 0.13)
    n.m.g[corner, DECK + 9:DECK + 12] = M["lamp_red"]
    n.drum(ax, ay - 0.02, 4.6, 11, 14, "copper")
    n.drum(ax, ay - 0.02, 2.6, 14, 15, "lamp_amber")
    # line out, to port: a counter, and the tools for it under it
    flush(n, pal, -2.45, 0.02, -1.6, 0.42, 9)
    for k in range(4):
        n.box(-2.37 + k * 0.185, 0.09, -2.23 + k * 0.185, 0.35, 9, 10, "ivory" if k < 3 else "lamp_red")
        n.box(-2.32 + k * 0.185, 0.15, -2.28 + k * 0.185, 0.29, 10, 11, "dark")
    tray(n, pal, -2.35, 0.72, -1.25, 1.42, 9)
    # the strain on it, to starboard
    P.gauge(n, pal, 1.88, 0.2, 0.33, 11, 0.6)
    P.gauge(n, pal, 2.12, 0.92, 0.26, 11, 3.6)
    P.gauge(n, pal, 1.5, 0.98, 0.26, 11, 5.2)
    for k in range(5):
        n.box(1.4 + k * 0.18, 1.36, 1.5 + k * 0.18, 1.45, 8, 10, ("lamp_green", "lamp_green", "lamp_amber", "lamp_red_dim", "lamp_red_dim")[k])
    return n.m


def aurelia():
    s = S["hal"]
    n = bay("aurelia", "bow", 1.5)
    n.deck(s, ("fabric_oat", "wood_warm2", "fabric_oat2"))
    n.planks(("wood_warm", "wood_warm2"), "bark", 8)
    n.glass(s, 20)
    # a woven rug, stripe by stripe
    d = np.hypot(n.X / 1.45, (n.Y + 0.3) / 1.05)
    for k, c in enumerate(("fabric_rust", "ivory2", "teal2", "fabric_oat", "ochre2", "fabric_rust", "ivory2", "teal2")):
        n.on(d < 1 - k * 0.125, c)
    # the wheel
    n.axle(-0.16, -0.08, -0.45, 15, 19, "wood_warm")
    gx, gy, gz = n.m._grid()
    yz = np.hypot(gy - n.y(-0.45), gz - DECK - 19)
    slab = np.broadcast_to(np.abs(gx - n.x(-0.12)) < 3, n.m.g.shape)
    an = np.degrees(np.arctan2(gz - DECK - 19, gy - n.y(-0.45)))
    n.m.g[slab & np.broadcast_to((yz < 12.5) & (yz > 3) & (np.mod(an, 45) > 9), n.m.g.shape)] = 0
    n.axle(-0.2, 0.0, -0.45, 3, 19, "gold")
    for y in (-0.75, -0.15):
        n.pipe([(-0.12, y, 0), (-0.12, -0.45, 18)], 1.6, "wood_warm2")
    n.box(-0.2, -0.45, 0.62, -0.25, 7, 10, "wood_warm2")
    for x, y in ((0.55, -0.5), (0.55, -0.2)):
        n.box(x - 0.04, y - 0.04, x + 0.04, y + 0.04, 0, 8, "wood_warm2")
    n.drum(0.5, -0.35, 1.2, 10, 24, "wood_warm")
    n.ball(0.5, -0.35, 23, (6, 5, 6), "ivory")
    n.axle(0.18, 0.42, -0.35, 3.2, 14, "fabric_rust")
    n.pipe([(-0.1, -0.85, 19), (0.3, -0.38, 15)], 0.7, "ivory")
    n.drum(0.55, 0.45, 8, 8, 11, "wood_warm")                  # stool, cushion
    n.drum(0.55, 0.45, 7, 11, 13, "fabric_sage")
    for a in range(3):
        n.drum(0.55 + 0.17 * math.cos(a * 2.1), 0.45 + 0.17 * math.sin(a * 2.1), 1.3, 0, 8, "bark")
    # baskets of wool round the glass, and hanks on a rail
    colours = (("fabric_rust", "red2", "ochre"), ("teal2", "blue2", "st_haze2"), ("ivory", "fabric_oat", "ivory2"), ("oru_plum2", "oru_lilac", "neon_pink2"), ("leaf1", "fabric_sage", "ochre2"), ("ochre", "fabric_rust", "ivory"))
    for (x, y, r), cs in zip(((-1.72, 0.4, 12), (1.72, 0.4, 12), (-1.42, -0.55, 11), (1.42, -0.55, 11), (-0.72, -1.28, 11), (0.8, -1.3, 11)), colours):
        n.drum(x, y, r - 2, 0, 10, "wood_warm2", r)
        for z in (2, 5, 8):
            n.drum(x, y, r - 1.6 + z * 0.2, z, z + 1, "wood_warm")
        n.drum(x, y, r - 2, 9, 11, "bark2")
        for k in range(6):
            a = k * math.tau / 5
            q = 0 if k == 5 else r * 0.55 / 32
            z = 14 if k == 5 else 11
            n.ball(x + math.cos(a) * q, y + math.sin(a) * q, z, 4.6, cs[k % 3])
            n.box(x + math.cos(a) * q - 0.1, y + math.sin(a) * q - 0.015, x + math.cos(a) * q + 0.1, y + math.sin(a) * q + 0.015, z + 4, z + 5, cs[(k + 1) % 3])
    n.box(-0.45, -1.62, 0.45, -1.56, 0, 27, "wood_warm")
    for k, c in enumerate(("fabric_rust", "ochre", "ivory", "teal2", "oru_plum2")):
        n.box(-0.42 + k * 0.175, -1.55, -0.29 + k * 0.175, -1.46, 9, 26, c)
    # the cat's cushion
    n.drum(-1.8, 1.25, 10, 0, 4, "oru_plum2", 11)
    n.ball(-1.8, 1.25, 5, (8, 6, 4), "fabric_oat")
    n.ball(-1.62, 1.15, 7, 3, "ivory")
    n.chest(1.45, 1.0, 2.05, 1.5, 0, 9, "wood_warm2", "gold")
    return n.m


def bullock():
    s = S["atl"]
    n = bay("bullock", "step", 1.1)
    n.deck(s, ("floor3", "dark", "floor2"), [(-0.75, 0.75, 0.75, 1.15)])
    q = n.full & (n.Y < 0.7)
    u, v = np.floor(n.X * 32).astype(int) + 400, np.floor(n.Y * 32).astype(int) + 400
    n.on(q, "rusty")
    n.on(q & (((u + (v // 6) * 6) // 12 + v // 6) % 3 == 0), "rust2")
    n.on(q & ((v % 6 == 0) | ((u + (v // 6 % 2) * 6) % 12 == 0)), "bark2")
    n.glass(s)
    # the still: brick furnace, a copper pot like an onion, its swan neck
    n.drum(-0.45, -0.45, 24, 0, 8, "st_slate")
    n.box(-0.7, 0.24, -0.2, 0.32, 1, 7, "dark")
    n.box(-0.64, 0.3, -0.26, 0.34, 1, 6, "ember")
    n.ball(-0.45, -0.45, 17, (22, 21, 12), "copper")
    n.drum(-0.45, -0.45, 22.4, 16, 18, "brass")
    n.drum(-0.45, -0.45, 11, 27, 31, "copper", 7)
    n.drum(-0.45, -0.45, 8.5, 31, 33, "brass")
    n.pipe([(-0.45, -0.45, 33), (-0.35, -0.6, 38), (0.1, -0.75, 38), (0.75, -0.75, 33), (0.95, -0.7, 26)], 3.6, "copper")
    n.barrel(-0.45, 0.2, 0.3, 4, 18, "brass")
    n.barrel(-0.45, 0.28, 0.32, 3, 18, "ivory")
    # the worm in its tub, and what comes out of it
    n.drum(0.95, -0.7, 15, 0, 22, "wood_warm2")
    for z in (4, 17):
        n.drum(0.95, -0.7, 15.8, z, z + 2, "steel2")
    n.drum(0.95, -0.7, 13, 21, 23, "st_teal2")
    n.coil(0.95, -0.7, 9, 19, 1, ("copper",))
    n.pipe([(0.95, -0.25, 9), (0.95, 0.05, 9), (0.95, 0.12, 5)], 1.3, "copper")
    n.drum(0.95, 0.2, 5, 0, 5, "bare_metal")
    n.drum(0.95, 0.2, 4, 4, 5.5, "ochre")
    # barrels on their sides, a tap in each; sacks; a crate of bottles
    for k, (x, z) in enumerate(((-1.95, 7), (-1.95, 20), (-1.45, 7))):
        n.barrel(x, 0.5, 1.45, 7, z, "wood_warm")
        n.barrel(x, 0.8, 1.15, 7.8, z, "wood_warm")
        for y in (0.55, 0.78, 1.15, 1.35):
            n.barrel(x, y, y + 0.06, 8, z, "steel2")
        n.barrel(x, 1.45, 1.55, 1.2, z - 2, "brass")
        n.box(x - 0.06, 1.44, x + 0.06, 1.47, z + 1, z + 3, "stencil")
    for x, y, z in ((1.9, 0.35, 4), (1.6, 0.5, 4), (1.8, 0.55, 11)):
        n.ball(x, y, z, (9, 7, 5), "fabric_oat")
        n.ball(x, y - 0.18, z + 3, 2.4, "fabric_rust")
    n.box(1.4, 1.0, 2.1, 1.5, 0, 7, "wood_warm")
    for k in range(8):
        n.drum(1.52 + (k % 4) * 0.15, 1.13 + (k // 4) * 0.23, 2, 6, 12, "ochre2" if k % 3 else "leaf2")
        n.drum(1.52 + (k % 4) * 0.15, 1.13 + (k // 4) * 0.23, 0.8, 12, 15, "fabric_oat")
    n.keg(-1.55, -0.55, 9, 18, "wood_warm")
    n.keg(1.62, -0.45, 8, 16, "wood_warm2")
    return n.m


def percheron():
    s = S["atl"]
    n = bay("percheron", "box", 1.2)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("wood_warm2", "bark"), "bark2", 10)
    r = np.random.RandomState(8).rand(*n.X.shape)
    n.on(n.room & (r > 0.9), "ochre2")
    n.on(n.room & (r > 0.97), "opt_yellow2")
    n.glass(s)
    # the saddle on its stand
    for y in (-0.75, -0.05):
        for sx in (-1, 1):
            n.pipe([(sx * 0.34, y, 0), (0, y, 16)], 1.6, "bark")
    n.barrel(0, -0.95, 0.15, 5, 16, "bark")
    gx, gy, gz = n.m._grid()
    X, Y, Z = gx, gy - n.y(-0.4), gz - DECK
    blanket = (np.abs(Y) < 15) & (np.abs(np.hypot(X, (Z - 13) * 1.05) - 12.5) < 1.3) & (Z > 4)
    n.m.fill(blanket, "red2")
    n.m.fill(blanket & (np.mod(Y, 7) < 2), "ochre")
    n.m.fill(blanket & (np.mod(Y + 3, 7) < 1), "teal2")
    seat = (np.abs(Y) < 11) & (np.abs(np.hypot(X, Z - 14 - Y * Y * 0.045) - 13) < 1.9) & (Z > 13)
    n.m.fill(seat, "rusty")
    n.m.fill(seat & (np.abs(X) < 7) & (np.abs(Y) < 7), "rust2")
    n.pipe([(0, -0.72, 27), (0, -0.78, 35)], 2, "rusty")
    n.drum(0, -0.79, 4, 34, 36, "fabric_oat")
    n.pipe([(-0.24, -0.04, 27), (-0.12, 0.0, 33), (0.12, 0.0, 33), (0.24, -0.04, 27)], 2.2, "rusty")
    for sx in (-1, 1):
        n.pipe([(sx * 0.43, -0.4, 14), (sx * 0.47, -0.36, 6)], 1.2, "bark")
        n.box(sx * 0.47 - 0.08, -0.42, sx * 0.47 + 0.08, -0.3, 3, 5, "bare_metal")
    # bales, stacked like steps to the glass
    for x, y, z, w in ((-1.5, -0.75, 0, 0.42), (-1.65, -0.8, 11, 0.36), (-1.75, 0.1, 0, 0.36), (1.65, 0.9, 0, 0.4), (-0.8, -1.35, 0, 0.42)):
        n.box(x - w, y - 0.27, x + w, y + 0.27, z, z + 11, "ochre2")
        q = (np.abs(n.X - x) < w) & (np.abs(n.Y - y) < 0.27) & (r > 0.6)
        n.m.g[q, DECK + z + 10] = M["opt_yellow2"]
        for k in (-0.5, 0.5):
            n.box(x + k * w - 0.02, y - 0.28, x + k * w + 0.02, y + 0.28, z, z + 11.6, "bark2")
    # a wagon wheel lying on its hub, a bucket of carrots, horseshoes, rope
    n.gear(1.45, -0.55, 0.62, 4, 8, "wood_warm", 1, "gunmetal", 8)
    dd = np.hypot(n.X - 1.45, n.Y + 0.55)
    n.m.g[(dd > 0.58) & (dd < 0.66), DECK + 4:DECK + 8] = M["gunmetal"]
    n.drum(1.45, -0.55, 5, 0, 11, "bark")
    n.drum(1.95, 0.25, 7, 0, 10, "teal2", 8.5)
    n.drum(1.95, 0.25, 7, 9, 10.5, "dark")
    for k in range(6):
        a = k * 1.05
        n.pipe([(1.95 + 0.1 * math.cos(a), 0.25 + 0.1 * math.sin(a), 9), (1.95 + 0.19 * math.cos(a), 0.25 + 0.19 * math.sin(a), 13)], 1.7, "fabric_rust")
        n.ball(1.95 + 0.2 * math.cos(a), 0.25 + 0.2 * math.sin(a), 14, 1.6, "leaf1")
    n.coil(-1.8, 0.95, 9, 0, 3, ("fabric_oat", "ochre2"))
    for k in range(3):
        x = 0.35 + k * 0.28
        q = (np.hypot(n.X - x, n.Y + 1.35) < 0.12) & (np.hypot(n.X - x, n.Y + 1.33) > 0.065) & ~((np.abs(n.X - x) < 0.05) & (n.Y > -1.35))
        n.on(q, "bare_metal", 2)
    n.drum(0.95, 0.75, 2, 0, 3, "gunmetal2")
    n.drum(0.95, 0.75, 4, 2, 3, "gunmetal2")
    n.drum(0.95, 0.75, 3, 3, 11, "window")
    n.drum(0.95, 0.75, 4, 11, 13, "gunmetal2")
    return n.m


def mattock():
    s = S["opt"]
    n = bay("mattock", "box", 1.3)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    n.planks(("red2", "red_dark"), "bark2", 16)
    n.on(n.room & ~n.spot(0, -0.3, 1.75), "bark2")
    n.on(n.room & n.spot(0, -0.3, 1.75) & ~n.spot(0, -0.3, 1.68), "brass")
    n.glass(s)
    # the big drum on its stand, facing in
    n.barrel(0, -1.35, -0.75, 18, 19, "red2")
    n.barrel(0, -0.78, -0.7, 16.5, 19, "ivory")
    n.barrel(0, -0.72, -0.69, 8, 19, "opt_yellow")
    n.barrel(0, -0.71, -0.68, 6, 19, "red2")
    for y in (-1.35, -0.8):
        for k in range(12):
            a = k * math.tau / 12
            n.ball(math.cos(a) * 0.57, y, 19 + math.sin(a) * 18, 1.6, "brass")
    for sx in (-1, 1):
        n.box(sx * 0.42 - 0.05, -1.3, sx * 0.42 + 0.05, -0.75, 0, 6, "gunmetal2")
        n.drum(sx * 0.68, -1.2, 1, 0, 28, "steel")             # cymbals
        n.drum(sx * 0.72, -1.2, 10, 28, 29, "gold", 9)
        n.drum(sx * 0.72, -1.2, 2.4, 29, 31, "brass")
    # a sousaphone: one great curl and a bell to the ceiling
    n.coil(-1.45, -0.55, 11, 3, 2, ("gold", "brass"))
    n.pipe([(-1.15, -0.55, 6), (-1.12, -0.8, 14), (-1.3, -0.75, 20)], 2.6, "gold")
    n.drum(-1.35, -0.72, 4, 20, 26, "gold", 7)
    n.drum(-1.35, -0.72, 7, 26, 31, "gold", 14)
    n.drum(-1.35, -0.72, 11, 30, 31.5, "brass", 12)
    n.drum(-1.35, -0.72, 6, 30, 32, "bark2")
    # a trombone on its stand, a tuba lying in its case
    n.drum(1.05, -0.35, 1.2, 0, 13, "gunmetal")
    for x in (1.0, 1.12):
        n.pipe([(x, -0.95, 15), (x, 0.35, 13)], 1.0, "gold")
    n.pipe([(1.0, 0.35, 13), (1.12, 0.35, 13)], 1.0, "gold")
    n.barrel(1.28, -0.95, -0.55, 2, 16, "gold", 8)
    n.box(1.4, 0.05, 2.1, 0.95, 0, 7, "umbra_black2")
    n.box(1.44, 0.09, 2.06, 0.91, 6, 8, "red2")
    n.coil(1.68, 0.38, 6, 6, 1, ("brass",))
    n.pipe([(1.5, 0.4, 9), (1.5, 0.7, 9), (1.75, 0.76, 9)], 2, "gold")
    n.drum(1.85, 0.7, 5, 7, 10, "gold", 6)
    # stands with their music, snares, a crate of drinks
    for x, y in ((-0.55, 0.15), (0.45, 0.2), (-1.65, 0.45)):
        n.drum(x, y, 1, 0, 17, "gunmetal")
        n.box(x - 0.2, y - 0.1, x + 0.2, y + 0.04, 16, 18, "gunmetal")
        n.box(x - 0.17, y - 0.08, x - 0.01, y + 0.04, 18, 19, "ivory")
        n.box(x + 0.01, y - 0.08, x + 0.17, y + 0.04, 18, 19, "ivory2")
        for k in range(2):
            n.box(x - 0.15, y - 0.05 + k * 0.05, x - 0.03, y - 0.03 + k * 0.05, 19, 19.6, "st_slate")
    for x, y, c in ((-1.85, 1.15, "blue2"), (1.75, 1.3, "teal2")):
        n.drum(x, y, 9, 4, 13, c)
        n.drum(x, y, 9.4, 11, 13, "brass")
        n.drum(x, y, 8, 12, 14, "ivory")
        n.drum(x, y, 4, 0, 4, "gunmetal")
    n.pipe([(-1.95, 1.05, 15), (-1.7, 1.3, 15)], 0.8, "wood_warm")
    return n.m


def cataphract():
    s = S["war"]
    n = bay("cataphract", "prow", 0.75)
    n.deck(s, ("floor3", "dark", "hdeck2"))
    n.glass(s, 20)
    rug = n.room & (np.abs(n.X) < 0.95) & (n.Y > -1.55) & (n.Y < 0.9)
    n.on(rug, "fabric_sage")
    n.on(rug & (np.mod(np.floor(n.X * 32), 8) < 2), "olive2")
    n.on(rug & (np.mod(np.floor(n.Y * 32), 8) < 2), "red2")
    # a basket fit for something large, a blanket trodden flat, the dog
    n.drum(0, -0.75, 27, 0, 8, "wood_warm2", 29)
    for z in (1, 4, 7):
        n.drum(0, -0.75, 28 + z * 0.2, z, z + 1, "wood_warm")
    q = np.hypot(n.X, n.Y + 0.75) < 0.72
    n.m.g[q, DECK + 5:DECK + 9] = 0
    n.m.g[q, DECK + 4] = M["red2"]
    n.m.g[q & ((np.floor(n.X * 32 + n.Y * 20) % 9) < 2), DECK + 4] = M["ivory2"]
    n.ball(0.02, -0.82, 8, (18, 13, 8), "bark")
    n.ball(0.3, -0.6, 8, (11, 10, 7), "bark")
    n.ball(-0.28, -0.52, 9, (8, 7, 6), "bark")
    n.ball(-0.34, -0.36, 8, (4.5, 5, 3.6), "fabric_oat")
    n.ball(-0.36, -0.22, 9, 1.6, "dark")
    for x in (-0.48, -0.1):
        n.ball(x, -0.55, 11, (2.8, 4, 4), "bark2")
    n.pipe([(0.5, -0.65, 7), (0.45, -0.35, 7), (0.15, -0.25, 7)], 2.4, "bark2")
    n.pipe([(-0.42, -0.68, 13), (-0.12, -0.72, 13)], 1.2, "war_red")
    # his things: bowls, a bone, a ball, a rope, a rubber torpedo
    for x, c in ((-1.0, "water"), (1.0, "food")):
        n.drum(x, 0.35, 8, 0, 5, "bare_metal", 7)
        n.drum(x, 0.35, 5.6, 4, 5.4, "st_teal2" if c == "water" else "rusty")
    n.ball(0.75, 0.25, 4, 4, "ochre")
    n.pipe([(-0.6, 0.5, 2), (-0.3, 0.62, 2)], 1.4, "ivory")
    for x, y in ((-0.62, 0.45), (-0.62, 0.55), (-0.28, 0.57), (-0.28, 0.67)):
        n.ball(x, y, 2, 2, "ivory")
    n.pipe([(0.2, 0.5, 2), (0.4, 0.62, 2), (0.6, 0.55, 2)], 1.4, ("teal2", "ivory2"))
    n.box(-1.3, 0.85, -0.9, 1.35, 0, 15, "war_gun")
    n.box(-1.26, 1.34, -0.94, 1.38, 4, 11, "red2")
    n.box(-1.14, 1.37, -1.06, 1.4, 5, 10, "ivory")
    n.box(0.9, 0.85, 1.3, 1.35, 0, 9, "wood_warm")
    for x, y, c in ((1.0, 1.0, "red2"), (1.2, 1.1, "ochre"), (1.05, 1.22, "teal2")):
        n.ball(x, y, 9, 3, c)
    return n.m


def droneling(n, x, y, z, c, lit="helix_glow", open_=False):
    n.drum(x, y, 9, z, z + 4, "corv_navy2", 10)
    n.ball(x, y, z + 5, (10, 10, 5), c)
    if open_:
        n.drum(x, y, 7, z + 5, z + 11, 0)
        n.drum(x, y, 7, z + 4, z + 5, "dark")
        for k, q in enumerate(("ochre", "lamp_green", "red2", "steel")):
            n.box(x - 0.14 + k * 0.08, y - 0.1, x - 0.09 + k * 0.08, y + 0.1, z + 5, z + 7, q)
    for a in range(4):
        t = a * math.pi / 2 + 0.78
        px, py = x + math.cos(t) * 0.42, y + math.sin(t) * 0.42
        n.pipe([(x, y, z + 4), (px, py, z + 5)], 1.3, "gunmetal")
        n.drum(px, py, 5.4, z + 6, z + 7, "steel2")
        n.drum(px, py, 4.2, z + 6, z + 7.5, "st_ink")
        n.drum(px, py, 1.4, z + 5, z + 9, "corv_gold")
    if not open_:
        n.box(x - 0.1, y + 0.22, x + 0.1, y + 0.31, z + 4, z + 6, lit)


def chamberlain():
    s = S["crv"]
    n = bay("chamberlain", "bow", 1.7)
    n.deck(s, ("corv_navy", "corv_navy2", "corv_navy2"))
    n.on(n.room & (np.mod(n.X + n.Y, 1.0) < 0.03) | n.room & (np.mod(n.X - n.Y, 1.0) < 0.03), "corv_gold2")
    n.glass(s, 26)
    # the ward round: a cot for each, a lamp over it, a chart at its foot
    for i, (x, y) in enumerate(((-3.3, 0.65), (3.3, 0.65), (-2.65, -0.55), (2.65, -0.55), (-1.5, -1.25), (1.5, -1.25))):
        n.box(x - 0.5, y - 0.42, x + 0.5, y + 0.42, 0, 8, "ivory2")
        n.box(x - 0.52, y - 0.44, x + 0.52, y + 0.44, 7, 9, "corv_gold")
        cushion(n.m, n.x(x - 0.46), n.y(y + 0.38), n.x(x + 0.46), n.y(y - 0.38), DECK + 8, DECK + 12, ("blue2", "fabric_oat")[i % 2], "ivory2")
        droneling(n, x, y, 12, ("ivory", "corv_gold", "teal2")[i % 3], ("lamp_green", "helix_glow", "lamp_amber")[i % 3])
        n.box(x - 0.14, y + 0.43, x + 0.14, y + 0.47, 1, 7, "ivory")
        n.box(x - 0.1, y + 0.46, x + 0.1, y + 0.48, 3, 4, ("lamp_green", "lamp_green", "red2")[i % 3])
    # the table in the middle: one with its lid off, tools, a round lamp
    n.drum(0, -0.4, 24, 0, 3, "corv_gold")
    n.drum(0, -0.4, 7, 3, 10, "corv_navy2")
    n.drum(0, -0.4, 26, 10, 12, "ivory")
    n.drum(0, -0.4, 26.6, 10.4, 11.4, "corv_gold")
    droneling(n, 0, -0.5, 12, "ivory", open_=True)
    n.box(-0.55, 0.05, 0.55, 0.22, 12, 13, "fabric_sage")
    for k, c in enumerate(("steel", "red2", "steel", "brass", "ochre", "steel")):
        n.box(-0.48 + k * 0.17, 0.07, -0.43 + k * 0.17, 0.2, 13, 14, c)
    for sx in (-1, 1):
        n.pipe([(sx * 0.75, -0.95, 12), (sx * 0.7, -1.0, 28), (sx * 0.45, -0.85, 31)], 1.3, "corv_gold")
        n.drum(sx * 0.42, -0.82, 5, 29, 32, "ivory2", 3)
        n.drum(sx * 0.42, -0.82, 4, 28, 29, "lamp_white")
        n.box(sx * 1.75 - 0.25, 0.75, sx * 1.75 + 0.25, 1.4, 0, 13, "corv_navy2")
        n.box(sx * 1.75 - 0.27, 0.73, sx * 1.75 + 0.27, 1.42, 12, 14, "corv_gold")
        for k in range(3):
            n.drum(sx * 1.75 - 0.14 + k * 0.14, 1.0, 5, 14 + k * 0, 15, "steel2")
            n.drum(sx * 1.75 - 0.14 + k * 0.14, 1.25, 1.8, 14, 20, ("leaf1", "teal_glow_dim", "red2")[k])
    return n.m


def lifeline():
    s = S["hlx"]
    n = bay("lifeline", "box", 1.7)
    n.deck(s, ("helix_white2", "st_haze2", "steel2"))
    n.on(n.room & n.spot(0, -0.3, 1.9) & ~n.spot(0, -0.3, 1.8), "leaf1")
    n.on(n.room & n.spot(0, -0.3, 1.2) & ~n.spot(0, -0.3, 1.12), "leaf1")
    n.glass(s, 26)
    rnd = random.Random(5)
    # columns of green water: glass, light at the foot, bubbles going up
    cols = [(-3.5, 0.75, 13, 30), (3.5, 0.75, 13, 30), (-2.75, -0.35, 14, 33), (2.75, -0.35, 14, 33), (-1.65, -1.1, 14, 35), (1.65, -1.1, 14, 35), (0, -1.35, 17, 36)]
    gx, gy, gz = n.m._grid()
    for i, (x, y, r, hi) in enumerate(cols):
        n.drum(x, y, r + 3, 0, 5, "helix_white")
        n.drum(x, y, r + 1, 4, 6, "helix_cyan")
        for z in range(6, hi):
            n.drum(x, y, r, z, z + 1, ("leaf2", "leaf2", "pine2", "leaf1")[(z // 4 + i) % 4])
        for k in range(26):
            a, z = rnd.uniform(math.pi, math.tau), rnd.randint(7, hi - 2)
            n.ball(x + math.cos(a) * (r - 1) / 32, y - math.sin(a) * (r - 1) / 32, z, rnd.choice((1.2, 1.6, 2.2)), rnd.choice(("green_glow_dim", "ter_grass1", "ivory")))
        n.drum(x, y, r - 1, hi - 1, hi, "leaf3")
        for k in range(9):
            a, q = rnd.uniform(0, math.tau), rnd.uniform(0, r - 4) / 32
            n.drum(x + math.cos(a) * q, y + math.sin(a) * q, rnd.choice((1.3, 2.2)), hi - 1, hi + 0.6, rnd.choice(("ter_grass1", "ivory", "green_glow_dim")))
        ring = (np.hypot(gx - n.x(x), gy - n.y(y)) < r + 1.4) & (np.hypot(gx - n.x(x), gy - n.y(y)) > r - 1) & (gz >= DECK + hi - 1) & (gz < DECK + hi + 2)
        n.m.fill(ring, "helix_white")
    # air lines from each to the little valve house in the middle
    for x, y, r, hi in cols:
        n.pipe([(x, y + (r + 2) / 32, 3), (x * 0.5, 0.15, 2), (0, 0.0, 6)], 1.7, "helix_cyan" if x else "red2")
    n.drum(0, -0.05, 11, 0, 13, "helix_white")
    n.drum(0, -0.05, 11.6, 9, 11, "helix_cyan")
    n.drum(0, -0.05, 7, 13, 15, "gunmetal2")
    n.gear(0, -0.05, 0.2, 15, 18, "red2", 1, "steel", 4)
    # moss beds, a bench for whoever is getting better
    for sx in (-1, 1):
        a, b = sorted((sx * 1.6, sx * 2.6))
        n.box(a, 0.75, b, 1.25, 0, 8, "wood_warm")
        cushion(n.m, n.x(a + 0.05), n.y(1.22), n.x(b - 0.05), n.y(0.78), DECK + 8, DECK + 11, "fabric_sage", "ivory2")
    n.bush([(-0.75, -0.75, 3, (6, 5, 5)), (0.75, -0.75, 3, (6, 5, 5)), (-1.95, 0.25, 3, (7, 5, 5)), (1.95, 0.25, 3, (7, 5, 5))], 21, bloom="ivory")
    return n.m


def wraith():
    s = S["umb"]
    n = bay("wraith", "step", 1.2)
    n.deck(s, ("umbra_black", "umbra_black2", "umbra_black2"))
    n.glass(s, 32)
    X, Y = n.X, n.Y
    bed = n.room & (Y < 0.95) & (np.abs(X) < 3.9)
    n.on(bed, "umbra_black2", 5)
    sand = bed & (np.abs(X) < 3.8) & (Y < 0.85)
    stones = ((-1.9, -0.5, 13, 9, 13), (-1.45, -0.05, 7, 6, 7), (1.1, -0.85, 9, 7, 9), (2.7, 0.15, 10, 8, 8))
    d = np.min([np.hypot((X - a) * 32 / 1.25, (Y - b) * 32) - w * 0.8 for a, b, w, _, _ in stones], axis=0)
    wave = np.where(d < 17, d, 17 + (Y + 0.08 * np.sin(X * 2.4)) * 32)
    line = np.mod(np.floor(wave), 5) < 2
    n.m.g[sand, DECK + 3:DECK + 5] = 0
    n.m.g[sand, DECK + 3] = M["ivory2"]
    n.m.g[sand & line, DECK + 3] = M["ter_dust"]
    n.m.g[sand & ~line, DECK + 4] = M["ivory2"]
    for a, b, w, l, h in stones:
        n.ball(a, b, 4, (w, l, h), "st_slate")
        n.ball(a - 0.05, b - 0.04, 6, (w * 0.8, l * 0.75, h * 0.95), "st_ash")
        q = (np.hypot((X - a) * 32 / 1.2, (Y - b) * 32) < w * 0.9)
        n.m.g[q & (n.m.g[:, :, DECK + 4] == 0) & sand, DECK + 4] = M["st_moss3"]
    # the tree in its tray, bent by a wind there isn't
    n.box(-0.6, -0.45, 0.6, 0.3, 4, 11, "st_teal")
    n.box(-0.54, -0.39, 0.54, 0.24, 10, 12, "st_moss2")
    n.pipe([(0.2, 0.0, 12), (0.28, -0.05, 18), (0.05, -0.08, 22), (-0.2, -0.05, 25), (-0.55, 0.0, 26)], 2.4, "bark")
    n.pipe([(0.1, -0.08, 21), (0.4, -0.12, 28)], 1.6, "bark")
    n.bush([(-0.6, 0.0, 28, (10, 8, 4)), (-0.2, -0.12, 32, (10, 8, 4)), (0.42, -0.12, 32, (10, 7, 4)), (0.1, -0.2, 36, (8, 6, 3))], 9, ("pine1", "pine2", "leaf2"), 0.12, "neon_pink2")
    # the rake, a paper lamp each side, slate steps, a cushion
    n.pipe([(3.1, -0.9, 6), (2.0, -1.0, 6)], 1.2, "wood_warm")
    n.box(3.05, -1.15, 3.15, -0.65, 5, 8, "wood_warm")
    for sx in (-1, 1):
        n.box(sx * 3.4 - 0.18, -0.55, sx * 3.4 + 0.18, -0.19, 4, 6, "bark2")
        n.box(sx * 3.4 - 0.15, -0.52, sx * 3.4 + 0.15, -0.22, 6, 20, "window")
        n.box(sx * 3.4 - 0.18, -0.55, sx * 3.4 + 0.18, -0.19, 20, 22, "bark2")
        for z in (10, 15):
            n.box(sx * 3.4 - 0.16, -0.53, sx * 3.4 + 0.16, -0.21, z, z + 1, "bark2")
        n.drum(sx * 2.2, 1.32, 10, 0, 5, "umbra_violet" if sx < 0 else "st_wine")
        n.drum(sx * 2.2, 1.32, 3, 4, 5.5, "umbra_black2")
    return n.m


def quarryman():
    s = S["opt"]
    n = bay("quarryman", "box", 1.8)
    n.deck(s, ("floor3", "dark", "floor2"), [(-0.9, -1.3, 0.9, 0.7)])
    r = np.random.RandomState(6).rand(*n.X.shape)
    n.glass(s)
    n.on(n.room & (r > 0.9) & (n.Y < 1.2), "ivory2")

    def block(x0, y0, x1, y1, z0, z1, seed):
        """Marble: white, grey veins running slantwise through it."""
        n.box(x0, y0, x1, y1, z0, z1, "ivory")
        gx, gy, gz = n.m._grid()
        u = gx * 0.8 + gy * 0.7 + gz * 0.9 + 3.5 * np.sin((gx - gy + seed * 9) * 0.13) + seed * 5
        box = (gx > n.x(x0)) & (gx < n.x(x1)) & (gy > n.y(y1)) & (gy < n.y(y0)) & (gz >= DECK + z0) & (gz < DECK + z1)
        n.m.fill(box & (np.mod(u, 17) < 1.4), "st_haze2")
        n.m.fill(box & (np.mod(u, 31) < 1.1), "st_haze")
    # the block on the saw, a third of the way through, slabs already off it
    block(-0.75, -1.1, 0.1, 0.35, 4, 27, 1)
    for k in range(3):
        block(0.26 + k * 0.17, -1.1, 0.36 + k * 0.17, 0.35, 4, 27 - k * 0, 2 + k)
    n.box(-0.95, -1.2, 0.95, 0.45, 0, 4, "opt_iron")
    n.axle(0.14, 0.2, -0.35, 23, 26, "bare_metal")
    n.axle(0.13, 0.21, -0.35, 5, 26, "red2")
    n.axle(0.2, 0.62, -0.35, 5, 33, "opt_yellow")
    for x in (-0.95, 0.85):
        for y in (-1.25, 0.4):
            n.box(x, y, x + 0.1, y + 0.1, 0, 36, "opt_yellow")
    n.box(-0.95, 0.4, 0.95, 0.5, 34, 37, "opt_yellow")
    n.box(-0.95, -1.25, 0.95, -1.15, 34, 37, "opt_yellow")
    # the arch, set out on the floor stone by stone
    for k in range(9):
        a0, a1 = math.pi * k / 9 + 0.03, math.pi * (k + 1) / 9 - 0.03
        t = np.arctan2(-(n.Y - 0.35), n.X + 2.55)
        d = np.hypot(n.X + 2.55, n.Y - 0.35)
        q = (d > 0.55) & (d < 1.0) & (t > a0) & (t < a1)
        n.m.g[q, DECK:DECK + (12 if k == 4 else 9)] = M["ivory" if k % 2 else "ivory2"]
        n.m.g[q & (r > 0.93), DECK + (11 if k == 4 else 8)] = M["st_haze2"]
    for x in (-3.42, -1.96):
        block(x, 0.4, x + 0.42, 0.85, 0, 9, 7)
    # rough blocks the other side, a hammer and chisels on one
    block(1.75, -1.0, 2.6, -0.3, 0, 20, 3)
    block(2.2, 0.0, 3.3, 0.75, 0, 15, 4)
    block(1.45, 0.15, 1.95, 0.65, 0, 11, 5)
    n.pipe([(2.45, 0.3, 17), (2.85, 0.45, 17)], 1.2, "wood_warm")
    n.box(2.36, 0.18, 2.5, 0.42, 15, 20, "gunmetal")
    for k in range(3):
        n.pipe([(2.95 + k * 0.1, 0.2, 16), (2.95 + k * 0.1, 0.5, 16)], 0.9, "bare_metal")
    for sx in (-1, 1):
        n.drum(sx * 1.75, 1.3, 8, 0, 9, "opt_yellow", 9)
        n.drum(sx * 1.75, 1.3, 7.6, 8, 10, "ivory2" if sx < 0 else "st_teal2")
    n.ball(-1.75, 1.3, 9, (6, 6, 4), "ivory2")
    return n.m


def packhorse():
    s = S["atl"]
    n = bay("packhorse", "box", 1.6)
    n.deck(s, ("floor3", "dark", "floor2"))
    n.on(n.room & (np.abs(n.Y - 1.25) < 0.05) & (np.abs(n.X) > 1.6), "ochre")
    n.glass(s)
    X, Y = n.X, n.Y
    # the belt: a long loop, rollers, rails
    def dist(x, y):
        return np.hypot(np.maximum(np.abs(x) - 2.6, 0), y + 0.4)
    d = dist(X, Y)
    belt = (d > 0.42) & (d < 0.98) & n.room
    a = np.where(np.abs(X) < 2.6, X * np.where(Y < -0.4, 1, -1) * 32, np.arctan2(Y + 0.4, np.abs(X) - 2.6) * 24)
    n.m.g[belt, DECK:DECK + 8] = M["gunmetal2"]
    n.m.g[belt, DECK + 8] = M["dark"]
    n.m.g[belt & (np.mod(np.floor(a), 8) < 1.5), DECK + 8] = M["gunmetal"]
    for lo, hi in ((0.38, 0.44), (0.96, 1.03)):
        q = (d > lo) & (d < hi) & n.room
        n.m.g[q, DECK:DECK + 9] = M["atlas_green2"]
        n.m.g[q, DECK + 9:DECK + 11] = M["atlas_cream"]
    # what is on it
    rnd = random.Random(12)
    wraps = (("fabric_oat2", "red2"), ("wood_warm", "ivory"), ("blue2", "ochre"), ("ochre2", "bark2"), ("ivory2", "teal2"), ("red2", "gold"))
    for i, (x, y) in enumerate(((-2.9, 0.25), (-2.2, 0.3), (-1.55, 0.28), (1.6, 0.3), (2.35, 0.28), (3.2, 0.0), (-3.3, -0.4), (3.25, -0.7), (-2.3, -1.1), (-1.5, -1.08), (1.5, -1.1), (2.4, -1.1))):
        w, l, h = rnd.uniform(0.14, 0.25), rnd.uniform(0.14, 0.22), rnd.randint(6, 13)
        c, t = wraps[i % 6]
        n.box(x - w, y - l, x + w, y + l, 9, 9 + h, c)
        n.box(x - 0.03, y - l - 0.01, x + 0.03, y + l + 0.02, 9, 9.6 + h, t)
        n.box(x - w - 0.01, y - 0.03, x + w + 0.01, y + 0.03, 9, 9.6 + h, t)
    # the chute it all comes down, and the eye that reads the labels
    n.box(-0.6, -1.65, 0.6, -0.95, 0, 34, "atlas_green")
    n.box(-0.66, -1.65, 0.66, -0.92, 32, 36, "atlas_cream")
    n.box(-0.42, -0.98, 0.42, -0.9, 10, 28, "dark")
    for k in range(7):
        n.box(-0.4 + k * 0.12, -0.92, -0.31 + k * 0.12, -0.88, 14, 28, "atlas_green2" if k % 2 else "ochre")
    n.box(-0.3, -0.9, 0.3, -0.62, 9, 19, "fabric_oat2")
    n.box(-0.04, -0.91, 0.04, -0.6, 9, 20, "red2")
    for sx in (-1, 1):
        n.box(sx * 0.95 - 0.06, -0.02, sx * 0.95 + 0.06, 0.08, 0, 26, "atlas_cream")
        n.box(sx * 0.95 - 0.06, 0.48, sx * 0.95 + 0.06, 0.58, 0, 26, "atlas_cream")
        n.box(sx * 0.95 - 0.09, -0.04, sx * 0.95 + 0.09, 0.6, 24, 28, "atlas_cream")
        n.box(sx * 0.95 - 0.03, 0.02, sx * 0.95 + 0.03, 0.54, 28, 29, "red2")
    # sacks inside the loop, a scale outside it
    for i, x in enumerate((-1.9, -1.35, -0.6, 0.55, 1.35, 1.95)):
        n.ball(x, -0.42, 7, (9, 7, 8), ("fabric_oat", "fabric_oat2")[i % 2])
        n.drum(x, -0.45, 3, 13, 17, ("fabric_oat2", "fabric_oat")[i % 2], 4)
        n.box(x - 0.08, -0.22, x + 0.08, -0.18, 5, 9, ("red2", "blue2", "teal2")[i % 3])
    for sx in (-1, 1):
        n.box(sx * 2.5 - 0.4, 1.0, sx * 2.5 + 0.4, 1.5, 0, 9, "atlas_green2")
        n.box(sx * 2.5 - 0.42, 0.98, sx * 2.5 + 0.42, 1.52, 9, 11, "atlas_cream")
        for k in range(3):
            n.box(sx * 2.5 - 0.3 + k * 0.22, 1.1, sx * 2.5 - 0.14 + k * 0.22, 1.35, 11, 13 + (k * 2) % 5, ("ivory", "fabric_oat2", "ivory2")[k])
    return n.m


def lodestar():
    s = S["atl"]
    n = bay("lodestar", "prow", 2.2)
    n.deck(s, ("st_ink", "st_ink2", "st_ink"))
    n.glass(s, 30)
    X, Y = n.X, n.Y
    rnd = np.random.RandomState(17)
    noise = np.kron(rnd.rand(X.shape[0] // 5 + 1, X.shape[1] // 5 + 1), np.ones((5, 5)))[:X.shape[0], :X.shape[1]]
    # the rind: rock outside, a pale band, then crystal in to the middle
    d = np.hypot(X / 3.75, (Y + 0.35) / 1.55)
    d = d + (noise - 0.5) * 0.07
    rock = (d < 1.0) & n.room & (Y < 1.05)
    h = np.where(d > 0.86, 17, np.where(d > 0.8, 14, np.floor(5 + np.maximum(d - 0.35, 0) * 18))).astype(int)
    for lo, hi, c in ((0.86, 2.0, "rock2"), (0.8, 0.86, "ivory2"), (0.74, 0.8, "st_haze2"), (0.55, 0.74, "oru_lilac2"), (0.0, 0.55, "oru_plum2")):
        for i, j in zip(*np.nonzero(rock & (d >= lo) & (d < hi))):
            n.m.g[i, j, DECK:DECK + h[i, j] + int(noise[i, j] * 3)] = M[c]
    n.m.g[rock & (d > 0.86) & (noise > 0.7), DECK + 16:DECK + 18] = M["rock3"]
    # points of crystal all leaning in
    r = random.Random(23)
    for k in range(120):
        a = r.uniform(0, math.tau)
        q = r.uniform(0.3, 0.83)
        x, y = math.cos(a) * q * 3.6, -0.35 + math.sin(a) * q * 1.45
        if y > 0.85:
            continue
        z0 = 5 + max(q - 0.35, 0) * 18
        long = r.uniform(6, 13) * (0.7 + q * 0.6)
        lean = 0.012 * long
        c = r.choice(("oru_lilac", "oru_lilac2", "umbra_violet", "oru_orchid", "oru_pale"))
        w = r.uniform(2.0, 3.6)
        for t in range(int(long)):
            f = t / long
            n.drum(x - math.cos(a) * lean * f, y - math.sin(a) * lean * f, w * (1 - max(0, f - 0.6) * 2.2), z0 + t, z0 + t + 1, "oru_pale" if f > 0.8 else c)
    # one clear pillar grown in the middle, lit from under
    n.drum(0, -0.4, 11, 4, 8, "neon_violet", 9)
    for x, y, w, hh in ((0, -0.4, 8, 32), (-0.25, -0.3, 5, 21), (0.27, -0.42, 5.5, 25), (0.1, -0.12, 4, 17)):
        n.drum(x, y, w, 6, 6 + hh * 0.75, "oru_lilac")
        n.drum(x, y, w, 6 + hh * 0.75, 6 + hh, "oru_pale", 0.8)
        n.box(x - 0.02, y + w / 32 - 0.05, x + 0.03, y + w / 32 + 0.02, 8, 6 + hh * 0.7, "ivory")
    # what cut it open: a hammer, a lamp, small stones laid out by colour
    for sx in (-1, 1):
        n.box(sx * 2.3 - 0.55, 1.1, sx * 2.3 + 0.55, 1.55, 0, 9, "atlas_green2")
        n.box(sx * 2.3 - 0.58, 1.08, sx * 2.3 + 0.58, 1.57, 9, 11, "atlas_cream")
        for k in range(5):
            n.ball(sx * 2.3 - 0.42 + k * 0.21, 1.32, 12, 2.8, ("teal", "red2", "opt_yellow", "leaf1", "blue")[k])
    return n.m


def scrapjaw():
    s = S["opt"]
    n = bay("scrapjaw", "step", 1.5)
    n.deck(s, ("opt_iron", "dark", "opt_iron2"))
    # floor patched out of road signs and plate
    rnd = random.Random(31)
    for k in range(30):
        x, y = rnd.uniform(-4.2, 4.2), rnd.uniform(-1.6, 1.4)
        w, l = rnd.uniform(0.25, 0.6), rnd.uniform(0.2, 0.4)
        c = rnd.choice(("rusty", "gunmetal", "opt_yellow2", "teal2", "steel2", "rust2", "gunmetal2"))
        q = n.room & (np.abs(n.X - x) < w) & (np.abs(n.Y - y) < l)
        n.on(q, c)
        n.on(q & (np.abs(np.abs(n.X - x) - w + 0.06) < 0.02) & (np.abs(np.abs(n.Y - y) - l + 0.06) < 0.02), "dark")
    n.glass(s, 22)
    # traffic lights, all of them working, none of them agreeing
    for i, (x, y) in enumerate(((-3.3, 0.35), (-1.35, -1.0), (1.5, -1.05), (3.3, 0.2))):
        n.drum(x, y, 7, 0, 3, "gunmetal2")
        n.drum(x, y, 1.8, 3, 12, "gunmetal")
        n.box(x - 0.2, y - 0.14, x + 0.2, y + 0.14, 10, 37, "opt_yellow2" if i % 2 else "umbra_black2")
        for k, (on, off) in enumerate((("lamp_green", "leaf2"), ("lamp_amber", "ochre2"), ("lamp_red", "red_dark"))):
            c = on if k == (i * 2) % 3 else off
            n.barrel(x, y + 0.12, y + 0.18, 3.6, 14.5 + k * 8, c)
            n.box(x - 0.13, y + 0.14, x + 0.13, y + 0.24, 18 + k * 8, 19 + k * 8, "dark")
    # hubcaps like shields, on a rack
    for k, x in enumerate((-2.65, -2.15, 2.15, 2.65)):
        n.drum(x, -0.75, 9, 0, 4 + (k % 2) * 3, "dark")
        z = 4 + (k % 2) * 3
        n.drum(x, -0.75, 9.5, z, z + 2, "bare_metal", 8)
        dd = np.hypot(n.X - x, n.Y + 0.75) * 32
        aa = np.degrees(np.arctan2(n.Y + 0.75, n.X - x))
        n.m.g[(dd < 7.4) & (dd > 3) & (np.mod(aa, (60, 45, 72, 36)[k]) < 18), DECK + z + 1] = M["dark"]
        n.drum(x, -0.75, 2.4, z + 1, z + 4, ("red2", "opt_yellow", "blue2", "gold")[k])
    # a jukebox in the middle, made of two
    n.box(-0.62, -1.15, 0.62, -0.5, 0, 26, "wood_warm2")
    n.axle(-0.62, 0.62, -0.82, 10.5, 26, "red2")
    for x, c in ((-0.55, "neon_pink"), (-0.44, "neon_amber"), (0.44, "neon_amber"), (0.55, "neon_cyan")):
        n.box(x - 0.045, -0.52, x + 0.045, -0.44, 3, 33, c)
    n.box(-0.36, -0.52, 0.36, -0.46, 16, 28, "st_ink")
    for k in range(4):
        n.barrel(-0.24 + k * 0.16, -0.47, -0.44, 2.2, 23, ("red2", "ivory", "teal2", "ochre")[k])
    n.box(-0.36, -0.5, 0.36, -0.36, 11, 14, "bare_metal")
    for k in range(8):
        n.box(-0.32 + k * 0.085, -0.46, -0.27 + k * 0.085, -0.38, 14, 15, ("ivory", "red2")[k % 2])
    n.box(-0.34, -0.5, 0.34, -0.45, 2, 10, "gold2")
    for k in range(5):
        n.box(-0.3 + k * 0.14, -0.46, -0.24 + k * 0.14, -0.44, 2, 10, "dark")
    # signs leaning about: an arrow in bulbs, a round one, a one-eyed cat of a gauge board
    n.box(-2.6, 0.15, -1.55, 0.25, 3, 19, "blue2")
    for k in range(7):
        n.box(-2.5 + k * 0.1, 0.24, -2.44 + k * 0.1, 0.29, 10, 12, "window")
    for k in range(4):
        n.box(-1.88 + k * 0.06, 0.24, -1.82 + k * 0.06, 0.29, 7 + k * 1.3, 16 - k * 1.3, "window")
    n.barrel(2.05, 0.15, 0.25, 11, 13, "red2")
    n.barrel(2.05, 0.24, 0.28, 8, 13, "ivory")
    n.box(1.85, 0.27, 2.25, 0.3, 11, 15, "dark")
    for sx in (-1, 1):
        for k in range(2):
            n.drum(sx * 1.95, 1.15, 11, k * 6, k * 6 + 5, "dark")
            n.drum(sx * 1.95, 1.15, 9.5, k * 6 + 5, k * 6 + 6, "gunmetal2")
        n.drum(sx * 1.95, 1.15, 6, 12, 14, "rusty")
        n.box(sx * 2.75 - 0.3, 0.9, sx * 2.75 + 0.3, 1.45, 0, 10, "rusty")
        for k in range(5):
            n.axle(sx * 2.75 - 0.2 + k * 0.08, sx * 2.75 - 0.14 + k * 0.08, 1.0 + (k * 7 % 5) * 0.08, 3 + k % 2, 11, ("brass", "steel", "copper", "gunmetal", "teal")[k])
    return n.m


NOSES = {"trawler": trawler, "castellan": castellan, "consul": consul, "kingfisher": kingfisher, "floe": floe, "aurelia": aurelia,
         "bullock": bullock, "percheron": percheron, "mattock": mattock, "cataphract": cataphract, "chamberlain": chamberlain,
         "lifeline": lifeline, "wraith": wraith, "quarryman": quarryman, "packhorse": packhorse, "lodestar": lodestar, "scrapjaw": scrapjaw}
SIDES = {
    "trawler": ("tid", 2.3, shelf("wood_warm", ("red2", "teal2", "ivory2", "brass"), 11)),
    "castellan": ("crv", 2.3, shelf("wood_warm2", ("corv_gold", "ivory", "brass", "steel"), 12)),
    "consul": ("crv", 2.3, shelf("wood_warm2", ("leaf2", "st_wine", "gold", "ivory"), 13)),
    "kingfisher": ("hlx", 2.3, shelf("helix_white2", ("red2", "ochre", "ivory2", "rust"), 14)),
    "floe": ("tid", 2.3, shelf("wood_warm", ("ivory", "red2", "fabric_oat2", "st_haze2"), 15)),
    "aurelia": ("hal", 2.3, shelf("wood_warm", ("fabric_rust", "ochre", "ivory", "teal2", "oru_plum2"), 16)),
    "bullock": ("atl", 2.3, shelf("wood_warm2", ("ochre2", "leaf2", "copper", "fabric_oat"), 17)),
    "percheron": ("atl", 2.3, shelf("wood_warm2", ("bark", "red2", "bare_metal", "fabric_oat"), 18)),
    "mattock": ("opt", 2.3, shelf("wood_warm2", ("gold", "ivory", "red2", "brass", "ivory2"), 19)),
    "chamberlain": ("crv", 2.3, console(("corv_gold2", "blue2"), ("lamp_green", "lamp_amber", "ivory"), 20)),
    "lifeline": ("hlx", 2.3, console(("teal2", "helix_white2"), ("lamp_green", "helix_glow", "red2"), 21)),
    "wraith": ("umb", 2.3, console(("umbra_violet", "st_teal"), ("umbra_seam", "ivory"), 22)),
    "quarryman": ("opt", 2.3, console(("opt_yellow2", "ivory2"), ("lamp_amber", "lamp_red", "ivory"), 23)),
    "packhorse": ("atl", 2.3, console(("atlas_cream2", "ochre2"), ("lamp_amber", "lamp_green", "ivory"), 24)),
    "lodestar": ("atl", 2.3, console(("oru_plum2", "oru_lilac2"), ("oru_pale", "lamp_amber"), 25)),
    "scrapjaw": ("opt", 2.3, console(("rusty", "teal2"), ("lamp_red", "lamp_amber", "lamp_green"), 26)),
}
