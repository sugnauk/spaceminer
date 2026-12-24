"""Galaxy at Large: SHIP NOSES (6): the six ships cut like stones. Four of them
come to a point ahead of the pilot, so what is in there narrows with the hull.
See ship_noses.py for how a nose is built.

| Ship | What is in her nose |
|---|---|
| merlin | a block of spare feathers, sorted by wing |
| goshawk | the rose bed the scent comes from |
| gyrfalcon | a pond, frozen, with firs round it |
| buckler | the shield emitter, three sizes too big for her |
| mace | the breeches of her four guns, and the belts that feed them |
| claymore | a field of barley and a standing stone |
"""
import math
import random

import numpy as np

import voxlib as V
from ship_cabin import DECK, S
from ship_noses import Nose, bay
from ship_noses_hull import console, shelf
from ship_noses_small import lamp, polar

M = V.M


def merlin():
    s = S["umb"]
    n = Nose("merlin", None, 3)
    n.deck(s, ("bark2", "umbra_black", "bark"))
    n.close(s, 22)
    n.step(s)
    for y0, y1, w, z in ((-0.75, 0.1, 0.5, 14), (0.15, 0.95, 0.72, 10)):       # two steps of a block, feathers standing in it
        w = min(w, n.half(y0) - 0.32) if y0 < 0 else w
        n.box(-w, y0, w, y1, 0, z, "bark")
        n.box(-w - 0.03, y1 - 0.05, w + 0.03, y1 + 0.02, z - 2, z, "umbra_violet")
        rows = int((y1 - y0) / 0.2)
        for r in range(rows):
            y = y0 + 0.12 + r * 0.2
            c = int(w / 0.13)
            for k in range(-c, c + 1):
                x, high = k * 0.12, 9 + abs(k) * 1.2 + (r % 2)
                n.drum(x, y, 0.8, z, z + 4, "ivory")
                n.box(x - 0.035, y - 0.02, x + 0.035, y + 0.02, z + 3, z + high, ("gunmetal2", "ivory2", "bark2", "gunmetal")[(r + abs(k)) % 4])
                n.box(x - 0.035, y - 0.02, x + 0.035, y + 0.02, z + high - 2, z + high, "umbra_black" if (r + k) % 3 else "gold2")
    for sx in (-1, 1):
        lamp(n, sx * 0.98, 1.25, 10, "gold2")
    n.box(-0.55, 1.2, 0.55, 1.55, 0, 7, "umbra_black2")
    n.box(-0.55, 1.5, 0.55, 1.57, 5, 7, "umbra_violet")
    n.box(-0.35, 1.27, -0.02, 1.47, 7, 8, "ivory")                              # needle, thread, a book of who flew what
    n.pipe([(0.12, 1.35, 7.5), (0.42, 1.42, 7.5)], 0.6, "ivory2")
    n.drum(0.3, 1.3, 1.8, 7, 10, "red2")
    return n.m


def goshawk():
    s = S["umb"]
    n = Nose("goshawk", None, 7)
    n.deck(s, ("umbra_black2", "umbra_black", "war_gun2"))
    n.close(s, 28)
    n.step(s)
    X, Y = n.X, n.Y
    edge = np.array([n.half(y) for y in Y[0]])[None, :]
    path = np.abs(X) < 0.24
    bed = (np.abs(X) < edge - 0.55) & (Y > -3.35) & (Y < 1.0) & ~path
    curb = (np.abs(X) < edge - 0.48) & (Y > -3.42) & (Y < 1.07) & (np.abs(X) > 0.17)
    n.on(curb, "umbra_violet", 6)
    n.on(bed, "ter_dirt", 7)
    n.on(path & (Y > -3.4) & n.full, "ter_gravel")
    n.on(path & (Y > -3.4) & n.full & (np.mod(Y, 0.42) < 0.3) & (np.abs(X) < 0.17), "ivory2", 1)
    blooms = ("red2", "neon_pink2", "ivory", "ochre", "oru_lilac", "st_wine")
    rnd = random.Random(6)
    k = 0
    for row in range(6):                                                      # a colour a row, darkest by the pilot
        y = -2.9 + row * 0.7
        w = n.half(y) - 0.85
        c = max(1, int((w - 0.3) / 0.55) + 1)
        for i in range(c):
            x = 0.62 + i * 0.6
            if x > w + 0.12:
                break
            for sx in (-1, 1):
                r = rnd.uniform(6.5, 8.5)
                n.bush([(sx * x, y, 13, (r, r, 6)), (sx * x + 0.05, y - 0.05, 18, (r * 0.7, r * 0.7, 4))], 20 + k, ("leaf1", "pine2", "leaf1"), 0.2)
                for _ in range(8):
                    a, d = rnd.uniform(0, math.tau), rnd.uniform(0.2, 1.0) * r / 32
                    z = 21 - d * 24
                    n.ball(sx * x + d * math.cos(a), y + d * math.sin(a) * 0.9, z, 1.9, blooms[row % 6])
                    n.ball(sx * x + d * math.cos(a), y + d * math.sin(a) * 0.9 + 0.02, z + 1.2, 0.9, "ivory2" if row != 2 else "neon_pink2")
                k += 1
    for sx in (-1, 1):                                                        # an arch of pipe that rains on them, the basket, the shears
        n.pipe([(sx * 0.28, -1.6, 7), (sx * 0.28, -1.6, 30), (0, -1.6, 33)], 0.9, "copper")
        n.pipe([(sx * 0.28, 0.6, 7), (sx * 0.28, 0.6, 30), (0, 0.6, 33)], 0.9, "copper")
    n.pipe([(0, -3.2, 33), (0, 0.9, 33)], 0.9, "copper")
    n.drum(-1.1, 1.42, 7, 0, 6, "wood_warm", 8.5)
    rnd = random.Random(3)
    for _ in range(16):
        n.ball(-1.1 + rnd.uniform(-0.18, 0.18), 1.42 + rnd.uniform(-0.18, 0.18), 6.5, 2.2, rnd.choice(blooms))
    n.drum(1.1, 1.42, 6, 0, 9, "teal2", 5)
    n.pipe([(1.25, 1.42, 6), (1.5, 1.4, 11)], 1.0, "teal2")
    return n.m


def gyrfalcon():
    s = S["umb"]
    n = bay("gyrfalcon", "prow", 1.1, 24, 9, True)
    n.deck(s, ("ivory2", "ivory2", "ivory"))
    X, Y = n.X, n.Y
    noise = np.kron(np.random.RandomState(8).rand(X.shape[0] // 6 + 1, X.shape[1] // 6 + 1), np.ones((6, 6)))[:X.shape[0], :X.shape[1]]
    r = np.hypot(X / 2.35, (Y + 0.35) / 0.98) + noise * 0.05
    n.on(n.room, "ivory", 3)
    n.on(n.room & (r > 1.0) & (noise > 0.45), "ivory", 5)
    n.on(n.room & (r > 1.12) & (noise > 0.7), "helix_white", 7)
    pond = r < 1.0
    n.m.g[pond, DECK:DECK + 8] = 0
    n.on(pond, "rock_ice", 1)
    n.on(pond & (r < 0.8), "st_teal2", 1)
    n.on(pond & (r < 0.8) & (np.mod(X * 1.7 + Y * 2.3 + noise, 1) < 0.35), "rock_ice", 1)
    for x, y, q, a0, a1 in ((-0.5, -0.4, 0.6, 20, 330), (0.6, -0.35, 0.6, 200, 510), (1.3, -0.5, 0.35, 0, 300), (-1.4, -0.2, 0.42, 90, 380)):
        d, a = polar(n, x, y)
        n.on(pond & (np.abs(d - q) < 0.02) & (np.mod(a - a0, 360) < a1 - a0), "ivory", 1)
    n.glass(s)

    def tree(x, y, k):
        n.drum(x, y, 1.6, 3, 10, "bark2")
        for t in range(3):
            n.drum(x, y, (9 - t * 2.4) * k, 8 + t * 7 * k, 17 + t * 7 * k, "pine1", 1)
            n.drum(x, y, (7.5 - t * 2.4) * k, 11 + t * 7 * k, 13 + t * 7 * k, "ivory", (6.2 - t * 2.4) * k)
    for x, y, k in ((-3.6, -0.5, 1.15), (-3.0, -1.15, 1.0), (-3.75, 0.45, 0.8), (3.6, -0.4, 1.2), (3.05, -1.2, 0.95), (3.8, 0.5, 0.75), (-1.9, -1.55, 0.7), (2.0, -1.55, 0.75)):
        tree(x, y, k)
    for sx in (-1, 1):
        lamp(n, sx * 1.9, 0.95, 20, "gunmetal2")
    n.box(-0.75, 0.95, 0.75, 1.25, 8, 11, "wood_warm")                          # the bench where you put your skates on
    n.box(-0.65, 1.0, -0.5, 1.2, 3, 8, "bark", True)
    for x, c in ((-0.35, "red2"), (-0.2, "red2")):
        n.box(x - 0.05, 1.02, x + 0.05, 1.2, 11, 15, c)
    n.ball(3.0, 0.95, 9, 7, "ivory")                                            # and who keeps it for you
    n.ball(3.0, 0.95, 18, 5, "ivory")
    n.ball(3.0, 0.95, 25, 3.8, "ivory")
    n.drum(3.0, 0.95, 4.6, 27, 28, "umbra_black")
    n.drum(3.0, 0.95, 3, 28, 32, "umbra_black")
    n.box(2.86, 1.02, 3.14, 1.1, 20, 23, "red2")
    n.box(2.98, 1.06, 3.02, 1.2, 24, 26, "ochre")
    return n.m


def buckler():
    s = S["war"]
    n = Nose("buckler", None, 3)
    n.deck(s, ("floor3", "dark", "hdeck2"))
    n.close(s, 20)
    n.step(s)
    y0 = 0.45
    d, a = polar(n, 0, y0)
    for r, z0, z1, c in ((0.78, 0, 6, "gunmetal2"), (0.74, 6, 8, "war_red2"), (0.6, 8, 13, "war_gun"), (0.5, 13, 15, "steel2"), (0.4, 15, 20, "helix_glow"), (0.24, 20, 24, "ivory")):
        n.drum(0, y0, r * 32, z0, z1, c)
    q = (d < 0.74) & (d > 0.62) & (np.mod(a, 30) < 14)
    n.m.g[q, DECK + 8:DECK + 14] = M["copper"]
    q = (d < 0.5) & (d > 0.42) & (np.mod(a, 45) < 12)
    n.m.g[q, DECK + 15:DECK + 21] = M["steel2"]
    for sx in (-1, 1):
        n.hose((sx * 0.5, y0 + 0.5, 8), (sx * 1.0, 1.55, 4), 2, 2.0, ("red2", "red2", "dark"))
        n.pipe([(sx * 0.22, y0 - 0.5, 12), (sx * 0.14, -0.4, 12)], 1.8, "copper")
    n.box(-0.32, 1.35, 0.32, 1.62, 0, 9, "war_gun2")
    n.box(-0.26, 1.42, 0.26, 1.58, 9, 10, "dark")
    for k, c in enumerate(("lamp_green", "lamp_green", "lamp_amber", "lamp_red")):
        n.box(-0.22 + k * 0.12, 1.46, -0.15 + k * 0.12, 1.54, 10, 11, c)
    n.box(-0.2, 1.6, 0.2, 1.64, 3, 7, "ivory")                                 # "DO NOT LEAN"
    return n.m


def mace():
    s = S["war"]
    n = Nose("mace", None, 9)
    n.deck(s, ("floor3", "dark", "hdeck2"), [(-0.4, -2.8, 0.4, 1.5)])
    n.close(s, 30)
    n.step(s)
    for sx in (-1, 1):
        for x, y in ((0.95, -2.2), (2.2, -0.75)):                               # two a side, the outer pair further back
            n.box(sx * x - 0.42, y - 0.1, sx * x + 0.42, y + 1.75, 0, 7, "gunmetal2")
            n.barrel(sx * x, y - 0.75, y + 0.25, 6.5, 17, "gunmetal", 5.5)
            n.box(sx * x - 0.33, y + 0.2, sx * x + 0.33, y + 1.35, 7, 27, "war_gun")
            n.box(sx * x - 0.35, y + 0.3, sx * x + 0.35, y + 0.42, 7, 28, "war_red2")
            n.box(sx * x - 0.35, y + 1.1, sx * x + 0.35, y + 1.2, 7, 28, "war_red2")
            n.box(sx * x - 0.14, y + 0.5, sx * x + 0.14, y + 1.0, 27, 28.6, "dark")
            n.barrel(sx * x, y + 1.35, y + 1.6, 7.5, 17, "steel2")
            n.barrel(sx * x, y + 1.6, y + 1.68, 4, 17, "gold2")
            n.pipe([(sx * x, y + 1.66, 17), (sx * x + 0.18, y + 1.72, 23)], 1.1, "war_red")
            for k in range(3):
                n.box(sx * x - 0.2, y + 0.55 + k * 0.16, sx * x - 0.1, y + 0.62 + k * 0.16, 28.6, 29.6, "brass")
        n.drum(sx * 1.25, 1.12, 12, 0, 13, "war_gun2")                          # a drum a side, and a belt to each breech
        n.drum(sx * 1.25, 1.12, 10.5, 12, 13.6, "dark")
        for k in range(16):
            t = k * math.tau / 16
            n.drum(sx * 1.25 + 0.25 * math.cos(t), 1.12 + 0.25 * math.sin(t), 1.5, 13, 17, "brass")
            n.drum(sx * 1.25 + 0.25 * math.cos(t), 1.12 + 0.25 * math.sin(t), 0.8, 17, 19, "war_red")
        n.hose((sx * 1.05, 0.85, 17), (sx * 0.62, -1.3, 23), 4, 2.2, ("brass", "brass", "gunmetal2"))
        n.hose((sx * 1.5, 0.95, 17), (sx * 1.88, 0.1, 23), 3, 2.2, ("brass", "brass", "gunmetal2"))
        n.box(sx * 2.7 - 0.3, 1.25, sx * 2.7 + 0.3, 1.62, 0, 10, "olive")
        n.box(sx * 2.7 - 0.32, 1.23, sx * 2.7 + 0.32, 1.64, 9, 11, "olive2")
        n.box(sx * 2.7 - 0.2, 1.62, sx * 2.7 + 0.2, 1.66, 3, 7, "stencil")
    return n.m


def claymore():
    s = S["war"]
    n = bay("claymore", "step", 1.2, 24, 9, True)
    n.deck(s, ("wood_warm2", "bark2", "bark"))
    X, Y = n.X, n.Y
    field = n.room & (Y < 0.85) & (np.abs(X) < 4.2)
    n.on(n.room & (Y < 0.95), "bark", 5)
    n.on(field, "ter_dirt", 6)
    way = np.abs(X - 0.55 * np.sin(Y * 1.9)) < 0.3                               # a path up to the stone, never quite straight
    stone, _ = polar(n, 0.0, -1.0)
    crop = field & ~way & (stone > 0.75)
    u, v = np.floor(X * 32).astype(int), np.floor(Y * 32).astype(int)
    rnd = np.random.RandomState(12).rand(*X.shape)
    ear = crop & ((u + v) % 2 == 0) & (v % 5 < 3) & (rnd > 0.18)
    tall = (15 + 2.2 * np.sin(X * 2.1 + Y * 1.3) + 1.4 * np.sin(X * 5.3 - Y * 3.1) + rnd * 2).astype(int)
    for i, j in zip(*np.nonzero(ear)):
        h = DECK + tall[i, j]
        n.m.g[i, j, DECK + 6:h - 4] = M["ochre2" if rnd[i, j] < 0.7 else "leaf2"]
        n.m.g[i, j, h - 4:h] = M["gold2" if rnd[i, j] < 0.55 else ("ochre" if rnd[i, j] < 0.85 else "ivory2")]
    n.on(field & way, "ter_dust", 6)
    n.on(field & (stone < 0.75), "ter_grass3", 7)
    n.glass(s)
    for k in range(24):                                                        # the stone: a lean, a notch, lichen
        w = 0.33 - k * 0.006 - (0.08 if k > 20 else 0)
        n.box(-w + k * 0.004, -1.14, w + k * 0.002, -0.88, 7 + k, 8 + k, "rock3" if k % 7 else "rock2")
    n.box(-0.14, -0.9, 0.1, -0.86, 14, 16, "ter_moss")
    n.box(0.04, -0.9, 0.2, -0.86, 21, 24, "ter_moss")
    for z in (11, 18, 25):
        n.box(-0.05, -0.89, 0.05, -0.86, z, z + 2, "rock1")
    n.drum(-0.3, -0.72, 2.4, 7, 10, "copper")                                   # a dram for it, every harvest
    for sx in (-1, 1):                                                          # sacks, a scythe, a sieve
        for k in range(3):
            n.ball(sx * (2.5 + (k % 2) * 0.55), 1.3, 5 + (k // 2) * 7, (9, 7, 7), "fabric_oat" if k % 2 else "fabric_oat2")
            n.drum(sx * (2.5 + (k % 2) * 0.55), 1.3, 2, 11 + (k // 2) * 7, 14 + (k // 2) * 7, "fabric_oat")
        lamp(n, sx * 1.5, 1.25, 14, "bark2")
    n.pipe([(3.5, 1.2, 1), (3.85, 0.9, 30)], 1.2, "wood_warm")
    n.pipe([(3.85, 0.9, 30), (3.5, 0.95, 32), (3.2, 1.0, 29)], 1.0, "steel")
    n.drum(-3.75, 1.25, 9, 0, 5, "wood_warm")
    n.drum(-3.75, 1.25, 7.8, 3, 5.5, "ochre2")
    return n.m


NOSES = {"merlin": merlin, "goshawk": goshawk, "gyrfalcon": gyrfalcon, "buckler": buckler, "mace": mace, "claymore": claymore}
SIDES = {
    "goshawk": ("umb", 2.3, shelf("bark2", ("neon_pink2", "ochre", "teal2", "umbra_violet", "ivory"), 41)),
    "gyrfalcon": ("umb", 2.3, console(("lamp_blue", "umbra_seam"), ("lamp_blue", "ivory", "umbra_seam"), 42)),
    "mace": ("war", 2.3, console(("lamp_red_dim", "ember"), ("lamp_red", "lamp_amber", "stencil"), 43)),
    "claymore": ("war", 2.3, shelf("wood_warm2", ("ochre", "copper", "ochre2", "gold2", "ivory2"), 44)),
}
