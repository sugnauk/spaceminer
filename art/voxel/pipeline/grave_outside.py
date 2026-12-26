#!/usr/bin/env python3
"""The Ship eater's wreck field as you find it from space (galaxy/deep/graves.gd
is the place itself, drawn live): godot/assets/deep/grave_on.webp with the beast
in the fog, and grave_off.webp once it is gone. A texel a game unit, in cells of
the game's size.
    python3 art/voxel/pipeline/grave_outside.py       # 2 s
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "godot", "assets", "deep")
W, H, CELL = 720, 560, 2
HULL = [(-1, -.16), (-.72, -.30), (-.30, -.26), (-.22, -.46), (.10, -.46), (.16, -.28), (.62, -.24), (1, -.05), (.90, .16), (.30, .26), (-.10, .20), (-.24, .40), (-.52, .36), (-.56, .22), (-.96, .18)]
BOW = [(-.42, -.24), (-.30, -.10), (-.44, .02), (-.28, .12), (-.36, .24), (.22, .22), (.40, .10), (.86, .04), (.98, -.06), (.44, -.14), (.30, -.27)]
STERN = [(-1, -.30), (-.92, -.10), (-1, .06), (-.90, .32), (-.40, .30), (-.34, .52), (-.06, .50), (.04, .28), (.36, .24), (.20, .10), (.42, -.02), (.24, -.14), (.34, -.28), (-.30, -.34)]
SLAB = [(-.70, -.12), (-.30, -.30), (.10, -.22), (.52, -.34), (.80, -.04), (.40, .20), (.06, .12), (-.20, .30), (-.62, .16)]
WRECKS = [(-218, 72, 92, .5, .85, STERN), (-128, 172, 54, -.9, 1, BOW), (66, 190, 104, .16, 1, HULL), (214, 104, 76, 2.5, .85, BOW), (246, -36, 40, 1.1, .7, SLAB), (-262, -58, 34, -1.0, .6, SLAB),
          (-150, -138, 62, .3, .55, HULL), (158, -160, 58, 2.9, .5, STERN), (-30, 236, 22, .7, .9, SLAB), (150, 196, 18, -.4, .9, SLAB)]


def field(rng, size, blur):
    n = gaussian_filter(rng.random(size), blur, mode="wrap")
    return (n - n.min()) / (n.max() - n.min())


def scene(alive):
    rng = np.random.default_rng(21)
    y, x = np.mgrid[0:H:CELL, 0:W:CELL].astype(float)
    x, y = x - W / 2, y - H / 2
    big, mid, small = field(rng, y.shape, 16), field(rng, y.shape, 6), field(rng, y.shape, 2)
    h = big * 0.55 + mid * 0.33 + small * 0.12
    r = np.hypot(x / 320, y / 245)
    fog = np.clip((h - 0.16) * 2.4, 0, 1) * np.clip((1.0 - r + (big - 0.5) * 0.5) * 2.2, 0, 1)
    slope = np.clip(0.5 + (np.roll(h, 2, 0) - np.roll(h, -2, 0)) * -9, 0, 1)
    col = np.array((.040, .075, .125)) + np.array((.10, .145, .20)) * (slope * h)[..., None] * 1.5
    red = np.zeros_like(x)
    if alive:
        red = np.exp(-(x ** 2 + (y + 20) ** 2) / 150.0 ** 2)
        col = col + np.array((.75, .10, .07)) * (red * (0.3 + 0.8 * slope))[..., None] * 0.75
    al = np.clip(fog * 1.15, 0, 0.96)

    def lay(draw, c, a=1.0):
        im = Image.new("L", (W // CELL, H // CELL), 0)
        draw(ImageDraw.Draw(im))
        on = np.array(im) > 128
        col[on] = col[on] * (1 - a) + np.array(c) * a
        al[on] = np.maximum(al[on], a)
        return on

    P = lambda a, b: ((a + W / 2) / CELL, (b + H / 2) / CELL)  # noqa: E731

    def wreck(cx, cy, s, turn, k, shape):
        c, q = math.cos(turn), math.sin(turn)
        T = lambda a, b: P(cx + (a * c - b * q) * s, cy + (a * q + b * c) * s)  # noqa: E731
        on = lay(lambda d: d.polygon([T(*p) for p in shape], fill=255), (.085, .105, .135))
        col[on] *= (0.55 + 0.9 * small[on] + 0.5 * mid[on])[:, None] * k
        top = on & ~np.roll(on, 1, 0)
        col[top] = np.array((.36, .44, .54)) * k
        low = on & ~np.roll(on, -1, 0)
        if alive:
            col[low | (on & ~np.roll(on, 1 if cx > 0 else -1, 1))] += np.array((.55, .10, .07)) * 0.7
        for i in range(4 if shape is HULL else 0):       # torn plates, ribs showing
            e = -0.6 + i * 0.34
            lay(lambda d, e=e: d.line([T(e, -.2), T(e + .05, .16)], fill=255), (.03, .04, .055))

    for w in WRECKS[4:]:
        wreck(*w)
    if alive:
        cx, cy, R = 0, -10, 88
        for s in (-1, 1):                                # its long arms, out to the wrecks
            for (ex, ey) in ((150, 62), (196, -8), (112, 150)):
                pts = []
                for i in range(25):
                    u = i / 24
                    pts.append((s * (R * 0.8 + (ex - R * 0.8) * u), cy + 6 + (ey - cy) * u + 34 * math.sin(u * math.pi) - 20 * math.sin(u * 7)))
                lay(lambda d: d.line([P(*p) for p in pts], fill=255, width=4), (.22, .06, .09))
                for p in pts[2::4]:
                    lay(lambda d: d.point([P(*p)], fill=255), (1, .36, .2))
        for i in range(17):                              # threads, then its mouth arms
            a = -R * 0.92 + i * R * 0.115
            L = 44 + 16 * math.sin(i * 2.1)
            lay(lambda d: d.line([P(a + 5 * math.sin(k * .8 + i), cy + 4 + L * k / 8) for k in range(9)], fill=255), (.80, .52, .50), 0.8)
        for i, a in enumerate((-22, 0, 21)):
            lay(lambda d: d.line([P(a * (1 + k * .10) + 6 * math.sin(k * .9 + i * 2), cy + k * 9) for k in range(12)], fill=255, width=6), (.52, .15, .19))
            lay(lambda d: d.line([P(a * (1 + k * .10) + 4 + 7 * math.sin(k * .9 + i * 2 + .5), cy + k * 9) for k in range(12)], fill=255), (.90, .62, .58))
        q = np.hypot(x - cx, (y - cy) / 1.05)            # its bell
        on = (q < R) & (y < cy + 5 * np.cos((x - cx) / 9))
        e = np.clip(q / R, 0, 1)
        gut = np.exp(-(((np.abs(x - cx) - 30) / 26) ** 2 + ((y - cy + 42) / 24) ** 2) ** 1.4)
        k = (0.42 + 0.5 * e ** 3)[..., None]
        skin = np.array((.52, .13, .19)) * (0.55 + 0.9 * e[..., None]) + np.array((1.0, .20, .12)) * gut[..., None] * (0.7 + 0.5 * mid[..., None])
        col[on] = (col * (1 - k) + skin * k + np.array((.9, .2, .12)) * gut[..., None] * 0.5)[on]
        al[on] = np.maximum(al[on], 0.93)
        rib = on & (np.abs(np.mod(np.arcsin(np.clip((x - cx) / np.sqrt(np.maximum(R * R - ((y - cy) / 1.05) ** 2, 1)), -1, 1)) * 5.1 + .5, 1) - .5) < 0.09 + 0.1 * (e > .8))
        col[rib] = col[rib] * 0.45 + np.array((.95, .60, .56)) * 0.55
        wr = lambda d: d.polygon([P(cx + a * 25, cy - 40 + b * 25 + a * 5) for a, b in HULL], fill=255)  # noqa: E731
        col[lay(wr, (.10, .07, .10))] *= 1.0
        for a in (-14, -2, 9):
            lay(lambda d: d.point([P(a, cy - 42)], fill=255), (1, .88, .6))
    for w in WRECKS[:4]:
        wreck(*w)
    if alive:
        for s, ex, ey in ((-1, 150, 62), (1, 150, 62), (-1, 196, -8), (1, 196, -8)):
            lay(lambda d: d.ellipse([*P(s * ex - 9, ey - 9), *P(s * ex + 9, ey + 9)], fill=255), (.98, .20, .11))
            lay(lambda d: d.ellipse([*P(s * ex - 4, ey - 5), *P(s * ex + 4, ey + 3)], fill=255), (1, .78, .58))
    col = np.round(np.clip(col, 0, 1) * 40) / 40
    al = np.round(al * 24) / 24
    return (np.kron(np.dstack([col, al]), np.ones((CELL, CELL, 1))) * 255).astype(np.uint8)


if __name__ == "__main__":
    for name, alive in (("on", True), ("off", False)):
        im = Image.fromarray(scene(alive))
        im.save("%s/grave_%s.webp" % (OUT, name), quality=93, method=5, exact=True)
        bg = Image.new("RGB", im.size, (8, 9, 18))
        bg.paste(im, (0, 0), im)
        bg.save("/tmp/grave_%s.png" % name)
