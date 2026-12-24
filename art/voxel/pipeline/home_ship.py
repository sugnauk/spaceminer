"""The Fermata (voxel): the home ship the Oruun and the Thessil built
together, parked at Crossroads (godot/src/galaxy/home_ship.gd). One smooth
crescent hull, two long straight prongs with the harbour between them, a
garden under a glass roof and a ring standing round her with a lamp under its
arch. As long as a mothership, and not one gun. Run from the repo root:

    python3 art/voxel/pipeline/home_ship.py

vx_fermata_hull_0..8   the hull in pieces side by side, bow at +x
vx_fermata_low_0..1    the half of the ring below her, drawn before the hull
vx_fermata_high_0..1   the half above her, drawn after it
vx_fermata_lamp        what lights when the song is whole (and _off)
vx_fermata_bloom       the garden in flower, pink (and _gold)
vx_fermata.json        where things are, in world units from her middle

Voxels are the motherships' size (warbases.FINE). x forward, y to port, z up,
all from the middle of the main hull.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import voxlib as V  # noqa: E402
from warbases import FINE, WU  # noqa: E402

M = V.M
NX, NY, NZ = 900, 564, 372
OX, OY, OZ = 400, 282, 172            # where the hull's middle is in the grid
DECK = -15                            # the harbour floor, level with your ship
SHEET = 16384
CUT = -6                              # the ring is parted at this height

WIDE = [(-335, 26), (-300, 42), (-220, 64), (-100, 82), (20, 84), (120, 72), (190, 56), (238, 40)]
TALL = [(-335, 20), (-300, 32), (-200, 48), (-60, 58), (60, 56), (150, 44), (238, 28)]
BEDS = [(-150, 8), (-130, 32), (-60, 46), (60, 46), (150, 36), (192, 8)]

RING = (-18, 18)                      # its middle, x and z
RR = 176
LEAN = math.radians(25)


def prof(x, pts):
    xs, ys = zip(*pts)
    return np.interp(x, xs, ys).astype(np.float32)


class Ship:
    def __init__(self):
        self.g = np.zeros((NX, NY, NZ), np.uint8)
        self.rng = np.random.default_rng(4)

    def part(self, x0, x1, y0, y1, z0, z1):
        """A window on the grid, and its coordinates."""
        s = tuple(slice(max(0, int(a + o)), max(0, min(n, int(b + o)))) for a, b, o, n in ((x0, x1, OX, NX), (y0, y1, OY, NY), (z0, z1, OZ, NZ)))
        x, y, z = (np.arange(q.start, q.stop, dtype=np.float32) + 0.5 - o for q, o in zip(s, (OX, OY, OZ)))
        return self.g[s], x[:, None, None], y[None, :, None], z[None, None, :]

    @staticmethod
    def put(g, mask, mat):
        g[np.broadcast_to(mask, g.shape)] = M[mat] if mat else 0

    def bar(self, a, b, r, mat, r2=None):
        a, b = np.array(a, float), np.array(b, float)
        r2 = r if r2 is None else r2
        far = max(r, r2) + 1
        lo, hi = np.minimum(a, b) - far, np.maximum(a, b) + far + 1
        g, x, y, z = self.part(lo[0], hi[0], lo[1], hi[1], lo[2], hi[2])
        v = b - a
        t = np.clip(((x - a[0]) * v[0] + (y - a[1]) * v[1] + (z - a[2]) * v[2]) / max(v @ v, 1e-9), 0, 1)
        d = (x - a[0] - t * v[0]) ** 2 + (y - a[1] - t * v[1]) ** 2 + (z - a[2] - t * v[2]) ** 2
        self.put(g, d <= (r + (r2 - r) * t) ** 2, mat)

    def ball(self, c, r, mat):
        self.bar(c, c, r, mat)

    # ------------------------------------------------------------- the hull

    def skin(self, g, on, x, y, under):
        """Quiet plating: one colour, a darker plate here and there, thin seams."""
        ay = np.abs(y)
        u = (x + ay * 0.35) / 46.0
        row = np.floor(ay / 37.0)
        n = np.mod(np.sin(np.floor(u) * 12.9 + row * 78.2) * 4375.8, 1)
        self.put(g, on, "oru_lilac2")
        self.put(g, on & (n > 0.78), "oru_plum")
        self.put(g, on & ((np.mod(u, 1) * 46 < 1.1) | ((np.mod(ay, 37) < 1) & (np.mod(np.floor(u), 2) < 1))), "oru_plum3")
        self.put(g, on & under, "oru_plum")

    def body(self):
        g, x, y, z = self.part(-336, 240, -95, 95, -70, 75)
        ay, w, h = np.abs(y), prof(x, WIDE), prof(x, TALL)
        e = (ay / w) ** 2.2 + (np.abs(z) / np.where(z > 0, h, h * 0.92)) ** 2.2
        on = e <= 1
        self.skin(g, on, x, y, z < -6)
        rim = on & (e > 0.8)
        self.put(g, rim & (np.abs(z + 6) < 1.7), "gold")
        self.put(g, rim & (np.abs(z - 7) < 1.6) & (np.mod(x, 11) < 6) & (x > -270) & (x < 205), "oru_glow")
        line = prof(x, [(-300, 8), (-160, 32), (-60, 52), (60, 52), (160, 42), (225, 20)])
        self.put(g, rim & (z > 0) & (np.abs(ay - line) < 1.7), "gold")

    def crescent(self):
        """The wide curved hull, from its front edge to its hollow back."""
        span, sm = 272, 14
        front = [(0, 170), (60, 150), (130, 82), (200, -26), (250, -150), (272, -262)]
        back = [(0, -250), (60, -205), (120, -150), (180, -138), (235, -190), (272, -268)]
        yy = np.arange(0, span + 1.0)
        far = np.arange(-3 * sm, span + 3 * sm + 1)
        k = np.exp(-0.5 * (np.arange(-3 * sm, 3 * sm + 1) / sm) ** 2)
        lead, trail = (np.convolve(np.interp(np.abs(far), *zip(*p)), k / k.sum(), "same")[3 * sm:3 * sm + len(yy)] for p in (front, back))
        thick = np.interp(yy, (0, 70, 160, 272), (32, 26, 17, 2))
        mid = np.interp(yy, (0, 160, 272), (-6, -2, 8))
        g, x, y, z = self.part(trail.min() - 2, lead.max() + 2, -span, span, -42, 34)
        q = np.clip(np.abs(y), 0, span - 1)
        at = lambda a: np.interp(q, yy, a).astype(np.float32)  # noqa: E731
        c = (at(lead) - x) / np.maximum(at(lead) - at(trail), 1)
        cc = np.clip(c, 0, 1)
        shape = np.where(cc < 0.42, np.sqrt(np.clip(1 - ((0.42 - cc) / 0.42) ** 2, 0, 1)), 1 - ((cc - 0.42) / 0.58) ** 2 * 0.86)
        o = z - at(mid)
        on = (c >= 0) & (c <= 1) & (np.abs(o) <= np.maximum(at(thick) * shape, 1.6)) & (g == 0)
        self.skin(g, on, x, y, o < -1.5)
        edge = (at(lead) - x) * at(1 / np.sqrt(1 + np.gradient(lead) ** 2))
        self.put(g, on & (edge < 3.6), "gold")
        self.put(g, on & (np.abs(edge - 19) < 1.3) & (o > 0), "gold")
        self.put(g, on & (np.abs(o) < 1.5) & (edge < 4.2) & (np.mod(np.abs(y) * 1.3 + x * 0.7, 12) < 6.5), "oru_glow")
        hollow = (x - at(trail) < 7) & (q > span * 0.3) & (q < span * 0.74)
        self.put(g, on & hollow, "oru_orchid")
        self.put(g, on & hollow & (x - at(trail) < 4), "oru_pale")

    def prongs(self):
        x0, x1 = 110, 430
        for s in (-1, 1):
            g, x, y, z = self.part(x0, x1, min(s * 24, s * 86), max(s * 24, s * 86), -26, 20)
            t = (x - x0) / (x1 - x0)
            k = np.sqrt(np.clip(1 - t ** 1.9, 0, 1)) * np.clip(t * 5 + 0.35, 0, 1)
            v = (y * s - (62 - 18 * t)) / np.maximum(21 * k, 0.6)
            q = (z + 2 + 4 * t) / np.maximum(18 * k, 0.6)
            on = (v ** 2 + q ** 2 <= 1) & (g == 0)
            self.put(g, on, "oru_lilac2")
            self.put(g, on & (q < -0.25), "oru_plum")
            self.put(g, on & (np.mod(x, 46) < 1.1), "oru_plum3")
            self.put(g, on & (np.abs(q) < 0.13) & (v < 0), "oru_glow")
            self.put(g, on & (np.abs(q) < 0.1) & (v > 0), "gold")
            self.put(g, on & (t > 0.93), "gold")

    def engines(self):
        for y0, z0, r in ENGINES:
            self.bar((-262, y0, z0), (-318, y0, z0), r, "oru_plum2", r * 0.94)
            g, x, y, z = self.part(-362, -300, y0 - r - 9, y0 + r + 9, z0 - r - 9, z0 + r + 9)
            d = np.hypot(y - y0, z - z0)
            w = r * 0.98 + (-314 - x) * 0.1
            self.put(g, (x < -316) & (d < r + 6), None)
            self.put(g, (x < -312) & (x > -346) & (d < w) & (d > w - 3.4), "gunmetal")
            for a in (-320, -344):
                self.put(g, (np.abs(x - a) < 2) & (d < w + 1.2) & (d > w - 3.2), "gold")
            self.put(g, (x < -322) & (x > -340) & (d < w - 3.4) & (d > w - 6), "oru_orchid")
            self.put(g, (x < -313) & (x > -321) & (d < w - 3.4), "neon_pink")
            self.put(g, (x < -313) & (x > -323) & (d < r * 0.4), "fire_white")

    def harbour(self):
        g, x, y, z = self.part(168, 262, -46, 46, -30, 34)
        ay = np.abs(y)
        mouth = (ay / 38) ** 2.6 + (np.abs(z + 1) / 21) ** 2.6
        ring = (mouth <= 1.32) & (x > 206) & (x < 243)
        self.put(g, ring, "gold")
        self.put(g, ring & (mouth > 1.12) & (np.mod(np.arctan2(z, y) * 7, 1) < 0.4), "oru_glow")
        inside = mouth <= 1
        self.put(g, inside, None)
        self.put(g, inside & (x < 176), "oru_glow2")
        floor = inside & (z < DECK + 1) & (x < 243)
        self.put(g, floor, "oru_stone")
        self.put(g, floor & (z > DECK) & ((ay < 1.5) | (np.abs(ay - 20) < 1.2)), "oru_glow")
        # the landing apron, like a tongue
        g, x, y, z = self.part(200, 318, -34, 34, -24, -12)
        w = 30 - np.clip((x - 250) / 62, 0, 1) ** 2 * 22
        on = (np.abs(y) < w) & (x < 312) & (z > -21) & (z < DECK)
        self.put(g, on, "gunmetal")
        self.put(g, on & ((np.mod(y + 40, 12) < 1) | (np.mod(x, 16) < 1)), "gunmetal2")
        self.put(g, on & (np.abs(y) > w - 4), "gold")
        for cx in (226, 262, 292):
            r = np.hypot(x - cx, y)
            self.put(g, on & (z > DECK - 2) & (r < 13), "oru_stone2")
            self.put(g, on & (z > DECK - 2) & (r < 13) & (r > 10.6), "oru_glow")

    # ----------------------------------------------------------- the garden

    def garden(self):
        g, x, y, z = self.part(-150, 192, -50, 50, 10, 80)
        ay, h = np.abs(y), prof(x, TALL)
        w = prof(x, BEDS) - 2
        floor = h - 15
        on = ay < w
        self.put(g, on & (z > floor), None)
        wall = (ay < w + 4) & (ay >= w)
        self.put(g, wall & (z > floor - 4) & (z < h + 4), "gunmetal")
        self.put(g, wall & (z > h + 2) & (z < h + 4.5), "gold")
        ground = on & (z > floor - 6)
        roll = floor + 2 * np.sin(x * 0.09) * np.cos(y * 0.11) + np.clip(ay - 20, 0, 30) * 0.18
        self.put(g, ground & (z < roll), "bark")
        self.put(g, ground & (z < roll) & (z > roll - 2.6), "leaf3")
        self.put(g, ground & (z < roll) & (z > roll - 2.6) & (np.mod(np.floor(x / 5) * 3 + np.floor(y / 5) * 7, 5) < 2), "leaf1")
        stream = np.abs(y - 9 * np.sin(x * 0.035) - 2)
        self.put(g, on & (stream < 4.2) & (z > floor - 3), None)
        self.put(g, on & (stream < 4.2) & (z > floor - 6) & (z < floor - 1), "teal")
        self.put(g, on & (stream < 4.2) & (z > floor - 2) & (z < floor - 1) & (np.mod(x + y, 9) < 1.5), "white2")
        path = np.abs(y + 16 * np.cos(x * 0.03) + 4)
        self.put(g, ground & (z < roll) & (z > roll - 2.6) & (path < 2.6) & (stream > 5), "fabric_oat")
        for bx in (-96, -44, 58, 112):
            q = (np.abs(x - bx) < 3.4) & (ay < 17) & on
            top = floor + 4 - (y / 17) ** 2 * 4
            self.put(g, q & (z < top + 2) & (z > top - 1), "steel2")

    def beds(self, flower=()):
        """Low planting in rows. flower: the colours open now (none: only leaves)."""
        rng = np.random.default_rng(9)
        for bx in range(-120, 170, 17):
            lim = float(prof(bx, BEDS)) - 9
            for s in (-1, 1):
                for y0 in np.arange(15, max(16, lim), 9.5):
                    z0 = float(prof(bx, TALL)) - 13 + max(0, y0 - 20) * 0.18
                    g, x, y, z = self.part(bx - 7, bx + 7, s * y0 - 5, s * y0 + 5, z0 - 5, z0 + 9)
                    dx, dy = np.abs(x - bx), np.abs(y - s * y0)
                    box, soil = (dx < 6.2) & (dy < 3.8), (dx < 5.2) & (dy < 2.8)
                    self.put(g, box & (z < z0 + 2.2), "steel2")
                    self.put(g, soil & (z < z0 + 2.6), "bark2")
                    n = rng.random(g.shape[:2])[:, :, None]
                    kind = int(rng.choice(3, p=(0.4, 0.35, 0.25)))
                    leaf = soil & (z >= z0 + 2.6) & (z < z0 + 3.6 + n * 3.2)
                    self.put(g, leaf, "leaf1")
                    self.put(g, leaf & (z >= z0 + 4), ("leaf1", "leaf3", "ter_grass2")[kind])
                    if flower and rng.random() < 0.8:
                        top = soil & (n > 0.4) & (z >= z0 + 3.2 + n * 3.2) & (z < z0 + 5.4 + n * 3.2)
                        self.put(g, top, flower[int(rng.integers(len(flower)))])
                        self.put(g, top & (n > 0.86), flower[0])
        for i, (x0, y0) in enumerate(((-96, 20), (-52, -25), (22, -28), (76, 27), (128, -18))):
            z0 = float(prof(x0, TALL)) - 14
            self.ball((x0, y0, z0), 9, "oru_lilac2" if i % 2 else "copper")
            self.ball((x0, y0, z0 + 9), 2, "gold")
            g, x, y, z = self.part(x0 - 11, x0 + 11, y0 - 11, y0 + 11, z0 - 2, z0 + 10)
            d = np.sqrt((x - x0) ** 2 + (y - y0) ** 2 + (z - z0) ** 2)
            self.put(g, (d > 7) & (np.abs(z - z0 - 3.5) < 1.8) & (np.mod(np.arctan2(y - y0, x - x0) * 3 / np.pi + 0.2, 1) < 0.42) & (g > 0), "oru_glow")

    def roof(self):
        """The ribs of the glass roof; the panes are too clear to draw but for a glint."""
        g, x, y, z = self.part(-150, 192, -52, 52, 20, 110)
        w, h = prof(x, BEDS) + 2, prof(x, TALL) - 3
        up = 26 * np.sqrt(np.clip(w / 48, 0, 1))
        rise = np.clip(z - h, 0, None) / up
        e = (np.abs(y) / w) ** 2 + rise ** 2
        shell = (e <= 1) & (e > 1 - 5.2 / up) & (z > h)
        a = np.arctan2(rise, np.abs(y) / w)
        hoop = np.mod(x + 124, 26) < 3.2
        self.put(g, shell & (hoop | (a > 1.5) | (np.abs(a - 0.62) < 0.035) | (np.abs(a - 1.1) < 0.035)), "steel2")
        self.put(g, shell & hoop & (np.abs(a - 1.1) < 0.05), "oru_glow")
        glint = (np.mod(x + 124, 26) > 5) & (np.mod(x + 124, 26) < 13) & (np.abs(a - 0.86 - (np.mod(x + 124, 26) - 9) * 0.03) < 0.02) & (y > 0)
        self.put(g, shell & glint, "rock_ice")
        self.put(g, (e <= 1.12) & (e > 0.86) & (z > h) & ((np.abs(x + 60) < 4) | (np.abs(x - 46) < 4)), "gold")

    # -------------------------------------------------------------- the ring

    def ring(self):
        g, x, y, z = self.part(-150, 120, -200, 200, -OZ, NZ - OZ)
        dx, dz = x - RING[0], z - RING[1]
        up, u = -dx * math.sin(LEAN) + dz * math.cos(LEAN), dx * math.cos(LEAN) + dz * math.sin(LEAN)
        d = np.hypot(up, y)
        deg = np.mod(np.degrees(np.arctan2(up, y)), 360)
        hw = 17 - np.clip((d - RR) / 11, 0, 1) * 3
        on = (np.abs(d - RR) < 11) & (np.abs(u) < hw)
        self.put(g, on, "oru_plum")
        self.put(g, on & (np.mod(np.floor(deg / 7.5) * 3, 4) < 1), "oru_plum2")
        self.put(g, on & (np.mod(deg, 7.5) < 0.5), "oru_plum3")
        face = on & (np.abs(u) > hw - 3)
        self.put(g, face, "oru_plum2")
        self.put(g, face & (np.abs(d - RR) > 7.5), "gold")
        self.put(g, on & (d < RR - 8), "gold")
        self.put(g, on & (d < RR - 9) & (np.abs(u) < 7), "oru_glow")
        step = np.mod(deg, 7.5)
        self.put(g, on & (d > RR + 8) & (np.abs(u) < 2.4) & (step > 1.6) & (step < 6), "oru_glow")
        port = np.radians(np.mod(deg, 3.75) - 1.875) * RR
        self.put(g, on & (np.hypot(port, d - RR) < 3) & (np.mod(np.floor(deg / 3.75) * 7, 5) > 0), "oru_glow")
        for q in range(8):
            off = np.abs(np.mod(deg - q * 45 - 22.5 + 180, 360) - 180) * math.pi / 180 * RR
            clasp = (off < 7) & (np.abs(d - RR) < 15) & (np.abs(u) < 21)
            self.put(g, clasp, "gold")
            self.put(g, clasp & (off < 2) & (np.abs(d - RR) > 12), "oru_glow")
        for q in (-20, 20, 160, 200):
            a = math.radians(q)
            s = 1 if math.cos(a) > 0 else -1
            root = np.array((RING[0] + (12 if math.sin(a) < 0 else -12), s * 78, math.sin(a) * 22 + 6))
            tip = np.array(at_ring(a, RR - 9))
            self.bar(root, tip, 6.5, "gold", 4.5)
            self.bar(root + (0, 0, 3.5), tip + (0, 0, 3), 3.4, "oru_glow", 2)

    def lamp(self, lit):
        c, top = at_ring(math.pi / 2, RR - 40), at_ring(math.pi / 2, RR - 10)
        self.bar(top, c, 2.2, "gold")
        self.ball(c, 16, "oru_glow" if lit else "oru_stone2")
        if lit:
            g, x, y, z = self.part(c[0] - 17, c[0] + 17, c[1] - 17, c[1] + 17, c[2] - 17, c[2] + 17)
            self.put(g, (np.mod(np.floor(z / 4), 2) < 1) & (g == M["oru_glow"]), "fire_white")
        for ax in range(3):
            for q in range(64):
                a = q * math.pi / 32
                p = [0, 0, 0]
                p[(ax + 1) % 3], p[(ax + 2) % 3] = math.cos(a) * 23, math.sin(a) * 23
                self.ball(np.array(c) + p, 1.7, "gold")


ENGINES = ((0, 0, 24), (41, -6, 16), (-41, -6, 16))


def at_ring(a, r):
    """The point a round the ring from port, r from its middle."""
    up = math.sin(a) * r
    return (RING[0] - up * math.sin(LEAN), math.cos(a) * r, RING[1] + up * math.cos(LEAN))


# ---------------------------------------------------------------- writing


def wu(v):
    return round(float(v) * WU, 1)


def save(g, name, n=1):
    """Crops a grid to what is in it and writes it as n pieces side by side.
    Returns [name, x, y] of each in world units from the ship's middle."""
    xs, ys, zs = (np.nonzero(g.any(axis=ax))[0] for ax in ((1, 2), (0, 2), (0, 1)))
    out = []
    edges = np.linspace(xs[0], xs[-1] + 1, n + 1).round().astype(int)
    m = V.Model(g.shape[0], ys[-1] + 1 - ys[0], zs[-1] + 2 - zs[0])
    m.g = g[:, ys[0]:ys[-1] + 1, zs[0]:zs[-1] + 2].copy()
    m.sz = m.g.shape[2]
    top = m.data_map(0)
    for k in range(n):
        a, b = edges[k], edges[k + 1]
        sub = m.g[a:b]
        deep = int(np.nonzero(sub.any(axis=(0, 1)))[0].max()) + 2
        W, H = b - a + 2, m.sy + 2
        if W * (deep + 1) > SHEET:
            raise SystemExit("%s: %d x %d layers is wider than %d" % (name, W, deep, SHEET))
        img = np.zeros((H, W * (1 + deep), 4), np.uint8)
        for c in range(W):                     # a column into its neighbours, so no joint is lit
            if 0 <= a + c - 1 < g.shape[0]:
                img[1:-1, c] = top[:, a + c - 1]
        for z in range(min(deep, m.sz)):
            s = sub[:, :, z].T[::-1]
            img[1:-1, W * (1 + z) + 1:W * (2 + z) - 1, 0] = s
            img[1:-1, W * (1 + z) + 1:W * (2 + z) - 1, 3] = np.where(s > 0, 255, 0)
        nm = "%s_%d" % (name, k) if n > 1 else name
        Image.fromarray(img, "RGBA").save(os.path.join(V.OUT, nm + ".png"))
        man = {"name": nm, "voxel": V.VOXEL, "w": int(W), "h": int(H), "pad": 1, "depth": deep, "volume_atlas": True, "fine": FINE,
               "base": int(zs[0] - OZ - DECK), "anchors": {}, "parts": {}}
        with open(os.path.join(V.OUT, nm + ".json"), "w") as f:
            json.dump(man, f, indent=1)
        out.append([nm, wu((a + b) / 2 - OX), wu(-((ys[0] + ys[-1] + 1) / 2 - OY))])
        print("%-22s %dx%dx%d" % (nm, W, H, deep))
    return out


def solid(g, cell=8, most=60):
    """Circles over all of her at your ship's height, biggest first; the
    harbour and the way in stay open."""
    z = OZ + DECK
    on = g[:, :, z + 2:z + 30].any(axis=2)
    x, y = np.arange(NX) + 0.5 - OX, np.arange(NY) + 0.5 - OY
    on &= ~((x[:, None] > 176) & (np.abs(y)[None, :] < 36))
    nx, ny = NX // cell, NY // cell
    c = on[:nx * cell, :ny * cell].reshape(nx, cell, ny, cell).mean(axis=(1, 3)) > 0.4
    px, py = np.meshgrid((np.arange(nx) + 0.5) * cell - OX, (np.arange(ny) + 0.5) * cell - OY, indexing="ij")
    free = np.argwhere(~c)
    fx, fy = px[free[:, 0], free[:, 1]], py[free[:, 0], free[:, 1]]
    gap = np.min(np.hypot(px[..., None] - fx, py[..., None] - fy), axis=2) * c
    left, out = c.copy(), []
    while left.any() and len(out) < most:
        i, j = np.unravel_index(np.argmax(gap * left), gap.shape)
        out.append([wu(px[i, j]), wu(-py[i, j]), wu(gap[i, j])])
        left &= np.hypot(px - px[i, j], py - py[i, j]) > gap[i, j] * 0.8
    return out


def flowers(col):
    """The flowers alone: the garden drawn twice, and what differs."""
    a, b = Ship(), Ship()
    for q, f in ((a, ()), (b, col)):
        q.body()
        q.garden()
        q.beds(f)
        q.roof()
    return np.where(b.g != a.g, b.g, 0).astype(np.uint8)


def main():
    s = Ship()
    s.body()
    s.crescent()
    s.prongs()
    s.engines()
    s.harbour()
    s.garden()
    s.beds()
    s.roof()
    hull = s.g
    r = Ship()
    r.ring()
    low, high = r.g.copy(), r.g
    low[:, :, OZ + CUT:] = 0
    high[:, :, :OZ + CUT] = 0
    # what of the ring is inside the hull is nobody's to see
    low[hull > 0] = 0
    high[hull > 0] = 0
    out = {"fine": FINE, "deck": 0.0, "low": save(low, "vx_fermata_low", 2), "hull": save(hull, "vx_fermata_hull", 9), "high": save(high, "vx_fermata_high", 2)}
    for key, lit in (("lamp", True), ("lamp_off", False)):
        q = Ship()
        q.lamp(lit)
        out[key] = save(q.g, "vx_fermata_" + key)[0]
    for key, col in (("bloom", ("oru_pale", "oru_orchid", "oru_orchid", "neon_pink")), ("bloom_gold", ("fabric_oat", "oru_glow", "gold", "oru_glow"))):
        out[key] = save(flowers(col), "vx_fermata_" + key, 3)
    c = at_ring(math.pi / 2, RR - 40)
    out.update(harbour={"mouth": [wu(312), 0.0], "berth": [wu(226), 0.0], "half": wu(31), "deck": 0.0}, solid=solid(hull),
               light=[wu(c[0]), wu(-c[1]), wu(c[2] - DECK)],
               engines=[[wu(-346), wu(-y), wu(z - DECK), wu(q)] for y, z, q in ENGINES],
               blink=[[wu(-258), wu(-268), wu(12 - DECK)], [wu(-258), wu(268), wu(12 - DECK)], [wu(428), wu(-44), wu(-6 - DECK)], [wu(428), wu(44), wu(-6 - DECK)]],
               reach=wu(440))
    with open(os.path.join(V.OUT, "vx_fermata.json"), "w") as f:
        json.dump(out, f, separators=(",", ":"))


if __name__ == "__main__":
    main()
