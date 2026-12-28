"""Galaxy at Large: THE ORUUN QUARTER (stations/oruun_quarter.gd). Homes,
kitchen, workshop and the Great Chime of the district the Oruun keep inside
a human station. Its floors, walls and railings are the hall's own, in the
_oruun look (interior.py REGION_KITS, depth.py STYLES).

Run from the repo root:
    python3 art/voxel/pipeline/oruun.py [names...]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y =
NORTH, z = up; the camera sees top and SOUTH (-y) faces. Shapes: shells and
arches, never boxes; every roof carries the three swept lobes of an Oruun
crest; light is gold, low and always round. Sizes are in world voxels as ever,
in cells of half a voxel (finer.py): the blocks of the people who live here.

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

import finer  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
COUNTER_BED = 13
STRIPE = ("oru_indigo", "oru_lilac")


class Cells:
    """A grid with centred coordinates and the few shapes this kit uses. Its
    numbers count cells, whatever their size: B is the one in world voxels."""

    def __init__(self, sx, sy, sz, fine):
        self.m = V.Model(sx, sy, sz)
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


class B(Cells):
    """Cells of half a voxel; everything is still given in world voxels."""

    def __init__(self, sx, sy, sz, f=0.5):
        self.m = finer.Model(sx, sy, sz, f)
        self.m.soft = False
        self.x, self.y, self.z = np.broadcast_arrays(*self.m._grid())

    def near(self, pts, pad):
        """The cells round some points: a small shape need not test the rest."""
        p, f = np.asarray(pts, float), self.m.f
        half = np.array((self.m.sx * f / 2, self.m.sy * f / 2, 0))
        lo = np.maximum(np.floor((p.min(0) - pad + half) / f), 0).astype(int)
        hi = np.maximum(np.ceil((p.max(0) + pad + half) / f), lo + 1).astype(int)
        return tuple(slice(u, v) for u, v in zip(lo, hi))

    def bead(self, c, r, mat):
        r = np.broadcast_to(np.asarray(r, float), 3)
        k = self.near([c], r.max() + 0.5)
        on = ((self.x[k] - c[0]) / r[0]) ** 2 + ((self.y[k] - c[1]) / r[1]) ** 2 + ((self.z[k] - c[2]) / r[2]) ** 2 <= 1
        self.m.g[k][on] = M[mat]

    def leaf(self, a, c, w, mat, rib=None, droop=0.0):
        """A leaf from its stalk at a to its tip at c: widest in the middle,
        thin, its midrib in another tone."""
        a, c = np.asarray(a, float), np.asarray(c, float)
        k = self.near([a, c], w + droop + 0.6)
        d = c - a
        n = float(d @ d) or 1e-6
        side = np.array((-d[1], d[0], 0.0))
        side = side / (np.linalg.norm(side) or 1.0) if np.hypot(d[0], d[1]) > 0.2 else np.array((1.0, 0, 0))
        up = np.cross(d / math.sqrt(n), side)
        p = np.stack((self.x[k] - a[0], self.y[k] - a[1], self.z[k] - a[2]), -1)
        t = p @ d / n
        u, v = p @ side, p @ up
        v = v + droop * np.sin(np.clip(t, 0, 1) * math.pi)
        on = (t > -0.02) & (t < 1.02) & (np.abs(u) < w * np.sin(np.clip(t, 0.03, 0.97) * math.pi) ** 0.7) & (np.abs(v) < 0.42)
        self.m.g[k][on] = M[mat]
        if rib:
            self.m.g[k][on & (np.abs(u) < 0.3)] = M[rib]

    def flower(self, c, r, mat, eye):
        """Five petals round an eye, tipped a little to the front."""
        for i in range(5):
            t = i * math.tau / 5 + 0.3
            u, v = math.cos(t) * r * 0.62, math.sin(t) * r * 0.62
            self.bead((c[0] + u, c[1] + v * 0.8, c[2] + v * 0.5), (r * 0.5, r * 0.5, r * 0.4), mat)
        self.bead((c[0], c[1] - 0.2, c[2] + 0.4), max(0.55, r * 0.34), eye)
    def bar(self, pts, r, mat, r1=None):
        """rod() for the many small ones: it only looks at the cells it can reach."""
        r1 = r if r1 is None else r1
        n = len(pts) - 1
        for i in range(n):
            self.m.bar(pts[i], pts[i + 1], r + (r1 - r) * i / n, mat, r + (r1 - r) * (i + 1) / n)

    def crest(self, x, y, z, s, skin, tip, lean=1.0, band="gold2"):
        """Three lobes swept back (north) from a point on a roof, ringed like
        horn, with a collar where the pale tip begins."""
        paths = [([(0, 0, 0), (0, 6, 9), (0, 14, 15), (0, 21, 16)], 5.0, 1.4)]
        for k in (-1, 1):
            paths.append(([(6 * k, 0, -1), (9 * k, 6, 5), (12 * k, 12, 8)], 3.4, 1.1))
        for p, r, r1 in paths:
            p = [(x + a * s, y + b * s * lean, z + c * s) for a, b, c in p]
            on = self.rod(p, r * s, r1 * s)
            self.put(on, skin)
            e = p[-1]
            d = np.sqrt((self.x - e[0]) ** 2 + (self.y - e[1]) ** 2 + (self.z - e[2]) ** 2)
            self.put(on & (d > 9 * s) & (np.mod(d, 3.2) < 0.55), KR_DARK[skin])
            self.put(on & (d < 7.5 * s), tip)
            self.put(on & (d < 6.4 * s) & (np.mod(d, 2.4) < 0.5), KR_DARK.get(tip, tip))
            if s > 0.5:
                self.put(self.rod(p, r * s + 0.5, r1 * s + 0.5) & (np.abs(d - 7.9 * s) < 0.75), band)

    def lantern(self, x, y, z, r=2.6):
        """A paper globe on thin hoops, a gold cap at each end and a tassel."""
        k = self.near([(x, y, z)], r + 2.5)
        X, Y, Z, g = self.x[k] - x, self.y[k] - y, self.z[k] - z, self.m.g[k]
        q = np.sqrt(X ** 2 + Y ** 2 + Z ** 2)
        flat = np.hypot(X, Y)
        g[q <= r] = M["oru_glow"]
        g[(q <= r) & (q > r - 0.9) & (np.mod(Z + 30, 1.5) < 0.5)] = M["oru_glow2"]
        g[(flat < r * 0.55) & (np.abs(Z) > r - 0.8) & (np.abs(Z) < r + 0.3)] = M["gold"]
        g[(flat < 0.6) & (np.abs(Z) > r) & (np.abs(Z) < r + 1)] = M["gold2"]
        g[(flat < 0.5) & (Z < -r - 0.5) & (Z > -r - 1.8)] = M["oru_orchid"]

    def drape(self, x, y, z, h, seed):
        """One stem of something green or flowering hanging from (x, y, z)."""
        rnd = random.Random(seed)
        for i in range(int(h / 1.1)):
            s = 1 if i % 2 else -1
            o = (x + rnd.uniform(-0.4, 0.4), y, z - i * 1.1)
            self.leaf(o, (o[0] + s * rnd.uniform(0.9, 1.7), y - rnd.uniform(0.2, 0.8), o[2] - rnd.uniform(0.4, 1.2)), 0.7, rnd.choice(("leaf1", "leaf2", "leaf3")))

    def drops(self, on, u, w, h, mat, z0=0.0):
        """Overlapping scales on a surface: u is the way along it. Only their
        lower edges are drawn, a shade darker."""
        zz = self.z - z0
        row = np.floor(zz / h)
        v = np.mod(u + (row % 2) * w / 2 + 40 * w, w) / w * 2 - 1
        edge = (1 - np.sqrt(np.clip(1 - v ** 2, 0, 1))) * h * 0.8
        self.put(on & (np.abs(np.mod(zz, h) - edge) < 0.4), mat, "solid")

    def boards(self, on, n, mats, seam, along="x", long=22.0, w=1.0):
        """Planks n voxels wide laid along x (or up, along z), tone by tone."""
        a, c = (self.x, self.y) if along == "x" else (self.z, self.x)
        row = np.floor((c + 200) / n).astype(int)
        u = a + 200 + row * 7.3
        pick = (row * 7919 + np.floor(u / long).astype(int) * 104729) % 97 % len(mats)
        for i, t in enumerate(mats):
            self.put(on & (pick == i), t, "solid")
        self.put(on & ((np.mod(c + 200, n) < 0.5 * w) | (np.mod(u, long) < 0.5 * w)), seam, "solid")

    def done(self, seed=1, dapple=0.03, light=0.5):
        m = KR.finish(self.m, seed=seed, dapple=dapple, light=light, livery=0.0, shade=0.12,
                      keep=("gold", "gold2", "oru_glow", "oru_glow2", "fire_white", "fabric_oat", "oru_orchid", "wood_warm"), bump=0.0)
        return m


KR_DARK = {k: v[0] for k, v in KR.TONE.items()}
KR_DARK.update({"gold": "gold2", "fabric_oat": "fabric_oat2", "oru_orchid": "oru_plum"})


def score(b, x0, z1, n, seed, mat, y0, y1, step=3):
    """A line of Oruun writing: notes hung at different heights on a thread,
    each a bead with a tail."""
    rnd = random.Random(seed)
    for k in range(n):
        z = z1 - k * step
        w = rnd.choice((1, 2, 3))
        o = rnd.choice((-2, -1, 0, 1, 2))
        b.put(b.box(x0 + min(o, 0), x0 + max(o, 0), y0, y1, z - 0.75, z - 0.25), mat, "solid")
        b.put((np.hypot((b.x - x0 - o) / (w / 2.0 + 0.2), b.z - z + 0.5) < 1) & (b.y > y0) & (b.y < y1), mat, "solid")
        if w == 3:
            b.put(b.box(x0 + o + 1, x0 + o + 1.5, y0, y1, z - 0.5, z + 1.2), mat, "solid")


# ================================================================== homes


def home(v):
    b = B(92, 52, 57)
    x, y, z = b.x, b.y, b.z
    skin, shade, tip = (("oru_plum", "oru_plum2", "gold"), ("fabric_oat", "fabric_oat2", "oru_orchid"),
                        ("oru_indigo", "oru_indigo2", "oru_pale"))[v]
    trim = "gold" if v != 1 else "oru_plum"
    trim2 = "gold2" if v != 1 else "oru_plum2"
    front = -18.2

    def shell(grow=0.0):
        # round shouldered in plan and closing in over the top
        t = np.clip(z / 40.0, 0, 1)
        hx = 44.0 * np.sqrt(np.clip(1 - (t * 0.93) ** 3.2, 0.0, 1)) + grow
        hy = 20.0 * np.sqrt(np.clip(1 - (t * 0.9) ** 3.6, 0.0, 1)) + grow
        return ((np.abs(x) / (hx + .01)) ** 4 + (np.abs(y - 2) / (hy + .01)) ** 4 < 1) & (z < 40 + grow)

    body = shell()
    skinned = body & ~shell(-0.8)
    b.put(body, skin)
    around = np.where(np.abs(x) > 38, x + np.sign(x) * (y + 20) * 0.8, x)
    b.drops(skinned & (z > 29) & (z < 38.6), around, 5.5, 2.6, shade, 29)                         # the roof: scales
    top = body & (z > 38.4)                                                                      # and rings round the crest
    b.put(top & (np.abs(np.mod(np.hypot(x / 1.9, y - 2), 3.4) - 1.7) < 0.28), shade)
    ribs = (np.abs(np.mod(x + 11, 22) - 11) < 0.8) & (np.abs(x) < 40)
    b.put(shell(0.6) & ~body & ribs & (z > 4), skin)                                             # ribs of the shell, proud of it
    b.put(body & (np.abs(np.abs(np.mod(x + 11, 22) - 11) - 1.0) < 0.26) & (np.abs(x) < 40), shade)
    b.put(skinned & (z > 5) & (z < 26) & (np.abs(np.mod(z, 7) - 3.5) < 0.26) & (np.mod(np.floor(z / 7) * 9 + around + 200, 18) < 11), shade)
    # footing of dressed stone
    course = np.floor(z / 1.75)
    foot = shell(0.6) & (z < 3.5)
    b.put(foot, "oru_plum3")
    b.put(foot & ((np.mod(around + course * 3.5 + 210, 7) < 0.5) | (np.abs(z - 1.75) < 0.26)), "umbra_black")
    b.put(shell(0.6) & (np.abs(z - 3.75) < 0.26) & (y < -10), trim2)
    # the band round the shoulders, a bead every few voxels
    b.put(shell(0.5) & (np.abs(z - 27.5) < 0.8), trim)
    b.put(shell(0.5) & (np.abs(z - 26.4) < 0.3), trim2)
    b.put(shell(1.0) & ~shell(0.5) & (np.abs(z - 27.5) < 0.6) & (np.mod(around + 200, 4) < 1), "oru_glow2" if v != 1 else "oru_lilac")
    # the door: an arch set deep, warm inside, two leaves of boards
    dx = (-17.0, 15.0, 0.0)[v]
    leaf = "oru_plum3" if v != 2 else "oru_plum"
    seam = "umbra_black" if v != 2 else "oru_plum2"
    b.put(b.arch(dx, 21, 29, front - 2, front + 5), trim, "solid")
    b.put(b.arch(dx, 21, 29, front - 2.5, front - 1), trim)
    b.put(b.arch(dx, 19.6, 28.2, front - 3, front - 1) & ~b.arch(dx, 18.4, 27.2, front - 3, front - 1), trim)
    b.put(b.arch(dx, 21, 29, front - 3, front - 1) & (np.abs(np.mod(z, 4) - 2) < 0.26) & (z < 19), trim2, "solid")
    b.put(b.arch(dx, 17, 26, -30, front + 3), 0)
    b.put(b.arch(dx, 17, 26, front + 3, front + 6), leaf)
    b.boards(b.arch(dx, 17, 26, front + 2.8, front + 3.6), 2.0, (leaf, leaf, KR_DARK[leaf] if v == 2 else leaf), seam, along="z", long=40)
    for s in (-1, 1):                                                                            # strap hinges and a pull on each leaf
        for hz in (4.5, 21.0 if v != 2 else 20.0):
            b.put(b.box(dx + min(s * 7.9, s * 3), dx + max(s * 7.9, s * 3), front + 2.4, front + 3, hz, hz + 0.6), "gold2")
            b.bead((dx + s * 3, front + 2.6, hz + 0.3), 0.8, "gold2")
        b.put(b.disc_xz(dx + s * 2.2, 10.5, 1.4, front + 1.8, front + 3, r0=0.8), "gold")
    b.put(b.arch(dx, 17, 26, front + 2.5, front + 4) & (np.abs(x - dx) < 0.5), "gold")
    b.put(b.disc_xz(dx, 17, 4.3, front + 1.8, front + 4), "gold")
    b.put(b.disc_xz(dx, 17, 3.4, front + 1.3, front + 4), "oru_glow")
    b.put(b.disc_xz(dx, 17, 3.4, front + 1, front + 1.9) & ((np.abs(x - dx) < 0.26) | (np.abs(z - 17) < 0.26)), "gold2")
    b.put(b.disc_xz(dx, 17, 4.3, front + 1.3, front + 1.9, r0=3.4), "gold2")
    b.put(b.box(dx - 11, dx + 11, front - 7.5, front + 3, 0, 0.6), "oru_stone2")                  # two steps
    b.put(b.box(dx - 10, dx + 10, front - 6.5, front + 3, 0, 1.2), "oru_stone3")
    b.put(b.box(dx - 10, dx + 10, front - 6.5, front + 3, 0.9, 1.2) & (np.mod(x - dx + 100, 5) < 0.5), "oru_stone2")
    mat = b.box(dx - 6, dx + 6, front - 5.5, front - 1, 1, 1.6)
    b.put(mat, "oru_orchid")
    b.put(mat & ((np.abs(np.abs(x - dx) - 4.6) < 0.3) | (np.abs(np.abs(y - front + 3.25) - 1.6) < 0.26)), "oru_pale")
    b.put(b.box(dx - 6.6, dx + 6.6, front - 5.5, front - 1, 1, 1.4) & (np.abs(x - dx) > 6) & (np.mod(y, 1) < 0.5), "oru_pale")
    # round windows, lit, with a box of flowers under each
    for k, wx in enumerate(((14.0, 32.0), (-12.0, -31.0), (-28.0, 28.0))[v]):
        r = 7.2 if k == 0 or v == 2 else 5.4
        b.put(b.disc_xz(wx, 18, r + 1.6, front - 2, front + 3), trim)
        b.put(b.disc_xz(wx, 18, r + 1.6, front - 2, front - 1.4, r0=r + 1.1), trim2)
        a = np.arctan2(z - 18, x - wx) / math.tau
        b.put(b.disc_xz(wx, 18, r + 1.1, front - 2.6, front - 1.9, r0=r + 0.3) & (np.mod(a * 12, 1) < 0.14), trim2, "solid")
        b.put(b.disc_xz(wx, 18, r, front - 3, front + 1), 0)
        b.put(b.disc_xz(wx, 18, r, front + 1, front + 3), "oru_glow2")
        b.put(b.disc_xz(wx, 18, r * 0.72, front + 1, front + 3), "oru_glow")
        # somebody's shelf in the window: a jar, a bowl, a tuning fork
        for ox, w, h, m in ((-3.2, 0.9, 2.2, "oru_plum2"), (-0.9, 1.2, 1.2, "rust2"), (2.4, 0.6, 3.0, "oru_indigo")):
            b.put(b.box(wx + ox - w, wx + ox + w, front + 0.6, front + 1.6, 18.3, 18.3 + h), m)
        b.put(b.disc_xz(wx, 18, r, front, front + 1) & ((np.abs(x - wx) < 0.5) | (np.abs(z - 18) < 0.5)), trim)
        b.put(b.disc_xz(wx, 18, r * 0.55 + 0.3, front, front + 0.8, r0=r * 0.55 - 0.3), trim)
        tray = b.box(wx - r, wx + r, front - 5, front, 6, 9)
        b.put(tray, "oru_stone2")
        b.put(tray & (z > 8.4) & (y < front - 0.6) & (np.abs(x - wx) < r - 0.6) & (y > front - 4.4), "ter_soil")
        b.put(tray & (y < front - 4.4) & (np.mod(x - wx + 100, 3) < 0.5), "oru_stone")
        b.put(b.box(wx - r - 0.5, wx + r + 0.5, front - 5.5, front - 4.4, 8, 9), trim2)
        for s in (-1, 1):
            b.bar([(wx + s * (r - 1.5), front - 4, 6), (wx + s * (r - 1.5), front, 3.4)], 0.6, trim2)
        rnd = random.Random(v * 7 + k)
        for i, q in enumerate(np.arange(wx - r + 1, wx + r - 0.5, 1.3)):
            h = rnd.uniform(1.4, 5.2)
            tipp = (q + rnd.uniform(-0.8, 0.8), front - 3 - rnd.uniform(0, 1), 9 + h)
            b.bar([(q, front - 2.5, 8.6), tipp], 0.35, "leaf2")
            for s in (-1, 1):
                b.leaf((q, front - 2.8, 9 + h * 0.3), (q + s * 1.5, front - 3.6, 9 + h * 0.3 + rnd.uniform(0.2, 1.4)), 0.6, rnd.choice(("leaf1", "leaf3", "leaf2")))
            if i % 3 != 2:
                b.flower(tipp, 1.0, rnd.choice(("oru_lilac", "oru_orchid", "oru_pale")), "oru_glow")
        for q in (wx - r * 0.7, wx + r * 0.5):
            b.drape(q, front - 5.6, 8.4, 3.5, int(q * 10))
    # crest over the house, and lamps under the eaves
    b.crest(0, -6, 37, (1.0, 0.9, 1.05)[v], skin if v != 1 else "oru_lilac", tip)
    for lx in (dx - 13, dx + 13):
        b.put(b.disc_xz(lx, 27.4, 1.5, front - 1.5, front + 3), "gold2")
        b.bar([(lx, front + 1, 27.4), (lx, front - 3, 27.8), (lx, front - 3.5, 27)], 0.5, "gold")
        b.bar([(lx, front + 0.5, 25), (lx, front - 2.4, 27.4)], 0.35, "gold2")
        b.bar([(lx, front - 3.5, 27), (lx, front - 3.5, 24.8)], 0.3, "gold2")
        b.lantern(lx, front - 3.5, 22, 2.7)
    return b.done(seed=11 + v, dapple=0.025)


def alcove():
    b = B(92, 14, 50)
    x, y, z = b.x, b.y, b.z
    top = 36 - (np.abs(x) / 45.0) ** 4 * 8
    wall = (np.abs(x) < 45) & (y > 0) & (y < 6) & (z < top)
    b.put(wall, "oru_plum2")
    b.drops(wall & (y < 0.6) & (z > 5) & (z < top - 2), x, 5, 3, "oru_plum3", 0)
    b.put((np.abs(x) < 45) & (y > -0.6) & (y < 6) & (z < top + 0.4) & (z > top - 1.2), "oru_plum")    # a coping
    b.put((np.abs(x) < 45) & (y > -0.6) & (y < 0.1) & (z < top - 1.2) & (z > top - 1.8), "gold2")
    b.put((np.abs(x) < 45) & (y > -0.6) & (y < 6) & (z < 3), "oru_plum3")
    b.put((np.abs(x) < 45) & (y > -0.6) & (y < 0) & (np.abs(z - 3) < 0.3), "gold2")
    for cx in (-29, 0, 29):
        w, h = (24, 32) if cx == 0 else (22, 27)
        b.put(b.arch(cx, w + 4, h + 2, -1.5, 6), "gold2")
        b.put(b.arch(cx, w + 3, h + 1.5, -2, 6), "gold")
        b.put(b.arch(cx, w + 1, h + 0.5, -2, -1.4), "gold2")
        b.put(b.arch(cx, w, h, -3, 2.5), 0)
        b.put(b.arch(cx, w, h, 2.5, 4.5), "oru_indigo2")
        cz = h * 0.55
        d = np.hypot(x - cx, z - cz)
        back = b.arch(cx, w, h, 2.4, 3.1)
        b.put(back & (np.mod(np.arctan2(z - cz, x - cx) / math.tau * 24, 1) < 0.12) & (d > 8.6), "oru_indigo")      # rays in the plaster
        b.put(back & (np.abs(d - 9.4) < 0.3), "oru_indigo")
        for k in range(3):
            r = 7.5 - k * 2.6
            b.put(b.disc_xz(cx, cz, r + 0.4, 1.8, 3, r0=r - 1.1), "gold2")
            b.put(b.disc_xz(cx, cz, r, 1.2, 3, r0=r - 0.8), "oru_glow2" if k else "oru_glow")
        b.put(b.disc_xz(cx, cz, 1.3, 1, 3), "oru_glow")
        for a in range(8):                                                                       # pins that hold the rings
            t = (a + 0.5) * math.tau / 8
            b.bar([(cx + math.cos(t) * 1.6, 2, cz + math.sin(t) * 1.6), (cx + math.cos(t) * 7.6, 2, cz + math.sin(t) * 7.6)], 0.26, "gold2")
            b.bead((cx + math.cos(t) * 8.4, 2, cz + math.sin(t) * 8.4), 0.6, "gold")
        b.put(b.arch(cx, w, h, 0.5, 2.6) & (z < 2.2), "oru_plum3")                                # a sill inside
    for px in (-44, -14.5, 14.5, 44):
        turn = np.arctan2(y + 0.5, x - px) / math.tau
        b.put(b.drum(px, -0.5, 2.2, 0, 32), "oru_plum")
        b.put(b.drum(px, -0.5, 2.2, 3, 29) & ~b.drum(px, -0.5, 1.7, 3, 29) & (np.mod(turn * 8, 1) < 0.3), "oru_plum2")      # fluted
        for z0, z1, r in ((0, 1.2, 3.2), (1.2, 2, 2.7), (15, 15.6, 2.5), (29.6, 30.4, 2.7), (30.4, 32, 3.1)):
            b.put(b.drum(px, -0.5, r, z0, z1), "gold" if r > 2.6 else "gold2")
        b.lantern(px, -1, 34.9, 2.6)
    b.crest(0, 1, 36, 0.72, "oru_plum", "gold", lean=0.25)
    return b.done(seed=4, dapple=0.03)


# ================================================================ kitchen


def kitchen():
    b = B(112, 24, 50)
    x, y, z = b.x, b.y, b.z
    b.put(b.box(-55, 55, 4, 10, 0, 34), "oru_plum2")
    b.boards(b.box(-55, 55, 3.9, 4.6, 15, 34), 4.0, ("oru_plum2",), "oru_plum3", along="z", long=60)
    b.put(b.box(-55, 55, 3, 5, 0, 13), "oru_plum")                                               # lower cupboards
    b.put(b.box(-55, 55, 2.9, 3.6, 0, 1.5), "oru_plum3")
    b.put(b.box(-55, 55, 2, 10, 13, 15), "fabric_oat")
    b.put(b.box(-55, 55, 1.9, 2.6, 13, 13.6), "fabric_oat2")
    for k in range(9):
        cx = -48 + k * 12
        door = b.box(cx - 5.6, cx + 5.6, 2.4, 3.2, 2, 12.4)
        b.put(door, "oru_plum")
        b.put(door & ((np.abs(np.abs(x - cx) - 5.4) < 0.3) | (z < 2.5) | (z > 11.9)), "oru_plum2")
        b.put(b.disc_xz(cx, 7, 3.7, 1.9, 4, r0=2.7), "gold")
        b.put(b.disc_xz(cx, 7, 2.7, 1.9, 4), "oru_plum2")
        b.put(b.disc_xz(cx, 7, 2.2, 1.9, 2.6) & (np.mod(x - cx + 50, 1) < 0.5), "gold2")              # a pierced shell
        b.put(b.box(cx + 4.2, cx + 4.8, 1.8, 2.6, 6, 8), "gold2")
    for sz in (21, 28):                                                                          # shelves with jars
        b.put(b.box(-53, 53, 1, 5, sz, sz + 1), "wood_warm")
        b.put(b.box(-53, 53, 0.9, 1.6, sz, sz + 1), "gold2")
        for k in range(8):
            cx = -49 + k * 14
            if abs(cx) > 10:
                b.bar([(cx, 4, sz - 3), (cx, 1.4, sz)], 0.4, "gold2")
        rnd = random.Random(sz)
        cx = -51.0
        while cx < 51:
            r = rnd.choice((1.6, 2.1, 2.5))
            if abs(cx) > 11:
                c = rnd.choice(("oru_orchid", "oru_lilac", "fabric_oat", "oru_glow2", "teal2", "rust2"))
                h = rnd.randint(1, 3) + 2
                kind = rnd.randrange(3)
                if kind == 0:                                                                    # a jar with a lid and a label
                    b.put(b.drum(cx, 2.8, r, sz + 1, sz + 1 + h), c)
                    b.put(b.drum(cx, 2.8, r * 0.8, sz + 1 + h, sz + 1.6 + h), "gold2")
                    b.put(b.drum(cx, 2.8, 0.5, sz + 1.6 + h, sz + 2.3 + h), "gold")
                    b.put(b.drum(cx, 2.8, r, sz + 1.8, sz + 3.2) & (np.abs(x - cx) < r * 0.55) & (y < 2.4), "oru_pale" if c != "fabric_oat" else "oru_plum")
                elif kind == 1:                                                                  # a round-bellied bottle
                    b.bead((cx, 2.8, sz + 1 + r), (r, r, r), c)
                    b.put(b.drum(cx, 2.8, 0.7, sz + 1 + r, sz + 2.5 + r * 2), c)
                    b.put(b.drum(cx, 2.8, 0.9, sz + 2.2 + r * 2, sz + 2.9 + r * 2), "gold")
                else:                                                                            # bowls, one in the other
                    for i in range(2 + h // 2):
                        b.put(b.drum(cx, 2.8, r, sz + 1.5 + i, sz + 2 + i), c)
                        b.put(b.drum(cx, 2.8, r * 0.7, sz + 1 + i, sz + 1.5 + i), KR_DARK.get(c, c))
            cx += r * 2 + rnd.uniform(0.8, 3.5)
    for k in range(6):                                                                           # ladles and herbs over the worktop
        cx = (-44, -32, -20, 20, 32, 44)[k]
        b.bar([(cx - 4.5, 3, 20), (cx + 4.5, 3, 20)], 0.35, "gold2")
        for i in range(4):
            ox = cx - 3.6 + i * 2.4
            if (k + i) % 3 == 0:
                b.drape(ox, 2.8, 19.6, 3.6, k * 9 + i)
            else:
                b.bar([(ox, 3, 20), (ox, 3, 17)], 0.3, "steel2" if i % 2 else "wood_warm2")
                b.bead((ox, 2.8, 16.6), (0.9, 0.7, 0.8), "steel" if i % 2 else "wood_warm")
    # the stove: a round-bellied oven with a pot on it, tiled
    b.put(b.ball((0, 3, 13), (11, 6, 13)) & (z < 17), "rust2")
    skin = b.ball((0, 3, 13), (11, 6, 13)) & ~b.ball((0, 3, 13), (10.2, 5.3, 12.2)) & (z < 17)
    row = np.floor(z / 2.5)
    b.put(skin & ((np.mod(z, 2.5) < 0.5) | (np.mod(x + row * 2 + 100, 4) < 0.5)), "rust")
    b.put(b.ball((0, 3, 13), (11.4, 6.4, 13.4)) & (z > 15.6) & (z < 17), "gold2")
    b.put(b.disc_xz(0, 7, 5.6, -5, 0), "gold")
    b.put(b.disc_xz(0, 7, 5.6, -5.5, -4.6, r0=4.9), "gold2")
    b.put(b.disc_xz(0, 7, 4.4, -6, -1.5), 0)
    b.put(b.disc_xz(0, 7, 4.4, -1.6, 0), "fire_deep")
    b.put(b.disc_xz(0, 6.4, 3.8, -2.1, 0) & (z < 7.5 + 1.6 * np.sin(x * 2.1)), "fire_orange")
    b.put(b.disc_xz(0, 5.4, 2.8, -2.8, 0) & (z < 6 + 1.4 * np.sin(x * 2.9 + 1)), "fire_yellow")
    for k in range(3):
        b.bar([(-3 + k * 0.8, -4 + k * 0.8, 3.5), (2.6 + k * 0.4, -3.6 + k * 0.7, 3.4 + k * 0.5)], 0.6, ("bark", "bark2", "bark")[k])
    b.put(b.disc_xz(0, 7, 4.4, -5, -4.4) & (np.abs(np.mod(x + 20, 2) - 1) < 0.26) & (z < 5.4), "gunmetal2")      # a grate
    b.put(b.drum(0, 2, 6.5, 17, 23), "oru_indigo")
    b.put(b.drum(0, 2, 6.6, 19, 20.2) & ~b.drum(0, 2, 5.9, 19, 21) & (np.mod(np.arctan2(y - 2, x) / math.tau * 18, 1) < 0.5), "oru_lilac2")
    b.put(b.drum(0, 2, 7.2, 22, 23.5), "gold")
    b.put(b.drum(0, 2, 6.2, 22.5, 24), 0)
    b.put(b.drum(0, 2, 6.2, 22, 23), "oru_glow2")
    for s in (-1, 1):
        b.bar([(s * 6.4, 2, 21.4), (s * 8.4, 2, 21.8), (s * 8.4, 2, 19.4), (s * 6.4, 2, 19)], 0.5, "gold2")
    for k in range(5):
        b.bead((-3 + k * 1.6, 1 + (k % 2) * 2, 23.2), (1.1, 1.1, 0.8), ("oru_orchid", "leaf3")[k % 2])
    b.bar([(3.4, 1, 22.6), (5.4, 0.4, 28)], 0.45, "wood_warm")                                    # the spoon
    # awning over the back shelf, scalloped, lanterns along it
    aw = (np.abs(x) < 55.5) & (y < 9) & (y > -10) & (np.abs(z - (47 + (y - 9) * 0.42)) < 0.8)
    band = np.mod(np.floor((x + 56) / 8), 2) == 0
    line = np.abs(np.mod(x + 56, 8) - 4) > 3.7
    b.put(aw, STRIPE[0])
    b.put(aw & band, STRIPE[1])
    b.put(aw & line, "oru_plum2")                                                                # sewn seams
    fall = 36.5 - 2.2 * np.sqrt(np.clip(1 - ((np.mod(x + 56, 8) - 4) / 4.0) ** 2, 0, 1))
    edge = (np.abs(x) < 55.5) & (y < -9.4) & (y > -10.6) & (z < 40.4) & (z > fall)
    b.put(edge, STRIPE[0])
    b.put(edge & band, STRIPE[1])
    b.put(edge & (z < fall + 0.8), "gold")
    b.put(edge & line & (z > fall + 0.8), "oru_plum2")
    for px in (-54, 54):
        b.put(b.box(px - 1, px + 1, 2, 9, 0, 46), "gold2")
        b.put(b.box(px - 1.2, px + 1.2, 1.6, 9, 0, 1.5) | b.box(px - 1.2, px + 1.2, 1.6, 9, 30, 31), "gold")
        b.bar([(px, 3, 32), (px, -9, 39)], 0.6, "gold2")
    b.bar([(-55, -9.6, 39.8), (55, -9.6, 39.8)], 0.6, "gold2")
    for k in range(6):
        b.bar([(-45 + k * 18, -8.5, 39.6), (-45 + k * 18, -8.5, 35.4)], 0.3, "gold2")
        b.lantern(-45 + k * 18, -8.5, 33, 2.4)
    return b.done(seed=21, dapple=0.025)


def counter():
    b = B(112, 14, 16)
    x, y, z = b.x, b.y, b.z
    body = (np.abs(x) < 54 - np.clip(np.abs(y) - 4, 0, 9) * 2) & (np.abs(y) < 6) & (z < 11)
    b.put(body, "oru_plum")
    b.put(body & (z < 2), "oru_plum3")
    b.put(body & (y < -5.4) & (np.abs(z - 2.2) < 0.3), "gold2")
    b.put((np.abs(x) < 54) & (y > -6.5) & (y < 5) & (np.abs(z - 10.5) < 0.6), "oru_plum2")                # a moulding under the slab
    for k in range(10):                                                                          # ribs and shells
        cx = -54 + k * 12
        b.put(b.box(cx - .4, cx + .4, -6.7, -4, 1, 11) & (np.abs(x) < 52), "gold")
        b.put(b.box(cx - .9, cx + .9, -6.7, -4, 1, 2.2) & (np.abs(x) < 52), "gold")
    for k in range(9):
        cx = -48 + k * 12
        fan = b.disc_xz(cx, 6, 3.8, -6.6, -5.4)
        a = np.arctan2(z - 6, x - cx) / math.tau
        b.put(fan, "oru_lilac2")
        b.put(fan & (np.mod(a * 16, 1) < 0.35) & (np.hypot(x - cx, z - 6) < 3.2), "oru_plum2")                # a shell's grooves
        b.put(b.disc_xz(cx, 6, 2.0, -7, -5), "gold")
        b.put(b.disc_xz(cx, 6, 1.4, -7, -5), "oru_glow2")
        b.put(b.disc_xz(cx, 6, 0.8, -7, -6.4), "oru_glow")
    slab = (np.abs(x) < 55.5) & (np.abs(y) < 6.8) & (z > 11) & (z < 13)
    b.put(slab, "fabric_oat")
    b.put(slab & (z < 11.6) & (np.abs(y) > 6.2), 0)                                               # its edge is undercut
    b.put(slab & (np.abs(np.abs(y) - 6.5) < 0.4) & (z > 12), "gold")
    b.put(slab & (np.abs(np.mod(x + 90, 36) - 18) < 0.26), "fabric_oat2", "solid")                # three stones, joined
    return b.done(seed=22, dapple=0.025)


# =============================================================== workshop


def fork(b, x, y, z, h, w, mat="gold", r=0.6):
    """A tuning fork standing at z."""
    b.bar([(x, y, z), (x, y, z + h * 0.35)], r, mat)
    b.bead((x, y, z), r + 0.3, mat)
    for s in (-1, 1):
        b.bar([(x, y, z + h * 0.35), (x + s * w * 0.8, y, z + h * 0.4), (x + s * w, y, z + h * 0.5), (x + s * w, y, z + h)], r, mat)


def workbench():
    b = B(100, 24, 34)
    x, y, z = b.x, b.y, b.z
    b.put(b.box(-48, 48, -6, 8, 0, 12), "oru_indigo")
    b.put(b.box(-48, 48, -5, 8, 0, 2), "oru_plum3")
    b.put(b.box(-48, 48, -7, -5, 0, 1.6), 0)
    for k in range(8):                                                                           # drawers
        cx = -42 + k * 12
        for dz in (3, 7.5):
            c = "oru_indigo2" if k % 3 else "fabric_rust"
            b.put(b.box(cx - 5, cx + 5, -6.8, -5, dz, dz + 3.6), c)
            b.put(b.box(cx - 5.4, cx + 5.4, -6.3, -5.7, dz - 0.4, dz + 4) & ~b.box(cx - 5, cx + 5, -7, -5, dz, dz + 3.6), "umbra_black")
            b.put(b.box(cx - 4.2, cx + 4.2, -7, -6.4, dz + 0.5, dz + 3.1) & ~b.box(cx - 3.7, cx + 3.7, -7, -6, dz + 1, dz + 2.6), "oru_indigo" if k % 3 else "rust")
            b.put(b.box(cx - 1.4, cx + 1.4, -8, -7.4, dz + 1.5, dz + 2.1), "gold")
            for s in (-1.2, 1.2):
                b.put(b.box(cx + s - .3, cx + s + .3, -8, -6.4, dz + 1.5, dz + 2.1), "gold2")
    top = b.box(-50, 50, -8, 9, 12, 14)
    b.put(top, "wood_warm")
    b.boards(top, 3.4, ("wood_warm", "wood_warm", "wood_warm2"), "bark", long=34)
    b.put(b.box(-50, 50, 6, 9, 14, 30), "oru_plum2")                                             # pegboard
    b.put(b.box(-50, 50, 5.9, 6.6, 15, 29) & (np.mod(x + 100, 2.5) < 0.5) & (np.mod(z, 2.5) < 0.5), "umbra_black")
    b.put(b.box(-50, 50, 5.4, 9, 29, 30.5), "gold")
    b.put(b.box(-50, 50, 5.4, 6, 29, 29.6), "gold2")
    for px in (-49.4, 3, 49.4):
        b.put(b.box(px - .6, px + .6, 5.4, 9, 14, 29.5), "gold2")
    b.put(b.box(-49, 1, 4, 6.5, 14, 15), "wood_warm2")                                           # the rack they stand in
    for k in range(9):                                                                           # a scale of forks, low to high
        fork(b, -46 + k * 5.2, 5, 15.4, 13.4 - k * 1.0, 1.7 - k * 0.07, "gold" if k % 2 else "steel", 0.55)
    b.put(b.disc_xz(14, 22, 6, 4.5, 6.5), "oru_indigo2")                                         # a scope showing a wave
    b.put(b.disc_xz(14, 22, 6.6, 3.8, 6.5, r0=5.4), "gold")
    b.put(b.disc_xz(14, 22, 6.6, 3.3, 3.9, r0=6), "gold2")
    b.put(b.disc_xz(14, 22, 5.4, 4.2, 6.5), "oru_plum3")
    face = b.disc_xz(14, 22, 5.2, 3.9, 4.6)
    b.put(face & ((np.abs(np.mod(x - 14 + 50, 2.5)) < 0.5) | (np.abs(np.mod(z - 22 + 50, 2.5)) < 0.5)), "oru_plum2", "solid")
    b.put(face & (np.abs(z - 22 - 3 * np.sin(x * 0.9) * np.exp(-((x - 14) / 5) ** 2)) < 0.65), "oru_glow", "solid")
    for k in range(3):
        b.bead((10.5 + k * 3.5, 4.4, 14.9), 0.8, ("gold", "lamp_green", "gold")[k])
    for k in range(4):                                                                           # tools on hooks
        tx = 26 + k * 6
        grip = ("steel", "fabric_rust", "wood_warm2", "steel2")[k]
        end = ("gold", "steel", "steel", "oru_orchid")[k]
        b.bar([(tx, 5, 17), (tx, 5, 25)], 0.65, grip)
        b.bar([(tx, 5, 17), (tx, 5, 20)], 0.9, KR_DARK.get(grip, grip))
        if k == 0:                                                                               # mallet
            b.put(b.box(tx - 2, tx + 2, 4, 6.2, 24, 26.6), end)
            b.put(b.box(tx - 2, tx + 2, 4, 6.2, 24, 26.6) & (np.abs(np.abs(x - tx) - 1.6) < 0.3), "gold2")
        elif k == 1:                                                                             # spanner
            b.put(b.disc_xz(tx, 26, 1.9, 4.4, 5.8, r0=0.8) & ~b.box(tx - .7, tx + .7, 4, 6, 26, 29), end)
        elif k == 2:                                                                             # saw set
            b.put(b.box(tx - 1.6, tx + 1.6, 4.6, 5.6, 21, 27) & (np.mod(z, 1) + np.abs(x - tx) < 1.8), end)
        else:                                                                                    # brush
            b.put(b.box(tx - 1.5, tx + 1.5, 4.2, 6, 24, 27), end)
            b.put(b.box(tx - 1.5, tx + 1.5, 4.2, 6, 24, 24.8), "gold2")
        b.put(b.box(tx - .3, tx + .3, 3.8, 6.2, 27.4, 28), "steel")
    b.bead((-20, -2, 17), 3.0, "oru_glow")                                                       # what they are working on
    b.put(b.ball((-20, -2, 17), 3.4) & (np.abs(z - 17) < 0.3), "gold")
    b.put(b.box(-26, -14, -5, 1, 14, 14.5), "oru_indigo2")
    b.bar([(-26, -2, 14), (-24, -2, 19), (-20, -2, 21)], 1.0, "oru_plum", 0.7)
    b.bar([(-14, -2, 14), (-16, -2, 19), (-20, -2, 21)], 1.0, "oru_plum", 0.7)
    b.bead((-20, -2, 21.2), 0.9, "gold")
    for k in range(3):
        b.bar([(-34 + k * 2.4, -5 + k * 1.2, 14.4), (-30.5 + k * 2.4, -2.5 + k * 1.2, 14.4)], 0.4, ("steel", "gold", "steel2")[k])
    b.put(b.box(4, 16, -5, 1, 14, 14.5), "fabric_oat")                                           # drawings
    b.put(b.box(6, 17, -4, 2, 14.4, 15), "fabric_oat2")
    b.put(b.box(5, 16.5, -3.6, 1.4, 14.4, 15) & (x < 16), "fabric_oat")
    b.put(b.box(6, 15.4, -3, 1, 14.4, 15) & (np.abs(y + 1 - np.sin(x) * 1.2) < 0.35), "oru_plum")
    b.bar([(8, -4.4, 15.2), (12, -3.2, 15.2)], 0.35, "gold")
    for k in range(5):
        cx, cy = 24 + k * 4.4, -3 + (k % 2) * 3
        c = ("oru_orchid", "steel2", "oru_glow2", "gold2", "oru_lilac")[k]
        b.put(b.drum(cx, cy, 1.5, 14, 16 + k % 3), c)
        b.put(b.drum(cx, cy, 1.7, 15.5 + k % 3, 16 + k % 3), "gold2" if k != 3 else "gold")
        if k % 2 == 0:
            for i in range(3):
                b.bar([(cx - .7 + i * .7, cy, 15), (cx - 1.2 + i * 1.2, cy, 19 + (i + k) % 3)], 0.3, ("steel", "wood_warm2", "gold")[i])
    return b.done(seed=31, dapple=0.03)


def resonator():
    b = B(44, 26, 56)
    x, y, z = b.x, b.y, b.z
    turn = np.arctan2(y / 12, x / 19) / math.tau
    b.put(b.drum(0, 0, 19, 0, 3, 12), "oru_plum3")
    b.put(b.drum(0, 0, 19.1, 0.8, 2.4, 12.1) & ~b.drum(0, 0, 18.4, 0, 3, 11.4) & (np.mod(turn * 28, 1) < 0.5), "oru_plum2")
    b.put(b.drum(0, 0, 17, 3, 5, 10.5), "gold")
    b.put(b.drum(0, 0, 17, 3, 3.6, 10.5), "gold2")
    b.put(b.drum(0, 0, 15.5, 4, 6, 9.4), "oru_plum2")
    b.put(b.drum(0, 0, 15.5, 5, 6, 9.4) & (np.abs(np.mod(np.hypot(x / 15.5, y / 9.4) * 5, 1) - 0.5) < 0.09), "oru_plum")
    b.put(b.drum(0, 0, 13.4, 5.4, 6, 8) & ~b.drum(0, 0, 12.7, 5, 6, 7.4) & (np.mod(turn * 30, 1) < 0.4), "oru_glow2")
    d = np.hypot(x, z - 32)
    a = np.arctan2(z - 32, x) / math.tau
    ring = (np.abs(d - 17) < 2.6) & (np.abs(y) < 3) & ((np.abs(d - 17) < 2.1) | (np.abs(y) < 2.5))
    b.put(ring, "oru_plum")
    b.put(ring & (np.abs(np.mod(a * 20, 1) - 0.5) > 0.47), "oru_plum2")                           # made of segments
    b.put(ring & (d < 15.1), "oru_glow")
    b.put(ring & (d < 15.1) & (np.abs(y) > 2.2), "gold2")
    b.put((np.abs(y) > 2.4) & (np.abs(y) < 3.5) & (np.abs(d - 17) < 0.8), "gold")
    b.put((np.abs(y) > 2.4) & (np.abs(y) < 3.6) & (np.abs(d - 17) < 1.4) & (np.abs(np.mod(a * 10, 1) - 0.5) < 0.035), "gold2")
    neck = (np.abs(x) < 5 - np.clip(z - 8, 0, 6) * 0.2) & (np.abs(y) < 4) & (z > 5) & (z < 16) & (d > 15)
    b.put(neck, "oru_plum2")
    b.put(neck & (np.mod(x + 50, 2) < 0.5) & (y < -3.4), "oru_plum3")
    b.put((np.abs(x) < 5.4) & (np.abs(y) < 4.4) & (z > 6) & (z < 7.2), "gold2")
    b.put(b.ball((0, 0, 32), 5.4), "oru_glow")
    b.put(b.ball((-0.6, -2.4, 33), 3.6), "fire_white")
    b.put(b.ball((0, 0, 32), 5.9) & (np.abs(z - 32) < 0.5), "gold")
    for t in (0.6, 2.5, 4.7):                                                                    # tines that hold the note
        c, s = math.cos(t), math.sin(t)
        b.bar([(c * 16, 0, 32 + s * 16), (c * 6.4, 0, 32 + s * 6.4)], 1.3, "gold", 0.5)
        b.bar([(c * 14.8, 0, 32 + s * 14.8), (c * 14, 0, 32 + s * 14)], 1.9, "gold2")
    b.crest(0, 0, 50, 0.3, "oru_lilac", "oru_pale", lean=0.6)
    return b.done(seed=32, dapple=0.03)


def plinth():
    b = B(16, 14, 11)
    turn = np.arctan2(b.y / 4.8, b.x / 5.4) / math.tau
    b.put(b.drum(0, 0, 7.6, 0, 1.4, 6.6), "oru_plum3")
    b.put(b.drum(0, 0, 6.8, 1.4, 2, 5.9), "gold2")
    b.put(b.drum(0, 0, 5.4, 2, 8, 4.8), "oru_plum")
    b.put(b.drum(0, 0, 5.4, 2.5, 7, 4.8) & ~b.drum(0, 0, 4.9, 2, 8, 4.3) & (np.mod(turn * 14, 1) < 0.35), "oru_plum2")
    b.put(b.drum(0, 0, 6.4, 7.4, 8, 5.5), "gold2")
    b.put(b.drum(0, 0, 7.2, 8, 10, 6.2), "gold")
    b.put(b.drum(0, 0, 7.2, 8.8, 9.2, 6.2) & ~b.drum(0, 0, 6.8, 8, 10, 5.8), "gold2")
    b.put(b.drum(0, 0, 5.8, 9.4, 11, 4.9), 0)
    b.put(b.drum(0, 0, 5.8, 9, 9.6, 4.9), "oru_glow2")
    b.put(b.drum(0, 0, 4.2, 9, 9.6, 3.5) & ~b.drum(0, 0, 3.5, 9, 10, 2.9), "oru_glow")
    b.put(b.drum(0, 0, 1.4, 9, 10, 1.2), "gold2")
    return b.m


# ============================================================== the court


def basin():
    b = B(176, 112, 8)
    x, y, z = b.x, b.y, b.z
    d = np.sqrt((x / 87.0) ** 2 + (y / 55.0) ** 2)
    a = np.arctan2(y / 55.0, x / 87.0)
    lobe = d * (1 + 0.035 * np.cos(a * 12))                                                      # a petalled rim
    b.put((lobe < 1) & (z < 6), "oru_stone3")
    b.put((lobe < 1) & (lobe > 0.99) & (z < 5) & ((np.abs(z - 2.5) < 0.26) | (np.mod(a / math.tau * 72 + np.floor(z / 2.5) * 0.5, 1) < 0.06)), "oru_stone")
    b.put((lobe < 1) & (z > 5) & (z < 7), "fabric_oat")
    b.put((lobe < 1) & (z > 6.4) & ((lobe > 0.99) | (lobe < 0.885)), 0)                           # its edges eased
    b.put((lobe < 1) & (z > 5) & (z < 7) & (np.mod(a / math.tau * 48, 1) < 0.045) & (lobe > 0.9), "fabric_oat2", "solid")      # laid in blocks
    b.put((lobe < 1) & (lobe > 0.965) & (z > 5) & (z < 7), "gold", "solid")
    b.put((lobe < 1) & (lobe > 0.965) & (z > 5) & (z < 5.5), "gold2", "solid")
    b.put((lobe < 0.90) & (lobe > 0.875) & (z < 6.6), "gold")
    pool = lobe < 0.875
    b.put(pool & (z > 3), 0)
    b.put(pool & (z < 3), "liq_puddle")
    # standing waves spreading from the chime: rings of light on moving water
    r = np.sqrt(x ** 2 + (y * 1.45) ** 2)
    b.put(pool & (z > 2) & (z < 3) & (np.mod(r, 13) < 0.9), "oru_plum")
    b.put(pool & (z > 2) & (z < 3) & (np.mod(r, 26) < 0.8) & (np.mod(a * 16, 2) < 1.3), "oru_glow2")
    rnd = random.Random(5)
    for i in range(26):                                                                          # floating lights, each in a flower
        t, q = rnd.uniform(0, math.tau), rnd.uniform(0.42, 0.78)
        cx, cy = math.cos(t) * 87 * q, math.sin(t) * 55 * q
        c = "oru_orchid" if rnd.random() < 0.5 else "oru_lilac"
        b.put(b.drum(cx, cy, 1.8, 3, 3.5), c)
        for k in range(6):
            u = k * math.tau / 6 + i
            b.bead((cx + math.cos(u) * 1.8, cy + math.sin(u) * 1.8, 3.7), (0.95, 0.95, 0.6), c)
            b.bead((cx + math.cos(u) * 2.6, cy + math.sin(u) * 2.6, 4.1), 0.45, "oru_pale")
        b.bead((cx, cy, 4.4), 1.25, "oru_glow")
        if i % 3 == 0:                                                                           # a leaf beside some
            b.put(b.drum(cx + 3.6, cy + 1.4, 1.7, 3, 3.5), "leaf2")
    return b.m


def chime():
    b = B(64, 40, 100)
    x, y, z = b.x, b.y, b.z
    turn = np.arctan2(y / 17, x / 25) / math.tau
    b.put(b.drum(0, 0, 25, 0, 4, 17), "oru_stone3")
    b.put(b.drum(0, 0, 25, 0, 4, 17) & ~b.drum(0, 0, 24.4, 0, 5, 16.4) & ((np.mod(turn * 22, 1) < 0.06) | (z > 3.5)), "oru_stone")
    b.put(b.drum(0, 0, 22, 4, 8, 15), "oru_plum3")
    b.put(b.drum(0, 0, 22, 4.6, 6.6, 15) & ~b.drum(0, 0, 21.4, 4, 8, 14.4) & (np.mod(turn * 36, 1) < 0.5), "oru_plum2")
    b.put(b.drum(0, 0, 22.6, 7, 8.4, 15.4), "gold2")
    b.put(b.drum(0, 0, 22.6, 7.6, 8.4, 15.4) & ~b.drum(0, 0, 21, 7, 9, 14), "gold")
    b.put(b.drum(0, 0, 21, 7.6, 8.4, 14), "oru_plum2")
    q = np.hypot(x / 21, y / 14)
    b.put(b.drum(0, 0, 21, 7.9, 8.4, 14) & (np.abs(q - 0.82) < 0.02), "oru_glow2")                # writing round the step
    b.put(b.drum(0, 0, 21, 7.9, 8.4, 14) & (q > 0.86) & (q < 0.94) & (np.mod(turn * 40, 1) < 0.4), "gold2")
    b.put(b.drum(0, 0, 13, 8, 13, 9), "oru_plum2")
    b.put(b.drum(0, 0, 13, 9, 12, 9) & ~b.drum(0, 0, 12.4, 8, 13, 8.4) & (np.mod(turn * 20, 1) < 0.3), "oru_plum3")
    b.put(b.drum(0, 0, 13.4, 12.2, 13, 9.4), "gold2")
    for s in (-1, 1):
        p = [(0, 0, 11), (s * 11, 0, 17), (s * 18, 0, 30), (s * 18, 0, 55), (s * 14, 0, 78), (s * 15, 0, 96)]
        t = b.rod(p, 5.2, 1.5)
        b.put(t, "oru_plum")
        b.put(t & (np.abs(np.mod(z, 7) - 3.5) < 0.26) & (z > 18), "oru_plum2")                     # turned rings in it
        fat = b.rod(p, 5.6, 1.9)
        slot = (y < -2) & (np.abs(x - s * 18) < 1.6) & (z > 25.4) & (z < 56.6)
        b.put(fat & (np.mod(z, 14) < 1.2) & (z > 12) & ~slot, "gold")
        b.put(fat & (np.abs(np.mod(z, 14) - 1.7) < 0.3) & (z > 12) & ~slot, "gold2")
        b.put(t & (z > 82), "gold")
        b.put(t & (z > 84) & (np.mod(z, 2.5) < 0.5), "gold2")
        b.put(t & slot, "gold2")
        b.put(t & slot & (np.abs(x - s * 18) < 0.9) & (z > 26) & (z < 56), "oru_glow")
        for k in (-1, 1):                                                                        # side lobes, like a crest
            lp = [(s * 13, 0, 20), (s * 20, k * 6, 30), (s * 26, k * 12, 40)]
            c = b.rod(lp, 2.8, 1.0)
            b.put(c, "oru_lilac2")
            b.put(c & (np.mod(z, 3) < 0.5) & (z < 33), "oru_plum")
            b.put(c & (z > 34), "oru_pale")
            b.put(b.rod(lp, 3.2, 1.5) & (np.abs(z - 34) < 0.7), "gold")
    b.put(b.ball((0, 0, 46), 8.5), "oru_glow")
    b.put(b.ball((0, 0, 46), 8.5) & ~b.ball((0, 0, 46), 7.8) & (np.mod(z, 3) < 0.5), "oru_glow2")
    b.put(b.ball((0, -3, 48), 6.0), "fire_white")
    rr = np.sqrt(x ** 2 + y ** 2 + (z - 46) ** 2)
    ring = np.abs(rr - 12.6) < 0.8
    for u, w in ((0.9, 0.45), (0.5, -0.87)):
        q = y * u + (z - 46) * w
        b.put(ring & (np.abs(q) < 0.8), "gold")
        b.put((np.abs(rr - 12.6) < 1.2) & (np.abs(q) < 0.9) & (np.mod(np.arctan2(z - 46, x) / math.tau * 12, 1) < 0.1), "gold2")
    b.bar([(-17, 0, 46), (-12, 0, 46)], 0.8, "gold2")                                             # the rings turn on these
    b.bar([(12, 0, 46), (17, 0, 46)], 0.8, "gold2")
    for k in range(5):                                                                           # small bells on a wire
        cx, zb = -10 + k * 5, 67 - abs(k - 2) * 1.5
        b.bar([(cx, 0, zb + 2), (cx, 0, 73.4)], 0.35, "gold2")
        b.put((np.hypot(x - cx, y) < 0.9 + 1.5 * np.clip((zb + 2.2 - z) / 4.6, 0, 1) ** 1.5) & (z > zb - 2.4) & (z < zb + 2.2), "gold")
        b.put((np.hypot(x - cx, y) < 2.6) & (z > zb - 2.4) & (z < zb - 1.9), "gold2")
        b.bead((cx, 0, zb - 2.9), 0.6, "oru_glow")
    b.bar([(-15, 0, 75), (-7, 0, 73.2), (0, 0, 72.7), (7, 0, 73.2), (15, 0, 75)], 0.6, "gold2")
    return b.done(seed=41, dapple=0.03)


# ============================================================= street things


def lantern(v):
    b = B(24, 12, 42)
    turn = np.arctan2(b.y, b.x) / math.tau
    b.put(b.drum(0, 0, 4.4, 0, 1.4), "oru_plum3")
    b.put(b.drum(0, 0, 3.8, 1.4, 2), "oru_plum2")
    b.put(b.drum(0, 0, 3.0, 2, 3.2), "gold")
    b.put(b.drum(0, 0, 2.4, 3.2, 4.4), "gold2")
    b.put(b.drum(0, 0, 2.7, 4.4, 4.9), "gold")
    b.bar([(0, 0, 3), (0, 0, 30), (0, 0, 35)], 1.4, "oru_plum", 1.0)
    b.put(b.drum(0, 0, 1.6, 6, 30) & (np.mod(turn * 2 + b.z / 9, 1) < 0.16), "oru_plum2", "solid")      # a twist in the post
    for z0 in (12, 21, 30):
        b.put(b.drum(0, 0, 1.9, z0, z0 + 0.6), "gold2")
    arm = [(-9, 0, 33), (-5, 0, 35.8), (0, 0, 37), (5, 0, 35.8), (9, 0, 33)] if v == 0 else [(0, 0, 32), (1, 0, 35), (3, 0, 37), (6, 0, 36.6), (9, 0, 35)]
    b.bar(arm, 0.8, "gold")
    if v == 0:
        for s in (-1, 1):                                                                        # a curl under each arm
            b.bar([(0, 0, 31), (s * 2.6, 0, 32.4), (s * 4.4, 0, 35)], 0.45, "gold2")
        b.bead((0, 0, 38.2), 1.1, "gold")
        b.bar([(0, 0, 39), (0, 0, 40.4)], 0.4, "gold2")
    else:
        b.bar([(0, 0, 29), (3, 0, 31.4), (5, 0, 36)], 0.45, "gold2")
    for lx, lz in (((-9, 28), (9, 28)) if v == 0 else ((9, 29),)):
        b.bar([(lx, 0, lz + 3.6), (lx, 0, lz + 5.6)], 0.35, "gold2")
        b.lantern(lx, 0, lz, 3.4)
    if v == 0:
        b.bar([(0, 0, 34), (0, -3, 34.2)], 0.4, "gold2")
        b.lantern(0, -3, 31, 2.6)
    return b.m


def reeds(v):
    b = B(30, 16, 32)
    x, y, z = b.x, b.y, b.z
    turn = np.arctan2(y / 7, x / 14) / math.tau
    b.put(b.drum(0, 0, 13, 0, 1, 6.2), "oru_stone")
    b.put(b.drum(0, 0, 14, 1, 6, 7), "oru_stone3")
    side = b.drum(0, 0, 14, 1, 5, 7) & ~b.drum(0, 0, 13.4, 0, 6, 6.4)
    b.put(side & (np.mod(turn * 26, 1) < 0.12), "oru_stone")                                      # fluted stone
    b.put(side & (np.abs(z - 4.2) < 0.3), "oru_stone")
    b.put(b.drum(0, 0, 14.6, 5, 7, 7.5), "gold2")
    b.put(b.drum(0, 0, 14.6, 6.4, 7, 7.5) & ~b.drum(0, 0, 14, 5, 8, 7), "gold")
    b.put(b.drum(0, 0, 13.2, 6, 8, 6.4), 0)
    b.put(b.drum(0, 0, 13.2, 5, 6.6, 6.4), "ter_soil")
    rnd = random.Random(60 + v)
    stems = []
    for k in range(24):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 1) ** 0.5
        stems.append((math.cos(a) * r * 11, math.sin(a) * r * 4.6, rnd.uniform(12, 24) * (1 - 0.35 * r), k))
    for cx, cy, h, k in sorted(stems, key=lambda q: -q[1]):                                      # the back ones first
        lean = rnd.uniform(-3, 3)
        mat = rnd.choice(("oru_lilac2", "oru_plum", "leaf2", "pine1") if v == 0 else ("leaf2", "leaf1", "oru_lilac2"))
        tip = (cx + lean, cy, 6 + h)
        b.bar([(cx, cy, 6), (cx + lean * 0.3, cy, 6 + h * 0.6), tip], 0.95, mat, 0.55)
        for i in range(2, int(h / 4)):                                                           # joints, as in cane
            b.bead((cx + lean * 0.3 * min(1, i * 4 / (h * 0.6)), cy, 6 + i * 4), (1.15, 1.15, 0.3), KR_DARK.get(mat, "pine2"))
        for i in range(2 if mat.startswith("oru") else 3):                                        # blades from the foot and the joints
            s = rnd.choice((-1, 1))
            at = 6.4 + h * (0.08 + 0.2 * i)
            b.leaf((cx, cy, at), (cx + s * rnd.uniform(1.8, 4.2), cy - rnd.uniform(0, 1.2), at + rnd.uniform(2.5, 4.5)), 0.55, rnd.choice(("leaf1", "leaf2", "leaf3", "pine1")), droop=0.5)
        if k % 2 == 0:                                                                           # a head that sings: a long bud, slit
            c = rnd.choice(("oru_orchid", "oru_pale", "oru_glow"))
            b.bead((tip[0], tip[1], tip[2] - 1.4), (1.15, 1.15, 2.6), c)
            for i in range(3):
                b.bead((tip[0], tip[1] - 1.1, tip[2] - 2.6 + i * 1.1), (0.35, 0.4, 0.3), "oru_plum2" if c != "oru_glow" else "oru_glow2")
    for k in range(11):                                                                          # low cushions and flowers round the lip
        a = k * math.tau / 11
        cx, cy = math.cos(a) * 11.4, math.sin(a) * 5.0
        c = ("leaf1", "leaf3", "oru_orchid")[k % 3]
        b.bead((cx, cy, 7), (2.3, 1.7, 1.7), c)
        for i in range(7):
            u, w = rnd.uniform(0, math.tau), rnd.uniform(0.4, 1.9)
            o = (cx + math.cos(u) * w, cy + math.sin(u) * w * 0.7, 7.9 + rnd.uniform(0, 0.9))
            b.bead(o, 0.6, rnd.choice(("oru_orchid", "oru_orchid", "oru_pale")) if c == "oru_orchid" else rnd.choice(("leaf1", "leaf3", "leaf2")))
        if math.sin(a) < 0.1:
            b.drape(cx * 1.24, cy * 1.36 - 0.6, 6.8, rnd.uniform(2, 4.5), k)
    return b.done(seed=61 + v, dapple=0.03)


def moss(v):
    """A tile of the garden: soft ground with tufts, flowers and flat stones."""
    b = B(16, 16, 7)
    x, y, z = b.x, b.y, b.z
    rnd = random.Random(90 + v)
    b.put(z < 3, "pine1")
    k = np.arange(32) + 0.5
    X, Y = np.meshgrid(k, k, indexing="ij")
    n = np.random.RandomState(90 + v).rand(32, 32)
    soft = np.zeros((32, 32))
    r2 = np.random.RandomState(190 + v)
    for _ in range(26):                                                                          # patches that meet over the tile's edges
        px, py, s = r2.uniform(0, 32), r2.uniform(0, 32), r2.uniform(1.6, 3.4)
        dx, dy = np.minimum(np.abs(X - px), 32 - np.abs(X - px)), np.minimum(np.abs(Y - py), 32 - np.abs(Y - py))
        soft = np.maximum(soft, 1 - np.hypot(dx, dy) / (s * 1.6))
    b.m.g[:, :, 5][(soft > 0.3) & (n > 0.25)] = M["leaf2"]
    b.m.g[:, :, 5][(soft > 0.72) & (n > 0.4)] = M["leaf1"]
    b.m.g[:, :, 5][n < 0.05] = M["oru_plum2"]
    b.m.g[:, :, 5][n > 0.985] = M["leaf3"]
    if v != 1:
        cx, cy, r = rnd.uniform(-3, 3), rnd.uniform(-3, 3), rnd.uniform(3.6, 5.2)
        a = np.arctan2(y - cy, x - cx)
        q = np.hypot((x - cx) / r, (y - cy) / (r * 0.8)) * (1 + 0.07 * np.sin(a * 3 + v) + 0.04 * np.sin(a * 5))
        b.put((q < 1) & (z > 2) & (z < 3.5), "oru_stone")
        b.put((q < 0.9) & (z > 2) & (z < 4), "oru_stone3")
        b.put((q < 0.9) & (z > 3.4) & (z < 4) & (np.abs(x - cx - 1 - np.sin(y * 0.9) * 0.8) < 0.26) & (y > cy - 1), "oru_stone")      # a crack
        for i in range(5):                                                                       # moss creeping over its edge
            t = rnd.uniform(0, math.tau)
            b.bead((cx + math.cos(t) * r * 0.95, cy + math.sin(t) * r * 0.76, 3.4), (1.0, 0.8, 0.8), rnd.choice(("leaf2", "pine1", "leaf1")))
    for i in range((9, 15, 7)[v]):
        cx, cy = rnd.uniform(-6.6, 6.6), rnd.uniform(-6.6, 6.6)
        h = rnd.uniform(1, 3)
        for j in range(3):                                                                       # a tuft: three blades
            t = rnd.uniform(0, math.tau)
            b.bar([(cx, cy, 2.8), (cx + math.cos(t) * 0.9, cy + math.sin(t) * 0.9, 3 + h * rnd.uniform(0.5, 0.9))], 0.32, rnd.choice(("leaf1", "leaf2", "leaf3")))
        if h > 2.45:
            c = rnd.choice(("oru_orchid", "oru_pale", "oru_lilac"))
            b.bar([(cx, cy, 3), (cx, cy, 2.6 + h)], 0.3, "leaf2")
            b.bead((cx, cy, 3 + h), (0.8, 0.8, 0.5), c)
            b.bead((cx, cy, 3.4 + h), 0.35, "oru_glow2")
    return b.m


def cushion(v):
    b = B(14, 14, 6)
    a, t = (("oru_orchid", "gold"), ("oru_indigo", "oru_lilac"))[v]
    x, y, z = b.x, b.y, b.z
    turn = np.arctan2(y, x) / math.tau
    d = np.hypot(x, y)
    puff = 2.6 - 0.35 * (np.abs(np.mod(turn * 8, 1) - 0.5) > 0.42) * (d > 1.5)                    # eight gores, sewn
    pad = (d / 6.4) ** 2 + ((z - 2.2) / puff) ** 2 <= 1
    b.put(pad, a)
    b.put(pad & (np.abs(np.mod(turn * 8, 1) - 0.5) > 0.47) & (d > 1.5), KR_DARK[a])
    b.put(((d / 6.8) ** 2 + ((z - 2.2) / 2.6) ** 2 <= 1) & (np.abs(z - 2.2) < 0.55), t)            # piping
    b.put(pad & (np.abs(d - 4.2) < 0.3) & (z > 2), t if v else "oru_pale")
    b.bead((0, 0, 4.4), (1.1, 1.1, 0.6), t)
    for k in range(4):                                                                           # tassels
        c, s = math.cos((k + .5) * math.tau / 4), math.sin((k + .5) * math.tau / 4)
        b.bar([(c * 6.2, s * 6.2, 2.2), (c * 6.9, s * 6.9, 0.8)], 0.5, t)
    return b.m


def table():
    b = B(26, 20, 13)
    x, y, z = b.x, b.y, b.z
    turn = np.arctan2(y, x) / math.tau
    b.put(b.drum(0, 0, 6, 0, 0.9), "oru_plum3")
    b.put(b.drum(0, 0, 5, 0.9, 5), "oru_plum2")
    b.put(b.drum(0, 0, 5, 1, 4.4) & ~b.drum(0, 0, 4.5, 0, 5) & (np.mod(turn * 14, 1) < 0.3), "oru_plum3")
    disc = b.drum(0, 0, 12.4, 5, 7, 9.2)
    inner = b.drum(0, 0, 11.4, 5, 8, 8.3)
    b.put(disc, "gold")
    b.put(disc & (z < 5.6), "gold2")
    b.put(disc & inner, "wood_warm")
    b.boards(disc & inner & (z > 6), 2.5, ("wood_warm", "wood_warm", "wood_warm2"), "bark", long=15)
    b.put(disc & (np.abs(np.hypot(x / 12.4, y / 9.2) - 0.62) < 0.022) & (z > 6.4), "gold2")          # an inlaid ring
    b.put(b.drum(0, 0, 2.2, 7, 7.6), "gold2")
    k = np.clip((z - 7.5) / 1.5, 0, 1)
    b.put((np.hypot(x, y) < 2.2 + k * 1.3) & (z > 7.4) & (z < 9), "oru_plum")
    b.put((np.hypot(x, y) < 3.6) & (np.hypot(x, y) > 2.8) & (z > 8.5) & (z < 9), "gold")
    b.bead((0, 0, 9.4), 2.4, "oru_glow")
    b.put(b.ball((0, 0, 9.4), 2.5) & (np.mod(z, 1.5) < 0.5), "oru_glow2")
    for cx, cy in ((-7, 2), (7, -2)):                                                            # two cups on saucers
        b.put(b.drum(cx, cy, 2.2, 7, 7.5), "oru_lilac")
        b.put(b.drum(cx, cy, 1.5, 7.5, 9.5), "fabric_oat")
        b.put(b.drum(cx, cy, 1.0, 9, 10), 0)
        b.put(b.drum(cx, cy, 1.0, 8.5, 9), "rust2")
        s = 1 if cx > 0 else -1
        b.bar([(cx + s * 1.4, cy, 8.8), (cx + s * 2.3, cy, 8.4), (cx + s * 1.4, cy, 7.9)], 0.35, "fabric_oat")
    b.bar([(-6, -3.4, 7.3), (-2.6, -4.4, 7.3)], 0.35, "gold")                                     # a spoon left lying
    return b.m


def banner(v):
    b = B(16, 5, 46)
    x, y, z = b.x, b.y, b.z
    c, t = (("oru_plum", "gold"), ("fabric_oat", "oru_plum"))[v]
    b.bar([(-7, 0, 44), (7, 0, 44)], 0.7, "gold")
    for s in (-1, 1):
        b.bead((s * 7, 0, 44), (0.95, 1.1, 1.1), "gold2")
    fold = 0.35 * np.sin(x * 1.05)                                                               # it hangs in soft folds
    hem = 4 + np.abs(x) * 0.9
    s = (np.abs(x) < 6) & (np.abs(y - fold) < 0.55) & (z > hem) & (z < 43.6)
    b.put(s, c)
    b.put(s & (np.abs(np.abs(x) - 5.5) < 0.6), t)
    b.put(s & (np.abs(np.abs(x) - 4.5) < 0.26), KR_DARK[t])
    b.put(s & (z < hem + 1), t)
    for k in range(6):                                                                           # loops over the rod
        cx = -5 + k * 2
        b.put(b.box(cx - .5, cx + .5, -1.2, 1.2, 42.8, 45), t if k % 2 else c, "empty")
    on = (y < 0.4)
    b.put(s & on & (np.abs(x) < 0.3) & (z > 9) & (z < 41), t)
    score(b, 0, 39, 10, 9 + v, t, -1.1, 0.5)
    for k in range(7):                                                                           # a fringe
        cx = -4.8 + k * 1.6
        b.bar([(cx, 0, 4 + abs(cx) * 0.9 + 0.4), (cx, 0, 2.4 + abs(cx) * 0.9)], 0.3, t)
    b.bead((0, 0, 2.6), 1.6, "oru_glow")
    b.put(b.drum(0, 0, 0.8, 3.8, 4.6), "gold")
    return b.m


def desk():
    b = B(60, 22, 26)
    x, y, z = b.x, b.y, b.z
    curve = y + (x / 28.0) ** 2 * -6 + 3                                                        # bowed towards the visitor
    body = (np.abs(x) < 27) & (np.abs(curve) < 5) & (z < 12)
    b.put(body, "oru_plum")
    b.put(body & (z < 2), "oru_plum3")
    face = body & (curve < -4.4)
    post = np.mod(x + 30, 9)
    b.put(face & (z > 3) & (z < 10.4) & (post > 2.2) & (post < 7.9), "oru_plum2")                 # panels let into it
    b.put(face & (curve < -4.4) & (z > 3.6) & (z < 9.8) & (post > 2.8) & (post < 7.3) & (np.mod(z, 2) < 0.5), "oru_plum3")
    b.put((np.abs(x) < 27) & (curve > -5.6) & (curve < 5) & (post < 1.1) & (z < 11), "gold")
    b.put((np.abs(x) < 27) & (curve > -6) & (curve < 5) & (post < 1.1) & (z < 1.4), "gold2")
    b.put((np.abs(x) < 27) & (np.abs(curve) < 5.5) & (np.abs(z - 11.5) < 0.5), "gold2")
    slab = (np.abs(x) < 28.5) & (np.abs(curve) < 6.4) & (z > 12) & (z < 14)
    b.put(slab, "fabric_oat")
    b.put(slab & (np.abs(curve) > 5.6) & (z > 13), "gold")
    b.put(slab & (np.abs(curve) > 6) & (z < 12.6), 0)
    b.put(slab & (np.abs(np.abs(curve) - 5) < 0.26) & (z > 13.4), "fabric_oat2")
    b.bar([(-13, -1.6, 13.8), (-13, -1.6, 15.4)], 1.6, "gold2")
    b.put(b.disc_xz(-13, 20, 5.6, -3, -1), "gold")                                               # a round screen of jobs
    b.put(b.disc_xz(-13, 20, 5.6, -1.6, -0.9), "gold2")
    b.put(b.disc_xz(-13, 20, 4.8, -4, -2.4), 0)
    b.put(b.disc_xz(-13, 20, 4.8, -2.5, -1), "oru_indigo2")
    for k in range(4):
        w = (5, 7, 6, 4)[k]
        b.put(b.box(-15.5, -15.5 + w, -3, -2.2, 22.5 - k * 1.6, 23 - k * 1.6), "oru_glow", "solid")
        b.put(b.box(-16.6, -16, -3, -2.2, 22.5 - k * 1.6, 23 - k * 1.6), "oru_orchid", "solid")
    for k in range(3):                                                                           # papers, one over the other
        o = k * 0.6
        b.put(b.box(6 + o, 14 + o, -5 + o, 1 + o, 14 + k * 0.5, 14.5 + k * 0.5), ("fabric_oat2", "oru_pale", "fabric_oat")[k])
    for k in range(4):
        b.put(b.box(8, 14.4 - (k % 2) * 2, -3.2 + k * 1.2, -2.7 + k * 1.2, 15, 15.5), "oru_plum2", "solid")
    b.bar([(4.4, -4.4, 14.4), (5.4, -0.6, 14.4)], 0.35, "gold")                                   # a pen beside them
    b.put(b.drum(21, 0, 2.6, 14, 14.6), "gold2")                                                 # the lamp
    b.put(b.drum(21, 0, 1.0, 14.6, 15.6), "gold")
    b.put(b.drum(21, 0, 1.9, 15.4, 16.2), "gold2")
    b.lantern(21, 0, 18.8, 2.9)
    return b.done(seed=71, dapple=0.03)


# ============================================================ their technology


def glimmer():
    b = Cells(40, 40, 36, 0.5)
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
    b = Cells(64, 16, 28, 0.5)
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
    b = Cells(48, 48, 64, 0.5)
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
    names = sys.argv[1:]
    for n in [k for k in MODELS if not names or any(k.startswith(a) for a in names)]:
        m = MODELS[n]()
        if isinstance(m, finer.Model):
            finer.export_cut(m, n)                       # in parts where that saves room: none of those turns
        else:
            m.export(n, blend=False, preview=False)


if __name__ == "__main__":
    main()
