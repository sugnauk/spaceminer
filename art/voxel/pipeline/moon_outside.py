"""The Moon worm's moon from space (godot/src/careers/deep_hunts.gd): a dead
grey moon cracked right across, lit from inside by what lives there. Two
pictures of the same scene, with the light on and with it out, so the game can
let it breathe and put it out for good.

    python3 art/voxel/pipeline/moon_outside.py

Writes godot/assets/deep/moon_on.webp and moon_off.webp, a texel a game unit
over SCALE; the mouth of the split is the middle of the picture. It is built of
blocks CELL texels wide, about the size of those of planets and
stations, with an edge that catches the light.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image, ImageFilter  # noqa: E402

import scene3d as s3  # noqa: E402
from scene3d import M, Scene  # noqa: E402
from space_giants import DEEP, MOON, _noise3, cluster  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/deep")
R = 178.0
CELL = 3                                      # a block, in texels
N = 441 // CELL
TILT = 34.0
PINK = "#ff4f9e"
UP = np.array((0.0, -0.62, 0.785))            # where the split faces: out of the picture, at you


def build(alive):
    s = Scene(N, N, N)
    c = N / 2.0
    X, Y, Z = np.meshgrid(*[(np.arange(N, dtype=np.float32) + 0.5 - c) * CELL] * 3, indexing="ij", sparse=True)
    n = _noise3((N, N, N), 74.0 / CELL, 5, 4)
    d = np.sqrt(X * X + Y * Y + Z * Z)
    top = R + 34 * (n - 0.5)
    r = np.random.default_rng(12)
    k = 0
    while k < 120:
        v = r.normal(0, 1, 3)
        v /= np.linalg.norm(v)
        if v @ UP < -0.25:
            continue
        k += 1
        q = 5 + 44 * r.random() ** 3.4
        p = v * R
        lo = np.clip(((p - q * 2.2) / CELL + c).astype(int), 0, N)
        hi = np.clip(((p + q * 2.2) / CELL + c).astype(int), 0, N)
        a, b, e = (slice(lo[i], hi[i]) for i in range(3))
        f = np.sqrt((X[a] - p[0]) ** 2 + (Y[:, b] - p[1]) ** 2 + (Z[:, :, e] - p[2]) ** 2) / q
        top[a, b, e] += q * 0.24 * (np.exp(-((f - 1) / 0.2) ** 2) - 1.25 * np.clip(1 - f ** 2.4, 0, 1))
    on = d < top
    w = Y * UP[1] + Z * UP[2]                                            # out along the split, and across it
    v = Y * UP[2] - Z * UP[1]
    wob = 26 * np.sin(X * 0.021 + 0.5) + 10 * np.sin(X * 0.063 + 1.0) + 26 * (n - 0.5)
    gap = 40 * np.clip(1.0 - np.abs(X + 12) / 150.0, 0, 1) ** 0.8 + 16 * (_noise3((N, N, N), 22.0 / CELL, 9, 2) - 0.5)
    deep = R - 118 * np.clip(1.05 - np.abs(X + 12) / 150.0, 0, 1) ** 0.5
    led = np.floor((w - deep) / 13.0) * 13.0                             # it broke in steps
    cut = (np.abs(v - wob) < gap * (0.35 + 0.0062 * np.maximum(led, 0))) & (w > deep)
    s.g[on] = M[MOON[0]]
    s.g[on & (n > 0.55)] = M[MOON[1]]
    s.g[on & (n < 0.44)] = M[MOON[2]]
    inner = on & (d < top - 7)
    s.g[inner] = M[DEEP[0]]
    s.g[inner & (n > 0.53)] = M[DEEP[1]]
    s.g[on & cut] = 0
    for i in range(26):                                                  # crystal along the lips of it
        x = -12 + 250 * (r.random() - 0.5)
        side = 1 if i % 2 else -1
        g = 40 * max(0.0, 1 - abs(x + 12) / 150.0) ** 0.8
        q = R * (0.70 + 0.16 * r.random())
        v0 = 26 * math.sin(x * 0.021 + 0.5) + 10 * math.sin(x * 0.063 + 1.0) + side * g * 1.05
        y, z = v0 * UP[2] + q * UP[1], -v0 * UP[1] + q * UP[2]
        cluster(s, np.array((x, y, z)) / CELL + c, (0.0, -side * 0.5 + UP[1] * 0.7, side * 0.1 + UP[2]), 4, (15 + 20 * r.random()) / CELL, i, 0.5 if alive and i % 3 == 0 else 0)
    if alive:
        for x in range(-102, 85, 17):
            v0 = 26 * math.sin(x * 0.021 + 0.5) + 10 * math.sin(x * 0.063 + 1.0)
            q = R - 118 * max(0.0, 1.05 - abs(x + 12) / 150.0) ** 0.5 + 14
            s.light(np.array((x, v0 * UP[2] + q * UP[1], -v0 * UP[1] + q * UP[2])) / CELL + c, 74 / CELL, PINK, 4.2)
    return s


def main():
    c = N / 2.0
    p = UP * R / CELL + c                                                       # the mouth
    t = math.radians(TILT)
    view = (p[0], p[1] + p[2] * math.tan(t))
    W, H = 440, 440
    os.makedirs(OUT, exist_ok=True)
    for name, alive in (("on", True), ("off", False)):
        s = build(alive)
        mid = c + c * math.tan(t)
        img = s.render(None, CELL, (c, mid), (W, H), (-0.62, 0.42, 0.62), (1.5, 1.45, 1.36), (0.13, 0.16, 0.27), (0.10, 0.13, 0.22), bloom=0.35 if alive else 0.0, tilt=TILT)
        a = np.asarray(img)
        # everything the moon covers, and nothing round it
        y, x = np.mgrid[0:H, 0:W]
        hit = np.asarray(s.render(None, CELL, (c, mid), (W, H), amb=(3, 3, 3), fill=(3, 3, 3), bloom=0.0, tilt=TILT)).max(axis=2) > 2
        m = Image.fromarray((hit * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
        px = np.dstack([a, np.asarray(m)])
        Image.fromarray(px).save("%s/moon_%s.webp" % (OUT, name), quality=94, method=5, exact=True)
        print(name, s.spot(*p), hit.mean())


if __name__ == "__main__":
    main()
