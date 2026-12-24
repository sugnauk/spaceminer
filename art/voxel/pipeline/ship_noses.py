"""Galaxy at Large: SHIP NOSES (vx_sn_<ship>), what stands between the
cockpit's screens and the front of the hull. Pilots fly by their screens, so
the nose is a working part of the ship: each has its own, drawn by hand to
the outline of that hull and to what she is for.

Run from the repo root:
    python3 art/voxel/pipeline/ship_noses.py [ship...]

| Ship | What is in her nose |
|---|---|
| seeker | the great telescope: its barrel runs up the nose, and a prism splits its light to the screens |
| broadsword | the breech of her nose gun, fed by a belt from a drum either side |
| nightjar | the transmitter: a coil of copper as wide as the nose, tape reels, valves, an ON AIR sign |
| nomad | a winter garden under the windscreen, with a window seat either side |

A ship also has pieces down the sides of her bridge (vx_sn_<ship>_w and _e).
Where the hull opens, the lamps and what you bump into are in
godot/src/stations/ship_noses.gd.

Places are in tiles: x from the ship's centre line, y down from the front of
the deck (rows under 0 are ahead of it, inside the hull). Heights are voxels
over the deck, 32 to the tile.
"""
import glob
import importlib
import json
import math
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402
from atelier import leaves, model  # noqa: E402
from ship_cabin import DECK, S, body, cushion, front, paint, screen, shell  # noqa: E402

M = V.M
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")
FORE = 2.0                       # the row the nose ends at: the screens stand just aft of it
HIGH = 46


# ================================================================ the hull


def grown(key):
    """How much bigger than her class a hull is drawn, and how far aft (ship_layout.GROWN)."""
    src = open(os.path.join(ROOT, "godot/src/stations/ship_layout.gd")).read()
    row = re.search(r'^\t"%s": \{("k"[^}]*)\}' % key, src, re.M)
    return json.loads("{%s}" % row.group(1)) if row else {}


def outline(key, size=None):
    """The hull seen from above in deck tiles: heights [row][column], the
    size of a cell, where the first one is (x from the centre line), columns
    and rows of the deck (`size`: for a deck that brings its own). The same sums as ship_layout.size_for() and
    hangar.hull_p()."""
    hulls = json.load(open(os.path.join(ROOT, "godot/content.json")))["HULLS"]
    h = next(q for q in hulls if q["key"] == key)
    at = os.path.join(ROOT, "godot/assets/voxel/vx_ship_" + key)
    man = json.load(open(at + ".json"))
    d = np.array(Image.open(at + ".png"))[:, :man["w"]]
    up = np.where(d[..., 3] > 127, d[..., 0], 0).astype(int)[:, ::-1].T
    fine = man.get("fine", 1.0)
    k = 2.2 * {"S": 0.18, "M": 0.27, "L": 0.45, "XL": 0.72, "X": 1.08}[h["cls"]] / 0.18 / 16.0
    g = grown(key)
    cols = min(max(int(man["h"] * fine * k * h.get("deck_w", 0.85)), 3), 21)
    cols -= cols % 2 == 0
    rows = min(max(int(math.floor(man["w"] * fine * k + 0.5)) - 1, 5), 64)
    for f in glob.glob(os.path.join(ROOT, "godot/src/stations/ship_decks*.gd")):         # a deck that brings its own size
        own = re.search(r'^\t"%s": \{\n\t\t"size": \[(\d+), (\d+)\], "own": true' % key, open(f).read(), re.M)
        if own:
            cols, rows = int(own.group(1)), int(own.group(2))
    cols, rows = size or (cols, rows)
    u = k * g.get("k", 1.0) * fine
    ahead = max(0.0, man["w"] * u - rows - 2) * 0.5 - g.get("aft", 0.0)
    return up, u, -man["h"] * u * 0.5, (rows + 2) * 0.5 - ahead - man["w"] * u * 0.5, cols, rows


def opening(key):
    """The row a nose starts at and how wide the hull is opened over it (ship_noses.gd)."""
    src = open(os.path.join(ROOT, "godot/src/stations/ship_noses.gd")).read()
    row = re.search(r'^\t"%s": \{"front": ([-.\d]+)(?:, "w": \[([.\d]+), ([.\d]+)\])?' % key, src, re.M)
    return float(row.group(1)), row.group(2) and (float(row.group(2)), float(row.group(3)))


class Nose:
    """A nose to build in: `m` the model, X and Y its columns in tiles, `room`
    the floor there is, `half` how wide it is at a row."""

    def __init__(self, key, half=None, tiles=0, size=None):
        """half: a function of the row for a nose of glass built on ahead of
        the hull; left out, the nose is as wide as the hull is there. tiles:
        how wide the bridge is, for a deck drawn in its hull's shape. size:
        the plan's `size`, for a deck that brings its own (`own`)."""
        up, u, x0, y0, self.cols, self.rows = outline(key, size)
        front_row, w = opening(key)
        self.top = front_row
        inset = (1 if self.cols >= 5 else 0) if self.cols < 13 else (self.cols - 9) // 2
        self.wide = tiles / 2.0 if tiles else self.cols / 2.0 - inset
        self.dark = False
        cells = int((self.wide * 2 + 0.82) * 32) // 2 * 2
        h = int(round((FORE - front_row) * 32)) // 2 * 2
        self.m = m = model(cells, h, DECK + HIGH)
        gx, gy = K.xy(m)
        self.X, self.Y = gx / 32.0, FORE - (gy + h / 2.0) / 32.0
        if half is None:
            # the part of the hull the centre line runs through
            spans = {}
            for r in range(h // 2):
                y = FORE - (r + 0.5) / 16.0
                line = up[min(max(int((y - y0) / u), 0), len(up) - 1)] if y >= y0 else up[0] * 0
                c = len(line) // 2
                n = 0
                while c + n < len(line) and line[c + n] > 0:
                    n += 1
                spans[r] = n * u
            self.half = lambda y: min(spans[min(max(int((FORE - y) * 16), 0), h // 2 - 1)], self.wide + 0.4,
                                      w[0] + (w[1] - w[0]) * (FORE - y) / (FORE - front_row))
        else:
            self.half = half
            self.wide = float(self.wide)
        edge = np.array([self.half(y) for y in self.Y[0]])[None, :]
        self.full = np.abs(self.X) < edge
        self.room = np.abs(self.X) < edge - (0.34 if half is None else 0.3)
        self.glazed = half is not None

    # ---- shapes, in tiles; heights in voxels over the deck
    def x(self, v):
        return v * 32.0

    def y(self, v):
        return (FORE - v) * 32.0 - self.m.sy / 2.0

    def box(self, x0, y0, x1, y1, z0, z1, mat, both=False):
        self.m.box(self.x(x0), self.y(y1), DECK + z0, self.x(x1), self.y(y0), DECK + z1, mat)
        if both:
            self.box(-x1, y0, -x0, y1, z0, z1, mat)

    def barrel(self, x, y0, y1, r, z, mat, r1=None, both=False):
        """A tube lying fore and aft from y1 (aft, radius r) to y0 (radius r1); radii in voxels."""
        self.m.cylinder((self.x(x), self.y(y1), DECK + z), r, (y1 - y0) * 32.0, "y", mat, r2=r1)
        if both:
            self.barrel(-x, y0, y1, r, z, mat, r1)

    def axle(self, x0, x1, y, r, z, mat):
        self.m.cylinder((self.x(x0), self.y(y), DECK + z), r, (x1 - x0) * 32.0, "x", mat)

    def drum(self, x, y, r, z0, z1, mat, r1=None, both=False):
        self.m.cylinder((self.x(x), self.y(y), DECK + z0), r, z1 - z0, "z", mat, r2=r1)
        if both:
            self.drum(-x, y, r, z0, z1, mat, r1)

    def ball(self, x, y, z, r, mat):
        self.m.ellipsoid((self.x(x), self.y(y), DECK + z), r if isinstance(r, tuple) else (r, r, r), mat)

    def pipe(self, pts, r, mats, both=False):
        """A hose or cable through points (x, y, z); several colours make a stripe."""
        mats = (mats,) if isinstance(mats, str) else mats
        gx, gy, gz = self.m._grid()
        n = 0
        for a, b in zip(pts, pts[1:]):
            pa = np.array((self.x(a[0]), self.y(a[1]), DECK + a[2]))
            pb = np.array((self.x(b[0]), self.y(b[1]), DECK + b[2]))
            long = max(int(np.abs(pb - pa).max()), 1)
            for i in range(long + 1):
                p = pa + (pb - pa) * i / long
                i0, j0, k0 = p[0] + self.m.cx, p[1] + self.m.cy, p[2]
                q = int(math.ceil(r)) + 1
                sl = tuple(slice(max(int(c) - q, 0), int(c) + q + 1) for c in (i0, j0, k0))
                d = (gx[sl[0]] - p[0]) ** 2 + (gy[:, sl[1]] - p[1]) ** 2 + (gz[:, :, sl[2]] - p[2]) ** 2
                self.m.g[sl][d <= r * r] = M[mats[(n // 5) % len(mats)]]
                n += 1
        if both:
            self.pipe([(-a[0], a[1], a[2]) for a in pts], r, mats)

    def hose(self, a, b, sag, r, mats, both=False):
        pts = []
        for i in range(13):
            t = i / 12.0
            pts.append(tuple(a[k] + (b[k] - a[k]) * t for k in (0, 1)) + (a[2] + (b[2] - a[2]) * t - sag * 4 * t * (1 - t),))
        self.pipe(pts, r, mats, both)

    def on(self, mask, mat, up=0):
        """Paint the floor, or lay something `up` voxels thick on it."""
        if up:
            self.m.g[mask, DECK:DECK + up] = M[mat]
        else:
            self.m.g[mask, DECK - 1] = M[mat]

    def spot(self, x, y, r):
        return np.hypot(self.X - x, self.Y - y) < r

    def merge(self, t):
        """Put another model's voxels in wherever this one is empty."""
        q = (self.m.g == 0) & (t.g != 0)
        self.m.g[q] = t.g[q]

    def bush(self, blobs, seed, mats=("leaf1", "leaf2", "leaf3"), holes=0.25, bloom=None):
        """Leaves: blobs of (x, y, z, radii in voxels), flowers on top of them."""
        t = model(self.m.sx, self.m.sy, self.m.sz)
        leaves(t, [((self.x(x), self.y(y), DECK + z), r) for x, y, z, r in blobs], seed, mats, holes)
        if bloom:
            h = t.heights()
            n = np.random.RandomState(seed).rand(*h.shape)
            for a, b in zip(*np.nonzero((h > 0) & (h < t.sz - 2) & (n > 0.87))):
                t.g[a, b, h[a, b]:h[a, b] + 2] = M[bloom]
        self.merge(t)

    def gear(self, x, y, r, z0, z1, mat, teeth=16, hub="steel2", spokes=5):
        """A wheel lying flat: teeth, a rim, spokes, a hub. r in tiles."""
        dx, dy = self.X - x, self.Y - y
        d, a = np.hypot(dx, dy), np.arctan2(dy, dx)
        t = d < r + 0.07 * (np.cos(a * teeth) > 0)
        q = t & ((d > r * 0.74) | (d < r * 0.24) | (np.abs(np.sin(a * spokes / 2.0)) * d < 0.05))
        self.m.g[q, DECK + z0:DECK + z1] = M[mat]
        self.m.g[d < r * 0.13, DECK + z0:DECK + z1 + 2] = M[hub]

    def coil(self, x, y, r, z0, turns, mats, both=False):
        """Rope or hose laid up in a ring; r in voxels."""
        gx, gy, gz = self.m._grid()
        for k in range(turns):
            d = np.hypot(np.hypot(gx - self.x(x), gy - self.y(y)) - r, gz - DECK - z0 - 2 - k * 3.2)
            self.m.fill(d < 2.2, mats[k % len(mats)])
        if both:
            self.coil(-x, y, r, z0, turns, mats)

    def keg(self, x, y, r, high, mat, hoop="steel2", top=None, both=False):
        """A barrel on end."""
        for z in range(high):
            b = r + 1.6 * math.sin(math.pi * z / high)
            self.drum(x, y, b, z, z + 1, hoop if z in (3, 4, high - 5, high - 4) else mat)
        self.drum(x, y, r - 1.5, high - 1, high, top or mat)
        if both:
            self.keg(-x, y, r, high, mat, hoop, top)

    def chest(self, x0, y0, x1, y1, z0, z1, mat, trim, lamp=None):
        """A box with a trimmed edge and slats on its face."""
        self.box(x0, y0, x1, y1, z0, z1, mat)
        self.box(x0, y1 - 0.03, x1, y1 + 0.02, z1 - 2, z1, trim)
        self.box(x0, y1 - 0.03, x1, y1 + 0.02, z0, z0 + 2, trim)
        for x in (x0 + 0.04, x1 - 0.04):
            self.box(x - 0.03, y0, x + 0.03, y1 + 0.02, z0, z1 + 1, trim)
        if lamp:
            self.box((x0 + x1) / 2 - 0.05, y1, (x0 + x1) / 2 + 0.05, y1 + 0.04, z1 - 6, z1 - 3, lamp)

    def planks(self, mats, seam, w=7, across=True):
        """Boards over the whole floor."""
        a, b = np.floor(self.X * 32).astype(int) + 400, np.floor(self.Y * 32).astype(int) + 400
        if not across:
            a, b = b, a
        row = b // w
        n = (a + row * 37) // 58
        for k, mt in enumerate(mats):
            self.on(self.full & ((row * 5 + n * 3) % len(mats) == k), mt)
        self.on(self.full & ((b % w == 0) | ((a + row * 37) % 58 == 0)), seam)

    # ---- what every nose has
    def deck(self, s, mats, grate=()):
        """The floor to the hull's edge, its seams, and gratings [x0, y0, x1, y1]."""
        m = self.m
        m.g[self.full, 0:DECK] = M[s["k"]]
        self.on(self.full, mats[0])
        u, v = np.floor(self.X * 32).astype(int), np.floor(self.Y * 32).astype(int)
        self.on(self.full & ((v % 32 == 0) | (np.abs(np.abs(u) - 20) < 1)), mats[1])
        self.on(self.full & (v % 32 == 1), mats[2])
        for x0, y0, x1, y1 in grate:
            q = self.full & (self.X > x0) & (self.X < x1) & (self.Y > y0) & (self.Y < y1)
            m.g[q, DECK - 3:DECK] = 0
            m.g[q, DECK - 4] = M["dark"]
            m.g[q & ((u % 5 == 0) | (v % 5 == 0)), DECK - 1] = M["steel2"]

    def ribs(self, s, rows, lamp, high=20):
        """Frames of the hull standing in from her side, a lamp on each."""
        for y in rows:
            h = self.half(y) - 0.3
            for sx in (-1, 1):
                a, b = sorted((sx * (h - 0.16), sx * (h + 0.3)))
                self.box(a, y - 0.09, b, y + 0.09, 0, high, s["k"])
                self.box(a, y - 0.09, b, y + 0.09, high - 3, high - 1, s["t"])
                a, b = sorted((sx * (h - 0.2), sx * (h - 0.12)))
                self.box(a, y - 0.05, b, y + 0.12, 6, 13, lamp)

    def close(self, s, high=34):
        """The bulkhead at the front, where the hull is whole again: framed,
        hazard lamps on it, whatever runs on forward goes through a collar."""
        f = self.top
        h = self.half(f + 0.1) + 0.05
        self.box(-h, f, h, f + 0.2, -DECK, high, s["k"])
        self.box(-h, f + 0.2, h, f + 0.24, high - 3, high - 1, s["t"])
        self.box(-h, f + 0.2, h, f + 0.24, 0, 3, s["t2"])
        x = h - 0.14
        while x > 0.5:
            self.box(x - 0.04, f + 0.2, x + 0.04, f + 0.27, 3, high - 3, s["a2"], True)
            x -= 0.42
        self.barrel(0, f + 0.18, f + 0.32, 17, 15, s["a"])
        self.barrel(0, f + 0.18, f + 0.36, 14, 15, "steel2")

    def step(self, s):
        """The bulkhead either side where the bridge is wider than the hull ahead of it."""
        x0, x1 = self.half(FORE - 0.1) - 0.1, self.wide + 0.1
        if x1 - x0 < 0.2:
            return
        self.box(x0, 1.74, x1, 2.0, -DECK, 22, s["k"], True)
        self.box(x0, 1.74, x1, 2.0, 20, 22, s["t"], True)
        self.box(x0 + 0.1, 1.9, x1 - 0.05, 2.0, 3, 17, s["a"], True)
        self.box(x0 + 0.2, 1.96, x1 - 0.15, 2.0, 12, 14, s["light"], True)

    def glass(self, s, bars=24):
        """The windscreen of a nose built on ahead of the hull: a sill, raked
        panes and their bars, lights along the foot."""
        m = self.m
        rim = self.full & ~self.room & (self.Y < FORE)
        m.g[rim, DECK:DECK + 7] = M[s["a"]]
        out = K.erode(self.full | (self.Y > FORE - 0.06), 2)
        m.g[rim & out, DECK + 7] = M[s["t"]]
        pane = rim & out & ~K.erode(self.full | (self.Y > FORE - 0.06), 4)
        m.g[pane, DECK + 7:DECK + 21] = M[s["a2"] if self.dark else "glass"]
        bar = pane & ((np.floor(np.abs(self.X * 32)) % bars < 3) | (np.abs(self.Y * 32 % bars) < 3) & (np.abs(self.X) > self.wide - 0.6))
        m.g[bar, DECK + 7:DECK + 22] = M[s["a"]]
        m.g[pane, DECK + 21] = M[s["a2"]]
        if self.dark:
            lit = rim & out & (np.mod(np.abs(self.X * 32) + 12, bars) < 5) & (self.Y < self.top + 0.4)
            m.g[lit, DECK + 9:DECK + 12] = M[s["light"]]
        m.g[self.full & ~K.erode(self.full, 1), 4:8] = M[s["t2"]]


def bay(key, shape, by=1.0, bars=24, tiles=0, dark=False):
    """A nose of glass in its maker's colours, floor and windscreen made.
    shape: bow (a round window), prow (a point), box (chamfered), step (built
    out in frames); `by`: how much narrower it is at the front. dark: plate
    and lamps for the panes, where there is more ship ahead of it."""
    front_row, _ = opening(key)
    n = None

    def half(y):
        t = min(max((1.6 - y) / (1.6 - front_row), 0.0), 1.0)
        w = n.wide + 0.34
        if shape == "bow":
            return w - by * t ** 2.2
        if shape == "prow":
            return w - by * t
        if shape == "step":
            return w - by * math.floor(t * 3.99) / 3.0
        return w - by * max(0.0, t - 0.45) / 0.55
    # (the width is known only once the nose has read its hull)
    n = Nose.__new__(Nose)
    n.wide = 0
    n.__init__(key, half, tiles)
    n.dark = dark
    n.room &= n.Y > n.top + 0.3
    return n


# ================================================================ the noses


def rack(n, x0, y0, x1, y1, z, s, seed, lights=("cyan", "lamp_green", "lamp_amber")):
    """A rack of instruments seen from above and the south: units, lamps, a cooling grille on top."""
    rnd = random.Random(seed)
    n.box(x0, y0, x1, y1, 0, z, s["k"])
    n.box(x0 + 0.04, y0 + 0.04, x1 - 0.04, y1 - 0.02, 1, z + 1, s["a"])
    for k in range(3, z - 2, 4):
        n.box(x0 + 0.08, y1 - 0.03, x1 - 0.08, y1 + 0.01, k, k + 2, "dark")
        for i in range(int((x1 - x0) * 32 / 4) - 2):
            if rnd.random() < 0.6:
                a = x0 + 0.12 + i * 0.125
                n.box(a, y1 - 0.01, a + 0.05, y1 + 0.02, k, k + 1, rnd.choice(lights))
    y = y0 + 0.12
    while y < y1 - 0.12:
        n.box(x0 + 0.12, y, x1 - 0.12, y + 0.05, z, z + 1, "dark")
        y += 0.14


def seeker():
    """The great telescope. The barrel lies the length of the nose in its
    cradle; the light comes out of the back through a prism, a colour to each
    screen. Cold flasks and plate racks stand along the walk either side."""
    s = S["hlx"]
    n = Nose("seeker")
    n.deck(s, ("hdeck", "hdeck2", "hdeck3"), [(-2.4, -5.0, -1.05, 1.2), (1.05, -5.0, 2.4, 1.2)])
    n.close(s)
    n.ribs(s, (-5.2, -3.6, -2.0, -0.4, 1.1), "helix_glow")
    n.step(s)
    # the cradle: a rail either side, a ring gear, two saddles
    n.box(0.72, -5.6, 0.86, 0.6, 0, 5, "steel2", True)
    n.box(0.74, -5.6, 0.84, 0.6, 5, 6, "steel", True)
    for y in (-4.4, -1.9, -0.2):
        n.box(-0.95, y - 0.16, 0.95, y + 0.16, 0, 9, "gunmetal2")
        n.box(-0.98, y - 0.05, 0.98, y + 0.05, 9, 11, "helix_cyan")
    # the barrel, widest at the mirror, its bands and lenses
    n.barrel(0, -6.4, -3.9, 13, 17, "ivory2", 11)
    n.barrel(0, -4.1, -1.2, 17, 18, "helix_white")
    n.barrel(0, -1.3, -0.2, 20, 19, "helix_white2")
    n.barrel(0, -0.24, 0.25, 15, 19, "gunmetal2", 20)
    for y, r, z, c in ((-6.1, 13, 17, "helix_cyan"), (-5.2, 14, 17, "steel2"), (-4.05, 19, 18, "teal2"), (-3.2, 18, 18, "steel2"), (-2.4, 18, 18, "steel2"),
                       (-1.3, 22, 19, "helix_cyan"), (-0.3, 22, 19, "teal2")):
        n.barrel(0, y - 0.05, y + 0.05, r, z, c)
    # a window along the top of it: the light on its way through
    n.box(-0.1, -3.05, 0.1, -2.55, 33, 36, "helix_glow")
    n.box(-0.1, -2.25, 0.1, -1.5, 33, 36, "helix_glow")
    n.box(-0.14, -5.0, 0.14, -4.3, 29, 31, "cyan")
    # focus wheels, a finder scope on its side
    n.axle(0.55, 0.92, -0.75, 7, 22, "steel2")
    n.axle(0.92, 1.0, -0.75, 9, 22, "helix_cyan")
    n.barrel(-0.72, -3.2, -1.5, 4, 31, "brass", 5)
    n.barrel(-0.72, -3.3, -3.2, 6, 31, "gold")
    n.barrel(-0.72, -1.52, -1.3, 3, 31, "dark")
    # the prism, and three colours to three screens
    n.drum(0, 0.72, 13, 0, 7, "gunmetal2")
    n.drum(0, 0.72, 11, 7, 8, "helix_cyan")
    for z in range(8, 24):
        w = 0.32 * (1 - (z - 8) / 18.0)
        n.box(-w, 0.72 - w * 0.8, w, 0.72 + w * 0.8, z, z + 1, "helix_glow" if z % 5 else "helix_white")
    n.pipe([(0, 0.2, 19), (0, 0.5, 16)], 2, "helix_white")
    for x, c in ((-0.9, "lamp_blue"), (0.0, "lamp_green"), (0.9, "neon_pink")):
        n.pipe([(x * 0.22, 0.85, 14), (x, 1.5, 12)], 1.2, c)
        n.box(x - 0.14, 1.42, x + 0.14, 1.62, 0, 15, "gunmetal")
        n.box(x - 0.08, 1.4, x + 0.08, 1.46, 9, 14, c)
    # cold flasks to port, frost on their shoulders
    for k, y in enumerate((-3.0, -2.35, -0.95, -0.3)):
        x = -n.half(y) + 0.75
        n.drum(x, y, 9, 0, 21, "helix_white2")
        n.drum(x, y, 9, 5, 7, "helix_cyan")
        n.drum(x, y, 7, 21, 24, "rock_ice", 5)
        n.drum(x, y, 2, 24, 28, "steel")
        n.hose((x, y, 27), (-0.6, y - 0.35, 24), 3, 1.3, ("rock_ice", "helix_white2"))
    # plate racks and a chart drawer to starboard
    for k, y in enumerate((-3.35, -2.6, -1.1, -0.35)):
        x = n.half(y) - 0.42
        rack(n, x - 0.62, y, x, y + 0.5, (22, 17, 23, 18)[k], s, k)
    n.hose((1.5, -2.4, 18), (0.5, -2.9, 24), 5, 1.3, ("gunmetal", "helix_cyan"))
    n.hose((1.6, -0.2, 19), (0.6, 0.5, 6), 6, 1.3, ("gunmetal", "ochre"))
    # nearest the pilot: a globe of the last world surveyed, rolled charts, a flask of tea
    n.drum(-1.75, 1.0, 12, 0, 10, "wood_warm2", 8)
    n.ball(-1.75, 1.0, 19, 10, "blue2")
    gx, gy, gz = n.m._grid()
    q = np.sin(gx * 0.45) + np.sin(gy * 0.6 + 1) + np.sin(gz * 0.5) > 0.7
    n.m.g[(n.m.g == M["blue2"]) & q] = M["leaf3"]
    n.box(1.45, 0.75, 2.25, 1.35, 0, 11, "wood_warm")
    n.box(1.42, 0.72, 2.28, 1.38, 11, 12, "wood_warm2")
    for k, c in enumerate(("ivory", "ivory2", "fabric_oat")):
        n.axle(1.5, 2.15 - k * 0.12, 0.85 + k * 0.13, 2, 14, c)
    n.drum(2.12, 1.22, 2.4, 12, 18, "helix_cyan")
    return n.m


def broadsword():
    """The breech of the nose gun. Barrel and recoil springs run up into the
    cone; a belt climbs out of a drum either side."""
    s = S["war"]
    n = Nose("broadsword")
    n.deck(s, ("floor3", "dark", "hdeck2"))
    haz = n.full & (np.abs(np.abs(n.X) - 0.98) < 0.07) & (n.Y > -1.5)
    n.on(haz, "hazard_k")
    n.on(haz & (np.mod(n.Y * 4, 1) < 0.5), "ochre")
    n.close(s)
    n.ribs(s, (-3.2, -2.1, -0.9, 0.4), "lamp_red", 19)
    n.step(s)
    # the slide it kicks back along
    n.box(0.5, -4.6, 0.62, 1.5, 0, 6, "steel2", True)
    n.box(0.52, -4.6, 0.6, 1.5, 6, 7, "bare_metal", True)
    for y in (-2.9, -1.2, 0.5):
        n.box(-0.66, y - 0.12, 0.66, y + 0.12, 0, 8, "war_gun2")
    # the barrel: sleeve, cooling fins, and the red of the last burst
    n.barrel(0, -5.1, -2.6, 8, 15, "gunmetal", 6)
    n.barrel(0, -2.7, -0.6, 11, 16, "war_gun")
    for k in range(11):
        y = -2.55 + k * 0.17
        n.barrel(0, y, y + 0.06, 13, 16, "gunmetal2" if k > 2 else "ember")
    n.barrel(0, -3.3, -3.1, 10, 15, "war_red")
    n.barrel(0, -4.3, -4.2, 9, 15, "steel")
    # recoil springs
    for k in range(20):
        y = -2.5 + k * 0.1
        n.barrel(0.62, y, y + 0.05, 5, 12, "bare_metal" if k % 2 else "steel2", both=True)
    n.barrel(0.62, -3.1, -0.4, 3, 12, "brass", both=True)
    # the breech block: heavy, square, a round half home
    n.box(-0.52, -0.62, 0.52, 1.0, 3, 28, "war_gun")
    n.box(-0.46, -0.56, 0.46, 0.94, 28, 30, "gunmetal")
    n.box(-0.52, 0.62, 0.52, 0.74, 3, 29, "war_red")
    n.box(-0.24, -0.35, 0.24, 0.45, 29, 32, "dark")
    n.barrel(0, -0.3, 0.28, 4, 31, "brass", 3)
    n.barrel(0, -0.42, -0.3, 3, 31, "war_red", 1)
    n.box(-0.3, 1.0, 0.3, 1.12, 8, 24, "steel2")
    n.barrel(0, 1.1, 1.26, 6, 17, "steel")
    n.pipe([(0.55, 0.8, 20), (0.95, 0.95, 24)], 1.8, "steel")
    n.ball(0.98, 0.95, 25, 3.2, "war_red")
    # an ammunition drum either side, and its belt up into the breech
    for sx in (-1, 1):
        x = sx * 1.32
        n.drum(x, 0.75, 13.5, 0, 17, "olive2")
        n.drum(x, 0.75, 14, 3, 5, "ochre")
        n.drum(x, 0.75, 14, 12, 14, "gunmetal2")
        n.drum(x, 0.75, 10, 17, 18, "dark")
        for k in range(12):
            a = k * math.tau / 12
            n.drum(x + math.cos(a) * 0.24, 0.75 + math.sin(a) * 0.24, 1.9, 17, 21, "brass")
            n.drum(x + math.cos(a) * 0.24, 0.75 + math.sin(a) * 0.24, 1.1, 21, 23, "copper")
        for k in range(9):
            t = k / 8.0
            y = 0.55 - t * 0.55
            xx = sx * (1.15 - t * 0.75)
            z = 22 + math.sin(t * 3.1) * 7 + t * 5
            n.barrel(xx, y - 0.2, y + 0.16, 2, z, "brass")
            n.barrel(xx, y - 0.32, y - 0.2, 1.4, z, "war_red" if k % 4 == 0 else "copper")
    # spare rounds racked down the sides, a fire bottle, hoses
    for sx in (-1, 1):
        for k in range(5):
            y = -0.75 + k * 0.17
            n.drum(sx * 1.45, y, 2.3, 0, 13, "brass")
            n.drum(sx * 1.45, y, 1.8, 13, 17, "war_red" if k % 2 else "steel", 0.6)
        n.box(min(sx * 1.36, sx * 1.56), -0.85, max(sx * 1.36, sx * 1.56), 0.03, 7, 9, "gunmetal2")
    n.hose((-0.5, 0.3, 24), (-0.75, -2.4, 9), 4, 1.4, ("dark", "war_red2"))
    n.hose((0.5, 0.3, 24), (0.72, -2.6, 9), 4, 1.4, ("dark", "steel2"))
    n.drum(-1.5, 1.6, 4, 0, 14, "war_red")
    n.drum(-1.5, 1.6, 1.6, 14, 17, "dark")
    n.box(1.2, 1.42, 1.72, 1.72, 0, 8, "olive")
    n.box(1.2, 1.55, 1.72, 1.6, 8, 9, "ochre")
    return n.m


def nightjar():
    """The transmitter. A flat coil of copper fills the nose, fed by a row of
    glowing valves; tape runs between two great reels, and a sign says when
    not to talk."""
    s = S["umb"]
    n = Nose("nightjar")
    n.deck(s, ("floor2", "umbra_black", "floor"))
    n.close(s, 26)
    n.ribs(s, (-2.9, -1.7, -0.5, 0.7), "umbra_violet", 18)
    n.step(s)
    # the coil: turns of copper laid to the shape of the nose, on dark boards
    for k in range(7):
        ins = 0.62 + k * 0.23
        edge = np.array([n.half(y) for y in n.Y[0]])[None, :] - ins
        q = (np.abs(n.X) < edge) & (n.Y < -0.42 - k * 0.1)
        line = q & ~K.erode(q, 3)
        n.m.g[line, DECK:DECK + 4] = M["umbra_black"]
        n.m.g[q & ~K.erode(q, 3) & K.erode(q, 1), DECK + 4:DECK + 7] = M["copper" if k % 2 else "brass"]
    for y in (-3.3, -2.5, -1.7, -0.95):
        w = n.half(y) - 0.7
        if w > 0.2:
            n.box(-w, y - 0.05, w, y + 0.05, 0, 3, "wood_warm2")
    # the mast it all hangs from
    n.drum(0, -1.75, 9, 0, 8, "gunmetal2")
    for z in range(8, 33):
        n.drum(0, -1.75, 3.2 if z % 6 else 5.5, z, z + 1, "ivory2" if z % 6 else "umbra_violet")
    n.ball(0, -1.75, 34, 4.4, "umbra_seam")
    for sx in (-1, 1):
        n.hose((0, -1.75, 30), (sx * 1.7, -0.9, 5), 5, 1.1, "copper")
    # the valves: glass, a hot wire in each
    n.box(-1.0, -0.1, 1.0, 0.35, 0, 9, "gunmetal2")
    n.box(-0.96, 0.3, 0.96, 0.37, 2, 7, "umbra_black")
    for k in range(6):
        x = -0.8 + k * 0.32
        n.drum(x, 0.1, 4, 9, 11, "brass")
        n.drum(x, 0.1, 3.6, 11, 19, "glass")
        n.drum(x, 0.1, 2.4, 12, 18, "fire_yellow")
        n.ball(x, 0.1, 19, 3.4, "fire_orange")
        n.box(x - 0.05, 0.34, x + 0.05, 0.4, 3, 5, "lamp_amber" if k % 3 else "neon_pink")
    # two great reels lying in their deck, tape between them
    for sx in (-1, 1):
        x = sx * 2.35
        n.box(x - 0.95, 0.0, x + 0.95, 1.75, 0, 11, "war_gun2")
        n.box(x - 0.9, 0.05, x + 0.9, 1.7, 11, 12, "gunmetal")
        n.drum(x, 0.82, 25, 12, 14, "bare_metal")
        n.drum(x, 0.82, 22 if sx < 0 else 16, 14, 16, "bark2")
        n.drum(x, 0.82, 17 if sx < 0 else 11, 15.5, 16, "bark")
        n.drum(x, 0.82, 7, 14, 17, "neon_pink" if sx < 0 else "umbra_seam")
        n.drum(x, 0.82, 3, 17, 19, "steel")
        for k in range(3):
            a = k * math.tau / 3 + (0.5 if sx > 0 else 0)
            n.pipe([(x, 0.82, 17), (x + math.cos(a) * 0.72, 0.82 + math.sin(a) * 0.72, 17)], 1.6, "bare_metal")
        for k in range(8):
            n.box(x - 0.8 + k * 0.2, 1.7, x - 0.72 + k * 0.2, 1.78, 3, 4 + (k * 5 + (sx > 0) * 3) % 6, "lamp_green" if k < 6 else "neon_pink")
    n.pipe([(-1.7, 0.62, 16), (-1.15, 0.72, 14), (1.15, 0.72, 14), (1.85, 0.62, 16)], 1, "bark")
    n.box(-0.35, 0.55, 0.35, 0.85, 0, 13, "gunmetal2")
    n.box(-0.3, 0.6, 0.3, 0.8, 13, 16, "steel2")
    n.box(-0.05, 0.6, 0.05, 0.8, 16, 17, "neon_pink")
    # records in crates out in the corners
    rnd = random.Random(7)
    for sx in (-1, 1):
        x = sx * 3.75
        n.box(x - 0.36, 1.0, x + 0.36, 1.65, 0, 9, "wood_warm2")
        for k in range(15):
            n.box(x - 0.32 + k * 0.043, 1.04, x - 0.29 + k * 0.043, 1.6, 9, 11 + rnd.randint(0, 2), rnd.choice(("neon_pink", "teal", "ochre", "ivory2", "umbra_violet", "red2")))
    # ON AIR, over the screens
    glyph = {"O": ("111", "101", "101", "101", "111"), "N": ("1001", "1101", "1011", "1001", "1001"), "A": ("010", "101", "111", "101", "101"),
             "I": ("1", "1", "1", "1", "1"), "R": ("110", "101", "110", "101", "101"), " ": ("00",) * 5}
    n.box(-0.8, 0.98, 0.8, 1.08, 20, 37, "umbra_black")
    n.box(-0.84, 0.94, 0.84, 1.06, 36, 38, "umbra_violet")
    for x in (-0.7, 0.7):
        n.box(x - 0.04, 0.98, x + 0.04, 1.06, 0, 20, "gunmetal")
    at = -21
    for ch in "ON AIR":
        g = glyph[ch]
        for r, line in enumerate(g):
            for c, v in enumerate(line):
                if v == "1":
                    n.box((at + c * 2) / 32.0, 1.08, (at + c * 2 + 2) / 32.0, 1.12, 33 - r * 2, 35 - r * 2, "neon_pink")
        at += len(g[0]) * 2 + 2
    return n.m


def nomad():
    """A winter garden under the windscreen: beds of herbs and flowers along
    the glass, a lemon tree in the middle, a cushioned seat in each corner."""
    s = S["hlx"]
    n = Nose("nomad", lambda y: 4.8 - 2.0 * min(max((1.5 - y) / 2.25, 0.0), 1.0) ** 2.0)
    n.m.g[n.full, 0:DECK] = M[s["k"]]
    n.on(n.full, "wood_warm")
    v = np.floor(n.Y * 32).astype(int)
    u = np.floor(n.X * 32).astype(int) + 400
    row = v // 7
    n.on(n.full & (row % 3 == 1), "wood_warm2")
    n.on(n.full & ((v % 7 == 0) | ((u + row * 37) % 58 == 0)), "bark")
    n.glass(s, 28)
    rnd = np.random.RandomState(4)
    noise = rnd.rand(n.m.sx, n.m.sy)
    # the bed: a white trough following the glass, soil, and what grows there
    out = n.room & (n.Y < FORE - 0.1)
    bed = out & ~(np.abs(n.X) < np.array([n.half(y + 0.62) - 0.95 if y + 0.62 < 2 else 99 for y in n.Y[0]])[None, :]) & (n.Y < 0.9)
    bed |= out & (n.Y < -0.0)
    n.m.g[bed, DECK:DECK + 10] = M["helix_white2"]
    soil = K.erode(bed, 3)
    n.m.g[soil, DECK + 9] = M["ter_soil"]
    n.m.g[bed & ~K.erode(bed, 1), DECK + 7] = M["helix_cyan"]
    plants = [(-3.3, 0.45, "herb"), (-2.95, 0.1, "bloom"), (-2.4, -0.15, "tall"), (-1.85, -0.3, "herb"), (-1.3, -0.35, "bloom"), (-0.75, -0.35, "tall"),
              (0.75, -0.35, "herb"), (1.25, -0.35, "tall"), (1.8, -0.3, "bloom"), (2.4, -0.15, "herb"), (2.95, 0.1, "tall"), (3.3, 0.45, "bloom")]
    for i, (x, y, kind) in enumerate(plants):
        X, Y, Z = n.x(x), n.y(y), DECK + 10
        t = model(n.m.sx, n.m.sy, n.m.sz)
        if kind == "tall":
            leaves(t, [((X, Y, Z + 8), (6, 6, 9)), ((X + 3, Y - 1, Z + 15), (4, 4, 6))], 20 + i, ("pine1", "leaf1", "leaf3"), 0.35)
        else:
            leaves(t, [((X - 3, Y, Z + 3), (6, 5, 5)), ((X + 5, Y - 1, Z + 3), (5, 5, 4))], 20 + i, holes=0.25)
        if kind == "bloom":
            h = t.heights()
            c = ("fabric_rust", "ter_flower", "neon_pink", "ivory")[i % 4]
            for a, b in zip(*np.nonzero((h > 0) & (noise > 0.86))):
                t.g[a, b, h[a, b]:h[a, b] + 2] = M[c]
        n.m.g[(n.m.g == 0) & (t.g != 0)] = t.g[(n.m.g == 0) & (t.g != 0)]
    # the lemon tree
    n.drum(0, 0.05, 13, 0, 12, "copper", 15)
    n.drum(0, 0.05, 12, 11, 12.5, "ter_soil")
    n.pipe([(0, 0.05, 12), (0.03, 0.03, 22), (-0.03, 0.0, 25)], 2, "bark")
    t = model(n.m.sx, n.m.sy, n.m.sz)
    leaves(t, [((0, n.y(0.0), DECK + 28), (17, 13, 10)), ((-11, n.y(0.15), DECK + 24), (9, 8, 7)), ((12, n.y(0.1), DECK + 25), (9, 8, 7))], 3, holes=0.24)
    n.m.g[(n.m.g == 0) & (t.g != 0)] = t.g[(n.m.g == 0) & (t.g != 0)]
    for x, y, z in ((-0.4, 0.42, 21), (0.1, 0.42, 26), (0.42, 0.36, 22), (-0.12, 0.38, 34), (0.28, 0.2, 35), (-0.36, 0.1, 31)):
        n.ball(x, y, z, 2.6, "opt_yellow")
    # a window seat in each corner, facing in: long cushions, a blanket, a book
    for sx in (-1, 1):
        a, b = sorted((sx * 2.0, sx * 4.25))
        n.box(a, 1.0, b, 1.72, 0, 8, "wood_warm2")
        n.box(a, 1.68, b, 1.72, 6, 8, "wood_warm")
        mid = (a + b) / 2.0
        for x0, x1, c in ((a + 0.05, mid - 0.02, "fabric_oat"), (mid + 0.02, b - 0.05, "fabric_oat")):
            cushion(n.m, n.x(x0), n.y(1.68), n.x(x1), n.y(1.05), DECK + 8, DECK + 12, c, "fabric_oat2")
        for x, c in ((sx * 4.0, "fabric_rust"), (sx * 3.6, "fabric_sage")):
            cushion(n.m, n.x(x - 0.22), n.y(1.3), n.x(x + 0.22), n.y(1.05), DECK + 11, DECK + 20, c)
    n.box(2.1, 1.02, 2.55, 1.74, 11, 13, "blue2")
    for k in range(4):
        n.box(2.1, 1.05 + k * 0.18, 2.55, 1.1 + k * 0.18, 13, 14, "ivory2")
    n.box(-2.6, 1.2, -2.3, 1.45, 12, 14, "red2")
    n.box(-2.58, 1.2, -2.32, 1.43, 14, 15, "ivory")
    # between seat and screens: a watering can, a basket of lemons
    n.drum(-1.62, 1.3, 5, 0, 9, "teal")
    n.pipe([(-1.5, 1.3, 5), (-1.25, 1.2, 12)], 1.2, "teal2")
    n.drum(1.6, 1.3, 7, 0, 7, "wood_warm2", 8)
    for x, y in ((1.5, 1.25), (1.68, 1.22), (1.6, 1.4)):
        n.ball(x, y, 8, 3, "opt_yellow")
    return n.m


# ================================================================ down the sides of the bridge


def side(s, rows, build):
    """A run of fittings along the west side of a bridge, `rows` long and
    under a tile deep, seen from above: its back to the west."""
    m = model(26, int(rows * 32), HIGH)
    build(m, s)
    return m


def mirrored(m):
    m.g = np.ascontiguousarray(m.g[::-1])
    return m


def slim(m, s, back, lamp, things, seed=1):
    """For a narrow bridge: a rail along the wall with small things hung or
    stood on it, no deeper than a hand. things: colours, one after another."""
    rnd = random.Random(seed)
    hy = m.sy / 2.0
    m.box(-13, -hy + 1, 0, -6, hy - 1, 10, s["k"])
    m.box(-13, -hy + 1, 10, -6, hy - 1, 12, back)
    m.box(-13, -hy + 1, 12, -11, hy - 1, 21, s["a"])
    m.box(-13, -hy + 1, 20, -10, hy - 1, 22, s["t"])
    y = -hy + 5
    while y < hy - 7:
        w = rnd.choice((4, 5, 7))
        m.box(-10.5, y, 12, -6.5, y + w - 1.5, 15 + rnd.randint(0, 5), rnd.choice(things))
        y += w
    front(m, -12, -7, 3, 8, lamp)


def desk(m, s, tops, lights, seed=1):
    """A sloped console the length of the wall: lit keys and a strip of screens lying in its top."""
    X, Y = K.xy(m)
    rnd = random.Random(seed)
    hy = m.sy / 2.0
    body(m, s, -13, -hy + 1, 0, 6, hy - 1, 12, s["a2"], r=3)
    for z in range(12, 20):
        m.g[(X < 6 - (z - 11) * 1.5) & (np.abs(Y) < hy - 1), z] = M[s["k"]]
    m.g[(X < -8) & (np.abs(Y) < hy - 1), 12:22] = M[s["a"]]
    m.g[(X < -8) & (np.abs(Y) < hy - 1), 21] = M[s["t"]]
    y = -hy + 4
    while y < hy - 8:
        long = rnd.choice((9, 12, 15))
        if y + long > hy - 3:
            break
        c = rnd.choice(tops)
        q = (X > -6) & (X < 3) & (Y > y) & (Y < y + long - 3)
        paint(m, q, "glass")
        paint(m, q & (np.floor(X) % 2 == 0) & (np.floor(Y * 1.7 + X * 3) % 4 > 0), c)
        for k in range(int(long / 3)):
            paint(m, (np.abs(X - 4.5) < 1) & (np.abs(Y - y - 1 - k * 3) < 1), rnd.choice(lights))
        y += long
    front(m, -11, 4, 3, 9, s["k2"])
    front(m, -9, 2, 5, 6, s["glow"])


def seeker_side(m, s):
    desk(m, s, ("cyan_dim", "cyan"), ("cyan", "lamp_green", "lamp_amber", "helix_white"), 3)


def broadsword_side(m, s):
    """Rounds in a rack under a grab rail, a red box at the end."""
    X, Y = K.xy(m)
    hy = m.sy / 2.0
    m.box(-13, -hy + 1, 0, 5, hy - 1, 5, "war_gun2")
    m.box(-13, -hy + 1, 5, -9, hy - 1, 21, "war_gun")
    m.box(-13, -hy + 1, 20, -9, hy - 1, 22, "war_red2")
    y = -hy + 14
    k = 0
    while y < hy - 4:
        for x in (-5, 1):
            m.cylinder((x, y, 5), 2.6, 10, "z", "brass")
            m.cylinder((x, y, 15), 2.2, 6, "z", "war_red" if k % 3 == 0 else "steel", r2=0.6)
        y += 6.4
        k += 1
    m.box(-9, -hy + 10, 10, 5, hy - 2, 11, "gunmetal2", only_empty=True)
    m.box(-9, -hy + 1, 5, 5, -hy + 9, 17, "war_red")
    m.box(-9, -hy + 1, 13, 5, -hy + 9, 14, "gunmetal2")
    front(m, -5, 1, 8, 11, "stencil")


def nightjar_side(m, s):
    """A patch bay: rows of sockets, cords from one to the next."""
    desk(m, s, ("umbra_violet", "umbra_seam"), ("neon_pink", "lamp_amber", "umbra_seam", "neon_cyan"), 5)
    rnd = random.Random(2)
    hy = m.sy / 2.0
    for k in range(9):
        a, b = rnd.uniform(-hy + 5, hy - 5), rnd.uniform(-hy + 5, hy - 5)
        c = ("neon_pink", "ochre", "teal", "ivory2", "red2")[k % 5]
        for i in range(25):
            t = i / 24.0
            x = -9 + 9 * math.sin(t * math.pi) * rnd.choice((1.0, 0.97))
            m.box(x - 0.6, a + (b - a) * t - 0.6, 21 - 5 * math.sin(t * math.pi), x + 0.6, a + (b - a) * t + 0.6, 22.5 - 5 * math.sin(t * math.pi), c)


def nomad_side(m, s):
    """Low shelves: books, a pot plant, a radio, a rolled blanket."""
    X, Y = K.xy(m)
    hy = m.sy / 2.0
    rnd = random.Random(6)
    m.box(-13, -hy + 1, 0, 3, hy - 1, 13, "wood_warm2")
    m.box(-13, -hy, 13, 4, hy, 15, "wood_warm")
    front(m, -11, 1, 3, 11, "bark2")
    for k in range(4):
        front(m, -10 + k * 3, -8 + k * 3, 3, 9 + k % 2, ("teal2", "red2", "ochre", "blue2")[k])
    y = -hy + 24
    while y < hy - 18:
        w = rnd.choice((2, 3))
        m.box(-11, y, 15, -2 + rnd.randint(-2, 1), y + w - 0.2, 23 + rnd.randint(-2, 3), rnd.choice(("red2", "teal2", "ochre", "ivory2", "blue2", "fabric_rust", "olive")))
        y += w
    m.cylinder((-5, hy - 9, 15), 5, 7, "z", "helix_white2", r2=6)
    leaves(m, [((-5, hy - 9, 28), (8, 7, 7)), ((-1, hy - 13, 24), (5, 5, 5))], 9, holes=0.25)
    m.box(-11, -hy + 3, 15, 0, -hy + 18, 23, "fabric_rust")
    m.box(-10, -hy + 2, 16, -1, -hy + 3, 22, "ivory2")
    m.box(-9, -hy + 1.5, 17, -5, -hy + 2.5, 21, "gunmetal")
    m.box(-3, -hy + 1.5, 18, -1, -hy + 2.5, 20, "lamp_amber")


NOSES = {"seeker": seeker, "broadsword": broadsword, "nightjar": nightjar, "nomad": nomad}
SIDES = {"seeker": ("hlx", 2.3, seeker_side), "broadsword": ("war", 2.3, broadsword_side),
         "nightjar": ("umb", 2.3, nightjar_side), "nomad": ("hlx", 2.3, nomad_side)}


MORE = ("ship_noses_hull", "ship_noses_bay", "ship_noses_small", "ship_noses_large", "ship_noses_thessil", "ship_noses_cut", "ship_noses_classics")


def models(want=()):
    for name in MORE:
        more = importlib.import_module(name)
        NOSES.update(more.NOSES)
        SIDES.update(more.SIDES)
    for ship, f in NOSES.items():
        if want and ship not in want:
            continue
        yield "vx_sn_" + ship, f()
        if ship not in SIDES:
            continue
        brand, rows, build = SIDES[ship]
        yield "vx_sn_%s_w" % ship, side(S[brand], rows, build)
        yield "vx_sn_%s_e" % ship, mirrored(side(S[brand], rows, build))


def main():
    done = 0
    for name, m in models(sys.argv[1:]):
        m.g = m.g[:, :, :int(m.heights().max())]
        m.g = m.g[:, :, :16383 // (m.sx + 2) - 1]                # (a wide nose has to stay low to be drawn)
        m.sz = m.g.shape[2]
        man = m.export(name, blend=False, preview=False)
        assert man["w"] * (m.sz + 1) < 16384, "too wide to draw"
        print(name, "%dx%dx%d" % (m.sx, m.sy, m.sz))
        done += 1
    if not done:
        sys.exit("nothing called that")


if __name__ == "__main__":
    main()
