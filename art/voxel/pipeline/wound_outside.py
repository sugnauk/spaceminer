#!/usr/bin/env python3
"""The Moon drinker's moon as you find it from space (galaxy/deep/wound.gd is the
place itself, drawn live): godot/assets/deep/wound_on.webp, a small moon coming
apart with the beast sat on its open core, and wound_off.webp, the same moon gone
cold. A texel a game unit, in cells of the game's size. The beast is the game's
own model, drawn first by
    xvfb-run -a godot --path godot -s res://tools/giant_sheet.gd -- /tmp/wound.png drinker sit 0.5 1100x900 1
    python3 art/voxel/pipeline/wound_outside.py       # 10 s, needs numba and scipy
"""
import os
import sys

import numpy as np
from numba import njit, prange
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "godot", "assets", "deep")
W, H, CELL = 720, 560, 2
R = 78.0                                     # in cells
MID = (180.0, 176.0)
POLE = np.array((0.04, -0.66, 0.75))         # where the hole is: up the picture and at you
SIZE = 0.30                                  # the beast's picture to cells


def plates(rng, n=22):
    """Seeds spread over the ball, and how far each piece has drifted: most by the hole."""
    s = rng.normal(0, 1, (400, 3))
    s /= np.linalg.norm(s, axis=1)[:, None]
    got = [POLE / np.linalg.norm(POLE)]
    for v in s:
        if len(got) < n and max(v @ q for q in got) < 0.80:
            got.append(v)
    got = np.array(got)
    near = np.clip(got @ got[0], -0.2, 1)
    push = 3.0 + 13.0 * (near + 0.2) ** 2 + rng.random(len(got)) * 4
    push[0] = -30.0                          # the piece it sits on went down
    return got, got * push[:, None]


@njit(parallel=True, cache=False)
def march(w, h, cx, cy, seeds, shift, noise, R):
    hit = np.zeros((h, w), np.int32)
    pos = np.zeros((h, w, 3), np.float32)
    m = noise.shape[0]
    for j in prange(h):
        for i in range(w):
            z = R * 1.5
            while z > -R:
                p0, p1, p2 = i + 0.5 - cx, j + 0.5 - cy, z
                for k in range(len(seeds)):
                    a, b, c = p0 - shift[k, 0], p1 - shift[k, 1], p2 - shift[k, 2]
                    d = (a * a + b * b + c * c) ** 0.5
                    if d < R * 0.35 or d > R * 1.12:
                        continue
                    n = noise[int(a + 200) % m, int(b + 200) % m, int(c + 200) % m]
                    if d > R * (0.94 + 0.12 * n):
                        continue
                    e = 0.95 * (n - 0.5)
                    best, who = -9.0, 0
                    for q in range(len(seeds)):
                        v = (a * seeds[q, 0] + b * seeds[q, 1] + c * seeds[q, 2]) / d + e * ((q * 7) % 5 - 2) * 0.35
                        if v > best:
                            best, who = v, q
                    if who == k:
                        hit[j, i] = k + 1
                        pos[j, i, 0], pos[j, i, 1], pos[j, i, 2] = a, b, c
                        break
                if hit[j, i]:
                    break
                z -= 0.5
    return hit, pos


def moon(alive):
    rng = np.random.default_rng(5)
    w, h = W // CELL, H // CELL
    n = sum(zoom(gaussian_filter(rng.random((64, 64, 64)), s, mode="wrap"), 3, order=1, mode="grid-wrap", grid_mode=True) * s ** 1.5 * a for s, a in ((5, 1.0), (2, 0.7), (0.8, 0.4)))
    n = np.clip((n - n.mean()) / n.std() * 0.2 + 0.5, 0, 1).astype(np.float32)
    seeds, shift = plates(rng)
    hit, q = march(w, h, *MID, seeds, shift, n, R)
    on = hit > 0
    d = np.linalg.norm(q, axis=-1) + 1e-6
    full = q + np.concatenate([np.zeros((1, 3)), shift])[hit]
    depth = np.where(on, full[..., 2], np.nan)
    zz = np.where(on, full[..., 2], -R)
    gy, gx = np.gradient(gaussian_filter(zz, 0.6))
    nor = np.dstack([-gx, -gy, np.ones_like(gx)])
    nor /= np.linalg.norm(nor, axis=-1)[..., None]
    sun = np.array((-0.62, -0.42, 0.66))
    sun /= np.linalg.norm(sun)
    lit = np.clip(nor @ sun, 0, 1)
    tone = n[(q[..., 0].astype(int) + 200) % n.shape[0], (q[..., 1].astype(int) + 200) % n.shape[0], (q[..., 2].astype(int) + 200) % n.shape[0]]
    rock = np.array((.40, .37, .36)) + (tone - 0.5)[..., None] * np.array((.42, .40, .42))
    col = rock * (np.array((.085, .10, .16)) + lit[..., None] * np.array((1.25, 1.16, 1.02)))
    wall = np.clip((0.93 - d / R) * 5.5, 0, 1) * on                                 # the broken sides, down to the melt
    away = np.linalg.norm(full - POLE / np.linalg.norm(POLE) * R * 0.75, axis=-1) / R
    heat = wall * np.clip(1.75 - away * 0.95, 0.12, 1)
    if alive:
        heat = heat * np.clip(0.45 + tone * 0.75, 0, 1)
        ramp = np.stack([np.clip(heat * 1.9, 0, 1), np.clip(heat * 1.7 - 0.42, 0, 1) * 0.82, np.clip(heat * 1.8 - 1.1, 0, 1) * 0.6], -1)
        col = col * (1 - np.clip(heat * 1.6, 0, 1))[..., None] + ramp
        glow = gaussian_filter(heat ** 2, 7) * 2.6
        col += glow[..., None] * np.array((.85, .27, .05)) * (0.35 + rock)
    else:
        col = col * (1 - wall * 0.72)[..., None] + (wall * 0.03)[..., None] * np.array((1.0, .5, .4))
    al = on.astype(float)
    if alive:
        out = gaussian_filter(heat ** 2, 8) * 3.0
        col = np.where(on[..., None], col, np.array((1.0, .38, .08)))
        al = np.where(on, 1.0, np.clip(out, 0, 0.6))
    # what came off, small, still going away from the hole
    for i in range(46):
        a = rng.normal(-np.pi / 2, 1.0)
        r = R * (1.12 + 0.75 * rng.random() ** 1.6)
        x, y, s = MID[0] + np.cos(a) * r * 1.25, MID[1] + np.sin(a) * r, 1 + int(5 * rng.random() ** 3)
        for yy in range(-s, s + 1):
            for xx in range(-s, s + 1):
                X, Y = int(x + xx), int(y + yy)
                if max(abs(xx + yy * (i % 3 - 1) * 0.5), abs(yy) * (1 + 0.4 * (i % 2)), abs(xx) * 0.7 + abs(yy) * 0.8) <= s - 0.4 and 0 <= X < w and 0 <= Y < h and not on[Y, X]:
                    f = 0.75 - 0.35 * (xx + yy) / s + 0.12 * ((X * 7 + Y * 3) % 3 - 1)
                    col[Y, X] = np.array((.46, .43, .42)) * f + (np.array((.5, .16, .03)) * max(0, (yy + xx) / s) if alive else 0)
                    al[Y, X] = 1
    return col, al, shift[0] + POLE / np.linalg.norm(POLE) * R


def scene(alive, pic):
    col, al, hub = moon(alive)
    if alive and pic is not None:
        a = np.asarray(pic).astype(float)
        on = (np.abs(a - a[0, 0]).max(-1) > 3).astype(np.float32)
        ys, xs = np.nonzero(on)
        a, on = a[ys.min():ys.max() + 1], on[ys.min():ys.max() + 1]
        w, h = round(a.shape[1] * SIZE), round(a.shape[0] * SIZE)
        small = lambda q: np.asarray(Image.fromarray(q.astype(np.float32)).resize((w, h), Image.BOX))  # noqa: E731
        cover = small(on)
        body = np.stack([small(a[..., i] * on) for i in range(3)], -1) / np.maximum(cover, 1e-3)[..., None] / 255
        x, y = round(MID[0] + hub[0] - w / 2), round(MID[1] + hub[1] - h * 0.80)
        y0 = max(0, -y)
        k = cover[y0:] > 0.45
        col[y + y0:y + h, x:x + w][k] = body[y0:][k] * 1.1
        al[y + y0:y + h, x:x + w][k] = 1
    al = np.round(al * 24) / 24
    return (np.kron(np.dstack([np.clip(col, 0, 1), al]), np.ones((CELL, CELL, 1))) * 255).astype(np.uint8)


if __name__ == "__main__":
    src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/wound.png"
    beast = Image.open(src).convert("RGB") if os.path.exists(src) else None
    for name in ("on", "off"):
        Image.fromarray(scene(name == "on", beast)).save("%s/wound_%s.webp" % (OUT, name), quality=93, method=5, exact=True)
