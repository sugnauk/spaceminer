"""Galaxy at Large: SHIP DECKS (vx_sk_<ship>_*), what is drawn by hand for one
ship and stands in no other: its painted deck, and the pieces its crew live
and work with. The plan each stands in is godot/src/stations/ship_decks.gd;
everything shared by a maker's ships is ship_cabin.py.

Run from the repo root:
    python3 art/voxel/pipeline/ship_decks.py [ship or piece...]

| Ship | What she is | Her own pieces |
|---|---|---|
| nomad | a home for a year away | bar, ring (sunken sofa), window (seat), chart, bed, basin, shower, crops, tree, drone, kit |
| trawler | a working boat | range, booth, barrels, coats, berth, winch, sorter, nets |
| halberd | built round her guns | gunner, brief, weights, carousel, shells, berth, shield |

The other ships are in the files MORE names.

Decks: a ship's whole floor is one painting (32 to the tile, drawn from the
nose down), cut into slabs of SLAB rows: vx_sk_<ship>_deck_<n>, BASE voxels
thick with one more for what stands proud of it.
Scale and axes as ship_cabin.py: x east, +y NORTH, z up from the deck.
"""
import importlib
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import atelier  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import leaves, model, rr_mask  # noqa: E402
from ship_cabin import S, body, cushion, cut_top, door, front, paint, shell  # noqa: E402

M = V.M
line3 = KL.line3
HLX, TID, WAR = S["hlx"], S["tid"], S["war"]
SLAB = 11
MORE = ("ship_decks_small", "ship_decks_dash", "ship_decks_slim", "ship_decks_medium", "ship_decks_quiet", "ship_decks_work",
        "ship_decks_long", "ship_decks_guard", "ship_decks_night", "ship_decks_clutter", "ship_decks_large", "ship_decks_bombers", "ship_decks_liners", "ship_decks_heavy", "ship_decks_capital", "ship_decks_thessil", "ship_decks_oruun", "ship_decks_cut", "ship_decks_classics", "ship_decks_wings")
BASE = 3
WALL = 22            # a partition's height over the deck


def rod(m, x, y, r, z0, z1, mat):
    gx, gy, gz = m._grid()
    m.fill((np.hypot(gx - x, gy - y) < r) & (gz >= z0) & (gz < z1), mat)


def noise(m, seed):
    return np.random.RandomState(seed).rand(m.sx, m.sy)


# ================================================================ the decks


class Deck:
    """A deck to paint on: tile coordinates, x across and y down from the nose."""

    def __init__(self, cols, rows, base):
        self.cols, self.rows = cols, rows
        self.nose, self.fore = 2, 5        # rows of glazed nose, and of nose and bridge
        self.side = 1 if cols >= 5 else 0  # columns left out either side of the bridge
        self.c = np.full((rows * 32, cols * 32), M[base], np.uint8)
        self.h = np.zeros((rows * 32, cols * 32), np.int8)
        v, u = np.mgrid[0:rows * 32, 0:cols * 32]
        self.X, self.Y = (u + 0.5) / 32.0, (v + 0.5) / 32.0
        self.u, self.v = u, v
        self.gone = np.zeros(u.shape, bool)

    def area(self, x0, y0, x1, y1, r=0.0):
        X, Y = self.X, self.Y
        a = (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)
        if r:
            a &= np.hypot(X - np.clip(X, x0 + r, x1 - r), Y - np.clip(Y, y0 + r, y1 - r)) <= r
        return a

    def ring(self, x, y, r0, r1, k=1.0):
        d = np.hypot(self.X - x, (self.Y - y) * k)
        return (d >= r0) & (d < r1)

    def line(self, x0, y0, x1, y1, w):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((self.X - x0) * dx + (self.Y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
        return np.hypot(self.X - x0 - t * dx, self.Y - y0 - t * dy) < w * 0.5

    def put(self, mask, mat, up=None):
        self.c[mask] = M[mat]
        if up is not None:
            self.h[mask] = up

    def planks(self, mask, mats, seam, w=6, along="y", seed=1, slant=0.0):
        """Boards of their own lengths, no two joints in line."""
        a, b = (self.v, self.u) if along == "y" else (self.u, self.v)
        b = np.floor(b + a * slant).astype(int) + 4000
        row = b // w
        rnd = np.random.RandomState(seed)
        off, ln = rnd.randint(0, 90, 9000), rnd.randint(38, 74, 9000)
        n = (a + off[row]) // ln[row]
        tone = rnd.randint(0, 10, 9000)[(row * 7 + n * 131) % 9000]
        for k, mt in enumerate(mats):
            self.put(mask & (tone % len(mats) == k), mt)
        self.put(mask & ((b % w == 0) | ((a + off[row]) % ln[row] == 0)), seam)

    def plates(self, mask, xs, ys, seam, hi=None):
        """Deck plates between the lines given (tiles), each edge drawn once."""
        for x in xs:
            self.put(mask & (self.u == int(x * 32)), seam)
            if hi:
                self.put(mask & (self.u == int(x * 32) + 1), hi)
        for y in ys:
            self.put(mask & (self.v == int(y * 32)), seam)
            if hi:
                self.put(mask & (self.v == int(y * 32) + 1), hi)

    def bolts(self, pts, mat="steel"):
        for x, y in pts:
            self.put((np.abs(self.X - x) < 0.04) & (np.abs(self.Y - y) < 0.04), mat, 1)

    def grate(self, mask, mat="steel2", hole="dark", step=4):
        self.put(mask, hole, -1)
        self.put(mask & ((self.u % step == 0) | (self.v % (step * 2) == 0)), mat, 0)

    def wear(self, mask, mat, n, seed, long=0.5):
        rnd = random.Random(seed)
        ys, xs = np.nonzero(mask)
        for _ in range(n):
            i = rnd.randrange(len(xs))
            x, y, a = xs[i] / 32.0, ys[i] / 32.0, rnd.uniform(0, 3.14)
            q = rnd.uniform(0.08, long)
            self.put(mask & self.line(x, y, x + math.cos(a) * q, y + math.sin(a) * q, 0.05), mat)

    def text(self, s, x, y, k, mat, mask=None, turned=False):
        """Stencilled letters, k painted dots to a dot of the letter."""
        glyph = {"8": "01110100011000101110100011000101110", "A": "01110100011000111111100011000110001", "B": "11110100011000111110100011000111110", "D": "11110100011000110001100011000111110",
                 "E": "11111100001000011110100001000011111", "F": "11111100001000011110100001000010000", "G": "01111100001000010011100011000101111",
                 "H": "10001100011000111111100011000110001", "I": "11111001000010000100001000010011111", "K": "10001100101010011000101001001010001",
                 "L": "10000100001000010000100001000011111", "M": "10001110111010110101100011000110001", "N": "10001110011010110011100011000110001",
                 "O": "01110100011000110001100011000101110", "P": "11110100011000111110100001000010000", "R": "11110100011000111110101001001010001",
                 "S": "01111100001000001110000010000111110", "T": "11111001000010000100001000010000100", "U": "10001100011000110001100011000101110",
                 "V": "10001100011000110001100010101000100", "W": "10001100011000110101101011101110001", "0": "01110100011001110101110011000101110", "1": "00100011000010000100001000010001110",
                 "2": "01110100010000100110010001000011111", "4": "00010001100101010010111110001000010", "7": "11111000010001000100010000100001000",
                 "-": "00000000000000011111000000000000000", " ": "0" * 35, "C": "01111100001000010000100001000001111", "Y": "10001100010101000100001000010000100"}
        for n, ch in enumerate(s):
            g = glyph[ch]
            for i in range(35):
                if g[i] == "1":
                    a, b = (n * 6 + i % 5) * k, (i // 5) * k
                    u0, v0 = int(x * 32) + (a if not turned else -b), int(y * 32) + (b if not turned else a)
                    q = (self.u >= u0) & (self.u < u0 + k) & (self.v >= v0) & (self.v < v0 + k)
                    self.put(q if mask is None else q & mask, mat)

    def outline(self, spans):
        """Nothing outside the rooms of a deck in its hull's shape: from row,
        to row, columns left out either side."""
        for y0, y1, *ins in spans:
            self.gone |= self.area(0, y0, self.cols, y1) & ((self.X < ins[0]) | (self.X >= self.cols - ins[-1]))

    def slabs(self, ship):
        out = {}
        # the glazed nose is a model of its own, and the bridge a tile narrower each side
        side = self.side
        self.c[(self.Y < self.nose) | ((self.Y < self.fore) & ((self.X < side) | (self.X >= self.cols - side)))] = 0
        self.c[self.gone] = 0
        for n, r0 in enumerate(range(0, self.rows, SLAB)):
            r1 = min(self.rows, r0 + SLAB)

            def make(r0=r0, r1=r1):
                c = self.c[r0 * 32:r1 * 32][::-1].T
                h = self.h[r0 * 32:r1 * 32][::-1].T
                m = model(c.shape[0], c.shape[1], BASE + 1)
                for z in range(BASE + 1):
                    m.g[:, :, z] = np.where(z < BASE + h, c, 0)
                return m
            out["vx_sk_%s_deck_%d" % (ship, n)] = make
        return out


def nomad_deck():
    """Warm boards in the lounge, laid round the sofa; tiles in the wash
    place; a garden path; a hold floor that has been swept."""
    d = Deck(11, 21, "ter_conc2")
    # the bridge: big soft panels fanning out from the helm
    br = d.area(0, 0, 11, 5)
    ang = np.degrees(np.arctan2(d.Y - 0.5, d.X - 5.5))
    rad = np.hypot(d.X - 5.5, d.Y - 0.5)
    d.put(br, "hdeck3")
    d.put(br & (np.abs(np.mod(ang, 30)) < 32.0 / 18 / np.maximum(rad, 0.4)), "hdeck2")
    for r in (2.1, 3.6):
        d.put(br & d.ring(5.5, 0.5, r, r + 0.045), "hdeck2")
    d.put(br & d.ring(5.5, 0.5, 3.0, 3.09), "cyan_dim")
    # the lounge: boards, turning round the ring of the sofa
    lo = d.area(0, 5, 11, 10)
    d.planks(lo, ("wood_warm", "wood_warm2", "wood_warm"), "bark", 7, "x", 4)
    d.planks(lo & d.ring(6.75, 7.95, 0, 2.15), ("wood_warm2", "wood_warm2", "bark"), "bark2", 6, "y", 9, 0.55)
    for a, b, mt in ((2.08, 2.16, "ivory2"), (2.16, 2.26, "bark2")):
        d.put(lo & d.ring(6.75, 7.95, a, b), mt)
    gl = d.area(0, 5, 3.3, 8.1, 0.0) & ~d.area(3.0, 6.4, 3.4, 8.2)           # slate under the galley
    d.put(gl, "hdeck3")
    d.plates(gl, (0.7, 1.5, 2.3, 3.0), (6.1, 6.8, 7.5), "hdeck2")
    d.put(d.area(3.24, 5, 3.32, 8.18) | d.area(0, 8.1, 3.32, 8.18), "brass")
    rug = d.area(9.2, 6.7, 9.92, 9.4, 0.1)                                    # a runner by the window
    d.put(rug, "fabric_rust", 1)
    d.put(rug & (np.mod(d.Y, 0.45) < 0.12), "ivory")
    # the cabins: carpet in each, a hall of long boards across the ship
    cab = d.area(0, 10, 11, 14)
    d.planks(cab, ("wood_warm2", "wood_warm"), "bark", 6, "x", 21)
    d.put(d.area(0, 10, 2.7, 12.75), "teal2")
    dots = (np.mod(d.u + (d.v // 8 % 2) * 6, 12) < 2) & (d.v % 8 < 2)
    d.put(d.area(0, 10, 2.7, 12.75) & dots, "ivory2")
    d.put(d.area(4.7, 10, 7.9, 12.75), "fabric_rust")
    d.put(d.area(4.95, 10.2, 7.65, 12.5) & ~d.area(5.05, 10.3, 7.55, 12.4), "fabric_oat")
    d.put(d.area(4.7, 10, 7.9, 12.75) & (np.abs(np.mod(d.X + d.Y, 0.7) - 0.35) < 0.03), "rusty")
    wash = d.area(7.9, 10, 11, 12.75)
    d.put(wash, "ivory")
    d.put(wash & ((d.u // 8 + d.v // 8) % 2 == 0), "teal")
    d.put(wash & ((d.u % 8 == 0) | (d.v % 8 == 0)), "ivory2")
    run = d.area(2.95, 10.1, 4.45, 13.0, 0.2)
    d.put(run, "blue2", 1)
    d.put(run & ~d.area(3.05, 10.2, 4.35, 12.9, 0.15), "ivory2")
    d.put(run & (np.abs(np.abs(d.X - 3.7) + np.abs(np.mod(d.Y, 0.8) - 0.4) - 0.3) < 0.04), "gold")
    # the garden: stone, soil and moss, a path of slabs nobody cut to match
    ga = d.area(0, 14, 11, 17)
    d.put(ga, "ter_moss")
    n = np.random.RandomState(5).rand(*d.c.shape)
    d.put(ga & (n > 0.75), "ter_grass1")
    d.put(ga & (n > 0.93), "ter_grass2")
    d.put(d.area(8.3, 14, 11, 17), "hdeck3")
    d.plates(d.area(8.3, 14, 11, 17), (9.2, 10.3), (15.1, 16.2), "hdeck2")
    d.put(d.area(8.22, 14, 8.32, 17), "wood_warm")
    for x, y, a, b in ((7.5, 14.3, 0.52, 0.32), (7.35, 14.95, 0.42, 0.3), (6.8, 15.45, 0.47, 0.33), (6.1, 15.8, 0.36, 0.26), (5.75, 16.3, 0.46, 0.26),
                       (5.4, 16.8, 0.5, 0.2), (6.95, 16.25, 0.3, 0.2), (4.7, 15.35, 0.42, 0.24), (3.7, 15.2, 0.38, 0.24), (2.7, 15.15, 0.4, 0.22), (1.6, 15.2, 0.38, 0.22)):
        q = ((d.X - x) / a) ** 2 + ((d.Y - y) / b) ** 2 + 0.16 * np.sin(d.X * 9 + y * 5)
        d.put(ga & (q < 1.16), "ter_gravel")
        d.put(ga & (q < 1), "ter_conc2", 1)
        d.put(ga & (q < 0.7) & (n > 0.94), "ter_gravel")
    for i in range(16):
        x, y = 0.4 + (i * 2.71) % 7.4, 14.3 + (i * 1.37) % 2.5
        d.put(ga & (d.h == 0) & (np.hypot(d.X - x, d.Y - y) < 0.05) & (d.X < 8.1), ("ter_flower", "fabric_rust", "ivory")[i % 3], 1)
    q = d.area(8.5, 15.25, 10.85, 16.85, 0.12)                                 # the workshop: a mat, and filings
    d.put(q, "hdeck2")
    d.put(q & ~d.area(8.57, 15.32, 10.78, 16.78, 0.1), "ochre")
    d.put(q & (n > 0.965), "copper")
    # the hold: four big plates, a painted parking bay for the drone
    ho = d.area(0, 17, 11, 21)
    d.put(ho, "hdeck3")
    d.plates(ho, (3.9, 7.4), (18.9,), "hdeck", "hdeck2")
    d.plates(d.area(7.4, 17, 11, 21), (9.3,), (17.9, 20.1), "hdeck")
    bay = d.area(0.35, 18.3, 3.6, 20.6, 0.35)
    d.put(bay & ~d.area(0.42, 18.37, 3.53, 20.53, 0.3), "helix_cyan")
    d.put(d.area(4.0, 20.4, 7.0, 21) & (np.mod(d.X * 4 + d.Y * 4, 2) < 1), "ochre")
    d.text("NOMAD", 4.55, 17.75, 2, "ivory2")
    d.wear(ho, "hdeck", 26, 3)
    d.wear(br, "hdeck2", 12, 8, 0.3)
    d.wear(lo, "bark", 16, 5, 0.35)
    return d


def trawler_deck():
    """Painted boards worn to the wood in the wheelhouse and the mess; the
    working deck is wet steel with a well for the winch."""
    d = Deck(7, 26, "wood_warm2")
    wh = d.area(0, 0, 7, 5)
    d.planks(wh, ("wood_warm2", "wood_warm2", "bark"), "bark2", 8, "y", 3)
    mat = d.area(2.7, 3.75, 4.35, 4.5, 0.15)
    d.put(mat, "rusty", 1)
    d.put(mat & (d.v % 4 == 0), "bark2")
    # the mess: boards painted teal long ago, bare where people walk
    me = d.area(0, 5, 7, 9)
    d.planks(me, ("teal2", "teal2", "teal2"), "gunmetal2", 8, "y", 13)
    n = np.random.RandomState(2).rand(d.rows * 4 + 1, d.cols * 4 + 1)
    soft = np.kron(n, np.ones((8, 8)))[:d.c.shape[0], :d.c.shape[1]]
    path = np.minimum(np.abs(d.X - (3.5 + np.clip((d.Y - 6.4) / 2.4, 0, 1) * 1.0)), 9)
    bare = me & (path + soft * 0.55 < 0.85)
    d.planks(bare, ("wood_warm2", "wood_warm"), "bark2", 8, "y", 13)
    d.put(d.area(0.0, 5, 2.6, 6.35), "hdeck2")                                # tin sheet by the range
    d.put(d.area(0.0, 5, 2.6, 6.35) & ((d.u + d.v) % 8 == 0), "hdeck3")
    d.put(d.area(0.0, 6.35, 2.6, 6.42) | d.area(2.55, 5, 2.62, 6.42), "copper", 1)
    # the berths: canvas and rag rugs
    be = d.area(0, 9, 7, 12)
    d.planks(be, ("wood_warm2", "bark", "wood_warm2"), "bark2", 7, "y", 31)
    for x, y, a, b, mats in ((2.2, 10.9, 0.62, 0.85, ("red2", "ochre", "ivory2", "teal2")), (5.6, 11.0, 0.62, 0.7, ("blue2", "ivory2", "rusty"))):
        q = np.sqrt(((d.X - x) / a) ** 2 + ((d.Y - y) / b) ** 2)
        for k in range(8):
            d.put(be & (q >= k / 8.0) & (q < (k + 1) / 8.0), mats[k % len(mats)], 1)
    # the working deck: chequer plate, gratings that drain, wet everywhere
    wd = d.area(0, 12, 7, 17.6)
    d.put(wd, "floor3")
    d.put(wd & (((d.u + d.v) % 10 == 0) & ((d.u // 5) % 2 == 0)), "hdeck")
    d.put(wd & (((d.u - d.v) % 10 == 0) & ((d.u // 5) % 2 == 1)), "hdeck")
    d.plates(wd, (1.9, 5.3), (13.4, 17.0), "dark", "hdeck2")
    d.grate(d.area(1.42, 13.0, 2.2, 16.9), step=5)
    d.grate(d.area(5.3, 13.6, 6.2, 16.7), step=5)
    haz = d.area(2.37, 13.72, 5.13, 16.68, 0.3) & ~d.area(2.53, 13.88, 4.97, 16.52, 0.2)
    d.put(haz, "hazard_k")
    d.put(haz & (np.mod(d.X * 3 + d.Y * 3, 1) < 0.5), "ochre")
    for x, y, a, b in ((1.7, 13.1, 0.5, 0.2), (3.3, 17.2, 0.75, 0.3), (4.8, 13.2, 0.4, 0.22), (1.2, 17.2, 0.4, 0.22)):
        q = ((d.X - x) / a) ** 2 + ((d.Y - y) / b) ** 2 + 0.3 * np.sin(d.X * 7 + d.Y * 5)
        d.put(wd & (d.h == 0) & (q < 1), "liq_puddle")
    d.wear(wd & (d.h == 0), "rusty", 22, 6, 0.3)
    # the hold runs on from it: heavy timbers, a steel sill, the bays marked
    # out in worn paint, a drag mark down the middle
    ho = d.area(0, 17.6, 7, 26)
    d.planks(ho, ("bark", "wood_warm2", "bark"), "bark2", 12, "x", 17)
    d.put(ho & ((np.abs(d.X - 1.95) < 0.07) | (np.abs(d.X - 5.05) < 0.07)), "steel2", 1)
    n2 = np.random.RandomState(8).rand(*d.c.shape)
    d.put(ho & (np.abs(d.X - 3.5 - 0.25 * np.sin(d.Y * 1.3)) < 0.32) & (n2 > 0.8), "wood_warm")
    d.wear(ho, "bark2", 24, 7, 0.7)
    d.put(d.area(0, 17.55, 7, 17.7), "steel2", 1)
    for x0, x1, y0 in ((0.04, 1.86, 18.02), (5.14, 6.96, 17.72)):
        q = d.area(x0, y0, x1, 24.98) & ~d.area(x0 + 0.06, y0 + 0.06, x1 - 0.06, 24.92)
        d.put(q & (n2 > 0.3), "ochre")
    d.put(d.area(2, 25.4, 5, 26) & (np.mod(d.X * 3 + d.Y * 3, 1) < 0.5), "ochre")
    return d


def halberd_deck():
    """Armour plate. Painted marks say where to stand and where not to; one
    red line runs from the bunks to the bridge."""
    d = Deck(11, 22, "floor3")
    d.plates(d.area(0, 0, 11, 5), (2.9, 8.1), (2.8,), "dark", "hdeck2")
    d.put(d.area(4.4, 2, 6.6, 5, 0.0), "floor2")
    for x in (1.95, 9.05):
        d.put(d.ring(x, 3.6, 0.78, 0.86), "war_red2")
    # the ready room
    re = d.area(0, 5, 11, 10)
    d.plates(re, (1.7, 4.45, 6.55, 9.4), (6.55, 8.7), "dark", "hdeck2")
    lane = d.area(4.62, 5, 6.38, 10)
    d.put(lane, "floor2")
    d.put(d.area(4.5, 5, 4.6, 10) | d.area(6.4, 5, 6.5, 10), "war_red")
    for y in (6.3, 7.4, 8.5):
        d.put(lane & (np.abs((d.Y - y) - np.abs(d.X - 5.5) * 0.75) < 0.1), "war_red2")
    foot = np.zeros_like(lane)
    for x in (0.7, 1.8):                                                      # stand here to suit up
        for s in (-0.13, 0.13):
            foot |= ((d.X - x - s) / 0.08) ** 2 + ((d.Y - 6.55) / 0.17) ** 2 < 1
        d.put(d.ring(x, 6.55, 0.36, 0.41), "ochre")
    d.put(foot, "ochre")
    gym = d.area(0.4, 7.35, 3.6, 9.4, 0.12)
    d.put(gym, "umbra_black", 1)
    d.put(gym & (((d.u // 16) + (d.v // 16)) % 2 == 0), "floor2")
    d.put(d.area(6.75, 6.75, 10.4, 9.35, 0.3) & ~d.area(6.83, 6.83, 10.32, 9.27, 0.25), "olive")
    # the magazine: rails in the deck carry shells from the carousel to the walls
    ma = d.area(0, 10, 11, 15)
    d.put(ma, "floor")
    d.plates(ma, (2.2, 8.8), (11.2, 14.0), "dark", "hdeck")
    for y in (12.3, 12.75):
        d.put(d.area(1.0, y - 0.05, 10.0, y + 0.05), "steel", 1)
        d.put(d.area(1.0, y + 0.05, 10.0, y + 0.11), "dark", -1)
    for k in range(1, 10):
        d.put(d.area(k + 0.45, 12.2, k + 0.55, 12.85), "steel2")
    d.put(d.ring(5.5, 12.55, 1.86, 2.2), "hazard_k")
    d.put(d.ring(5.5, 12.55, 1.86, 2.2) & (np.mod(np.degrees(np.arctan2(d.Y - 12.55, d.X - 5.5)), 20) < 10), "ochre")
    d.text("NO FIRE", 0.95, 14.2, 2, "war_red")
    d.text("MAG 1", 1.45, 13.2, 2, "ivory2")
    # the bunks: rubber mat, tape on the floor, somebody's dice
    cr = d.area(0, 15, 11, 18)
    d.put(cr, "olive2")
    d.put(cr & (d.v % 5 == 0), "floor")
    d.plates(cr, (4.5, 7.6), (16.7,), "dark")
    d.put(d.line(8.5, 15, 8.5, 16.9, 0.14) | d.line(8.5, 16.9, 5.5, 17.1, 0.14) | d.line(5.5, 17.1, 5.5, 18, 0.14), "war_red")
    d.bolts([(3.1, 17.2), (3.3, 17.32)], "ivory")
    # the hold: her number, and scorch marks from the ramp
    ho = d.area(0, 18, 11, 22)
    d.plates(ho, (3.3, 7.7), (19.1, 20.9), "dark", "hdeck2")
    d.put(d.area(3.3, 18, 7.7, 22), "floor2")
    d.text("HB-07", 3.75, 19.35, 4, "ivory2", d.area(3.3, 18, 7.7, 22))
    n = np.random.RandomState(3).rand(*d.c.shape)
    d.put(ho & (n > 0.86) & (d.c == M["ivory2"]), "floor2")
    d.put(ho & (n > 0.4 + (21.9 - d.Y) * 0.45) & (np.abs(d.X - 5.5) < 1.7), "soot")
    d.put(d.area(0, 18, 11, 18.06), "war_red2")
    d.wear(d.area(0, 0, 11, 22) & (d.h == 0), "hdeck2", 60, 12)
    d.wear(ma, "bare_metal", 14, 4, 0.4)
    return d


# ================================================================ partitions


def part(s):
    """A partition running fore and aft, a tile long: its padded cap, and the
    end you see from the south."""
    m = model(14, 34, WALL + 1)
    m.box(-4, -16, 0, 4, 16, WALL - 3, s["k"])
    m.box(-5, -16, WALL - 3, 5, 16, WALL, s["a"])
    X, Y = K.xy(m)
    paint(m, (np.abs(X) > 4) & (np.abs(X) < 5), s["t"])
    if s["shape"] == "angular":
        paint(m, np.abs(X) < 1.1, s["k2"])
    front(m, -4, 4, 2, WALL - 4, s["a2"])
    front(m, -4, 4, 6, 7, s["t"])
    return m


# ================================================================ the Nomad


def bar():
    """The breakfast bar: a curved counter with stools, fruit, two mugs."""
    m = model(76, 44, 26)
    X, Y = K.xy(m)
    d = np.hypot(X, (Y + 26) * 1.0)
    top = (np.abs(X) < 34) & (d > 36) & (d < 50) & (Y > -8)
    foot = (np.abs(X) < 31) & (d > 40) & (d < 47) & (Y > -6)
    m.g[foot, 0:15] = M["ivory2"]
    m.g[foot & (np.floor(X) % 7 == 0), 2:14] = M["fabric_oat2"]
    m.g[top, 15:17] = M["wood_warm"]
    m.g[top, 17] = M["wood_warm"]
    m.g[top & ((d < 37) | (d > 49)), 15:18] = M["wood_warm2"]
    m.g[top & (np.abs(np.mod(d, 4) - 1) < 0.5), 17] = M["wood_warm2"]
    for x, y in ((-24, -2), (-8, 3), (9, 3)):
        rod(m, x, y - 7, 4, 0, 1, "steel2")
        rod(m, x, y - 7, 1.4, 1, 10, "steel")
        rod(m, x, y - 7, 5, 10, 13, "fabric_sage")
        rod(m, x, y - 7, 3.6, 13, 14, "fabric_sage")
    rod(m, 20, 14, 5, 18, 19, "steel2")
    rod(m, 20, 14, 6, 19, 21, "ochre")
    for x, y, c in ((18, 13, "red"), (22, 15, "orange2"), (20, 11.5, "leaf3"), (21, 13, "red")):
        m.ellipsoid((x, y, 22), (2, 2, 2), c)
    for x, y, c in ((-10, 16, "ivory"), (-3, 18, "teal")):
        rod(m, x, y, 2, 18, 22, c)
        rod(m, x, y, 1.1, 21, 22, "bark2")
    m.box(-26, 6, 18, -17, 12, 19, "ivory")
    m.box(-25, 7, 19, -18, 11, 20, "ochre2")
    return m


def ring():
    """The sunken sofa: a ring of cushions open to the west, a low table with
    a fire bowl, blankets, a book face down."""
    m = model(124, 108, 24)
    X, Y = K.xy(m)
    d = np.hypot(X, Y * 1.08)
    a = np.degrees(np.arctan2(Y, X))
    gap = np.abs(np.abs(a) - 180) < 27
    seat = (d > 33) & (d < 51) & ~gap
    back = (d > 46) & (d < 55) & ~gap
    m.g[(d > 32) & (d < 55) & ~gap, 0:3] = M["wood_warm2"]
    m.g[seat, 3:8] = M["fabric_oat2"]
    m.g[seat & (d > 34) & (d < 50), 8] = M["fabric_oat"]
    m.g[back, 3:14] = M["fabric_oat2"]
    m.g[back & (d > 47) & (d < 54), 14] = M["fabric_oat"]
    seams = np.array([-138, -96, -50, -4, 46, 92, 137])
    da = np.min(np.abs(a[:, :, None] - seams[None, None, :]), axis=2) * np.maximum(d, 1) / 57.3
    m.g[seat & (da < 0.8), 7:9] = 0
    m.g[back & (da < 0.8), 13:15] = 0
    m.g[seat & (da < 0.8), 6] = M["bark"]
    for deg, c, c2 in ((112, "fabric_rust", "rusty"), (70, "teal2", "teal"), (-30, "ochre", "ochre2"), (-116, "fabric_sage", "ivory2")):
        t = math.radians(deg)
        cx, cy = 43 * math.cos(t), 43 * math.sin(t) / 1.08
        q = (np.abs((X - cx) * math.cos(t) + (Y - cy) * math.sin(t)) < 4) & (np.abs((Y - cy) * math.cos(t) - (X - cx) * math.sin(t)) < 6.5)
        m.g[q, 9:12] = M[c]
        m.g[q & (np.abs(X - cx) < 1), 11] = M[c2]
    thr = (a > 8) & (a < 34) & (d > 32) & (d < 56)                      # a blanket over the back
    hts = m.heights()
    for i, j in zip(*np.nonzero(thr & (hts > 3))):
        m.g[i, j, hts[i, j]] = M["fabric_rust" if int(a[i, j]) % 8 < 5 else "ivory"]
    # the table and its fire
    m.g[(d < 19), 0:2] = M["bark2"]
    m.g[(d < 14), 2:6] = M["ivory2"]
    m.g[(d < 20), 6:8] = M["wood_warm"]
    m.g[(d < 20) & (d > 18.6), 6:8] = M["bark"]
    m.g[(d < 9), 8] = M["steel2"]
    m.g[(d < 7.6), 8] = M["bark2"]
    rnd = random.Random(2)
    for _ in range(18):
        x, y = rnd.uniform(-5, 5), rnd.uniform(-5, 5)
        rod(m, x, y, 1.4, 8, 9 + rnd.randint(0, 2), rnd.choice(("ember", "fire_orange", "furnace")))
    for x, y, h in ((-1, 0, 15), (2, 1, 13), (0, -2, 12)):
        rod(m, x, y, 1.1, 9, h, "fire_yellow" if h > 13 else "fire_orange")
    m.box(9, 8, 8, 15, 12, 9, "blue2")
    rod(m, -13, 7, 2, 8, 12, "ivory")
    rod(m, -13, 7, 1.1, 11, 12, "bark2")
    return m


def window():
    """The window seat, along the east side: a deep sill of cushions under a
    long pane, a lamp, a cat asleep in the sun."""
    m = model(38, 104, 34)
    X, Y = K.xy(m)
    m.box(-16, -50, 0, 16, 50, 9, "wood_warm2")
    for y in (-49, -16, 17):
        m.box(-17, y + 1, 1, -15, y + 31, 8, "wood_warm")
        m.box(-18, y + 14, 4, -16, y + 18, 5, "brass")
    m.box(-17, -51, 9, 16, 51, 10, "wood_warm")
    for y0, y1, c in ((-48, -17, "fabric_sage"), (-16, 16, "fabric_sage"), (17, 48, "fabric_sage")):
        cushion(m, -14, y0, 8, y1, 10, 14, c, r=4)
    cushion(m, -6, 36, 6, 47, 14, 20, "ivory", r=3)
    cushion(m, -2, 28, 7, 38, 14, 19, "fabric_rust", r=3)
    cushion(m, -5, -47, 7, -37, 14, 19, "ochre", r=3)
    m.box(9, -50, 9, 13, 50, 30, "helix_white2")                       # the pane's frame
    m.box(8, -47, 13, 10, 47, 27, "glass")
    m.box(8, -50, 30, 15, 50, 32, "helix_white2")
    for y in (-48, -16, 16, 47):
        m.box(7, y - 1, 10, 13, y + 1, 31, "ivory2")
    rnd = random.Random(4)
    for _ in range(26):
        y, z = rnd.uniform(-46, 46), rnd.uniform(14, 26)
        m.box(8, y, z, 8.9, y + 0.9, z + 0.9, "window")
    # the cat
    m.ellipsoid((-3, -8, 15), (5, 7, 3.6), "ochre")
    m.ellipsoid((-6, -13, 15.5), (3, 3, 2.8), "ochre")
    for x in (-7.5, -4.5):
        m.box(x - 0.5, -13, 18, x + 0.5, -12, 19.4, "ochre2")
    m.box(-7, -4, 14, -5, 1, 16, "ochre2")
    m.box(-6, -8, 17.4, 0, -7, 19, "ochre2")
    m.box(-6, -4, 17, 0, -3, 18.4, "ochre2")
    m.box(-12, 6, 14, -4, 14, 15, "ivory")                              # an open book
    m.box(-8.4, 6, 14, -7.6, 14, 15, "red2")
    return m


def chart():
    """The chart desk: a big paper map pinned on the wall, routes in string,
    drawers, a lamp, a jar of pencils."""
    m = model(68, 28, 44)
    X, Y = K.xy(m)
    body(m, HLX, -32, -5, 0, 32, 10, 14, "wood_warm2", r=2)
    for x0 in (-30, 12):
        for z in (2, 8):
            front(m, x0, x0 + 18, z, z + 5, "wood_warm", proud=1)
            front(m, x0 + 7, x0 + 11, z + 2, z + 3, "brass", proud=1)
    front(m, -10, 10, 0, 13, "dark", sink=8)
    body(m, HLX, -33, -9, 14, 33, 10, 17, "wood_warm", r=3)
    m.box(-31, 8, 17, 31, 11, 43, "wood_warm2")
    m.box(-29, 7, 19, 29, 8, 42, "ivory")
    rnd = random.Random(12)
    for _ in range(9):                                                  # seas of ink
        x, z = rnd.uniform(-25, 25), rnd.uniform(22, 39)
        gx, gy, gz = m._grid()
        m.fill((np.hypot((gx - x) / 1.6, gz - z) < rnd.uniform(1.5, 3.4)) & (gy > 7) & (gy < 8), rnd.choice(("teal2", "fabric_oat2", "blue2", "fabric_sage")))
    pins = [(-24, 37), (-13, 29), (-3, 34), (7, 25), (18, 33), (25, 24)]
    for (a, b), (c, e) in zip(pins, pins[1:]):
        line3(m, (a, 6.6, b), (c, 6.6, e), "red")
    for a, b in pins:
        m.box(a - 0.6, 5, b - 0.6, a + 0.9, 7, b + 0.9, "gold")
    m.box(-14, -7, 17, 10, 5, 18, "ivory2")                             # another, half rolled
    m.box(-12, -5, 18, 0, -4, 19, "blue2")
    m.box(9, -7, 17, 12, 5, 20, "ivory")
    rod(m, 22, 0, 2.4, 17, 22, "teal2")
    for i, c in enumerate(("ochre", "red", "wood_warm")):
        m.box(21 + i, -0.5 + i * 0.6, 22, 21.9 + i, 0.4 + i * 0.6, 26, c)
    rod(m, -25, 1, 3, 17, 18, "brass")
    line3(m, (-25, 1, 18), (-25, 1, 27), "brass")
    m.ellipsoid((-24, 0, 28), (4, 4, 2.4), "ivory2")
    m.box(-26, -2, 26, -22, 2, 26.9, "window")
    return m


def bed():
    """The captain's bed: a double under a patchwork quilt, one side slept in."""
    m = model(58, 70, 32)
    X, Y = K.xy(m)
    body(m, HLX, -27, -33, 0, 27, 33, 8, "wood_warm2", r=5)
    m.box(-28, 27, 0, 28, 33, 24, "wood_warm")
    m.box(-26, 26, 12, 26, 28, 22, "fabric_oat2")
    paint(m, (Y > 27), "wood_warm2")
    cushion(m, -25, -31, 25, 27, 7, 12, "ivory", r=4)
    cushion(m, -22, 15, -3, 26, 12, 17, "white", r=3)
    cushion(m, 3, 14, 21, 25, 12, 16, "ivory2", r=3)
    q = rr_mask(m, -26, -32, 26, 12, 4) & ~((X > 1) & (Y > 1 - (X - 1) * 0.35))
    rnd = np.random.RandomState(6).randint(0, 6, (12, 12))
    cols = np.array([M[c] for c in ("fabric_rust", "ochre", "teal2", "ivory", "fabric_sage", "red2")])
    pt = cols[rnd[((X + 40) // 9).astype(int), ((Y + 40) // 9).astype(int)]]
    for z in (12, 13):
        m.g[q, z] = M["fabric_oat2"]
    m.g[q, 14] = pt[q]
    m.g[q & ((np.floor(X + 40) % 9 == 0) | (np.floor(Y + 40) % 9 == 0)), 14] = M["fabric_oat2"]
    fold = q & (Y > np.where(X > 1, -4 - (X - 1) * 0.35, 7))
    m.g[fold, 15] = M["ivory"]
    m.box(-24, 29, 24, -18, 32, 28, "teal2")
    m.box(18, 29, 24, 22, 32, 29, "lamp_amber")
    m.box(-10, 29, 24, 4, 32, 26, "red2")
    m.box(-9, 29, 26, 3, 32, 27, "blue2")
    return m


def basin():
    """Wash stand: a round bowl, a mirror with bulbs, towels on a rail."""
    m = model(36, 24, 44)
    X, Y = K.xy(m)
    body(m, HLX, -15, -5, 0, 15, 9, 15, "helix_white2", r=4)
    door(m, HLX, -13, 0, 2, 14, "ivory2")
    for i, c in enumerate(("fabric_rust", "ivory", "teal")):
        front(m, 3, 13, 3 + i * 3, 6 + i * 3, c, proud=1)
    body(m, HLX, -16, -8, 15, 16, 10, 18, "ivory", r=5)
    q = np.hypot(X + 3, Y)
    cut_top(m, q < 6, 2, "cyan_dim")
    paint(m, (q < 7) & (q >= 6), "steel")
    line3(m, (-3, 7, 18), (-3, 7, 24), "brass", r=0.7)
    line3(m, (-3, 7, 24), (-3, 2, 24), "brass", r=0.7)
    m.box(-15, 8, 18, 15, 10, 43, "helix_white2")
    front(m, -12, 12, 25, 41, "steel")
    front(m, -11, 11, 26, 40, "glass", proud=0)
    for k in range(5):
        front(m, -9 + k * 4, -8 + k * 4, 34 - k, 38 - k, "cyan_dim")
    for x in (-14, 13):
        for z in (27, 32, 37):
            front(m, x, x + 1, z, z + 2, "window", proud=1)
    rod(m, 10, -2, 2, 18, 23, "teal")
    m.box(9.6, -2, 23, 10.4, -1, 27, "red")
    return m


def shower():
    """Shower: a curved glass stall, a duck mat of slats, steam on the pane."""
    m = model(46, 46, 46)
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    m.g[d < 21, 0:2] = M["ivory2"]
    m.g[(d < 18) & (np.floor(Y) % 4 < 3), 2] = M["wood_warm"]
    wall_ = (d < 21) & (d > 18.6)
    back = wall_ & (Y > 6)
    m.g[back, 2:42] = M["helix_white2"]
    m.g[back & (np.floor(X) % 5 == 0), 2:42] = M["teal"]
    side_ = wall_ & (Y <= 6) & (np.abs(X) > 11)
    m.g[side_, 2:13] = M["teal2"]
    m.g[side_, 13] = M["steel"]
    for z in range(42, 44):
        m.g[(d < 21) & (d > 18) & (Y > -8), z] = M["steel"]
    line3(m, (0, 17, 40), (0, 4, 40), "brass", r=0.8)
    rod(m, 0, 4, 4, 38, 40, "brass")
    rod(m, -8, 14, 2, 14, 19, "fabric_rust")
    rod(m, -3, 15, 1.6, 14, 18, "ochre")
    return m


def crops(v=0):
    """A grow bed on legs under its lamp: lettuce and tomatoes, or beans up a
    trellis and strawberries."""
    m = model(84, 30, 50)
    X, Y = K.xy(m)
    for x in (-38, 36):
        for y in (-8, 7):
            m.box(x, y, 0, x + 2, y + 2, 11, "steel2")
    m.box(-36, -6, 3, 36, 6, 5, "wood_warm2")
    for i, c in enumerate(("ochre", "teal2", "rusty", "steel", "ivory2")):
        rod(m, -29 + i * 14, 0, 3.6 - i % 2, 5, 9 + i % 3, c)
    body(m, HLX, -40, -10, 9, 40, 11, 17, "wood_warm", r=2)
    cut_top(m, rr_mask(m, -38, -8, 38, 9, 1), 2, "ter_soil")
    rnd = random.Random(v + 3)
    if v == 0:
        for i in range(8):
            for j in range(2):
                x, y = -33 + i * 6.4, -4 + j * 9
                c = ("leaf3", "leaf2", "fabric_sage")[(i * 3 + j) % 3]
                m.ellipsoid((x, y, 16.6), (3 + (i + j) % 2 * 0.6, 3, 2.4), c)
                m.ellipsoid((x, y, 18), (1.4, 1.4, 1.6), "leaf3")
        for i in range(3):
            x = 21 + i * 7
            m.box(x, 3, 15, x + 0.9, 4, 31, "bark")
            leaves(m, [((x, 3, 24), (3.6, 3.6, 7))], i + 5, holes=0.35)
            for k in range(6):
                rod(m, x + rnd.uniform(-4, 4), rnd.uniform(-1.5, 1), 1.2, 18 + k * 2, 20 + k * 2, "red")
    else:
        for x in range(-34, 8, 8):
            line3(m, (x, 6, 15), (x + 5, 7, 38), "wood_warm")
            line3(m, (x + 6, 6, 15), (x + 1, 7, 38), "wood_warm")
        leaves(m, [((-28, 5, 25), (7, 3.4, 9)), ((-14, 5, 29), (8, 3.2, 8)), ((0, 5, 23), (7, 3.4, 8))], 9, holes=0.4)
        for k in range(9):
            m.box(-32 + k * 4, 1.2, 19 + (k * 5) % 11, -31 + k * 4, 2.4, 23 + (k * 5) % 11, "leaf3")
        for i in range(5):
            x = 14 + i * 5.2
            m.ellipsoid((x, -2 + i % 2 * 5, 16.6), (3, 3, 2), "leaf2")
            rod(m, x + 1, -4.6 + i % 2 * 5, 1.2, 15, 18, "red")
    m.box(-40, 9, 17, -38, 11, 46, "steel2")
    m.box(38, 9, 17, 40, 11, 46, "steel2")
    m.box(-40, 6, 45, 40, 11, 48, "helix_white2")
    front(m, -37, 37, 45, 46, "window")
    return m


def tree():
    """The old lemon tree the ship was named round: a stone bed, a crooked
    trunk, lemons, a little pool at its foot with a plank to sit on."""
    m = model(104, 74, 66)
    X, Y = K.xy(m)
    r = np.sqrt((X / 50.0) ** 2 + (Y / 34.0) ** 2) + 0.05 * np.sin(np.arctan2(Y, X) * 3 + 1)
    edge = (r < 1) & (r > 0.87)
    n = noise(m, 4)
    a = np.degrees(np.arctan2(Y * 1.4, X))
    for z in range(7):
        m.g[edge, z] = M["ter_conc2"]
    m.g[edge & (np.mod(a + 7 * np.sin(a), 23) < 2), 4:7] = M["ter_gravel"]
    m.g[edge & (n > 0.7), 6] = M["ter_moss"]
    m.g[r <= 0.87, 0:5] = M["ter_soil"]
    m.g[(r <= 0.87) & (n > 0.35), 5] = M["ter_moss"]
    m.g[(r <= 0.87) & (n > 0.88), 5:7] = M["ter_grass2"]
    pool = ((X - 24) / 17.0) ** 2 + ((Y + 7) / 13.0) ** 2 + 0.12 * np.sin(X * 0.4)
    m.g[pool < 1.3, 4:7] = 0
    m.g[(pool < 1.3), 4] = M["ter_gravel"]
    m.g[(pool >= 1.0) & (pool < 1.3), 5] = M["ter_conc2"]
    m.g[pool < 1, 4] = M["liq_water"]
    m.g[pool < 1, 0:4] = M["blue2"]
    for x, y in ((18, -10), (29, -3)):                                   # lily pads
        rod(m, x, y, 3, 5, 6, "leaf3")
    rod(m, 29, -3, 1.2, 6, 7, "ivory")
    m.box(8, -34, 6, 42, -26, 8, "wood_warm")
    m.box(8, -30.5, 7.2, 42, -29.7, 8, "wood_warm2")
    pts = [(-16, 2, 4), (-18, 3, 12), (-14, 4, 20), (-16, 5, 28), (-12, 4, 36)]
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        line3(m, p, q, "bark", r=3.4 - i * 0.55)
    for q in ((-32, 8, 40), (2, -2, 40), (-14, 14, 46), (-22, -8, 38)):
        line3(m, (-15, 4, 28), q, "bark", r=1.1)
    leaves(m, [((-30, 9, 44), (13, 11, 7)), ((2, -1, 43), (13, 11, 7)), ((-14, 14, 51), (15, 11, 7)), ((-21, -9, 41), (10, 8, 5)), ((-10, 4, 56), (11, 9, 5))], 17, holes=0.34)
    rnd = random.Random(9)
    hts = m.heights()
    for _ in range(300):
        i, j = rnd.randrange(m.sx), rnd.randrange(m.sy)
        if hts[i, j] > 38 and rnd.random() < 0.3:
            m.g[max(0, i - 1):i + 1, max(0, j - 2):j + 1, hts[i, j] - 1:hts[i, j] + 1] = M["gold"]
    for x, y in ((-34, -14), (-6, -18), (-40, 6)):                       # ferns
        leaves(m, [((x, y, 9), (5, 4, 4))], int(x + 60), holes=0.4)
    for x, y in ((-26, -17), (-2, -9), (-30, 18)):
        rod(m, x, y, 1.6, 6, 7, "gold")
    return m


def drone():
    """The survey drone in its cradle: folded rotors, one lens, a sticker for
    every world it has mapped."""
    m = model(90, 62, 30)
    X, Y = K.xy(m)
    for x in (-24, 20):
        m.box(x, -14, 0, x + 4, 14, 5, "steel2")
        m.box(x, -15, 4, x + 4, -11, 9, "helix_cyan")
        m.box(x, 11, 4, x + 4, 15, 9, "helix_cyan")
    m.ellipsoid((0, 0, 13), (30, 14, 8), "helix_white2")
    gx, gy, gz = m._grid()
    hull = m.g == M["helix_white2"]
    m.g[hull & (np.abs(gx - 8) < 1)] = M["steel2"]
    m.g[hull & (np.abs(gy) < 2.5) & (gx < 4)] = M["helix_cyan"]
    m.ellipsoid((27, 0, 12), (7, 7, 6), "gunmetal")
    m.ellipsoid((32, -2, 12), (4, 4, 4), "glass")
    for sx, sy in ((-16, 1), (-16, -1), (14, 1), (14, -1)):
        line3(m, (sx, sy * 8, 15), (sx - 3, sy * 24, 17), "steel", r=1.4)
        rod(m, sx - 3, sy * 24, 5, 15, 19, "gunmetal2")
        line3(m, (sx - 17, sy * 24 - 2, 20), (sx + 11, sy * 24 + 2, 20), "ivory2", r=1.0)
        rod(m, sx - 3, sy * 24, 1.6, 19, 22, "steel")
    for i, c in enumerate(("red", "gold", "teal", "blue2", "orange2", "ivory")):
        x = -20 + i * 6
        h = m.heights()
        paint(m, (np.hypot(X - x, Y + 7 - (i % 2) * 2) < 1.7) & (h > 12), c)
    m.box(-34, -3, 14, -28, 3, 16, "lamp_green")
    return m


def kit():
    """Expedition kit on its rack: skis, rope, a tent roll, boots, a kite."""
    m = model(70, 24, 50)
    m.box(-32, 7, 0, 32, 10, 46, "ivory2")
    front(m, -30, 30, 3, 44, "wood_warm2", sink=1)
    for z in (14, 30):
        m.box(-32, 1, z, 32, 8, z + 1, "wood_warm")
    for i, c in enumerate(("fabric_rust", "teal2", "olive")):              # rolls
        m.cylinder((-29 + i * 1, 3, 18 + i * 4.4), 2.6, 24, "x", c)
        m.box(-22 + i, 0, 15.5 + i * 4.4, -20 + i, 6, 21 + i * 4.4, "bark2")
    gx, gy, gz = m._grid()
    for x, z, c in ((4, 22, "ochre"), (15, 23, "red2")):                    # coils of rope
        q = np.hypot(gx - x, gz - z)
        m.fill((q < 6) & (q > 2.6) & (gy > 3) & (gy < 7), c)
    for i, x in enumerate((24, 28)):                                        # skis
        m.box(x, 4, 2, x + 2.4, 6, 48, ("red", "red")[i])
        m.box(x, 3, 20, x + 2.4, 5, 24, "dark")
    for i, x in enumerate((-28, -20, -8, 0)):
        m.box(x, -1, 1, x + 5, 6, 3, "dark")
        m.box(x, 2, 3, x + 5, 6, 9 + i % 2 * 2, ("wood_warm", "wood_warm", "gunmetal", "gunmetal")[i])
    m.box(9, 1, 1, 21, 7, 11, "teal2")
    front(m, 13, 17, 5, 8, "ivory", proud=1)
    for x, c in ((-26, "gold"), (-14, "blue2"), (-3, "ivory")):
        m.ellipsoid((x, 4, 34), (4, 3.4, 4), c)                              # helmets
        m.box(x - 3, 0, 32, x + 3, 1.4, 35, "glass")
    return m


# ================================================================ the Trawler


def maker():
    """The workshop's island: a survey probe half built, a little robot arm
    that holds what you ask it to, trays of parts, and the plan underneath."""
    m = model(84, 58, 46)
    for x in (-32, 27):
        m.box(x, -11, 0, x + 5, 12, 13, "wood_warm2")
    m.box(-34, -13, 13, 34, 14, 16, "wood_warm")
    m.box(-34, -13, 15, 34, -11, 16, "steel2")
    m.box(-22, -9, 16, 8, 9, 17, "blue2")                                      # the plan
    X, Y = K.xy(m)
    m.g[(np.abs(X + 7) < 14) & (np.abs(Y) < 8) & ((np.abs(np.hypot(X + 7, Y) - 6) < 0.6) | (np.abs(Y) < 0.6)), 16] = M["ivory"]
    gx, gy, gz = m._grid()
    r = np.sqrt((gx + 6) ** 2 + (gy - 1) ** 2 + (gz - 25) ** 2)                 # the probe, one side still open
    m.fill((r < 8.6) & ~((gx > -5) & (gy < 1)), "helix_white")
    m.fill((r < 7), "gunmetal2")
    m.fill((r < 7) & (np.mod(gx + gz, 4) < 1.4), "copper")
    m.fill((r < 3.4), "cyan_dim")
    m.fill((r < 9.2) & (np.abs(gz - 25) < 0.8) & (gx < -5), "helix_cyan")
    rod(m, -6, 1, 4, 16, 18, "steel2")
    line3(m, (-12, 3, 31), (-19, 5, 39), "steel", r=0.8)
    rod(m, 14, 6, 4.4, 16, 20, "gunmetal2")                                    # the arm
    line3(m, (14, 6, 20), (17, 6, 34), "orange2", r=1.9)
    line3(m, (17, 6, 34), (5, 2, 36), "helix_white2", r=1.6)
    line3(m, (5, 2, 36), (2, 0, 30), "steel2", r=1)
    m.ellipsoid((17, 6, 34), (2.6, 2.6, 2.6), "gunmetal2")
    m.ellipsoid((2, 0, 29), (1.2, 1.2, 1.2), "lamp_amber")
    for k, c in enumerate(("gold", "red2", "steel", "copper")):                # trays
        x, y = 23 + (k % 2) * 6, -7 + (k // 2) * 7
        m.box(x - 3, y - 3, 16, x + 3, y + 3, 18, "hdeck3")
        m.box(x - 2, y - 2, 17, x + 2, y + 2, 19, c)
    rod(m, -29, -6, 2.2, 16, 20, "teal2")
    rod(m, -27, 8, 1.6, 16, 18, "ivory2")
    rod(m, -13, -22, 2, 0, 9, "steel2")
    rod(m, -13, -22, 6, 9, 11, "orange2")
    return m


def range_():
    """The iron range: a fire behind its door, a kettle on, a stockpot, socks
    drying on the rail, a flue up the wall."""
    m = model(68, 28, 56)
    X, Y = K.xy(m)
    body(m, TID, -31, -7, 0, 6, 11, 17, "gunmetal", r=3)
    body(m, TID, -32, -8, 17, 7, 11, 20, "gunmetal2", r=3)
    front(m, -28, -12, 4, 14, "dark", proud=1)
    front(m, -26, -14, 6, 12, "ember")
    for x in range(-26, -14, 3):
        front(m, x, x + 1, 6, 12, "fire_orange")
    front(m, -9, 4, 4, 14, "gunmetal2", proud=1)
    front(m, -4, 0, 10, 11, "brass", proud=1)
    line3(m, (-30, -10, 15), (5, -10, 15), "brass", r=0.7)
    for x, c in ((-10, "red2"), (-5, "red2"), (0, "ochre")):
        m.box(x, -11, 8, x + 3, -9, 15, c)
        m.box(x, -13, 7, x + 3, -9, 9, c)
    rod(m, -23, 4, 5, 20, 27, "copper")
    rod(m, -23, 4, 4, 27, 28, "copper")
    rod(m, -23, 4, 1, 28, 30, "bark2")
    line3(m, (-18, 4, 23), (-14, 3, 27), "copper", r=0.9)
    rod(m, -5, 2, 7, 20, 29, "steel")
    rod(m, -5, 2, 5.6, 28, 29, "ochre2")
    line3(m, (-3, 2, 29), (3, 4, 36), "wood_warm", r=0.7)
    rod(m, -13, 9, 3.4, 20, 55, "gunmetal")
    for z in (30, 42):
        rod(m, -13, 9, 4, z, z + 2, "copper")
    # the bench beside it: enamel sink, plates in a rack
    body(m, TID, 8, -6, 0, 32, 11, 17, "teal2", r=2)
    door(m, TID, 10, 20, 2, 15)
    door(m, TID, 21, 31, 2, 15)
    m.box(7, -8, 17, 32, 11, 19, "wood_warm")
    cut_top(m, rr_mask(m, 10, -4, 21, 5, 2), 2, "ivory")
    m.box(8, 9, 19, 32, 11, 44, "wood_warm2")
    for z in (27, 36):
        m.box(8, 4, z, 32, 10, z + 1, "wood_warm")
    gx, gy, gz = m._grid()
    for i in range(6):
        m.fill((np.hypot(gx - 12 - i * 3.2, gz - 31) < 2.8) & (gy > 5 + i % 2) & (gy < 6.4 + i % 2), ("ivory", "teal", "ivory2")[i % 3])
    for i, c in enumerate(("ochre", "red2", "glass", "ivory", "rusty")):
        rod(m, 11 + i * 4.4, 7, 1.8, 37, 41 + i % 3, c)
    return m


def booth():
    """The mess: a horseshoe bench in cracked ochre leather round a table
    bolted to the deck; stew, cards, the ship's log."""
    m = model(88, 68, 32)
    X, Y = K.xy(m)
    out = rr_mask(m, -42, -32, 40, 32, 10)
    inn = rr_mask(m, -26, -40, 40, 15, 8)
    seat = out & ~inn
    m.g[seat, 0:7] = M["wood_warm2"]
    m.g[seat, 7:11] = M["ochre"]
    back = out & ~rr_mask(m, -36, -40, 44, 26, 9)
    m.g[back, 7:20] = M["teal2"]
    m.g[K.erode(back, 1), 20] = M["copper"]
    m.g[seat & ~back & ((np.floor(X) % 17 == 0) & (Y > 14) | (np.floor(Y) % 17 == 0) & (X < -25)), 10] = M["bark2"]
    n = noise(m, 2)
    m.g[seat & ~back & (n > 0.985), 10] = M["bark2"]
    rod(m, 4, -7, 5, 0, 14, "gunmetal")
    t = rr_mask(m, -21, -26, 32, 10, 6)
    m.g[t, 14:17] = M["wood_warm"]
    m.g[shell(t), 14:17] = M["copper"]
    for y in (-19, -11, -3, 4):
        m.g[K.erode(t, 1) & (np.floor(Y) == y), 16] = M["wood_warm2"]
    for x, y in ((-12, -4), (12, 2), (22, -15)):
        rod(m, x, y, 4, 17, 19, "ivory")
        rod(m, x, y, 3, 18, 19.5, "rusty")
        m.box(x - 0.8, y, 19, x + 0.8, y + 1.5, 20, "leaf3")
    rod(m, 0, -8, 5, 17, 24, "gunmetal2")
    rod(m, 0, -8, 4, 23, 24, "rusty")
    for x, y, c in ((-6, -18, "ivory"), (-2, -19, "ivory"), (2, -17, "red"), (-14, -17, "ivory")):
        m.box(x, y, 17, x + 2.6, y + 3.4, 18, c)
    m.box(-16, -26, 17, -6, -20, 19, "blue2")
    for x, y, c in ((8, -10, "teal"), (28, -4, "ochre")):
        rod(m, x, y, 1.9, 17, 21, c)
        rod(m, x, y, 1, 20, 21, "bark2")
    cushion(m, -36, -20, -27, -10, 11, 16, "red2", r=3)
    m.box(26, 17, 11, 37, 25, 13, "fabric_oat2")                          # a jersey left behind
    return m


def coats():
    """Oilskins on their pegs against a bulkhead, boots under them."""
    m = model(26, 84, 40)
    m.box(6, -40, 0, 10, 40, 34, "wood_warm2")
    m.box(2, -40, 0, 10, 40, 3, "wood_warm")
    m.box(1, -40, 33, 10, 40, 36, "wood_warm")
    for i, (y, c, c2) in enumerate(((-32, "ochre", "ochre2"), (-18, "gold2", "ochre2"), (-3, "teal2", "gunmetal"), (13, "ochre", "ochre2"), (29, "red2", "bark2"))):
        m.ellipsoid((3, y, 29), (4, 6, 4.4), c)
        m.box(-1, y - 6, 12 + i % 3 * 2, 6, y + 6, 28, c)
        m.box(-2, y - 0.5, 13 + i % 3 * 2, -0.6, y + 0.5, 27, c2)
        m.box(0, y - 8, 15, 4, y - 6, 26, c2)
        m.box(0, y + 6, 15, 4, y + 8, 26, c2)
    for i, y in enumerate((-36, -29, -20, -14, -1, 6, 20, 27)):
        m.box(-5, y, 1, 4, y + 4, 4, "dark")
        m.box(0, y, 3, 4, y + 4, 10, ("dark", "olive2", "rusty")[i // 2 % 3])
    for y in (-10, 21):                                                    # sou'westers
        rod(m, 5, y, 6, 36, 37, "ochre")
        m.ellipsoid((5, y, 37), (3.6, 3.6, 4), "ochre")
    return m


def berth():
    """A berth built into the ship's side, one over another, its curtain half
    drawn (the Trawler's)."""
    m = model(34, 78, 42)
    X, Y = K.xy(m)
    m.box(-16, -37, 0, 14, 37, 8, "wood_warm2")
    for y in (-35, -11, 13):
        m.box(12, y, 1, 15, y + 22, 7, "teal2")
        m.box(15, y + 9, 3, 16, y + 13, 4.4, "brass")
    m.box(-16, -37, 8, 15, 37, 11, "wood_warm")
    cushion(m, -14, -34, 12, 34, 10, 14, "ivory2", r=3)
    q = rr_mask(m, -14, -35, 13, 14, 3)
    m.g[q, 13:16] = M["atlas_green2"]
    m.g[q & (np.floor(Y) % 11 < 2), 15] = M["ochre"]
    cushion(m, -11, 19, 9, 32, 13, 18, "ivory", r=3)
    # the berth over it: a shelf along the side, its blanket hanging
    for y in (-37, 34):
        m.box(-16, y, 8, -2, y + 3, 40, "wood_warm")
    m.box(-16, -37, 29, -2, 37, 32, "wood_warm")
    m.box(-15, -33, 32, -4, 32, 35, "ivory2")
    m.box(-15, -34, 35, -3, 12, 37, "red2")
    m.box(-3, -30, 24, -1, 4, 37, "red2")
    m.box(-14, 17, 34, -5, 30, 38, "ivory")
    # curtain
    for k in range(18):
        m.box(10 + (k % 3), -36 + k, 14, 12 + (k % 3), -35 + k, 29, "fabric_rust" if k % 6 < 4 else "ivory2")
    line3(m, (11, -36, 30), (11, 36, 30), "brass")
    m.box(8, 34, 30, 12, 37, 34, "lamp_amber")
    return m


def winch():
    """The winch in its well: a drum of cable as wide as a man is tall, its
    gear wheel, a motor under a tarpaulin, the brake lever."""
    m = model(92, 92, 44)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    m.box(-42, -42, 0, 42, 42, 2, "gunmetal2")
    m.g[(np.abs(X) < 42) & (np.abs(Y) < 42) & ((np.floor(X) % 6 == 0) | (np.floor(Y) % 12 == 0)), 1] = M["steel2"]
    # the drum lies across the ship
    m.cylinder((-28, 4, 20), 9, 54, "x", "steel2")
    rnd = random.Random(3)
    for i in range(24):
        x = -24 + i * 1.95
        r = 14.5 + (0.8 if i % 2 else 0) + (1.6 if 6 < i < 15 else 0)
        m.fill((np.abs(gx - x) < 1.0) & (np.hypot(gy - 4, gz - 20) < r), ("steel2", "gunmetal", "rusty", "steel2")[i % 4 if rnd.random() < 0.8 else 2])
    for x in (-29, 25):
        q = np.hypot(gy - 4, gz - 20)
        m.fill((np.abs(gx - x) < 2) & (q < 19), "teal2")
        m.fill((np.abs(gx - x) < 2) & (q < 19) & (q > 16.6), "copper")
        m.fill((np.abs(gx - x) < 2) & (q < 14) & (q > 9) & (np.mod(np.degrees(np.arctan2(gz - 20, gy - 4)), 60) < 26), "empty")
    for x in (-36, 30):
        m.box(x, -8, 2, x + 5, 16, 12, "gunmetal")
        m.box(x, -3, 12, x + 5, 11, 24, "gunmetal")
        m.fill((np.hypot(gy - 4, gz - 21) < 5) & (np.abs(gx - x - 2.5) < 3.2), "brass")
    # gear wheel and motor
    q = np.hypot(gy + 12, gz - 14)
    ga = np.degrees(np.arctan2(gz - 14, gy + 12))
    m.fill((np.abs(gx - 37.5) < 2) & (q < 12 + (np.mod(ga, 24) < 12) * 2.0), "rusty")
    m.fill((np.abs(gx - 37.5) < 2.6) & (q < 4), "brass")
    body(m, TID, 8, -34, 2, 35, -17, 16, "ochre", r=5)
    for y in (-31, -27, -23):
        paint(m, (np.abs(Y - y) < 0.8) & (X > 10) & (X < 33) & (m.heights() > 14), "bark2")
    front(m, 12, 20, 6, 12, "dark", proud=1)
    front(m, 22, 25, 8, 11, "lamp_red", proud=1)
    line3(m, (-36, -18, 2), (-39, -26, 30), "steel", r=1.2)
    m.ellipsoid((-39, -26, 31), (2.6, 2.6, 2.6), "red")
    # cable off the drum to its hook, a coil on the deck
    line3(m, (-6, -10, 18), (-14, -34, 6), "steel2", r=1.2)
    for r in (9, 6.6):
        q2 = np.hypot(X + 17, Y + 31)
        m.g[(q2 < r) & (q2 > r - 1.8), 2:5] = M["ochre2"]
    m.box(-19, -33, 2, -15, -29, 8, "rusty")
    return m


def sorter():
    """The sorting table along the west side: scrap in three heaps, a lamp on
    an arm, gloves, a magnet on a string."""
    m = model(42, 102, 46)
    X, Y = K.xy(m)
    for y in (-46, -2, 42):
        m.box(-17, y, 0, -13, y + 4, 14, "gunmetal")
        m.box(13, y, 0, 17, y + 4, 14, "gunmetal")
    m.box(-18, -48, 4, 16, 48, 6, "steel2")
    for y, c in ((-36, "rusty"), (-12, "teal2"), (14, "olive2"), (34, "rusty")):
        m.box(-14, y - 8, 6, 12, y + 8, 13, c)
    m.box(-18, -49, 14, 18, 49, 17, "steel2")
    m.box(-16, -47, 16, 16, 47, 17, "steel")
    for x in (-18, 16):
        m.box(x, -49, 14, x + 2, 49, 20, "teal2")
    for y in (-17, 16):
        m.box(-16, y, 17, 16, y + 2, 20, "copper")
    rnd = random.Random(7)
    for (y0, y1), cols in (((-45, -19), ("copper", "copper", "rusty", "brass")), ((-13, 14), ("steel", "steel2", "bare_metal", "teal2")), ((20, 45), ("rust", "rust2", "gunmetal", "orange2"))):
        for _ in range(34):
            cx, cy = rnd.gauss(0, 6.5), rnd.uniform(y0 + 2, y1 - 2)
            cx = max(-13, min(12, cx))
            z = 17 + max(0, 6 - abs(cx) * 0.5) * rnd.random()
            a, b, c = rnd.uniform(1, 4), rnd.uniform(1, 4), rnd.uniform(1, 3)
            m.box(cx - a, cy - b, z, cx + a, cy + b, z + c, rnd.choice(cols))
    line3(m, (-17, 0, 20), (-17, 0, 42), "gunmetal", r=1)
    line3(m, (-17, 0, 42), (0, 0, 44), "gunmetal", r=1)
    m.ellipsoid((2, 0, 42), (6, 6, 3), "ochre")
    m.box(-1, -2, 39, 5, 3, 40, "window")
    m.box(8, -14, 17, 13, -9, 19, "ochre")
    return m


def barrels():
    """Salt barrels in the corner of the mess, a lantern and a coil of line on them."""
    m = model(34, 66, 34)
    for i, (x, y, r, h, c) in enumerate(((3, 20, 12, 18, "wood_warm"), (4, -6, 11, 16, "wood_warm2"), (1, -25, 7, 11, "teal2"))):
        for z in range(h):
            q = r - 1.6 * abs(z / h - 0.5) * 2
            rod(m, x, y, q, z, z + 1, c)
        for z in (3, h - 5):
            rod(m, x, y, r - 0.4, z, z + 2, "gunmetal")
        rod(m, x, y, r - 3.4, h - 1, h, "bark2" if i == 1 else ("wood_warm2" if i == 0 else "copper"))
    rod(m, 3, 20, 4, 18, 20, "copper")
    rod(m, 3, 20, 3, 20, 26, "lamp_amber")
    rod(m, 3, 20, 4, 26, 28, "copper")
    X, Y = K.xy(m)
    for k in range(4):
        q = np.hypot(X - 4, Y + 6)
        m.g[(q < 7.6) & (q > 5.8 - k * 0.4), 16 + k] = M["ochre2" if k % 2 else "fabric_oat2"]
    for x, y in ((3, -7), (5, -4), (3, -3)):                                # herring for supper
        m.ellipsoid((x, y, 16), (1.2, 3, 1.2), "steel")
    return m


def nets():
    """Nets in a heap along the east side, floats tangled in them, a crab pot."""
    m = model(30, 108, 26)
    X, Y = K.xy(m)
    h = 5 + 4.5 * np.sin(Y * 0.09 + 1) + 3 * np.sin(Y * 0.21) + 2 * np.cos(X * 0.35)
    q = (np.abs(X - 1 - 2 * np.sin(Y * 0.13)) < 11) & (np.abs(Y) < 50)
    h = np.where(q, np.clip(h, 2, 13), 0) * np.clip((52 - np.abs(Y)) / 9.0, 0.3, 1)
    knot = (np.floor(X + Y * 0.8) % 5 == 0) | (np.floor(X * 0.9 - Y) % 5 == 0)
    for i, j in zip(*np.nonzero(q)):
        k = max(1, int(h[i, j]))
        m.g[i, j, 0:k] = M["bark2"]
        m.g[i, j, k - 1] = M["fabric_oat2" if knot[i, j] else "olive2"]
    hts = m.heights()
    for x, y, c in ((-6, -41, "orange2"), (3, -36, "ochre"), (6, -22, "orange2"), (-4, -12, "red2"), (5, 1, "orange2"), (-6, 9, "ochre"), (2, 41, "red2"), (-5, 34, "orange2")):
        z = hts[int(x + 15), int(y + 54)]
        m.ellipsoid((x, y, z + 2), (4, 4, 3.6), c)
        m.box(x - 4, y - 0.5, z + 1, x + 4, y + 0.6, z + 5.4, "ivory2", only_solid=True)
    m.box(-9, 12, 4, 10, 30, 15, "dark")                                     # the pot
    for x in (-9, -3, 3, 9):
        m.box(x, 11, 4, x + 1, 31, 16, "wood_warm")
    for y in (11, 20, 30):
        m.box(-9, y, 14, 10, y + 1, 17, "wood_warm")
    return m




# ================================================================ the Halberd


def gunner():
    """A gunner's station facing west: a cage of armour, a seat, twin grips,
    a round sight glowing over them."""
    m = model(56, 52, 38)
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    d = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X))
    m.g[d < 23, 0:2] = M["war_gun2"]
    m.g[(d < 23) & (d > 21), 1] = M["war_red2"]
    m.g[(d < 20) & (np.mod(a, 15) < 3) & (d > 17), 1] = M["steel2"]
    sh = (d > 17) & (d < 22) & (np.abs(np.abs(a) - 180) < 78)
    m.g[sh, 2:17] = M["war_gun"]
    m.g[sh & (d > 18) & (d < 21), 17] = M["steel2"]
    m.g[sh & (np.mod(a, 26) < 3), 2:18] = M["war_red2"]
    body(m, WAR, -2, -8, 2, 14, 8, 10, "war_gun2", r=3)
    cushion(m, -2, -7, 11, 7, 10, 13, "umbra_black", r=3)
    m.box(10, -7, 9, 15, 7, 27, "war_gun")
    m.box(9, -5, 13, 10.5, 5, 25, "war_red2")
    m.box(10, -4, 27, 14, 4, 31, "umbra_black")
    for y in (-6, 4):
        m.box(-14, y, 14, -6, y + 2, 16, "steel2")
        m.box(-7, y, 14, -5, y + 2, 21, "dark")
        m.box(-7, y, 21, -5, y + 2, 22, "lamp_red")
    m.box(-17, -10, 17, -13, 10, 26, "war_gun2")
    m.fill((np.hypot(gy, gz - 24) < 8) & (gx > -16) & (gx < -13), "war_gun")
    m.fill((np.hypot(gy, gz - 24) < 6) & (gx > -14) & (gx < -12), "red_glow_dim")
    m.fill((np.hypot(gy, gz - 24) < 6) & (gx > -14) & (gx < -12) & ((np.abs(gy) < 0.6) | (np.abs(gz - 24) < 0.6)), "lamp_red")
    paint(m, (np.abs(X + 15) < 1.2) & (np.abs(Y) < 6) & (m.heights() > 28), "lamp_red")
    return m


def brief():
    """The briefing table: an iron slab with the ground they are about to drop
    on built up in light, helmets and a knife on the edge."""
    m = model(104, 66, 34)
    X, Y = K.xy(m)
    p = rr_mask(m, -48, -28, 48, 28, 1) & (np.abs(X) + np.abs(Y) < 64)
    for x in (-34, 28):
        m.box(x, -14, 0, x + 6, 14, 12, "war_gun2")
    m.g[p, 12:16] = M["war_gun"]
    m.g[shell(p), 15] = M["war_red2"]
    inner = K.erode(p, 7)
    m.g[inner, 15] = M["dark"]
    hill = 7 * np.exp(-((X + 14) ** 2 + (Y - 4) ** 2) / 190.0) + 10 * np.exp(-((X - 17) ** 2 + (Y - 7) ** 2) / 90.0) + 1.3 * np.sin(X * 0.33) * np.cos(Y * 0.41)
    hh = np.clip(np.round(hill), 0, 12).astype(int)
    for i, j in zip(*np.nonzero(inner)):
        k = hh[i, j]
        m.g[i, j, 16:16 + k] = M["red_glow_dim"]
        if k > 0:
            m.g[i, j, 15 + k] = M["red_glow" if k % 3 == 0 else "red_glow_dim"]
        elif (int(X[i, j] + 50) % 8 == 0) or (int(Y[i, j] + 50) % 8 == 0):
            m.g[i, j, 15] = M["red_dark"]
    rod(m, -2, -10, 1.6, 16, 22, "lamp_white")
    line3(m, (-32, -12, 18), (-2, -10, 18), "lamp_amber")
    line3(m, (-2, -10, 18), (15, 0, 24), "lamp_amber")
    for x, y, c in ((-42, 15, "olive"), (41, -14, "war_gun2")):
        m.ellipsoid((x, y, 18), (5, 5, 5), c)
        m.box(x - 4, y - 5.4, 17, x + 4, y - 3, 20, "dark")
    m.box(-28, -26, 16, -18, -24, 17, "steel")
    m.box(-18, -26.6, 16, -13, -23.4, 17.4, "bark2")
    rod(m, 26, -25, 2, 16, 20, "olive2")
    m.box(8, -27, 16, 16, -22, 17, "ivory2")
    return m


def mess():
    """The mess table: an armour plate on two shell crates, with ammo boxes
    to sit on, mugs, a flask, cards face down and a dented pot."""
    m = model(104, 62, 26)
    X, Y = K.xy(m)
    for x in (-24, 14):
        m.box(x, -9, 0, x + 10, 7, 10, "olive")
        front(m, x, x + 10, 4, 6, "ochre")
    p = rr_mask(m, -30, -12, 30, 10, 3)
    m.g[p, 10:13] = M["war_gun2"]
    m.g[shell(p), 12] = M["war_gun"]
    m.g[p & (np.abs(X - 16) < 7) & (np.abs(Y + 1) < 5) & ((X.astype(int) + Y.astype(int)) % 5 < 2), 12] = M["war_gun"]
    for x in (-27, 26):
        for y in (-9, 7):
            m.box(x, y, 13, x + 1, y + 1, 13.6, "steel2")
    for x, y, c in ((-24, 2, "ivory"), (-11, 6, "war_red"), (9, 6, "ochre"), (24, -3, "ivory2")):     # hot drinks
        rod(m, x, y, 2.3, 13, 17, c)
        rod(m, x, y, 1.4, 16, 17, "bark2")
        m.box(x + 2, y - 0.5, 14, x + 4, y + 0.5, 16, c)
    rod(m, 2, 1, 4.6, 13, 18, "steel")                                                            # the pot
    rod(m, 2, 1, 3.4, 17, 18, "lamp_amber")
    m.box(-4, 0, 16, -2, 2, 17, "dark")
    rod(m, -17, -5, 1.8, 13, 21, "olive2")                                                        # flask
    rod(m, -17, -5, 1.2, 21, 23, "steel")
    for k, (x, y) in enumerate(((12, -7), (15, -6), (17, -8), (-8, -7), (-5, -8))):               # cards
        m.box(x, y, 13, x + 2, y + 3, 13.6 + k % 2, "ivory" if k % 3 else "war_red2")
    for x, y in ((-43, 0), (43, 0), (-15, 21), (14, 21)):                                         # ammo boxes to sit on
        m.box(x - 6, y - 5, 0, x + 6, y + 5, 9, "olive" if x < 0 else "olive2")
        m.box(x - 6, y - 5, 8, x + 6, y + 5, 9, "olive2" if x < 0 else "olive")
        m.box(x - 5, y - 4, 9, x + 5, y + 4, 11, "war_red2" if x in (-43, 14) else "bark2")
        front(m, x - 3, x + 3, 3, 6, "ochre")
    return m


def weights():
    """A bench and a bar with shells for weights; a bag on a chain."""
    m = model(92, 48, 40)
    gx, gy, gz = m._grid()
    m.box(-14, -20, 0, -8, 12, 7, "war_gun2")
    m.box(8 - 22, -20, 7, 8 - 14, 14, 10, "umbra_black")
    for x in (-26, 0):
        m.box(x, 6, 0, x + 3, 9, 22, "steel2")
        m.box(x, 4, 20, x + 3, 7, 23, "war_red2")
    m.cylinder((-42, 6, 22), 1.3, 62, "x", "steel")
    for x, r, c in ((-41, 9, "war_gun"), (-37, 7, "olive"), (13, 7, "olive"), (17, 9, "war_gun")):
        m.fill((np.hypot(gy - 6, gz - 22) < r) & (np.abs(gx - x) < 1.6), c)
        m.fill((np.hypot(gy - 6, gz - 22) < 2.4) & (np.abs(gx - x) < 2), "brass")
    # the bag
    rod(m, 34, 4, 7, 6, 32, "war_red2")
    rod(m, 34, 4, 7.2, 12, 14, "umbra_black")
    rod(m, 34, 4, 7.2, 24, 26, "umbra_black")
    rod(m, 34, 4, 1, 32, 39, "steel")
    m.box(30, -3.6, 17, 36, -2.4, 21, "ivory2")
    for x, y in ((-34, -14), (-26, -17)):                                   # hand weights
        m.box(x, y, 0, x + 2, y + 5, 4, "gunmetal")
        m.box(x + 5, y, 0, x + 7, y + 5, 4, "gunmetal")
        m.box(x + 2, y + 2, 1, x + 5, y + 3, 3, "steel")
    m.box(-4, -21, 0, 6, -15, 2, "ivory")
    return m


def shell_(m, x, y, z, h=17, r=3.6, tip="war_red"):
    rod(m, x, y, r, z, z + h * 0.62, "brass")
    rod(m, x, y, r + 0.5, z, z + 1.4, "gold2")
    rod(m, x, y, r, z + h * 0.62, z + h * 0.68, "dark")
    for k in range(int(h * 0.32) + 1):
        rod(m, x, y, r * (1 - (k / (h * 0.36)) ** 2 * 0.8), z + h * 0.68 + k, z + h * 0.68 + k + 1, tip)


def carousel():
    """The shell carousel: a turntable of rounds standing round a hoist, one
    slot empty, a lamp on top."""
    m = model(116, 116, 58)
    X, Y = K.xy(m)
    d = np.hypot(X, Y)
    a = np.degrees(np.arctan2(Y, X))
    m.g[d < 55, 0:3] = M["war_gun2"]
    m.g[(d < 55) & (d > 52), 0:4] = M["steel2"]
    m.g[(d < 51) & (np.mod(a, 30) < 1.4) & (d > 20), 2] = M["dark"]
    m.g[(d < 24), 3:7] = M["war_gun"]
    m.g[(d < 24) & (d > 22), 6] = M["war_red2"]
    for i in range(12):
        t = math.radians(i * 30 + 15)
        x, y = 42 * math.cos(t), 42 * math.sin(t)
        rod(m, x, y, 6.4, 3, 6, "gunmetal")
        rod(m, x, y, 4.4, 5, 6, "dark")
        if i != 8:
            shell_(m, x, y, 5, 22, 4.4, "war_red" if i % 4 else "ochre")
    for i in range(6):
        t = math.radians(i * 60)
        x, y = 27 * math.cos(t), 27 * math.sin(t)
        if i != 4:
            shell_(m, x, y, 4, 16, 3.2, "olive")
    # the hoist
    p = (d < 13) & ((np.abs(X) + np.abs(Y)) < 17)
    m.g[p, 7:44] = M["war_gun"]
    m.g[p & (np.abs(X) < 6) & (Y < -8), 9:36] = M["dark"]
    for z in range(10, 36, 4):
        m.g[p & (np.abs(X) < 6) & (Y < -8), z] = M["steel2"]
    m.g[p & (np.abs(np.abs(X) - 8) < 1) & (Y < -6), 9:40] = M["war_red2"]
    m.g[(d < 16) & ((np.abs(X) + np.abs(Y)) < 21), 44:48] = M["war_gun2"]
    m.g[(d < 16) & (d > 13) & ((np.abs(X) + np.abs(Y)) < 21), 47] = M["war_red"]
    rod(m, 0, 0, 5, 48, 50, "steel2")
    rod(m, 0, 0, 4, 50, 55, "lamp_red")
    line3(m, (0, 0, 45), (36, -20, 45), "steel2", r=2.2)                     # the grab arm
    rod(m, 36, -20, 4, 36, 47, "war_red2")
    return m


def shells():
    """Rounds racked on their sides along the west side, chocked and chained,
    a feed belt going out through the wall to the guns."""
    m = model(40, 136, 40)
    gx, gy, gz = m._grid()
    m.box(-18, -66, 0, 14, 66, 3, "war_gun2")
    for y in (-66, -34, -2, 30, 62):
        m.box(-18, y, 0, 14, y + 4, 26 if y != -2 else 32, "war_gun")
        m.box(12, y, 3, 15, y + 4, 24, "war_red2")
    rnd = random.Random(8)
    for b, y0 in enumerate((-62, -30, 34)):
        for r in range(3):
            for k in range(4 - r % 2):
                if rnd.random() < 0.12:
                    continue
                y = y0 + 4 + k * 7 + (r % 2) * 3.5
                z = 7 + r * 6.4
                q = np.hypot(gy - y, gz - z)
                m.fill((q < 3.2) & (gx > -16) & (gx < 4), "brass")
                m.fill((q < 3.2) & (gx >= 4) & (gx < 6), "dark")
                m.fill((q < 3.2 - np.clip(gx - 7, 0, 9) * 0.34) & (gx >= 6) & (gx < 14), ("war_red", "olive", "ochre")[b])
    # the belt: up out of its drum and through the hull
    m.cylinder((-14, 16, 13), 11, 24, "x", "olive2")
    m.fill((np.hypot(gy - 16, gz - 13) < 9) & (gx > 9) & (gx < 10.4), "olive")
    for k in range(14):
        t = k / 13.0
        x, z = 6 - t * 22, 24 + math.sin(t * 2.6) * 10
        m.box(x - 0.8, 9, z, x + 0.8, 23, z + 2.4, "brass" if k % 2 else "dark")
    m.box(-18, 7, 24, -13, 25, 36, "gunmetal")
    return m


def war_berth():
    """A bunk cut into armour: a slab, a grey blanket squared off, a red lamp,
    dog tags, pictures taped up."""
    m = model(68, 40, 46)
    m.box(-32, -10, 0, 32, 17, 44, "war_gun2")
    X, Y = K.xy(m)
    gx, gy, gz = m._grid()
    m.g[(gx > -28) & (gx < 28) & (gy < 12) & (gz > 9) & (gz < 26)] = 0
    m.g[(gx > -28) & (gx < 28) & (gy < 9) & (gz >= 26)] = 0
    m.box(-28, -10, 7, 28, 12, 10, "war_gun")
    cushion(m, -27, -9, 27, 11, 9, 13, "olive2", r=2)
    m.box(-12, -10, 12, 27, 11, 14, "steel2")
    m.box(-12, -10, 13, -8, 11, 15, "war_red2")
    cushion(m, -26, -7, -15, 9, 12, 16, "ivory2", r=2)
    front(m, -30, 30, 1, 6, "war_gun", proud=1)
    for x in (-24, 4):
        front(m, x, x + 20, 2, 5, "gunmetal2", proud=1)
        front(m, x + 8, x + 12, 3, 4, "steel", proud=1)
    m.box(-28, 11, 15, 28, 12, 40, "gunmetal2")
    for x, z, c, c2 in ((-20, 26, "ivory", "blue2"), (-10, 28, "ivory", "fabric_rust"), (12, 25, "ivory2", "teal2")):
        m.box(x, 10, z, x + 6, 11, z + 7, c)
        m.box(x + 1, 9.4, z + 2, x + 5, 10.4, z + 6, c2)
    m.box(-5, 8, 36, 7, 12, 39, "lamp_red")
    m.box(22, 9, 27, 23, 10, 37, "steel")
    m.box(21, 8.6, 24, 24, 10, 28, "steel")
    paint(m, (np.abs(X) > 30) | (Y > 15), "war_red2")
    return m


def gunsmith():
    """The armourer's table: a deck gun's barrel in two vices, being bored
    true, its springs laid out in the order they go back."""
    m = model(68, 58, 40)
    m.box(-28, -11, 0, 28, 13, 12, "gunmetal2")
    for x in (-26, -8, 10):
        front(m, x, x + 16, 2, 10, "war_gun")
        front(m, x + 6, x + 10, 7, 8, "war_red")
    m.box(-30, -13, 12, 30, 15, 15, "steel2")
    m.box(-26, -11, 15, 26, -2, 16, "olive2")                                   # the cloth
    for x in (-15, 9):
        m.box(x, 1, 15, x + 7, 13, 21, "war_red2")
        m.box(x, 1, 21, x + 7, 3, 28, "gunmetal")
        m.box(x, 11, 21, x + 7, 13, 28, "gunmetal")
    gx, gy, gz = m._grid()
    r = np.hypot(gy - 7, gz - 25)
    m.fill((r < 5) & (gx > -28) & (gx < 6), "gunmetal")
    m.fill((r < 3.6) & (gx >= 6) & (gx < 31), "steel")
    m.fill((r < 5.6) & (gx > -28) & (gx < 6) & (np.mod(gx + 40, 9) < 2), "brass")
    m.fill((r < 5) & (gx > 26) & (gx < 32), "war_red")
    for k, (x, c) in enumerate(((-22, "steel"), (-16, "brass"), (-11, "steel"), (-6, "copper"), (0, "brass"))):
        m.box(x, -9, 16, x + 3, -4 - k % 2, 18, c)
    for k in range(5):
        rod(m, 9 + k * 3.6, -7, 1.3, 16, 23, "brass")
        rod(m, 9 + k * 3.6, -7, 0.9, 23, 25, "war_red")
    line3(m, (-25, 13, 15), (-18, 4, 36), "steel2", r=1)
    m.box(-22, -1, 34, -13, 6, 37, "war_red")
    m.box(-21, 0, 33, -14, 5, 34, "lamp_white")
    rod(m, 4, -22, 2, 0, 9, "steel2")
    rod(m, 4, -22, 6, 9, 11, "war_red2")
    return m


def shield():
    """A blast shield you can put between you and the hatch: angled plate, a
    slit, scars, a brace behind."""
    m = model(62, 30, 30)
    X, Y = K.xy(m)
    p = (np.abs(X) < 29) & (np.abs(Y - 8 + np.abs(X) * 0.42) < 3)
    m.g[p, 0:22] = M["war_gun"]
    m.g[p, 22:24] = M["war_red2"]
    m.g[p & (np.abs(X) < 13) & (np.abs(X) > 3), 15:18] = 0
    m.g[p & (np.abs(X) < 1.5), 0:24] = M["steel2"]
    for i, (x, z) in enumerate(((-19, 9), (-11, 5), (16, 12), (21, 6))):
        front(m, x, x + 3, z, z + 3, "soot")
        front(m, x + 1, x + 2, z + 1, z + 2, "bare_metal")
    for k in range(6):
        front(m, 6 + k * 3, 8 + k * 3, 1, 4, "ochre" if k % 2 else "hazard_k")
    return m


def strap(n):
    """A ratchet strap over a tile of crates n high (ship_layout._strap)."""
    m = model(36, 6, 72)
    top = 20 * n + 4
    for x in (-17, 16):
        m.box(x, -1, 0, x + 1, 1, top, "opt_yellow2")
    m.box(-17, -1, top - 1, 17, 1, top, "opt_yellow2")
    m.box(4, -2, top - 1, 9, 2, top + 1, "steel2")
    m.box(5, -1, top + 1, 8, 1, top + 2, "red2")
    return m


def mirrored(m):
    m.g = np.ascontiguousarray(m.g[::-1])
    return m


PIECES = {
    "nomad": {"part": lambda: part(HLX), "bar": bar, "ring": ring, "window": window, "chart": chart, "bed": bed, "basin": basin, "shower": shower,
              "crops": crops, "crops_v2": lambda: crops(1), "tree": tree, "drone": drone, "kit": kit, "maker": maker},
    "trawler": {"part": lambda: part(TID), "range": range_, "booth": booth, "coats": lambda: atelier.turn(coats(), 1), "barrels": barrels, "berth": berth, "winch": winch,
                "sorter": sorter, "nets": nets},
    "halberd": {"part": lambda: part(WAR), "gunner": gunner, "gunner_e": lambda: mirrored(gunner()), "brief": brief, "mess": mess, "weights": weights, "carousel": carousel,
                "shells": shells, "shells_e": lambda: mirrored(shells()), "berth": war_berth, "shield": shield,
                "gunsmith": gunsmith},
}
PIECES["strap"] = {str(n): (lambda n=n: strap(n)) for n in (1, 2, 3)}
DECKS = {"nomad": nomad_deck, "trawler": trawler_deck, "halberd": halberd_deck}


def main():
    for name in MORE:
        more = importlib.import_module(name)
        PIECES.update(more.PIECES)
        DECKS.update(more.DECKS)
    want = sys.argv[1:]
    done = 0
    for ship, pieces in PIECES.items():
        todo = {"vx_sk_%s_%s" % (ship, p): f for p, f in pieces.items() if not want or ship in want or p in want}
        if not want or ship in want or "deck" in want:
            todo.update(DECKS[ship]().slabs(ship) if ship in DECKS else {})
        for n, f in todo.items():
            m = f()
            man = m.export(n, blend=False, preview=False)
            print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])
            done += 1
    if not done:
        sys.exit("nothing called that")


if __name__ == "__main__":
    main()
