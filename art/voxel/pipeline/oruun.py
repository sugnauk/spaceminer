"""Galaxy at Large: THE ORUUN QUARTER (stations/oruun_quarter.gd). Homes,
kitchen, workshop and the Great Chime of the district the Oruun keep inside
a human station. Its floors, walls and railings are the hall's own, in the
_oruun look (interior.py REGION_KITS, depth.py STYLES).

Run from the repo root:
    python3 art/voxel/pipeline/oruun.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y =
NORTH, z = up; the camera sees top and SOUTH (-y) faces. Shapes: shells and
arches, never boxes; every roof carries the three swept lobes of an Oruun
crest; light is gold, low and always round.

| Model | Size | What |
|---|---|---|
| vx_or_home, _v2, _v3 | 92x52x57 | a family's house front: door, round windows, crest roof |
| vx_or_alcove | 92x14x50 | the back of an open room: arches, crest, light |
| vx_or_kitchen | 112x24x50 | stove, shelves and a striped awning |
| vx_or_counter | 112x14x15 | serving counter; dishes lie at COUNTER_BED |
| vx_or_workbench | 100x24x30 | tuning forks, a cutter in its clamp, drawers |
| vx_or_resonator | 44x24x56 | a humming ring with a light held in it |
| vx_or_plinth | 16x14x10 | what the Oruun make, on show |
| vx_or_basin | 176x112x8 | the Great Chime's pool |
| vx_or_chime | 64x40x100 | the Great Chime: two tines and the note between them |
| vx_or_lantern, _v2 | 22x12x40 | lantern post |
| vx_or_reeds, _v2 | 30x16x30 | planter of singing reeds |
| vx_or_moss, _v2, _v3 | 16x16x7 | garden ground |
| vx_or_cushion, _v2 | 12x12x5 | floor cushion |
| vx_or_table | 24x18x9 | low table with a bowl of light |
| vx_or_banner, _v2 | 14x4x44 | hanging cloth with a line of written music |
| vx_or_desk | 60x20x22 | the envoy's desk |
| vx_or_glimmer, _cutter, _chorus | fine | their technology, as models on show |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
COUNTER_BED = 13
STRIPE = ("oru_indigo", "oru_lilac")


class B:
    """A grid with centred coordinates and the few shapes this kit uses."""

    def __init__(self, sx, sy, sz, fine=None):
        self.m = V.Model(sx, sy, sz)
        if fine:
            self.m.extra["fine"] = fine
        x, y, z = self.m._grid()
        self.x, self.y, self.z = np.broadcast_arrays(x, y, z)

    def put(self, sel, mat, only=None):
        if only == "solid":
            sel = sel & (self.m.g != 0)
        elif only == "empty":
            sel = sel & (self.m.g == 0)
        self.m.g[np.broadcast_to(sel, self.m.g.shape)] = M[mat] if mat else 0

    def box(self, x0, x1, y0, y1, z0, z1):
        return (self.x > x0) & (self.x < x1) & (self.y > y0) & (self.y < y1) & (self.z > z0) & (self.z < z1)

    def ball(self, c, r):
        r = (r, r, r) if np.isscalar(r) else r
        return ((self.x - c[0]) / r[0]) ** 2 + ((self.y - c[1]) / r[1]) ** 2 + ((self.z - c[2]) / r[2]) ** 2 <= 1.0

    def drum(self, cx, cy, r, z0, z1, ry=None):
        return (np.hypot((self.x - cx) / r, (self.y - cy) / (ry or r)) < 1) & (self.z > z0) & (self.z < z1)

    def rod(self, pts, r, r1=None):
        r1 = r if r1 is None else r1
        s = np.zeros(self.m.g.shape, bool)
        n = len(pts) - 1
        for i in range(n):
            a, b = np.array(pts[i], float), np.array(pts[i + 1], float)
            d = b - a
            t = np.clip(((self.x - a[0]) * d[0] + (self.y - a[1]) * d[1] + (self.z - a[2]) * d[2]) / max(d @ d, 1e-6), 0, 1)
            q = (self.x - a[0] - d[0] * t) ** 2 + (self.y - a[1] - d[1] * t) ** 2 + (self.z - a[2] - d[2] * t) ** 2
            s |= q <= (r + (r1 - r) * (i + t) / n) ** 2
        return s

    def disc_xz(self, cx, cz, r, y0, y1, r0=0.0):
        d = np.hypot(self.x - cx, self.z - cz)
        return (d < r) & (d >= r0) & (self.y > y0) & (self.y < y1)

    def arch(self, cx, w, h, y0, y1):
        """A round-headed opening w wide and h tall."""
        r = w / 2.0
        a = (np.abs(self.x - cx) < r) & (self.z < h - r)
        return (a | ((np.hypot(self.x - cx, self.z - (h - r)) < r) & (self.z >= h - r))) & (self.y > y0) & (self.y < y1)

    def crest(self, x, y, z, s, skin, tip, lean=1.0):
        """Three lobes swept back (north) from a point on a roof."""
        paths = [([(0, 0, 0), (0, 6, 9), (0, 14, 15), (0, 21, 16)], 5.0, 1.4)]
        for k in (-1, 1):
            paths.append(([(6 * k, 0, -1), (9 * k, 6, 5), (12 * k, 12, 8)], 3.4, 1.1))
        for p, r, r1 in paths:
            p = [(x + a * s, y + b * s * lean, z + c * s) for a, b, c in p]
            c = self.rod(p, r * s, r1 * s)
            self.put(c, skin)
            e = p[-1]
            self.put(c & (((self.x - e[0]) ** 2 + (self.y - e[1]) ** 2 + (self.z - e[2]) ** 2) < (7.5 * s) ** 2), tip)

    def lantern(self, x, y, z, r=2.6):
        """A paper globe with gold caps, hanging at z."""
        self.put(self.ball((x, y, z), r), "oru_glow")
        self.put(self.ball((x, y, z), r) & (np.floor(self.z - z) % 3 == 1), "oru_glow2")
        self.put(self.ball((x, y, z), r) & (np.abs(self.z - z) > r - 0.9), "gold")

    def done(self, seed=1, dapple=0.1, light=0.5):
        return KR.finish(self.m, seed=seed, dapple=dapple, light=light, livery=0.0, shade=0.3,
                         keep=("gold", "oru_glow", "oru_glow2", "fire_white", "fabric_oat", "oru_orchid"), bump=0.0)


def score(b, x0, z1, n, seed, mat, y0, y1, step=3):
    """A line of Oruun writing: notes hung at different heights on a thread."""
    rnd = random.Random(seed)
    z = z1
    for k in range(n):
        z = z1 - k * step
        w = rnd.choice((1, 2, 3))
        o = rnd.choice((-2, -1, 0, 1, 2))
        b.put(b.box(x0 + o - w / 2.0 - 0.1, x0 + o + w / 2.0 + 0.1, y0, y1, z - 1, z), mat, "solid")


# ================================================================== homes


def home(v):
    b = B(92, 52, 57)
    x, y, z = b.x, b.y, b.z
    skin, shade, tip = (("oru_plum", "oru_plum2", "gold"), ("fabric_oat", "fabric_oat2", "oru_orchid"),
                        ("oru_indigo", "oru_indigo2", "oru_pale"))[v]
    trim = "gold" if v != 1 else "oru_plum"
    # a shell: round shouldered in plan and closing in over the top
    t = np.clip(z / 40.0, 0, 1)
    hx = 44.0 * np.sqrt(np.clip(1 - (t * 0.93) ** 3.2, 0.0, 1))
    hy = 20.0 * np.sqrt(np.clip(1 - (t * 0.9) ** 3.6, 0.0, 1))
    shell = ((np.abs(x) / (hx + .01)) ** 4 + (np.abs(y - 2) / (hy + .01)) ** 4 < 1) & (z < 40)
    b.put(shell, skin)
    b.put(shell & (np.abs(np.mod(x + 11, 22) - 11) < 0.9) & (np.abs(x) < 40), shade)            # ribs of the shell
    b.put(shell & (z < 3), "oru_plum3")
    b.put(shell & (np.abs(z - 27.5) < 0.9), trim)
    front = -18.2
    # the door: an arch set deep, warm inside, two leaves
    dx = (-17.0, 15.0, 0.0)[v]
    b.put(b.arch(dx, 21, 29, front - 3, front + 5), trim, "solid")
    b.put(b.arch(dx, 21, 29, front - 3, front - 1) & (z > 0), trim)
    b.put(b.arch(dx, 17, 26, -30, front + 3), 0)
    b.put(b.arch(dx, 17, 26, front + 3, front + 6), "oru_plum3" if v != 2 else "oru_plum")
    b.put(b.arch(dx, 17, 26, front + 3, front + 4) & (np.abs(x - dx) < 0.9), "gold")
    b.put(b.disc_xz(dx, 17, 4.2, front + 2, front + 4), "gold")
    b.put(b.disc_xz(dx, 17, 3.0, front + 1.5, front + 4), "oru_glow")
    b.put(b.box(dx - 10, dx + 10, front - 7, front + 3, 0, 1.2), "oru_stone3")                   # step
    b.put(b.box(dx - 6, dx + 6, front - 6, front - 1, 1, 2), "oru_orchid")                       # mat
    # round windows, lit, with a sill of reeds
    for k, wx in enumerate(((14.0, 32.0), (-12.0, -31.0), (-28.0, 28.0))[v]):
        r = 7.2 if k == 0 or v == 2 else 5.4
        b.put(b.disc_xz(wx, 18, r + 1.6, front - 2, front + 3), trim)
        b.put(b.disc_xz(wx, 18, r, front - 3, front + 1), 0)
        b.put(b.disc_xz(wx, 18, r, front + 1, front + 3), "oru_glow2")
        b.put(b.disc_xz(wx, 18, r * 0.62, front + 1, front + 3), "oru_glow")
        b.put(b.disc_xz(wx, 18, r, front, front + 1.2) & ((np.abs(x - wx) < 0.6) | (np.abs(z - 18) < 0.6)), trim)
        b.put(b.box(wx - r, wx + r, front - 5, front, 6, 9), "oru_stone2")
        rnd = random.Random(v * 7 + k)
        for q in np.arange(wx - r + 1, wx + r, 1.6):
            b.put(b.rod([(q, front - 2.5, 9), (q + rnd.uniform(-1, 1), front - 3, 11 + rnd.uniform(0, 5))], 0.8, 0.6),
                  rnd.choice(("oru_lilac", "oru_orchid", "leaf2", "leaf3")))
    # crest over the house, and lamps under the eaves
    b.crest(0, -6, 37, (1.0, 0.9, 1.05)[v], skin if v != 1 else "oru_lilac", tip)
    for lx in (dx - 13, dx + 13):
        b.put(b.box(lx - 0.6, lx + 0.6, front - 4, front + 3, 27, 28), "gold")
        b.put(b.box(lx - 0.5, lx + 0.5, front - 4, front - 3, 24, 28), "gold")
        b.lantern(lx, front - 3.5, 22, 2.7)
    return b.done(seed=11 + v, dapple=0.06)


def alcove():
    b = B(92, 14, 50)
    x, y, z = b.x, b.y, b.z
    wall = (np.abs(x) < 45) & (y > 0) & (y < 6) & (z < 36 - (np.abs(x) / 45.0) ** 4 * 8)
    b.put(wall, "oru_plum2")
    b.put(wall & (z < 3), "oru_plum3")
    for cx in (-29, 0, 29):
        w, h = (24, 32) if cx == 0 else (22, 27)
        b.put(b.arch(cx, w + 4, h + 2, -2, 6), "gold")
        b.put(b.arch(cx, w, h, -3, 2), 0)
        b.put(b.arch(cx, w, h, 2, 4), "oru_indigo2")
        for k in range(3):
            b.put(b.disc_xz(cx, h * 0.55, 7.5 - k * 2.6, 1, 3, r0=6.6 - k * 2.6), "oru_glow2" if k else "oru_glow")
        b.put(b.disc_xz(cx, h * 0.55, 1.2, 1, 3), "oru_glow")
    for px in (-44, -14.5, 14.5, 44):
        b.put(b.drum(px, -0.5, 2.2, 0, 32), "oru_plum")
        b.put(b.drum(px, -0.5, 3.0, 0, 2) | b.drum(px, -0.5, 2.8, 30, 32), "gold")
        b.lantern(px, -1, 34.6, 2.6)
    b.crest(0, 1, 36, 0.72, "oru_plum", "gold", lean=0.25)
    return b.done(seed=4, dapple=0.08)


# ================================================================ kitchen


def kitchen():
    b = B(112, 24, 50)
    x, y, z = b.x, b.y, b.z
    b.put(b.box(-55, 55, 4, 10, 0, 34), "oru_plum2")
    b.put(b.box(-55, 55, 3, 5, 0, 13), "oru_plum")                                               # lower cupboards
    b.put(b.box(-55, 55, 2, 10, 13, 15), "fabric_oat")
    for k in range(9):
        cx = -48 + k * 12
        b.put(b.disc_xz(cx, 7, 3.6, 2, 4, r0=2.6), "gold")
    for sz in (21, 28):                                                                          # shelves with jars
        b.put(b.box(-53, 53, 1, 5, sz, sz + 1), "gold2")
        rnd = random.Random(sz)
        cx = -51.0
        while cx < 51:
            r = rnd.choice((1.6, 2.1, 2.5))
            if abs(cx) > 11:
                c = rnd.choice(("oru_orchid", "oru_lilac", "fabric_oat", "oru_glow2", "teal2", "rust2"))
                b.put(b.drum(cx, 2.6, r, sz + 1, sz + 3 + rnd.randint(1, 3)), c)
                b.put(b.drum(cx, 2.6, r * 0.7, sz + 4, sz + 5), "gold")
            cx += r * 2 + rnd.uniform(0.8, 3.5)
    # the stove: a round-bellied oven with a pot on it
    b.put(b.ball((0, 3, 13), (11, 6, 13)) & (z < 17), "rust2")
    b.put(b.disc_xz(0, 7, 5.6, -5, 0), "gold")
    b.put(b.disc_xz(0, 7, 4.4, -6, 0), "fire_orange")
    b.put(b.disc_xz(0, 5.6, 2.8, -6, 0), "fire_yellow")
    b.put(b.drum(0, 2, 6.5, 17, 23), "oru_indigo")
    b.put(b.drum(0, 2, 7.2, 22, 23.5), "gold")
    b.put(b.drum(0, 2, 5.6, 22, 24), "oru_glow2")
    for k in range(5):
        b.put(b.ball((-3 + k * 1.6, 1 + (k % 2) * 2, 23.6), 1.2), ("oru_orchid", "leaf3")[k % 2])
    # awning over the back shelf, scalloped, lanterns along it
    aw = (np.abs(x) < 55.5) & (y < 9) & (y > -10) & (np.abs(z - (47 + (y - 9) * 0.42)) < 1.0)
    band = np.mod(np.floor((x + 56) / 8), 2) == 0
    b.put(aw, STRIPE[0])
    b.put(aw & band, STRIPE[1])
    edge = (np.abs(x) < 55.5) & (y < -9) & (y > -11) & (z < 41) & (z > 36.5 - 2.2 * np.sqrt(np.clip(1 - ((np.mod(x + 56, 8) - 4) / 4.0) ** 2, 0, 1)))
    b.put(edge, STRIPE[0])
    b.put(edge & band, STRIPE[1])
    for px in (-54, 54):
        b.put(b.box(px - 1, px + 1, 2, 9, 0, 46), "gold2")
    for k in range(6):
        b.lantern(-45 + k * 18, -8.5, 33, 2.4)
    return b.done(seed=21, dapple=0.06)


def counter():
    b = B(112, 14, 16)
    x, y, z = b.x, b.y, b.z
    body = (np.abs(x) < 54 - np.clip(np.abs(y) - 4, 0, 9) * 2) & (np.abs(y) < 6) & (z < 11)
    b.put(body, "oru_plum")
    b.put(body & (z < 2), "oru_plum3")
    for k in range(9):                                                                           # ribs and shells
        cx = -48 + k * 12
        b.put(b.box(cx - 6.4, cx - 5.6, -7, -4, 1, 11), "gold")
        b.put(b.disc_xz(cx, 6, 3.8, -7, -5, r0=2.9), "oru_lilac2")
        b.put(b.disc_xz(cx, 6, 1.6, -7, -5), "oru_glow2")
    b.put((np.abs(x) < 55.5) & (np.abs(y) < 6.8) & (z > 11) & (z < 13), "fabric_oat")
    b.put((np.abs(x) < 55.5) & (np.abs(y) < 6.8) & (np.abs(y) > 5.7) & (z > 12) & (z < 13), "gold")
    return b.done(seed=22, dapple=0.05)


# =============================================================== workshop


def fork(b, x, y, z, h, w, mat="gold", r=0.8):
    """A tuning fork standing at z."""
    b.put(b.rod([(x, y, z), (x, y, z + h * 0.35)], r), mat)
    for s in (-1, 1):
        b.put(b.rod([(x, y, z + h * 0.35), (x + s * w, y, z + h * 0.48), (x + s * w, y, z + h)], r), mat)


def workbench():
    b = B(100, 24, 34)
    x, y, z = b.x, b.y, b.z
    b.put(b.box(-48, 48, -6, 8, 0, 12), "oru_indigo")
    b.put(b.box(-48, 48, -5, 8, 0, 2), "oru_plum3")
    for k in range(8):                                                                           # drawers
        cx = -42 + k * 12
        for dz in (3, 7.5):
            b.put(b.box(cx - 5, cx + 5, -7, -5, dz, dz + 3.6), "oru_indigo2" if k % 3 else "fabric_rust")
            b.put(b.box(cx - 1, cx + 1, -8, -6, dz + 1.2, dz + 2.2), "gold")
    b.put(b.box(-50, 50, -8, 9, 12, 14), "wood_warm")
    b.put(b.box(-50, 50, 6, 9, 14, 30), "oru_plum2")                                             # pegboard
    b.put(b.box(-50, 50, 6, 9, 29, 30.5), "gold")
    for k in range(9):                                                                           # a scale of forks, low to high
        fork(b, -46 + k * 5.2, 5, 15, 14 - k * 1.0, 1.7 - k * 0.07, "gold" if k % 2 else "steel", 0.62)
    b.put(b.disc_xz(14, 22, 6, 4.5, 6.5), "oru_indigo2")                                         # a scope showing a wave
    wave = np.abs(z - 22 - 3 * np.sin(x * 0.9)) < 0.8
    b.put(b.disc_xz(14, 22, 5, 3.8, 6.5), "oru_plum3")
    b.put(b.disc_xz(14, 22, 5, 3.8, 5) & wave, "oru_glow")
    b.put(b.disc_xz(14, 22, 6.6, 4, 6.5, r0=5.4), "gold")
    for k in range(4):                                                                           # tools on hooks
        tx = 26 + k * 6
        b.put(b.box(tx - 0.6, tx + 0.6, 4.6, 6.2, 17, 26), ("steel", "fabric_rust", "wood_warm2", "steel2")[k])
        b.put(b.box(tx - 1.6, tx + 1.6, 4.6, 6.2, 24, 27), ("gold", "steel", "steel", "oru_orchid")[k])
    b.put(b.ball((-20, -2, 17), 3.0), "oru_glow")                                                # what they are working on
    b.put(b.rod([(-26, -2, 14), (-24, -2, 19), (-20, -2, 21)], 1.0, 0.7) | b.rod([(-14, -2, 14), (-16, -2, 19), (-20, -2, 21)], 1.0, 0.7), "oru_plum")
    b.put(b.box(4, 16, -5, 1, 14, 15), "fabric_oat")                                             # drawings
    b.put(b.box(5, 15, -4, 0, 14, 15) & (np.abs(y + 2 - np.sin(x) * 1.2) < 0.6), "oru_plum")
    for k in range(5):
        b.put(b.drum(24 + k * 4.4, -3 + (k % 2) * 3, 1.5, 14, 16 + k % 3), ("oru_orchid", "steel2", "oru_glow2", "gold2", "oru_lilac")[k])
    return b.done(seed=31, dapple=0.08)


def resonator():
    b = B(44, 26, 56)
    x, y, z = b.x, b.y, b.z
    b.put(b.drum(0, 0, 19, 0, 3, 12), "oru_plum3")
    b.put(b.drum(0, 0, 17, 3, 5, 10.5), "gold")
    b.put(b.drum(0, 0, 15.5, 4, 6, 9.4), "oru_plum2")
    d = np.hypot(x, z - 32)
    ring = (np.abs(d - 17) < 2.6) & (np.abs(y) < 3)
    b.put(ring, "oru_plum")
    b.put(ring & (np.abs(d - 14.8) < 0.7), "oru_glow")
    b.put(ring & (np.abs(y) > 2) & (np.abs(d - 17) < 0.8), "gold")
    b.put((np.abs(x) < 5) & (np.abs(y) < 4) & (z > 5) & (z < 16) & (d > 15), "oru_plum2")
    b.put(b.ball((0, 0, 32), 5.4), "oru_glow")
    b.put(b.ball((0, 0, 32), 5.4) & (np.abs(z - 32) < 0.8), "fire_white")
    for a in (0.6, 2.5, 4.7):                                                                    # tines that hold the note
        c, s = math.cos(a), math.sin(a)
        b.put(b.rod([(c * 16, 0, 32 + s * 16), (c * 8, 0, 32 + s * 8)], 1.3, 0.6), "gold")
    b.crest(0, 0, 50, 0.3, "oru_lilac", "oru_pale", lean=0.6)
    return b.done(seed=32, dapple=0.08)


def plinth():
    b = B(16, 14, 11)
    b.put(b.drum(0, 0, 7.6, 0, 2, 6.6), "oru_plum3")
    b.put(b.drum(0, 0, 5.4, 2, 8, 4.8), "oru_plum")
    b.put(b.drum(0, 0, 7.2, 8, 10, 6.2), "gold")
    b.put(b.drum(0, 0, 5.8, 9, 10.2, 4.9), "oru_glow2")
    return b.m


# ============================================================== the court


def basin():
    b = B(176, 112, 8)
    x, y, z = b.x, b.y, b.z
    d = np.sqrt((x / 87.0) ** 2 + (y / 55.0) ** 2)
    a = np.arctan2(y / 55.0, x / 87.0)
    lobe = d * (1 + 0.035 * np.cos(a * 12))                                                      # a petalled rim
    b.put((lobe < 1) & (z < 6), "oru_stone3")
    b.put((lobe < 1) & (z > 5) & (z < 7), "fabric_oat")
    b.put((lobe < 1) & (lobe > 0.965) & (z > 5) & (z < 7), "gold")
    b.put((lobe < 0.90) & (lobe > 0.875) & (z < 7), "gold")
    pool = lobe < 0.875
    b.put(pool & (z > 3), 0)
    b.put(pool & (z < 3), "liq_puddle")
    # standing waves spreading from the chime: rings of light on moving water
    r = np.sqrt(x ** 2 + (y * 1.45) ** 2)
    b.put(pool & (z > 2) & (z < 3) & (np.mod(r, 13) < 1.3), "oru_plum")
    b.put(pool & (z > 2) & (z < 3) & (np.mod(r, 26) < 1.1) & (np.mod(a * 16, 2) < 1.3), "oru_glow2")
    rnd = random.Random(5)
    for _ in range(26):                                                                          # floating lights
        t, q = rnd.uniform(0, math.tau), rnd.uniform(0.42, 0.78)
        cx, cy = math.cos(t) * 87 * q, math.sin(t) * 55 * q
        b.put(b.drum(cx, cy, 2.6, 3, 4), "oru_orchid" if rnd.random() < 0.5 else "oru_lilac")
        b.put(b.ball((cx, cy, 4.4), 1.4), "oru_glow")
    return b.m


def chime():
    b = B(64, 40, 100)
    x, y, z = b.x, b.y, b.z
    b.put(b.drum(0, 0, 25, 0, 4, 17), "oru_stone3")
    b.put(b.drum(0, 0, 22, 4, 8, 15), "oru_plum3")
    b.put(b.drum(0, 0, 22.6, 7, 8.4, 15.4), "gold")
    b.put(b.drum(0, 0, 13, 8, 13, 9), "oru_plum2")
    for s in (-1, 1):
        p = [(0, 0, 11), (s * 11, 0, 17), (s * 18, 0, 30), (s * 18, 0, 55), (s * 14, 0, 78), (s * 15, 0, 96)]
        t = b.rod(p, 5.2, 1.5)
        b.put(t, "oru_plum")
        b.put(t & (np.mod(z, 14) < 1.2), "gold")
        b.put(t & (z > 82), "gold")
        b.put(t & (y < -2.2) & (np.abs(x - s * 18) < 1.1) & (z > 26) & (z < 60), "oru_glow")
        for k in (-1, 1):                                                                        # side lobes, like a crest
            c = b.rod([(s * 13, 0, 20), (s * 20, k * 6, 30), (s * 26, k * 12, 40)], 2.8, 1.0)
            b.put(c, "oru_lilac2")
            b.put(c & (z > 34), "oru_pale")
    b.put(b.ball((0, 0, 46), 8.5), "oru_glow")
    b.put(b.ball((0, 0, 46), 8.5) & (np.mod(z, 4) < 1), "oru_glow2")
    b.put(b.ball((0, -3, 48), 6.4), "fire_white")
    b.put(b.ball((0, 0, 46), 8.0) & ~b.ball((0, -3, 48), 6.4), "oru_glow")
    ring = (np.abs(np.sqrt(x ** 2 + y ** 2 + (z - 46) ** 2) - 12.6) < 0.9)
    b.put(ring & (np.abs(y * 0.9 + (z - 46) * 0.45) < 1.0), "gold")
    b.put(ring & (np.abs(y * 0.5 - (z - 46) * 0.87) < 1.0), "gold")
    for k in range(5):                                                                           # small bells on a wire
        cx = -10 + k * 5
        b.put(b.box(cx - .5, cx + .5, -.6, .6, 68 - abs(k - 2) * 1.5, 74), "gold2")
        b.put(b.ball((cx, 0, 67 - abs(k - 2) * 1.5), (1.8, 1.8, 2.4)), "gold")
    b.put(b.rod([(-15, 0, 75), (0, 0, 72.5), (15, 0, 75)], 0.8), "gold2")
    return b.done(seed=41, dapple=0.08)


# ============================================================= street things


def lantern(v):
    b = B(24, 12, 42)
    b.put(b.drum(0, 0, 4.4, 0, 2), "oru_plum3")
    b.put(b.drum(0, 0, 3.0, 2, 4), "gold")
    b.put(b.rod([(0, 0, 3), (0, 0, 30), (0, 0, 35)], 1.4, 1.0), "oru_plum")
    b.put(b.rod([(-9, 0, 33), (0, 0, 37), (9, 0, 33)] if v == 0 else [(0, 0, 32), (3, 0, 37), (9, 0, 35)], 1.0), "gold")
    for lx, lz in (((-9, 28), (9, 28)) if v == 0 else ((9, 29),)):
        b.put(b.box(lx - .5, lx + .5, -.5, .5, lz + 2, lz + 5), "gold2")
        b.lantern(lx, 0, lz, 3.4)
    if v == 0:
        b.lantern(0, -3, 31, 2.6)
    return b.m


def reeds(v):
    b = B(30, 16, 32)
    b.put(b.drum(0, 0, 14, 0, 6, 7), "oru_stone3")
    b.put(b.drum(0, 0, 14.6, 5, 7, 7.5), "gold2")
    b.put(b.drum(0, 0, 12.6, 5, 7.2, 6), "ter_soil")
    rnd = random.Random(60 + v)
    for k in range(20):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 1) ** 0.5
        cx, cy = math.cos(a) * r * 11, math.sin(a) * r * 4.6
        h = rnd.uniform(10, 23) * (1 - 0.35 * r)
        c = b.rod([(cx, cy, 6), (cx + rnd.uniform(-1, 1), cy, 6 + h * 0.6), (cx + rnd.uniform(-3, 3), cy, 6 + h)], 1.0, 0.7)
        b.put(c, rnd.choice(("oru_lilac2", "oru_plum", "leaf2", "pine1") if v == 0 else ("leaf2", "leaf1", "oru_lilac2")))
        if k % 2 == 0:
            b.put(c & (b.z > 6 + h - 4), rnd.choice(("oru_orchid", "oru_pale", "oru_glow")))
    for k in range(9):
        a = k * math.tau / 9
        b.put(b.ball((math.cos(a) * 11, math.sin(a) * 4.8, 7.5), (2.4, 1.8, 2.0)), ("leaf1", "leaf3", "oru_orchid")[k % 3])
    return b.done(seed=61 + v, dapple=0.1)


def moss(v):
    """A tile of the garden: soft ground with tufts, flowers and flat stones."""
    b = B(16, 16, 7)
    rnd = random.Random(90 + v)
    b.put(b.z < 3, "pine1")
    n = np.random.RandomState(90 + v).rand(16, 16)
    for lo, hi, mat in ((0.0, 0.16, "leaf2"), (0.16, 0.26, "oru_plum2"), (0.26, 0.3, "leaf3")):
        b.m.g[(n >= lo) & (n < hi), 2] = M[mat]
    if v != 1:
        cx, cy, r = rnd.uniform(-3, 3), rnd.uniform(-3, 3), rnd.uniform(3.6, 5.2)
        b.put(b.drum(cx, cy, r, 2, 4, r * 0.8), "oru_stone3")
    for _ in range((5, 9, 4)[v]):
        cx, cy = rnd.uniform(-7, 7), rnd.uniform(-7, 7)
        h = rnd.uniform(1, 3)
        b.put(b.box(cx - .6, cx + .6, cy - .6, cy + .6, 2, 3 + h), rnd.choice(("leaf1", "leaf2", "oru_lilac2")), "empty")
        if h > 2:
            b.put(b.box(cx - .6, cx + .6, cy - .6, cy + .6, 2 + h, 3 + h), rnd.choice(("oru_orchid", "oru_pale", "oru_lilac")))
    return b.m


def cushion(v):
    b = B(14, 14, 6)
    a, t = (("oru_orchid", "gold"), ("oru_indigo", "oru_lilac"))[v]
    b.put(b.ball((0, 0, 2.2), (6.4, 6.4, 2.6)), a)
    b.put(b.ball((0, 0, 2.2), (6.4, 6.4, 2.6)) & (np.abs(b.z - 2.2) < 0.8), t)
    b.put(b.box(-1, 1, -1, 1, 3, 5), t, "solid")
    return b.m


def table():
    b = B(26, 20, 13)
    b.put(b.drum(0, 0, 5, 0, 5), "oru_plum2")
    b.put(b.drum(0, 0, 12.4, 5, 7, 9.2), "wood_warm")
    b.put(b.drum(0, 0, 12.4, 5, 7, 9.2) & ~b.drum(0, 0, 11.2, 0, 9, 8.1), "gold")
    b.put(b.drum(0, 0, 3.4, 7, 9), "oru_plum")
    b.put(b.ball((0, 0, 9.4), 2.5), "oru_glow")
    for cx, cy in ((-7, 2), (7, -2)):
        b.put(b.drum(cx, cy, 1.7, 7, 9), "fabric_oat")
        b.put(b.drum(cx, cy, 1.0, 8, 9.2), "rust2")
    return b.m


def banner(v):
    b = B(16, 5, 46)
    c, t = (("oru_plum", "gold"), ("fabric_oat", "oru_plum"))[v]
    b.put(b.rod([(-7.5, 0, 44), (7.5, 0, 44)], 1.0), "gold")
    n = 9 - (np.abs(b.x) * 0.9)
    s = (np.abs(b.x) < 6) & (np.abs(b.y) < 0.9) & (b.z > 4 + n * 0 + np.abs(b.x) * 0.9) & (b.z < 44)
    b.put(s, c)
    b.put(s & (np.abs(b.x) > 4.9), t)
    b.put((np.abs(b.x) < 0.6) & (np.abs(b.y + 0.5) < 0.6) & (b.z > 9) & (b.z < 40), t, "solid")
    score(b, 0, 39, 10, 9 + v, t, -1.1, 0.9)
    b.put(b.ball((0, 0, 3), 1.8), "oru_glow")
    return b.m


def desk():
    b = B(60, 22, 26)
    x, y, z = b.x, b.y, b.z
    curve = y + (x / 28.0) ** 2 * -6 + 3                                                        # bowed towards the visitor
    body = (np.abs(x) < 27) & (np.abs(curve) < 5) & (z < 12)
    b.put(body, "oru_plum")
    b.put(body & (z < 2), "oru_plum3")
    b.put(body & (np.mod(x + 30, 9) < 1.1) & (z < 11), "gold")
    b.put((np.abs(x) < 28.5) & (np.abs(curve) < 6.4) & (z > 12) & (z < 14), "fabric_oat")
    b.put((np.abs(x) < 28.5) & (np.abs(curve) < 6.4) & (np.abs(curve) > 5.3) & (z > 13) & (z < 14), "gold")
    b.put(b.disc_xz(-13, 20, 5.6, -3, -1), "gold")                                               # a round screen of jobs
    b.put(b.disc_xz(-13, 20, 4.6, -4, -1), "oru_indigo2")
    for k in range(3):
        b.put(b.box(-16.5, -10 - k, -4, -2, 21.5 - k * 2, 22.5 - k * 2), "oru_glow", "solid")
    b.put(b.box(6, 15, -5, 2, 14, 15), "fabric_oat")
    b.put(b.drum(21, 0, 2.4, 14, 16), "gold2")
    b.put(b.ball((21, 0, 18.4), 3.0), "oru_glow")
    return b.done(seed=71, dapple=0.06)


# ============================================================ their technology


def glimmer():
    b = B(40, 40, 36, 0.5)
    x, y, z = b.x, b.y, b.z
    b.put(b.ball((0, 0, 15), 9.5), "oru_plum")
    b.put(b.ball((0, 0, 15), 9.5) & (np.abs(z - 13) < 0.9), "gold")
    b.put(b.ball((7, 0, 15), 4.6), "oru_plum3")
    b.put(b.ball((8.2, 0, 15), 3.9), "oru_glow")
    b.put(b.ball((10, 0, 16), 2.2), "fire_white")
    d = np.hypot(x, y)
    ring = (np.abs(d - 16.5) < 1.6) & (np.abs(z - 14 - x * 0.12) < 1.1)
    b.put(ring, "gold")
    b.put(ring & (np.mod(np.arctan2(y, x) * 6 / math.pi, 3) < 0.7), "oru_glow")
    for p in ([(-3, 0, 22), (-9, 0, 31), (-14, 0, 34)], [(-2, 5, 21), (-7, 8, 28)], [(-2, -5, 21), (-7, -8, 28)]):
        c = b.rod(p, 2.6, 1.0)
        b.put(c, "oru_lilac")
    return b.m


def cutter():
    b = B(64, 16, 28, 0.5)
    x, y, z = b.x, b.y, b.z
    b.put(b.ball((-6, 0, 17), (18, 5, 6.5)) & (x < 9), "oru_plum")
    b.put(b.ball((-6, 0, 17), (18, 5, 6.5)) & (x < 9) & (np.abs(z - 16) < 0.8), "gold")
    b.put(b.box(-31, -18, -3, 3, 12, 20), "oru_plum2")
    for k, s in ((1, 1), (-1, -1)):
        c = b.rod([(7, 0, 17 + s * 4), (16, 0, 17 + s * 6.5), (30, 0, 17 + s * 4)], 2.4, 0.9)
        b.put(c, "oru_lilac2")
        b.put(c & (x > 16), "oru_pale")
    b.put(b.ball((10, 0, 17), 3.0), "fire_white")
    b.put(b.rod([(12, 0, 17), (27, 0, 17)], 0.9), "oru_glow")
    b.put(b.rod([(-10, 0, 12), (-13, 0, 3)], 2.3), "oru_indigo2")
    b.put(b.rod([(2, 0, 11), (3, 0, 5)], 1.5), "gold2")
    b.put(b.box(-6, 1, -6, 6, 19, 21) & (m_solid(b)), "oru_glow")
    return b.m


def m_solid(b):
    return b.m.g != 0


def mount(b, r=21.0, h=6.0):
    """The human half of a joint part: a steel plate with cut corners and a
    bolt in each, the same under the Oruun projector and the Thessil graft."""
    x, y, z = b.x, b.y, b.z
    edge = np.maximum(np.maximum(np.abs(x), np.abs(y)), (np.abs(x) + np.abs(y)) * 0.68)
    b.put((edge < r) & (z < h - 1), "gunmetal2")
    b.put((edge < r) & (edge > r - 1.2) & (z > 1) & (z < h - 2), "steel2")
    b.put((edge < r - 1.4) & (z < h), "steel2")
    b.put((edge < r - 2.4) & (z > h - 1) & (z < h), "gunmetal")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.put(b.drum(sx * r * 0.64, sy * r * 0.64, 1.9, h - 1, h + 0.9), "steel")


def chorus():
    """The Chorus projector: a singing light in two gold rings, held between
    two tines, on a human mounting plate."""
    b = B(48, 48, 64, 0.5)
    x, y, z = b.x, b.y, b.z
    mount(b)
    b.put(b.drum(0, 0, 12.4, 6, 10), "oru_plum2")
    b.put(b.drum(0, 0, 12.9, 9, 11), "gold")
    b.put(b.drum(0, 0, 10.8, 10, 11), "oru_indigo2")
    b.put(b.drum(0, 0, 5.6, 10, 17), "oru_plum")
    b.put(b.drum(0, 0, 4.0, 17, 22), "oru_plum2")
    for s in (1, -1):
        c = b.rod([(s * 5, 0, 11), (s * 14.5, 0, 21), (s * 15, 0, 32)], 2.7, 2.3)
        b.put(c, "oru_plum")
        c = b.rod([(s * 15, 0, 30), (s * 14, 0, 46), (s * 13, 0, 60)], 2.5, 0.8)
        b.put(c, "oru_lilac2")
        b.put(c & (z > 48), "oru_lilac")
    cz = 33
    rr = np.sqrt(x ** 2 + y ** 2 + (z - cz) ** 2)
    b.put(rr < 7.4, "oru_glow")
    b.put(b.ball((1, -2.6, cz + 2.6), 3.4), "fire_white")
    for n in ((0.62, 0.25, 0.74), (-0.7, 0.45, 0.55)):
        q = (x * n[0] + y * n[1] + (z - cz) * n[2]) / math.sqrt(sum(k * k for k in n))
        b.put((np.abs(rr - 10.6) < 1.15) & (np.abs(q) < 1.15), "gold")
    return b.m


MODELS = {
    "vx_or_alcove": alcove, "vx_or_kitchen": kitchen, "vx_or_counter": counter, "vx_or_workbench": workbench,
    "vx_or_resonator": resonator, "vx_or_plinth": plinth, "vx_or_basin": basin, "vx_or_chime": chime,
    "vx_or_table": table, "vx_or_desk": desk, "vx_or_glimmer": glimmer, "vx_or_cutter": cutter, "vx_or_chorus": chorus,
}
for _n, _b, _k in (("home", home, 3), ("lantern", lantern, 2), ("reeds", reeds, 2), ("moss", moss, 3), ("cushion", cushion, 2), ("banner", banner, 2)):
    for _v in range(_k):
        MODELS["vx_or_%s%s" % (_n, "_v%d" % (_v + 1) if _v else "")] = lambda b=_b, v=_v: b(v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    names = [a for a in args if not a.startswith("--")]
    for n in [k for k in MODELS if not names or any(k.startswith(a) for a in names)]:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
