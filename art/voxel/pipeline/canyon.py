#!/usr/bin/env python3
"""The Kettle: the canyon on Steadfast the Strategos boss is fought beside.

Real voxels, the size of the wild ground's own (1.5 world units), but far too
many for the game to march: this script builds the whole canyon, looks at it
once from the game's angle for this site (PITCH, which the scene then keeps) and
saves what it sees as two pictures. Nothing in the game's view has perspective,
so a picture taken like that stays right wherever the camera goes.

  assets/canyon/<name>.webp       colour, with how much sky each spot sees;
                                  clear where the game's own ground lies
  assets/canyon/<name>_lit.png    red: how much sun falls there. green: height,
                                  0 the riverbed, 255 the rim. blue: what it is
                                  (0 rock and plants, 85 the river, 170 falling
                                  water, 255 a lamp)
  assets/canyon/<name>.json       where the pictures lie and which tiles are hole

shaders/canyon.gdshader lights them, moves the water and lays the mist in.
Needs numba and scipy (pip install). About a minute, half a one with `quick`.

  python3 canyon.py [quick] [preview.png]
"""
import json, os, sys, time
import numba as nb
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

VOX = 1.5                      # world units
TILE = 24.0
PX = 2                         # picture cells a voxel
PITCH = 60.0                   # degrees from straight down
C, S = np.cos(np.radians(PITCH)), np.sin(np.radians(PITCH))
DEPTH = 260                    # voxels from the rim to the riverbed
HEAD = 24                      # room over the rim, for a tree that stands near it
SUN = np.array([-0.52, 0.42, 0.74]); SUN /= np.linalg.norm(SUN)
MAP = (128, 96)

# Where it is, in tiles. `hole` is its edge, `river` the middle of the water,
# `falls` where water comes out of the wall (x, y inside the edge, how far under
# the rim, half its width), `towers` rocks that stand alone (x, y, radius and
# height in voxels).
PLACES = {
    "kettle": dict(
        hole=[(30, 45), (27, 40), (27, 34), (32, 30), (40, 28), (48, 28.5), (56, 27.5), (63, 30), (68, 34), (69.5, 40), (66, 45), (66, 55), (68, 58), (73, 64),
              (79, 67), (87, 66), (92, 70), (95, 79), (96, 100), (-4, 100), (-4, 66), (8, 65), (17, 67), (25, 62), (28.5, 58), (30, 55)],
        river=[(47.5, 34), (41, 41), (37.5, 50), (40, 59), (49, 69), (58, 78), (56, 88), (60, 100)],
        falls=[(47.5, 28.5, 22, 13), (62.5, 31, 40, 5)],
        towers=[(33.5, 39, 12, 190), (60, 65, 14, 175), (35, 64, 17, 195), (72, 77, 20, 215), (22, 80, 22, 205)], stalk=(53.5, 48.5, 10), seed=5),
}

ROCK = ["#3f3a3b", "#625a58", "#786e69", "#8c8078", "#a3968a", "#bdb0a0", "#8d5a42", "#6b625c"]      # a crack, five greys, rust, loose
TAL, GRASS, WATER, FALL, TRUNK, PINE, LAMP = 9, 12, 14, 17, 20, 21, 24
COLS = ["#000000"] + ROCK + ["#6c625d", "#7f746c", "#5a5250", "#5a6440", "#747549", "#2f8f96", "#49aeb0", "#dcefee", "#93cfd8", "#cfe9ec", "#f2fafa", "#4a3426", "#35563a", "#456b42", "#2c4a34", "#ffbe5c"]
PAL = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in COLS], np.float32)


@nb.njit(cache=True)
def h2(a, b, s):
    v = np.sin(a * 127.1 + b * 311.7 + s * 74.7) * 43758.5453
    return v - np.floor(v)


@nb.njit(cache=True)
def vn(x, y, s):
    i = np.floor(x); j = np.floor(y); f = x - i; g = y - j
    f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g)
    return (h2(i, j, s) * (1 - f) + h2(i + 1, j, s) * f) * (1 - g) + (h2(i, j + 1, s) * (1 - f) + h2(i + 1, j + 1, s) * f) * g


@nb.njit(cache=True)
def fb(x, y, s):
    return vn(x, y, s) * .55 + vn(x * 2.1, y * 2.1, s + 1) * .3 + vn(x * 4.3, y * 4.3, s + 2) * .15


# how far the wall has come in, by how deep it is: cliff, ledge, cliff, ledge
DEEP = np.array([0., 3., 30., 126., 138., 212., 232., 262.])
COME = np.array([0., 5., 14., 56., 80., 114., 138., 165.])


@nb.njit(cache=True)
def come(d):
    """COME at depth d."""
    if d <= 0.: return 0.
    for k in range(1, len(DEEP)):
        if d < DEEP[k]: return COME[k - 1] + (COME[k] - COME[k - 1]) * (d - DEEP[k - 1]) / (DEEP[k] - DEEP[k - 1])
    return COME[-1]


@nb.njit(cache=True)
def facet(u, v, su, sv, s):
    """Which block of cracked rock this is: how far out its face stands here (it leans), how near its edge, its shade."""
    a = u / su; b = v / sv; i = np.floor(a); j = np.floor(b)
    d1 = 9.; d2 = 9.; bi = 0.; bj = 0.; bu = 0.; bv = 0.
    for p in range(-1, 2):
        for q in range(-1, 2):
            cu = i + p + .15 + .7 * h2(i + p, j + q, s); cv = j + q + .15 + .7 * h2(i + p, j + q, s + 1.)
            d = abs(a - cu) + abs(b - cv) * .9 + .35 * max(abs(a - cu), abs(b - cv))
            if d < d1: d2 = d1; d1 = d; bi = i + p; bj = j + q; bu = cu; bv = cv
            elif d < d2: d2 = d
    return h2(bi, bj, s + 2) - .5 + (a - bu) * (h2(bi, bj, s + 3) - .5) * 1.5 + (b - bv) * (h2(bi, bj, s + 4) - .35) * 1.3, d2 - d1, h2(bi, bj, s + 5)


@nb.njit(cache=True)
def crag(u, z):
    """A bare cliff, u along it and z up: how far it stands back here, and its colour. Blocks of three sizes, tilted."""
    lean = u + z * .22
    a, e1, c1 = facet(lean, z, 75., 105., 3.); b, e2, c2 = facet(lean, z, 29., 42., 13.); c, e3, c3 = facet(lean, z, 10.5, 13.5, 23.)
    o = a * 46 + b * 20 + c * 5.5 + (3 if e1 < .05 else 0) + (2 if e2 < .07 else 0) + (.8 if e3 < .09 else 0)
    m = 2 + min(4, max(0, int((c1 * .3 + c2 * .4 + c3 * .3 + (vn(u / 45., z / 35., 71) - .5) * .35 - .26) * 6.6)))
    if vn(u / 7.5, z / 105., 77) > .80 and vn(u / 1.5, z / 9.5, 78) > .42: m = 7       # rust run down the face
    if e1 < .05 or e2 < .045: m = 1
    return o, m


STALK = (np.array([0., 15., 45., 85., 145., 235.]), np.array([157., 150., 122., 100., 103., 131.]))      # how far out it reaches, by depth


@nb.njit(parallel=True, cache=True)
def carve(g, inside, out, along, by, riv, tw, st, seed):
    """g[x, y, z]: the rock, its ledges, the bed, the towers and what the lookout stands on. z 0 is the bed."""
    NX, NY, NZ = g.shape
    U = 6000
    O = np.zeros((U, NZ), np.float32); M = np.zeros((U, NZ), np.uint8)
    for u in nb.prange(U):
        for z in range(NZ): O[u, z], M[u, z] = crag(float(u), float(z))
    for x in nb.prange(NX):
        for y in range(NY):
            i = inside[x, y]
            A, e4, c4 = facet(x + y * .3, float(y), 22., 26., 61.); B, e5, c5 = facet(float(x), float(y), 8.5, 8.5, 67.)
            flat = 1 if e4 < .06 else 2 + min(4, int((c4 * .55 + c5 * .45) * 5.4))
            if i <= 0.:
                lip = 9. + fb(x / 14., y / 14., seed + 40) * 30.
                if out[x, y] < lip:                                        # bare rock along its edge
                    top = DEPTH - 1 - int(max(0., 3. - out[x, y] * .8))
                    for z in range(top): g[x, y, z] = M[int(along[x, y]) % U, z]
                    g[x, y, top] = GRASS if fb(x / 9., y / 9., 71) > .62 and out[x, y] > 4 else flat
                else:
                    g[x, y, DEPTH - 1] = 255                               # the game's own ground
                    for z in range(DEPTH - 1): g[x, y, z] = M[int(along[x, y]) % U, z]
                continue
            u = along[x, y]
            k = int(u) % U
            gul = max(0., 1 - abs(fb(u / 85., 2., seed + 11) - .5) * 7)
            big = (fb(u / 58. + 9., 4., seed + 3) - .5) * 60
            fl = 4 + fb(x / 20., y / 20., 31) * 9
            tal = TAL + int(vn(x / 7., y / 7., 2) * 2.99)
            bo, be, bc = facet(float(x), float(y), 15., 15., 91.)
            if bc > .62 and be > .12: fl += 4 + bo * 13 + bc * 4; tal = 2 + int(bc * 4.9)      # boulders
            front = min(1., abs(y - by[x, y]) / max(i, 2.)) ** 2           # a wall seen edge on stays smooth, or it shows as a comb
            step = facet(u, 0., 65., 45., 41.)[0] * 55
            for z in range(DEPTH):
                if z < fl:
                    g[x, y, z] = tal
                    continue
                dn = DEPTH - z
                q = min(1., dn / 60.)
                if i < come(dn + step * q) + big * q + gul * 34 * q - O[k, z] * (.12 + .88 * front) * min(1., .3 + dn / 30.): g[x, y, z] = M[k, z]
            for q in range(len(tw)):
                tx, ty, tr, th = tw[q]
                dr = np.hypot(x - tx, y - ty)
                if dr > tr * 3.4: continue
                n = int((np.arctan2(y - ty, x - tx) + np.pi) * tr * 1.7 + q * 420) % U
                for z in range(int(th)):
                    R = tr * (1.75 - .95 * z / th) - O[n, z] * .42
                    if z > th - 20: R -= (z - th + 20) * (.3 + .9 * h2(float(n // 15), float(q), 5))
                    if dr < R: g[x, y, z] = M[n, z]
            dr = np.hypot(x - st[0], y - st[1])
            if dr < st[2] + 2:                                             # a stalk of rock, grown out of the cliff
                n = int((np.arctan2(y - st[1], x - st[0]) + np.pi) * 107 + 450) % U
                for z in range(4, DEPTH - 7):
                    dn = float(DEPTH - z)
                    R = np.interp(dn, STALK[0], STALK[1]) * st[2] / 160. - O[n, z] * min(1., .25 + dn / 40.) * .8
                    if dr < min(R, st[2] - 2 - dn * .35 + max(0., dn - 85.) * .6): g[x, y, z] = M[n, z]
            if riv[x, y] < 1.:                                             # the river, and its banks cut down to it
                wet = riv[x, y] + (vn(x / 9., y / 9., 14) - .5) * .5
                if wet < .8:
                    for z in range(0, 34): g[x, y, z] = 0
                    f = vn(x / 4.5, y / 15., 13)
                    for z in range(0, 6): g[x, y, z] = WATER + 2 if f > .78 or wet > .73 else (WATER + 1 if f > .45 else WATER)


@nb.njit(parallel=True, cache=True)
def grow(g):
    """Grass on whatever lies flat."""
    NX, NY, NZ = g.shape
    for x in nb.prange(8, NX - 8):
        for y in range(8, NY - 8):
            n = fb(x / 24., y / 24., 41)
            if n <= .60: continue
            for z in range(DEPTH - 3, 12, -1):
                m = g[x, y, z]
                if m == 0 or m == 255 or m >= WATER or g[x, y, z + 1] != 0: continue
                if g[x - 5, y, z + 4] or g[x + 5, y, z + 4] or g[x, y - 5, z + 4] or g[x, y + 5, z + 4]: continue
                for d in range(2 + int(max(0., vn(x / 3., y / 3., 9) - .6) * 18)):
                    if g[x, y, z - d]: g[x, y, z - d] = GRASS if n < .67 else GRASS + 1


@nb.njit(cache=True)
def fall(g, x0, y0, z0, w):
    """Water out of a cleft in the wall: it slides over every ledge on its way down."""
    NX, NY, NZ = g.shape
    for x in range(x0 - w - 3, x0 + w + 4):                             # the cleft: a low mouth, dark at the back
        a = abs(x - x0) / (w + 3.)
        up = int(15 * np.sqrt(max(0., 1 - a * a)) + (vn(x / 3., 1., 3) - .5) * 5)
        for z in range(z0 - 2, z0 + up):
            for y in range(y0 - 14, y0 + 90): g[x, y, z] = 0
            for y in range(y0 - 17, y0 - 14): g[x, y, z] = TRUNK
        for y in range(y0 - 14, y0 + 90):
            if g[x, y, z0 - 3] == 0: break
            g[x, y, z0 - 3] = FALL + (1 if vn(x / 2.2, y / 9., 5) > .45 else 0)
    at = np.full(2 * w + 1, y0 - 14)
    z0 -= 3
    for z in range(z0, 5, -1):
        for i in range(-w, w + 1):
            y = at[i + w]; n = 0
            while n < 120 and y < NY - 3 and g[x0 + i, y, z] != 0 and not (FALL <= g[x0 + i, y, z] <= FALL + 2): y += 1; n += 1
            at[i + w] = y
        for i in range(-w, w + 1):
            y = at[i + w]
            for k in range(max(0, i + w - 3), min(2 * w + 1, i + w + 4)): y = max(y, at[k] - 1)
            t = z0 - z
            if t > 3 and abs(i) > w * (.74 + .26 * vn(t / 24., 1. if i > 0 else 5., 4)): continue
            q = vn(i / 2.2, t / 30., 5) * .8 + vn(i * 1., t / 9., 6) * .2
            if q > .16 or t <= 3:
                for yy in range(y - 2, y + 2):
                    if g[x0 + i, yy, z] == 0: g[x0 + i, yy, z] = FALL + 2 if q > .62 else (FALL if q > .42 else FALL + 1)
    foot = int(at[w])
    for x in range(x0 - 3 * w, x0 + 3 * w + 1):                         # the spray where it lands
        for y in range(foot - 8, min(NY, foot + 34)):
            for z in range(4, 40):
                if g[x, y, z] == 0 and ((x - x0) / (2.6 * w)) ** 2 + ((y - foot - 8) / 22.) ** 2 + (z / 34.) ** 2 < .7 + (vn(x / 5., y / 5. + z / 6., 8) - .6) * 1.4: g[x, y, z] = FALL + 2
    return foot


def tree(g, x, y, z, h, seed):
    r = np.random.default_rng(seed)
    R = 11
    X, Y, Z = np.meshgrid(np.arange(-R, R + 1), np.arange(-R, R + 1), np.arange(h + 2), indexing="ij")
    q = np.hypot(X, Y); n = r.random(X.shape)
    m = np.zeros(X.shape, np.uint8)
    m[(q < 1.5) & (Z < h * .5)] = TRUNK
    rad = np.where(Z > h * .2, (h - Z) * .34 * (1 - .4 * ((Z // 5) % 2)), 0)
    k = (q < rad + n * 1.4) & (Z > h * .2)
    m[k] = PINE; m[k & (n > .62)] = PINE + 1; m[k & (n < .2)] = PINE + 2
    a = g[x - R:x + R + 1, y - R:y + R + 1, z:z + h + 2]
    m = m[:, :, :a.shape[2]]
    a[(m > 0) & (a == 0)] = m[(m > 0) & (a == 0)]


@nb.njit(cache=True)
def shadowed(g, x, y, z, d):
    NX, NY, NZ = g.shape
    for i in range(420):
        x += d[0]; y += d[1]; z += d[2]
        if z >= NZ or x < 0 or y < 0 or x >= NX or y >= NY: return False
        if g[int(x), int(y), int(z)] != 0: return True
    return False


@nb.njit(parallel=True, cache=True)
def look(g, W, H, v0, c, s, sun):
    """What the game's camera sees: for each cell of the picture the voxel, which side of it, sun, sky and height."""
    NX, NY, NZ = g.shape
    mat = np.zeros((H, W), np.uint8); lit = np.zeros((H, W), np.float32); sky = np.ones((H, W), np.float32)
    hgt = np.zeros((H, W), np.float32); side = np.zeros((H, W), np.uint8)
    d = sun / max(abs(sun[0]), max(abs(sun[1]), abs(sun[2])))
    for px in nb.prange(W):
        x = px // PX
        for py in range(H):
            scr = (py + .5) / PX + v0                                    # = y * c - (z - DEPTH) * s
            z = NZ - 1; zf = float(NZ)
            y = (scr + (zf - DEPTH) * s) / c
            yi = int(np.floor(y)); top = True
            while z >= 0:
                if 0 <= yi < NY and g[x, yi, z] != 0: break
                yb = (scr + (z - DEPTH) * s) / c                         # where the line leaves this layer
                if yi - 1 >= np.floor(yb): yi -= 1; top = False
                else: z -= 1; top = True
            if z < 0 or yi < 0 or yi >= NY: continue
            m = g[x, yi, z]
            mat[py, px] = m; side[py, px] = 1 if top else 0; hgt[py, px] = z
            if m == 255: continue
            fx = (px + .5) / PX
            if top: p0 = (fx, (scr + (z + 1. - DEPTH) * s) / c, z + 1.02)
            else: p0 = (fx, yi + 1.02, min(z + .98, max(z + .02, (( yi + 1.) * c - scr) / s + DEPTH)))
            nd = sun[2] if top else sun[1]
            if not shadowed(g, p0[0], p0[1], p0[2], d * .7): lit[py, px] = nd
            o = 1.
            for e in (3, 9, 24):
                for k in range(4):
                    X = int(p0[0] + (1, -1, 0, 0)[k] * e); Y = int(p0[1] + (0. if top else e * .7) + (0, 0, 1, -1)[k] * e); Z = int(p0[2] + (e * .7 if top else 0.) + e * .5)
                    if 0 <= X < NX and 0 <= Y < NY and 0 <= Z < NZ and g[X, Y, Z] != 0: o -= .055
            sky[py, px] = o * (1. if top else .84)
    return mat, lit, sky, hgt, side


def build(P, quick):
    y0 = max(0, int(min(p[1] for p in P["hole"]) * TILE / VOX) - 60)     # the first row of it, in voxels
    x1 = min(MAP[0] * TILE / VOX, max(p[0] for p in P["hole"]) * TILE / VOX + 40)
    NX, NY = int(x1), int(MAP[1] * TILE / VOX) - y0
    to = lambda p: (p[0] * TILE / VOX, p[1] * TILE / VOX - y0)
    im = Image.new("L", (NX, NY)); ImageDraw.Draw(im).polygon([to(p) for p in P["hole"]], fill=255)
    f = ndimage.gaussian_filter(np.asarray(im, np.float32) / 255, 9, mode="nearest").T
    xs, ys = np.meshgrid(np.arange(NX), np.arange(NY), indexing="ij")
    f += (fb.py_func(xs / 26., ys / 26., P["seed"]) - .5) * .42
    hole = ndimage.binary_opening(ndimage.binary_fill_holes(f > .5), iterations=3)
    inside, (bx, by) = ndimage.distance_transform_edt(np.pad(hole, ((60, 60), (60, 260)), "edge"), return_indices=True)
    cut = np.s_[60:60 + NX, 60:60 + NY]
    inside = inside[cut].astype(np.float32); bx, by = (ndimage.gaussian_filter(b.astype(np.float32), 3)[cut] for b in (bx, by))
    out = ndimage.distance_transform_edt(~hole).astype(np.float32)
    inside = np.where(hole, np.maximum(ndimage.gaussian_filter(inside, 1.5), .5), 0).astype(np.float32)
    pts = np.array([to(p) for p in P["river"]]); t = np.linspace(0, len(pts) - 1, 400)
    line = np.stack([ndimage.gaussian_filter1d(np.interp(t, range(len(pts)), pts[:, i]), 14, mode="nearest") for i in (0, 1)], 1)
    from scipy.spatial import cKDTree
    d, k = cKDTree(line).query(np.stack([xs.ravel(), ys.ravel()], 1), distance_upper_bound=90)
    wide = 26 + 9 * np.sin(np.append(t, 0) * 4.1) + 26 * np.exp(-(np.append(t, 9) / .35) ** 2)
    riv = np.where(np.isfinite(d), d / wide[np.minimum(k, 400)], 9).reshape(NX, NY).astype(np.float32)
    g = np.zeros((NX, NY, DEPTH + HEAD), np.uint8)
    tw = np.array([(*to(q), q[2], q[3]) for q in P["towers"]])
    rim = np.array([to(p) for p in P["hole"]]); rim = np.vstack([rim, rim[:1]])                     # how far along its edge the nearest spot of it is
    far = np.append(0, np.cumsum(np.hypot(*np.diff(rim, axis=0).T))); on = np.arange(0, far[-1], 2.)
    edge = np.stack([ndimage.gaussian_filter1d(np.interp(on, far, rim[:, i]), 14, mode="wrap") for i in (0, 1)], 1)
    along = (cKDTree(edge).query(np.stack([xs.ravel(), ys.ravel()], 1))[1] * 2.).reshape(NX, NY).astype(np.float32)
    st = np.array([*to(P["stalk"][:2]), P["stalk"][2] * TILE / VOX])
    carve(g, inside, out, along, by, riv, tw, st, P["seed"])
    grow(g)
    for x, y, dn, w in P["falls"]:
        x, y = map(int, to((x, y)))
        while not hole[x, y]: y += 1
        while hole[x, y - 1]: y -= 1
        fall(g, x, y, DEPTH - dn, w)
    r = np.random.default_rng(P["seed"])
    for i in range(9000):                                                # pines, wherever grass took hold
        x, y = int(r.integers(14, NX - 14)), int(r.integers(14, NY - 14))
        if not hole[x, y]: continue
        c = np.nonzero(g[x, y, 10:DEPTH])[0]
        z = 10 + int(c[-1]) if len(c) else 0
        if z and int(g[x, y, z]) in (GRASS, GRASS + 1) and r.random() < .5: tree(g, x, y, z + 1, int(r.integers(11, 26)), i)
    return g, hole, y0


def shade(alb, lit, kind, sun=(1.0, .86, .68), amb=(.42, .47, .66), haze=(.72, .60, .66)):
    """What the shader does by day, to look at without the game."""
    a = alb[..., :3].astype(np.float32) / 255
    s = lit[..., :1].astype(np.float32) / 255; h = lit[..., 1:2].astype(np.float32) / 255
    c = a * (np.array(amb, np.float32) + s * 1.5 * np.array(sun, np.float32))
    f = (1 - h) ** 1.5 * .5
    c = c * (1 - f) + np.array(haze, np.float32) * f
    c = np.where(alb[..., 3:] > 0, c, .3)
    return Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))


def main():
    args = sys.argv[1:]
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/canyon")
    os.makedirs(root, exist_ok=True)
    for name, P in PLACES.items():
        t = time.time()
        g, hole, y0 = build(P, False)
        print(name, g.shape, "built", round(time.time() - t, 1))
        NX, NY, NZ = g.shape
        v0 = -HEAD * S
        W, H = NX * PX, int((NY * C - v0) * PX)
        mat, lit, sky, hgt, side = look(g, W, H, v0, C, S, SUN)
        land = (mat == 255) | (mat == 0)
        m = np.where(land, 0, mat)
        px = np.repeat(np.repeat(np.random.default_rng(1).random((H // 2 + 1, W // 2)).astype(np.float32), 2, 0), 2, 1)[:H, :W]
        alb = PAL[m] * (sky * (.95 + .1 * px))[..., None]
        a = np.dstack([np.clip(alb, 0, 255), np.where(land, 0, 255)]).astype(np.uint8)
        kind = np.select([(m >= WATER) & (m < FALL), (m >= FALL) & (m <= FALL + 2), m == LAMP], [85, 170, 255], 0)
        b = np.dstack([np.clip(lit, 0, 1) * 255, np.clip(hgt / DEPTH, 0, 1) * 255, kind]).astype(np.uint8)
        b[land] = 0
        Image.fromarray(a).save(f"{root}/{name}.webp", quality=92, method=4, exact=True)
        Image.fromarray(b).save(f"{root}/{name}_lit.png")
        n = int(TILE / VOX)
        full = np.zeros((int(MAP[0]) * n, int(MAP[1]) * n), bool)
        full[:NX, y0:y0 + NY] = hole
        share = full.reshape(MAP[0], n, MAP[1], n).mean((1, 3))
        rows = ["".join("#" if share[x, y] > .3 else "." for x in range(MAP[0])) for y in range(MAP[1])]
        json.dump({"pitch": PITCH, "deep": DEPTH * VOX, "cell": VOX / PX, "top": (y0 * C + v0) * VOX, "size": [W, H], "hole": rows}, open(f"{root}/{name}.json", "w"), indent=0)
        print("seen", (W, H), round(time.time() - t, 1), [os.path.getsize(f"{root}/{name}{e}") // 1024 for e in (".webp", "_lit.png")])
        for p in args:
            if p.endswith(".png"): shade(a, b, None).save(p)


if __name__ == "__main__":
    main()
