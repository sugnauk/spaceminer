"""The ground of the places where the planet giants are fought, whole, as one picture each
(godot/src/planets/giants/den_floor.gd): built block by block with scene3d.py and lit once, so a phone
only has to draw a picture.

    worm      rippled dunes, black iron sand in their troughs, pebbles with a tail of sand
    kraken    clear ice with cracks and bubbles in it, snow blown over it in tongues
    stone     split slate, rain standing in its hollows, moss in the joints
    spotted   terraces of indigo rock with pale rims, still pools between them

Writes godot/assets/places/<place>.webp, a pixel half a voxel (0.75 of a game unit), and <place>_map.png,
a quarter of that: red how high the ground stands there (128 level, a step 0.25 of a game unit), green
what isn't firm ground there (water, clear ice), blue the place's own (worm: how
soft the sand is, kraken: where the lake is, stone: lightning glass). What stands on it is not here: boss_cover.py,
boss_plants.py. SPOTS are the slabs of giants.gd KINDS, which the ground makes room for.

    python3 art/voxel/pipeline/boss_ground.py worm [--small out.png]      (needs numba)
"""
import math
import os
import sys

import numba as nb
import numpy as np
from PIL import Image, ImageFilter

import scene3d as S
from scene3d import M, _h, mat, noise2, vn

OUT = os.path.join(os.path.dirname(__file__), "../../../godot/assets/places")
W, H = 4096, 1536                 # the picture: all of the map's width, 48 of its rows
EDGE = 80                         # more ground than is seen, for what stands in from there
TAN = math.tan(math.radians(42))
NX, NY = W, H + 2 * EDGE
X, Y = (q.astype(np.float32) for q in np.mgrid[0:NX, 0:NY])       # y goes up the picture
FIELD = (448, 64, 3200, 1280)     # the field in the picture: 14 tiles in, 2 down
WORM = ((0.12, 0.3), (0.31, 0.77), (0.41, 0.2), (0.63, 0.79), (0.77, 0.27), (0.91, 0.72))


def at(u, v):
    """A place in the field, as the game counts them, in cells here."""
    return FIELD[0] + FIELD[2] * u, NY - EDGE - FIELD[1] - FIELD[3] * v


def wide(sc, seed):
    return noise2(NX, NY, sc, seed)


@nb.njit(cache=True, parallel=True)
def voro(nx, ny, sc, seed, warp):
    """The nearest of scattered points: its number, how far the border is, where it lies."""
    I = np.zeros((nx, ny), np.int64)
    E, CX, CY = np.zeros((nx, ny), np.float32), np.zeros((nx, ny), np.float32), np.zeros((nx, ny), np.float32)
    for x in nb.prange(nx):
        for y in range(ny):
            px = x + (vn(x / sc * 1.7, y / sc * 1.7, .5, seed + 3) - .5) * warp
            py = y + (vn(x / sc * 1.7, y / sc * 1.7, 9.5, seed + 4) - .5) * warp
            i, j = math.floor(px / sc), math.floor(py / sc)
            b1 = b2 = 1e9
            n = 0
            ax = ay = bx = by = 0.
            for a in range(-2, 3):
                for b in range(-2, 3):
                    qx = (i + a + .1 + .8 * _h(i + a, j + b, 1, seed)) * sc
                    qy = (j + b + .1 + .8 * _h(i + a, j + b, 2, seed)) * sc
                    d = (qx - px) ** 2 + (qy - py) ** 2
                    if d < b1:
                        b2, bx, by = b1, ax, ay
                        b1, ax, ay = d, qx, qy
                        n = (i + a + 64) * 4096 + j + b + 64
                    elif d < b2:
                        b2, bx, by = d, qx, qy
            I[x, y], CX[x, y], CY[x, y] = n, ax, ay
            E[x, y] = (b2 - b1) / (2 * math.sqrt((ax - bx) ** 2 + (ay - by) ** 2) + 1e-6)
    return I, E, CX, CY


@nb.njit(cache=True, parallel=True)
def turned(nx, ny, sc, seed, warp):
    """noise2 with no sides to it: turned, and pulled about."""
    o = np.zeros((nx, ny), np.float32)
    for x in nb.prange(nx):
        for y in range(ny):
            p, q = (x * .82 + y * .57) / sc, (y * .82 - x * .57) / sc
            a, b = vn(p * 1.3, q * 1.3, 3.5, seed + 1) - .5, vn(p * 1.3, q * 1.3, 7.5, seed + 2) - .5
            o[x, y] = vn(p + a * warp + 90, q + b * warp + 90, 1.5, seed)
    return o


def soft(sc, seed, warp=1.2):
    return turned(NX, NY, sc, seed, warp)


def rnd(i, k):
    """A number 0..1 for each cell of voro()."""
    v = np.sin(i * 12.9898 % 6283.0 + k * 78.233) * 43758.5453
    return v - np.floor(v)


def pick(v, names):
    """0..1 to a colour of the row."""
    t = np.array([M[n] for n in names], np.uint16)
    return t[np.clip((v * len(names)).astype(int), 0, len(names) - 1)]


@nb.njit(cache=True, parallel=True)
def _seen(G, H, W, oy, k, top):
    """What each pixel of the picture shows: the same way down as scene3d.py _render."""
    out = np.zeros((H, W), np.uint16)
    for v in nb.prange(H):
        for x in range(W):
            gy = oy - v
            iy, iz = int(math.floor(gy - top * k)), top - 1
            while iz >= 0 and iy < G.shape[1]:
                if iy >= 0 and G[x, iy, iz] != 0:
                    out[v, x] = G[x, iy, iz]
                    break
                if (gy - (iy + 1)) / k > iz:
                    iy += 1
                else:
                    iz -= 1
    return out


class Place(S.Scene):
    base = 26                     # the level the game knows
    tall = 72

    def __init__(s, seed):
        super().__init__(NX, NY, s.tall)
        s.r = np.random.default_rng(seed)
        s.dith = np.random.default_rng(9).random((NX, NY)).astype(np.float32)

    def land(s, h, top, under):
        s.H = np.clip(h, 2, s.tall - 2)
        S._ground(s.g, s.H.astype(np.int64), top.astype(np.uint16), under.astype(np.uint16) if hasattr(under, "shape") else np.full((NX, NY), M[under], np.uint16))

    def pebble(s, x, y, r, m, flat=.7):
        a = s.r.uniform(0, math.tau)
        B = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
        s.blob((x, y, s.at(x, y) + r * flat * .25), (r, r * s.r.uniform(.6, .95), r * flat), m, f=B, pw=3.2, rough=r * .22, sc=4)

    def spot(s):
        return s.r.uniform(0, NX), s.r.uniform(0, NY)

    def shot(s, name, sun, sunc, amb, fill, runny=(), loose=None, small=None):
        """The picture, and the map that goes with it. runny: colours that aren't firm ground."""
        sun = np.array(sun, float) / np.linalg.norm(sun)
        oy = NY - EDGE + s.base * TAN
        L = np.array(s.lights, float).reshape(-1, 7)
        col, glow, _ = S._render(s.g, s.g, W, H, 1.0, 0.0, float(oy), TAN, 1.0, sun, np.array(sunc, float), np.array(amb, float),
                                 np.array(fill, float), S.RGB.astype(float), S.EMIT.astype(float), S.METAL.astype(float), L, 0.0, s.tall, 0)
        g = Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).resize((W // 4, H // 4), Image.BILINEAR)
        for r, k in ((3, .5), (10, .45)):
            col = col + np.asarray(g.filter(ImageFilter.GaussianBlur(r)).resize((W, H), Image.BILINEAR), np.float32) / 255 * k
        col = 1.12 * col / (1 + .16 * col)
        img = Image.fromarray((np.clip(col, 0, 1) ** .86 * 255).astype(np.uint8))
        if small:
            img.save(small)
        else:
            os.makedirs(OUT, exist_ok=True)
            img.save(os.path.join(OUT, name + ".webp"), quality=90, method=6)
        seen = _seen(s.g, H, W, oy, TAN, s.tall)
        wet = np.isin(seen, [M[c] for c in runny])
        h = np.clip(128 + (s.H - s.base) * .75 / .25, 0, 255)[:, EDGE:NY - EDGE].T[::-1]
        ls = (loose if loose is not None else np.zeros((NX, NY)))[:, EDGE:NY - EDGE].T[::-1]
        ch = [Image.fromarray(np.ascontiguousarray(q).astype(np.uint8)).resize((W // 4, H // 4), Image.BOX) for q in (h, wet * 255, ls * 255)]
        if not small:
            Image.merge("RGB", ch).save(os.path.join(OUT, name + "_map.png"))


def room(spots, rx, ry):
    """1 where something of the game's own stands, thinning out round it."""
    o = np.zeros((NX, NY), np.float32)
    for u, v in spots:
        x, y = at(u, v)
        o = np.maximum(o, np.clip(1.7 - np.hypot((X - x) / rx, (Y - y) / ry), 0, 1))
    return o


def about(spots, rx, ry, sc, seed):
    """How far it is to the nearest of them, 1 at rx, ry, along a ragged line; and which way."""
    q, a = np.full((NX, NY), 9., np.float32), np.zeros((NX, NY), np.float32)
    for u, v in spots:
        x, y = at(u, v)
        d = np.hypot((X - x) / rx, (Y - y) / ry)
        a = np.where(d < q, np.arctan2(Y - y, X - x), a)
        q = np.minimum(q, d)
    return q + (soft(sc, seed) - .5) * .5, a


def worm(small):
    for n, c in (("w1", "#f5b272"), ("w2", "#e48f52"), ("w3", "#d2753c"), ("w4", "#a94f28"), ("w5", "#7f3820"), ("w6", "#542920"),
                 ("r1", "#cf8f62"), ("r2", "#b8785c"), ("r3", "#98594a"), ("r4", "#d99a58"), ("r5", "#5f3530")):
        mat(n, c)
    s = Place(7)
    s.base = 19
    wx, wy = .86, -.5                                                # the way the wind goes
    along = X * wx + Y * wy

    def dunes(sc, seed, bend):
        """Long crests across the wind: up gently, down steeply."""
        t = (along / sc + (wide(300, seed) - .5) * bend + (wide(110, seed + 1) - .5) * bend * .28) % 1.0
        return np.where(t < .76, (t / .76) ** 1.5, 1 - np.clip((t - .76) / .24, 0, 1) ** .8), t
    d1, t1 = dunes(330, 3, 2.2)
    d2, _ = dunes(150, 13, 1.6)
    big = np.clip(wide(420, 5) * 1.5 - .35, 0, 1)
    still = 1 - .92 * room(WORM, 175, 125)
    tall = (.62 + .38 * big) * still
    h = 15 + d1 * 40 * tall + d2 * 6 * still
    a = (wide(170, 21) - .5) * 2.6 + (wide(45, 22) - .5) * .5
    rp = np.sin(along / 2.0 + a * 9)
    lee = np.where(t1 > .76, 0, 1)
    calm = np.clip(wide(260, 25) * 1.9 - .30, .12, 1)                # the wind combs some of it hard, some hardly
    h = h + rp * 1.05 * lee * (.3 + wide(90, 24)) * calm
    v = .47 + .31 * rp * lee * calm + (s.dith - .5) * .34 + (wide(60, 41) - .5) * .5 - d1 * .16
    T = pick(1 - np.clip(v, 0, .999), ("w1", "w2", "w2", "w3", "w3", "w4"))
    steep = (t1 > .76) & (d1 * tall > .1)
    T = np.where(steep, pick(s.dith * .6 + wide(14, 43) * .4, ("w3", "w4", "w4", "w3")), T)
    iron = (soft(140, 51) + .25 * wide(20, 52) + (s.dith - .5) * .16 > .80) & (rp < .15)
    T = np.where(iron, pick(s.dith, ("w5", "w4", "w5", "w6")), T)
    # the shelves run on round the cover, broken up, with sand between the plates; and a few that are nearly gone
    q, _ = about(WORM, 142, 99, 90, 61)
    q2, _ = about(WORN, 120, 84, 90, 63)
    I, E, CX, CY = voro(NX, NY, 62, 23, 44)
    left = np.maximum(np.where(q > .8, 1.32 - (q - 1) * .82, 0), 1.0 - q2 * .55)
    plate = (rnd(I, 1) < left) & (E > 1.5)
    ph = 21 + np.clip(2.2 - q, 0, 1.2) * 6 + rnd(I, 2) * 5 + (X - CX) * (rnd(I, 3) - .5) * .16 + (Y - CY) * (rnd(I, 4) - .5) * .16 + np.floor(wide(26, 65) * 3) * 1.6 + (wide(8, 66) - .5) * 1.5
    ph = np.where(q2 < 1.8, np.maximum(ph, h + 2 + rnd(I, 2) * 5), ph)
    plate &= ph > h
    h = np.where(plate, ph, np.where((rnd(I, 1) < left) & (E <= 1.5), h - 4, h))
    v = wide(30, 67) * .55 + rnd(I, 5) * .45 + (s.dith - .5) * .25
    T = np.where(plate, pick(np.clip(v, 0, .999), ("r5", "r3", "r2", "r3", "r2", "r1", "r4")), T)
    T = np.where(plate & (soft(34, 68) + (s.dith - .5) * .2 > .70), pick(s.dith, ("w3", "w2", "w3")), T)
    lee = np.where(plate, 0, lee)
    s.land(h, T, np.where(plate, M["r3"], M["w4"]))
    for _ in range(1500):                                            # rubble at their feet
        x, y = s.spot()
        if .2 < left[int(x), int(y)] < .8:
            s.pebble(x, y, s.r.uniform(2.5, 8), ("r2", "r3", "r1"), .6)
    for _ in range(2000):
        x, y = s.spot()
        s.pebble(x, y, s.r.uniform(1.5, 4.5), ("r3", "r5", "r2"), .8)
        s.bar((x, y, s.at(x, y)), (x + 18 * wx, y + 18 * wy, s.at(x + 18, y - 9)), 1.6, "w1", r2=.4)
    s.shot("worm", (-.66, .36, .40), (1.72, 1.36, .98), (.27, .25, .36), (.26, .23, .24), loose=lee, small=small)


RAY = ((0.13, 0.42), (0.31, 0.66), (0.37, 0.22), (0.63, 0.24), (0.69, 0.68), (0.87, 0.40))
CAMP = ((.5, .94), (.54, .96), (.46, .95))
RIDGES = (((.05, .62), (.13, .70), (.20, .66)), ((.44, .84), (.51, .79), (.58, .82)), ((.47, .12), (.54, .17), (.59, .13)), ((.21, .38), (.25, .46), (.24, .53)),
          ((.76, .44), (.79, .52), (.78, .60)), ((.90, .72), (.96, .66)), ((.49, .47), (.54, .50)))
WORN = ((.03, .55), (.21, .06), (.27, .95), (.50, .50), (.53, .05), (.74, .55), (.80, .97), (.98, .30))      # shelves the sand has nearly taken
KRAKEN = ((0.14, 0.38), (0.33, 0.70), (0.35, 0.21), (0.66, 0.24), (0.69, 0.70), (0.87, 0.42))


def kraken(small):
    for n, c, e in (("i0", "#0a2233", 0), ("i1", "#0f3145", 0), ("i2", "#16455c", 0), ("i3", "#1f5f78", 0), ("i4", "#2f8199", 0), ("i5", "#6fb6c9", 0),
                    ("i6", "#b9e2ea", 0), ("i7", "#e8fafc", 0), ("s1", "#c3d3e4", 0), ("s2", "#a9bfd6", 0), ("s3", "#8aa4c3", 0),
                    ("b1", "#a5dff0", 0), ("b2", "#5fb6d4", 0), ("b3", "#2f86ad", 0), ("b4", "#d8f3fa", 0)):
        mat(n, c, e)
    s = Place(11)
    T = pick(np.clip((wide(260, 3) * .65 + wide(70, 4) * .25 + s.dith * .1) * 1.25 - .12, 0, .999), ("i0", "i0", "i1", "i1", "i2", "i2", "i3"))

    def cracks(T, sc, seed, warp, w, cols, deep):
        """A net of them, each a white sheet that leans down into the ice."""
        _, E, _, _ = voro(NX, NY, sc, seed, warp)
        for d, c in ((3, cols[2]), (2, cols[1]), (1, cols[0])):
            F = np.roll(np.roll(E, -d * deep, 1), d * deep // 2, 0)
            T = np.where((F < w * (1 + .35 * d)) & (s.dith < .95 - .12 * d), M[c], T)
        return np.where(E < w, M["i7"], T), E
    T, _ = cracks(T, 66, 21, 46, .55, ("i4", "i3", "i2"), 2)
    T, E = cracks(T, 215, 5, 120, 1.5, ("i5", "i4", "i3"), 4)
    feather = (E < 26) & (wide(7, 33) + E / 40 < .62) & (wide(90, 34) > .45)
    T = np.where(feather & (s.dith < .7), M["i4"], T)
    much = wide(120, 44) * .8 + wide(30, 45) * .2
    for _ in range(6200):                                            # bubbles, flat white discs one over another
        x, y = s.r.uniform(20, NX - 20), s.r.uniform(20, NY - 20)
        if much[int(x), int(y)] < .55:
            continue
        r, n = s.r.uniform(2, 11) * s.r.uniform(.5, 1), int(s.r.integers(2, 6))
        for k in range(n - 1, -1, -1):
            q, a, b = r * (1 - .13 * k) * s.r.uniform(.8, 1.1), x + k * 1.6, y - k * 4.6
            x0, x1, y0, y1 = int(max(0, a - 13)), int(min(NX, a + 14)), int(max(0, b - 13)), int(min(NY, b + 14))
            d = np.hypot(X[x0:x1, y0:y1] - a, (Y[x0:x1, y0:y1] - b) * 1.05)
            t = T[x0:x1, y0:y1]
            t[d < q] = M[("i7", "i6", "i5", "i4", "i3")[min(k, 4)]]
            if k < 2:
                t[(d < q * .72) & (d > q * .5)] = M[("i6", "i5")[k]]
    # the lake, and snow blown over it in long tongues with a carved edge
    cx, cy = at(.5, .455)
    r = (np.abs((X - cx) / (FIELD[2] * .475)) ** 3 + np.abs((Y - cy) / (FIELD[3] * .405)) ** 3) ** (1 / 3)
    lake = np.clip(.5 + (1 + .20 * (soft(260, 60) * 2 - 1) - r) * 4.2, 0, 1)
    ax, ay = .94, -.34
    U, V = X * ax + Y * ay, -X * ay + Y * ax

    def blown(sc, seed):
        return noise2(5200, 5200, sc, seed)[np.clip((U / 3.2 + 900).astype(int), 0, 5199), np.clip((V + 900).astype(int), 0, 5199)]
    q = blown(56, 53) * .55 + blown(17, 54) * .2 + wide(210, 55) * .45 - .70 + np.clip(1.12 - lake * 2, 0, 1) * .62
    snow = q > 0
    w = np.sin(U / 5.5 + wide(70, 57) * 13 + V * .05)
    shore = np.clip(1 - lake * 2, 0, 1)
    h = np.clip(q * 85, 0, 9) + shore * (6 + 12 * wide(130, 61)) * snow + np.where(snow, w * 1.1 * np.clip(q * 9, 0, 1), 0)
    T = np.where(snow, pick(np.clip(.32 - w * .22 + (s.dith - .5) * .4 + (wide(40, 58) - .5) * .4, 0, .99), ("s1", "s1", "s2", "s3")), T)
    T = np.where((q > -.035) & ~snow & (s.dith < .55 + q * 12), M["s2"], T)
    # the lake has pushed itself up in slabs: heaps of them round the thick ice, and long ridges between
    lines = [[at(*p) for p in row] for row in RIDGES]
    q, _ = about(KRAKEN, 134, 90, 90, 71)
    heap = np.clip(1 - np.abs(q - 1.35) / .62, 0, 1) * np.clip((soft(210, 72) - .47) * 9, 0, 1)      # not all the way round
    for row in lines:
        for (x0, y0), (x1, y1) in zip(row, row[1:]):
            k = np.clip(((X - x0) * (x1 - x0) + (Y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1)
            heap = np.maximum(heap, np.clip(1.15 - np.hypot(X - x0 - k * (x1 - x0), (Y - y0 - k * (y1 - y0)) * 1.2) / 62 - (wide(40, 73) - .5) * .7, 0, 1))
    up = heap ** .7 * 11
    h = np.where(snow, s.base + np.maximum(h, 1), s.base) + up
    T = np.where(up > 1.5, pick(np.clip(wide(24, 74) * .8 + s.dith * .2, 0, .99), ("b3", "b2", "b3", "b1", "s2")), T)
    s.land(h, T, np.where(up > 1.5, M["b3"], np.where(snow, M["s3"], M["i2"])))
    I, J = np.nonzero(heap > .12)
    for n in s.r.permutation(len(I))[:1500]:
        x, y = I[n], J[n]
        k = heap[x, y]
        L = s.r.uniform(18, 46) * (.40 + .75 * k)
        B = S.Frame((0, 0, 0), s.r.uniform(0, 360), s.r.uniform(10, 58) * (1 if s.r.random() < .65 else -1), s.r.normal(0, 14)).R
        th = s.r.uniform(4.5, 8)
        p = np.array((x, y, s.at(x, y) + L * .16))
        s.blob(p, (L, L * s.r.uniform(.5, .95), th), ("b2", "b1", "b3"), f=B, pw=8, rough=.3, sc=9)
        s.blob(p + B[:, 2] * (th + 1.2) * (1 if B[2, 2] > 0 else -1), (L * .88, L * .5, 1.9), ("s1", "b4", "b4"), f=B, pw=8, rough=.2, sc=9)
    s.shot("kraken", (-.6, .42, .46), (1.12, 1.04, .94), (.30, .37, .50), (.24, .28, .34), runny=("i0", "i1", "i2", "i3", "i4", "i5", "i6", "i7"), loose=lake, small=small)


def stone(small):
    for n, c, e in (("k1", "#6d6a70", 0), ("k2", "#58565e", 0), ("k3", "#46454e", 0), ("k4", "#827b7b", 0), ("k5", "#2b2a32", 0), ("ru1", "#75493d", 0), ("ru2", "#5f4039", 0),
                    ("ru3", "#8a5a48", 0), ("li1", "#8b8462", 0), ("li2", "#74785a", 0), ("ms1", "#4a5546", 0), ("ms2", "#626f50", 0), ("ms3", "#3a443d", 0), ("wa1", "#2f4356", 0),
                    ("wa2", "#3f5b72", 0), ("wa3", "#5f8299", 0), ("ash1", "#3a3639", 0), ("ash2", "#4a4345", 0), ("gl1", "#a9f3ff", 1.0), ("gl2", "#4fc4e6", .6)):
        mat(n, c, e)
    s = Place(5)
    s.base = 34
    I, E, CX, CY = voro(NX, NY, 168, 9, 80)
    J, F, DX, DY = voro(NX, NY, 58, 19, 34)
    small_ones = rnd(I, 30) > .72                                  # broken small here, whole there
    Q, E, QX, QY = (np.where(small_ones, b, a) for a, b in ((I, J), (E, F), (CX, DX), (CY, DY)))
    mid = np.clip(np.hypot((X - NX / 2) / 1900, (Y - at(0, .47)[1]) / 640), 0, 1.3)
    tilt = .05 + .10 * np.clip(mid - .45, 0, 1)
    flat = 1 - .8 * room(RAY, 95, 60)
    h = 33 + ((rnd(Q, 3) - .15) * (13 + 16 * np.clip(mid - .35, 0, 1)) + (X - QX) * (.045 + (rnd(Q, 1) - .5) * tilt * 2) + (Y - QY) * (-.10 + (rnd(Q, 2) - .5) * tilt * 2) + (wide(300, 4) - .5) * 14) * flat
    split = np.floor(wide(33, 6) * 3.2 + rnd(Q, 4) * 2) * 2.2 * (wide(60, 7) > .42)      # it splits in leaves
    h = h + split + (s.dith - .5) * .8
    T = pick(np.clip(rnd(Q, 5) * .45 + wide(46, 8) * .3 + (s.dith - .5) * .2 + split * .04 + .12, 0, .999), ("k5", "k3", "k3", "k2", "k2", "k1", "k4"))
    rust = soft(80, 10) * .74 + rnd(Q, 6) * .4 + wide(12, 11) * .15
    T = np.where(rust > .88, pick(s.dith * .5 + wide(16, 12) * .5, ("ru2", "ru1", "ru2", "ru3")), T)
    grain = np.sin((X * .5 + Y * .86) * .55 + rnd(Q, 7) * 40 + wide(50, 13) * 12) > .86
    T = np.where(grain & (s.dith < .6), M["k5"], T)
    joint = E < 2.6
    h = np.where(joint, h - 9, h)
    T = np.where(joint, pick(s.dith, ("ash1", "k5", "ash2")), T)
    T = np.where((wide(7, 14) * .55 + wide(95, 15) * .45 > .745) & ~joint, pick(s.dith, ("li1", "li2", "li1", "k4")), T)
    moss = (E < 3 + 9 * wide(22, 16)) & (wide(120, 17) > .58) & (s.dith < .85)
    T = np.where(moss, pick(s.dith * .7 + wide(8, 18) * .3, ("ms3", "ms1", "ms1", "ms2")), T)
    h = np.where(moss, h + 2, h)
    lev = 34.5 - 3 * room(CAMP, 170, 60) + (wide(300, 4) - .5) * 14 * flat                     # rain in the hollows
    wet = (h < lev) & (soft(190, 20) > .38)
    sky = wide(60, 22) * .6 + wide(14, 23) * .25 + s.dith * .15
    h = np.where(wet, lev, h)
    T = np.where(wet, pick(np.clip(sky * 1.3 - .2, 0, .99), ("wa1", "wa1", "wa1", "wa2", "wa2", "wa3")), T)
    s.land(h, T, np.where(wide(20, 25) > .5, M["k3"], M["k5"]))
    lit = np.zeros((NX, NY), np.float32)

    def glass(x, y, a, L, w, deep=0):
        """Where lightning went in: forked glass, still lit."""
        p = np.array((x, y))
        for i in range(int(L / 7)):
            a += s.r.normal(0, .36)
            q = p + np.array((math.cos(a), math.sin(a))) * 7
            s.bar((*p, s.at(*p) + 1), (*q, s.at(*q) + 1), w + 1.2, ("wa2", "k5", "gl2"))
            s.bar((*p, s.at(*p) + 2.4), (*q, s.at(*q) + 2.4), max(.8, w * .6), "gl1")
            lit[int(p[0]) - 9:int(p[0]) + 10, int(p[1]) - 9:int(p[1]) + 10] = 1
            p, w = q, w * .982
            if deep < 3 and s.r.random() < .17:
                glass(*p, a + s.r.choice((-1, 1)) * s.r.uniform(.5, 1.1), L * (1 - i * 7 / L) * .6, w * .7, deep + 1)
    for u, v in ((.22, .24), (.44, .52), (.52, .10), (.57, .84), (.78, .20), (.80, .62), (.17, .80), (.95, .66), (.04, .58)):
        x, y = at(u, v)
        for k in range(4):
            glass(x, y, k * 1.57 + s.r.uniform(0, 1), s.r.uniform(80, 170), 3.0)
        s.light((x, y, 60), 170, "#7fe6ff", .7)
    s.shot("stone", (-.6, .35, .55), (1.0, .96, .98), (.42, .43, .52), (.34, .33, .36), runny=("wa1", "wa2", "wa3"), loose=lit, small=small)


def spotted(small):
    for n, c, e in (("g1", "#272449", 0), ("g2", "#302c5a", 0), ("g3", "#1f1d3f", 0), ("g4", "#3f3a6e", 0), ("g5", "#17152f", 0), ("c2", "#b7d2f6", .05), ("q1", "#0c1236", 0),
                    ("q2", "#141d4c", 0), ("q3", "#1f2f6c", 0), ("q4", "#4c358f", 0), ("e1", "#aea8cc", 0), ("e2", "#8f89b8", 0), ("e3", "#6f699f", 0), ("e4", "#c6c1de", 0)):
        mat(n, c, e)
    s = Place(3)
    near = np.maximum(room(RAY, 110, 70), room(CAMP, 190, 60))
    n0 = soft(330, 3) * .62 + soft(120, 4) * .3 + soft(40, 5) * .08
    f = soft(230, 7) * .72 + soft(70, 8) * .28 - near * .35 + .035
    lab = 22 + np.floor(np.floor(n0 * 9) * np.clip((.60 - f) * 7, 0, 1)) * 6
    lab = np.where(near + (soft(60, 6) - .5) * .5 > .45, 26, lab)
    fr = (n0 * 9) % 1
    pool, edge, edge2 = f > .60, (f > .575) & (f <= .60), (f > .555) & (f <= .575)
    T = pick(np.clip(wide(38, 10) * .5 + s.dith * .32 + rnd(np.floor(n0 * 9).astype(np.int64), 1) * .18, 0, .99), ("g5", "g3", "g1", "g1", "g2", "g4"))
    T = np.where(fr < .05, M["e3"], np.where(fr < .10, M["e2"], T))
    T = np.where(s.dith > .985, M["c2"], T)
    T = np.where(edge, pick(wide(9, 13) * .6 + s.dith * .4, ("e3", "e2", "e1", "e4")), np.where(edge2, pick(s.dith, ("e3", "g4", "e2")), T))
    sky = soft(170, 14) * .6 + soft(60, 15) * .28 + s.dith * .12
    T = np.where(pool, pick(np.clip(sky * 1.3 - .2, 0, .99), ("q1", "q1", "q2", "q2", "q3", "q4")), T)
    h = np.where(pool, 17, np.where(edge, lab + 4 + (wide(7, 12) - .5) * 3, np.where(edge2, lab + 2, lab + (wide(24, 9) - .5) * 3)))
    s.land(h, T, np.where(s.dith < .5, M["e3"], M["g4"]))
    s.shot("spotted", (-.55, .48, .48), (1.28, 1.2, 1.24), (.33, .33, .50), (.26, .25, .36), runny=("q1", "q2", "q3", "q4"), small=small)


PLACES = {"worm": worm, "kraken": kraken, "stone": stone, "spotted": spotted}

if __name__ == "__main__":
    small = sys.argv[sys.argv.index("--small") + 1] if "--small" in sys.argv else None
    for p in [a for a in sys.argv[1:] if a in PLACES] or PLACES:
        PLACES[p](small)
        print(p)
