"""Galaxy at Large: SHOP SIGNS, real signs instead of labels on the screen
(stations/shop_signs.gd). Every shop has two pieces, both with its name in
letters cut from the game's own fonts:

  vx_sg_<slug>        the big sign on the wall at the shop's far edge: its
                      trade's emblem as a solid object, the name in raised
                      letters, what it sells on a lit strip below
  vx_sg_<slug>_mat    what you can buy, in lit letters in the floor before the
                      door (GOODS, not the name: the board above says that)
  vx_sg_gantry        what holds a sign up over an entrance seen from behind
  vx_sg_<slug>_off    a neon sign with its tubes dark, for the odd flicker

<slug> is the name in lower case with everything but letters and digits as
"_" (shop_signs.gd slug()). A shop with a new name needs a row in SIGNS here;
a great station's own shops (local_shops.gd) have theirs in LOCAL.

Run from the repo root:
    python3 art/voxel/pipeline/shop_signs.py [slugs...] [--fast]

Sizes are world voxels (finer.py); south (-y) faces the camera, and the
signs lean back so their faces meet it square. A sign is at
most 118 wide and 30 high, or its sheet is wider than a GPU takes.
"""
import math
import os
import random
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

import finer as V  # noqa: E402

FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/fonts")
FACE = {"bold": "Rajdhani-Bold.ttf", "fast": "Exo2-Italic.ttf"}
WIDE = 114                      # the most a sign's face may span
EM = 27                         # room for the emblem
FOOT = 3                        # the brackets it stands on


def slug(name):
    return re.sub(r"_+", "_", re.sub(r"[^a-z0-9]", "_", name.lower())).strip("_")


# ================================================================ lettering

_cache = {}


def word(s, cap, face="bold"):
    """The word as cells (True = letter), cap world voxels high: [row][col],
    rows from the top."""
    key = (s, cap, face)
    if key in _cache:
        return _cache[key]
    want = int(round(cap * 2))
    path = os.path.join(FONTS, FACE[face])
    size = want
    while True:                                          # the size whose capitals are this many cells high
        f = ImageFont.truetype(path, size)
        b = f.getbbox("H")
        if b[3] - b[1] >= want:
            break
        size += 1
    gap = max(1, want // 12)
    x, w = 0, sum(int(math.ceil(f.getlength(c))) + gap for c in s) + 8
    img = Image.new("L", (w, want + 8), 0)
    d = ImageDraw.Draw(img)
    for c in s:                                          # letter by letter, each on a whole cell
        d.text((x + 2, 4 - b[1]), c, font=f, fill=255)
        x += int(round(f.getlength(c))) + gap
    a = np.asarray(img) > 118
    cols = np.nonzero(a.any(axis=0))[0]
    a = a[4:4 + want, cols[0]:cols[-1] + 1]
    _cache[key] = a
    return a


def fit(s, wide, cap, face="bold"):
    """The tallest lettering of s no higher than cap that is at most wide."""
    while cap > 3 and word(s, cap, face).shape[1] / 2.0 > wide:
        cap -= 0.5
    return word(s, cap, face), cap


def stencil(a):
    """The bridges of a stencil: a cut through each letter's middle row."""
    a = a.copy()
    h = a.shape[0]
    a[h // 2:h // 2 + 1] = False
    return a


def letters(m, a, cx, z0, y, deep, mat, edge=None):
    """Raised letters centred on cx, from height z0, standing `deep` out of
    the face at y. edge: what their sides and lower rim are made of."""
    h, w = a.shape
    i0 = int(round((cx + m.sx / 4.0) * 2 - w / 2.0))
    k0 = int(round(z0 * 2))
    j1 = int(round((y + m.sy / 4.0) * 2))
    n = max(1, int(round(deep * 2)))
    for r in range(h):
        k = k0 + h - 1 - r
        if not 0 <= k < m.sz:
            continue
        for c in np.nonzero(a[r])[0]:
            i = i0 + int(c)
            if 0 <= i < m.sx:
                m.g[i, j1 - n:j1, k] = V.M[edge or mat]
                m.g[i, j1 - n, k] = V.M[mat]


def flat(m, a, cx, cy, z, mat):
    """Letters lying in the top of a slab whose surface is at z."""
    h, w = a.shape
    i0 = int(round((cx + m.sx / 4.0) * 2 - w / 2.0))
    j0 = int(round((cy + m.sy / 4.0) * 2 + h / 2.0)) - 1
    k = int(round(z * 2))
    for r in range(h):
        for c in np.nonzero(a[r])[0]:
            m.g[i0 + int(c), j0 - r, k - 1] = V.M[mat]


# ================================================================== emblems
#
# Each is a solid thing about 24 wide, 8 deep and 24 high, standing on z with
# its middle at x and its face towards -y.


def _disc(m, x, z, r, y0, y1, mat, hole=0.0):
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Z - z)
    m.fill((d <= r) & (d >= hole) & (Y > y0) & (Y < y1), mat)


def _poly(m, pts, y0, y1, mat, **kw):
    """An upright plate cut to the outline pts (x, z)."""
    X, Y, Z = m._grid()
    x, z = X[:, :, 0][:, :1], Z[0, 0, :][None, :]
    ins = np.zeros((m.sx, m.sz), bool)
    for (xa, za), (xb, zb) in zip(pts, pts[1:] + pts[:1]):
        ins ^= ((za > z) != (zb > z)) & (x < (xb - xa) * (z - za) / (zb - za + 1e-9) + xa)
    m.fill(ins[:, None, :] & (Y > y0) & (Y < y1), mat, **kw)


def e_cup(m, x, z):
    X, Y, Z = m._grid()
    r = 8.0 + (Z - z - 3) * 0.12
    m.cylinder((x, 0, z), 10.5, 2, "z", "ivory2", r2=11.5)
    on = (np.hypot(X - x, Y * 1.5) < r) & (Z > z + 2) & (Z < z + 16)
    m.fill(on, "ivory")
    m.fill(on & (Z > z + 7) & (Z < z + 10.5), "fabric_rust")
    m.fill((np.hypot(X - x, Y * 1.5) < r - 1.2) & (Z > z + 15) & (Z < z + 16.1), "bark")
    d = np.hypot(np.hypot(X - x - 9.5, Z - z - 9) - 4.0, Y)
    m.fill((d < 1.2) & (X > x + 8), "ivory")
    for k, dx in enumerate((-4, 0.5, 5)):                                    # steam
        p = [(x + dx + math.sin(t * 1.1 + k * 2) * 1.2, 0, z + 17.5 + t) for t in range(0, 7)]
        for a, b in zip(p, p[1:]):
            m.bar(a, b, 0.7, "vapour")


def e_bowl(m, x, z):
    X, Y, Z = m._grid()
    r = 6 + np.sqrt(np.clip(Z - z - 1.5, 0, 12) / 12.0) * 6.5
    on = (np.hypot(X - x, Y * 2.0) < r) & (Z > z + 1.5) & (Z < z + 13)
    m.fill(on, "red")
    m.fill(on & (Z > z + 10.5), "fire_yellow")
    m.fill(on & (Z > z + 6) & (Z < z + 8) & (np.floor((X - x) / 2.5) % 2 == 0), "ivory")
    m.cylinder((x, 0, z), 5, 2, "z", "red2")
    rnd = random.Random(3)
    for _ in range(16):                                                      # noodles heaped over the rim
        a = rnd.uniform(-9, 5)
        m.bar((x + a, rnd.uniform(-2.5, 1), z + 13), (x + a + 4, rnd.uniform(-2.5, 1), z + 13 + rnd.uniform(0.5, 3)), 0.75, rnd.choice(("fabric_oat", "ter_flower", "ivory2")))
    m.ellipsoid((x - 4, -1.5, z + 14.6), (3, 2, 2), "ivory")
    m.ellipsoid((x - 4, -2.2, z + 15), (1.4, 1.6, 1.4), "fire_yellow")
    for d in (0, 3.2):                                                       # chopsticks
        m.bar((x + 2 + d, 0, z + 12), (x + 9 + d, 0.5, z + 26), 0.7, "wood_warm")


def e_grill(m, x, z):
    _flame(m, x, z, 1.0)
    for (a, b) in (((-11, 4), (11, 21)), ((11, 4), (-11, 21))):              # two skewers crossed before it
        y = -2.5 if a[0] < 0 else -3.8
        m.bar((x + a[0], y, z + a[1]), (x + b[0], y, z + b[1]), 0.55, "bare_metal")
        for k, c in enumerate(("fabric_rust", "leaf3", "bark", "fabric_rust")):
            t = 0.24 + k * 0.17
            m.ellipsoid((x + a[0] + (b[0] - a[0]) * t, y, z + a[1] + (b[1] - a[1]) * t), (2.1, 1.7, 2.1), c)


def _flame(m, x, z, s, mats=("fire_deep", "fire_orange", "fire_yellow")):
    out = [(-9, 6), (-6, 1), (0, 0), (6, 1), (9, 6), (8, 12), (5.5, 9), (5, 17), (1, 25), (-1, 17), (-4, 20), (-5, 12), (-8, 15)]
    for k, c in enumerate(mats):
        q = s * (1 - k * 0.27)
        _poly(m, [(x + a * q, z + 0.5 + k + b * q) for a, b in out], -1.4 - k * 0.6, 2.0 - k * 0.5, c)


def e_flame(m, x, z):
    _flame(m, x, z, 1.0)


def e_mug(m, x, z):
    X, Y, Z = m._grid()
    on = (np.hypot(X - x + 2, Y * 1.6) < 8) & (Z > z) & (Z < z + 18)
    m.fill(on, "fire_yellow")
    m.fill(on & (np.floor((X - x + 2) / 2.6) % 2 == 0), "wood_warm")
    for h in (1.2, 14.5):
        m.fill((np.hypot(X - x + 2, Y * 1.6) < 8.5) & (np.abs(Z - z - h) < 1.2), "bare_metal")
    for (dx, dz, r) in ((-7, 19, 3), (-2, 20.5, 3.8), (3, 19, 3), (5, 16.5, 2.2)):
        m.ellipsoid((x + dx, -0.5, z + dz), (r, r * 0.9, r), "ivory")
    d = np.hypot(np.maximum(np.abs(X - x - 7) - 1, 0), np.maximum(np.abs(Z - z - 9) - 3, 0))
    m.fill((np.abs(d - 3) < 1.1) & (X > x + 6) & (np.abs(Y) < 1.3), "bare_metal")


def e_stim(m, x, z):
    a, b = np.array((x - 9, 0, z + 3)), np.array((x + 8, 0, z + 21))
    p = lambda t: tuple(a + (b - a) * t)
    m.bar(p(-0.02), p(0.2), 0.5, "bare_metal")
    m.bar(p(0.2), p(0.28), 1.8, "steel2")
    m.bar(p(0.28), p(0.8), 3.2, "neon_amber")
    m.bar(p(0.4), p(0.44), 3.5, "ivory")
    m.bar(p(0.6), p(0.64), 3.5, "ivory")
    m.bar(p(0.8), p(0.86), 3.8, "steel2")
    m.bar(p(0.86), p(1.0), 1.2, "bare_metal")
    m.bar((x + 5.4, 0, z + 23.4), (x + 10.6, 0, z + 18.6), 1.1, "steel2")
    _poly(m, [(x - 3, z + 23), (x - 9, z + 14), (x - 6, z + 14), (x - 8, z + 8), (x - 1, z + 16), (x - 4.5, z + 16)], -3.8, -2, "fire_yellow")


def e_grenade(m, x, z):
    m.ellipsoid((x, 0, z + 9), (8.2, 4.4, 9), "olive")
    X, Y, Z = m._grid()
    body = m.g == V.M["olive"]
    m.fill(body & ((np.abs((X - x) % 4 - 2) < 0.45) | (np.abs((Z - z) % 4.5 - 2) < 0.45)), "olive2")
    m.box(x - 3, -2, z + 17, x + 3, 2, z + 20, "steel2")
    m.bar((x + 1, 0, z + 20.5), (x + 9, 0, z + 12), 0.9, "bare_metal")
    m.bar((x - 2, 0, z + 20.5), (x + 2, 0, z + 20.5), 1, "bare_metal")
    d = np.hypot(np.hypot(X - x + 7, Z - z - 19.5) - 3, Y)
    m.fill(d < 0.8, "brass")
    m.box(x - 8, -4, z + 7.5, x + 8, 0, z + 9.5, "neon_red", only_solid=True)


def e_shears(m, x, z):
    X, Y, Z = m._grid()                                                      # a barber's pole and open scissors
    on = (np.hypot(X - x + 7, Y) < 3) & (Z > z + 3) & (Z < z + 21)
    m.fill(on, "ivory")
    s = (np.arctan2(Y, X - x + 7) / (2 * math.pi) * 9 + (Z - z)) % 9
    m.fill(on & (s < 2.8), "neon_red")
    m.fill(on & (s > 4.5) & (s < 7.2), "neon_cyan")
    for h in (0.5, 21):
        m.cylinder((x - 7, 0, z + h), 3.8, 2.6, "z", "brass")
    m.ellipsoid((x - 7, 0, z + 24), (2, 2, 1.8), "brass")
    for s in (-1, 1):
        m.bar((x + 5 - s * 2.6, -0.6 * s, z + 7), (x + 5 + s * 3.4, -0.6 * s, z + 23), 1.3, "bare_metal", r2=0.6)
        d = np.hypot(np.hypot(X - x - 5 + s * 3.4, Z - z - 4) - 2.6, Y + 0.6 * s)
        m.fill(d < 1.0, "neon_pink")


def e_spool(m, x, z):
    X, Y, Z = m._grid()
    on = (np.hypot(X - x + 2, Y * 1.5) < 6.5) & (Z > z + 3) & (Z < z + 18)
    m.fill(on, "neon_pink")
    m.fill(on & ((Z * 2).astype(int) % 3 == 0), "oru_orchid")
    for h in (0, 18):
        m.fill((np.hypot(X - x + 2, Y * 1.5) < 8.5) & (Z > z + h) & (Z < z + h + 3), "wood_warm")
    m.bar((x + 5, -4, z + 1), (x + 10, -4, z + 24), 0.8, "bare_metal", r2=0.4)
    m.sag((x + 4, -3, z + 14), (x + 9.4, -4, z + 21), 4, 0.5, "neon_pink")


def e_helm(m, x, z):
    X, Y, Z = m._grid()
    m.ellipsoid((x, 0, z + 11), (9.5, 4.5, 11), "helix_white2")
    m.box(x - 10, -5, z, x + 10, 5, z + 3.5, 0)
    m.fill((np.hypot((X - x) / 7.2, (Z - z - 11) / 4.6) < 1) & (Y < -1) & (Y > -5) & (m.g > 0), "neon_cyan2")
    m.fill((np.hypot((X - x + 1.5) / 5, (Z - z - 12.5) / 1.4) < 1) & (Y < -1) & (m.g > 0), "neon_cyan")
    m.box(x - 7.5, -3, z + 2.5, x + 7.5, 3, z + 5.5, "steel2")
    m.box(x - 1, -4.5, z + 17, x + 1, 4, z + 22, "neon_red", only_solid=True)
    d = np.hypot(np.hypot((X - x) / 1.0, (Y) * 1.6) - 10, Z - z - 24)
    m.fill(d < 0.9, "fire_yellow")                                           # the halo


def e_plate(m, x, z):
    out = [(-10, 21), (-4, 23), (0, 19.5), (4, 23), (10, 21), (9, 9), (5, 2), (0, 0), (-5, 2), (-9, 9)]
    _poly(m, [(x + a, z + b) for a, b in out], -1, 3, "war_gun")
    _poly(m, [(x + a * 0.86, z + 1.5 + b * 0.87) for a, b in out], -2.2, 1, "bare_metal")
    m.box(x - 0.6, -3, z + 3, x + 0.6, -1, z + 19, "war_gun2")
    for h in (6.5, 10.5):
        m.box(x - 7, -2.7, z + h, x + 7, -2, z + h + 0.8, "war_gun2", only_solid=True)
    for s in (-1, 1):
        _poly(m, [(x + s * 1.6, z + 12.5), (x + s * 7.4, z + 14.5), (x + s * 7.4, z + 18), (x + s * 2.4, z + 16.5)], -3.4, -1.5, "war_red")
        m.ellipsoid((x + s * 10, 0.5, z + 20), (3.4, 3.8, 3.4), "war_gun")


def e_gun(m, x, z, body="war_gun", trim="bare_metal", glow=None):
    m.block(x - 12, -1.8, z + 12, x + 8, 1.8, z + 18, body, 0.5)             # a heavy pistol, side on
    m.block(x - 13, -1.2, z + 14, x - 11, 1.2, z + 17, trim, 0.4)
    m.box(x - 12, -2.2, z + 17.4, x + 8, 2.2, z + 19, trim)
    for k in range(4):
        m.box(x + 1.5 + k * 1.6, -2.4, z + 13.5, x + 2.3 + k * 1.6, 2.4, z + 17, trim)
    _poly(m, [(x + 1.5, z + 12.5), (x + 8, z + 12.5), (x + 11.5, z + 1), (x + 5, z + 0.5)], -1.8, 1.8, "bark2" if body != "ivory" else "brass")
    _poly(m, [(x + 3, z + 10.5), (x + 7, z + 10.5), (x + 9.6, z + 2.5), (x + 6, z + 2.2)], -2.4, 2.4, "wood_warm2" if glow is None else body)
    X, Y, Z = m._grid()
    m.fill((np.abs(np.hypot(X - x + 1, Z - z - 9.5) - 3) < 0.7) & (np.abs(Y) < 0.8) & (Z < z + 12), trim)
    m.box(x - 1.2, -0.7, z + 8.5, x - 0.2, 0.7, z + 12, trim)
    m.box(x - 10.5, -0.8, z + 19, x - 9.5, 0.8, z + 20.5, trim)
    if glow:
        m.box(x - 9, -2.4, z + 14.6, x, -1.5, z + 15.8, glow)


def e_sight(m, x, z):
    c = z + 12
    _disc(m, x, c, 10.5, -1.5, 2, "corv_gold", 8.4)
    _disc(m, x, c, 8.4, -0.5, 1, "corv_navy2")
    for (dx, dz) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        m.bar((x + dx * 3, -1.2, c + dz * 3), (x + dx * 12, -1.2, c + dz * 12), 0.75, "corv_gold")
    m.dot(x, -1.5, c, "neon_red", 1.3)


def e_med(m, x, z):
    m.block(x - 11, -2, z + 1, x + 11, 2.5, z + 23, "helix_white", 1.5)
    for (a, b) in ((3.2, 8.2), (8.2, 3.2)):
        m.box(x - a, -4, z + 12 - b, x + a, -1, z + 12 + b, "neon_red")
    m.box(x - 11, -2.5, z + 1, x + 11, -1.5, z + 2, "neon_red2")


def e_wrench(m, x, z):
    X, Y, Z = m._grid()
    for (s, c) in ((1, "bare_metal"), (-1, "neon_cyan2")):
        y = -1.8 * s
        a, b = (x - 8 * s, y, z + 3.5), (x + 6.5 * s, y, z + 18.5)
        m.bar(a, b, 1.6, c)
        for q, r in ((a, 3.2), (b, 4.6)):
            m.fill((np.hypot(X - q[0], Z - q[2]) < r) & (np.abs(Y - y) < 1.5), c)
        u = np.array((s * 0.7, 0.72))
        w = (X - b[0]) * u[0] + (Z - b[2]) * u[1]
        t = np.abs((X - b[0]) * u[1] - (Z - b[2]) * u[0])
        m.fill((w > -0.6) & (t < 1.9) & (np.abs(Y - y) < 1.6) & (w < 6), 0)
        m.fill((np.hypot(X - a[0], Z - a[2]) < 1.4) & (np.abs(Y - y) < 1.6), 0)


def e_drill(m, x, z):
    X, Y, Z = m._grid()
    h = Z - z                                                               # the bit, point down, in its collar
    r = np.clip(h * 0.52, 0, 8)
    on = (np.hypot(X - x, Y * 1.7) < r) & (h > 0) & (h < 17)
    m.fill(on, "bare_metal")
    s = (np.arctan2(Y * 1.7, X - x) / (2 * math.pi) * 5 + h) % 5
    m.fill(on & (s < 1.8), "soot")
    m.fill((np.hypot(X - x, Y * 1.7) < 9.5) & (h > 16) & (h < 20), "opt_yellow")
    m.fill((np.hypot(X - x, Y * 1.7) < 9.6) & (h > 16) & (h < 20) & (np.floor((X - x + h) / 2.4) % 2 == 0), "hazard_k")
    m.fill((np.hypot(X - x, Y * 1.7) < 6) & (h > 20) & (h < 24), "war_gun")


def e_gear(m, x, z, mat="copper", hub="fire_orange"):
    c = z + 12
    X, Y, Z = m._grid()
    d, a = np.hypot(X - x, Z - c), np.arctan2(Z - c, X - x)
    m.fill(((d < 9) | ((d < 12) & (np.cos(a * 8) > 0.15))) & (np.abs(Y) < 2), mat)
    m.fill((d < 6.6) & (d > 4.2) & (np.cos(a * 4) < 0.6) & (np.abs(Y) < 2.1), 0)
    m.fill((d < 6.8) & (Y > 0.5) & (Y < 1.5) & (m.g == 0), "soot")
    m.fill((d < 3) & (np.abs(Y) < 3), hub)


def e_missile(m, x, z):
    a, b = np.array((x - 8.5, 0, z + 3)), np.array((x + 8.5, 0, z + 20.5))
    p = lambda t: tuple(a + (b - a) * t)
    m.bar(p(0.05), p(0.74), 3.1, "ivory2")
    m.bar(p(0.74), p(1.06), 3.1, "war_red", r2=0.3)
    m.bar(p(0.3), p(0.36), 3.4, "war_red")
    m.bar(p(0.6), p(0.63), 3.4, "war_gun")
    n = np.array((-0.72, 0, 0.7))
    for s in (-1, 1):
        for t in np.linspace(0, 1, 8):
            m.bar(p(0.02 + t * 0.2), tuple(np.array(p(0.0 + t * 0.06)) + n * s * (7 - t * 4)), 0.7, "war_gun")
    m.bar(p(-0.02), p(-0.14), 2.2, "fire_yellow", r2=1.0)


def e_drone(m, x, z):
    m.ellipsoid((x, 0, z + 11), (7, 4.2, 5.5), "helix_white2")
    m.ellipsoid((x, -3, z + 10.5), (3.4, 2.2, 3.4), "umbra_black")
    m.dot(x, -4.8, z + 10.5, "neon_cyan", 1.7)
    for s in (-1, 1):
        m.bar((x + s * 5, 0, z + 13), (x + s * 10, 0, z + 18), 1.0, "steel2")
        m.box(x + s * 10 - 0.7, -0.7, z + 17, x + s * 10 + 0.7, 0.7, z + 21, "steel2")
        m.ellipsoid((x + s * 9, 0, z + 21), (5.5, 3.5, 0.8), "neon_cyan2")
        m.bar((x + s * 3, -1, z + 7), (x + s * 5.5, -1.5, z + 1.5), 0.8, "steel2")
        m.bar((x + s * 5.5, -1.5, z + 1.5), (x + s * 3, -1.5, z + 0.5), 0.8, "opt_yellow")


def e_dome(m, x, z):
    X, Y, Z = m._grid()
    m.block(x - 12, -3, z, x + 12, 3, z + 3, "gunmetal2", 0.6)
    on = (np.hypot(X - x, Z - z - 3) < 10.5) & (Z > z + 3) & (np.abs(Y) < 2.6)
    m.fill(on, "teal2")
    a = np.arctan2(Z - z - 3, X - x)
    m.fill(on & ((np.hypot(X - x, Z - z - 3) > 9.4) | (np.abs(np.sin(a * 3)) < 0.14) | (np.abs(np.hypot(X - x, Z - z - 3) - 5.4) < 0.6)), "ivory")
    m.box(x - 2.2, -3.4, z + 3, x + 2.2, -1, z + 9, "fire_yellow")
    m.bar((x, 0, z + 13), (x, 0, z + 21), 0.6, "steel2")
    m.dot(x, 0, z + 21.5, "neon_red", 1.3)


def e_crates(m, x, z):
    for (dx, dz, w, c, t) in ((-6, 0, 11, "blue2", "ivory"), (6, 0, 11, "ochre", "hazard_k"), (0, 11, 11, "teal2", "ivory")):
        a, b = x + dx - w / 2.0, z + dz
        m.block(a, -3, b, a + w, 3, b + 10.4, c, 0.5)
        for q in (a, a + w - 1.4):
            m.box(q, -3.5, b, q + 1.4, -3, b + 10.4, "steel2")
        for h in (b, b + 9.2):
            m.box(a, -3.5, h, a + w, -3, h + 1.2, "steel2")
        m.box(a + 3.5, -3.5, b + 4, a + w - 3.5, -3, b + 6.5, t)


def e_bot(m, x, z):
    m.block(x - 9, -3.6, z + 3, x + 9, 3.6, z + 17, "opt_yellow", 1.5)
    m.block(x - 7, -4.2, z + 7, x + 7, -3, z + 14.5, "umbra_black", 0.6)
    for s in (-1, 1):
        m.fill(np.hypot(np.hypot(*[q for q in (m._grid()[0] - x - s * 3.4, m._grid()[2] - z - 11)]), m._grid()[1] + 4.2) < 1.8, "neon_cyan")
        m.block(x + s * 10.4 - 1.5, -2, z + 7, x + s * 10.4 + 1.5, 2, z + 13, "steel2", 0.5)
    m.box(x - 4, -4.2, z + 4.6, x + 4, -3.4, z + 5.6, "soot")
    m.box(x - 5, -2.4, z, x + 5, 2.4, z + 3, "steel2")
    m.bar((x, 0, z + 17), (x, 0, z + 21), 0.7, "steel2")
    m.dot(x, 0, z + 22, "neon_red", 1.8)


def e_plant(m, x, z):
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Y * 1.5) < 5 + (Z - z) * 0.25) & (Z > z) & (Z < z + 8), "fabric_rust")
    m.fill((np.hypot(X - x, Y * 1.5) < 7.8) & (Z > z + 7) & (Z < z + 9), "rust")
    for k, (a, n, c) in enumerate(((-1.15, 14, "leaf2"), (1.15, 14, "leaf2"), (-0.65, 17, "leaf3"), (0.65, 17, "leaf3"), (-0.2, 18, "leaf1"), (0.25, 17, "leaf3"))):
        y = -2 + (k % 3) * 1.4
        p = [(x + math.sin(a) * t * (1 + t / n * 0.12), y, z + 8.5 + math.cos(a * (0.6 + 0.5 * t / n)) * t) for t in np.linspace(0, n, 9)]
        for i, (q, r) in enumerate(zip(p, p[1:])):
            m.bar(q, r, 0.7 + 1.9 * math.sin(math.pi * (i + 0.5) / 8.5), c)
        m.bar(p[1], p[6], 0.5, "ter_tip")


def e_paint(m, x, z):
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - x, Y * 1.6) < 8) & (Z > z) & (Z < z + 14), "bare_metal")
    m.fill((np.hypot(X - x, Y * 1.6) < 8.6) & (Z > z + 13) & (Z < z + 15), "steel2")
    m.fill((np.hypot(X - x, Y * 1.6) < 7.4) & (Z > z + 14) & (Z < z + 15.4), "neon_pink")
    for k, (dx, n, c) in enumerate(((-6, 6, "neon_pink"), (-3, 11, "neon_amber"), (0, 7, "neon_cyan"), (3, 12, "neon_violet"), (6, 8, "neon_pink"))):
        y = -math.sqrt(max(0.0, 8.2 ** 2 - dx ** 2)) / 1.6 - 0.2
        m.bar((x + dx, y, z + 14.6), (x + dx, y, z + 14.6 - n), 1.2, c)
    m.bar((x + 2, 0, z + 14), (x + 9, 0, z + 23), 1.1, "wood_warm")
    m.bar((x + 0, 0, z + 12), (x + 3.4, 0, z + 16), 2.0, "steel2")


def e_badge(m, x, z):
    c = z + 12
    pts = []
    for k in range(12):
        a, r = math.pi / 2 + k * math.pi / 6, 12 if k % 2 == 0 else 7.2
        pts.append((x + math.cos(a) * r, c + math.sin(a) * r))
    _poly(m, pts, -1, 2, "gold")
    _disc(m, x, c, 6.6, -2, 1, "corv_navy")
    _disc(m, x, c, 6.6, -2.5, 0, "gold", 5.6)
    m.box(x - 3.4, -3, c + 2.4, x + 3.4, -1.5, c + 3.4, "neon_cyan")          # scales
    m.bar((x, -2.4, c - 3.6), (x, -2.4, c + 4), 0.6, "neon_cyan")
    m.box(x - 2.2, -3, c - 4, x + 2.2, -1.5, c - 3.2, "neon_cyan")
    for s in (-1, 1):
        m.box(x + s * 3.2 - 1.3, -3, c - 0.4, x + s * 3.2 + 1.3, -1.5, c + 0.6, "neon_cyan")


def e_target(m, x, z):
    c = z + 12
    for r, y, k in ((11, 0, "war_red"), (8.4, -0.6, "ivory"), (5.8, -1.2, "war_red"), (3, -1.8, "ivory")):
        _disc(m, x, c, r, y - 1, 2, k)
    m.bar((x, -2.5, c), (x + 9, -4, z + 23), 0.8, "bark2")
    for s in (0, 1.6):
        m.bar((x + 7 + s, -4, z + 20 + s), (x + 11 + s * 0.4, -4, z + 20 + s), 0.6, "neon_cyan")


def e_eye(m, x, z):
    X, Y, Z = m._grid()
    c = z + 12
    al = (np.hypot(X - x, Z - c + 9) < 15) & (np.hypot(X - x, Z - c - 9) < 15)
    m.fill(al & (np.abs(Y) < 1.6), "neon_violet")
    al2 = (np.hypot(X - x, Z - c + 9) < 13.4) & (np.hypot(X - x, Z - c - 9) < 13.4)
    m.fill(al2 & (Y > -2) & (Y < -0.6), "umbra_black")
    _disc(m, x, c, 3.6, -3, 0, "neon_violet")
    m.box(x - 0.8, -3.6, c - 3, x + 0.8, -2, c + 3, "umbra_black2")
    m.bar((x - 10, -2.6, z + 3), (x + 10, -2.6, z + 21), 0.9, "neon_red")


def e_ship(m, x, z):
    m.ellipsoid((x - 1, 0, z + 12), (11, 3.2, 4), "ivory2")
    m.bar((x + 5, 0, z + 12), (x + 12.5, 0, z + 11.4), 2.5, "ivory2", r2=0.6)
    m.ellipsoid((x + 3, -1.4, z + 14), (4, 2.4, 2.4), "neon_cyan")
    _poly(m, [(x - 10, z + 13), (x - 1, z + 13), (x - 8, z + 22), (x - 12, z + 22)], -1, 1, "teal2")
    _poly(m, [(x - 9, z + 11), (x + 3, z + 11), (x - 6, z + 2), (x - 10, z + 3)], -3, -1.4, "teal2")
    m.bar((x - 11, 0, z + 12), (x - 13, 0, z + 12), 2.4, "neon_cyan")
    m.box(x - 7, -3.6, z + 11.4, x + 5, -2, z + 12.6, "neon_amber", only_solid=True)


def e_gavel(m, x, z):
    m.box(x - 10, -2.4, z, x + 6, 2.4, z + 3, "wood_warm")
    m.box(x - 9, -2.6, z + 3, x + 5, 2.6, z + 4.4, "fire_yellow")
    m.bar((x - 1, -0.4, z + 11), (x + 12, -0.4, z + 21), 1.2, "wood_warm")
    m.bar((x - 7.6, -0.4, z + 15.4), (x + 1.4, -0.4, z + 6.4), 3.6, "bare_metal")
    m.bar((x - 5.2, -0.4, z + 13), (x - 1, -0.4, z + 8.8), 4.2, "fire_yellow")


def e_anvil(m, x, z):
    _poly(m, [(x - 7, z), (x + 7, z), (x + 5, z + 3), (x + 3, z + 7), (x + 9, z + 9), (x + 9, z + 14), (x - 5, z + 14), (x - 12, z + 12.5), (x - 5, z + 9), (x - 3, z + 7), (x - 5, z + 3)], -2.6, 2.6, "war_gun")
    m.box(x - 6, -2.8, z + 13, x + 9, 2.8, z + 14.4, "bare_metal")
    m.bar((x - 2, -0.5, z + 16), (x + 8, -0.5, z + 23), 0.9, "wood_warm")
    m.bar((x - 4.4, -0.5, z + 19), (x + 0.6, -0.5, z + 13.6 + 1.6), 2.2, "bare_metal")
    for (a, b) in ((-8, 17), (-10, 19), (-6, 20)):
        m.dot(x + a, -1, z + b, "fire_yellow", 0.8)


def e_fang(m, x, z):
    for k, (s, h) in enumerate(((-9, 15), (-4.5, 21), (0, 24), (4.5, 21), (9, 15))):
        p = [(x + s + math.sin(t * 2.4) * s * 0.16, -1.5 + t * 1.2, z + t * h) for t in np.linspace(0, 1, 7)]
        for i, (a, b) in enumerate(zip(p, p[1:])):
            m.bar(a, b, 2.3 * (1 - i / 7.0) + 0.3, "st_tooth")
    m.ellipsoid((x, 0, z + 2.5), (12, 3.6, 3.4), "gb_gum")
    for s in (-6.5, -2, 2, 6.5):
        m.dot(x + s, -3.4, z + 2.6, "neon_red", 0.9)


def e_pod(m, x, z):
    m.ellipsoid((x, 0, z + 11), (8.4, 4, 11), "red2")
    m.ellipsoid((x, -2, z + 10), (5, 3.4, 7), "neon_red")
    m.ellipsoid((x + 0.5, -3.6, z + 9.5), (2, 2.4, 3.6), "fire_yellow")
    for a in (-1.2, -0.6, 0.6, 1.2):
        m.bar((x + math.sin(a) * 4, -1, z + 21 - abs(a) * 3), (x + math.sin(a) * 11, 0, z + 23.5 - abs(a) * 5), 0.9, "st_tooth", r2=0.4)


def e_dice(m, x, z):
    def die(dx, dz, w, pips, c, p):
        a, b = x + dx, z + dz
        m.block(a, -3, b, a + w, 3, b + w, c, 1.0)
        for (u, v) in pips:
            m.dot(a + w * u, -3.2, b + w * v, p, 1.05)
    die(-11.5, 0, 12, [(0.25, 0.25), (0.75, 0.75), (0.5, 0.5), (0.25, 0.75), (0.75, 0.25)], "red", "ivory")
    die(-0.5, 0.5, 12, [(0.25, 0.25), (0.75, 0.75)], "ivory", "red2")
    die(-6, 12, 12, [(0.25, 0.2), (0.75, 0.2), (0.25, 0.5), (0.75, 0.5), (0.25, 0.8), (0.75, 0.8)], "gold", "red2")


def e_mask(m, x, z):
    _poly(m, [(x - 9, z + 21), (x, z + 24), (x + 9, z + 21), (x + 8, z + 9), (x, z), (x - 8, z + 9)], -1, 2.5, "umbra_violet")
    _poly(m, [(x - 7.6, z + 19.6), (x, z + 22), (x + 7.6, z + 19.6), (x + 6.6, z + 9.6), (x, z + 2.4), (x - 6.6, z + 9.6)], -2.4, 0, "umbra_black")
    for s in (-1, 1):
        _poly(m, [(x + s * 1.4, z + 13), (x + s * 6.4, z + 16.4), (x + s * 5.4, z + 12.6)], -3, -1.4, "neon_violet")
    m.box(x - 0.5, -3, z + 4, x + 0.5, -2, z + 11, "neon_violet")


def e_atom(m, x, z):
    X, Y, Z = m._grid()
    c = z + 12
    for a in (0, math.pi / 3, -math.pi / 3):
        u = (X - x) * math.cos(a) + (Z - c) * math.sin(a)
        w = -(X - x) * math.sin(a) + (Z - c) * math.cos(a)
        m.fill((np.abs(np.hypot(u / 12.0, w / 4.4) - 1) < 0.17) & (np.abs(Y) < 1.0), "helix_cyan")
        m.dot(x + math.cos(a) * 12, -0.6, c + math.sin(a) * 12, "neon_cyan", 1.6)
    m.ellipsoid((x, -0.5, c), (3.2, 2.6, 3.2), "neon_cyan")


def e_tower(m, x, z):
    m.block(x - 9, -2.5, z, x + 9, 3, z + 16, "atlas_cream", 0.6)             # a keep
    for d in (-9, -3, 3):
        m.box(x + d, -2.5, z + 16, x + d + 6 - 2, 3, z + 20, "atlas_cream")
    m.box(x - 9.6, -3, z + 13, x + 9.6, 3.4, z + 14.6, "atlas_green")
    _poly(m, [(x - 3, z), (x + 3, z), (x + 3, z + 6), (x, z + 9), (x - 3, z + 6)], -3, -2, "bark2")
    for s in (-6, 6):
        m.box(x + s - 0.7, -3, z + 8, x + s + 0.7, -2, z + 11.5, "fire_yellow")
    m.bar((x, 0, z + 16), (x, 0, z + 25), 0.5, "steel2")
    m.box(x, -0.5, z + 21, x + 7, 0.5, z + 25, "atlas_green")


def e_tea(m, x, z):
    X, Y, Z = m._grid()
    m.ellipsoid((x - 1, 0, z + 8.5), (8.5, 4.2, 7.5), "helix_white")
    m.box(x - 5, -2.5, z, x + 3, 2.5, z + 2, "corv_gold")
    m.ellipsoid((x - 1, 0, z + 15.6), (4.2, 2.6, 1.6), "corv_navy")
    m.dot(x - 1, 0, z + 18, "corv_gold", 1.4)
    m.bar((x + 6, 0, z + 7), (x + 12, 0, z + 14.5), 1.7, "helix_white", r2=1.0)
    m.fill((np.abs(np.hypot(X - x + 9, Z - z - 9) - 4) < 1) & (np.abs(Y) < 1) & (X < x - 7), "corv_gold")
    m.fill((np.abs(Z - z - 9) < 1.2) & (m.g == V.M["helix_white"]) & (X < x + 7), "corv_navy")
    for k in range(3):
        m.bar((x + 11 + k * 0.6, 0, z + 17 + k * 2), (x + 11.8 - k * 0.5, 0, z + 19 + k * 2), 0.6, "vapour")


def e_chime(m, x, z):
    m.bar((x - 11, 0, z + 22), (x + 11, 0, z + 22), 1.1, "oru_plum")
    for k, dx in enumerate((-8, -4, 0, 4, 8)):
        n = (11, 15, 18, 15, 11)[k]
        m.bar((x + dx, 0, z + 21), (x + dx, 0, z + 19), 0.3, "oru_pale")
        m.bar((x + dx, 0, z + 19.5), (x + dx, 0, z + 20 - n), 1.4, "oru_glow" if k % 2 == 0 else "oru_lilac")


def e_fork(m, x, z):
    m.bar((x, 0, z + 1), (x, 0, z + 9), 1.4, "oru_lilac")
    for s in (-1, 1):
        m.bar((x, 0, z + 8.5), (x + s * 5, 0, z + 12), 1.3, "oru_lilac")
        m.bar((x + s * 5, 0, z + 12), (x + s * 5, 0, z + 24), 1.4, "oru_lilac")
        for r in (0, 1):
            X, Y, Z = m._grid()
            m.fill((np.abs(np.hypot(X - x - s * 5, Z - z - 20) - 3.4 - r * 2.4) < 0.5) & ((X - x) * s > 6.8) & (np.abs(Y) < 0.6), "oru_glow")


def e_shell(m, x, z):
    X, Y, Z = m._grid()
    a, d = np.arctan2(Z - z - 11, X - x), np.hypot(X - x, Z - z - 11)
    s = (np.log(np.maximum(d, 0.6)) * 2.6 - a) % (2 * math.pi)
    m.fill((d < 11) & (np.abs(Y) < 2.6), "oru_plum2")
    m.fill((d < 11) & (s < 2.9) & (Y > -3.4) & (Y < 0), "oru_glow")


def e_leafdish(m, x, z):
    e_bowl(m, x, z)
    m.g[m.g == V.M["red"]] = V.M["oru_plum"]
    m.g[m.g == V.M["red2"]] = V.M["oru_plum2"]


def e_fish(m, x, z):
    X, Y, Z = m._grid()
    m.fill((((X - x + 1.5) / 9.5) ** 2 + ((Z - z - 12) / 5.6) ** 2 < 1) & (np.abs(Y) < 2.2), "helix_cyan")
    m.fill((((X - x + 1.5) / 9.5) ** 2 + ((Z - z - 10.4) / 4.4) ** 2 < 0.8) & (np.abs(Y) < 2.6) & (Z < z + 11), "helix_white")
    _poly(m, [(x + 6, z + 12), (x + 12.5, z + 18.5), (x + 10.5, z + 12), (x + 12.5, z + 5.5)], -1.6, 1.6, "teal2")
    _poly(m, [(x - 4, z + 17), (x + 3, z + 21), (x + 3.5, z + 16)], -1.2, 1.2, "teal2")
    m.box(x - 5.4, -3, z + 8, x - 4.6, -2, z + 15.5, "teal2", only_solid=False)
    m.dot(x - 7.6, -2.6, z + 13, "fire_white", 1.3)
    m.dot(x - 7.6, -3.4, z + 13, "umbra_black", 0.7)


def e_lantern(m, x, z):
    m.ellipsoid((x, 0, z + 12), (9.5, 4, 8.5), "neon_red2")
    for q in (-6, -2, 2, 6):
        m.box(x + q - 0.3, -4.4, z + 4, x + q + 0.3, 0, z + 20, "neon_amber", only_solid=True)
    m.block(x - 4.5, -2.6, z + 19.5, x + 4.5, 2.6, z + 21.5, "bark2", 0.4)
    m.block(x - 4.5, -2.6, z + 2.6, x + 4.5, 2.6, z + 4.6, "bark2", 0.4)
    m.box(x - 0.6, -0.8, z + 21.5, x + 0.6, 0.8, z + 24, "brass")
    for q in (-2, 0, 2):
        m.box(x + q - 0.4, -1, z - 1, x + q + 0.4, 0, z + 2.6, "fire_yellow")


def e_flake(m, x, z):
    c = z + 12
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        dx, dz = math.cos(a), math.sin(a)
        m.bar((x, 0, c), (x + dx * 11, 0, c + dz * 11), 1.2, "helix_white")
        for s in (-1, 1):
            b = a + s * 0.8
            m.bar((x + dx * 6, 0, c + dz * 6), (x + dx * 6 + math.cos(b) * 4, 0, c + dz * 6 + math.sin(b) * 4), 0.9, "neon_cyan")
    m.dot(x, -1.4, c, "fire_white", 2.2)


def e_loaf(m, x, z):
    X, Y, Z = m._grid()
    m.fill((((X - x) / 11.5) ** 2 + ((Z - z - 5) / 11.0) ** 2 < 1) & (Z > z + 4) & (np.abs(Y) < 3), "ochre2")
    m.fill((((X - x) / 10.5) ** 2 + ((Z - z - 5) / 10.0) ** 2 < 1) & (Z > z + 6) & (Y > -3.6) & (Y < 0), "ochre")
    for q in (-5.5, 0, 5.5):
        m.bar((x + q - 1.5, -3.8, z + 7.5), (x + q + 1.5, -3.8, z + 13), 0.9, "fabric_oat")
    m.box(x - 12, -3.4, z + 2, x + 12, 3, z + 4, "bark2")


def e_bottle(m, x, z):
    for q, r, t, c in ((-5.5, 3.6, 13, "leaf1"), (2.2, 3.2, 16, "war_red2"), (8.6, 2.6, 10.5, "neon_amber")):
        m.cylinder((x + q, 0, z), r, t * 0.68, "z", c)
        m.cylinder((x + q, 0, z + t * 0.68), r * 0.42, t * 0.36, "z", c)
        m.cylinder((x + q, 0, z + t * 1.04), r * 0.55, 1.4, "z", "brass")
        m.box(x + q - r * 0.8, -r - 0.4, z + 2, x + q + r * 0.8, -r + 0.9, z + t * 0.45, "fabric_oat")


def e_bell(m, x, z):
    X, Y, Z = m._grid()
    t = np.clip((Z - z - 5) / 15.0, 0, 1)
    r = 9.6 - 5.4 * t ** 0.6
    m.fill((np.abs(X - x) < r) & (Z > z + 5) & (Z < z + 20) & (np.abs(Y) < 2.8), "brass")
    m.block(x - 11, -3.4, z + 3.6, x + 11, 3.4, z + 6, "gold2", 0.8)
    m.dot(x, -1, z + 2.6, "bare_metal", 2)
    m.box(x - 1.2, -1, z + 20, x + 1.2, 1, z + 23.5, "gold2")


def e_rivet(m, x, z):
    _disc(m, x, z + 12, 11, -1, 2, "war_gun")
    _disc(m, x, z + 12, 7.4, -3, 1, "rusty")
    _disc(m, x, z + 12, 4.4, -4, 1, "copper")
    for k in range(6):
        a = k * math.pi / 3
        m.dot(x + 9.2 * math.cos(a), -1.6, z + 12 + 9.2 * math.sin(a), "bare_metal", 0.9)


# =================================================================== bodies


def _legs(m, w, h, mat="gunmetal2"):
    for s in (-1, 1):
        for q in (0.86, 0.3):
            x = s * w / 2.0 * q
            m.block(x - 1.6, -1, 0, x + 1.6, 3, FOOT + 1, mat, 0.4)
        m.bar((s * w * 0.4, 3.6, 0), (s * w * 0.4, 2.4, h * 0.7), 0.7, mat)


def _face(m, w, h, body, rim, y=-2.0):
    m.block(-w / 2.0, y, FOOT, w / 2.0, 3, h, body, 1.0)
    b = 1.2
    for (x0, z0, x1, z1) in ((-w / 2, FOOT, w / 2, FOOT + b), (-w / 2, h - b, w / 2, h), (-w / 2, FOOT, -w / 2 + b, h), (w / 2 - b, FOOT, w / 2, h)):
        m.box(x0, y - 1, z0, x1, y + 0.5, z1, rim)


def _tube(m, w, h, mat, y, inset=1.4):
    a, b, lo, hi = -w / 2 + inset, w / 2 - inset, FOOT + inset, h - inset
    for p, q in (((a, lo), (b, lo)), ((b, lo), (b, hi)), ((b, hi), (a, hi)), ((a, hi), (a, lo))):
        m.bar((p[0], y, p[1]), (q[0], y, q[1]), 0.55, mat)


def _lamps(m, w, h, glow, n=3):
    for k in range(n):                                                       # lamps on arms, washing down the face
        x = -w / 2 + w * (k + 0.5) / n
        m.bar((x, 1, h - 1), (x, -3.6, h + 1.6), 0.5, "steel2")
        m.block(x - 2.4, -5.5, h + 0.6, x + 2.4, -2.6, h + 2, "gunmetal2", 0.6)
        m.box(x - 1.8, -5.2, h, x + 1.8, -3, h + 0.6, glow)


def body_neon(m, w, h, c):
    _legs(m, w, h)
    _face(m, w, h, "umbra_black", "gunmetal2")
    _tube(m, w, h, c["glow"], -2.8)


def body_wood(m, w, h, c):
    _legs(m, w, h, "bark2")
    rnd = random.Random(int(w * 7 + h))
    z = float(FOOT)
    while z < h - 0.5:                                                       # planks, no two the same length
        n = min(h, z + 4.5)
        a, b = -w / 2 + rnd.choice((0, 0, 0.5, 1)), w / 2 - rnd.choice((0, 0, 0.5, 1))
        m.box(a, -2, z, b, 2, n, rnd.choice((c["body"], c["body"], c.get("body2", "wood_warm2"))))
        m.box(a, -2.1, z, b, -1.4, z + 0.5, "bark2")
        for k in range(5):
            q = rnd.uniform(a + 2, b - 12)
            m.box(q, -2.1, z + 2, q + rnd.uniform(4, 10), -1.6, z + 2.4, "wood_warm2")
        z = n
    for s in (-1, 1):
        x = s * (w / 2 - 3)
        m.box(x - 1, -2.6, FOOT, x + 1, 2.4, h + 0.5, "war_gun")
        for q in np.arange(FOOT + 2, h, 4.5):
            m.dot(x, -2.9, q, "bare_metal", 0.6)
    _lamps(m, w, h, "fire_white")


def body_bulbs(m, w, h, c):
    _legs(m, w, h)
    m.block(-w / 2, -2, FOOT, w / 2, 3, h, c["body"], 1.6)
    m.block(-w / 2 + 3, -1.4, FOOT + 2.6, w / 2 - 3, 0, h - 2.6, c.get("panel", "vapour"), 0.6)
    m.box(-w / 2 + 3, -2.1, FOOT + 2.6, w / 2 - 3, -1.4, h - 2.6, 0)
    k = 0
    for x in np.arange(-w / 2 + 2, w / 2 - 1, 4):
        for z in (FOOT + 1.2, h - 1.2):
            m.dot(x, -2.4, z, "fire_white" if k % 2 == 0 else "window_dim", 0.95)
            k += 1
    for z in np.arange(FOOT + 5, h - 4, 4):
        for x in (-w / 2 + 1.6, w / 2 - 1.6):
            m.dot(x, -2.4, z, "fire_white" if k % 2 == 0 else "window_dim", 0.95)
            k += 1


def body_steel(m, w, h, c):
    _legs(m, w, h)
    _face(m, w, h, c["body"], c["rim"])
    for x in np.arange(-w / 2 + 3, w / 2 - 1, 6):
        for z in (FOOT + 0.6, h - 0.6):
            m.dot(x, -3.1, z, "bare_metal", 0.55)
    X, Y, Z = m._grid()
    if c.get("hazard"):
        for s in (-1, 1):
            on = (np.abs(X - s * (w / 2 - 0.0)) < 3.4) & (Y < -1.5) & (Z > FOOT) & (Z < h) & (m.g > 0)
            m.fill(on, "hazard")
            m.fill(on & (np.floor((X + Z) / 2.6) % 2 == 0), "hazard_k")
    rnd = random.Random(int(w))
    for _ in range(9):                                                       # rain and rust off the rivets
        x, n = rnd.uniform(-w / 2 + 4, w / 2 - 4), rnd.uniform(2, 6)
        m.box(x, -2.1, h - 1.5 - n, x + 0.5, -1.6, h - 1.5, "rust_streak", only_solid=True)
    _lamps(m, w, h, c["glow"], 2)


def body_clean(m, w, h, c):
    _legs(m, w, h, "steel2")
    m.block(-w / 2, -2, FOOT, w / 2, 3, h, c["body"], 2.0)
    m.box(-w / 2 + 2, -2.6, h - 1.6, w / 2 - 2, -1.6, h - 0.8, c["glow"])
    m.box(-w / 2 + 2, -2.6, FOOT + 0.8, w / 2 - 2, -1.6, FOOT + 1.6, c["glow"])


def body_deco(m, w, h, c):
    _legs(m, w, h, c["rim"])
    m.block(-w / 2, -2, FOOT, w / 2, 3, h - 3, c["body"], 0.8)
    m.block(-w / 2 + 6, -2, h - 4, w / 2 - 6, 3, h - 1.5, c["body"], 0.8)    # stepped top
    m.block(-w / 2 + 14, -2, h - 2, w / 2 - 14, 3, h, c["body"], 0.8)
    for (q, z) in ((0, h - 3), (6, h - 1.5), (14, h)):
        m.box(-w / 2 + q, -2.6, z - 0.8, w / 2 - q, -1.8, z, c["rim"])
    for z in (FOOT, FOOT + 1.4):
        m.box(-w / 2, -2.6, z, w / 2, -1.8, z + 0.7, c["rim"])
    for s in (-1, 1):
        for k in range(3):
            x = s * (w / 2 - 0.6 - k * 1.4)
            m.box(x - 0.35, -2.6, FOOT, x + 0.35, -1.8, h - 3 - k * 2, c["rim"])
    _lamps(m, w - 28, h, "fire_white", 2)


def body_scrap(m, w, h, c):
    _legs(m, w, h, "rusty")
    rnd = random.Random(int(w * 3 + h))
    x = -w / 2.0
    while x < w / 2 - 1:                                                     # hull plates off other ships, welded
        n = min(w / 2, x + rnd.uniform(13, 24))
        if w / 2 - n < 7:
            n = w / 2
        lo, hi = FOOT + rnd.choice((0, 0.5, 1.5)), h - rnd.choice((0, 1, 2))
        y = -2 + rnd.choice((0, 0, 0.5))
        mat = rnd.choice(("rusty", "ochre2", "olive2", "war_gun", "rust2", "gunmetal2"))
        m.box(x, y, lo, n, 2.5, hi, mat)
        for q in (x + 1, n - 1.5):
            for z in (lo + 1, hi - 1.5):
                m.dot(q, y - 0.3, z, "bare_metal", 0.55)
        m.box(n - 0.4, -2.6, lo, n + 0.4, 0, hi, "copper")
        for _ in range(3):
            q = rnd.uniform(x + 1, n - 2)
            m.box(q, y - 0.1, hi - rnd.uniform(3, 8), q + 0.5, y + 0.5, hi, "rust_streak", only_solid=True)
        x = n
    m.sag((-w / 2 + 2, -2.6, h - 1), (w / 2 - 2, -2.6, h - 1), 2.5, 0.35, "soot")
    for k, x in enumerate(np.arange(-w / 2 + 6, w / 2 - 4, 9)):
        t = (x + w / 2 - 2) / (w - 4)
        m.dot(x, -3, h - 1.8 - 4 * 2.5 * t * (1 - t), ("fire_yellow", "fire_orange")[k % 2], 0.95)


def body_brood(m, w, h, c):
    rnd = random.Random(int(w))
    X, Y, Z = m._grid()
    for s in (-0.85, -0.3, 0.3, 0.85):
        m.bar((s * w / 2, 1, 0), (s * w / 2 * 0.92, 0, h * 0.5), 2.0, "gb_gum", r2=1.2)
    edge = 1.4 * np.sin(X * 0.33) + 0.9 * np.sin(X * 0.81 + 1)
    on = (np.abs(X) < w / 2 - np.abs(Z - (h + FOOT) / 2) * 0.12) & (Z > FOOT + 0.8 + edge * 0.4) & (Z < h - 2 + edge) & (Y > -2) & (Y < 2.6)
    m.fill(on, "red_dark")
    m.fill(on & (np.sin(X * 0.5 + Z * 0.7) * np.sin(Z * 0.9 - X * 0.2) > 0.72) & (Y < -1.4), "red2")
    for x in np.arange(-w / 2 + 3, w / 2 - 2, 6.5):                          # spines along the top
        m.bar((x, 0, h - 4), (x + rnd.uniform(-1.5, 1.5), -1, h + rnd.uniform(0, 1.5)), 1.3, "st_tooth", r2=0.4)
    m.box(-w / 2 + 3, -2.6, FOOT + 1.6, w / 2 - 3, -1.8, FOOT + 2.4, "neon_red2", only_solid=True)


def body_oruun(m, w, h, c):
    X, Y, Z = m._grid()
    _legs(m, w, h, "oru_stone2")
    top = h - 5 * (np.abs(X) / (w / 2.0)) ** 2.4
    on = (np.abs(X) < w / 2) & (Z > FOOT) & (Z < top) & (Y > -2) & (Y < 3)
    m.fill(on, "oru_plum2")
    m.fill(on & ((Z > top - 1.3) | (np.abs(X) > w / 2 - 1.3) | (Z < FOOT + 1.2)) & (Y < -1), "oru_glow2")
    for s in (-1, 1):
        for k in range(3):
            m.dot(s * (w / 2 - 3.5), -2.2, FOOT + 5 + k * 5, "oru_glow", 0.9)


def body_slate(m, w, h, c):
    """A slate in a timber frame, its corners rubbed, chalk on a ledge."""
    _legs(m, w, h, "bark2")
    m.block(-w / 2, -1.6, FOOT, w / 2, 2.4, h, c["body"], 0.8)
    m.box(-w / 2 + 2.2, -2, FOOT + 1.6, w / 2 - 2.2, -1.2, h - 1.8, "opt_iron2")
    rnd = random.Random(int(w * 5))
    for _ in range(8):                                                       # where it was wiped
        x, z = rnd.uniform(-w / 2 + 4, w / 2 - 14), rnd.uniform(FOOT + 3, h - 4)
        m.box(x, -2.1, z, x + rnd.uniform(5, 11), -1.6, z + 0.5, "opt_iron", only_solid=True)
    m.block(-w / 2 + 1, -4, FOOT, w / 2 - 1, -1.6, FOOT + 1, c["body"], 0.3)
    for k, t in enumerate(("fire_white", "fire_yellow", "neon_pink")):
        m.box(w / 2 - 14 + k * 3.5, -3.4, FOOT + 1, w / 2 - 12 + k * 3.5, -2.6, FOOT + 1.6, t)
    _lamps(m, w, h, "fire_white", 2)


def body_tin(m, w, h, c):
    """Corrugated sheet, painted by hand and flaking at the edges."""
    _legs(m, w, h)
    X, Y, Z = m._grid()
    ends = 0.8 * np.sin(X * 0.7) + 0.6 * np.sin(X * 0.23 + 2)
    on = (np.abs(X) < w / 2) & (Z > FOOT) & (Z < h - 0.6 + ends * 0.5)
    m.fill(on & (Y > -1.5 - 0.5 * (np.floor(X) % 3 == 0)) & (Y < 1.2), c["body"])
    m.fill(on & (np.floor(X) % 3 == 0) & (Y > -2) & (Y < 0), c.get("body2", c["body"]))
    flake = np.sin(X * 0.9 + Z * 1.3) * np.sin(Z * 0.8 - X * 0.31) > 0.5
    m.fill(on & flake & ((np.abs(X) > w / 2 - 5) | (Z > h - 4)) & (Y > -2) & (Y < 1.2), "rusty")
    m.box(-w / 2 + 3.5, -2, FOOT + 1.4, w / 2 - 3.5, -1, h - 2.4, c["body"])    # beaten flat where the letters go
    for s in (-1, 1):
        for z in (FOOT + 3, h - 4):
            m.dot(s * (w / 2 - 2), -2.4, z, "bare_metal", 0.8)
    _lamps(m, w, h, c["glow"], 2)


def body_paper(m, w, h, c):
    """A long paper lantern in a dark frame, lit from inside."""
    _legs(m, w, h, "bark2")
    m.block(-w / 2, -1.4, FOOT, w / 2, 3, h, c["body"], 1.0)
    m.box(-w / 2 + 1.5, -1.9, FOOT + 1.4, w / 2 - 1.5, -1, h - 1.4, "window_dim")
    for x in np.arange(-w / 2 + 1.5, w / 2, (w - 3) / 9.0):                  # its ribs
        m.box(x - 0.25, -2.1, FOOT + 1.4, x + 0.25, -1.6, h - 1.4, "ochre2")
    for z in (FOOT + 0.2, h - 1.4):
        m.box(-w / 2 - 1, -2.8, z, w / 2 + 1, 3, z + 1.3, c["body"])
    for s in (-1, 1):                                                        # tassels
        x = s * (w / 2 - 1)
        m.dot(x, -3, FOOT + 1, "fire_yellow", 0.9)
        m.box(x - 0.5, -3.3, 0.4, x + 0.5, -2.6, FOOT + 1, "red")


BODY = {"slate": body_slate, "tin": body_tin, "paper": body_paper,
        "neon": body_neon, "wood": body_wood, "bulbs": body_bulbs, "steel": body_steel, "clean": body_clean, "deco": body_deco,
        "scrap": body_scrap, "brood": body_brood, "oruun": body_oruun}

# what a style's letters, trade strip and floor plate are made of, unless its row says so
LOOK = {
    "neon": {"glow": "neon_pink", "side": "umbra_black2", "strip": "umbra_black2", "trade": "fire_white", "slab": "umbra_black", "edge": "gunmetal2"},
    "wood": {"body": "wood_warm", "ink": "fire_white", "side": "bark2", "glow": "fire_yellow", "strip": "bark2", "trade": "fire_yellow", "slab": "bark2", "edge": "wood_warm"},
    "bulbs": {"body": "red", "ink": "red2", "side": "red_dark", "glow": "fire_yellow", "strip": "red2", "trade": "fire_white", "slab": "red2", "edge": "ivory2"},
    "steel": {"body": "war_gun", "rim": "war_gun2", "ink": "fire_white", "side": "war_gun2", "glow": "fire_white", "strip": "war_gun2", "trade": "fire_yellow", "slab": "war_gun2", "edge": "bare_metal"},
    "clean": {"body": "vapour", "ink": "corv_navy", "side": "steel2", "glow": "neon_cyan", "strip": "corv_navy", "trade": "neon_cyan", "slab": "corv_navy2", "edge": "helix_white2"},
    "deco": {"body": "corv_navy2", "rim": "corv_gold", "ink": "fire_yellow", "side": "corv_gold2", "glow": "fire_yellow", "strip": "corv_navy", "trade": "fire_white", "slab": "corv_navy2", "edge": "corv_gold"},
    "scrap": {"ink": "fire_white", "side": "soot", "glow": "fire_yellow", "strip": "soot", "trade": "fire_yellow", "slab": "gunmetal2", "edge": "rusty"},
    "brood": {"ink": "neon_red", "side": "red_dark", "glow": "neon_red", "strip": "red_dark", "trade": "fire_white", "slab": "red_dark", "edge": "st_tooth"},
    "oruun": {"ink": "oru_glow", "side": "oru_plum3", "glow": "oru_glow", "strip": "oru_plum3", "trade": "fire_white", "slab": "oru_plum3", "edge": "oru_glow2"},
}
LOOK.update({
    "slate": {"body": "bark", "ink": "fire_white", "side": "opt_iron", "glow": "fire_yellow", "strip": "opt_iron2", "trade": "fire_yellow", "slab": "opt_iron2", "edge": "bark"},
    "tin": {"body": "teal2", "ink": "fire_white", "side": "soot", "glow": "fire_yellow", "strip": "soot", "trade": "fire_yellow", "slab": "gunmetal2", "edge": "steel2"},
    "paper": {"body": "bark2", "ink": "red_dark", "side": "bark2", "glow": "fire_yellow", "strip": "bark2", "trade": "fire_yellow", "slab": "bark2", "edge": "red_dark", "plain": True, "mat": "fire_yellow"},
})
UNLIT = {"neon_pink": "neon_pink2", "neon_cyan": "neon_cyan2", "neon_red": "neon_red2", "neon_amber": "neon_amber2", "neon_violet": "umbra_violet"}

# name (a "|" breaks the line), what it sells, style, emblem, changes to LOOK
SIGNS = [
    # --- the stations' and cities' own shops (shop_items.gd ZONES)
    ("CONTRACT|HUB", "JOBS AND BOUNTIES", "steel", e_target, {"hazard": True, "ink": "fire_yellow"}),
    ("BACK|ROOM", "NO QUESTIONS", "neon", e_eye, {"glow": "neon_violet"}),
    ("CONCORD|YARDS", "SMALL SHIPS", "clean", e_ship, {"glow": "neon_cyan"}),
    ("SECURITY|OFFICE", "FINES AND WARRANTS", "deco", e_badge, {}),
    ("LONG HAUL|ROASTERS", "COFFEE", "wood", e_cup, {}),
    ("BELT|NOODLES", "NOODLES", "bulbs", e_bowl, {}),
    ("GRAV|GRILL", "GRILL", "neon", e_grill, {"glow": "neon_red", "ink": "neon_amber"}),
    ("THE|SLAG PIT", "BAR", "neon", e_mug, {"glow": "neon_amber"}),
    ("KICKSTART", "COMBAT STIMS", "neon", e_stim, {"glow": "neon_amber", "ink": "neon_red", "face": "fast"}),
    ("LAST|RESORT", "GRENADES AND SHIELD CELLS", "steel", e_grenade, {"body": "olive", "rim": "olive2", "side": "olive2", "strip": "olive2", "slab": "olive2", "edge": "olive", "cut": True}),
    ("FADE|& FLUX", "BARBER", "neon", e_shears, {"glow": "neon_cyan", "ink": "neon_pink"}),
    ("NEBULA|THREADS", "CLOTHES", "neon", e_spool, {"glow": "neon_violet", "ink": "neon_pink", "face": "fast"}),
    ("HALO|HELMS", "HELMETS", "deco", e_helm, {}),
    ("IRONHIDE", "ARMOUR", "steel", e_plate, {"ink": "neon_red", "body": "vapour2", "rim": "war_gun", "side": "red_dark", "mat": "fire_white"}),
    ("MEDI|SPARK", "MEDPENS", "clean", e_med, {"glow": "neon_red", "ink": "neon_red", "strip": "war_red2", "trade": "fire_white", "slab": "war_red2"}),
    ("OUTFITTER", "FLIGHT UPGRADES", "clean", e_wrench, {"body": "corv_navy", "ink": "fire_white", "side": "corv_navy2", "strip": "corv_navy2"}),
    ("OUTFITTER|MINING", "MINING UPGRADES", "steel", e_drill, {"hazard": True, "body": "opt_iron", "rim": "opt_iron2", "ink": "fire_yellow", "side": "opt_iron2"}),
    ("RUSTBANNER|WORKS", "DRILLS AND SCANNERS", "scrap", e_drill, {}),
    ("RUSTBANNER|SYSTEMS", "ENGINES AND REACTORS", "scrap", e_gear, {"ink": "fire_yellow"}),
    ("ORDNANCE|DEPOT", "SHIP GUNS", "steel", e_missile, {"hazard": True, "cut": True}),
    ("DRONE|FLEETS", "DRONES", "neon", e_drone, {"glow": "neon_cyan"}),
    ("HABITAT|WORKS", "BASE KITS", "clean", e_dome, {"body": "vapour", "ink": "teal2", "glow": "neon_amber", "strip": "teal2", "trade": "fire_white", "slab": "teal2", "edge": "ivory2"}),
    ("HAULAGE|OFFICE", "HAULERS AND CREWS", "steel", e_crates, {"body": "blue2", "rim": "corv_navy2", "side": "corv_navy2", "strip": "corv_navy2", "slab": "corv_navy2", "cut": True}),
    ("BOLT|& BEEP", "COMPANION BOTS", "bulbs", e_bot, {"body": "teal2", "ink": "teal2", "side": "gunmetal2", "strip": "corv_navy2", "slab": "corv_navy2"}),
    ("GREEN|THUMB", "PLANTS AND FURNITURE", "wood", e_plant, {"body": "atlas_green", "body2": "atlas_green2", "strip": "bark2"}),
    ("CHROMA|WORKS", "SHIP PAINT", "neon", e_paint, {"glow": "neon_cyan", "ink": "neon_pink", "many": ["neon_pink", "neon_amber", "neon_cyan", "neon_violet"], "face": "fast"}),
    ("SHIP SALES|HALL", "EVERY HULL", "deco", e_ship, {"body": "teal2", "strip": "gunmetal2", "slab": "gunmetal2"}),
    # --- the auction houses (stations/auction_house.gd)
    ("THE|ROUND", "SHIP AUCTIONS", "deco", e_gavel, {}),
    ("THE|DROP", "SHIP AUCTIONS", "steel", e_gavel, {"hazard": True, "body": "opt_iron", "rim": "opt_iron2", "ink": "neon_red", "side": "opt_iron2", "mat": "fire_yellow"}),
    # --- the areas of a grand ship hall (stations/ship_hall.gd AREAS)
    ("MINING|SHIPS", "DIG AND SCOOP", "steel", e_drill, {"hazard": True, "body": "opt_iron", "rim": "opt_iron2", "ink": "fire_yellow", "side": "opt_iron2"}),
    ("WAR|SHIPS", "GUNS FIRST", "steel", e_missile, {"ink": "neon_red", "body": "vapour2", "rim": "war_gun", "side": "red_dark", "mat": "fire_white"}),
    ("CARGO|SHIPS", "BIG HOLDS", "clean", e_crates, {"body": "atlas_cream", "ink": "atlas_green2", "strip": "atlas_green2", "trade": "fire_white", "slab": "atlas_green2"}),
    ("EXPLORER|SHIPS", "LONG RANGE", "clean", e_atom, {"ink": "blue2"}),
    ("SPECIALIST|SHIPS", "SALVAGE AND RESCUE", "clean", e_wrench, {"body": "teal2", "ink": "fire_white", "side": "corv_navy2", "strip": "corv_navy2", "slab": "corv_navy2"}),
    ("FIGHTERS", "SMALL AND FAST", "neon", e_sight, {"glow": "neon_violet", "ink": "neon_cyan", "face": "fast"}),
    ("CAPITAL|SHIPS", "BOARD FROM THE GATES", "deco", e_ship, {"body": "corv_navy", "strip": "corv_navy2", "slab": "corv_navy2"}),
    ("LOCAL|WORKSHOP", "GUNS MADE HERE", "wood", e_anvil, {}),
    # --- gun houses (gun_data.gd HOUSES)
    ("KESSLER|ARMS", "GUNS", "wood", e_gun, {"body": "red2", "body2": "st_wine", "ink": "fire_white"}),
    ("ATLAS|ARMOURY", "GUNS", "deco", e_tower, {"body": "atlas_green2", "rim": "atlas_cream2", "ink": "fire_white", "side": "bark2", "strip": "bark2", "slab": "atlas_green2", "edge": "atlas_cream2"}),
    ("RUSTBANNER|SCRAPWORKS", "GUNS", "scrap", lambda m, x, z: e_gun(m, x, z, "rusty", "copper"), {"ink": "fire_orange"}),
    ("THE|BROOD PIT", "LIVING GUNS", "brood", e_pod, {}),
    ("THE GILDED|BARREL", "GUNS", "bulbs", e_dice, {"body": "gold2", "panel": "red2", "ink": "fire_yellow", "plain": False, "side": "red_dark"}),
    ("UMBRA", "QUIET GUNS", "neon", e_mask, {"glow": "neon_violet"}),
    ("WARTECH|ARSENAL", "GUNS", "steel", lambda m, x, z: e_gun(m, x, z, "war_red2", "bare_metal", "neon_red"), {"ink": "neon_red", "hazard": True, "glow": "neon_red"}),
    ("OPTIMUS|INDUSTRIAL", "GUNS", "steel", lambda m, x, z: e_gear(m, x, z, "opt_iron", "opt_yellow"), {"body": "neon_amber", "rim": "opt_iron2", "ink": "opt_iron2", "side": "opt_iron2", "strip": "opt_iron2", "plain": True}),
    ("HELIX|LABS", "ENERGY GUNS", "clean", e_atom, {"ink": "blue2"}),
    ("CORVANE", "PRECISION GUNS", "deco", e_sight, {}),
    # --- aboard the criminal bases (lair_deck.gd SIGNS)
    ("THE|SCALES", "NO QUESTIONS", "scrap", e_eye, {"ink": "neon_red", "glow": "neon_red"}),
    ("FILED|OFF", "NO NUMBERS", "scrap", lambda m, x, z: e_gun(m, x, z, "soot", "rusty"), {}),
    ("THE|DREGS", "BAR", "scrap", e_mug, {"ink": "fire_yellow"}),
    ("STAFF|MEALS", "WHAT THE COOKS EAT", "scrap", e_bowl, {}),
    ("SLAKE'S|OWN", "COMBAT STIMS", "scrap", e_stim, {"ink": "st_acid", "glow": "st_acid", "trade": "st_acid"}),
    ("BREAKAGES", "GRENADES AND SHIELD CELLS", "scrap", e_grenade, {}),
    ("THE|SAWBONES", "MEDPENS", "scrap", e_med, {"ink": "neon_red", "glow": "neon_red"}),
    ("LOST|PROPERTY", "NO QUESTIONS", "scrap", e_eye, {"ink": "neon_red", "glow": "neon_red"}),
    ("PULLED|THIS MORNING", "ENGINES AND REACTORS", "scrap", e_gear, {}),
    ("LAST|OWNER", "SHIP GUNS", "scrap", e_missile, {"ink": "neon_red", "glow": "neon_red"}),
    ("THE|OFFCUT", "BAR", "scrap", e_mug, {"ink": "fire_yellow"}),
    ("THE|BONE PILE", "DRILLS AND SCANNERS", "scrap", e_drill, {}),
    ("NEW|SKIN", "PAINT", "scrap", e_paint, {}),
    ("SHORT|FUSE", "GRENADES AND SHIELD CELLS", "scrap", e_grenade, {}),
    ("STRAYS", "DRONES", "scrap", e_drone, {}),
    ("STITCH", "MEDPENS", "scrap", e_med, {"ink": "neon_red", "glow": "neon_red"}),
    ("WIPED|CLEAN", "BOTS", "scrap", e_bot, {}),
    ("LAST|ORDERS", "BAR", "bulbs", e_mug, {"body": "red_dark"}),
    ("THE|CLOAKROOM", "NO TICKETS", "deco", e_eye, {"body": "red_dark", "slab": "red_dark", "strip": "umbra_black", "ink": "neon_red", "glow": "neon_red"}),
    ("EVENING|WEAR", "ARMOUR", "deco", e_mask, {"body": "umbra_black", "slab": "umbra_black", "strip": "umbra_black"}),
    ("THE QUIET|ROOM", "GUNS", "deco", e_sight, {"body": "umbra_black", "slab": "umbra_black", "strip": "umbra_black", "ink": "neon_red", "glow": "neon_red"}),
    ("LEFT|BEHIND", "THINGS FOR YOUR BASE", "wood", e_chime, {"body": "bark2"}),
    ("PARTY|FAVOURS", "GRENADES AND SHIELD CELLS", "bulbs", e_grenade, {"body": "umbra_black", "panel": "umbra_black2", "ink": "neon_amber"}),
    ("SHIP'S|DOCTOR", "MEDPENS", "deco", e_med, {"body": "corv_navy2", "ink": "fire_white"}),
    # --- aboard the motherships and war bases (mother_deck.gd SIGNS)
    ("FLEET|ARMOURY", "GUNS", "clean", e_gun, {}),
    ("THE QUARTER|MASTER", "ARMOUR", "clean", e_plate, {}),
    ("OFFICERS'|TEA ROOM", "TEA AND BUNS", "deco", e_tea, {}),
    ("SICK|BAY", "MEDPENS", "clean", e_med, {"glow": "neon_red", "ink": "neon_red"}),
    ("FLEET|YARD", "SMALL SHIPS", "clean", e_ship, {}),
    ("BATTLE|STORES", "GRENADES", "clean", e_grenade, {}),
    ("SUPPLY|OFFICE", "HAULERS AND CREWS", "clean", e_crates, {}),
    ("THE FANG|RACK", "GUNS", "brood", e_fang, {}),
    ("FEEDING|POOL", "FOOD", "brood", e_pod, {"ink": "neon_amber"}),
    ("SPITTER|GLANDS", "SHIP GUNS", "brood", e_missile, {}),
    ("SHED|SKINS", "ARMOUR", "brood", e_plate, {}),
    ("SALVE|SACS", "MEDPENS", "brood", e_med, {"ink": "neon_amber"}),
    ("DRONE|CRADLE", "DRONES", "brood", e_drone, {}),
    # --- the Swarm's stations (hive_look.gd SIGNS)
    ("THE|ASKING", "JOBS FOR OUTSIDERS", "brood", e_target, {"ink": "neon_amber"}),
    ("THE SOFT|WALL", "NO QUESTIONS", "brood", e_eye, {}),
    ("SHELL|YARD", "SMALL SHIPS", "brood", e_ship, {"ink": "neon_amber"}),
    ("THE|TOLL", "FINES AND WARRANTS", "brood", e_badge, {}),
    ("TENDRIL|BOWLS", "JELLY AND SOUP", "brood", e_bowl, {"ink": "neon_amber"}),
    ("CHAR|PIT", "CARAPACE AND GRUBS", "brood", e_grill, {}),
    ("THE SAP|HOUSE", "GLOW SAP", "brood", e_mug, {"ink": "neon_amber"}),
    ("QUICKENING", "COMBAT STIMS", "brood", e_stim, {}),
    ("SPIT AND|SHELL", "GRENADES AND SHIELD CELLS", "brood", e_grenade, {"ink": "neon_amber"}),
    ("SHED|BROWS", "HELMETS", "brood", e_helm, {}),
    ("THE|GROWERS", "FLIGHT UPGRADES", "brood", e_wrench, {"ink": "neon_amber"}),
    ("STRIP|GROWERS", "MINING UPGRADES", "brood", e_drill, {"ink": "neon_amber"}),
    ("THE|BORERS", "DRILLS AND SCANNERS", "brood", e_drill, {}),
    ("ORGAN|HALL", "ENGINES AND REACTORS", "brood", e_gear, {}),
    ("BURROW|KITS", "BASE KITS", "brood", e_dome, {"ink": "neon_amber"}),
    ("THE|CARRIERS", "HAULERS AND CREWS", "brood", e_crates, {}),
    ("SMALL|KIN", "COMPANION BOTS", "brood", e_bot, {"ink": "neon_amber"}),
    ("BANG|& SONS", "GUNS", "scrap", lambda m, x, z: e_gun(m, x, z, "rusty", "copper"), {}),
    ("THE|BILGE", "BAR", "scrap", e_mug, {"ink": "fire_yellow"}),
    ("PLATES|FROM PLATES", "ARMOUR", "scrap", e_plate, {}),
    ("BOILER|NOODLES", "NOODLES", "scrap", e_bowl, {"ink": "fire_yellow"}),
    ("SPARE|HANDS", "COMPANION BOTS", "scrap", e_bot, {}),
    ("CLAN|SLIPWAY", "SMALL SHIPS", "scrap", e_ship, {}),
    ("TOW|& HAUL", "HAULERS AND CREWS", "scrap", e_crates, {}),
    # --- the Oruun quarter (oruun_quarter.gd PLACES)
    ("THE LOW|KITCHEN", "ORUUN FOOD", "oruun", e_leafdish, {}),
    ("RESONANCE|WORKSHOP", "INSTRUMENTS", "oruun", e_fork, {}),
    ("ENVOY'S|HOUSE", "CONTRACTS", "oruun", e_shell, {}),
    ("LISTENING|ROOM", "STORIES", "oruun", e_shell, {}),
    ("THE GREAT|CHIME", "THE COURT", "oruun", e_chime, {}),
    # --- aboard the Fermata (home_garden.gd)
    ("LAMPKEEPER'S|STAIR", "THE LAMP", "oruun", e_shell, {}),
    ("THE SEED|ROOM", "CUTTINGS", "oruun", e_leafdish, {}),
    ("CHOIR|LOFT", "PRACTICE AT SIX", "oruun", e_chime, {}),
    ("THE SHARED|TABLE", "ORUUN AND THESSIL FOOD", "oruun", e_leafdish, {}),
    ("THE|NURSERY", "SEEDLINGS", "oruun", e_leafdish, {}),
    ("THE|LAMP", "HER HEART", "oruun", e_shell, {}),
]


# --- the great stations' own shops (stations/local_shops.gd): two or three a
# station, kept by people who live there. The last entry is the floor plate.
LOCAL = [
    # the Concord
    ("FIRST|SHIFT", "COFFEE", "slate", e_cup, {}, "COFFEE, TEA AND BUNS"),
    ("THE OLD|DOCK", "BAR", "wood", e_bottle, {"body": "blue2", "body2": "corv_navy2", "ink": "fire_white"}, "STOUT, FIZZ AND SOURS"),
    ("DOCK|DOCTOR", "MEDPENS", "tin", e_med, {"body": "helix_white2", "body2": "vapour", "ink": "red2", "plain": True, "mat": "neon_red"}, "MEDPENS"),
    ("OVER|THE CUT", "GRILL", "tin", e_flame, {"body": "red_dark", "body2": "red2", "ink": "fire_yellow"}, "SKEWERS OFF THE COALS"),
    ("THE WARM|SEAM", "BAR", "wood", e_mug, {"ink": "fire_orange"}, "STOUT, FIZZ AND SOURS"),
    ("MINERS'|STORES", "FIELD SUPPLIES", "steel", e_crates, {"body": "ochre2", "rim": "bark2", "side": "bark2", "strip": "bark2", "slab": "bark2"}, "GRENADES, SHIELD CELLS"),
    ("THE|THAW", "COFFEE", "clean", e_flake, {"ink": "blue2"}, "HOT DRINKS AND CAKE"),
    ("SHELF|SOUP", "NOODLES", "tin", e_bowl, {"body": "blue2", "body2": "corv_navy2"}, "NOODLES IN DEEP BOWLS"),
    ("WOOL &|WADDING", "CLOTHES", "wood", e_spool, {"body": "fabric_oat2", "body2": "fabric_oat", "ink": "red2", "plain": True}, "COATS, HATS, BOOTS"),
    ("LIGHTFALL|TEA ROOMS", "TEA AND COFFEE", "deco", e_tea, {"body": "teal2", "slab": "teal2", "strip": "corv_navy2"}, "TEA, COFFEE AND CAKE"),
    ("THE LONG|DUSK", "BAR", "neon", e_bottle, {"glow": "neon_violet", "ink": "neon_amber"}, "COCKTAILS AND STOUT"),
    ("SILK &|SLIPPERS", "CLOTHES", "deco", e_spool, {"body": "umbra_violet", "slab": "umbra_violet"}, "ROBES AND EVENING WEAR"),
    ("SPIRES|TEA HOUSE", "TEA AND COFFEE", "clean", e_tea, {"body": "ivory2", "ink": "corv_navy", "glow": "fire_yellow", "strip": "corv_navy"}, "ORBIT TEA AND CAKE"),
    ("THE SENATE|GRILL", "GRILL", "deco", e_fish, {}, "FISH, CUTLETS, SKEWERS"),
    ("SEVEN|STARS", "BAR", "wood", e_bell, {"body": "corv_navy", "body2": "corv_navy2", "ink": "fire_yellow"}, "STOUT AND SPRITZ"),
    ("THE COUNTING|HOUSE", "COFFEE", "deco", e_cup, {"body": "atlas_green2", "slab": "atlas_green2", "strip": "bark2"}, "COFFEE AND STAR CAKE"),
    ("THE GOLD|RESERVE", "BAR", "bulbs", e_bottle, {"body": "gold2", "panel": "umbra_black", "ink": "fire_yellow", "plain": False, "side": "bark2"}, "VERMOUTH AND STOUT"),
    ("CLOSE|MARGINS", "BARBER", "clean", e_shears, {"ink": "corv_navy"}, "CUTS, SHAVES, COLOUR"),
    # the Free Port and Crossroads
    ("BROKERS'|BOWLS", "NOODLES", "paper", e_bowl, {}, "NOODLES AND DUMPLINGS"),
    ("LUCKY|BROKER", "BAR", "bulbs", e_dice, {"body": "gold2", "panel": "umbra_black", "ink": "fire_yellow", "plain": False, "side": "red_dark"}, "STOUT, FIZZ AND RUM"),
    ("THE SILK|EXCHANGE", "CLOTHES", "paper", e_spool, {"body": "red_dark"}, "COATS, SILKS, HATS"),
    ("FOUR LANES|NOODLES", "NOODLES", "neon", e_bowl, {"glow": "neon_cyan", "ink": "neon_amber"}, "BOWLS AND DUMPLINGS"),
    ("THE|HALFWAY", "BAR", "slate", e_mug, {"ink": "fire_yellow"}, "STOUT, FIZZ AND RUM"),
    ("LAYOVER|COFFEE", "COFFEE", "tin", e_cup, {"body": "atlas_green2", "body2": "atlas_green"}, "COFFEE TO TAKE ABOARD"),
    # the Rustbanner Clans
    ("THE WAR|CUP", "BAR", "wood", e_mug, {"body": "red2", "body2": "red_dark", "ink": "fire_yellow"}, "STOUT, ALE AND SHOTS"),
    ("BANNER|ROAST", "GRILL", "tin", e_grill, {"body": "olive2", "body2": "olive", "ink": "fire_yellow"}, "WHOLE ROASTS, SKEWERS"),
    ("BRAIDS &|BLADES", "BARBER", "scrap", e_shears, {}, "BRAIDS, BEARDS, SHAVES"),
    ("SMELTERS'|CANTEEN", "NOODLES", "slate", e_bowl, {"ink": "fire_yellow"}, "STEW, NOODLES, SECONDS"),
    ("THE|QUENCH", "BAR", "steel", e_anvil, {"ink": "neon_cyan", "glow": "neon_cyan"}, "STOUT, ALE AND SHOTS"),
    ("BURNS &|BREAKS", "MEDPENS", "scrap", e_med, {}, "MEDPENS"),
    ("FIELD|KITCHEN", "GRILL", "scrap", e_flame, {"ink": "fire_yellow"}, "SAUSAGE AND SKEWERS"),
    ("THE FIRE|DEVIL", "BAR", "neon", e_flame, {"glow": "neon_red", "ink": "neon_amber"}, "STOUT AND BANNER ALE"),
    ("THE ASH|LOCKER", "FIELD SUPPLIES", "steel", e_grenade, {"body": "opt_iron2", "rim": "rusty", "side": "soot", "strip": "soot", "slab": "soot"}, "GRENADES, SHIELD CELLS"),
    ("THE|GRINDSTONE", "BAR", "scrap", e_gear, {"ink": "fire_yellow"}, "STOUT AND BANNER ALE"),
    ("LOOSE|PLATES", "COFFEE", "scrap", e_loaf, {}, "COFFEE AND SLAB BREAD"),
    ("KNOCKS|& SCRAPES", "MEDPENS", "tin", e_med, {"body": "olive2", "body2": "olive"}, "MEDPENS"),
    ("WELDERS'|REST", "COFFEE", "steel", e_cup, {"body": "rusty", "rim": "war_gun2", "side": "soot"}, "BOILER TEA AND COFFEE"),
    ("HULL|AND SPIT", "GRILL", "tin", e_grill, {"body": "gunmetal", "body2": "war_gun2", "ink": "fire_orange"}, "SAUSAGE AND SKEWERS"),
    ("THE SPARE|RIVET", "BAR", "scrap", e_rivet, {"ink": "fire_yellow"}, "STOUT AND SHOTS"),
    # the open lanes, and nobody's space
    ("THE|PITHEAD", "COFFEE", "wood", e_loaf, {}, "COFFEE AND FRESH BREAD"),
    ("BOTH|ENDS", "GRILL", "slate", e_grill, {"ink": "fire_orange"}, "SKEWERS, BURGERS, RIBS"),
    ("THE DEEP|END", "BAR", "tin", e_lantern, {"body": "bark2", "body2": "bark", "ink": "fire_yellow"}, "STOUT, FIZZ AND SOURS"),
    ("SMALL|CHANGE", "COFFEE", "tin", e_loaf, {"body": "ochre2", "body2": "ochre", "ink": "fire_white"}, "COFFEE, TEA AND BUNS"),
    ("THE TOLL|KEEPER", "BAR", "wood", e_bell, {}, "STOUT, FIZZ AND SOURS"),
    ("QUEUE|NOODLES", "NOODLES", "paper", e_bowl, {"body": "bark"}, "NOODLES AND HOTPOT"),
    ("STAFF|CANTEEN", "COFFEE", "clean", e_cup, {"body": "vapour2", "ink": "opt_iron2", "glow": "neon_amber", "strip": "opt_iron2", "trade": "fire_yellow"}, "COFFEE, TEA AND BUNS"),
    ("SEVERANCE", "BAR", "tin", e_mug, {"body": "opt_iron", "body2": "opt_iron2", "ink": "fire_yellow"}, "STOUT, FIZZ AND SOURS"),
    ("FIRST AID|ROOM", "MEDPENS", "clean", e_med, {"body": "vapour2", "ink": "red2", "glow": "neon_amber", "strip": "opt_iron2"}, "MEDPENS"),
    ("UNDER|THE ARCH", "COFFEE", "slate", e_cup, {}, "COFFEE, TEA AND BUNS"),
    ("THE PALE|GLASS", "BAR", "clean", e_bottle, {"ink": "umbra_violet", "glow": "neon_violet"}, "STOUT, FIZZ AND SOURS"),
    ("DIGGERS'|POT", "NOODLES", "wood", e_bowl, {}, "HOTPOT AND NOODLES"),
    ("SECOND|HELPING", "COFFEE", "wood", e_loaf, {"body": "umbra_violet", "body2": "corv_navy2"}, "COFFEE, TEA AND BUNS"),
    ("LOOP|NOODLES", "NOODLES", "neon", e_bowl, {"glow": "neon_violet", "ink": "neon_cyan"}, "NOODLES AND HOTPOT"),
    ("YESTERDAY'S", "BAR", "slate", e_mug, {}, "STOUT, FIZZ AND SOURS"),
    ("NIGHT|WATCH", "COFFEE", "steel", e_cup, {"body": "corv_navy2", "rim": "war_gun", "side": "umbra_black", "strip": "umbra_black", "slab": "umbra_black"}, "COFFEE, TEA AND BUNS"),
    ("LONG NIGHT|NOODLES", "NOODLES", "paper", e_lantern, {}, "NOODLES AND HOTPOT"),
    ("STATIC", "BAR", "neon", e_eye, {"glow": "neon_cyan"}, "STOUT, FIZZ AND SOURS"),
    # Gallows Rock
    ("THE LOW|LANTERN", "BAR", "paper", e_lantern, {"body": "umbra_black"}, "STOUT AND RUM"),
    ("STRING LIGHT|NOODLES", "NOODLES", "bulbs", e_bowl, {"body": "umbra_black", "panel": "umbra_black2", "ink": "neon_amber", "plain": False, "side": "bark2"}, "NOODLES AND STEW"),
    ("NO FORMS|CLINIC", "MEDPENS", "tin", e_med, {"body": "opt_iron2", "body2": "opt_iron", "ink": "neon_red", "glow": "neon_red"}, "MEDPENS"),
]
SIGNS += [r[:5] for r in LOCAL]

# What the plate in the floor says: what is sold, by the board's trade line,
# or for one shop by its name.
GOODS = {
    "JOBS AND BOUNTIES": "HUNTS, RESCUES, RAIDS", "NO QUESTIONS": "BUYING AND SELLING", "SMALL SHIPS": "SHIPS AND INSURANCE", "FINES AND WARRANTS": "PAY A FINE HERE",
    "COFFEE": "COFFEE AND LOCAL BAKES", "NOODLES": "NOODLES, LOCAL BOWLS", "GRILL": "SKEWERS, LOCAL GRILLS", "BAR": "STOUT AND LOCAL POURS",
    "COMBAT STIMS": "SPEED, FOCUS, STRENGTH", "GRENADES AND SHIELD CELLS": "FIELD SUPPLIES", "BARBER": "HAIR, BEARDS, COLOUR", "CLOTHES": "COATS, BOOTS, HATS",
    "HELMETS": "VISORS, SEALED HELMS", "ARMOUR": "LIGHT TO HEAVY PLATE", "MEDPENS": "HEALTH IN A PEN", "FLIGHT UPGRADES": "ENGINES, HOLDS, GUNS",
    "MINING UPGRADES": "BEAMS, OPTICS, DRONES", "DRILLS AND SCANNERS": "LASERS AND TRACTORS", "ENGINES AND REACTORS": "HOLDS, COOLING, BAYS", "SHIP GUNS": "MISSILES AND FLARES",
    "DRONES": "MINERS AND FLEET CRAFT", "BASE KITS": "ROOMS AND MACHINES", "HAULERS AND CREWS": "HIRE BY THE RUN", "COMPANION BOTS": "PETS AND HELPERS",
    "BOTS": "COMPANION BOTS", "PLANTS AND FURNITURE": "FOR SHIP AND BASE", "SHIP PAINT": "COLOURS AND LIVERIES", "PAINT": "NEW COLOURS FOR HULLS", "EVERY HULL": "SHIPS FULL SIZE",
    "SHIP AUCTIONS": "BID IN PERSON", "GUNS": "PISTOLS, RIFLES, AMMO", "LIVING GUNS": "SPITTERS AND SPINES", "QUIET GUNS": "SILENCED, LONG RANGE", "ENERGY GUNS": "BEAMS AND CELLS",
    "PRECISION GUNS": "LONG RIFLES, OPTICS", "GUNS MADE HERE": "PISTOLS AND RIFLES", "NO NUMBERS": "GUNS AND AMMO", "WHAT THE COOKS EAT": "STEW AND NOODLES", "NO TICKETS": "BUYING AND SELLING",
    "THINGS FOR YOUR BASE": "FURNITURE, BARELY USED", "TEA AND BUNS": "ORBIT TEA, COFFEE, CAKE", "GRENADES": "AND SHIELD CELLS", "FOOD": "JELLY AND SKEWERS",
    "DIG AND SCOOP": "DRILLS AND ORE BAYS", "GUNS FIRST": "TURRETS AND ARMOUR", "BIG HOLDS": "FREIGHT AND TOWING", "LONG RANGE": "TANKS AND SCANNERS",
    "SALVAGE AND RESCUE": "CUTTERS AND CLAWS", "SMALL AND FAST": "GUNS AND ENGINES", "BOARD FROM THE GATES": "DESTROYERS AND UP",
    "ORUUN FOOD": "REED BROTH, WARM BREAD", "INSTRUMENTS": "MADE AND MENDED", "CONTRACTS": "WORK FOR THE KITH", "STORIES": "SIT AND LISTEN",
    "JOBS FOR OUTSIDERS": "HUNTS, RESCUES, RAIDS", "JELLY AND SOUP": "BOWLS AND JELLY", "CARAPACE AND GRUBS": "CHARRED OR RAW", "GLOW SAP": "BITTERS AND SAP",
}
GOODS.update({"THE GREAT|CHIME": "THE GREAT CHIME", "THE|LAMP": "THE LAMP"})      # places with no board: the floor names them
GOODS.update({r[0]: r[5] for r in LOCAL})


# ==================================================================== build


def full_name(name):
    """The name as the game spells it, for the slug."""
    return {"THE QUARTER|MASTER": "THE QUARTERMASTER", "GRAV|GRILL": "GRAV-GRILL", "MEDI|SPARK": "MEDI-SPARK", "THE TOLL|KEEPER": "THE TOLLKEEPER"}.get(name, name.replace("|", " "))


def build_sign(name, trade, style, emblem, change, lit=True):
    c = dict(LOOK[style], **change)
    c.setdefault("ink", c["glow"])
    face = c.get("face", "bold")
    rows = name.split("|")
    room = WIDE - EM - 9
    tall = 11.0 if len(rows) == 1 else 7.0
    got = [fit(r, room, tall, face) for r in rows]
    cap = min(q[1] for q in got)                                             # both lines the same height
    got = [word(r, cap, face) for r in rows]
    if c.get("cut"):
        got = [stencil(a) for a in got]
    sub = fit(trade, room - 4, 4.0)[0]
    tw = max([a.shape[1] / 2.0 for a in got] + [sub.shape[1] / 2.0 + 4])
    w = math.ceil(tw + EM + 9)
    w += w % 2
    h = 27.0
    m = V.Model(w + 4, 14, 30)
    BODY[style](m, w, h, c)
    tx = (-w / 2 + EM + 3 + w / 2 - 4) / 2.0                                 # the middle of the lettering
    lo = FOOT + 1.6
    m.block(tx - tw / 2 - 0.5, -3, lo, tx + tw / 2 + 0.5, -1, lo + 5.0, c["strip"], 0.6)
    letters(m, sub, tx, lo + 0.5, -3, 0.5, c["trade"])
    z0, z1 = lo + 5.2, h - (3.5 if style in ("deco", "brood", "oruun") else 2.0)
    gap = (z1 - z0 - cap * len(got)) / (len(got) + 1.0)
    y = -2.0
    plain = c.get("plain", style in ("clean", "bulbs"))                      # dark letters on a light face need no backing
    n = 0
    for k, a in enumerate(got):
        z = z1 - (k + 1) * (cap + gap)
        pad = np.pad(a, 1)
        halo = pad | np.roll(pad, 1, 0) | np.roll(pad, -1, 0) | np.roll(pad, 1, 1) | np.roll(pad, -1, 1)
        if style == "neon":
            letters(m, halo, tx, z - 0.5, y, 0.5, UNLIT.get(c["ink"], "umbra_black2"))
        elif not plain:
            letters(m, halo, tx, z - 0.5, y, 0.5, c["side"])
        letters(m, a, tx, z, y, 1.0, c["ink"], c["ink"] if plain else c["side"])
        if c.get("many"):                                                    # a colour a letter
            _rainbow(m, rows[k], a, tx, z, y - 1.0, c["many"], n, face, cap)
            n += len(rows[k])
    emblem_y = V.Model(EM + 5, 14, 30)                                       # drawn on its own, then set before the face
    emblem(emblem_y, 0, 2.5)
    e = emblem_y.g
    i0 = int(round((-w / 2 + 3 + EM / 2.0 - (EM + 5) / 2.0 + m.sx / 4.0) * 2))
    on = e > 0
    back = int(round(2.0 * 2))                                               # stand it two voxels out
    i, j, k = np.nonzero(on)
    j2 = np.clip(j - back, 0, m.sy - 1)
    ok = (i + i0 >= 0) & (i + i0 < m.sx)
    m.g[(i + i0)[ok], j2[ok], k[ok]] = e[i[ok], j[ok], k[ok]]
    if not lit:
        for a, b in UNLIT.items():
            m.g[m.g == V.M[a]] = V.M[b]
    return lean(m, w, h)


def lean(m, w, h):
    """Tip the whole sign back, half a voxel for each one up, so its face
    looks up at the camera, and prop it from behind."""
    n = m.sz // 2
    out = V.Model(m.sx / 2.0, (m.sy + n) / 2.0, m.sz / 2.0)
    for k in range(m.sz):
        out.g[:, k // 2:k // 2 + m.sy, k] = m.g[:, :, k]
    front = -out.sy / 4.0
    for s in (-0.36, 0.36):                                                  # struts from the wall to the back of the face
        x = w * s
        foot = front + m.sy / 2.0 + n / 2.0 - 2.5
        z = 0.72 * h
        out.bar((x, foot, 0), (x, foot, z - 1), 0.8, "gunmetal2")
        out.bar((x, foot, 1), (x, front + m.sy / 4.0 + 3, 1), 0.7, "gunmetal2")
        out.block(x - 1.6, foot - 1.6, 0, x + 1.6, foot + 1.6, 1.5, "steel2", 0.5)
    out.soft = False
    return out


def _rainbow(m, s, a, tx, z, y, mats, n, face, cap):
    j = int(round((y + m.sy / 4.0) * 2))
    i0 = int(round((tx + m.sx / 4.0) * 2 - a.shape[1] / 2.0))
    k0 = int(round(z * 2))
    ink = np.arange(a.shape[1]) * len(s) // a.shape[1]
    for r, q in zip(*np.nonzero(a)):
        m.g[i0 + q, j, k0 + a.shape[0] - 1 - r] = V.M[mats[(ink[q] + n) % len(mats)]]


def goods(name, trade):
    """What the plate in the floor says: never the name on the board."""
    return GOODS.get(name, GOODS.get(trade, trade))


def build_mat(name, trade, style, emblem, change):
    """What is sold, in the floor: a low plate with lit letters under glass."""
    c = dict(LOOK[style], **change)
    c.setdefault("ink", c["glow"])
    face = c.get("face", "bold")
    ink = c["ink"] if c["ink"] not in ("corv_navy", "red2", "teal2", "opt_iron2", "blue2") else c["glow"]
    ink = c.get("mat", ink)
    a, cap = fit(goods(name, trade), WIDE - 10, 7.0, face)
    w = math.ceil(a.shape[1] / 2.0) + 12
    w += w % 2
    d = 15
    m = V.Model(w + 2, d, 3)
    m.block(-w / 2, -d / 2 + 0.5, 0, w / 2, d / 2 - 0.5, 1.5, c["edge"], 2.0)
    m.block(-w / 2 + 1.5, -d / 2 + 2, 1, w / 2 - 1.5, d / 2 - 2, 1.5, c["slab"], 1.0)
    flat(m, a, 0, 0, 1.5, ink)
    for s in (-1, 1):
        m.box(s * (w / 2 - 3.2) - 0.6, -2.5, 1, s * (w / 2 - 3.2) + 0.6, 2.5, 1.5, c["glow"])
    m.soft = False
    return m


def build_gantry():
    """Two posts and a beam: what holds a sign up over an entrance that is
    seen from behind."""
    m = V.Model(100, 8, 20)
    for s in (-1, 1):
        x = s * 45
        m.block(x - 3.5, -3.5, 0, x + 3.5, 3.5, 1.5, "gunmetal2", 1.0)
        m.block(x - 1.6, -1.6, 1.5, x + 1.6, 1.6, 19, "gunmetal", 0.6)
        for z in (4, 11):
            m.block(x - 2.2, -2.2, z, x + 2.2, 2.2, z + 1.2, "steel2", 0.6)
        m.box(x - 0.5, -2.1, 6, x + 0.5, -1.4, 10, "fire_white")
        m.bar((x, 0, 11), (x - s * 6, 0, 16.5), 0.8, "steel2")
    m.block(-47, -1.8, 16, 47, 1.8, 19, "gunmetal", 0.6)
    m.box(-46, -2.3, 17, 46, -1.6, 17.6, "steel2")
    return m


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    fast = "--fast" in sys.argv
    if not args or "gantry" in args:
        build_gantry().export("vx_sg_gantry", blend=not fast, preview=not fast)
    for row in SIGNS:
        s = slug(full_name(row[0]))
        if args and s not in args:
            continue
        name = "vx_sg_" + s
        build_sign(*row).export(name, blend=not fast, preview=not fast)
        build_mat(*row).export(name + "_mat", blend=not fast, preview=not fast)
        if row[2] == "neon":
            build_sign(*row, lit=False).export(name + "_off", blend=False, preview=False)
        print(name)


if __name__ == "__main__":
    main()
