"""The Vharr nest (godot/src/stations/vharr_nest.gd): round chambers and winding
tunnels grown out of red flesh and black shell, with doors of living muscle,
clutches of eggs, a pool of acid, growth vats and a heart.

Run from the repo root:
    python3 art/voxel/pipeline/vharr_nest.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. Fine voxels (finer.py), colours: voxlib.py BOOKS "nest".
Nothing here is square: walls stand along the smooth outline of a chamber,
turned to face it, so a wall piece's own front is -y.

| Model | What |
|---|---|
| vx_vn_floor_00 .. _33 | one skin of muscle, four tiles by four, in pieces that fit each other |
| vx_vn_pool, _v2, _v3, vx_vn_lip, _v2 | round drops of acid that make up a pool, the swollen edge round it |
| vx_vn_wall_hi, _mid, _lo, _v2.. | walls of a chamber: full height, half, and a root that hides no floor |
| vx_vn_mound, _v2.., vx_vn_deep, _v2.. | the body of the nest between chambers, from above, and further down |
| vx_vn_spine, _v2, _v3 | bone spines out of its flanks |
| vx_vn_door_0 .. _4, _burnt | a door of muscle: open .. shut, and burnt through |
| vx_vn_clutch, _v2, _v3, + _b, _open, _cut | eggs: still, stirring, hatched, cut open |
| vx_vn_royal, _egg, _empty | the egg worth stealing, in its cradle, on its own, and the cradle without it |
| vx_vn_roost, _v2 | what they sleep in |
| vx_vn_cocoon, _b, _open | one of the crew in resin: two shapes, and torn open |
| vx_vn_vat, _v2, _v3, _dead | a growth vat with something half made in it, and drained |
| vx_vn_gland, _b | the acid gland: full, and pricked |
| vx_vn_heart_shut, _half, _a, _b, _dead | the heart behind its plates, opening, beating, still |
| vx_vn_artery, _cut | what feeds it |
| vx_vn_pillar, _v2, vx_vn_heap, _v2, vx_vn_polyp, vx_vn_husk, _v2, vx_vn_bones | things to stand behind |
| vx_vn_stalk, _v2, _amber, _violet | lights |
| vx_vn_vein, _v2, _v3, vx_vn_slime, _v2, vx_vn_scales, _v2 | what grows over a floor |
| vx_vn_sensor, _on | the surveyor's sensor |
| vx_vn_rib, vx_vn_plate, _v2, vx_vn_crate | the old wreck it grew over |
| vx_vn_cut | the hole you came in by |
| vx_vn_nest, vx_vn_shell | all of it from space: the long nest, and the one wound round its heart |
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402
from prison_ship import coarse, cyl, flat, grid  # noqa: E402

M = V.V.M
MODELS = {}


def model(name):
    def put(fn):
        MODELS["vx_vn_" + name] = fn
        return fn
    return put


def also(name, fn, n):
    for k in range(n):
        MODELS["vx_vn_" + name + ("" if k == 0 else "_v%d" % (k + 1))] = (lambda k=k: fn(k))


# ------------------------------------------------------------------ helpers


def new(x, y, z):
    m = V.Model(x, y, z)
    m.soft = False
    return m


def noise(m, scale, seed):
    return V.noise3(m.g.shape, scale, seed)


def blob(m, c, r, mat, rough=0.0, seed=1, scale=8, **kw):
    """An ellipsoid with an uneven skin."""
    X, Y, Z = grid(m)
    d = ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2
    if rough:
        d = d + (noise(m, scale, seed) - 0.5) * rough
    return m.fill(d <= 1.0, mat, **kw)


def tube(m, pts, r0, mat, r1=None):
    """A bent bar through these points, thinning from r0 to r1."""
    r1 = r0 if r1 is None else r1
    n = len(pts) - 1
    for i in range(n):
        m.bar(pts[i], pts[i + 1], r0 + (r1 - r0) * i / n, mat, r0 + (r1 - r0) * (i + 1) / n)


def curve(a, b, c, n=9):
    """From a to c, pulled towards b."""
    a, b, c = (np.asarray(q, float) for q in (a, b, c))
    return [tuple(a * (1 - t) ** 2 + 2 * b * t * (1 - t) + c * t * t) for t in np.linspace(0, 1, n)]


def flesh(m, seed, scale=7, veins=0.0, grain=(1.0, 1.0, 0.35), what="vn_flesh"):
    """Give everything painted vn_flesh its muscle: long fibres, dark in the
    folds, pale where it is stretched, and a lit vein here and there."""
    on = m.g == M[what]
    if not on.any():
        return m
    sx, sy, sz = m.g.shape
    sh = (int(sx * grain[0]) + 2, int(sy * grain[1]) + 2, int(sz * grain[2]) + 2)
    a = V.noise3(sh, scale, seed)
    ix = (np.arange(sx) * grain[0]).astype(int)
    iy = (np.arange(sy) * grain[1]).astype(int)
    iz = (np.arange(sz) * grain[2]).astype(int)
    n = a[ix][:, iy][:, :, iz]
    b = noise(m, 3.2, seed + 5)
    q = n * 0.75 + b * 0.25
    m.fill(on & (q < 0.40), "vn_flesh2")
    m.fill(on & (q < 0.30), "vn_deep")
    m.fill(on & (q > 0.58), "vn_flesh3")
    m.fill(on & (q > 0.70), "vn_ridge")
    if veins:
        w = noise(m, 11, seed + 9)
        k = noise(m, 17, seed + 13)
        m.fill(on & (np.abs(w - 0.5) < 0.02 * veins) & (k > 0.5), "vn_vein2")
        m.fill(on & (np.abs(w - 0.5) < 0.009 * veins) & (k > 0.62), "vn_vein")
    return m


def scales(m, mask, u, v, size=5.0, seed=3):
    """Black shell in overlapping rows over `mask`; u and v run along it."""
    row = np.floor(v / size)
    a = np.mod(u / size + 0.5 * (row % 2), 1.0) - 0.5
    lip = np.mod(v / size - 0.42 * np.cos(a * np.pi), 1.0)      # a scale's rounded foot
    m.fill(mask, "vn_shell")
    m.fill(mask & (noise(m, 6, seed) > 0.56), "vn_shell2")
    m.fill(mask & (lip > 0.06) & (lip < 0.24), "vn_edge")
    m.fill(mask & (lip <= 0.10), "vn_rim")
    return m


def skin2d(m):
    """How high every column is, in world voxels."""
    return m.heights() * 0.5


# ------------------------------------------------------------------- floors

PER = 4                          # tiles before the skin repeats


def _wrap(cells, scale, seed):
    """Smooth noise on a square that joins up with itself."""
    rng = np.random.default_rng(seed)
    n = max(2, int(round(cells / scale)))
    lat = rng.random((n, n))
    x = np.arange(cells) * n / cells
    i = np.floor(x).astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    j = (i + 1) % n
    a = lat[i][:, i] * (1 - f)[:, None] + lat[j][:, i] * f[:, None]
    b = lat[i][:, j] * (1 - f)[:, None] + lat[j][:, j] * f[:, None]
    return a * (1 - f)[None, :] + b * f[None, :]


def _skin():
    """The whole four by four: height (world voxels) and colour of each cell."""
    n = 32 * PER
    w1, w2 = _wrap(n, 32, 5), _wrap(n, 32, 6)
    x, y = np.meshgrid(np.arange(n), np.arange(n), indexing="ij")
    big = _wrap(n, 21, 7)
    # fibres: noise read along bent lines
    fx = np.mod(x + (w1 - 0.5) * 46, n).astype(int)
    fy = np.mod(y + (w2 - 0.5) * 46, n).astype(int)
    fine = _wrap(n, 4.3, 8)
    fib = (fine[fx, np.mod(fy // 5, n)] + _wrap(n, 6.4, 9)[np.mod(fx, n), np.mod(fy // 3, n)]) * 0.5
    ridge = 1.0 - np.abs(_wrap(n, 14, 11) - 0.5) * 2.0          # long folds
    h = 1.0 + 0.5 * (ridge > 0.93) + 0.5 * (big > 0.62)
    c = np.full((n, n), M["vn_flesh2"], np.uint8)
    q = fib * 0.7 + big * 0.3
    c[q > 0.50] = M["vn_flesh"]
    c[q > 0.66] = M["vn_flesh3"]
    c[q < 0.36] = M["vn_deep"]
    c[ridge > 0.93] = M["vn_flesh3"]
    k = _wrap(n, 32, 14)
    vein = np.abs(_wrap(n, 25, 15) - 0.5)
    c[(vein < 0.009) & (k > 0.55)] = M["vn_vein2"]
    return h, c


_SKIN = []


def floor(i, j):
    if not _SKIN:
        _SKIN.append(_skin())
    h, c = _SKIN[0]
    m = flat(3)
    a, b = slice(i * 32, i * 32 + 32), slice(j * 32, j * 32 + 32)
    top = np.round(h[a, b] * 2).astype(int)
    for z in range(4):
        on = z < top
        m.g[:, :, z][on] = c[a, b][on]
    return m


for _i in range(PER):
    for _j in range(PER):
        MODELS["vx_vn_floor_%d%d" % (_i, _j)] = lambda i=_i, j=_j: floor(i, j)


def pool(k):
    """A round drop of it: they overlap, and the liquid runs on from one to the
    next, so the pool has no corners."""
    m = new(24, 24, 2)
    X, Y, Z = grid(m)
    d = np.hypot(X, Y) + (noise(m, 6, 29 + k) - 0.5) * 4
    m.fill((Z < 1) & (d < 10), "liq_acid")
    if k:                                                       # something that didn't get out
        n = noise(m, 6, 30 + k)
        m.fill((Z < 1.5) & (d < 7) & (n > 0.74), "vn_bone2" if k == 1 else "vn_slime")
    return m


also("pool", pool, 3)


@model("drop")
def drop():
    """What the bile spits."""
    m = new(10, 10, 8)
    blob(m, (0, 0, 3.4), (3, 3, 3.2), "vn_slime", 0.3, 34)
    blob(m, (0, -0.8, 4.4), (1.7, 1.7, 1.9), "vn_acid")
    return m


@model("flood")
def flood():
    """A wide sheet of it, for when it is out over the floor."""
    m = new(52, 52, 2)
    X, Y, Z = grid(m)
    m.fill((Z < 1) & (np.hypot(X, Y) + (noise(m, 6, 33) - 0.5) * 6 < 21), "liq_acid")
    return m


def lip(k):
    m = new(20, 12, 5)
    X, Y, Z = grid(m)
    n = noise(m, 7, 41 + k)
    e = np.clip(1 - (np.abs(X) / 10.0) ** 4, 0, 1)
    d = ((Y - 0.5) / (4.6 * e + 0.01)) ** 2 + (Z / (3.2 * e + 0.01)) ** 2 + (n - 0.5) * 0.7
    m.fill(d < 1, "vn_flesh")
    flesh(m, 43 + k, 5)
    m.fill((m.g > 0) & (Y < -2.0 + (n - 0.5) * 4), "vn_slime")
    if k:
        for x in (-5, 1, 6):
            m.dot(x, -1.2 + x * 0.1, 2.8, "vn_acid", 0.9)
    return m


also("lip", lip, 2)


# -------------------------------------------------------------------- walls


def wall(k, high, seed):
    """One stretch of wall, its front to the chamber: a root that bulges out at
    the foot, a hollow, and a brow of shell that leans over."""
    top = {"hi": 25.0, "mid": 13.0, "lo": 5.0}[high]
    m = new(26, 18, int(top) + 5)
    X, Y, Z = grid(m)
    n = noise(m, 7, seed + k * 7)
    u = np.clip(Z / top, 0, 1.3)
    e = np.sqrt(np.clip(1 - (np.abs(X) / 13.0) ** 3.2, 0, 1))     # rounded ends, so that neighbours run into each other
    if high == "lo":
        front = -4.5 + 6.0 * u ** 2
    else:
        front = -6.0 + 7.0 * np.sin(np.clip(u * 1.25, 0, 1) * np.pi * 0.62) - 5.5 * np.clip(u - 0.62, 0, 1) ** 1.3 * 2.0
    body = (Y > front + (1 - e) * 9 + (n - 0.5) * 3.4) & (Y < 8.6 * e) & (Z < top * (0.86 + 0.14 * e) + (n - 0.5) * 3 - 0.5)
    m.fill(body, "vn_flesh")
    flesh(m, seed + 60 + k * 5, 6, 1.0 if k in (0, 2) else 0.6, (1.0, 1.0, 0.28))
    if high != "lo":                                             # tendons strung up the face
        rnd = random.Random(seed + k)
        for _ in range(2 + k % 2):
            x = rnd.uniform(-8, 8)
            tube(m, curve((x, -5.5, 0.5), (x + rnd.uniform(-2, 2), 2.5, top * 0.45), (x + rnd.uniform(-4, 4), -3.2, top * 0.86)), 0.9, "vn_tendon2" if rnd.random() < 0.6 else "vn_flesh3", 0.6)
    # the brow, and everything behind it: shell
    solid = m.g > 0
    h = skin2d(m)[:, :, None]
    crown = solid & (Z > h - (2.0 if high != "lo" else 1.0)) & (Z > top * 0.55) & (Y > front - 1 + (n - 0.5) * 5 + (2 if high == "lo" else 0))
    scales(m, crown, X + 1.7 * k, -Y + 40, 5.2, seed + k)
    if k == 1 and high != "lo":                                  # a rib of bone-dark shell, standing proud
        for x in (-4.5, 5.0):
            tube(m, curve((x, -7.0, 0), (x + 1, 3.0, top * 0.5), (x - 1, -6.2, top * 1.02)), 1.9, "vn_shell2", 1.1)
            tube(m, curve((x, -7.8, 0), (x + 1, 2.2, top * 0.5), (x - 1, -7.2, top * 1.02)), 0.8, "vn_edge", 0.5)
    if k == 3 and high != "lo":                                  # pores with a light in them
        for x, z, r in ((-6, top * 0.42, 1.9), (-1.5, top * 0.6, 1.3), (3.5, top * 0.36, 2.2), (7.5, top * 0.56, 1.2)):
            Yf = -6.0 + 7.0 * np.sin(np.clip(z / top * 1.25, 0, 1) * np.pi * 0.62)
            blob(m, (x, Yf + 0.6, z), (r + 1, 1.8, r + 1), "vn_flesh3")
            blob(m, (x, Yf - 0.4, z), (r, 1.4, r), "vn_deep")
            blob(m, (x, Yf + 0.4, z), (r * 0.6, 1.3, r * 0.6), "vn_vein")
    if k == 4 and high != "lo":                                  # a spill of resin
        for x, w in ((-3, 2.4), (1.4, 3.0), (5.4, 1.8)):
            tube(m, curve((x, -4.5, top * 0.85), (x + 0.5, 1.0, top * 0.5), (x, -6.4, 0.6)), w * 0.5, "vn_resin2", w * 0.75)
            tube(m, curve((x, -5.0, top * 0.8), (x + 0.5, 0.4, top * 0.5), (x, -7.0, 0.8)), w * 0.26, "vn_resin", w * 0.45)
    return m


for _h, _s in (("hi", 100), ("mid", 200)):
    also("wall_" + _h, lambda k, h=_h, s=_s: wall(k, h, s), 5)
also("wall_lo", lambda k: wall(k, "lo", 300), 3)


def mound(k, deep=False):
    """A piece of the nest's own body, seen from above. They overlap."""
    m = new(34, 34, 18)
    X, Y, Z = grid(m)
    n = noise(m, 9, 400 + k * 3 + (50 if deep else 0))
    r2 = (X / 16.5) ** 2 + (Y / 16.5) ** 2
    h = 16.0 * np.sqrt(np.clip(1 - r2 - (n - 0.5) * 0.35, 0, 1)) + (n - 0.5) * 5
    m.fill((Z < h) & (r2 < 1), "vn_flesh")
    if k % 3 == 0:                                               # shell, in rows round a middle
        scales(m, m.g > 0, X + 0.3 * Y, Y - 0.3 * X + Z * 0.7 + (n - 0.5) * 5 + 40, 6.2, 410 + k)
    else:
        flesh(m, 420 + k, 8, 1.6, (1, 1, 1))
        if k % 3 == 1:
            for q in range(5):
                a = q * 1.257 + k
                x, y = 7.5 * np.cos(a), 7.5 * np.sin(a)
                blob(m, (x, y, 13.2), (2.6, 2.6, 2), "vn_flesh3")
                blob(m, (x, y, 14.4), (1.4, 1.4, 1.6), "vn_deep")
    if deep:
        for a, b in (("vn_flesh3", "vn_flesh2"), ("vn_ridge", "vn_flesh"), ("vn_edge", "vn_shell2"), ("vn_flesh", "vn_flesh2")):
            m.g[m.g == M[a]] = M[b]
    return m


also("mound", mound, 6)
also("deep", lambda k: mound(k, True), 3)


def spine(k):
    """Points along +x, up and out."""
    m = new(64, 14, 44)
    ln = (58, 46, 36)[k]
    top = (38, 40, 20)[k]
    pts = curve((-30, 0, 6), (-30 + ln * 0.7, 0, 6), (-30 + ln, 0, top), 14)
    tube(m, pts, 5.0 - k * 0.6, "vn_shell2", 0.6)
    tube(m, [(x, y, z + 1.2) for x, y, z in pts[4:]], 3.2 - k * 0.5, "vn_bone2", 0.6)
    tube(m, [(x, y, z + 1.8) for x, y, z in pts[7:]], 2.0 - k * 0.3, "vn_bone", 0.5)
    X, Y, Z = grid(m)
    a = np.mod(X + (Z - 6) * 0.5, 6) < 0.9
    m.fill((m.g == M["vn_shell2"]) & a, "vn_edge")
    blob(m, (-29, 0, 5), (3, 6.5, 6), "vn_flesh", 0.3, 9 + k)
    return flesh(m, 71 + k)


also("spine", spine, 3)


# --------------------------------------------------------------------- doors

DOOR_W = 62                      # across a tunnel, walls and all


def door(shut):
    """Across a tunnel along x: a ring grown into the walls, and two leaves of
    muscle that swell out of it until they meet. shut: 0 .. 1."""
    m = new(DOOR_W, 16, 30)
    X, Y, Z = grid(m)
    n = noise(m, 6, 81)
    arch = np.sqrt(np.clip(1 - (np.abs(X) / 31.0) ** 6, 0, 1))
    gap = 23.0 * (1.0 - shut) + 0.0                              # half of what is still open
    # leaves: thick at the wall, thin where they meet, with interlocking folds
    fold = 1.6 * np.sin(Z * 0.8) * (1 if shut > 0.9 else 0.6)
    for s in (-1, 1):
        x = X * s
        thick = 2.4 + 4.2 * np.clip((x - gap) / max(4.0, 25 - gap), 0, 1) ** 0.6
        high = 20.0 + 5.0 * np.clip((x - gap) / 14.0, 0, 1) - 3.5 * np.clip(1 - (x - gap) / 3.0, 0, 1)
        leaf = (x > gap + fold * s - 0.2) & (np.abs(Y + 0.4 * s * np.sin(Z * 0.5)) < thick + (n - 0.5) * 1.6) & (Z < high + (n - 0.5) * 2)
        m.fill(leaf & (np.abs(X) < 29 * arch + 1), "vn_flesh")
    # fibres of a muscle run the way it pulls
    on = m.g > 0
    q = V.noise3((m.sx // 6 + 2, m.sy, m.sz), 2.6, 83)[(np.arange(m.sx) // 6)]
    m.fill(on & (q > 0.50), "vn_flesh3")
    m.fill(on & (q > 0.66), "vn_ridge")
    m.fill(on & (q < 0.30), "vn_flesh2")
    m.fill(on & (q < 0.18), "vn_deep")
    # the lips, wet and a little lit: they are what you watch
    for s in (-1, 1):
        x = X * s
        m.fill(on & (x < gap + fold * s + 1.3) & (x > gap + fold * s - 1), "vn_tendon2")
        m.fill(on & (x < gap + fold * s + 0.7) & (x > gap + fold * s - 1) & (np.mod(Z, 5) < 2.6), "vn_vein2" if shut > 0.55 else "vn_tendon")
    # the frame: black ribs either side
    for s in (-1, 1):
        for y in (-5.4, 5.4):
            tube(m, curve((28 * s, y * 1.2, 0), (31 * s, y, 16), (23 * s, y * 0.7, 28), 12), 2.7, "vn_shell2", 1.3)
            tube(m, curve((27.4 * s, y * 1.35, 0), (30 * s, y * 1.15, 16), (22.4 * s, y * 0.8, 28.6), 12), 0.9, "vn_edge", 0.6)
        blob(m, (28 * s, 0, 2), (4.4, 7.6, 6), "vn_flesh", 0.5, 85)
    flesh(m, 87)
    return m


for _k, _u in enumerate((0.0, 0.3, 0.58, 0.82, 1.0)):
    MODELS["vx_vn_door_%d" % _k] = lambda u=_u: door(u)


@model("door_burnt")
def door_burnt():
    m = door(0.12)
    X, Y, Z = grid(m)
    n = noise(m, 5, 91)
    leaf = np.isin(m.g, [M[q] for q in ("vn_flesh", "vn_flesh2", "vn_flesh3", "vn_ridge", "vn_deep", "vn_tendon", "vn_tendon2", "vn_vein2")])
    m.fill(leaf & (np.abs(X) < 21 + n * 7), 0)
    leaf &= m.g > 0
    m.fill(leaf & (np.abs(X) < 27 + n * 3), "vn_char")
    m.fill(leaf & (np.abs(X) < 21.8 + n * 7) & (n > 0.5), "vn_ember")
    return m


# ---------------------------------------------------------------------- eggs

EGGS = [
    [(-7, 3, 5.0), (0, 5, 5.8), (7, 3, 5.0), (-4, -3, 4.8), (4, -3.4, 5.2)],
    [(-8, 1, 5.4), (-1, 5, 4.8), (6, 4, 5.6), (0, -3.6, 5.6), (9, -2, 4.0), (-6, -6, 3.8)],
    [(-6, 4, 5.6), (2, 4.6, 5.0), (8, 0.6, 4.6), (-8, -3, 4.4), (-1, -2.6, 6.0), (5, -5.6, 4.0)],
]


def egg(m, x, y, z, r, seed, lit=False, cut=""):
    """One egg, standing: skin you can see something through."""
    h = r * 1.45
    X, Y, Z = grid(m)
    lean = 0.06 * x
    d = np.sqrt(((X - x - lean * (Z - z)) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - z - h * 0.8) / h) ** 2)
    n = noise(m, 4, seed)
    keep = np.ones_like(d, bool)
    if cut == "open":                                            # four petals, folded back
        a = np.arctan2(Y - y, X - x - lean * (Z - z))
        keep = Z < z + h * (0.75 + 0.55 * np.abs(np.sin(a * 2)))
    elif cut == "slit":
        keep = Z < z + h * 0.9 + (n - 0.5) * 3
    shell = (d <= 1) & keep
    m.fill(shell, "vn_egg")
    m.fill(shell & (n < 0.42), "vn_egg2")
    v = np.abs(noise(m, 6, seed + 3) - 0.5)
    m.fill(shell & (v < 0.035), "vn_vein" if lit else "vn_vein2")
    if cut:
        m.fill((d <= 0.80) & keep, 0)
        m.fill((d <= 0.80) & (Z < z + h * 0.42), "vn_slime" if cut == "open" else "vn_resin2")
        m.fill((d <= 0.80) & (Z < z + h * 0.50) & (Z > z + h * 0.42) & (n > 0.5), "vn_acid" if cut == "open" else "vn_resin")
        return
    # the young one, curled: a darker shape low on the side you look at
    c = np.sqrt(((X - x - 0.3) / (r * 0.62)) ** 2 + ((Z - z - h * 0.72) / (h * 0.55)) ** 2)
    m.fill(shell & (Y < y - r * 0.3) & (c < 1) & (c > 0.45), "vn_young")
    m.fill(shell & (Y < y - r * 0.3) & (c < 0.3), "vn_yolk" if lit else "vn_young")
    if lit:
        m.fill(shell & (Z > z + h * 1.55), "vn_yolk")
        m.fill(shell & (Y < y - r * 0.2) & (c >= 1) & (c < 1.18), "vn_yolk")


def clutch(k, state=""):
    m = new(34, 28, 24)
    X, Y, Z = grid(m)
    n = noise(m, 6, 120 + k)
    m.fill((X / 15.5) ** 2 + (Y / 12.0) ** 2 + (Z / 4.2) ** 2 + (n - 0.5) * 0.7 < 1, "vn_flesh")
    flesh(m, 130 + k, 5)
    for i in range(7):                                           # roots
        a = i * 0.9 + k
        tube(m, curve((9 * np.cos(a), 7 * np.sin(a), 2), (13 * np.cos(a + 0.2), 10 * np.sin(a + 0.2), 3.4), (16 * np.cos(a + 0.3), 13 * np.sin(a + 0.3), 0.5)), 1.4, "vn_flesh3", 0.6)
    for i, (x, y, r) in enumerate(sorted(EGGS[k], key=lambda q: -q[1])):
        c = {"open": "open", "cut": "slit"}.get(state, "")
        if c and (i + k) % 4 == 3 and state == "open":
            c = "slit"
        egg(m, x, y, 2.0, r * (1.06 if state == "b" else 1.0), 140 + k * 9 + i, state == "b", c)
    m.fill((m.g > 0) & (Z < 3.2) & (n > 0.62), "vn_resin2")
    if state in ("open", "cut"):                                 # and what ran out of them
        m.fill((Z < 1) & ((X / 15) ** 2 + ((Y + 3) / 10.5) ** 2 + (n - 0.5) * 1.1 < 1) & (m.g == 0), "vn_slime" if state == "open" else "vn_resin2")
    return m


for _st in ("", "b", "open", "cut"):
    for _k in range(3):
        MODELS["vx_vn_clutch" + ("" if _k == 0 else "_v%d" % (_k + 1)) + ("" if _st == "" else "_" + _st)] = lambda k=_k, s=_st: clutch(k, s)


def royal_egg(m, z, lit=True):
    egg(m, 0, 0, z, 8.0, 170, lit)
    X, Y, Z = grid(m)
    for i in range(6):                                           # held in black fingers
        a = i * np.pi / 3 + 0.4
        tube(m, curve((8.8 * np.cos(a), 8.8 * np.sin(a), z), (10 * np.cos(a), 10 * np.sin(a), z + 11), (4.2 * np.cos(a), 4.2 * np.sin(a), z + 19.5)), 1.1, "vn_shell2", 0.5)


@model("royal_egg")
def royal_alone():
    m = new(24, 24, 28)
    royal_egg(m, 0.5)
    return m


def cradle(full):
    m = new(44, 40, 38)
    X, Y, Z = grid(m)
    n = noise(m, 7, 175)
    m.fill((X / 18) ** 2 + (Y / 15) ** 2 + (Z / 9.5) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    m.fill((X / 9.4) ** 2 + (Y / 9.4) ** 2 + ((Z - 10) / 5) ** 2 < 1, "vn_resin2" if not full else 0)
    flesh(m, 177, 5, 2.0)
    for i in range(9):                                           # a crown of bone round it
        a = i * 2 * np.pi / 9 + 0.17
        c, s = np.cos(a), np.sin(a)
        hi = 24 if s > -0.4 else 11
        tube(m, curve((14.5 * c, 12.5 * s, 3), (20 * c, 18 * s, hi * 0.6), (13.5 * c, 13 * s, hi)), 1.9, "vn_shell2", 0.7)
        tube(m, curve((19 * c, 17 * s, hi * 0.6), (16.5 * c, 15 * s, hi * 0.9), (13 * c, 12.6 * s, hi + 2)), 1.0, "vn_bone", 0.45)
    if full:
        royal_egg(m, 7.0)
    return m


MODELS["vx_vn_royal"] = lambda: cradle(True)
MODELS["vx_vn_royal_empty"] = lambda: cradle(False)


# ---------------------------------------------------- sleepers, crew, the vats


def roost(k):
    """A bowl of shell someone lies curled in, open to the south."""
    m = new(40, 34, 22)
    X, Y, Z = grid(m)
    n = noise(m, 7, 180 + k)
    d = (X / 18.0) ** 2 + ((Y - 1) / 14.0) ** 2
    h = 2.0 + 15.0 * np.clip(d - 0.45, 0, 1) ** 0.8 * np.clip(0.42 + Y / 16.0, 0.06, 1.0) * 1.7
    m.fill((Z < h + (n - 0.5) * 1.6) & (d < 1 + (n - 0.5) * 0.2), "vn_flesh")
    flesh(m, 182 + k, 6)
    top = skin2d(m)[:, :, None]
    scales(m, (m.g > 0) & (Z > top - 1.2) & (d > 0.66), np.arctan2(Y, X) * 14, Z * 1.4 + 3, 4.6, 184 + k)
    for i in range(6):
        a = (0.12 + 0.153 * i + 0.03 * k) * np.pi
        c, s = np.cos(a), np.sin(a)
        tube(m, curve((17 * c, 13 * s, 3), (21 * c, 17 * s, 16), (12 * c, 10 * s, 20.5 - 2 * (i % 2))), 1.5, "vn_shell2", 0.6)
    return m


also("roost", roost, 2)


def cocoon(k):
    """Someone in resin, slumped against a web of it. k 2: torn open."""
    m = new(26, 20, 32)
    X, Y, Z = grid(m)
    n = noise(m, 5, 190 + k)
    lean = 0.10 if k == 1 else -0.06
    x = X - lean * Z
    hull = (x / (7.4 + 1.6 * np.sin(Z * 0.16))) ** 2 + ((Y - 1) / 6.4) ** 2 + ((Z - 12) / 15.0) ** 2 + (n - 0.5) * 0.55
    m.fill(hull < 1, "vn_resin2")
    m.fill((hull < 1) & (n > 0.50), "vn_resin")
    m.fill((hull < 1) & (n > 0.70), "vn_resin3")
    # the one inside, where it is thin: suit, helmet, arms held across
    if k < 2:
        q = -1.6 + 0.02 * (Z - 14) ** 2
        body = (x / 5.0) ** 2 + ((Z - 9.0) / 9.6) ** 2
        head = (x / 3.5) ** 2 + ((Z - 21) / 3.7) ** 2
        m.fill((hull < 1) & (Y < q) & ((body < 1.25) | (head < 1.3)), 0)
        m.fill((Y >= q) & (Y < q + 3) & (body < 1), "steel2")
        m.fill((Y >= q) & (Y < q + 3) & (body < 1) & ((np.abs(x) < 0.5) | (Z < 5)), "gunmetal")
        m.fill((Y >= q) & (Y < q + 1.5) & (np.abs(Z - 13 - np.abs(x) * 0.5) < 1.2) & (np.abs(x) < 4.4), "white2")
        m.fill((Y >= q - 1) & (Y < q + 3) & (head < 1), "white2")
        m.fill((Y >= q - 1.5) & (Y < q) & ((x / 2.4) ** 2 + ((Z - 21) / 1.9) ** 2 < 1), "neon_cyan2")
        m.fill((Y >= q - 1.5) & (Y < q + 1) & (np.abs(np.mod(Z + x * 0.8, 9.0) - 4) < 0.55) & (np.abs(x) < 6), "vn_resin3")
    else:
        m.fill((Y < 2.5) & (np.abs(x) < 4.6 + (n - 0.5) * 3) & (Z > 2), 0)
        m.fill((hull < 1) & (Y < 4) & (Y > 2) & (np.abs(x) < 5) & (n > 0.4), "vn_resin3")
        m.fill((Z < 1) & ((X / 11) ** 2 + ((Y + 3) / 6.5) ** 2 + (n - 0.5) < 0.9), "vn_resin2")
    rnd = random.Random(191 + k)
    for i in range(9):                                           # the strings that hold it
        a = rnd.uniform(0, np.pi)
        z = rnd.uniform(5, 25)
        tube(m, curve((4 * np.cos(a) + lean * z, 3, z), (9 * np.cos(a), 5, z + 1), (12.6 * np.cos(a), 8.6, max(0.5, z + rnd.uniform(-9, 5)))), 0.7, "vn_resin", 0.4)
    m.fill((Z < 3.4) & ((X / 11.5) ** 2 + ((Y - 1) / 8.6) ** 2 + (Z / 4.0) ** 2 + (n - 0.5) * 0.6 < 1) & (m.g == 0), "vn_flesh2")
    return m


MODELS["vx_vn_cocoon"] = lambda: cocoon(0)
MODELS["vx_vn_cocoon_b"] = lambda: cocoon(1)
MODELS["vx_vn_cocoon_open"] = lambda: cocoon(2)


def vat(k):
    """A bag of lit fluid slung between black ribs. k 0..2: what grows in it;
    3: drained."""
    m = new(38, 34, 46)
    X, Y, Z = grid(m)
    n = noise(m, 6, 200 + k)
    r = 9.5 + 2.6 * np.sin(np.clip((Z - 5) / 30, 0, 1) * np.pi)
    d = np.hypot(X, Y)
    m.fill((X / 16) ** 2 + (Y / 14) ** 2 + (Z / 7.5) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    flesh(m, 203 + k, 6, 1.4)
    if k < 3:
        on = (d < r) & (Z > 4) & (Z < 37)
        m.fill(on, "vn_vat")
        m.fill(on & (noise(m, 5, 207 + k) > 0.66), "vn_vat2")
        # drawn on the front of the bag, a voxel deep, as a shadow in it
        f = on & (d > r - 1.4) & (Y < 0)
        s = X * 1.15
        if k == 0:                                               # broad, folded arms, a shield half grown
            shape = ((s / 5.6) ** 2 + ((Z - 21) / 8) ** 2 < 1) | ((s / 2.6) ** 2 + ((Z - 31) / 2.6) ** 2 < 1) | (((s + 5.4) / 3) ** 2 + ((Z - 16) / 8.4) ** 2 < 1)
        elif k == 1:                                             # long, curled tight
            q = np.hypot(s, (Z - 20) * 0.8)
            shape = ((q < 8) & (q > 4.6) & ((s > -4) | (Z > 19))) | (((s - 1) / 2.8) ** 2 + ((Z - 20) / 2.4) ** 2 < 1)
        else:                                                    # a string of small ones
            shape = np.zeros_like(on)
            for x, z in ((-3, 11), (3, 16), (-2.4, 21), (3.4, 26), (-1.4, 31)):
                shape |= ((s - x) / 3.1) ** 2 + ((Z - z) / 2.3) ** 2 < 1
        m.fill(f & shape, "vn_deep")
        m.fill(f & shape & (n > 0.62), "vn_young")
        eye = {0: (0.8, 31), 1: (1.6, 20.6), 2: (3.6, 16.4)}[k]
        m.fill(f & (((s - eye[0]) / 0.9) ** 2 + ((Z - eye[1]) / 0.8) ** 2 < 1), "vn_vein")
    else:
        on = (d < r - 1.5 + (n - 0.5) * 5) & (Z > 4) & (Z < 13 + (n - 0.5) * 14)
        m.fill(on & (d > r - 4), "vn_flesh2")
        m.fill((Z < 1) & ((X / 18) ** 2 + ((Y + 2) / 15) ** 2 + (n - 0.5) < 0.95) & (m.g == 0), "liq_violet")
    for i in range(6):
        a = i * np.pi / 3 + np.pi / 6 + 0.12
        c, s = np.cos(a), np.sin(a)
        if k == 3 and i in (4, 5):
            tube(m, curve((14.5 * c, 13 * s, 1), (17 * c, 15.5 * s, 7), (15 * c, 14 * s, 12)), 1.9, "vn_shell2", 0.8)
            continue
        tube(m, curve((14.5 * c, 13 * s, 1), (17 * c, 15.5 * s, 22), (6.5 * c, 6 * s, 41)), 1.9, "vn_shell2", 1.1)
        tube(m, curve((15.4 * c, 14 * s, 1), (18 * c, 16.6 * s, 22), (7 * c, 6.6 * s, 42)), 0.7, "vn_edge", 0.45)
    blob(m, (0, 0, 40), (8.5, 7.8, 4.5), "vn_shell", 0.3, 211)
    scales(m, (m.g == M["vn_shell"]), np.arctan2(Y, X) * 7, Z * 1.6, 3.8, 212)
    for i in range(3):                                           # what feeds it
        a = 0.5 + i * 1.05
        tube(m, curve((6 * np.cos(a), 6 * np.sin(a), 42), (17 * np.cos(a), 15 * np.sin(a), 44), (17.5 * np.cos(a), 15.6 * np.sin(a), 1)), 1.2, "vn_flesh3", 1.0)
    return m


also("vat", vat, 3)
MODELS["vx_vn_vat_dead"] = lambda: vat(3)


def gland(burst):
    m = new(36, 28, 24)
    X, Y, Z = grid(m)
    n = noise(m, 6, 220)
    m.fill((X / 16) ** 2 + (Y / 12) ** 2 + (Z / 5.5) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    if not burst:
        for x, y, r in ((-6.5, 2, 7.0), (5.5, 2.5, 8.2), (0, -4.5, 5.6)):
            blob(m, (x, y, r * 0.95), (r, r * 0.9, r * 1.1), "vn_slime")
            v = np.abs(noise(m, 5, 222) - 0.5) < 0.05
            m.fill((m.g == M["vn_slime"]) & v, "vn_flesh3")
            blob(m, (x + 0.6, y - r * 0.55, r * 1.05), (r * 0.5, r * 0.5, r * 0.55), "vn_acid")
    else:
        for x, y, r in ((-6.5, 2, 6.4), (5.5, 2.5, 7.2), (0, -4.5, 5.2)):
            blob(m, (x, y, 2.5), (r, r * 0.9, 3.4), "vn_flesh2")
            blob(m, (x, y, 5.4), (r * 0.5, r * 0.45, 2), "vn_deep")
        m.fill((Z < 1) & ((X / 17) ** 2 + (Y / 13) ** 2 + (n - 0.5) < 0.95) & (m.g == 0), "liq_acid")
    flesh(m, 224, 5)
    return m


MODELS["vx_vn_gland"] = lambda: gland(False)
MODELS["vx_vn_gland_b"] = lambda: gland(True)


# ---------------------------------------------------------------- the heart


def heart(opened, beat=0.0, dead=False):
    """As big as a dropship: chambers of it slung in arteries, and seven plates
    that close over it. opened 0..1; beat: how far it has swelled."""
    m = new(76, 68, 54)
    X, Y, Z = grid(m)
    n = noise(m, 9, 230)
    m.fill((X / 30) ** 2 + (Y / 26) ** 2 + (Z / 7) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    flesh(m, 231, 7, 2.0)
    s = 1.0 + 0.09 * beat
    drop = 6.0 if dead else 0.0
    lobes = [((-6.5, 2, 24 - drop), (13.5, 12.5, 16 - drop * 0.8)), ((8, 1, 22 - drop), (12.5, 11.5, 15 - drop * 0.8)), ((0, -5, 15 - drop * 0.6), (11, 10, 12 - drop * 0.6)),
             ((4, 5, 34 - drop * 2), (9, 8.5, 8)), ((-9, 5, 36 - drop * 2.4), (7, 7, 7))]
    for i, (c, r) in enumerate(lobes):
        blob(m, c, tuple(q * s for q in r), "vn_heart", 0.24, 233 + i, 7)
    on = m.g == M["vn_heart"]
    q = noise(m, 7, 240)
    m.fill(on & (q < 0.42), "vn_heart2")
    if not dead:
        v = np.abs(noise(m, 12, 243) - 0.5)
        m.fill(on & (v < 0.040 + 0.02 * beat), "vn_heart3")
        m.fill(on & (v < 0.013 + 0.018 * beat), "vn_vein")
        if beat > 0.5:                                           # lit from inside at the top of the beat
            m.fill(on & (q > 0.66), "vn_heart3")
    else:
        m.fill(on & (q > 0.6), "vn_flesh2")
        m.fill(on & (q < 0.36), "vn_deep")
    for x, y, a in ((-16, 12, 2.6), (15, 13, 0.6), (-3, 16, 1.7)):    # great vessels, off to the walls
        tube(m, curve((x * 0.45, y * 0.35, 36 - drop * 2), (x * 0.9, y * 0.9, 50 - drop * 2.6), (x * 2.1, y * 2.1, 26 - drop), 12), 4.2, "vn_heart2" if dead else "vn_flesh3", 3.2)
    # the plates: shell over flesh, hinged at the foot
    if not dead:
        for i in range(7):
            a = i * 2 * np.pi / 7 + np.pi / 14
            c, si = np.cos(a), np.sin(a)
            out = 24.0 + 7.0 * opened
            for w in np.linspace(-1, 1, 9):
                b = a + w * (0.40 - 0.10 * opened)
                cb, sb = np.cos(b), np.sin(b)
                tip = (6 + 26 * opened) * (1 + 0.18 * abs(w))
                high = (47 - 19 * opened) * (1 - 0.20 * abs(w) ** 2)
                tube(m, curve((out * cb, out * 0.86 * sb, 1), ((out + 8 + 7 * opened) * cb, (out + 8 + 7 * opened) * 0.86 * sb, 30 - 12 * opened), (tip * cb, tip * 0.86 * sb, high), 11), 2.2, "vn_shell", 1.2)
            tube(m, curve(((out + 1.4) * c, (out + 1.4) * 0.86 * si, 1), ((out + 10 + 7 * opened) * c, (out + 10 + 7 * opened) * 0.86 * si, 30 - 12 * opened), ((7 + 27 * opened) * c, (7 + 27 * opened) * 0.86 * si, 48.6 - 19 * opened), 11), 1.4, "vn_bone2", 0.6)
        scales(m, m.g == M["vn_shell"], np.arctan2(Y, X) * 24, Z * 1.05, 5.4, 246)
    else:
        for i in range(7):
            a = i * 2 * np.pi / 7 + np.pi / 14
            c, si = np.cos(a), np.sin(a)
            tube(m, curve((24 * c, 21 * si, 1), (35 * c, 30 * si, 9), (36.5 * c, 32 * si, 2)), 3.4, "vn_shell2", 1.6)
    return m


MODELS["vx_vn_heart_shut"] = lambda: heart(0.0)
MODELS["vx_vn_heart_half"] = lambda: heart(0.5, 0.4)
MODELS["vx_vn_heart_a"] = lambda: heart(1.0, 0.0)
MODELS["vx_vn_heart_b"] = lambda: heart(1.0, 1.0)
MODELS["vx_vn_heart_dead"] = lambda: heart(1.0, 0.0, True)


def artery(cut):
    """A knot of vessel that stands out of the floor by the heart."""
    m = new(24, 24, 30)
    X, Y, Z = grid(m)
    n = noise(m, 5, 250)
    m.fill((X / 10) ** 2 + (Y / 9) ** 2 + (Z / 5) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    flesh(m, 251, 5, 1.6)
    if not cut:
        tube(m, curve((-3, 6, 1), (-7, 3, 18), (0, -1, 23)), 3.0, "vn_heart", 3.6)
        tube(m, curve((0, -1, 23), (8, -4, 21), (5, 4, 1)), 3.6, "vn_heart", 3.0)
        v = np.abs(noise(m, 6, 253) - 0.5)
        m.fill((m.g == M["vn_heart"]) & (v < 0.09), "vn_heart3")
        m.fill((m.g == M["vn_heart"]) & (v > 0.30), "vn_heart2")
        blob(m, (0, -1.4, 22), (5, 4.6, 4.4), "vn_heart3")
        blob(m, (0, -3.8, 22.6), (2.6, 2.6, 2.4), "vn_vein")
    else:
        tube(m, curve((-3, 6, 1), (-6, 4, 9), (-6, 0, 12)), 3.0, "vn_heart2", 2.6)
        tube(m, curve((5, 4, 1), (8, 2, 7), (9, -2, 8)), 3.0, "vn_heart2", 2.4)
        blob(m, (-6, -1.2, 12.4), (2, 1.8, 2), "vn_deep")
        blob(m, (9, -3, 8.4), (2, 1.6, 2), "vn_deep")
        m.fill((Z < 1) & ((X / 11.5) ** 2 + (Y / 11) ** 2 + (n - 0.5) < 0.95) & (m.g == 0), "vn_heart2")
    return m


MODELS["vx_vn_artery"] = lambda: artery(False)
MODELS["vx_vn_artery_cut"] = lambda: artery(True)


# ------------------------------------------------------- things to stand behind


def pillar(k):
    """Floor to roof, if there were a roof: strands wound round each other."""
    m = new(30, 28, 48)
    X, Y, Z = grid(m)
    n = noise(m, 7, 260 + k)
    for i in range(5):
        a0 = i * 1.257 + k
        pts = []
        for z in np.linspace(0, 45, 14):
            w = 5.4 + 7.0 * (1 - np.clip(z / 14.0, 0, 1)) ** 2 + 3.5 * np.clip((z - 34) / 11, 0, 1) ** 2
            a = a0 + z * 0.045 * (1 if k == 0 else -1)
            pts.append((w * np.cos(a), w * np.sin(a) * 0.9, z))
        tube(m, pts, 3.4 if i % 2 == 0 else 2.7, "vn_flesh" if i % 2 == 0 else "vn_shell", 3.0 if i % 2 == 0 else 2.2)
    flesh(m, 262 + k, 6, 1.5)
    scales(m, m.g == M["vn_shell"], np.arctan2(Y, X) * 8, Z, 4.4, 264)
    m.fill((Z < 6) & ((X / 13.5) ** 2 + (Y / 12) ** 2 + (Z / 6) ** 2 + (n - 0.5) * 0.6 < 1) & (m.g == 0), "vn_flesh2")
    return m


also("pillar", pillar, 2)


def heap(k):
    """A hump of shell, waist high."""
    m = new(38, 24, 18)
    X, Y, Z = grid(m)
    n = noise(m, 7, 270 + k)
    bumps = [((-7, 0, 0), (10, 9, 13)), ((7, 1, 0), (10.5, 9, 11.5))] if k == 0 else [((0, 0, 0), (12, 9, 14.5)), ((-11, -1, 0), (7, 7, 8)), ((12, 0, 0), (6, 6, 7))]
    for i, (c, r) in enumerate(bumps):
        blob(m, c, r, "vn_shell", 0.25, 272 + i)
    scales(m, m.g > 0, X, Z * 1.1 - Y * 0.6 + 30, 5.0, 274 + k)
    m.fill((Z < 3) & ((X / 18) ** 2 + (Y / 11) ** 2 + (n - 0.5) * 0.4 < 1) & (m.g == 0), "vn_flesh")
    flesh(m, 276, 5)
    for x in ((-9, 4) if k == 0 else (-2, 3, 12)):
        tube(m, curve((x, 1, 9), (x, 3, 14), (x + 1, 6, 17)), 1.2, "vn_bone2", 0.5)
    return m


also("heap", heap, 2)


@model("polyp")
def polyp():
    m = new(28, 22, 22)
    X, Y, Z = grid(m)
    n = noise(m, 5, 280)
    m.fill((X / 13) ** 2 + (Y / 10) ** 2 + (Z / 4) ** 2 + (n - 0.5) * 0.5 < 1, "vn_flesh")
    for i, (x, y, r, h) in enumerate(((-6, 2, 4.2, 14), (1, 3.5, 4.8, 17), (7, 1, 3.8, 12), (-2, -4, 3.4, 9), (5.5, -5, 2.8, 7))):
        cyl(m, (x, y, h * 0.4), r * 0.75, h * 0.8, "z", "vn_flesh")
        blob(m, (x, y, h * 0.8), (r, r, r * 0.8), "vn_flesh")
        blob(m, (x, y, h * 0.8 + r * 0.7), (r * 0.62, r * 0.62, r * 0.6), "vn_deep")
        blob(m, (x, y, h * 0.8 + r * 0.45), (r * 0.4, r * 0.4, r * 0.4), "vn_vein2")
    return flesh(m, 283, 5, 1.0)


def husk(k):
    """What somebody grew out of: an empty shell, split down the back."""
    m = new(28, 20, 16)
    X, Y, Z = grid(m)
    blob(m, (0, 0, 4), (12.5, 7.6, 9), "vn_tendon2", 0.3, 290 + k)
    blob(m, (0, 0, 5), (10.8, 6.0, 8), 0, 0.3, 290 + k)
    m.fill((np.abs(Y + 1) < 2.4 + 1.4 * np.sin(X * 0.4 + k)) & (Z > 5), 0)
    m.fill((m.g > 0) & (np.mod(X + k, 4.4) < 1.1), "vn_edge")
    m.fill((m.g > 0) & (noise(m, 4, 292) > 0.62), "vn_bone2")
    for i, s in enumerate((-1, 1, -1, 1)):
        x = -7 + i * 4.6
        tube(m, curve((x, 5 * s, 4), (x + 2, 9 * s, 8), (x + 1, 9.4 * s, 0.6)), 0.8, "vn_tendon2", 0.5)
    return m


also("husk", husk, 2)


@model("bones")
def bones():
    m = new(28, 20, 10)
    rnd = random.Random(301)
    for i in range(16):
        a = rnd.uniform(0, np.pi)
        x, y, z, l = rnd.uniform(-8, 8), rnd.uniform(-5, 5), rnd.uniform(0.8, 4), rnd.uniform(3, 6)
        p, q = (x - l * np.cos(a), y - l * np.sin(a) * 0.7, z), (x + l * np.cos(a), y + l * np.sin(a) * 0.7, z + rnd.uniform(-0.5, 1))
        c = "vn_bone" if i % 3 else "vn_bone2"
        m.bar(p, q, 0.7, c)
        m.dot(*p, c, 1.1)
        m.dot(*q, c, 1.1)
    blob(m, (3, -3, 4), (3.2, 3, 2.8), "vn_bone")
    for s in (-1, 1):
        m.dot(3 + 1.3 * s, -5.6, 4.2, "vn_deep", 0.9)
    return m


# -------------------------------------------------------------------- lights


def stalk(k, bulb="vn_vein", rim="vn_vein2"):
    m = new(20, 18, 40)
    X, Y, Z = grid(m)
    blob(m, (0, 0, 0), (7, 6, 4), "vn_flesh", 0.4, 310 + k)
    st = [((0, 1, 1), (-4, 2, 20), (2, 0, 33), 3.6), ((2, -1, 1), (7, -2, 12), (6, -2, 20), 2.7)] if k == 0 else [((0, 1, 1), (4, 2, 16), (-2, 0, 28), 3.4), ((-2, 0, 1), (-7, 0, 10), (-6, -1, 17), 2.5), ((2, -1, 1), (6, -2, 6), (6, -3, 11), 2.0)]
    for a, b, c, r in st:
        tube(m, curve(a, b, c), 1.3, "vn_shell2", 0.9)
        blob(m, (c[0], c[1], c[2] + r * 0.4), (r, r, r * 1.2), rim)
        blob(m, (c[0], c[1] - 0.6, c[2] + r * 0.3), (r * 0.72, r * 0.8, r * 0.95), bulb)
        for i in range(4):                                       # fingers that hold the bulb
            q = i * np.pi / 2 + 0.6
            tube(m, curve((c[0], c[1], c[2] - r), (c[0] + r * 1.5 * np.cos(q), c[1] + r * 1.5 * np.sin(q), c[2]), (c[0] + r * 0.5 * np.cos(q), c[1] + r * 0.5 * np.sin(q), c[2] + r * 1.7)), 0.6, "vn_shell2", 0.4)
    return flesh(m, 312, 4)


also("stalk", stalk, 2)
MODELS["vx_vn_stalk_amber"] = lambda: stalk(1, "vn_yolk", "vn_resin")
MODELS["vx_vn_stalk_violet"] = lambda: stalk(0, "vn_vat2", "vn_vat")


# ---------------------------------------------------------- over the floor


def creep(k):
    """Vessels under the skin, branching."""
    m = new(60, 36, 4)
    rnd = random.Random(320 + k)

    def grow(p, a, r, n):
        for _ in range(n):
            a += rnd.uniform(-0.35, 0.35)
            q = (p[0] + 3.2 * np.cos(a), p[1] + 2.4 * np.sin(a), 0.4)
            m.bar(p, q, r, "vn_flesh3" if r > 0.9 else "vn_vein2")
            if r > 0.9:
                m.bar((p[0], p[1], p[2] + 0.8), (q[0], q[1], q[2] + 0.8), 0.45, "vn_vein2" if k != 1 else "vn_ridge")
            p = q
            r = max(0.55, r * 0.965)
            if rnd.random() < 0.2 and r > 0.7:
                grow(p, a + rnd.choice((-0.8, 0.8)), r * 0.7, n // 2)
    grow((-28, rnd.uniform(-6, 6), 0.4), 0, 1.9, 19)
    return m


also("vein", creep, 3)


def slime(k):
    m = new(30, 22, 2)
    X, Y, Z = grid(m)
    n = noise(m, 7, 330 + k)
    d = (X / 13) ** 2 + (Y / 9) ** 2 + (n - 0.5) * 1.5
    m.fill((Z < 1) & (d < 0.8), "vn_slime")
    m.fill((Z < 0.5) & (d < 0.95) & (m.g == 0), "vn_flesh2")
    m.fill((Z < 1) & (d < 0.25), "vn_acid" if k else "vn_slime")
    return m


also("slime", slime, 2)


def patch(k):
    """Shell coming up through the floor."""
    m = new(44, 32, 4)
    X, Y, Z = grid(m)
    n = noise(m, 9, 340 + k)
    d = (X / 20) ** 2 + (Y / 14) ** 2 + (n - 0.5) * 1.0
    on = (Z < 1.0 + 1.6 * np.clip(1 - d, 0, 1)) & (d < 0.85)
    scales(m, on, X * 0.9 + Y * 0.3, Y * 0.9 - X * 0.3 + 60, 6.0, 342)
    return m


also("scales", patch, 2)


# --------------------------------------------------------- what people left


def sensor(on):
    m = new(16, 16, 26)
    for i in range(3):
        a = i * 2.094 + 0.5
        m.bar((0, 0, 12), (6.5 * np.cos(a), 6.5 * np.sin(a), 0.6), 0.6, "steel2")
        m.dot(6.5 * np.cos(a), 6.5 * np.sin(a), 0.8, "dark", 1.0)
    m.block(-3, -2.6, 11, 3, 2.6, 17, "opt_yellow2" if "opt_yellow2" in M else "ochre2", 1)
    m.box(-2, -3.1, 12.4, 2, -2.4, 15.6, "neon_cyan2" if on else "dark")
    if on:
        m.box(-1.4, -3.4, 13.4, 1.4, -2.8, 14.2, "cyan")
    m.bar((0, 0, 17), (0, 0, 22), 0.6, "steel")
    m.dot(0, 0, 23, "lamp_green" if on else "lamp_red", 1.3)
    return m


MODELS["vx_vn_sensor"] = lambda: sensor(False)
MODELS["vx_vn_sensor_on"] = lambda: sensor(True)


@model("rib")
def rib():
    """A frame of the ship that crashed here, long ago."""
    m = new(48, 14, 48)
    tube(m, curve((-20, 0, 0), (-22, 0, 44), (6, 0, 45), 16), 2.6, "gunmetal2", 2.2)
    tube(m, curve((-17, 0, 0), (-18.6, 0, 40), (6, 0, 41.4), 16), 1.0, "steel2", 0.8)
    X, Y, Z = grid(m)
    n = noise(m, 6, 351)
    m.fill((m.g > 0) & (n > 0.62), "rusty")
    blob(m, (-20, 0, 2), (6.4, 6, 8), "vn_flesh", 0.5, 352)
    tube(m, curve((-22, -2, 6), (-24, -3, 22), (-14, -2, 38)), 1.6, "vn_flesh3", 0.7)
    return flesh(m, 353, 5)


def plate(k):
    m = new(40, 26, 20)
    X, Y, Z = grid(m)
    n = noise(m, 7, 360 + k)
    # a torn piece of hull, leaning
    s = 0.5 if k == 0 else -0.3
    on = (np.abs(Z - 7 - X * s * 0.5 - Y * 0.35) < 1.3) & (np.abs(X) < 17 - (n - 0.5) * 8) & (np.abs(Y) < 10 - (n - 0.5) * 6) & (Z > 0.2)
    m.fill(on, "gunmetal")
    m.fill(on & ((np.abs(np.mod(X, 8) - 4) < 0.5) | (np.abs(np.mod(Y, 8) - 4) < 0.5)), "gunmetal2")
    m.fill(on & (n > 0.6), "rusty")
    if k == 0:
        m.fill(on & (np.abs(Y - 3) < 1.4), "ochre2")
    m.fill((Z < 5) & ((X / 16) ** 2 + (Y / 10) ** 2 + (Z / 5) ** 2 + (n - 0.5) * 0.8 < 1) & (m.g == 0), "vn_flesh")
    for x in (-9, 2, 10):
        tube(m, curve((x, 9, 0.5), (x + 2, 2, 16 + x * s * 0.5), (x - 1, -10, 0.5)), 1.3, "vn_flesh3", 0.9)
    return flesh(m, 364 + k, 5)


also("plate", plate, 2)


@model("crate")
def crate():
    m = new(26, 20, 16)
    m.block(-9, -6, 0, 9, 6, 11, "gunmetal", 1, "gunmetal2")
    m.box(-9.2, -6.2, 4, 9.2, 6.2, 5.4, "ochre2")
    m.box(-2, -6.6, 6, 2, -6, 9, "steel2")
    for x in (-9.2, -4.4, 3.4, 8.2):                                # its straps
        m.box(x, -6.4, 0, x + 1, 6.4, 11.4, "steel2")
    m.box(-9.4, -0.6, 10.6, 9.4, 0.6, 11.8, "gunmetal2")
    X, Y, Z = grid(m)
    n = noise(m, 3, 371)
    m.fill((m.g > 0) & (n > 0.7), "rusty")
    m.fill(((X - 6) / 7) ** 2 + ((Y - 2) / 8) ** 2 + ((Z - 5) / 9) ** 2 + (n - 0.5) * 0.7 < 0.9, "vn_flesh")
    return flesh(m, 373, 5)


@model("cut")
def cut_():
    """The collar your ship left round the hole: a ring with a soft lamp to it."""
    m = new(52, 48, 40)
    X, Y, Z = grid(m)
    n = noise(m, 6, 380)
    d = np.hypot(X, (Z - 17) * 1.05)
    ring = (d > 13.6) & (d < 18.4) & (np.abs(Y - 14) < 4) & (Z < 37)
    m.fill(ring, "gunmetal")
    a = np.arctan2(Z - 17, X)
    m.fill(ring & (np.mod(a * 8 / np.pi, 1) < 0.5) & (d > 16.8), "opt_yellow2")
    m.fill(ring & (np.abs(d - 14.6) < 0.6) & (Y < 11), "lamp_amber")
    m.fill((d <= 13.6) & (np.abs(Y - 16) < 1.6), "dark")
    m.fill((d <= 13.6) & (np.abs(Y - 14.2) < 0.4) & (np.mod(X, 9) < 1), "gunmetal2")
    m.fill((d <= 20.5 + (n - 0.5) * 7) & (d > 17.4) & (np.abs(Y - 15.5) < 4.5) & (m.g == 0), "vn_char")
    m.fill((d <= 23.5 + (n - 0.5) * 7) & (d > 18.4) & (np.abs(Y - 17) < 5) & (m.g == 0), "vn_flesh")
    # a ramp into the chamber
    m.box(-10, -14, 0, 10, 12, 1.2, "steel2")
    for y in np.arange(-13, 12, 3):
        m.box(-9, y, 1, 9, y + 1.2, 1.8, "gunmetal")
    return flesh(m, 383, 5)


# ---------------------------------------------------------------- from space


def squeeze(m, k):
    """The same model at k times the size, nearest voxel."""
    nx, ny, nz = (int(v * k) // 4 * 4 for v in m.g.shape)
    ix, iy, iz = (np.minimum((np.arange(n) / k).astype(int), v - 1) for n, v in zip((nx, ny, nz), m.g.shape))
    out = new(nx // 2, ny // 2, nz // 2)
    out.g[:nx, :ny, :nz] = m.g[np.ix_(ix, iy, iz)]
    return out


@model("nest")
def nest():
    """A knot of black shell with an old freighter still sticking out of it."""
    m = new(200, 168, 92)
    X, Y, Z = grid(m)
    n = noise(m, 22, 400)
    f = noise(m, 9, 401)
    lumps = [((-10, 6, 40), (52, 44, 30)), ((40, -8, 42), (40, 38, 32)), ((-52, -14, 38), (32, 28, 22)), ((8, 40, 36), (40, 30, 22)), ((70, 24, 36), (22, 24, 18)), ((-6, -44, 34), (34, 24, 20)), ((-60, 30, 34), (22, 20, 16))]
    best = np.full(m.g.shape, 9.0)
    for c, r in lumps:
        best = np.minimum(best, ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2)
    d = best + (n - 0.5) * 0.55 + (f - 0.5) * 0.16
    on = d < 1
    a = np.arctan2(Y, X)
    scales(m, on, a * 62, np.hypot(X, Y) * 0.9 + Z * 0.6, 9.0, 402)
    m.fill(on & (n < 0.40), "vn_flesh2")
    m.fill(on & (n < 0.36), "vn_flesh")
    m.fill(on & (n < 0.32) & (f > 0.5), "vn_flesh3")
    m.fill(on & (np.abs(noise(m, 16, 404) - 0.5) < 0.018) & (n < 0.52), "vn_vein")
    # windows in it, if they are windows: amber over the eggs, green, violet, and the heart
    top = m.heights() * 0.5
    for x, y, r, c in ((-50, -14, 7, "vn_yolk"), (-20, 30, 7, "vn_yolk"), (-14, 2, 9, "vn_acid"), (30, 30, 7, "vn_vat2"), (44, -8, 12, "vn_vein"), (4, -42, 6, "vn_yolk")):
        i, j = int((x + 100) * 2), int((y + 84) * 2)
        z = top[i, j]
        blob(m, (x, y, z), (r * 1.6, r * 1.5, 4), "vn_shell2", 0.4, 405)
        blob(m, (x, y, z + 2), (r, r * 0.9, 4), "vn_deep")
        blob(m, (x, y, z + 2), (r * 0.8, r * 0.7, 6), c, 0.5, 406)
    rnd = random.Random(407)
    for i in range(17):                                          # spines
        q = i * 0.37 * 2 + rnd.uniform(-0.1, 0.1)
        r = 1.0
        while r < 95 and d[int(np.clip((r * np.cos(q) + 100) * 2, 0, 399)), int(np.clip((r * 0.84 * np.sin(q) + 84) * 2, 0, 335)), 76] < 1.05:
            r += 2
        l = rnd.uniform(14, 26)
        p0 = ((r - 8) * np.cos(q), (r - 8) * 0.84 * np.sin(q), 36)
        p2 = (min(98, r + l) * np.cos(q + 0.12), min(98, r + l) * 0.82 * np.sin(q + 0.12), rnd.uniform(44, 74))
        tube(m, curve(p0, ((r + l * 0.6) * np.cos(q), (r + l * 0.6) * 0.84 * np.sin(q), 34), p2, 10), 3.8, "vn_shell2", 0.9)
        tube(m, curve(p0, ((r + l * 0.6) * np.cos(q), (r + l * 0.6) * 0.84 * np.sin(q), 34), p2, 10)[5:], 2.4, "vn_bone", 0.9)
    # the freighter: bow in the nest, stern in the open
    m.bar((60, -40, 34), (92, -66, 28), 9.5, "gunmetal")
    m.bar((62, -42, 40), (90, -65, 34), 6, "gunmetal2")
    for t in np.linspace(0.1, 0.9, 5):
        x, y = 60 + 32 * t, -40 - 26 * t
        m.bar((x - 5, y - 6, 34 - 6 * t), (x + 5, y + 6, 34 - 6 * t), 10.4 - 0.5, "rusty" if int(t * 10) % 3 == 0 else "gunmetal2")
    for s in (-1, 1):
        cyl(m, (90 + 3 * s, -65 - 4 * s, 28), 4.5, 9, "x", "opt_iron")
    tube(m, curve((56, -30, 44), (76, -44, 52), (82, -62, 34)), 3.0, "vn_flesh3", 1.6)
    tube(m, curve((50, -40, 40), (66, -58, 46), (78, -62, 30)), 3.0, "vn_flesh", 1.6)
    # no more than 16,384 pixels of layers side by side: a graphics card takes no wider
    return coarse(squeeze(m, 0.86))


@model("shell")
def shell():
    """The second nest: one long swelling wound twice round its heart, highest
    in the middle, with a freighter's bow caught in the outermost turn."""
    m = new(200, 168, 92)
    X, Y, Z = grid(m)
    n = noise(m, 22, 420)
    f = noise(m, 9, 421)
    # the turns of it: angle, how far out, how thick
    best = ((X / 30) ** 2 + (Y / 26) ** 2 + ((Z - 46) / 34) ** 2)
    rnd = random.Random(427)
    for i in range(62):
        q = -0.55 - i * 0.2
        u = i / 61.0
        r = 78 - 46 * u
        w = 15.0 + 3.0 * np.sin(i * 1.7) - 2.0 * u
        c = (r * np.cos(q), r * 0.84 * np.sin(q), 33 + 15 * u)
        best = np.minimum(best, ((X - c[0]) / w) ** 2 + ((Y - c[1]) / w) ** 2 + ((Z - c[2]) / (w * 1.05)) ** 2)
    d = best + (n - 0.5) * 0.5 + (f - 0.5) * 0.16
    on = d < 1
    a = np.arctan2(Y, X)
    scales(m, on, a * 62, np.hypot(X, Y) * 0.9 + Z * 0.6, 9.0, 422)
    m.fill(on & (n < 0.40), "vn_flesh2")
    m.fill(on & (n < 0.36), "vn_flesh")
    m.fill(on & (n < 0.32) & (f > 0.5), "vn_flesh3")
    m.fill(on & (np.abs(noise(m, 16, 424) - 0.5) < 0.018) & (n < 0.52), "vn_vein")
    top = m.heights() * 0.5
    for x, y, r, c in ((-56, -32, 6, "vn_yolk"), (-40, 6, 6, "vn_yolk"), (-48, 46, 8, "vn_acid"), (2, 46, 7, "vn_vat2"), (0, 4, 12, "vn_vein"), (37, -31, 6, "vn_yolk")):
        z = top[int((x + 100) * 2), int((y + 84) * 2)]
        blob(m, (x, y, z), (r * 1.6, r * 1.5, 4), "vn_shell2", 0.4, 425)
        blob(m, (x, y, z + 2), (r, r * 0.9, 4), "vn_deep")
        blob(m, (x, y, z + 2), (r * 0.8, r * 0.7, 6), c, 0.5, 426)
    for i in range(19):                                          # spines, all leaning the way it winds
        q = i * 0.33 + rnd.uniform(-0.1, 0.1)
        r = 96.0
        while r > 40 and d[int(np.clip((r * np.cos(q) + 100) * 2, 0, 399)), int(np.clip((r * 0.84 * np.sin(q) + 84) * 2, 0, 335)), 68] > 1.0:
            r -= 2
        l = rnd.uniform(12, 22)
        p0 = ((r - 6) * np.cos(q), (r - 6) * 0.84 * np.sin(q), 34)
        p1 = (min(97, r + l * 0.6) * np.cos(q - 0.06), min(97, r + l * 0.6) * 0.84 * np.sin(q - 0.06), 32)
        p2 = (min(97, r + l) * np.cos(q - 0.24), min(97, r + l) * 0.83 * np.sin(q - 0.24), rnd.uniform(42, 68))
        tube(m, curve(p0, p1, p2, 10), 3.6, "vn_shell2", 0.9)
        tube(m, curve(p0, p1, p2, 10)[5:], 2.3, "vn_bone", 0.9)
    # the freighter: bow in the outer turn, stern in the open
    m.bar((52, 42, 36), (86, 66, 30), 9.0, "gunmetal")
    m.bar((54, 44, 42), (84, 65, 36), 5.6, "gunmetal2")
    for t in np.linspace(0.1, 0.9, 5):
        x, y = 52 + 34 * t, 42 + 24 * t
        m.bar((x - 5, y + 6, 36 - 6 * t), (x + 5, y - 6, 36 - 6 * t), 9.4, "rusty" if int(t * 10) % 3 == 0 else "gunmetal2")
    for s in (-1, 1):
        cyl(m, (85 + 3 * s, 65 + 4 * s, 30), 4.5, 9, "x", "opt_iron")
    tube(m, curve((48, 34, 46), (68, 46, 54), (76, 62, 36)), 3.0, "vn_flesh3", 1.6)
    tube(m, curve((42, 44, 42), (60, 62, 48), (74, 64, 32)), 3.0, "vn_flesh", 1.6)
    return coarse(squeeze(m, 0.86))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith("vx_vn_" + w) or n.startswith(w) for w in want):
            m = MODELS[n]()
            m.book = "nest"
            m.export(n, **({} if n.endswith(("_nest", "_shell")) else {"blend": False, "preview": not fast}))
            print("built", n)


if __name__ == "__main__":
    main()
