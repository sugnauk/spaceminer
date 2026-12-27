"""Inside the Vharr's own places: their stations, motherships and war bases
(stations/hive_look.gd puts these in place of the hall kit every other station
wears). Grown, not built: black shell, wax comb with warm light behind it,
bone, a red vein here and there. It shares flesh, shell and wax with the nest
(vharr_nest.py) and the prison (vharr_larder.py), book "nest".

    python3 art/voxel/pipeline/hive_halls.py [name ...] [--fast]     then import in Godot

| Model (vx_hh_*) | What |
|---|---|
| wall, _v2 .. _v8, wall_eye, wall_door | a room's back wall, 24 high: comb, pores, a lamp of wax, tendons, scent glands, a heart line, a clutch, a shut eye; a window; a muscle door |
| drop, _v2 .. _v4 | the front of a deck you look at from below |
| front, side, rail, rail_side, kerb | the low edges of a floor |
| street_00 .. _33, hide_*, deck_* | floors, four tiles by four, that join up: resin in cells, worn hide, a harbour's ribs |
| shop, _v2, stage, riser, trench, trench_v2 | the floor of a shop, its step and the grate before it |
| steps | a flight two tiles wide |
| column, trough, festoon, drape, drape_v2, drape_v3 | dressing |
| cell, _v2 .. _v6, dome, _v2 .. _v5, brow | the burrows: a storey of them, their roof and its edge |
| mouth, mouth_low, part, part_low, ledge, hang, back_bar | a shop's front, the walls beside its counter, what hangs over it |
| bench, stool, table, feeder, pantry, stall, cart, growth, _v2, frond, board, eye_screen, pillar | what stands about |
| counter, long_counter, bar | where a keeper stands |
| hull, _v2 .. _v4 | shell plates that lie round a deck |

SKINS: the fittings that hold goods keep their size and the places of their
goods, and are overgrown: vx_hh_<name> from vx_<name>.
"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import finer as V  # noqa: E402
from prison_ship import flat, grid  # noqa: E402
from vharr_larder import hexes  # noqa: E402
from vharr_nest import M, _wrap, blob, curve, flesh, new, noise, scales, tube  # noqa: E402

MODELS = {}


def model(name):
    def put(fn):
        MODELS["vx_hh_" + name] = fn
        return fn
    return put


def also(name, fn, n):
    for k in range(n):
        MODELS["vx_hh_" + name + ("" if k == 0 else "_v%d" % (k + 1))] = (lambda k=k: fn(k))


# ------------------------------------------------------------------ helpers


def loop(m, scale, seed, period=16.0):
    """Smooth noise that is the same at x and x + period, so that a row of
    pieces is one long wall."""
    X, Y, Z = grid(m)
    rng = np.random.default_rng(seed)
    out = np.zeros(m.g.shape)
    for f in range(1, 5):
        for _ in range(2):
            a, b, p = rng.uniform(-1, 1) / scale * 6, rng.uniform(-1, 1) / scale * 6, rng.uniform(0, 6.3)
            out += np.sin(X * 2 * np.pi * f / period + Y * a + Z * b + p) / f
    return np.clip(0.5 + out / 6.5, 0, 1)


def mid(m, x0=0.0, w=8.0):
    """1 in the middle of a piece, 0 at the ends it shares with its neighbours."""
    X = grid(m)[0]
    return np.cos(np.clip((X - x0) / w, -1, 1) * np.pi / 2) ** 2


def lit(m, *pts):
    for x, y in pts:
        m.anchor("lights", x, y)
    return m


# -------------------------------------------------------------------- walls


def _wall(kind=0, top=24.0, comb=True):
    m = new(16, 13, top + 4)
    X, Y, Z = grid(m)
    n = loop(m, 9, 11)
    n2 = loop(m, 4, 12)
    w = mid(m)
    u = Z / top
    # a root that spreads over the floor, a hollow, and a brow that leans out
    face = -1.2 - 4.4 * np.clip(1 - u * 4.2, 0, 1) ** 1.6 + 2.6 * np.sin(np.clip((u - 0.1) / 0.7, 0, 1) * np.pi) - 3.0 * np.clip((u - 0.70) / 0.3, 0, 1) ** 0.8
    face = face + (n - 0.5) * 1.6
    crest = top + (n - 0.5) * 2.0 + (loop(m, 40, 15) - 0.5) * 2.0
    body = (Y > face) & (Y < 5.6) & (Z < crest)
    m.fill(body, "vn_shell")
    m.fill(body & (n2 > 0.56), "vn_shell2")
    # the comb: wax cells set into the hollow, some with light behind them
    if comb:
        d, who = hexes(X + 8.0, Z + 1.6, 8.0, 6.6)
        row = np.floor_divide(who + 400, 977)
        r = np.random.default_rng(9).random((9, 2))[np.mod(row, 9), np.mod(who - row * 977, 2)]          # the same cell at both ends
        band = body & (u > 0.24) & (u < 0.74)
        skin = band & (Y < face + 2.0)
        m.fill(skin, "vn_resin2")
        m.fill(skin & (d > 0.80), "vn_resin")
        cup = skin & (d < 0.76)
        m.fill(cup & (Y < face + 1.5), 0)
        deep = band & (d < 0.76) & (Y >= face + 1.5) & (Y < face + 2.6)
        m.fill(deep, "vn_deep")
        m.fill(deep & (r > 0.40), "vn_resin2")
        m.fill(deep & (r > 0.66), "vn_resin3")
        m.fill(deep & (r > 0.90), "vn_yolk")
        # its edge is not a straight line
        lipz = np.abs(u - 0.245) < 0.035 + 0.03 * n2
        m.fill(body & lipz & (Y < face + 1.2), "vn_edge")
    # the brow: overlapping plates, a worn rim, red between them
    brow = body & (u > 0.74 + (n - 0.5) * 0.06)
    a = np.mod(X / 5.3333 + 0.5, 1.0) - 0.5
    arch = Z - top * 0.755 + 3.2 * np.abs(a) ** 1.5 * 3
    m.fill(brow & (arch < 1.0) & (Y < face + 1.4), "vn_rim")
    m.fill(brow & (arch >= 1.0) & (arch < 2.2) & (Y < face + 1.2), "vn_edge")
    up = body & (Z > crest - 1.2)
    m.fill(up & (n2 > 0.4), "vn_shell2")
    m.fill(up & (np.abs(Y - 0.5 - (n - 0.5) * 3) < 0.5), "vn_edge")
    # the foot
    foot = body & (u < 0.22)
    m.fill(foot & (n2 > 0.5), "vn_flesh2")
    m.fill(foot & (n2 > 0.66), "vn_flesh")
    m.fill(foot & (np.abs(Z - 3.4 - (n - 0.5) * 3) < 0.3) & (Y < face + 1) & (n2 > 0.5), "vn_rim")
    if kind == 1:                                               # pores, breathing
        for x, z, r in ((-3.4, 13, 2.1), (1.2, 16, 1.5), (3.6, 11, 1.8)):
            blob(m, (x, 0.6, z), (r + 1.1, 2.4, r + 1.1), "vn_flesh3")
            blob(m, (x, -1.0, z), (r, 1.9, r), "vn_deep")
            blob(m, (x, 0.2, z), (r * 0.55, 1.2, r * 0.55), "vn_vein")
    elif kind == 2:                                             # a lamp: one fat cell of wax
        blob(m, (0, 0.8, 13), (5.6, 3.6, 6.6), "vn_resin2", 0.2, 5)
        blob(m, (0, -0.8, 13), (4.4, 3.6, 5.4), "vn_resin3", 0.15, 6)
        blob(m, (0, -2.6, 12.6), (2.8, 2.4, 3.6), "vn_yolk", 0.1, 7)
        for s in (-1, 1):
            tube(m, curve((s * 3, -3, 4), (s * 7.2, -4.4, 12), (s * 2.4, -4.0, 20)), 0.9, "vn_bone2", 0.5)
    elif kind == 3:                                             # tendons
        for x, b in ((-4, 1), (-1.4, -1.6), (1.6, 1.2), (4, -1)):
            tube(m, curve((x, -4.4, 0.6), (x + b, 0.2, 12), (x - b, -4.0, 21)), 1.0, "vn_tendon2", 0.7)
            tube(m, curve((x + 0.3, -5.0, 0.8), (x + b, -0.5, 12), (x - b, -4.6, 21)), 0.45, "vn_tendon", 0.35)
    elif kind == 4:                                             # scent glands, which is how the Swarm puts up a sign
        for x, z, r in ((-3.6, 12, 2.7), (0.4, 15, 3.1), (3.8, 11, 2.5)):
            blob(m, (x, -0.8, z), (r, r, r * 1.25), "vn_heart2", 0.2, 8)
            blob(m, (x - 0.3, -1.9, z + 0.4), (r * 0.72, r * 0.8, r * 0.9), "vn_heart", 0.2, 9)
            m.dot(x, -1.9 - r * 0.72, z - 0.6, "vn_heart3", 0.8)
            tube(m, curve((x, -1, z + r), (x, -3, z + r + 3), (x * 0.6, -3, 21)), 0.6, "vn_flesh3")
    elif kind == 5:                                             # the line to the heart
        tube(m, curve((-8, -1.0, 9), (0, -4.2, 17), (8, -1.0, 9), 14), 2.0, "vn_flesh3")
        tube(m, curve((-8, -2.2, 9.6), (0, -5.6, 17.4), (8, -2.2, 9.6), 14), 0.6, "vn_vein")
        for s in (-1, 1):
            tube(m, curve((s * 4, -2.6, 12), (s * 5, -4, 6), (s * 3.4, -5, 1)), 1.0, "vn_flesh", 0.6)
    elif kind == 6:                                             # a small clutch in a hollow
        blob(m, (0, 0.4, 11), (6.2, 3.4, 5.6), "vn_deep")
        for x, z, r in ((-3.2, 8.6, 2.4), (0.8, 8.4, 2.6), (3.8, 9.6, 2.0), (-1.4, 12.2, 2.3), (2.0, 12.6, 2.0)):
            blob(m, (x, -1.0, z), (r, r, r * 1.2), "vn_egg2")
            blob(m, (x - 0.2, -1.7, z + 0.2), (r * 0.8, r * 0.8, r), "vn_egg")
    elif kind == 7:                                             # two ribs that stand proud
        for s in (-1, 1):
            tube(m, curve((s * 4.4, -5.4, 0), (s * 2.6, -0.4, 13), (s * 4.2, -5.0, 25)), 1.7, "vn_bone2", 1.0)
            tube(m, curve((s * 4.4, -6.0, 0.4), (s * 2.6, -1.3, 13), (s * 4.2, -5.9, 25)), 0.8, "vn_bone", 0.5)
    m.fill((Y > 5.6) | (Z < 0), 0)
    return m


def wall(k):
    return lit(_wall(k), (0, -3))


also("wall", wall, 8)


@model("wall_eye")
def wall_eye():
    """What they have for a window: a lens of thin wax over the dark outside."""
    m = _wall(0)
    X, Y, Z = grid(m)
    q = (X / 6.8) ** 2 + ((Z - 12.6) / 5.8) ** 2
    m.fill((q < 1.25) & (Y < 3) & (Y > -2.6 + q), "vn_shell2")
    m.fill((q < 1.25) & (q > 1.0) & (Y < 1) & (Y > -2.6 + q), "vn_bone2")
    m.fill((q < 1.0) & (Y < 1.4), 0)
    pane = (q < 1.0) & (Y > 1.4) & (Y < 2.5)
    m.fill(pane, "corv_navy2")
    m.fill(pane & (((X + 5) / 5) ** 2 + ((Z - 8) / 5) ** 2 < 1), "umbra_violet")
    rnd = random.Random(6)
    for _ in range(9):
        m.dot(rnd.uniform(-5, 5), 1.3, rnd.uniform(9, 17), "lamp_white", 0.4)
    for s in (-1, 1):                                           # what holds it
        tube(m, curve((s * 5.4, 0.6, 16.6), (s * 1.4, 0, 13), (s * 1.0, 0.6, 7.2)), 0.45, "vn_tendon2")
    return m


@model("wall_door")
def wall_door():
    m = _wall(7)
    X, Y, Z = grid(m)
    q = (X / 6.0) ** 2 + ((Z - 8.4) / 8.8) ** 2
    m.fill((q < 1.35) & (Y < 2) & (Y > -4.0), "vn_flesh3")
    m.fill((q < 1.0) & (Y < 0.4), 0)
    a = np.arctan2(Z - 8.4, X)
    leaf = (q < 1.0) & (Y > -0.6 - 1.4 * (1 - q)) & (Y < 2)
    m.fill(leaf, "vn_flesh")
    m.fill(leaf & (np.mod(a * 6 / np.pi + q * 1.4, 1.0) < 0.22), "vn_deep")
    m.fill(leaf & (np.mod(a * 6 / np.pi + q * 1.4, 1.0) > 0.7), "vn_ridge")
    m.fill((q < 0.05) & (Y > -2.6) & (Y < 1), "vn_vein")
    m.anchor("door", 0, -3)
    return lit(m, (0, -3))


def drop(k):
    """Ribs of shell with the dark between them, and pale roots."""
    m = _wall(0, 24.0, False)
    X, Y, Z = grid(m)
    n = loop(m, 7, 31)
    for x in (-8, -2.667, 2.667, 8):
        tube(m, curve((x, -4.6, 0), (x, 0.4, 11), (x, -4.2, 22)), 1.5, "vn_shell2", 1.1)
        tube(m, curve((x, -5.4, 0), (x, -0.8, 11), (x, -5.0, 22)), 0.5, "vn_edge", 0.4)
    if k % 2 == 1:
        for x, z in ((0, 9), (-5.3, 14)):
            blob(m, (x, 0.4, z), (1.9, 1.9, 2.7), "vn_resin3")
            blob(m, (x, -0.6, z), (1.1, 1.4, 1.7), "vn_yolk")
    if k >= 2:
        tube(m, curve((5, -3, 22), (3, -2, 12), (5.4, -5, 1)), 1.1, "vn_flesh3", 0.7)
        tube(m, curve((-1, -3, 22), (-3, -1, 14), (-5.4, -5, 2)), 0.8, "vn_flesh", 0.5)
    m.fill((n > 1.1), 0)
    return m


also("drop", drop, 4)


def _ridge(m, h=3.6):
    """A low lip of shell along x."""
    X, Y, Z = grid(m)
    n = loop(m, 9, 21)
    d = (Y / 2.7) ** 2 + (np.clip(Z, 0, 99) / (h + (n - 0.5) * 1.6)) ** 2
    on = d < 1
    m.fill(on, "vn_shell")
    m.fill(on & (loop(m, 4, 22) > 0.54), "vn_shell2")
    a = np.mod(X / 4.0, 1.0)
    m.fill(on & (a < 0.16) & (d > 0.5), "vn_edge")
    m.fill(on & (np.abs(Y + 1.9) < 0.5) & (Z < 1.2) & (n > 0.45), "vn_vein2")
    return m


def _turn(m):
    """The same piece along y."""
    o = new(m.g.shape[1] / 2, m.g.shape[0] / 2, m.g.shape[2] / 2)
    o.g[:] = np.rot90(m.g, 1, (0, 1))
    return o


@model("front")
def front():
    return _ridge(new(16, 6, 6))


@model("side")
def side():
    return _turn(front())


@model("rail")
def rail():
    m = new(16, 4, 9)
    for x in (-8, 0, 8):
        tube(m, curve((x, 0.4, 0), (x + 0.4, -1.3, 4), (x, 0.4, 7.4)), 1.0, "vn_bone2", 0.6)
        m.dot(x, 0.4, 7.4, "vn_bone", 0.8)
    m.sag((-8, 0.2, 6.6), (0, 0.2, 6.6), 0.7, 0.55, "vn_tendon2")
    m.sag((0, 0.2, 6.6), (8, 0.2, 6.6), 0.7, 0.55, "vn_tendon2")
    m.sag((-8, -0.4, 3.8), (0, -0.4, 3.8), 0.8, 0.4, "vn_flesh3")
    m.sag((0, -0.4, 3.8), (8, -0.4, 3.8), 0.8, 0.4, "vn_flesh3")
    return m


@model("rail_side")
def rail_side():
    return _turn(rail())


@model("kerb")
def kerb():
    """The step down from a district to the street, with a thread of light in it."""
    m = new(16, 5, 5)
    X, Y, Z = grid(m)
    n = loop(m, 8, 41)
    on = (Y > -1.6 + (n - 0.5) * 1.2) & (Y < 2.5) & (Z < 4.2 - 0.25 * (Y + 1.6) ** 2 * (Y < 0) + (n - 0.5))
    m.fill(on, "vn_shell")
    m.fill(on & (n > 0.55), "vn_shell2")
    m.fill(on & (Z > 3.4), "vn_edge")
    m.fill(on & (np.abs(Z - 1.6) < 0.5) & (Y < 0) & (loop(m, 5, 42) > 0.42), "vn_resin3")
    return m


# ------------------------------------------------------------------- floors

PER = 4
_SKINS = {}


def _skin(kind):
    n = 32 * PER
    x, y = np.meshgrid(np.arange(n) * 0.5, np.arange(n) * 0.5, indexing="ij")
    w1, w2, w3 = _wrap(n, 32, 71), _wrap(n, 9, 72), _wrap(n, 4.2, 73)
    c = np.full((n, n), M["vn_shell2"], np.uint8)
    h = np.full((n, n), 2)
    if kind == "street":                                        # resin poured in cells, walked dull
        d, who = hexes(x, y, 16.0, 16.0)
        r = np.random.default_rng(3).random((4, 4))[np.mod(np.floor_divide(who + 400, 977), 4), np.mod(who + 400 - np.floor_divide(who + 400, 977) * 977 - 400, 4)]
        c[(r > 0.55) ^ (w2 > 0.63)] = M["vn_shell"]
        c[(w3 > 0.66) & (d < 0.7)] = M["vn_edge"]
        c[d > 0.80] = M["vn_shell"]
        seam = d > 0.88 + 0.05 * w2
        c[seam] = M["vn_resin2"]
        c[seam & (w1 > 0.74)] = M["vn_resin"]
        h[seam] = 1
        h[(d < 0.62) & (w1 > 0.4)] = 3
    elif kind == "hide":                                        # worn hide over the floor of a hall: dark, soft, folded
        fold = 1.0 - np.abs(_wrap(n, 21, 74) - 0.5) * 2
        c[:] = M["vn_flesh2"]
        q = w3 * 0.45 + w2 * 0.55
        c[q > 0.64] = M["vn_flesh"]
        c[q < 0.42] = M["vn_deep"]
        h[fold > 0.93] = 3
        c[(fold > 0.95) & (w3 > 0.45)] = M["vn_flesh"]
        big = _wrap(n, 25, 75)                                  # shell grown through it, without a hard edge
        plate = big + (w3 - 0.5) * 0.10 > 0.60
        c[plate] = M["vn_shell"]
        c[plate & (w3 > 0.62)] = M["vn_shell2"]
        h[plate] = 3
        c[(np.abs(_wrap(n, 32, 76) - 0.5) < 0.008) & ~plate & (w2 > 0.5)] = M["vn_vein2"]
    else:                                                       # the harbour: ribs of shell close together, with grip in them
        row = np.mod(y + 1.6 * np.sin(x * 2 * np.pi / 32.0) + (w1 - 0.5) * 3, 8.0)
        c[row < 6.4] = M["vn_shell2"]
        c[(row < 6.4) & (w2 > 0.58)] = M["vn_shell"]
        c[(row > 5.6) & (row <= 6.4)] = M["vn_edge"]
        c[row > 6.4] = M["vn_deep"]
        h[row < 6.4] = 3
        h[row > 6.4] = 1
        c[(row > 6.9) & (row < 7.5) & (w1 > 0.62)] = M["vn_vein2"]
    return h, c


def floor(kind, i, j):
    if kind not in _SKINS:
        _SKINS[kind] = _skin(kind)
    h, c = _SKINS[kind]
    q = (slice(i * 32, i * 32 + 32), slice(j * 32, j * 32 + 32))
    m = flat(3)
    m.g[:, :, 0] = M["vn_deep"]
    for z in range(4):
        on = h[q] + 1 > z
        m.g[:, :, z][on] = c[q][on]
    return m


for _k in ("street", "hide", "deck"):
    for _i in range(PER):
        for _j in range(PER):
            MODELS["vx_hh_%s_%d%d" % (_k, _i, _j)] = lambda k=_k, i=_i, j=_j: floor(k, i, j)


def _slab(m, z1, seed, warm=True):
    """A shop's floor: wax, polished by feet, in small cells."""
    X, Y, Z = grid(m)
    d, who = hexes(X + 8, Y + 8, 16 / 3.0, 16 / 3.0 * 0.75)
    n = loop(m, 6, seed)
    on = Z < z1
    m.fill(on, "vn_shell")
    top = on & (Z > z1 - 1)
    m.fill(top, "vn_resin2" if warm else "vn_shell2")
    m.fill(top & (n > 0.56), "vn_slime" if warm else "vn_edge")
    m.fill(top & (d > 0.84), "vn_shell2")
    m.fill((Z > z1 - 0.5) & (d > 0.84), 0)
    return m


also("shop", lambda k: _slab(flat(4), 4 - k * 0, 51 + k), 2)


@model("stage")
def stage():
    return _slab(flat(4), 4, 53, False)


@model("riser")
def riser():
    return kerb()


def trench(k):
    """Before the door: a gap in the floor with something lit moving in it."""
    m = new(16, 16, 12)
    X, Y, Z = grid(m)
    n = loop(m, 6, 54 + k)
    m.fill(Z < 1, "vn_deep")
    m.fill((Z < 2 + n * 1.4) & (np.abs(Y + (n - 0.5) * 3) < 3.4), "vn_resin3")
    m.fill((Z < 2.6 + n) & (np.abs(Y + (n - 0.5) * 3) < 1.2), "vn_yolk")
    for x in (-5.33, 0, 5.33):
        tube(m, curve((x, -8, 11), (x + 0.8 - k, 0, 10.0), (x, 8, 11)), 1.0, "vn_bone2")
    m.fill((np.abs(Y) > 6.6) & (Z < 11.8), "vn_shell2")
    m.fill((np.abs(Y) > 6.6) & (Z < 11.8) & (Z > 11) & (n > 0.5), "vn_edge")
    return m


also("trench", trench, 2)


@model("steps")
def steps():
    m = new(32, 32, 29)
    X, Y, Z = grid(m)
    n = noise(m, 7, 61)
    q = np.floor((Y + 16 + (n - 0.5) * 1.0) / 4.0).clip(0, 7)
    tread = (q + 1) * 3.0
    on = (Z < tread) & (np.abs(X) < 15.2)
    m.fill(on, "vn_shell")
    m.fill(on & (Z > tread - 1), "vn_shell2")
    m.fill(on & (Z > tread - 1) & (np.mod(Y + 16, 4) < 1.1), "vn_edge")
    m.fill(on & (np.abs(Z - tread + 2) < 0.5) & (n > 0.5), "vn_vein2")
    for s in (-1, 1):
        tube(m, [(s * 14.6, -15.4, 3.4), (s * 14.9, -8, 9.4), (s * 14.6, 0, 15.6), (s * 14.9, 8, 21.4), (s * 14.6, 15.6, 26.6)], 1.6, "vn_bone2")
    m.anchor("bottom", 0, -16)
    m.anchor("top", 0, 16)
    return m


# ----------------------------------------------------------------- dressing


@model("column")
def column():
    """A spine up into the dark, with a lamp of wax held in its ribs."""
    m = new(18, 18, 44)
    rnd = random.Random(4)
    for z in range(0, 43, 3):
        r = 3.0 + 2.6 * np.exp(-z / 5.0) + 0.5 * (z % 2)
        blob(m, (0, 0, z + 0.6), (r, r, 2.3), "vn_shell2")
        blob(m, (0, 0, z + 2.0), (r + 0.5, r + 0.5, 0.7), "vn_edge")
    for i in range(6):
        a = i * np.pi / 3 + 0.4
        c, s = np.cos(a), np.sin(a)
        tube(m, curve((c * 7.6, s * 7.6, 0), (c * 6, s * 6, 14), (c * 2.4, s * 2.4, 22 + rnd.uniform(-1, 3))), 1.2, "vn_bone2", 0.7)
    blob(m, (0, -2.4, 13), (3.0, 3.0, 4.6), "vn_resin3", 0.15, 5)
    blob(m, (0, -3.8, 12.6), (1.9, 2.2, 3.2), "vn_yolk", 0.1, 6)
    return lit(m, (0, -4))


@model("trough")
def trough():
    m = new(32, 11, 20)
    X, Y, Z = grid(m)
    n = noise(m, 6, 71)
    d = (np.abs(X) / 15.6) ** 4 + (np.abs(Y) / 4.9) ** 4
    m.fill((d + (n - 0.5) * 0.4 < 1) & (Z < 6 + (n - 0.5) * 2), "vn_shell2")
    m.fill((d + (n - 0.5) * 0.4 < 1) & (d > 0.55) & (Z > 4) & (Z < 6 + (n - 0.5) * 2), "vn_edge")
    m.fill((d < 0.5) & (Z > 4) & (Z < 7), "vn_flesh2")
    rnd = random.Random(8)
    for i in range(11):
        x, y = -13.5 + i * 2.7, rnd.uniform(-2, 2)
        h = rnd.uniform(5, 10)
        q = curve((x, y, 5), (x + rnd.uniform(-1, 1), y, 5 + h * 0.7), (x + rnd.uniform(-2.4, 2.4), y - 1, 5 + h))
        tube(m, q, 0.7, "vn_flesh3", 0.4)
        if i % 3 == 1:
            blob(m, q[-1], (1.7, 1.7, 1.9), "vn_resin3")
        else:
            blob(m, q[-1], (1.3, 1.3, 1.0), "vn_ridge")
    return m


@model("festoon")
def festoon():
    m = new(114, 6, 19)
    rnd = random.Random(3)
    m.sag((-57, 0, 18), (57, 0, 18), 9, 0.7, "vn_tendon2", 30)
    for i in range(13):
        t = (i + 0.5) / 13
        x, z = -57 + 114 * t, 18 - 36 * t * (1 - t)
        h = rnd.uniform(2.0, 4.6)
        m.bar((x, 0, z), (x, 0, z - h), 0.35, "vn_flesh3")
        blob(m, (x, 0, z - h - 1.2), (1.4, 1.4, 2.0), "vn_resin3" if i % 3 else "vn_heart3")
    return m


def drape(k):
    m = new(16, 7, 20)
    rnd = random.Random(20 + k)
    for i in range(6):
        x = -6.8 + i * 2.7
        z = rnd.uniform(3, 12)
        tube(m, curve((x, 1, 19.5), (x + rnd.uniform(-1, 1), -2, 12), (x, 0.4, z)), 0.9, "vn_flesh2" if i % 2 else "vn_tendon2", 0.45)
        if (i + k) % 3 == 0:
            blob(m, (x, 0.4, z), (1.2, 1.2, 1.9), "vn_resin3")
    return m


also("drape", drape, 3)


# ------------------------------------------------------------- the burrows


def cells(k):
    """One storey, 30 high: they live in round mouths in a wall of shell."""
    m = new(16, 10, 31)
    X, Y, Z = grid(m)
    n = loop(m, 8, 81)
    n2 = loop(m, 4, 82)
    zz = np.mod(Z, 30) / 30.0
    face = -1.0 - 1.7 * np.cos(zz * 2 * np.pi) + (n - 0.5) * 2.0      # each storey swells at its foot and head, and joins the next
    on = (Y > face) & (Z < 30.2)
    m.fill(on, "vn_shell")
    m.fill(on & (n2 > 0.55), "vn_shell2")
    a = np.mod(X / 8.0, 1.0) - 0.5
    ro = np.mod(Z + 5.0 * a * a * 4, 7.5)
    m.fill(on & (ro < 0.9) & (Y < face + 1.0), "vn_edge")
    m.fill(on & (ro >= 0.9) & (ro < 1.4) & (Y < face + 1.0) & (n > 0.5), "vn_rim")
    holes = {0: ((0, 11, 4.4, 7.0, "vn_flesh"),), 1: ((-3.6, 16, 2.7, 3.4, "vn_resin3"), (3.4, 10, 2.9, 3.8, "vn_resin3")), 2: ((0.6, 15, 4.2, 4.6, "vn_resin3"),),
             3: ((3.0, 19, 2.2, 2.6, "vn_yolk"),), 4: ((-2.8, 9, 3.4, 5.6, "vn_deep"), (4.2, 18, 2.2, 2.6, "vn_resin3")), 5: ((0, 14, 5.4, 6.0, "vn_heart2"),)}[k]
    for x, z, rx, rz, c in holes:
        q = ((X - x) / rx) ** 2 + ((Z - z) / rz) ** 2
        m.fill((q < 1.75) & (Y > -3.6 + q * 0.8) & (Y < 4), "vn_edge" if k in (0, 4) else "vn_bone2")
        m.fill((q < 1.0) & (Y < 1.4), 0)
        m.fill((q < 1.0) & (Y >= 1.4) & (Y < 2.6), c)
        if c in ("vn_resin3", "vn_yolk"):
            m.fill((q < 1.0) & (Y >= 0.6) & (Y < 1.4) & (np.abs(np.mod(X - x + 0.6 * (Z - z), 3.2) - 1.6) < 0.35), "vn_shell2")
        if c == "vn_flesh":
            t = np.arctan2(Z - z, X - x)
            m.fill((q < 1.0) & (Y >= 0.8) & (Y < 2) & (np.mod(t * 5 / np.pi + q, 1) > 0.55), "vn_flesh3")
        if c == "vn_heart2":
            blob(m, (x, 1.2, z), (3.4, 2.2, 3.8), "vn_heart", 0.2, 83)
            blob(m, (x, -0.2, z), (1.8, 1.6, 2.2), "vn_heart3", 0.2, 84)
    if k == 3:
        tube(m, curve((-4, -2.6, 0), (-2, -4.4, 15), (-4, -2.6, 30)), 1.5, "vn_flesh3")
        tube(m, curve((-1.6, -2.4, 0), (-4, -4.4, 15), (-1.6, -2.4, 30)), 0.9, "vn_tendon2")
    return m


also("cell", cells, 6)


def dome(k):
    """Roof of the burrows: shell plates in rows, with what stands on them."""
    m = new(16, 16, 16)
    X, Y, Z = grid(m)
    n = loop(m, 9, 91)
    a = np.mod(X / 8.0 + 0.5 * np.mod(np.floor((Y + 8) / 5.334), 2), 1.0) - 0.5
    row = np.mod(Y + 8 + 4.0 * a * a * 2, 5.334) / 5.334
    h = 2.2 + 1.6 * (1 - row)
    on = Z < h
    m.fill(on, "vn_shell")
    m.fill(on & (n > 0.55), "vn_shell2")
    m.fill(on & (row < 0.16) & (Z > h - 1), "vn_edge")
    m.fill(on & (row > 0.9) & (Z > h - 1), "vn_rim")
    if k == 1:
        for x, y, r in ((-2.6, 1, 3.0), (3, -2, 2.3), (2, 4, 2.0)):
            blob(m, (x, y, 3), (r + 0.8, r + 0.8, 3), "vn_flesh3")
            blob(m, (x, y, 5), (r * 0.6, r * 0.6, 2.4), "vn_deep")
            m.dot(x, y, 4.4, "vn_vein", 1.0)
    elif k == 2:
        blob(m, (0, 0, 3.6), (5.4, 5.4, 6.6), "vn_resin2", 0.2, 92)
        blob(m, (-0.4, -1.0, 5.6), (3.8, 3.8, 5.2), "vn_resin3", 0.2, 93)
    elif k == 3:
        for x, y, z in ((-4, 3, 13), (1, -1, 15), (5, 4, 10)):
            tube(m, curve((x, y, 1), (x + 0.5, y, z * 0.7), (x + 2, y - 2, z)), 1.5, "vn_bone2", 0.5)
    elif k == 4:
        tube(m, curve((-8, -2, 3), (0, 3, 9), (8, -2, 3)), 2.0, "vn_flesh3")
        tube(m, curve((-8, -2.6, 4.4), (0, 2.4, 10.6), (8, -2.6, 4.4)), 0.6, "vn_vein")
    return m


also("dome", dome, 5)


@model("brow")
def brow():
    return _ridge(new(16, 6, 8), 5.0)


# ------------------------------------------------------------------- shops


def _mouth(h, w=112):
    """Two horns that lean together over the way in, strung with light."""
    m = new(w, 12, h)
    e = w / 2 - 5
    for s in (-1, 1):
        for i, (o, r) in enumerate(((0, 3.0), (-3.4, 2.0), (3.0, 1.8))):
            top = h - 3 - i * 5
            tube(m, curve((s * (e + min(o, 1.5)), 1 - i, 0), (s * (e + 2.5 - i), 0, top * 0.75), (s * (e - 12 + i * 4), -1.5, top), 12), r, "vn_shell2" if i else "vn_bone2", 0.8)
        blob(m, (s * e, 0.5, 0), (5.0, 4.8, 4.0), "vn_flesh2", 0.5, 101)
        blob(m, (s * (e - 0.6), -3.0, h * 0.42), (2.1, 2.0, 3.2), "vn_resin3")
        blob(m, (s * (e - 0.6), -4.0, h * 0.42), (1.3, 1.4, 2.1), "vn_yolk")
    return m


@model("mouth")
def mouth():
    m = _mouth(33)
    e = 112 / 2 - 5
    m.sag((-e + 12, -1.5, 30), (e - 12, -1.5, 30), 4, 0.9, "vn_tendon2", 30)
    rnd = random.Random(12)
    for i in range(15):
        t = (i + 0.5) / 15
        x, z = (-e + 12) + 2 * (e - 12) * t, 30 - 16 * t * (1 - t)
        l = rnd.uniform(2, 6)
        tube(m, [(x, -1.5, z), (x + rnd.uniform(-0.6, 0.6), -1.5, z - l)], 0.6, "vn_flesh3", 0.35)
        if i % 3 == 1:
            blob(m, (x, -1.5, z - l - 1), (1.2, 1.2, 1.7), "vn_resin3")
    return lit(m, (-40, -2), (0, -2), (40, -2))


@model("mouth_low")
def mouth_low():
    return lit(_mouth(15), (-48, -2), (48, -2))


@model("part")
def part():
    """The wall beside a counter: ribs with skin stretched between them."""
    m = new(6, 34, 30)
    X, Y, Z = grid(m)
    n = noise(m, 8, 111)
    top = 27 - 9 * np.clip((-Y + 2) / 19.0, 0, 1) ** 1.5
    m.fill((np.abs(X) < 0.9 + 0.4 * n) & (Z < top), "vn_flesh2")
    m.fill((np.abs(X) < 1.4) & (Z < top) & (n > 0.62), "vn_flesh")
    for y in (-15.6, -8, 0, 8, 15.6):
        t = 28.5 - 9 * np.clip((-y + 2) / 19.0, 0, 1) ** 1.5
        tube(m, curve((0, y, 0), (0, y - 2, t * 0.5), (0, y, t)), 1.9, "vn_shell2", 1.0)
        m.dot(0, y, t, "vn_bone", 1.1)
    return m


@model("part_low")
def part_low():
    m = new(6, 34, 10)
    m.g[:] = _turn(_ridge(new(34, 6, 10), 7.0)).g
    return m


@model("ledge")
def ledge():
    return _ridge(new(16, 6, 9), 6.4)


@model("hang")
def hang():
    """Over the stock: a tendon with wax lamps and drying sacs on it."""
    m = new(118, 8, 24)
    rnd = random.Random(14)
    m.sag((-59, 0, 23), (59, 0, 23), 3, 1.0, "vn_tendon2", 24)
    for i in range(17):
        x = -56 + i * 7
        z = 22 - 12 * (0.5 + x / 118) * (0.5 - x / 118)
        l = rnd.uniform(4, 12)
        m.bar((x, 0, z), (x, 0, z - l), 0.45, "vn_flesh3")
        if i % 4 == 2:
            blob(m, (x, 0, z - l - 2), (2.2, 2.2, 3.0), "vn_resin3")
            blob(m, (x, -1, z - l - 2.2), (1.3, 1.4, 2.0), "vn_yolk")
        elif i % 2:
            blob(m, (x, 0, z - l - 1.4), (1.6, 1.6, 2.6), "vn_heart2", 0.2, i)
        else:
            blob(m, (x, 0, z - l - 1), (1.2, 1.2, 1.6), "vn_bone2")
    return m


@model("back_bar")
def back_bar():
    """The shelf behind a keeper: comb with jars in it."""
    m = new(45, 7, 13)
    X, Y, Z = grid(m)
    n = noise(m, 6, 121)
    on = (np.abs(X) < 22) & (Y > -1 + (n - 0.5)) & (Y < 3) & (Z < 12 + (n - 0.5) * 2)
    m.fill(on, "vn_resin2")
    d, who = hexes(X, Z, 6.0, 5.2)
    m.fill(on & (d > 0.78), "vn_resin")
    m.fill(on & (d < 0.72) & (Y < 1.6), 0)
    m.fill(on & (d < 0.72) & (Y >= 1.6) & (np.mod(who, 3) == 0), "vn_resin3")
    m.fill((np.abs(X) < 22) & (d < 0.42) & (Y > -0.4) & (Y < 1.6) & (np.mod(who, 2) == 0), "vn_heart")
    return m


# ------------------------------------------------------------ what stands about


@model("bench")
def bench():
    """Two could sit in it: a shed shell, lined."""
    m = new(33, 13, 13)
    X, Y, Z = grid(m)
    n = noise(m, 7, 131)
    d = (np.abs(X) / 16) ** 3 + (np.abs(Y + 0.4) / 5.8) ** 3
    m.fill((d + (n - 0.5) * 0.2 < 1) & (Z < 4.6), "vn_shell2")
    m.fill((d < 0.8) & (Z > 3.6) & (Z < 5.2 + (n - 0.5)), "vn_flesh")
    m.fill((d < 0.8) & (Z > 4) & (Z < 5.2 + (n - 0.5)) & (n > 0.56), "vn_flesh3")
    back = (d + (n - 0.5) * 0.2 < 1.05) & (Y > 2.6) & (Z < 11.5 - (np.abs(X) / 16) ** 2 * 4)
    m.fill(back, "vn_shell2")
    m.fill(back & (np.mod(np.abs(X), 5.4) < 0.9), "vn_edge")
    m.fill(back & (Z > 10.3 - (np.abs(X) / 16) ** 2 * 4), "vn_edge")
    for s in (-1, 1):
        tube(m, curve((s * 14.5, -4.8, 0), (s * 16, -2, 5), (s * 14, 2.6, 8)), 1.2, "vn_bone2", 0.7)
    for s in (-7, 7):
        m.anchor("seats", s, 0)
    return m


@model("stool")
def stool():
    m = new(12, 12, 11)
    blob(m, (0, 0, 0), (3.6, 3.6, 2.2), "vn_flesh2")
    m.bar((0, 0, 0), (0, 0, 6), 1.7, "vn_shell2", 2.6)
    blob(m, (0, 0, 6.4), (4.6, 4.6, 1.7), "vn_edge")
    blob(m, (0, 0, 7.2), (3.9, 3.9, 1.4), "vn_flesh")
    return m


@model("table")
def table():
    m = new(16, 16, 12)
    n = noise(m, 6, 141)
    X, Y, Z = grid(m)
    for i in range(3):
        a = i * 2.094 + 0.5
        tube(m, curve((np.cos(a) * 5.4, np.sin(a) * 5.4, 0), (0, 0, 4), (np.cos(a) * 3, np.sin(a) * 3, 8.6)), 1.1, "vn_bone2")
    d = np.hypot(X, Y) / 7.2 + (n - 0.5) * 0.12
    m.fill((d < 1) & (Z > 8) & (Z < 10), "vn_shell2")
    m.fill((d < 1) & (d > 0.86) & (Z > 9), "vn_edge")
    m.fill((d < 0.86) & (Z > 9) & (Z < 10), "vn_resin2")
    m.fill((d < 0.86) & (Z > 9) & (Z < 10) & (n > 0.58), "vn_resin")
    return lit(m, (0, 0))


@model("feeder")
def feeder():
    """Where everybody else has a vending machine: a stalk with full crops,
    and a lip to drink from."""
    m = new(15, 12, 25)
    blob(m, (0, 0.6, 0), (6.6, 5.2, 4.4), "vn_flesh2", 0.4, 151)
    tube(m, curve((0, 2, 0), (1.4, 3, 12), (0, 1, 23)), 3.4, "vn_flesh", 1.4)
    for x, y, z, r in ((-3.4, -0.8, 15, 3.0), (3.2, -1.2, 12.6, 3.3), (0.2, -0.6, 19.2, 2.7)):
        blob(m, (x, y, z), (r + 0.4, r + 0.2, r * 1.3), "vn_resin2")
        blob(m, (x, y - 0.8, z - 0.2), (r * 0.8, r, r * 1.1), "vn_resin3")
        blob(m, (x, y - 1.6, z - 1.0), (r * 0.5, r * 0.8, r * 0.6), "vn_yolk")
    blob(m, (0, -3.4, 5.8), (3.6, 2.2, 1.7), "vn_bone2")
    blob(m, (0, -3.8, 6.6), (2.6, 1.5, 1.2), "vn_resin3")
    flesh(m, 152, 5)
    return lit(m, (0, -3))


@model("pantry")
def pantry():
    m = new(24, 15, 14)
    X, Y, Z = grid(m)
    n = noise(m, 7, 161)
    for i, (x, y, z, r) in enumerate(((-6, 1, 4, 5.4), (5, 2, 4, 5.8), (0, -2.5, 3.4, 4.4), (0.6, 2.4, 9, 4.2))):
        blob(m, (x, y, z), (r, r, r * 0.95), "vn_resin2", 0.2, 162 + i)
        m.fill((((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - z) / r) ** 2 < 1.12) & (np.abs(np.mod(X - x + Z * 0.8, 3.6) - 1.8) < 0.5) & (m.g > 0), "vn_shell2")
    m.fill((m.g == M["vn_resin2"]) & (n > 0.57), "vn_resin")
    return m


def _roofed(w, d, h, seed, lamps):
    """A stall under a carapace held up on ribs."""
    m = new(w, d, h)
    X, Y, Z = grid(m)
    n = noise(m, 7, seed)
    m.fill((np.abs(X) < w / 2 - 2 + (n - 0.5) * 2) & (Y > -d / 2 + 2 + (n - 0.5) * 2) & (Y < 1) & (Z < 9.5), "vn_shell2")
    m.fill((np.abs(X) < w / 2 - 2.6) & (Y > -d / 2 + 3) & (Y < 0.6) & (Z > 8.6) & (Z < 10.2), "vn_resin2")
    for i in range(int(w / 5) - 1):                             # the wares, in heaps
        x = -w / 2 + 5 + i * 5
        for q in range(3):
            blob(m, (x + (q - 1) * 1.4, -d / 4 - 1 + (q % 2) * 2, 11), (1.6, 1.6, 1.5), ("vn_heart", "vn_egg", "vn_resin3", "vn_bone")[(i + seed) % 4])
    for x in (-w / 2 + 2, w / 2 - 2):
        tube(m, curve((x, d / 2 - 3, 0), (x * 1.06, d / 2 - 1, h * 0.5), (x * 0.86, 0, h - 3)), 1.4, "vn_bone2", 0.8)
    q = (X / (w / 2.0)) ** 2 + ((Y - 2.5) / (d / 2.0 - 1.5)) ** 2 * 0.8
    lid = (q < 1) & (np.abs(Z - (h - 6 + 5 * np.sqrt(np.clip(1 - q, 0, 1)))) < 0.9)
    scales(m, lid, X, -Y + Z * 0.4 + 40, 4.6, seed)
    for x in lamps:
        m.bar((x, -d / 5, h - 3), (x, -d / 5, h - 7), 0.4, "vn_flesh3")
        blob(m, (x, -d / 5, h - 8), (1.4, 1.4, 2.0), "vn_yolk")
    return lit(m, *((x, -5) for x in lamps))


@model("stall")
def stall():
    return _roofed(33, 21, 27, 171, (-9, 0, 9))


@model("cart")
def cart():
    return _roofed(31, 18, 26, 172, (-6, 6))


def growth(k):
    """What stands where others plant a tree: a tall frond of wax lamps."""
    m = new(30, 30, 38)
    rnd = random.Random(180 + k)
    blob(m, (0, 0, 0), (9, 8, 5), "vn_shell2", 0.5, 181 + k)
    blob(m, (0, 0, 2.6), (6.4, 5.8, 3.6), "vn_flesh2", 0.5, 183 + k)
    for i in range(7):
        a = i * 0.9 + k * 0.4
        l = rnd.uniform(6, 11.5)
        h = rnd.uniform(18, 31)
        q = curve((np.cos(a) * 2, np.sin(a) * 2, 2), (np.cos(a) * 3, np.sin(a) * 3, h * 0.9), (np.cos(a) * l, np.sin(a) * l, h), 10)
        tube(m, q, 1.4, "vn_flesh3" if i % 2 else "vn_ridge", 0.6)
        x, y, z = q[-1]
        if i % 2 == k:
            blob(m, (x, y, z - 1.6), (2.4, 2.4, 3.2), "vn_resin3")
            blob(m, (x, y - 0.8, z - 2.2), (1.4, 1.6, 2.0), "vn_yolk")
        else:
            blob(m, (x, y, z), (2.7, 2.7, 1.5), "vn_heart")
    return lit(m, (0, -4))


also("growth", growth, 2)


@model("frond")
def frond():
    m = new(15, 15, 22)
    rnd = random.Random(190)
    blob(m, (0, 0, 0), (4.6, 4.6, 5.0), "vn_shell2", 0.4, 191)
    for i in range(8):
        a = i * 0.785
        l, h = rnd.uniform(3, 6), rnd.uniform(9, 19)
        tube(m, curve((0, 0, 3), (np.cos(a), np.sin(a), h), (np.cos(a) * l, np.sin(a) * l, h)), 1.0, "vn_heart" if i % 3 else "vn_ridge", 0.45)
    return m


def _lens(w, h, foot, seed):
    """A membrane that shows things, held in a ring of bone."""
    m = new(w, 9, h)
    X, Y, Z = grid(m)
    n = noise(m, 7, seed)
    c = foot + (h - foot) / 2 - 1
    q = (np.abs(X) / (w / 2 - 1)) ** 3.2 + (np.abs(Z - c) / ((h - foot) / 2 - 1)) ** 3.2
    m.fill((q < 1) & (np.abs(Y) < 2.4 + n), "vn_shell2")
    m.fill((q < 1) & (q > 0.74) & (Y < 1) & (np.abs(Y) < 3), "vn_bone2")
    m.fill((q < 0.74) & (Y < -1), 0)
    pane = (q < 0.74) & (Y >= -1) & (Y < 0)
    m.fill(pane, "vn_deep")
    d, who = hexes(X, Z, 4.4, 3.9)
    m.fill(pane & (d < 0.7) & (np.random.default_rng(seed).random(5000)[np.mod(who, 5000)] > 0.46), "vn_resin3")
    m.fill(pane & (d < 0.7) & (np.random.default_rng(seed + 1).random(5000)[np.mod(who, 5000)] > 0.82), "vn_heart3")
    if foot > 2:
        for s in (-1, 1):
            tube(m, curve((s * w * 0.36, -1, 0), (s * w * 0.44, 1, foot), (s * w * 0.3, 0.5, foot + 5)), 1.9, "vn_shell2", 1.3)
            blob(m, (s * w * 0.36, -0.6, 0), (3.4, 3.4, 2.2), "vn_flesh2")
    return lit(m, (0, -3))


@model("board")
def board():
    return _lens(45, 35, 8, 201)


@model("eye_screen")
def eye_screen():
    return _lens(64, 31, 0, 203)


@model("pillar")
def pillar():
    m = new(17, 17, 40)
    m2 = column()
    m.g[:, :, :80] = m2.g[1:35, 1:35, :80]
    return lit(m, (0, -4))


# ----------------------------------------------------------------- counters


def _counter(w, d, h, seed, comb=0.42):
    m = new(w, d, h)
    X, Y, Z = grid(m)
    n = noise(m, 7, seed)
    top = h - 2.0
    q = (np.abs(X) / (w / 2 - 0.6)) ** 6 + (np.abs(Y) / (d / 2 - 0.6)) ** 4
    belly = 0.72 + 0.28 * np.abs(2 * Z / top - 1) ** 1.6
    on = (q < belly) & (Z < top)
    m.fill(on, "vn_shell")
    m.fill(on & (n > 0.54), "vn_shell2")
    e, who = hexes(X, Z, 5.0, 4.4)
    face = on & (Y < 0) & (np.abs(Z / top - 0.5) < 0.30)
    m.fill(face & (e > 0.8), "vn_resin")
    lights_ = np.random.default_rng(seed).random(5000)[np.mod(who, 5000)]
    m.fill(face & (e < 0.72) & (lights_ > comb), "vn_resin2")
    m.fill(face & (e < 0.72) & (lights_ > 0.74), "vn_resin3")
    lid = (q < 1.0) & (Z >= top - 0.8) & (Z < top + 0.8)
    m.fill(lid, "vn_edge")
    m.fill(lid & (q < 0.84), "vn_shell2")
    m.fill(lid & (q < 0.84) & (n > 0.6), "vn_edge")
    for x in np.arange(-w / 2 + 4, w / 2 - 2, 11.5):            # ribs up the front
        tube(m, curve((x, -d / 2 + 0.6, 0), (x, -d / 2 + 3.4, top * 0.5), (x, -d / 2 + 0.6, top)), 1.1, "vn_bone2", 0.8)
    return m


@model("counter")
def counter():
    m = _counter(34, 13, 13, 211)
    blob(m, (11, 1, 13), (3.0, 2.4, 3.2), "vn_resin3")
    m.anchor("keeper", 0, 8)
    m.anchor("customer", 0, -8)
    return lit(m, (0, -4), (11, -1))


@model("long_counter")
def long_counter():
    m = _counter(48, 14, 13, 212)
    for x in (-16, -6, 8, 17):
        blob(m, (x, 2.6, 12), (3.2, 2.8, 2.6), "vn_bone2")
        blob(m, (x, 2.2, 13.2), (2.3, 2.0, 1.9), ("vn_heart", "vn_resin3")[int(x) % 2])
    for x in (-16, -8, 0, 8, 16):
        m.anchor("seats", x, -6)
    return lit(m, (-12, -3), (12, -3))


@model("bar")
def bar():
    m = _counter(56, 16, 13, 213)
    for i, x in enumerate((-22, -13, -4, 5, 14, 22)):
        m.bar((x, 3.4, 11), (x, 3.4, 17), 1.6, ("vn_resin", "vn_heart", "vn_vat")[i % 3], 0.9)
    for x in (-20, -12, -4, 4, 12, 20):
        m.anchor("seats", x, -8)
    return lit(m, (-20, 3), (0, 3), (20, 3))


# -------------------------------------------------------- what lies round a deck


def hull(k):
    """Shell plates three tiles by three, at the scale of the rooms."""
    n_ = 48
    m = new(n_, n_, 9)
    X, Y, Z = grid(m)
    n = loop(m, 16, 221, 48.0)
    v = _wrap(n_ * 2, 26, 222)[:, :, None]
    a = np.mod(X / 12.0 + 0.5 * np.mod(np.floor((Y + 24) / 8.0), 2), 1.0) - 0.5
    row = np.mod(Y + 24 + 7.0 * a * a * 2, 8.0) / 8.0
    h = 2.0 + 2.6 * (1 - row) + 2.0 * v
    on = Z < h
    m.fill(on, "umbra_black")
    m.fill(on & (n > 0.56), "vn_shell")
    m.fill(on & (row < 0.10) & (Z > h - 1), "vn_shell2")
    m.fill(on & (row > 0.92) & (Z > h - 1) & (v > 0.52), "vn_deep")
    rnd = random.Random(230 + k)
    if k == 1:
        for _ in range(3):
            x, y = rnd.uniform(-16, 16), rnd.uniform(-16, 16)
            blob(m, (x, y, 3), (4.4, 4.4, 4.2), "vn_flesh2", 0.3, 231)
            blob(m, (x, y, 5.6), (2.0, 2.0, 2.0), "vn_deep")
    elif k == 2:
        tube(m, curve((-21, -8, 3), (0, 14, 7), (21, -6, 3), 14), 2.2, "vn_flesh2", 1.4)
    elif k == 3:
        for i in range(4):
            tube(m, curve((-15 + i * 10, 6, 2), (-14 + i * 10, 2, 8), (-12 + i * 10, -8, 5)), 1.8, "vn_shell2", 0.6)
    return m


also("hull", hull, 4)


# ------------------------------------------------ what holds goods, overgrown

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../godot/assets/voxel")
SKINS = ["sh_stand", "sh_pad", "sh_model_table", "sh_turntable", "sh_dais", "sh_bot_dock", "sh_berth", "sh_gunrack", "sh_ammo_wall", "sh_counter", "sh_case",
         "sh_helmet_wall", "sh_mannequin", "sh_plinth", "sh_fitting", "sh_med_cabinet", "sh_nade_crate", "sh_till", "sh_food_fridge", "sh_deli", "sh_shell_wall", "sh_stash_wall",
         "sh_parts_wall", "sh_bust", "sh_food_case", "int_pedestal", "int_terminal", "int_hangar_terminal", "int_kiosk_brand", "int_wayfinder", "int_holo_globe", "int_platform",
         "int_rack", "int_cover_cases", "int_cell", "int_locker_tiny"]
_PAL = None


def _tone(i):
    """What a colour of the station's turns into: by how bright and how lit."""
    global _PAL
    if _PAL is None:
        a = np.asarray(Image.open(os.path.join(SRC, "palette.png")).convert("RGB")).astype(float)
        _PAL = (a[0], a[1, :, 0])
    r, g, b = _PAL[0][i]
    if _PAL[1][i] > 24:
        return "vn_heart3" if r > 1.7 * max(g, b) else "vn_resin3"
    v = 0.3 * r + 0.59 * g + 0.11 * b
    if max(r, g, b) - min(r, g, b) > 70 and v > 45:
        return "vn_heart2" if v < 95 else "vn_resin2"
    return "vn_deep" if v < 26 else "vn_shell" if v < 62 else "vn_shell2" if v < 112 else "vn_edge" if v < 215 else "vn_bone2"


def skin(name):
    with open(os.path.join(SRC, "vx_%s.json" % name)) as f:
        man = json.load(f)
    a = np.asarray(Image.open(os.path.join(SRC, "vx_%s.png" % name)).convert("RGBA"))
    w, d, p = man["w"], man["depth"], man["pad"]
    s = np.stack([np.where(a[:, w * (1 + z):w * (2 + z), 3] > 0, a[:, w * (1 + z):w * (2 + z), 0], 0) for z in range(d)], axis=2)
    s = s[p:-p, p:-p][::-1].transpose(1, 0, 2)
    fine = float(man.get("fine", 1.0)) < 1.0
    if not fine:
        s = s.repeat(2, 0).repeat(2, 1).repeat(2, 2)
    # nothing they grow is straight: bend every line of it a little
    big = new(s.shape[0] / 2 + 2, s.shape[1] / 2 + 2, s.shape[2] / 2 + 2)
    i, j, k = np.indices(big.g.shape)
    s2 = np.pad(s, ((2, 2), (2, 2), (0, 4)))
    q = [np.clip(np.round(c + (noise(big, 11, 305 + t) - 0.5) * a).astype(int), 0, e - 1) for t, (c, a, e) in enumerate(((i, 9.0, s2.shape[0]), (j, 5.0, s2.shape[1]), (k, 3.0, s2.shape[2])))]
    s = s2[tuple(q)]
    s[:, :, 0] = s2[:, :, 0]
    m = big
    out = np.zeros(m.g.shape, np.uint8)
    for i in np.unique(s):
        if i:
            out[:, :, :s.shape[2]][s == i] = M[_tone(int(i))]
    m.g[:] = out
    X, Y, Z = grid(m)
    on = m.g > 0
    n = noise(m, 6, 301)
    # its corners worn round, roots about its foot and wax run down from its edges
    p6 = np.pad(on, 1)
    near = sum(p6[1 + dx:p6.shape[0] - 1 + dx, 1 + dy:p6.shape[1] - 1 + dy, 1:-1].astype(int) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
    m.fill(on & (near <= 4) & (Z < Z.max() * 0.9), 0)
    m.fill((m.g == M["vn_shell"]) & (n > 0.6), "vn_shell2")
    m.fill((m.g == M["vn_shell2"]) & (n < 0.38), "vn_shell")
    base = on[:, :, :4].any(axis=2)
    g2 = np.pad(base, 3)
    ring = np.zeros_like(base)
    for dx in range(-3, 4):
        for dy in range(-3, 4):
            if dx * dx + dy * dy <= 10:
                ring |= g2[3 + dx:g2.shape[0] - 3 + dx, 3 + dy:g2.shape[1] - 3 + dy]
    root = ring[:, :, None] & (Z < 0.6 + 3.4 * np.clip(n - 0.38, 0, 1) * 2)
    m.fill(root & (m.g == 0), "vn_flesh2")
    m.fill(root & (n > 0.6) & (m.g == M["vn_flesh2"]), "vn_flesh3")
    m.anchors = man.get("anchors", {})
    m.parts = man.get("parts", {})
    return m


for _s in SKINS:
    MODELS["vx_hh_" + _s] = lambda s=_s: skin(s)


# the fleet's own pieces keep their shape and lose their purple
FLEET = ["banner", "chair", "column", "core_base", "dais", "engine", "garden", "glass", "glass_side", "gun", "gun_s", "helm", "holo", "home_0", "home_1", "pad", "pod_0", "pod_1", "pod_2",
         "shells", "stall_0", "stall_1", "stall_2", "table", "war_table"]


def dyed(name):
    with open(os.path.join(SRC, "vx_%s.json" % name)) as f:
        man = json.load(f)
    a = np.asarray(Image.open(os.path.join(SRC, "vx_%s.png" % name)).convert("RGBA"))
    w, d, p = man["w"], man["depth"], man["pad"]
    s = np.stack([np.where(a[:, w * (1 + z):w * (2 + z), 3] > 0, a[:, w * (1 + z):w * (2 + z), 0], 0) for z in range(d)], axis=2)
    s = s[p:-p, p:-p][::-1].transpose(1, 0, 2)
    if float(man.get("fine", 1.0)) >= 1.0:
        s = s.repeat(2, 0).repeat(2, 1).repeat(2, 2)
    m = new(s.shape[0] / 2, s.shape[1] / 2, s.shape[2] / 2)
    _tone(1)
    n = noise(m, 5, 311)
    out = s.astype(np.uint8)
    for i in np.unique(s):
        r, g, b = _PAL[0][i]
        if i == 0 or not (b > 1.2 * g and b > 0.75 * r) or b < 24:
            continue
        v = 0.3 * r + 0.59 * g + 0.11 * b
        on = s == i
        if _PAL[1][i] > 24:
            out[on] = M["vn_yolk" if v > 150 else "vn_resin3"]
            continue
        steps = ["vn_deep", "vn_shell", "vn_shell2", "vn_edge", "vn_bone2"]
        k = 0 if v < 26 else 1 if v < 62 else 2 if v < 112 else 3 if v < 190 else 4
        out[on] = M[steps[k]]
        out[on & (n > 0.62)] = M[steps[min(k + 1, 3) if k < 4 else 4]]
    m.g[:] = out
    m.anchors = man.get("anchors", {})
    m.parts = man.get("parts", {})
    return m


for _s in FLEET:
    MODELS["vx_hh_md_" + _s] = lambda s=_s: dyed("md_vharr_" + s)

for _s in ["back", "front"] + ["door_%d" % i for i in range(6)]:
    MODELS["vx_hh_lf_" + _s] = lambda s=_s: dyed("lf_hive_" + s)


def dim(nm, k=0.42):
    """A roof plate for what lies outside a deck (deck_room.gd _lay_rim): near black, its lamps out."""
    if nm.startswith("vx_hh_"):
        m = MODELS[nm]()
        m.anchors, m.parts = {}, {}
        s = m.g
    else:
        with open(os.path.join(SRC, nm + ".json")) as f:
            man = json.load(f)
        a = np.asarray(Image.open(os.path.join(SRC, nm + ".png")).convert("RGBA"))
        w, d, p = man["w"], man["depth"], man["pad"]
        s = np.stack([np.where(a[:, w * (1 + z):w * (2 + z), 3] > 0, a[:, w * (1 + z):w * (2 + z), 0], 0) for z in range(d)], axis=2)
        s = s[p:-p, p:-p][::-1].transpose(1, 0, 2)
        if float(man.get("fine", 1.0)) >= 1.0:
            s = s.repeat(2, 0).repeat(2, 1).repeat(2, 2)
        m = new(s.shape[0] / 2, s.shape[1] / 2, s.shape[2] / 2)
    from voxlib import BOOK0, BOOK_NO
    pal = np.asarray(Image.open(os.path.join(SRC, "palette.png")).convert("RGB")).astype(float)
    row = BOOK_NO["nest"] * 2
    free = [i for i in range(1, BOOK0) if pal[1, i, 0] <= 8 and pal[0, i].sum() > 0 and np.ptp(pal[0, i]) < 26]      # greys: no colour out there
    out = np.zeros(s.shape, np.uint8)
    for i in np.unique(s):
        if i:
            own = BOOK0 <= i < BOOK0 + 32
            c = pal[row if own else 0, i]
            if pal[row + 1 if own else 1, i, 0] > 24:
                c = c * 0.45
            c = (c * 0.5 + c.mean() * 0.5) * k
            out[s == i] = min(free, key=lambda j: ((pal[0, j] - c) ** 2).sum())
    m.g[:] = out
    return m


for _k in range(5):
    _v = "" if _k == 0 else "_v%d" % (_k + 1)
    MODELS["vx_rim_hive" + _v] = lambda v=_v: dim("vx_hh_dome" + v)
    MODELS["vx_rim_clan" + _v] = lambda v=_v: dim("vx_sm_roof" + v + "_clan")


@model("gantry")
def gantry():
    """Two horns and a tendon-bound spine: holds a sign over a way in seen from behind (vx_sg_gantry)."""
    m = new(100, 9, 21)
    for s in (-1, 1):
        x = s * 45
        blob(m, (x, 0, 0), (4.4, 4.0, 3.4), "vn_flesh2", 0.5, 321)
        tube(m, curve((x + s * 1.5, 0, 0), (x + s * 2.5, 0, 9), (x - s * 3, 0, 18), 12), 1.9, "vn_bone2", 1.3)
        tube(m, curve((x, 0, 8), (x - s * 4, 0, 14), (x - s * 11, 0, 17)), 0.9, "vn_tendon2", 0.7)
        blob(m, (x + s * 1.0, -2.0, 8), (1.4, 1.3, 2.2), "vn_yolk")
    tube(m, curve((-46, 0, 17), (0, 0, 18.4), (46, 0, 17), 16), 1.7, "vn_shell2", 1.7)
    for i in range(11):
        x = -40 + i * 8
        tube(m, [(x, -1.8, 15.6), (x + 1, -1.9, 19.6)], 0.6, "vn_tendon2", 0.6)
    return m


def look(names, out):
    """A quick picture of some models from the game's angle, for checking here."""
    a = np.asarray(Image.open(os.path.join(SRC, "palette.png")).convert("RGB"))
    pics = []
    for n in names:
        m = MODELS[n]()
        g = m.g
        sx, sy, sz = g.shape
        h = sy + int(sz * 0.9) + 2
        im = np.full((h, sx, 3), 60, np.uint8)
        from voxlib import BOOK0, BOOK_NO  # noqa: E402
        row = BOOK_NO["nest"] * 2
        for y in range(sy - 1, -1, -1):
            for z in range(sz):
                on = np.nonzero(g[:, y, z])[0]
                if len(on):
                    r = h - 1 - (y + int(z * 0.9))
                    c = g[on, y, z]
                    col = np.where((c >= BOOK0)[:, None] & (c < BOOK0 + 32)[:, None], a[row, c], a[0, c]).astype(float)
                    up = np.array([z + 1 >= sz or g[i, y, z + 1] == 0 for i in on])
                    em = np.where((c >= BOOK0) & (c < BOOK0 + 32), a[row + 1, c, 0], a[1, c, 0]) > 24
                    k = np.where(em, 1.3, np.where(up, 1.5, 1.0))[:, None]
                    im[r, on] = np.clip(col * k * 1.15, 0, 255)
        pics.append(im)
    W = max(1500 // 3, max(p.shape[1] for p in pics))
    rows, x, line = [], 0, []
    for p in pics + [None]:
        if p is None or x + p.shape[1] + 6 > W:
            H = max(q.shape[0] for q in line)
            r = np.full((H + 6, W, 3), 40, np.uint8)
            x = 0
            for q in line:
                r[H - q.shape[0]:H, x:x + q.shape[1]] = q
                x += q.shape[1] + 6
            rows.append(r)
            line, x = [], 0
        if p is not None:
            line.append(p)
            x += p.shape[1] + 6
    im = Image.fromarray(np.concatenate(rows))
    im.resize((im.width * 3, im.height * 3), 0).save(out)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in MODELS.items():
        if not want or any(n.startswith(("vx_hh_" + w, "vx_" + w)) for w in want):
            m = fn()
            m.book = "nest"
            m.export(n, blend=False, preview=False)
            print("built", n, m.g.shape)


if __name__ == "__main__":
    main()
