"""The cracked moon the Moon drinker sits on (godot/src/galaxy/deep/wound.gd):
its ground, its edge against the sky and the hole it drinks from. One scene of
voxels (scene3d.py), rendered from the game's own angle; the melt in the cracks,
the light of it and the sky are live (godot/shaders/cracked_moon.gdshader).

    python3 art/voxel/pipeline/wound_moon.py          # about a minute, needs numba

Writes godot/assets/deep/:
    wound_lit.webp   the ground in the sun; alpha: how soon it splits there. A
                     place is open once the shader's `open` is over 1 - alpha:
                     the hole first, then its cracks, longer and wider
    wound_geo.webp   normal x, normal y, height (0: no ground, sky), tone

World units, y down the screen, the middle of the place at 0, 0, the ships'
plane at height 0 and the ground about GROUND under it.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import scene3d as s3  # noqa: E402
from moon_hollow import _draw  # noqa: E402
from scene3d import Scene, noise2  # noqa: E402
from space_giants import rocks  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
TILT = 48.0                               # wound.gd TILT, core/cameras.gd DEEP
X0, X1 = -1500.0, 1500.0
V0, V1 = -1130.0, 1400.0                  # the picture, in the shader's units
C = 1.6
TALL = 400.0
Z0 = 260.0                                # the ships' plane above the bottom of the scene
GROUND = -130.0
HOLE = (0.0, -60.0)                       # drinker.HOME: where it goes in
RH = 175.0
MG = ("md_ga", "md_gb", "md_gc", "md_gd")
for _n, _c in zip(MG + ("md_ge",), ("#6a6d78", "#565964", "#7d808a", "#474a55", "#2c2e38")):
    s3.mat(_n, _c)


def cracks(wx, wy, rng):
    """How soon each place splits, 0..1: along jagged lines out of the hole that fork as they go."""
    d = np.hypot(wx - HOLE[0], (wy - HOLE[1]) * 1.05)
    a = np.arctan2(wy - HOLE[1], wx - HOLE[0])
    n = noise2(*wx.shape, 26, 41) - 0.5
    f = noise2(*wx.shape, 9, 42) - 0.5
    # the hole itself, its edge broken
    v = np.clip(1.0 - (d / (RH * (1 + 0.16 * np.sin(a * 5 + 1) + 0.9 * n * 0.5)) - 0.55) * 0.52, 0, 1)
    lines = []

    def walk(p, ang, length, wide, when, deep):
        p = np.array(p, float)
        pts = [(p.copy(), wide, when)]
        gone = 0.0
        while gone < length:
            ang += rng.normal(0, 0.24)
            step = rng.uniform(26, 52)
            p = p + np.array((math.cos(ang), math.sin(ang))) * step
            gone += step
            k = gone / length
            pts.append((p.copy(), wide * (1 - 0.75 * k), when - 0.62 * gone / 1500))
            if deep > 0 and rng.random() < 0.20 and k < 0.8:
                walk(p, ang + rng.choice((-1, 1)) * rng.uniform(0.5, 1.0), length * (1 - k) * rng.uniform(0.35, 0.8), wide * (1 - 0.6 * k) * 0.62, when - 0.62 * gone / 1500 - 0.05, deep - 1)
        lines.append(pts)

    N = 13
    for i in range(N):
        b = i * math.tau / N + rng.uniform(-0.15, 0.15)
        walk((HOLE[0] + math.cos(b) * RH * 0.8, HOLE[1] + math.sin(b) * RH * 0.75), b, rng.uniform(520, 760) if i % 3 == 0 else rng.uniform(900, 1650), 24 if i % 3 else 30, 0.86, 2)
    # and round it, from one to the next, for when it goes to pieces
    for r0, when in ((330, 0.62), (610, 0.46), (930, 0.36)):
        for i in range(9):
            b = i * math.tau / 9 + rng.uniform(-0.2, 0.2) + r0
            walk((HOLE[0] + math.cos(b) * r0, HOLE[1] + math.sin(b) * r0), b + math.pi / 2, r0 * rng.uniform(0.45, 0.8), 13, when, 1)
    for pts in lines:
        for (p, w0, t0), (q, w1, t1) in zip(pts[:-1], pts[1:]):
            lo, hi = np.minimum(p, q) - 90, np.maximum(p, q) + 90
            i0, i1 = np.searchsorted(wx[:, 0], (lo[0], hi[0]))
            j0, j1 = np.searchsorted(-wy[0], (-hi[1], -lo[1]))
            if i1 <= i0 or j1 <= j0:
                continue
            X, Y = wx[i0:i1, j0:j1], wy[i0:i1, j0:j1]
            e = q - p
            k = np.clip(((X - p[0]) * e[0] + (Y - p[1]) * e[1]) / max(e @ e, 1e-6), 0, 1)
            off = np.hypot(X - p[0] - k * e[0], Y - p[1] - k * e[1]) + 11 * n[i0:i1, j0:j1] + 7 * f[i0:i1, j0:j1]
            wide = np.maximum(w0 + (w1 - w0) * k, 2.0)
            q0 = t0 + (t1 - t0) * k
            v[i0:i1, j0:j1] = np.maximum(v[i0:i1, j0:j1], q0 - np.maximum(off, 0) / wide * 0.20)
    return np.clip(v, 0, 1)


def main():
    t = math.radians(TILT)
    st, ct = math.sin(t), math.cos(t)
    nx, nz = int((X1 - X0) / C), int(TALL / C)
    # picture row v (units, down) shows the ground at y = v + z * tan; the scene has to reach as far up and down as that asks
    y_top, y_low = V0 - Z0 * st / ct - 40, V1 + (TALL - Z0) * st / ct + 40
    ny = int((y_low - y_top) / C)
    s = Scene(nx, ny, nz)
    X, Y = np.mgrid[0:nx, 0:ny].astype(np.float32)
    wx, wy = X * C + X0, y_low - Y * C                                          # y up the picture in the scene
    rng = np.random.default_rng(9)
    v = cracks(wx, wy, rng)
    n1, n2, n3 = noise2(nx, ny, 210, 1), noise2(nx, ny, 60, 2), noise2(nx, ny, 15, 3)
    h = GROUND - 34 + 60 * n1 + 26 * n2 + 7 * n3
    for _ in range(150):                                                        # craters, big ones few
        q = 16 + 165 * rng.random() ** 4.5
        x, y = rng.uniform(X0, X1), rng.uniform(y_top, y_low)
        if math.hypot(x - HOLE[0], y - HOLE[1]) < RH * 1.5 + q:
            continue
        d = np.hypot(wx - x, wy - y) / q
        on = d < 2.2
        h[on] += q * 0.20 * (np.exp(-((d[on] - 1.02) / 0.17) ** 2) - 1.3 * np.clip(1 - d[on] ** 2.6, 0, 1))
    d = np.hypot(wx - HOLE[0], (wy - HOLE[1]) * 1.05) / RH
    a = np.arctan2(wy - HOLE[1], wx - HOLE[0])
    h += 34 * np.exp(-((d - 1.22 - 0.05 * np.sin(a * 7)) / 0.16) ** 2) * (0.6 + 0.8 * n2)          # pushed up round the hole, in slabs
    h += np.clip(1.9 - d, 0, 0.7) * 20
    pit = np.clip((v - 0.86) / 0.14, 0, 1)
    h -= 95 * pit ** 0.6
    h -= 20 * np.clip((v - 0.55) / 0.3, 0, 1) * (pit <= 0)
    lip = np.exp(-((v - 0.36) / 0.06) ** 2) * np.clip(1.3 - d / 7, 0, 1)
    h += 7 * lip * n3 * 2
    # the moon is small: it falls away all round, sooner at the top
    far = np.hypot(wx * 0.62, np.minimum(wy - 170, 0) * 1.0)
    edge = 860 + 34 * (n2 - 0.5)
    h -= np.maximum((far - 560) / 15.5, 0) ** 1.72
    sky = (far > edge * 1.16) | (h < -Z0 + 6)
    s.ground(np.where(sky, 1, np.clip((h + Z0) / C, 1, nz - 30)), MG[:1] + MG[1:3] + MG[3:], "md_ge", sc=70)
    s.g[sky] = 0
    pts = []
    while len(pts) < 620:                                                       # broken rock, most of it round the hole
        if len(pts) % 3:
            b, r = rng.uniform(0, math.tau), RH * rng.uniform(1.05, 2.6) ** 1.1
            x, y = HOLE[0] + math.cos(b) * r, HOLE[1] + math.sin(b) * r
        else:
            x, y = rng.uniform(X0, X1), rng.uniform(y_top, y_low)
        i, j = int((x - X0) / C), int((y_low - y) / C)
        if 8 < i < nx - 8 and 8 < j < ny - 8 and not sky[i, j] and v[i, j] < 0.55:
            pts.append(np.array((i, j, s.at(i, j) + 1.0)))
    rocks(s, pts[: 380], (MG[0], MG[2], MG[1]), 6, (2.0, 9))
    rocks(s, [p for k, p in enumerate(pts[380:]) if k % 2 and math.hypot(p[0] * C + X0 - HOLE[0], y_low - p[1] * C - HOLE[1]) < 480], (MG[1], MG[0], MG[3]), 8, (9, 21))
    f = lambda c: np.array(c, float)  # noqa: E731
    sun = np.array((-0.78, 0.30, 0.42))
    sun /= np.linalg.norm(sun)
    H = int((V1 - V0) / C)
    # a thing at y, z is seen at y - z * tan (world units): the first row is V0
    oy = (y_low - V0 + Z0 * st / ct) / C
    rows = int((V1 - V0) / C * ct)
    lit, geo, _ = _draw(s.g, nx, rows, oy, st, ct, sun, f((1.55, 1.62, 1.85)), f((0.17, 0.20, 0.31)), f((0.12, 0.15, 0.24)), np.ones((nx, ny), np.float32),
                        s3.RGB.astype(float), s3.EMIT.astype(float), np.zeros((0, 7)), float(Z0 / C))
    # how soon it splits, where the ray came down
    r, c = np.mgrid[0:rows, 0:nx]
    gy = oy - (r + 0.5) / ct
    yy = np.clip(gy - geo[..., 2] * st / ct, 0, ny - 1).astype(int)
    soon = v[c, yy]
    none = geo[..., 2] <= 0
    col = np.clip(1.12 * lit / (1 + 0.16 * lit), 0, 1) ** 0.86
    px = np.zeros((rows, nx, 4), np.uint8)
    px[..., :3] = col * 255
    px[..., 3] = np.where(none, 1, np.clip(soon * 254 + 1, 1, 255))            # never 0: the import would spoil the colour there
    q = np.zeros((rows, nx, 4), np.uint8)
    q[..., 0] = np.clip(geo[..., 0] * 127 + 128, 0, 255)
    q[..., 1] = np.clip(geo[..., 1] * 127 + 128, 0, 255)
    q[..., 2] = np.where(none, 0, np.clip(geo[..., 2] / nz * 255, 1, 255))
    q[..., 3] = np.clip(geo[..., 3] * 254 + 1, 1, 255)
    Image.fromarray(px).save(OUT + "/wound_lit.webp", quality=93, method=5, exact=True)
    Image.fromarray(q).save(OUT + "/wound_geo.webp", quality=90, method=5, exact=True)
    prev = Image.fromarray((np.where((soon > 0.45)[..., None], (1.0, 0.45, 0.1) * np.ones(3), col) * 255).astype(np.uint8))
    prev.resize((nx, H)).save("/tmp/wound_prev.png")
    print("wound", (nx, ny, nz), "picture", (nx, rows), "sky", round(float(none.mean()), 2))


if __name__ == "__main__":
    main()
