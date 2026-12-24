"""The inside of the Moon worm's moon (godot/src/galaxy/deep/): the split you
fly in by, the way down it, and the hollow in the middle. One great scene of
voxels (scene3d.py), rendered here from the game's own angle and lit again in
the game, so the worm's light runs along the rock as it goes by
(godot/shaders/hollow.gdshader).

    python3 art/voxel/pipeline/moon_hollow.py [--draft]

Writes godot/assets/deep/:
    hollow_lit.webp   the picture with its own still light; alpha: rock that
                     stands over a tunnel, drawn again over what is inside it
    hollow_geo.webp   normal x, normal y, height, tone, a texel for a texel
    hollow.json      where all of it is, and how far every place is from rock

World units, y down the screen, the middle of the hollow at 0, 0 and the
ships' plane at height 0. A cell of the scene is C units.
"""
import base64
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numba as nb  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import scene3d as s3  # noqa: E402
from scene3d import M, Scene, aim, noise2, smooth  # noqa: E402
from space_giants import DEEP, MOON, cluster, rocks  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
TILT = 38.0
X0, X1, Y0, Y1 = -2900.0, 1160.0, -1240.0, 1290.0
C = 1.25
Z0 = 150.0                       # the ships' plane above the bottom of the scene
TALL = 372.0
R_HOLE = 98.0                    # of its tunnels
SDF = 12.0                       # a step of the distance map
# the way in: x, y, half its width
WAY = [(-2300, 1400, 190), (-2200, 1100, 165), (-2060, 790, 140), (-1870, 520, 112), (-1850, 240, 118), (-1950, -60, 104), (-1880, -330, 112), (-1640, -560, 128), (-1350, -640, 104),
       (-1130, -500, 100), (-1040, -240, 122), (-1110, 40, 112), (-1240, 290, 100), (-1270, 540, 112), (-1130, 780, 128), (-880, 830, 108), (-690, 700, 98), (-560, 520, 118), (-430, 330, 170)]
RX, RY = 800.0, 610.0             # the hollow
# where its own tunnels open into the hollow: [place, the way in]
HOLES = [((-800, -90), (1, 0.12)), ((-395, -560), (0.45, 1)), ((430, -540), (-0.5, 1)), ((815, 20), (-1, 0.0)), ((560, 500), (-0.6, -1)), ((-60, 640), (0.05, -1))]
# ... and where they run: the first two cross your way in
BORES = [[(-3000, 260), (-2500, 230), (-2150, 190), (-1850, 150), (-1500, 60), (-1080, -60), (-900, -100), (-800, -90), (-640, -70)],
         [(-1500, 1360), (-1290, 1010), (-1190, 660), (-1000, 330), (-840, 60), (-800, -90)],
         [(-560, -1100), (-500, -800), (-395, -560), (-330, -430)],
         [(640, -1100), (540, -800), (430, -540), (360, -410)],
         [(1180, 60), (1000, 40), (815, 20), (670, 15)],
         [(800, 1380), (690, 760), (560, 500), (490, 390)],
         [(-120, 1380), (-90, 900), (-60, 640), (-50, 500)]]


def gx(x):
    return (np.asarray(x, float) - X0) / C


def gy(y):
    return (Y1 - np.asarray(y, float)) / C


def gz(z):
    return (np.asarray(z, float) + Z0) / C


@nb.njit(cache=True, parallel=True)
def _tubes(D, P, W):
    """How far each cell is outside a string of circles (negative inside)."""
    for x in nb.prange(D.shape[0]):
        for y in range(D.shape[1]):
            d = D[x, y]
            for i in range(P.shape[0]):
                q = math.sqrt((x - P[i, 0]) ** 2 + (y - P[i, 1]) ** 2) - W[i]
                if q < d:
                    d = q
            D[x, y] = d


@nb.njit(cache=True, parallel=True)
def _south(O):
    """Cells up the picture from each cell to the first open one."""
    F = np.full(O.shape, 9999.0, np.float32)
    for x in nb.prange(O.shape[0]):
        d = 9999.0
        for y in range(O.shape[1] - 1, -1, -1):
            d = 0.0 if O[x, y] else d + 1
            F[x, y] = d
    return F


@nb.njit(cache=True, parallel=True, fastmath=True)
def _draw(G, W, H, oy, st, ct, sun, sunc, amb, fill, open_, rgb, emit, L, z0):
    """scene3d._render without a camera of its own: a texel a cell, and what
    the game needs to light it again."""
    lit = np.zeros((H, W, 3), np.float32)
    geo = np.zeros((H, W, 4), np.float32)
    over = np.zeros((H, W), np.uint8)
    NX, NY, NZ = G.shape
    k = st / ct
    dirs = np.empty((16, 3))
    for i in range(16):
        a = i * 2.399963
        zz = 0.12 + 0.82 * (i + 0.5) / 16
        r = math.sqrt(1 - zz * zz)
        dirs[i] = (math.cos(a) * r, math.sin(a) * r, zz)
    for v in nb.prange(H):
        for x in range(W):
            g_y = oy - (v + 0.5) / ct
            z = float(NZ)
            y = g_y - z * k
            iy, iz = int(math.floor(y)), NZ - 1
            hit = side = False
            while iz >= 0 and iy < NY:
                if iy >= 0 and G[x, iy, iz] != 0:
                    hit = True
                    break
                zy = (g_y - (iy + 1)) / k
                if zy > iz:
                    iy += 1
                    side = True
                    z = zy
                else:
                    z = float(iz)
                    iz -= 1
                    side = False
            if not hit:
                continue
            m = G[x, iy, iz]
            hy = float(iy) if side else g_y - z * k
            nx = ny = nz = 0.0
            for a in range(-3, 4):
                for b in range(-3, 4):
                    for c in range(-3, 4):
                        if a * a + b * b + c * c <= 10 and s3._solid(G, x + a, iy + b, iz + c):
                            nx -= a
                            ny -= b
                            nz -= c
            q = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            w = 0.72
            nx, ny, nz = nx / q * w, ny / q * w - (0.28 if side else 0), nz / q * w + (0 if side else 0.28)
            q = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            nx, ny, nz = nx / q, ny / q, nz / q
            p0, p1, p2 = x + 0.5 + nx * 0.9, hy + ny * 0.9, z + nz * 0.9
            occ = 0.0
            for i in range(16):
                t = 1.4
                while t < 60:
                    if s3._solid(G, int(p0 + dirs[i, 0] * t), int(p1 + dirs[i, 1] * t), int(p2 + dirs[i, 2] * t)):
                        occ += 1 - t / 70.0
                        break
                    t *= 1.4
            ao = 1 - occ / 16.0
            ao = ao * ao * 0.6 + ao * 0.4
            sky = open_[x, min(max(iy, 0), NY - 1)]
            dl = nx * sun[0] + ny * sun[1] + nz * sun[2]
            sh = 1.0
            if dl > 0 and sky > 0.02:
                t = 2.0
                while True:
                    c = p2 + sun[2] * t
                    if c >= NZ:
                        break
                    if s3._solid(G, int(p0 + sun[0] * t), int(p1 + sun[1] * t), int(c)):
                        sh = 0.0
                        break
                    t += 1.0
            fl = max(0.0, nx * 0.18 - ny * 0.72 + nz * 0.55)
            jit = 0.92 + 0.16 * s3._h(x, iy, iz, 3)
            tone = 0.0
            for ch in range(3):
                al = (rgb[m, ch] * jit) ** 1.2
                tone += al / 3
                Q = amb[ch] * (0.2 + 0.9 * ao) * (0.45 + 0.55 * sky) + fill[ch] * fl * ao * (0.4 + 0.6 * sky) + sunc[ch] * max(dl, 0.0) * sh * sky
                for i in range(L.shape[0]):
                    lx, ly, lz = L[i, 0] - p0, L[i, 1] - p1, L[i, 2] - p2
                    d2 = lx * lx + ly * ly + lz * lz
                    if d2 < L[i, 3] * L[i, 3]:
                        d = math.sqrt(d2) + 1e-3
                        Q += L[i, 4 + ch] * (1 - d / L[i, 3]) ** 2 * max(0.0, 0.25 + 0.75 * (nx * lx + ny * ly + nz * lz) / d) * (0.3 + 0.7 * ao)
                c0 = al * Q
                if emit[m] > 0:
                    c0 = c0 * 0.45 + al * min(emit[m], 1.5) * (0.8 + 0.3 * s3._h(x, iy, iz, 8))
                lit[v, x, ch] = c0
            geo[v, x, 0] = nx
            geo[v, x, 1] = -ny
            geo[v, x, 2] = z
            geo[v, x, 3] = min(1.0, tone * 1.35) * (0.25 + 0.75 * ao) if emit[m] <= 0 else 0.35
            over[v, x] = 1 if z > z0 - 6 else 0
    return lit, geo, over


def field(s):
    """Fills in the rock. Returns how far each cell is outside the open part."""
    nx, ny = s.g.shape[:2]
    X, Y = np.mgrid[0:nx, 0:ny].astype(np.float32)
    P, W = smooth([(gx(x), gy(y), 0) for x, y, _ in WAY], [w / C for _, _, w in WAY], 420)
    D = np.full((nx, ny), 1e9, np.float32)
    _tubes(D, P[:, :2], W)
    wx, wy = X * C + X0, Y1 - Y * C
    a = np.arctan2(wy / RY, wx / RX)
    lobes = 0.05 * np.sin(a * 3 + 0.8) + 0.035 * np.sin(a * 5 + 2.1) + 0.02 * np.sin(a * 9)
    hall = (np.hypot(wx / RX, wy / RY) - 1 - lobes) * RY / C
    D = np.minimum(D, hall)
    rough = noise2(nx, ny, 62, 13) * 46 - 23 + noise2(nx, ny, 24, 23) * 18 - 9 + noise2(nx, ny, 9, 14) * 7 - 3.5
    D = (D + rough).astype(np.float32)
    # dust hills and craters on top, where the sky is
    far = np.clip((D - 20) / 260, 0, 1)
    top = gz(70) + far * 46 + noise2(nx, ny, 170, 11) * 34 + noise2(nx, ny, 40, 12) * 6
    r = np.random.default_rng(3)
    for _ in range(170):
        x, y, q = r.random() * nx, r.random() * ny, 9 + 78 * r.random() ** 4
        i0, i1, j0, j1 = (int(max(0, min(n, v))) for v, n in ((x - q * 2, nx), (x + q * 2, nx), (y - q * 2, ny), (y + q * 2, ny)))
        d = np.hypot(X[i0:i1, j0:j1] - x, Y[i0:i1, j0:j1] - y) / q
        top[i0:i1, j0:j1] += q * 0.24 * (np.exp(-((d - 1) / 0.2) ** 2) - 1.25 * np.clip(1 - d ** 2.4, 0, 1))
    top = top + 95 * np.clip((gy(-RY * 0.7) < Y) * (Y - gy(-RY * 0.7)) / 90.0, 0, 1) * np.clip((wx + 1000) / 260, 0, 1)      # the hollow's far wall towers
    # rock below the way (nearer you) stays low, or it would stand in front of it
    lid = _south(D < 0)
    top = np.minimum(top, gz(46) + lid * 0.9)
    cut = np.clip(D / 58, 0, 1)
    led = np.floor(cut * 7 + noise2(nx, ny, 50, 31) * 0.6) / 7 * 0.62 + cut * 0.38
    base = 10 + noise2(nx, ny, 60, 15) * 26 + noise2(nx, ny, 20, 16) * 9 + noise2(nx, ny, 7, 17) * 3
    H = np.where(cut >= 1, top, np.minimum(base + np.clip(led, 0, 1) * (top - base), top))
    s.ground(np.clip(H, 1, s.g.shape[2] - 4), MOON, "moon_d", sc=90)
    return D, wx, wy


def main():
    nx, ny, nz = int((X1 - X0) / C), int((Y1 - Y0) / C), int(TALL / C)
    s = Scene(nx, ny, nz)
    D, wx, wy = field(s)
    # daylight at the split, gone by the time you are down in the middle
    light = np.clip(1.0 - (wx + 1900) / 900.0, 0.0, 1.0) ** 1.3
    light = np.maximum(light, 0.05).astype(np.float32)
    dark = (D < 50) | (light + np.random.default_rng(77).random((nx, ny)) * 0.5 + noise2(nx, ny, 60, 78) * 0.24 - 0.37 < 0.34)
    for a, b in zip(MOON, DEEP):
        _swap(s.g, dark, M[a], M[b])
    r = np.random.default_rng(5)
    for path in BORES:                                                  # its own tunnels, ringed by its teeth
        P, _ = smooth([(gx(x), gy(y), gz(0)) for x, y in path], 1, 26 * (len(path) - 1))
        n = len(P)
        for i in range(n - 1):
            q = R_HOLE / C
            s.bar(P[i], P[i + 1], q + 7, DEEP, mode=2, sc=12)
        for i in range(n - 1):
            q = R_HOLE / C - (5.0 if i % 4 == 0 else 0) + r.normal(0, 0.8)
            s.bar(P[i], P[i + 1], q, 0)
    open_ = D < -8
    seams = []
    k = 0
    while k < 230:                                                      # crystal, growing out of the foot of the walls
        x, y = int(r.random() * nx), int(r.random() * ny)
        if not (12 < x < nx - 12 and 12 < y < ny - 12) or not (-34 < D[x, y] < 14):
            continue
        px, py = wx[x, y], wy[x, y]
        if any(math.hypot(px - hx, py - hy) < 150 for (hx, hy), _ in HOLES) or any(math.hypot(px - a, py - b) < 62 for a, b in seams):
            continue
        z = 0
        col = s.g[x, y]
        z = int(np.argmax(col == 0)) if (col == 0).any() else nz
        if z > gz(70):
            continue
        k += 1
        seams.append((px, py))
        e = 14
        n = -np.array((D[min(x + e, nx - 1), y] - D[max(x - e, 0), y], D[x, min(y + e, ny - 1)] - D[x, max(y - e, 0)]))
        n = n / (np.linalg.norm(n) + 1e-6)
        big = 24 + 44 * r.random() ** 2
        cluster(s, (x, y, z - 4), (n[0] * 0.9, n[1] * 0.9, 1.0), 6 + int(3 * r.random()), big, k, 1.15 if k % 2 else 0)
    pts = []
    while len(pts) < 420:                                               # broken rock lying about
        x, y = int(r.random() * nx), int(r.random() * ny)
        if D[x, y] < -10:
            col = s.g[x, y]
            pts.append(np.array((x, y, int(np.argmax(col == 0)) + 1.0)))
    rocks(s, pts, DEEP, 6, (2.5, 15))
    for (hx, hy), (dx, dy) in HOLES:                                    # a cold light on every mouth, so you know them
        q = math.hypot(dx, dy)
        s.light((gx(hx + dx / q * 95), gy(hy + dy / q * 95), gz(70)), 215, "#8f86d8", 1.7)
        s.light((gx(hx - dx / q * 95), gy(hy - dy / q * 95), gz(0)), 120, "#d0408c", 0.9)
    for i in range(22):                                                 # and a little along its walls
        a = i * math.tau / 22 + 0.1
        s.light((gx(math.cos(a) * RX * 0.93), gy(math.sin(a) * RY * 0.93), gz(20)), 230, ("#3f7fd0", "#5a62c8", "#3fa0d0")[i % 3], 0.95)
    P, _ = smooth([(gx(x), gy(y), 0) for x, y, _ in WAY], 1, 60)
    for i in range(3, 60, 4):                                           # a blue light down in the bottom
        s.light((P[i][0], P[i][1], 34), 190, "#2f86dc", 0.85)
    s.light((gx(0), gy(30), gz(-40)), 520, "#3f9cf0", 1.35)
    s.light((gx(0), gy(0), gz(110)), 640, "#5fb8ff", 0.5)

    t = math.radians(TILT)
    st, ct = math.sin(t), math.cos(t)
    oy = float(ny) + 2
    H = int(oy * ct) + 1
    sun = np.array((-0.55, 0.5, 0.62)) / np.linalg.norm((-0.55, 0.5, 0.62))
    f = lambda c: np.array(c, float)  # noqa: E731
    lit, geo, over = _draw(s.g, nx, H, oy, st, ct, sun, f((1.7, 1.62, 1.5)), f((0.15, 0.19, 0.32)), f((0.13, 0.17, 0.28)), light,
                           s3.RGB.astype(float), s3.EMIT.astype(float), np.array(s.lights, float).reshape(-1, 7), float(gz(0)))
    col = 1.12 * lit / (1 + 0.16 * lit)
    col = np.clip(col, 0, 1) ** 0.86
    os.makedirs(OUT, exist_ok=True)
    px = np.zeros((H, nx, 4), np.uint8)
    px[..., :3] = col * 255
    px[..., 3] = np.where(over > 0, 255, 128)                           # never 0: the import would spoil the colour there
    Image.fromarray(px).save(OUT + "/hollow_lit.webp", quality=93, method=5, exact=True)
    q = np.zeros((H, nx, 4), np.uint8)
    q[..., 0] = np.clip(geo[..., 0] * 127 + 128, 0, 255)
    q[..., 1] = np.clip(geo[..., 1] * 127 + 128, 0, 255)
    q[..., 2] = np.clip(geo[..., 2] / nz * 255, 0, 255)
    q[..., 3] = np.clip(geo[..., 3] * 254 + 1, 1, 255)
    Image.fromarray(q).save(OUT + "/hollow_geo.webp", quality=90, method=5, exact=True)
    _json(D, nx, ny, H, oy, st, ct)
    prev = Image.fromarray(px[..., :3])
    prev.thumbnail((1800, 1400))
    prev.save("/tmp/hollow_prev.png")
    print("hollow", (nx, ny, nz), "picture", (nx, H), "seams", len(seams))


@nb.njit(parallel=True)
def _swap(G, on, a, b):
    for x in nb.prange(G.shape[0]):
        for y in range(G.shape[1]):
            if on[x, y]:
                for z in range(G.shape[2]):
                    if G[x, y, z] == a:
                        G[x, y, z] = b


def _json(D, nx, ny, H, oy, st, ct):
    """The distance map is of the rock at the ships' height: the ledges below
    stand further out, and you fly over them."""
    n = int(SDF / C)
    G = D[n // 2::n, ::-1][:, n // 2::n] * C                            # x right, y down
    v = np.clip(np.round(G / 4.0) + 128, 0, 255).astype(np.uint8)       # 4 units a step, 128 the edge, more is rock
    d = {"rect": [X0, (Y1 / C - oy + Z0 / C * st / ct) * C, nx * C, H * C / ct], "tilt": TILT, "cell": C, "z0": Z0, "tall": int(TALL / C) * C,
         "way": [list(w) for w in WAY], "holes": [[*a, *b] for a, b in HOLES], "bores": BORES, "hall": [RX, RY],
         "sdf": {"x": X0, "y": Y1 - ny * C, "step": n * C, "w": int(v.shape[0]), "h": int(v.shape[1]), "d": base64.b64encode(v.T.tobytes()).decode()}}
    json.dump(d, open(OUT + "/hollow.json", "w"))


if __name__ == "__main__":
    main()
