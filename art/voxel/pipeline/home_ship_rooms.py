"""What stands inside the Fermata (stations/home_garden.gd), beside what she
shares with the Oruun quarter (oruun.py). Run from the repo root:

    python3 art/voxel/pipeline/home_ship_rooms.py [--fast] [name ...]

vx_fm_bed_green|pink|gold, _v2, _v3   a long bed under the glass, by what flowers
vx_fm_trellis_green|pink|gold         climbers on a steel frame
vx_fm_lamp, vx_fm_lamp_on             the heart of the lamp under her arch
vx_fm_shoot                           the shoot from the Thessil home world
vx_fm_sick                            a bed that will not take
vx_fm_isle, _v2, _v3, _v4             deck plates for the terraces (depth.py build_isle)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer  # noqa: E402
import oruun  # noqa: E402

BLOOM = {"green": (), "pink": ("oru_orchid", "oru_pale", "neon_pink", "oru_orchid"), "gold": ("gold", "ochre2", "fabric_oat", "gold")}
LEAVES = (("leaf1", "leaf3"), ("leaf2", "leaf1"), ("ter_grass2", "leaf3"))
W = 76
TALL = 2.0 / 3.0             # cell of the two pieces too wide and tall for half voxels (finer.py)


class B(oruun.B):
    """oruun.B in fine voxels; everything is still given in world voxels."""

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
        self.m.g[k][on] = finer.M[mat]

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
        self.m.g[k][on] = finer.M[mat]
        if rib:
            self.m.g[k][on & (np.abs(u) < 0.3)] = finer.M[rib]

    def flower(self, c, r, mat, eye):
        """Five petals round an eye, tipped a little to the front."""
        for i in range(5):
            t = i * math.tau / 5 + 0.3
            u, v = math.cos(t) * r * 0.62, math.sin(t) * r * 0.62
            self.bead((c[0] + u, c[1] + v * 0.8, c[2] + v * 0.5), (r * 0.5, r * 0.5, r * 0.4), mat)
        self.bead((c[0], c[1] - 0.2, c[2] + 0.4), max(0.55, r * 0.34), eye)


def tray(b, w=36, d=8.5, seed=1):
    """A long stone trough with a gold lip, lit under the lip, full of soil."""
    x, y, z = b.x, b.y, b.z
    end = np.clip(np.abs(x) - (w - d), 0, None)
    r = np.hypot(end, y)
    b.put((r < d - 0.6) & (z < 1), "oru_plum3")
    b.put((r < d) & (z > 1) & (z < 6.6), "oru_plum2")
    b.put((r < d) & (r > d - 0.7) & (z > 1) & (z < 6.6) & (np.mod(x + 200, 9) < 0.6), "oru_plum3")
    panel = (r < d + 0.1) & (r > d - 0.7) & (z > 3) & (z < 5.4) & (np.mod(x + 199, 9) > 1.4) & (np.mod(x + 199, 9) < 7)
    b.put(panel & (np.mod(x + 199, 9) > 2) & (np.mod(x + 199, 9) < 6.4) & (z > 3.5) & (z < 5), "oru_plum")
    b.put((r < d + 0.1) & (r > d - 0.7) & (z > 1.5) & (z < 2.1) & (np.mod(x + 200, 9) < 5), "oru_glow2")
    b.put((r < d + 0.8) & (z > 6) & (z < 8), "gold2")
    b.put((r < d + 0.8) & (z > 7.4) & (z < 8), "gold")
    b.put((r < d - 0.7) & (z > 4) & (z < 9), 0)
    soil = 6.6 + finer.noise3(b.m.g.shape, 7, seed) * 1.2
    b.put((r < d - 0.7) & (z > 4) & (z < soil), "ter_soil")
    b.put((r < d - 0.7) & (z > soil - 0.6) & (z < soil) & (finer.noise3(b.m.g.shape, 3, seed + 5) > 0.72), "bark2")
    return r


def bed(kind, v):
    b = B(W, 22, 26)
    tray(b, seed=v)
    rnd = random.Random(11 + v)
    spots = [(-32 + k * 64 / 14 + rnd.uniform(-1.4, 1.4), y + rnd.uniform(-1, 1)) for y in (4.6, 0.4, -4.4) for k in range(15)]
    for k, (cx, cy) in enumerate(spots):                       # back row first and tallest
        row = k // 15
        dark, light = LEAVES[(k + v) % 3]
        h = (rnd.uniform(8, 13), rnd.uniform(5.5, 9), rnd.uniform(3, 6))[row]
        kindred = (k * 7 + v * 3) % 5
        tip = (cx + rnd.uniform(-1.4, 1.4), cy + rnd.uniform(-0.8, 0.4), 6.8 + h)
        if kindred == 0 and row:                               # a fan of long blades
            for i in range(7):
                t = math.pi * (0.1 + 0.8 * i / 6)
                b.leaf((cx, cy, 6.6), (cx + math.cos(t) * h * 0.8, cy - 0.6 + 0.4 * (i % 2), 7 + math.sin(t) * h), 0.7, light if i % 2 else dark)
        else:                                                  # a stem with leaves in pairs
            b.m.bar((cx, cy, 6.4), tip, 0.45, "leaf2", 0.35)
            n = max(2, int(h / 2.4))
            for i in range(n):
                u = (i + 0.4) / n
                p = [cx + (tip[0] - cx) * u, cy + (tip[1] - cy) * u, 6.8 + h * u]
                t, long = rnd.uniform(0, math.pi), (3.8 - 1.6 * u) * rnd.uniform(0.85, 1.2)
                for s in (0, math.pi):
                    q = (p[0] + math.cos(t + s) * long, p[1] + math.sin(t + s) * long * 0.7 - 0.3, p[2] + rnd.uniform(-0.2, 1.2))
                    b.leaf(p, q, 1.25 - 0.4 * u, light if i % 2 else dark, "leaf2" if i % 2 else None, 0.3)
        if BLOOM[kind] and k % 4 != 1:
            c = BLOOM[kind][(k + v) % 4]
            b.flower((tip[0], tip[1] - 0.3, tip[2] + 0.5), rnd.uniform(1.5, 2.3), c, "oru_glow")
        elif not BLOOM[kind] and k % 3 == 0:                   # shut buds, waiting
            b.bead((tip[0], tip[1], tip[2] + 0.6), (0.7, 0.7, 1.1), "oru_lilac2")
            b.bead((tip[0], tip[1], tip[2]), 0.7, "leaf2")
    for k in range(16):                                        # something low spills over the lip
        cx = rnd.uniform(-29, 29)
        for i in range(3):
            q = (cx + rnd.uniform(-1.6, 1.6), -8.8 - rnd.uniform(0, 0.7), 7.6 - i * 1.4)
            b.leaf((cx, -7.4, 7.8), q, 0.8, rnd.choice(("leaf1", "leaf3")))
    return b.m


def sick():
    """The bed that will not take: bare stalks bent over, leaves fallen."""
    b = B(W, 22, 18)
    tray(b, seed=9)
    x, y, z = b.x, b.y, b.z
    crack = np.abs(finer.noise3(b.m.g.shape, 6, 21) - 0.5) < 0.035
    b.put(crack & (z > 6) & (np.hypot(np.clip(np.abs(x) - 27.5, 0, None), y) < 7.6), "umbra_black", "solid")
    rnd = random.Random(77)
    for k in range(26):
        cx, cy = -32 + k * 2.5 + rnd.uniform(-0.8, 0.8), rnd.uniform(-5.4, 5.4)
        h, lean = rnd.uniform(3.4, 8), rnd.uniform(1.6, 4.6) * rnd.choice((-1, 1))
        top = (cx + lean * 0.35, cy, 6.8 + h)
        end = (cx + lean, cy - 0.6, 6 + h * 0.62)
        b.m.bar((cx, cy, 6.4), top, 0.5, "bark", 0.42)
        b.m.bar(top, end, 0.42, "ochre2" if k % 3 else "bark", 0.36)
        b.leaf(end, (end[0] + lean * 0.25, end[1] - 0.4, max(7, end[2] - 2.6)), 1.1, rnd.choice(("th_oat2", "ter_grass3", "ochre2")))
        if k % 3 == 0:
            b.leaf(top, (top[0] - lean * 0.7, cy - 0.4, top[2] - 1.8), 0.8, "ter_grass3")
        fx, fy = rnd.uniform(-32, 32), rnd.uniform(-5.6, 5.6)
        b.leaf((fx, fy, 7.8), (fx + rnd.uniform(-2, 2), fy + rnd.uniform(-1.6, 1.6), 7.8), 0.8, rnd.choice(("bark", "ochre2", "th_oat2")))
    return b.m


def trellis(kind):
    b = B(92, 14, 66, TALL)
    x, y, z = b.x, b.y, b.z
    up = 60 * np.sqrt(np.clip(1 - (x / 44.0) ** 2, 0, 1))
    inside = z < up
    b.put((np.abs(y) < 0.7) & inside & (np.abs(np.mod(x + 44, 11) - 5.5) > 5.1), "steel2")                # uprights
    b.put((np.abs(y - 0.7) < 0.7) & inside & (np.abs(np.mod(z, 13) - 6.5) > 6.1), "steel2")               # and rails
    q = np.hypot(x / 44.0, z / 60.0)
    rim = np.abs(q - 1) * 50 * np.hypot(x / 44.0, z / 60.0)
    b.put((np.abs(y) < 1.6) & (rim < 1.5), "gold2")
    b.put((np.abs(y) < 2.3) & (rim < 0.7), "gold")
    b.put(b.box(-44, 44, -5, 5, 0, 4), "oru_plum2")
    b.put(b.box(-44.7, 44.7, -5.7, 5.7, 3.4, 4.8), "gold2")
    b.put(b.box(-43, 43, -4, 4, 3.4, 5), "ter_soil")
    b.put(b.box(-43, 43, -5.4, -4.6, 1.2, 2) & (np.mod(x + 200, 8) < 5), "oru_glow2")
    rnd = random.Random(5)
    for k in range(11):
        cx = -39 + k * 7.8
        top = 58 * math.sqrt(max(0.05, 1 - (cx / 44.0) ** 2))
        n = max(4, int(top / 5.4))
        pts = [(cx + math.sin(i * 1.1 + k) * 2.6 * (i > 0) + rnd.uniform(-0.8, 0.8), -1.6 + 0.6 * math.cos(i * 1.7), 4 + (top - 5) * i / n) for i in range(n + 1)]
        for i, (p, q) in enumerate(zip(pts, pts[1:])):
            b.m.bar(p, q, 0.95 - 0.35 * i / n, "bark" if i < 2 else "leaf2")
        for i, p in enumerate(pts[1:]):
            for j in range(4):
                s = 1 if j % 2 else -1
                o = (p[0], p[1] - 0.4, p[2] + (j - 1.5) * 1.3)
                tip = (o[0] + s * rnd.uniform(2.8, 4.6), o[1] - rnd.uniform(0.4, 1.8), o[2] - rnd.uniform(0.2, 2.6))
                b.leaf(o, tip, 1.5, ("leaf1", "leaf3", "leaf2", "leaf3")[(i + j + k) % 4])
            if BLOOM[kind] and rnd.random() < 0.8:
                b.flower((p[0] + rnd.uniform(-2.6, 2.6), -4.4, p[2] + rnd.uniform(-1, 1)), rnd.uniform(1.9, 2.6), BLOOM[kind][rnd.randrange(4)], "oru_glow")
            elif not BLOOM[kind] and i % 3 == 1:
                b.bead((p[0] + 1.6, -4, p[2] - 0.6), (0.75, 0.75, 1.2), "oru_lilac2")
    return b.m


def lamp(on):
    b = B(70, 46, 92, TALL)
    x, y, z = b.x, b.y, b.z
    turn = np.arctan2(y * 1.55, x) / math.tau
    b.put(b.drum(0, 0, 25, 0, 3, 16), "oru_stone3")
    b.put(b.drum(0, 0, 24.3, 3, 4, 15.4), "oru_stone")
    b.put(b.drum(0, 0, 25, 0, 4, 16) & ~b.drum(0, 0, 24.2, 0, 4, 15.3) & (np.mod(turn * 20, 1) < 0.09), "oru_stone2")
    b.put(b.drum(0, 0, 21, 4, 9, 13), "oru_plum2")
    flute = b.drum(0, 0, 21, 4.7, 7.4, 13) & ~b.drum(0, 0, 20, 4, 9, 12.2)
    b.put(flute & (np.mod(turn * 32, 1) < 0.45), "oru_plum3")
    b.put(flute & (np.abs(np.mod(turn * 8, 1) - 0.5) < 0.07), "oru_glow" if on else "oru_glow2")
    b.put(b.drum(0, 0, 21.8, 7.6, 9.4, 13.8), "gold2")
    b.put(b.drum(0, 0, 21.8, 8.7, 9.4, 13.8) & ~b.drum(0, 0, 20.4, 8, 10, 12.6), "gold")
    b.put(b.drum(0, 0, 20.4, 8.7, 9.4, 12.6), "oru_plum2")
    b.put(b.drum(0, 0, 9.4, 9, 11, 7), "gold2")
    b.put(b.drum(0, 0, 8, 11, 20, 6), "oru_plum")
    b.put(b.drum(0, 0, 8, 12, 19, 6) & ~b.drum(0, 0, 7.1, 11, 20, 5.1) & (np.mod(turn * 12, 1) < 0.2), "oru_plum2")
    for s in (-1, 1):                                          # two arms holding the globe
        b.put(b.rod([(0, 0, 16), (s * 12, 0, 18), (s * 21, 0, 23), (s * 27, 0, 31), (s * 29.4, 0, 41), (s * 29, 0, 50), (s * 28, 0, 58)], 3.3, 2.0), "oru_plum")
        b.put(b.rod([(s * 12, -2.6, 18.6), (s * 21, -2.6, 23.8), (s * 26.6, -2.4, 31.4), (s * 28.8, -2.0, 41), (s * 28.4, -1.7, 50)], 0.75), "gold")
        b.put(b.rod([(s * 28, 0, 54), (s * 20, 0, 54)], 1.6), "gold2")
        b.put(b.rod([(s * 24, 0, 54), (s * 22.6, 0, 54)], 2.4), "gold")
        b.put(b.ball((s * 28, 0, 60), 2.6), "gold")
        b.put(b.rod([(s * 28, 0, 62), (s * 28, 0, 65)], 1.0, 0.7), "gold2")
    r = np.sqrt(x ** 2 + y ** 2 + (z - 54) ** 2)
    glass = r < 20
    lat, lon = np.arcsin(np.clip((z - 54) / np.maximum(r, 1e-6), -1, 1)), np.arctan2(y, x)
    pane = (np.abs(np.mod(lon / math.tau * 10, 1) - 0.5) > 0.47) | (np.abs(np.mod(lat / math.pi * 6 + 0.5, 1) - 0.5) > 0.47)      # leaded panes
    if on:
        b.put(glass, "oru_glow")
        b.put(b.ball((-3, -8, 57), 12.6) & glass, "fire_white")
        b.put(glass & (r > 18.8) & pane, "oru_glow2")
    else:
        b.put(glass, "oru_stone2")
        b.put(b.ball((-6, -14, 62), 6) & glass, "oru_stone3")
        b.put(b.ball((-7, -15, 63), 3) & glass, "oru_lilac2")
        b.put(glass & (r > 18.8) & pane, "oru_stone")
        b.put(b.ball((0, -17, 47), 4.6) & glass & (r > 18.8) & ~pane, "oru_glow2")            # a last ember, low in it
    ring = np.abs(r - 23) < 1.0
    b.put(ring & (np.abs(y * 0.9 + (z - 54) * 0.45) < 1.1), "gold")
    b.put(ring & (np.abs(y * 0.5 - (z - 54) * 0.87) < 1.1), "gold")
    b.put(ring & (np.abs(x) < 1.1), "gold2")
    b.put(b.ball((0, 0, 78), 2), "gold")
    return b.m


def shoot():
    """The shoot from the Thessil home world, in a bowl of its own."""
    b = B(26, 18, 30)
    x, y, z = b.x, b.y, b.z
    t = np.arctan2(y * 1.45, x) / math.tau
    b.put(b.drum(0, 0, 8, 0, 1.4, 5.4), "oru_stone2")
    k = 0.74 + 0.26 * np.clip((z - 1) / 5.0, 0, 1) ** 0.6
    b.put((np.hypot(x / 11, y / 7.5) < k) & (z > 1) & (z < 7), "oru_stone3")
    b.put((np.hypot(x / 11, y / 7.5) < k) & (np.hypot(x / 11, y / 7.5) > k - 0.08) & (z > 2.4) & (z < 5.4) & (np.mod(t * 18, 1) < 0.35), "oru_stone")
    b.put(b.drum(0, 0, 11.6, 6, 8, 8), "gold2")
    b.put(b.drum(0, 0, 11.6, 7.4, 8, 8), "gold")
    b.put(b.drum(0, 0, 10.4, 6, 9, 6.9), 0)
    b.put(b.drum(0, 0, 10.4, 5, 7.4, 6.9), "ter_soil")
    rnd = random.Random(3)
    for i in range(26):                                        # moss and a few pebbles
        a, d = rnd.uniform(0, math.tau), rnd.uniform(0.3, 0.9)
        b.bead((math.cos(a) * 10 * d, math.sin(a) * 6.3 * d, 7.3), (1.4, 1.1, 0.7), rnd.choice(("leaf1", "leaf3", "leaf3", "oru_stone3")))
    stem = [(0, 0, 7), (0.7, 0, 11), (0.6, 0, 15), (-0.6, 0, 19), (-0.5, 0, 22)]
    for i, (p, q) in enumerate(zip(stem, stem[1:])):
        b.m.bar(p, q, 1.0 - i * 0.12, "leaf3")
    for s, h, n in ((-1, 12, 7.4), (1, 14.6, 7.8), (-1, 17.6, 6.4), (1, 19.8, 5.2)):
        o = (0.4 if h < 17 else -0.5, 0, h)
        b.m.bar(o, (o[0] + s * 1.6, -0.3, h + 1), 0.45, "leaf1")
        b.leaf((o[0] + s * 1.2, -0.3, h + 0.8), (o[0] + s * n, -1.6, h + 2.4), 1.9, "leaf3" if s > 0 else "leaf1", "ter_grass2", -0.8)
    for i in range(6):                                         # the bud, open a crack and shining
        a = i * math.tau / 6
        b.leaf((-0.5 + math.cos(a) * 0.9, math.sin(a) * 0.9, 21.6), (-0.5 + math.cos(a) * 1.3, math.sin(a) * 1.3, 26), 1.0, "leaf3" if i % 2 else "ter_grass2")
    b.bead((-0.5, 0, 24), (1.3, 1.3, 2.4), "oru_glow")
    return b.m


def isle(v):
    """Metal plates, one or two to a tile, riveted at the corners."""
    m = finer.Model(16, 16, 4)
    m.soft = False
    X, Y = finer.K.xy(m)
    m.box(-8, -8, 0, 8, 8, 2, "oru_stone3")
    if v in (1, 2):                                           # a plate of another tone
        m.col((X > 0) if v == 1 else (Y > 0), 1.5, 2, "oru_stone")
    seam = (X < -7.5) | (Y < -7.5)
    if v in (1, 2):
        seam = seam | ((np.abs(X - 0.25) < 0.3) if v == 1 else (np.abs(Y - 0.25) < 0.3))
    m.col(seam, 1.5, 2, "oru_stone2")
    lip = ((X > -7.5) & (X < -7) & (Y > -7.5)) | ((Y > 7.4) & (X > -7.5))
    m.col(lip & ~seam, 1.5, 2, "oru_stone")
    for x in (-5.5, 5.5):
        for y in (-5.5, 5.5):
            q = np.maximum(np.abs(X - x), np.abs(Y - y))
            m.col(q < 0.6, 1.5, 2, "oru_stone2")
            m.col((np.abs(X - x + 0.25) < 0.3) & (np.abs(Y - y - 0.25) < 0.3), 1.5, 2, "oru_pale")
    if v == 3:                                                # a light let into the plate
        m.col((np.abs(X) < 4.1) & (np.abs(Y) < 1.6), 1.5, 2, "oru_stone2")
        m.col((np.abs(X) < 3.5) & (np.abs(Y) < 1.0), 1.5, 2, "oru_glow2")
    return m


MODELS = {"vx_fm_lamp": lambda: lamp(False), "vx_fm_lamp_on": lambda: lamp(True), "vx_fm_shoot": shoot, "vx_fm_sick": sick}
for _v in range(4):
    MODELS["vx_fm_isle" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: isle(v)
for _k in BLOOM:
    MODELS["vx_fm_trellis_" + _k] = lambda k=_k: trellis(k)
    for _v in range(3):
        MODELS["vx_fm_bed_%s%s" % (_k, "_v%d" % (_v + 1) if _v else "")] = lambda k=_k, v=_v: bed(k, v)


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
