#!/usr/bin/env python3
"""The Black hole nautilus's hole as you find it from space (galaxy/deep/verge.gd
is the place itself, drawn live): godot/assets/deep/hole_on.webp with the beast
beside it, its rooms lit, and hole_off.webp after it has gone in. A texel a game
unit, the fire in cells of the game's size.
    python3 art/voxel/pipeline/verge_outside.py        # 3 s
"""
import math
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "godot", "assets", "deep")
W, H, RH, SY, CELL = 720, 520, 62.0, 0.42, 2


def sm(x, a, b):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def heat(k):
    stops = [(0.0, (0, 0, 0)), (.28, (.34, .06, .03)), (.55, (.95, .36, .08)), (.84, (1, .78, .44)), (1.15, (1, .97, .9))]
    return np.stack([np.interp(k, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)


def scene(alive):
    rng = np.random.default_rng(5)
    y, x = np.mgrid[0:H:CELL, 0:W:CELL].astype(float)
    x, y = x - W / 2, y - H / 2
    c, s = math.cos(-0.22), math.sin(-0.22)              # the disc leans a little
    u, v = x * c - y * s, (x * s + y * c) / SY
    r, q, a = np.hypot(u, v), np.hypot(x, y), np.arctan2(v, u)
    up = 0.5 - 0.5 * y / np.maximum(q, 1)
    # streaks round it, drawn out by the pull
    n = gaussian_filter(rng.random((256, 512)), (1.2, 7), mode="wrap")
    n = (n - n.min()) / (n.max() - n.min())
    l = np.log(np.maximum(r, 1))
    f = map_coordinates(n, [np.mod(l * 95, 256), np.mod((a / math.tau + l * 0.5) * 512, 512)], order=1, mode="wrap")
    body = sm(r, RH * 1.3, RH * 1.5) * np.clip(1 - (r - RH * 1.4) / 235, 0, 1)
    k = body ** 1.1 * (0.32 + 1.05 * f) * (1 - 0.3 * u / np.maximum(r, 1))
    front = v > 0                                        # this side of the disc goes before the hole
    bow = np.exp(-((q - RH * 1.24) / (5 + 9 * up)) ** 2) * (0.4 + 0.75 * up)
    thin = np.exp(-((q - RH * 1.05) / 2.4) ** 2)
    hole = q < RH
    col = heat(k)
    al = np.clip(k * 2.4, 0, 1)
    dark = sm(q, RH * 1.22, RH * 1.0) * ~front
    col, al = col * (1 - dark[..., None]), np.maximum(al, dark)
    ring = np.clip(bow + thin, 0, 1) * np.where(front, np.clip(1 - k * 1.6, 0, 1), 1)
    col = np.clip(col + heat(bow * 0.95) * (ring > 0.04)[..., None] + thin[..., None] * np.array((1, .86, .66)) * 0.8, 0, 1)
    al = np.maximum(al, np.clip(ring * 1.6, 0, 1))
    inside = hole & (~front | (k < 0.05))
    col[inside], al[inside] = 0, 1
    if alive:
        nx, ny = x + 215, y + 96                         # small beside it, looking this way
        rr, ph = np.hypot(nx, ny / 0.8), np.mod(np.arctan2(ny / 0.8, nx) - 1.1, math.tau)
        out = 44 * np.exp(-0.161 * ph)
        on = rr < out
        stripe = np.mod(ph * 2.2 + rr * 0.03, 1) < 0.38
        shade = np.clip(0.62 - 0.5 * ny / 44 + 0.25 * (1 - rr / out), 0.2, 1)[..., None]
        skin = np.where(stripe[..., None], (.50, .22, .14), (.80, .70, .60)) * shade
        room = on & (np.abs(rr / out - 0.62) < 0.13) & (np.mod(ph * 1.75, 1) > 0.26) & (ph < 5.2)
        for i in range(9):                               # its arms
            t = np.clip((nx + 8) / 62, 0, 1)
            line = 34 + (i - 4) * (2 + 5 * t) + 5 * np.sin(nx * 0.07 + i * 1.7) * t
            arm = (nx > -4) & (nx < 46 + 13 * ((i * 0.618) % 1)) & (np.abs(ny - line) < 2.6 * (1 - 0.7 * t)) & ~on
            col[arm], al[arm] = (.46, .27, .25), 1
        col[on], al[on] = skin[on], 1
        glow = gaussian_filter(room.astype(float), 7)[..., None] * np.array((.2, .75, 1)) * 1.3
        col[room], al[room] = (.62, .96, 1), 1
        col, al = np.clip(col + glow, 0, 1), np.maximum(al, np.clip(glow.max(-1) * 1.2, 0, 1))
    px = np.dstack([col, al * (al > 0.03)])
    return (np.kron(px, np.ones((CELL, CELL, 1))) * 255).astype(np.uint8)


if __name__ == "__main__":
    for name, alive in (("on", True), ("off", False)):
        im = Image.fromarray(scene(alive))
        im.save("%s/hole_%s.webp" % (OUT, name), quality=93, method=5, exact=True)
        bg = Image.new("RGB", im.size, (8, 9, 18))
        bg.paste(im, (0, 0), im)
        bg.save("/tmp/hole_%s.png" % name)
