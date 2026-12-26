#!/usr/bin/env python3
"""The Sun moth's star as you find it from space (galaxy/deep/corona.gd is the
place itself, drawn live): godot/assets/deep/sun_on.webp with the beast across
it, dark, and sun_off.webp after it has flown in. A texel a game unit, in cells
of the game's size.
    python3 art/voxel/pipeline/corona_outside.py       # 3 s
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "godot", "assets", "deep")
W, H, R, CELL = 720, 560, 118.0, 2
FORE = [(0, 6), (-46, 52), (-104, 84), (-150, 82), (-140, 44), (-112, 10), (-66, -14), (0, -14)]      # its left side, out and up
HIND = [(0, -4), (-66, -16), (-104, -40), (-96, -72), (-70, -100), (-52, -74), (-20, -36), (0, -26)]


def sm(x, a, b):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def heat(k):
    stops = [(0.0, (0, 0, 0)), (.24, (.30, .05, .02)), (.50, (.88, .24, .05)), (.78, (1, .62, .22)), (1.05, (1, .95, .80))]
    return np.stack([np.interp(k, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)


def field(rng, size, blur):
    n = gaussian_filter(rng.random(size), blur, mode="wrap")
    return (n - n.min()) / (n.max() - n.min())


def scene(alive):
    rng = np.random.default_rng(9)
    y, x = np.mgrid[0:H:CELL, 0:W:CELL].astype(float)
    x, y = x - W / 2, y - H / 2
    r, a = np.hypot(x, y), np.arctan2(y, x)
    boil = field(rng, y.shape, 9) * 0.55 + field(rng, y.shape, 2.4) * 0.45
    inn = np.clip(1 - r / R, 0, 1)
    k = 0.52 + (boil - 0.5) * 1.5 + 0.22 * sm(inn, 0, 0.3) - 0.30 * sm(field(rng, y.shape, 7), 0.70, 0.86)
    col = heat(np.round(np.clip(k, 0.2, 1.1) * 14) / 14)
    al = (r < R).astype(float)
    # its fire, and the light that streams off it
    n = field(rng, (128, 720), (5, 5))
    lick = map_coordinates(n, [np.mod((r - R) * 0.9, 128), np.mod((a / math.tau) * 720, 720)], order=1, mode="wrap")
    off = np.maximum(r - R, 0)
    ray = map_coordinates(field(rng, (4, 360), (0.1, 1.6)), [np.zeros_like(a), np.mod(a / math.tau * 360, 360)], order=1, mode="wrap")
    fire = np.exp(-off / (4 + 22 * lick ** 2))
    glow = np.exp(-off / 52.0) * (0.28 + 0.62 * ray) * np.clip(1 - off / 150, 0, 1)
    out = r >= R
    e = np.clip(fire * 0.95 + glow * 0.55, 0, 1.05)
    e = np.round(e * 20) / 20
    col[out] = np.where(e[out][:, None] > 0.02, heat(np.maximum(e[out], 0.34)), 0)
    al[out] = np.clip(e[out] * 1.35, 0, 1)
    if alive:                                            # before it, wings open, its eyes lit
        im = Image.new("L", (W // CELL, H // CELL), 0)
        d = ImageDraw.Draw(im)
        P = lambda q, s: ((q[0] * s * 0.98 + W / 2) / CELL, (H / 2 + 26 - q[1] * 0.80) / CELL)  # noqa: E731
        for s in (-1, 1):
            d.polygon([P(q, s) for q in FORE], fill=255)
            d.polygon([P(q, s) for q in HIND], fill=255)
            d.line([P((-5, 20), s), P((-24, 58), s), P((-52, 74), s)], fill=255, width=1)
        d.ellipse([*P((-15, 32), 1), *P((15, -42), 1)], fill=255)
        d.ellipse([*P((-11, 46), 1), *P((11, 22), 1)], fill=255)
        on = np.array(im) > 128
        rim = on & (gaussian_filter(on.astype(float), 1.6) < 0.80)
        fur = field(rng, y.shape, (1.1, 1.1))
        col[on] = np.array((.070, .034, .040)) * (0.6 + 0.9 * fur[on][:, None])
        col[rim] = np.array((.62, .20, .06)) * (0.5 + 0.8 * fur[rim][:, None])
        al[on] = 1
        spots = np.zeros(y.shape)
        for s in (-1, 1):
            for (ex, ey, er) in ((-88, 48, 15), (-68, -44, 11.5), (-6, 36, 4.2)):
                q = np.hypot((x - s * ex * 0.98) / 1.25, y - 26 + ey * 0.80) / er
                slit = np.abs(x - s * ex * 0.98) < er * 0.24 * np.clip(1.1 - np.abs(y - 26 + ey * 0.80) / er, 0, 1)
                col[q < 1] = (1, .56, .14)
                col[q < 0.6] = (1, .84, .42)
                col[(q < 1) & slit & (er > 5)] = (.05, .01, .01)
                spots = np.maximum(spots, q < 1)
        col = np.clip(col + gaussian_filter(spots, 5)[..., None] * np.array((1, .40, .10)) * 0.55 * on[..., None], 0, 1)
    px = np.dstack([col, al * (al > 0.03)])
    return (np.kron(px, np.ones((CELL, CELL, 1))) * 255).astype(np.uint8)


if __name__ == "__main__":
    for name, alive in (("on", True), ("off", False)):
        im = Image.fromarray(scene(alive))
        im.save("%s/sun_%s.webp" % (OUT, name), quality=93, method=5, exact=True)
        bg = Image.new("RGB", im.size, (8, 9, 18))
        bg.paste(im, (0, 0), im)
        bg.save("/tmp/sun_%s.png" % name)
