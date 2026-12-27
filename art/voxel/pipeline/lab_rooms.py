"""The drug labs (godot/src/stations/drug_lab.gd): what grows, cooks, presses
and packs in them, and the bosses' lounges. Run from the repo root, then a
Godot import:

    python3 art/voxel/pipeline/lab_rooms.py [names or name starts]

Drawn on scene3d.py's canvas, 32 cells to a tile, south at y 0, then cut out
into models. Colours of their own: the book "labs" in voxlib.py. The goods are
packed as heist_rooms.py has them. A name with (n) is cut in n strips,
<name>_0 the westmost.

| model | what |
|---|---|
| vx_lab_bed, vx_lab_terrace | moss in a trough on the floor, and on a step of rock |
| vx_lab_tube | the grow lamp that hangs over them |
| vx_lab_mother (3) | the mother plant |
| vx_lab_hang | moss hung up to dry |
| vx_lab_cart | a mine cart heaped with it |
| vx_lab_rack (2) | three shelves of moss under their lamps |
| vx_lab_column | a grown plant in lit glass |
| vx_lab_trim | a trimming table |
| vx_lab_feed | a drum of plant feed |
| vx_lab_hopper, vx_lab_tank, vx_lab_reactor (2), vx_lab_still (2), vx_lab_coil, vx_lab_filter, vx_lab_spin (2) | the refinery: raw salt in, splitting columns, cold coil, filter press, centrifuges |
| vx_lab_over | the copper pipe from the reactor to the columns |
| vx_lab_line (4) | the belt through kiln, mill and press |
| vx_lab_belt_salt, vx_lab_belt_tins | a tile of belt with packages on it |
| vx_lab_sort, vx_lab_weigh | tables of loose salt, and of scales |
| vx_lab_bricks | a rack of finished bricks |
| vx_lab_crucible (2), vx_lab_press, vx_lab_filler | the rush works: the melt, a tin press, a filling head |
| vx_lab_powder (2), vx_lab_heap | rush powder, a mountain and a heap |
| vx_lab_rug_red, vx_lab_rug_vel | the lounge's rugs |
| vx_lab_couch_vel, _ivory, _ochre, vx_lab_throne | where the bosses sit |
| vx_lab_hookah_green, _blue, _amber, _pink | what they smoke |
| vx_lab_spread_moss, _salt, _tins | the table in front of them |
| vx_lab_guns | a board of guns |
| vx_lab_skull_pink, _red, vx_lab_leaf | neon for the wall |
| vx_lab_window (4) | the bridge's window on space |
| vx_lab_face_hull, _clean, _works_0..2 | a wall you look at, three tiles of it |
| vx_lab_beam_hull, _clean, _works_h1, 2, 4, _v1, 2, 4, _c (_low) | a wall seen from above |
| vx_lab_crag_0..3, vx_lab_crag_side_, vx_lab_crag_low_ | the mine's walls: boulders |
| vx_lab_floor_hull, _clean, _works, _white (_0, _1), vx_lab_boards | floors |
| vx_lab_door, vx_lab_door_side | the bosses' own door |
| vx_lab_cage_back, vx_lab_cage, vx_lab_cage_open | a prisoner's cage: what is behind them, and in front shut or open |
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import scene3d as S  # noqa: E402
import voxlib  # noqa: E402
from festivals import new, strips  # noqa: E402

TAU = math.tau
BOOK = [m[0] for m in voxlib.BOOKS["labs"]]
for _n, _c, _e, _m in voxlib.BOOKS["labs"]:
    S.mat(_n, _c, _e, _m)
SHARED = {i: i for i in [*range(voxlib.BOOK0), *range(voxlib.LIQ0, voxlib.LIQ0 + len(voxlib.LIQUIDS))]}
SHARED.update({S.M[n]: voxlib.BOOK0 + i for i, n in enumerate(BOOK)})

LEAFY = ("m1", "m2", "m3", "m4")
KIND = {"salt": ("slt", "slt2", "slt"), "tins": ("pow", "pow2", "pow3"), "moss": ("m1", "m2", "m4")}


class Kit:
    """A canvas w x d x h cells to draw one model on."""

    def __init__(self, w, d, h, seed=1):
        self.s = S.Scene(w, d, h)
        self.g = self.s.g
        self.w, self.d, self.h = w, d, h
        self.r = np.random.default_rng(seed)
        self.X, self.Y = np.meshgrid(np.arange(w) + 0.5, np.arange(d) + 0.5, indexing="ij")
        self.blob, self.bar, self.tube = self.s.blob, self.s.bar, self.s.tube

    def box(self, x0, y0, z0, x1, y1, z1, m):
        self.g[max(int(x0), 0):int(x1), max(int(y0), 0):int(y1), max(int(z0), 0):int(z1)] = S.M[m]

    def cyl(self, x, y, r, z0, z1, m, r0=0):
        d = np.hypot(self.X - x, self.Y - y)
        self.g[(d < r) & (d >= r0), int(z0):int(z1)] = S.M[m]

    def heap(self, x, y, r, h, ms, z=0):
        self.blob((x, y, z), (r, r * 0.8, h), ms, rough=0.12, sc=5, pw=1.6)

    def pipe(self, pts, r, m):
        for a, b in zip(pts, pts[1:]):
            self.bar(a, b, r, m)
            self.blob(b, (r + 1.6,) * 3, "brass")

    def gauge(self, x, y, z, r=5):
        self.blob((x, y, z), (r, 3, r), "ivory")
        self.bar((x, y - 3, z), (x + r * 0.6, y - 3, z + r * 0.6), 0.9, "n_red")

    def valve(self, x, y, z, c="n_red"):
        self.cyl(x, y, 6, z, z + 2, c, 3.5)
        self.bar((x - 5, y, z + 1), (x + 5, y, z + 1), 0.9, c)
        self.bar((x, y, z - 5), (x, y, z + 1), 1.2, "steel")

    def one(self, x, y, z, kind):
        """One package."""
        if kind == "salt":
            self.box(x, y, z, x + 12, y + 10, z + 6, "helix_white2" if self.r.random() < 0.7 else "white")
            self.box(x + 5, y, z, x + 7, y + 10, z + 6, "blue2")
        elif kind == "tins":
            self.box(x, y, z, x + 12, y + 10, z + 6, "olive" if self.r.random() < 0.7 else "olive2")
            self.box(x + 3, y - 1, z + 2, x + 9, y, z + 4, "fire_orange")
        else:
            self.box(x, y, z, x + 12, y + 10, z + 6, "steel2")
            self.box(x + 1, y + 1, z + 5, x + 11, y + 9, z + 6, "leaf2")

    def table(self, x0, y0, x1, y1, top="steel2", h=20, leg="gunmetal"):
        for x in (x0 + 2, x1 - 5):
            for y in (y0 + 2, y1 - 5):
                self.box(x, y, 0, x + 3, y + 3, h, leg)
        self.box(x0, y0, h - 2, x1, y1, h + 1, top)
        return h + 1

    def bush(self, x, y, z, h, w=5, bud=0.3):
        """One plant: leafy whorls, a fat bud on top that glows."""
        r = self.r
        for k in range(3):
            q = k / 3
            e = w * (1.15 - q * 0.75)
            self.blob((x + r.uniform(-1, 1), y + r.uniform(-1, 1), z + h * (0.25 + 0.3 * k)), (e, e, h * 0.24), ("m3", "m1", "m2") if k < 2 else ("m1", "m2", "m4"), pw=1.4, rough=0.25, sc=3)
        if r.random() < bud:
            self.blob((x, y - 1, z + h * 1.02), (1.9, 1.9, 3.2), "bud")

    def bed(self, x0, y0, x1, y1, z=0, h=24, gap=12):
        self.box(x0 - 3, y0 - 3, z, x1 + 3, y1 + 3, z + 7, "wood_warm2")
        self.box(x0, y0, z + 5, x1, y1, z + 8, "bark")
        self.box(x0 - 3, y0 - 4, z + 5, x1 + 3, y0 - 2, z + 8, "wood_warm")
        for y in np.arange(y0 + 5, y1 - 2, gap):
            for x in np.arange(x0 + 5, x1 - 3, gap):
                self.bush(x + self.r.uniform(-2, 2), y + self.r.uniform(-2, 2), z + 8, h * self.r.uniform(0.75, 1.15), gap * 0.55, 0.55)

    def model(self):
        g = self.g
        used = set(np.unique(g)) - {0}
        lut = np.zeros(1024, np.uint8)
        for i in used:
            lut[i] = SHARED[int(i)]
        m = new(self.w / 2, self.d / 2, self.h / 2)
        m.book = "labs"
        assert m.g.shape[:2] == g.shape[:2], (m.g.shape, g.shape)
        top = min(m.g.shape[2], g.shape[2])
        m.g[:, :, :top] = lut[g[:, :, :top]]
        return m


# ------------------------------------------------------------- what is grown


def bed():
    k = Kit(132, 48, 44, 3)
    k.bed(4, 6, 128, 42)
    return k


def terrace():
    k = Kit(136, 56, 82, 4)
    k.box(0, 6, 0, 136, 56, 34, "rock2")
    for i in range(26):
        k.blob((k.r.uniform(0, 136), 8, k.r.uniform(2, 30)), (k.r.uniform(6, 14), 5, k.r.uniform(5, 10)), ("rock2", "bark", "rock1")[i % 3])
    k.box(0, 2, 28, 136, 6, 35, "wood_warm2")
    for x in range(2, 136, 32):
        k.box(x, 1, 0, x + 6, 6, 34, "wood_warm2")
    k.bed(5, 10, 131, 50, 34)
    return k


def tube():
    k = Kit(132, 14, 24)
    k.box(0, 4, 4, 132, 14, 8, "gunmetal2")
    k.box(3, 2, 1, 129, 13, 5, "white2")
    k.box(3, 1, 1, 129, 3, 4, "n_vio")
    for x in (6, 124):
        k.box(x, 8, 8, x + 1, 9, 24, "gunmetal")
    return k


def mother():
    """The one every other plant in the tunnels is a cutting of."""
    k = Kit(216, 200, 184, 7)
    r = k.r
    cx, cy = 108, 104
    k.cyl(cx, cy, 82, 0, 16, "wood_warm2")
    k.cyl(cx, cy, 83, 12, 16, "brass", 78)
    k.cyl(cx, cy, 78, 14, 18, "bark")
    for i in range(9):
        a = i * 0.7
        k.tube([(cx + math.cos(a) * 54, cy + math.sin(a) * 48, 14), (cx + math.cos(a) * 24, cy + math.sin(a) * 20, 28), (cx + math.cos(a + 0.5) * 9, cy + math.sin(a + 0.5) * 8, 66), (cx, cy, 104)], [8, 9, 10, 8], ("bark", "wood_warm2", "m3"))
    for i in range(210):
        a = i * 2.39996
        q = i / 210
        e = 88 * math.sqrt(q)
        z = 168 - 74 * q ** 1.5 + r.uniform(-6, 6)
        x, y = cx + math.cos(a) * e, cy + math.sin(a) * e * 0.86
        d = np.array((math.cos(a), math.sin(a) * 0.86, 0))
        n = r.uniform(14, 20)
        m = ("m3", "m1", "m2") if i % 4 else ("m1", "m2", "m4")
        k.tube([(x, y, z), (x + d[0] * n * 0.55, y + d[1] * n * 0.55, z + 4), (x + d[0] * n, y + d[1] * n, z - 8)], [7, 6, 1.5], m, rough=0.2, sc=3)
        if i % 5 == 0:
            k.blob((x, y, z + 7), (4, 4, 6), ("purp", "n_vio", "purp"))
            k.blob((x, y - 1, min(z + 13, 180)), (2.2, 2.2, 3.4), "bud")
    k.blob((cx, cy, 138), (66, 54, 26), ("m3", "m1", "m3"), rough=0.2)
    for i in range(70):
        a = r.uniform(3.0, 6.5) if i % 4 else r.uniform(0, 6.28)
        e = r.uniform(56, 98)
        x, y = cx + math.cos(a) * e, cy + math.sin(a) * e * 0.86
        n = r.uniform(20, 66)
        k.tube([(x, y, 100), (x + 2, y - 1, 100 - n * 0.5), (x, y, 100 - n)], 1.4, ("m1", "m2", "m4"))
        k.blob((x, y, 100 - n), (3, 3, 4.8), ("pod", "bud", "n_vio")[i % 3])
        for j in range(3):
            k.blob((x + r.uniform(-3, 3), y - 1, 100 - n * (0.25 + 0.22 * j)), (3.2, 2.4, 2), "m2")
    for a in range(0, 360, 45):
        x, y = cx + math.cos(math.radians(a)) * 92, cy + math.sin(math.radians(a)) * 90
        k.box(x - 2, y - 2, 0, x + 3, y + 3, 40, "gunmetal")
        k.blob((x, y, 44), (6, 6, 5), "n_vio")
    return k


def hang():
    """A frame of moss, upside down."""
    k = Kit(132, 40, 94, 9)
    for x in (2, 124):
        k.box(x, 18, 0, x + 5, 23, 90, "wood_warm2")
        k.box(x - 1, 4, 86, x + 6, 36, 91, "wood_warm2")
    for y in (8, 31):
        k.bar((3, y, 90), (128, y, 90), 1.2, "ivory2")
        for x in np.arange(10, 122, 11):
            h = k.r.uniform(22, 36)
            k.bar((x, y, 90), (x, y, 83), 1, "ivory2")
            k.blob((x, y, 83 - h / 2), (5.2, 4.5, h / 2), ("m1", "m3", "m2") if k.r.random() < 0.7 else ("purp", "m3", "m1"), pw=1.5, rough=0.3, sc=3)
    return k


def cart():
    k = Kit(80, 44, 62, 2)
    for x in (16, 62):
        for y in (5, 38):
            k.bar((x, y, 6), (x, y + 2, 6), 6, "gunmetal")
    k.box(3, 4, 8, 77, 40, 34, "rust")
    k.box(1, 2, 30, 79, 42, 35, "gunmetal2")
    k.heap(40, 22, 36, 25, ("m1", "m2", "m4"), 33)
    return k


def rack():
    k = Kit(180, 48, 136, 11)
    for x in (2, 173):
        for y in (2, 40):
            k.box(x, y, 0, x + 5, y + 5, 134, "hazard")
    for n, z in enumerate((6, 50, 94)):
        k.box(2, 2, z, 178, 45, z + 3, "steel")
        k.box(2, 0, z - 1, 178, 3, z + 6, "white2")
        for j in range(2):
            for i in range(14):
                k.bush(13 + i * 11.8 + k.r.uniform(-2, 2), 13 + j * 17, z + 3, k.r.uniform(16, 24), 6.5, 0.6)
        k.box(8, 0, z + 37, 172, 3, z + 39, "n_vio" if n == 1 else "n_pink")
    return k


def column():
    k = Kit(80, 80, 150, 6)
    x, y = 40, 40
    k.cyl(x, y, 36, 0, 16, "gunmetal2")
    k.cyl(x, y, 37, 12, 16, "brass", 32)
    k.cyl(x, y, 32, 16, 20, "n_grn")
    for i in range(26):
        a = i * 2.4
        q = i / 26
        k.blob((x + math.cos(a) * 18 * (1 - q * 0.6), y + math.sin(a) * 16 * (1 - q * 0.6), 24 + q * 92), (10 - q * 4, 10 - q * 4, 9), ("m3", "m1", "m2") if i % 3 else ("purp", "m1", "m4"), pw=1.5, rough=0.3, sc=3)
    for i in range(18):
        a = i * 1.9
        k.blob((x + math.cos(a) * 22, y + math.sin(a) * 20, 26 + i * 5), (2.4, 2.4, 3.4), "pod")
    for a in range(0, 360, 45):
        u, v = x + math.cos(math.radians(a)) * 34, y + math.sin(math.radians(a)) * 34
        k.box(u - 1, v - 1, 16, u + 2, v + 2, 134, "brass")
    k.cyl(x, y, 37, 132, 146, "gunmetal2")
    k.cyl(x, y, 38, 132, 136, "n_grn", 35)
    return k


def trim():
    k = Kit(196, 40, 36, 12)
    z = k.table(2, 2, 194, 38)
    for i in range(5):
        k.heap(22 + i * 37, 24, 14, 9, ("m1", "m2", "m4"), z)
    for i in range(8):
        k.one(6 + i * 23, 4, z, "moss")
    return k


def feed():
    k = Kit(32, 32, 38)
    k.cyl(16, 16, 13, 0, 36, "blue2")
    for q in (10, 22):
        k.cyl(16, 16, 14, q, q + 2, "gunmetal", 12)
    k.cyl(16, 16, 11, 35, 36, "n_grn")
    return k


# ------------------------------------------------------------- what is cooked


def hopper():
    k = Kit(72, 100, 112, 5)
    for q in range(34):
        k.box(6 + q * 0.45, 40 + q * 0.45, 92 - q, 66 - q * 0.45, 94 - q * 0.45, 93 - q, "hazard" if q < 4 else "steel2")
    k.heap(36, 67, 27, 16, ("oreb", "ored", "oreb"), 91)
    k.box(16, 46, 0, 56, 88, 20, "gunmetal2")
    k.box(12, 44, 20, 60, 90, 58, "olive")
    k.box(10, 42, 52, 62, 92, 58, "hazard")
    for i in (0, 1):
        x = 24 + i * 24
        k.bar((x, 39, 38), (x, 44, 38), 10, "gunmetal2")
        k.bar((x, 37, 38), (x, 40, 38), 5, "steel")
    k.bar((36, 40, 14), (36, 4, 30), 7, "steel2")
    k.gauge(50, 43, 28, 4)
    return k


def tank():
    k = Kit(56, 60, 84, 8)
    x, y = 28, 32
    k.cyl(x, y, 25, 0, 44, "steel2")
    k.cyl(x, y, 26, 36, 40, "teal")
    k.cyl(x, y, 21, 36, 44, "empty")
    k.cyl(x, y, 21, 34, 37, "liq_lit")
    for i in range(9):
        k.blob((x + k.r.uniform(-15, 15), y + k.r.uniform(-15, 15), 38), (3, 3, 2), "brine2")
    k.bar((x, y, 36), (x, y, 68), 2.5, "steel")
    k.box(x - 24, y - 3, 62, x + 24, y + 3, 67, "gunmetal2")
    k.box(x - 8, y - 6, 67, x + 8, y + 6, 80, "hazard")
    k.gauge(x - 8, y - 25, 20)
    return k


def reactor():
    """Glass from the waist up, and it boils."""
    k = Kit(132, 132, 160, 13)
    x, y = 66, 66
    d = np.hypot(k.X - x, k.Y - y)
    th = np.arctan2(k.Y - y, k.X - x)
    k.cyl(x, y, 58, 0, 8, "gunmetal2")
    k.cyl(x, y, 50, 8, 38, "steel2")
    k.cyl(x, y, 52, 32, 38, "teal", 46)
    k.cyl(x, y, 51, 14, 18, "emb", 46)
    for z in range(38, 116):
        w = np.sin(th * 6 + z * 0.18 + math.sin(z * 0.13) * 2) + np.sin(th * 3 - z * 0.25)
        k.g[d < 43, z] = S.M["brine"]
        k.g[(d < 44) & (d > 40) & (w > 1.0), z] = S.M["brine2"]
    for i in range(50):
        q = k.r.uniform(3.3, 6.1)
        k.blob((x + math.cos(q) * 43, y + math.sin(q) * 43, k.r.uniform(42, 112)), (k.r.uniform(2, 4.5),) * 3, "slt")
    for q in np.arange(0.39, 6.28, 0.785):
        k.box(x + math.cos(q) * 46 - 2, y + math.sin(q) * 46 - 2, 38, x + math.cos(q) * 46 + 3, y + math.sin(q) * 46 + 3, 120, "steel")
    k.cyl(x, y, 48, 74, 78, "steel", 42)
    k.cyl(x, y, 50, 116, 124, "steel2")
    k.blob((x, y, 124), (44, 44, 20), "copper")
    k.cyl(x, y, 10, 140, 152, "brass")
    for u in (-22, 0, 22):
        k.gauge(x + u, y - 51 + abs(u) * 0.15, 24)
    k.cyl(x, y, 62, 58, 61, "gunmetal", 51)
    for q in np.arange(0, 6.28, 0.3):
        k.box(x + math.cos(q) * 61 - 1, y + math.sin(q) * 61 - 1, 61, x + math.cos(q) * 61 + 1, y + math.sin(q) * 61 + 1, 74, "hazard")
    k.cyl(x, y, 62.5, 73, 75, "hazard", 60.5)
    return k


def still():
    """Three splitting columns, ringed with trays."""
    k = Kit(140, 60, 172, 14)
    y = 34
    for x, h, c in ((26, 132, "n_pink"), (68, 150, "n_blue"), (110, 122, "n_grn")):
        k.cyl(x, y, 15, 0, h, "steel2")
        k.blob((x, y, h), (15, 15, 9), "steel2")
        for q in range(16, h - 6, 16):
            k.cyl(x, y, 18, q, q + 3, "gunmetal2", 14)
        k.box(x - 3, y - 17, 20, x + 3, y - 13, h - 14, c)
        z = int(h * 0.6)
        k.cyl(x, y, 24, z, z + 2, "gunmetal", 17)
        for q in np.arange(0, 6.28, 0.6):
            k.box(x + math.cos(q) * 23 - 1, y + math.sin(q) * 23 - 1, z, x + math.cos(q) * 23 + 1, y + math.sin(q) * 23 + 1, z + 10, "hazard")
        k.valve(x, 7, 16, "n_org" if x == 110 else "n_red")
    k.box(12, 8, 0, 126, 14, 10, "gunmetal2")
    k.pipe([(26, y, 144), (68, y, 164), (110, y, 136), (134, y, 134), (134, y, 60)], 3, "copper")
    return k


def over():
    k = Kit(104, 20, 20)
    k.bar((6, 10, 4), (98, 10, 12), 4, "copper")
    for x, z in ((6, 4), (52, 8), (98, 12)):
        k.blob((x, 10, z + 1), (5.6, 5.6, 5.6), "brass")
    return k


def coil():
    k = Kit(36, 36, 88)
    x, y = 18, 18
    k.box(3, 3, 0, 33, 33, 8, "gunmetal2")
    for q in np.arange(0, 31, 0.35):
        k.bar((x + math.cos(q) * 11, y + math.sin(q) * 11, 10 + q * 2.1), (x + math.cos(q + 0.35) * 11, y + math.sin(q + 0.35) * 11, 10 + (q + 0.35) * 2.1), 2.2, "copper")
    k.box(3, 3, 78, 33, 33, 84, "brass")
    for u in (3, 31):
        for v in (3, 31):
            k.box(u, v, 8, u + 2, v + 2, 78, "brass")
    return k


def filt():
    k = Kit(130, 44, 56)
    for i in range(13):
        k.box(30 + i * 6, 6, 12, 34 + i * 6, 38, 44, "ivory" if i % 2 else "blue2")
    k.box(22, 2, 0, 30, 42, 50, "olive")
    k.box(108, 2, 0, 116, 42, 50, "olive")
    k.bar((24, 22, 48), (114, 22, 48), 2.5, "steel")
    k.bar((6, 22, 28), (22, 22, 28), 6, "steel")
    k.bar((116, 20, 30), (128, 20, 30), 4, "steel")
    k.box(32, 4, 0, 108, 40, 8, "brine2")
    return k


def spin():
    k = Kit(148, 60, 46)
    for i, x in enumerate((26, 74, 122)):
        k.cyl(x, 26, 20, 0, 30, "white2")
        k.cyl(x, 26, 21, 24, 30, "teal")
        k.cyl(x, 26, 16, 28, 31, "empty")
        k.cyl(x, 26, 16, 26, 29, "slt")
        for q in np.arange(0, 6.2, 1.05):
            k.box(x + math.cos(q + i) * 8 - 2, 26 + math.sin(q + i) * 8 - 2, 29, x + math.cos(q + i) * 8 + 2, 26 + math.sin(q + i) * 8 + 2, 31, "brine2")
        k.blob((x, 6, 14), (8, 4, 8), "brass")
        k.blob((x, 4, 14), (5.5, 3, 5.5), "brine2")
        k.pipe([(x, 52, 36), (x, 38, 32)], 2.6, "n_pink")
        k.valve(x, 52, 40)
    k.bar((12, 52, 36), (136, 52, 36), 2.6, "n_pink")
    return k


def line():
    """Wet salt goes in at the left; bricks come out at the right."""
    k = Kit(384, 48, 82, 15)
    x0 = 2
    k.box(x0, 8, 12, 382, 38, 18, "gunmetal")
    k.box(x0, 12, 18, 382, 34, 19, "umbra_black")
    for q in (8, 35):
        k.box(x0, q, 14, 382, q + 3, 22, "steel")
    for x in range(8, 380, 46):
        k.box(x, 10, 0, x + 5, 36, 12, "gunmetal2")
    for x in range(10, 44, 9):
        k.heap(x, 23, 8, 5, ("brine2", "slt2", "slt3"), 19)
    k.box(48, 4, 0, 128, 42, 50, "rust")
    k.box(44, 2, 48, 132, 44, 54, "gunmetal2")
    for x in (56, 81, 106):
        k.box(x, 2, 20, x + 14, 5, 38, "emb")
    for x in (68, 108):
        k.cyl(x, 28, 6, 54, 78, "steel2")
    for x in range(136, 166, 9):
        k.heap(x, 23, 8, 6, ("slt", "slt2"), 19)
    k.box(170, 4, 0, 218, 42, 34, "olive")
    k.bar((194, 3, 44), (194, 44, 44), 15, "steel2")
    k.bar((194, 1, 44), (194, 4, 44), 10, "hazard")
    k.gauge(182, 3, 18)
    for x in range(224, 252, 9):
        k.heap(x, 23, 7, 4, ("slt", "slt"), 19)
    for x in (256, 297):
        k.box(x, 4, 0, x + 7, 42, 70, "hazard")
    k.box(252, 2, 62, 308, 44, 80, "teal")
    k.cyl(280, 23, 8, 38, 62, "steel")
    k.box(266, 10, 30, 294, 36, 38, "steel2")
    k.blob((264, 2, 71), (4, 3, 4), "n_grn")
    k.blob((296, 2, 71), (4, 3, 4), "n_red")
    for x in range(312, 378, 15):
        k.one(x, 18, 19, "salt")
    return k


def belt(kind):
    k = Kit(32, 44, 34, 16 if kind == "salt" else 17)
    edge = "steel" if kind == "salt" else "hazard"
    k.box(0, 3, 14, 32, 41, 20, "gunmetal")
    k.box(0, 7, 20, 32, 37, 21, "umbra_black")
    for q in (3, 38):
        k.box(0, q, 16, 32, q + 3, 25, edge)
    k.box(13, 5, 0, 19, 39, 14, "gunmetal2")
    for x in (2, 18):
        for y in (10, 23):
            if k.r.random() < 0.9:
                k.one(x, y, 21, kind)
    return k


def sort():
    k = Kit(200, 42, 40, 18)
    z = k.table(2, 2, 198, 40, "steel2", 22)
    k.box(6, 19, z, 194, 22, z + 1, "teal")
    for i in range(4):
        x = 8 + i * 48
        if i % 2:
            k.box(x, 6, z, x + 38, 36, z + 3, "steel")
            k.box(x + 2, 8, z + 2, x + 36, 34, z + 4, "slt2")
            for u, v in zip(k.r.uniform(x + 3, x + 32, 50), k.r.uniform(9, 31, 50)):
                k.box(u, v, z + 4, u + 3, v + 2, z + 5 + int(k.r.integers(0, 4)), "slt")
        else:
            k.heap(x + 19, 20, 19, 13, ("slt", "slt2", "slt"), z)
    return k


def weigh():
    k = Kit(200, 42, 42, 19)
    z = k.table(2, 2, 198, 40, "steel2", 22)
    k.box(6, 19, z, 194, 22, z + 1, "teal")
    for i in range(4):
        x = 8 + i * 48
        k.box(x + 4, 8, z, x + 32, 32, z + 8, "gunmetal2")
        k.box(x + 6, 10, z + 8, x + 30, 30, z + 10, "steel")
        k.box(x + 10, 7, z + 2, x + 26, 8, z + 6, "n_red")
        if i % 2:
            k.one(x + 12, 15, z + 10, "salt")
        else:
            k.heap(x + 18, 20, 9, 6, ("slt", "slt2"), z + 9)
    return k


def bricks():
    k = Kit(104, 34, 96, 20)
    for x in (2, 94):
        k.box(x, 2, 0, x + 4, 32, 92, "steel")
    for z in (4, 34, 64):
        k.box(2, 2, z, 98, 32, z + 3, "steel2")
        for i in range(6):
            for n in range(3 - int(k.r.random() < 0.35)):
                for v in (0, 11):
                    k.one(8 + i * 14.5, 6 + v, z + 3 + n * 7, "salt")
    return k


def crucible():
    k = Kit(212, 212, 118, 21)
    x, y = 106, 106
    k.cyl(x, y, 103, 0, 40, "gunmetal2")
    k.cyl(x, y, 95, 40, 112, "gunmetal")
    for q in (42, 104):
        k.cyl(x, y, 98, q, q + 7, "hazard", 91)
    k.cyl(x, y, 87, 96, 113, "empty")
    k.cyl(x, y, 87, 94, 98, "fire_yellow")
    d = np.hypot(k.X - x, k.Y - y) < 86
    w = np.sin(k.X / 11 + np.sin(k.Y / 13) * 2) + np.sin(k.Y / 9 + k.X / 23)
    k.g[d & (np.abs(w) < 0.07), 97] = S.M["pow3"]
    for a in np.arange(0, 6.28, 0.392):
        u, v = x + math.cos(a) * 98, y + math.sin(a) * 98
        k.box(u - 5, v - 5, 0, u + 6, v + 6, 112, "gunmetal2")
        k.blob((u, v, 76), (4, 4, 4), "n_org")
    for u in (-52, 0, 52):
        v = y - math.sqrt(103 ** 2 - u * u)
        k.box(x + u - 15, v - 3, 8, x + u + 16, v + 8, 34, "umbra_black2")
        k.box(x + u - 11, v - 3, 11, x + u + 12, v, 30, "emb")
        for q in (4, 12):
            k.box(x + u - 11 + q, v - 4, 9, x + u - 8 + q, v - 2, 32, "gunmetal2")
    k.bar((x, y, 98), (x, y, 116), 6, "steel")
    k.box(x - 70, y - 4, 99, x + 70, y + 4, 106, "steel2")
    return k


def press():
    k = Kit(110, 76, 142, 22)
    for q in (6, 88):
        k.box(q, 8, 0, q + 14, 70, 124, "hazard")
    k.box(0, 4, 108, 108, 74, 140, "olive")
    k.box(0, 3, 112, 108, 5, 116, "hazard")
    k.cyl(54, 38, 15, 58, 110, "steel2")
    k.box(18, 14, 46, 90, 64, 58, "steel")
    k.box(12, 8, 0, 96, 68, 24, "gunmetal2")
    k.box(22, 16, 24, 86, 60, 28, "emb")
    for i in range(4):
        k.one(24 + i * 15, 8, 24, "tins")
    k.blob((24, 3, 126), (6, 4, 6), "ivory")
    k.blob((84, 3, 126), (5, 4, 5), "n_red")
    return k


def filler():
    k = Kit(60, 60, 100, 23)
    k.box(4, 4, 24, 54, 56, 70, "olive")
    k.box(8, 3, 32, 50, 5, 60, "umbra_black2")
    k.box(12, 2, 36, 46, 4, 48, "n_org")
    k.box(2, 2, 66, 56, 58, 72, "hazard")
    k.cyl(29, 30, 8, 72, 96, "steel")
    for x in (4, 48):
        for y in (4, 50):
            k.box(x, y, 0, x + 6, y + 6, 24, "gunmetal2")
    return k


def powder():
    k = Kit(208, 120, 64, 24)
    p = ("pow", "pow2", "pow3")
    k.heap(120, 64, 70, 56, p)
    k.heap(52, 48, 50, 34, p)
    k.heap(158, 40, 46, 36, p)
    k.bar((34, 14, 20), (22, 6, 58), 1.6, "wood_warm2")
    k.blob((36, 17, 14), (7, 3, 8), "steel2")
    return k


def small_heap():
    k = Kit(92, 72, 42, 25)
    k.heap(46, 36, 42, 34, ("pow", "pow2", "pow3"))
    return k


# ------------------------------------------------------------- where they sit


def rug(a, b, c):
    k = Kit(332, 196, 4)
    k.box(0, 4, 0, 332, 196, 1, b)
    k.box(4, 8, 0, 328, 192, 1, a)
    k.box(10, 14, 0, 322, 186, 1, c)
    k.box(13, 17, 0, 319, 183, 1, a)
    q = np.abs(k.X - 166) / (332 * 0.32) + np.abs(k.Y - 100) / (192 * 0.36)
    for e, m in ((1, c), (0.86, b), (0.74, a)):
        k.g[q < e, 0] = S.M[m]
    for x in range(0, 332, 4):
        k.box(x, 0, 0, x + 2, 4, 1, b)
    return k


def seat(k, x0, x1, a, b, y=3):
    k.box(x0, y, 0, x1, y + 46, 6, "bark")
    n = max(1, round((x1 - x0) / 46))
    w = (x1 - x0) / n
    for i in range(n):
        c = x0 + w * (i + 0.5)
        k.blob((c, y + 17, 11), (w / 2 - 0.5, 18, 7), (b, a, b), pw=4)
        k.blob((c, y + 38, 28), (w / 2 - 0.5, 9, 19), (a, b, a), pw=4)
        for u in (-0.5, 0, 0.5):
            for v in (20, 32):
                k.blob((c + u * w * 0.6, y + 29, v + (4 if u else 0)), (1.5, 1.5, 1.5), "brass")
    for x in (x0 - 4, x1 + 4):
        k.blob((x, y + 22, 15), (8, 24, 15), (a, b, a), pw=3)
        k.blob((x, y, 22), (5, 3, 5), "brass")


def couch(a, b):
    k = Kit(126, 54, 50)
    seat(k, 13, 113, a, b)
    return k


def throne():
    k = Kit(74, 56, 76)
    seat(k, 13, 61, "ox", "ox2")
    k.box(9, 43, 0, 65, 51, 62, "bark")
    k.box(13, 41, 30, 61, 45, 58, "ox2")
    for u in (9, 60):
        k.box(u, 41, 58, u + 5, 51, 72, "brass")
    return k


def hookah(liq):
    k = Kit(36, 36, 86)
    x = y = 18
    q = 1.15
    k.blob((x, y, 13 * q), (13 * q,) * 3, "glassy")
    k.blob((x, y, 10 * q), (14 * q, 14 * q, 9 * q), liq)
    k.cyl(x, y, 9 * q, 0, 3, "brass")
    k.cyl(x, y, 2 * q, 22 * q, 62 * q, "brass")
    for h, r in ((26, 5), (36, 4), (46, 5), (56, 8)):
        k.blob((x, y, h * q), (r * q, r * q, 2.4 * q), "gold2")
    k.blob((x, y, 64 * q), (8 * q, 8 * q, 5 * q), "ox2")
    k.blob((x, y, 68 * q), (6 * q, 6 * q, 3 * q), "emb")
    return k


def spread(kind, top="bark"):
    """Packages, a heap on a mirror, cash, a gun, a cigar going, bottles."""
    k = Kit(128, 52, 46, 30)
    r = k.r
    t = k.table(2, 2, 126, 50, top, 16, "brass")
    k.box(2, 2, t - 3, 126, 3, t, "brass")
    for x0 in (7, 84):
        for i in range(3):
            for j in range(2):
                for n in range(5 - int(r.integers(0, 3))):
                    a, b, c = x0 + i * 13, 28 + j * 10, t + n * 4
                    k.box(a, b, c, a + 12, b + 8, c + 3, "grn2" if (i + j + n) % 2 else "leaf2")
                    k.box(a + 5, b, c, a + 7, b + 8, c + 4, "ivory2")
    k.box(38, 7, t, 82, 28, t + 1, "steel")
    c = KIND[kind]
    k.blob((54, 19, t + 1), (13, 8, 8), c, rough=0.2)
    for i in range(3):
        k.box(70 + i * 4, 10, t + 1, 72 + i * 4, 23, t + 2, c[0])
    x, y = 88, 10
    k.box(x, y, t, x + 22, y + 3, t + 3, "gunmetal2")
    k.box(x + 22, y, t + 1, x + 32, y + 2, t + 3, "steel")
    k.box(x + 4, y - 6, t, x + 8, y, t + 3, "gunmetal")
    k.box(x - 8, y - 1, t, x, y + 3, t + 3, "wood_warm2")
    k.one(6, 6, t, kind)
    k.one(20, 6, t, kind)
    k.one(12, 6, t + 6, kind)
    k.cyl(74, 38, 5, t, t + 3, "steel")
    k.bar((72, 38, t + 4), (79, 36, t + 5), 1, "ivory")
    k.blob((80, 36, t + 5), (1.5, 1.5, 1.5), "emb")
    for i, q in enumerate(("lamp_amber", "grn2", "ox2")):
        k.cyl(50 + i * 7, 42, 2.6, t, t + 11, q)
        k.cyl(50 + i * 7, 42, 1.2, t + 11, t + 16, q)
    return k


def guns():
    k = Kit(132, 14, 72)
    x, y, z, w, h = 6, 8, 4, 120, 62
    k.box(x, y, z, x + w, y + 5, z + h, "gunmetal2")
    k.box(x - 3, y - 1, z - 3, x + w + 3, y + 5, z, "brass")
    k.box(x - 3, y - 1, z + h, x + w + 3, y + 5, z + h + 3, "brass")
    for r in range(3):
        for c in range(2):
            a = x + 8 + c * (w / 2)
            q = z + 10 + r * (h / 3 - 1)
            n = w / 2 - 16
            k.box(a + n * 0.25, y - 3, q + 3, a + n, y, q + 6, "steel2")
            k.box(a, y - 3, q, a + n * 0.55, y, q + 7, "umbra_black2")
            k.box(a + n * 0.3, y - 3, q - 6, a + n * 0.38, y, q, "umbra_black2")
            k.box(a - 2, y - 3, q - 3, a + 7, y, q + 5, "wood_warm2" if (r + c) % 2 else "olive")
            k.box(a + n * 0.45, y - 3, q - 7, a + n * 0.52, y, q, "gunmetal")
            k.box(a + n * 0.3, y - 3, q + 7, a + n * 0.5, y, q + 9, "n_red" if r == 1 else "gunmetal")
    return k


LEAF = [(0, -26), (0, -6), (-20, -14), (-12, -4), (-34, 2), (-14, 6), (-24, 24), (-6, 14), (0, 38), (6, 14), (24, 24), (14, 6), (34, 2), (12, -4), (20, -14), (0, -6)]
SKULL = [(-10, -20), (-10, -8), (-22, 0), (-24, 20), (-12, 34), (12, 34), (24, 20), (22, 0), (10, -8), (10, -20)]


def neon(k, pts, m, x, z, r=1.8, close=False):
    p = [(x + a, 4, z + b) for a, b in pts]
    for a, b in zip(p, p[1:] + p[:1] if close else p[1:]):
        k.bar(a, b, r, m)


def skull(m):
    k = Kit(56, 10, 64)
    k.box(26, 6, 10, 30, 10, 50, "gunmetal")
    neon(k, SKULL, m, 28, 24, close=True)
    for u in (-10, 10):
        neon(k, [(u - 4, 6), (u - 4, 14), (u + 4, 14), (u + 4, 6)], m, 28, 24, 1.4, True)
    neon(k, [(-3, -4), (0, 2), (3, -4)], m, 28, 24, 1.2)
    for u in (-4, 4):
        neon(k, [(u, -20), (u, -12)], m, 28, 24, 1.2)
    return k


def leaf():
    k = Kit(76, 10, 72)
    k.box(36, 6, 10, 40, 10, 50, "gunmetal")
    neon(k, LEAF, "n_grn", 38, 29)
    return k


def window():
    """Half of the bridge's window: the stars, and the planet the wreck fell round."""
    w, h = 384, 84
    k = Kit(w, 14, h, 33)
    k.box(0, 8, 8, w, 10, h - 6, "umbra_black")
    xx, zz = np.meshgrid(np.arange(w), np.arange(8, h - 6), indexing="ij")
    n = np.sin(xx / 41 + zz / 23) + np.sin(xx / 17 - zz / 31) * 0.6
    q = k.g[:, 8, 8:h - 6]
    q[n > 0.9] = S.M["night"]
    for i in range(90):
        x, z = int(k.r.uniform(2, w - 4)), int(k.r.uniform(10, h - 10))
        q[x:x + (3 if k.r.random() < 0.25 else 2), z - 8:z - 6] = S.M["slt"]
    d = np.hypot(xx - 280, zz - 34)
    q[d < 60] = S.M["rust"]
    q[(d < 60) & (np.sin(zz / 4.2 + np.sin(xx / 19) * 1.4) > 0.15)] = S.M["ochre2"]
    k.g[:, 7, 8:h - 6] = 0
    for x in range(0, w + 1, 96):
        k.box(x - 5, 2, 2, x + 6, 14, h, "rust")
    k.box(0, 2, 0, w, 14, 8, "rust")
    k.box(0, 2, h - 6, w, 14, h, "rust")
    return k


# --------------------------------------------------- walls, floors and doors


LOOK = {"hull": ("steel2", "gunmetal2", "steel", "rust"), "clean": ("slt2", "steel2", "white2", "teal"), "works": ("rust", "gunmetal2", "steel2", "hazard")}


def face(kind):
    """The wall you look at, three tiles of it: long panels, pipes, a vent."""
    a, rib, pale, trim = LOOK[kind]
    k = Kit(96, 40, 60, 50 + len(kind))
    k.box(0, 6, 0, 96, 36, 46, a)
    k.box(0, 4, 0, 96, 36, 5, rib)                      # the skirting
    k.box(0, 5, 5, 96, 6, 6, trim)
    k.box(0, 4, 40, 96, 36, 46, rib)
    for x in (0, 58):                                   # posts, not evenly spaced
        k.box(x, 3, 0, x + 7, 8, 46, rib)
        k.box(x + 1, 2, 0, x + 2, 4, 44, pale)
    k.box(12, 5, 11, 53, 6, 12, rib)                    # a panel's edge
    k.box(12, 5, 34, 53, 6, 35, rib)
    for x in (14, 50):
        for z in (14, 31):
            k.box(x, 5, z, x + 2, 6, z + 2, pale)
    for z in range(12, 26, 3):                          # the vent
        k.box(70, 5, z, 90, 6, z + 1, "umbra_black")
    k.box(68, 5, 10, 92, 6, 11, pale)
    k.box(68, 5, 27, 92, 6, 28, pale)
    for z, r, m in ((37, 2.2, "steel"), (32, 1.4, trim)):
        k.bar((-4, 4, z), (100, 4, z), r, m)
    for i in range(26):                                 # wear
        x, z = int(k.r.integers(8, 90)), int(k.r.integers(6, 34))
        k.g[x:x + int(k.r.integers(1, 5)), 6, z] = S.M[rib if i % 3 else pale]
    k.g[:, 16:] = 0
    return k


def beam(kind, w, d, high):
    """A wall seen from above: its coloured edge, and nothing behind it."""
    k = Kit(w, d, high + 4)
    k.box(0, 0, 0, w, d, high, LOOK[kind][1])
    k.box(0, 0, high, w, d, high + 3, LOOK[kind][3])
    if d > w or high > 20:                              # and its end, down to the floor
        k.box(0, 0, 0, w, 1, high, LOOK[kind][3])
    return k


def crag(n, w, d, high, rows):
    """Boulders piled up: they lap over the next pile's, so no tile shows."""
    k = Kit(w, d, high + 14, 70 + n * 7 + high)
    for j in range(rows):
        z = high * (j + 0.2) / rows
        for i in range(3 if rows > 1 else 2):
            r = k.r.uniform(7, 15)
            x = w * (0.22 + 0.28 * i if rows > 1 else 0.32 + 0.36 * i) + k.r.uniform(-4, 4) + (4 if j % 2 else -3)
            y = d * (0.42 + 0.14 * j) + k.r.uniform(-3, 3)
            x, y = min(max(x, r), w - r), min(max(y, r * 0.8), d - r * 0.8)
            c = ("rock1", "rock4", "bark", "rock2", "rust")[int(k.r.integers(5))]
            k.blob((x, y, z), (r, r * k.r.uniform(0.7, 0.85), r * k.r.uniform(0.7, 0.95)), ("rock2", c, "rock2"), rough=0.12, sc=7, pw=2.4)
    k.g[:, :, high + 12:] = 0
    return k


def tile(a, b, line, n=26):
    k = Kit(34, 34, 4, n)
    k.box(1, 1, 0, 33, 33, 3, a)
    for i in range(int(n)):
        x, y = k.r.integers(2, 29), k.r.integers(2, 31)
        k.box(x, y, 2, x + int(k.r.integers(1, 4)), y + 1, 3, b)
    k.box(32, 1, 2, 33, 33, 3, line)
    k.box(1, 32, 2, 33, 33, 3, line)
    return k


def boards():
    k = Kit(34, 34, 4, 5)
    k.box(1, 1, 0, 33, 33, 3, "ox")
    for y in range(1, 33, 8):
        k.box(1, y, 2, 33, y + 1, 3, "umbra_black2")
    return k


def door():
    """The bosses' own door: two leaves in red leather, studded."""
    k = Kit(100, 16, 64)
    k.box(2, 4, 0, 98, 12, 56, "bark")
    for x0 in (6, 51):
        k.box(x0, 3, 3, x0 + 43, 5, 53, "ox2")
        for x in range(x0 + 5, x0 + 42, 11):
            for z in range(8, 52, 11):
                k.blob((x, 3, z), (1.8, 1.6, 1.8), "gold2")
    k.box(2, 2, 53, 98, 13, 60, "brass")
    k.box(47, 2, 22, 53, 4, 34, "gold2")
    k.box(44, 1, 55, 56, 3, 58, "n_red")
    return k


def cage(part):
    """A prisoner's cage in two halves, so that they stand between them:
    back (floor, bedroll, bars behind) and front (bars, roof frame, lock)."""
    k = Kit(88, 60, 66, 23)
    y = 53 if part == "back" else 3
    if part == "back":
        k.box(1, 1, 0, 87, 59, 3, "gunmetal2")
        k.box(4, 4, 2, 84, 56, 4, "steel2")
        for x in range(12, 84, 12):
            k.box(x, 4, 3, x + 1, 56, 4, "gunmetal")
        k.box(8, 32, 4, 34, 50, 8, "olive2")
        k.box(8, 32, 8, 15, 50, 10, "ivory2")
        k.cyl(72, 44, 5, 4, 13, "rust")
        k.cyl(72, 44, 3.6, 12, 13, "umbra_black2")
    else:
        for q in (3, 53):                             # the frame overhead
            k.box(1, q, 60, 87, q + 4, 64, "rust")
        for q in (1, 42, 83):
            k.box(q, 3, 60, q + 4, 57, 64, "rust")
    for x in (1, 83):
        k.box(x, y, 0, x + 4, y + 4, 60, "gunmetal2")
    for x in ([11, 20, 68, 77] if part == "open" else range(11, 80, 9)):
        k.bar((x, y + 2, 3), (x, y + 2, 60), 1.0, "rust")
    if part == "open":                                # the gate, swung out flat against the bars
        for x in (27, 60):
            k.box(x, y, 3, x + 3, y + 4, 60, "steel2")
    elif part == "front":
        for x in (27, 60):
            k.box(x, y, 3, x + 3, y + 4, 60, "steel2")
        k.box(27, y, 26, 63, y + 3, 29, "steel2")
        k.box(53, y - 3, 21, 61, y, 31, "brass")
        k.box(56, y - 4, 24, 58, y - 2, 28, "umbra_black2")
    return k


def turned(k):
    """The same, seen from its side."""
    o = Kit(k.d, k.w, k.h)
    o.g[:] = np.transpose(k.g, (1, 0, 2))
    return o


MODELS = {
    "bed": (bed, 0), "terrace": (terrace, 0), "tube": (tube, 0), "mother": (mother, 3), "hang": (hang, 0), "cart": (cart, 0),
    "rack": (rack, 2), "column": (column, 0), "trim": (trim, 0), "feed": (feed, 0),
    "hopper": (hopper, 0), "tank": (tank, 0), "reactor": (reactor, 2), "still": (still, 2), "over": (over, 0), "coil": (coil, 0), "filter": (filt, 0),
    "spin": (spin, 2), "line": (line, 4), "belt_salt": (lambda: belt("salt"), 0), "belt_tins": (lambda: belt("tins"), 0),
    "sort": (sort, 0), "weigh": (weigh, 0), "bricks": (bricks, 0),
    "crucible": (crucible, 2), "press": (press, 0), "filler": (filler, 0), "powder": (powder, 2), "heap": (small_heap, 0),
    "rug_red": (lambda: rug("ox2", "gold2", "rug3"), 0), "rug_vel": (lambda: rug("vel", "gold2", "rug3"), 0),
    "couch_vel": (lambda: couch("vel", "vel2"), 0), "couch_ivory": (lambda: couch("ivory", "ivory2"), 0), "couch_ochre": (lambda: couch("ochre2", "ochre"), 0),
    "throne": (throne, 0), "hookah_green": (lambda: hookah("n_grn"), 0), "hookah_blue": (lambda: hookah("n_blue"), 0),
    "hookah_amber": (lambda: hookah("n_org"), 0), "hookah_pink": (lambda: hookah("n_pink"), 0),
    "spread_moss": (lambda: spread("moss"), 0), "spread_salt": (lambda: spread("salt", "ivory"), 0), "spread_tins": (lambda: spread("tins"), 0),
    "guns": (guns, 0), "skull_pink": (lambda: skull("n_pink"), 0), "skull_red": (lambda: skull("n_red"), 0), "leaf": (leaf, 0),
    "window": (window, 4), "door": (door, 0), "door_side": (lambda: turned(door()), 0), "boards": (boards, 0),
    "cage_back": (lambda: cage("back"), 0), "cage": (lambda: cage("front"), 0), "cage_open": (lambda: cage("open"), 0),
}
for _k in LOOK:
    MODELS["face_" + _k] = (lambda k=_k: face(k), 3)
    for _j in (1, 2, 4):                                # in lengths: a long wall is a few girders
        MODELS["beam_%s_h%d" % (_k, _j)] = (lambda k=_k, j=_j: beam(k, 32 * j, 12, 12), 0)
    for _n, _z in (("", 46), ("_low", 12)):
        for _j in (1, 2, 4):
            MODELS["beam_%s_v%d%s" % (_k, _j, _n)] = (lambda k=_k, z=_z, j=_j: beam(k, 12, 32 * j, z), 0)
        MODELS["beam_%s_c%s" % (_k, _n)] = (lambda k=_k, z=_z: beam(k, 12, 12, z), 0)
for _k in range(4):
    MODELS["crag_%d" % _k] = (lambda k=_k: crag(k, 60, 44, 38, 3), 0)
    MODELS["crag_side_%d" % _k] = (lambda k=_k: crag(k, 52, 44, 24, 2), 0)
    MODELS["crag_low_%d" % _k] = (lambda k=_k: crag(k, 48, 34, 6, 1), 0)
for _k, _t in {"hull": ("gunmetal2", "steel2", "gunmetal", "rust"), "clean": ("hdeck3", "hdeck2", "gunmetal2", "slt2"), "works": ("gunmetal2", "umbra_black2", "gunmetal", "pow2"), "white": ("slt2", "white2", "steel", "steel")}.items():
    for _i in range(2):
        MODELS["floor_%s_%d" % (_k, _i)] = (lambda t=_t, i=_i: tile(t[i], t[3], t[2], 3 + i * 2), 0)


def main():
    want = sys.argv[1:]
    for n, (fn, cut) in MODELS.items():
        if want and not any(n.startswith(w) for w in want):
            continue
        m = fn().model()
        n = "vx_lab_" + n
        if cut:
            while m.sx % (cut * 2):                       # an even strip each
                m.g = np.pad(m.g, ((0, 1), (0, 0), (0, 0)))
                m.sx += 1
            strips(m, n, cut)
        else:
            m.export(n, blend=False, preview=False)
            print("%-24s %dx%dx%d" % (n, m.sx, m.sy, m.sz))


if __name__ == "__main__":
    main()
