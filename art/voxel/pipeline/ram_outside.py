#!/usr/bin/env python3
"""The Old Ram's whaling ground as you find it from space (galaxy/deep/whaling.gd
is the place itself, drawn live), and the old outlaw base of the Squatter (dead_base.gd, squat_*.webp): godot/assets/deep/ram_on.webp with the beast
in the gas, and ram_off.webp once it is gone. A texel a game unit, in cells of
the game's size. The beast and the wrecks are the game's own models, drawn first by
    xvfb-run -a godot --path godot -s res://tools/giant_sheet.gd -- /tmp/ram.png ram field,wrecks 0.7 1800x1400 2
    python3 art/voxel/pipeline/ram_outside.py       # 2 s
and the same with squat for ram everywhere, the last line as "ram_outside.py squat", and 0.27 4700x3600 for
0.7 1800x1400: a whole base.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "godot", "assets", "deep")
W, H, CELL = 720, 560, 2
# of each: giant_sheet.gd's ground under it, its gas in the dark and in the light, its own light in that, the seed
LOOKS = {"ram": ((15, 32, 39), (.016, .050, .060), (.070, .170, .165), (.05, .50, .42), 34),
         "squat": ((26, 18, 16), (.046, .028, .024), (.180, .108, .072), (.55, .20, .07), 35)}


def field(rng, size, blur):
    n = gaussian_filter(rng.random(size), blur, mode="wrap")
    return (n - n.min()) / (n.max() - n.min())


def scene(pic, alive, look, stone=False):
    key, dark, gas, own, seed = (np.array(q) for q in look)
    rng = np.random.default_rng(int(seed))
    w, h = W // CELL, H // CELL
    a = np.asarray(pic).astype(float)
    on = (np.abs(a - key).max(-1) > 3).astype(float)
    # shrunk to cells: the mean of what is really there
    small = lambda q: np.asarray(Image.fromarray(q.astype(np.float32)).resize((w, h), Image.BOX))  # noqa: E731
    cover = small(on)
    body = np.stack([small(a[..., i] * on) for i in range(3)], -1) / np.maximum(cover, 1e-3)[..., None] / 255
    y, x = np.mgrid[0:H:CELL, 0:W:CELL].astype(float)
    x, y = x - W / 2, y - H / 2
    big, mid, fine = field(rng, y.shape, 16), field(rng, y.shape, 6), field(rng, y.shape, 2)
    n = big * 0.55 + mid * 0.33 + fine * 0.12
    r = np.hypot(x / 335, y / 262)
    slope = np.clip(0.5 + (np.roll(n, 2, 0) - np.roll(n, -2, 0)) * -9, 0, 1)
    col = dark + gas * (slope * n)[..., None] * 1.5
    if alive:
        red = np.exp(-(x ** 2 + (y + 30) ** 2) / 170.0 ** 2)
        col = col + own * (red * (0.25 + 0.8 * slope))[..., None] * 0.7
    al = np.clip((1.02 - r + (n - 0.5) * 0.9) * 3.0, 0, 1) * np.clip(0.55 + n, 0, 1)
    if stone:                                                                    # built in squares: worn round, like any asteroid
        far = np.hypot(x / 236, (y - 42) / 200) + (big - 0.5) * 0.30 + (mid - 0.5) * 0.16
        pier = (np.abs(x) < 64) & (y > 60) & (y < 250 + 14 * (fine - 0.5))
        cover = np.where((far < 1) | pier, cover, 0)
        body = body * (np.array([1.12, 0.98, 0.90]) * np.where(pier, 1, np.clip((1.02 - far) * 7, 0.45, 1))[..., None])
    k = (cover > 0.45)[..., None]
    hull = body.max(-1) - body.min(-1) < 0.16                                    # old hulls, darker than its lights
    lit = body * np.where(hull, 0.72, 1.3)[..., None]
    haze = np.clip(np.abs(y) / 280 - 0.55, 0, 1)[..., None] * (y < 0)[..., None] * 0.9      # the far ones, through the fog
    col = np.where(k, lit * (1 - haze) + col * haze, col)
    al = np.where(k[..., 0], 1.0, al)
    al = np.round(al * 24) / 24
    return (np.kron(np.dstack([np.clip(col, 0, 1), al]), np.ones((CELL, CELL, 1))) * 255).astype(np.uint8)


if __name__ == "__main__":
    kind = sys.argv[1] if len(sys.argv) > 1 else "ram"
    pic = Image.open("/tmp/%s.png" % kind).convert("RGB")
    for i, name in enumerate(("on", "off")):
        half = pic.crop((pic.width // 2 * i, 0, pic.width // 2 * (i + 1), pic.height))
        im = Image.fromarray(scene(half, name == "on", LOOKS[kind], kind == "squat"))
        im.save("%s/%s_%s.webp" % (OUT, kind, name), quality=93, method=5, exact=True)
