"""The game's logo and app icon: the Cruiser, the ship you start with, over
the words INTERSTELLAR CONTRACTOR. Renders art/brand/renders/logo_ship.png,
logo_words.png and icon.png; tools/brand.py puts them together.

    python3 tools/brand_logo.py [ship] [words] [icon]      # default: all three
    python3 tools/brand.py logo

The ship is drawn fresh by art/voxel/pipeline/fine_cruiser.py, as you
start with her. Needs `pip install bpy scipy`."""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation

import brand
import brand_render as B          # (puts the voxel pipeline on the path)
import fine_cruiser

M = B.V.M
CAP = 34                          # height of CONTRACTOR in voxels
STEP = 0                          # how many of her five parts are on: none, as you start with her
TRAIL = (0.08, 0.5, 1.0)


# ---------------------------------------------------------------- words

def letters(s, h, track=0.0):
    """s in the heavy italic as a voxel mask (x right, y up), h voxels tall."""
    size = 600
    f = brand.exo(size)
    top = -f.getbbox("H", anchor="ls")[1]
    k = h / top
    im = Image.new("L", (int(sum(f.getlength(c) for c in s) * 1.3 + len(s) * track * size + 900), 1000), 0)
    d = ImageDraw.Draw(im)
    x = 300
    for c in s:
        d.text((x, 700), c, font=f, fill=255, anchor="ls")
        x += f.getlength(c) + track * size
    im = im.crop((260, 700 - top - 12, int(x) + 60, 712))
    m = (np.asarray(im.resize((int(im.width * k), round(im.height * k)), Image.BOX)) > 118)[::-1].T
    i = np.argwhere(m)
    return m[i[:, 0].min():i[:, 0].max() + 1, i[:, 1].min():i[:, 1].max() + 1]


def spaced(s, w, h):
    """The same, its letters spaced out until the line is w voxels wide."""
    lo, hi = 0.0, 1.0
    for _ in range(14):
        t = (lo + hi) / 2
        if letters(s, h, t).shape[0] < w:
            lo = t
        else:
            hi = t
    return letters(s, h, lo)


def words():
    """Ice blue over white, on a dark plate with a thin cyan edge."""
    big = letters("CONTRACTOR", CAP)
    small = spaced("INTERSTELLAR", big.shape[0] - 8, 25)
    pad = 8
    up = CAP + 17
    tags = np.zeros((max(big.shape[0], 12 + small.shape[0]) + pad * 2, up + small.shape[1] + pad * 2), int)
    tags[pad:pad + big.shape[0], pad:pad + big.shape[1]][big] = 1
    tags[pad + 12:pad + 12 + small.shape[0], pad + up:pad + up + small.shape[1]][small] = 2
    g = np.zeros(tags.shape + (14,), np.uint8)
    face = tags > 0
    back = binary_dilation(face, iterations=2)
    g[back, 0:4] = M["gunmetal2"]
    for t, front, side in ((1, "helix_white", "helix_white2"), (2, "helix_cyan", "helix_cyan")):
        g[tags == t, 4:14] = M[side]
        g[tags == t, 13] = M[front]
    g[back & ~binary_dilation(face), 3] = M["cyan"]
    B.reset((2400, 1200), 64)
    ob = B.fast_mesh(g, "words")
    ob.rotation_euler = (math.radians(90), 0, 0)
    w = g.shape[0]
    k = (w / 190) ** 2
    B.light_area((-w * 0.4, -w * 0.9, w * 0.6), (0, 0, 0), w * 0.8, 9e5 * k, (1, 0.98, 0.95))
    B.light_area((w * 0.6, w * 0.5, w * 0.2), (0, 0, 0), w * 0.5, 4e5 * k, (0.45, 0.65, 1))
    d = w * 1.06 * 70 / 36
    B.camera((-d * 0.04, -d, -d * 0.06), (0, 0, 0), lens=70)
    B.render("logo_words", glow=0.35)


# ---------------------------------------------------------------- ship

def cruiser(loc, rot, length, trail, radius, glow):
    """The Cruiser, `length` long, with her engines burning."""
    m = fine_cruiser.cruiser(STEP)
    i = np.argwhere(m.g)
    lo, hi = i.min(0), i.max(0) + 1
    mid = (lo + hi) / 2
    # engine anchors are game px from her middle; the bells sit about 12 up
    bells = [((x / 1.5 + 2.5) / m.f + m.sx / 2 - mid[0], y / 1.5 / m.f + m.sy / 2 - mid[1],
              (13 if abs(y) < 1 else 12) / m.f - mid[2]) for x, y in (a[:2] for a in m.anchors["engine"])]
    ob = B.fast_mesh(m.g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]], "cruiser")
    ob.location = loc
    ob.scale = (length / max(hi - lo),) * 3
    ob.rotation_euler = [math.radians(a) for a in rot]
    B.bpy.context.view_layer.update()
    B.anchors = lambda name, key: bells
    B.engines(ob, "cruiser", trail, radius, TRAIL, glow)


def ship():
    B.reset((2400, 1300), 48)
    cruiser((0, 0, 0), (60, 0, 7), 100, 40, 2.4, 2.6)
    B.light_area((-50, -110, 100), (0, 0, 0), 60, 4.2e5, (1, 0.98, 0.95))
    B.light_area((90, 60, 60), (0, 0, 0), 60, 2.6e5, (0.35, 0.6, 1))
    B.camera((-14, -150 * 70 / 36, 0), (-14, 0, 0), lens=70)
    B.render("logo_ship", glow=0.45)


def icon():
    B.reset((1024, 1024), 64)
    cruiser((3, 3, 0), (0, 0, 45), 100, 60, 2.2, 3)
    B.light_area((-70, 60, 120), (0, 0, 0), 60, 4.2e5, (1, 0.98, 0.95))
    B.light_area((90, -60, 60), (0, 0, 0), 60, 2.2e5, (0.35, 0.6, 1))
    B.camera((0, -40, 300), (0, 0, 0), lens=104)
    B.render("icon", glow=0.5)


if __name__ == "__main__":
    for part in sys.argv[1:] or ["ship", "words", "icon"]:
        {"ship": ship, "words": words, "icon": icon}[part]()
