"""Galaxy at Large: SHOP DEPTH kit (stations/shop_depth.gd). What makes a
station or city shop a room with levels instead of a coloured carpet: walls
beside the counters between neighbours, a floor of its trade's own material, a
raised stage with a lit riser, a grated trench across the entrance with the
trade's workings in it, and a rail overhead with things hung from it.

Run from the repo root:
    python3 art/voxel/pipeline/shop_depth.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. "orange" and
"orange2" take the shop's livery. Built in cells of half a voxel (finer.py),
the player's own block size, so sizes below are world voxels in half steps. Trades (TRADES): timber (barber, clothes,
bar, cafe), tile (food, pharmacy), steel (guns, armour, helmets, ordnance),
works (ship parts, drones, bots, paint), stone (plants), office (law,
yards), ops (the contract hub: dark plate with neon seams).

| Model | Size | What |
|---|---|---|
| vx_sd_floor_<trade>, _v2 | 16x16x4 | shop floor |
| vx_sd_stage_<trade> | 16x16x4 | the finer floor of the raised stage |
| vx_sd_trench_<trade>, _v2 | 16x16x14 | grated trench; its top is floor level |
| vx_sd_hang_<trade> | 120x7x24 | what hangs from the rail overhead |
| vx_sd_riser | 16x4x6 | the stage's lit front edge |
| vx_sd_room_<trade> | 120x80x20 | a city shop's floor, stage and trench in one |
| vx_sd_wall | 5x34x30 | dividing wall beside the counters, one step down |
| vx_sd_wall_low | 5x34x10 | the same for shops seen from behind |
| vx_sd_ledge | 16x4x8 | low back wall of a shop seen from behind |

The last three come in the hall kits' looks too (_white, _clan, _hive,
_gilt; see depth.py STYLES). Goods that swing are cut out of the finished
hangs: after redrawing one run room_moves.py with its name. The ops room is
not kept up: no city has a contract hub shop.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import depth as D  # noqa: E402
import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_rough as KR  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
TRADES = ("timber", "tile", "steel", "works", "stone", "office", "ops")
# what the stations' own shops (stations/local_shops.gd) stand on instead: one a
# culture (shop_depth.gd LOCAL): the Concord, the Clans, the free ports, the rest
LOCAL = ("terrazzo", "brick", "mosaic", "decking")
CH, BED = D.CH, D.BED
LEAVES = ("leaf2", "leaf1", "leaf3")


# ================================================================== floors


def _fill(m, on, mat, **kw):
    """m.fill for a mask that leaves out an axis it doesn't care about."""
    return m.fill(np.broadcast_to(on, m.g.shape), mat, **kw)


def _flat(m, on, mat):
    """Colour in the floor itself."""
    m.paint_top(on, mat, 0.5)


def _cut(m, on, mat):
    """A joint half a voxel deep, its bottom in mat."""
    m.col(on, 1.5, 2, 0)
    m.col(on, 1, 1.5, mat)


def _matte(m):
    """The metals' shine off: a lit metal top reads as a sheet of light."""
    g = m.g.copy()
    for a, b in KR.FLOOR_MAP.items():
        m.g[g == M[a]] = M[b]
    return m


def _bolts(m, pts, mat="steel2", r=0.8):
    for x, y in pts:
        HB.disc(m, x, y, r, 2, 2.5, mat)


def _noise(m, scale, seed):
    return F.noise3((m.sx, m.sy, 1), scale, seed)[:, :, 0]


def _planks(m, rnd, tones, joint, w=4):
    """Boards with open joints, a line or two of grain and a peg at each end."""
    X, Y = HB.xy(m)
    fine = random.Random(rnd.getstate()[1][3])                 # the grain never moves the boards
    for y0 in range(-8, 8, w):
        band = (Y > y0) & (Y < y0 + w)
        cut = rnd.choice((-5, -2, 2, 5))
        for side in (X < cut, X >= cut):
            t = rnd.choice(tones)
            _flat(m, band & side, t)
            for _ in range(w // 2 - 1):
                a, n, y = fine.uniform(-8, 3), fine.uniform(3, 8), y0 + fine.randrange(3, w * 2 - 1) * 0.5 + 0.25
                _flat(m, band & side & (X > a) & (X < a + n) & (np.abs(Y - y) < 0.2), joint)
        _cut(m, band & (Y < y0 + 0.5), joint)
        _cut(m, band & (np.abs(X - cut - 0.25) < 0.2), joint)
        HB.dots(m, [(cut + dx, y0 + dy, 1.5) for dx in (-1, 1) for dy in (1, w - 1)], joint)


def _cobbles(m, rnd, tones, joint, n=11):
    X, Y = HB.xy(m)
    pts = [(rnd.uniform(-8, 8), rnd.uniform(-8, 8)) for _ in range(n)]
    d = np.stack([np.hypot(X - a, Y - b) for a, b in pts])
    near = d.argmin(axis=0)
    s = np.sort(d, axis=0)
    gap = s[1] - s[0]
    for i in range(n):
        _flat(m, near == i, tones[i % len(tones)])
        m.col((near == i) & (gap < 1.4), 1, 1.5, tones[i % len(tones)])
    m.col(gap < 1.4, 1.5, 2, 0)                                # each stone rounded off to its joint
    m.col(gap < 0.75, 1, 1.5, joint)
    moss = (gap < 1.4) & (gap >= 0.75) & (_noise(m, 4, n + int(pts[0][0] * 9) % 50) > 0.66)
    m.col(moss, 1, 1.5, joint)


def _tread(m, on, mat, step=4):
    """Lozenges of tread plate, leaning left and right in turn."""
    X, Y = HB.xy(m)
    for r in range(16 // step * 2):
        for c in range(16 // step):
            x = -8 + c * step + (step / 2 if r % 2 else 0) + step / 4
            y = -8 + r * step / 2 + step / 4
            s = 1 if r % 2 else -1
            u, v = (X - x) + s * (Y - y), (X - x) - s * (Y - y)
            m.col(on & (np.abs(u) < 1.6) & (np.abs(v) < 0.6), 2, 2.5, mat)


def build_floor(trade, v):
    m = HB.tile(16, 16, 4)
    m.box(-8, -8, 0, 8, 8, 2, "floor2")
    rnd = random.Random(D.name_seed(trade) + v * 13)
    X, Y = HB.xy(m)
    every = np.ones_like(X, bool)
    seam = (X < -7.5) | (Y < -7.5)
    if trade == "timber":
        _planks(m, rnd, ("bark", "bark", "wood_warm2"), "bark2")
    elif trade == "tile":
        odd = (np.floor(X / 8) + np.floor(Y / 8)) % 2 == 0
        _flat(m, odd, "rock2")
        _flat(m, ~odd, "floor3")
        x, y = np.mod(X, 8), np.mod(Y, 8)
        lit = (x > 7.5) | (y > 7.5)                            # the glazed edge
        _flat(m, lit & odd, "rock1")
        _cut(m, (x < 0.5) | (y < 0.5), "floor2")
        _cut(m, (np.minimum(x - 0.5, 8 - x) + np.minimum(y - 0.5, 8 - y)) < 0.6, "floor2")
    elif trade == "steel":
        _flat(m, every, "floor3")
        for y in (-3.5, -0.5, 2.5, 5.5):                       # rubber ribs
            m.col(HB.rect(m, -5, y - 1, 5, y), 1.5, 2, "floor2")
            m.col(HB.rect(m, -4.5, y - 0.75, 4.5, y - 0.25), 2, 2.5, "floor2")
        _cut(m, seam, "dark")
        _flat(m, (np.abs(X + 7.25) < 0.2) | (np.abs(Y + 7.25) < 0.2), "floor")
        _bolts(m, [(x, y) for x in (-5.75, 6.25) for y in (-5.75, 6.75)], "floor")
        _flat(m, every & (m.heights() >= 5) & (np.hypot(np.abs(X - 0.25) - 6, np.abs(Y - 0.5) - 6.25) < 0.4), "dark")
    elif trade == "works":
        _flat(m, every, "floor")
        _tread(m, (X > -7) & (Y > -7), "hdeck2")
        _cut(m, seam, "dark")
        if v:                                                  # an old oil stain
            stain = np.hypot(X - 2, (Y + 1) * 1.15) < 1.7 + 1.8 * _noise(m, 3, 12)
            _flat(m, stain | (np.hypot(X - 5.6, Y - 2) < 0.7), "grime")
    elif trade == "stone":
        _cobbles(m, rnd, ("rock2", "rock1", "rock3"), "ter_moss" if v else "leaf2")
    elif trade == "ops":                                       # bevelled dark plates, studs of light in some
        _flat(m, every, "floor3")
        q = np.abs(X) + np.abs(Y)
        _flat(m, q > 11.5, "floor2")
        m.col((q > 11) & (q < 11.6), 1.5, 2, 0)
        _cut(m, seam, "umbra_black2")
        if v:
            for x in (-5.5, 6):
                for y in (-5.5, 6):
                    HB.disc(m, x, y, 1.1, 1.5, 2, "umbra_black2")
                    HB.disc(m, x, y, 0.6, 1.5, 2, "neon_cyan2")
            for y in (-3, 0, 3):
                _cut(m, HB.rect(m, -4, y, 4, y + 1), "umbra_black")
    elif trade == "terrazzo":                                  # pale stone full of chips, thin brass between the slabs
        _flat(m, every, "rock3")
        for k in range(44):                                    # chips no brighter than the slab needs
            x, y, r, a = rnd.uniform(-7, 7.5), rnd.uniform(-7, 7.5), rnd.uniform(0.3, 1.0), rnd.uniform(0, 3)
            u, w = (X - x) * math.cos(a) + (Y - y) * math.sin(a), (Y - y) * math.cos(a) - (X - x) * math.sin(a)
            _flat(m, np.abs(u) + np.abs(w) * 1.6 < r, rnd.choice(("rock4", "rock2", "rock4", "rock2", "fabric_rust", "teal2")))
        _flat(m, seam, "brass")
    elif trade == "brick":                                     # firebricks, sooty where the feet go
        row = np.floor((Y + 8) / 4).astype(int)
        x = X + 8 + np.where(row % 2 == 0, 0, 4)
        n = (np.floor(x / 8).astype(int) * 5 + row * 3 + v * 2) % 4
        for i, t in enumerate(("fabric_rust", "rust", "fabric_rust", "rusty")):
            _flat(m, n == i, t)
        a, b = np.mod(x, 8), np.mod(Y + 8, 4)
        _cut(m, (a < 0.5) | (b < 0.5), "soot")
        worn = (np.minimum(a - 0.5, 8 - a) + np.minimum(b - 0.5, 4 - b)) < 1.0
        _cut(m, worn & (_noise(m, 4, 5 + v) > 0.45), "soot")   # corners gone here and there
        _flat(m, (_noise(m, 3, 31 + v) > 0.8) & (m.heights() == 4), "rusty")
    elif trade == "mosaic":                                    # small tiles laid as an eight-pointed star
        a, b = np.abs(np.floor(X) + 0.5), np.abs(np.floor(Y) + 0.5)
        star = np.minimum(np.maximum(a, b), (a + b) / 1.414)
        grout = (np.mod(X, 2) < 0.5) | (np.mod(Y, 2) < 0.5)
        for r, t, g in ((99, "floor3", "floor2"), (6.6, "corv_navy2" if v else "teal2", "dark" if v else "st_teal"),
                        (5.0, "bark", "bark2"), (2.4, "gold2", "ochre2")):
            _flat(m, (star < r) & ~grout, t)
            _flat(m, (star < r) & grout, g)
        _cut(m, seam, "bark2")
    elif trade == "decking":                                   # old deck plates, patched and painted over
        _flat(m, every, "gunmetal")
        worn = _noise(m, 3.2, 17 + v)
        if v:
            coat = (np.abs(X - 1) < 5) & (np.abs(Y) < 4)
            _flat(m, coat & (worn < 0.72), "ochre2")
            _flat(m, coat & (np.abs(X - 1) < 4) & (np.abs(Y) < 3) & (worn < 0.66), "rusty")
        else:
            m.col(HB.rect(m, 1.5, 2, 6, 6.5) & (X + Y < 11), 2, 2.5, "floor2")          # a patch riveted on
            _bolts(m, [(2.25, 2.75), (5.25, 2.75), (2.25, 5.75)], "steel2", 0.4)
            HB.dots(m, [(x, y, 2.5) for x, y in ((2, 2.5), (5, 2.5), (2, 5.5))], "steel2")
        _cut(m, (np.mod(X, 8) < 0.5) | (np.mod(Y, 8) < 0.5), "gunmetal2")
        _bolts(m, [(x, y) for x in (-6.5, -1.5, 1.5, 6.5) for y in (-6.5, -1.5, 1.5, 6.5) if v or x < 0 or y < 0], "steel2", 0.5)
    else:                                                      # office: a plain square with a line of the house colour
        _flat(m, every, "floor3")
        q = np.maximum(np.abs(X), np.abs(Y))
        _flat(m, (q < 5.5) & (q > 4), "orange2")
        _flat(m, (np.minimum(np.abs(X), np.abs(Y)) > 3.5) & (np.minimum(np.abs(X), np.abs(Y)) < 4) & (q < 5.5), "floor2")      # mitred
        _cut(m, seam, "floor2")
    return _matte(m)


def build_stage(trade):
    """The stage: the same trade, laid finer, with a livery inlay."""
    m = HB.tile(16, 16, 4)
    m.box(-8, -8, 0, 8, 8, 2, "floor2")
    rnd = random.Random(D.name_seed(trade) + 5)
    X, Y = HB.xy(m)
    every = np.ones_like(X, bool)
    seam = (X < -7.5) | (Y < -7.5)
    if trade == "timber":                                      # herringbone
        a = np.floor((X + 8) / 4).astype(int) % 2 == 0
        s = np.where(a, Y + np.mod(X, 4), Y - np.mod(X, 4)) + 32
        k = np.floor(s / 4).astype(int) % 4 + np.where(a, 0, 1)
        for i, t in enumerate(("wood_warm2", "bark", "wood_warm2", "bark", "wood_warm2")):
            _flat(m, k == i, t)
        _cut(m, np.mod(s, 4) < 0.5, "bark2")
        _cut(m, np.mod(X, 4) < 0.5, "bark2")
    elif trade == "tile":
        _flat(m, every, "rock4")
        _flat(m, (np.abs(X) < 2) & (np.abs(Y) < 2), "orange2")
        _flat(m, (np.mod(X, 4) < 0.5) | (np.mod(Y, 4) < 0.5), "rock2")
    elif trade == "stone":
        _planks(m, rnd, ("wood_warm2", "bark"), "ter_soil")
    elif trade == "office":
        _planks(m, rnd, ("bark", "bark2"), "dark", w=8)
    elif trade == "ops":                                       # a dark grating over lit cable
        bar = (np.mod(X, 4) < 1) | (np.mod(Y, 8) < 1)
        m.col(~bar, 0.5, 2, 0)
        m.col(~bar, 0.5, 1, "umbra_black")
        m.col(~bar & (np.abs(np.mod(X, 4) - 2.5) < 0.6), 1, 1.5, "umbra_black2")
        m.col(~bar & (np.abs(np.mod(X, 4) - 2.5) < 0.6) & (np.abs(np.mod(Y, 8) - 4.5) < 0.9), 1, 1.5, "neon_pink2")
        _flat(m, bar, "gunmetal")
        m.col(bar & (np.mod(X, 4) < 1) & (np.mod(Y, 8) < 1), 2, 2.5, "gunmetal")
    elif trade == "terrazzo":                                  # pale boards
        _planks(m, rnd, ("fabric_oat2", "wood_warm"), "bark", w=8)
    elif trade == "brick":                                     # tread plate with a worn edge
        _flat(m, every, "war_gun")
        _tread(m, Y > -5.5, "bare_metal")
        _flat(m, (Y < -6) & (_noise(m, 3, 8) < 0.74), "orange2")
        m.col((Y > -6) & (Y < -5.5), 1.5, 2, 0)
    elif trade == "mosaic":                                    # a carpet, gold along its lines
        _flat(m, every, "red2")
        q = np.abs(X) + np.abs(Y)
        weave = (np.mod(np.floor(X * 2) + np.floor(Y * 2), 4) == 0) & (np.mod(np.floor(X * 2), 2) == 0)
        _flat(m, weave, "war_red2")
        _flat(m, np.abs(q - 6.5) < 0.4, "gold2")
        _flat(m, np.abs(q - 5) < 0.3, "gold2")
        _flat(m, q < 2.6, "orange2")
        _flat(m, q < 1.1, "gold2")
        corner = np.abs(np.abs(X) - 8) + np.abs(np.abs(Y) - 8)                                # its fourth part in each tile
        _flat(m, (corner < 2.6) & (corner > 1.6), "gold2")
        _flat(m, corner < 1.1, "orange2")
    elif trade == "decking":                                   # pallet boards, gaps and all
        _planks(m, rnd, ("wood_warm2", "bark", "ochre2"), "soot")
    elif trade == "works":                                     # an open grating
        _flat(m, every, "hdeck2")
        slot = (np.mod(X + 8, 3.2) > 1.6) & (np.mod(Y + 8, 8) > 1.5) & (Y > -7) & (Y < 7.5)
        m.col(slot, 0.5, 2, 0)
        m.col(slot, 0.5, 1, "floor2")
        _cut(m, seam, "dark")
    else:
        _flat(m, every, "floor3")
        q = np.abs(X) + np.abs(Y)
        _cut(m, np.abs(q - 6) < 0.9, "orange2")
        _bolts(m, [(x, y) for x in (-5.75, 6.25) for y in (-5.75, 6.25)], "floor", 0.6)
        _cut(m, seam, "dark")
    return _matte(m)


def build_riser():
    m = HB.tile(16, 4, 6)
    m.box(-8, -1, 0, 8, 2, 5, "gunmetal2")
    m.box(-8, -1.5, 0, 8, -1, 0.5, "gunmetal")
    for x in (-7, -2, 3):                                      # three lights, each in a frame
        m.box(x - 0.5, -1.5, 1.5, x + 4.5, -1, 4, "gunmetal")
        m.box(x, -1.5, 2, x + 4, -1, 4, 0)
        m.box(x, -1, 2, x + 4, -0.5, 4, "window_dim")
        m.box(x + 1.5, -1, 2.5, x + 2.5, -0.5, 3.5, "window")
    m.box(-8, -2, 4, 8, 2, 6, "orange2")
    m.box(-8, -2, 5.5, 8, -1.5, 6, 0)                          # a rolled nose, and the grip behind it
    m.box(-8, -2, 5, 8, -1.5, 5.5, "orange")
    m.box(-8, -1.5, 5.5, 8, -1, 6, "orange")
    m.box(-7, 0, 5.5, 7.5, 0.5, 6, 0)
    m.box(-8, -2, 4, -7.5, 2, 6, "dark", only_solid=True)
    return m


# ================================================================ trenches


def _reeds(m, x, y, n, rnd, tall=2.6, tones=LEAVES):
    """A tuft of leaves arching out of one spot."""
    for _ in range(n):
        a, h = rnd.uniform(0, math.tau), rnd.uniform(0.6, 1) * tall
        p, q = (x, y, BED + 0.8), (x + math.cos(a) * 0.8, y + math.sin(a) * 0.6, BED + 1 + h)
        r = (x + math.cos(a) * 2.0, y + math.sin(a) * 1.4, BED + 1 + h * 0.75)
        t = rnd.choice(tones)
        m.bar(p, q, 0.42, t)
        m.bar(q, r, 0.42, t)


def _carp(m, x, y, a, coat, spot):
    """A carp just under the surface, nose towards a."""
    c, s = math.cos(a), math.sin(a)
    X, Y, Z = m._grid()
    u, v = (X - x) * c + (Y - y) * s, (Y - y) * c - (X - x) * s
    v = v - 0.35 * np.sin(u * 1.1)
    up = (Z > BED + 1) & (Z < BED + 1.5)
    w = np.where(u > 0.5, 1.0 - (u - 0.5) * 0.45, 1.0 - (0.5 - u) * 0.3)
    _fill(m, up & (u < 2.4) & (u > -2.2) & (np.abs(v) < w), coat)
    _fill(m, up & (u <= -1.8) & (u > -3.4) & (np.abs(np.abs(v) - (-1.8 - u) * 0.6) < 0.4), coat)        # tail
    _fill(m, up & (np.abs(u - 0.7) < 0.3) & (np.abs(v) < 1.7), coat)                                     # fins
    _fill(m, up & (((u > 1.0) & (u < 1.9)) | ((u > -1.2) & (u < -0.2))) & (np.abs(v) < np.minimum(w, 0.8)), spot)


def _gear(m, x, y, z, r, w, mat, teeth, hub):
    """A toothed wheel on a shaft that runs along x."""
    X, Y, Z = m._grid()
    d, a = np.hypot(Y - y, Z - z), np.arctan2(Z - z, Y - y)
    on = (X > x) & (X < x + w)
    rim = np.where(np.mod(a / math.tau * teeth, 1) < 0.5, r, r - 0.7)
    _fill(m, on & (d < rim), mat)
    _fill(m, (X > x - 0.5) & (X < x + w + 0.5) & (d < 1.5), hub)


def build_trench(trade, v):
    m = HB.tile(16, 16, CH)
    rnd = random.Random(D.name_seed(trade) + 41 + v)
    m.box(-8, -8, 0, 8, 8, CH, "gunmetal2")
    X, Y = HB.xy(m)
    Z = m._grid()[2]
    if trade in LOCAL:
        trade = {"terrazzo": "stone", "mosaic": "tile", "decking": "works"}.get(trade, trade)
    pit = HB.rect(m, -8, -6, 8, 6)
    m.col(pit, BED, CH, 0)
    # the far wall, the one the camera sees: plates and a lit line
    m.box(-8, 6, 1, 8, 6.5, CH - 1, "gunmetal")
    m.box(-8, 6, 10, 8, 6.5, 10.5, "dark")
    m.box(-8, 6, 11, 8, 6.5, 12, "window_dim")
    for x in (-7.5, 0.5):
        m.box(x, 5.5, BED, x + 0.5, 6, CH - 2, "steel2")
        HB.dots(m, [(x + 2, 6, 9), (x + 5.5, 6, 9)], "steel2")
    if trade in ("tile", "stone"):                             # a stream: carp, or ferns
        m.col(pit, 1, BED + 1, "liq_water")
        if trade == "tile":
            for x, y, a, c, s in ((-3.5, 2.5, 0.2, "orange", "ivory"), (3, -2, 2.8, "ivory", "war_red"), (4.5, 3, 0.5, "war_red", "ivory"))[v:v + 2]:
                _carp(m, x, y, a, c, s)
        for _ in range(3 if trade == "tile" else 8):
            y = rnd.choice((-4.3, 4.4)) + (0 if trade == "tile" else rnd.uniform(-0.6, 0.6))
            _reeds(m, rnd.uniform(-6.5, 6.5), y, 7, rnd, rnd.uniform(1.6, 3.4))
        for _ in range(3):
            HB.disc(m, rnd.uniform(-6.5, 6.5), rnd.choice((-3, 0.2, 4.6)), rnd.uniform(0.8, 1.3), BED + 1, BED + 1.5, rnd.choice(("leaf1", "leaf3")))
        for _ in range(5):                                     # pebbles along the bank
            r = rnd.uniform(0.6, 1.1)
            m.ellipsoid((rnd.uniform(-7.5, 7.5), rnd.choice((-5.4, 5.3)), BED + 0.9), (r * 1.3, r, r), rnd.choice(("rock2", "rock1", "rock3")))
    elif trade == "timber":                                    # raked gravel, stones and small lamps
        m.col(pit, 1, BED + 1, "fabric_oat2")
        stones = ((-3 + 5 * v, 1.5, 2.5), (1.2 + 3 * v, 1.0, 1.6))
        near = np.min([np.hypot(X - x, (Y - y) * 1.15) - r for x, y, r in stones], axis=0)
        wave = np.where(near < 2.6, near, Y + 0.9 * np.sin((X + 8) * math.tau / 16))
        rake = pit & (np.mod(wave, 1.5) < 0.5)
        m.col(rake, BED + 0.5, BED + 1, 0)
        m.col(rake, BED, BED + 0.5, "ter_sand")
        for (x, y, r), t in zip(stones, ("rock2", "rock1")):
            on = ((X[:, :, None] - x) / r) ** 2 + ((Y[:, :, None] - y) / (r * 0.8)) ** 2 + ((Z - BED - 0.8) / r) ** 2 + 0.25 * (F.noise3(m.g.shape, 3, 9 + v) - 0.5) < 1
            _fill(m, on, t)
            _fill(m, on & (F.noise3(m.g.shape, 3.4, 4 + v) > 0.68), "ter_moss")
        x = 5.5 - 9 * v                                        # a lantern
        m.box(x - 1, -3, BED + 1, x + 1, -1, BED + 1.5, "gunmetal")
        m.box(x - 0.75, -2.75, BED + 1.5, x + 0.75, -1.25, BED + 3, "lamp_amber")
        for dx in (-1, 0.5):
            for dy in (-3, -1.5):
                m.box(x + dx, dy, BED + 1.5, x + dx + 0.5, dy + 0.5, BED + 3, "gunmetal")
        m.box(x - 1, -3, BED + 3, x + 1, -1, BED + 3.5, "gunmetal")
        m.box(x - 0.5, -2.5, BED + 3.5, x + 0.5, -1.5, BED + 4, "gunmetal")
    elif trade == "steel":                                     # racked shells and belts of rounds
        m.col(pit, 1, BED + 1, "dark")
        m.box(-8, 1, BED + 1, 8, 4.5, BED + 1.5, "gunmetal")
        for i, x in enumerate((-6.4, -3.2, 0, 3.2, 6.4)):
            HB.disc(m, x, 2.8, 1.3, BED + 1.5, BED + 2, "gold2")
            HB.disc(m, x, 2.8, 1.1, BED + 2, BED + 3.5, "brass")
            tip = "war_red" if v else "steel"
            HB.disc(m, x, 2.8, 1.0, BED + 3.5, BED + 4, tip)
            HB.disc(m, x, 2.8, 0.6, BED + 4, BED + 4.5, tip)
        for x in np.arange(-7.75, 8, 1.6):                     # rounds in their links, points south
            m.bar((x + 0.5, -1, BED + 1.7), (x + 0.5, -3.6, BED + 1.7), 0.55, "brass")
            m.bar((x + 0.5, -3.8, BED + 1.7), (x + 0.5, -4.8, BED + 1.7), 0.5, "copper", r2=0.3)
        m.box(-8, -2.5, BED + 2, 8, -2, BED + 2.5, "gunmetal")
        m.box(-8, -1.25, BED + 1.5, 8, -0.75, BED + 2.5, "gunmetal")
    elif trade == "works":                                     # pipes, a turning shaft and its gears
        m.col(pit, 1, BED + 1, "soot")
        m.cylinder((-8, 3.2, BED + 2), 1.8, 16, "x", "copper")
        for x in (4.5 - 9 * v, 5.75 - 9 * v):                  # a flange pair
            m.cylinder((x, 3.2, BED + 2), 2.4, 0.75, "x", "brass")
        m.cylinder((-8, -2, BED + 2), 0.9, 16, "x", "steel")
        x = -3 + 6 * v
        _gear(m, x, -2, BED + 2, 3.5, 1.5, "brass", 14, "steel2")
        _gear(m, x + 2.5, -2, BED + 2, 2.5, 1.5, "steel2", 10, "gunmetal")
        for x in (-7, 6):                                      # its bearings
            m.box(x, -3.5, BED + 1, x + 1, -0.5, BED + 2.5, "gunmetal")
        q = 5.5 - 11 * v
        m.box(q - 1.5, 0, BED + 1, q + 1.5, 1.2, BED + 2, "gunmetal")
        m.dot(q + 0.75, 0.6, BED + 2, "lamp_green", 0.5)
        m.dot(q - 0.75, 0.6, BED + 2, "lamp_amber", 0.5)
    elif trade == "ops":                                       # tubes of neon and coolant between cables
        m.col(pit, 1, BED + 1, "umbra_black2")
        for y, c, r in ((-4.4, "gunmetal", 1.0), (-2, "neon_pink", 0.7), (0.4, "war_red2", 0.6), (2.6, "neon_cyan", 0.7), (4.6, "gunmetal", 1.0)):
            m.cylinder((-8, y, BED + 1.7), r, 16, "x", c)
            if r == 1.0:                                       # ribbed conduit
                _fill(m, (np.hypot(Y[:, :, None] - y, Z - BED - 1.7) < 1.05) & (np.mod(X, 2)[:, :, None] < 0.5), "umbra_black")
        for x in (-5 + 8 * v, 4 - 8 * v):
            m.box(x, -5.5, BED + 1, x + 1.5, 5.5, BED + 2.5, "steel2")
            m.box(x + 0.5, -5, BED + 2.5, x + 1, 5, BED + 3, "gunmetal")
            HB.dots(m, [(x + 0.5, y, BED + 3) for y in (-3.5, -1, 1.5, 4)], "steel")
    elif trade == "brick":                                     # a bed of coals, still going
        m.col(pit, 1, BED + 1, "soot")
        for _ in range(90):
            x, y, r = rnd.uniform(-7.5, 7.5), rnd.uniform(-5.4, 5.4), rnd.uniform(0.6, 1.2)
            m.ellipsoid((x, y, BED + 0.8), (r * 1.1, r, r), rnd.choice(("soot", "fire_deep", "soot", "fire_orange", "opt_iron2", "fire_red")))
        X3, Y3 = X[:, :, None], Y[:, :, None]
        crust = (F.noise3(m.g.shape, 3, 21 + v) > 0.62) & (np.abs(Y3) < 6) & (Z > BED) & (np.abs(X3) < 9)
        _fill(m, crust, "soot", only_solid=True)
    else:                                                      # cable runs and blinking racks
        m.col(pit, 1, BED + 1, "dark")
        for k, c in enumerate(("blue2", "war_red2", "olive", "ochre2")):
            y = -4.5 + k * 1.7
            b = y + 0.8 * (v - 0.5)
            m.bar((-8, y, BED + 1.5), (0, b, BED + 1.5), 0.55, c)
            m.bar((0, b, BED + 1.5), (8, y, BED + 1.5), 0.55, c)
        for x in (-5, 4):                                      # what ties them down
            m.box(x, -5.5, BED + 1, x + 0.5, 1.5, BED + 2.5, "gunmetal")
        m.box(-6, 2.5, BED, 6, 5.5, BED + 3, "gunmetal")
        m.box(-5.5, 3, BED + 3, 5.5, 5.5, BED + 3.5, "gunmetal2")
        for x in range(-5, 6, 2):                              # blades in the rack
            m.box(x - 0.5, 2.5, BED + 1.25, x + 1, 3, BED + 2.75, "dark")
            m.box(x - 0.25, 2, BED + 1.75, x + 0.25, 2.5, BED + 2.25, rnd.choice(("lamp_green", "lamp_amber", "cyan_dim", "gunmetal2")))
            m.box(x + 0.25, 2, BED + 1.75, x + 0.75, 2.5, BED + 2.25, "steel2")
            m.box(x - 0.5, 3.5, BED + 3, x + 0.5, 5, BED + 3.5, "dark")
    for x in (-8, 0):                                          # the grate you walk on
        m.box(x, -6, CH - 2, x + 1, 6, CH - 1, "gunmetal")
        m.box(x + 0.5, -6, CH - 1.5, x + 1, 6, CH - 1, "steel2")
    for x in (-3.75, 4.25):
        m.box(x, -6, CH - 1.5, x + 0.5, 6, CH - 1, "steel2")
    m.box(-8, 0, CH - 2, 8, 1, CH - 1, "steel2")
    m.paint_top(HB.rect(m, -8, -7, 8, -6) | HB.rect(m, -8, 6, 8, 7), "orange2", 0.5)
    for y in (-7.5, 7):                                        # a joint behind the painted lip, bolts in it
        m.box(-8, y, CH - 0.5, 8, y + 0.5, CH, 0)
    HB.dots(m, [(x, y, CH - 0.5) for x in (-6, -2, 2, 6) for y in (-6.75, 6.25)], "dark")
    return m


# ================================================================ overhead

HANG_L = 120


def _chain(m, x, y, z0, z1, mat="steel"):
    """Links seen flat and edge on in turn."""
    z, flat = z1, True
    while z > z0:
        lo = max(z - 1.5, z0)
        if flat:
            m.box(x - 0.75, y - 0.25, lo, x + 0.75, y + 0.25, z, mat)
            m.box(x - 0.25, y - 0.25, lo + 0.5, x + 0.25, y + 0.25, z - 0.5, 0)
        else:
            m.box(x - 0.25, y - 0.25, lo - 0.5, x + 0.25, y + 0.25, z + 0.5, mat)
        z, flat = z - 1.5, not flat


def _cord(m, x, y, z0, z1, mat="dark"):
    m.box(x - 0.25, y - 0.25, z0, x + 0.25, y + 0.25, z1, mat)


def _ball(m, x, y, z, r, mat, band=None, ry=None):
    """A globe, or a lantern with ribs of another tone round it."""
    X, Y, Z = m._grid()
    rx, rz = r if isinstance(r, tuple) else (r, r)
    on = ((X - x) / rx) ** 2 + ((Y - y) / (ry or rx)) ** 2 + ((Z - z) / rz) ** 2 <= 1
    _fill(m, on, mat)
    if band:
        _fill(m, on & (np.mod(Z - z + 20.25, 1.5) < 0.5), band)
    return on


def build_hang(trade):
    """A rail from wall to wall; its goods hang down to z = 0."""
    m = F.Model(HANG_L, 7, 24)
    m.soft = False
    rnd = random.Random(D.name_seed(trade) + 71)
    X, Y, Z = m._grid()
    h = HANG_L // 2
    rail = {"timber": "wood_warm2", "stone": "bark", "tile": "wood_warm2", "terrazzo": "brass", "mosaic": "bark"}.get(trade, "steel2")
    _fill(m, np.hypot(Y - 1, Z - 22) < 1.2, rail)                # a round rail, sleeves along it
    for x in range(-45, 46, 15):
        _fill(m, (np.abs(X - x) < 0.75) & (np.hypot(Y - 1, Z - 22) < 1.5) & (Z > 21), "gunmetal")
    for x in (-h, h - 2):
        m.block(x, -1, 19, x + 2, 3, 24, "gunmetal")
        HB.dots(m, [(x + 0.75, -1, z) for z in (19.75, 22.75)], "steel2")
    if trade == "timber":                                      # swags of cloth between globe lamps
        cloth = (("orange", "orange2"), ("fabric_oat", "fabric_oat2"), ("orange2", "orange"), ("fabric_oat2", "fabric_oat"))
        for k in range(6):
            c = -h + 12.5 + k * 19
            d = 5.5 * (1 - ((X - c) / 8.5) ** 2)
            lo, hi = 17 - d, 22 - d * 0.5
            fold = np.mod((Z - lo) / np.maximum(hi - lo, 0.5) * 3, 1)      # folds that gather at both ends
            on = (np.abs(X - c) < 8.5) & (Z > lo) & (Z < hi) & (Z < 21)
            _fill(m, on & (Y > -0.5) & (Y < 0.5), cloth[k % 4][0])
            _fill(m, on & (Y > -1) & (Y < -0.5) & (fold > 0.35), cloth[k % 4][0])
            _fill(m, on & (Y < -0.5) & (Y > -1) & (fold > 0.35) & (fold < 0.55), cloth[k % 4][1])
            _fill(m, on & (Y > -1) & (Y < 0.5) & (Z < lo + 0.75), cloth[k % 4][1])                   # hem
        for k in range(5):
            x = -h + 22.5 + k * 19
            _cord(m, x, 0.25, 12, 21)
            _ball(m, x, 0.25, 10, 2.4, "lamp_amber")
            m.box(x - 1, -0.75, 12, x + 1, 1.25, 12.75, "gold2")
    elif trade == "tile":                                      # paper lanterns and copper pans
        for k in range(9):
            x = -h + 9.5 + k * 12.8
            z = 13 + 2 * (k % 3)
            _cord(m, x, 0, z, 21)
            if k % 2 == 0:
                _ball(m, x, 0, z - 3, (3.6, 3.4), "orange" if k % 4 else "war_red", "window_dim", ry=3.0)
                _ball(m, x, -1.9, z - 3, (1.3, 1.6), "lamp_amber", ry=1.0)
                for dz in (-0.25, -7):
                    m.block(x - 1.5, -1.25, z + dz, x + 1.5, 1.25, z + dz + 0.75, "gold2")
                _cord(m, x, 0, z - 9, z - 7, "gold2")
                m.box(x - 0.5, -0.5, z - 9.5, x + 0.5, 0.5, z - 8, "war_red" if k % 4 else "orange")
            else:                                              # its handle up the cord, its bottom to you
                m.box(x - 0.5, -0.25, z - 0.5, x + 0.5, 0.25, z + 3.5, "gunmetal")
                HB.wheel(m, x, z - 2, 2.8, -0.5, 1, "copper")
                HB.wheel(m, x, z - 2, 2.8, -1, -0.5, "copper", 2.2)
                HB.wheel(m, x, z - 2, 1.6, -1, -0.5, "brass", 1.1)
                HB.wheel(m, x, z - 2, 0.6, -1, -0.5, "brass")
    elif trade == "steel":                                     # spotlights, and chained targets and plates
        for k in range(7):
            x = -h + 11.5 + k * 16.3
            m.box(x - 0.5, -0.5, 17, x + 0.5, 0.5, 21, "gunmetal")
            m.block(x - 2, -2, 12.5, x + 2, 2, 17, "gunmetal2", r=1)
            for z in (14.75, 15.75):                           # cooling fins
                m.box(x - 2.5, -2, z, x + 2.5, 1.5, z + 0.5, "gunmetal")
            m.block(x - 2.5, -3, 11.5, x + 2.5, 1, 13.5, "gunmetal", r=1)
            m.box(x - 1.5, -3, 11.5, x + 1.5, 0, 13, "lamp_amber")
        for k in (0, 2, 3, 5):
            x = -h + 19 + k * 16.3
            if k % 2:
                _chain(m, x, 0, 11, 21)
                HB.wheel(m, x, 7, 4.4, -0.5, 1, "ivory")
                HB.wheel(m, x, 7, 4.4, -1, 1, "gunmetal", 3.9)
                HB.wheel(m, x, 7, 3.2, -1, 0, "orange", 2.2)
                HB.wheel(m, x, 7, 0.9, -1, 0, "war_red")
                HB.dots(m, [(x + dx, -0.5, 7 + dz) for dx, dz in ((1, 0.5), (-1.5, 1), (0.5, -2), (2.5, 2))], "dark")
            else:
                for dx in (-2.5, 2.5):
                    _chain(m, x + dx, 0, 12, 21)
                slope = np.clip((6 - Z) * 0.9, 0, 9)           # a breastplate: square shoulders, a narrow foot
                on = (np.abs(X - x) < 4 - slope) & (Z > 3) & (Z < 12) & ~((np.abs(X - x) < 1.3) & (Z > 10.5))
                _fill(m, on & (np.abs(Y) < 0.75), "orange2")
                _fill(m, on & (Y > -1.5) & (Y < 0) & (np.abs(X - x) < 3 - slope) & (Z < 11) & (Z > 3.5), "orange")
                _fill(m, on & (Y > -2) & (Y < 0) & (np.abs(X - x) < 0.5) & (Z < 10) & (Z > 4), "steel2")
                _fill(m, on & (Y > -1.5) & (Y < -1) & (np.abs(Z - 7) < 0.3), "orange2")
                HB.dots(m, [(x + dx, -1, 11) for dx in (-3.25, 2.75)], "steel")
    elif trade == "works":                                     # a chain hoist with engine parts on hooks
        for k in range(6):
            x = -h + 13 + k * 18.8
            c = "opt_yellow2" if k % 3 == 0 else "gunmetal"
            m.block(x - 3, -2, 18, x + 3, 2.5, 21, c)
            m.box(x - 2.5, -2.5, 18.5, x + 2.5, -2, 20.5, "gunmetal2")
            HB.wheel(m, x, 19.5, 1.0, -3, -2, "steel")
            low = (10, 12, 9)[k % 3]
            _chain(m, x, -0.25, low, 18)
            if k % 3 == 0:                                     # a turbine disc
                z = low - 4
                a, d = np.arctan2(Z - z, X - x), np.hypot(X - x, Z - z)
                _fill(m, (d < 4.6) & (Y > -1) & (Y < 1), "gunmetal")
                blade = np.mod(a / math.tau * 14 + d * 0.12, 1) < 0.55
                _fill(m, (d < 4.1) & blade & (Y > -1.5) & (Y < 0), "steel")
                _fill(m, (d < 4.6) & (d > 4.0) & (Y > -2) & (Y < 1), "steel2")
                _fill(m, (d < 1.8) & (Y > -2) & (Y < 0), "orange")
                _fill(m, (d < 0.9) & (Y > -2.5) & (Y < 0), "steel2")
            elif k % 3 == 1:                                   # a coil of hose
                z = low - 4
                for y, r in ((-1.2, 3.4), (0.4, 3.2)):
                    _fill(m, np.hypot(np.hypot(X - x, Z - z) - r, Y - y) < 0.95, "orange2")
                m.box(x - 0.75, -2.5, z + 2, x + 0.75, 1.5, z + 2.75, "dark")
                m.bar((x + 3.4, -1.2, z - 0.5), (x + 3.4, -1.2, z - 4), 0.8, "orange2")
                m.box(x + 2.75, -2, z - 4.5, x + 4, -0.5, z - 3.5, "brass")
            else:                                              # a work lamp
                m.block(x - 5, -2, low - 2.5, x + 5, 1, low, "gunmetal2")
                m.box(x - 4, -2.5, low - 4, x + 4, 0, low - 2, "lamp_amber")
                for q in (-4.5, -1.75, 1.25, 4):               # the cage round its tube
                    m.box(x + q, -3, low - 4, x + q + 0.5, 0.5, low - 2, "gunmetal")
    elif trade == "stone":                                     # baskets trailing vines
        for k in range(8):
            x = -h + 9 + k * 14.6
            z = 12 + 2 * (k % 2)
            r = 2.2 + np.clip(Z - z + 3, 0, 3) * 0.35
            on = (np.hypot(X - x, (Y + 0.2) * 1.3) < r) & (Z > z - 3) & (Z < z)
            _fill(m, on, "bark")
            _fill(m, on & (np.mod(np.floor((X - x) / 1.0) + np.floor((Z - z) / 0.5), 2) == 0), "wood_warm2")     # woven
            _fill(m, on & (Z > z - 0.5), "bark2")
            for s in (-2.6, 2.6):
                m.bar((x + s, 0, z), (x, 0.3, 20.8), 0.36, "dark")
            blobs = [((x + rnd.uniform(-2, 2), rnd.uniform(-1.2, 1), z + 0.8), (1.7, 1.6, 1.5)) for _ in range(5)]
            on = HB.leaves(m, blobs, seed=k + 3, zmin=z - 0.5)
            HB.flowers(m, on, 4, rnd, ("ter_flower",), 0.5)
            for q in (-2.4, -0.8, 0.9, 2.3):
                HB.vine(m, x + q, -2.2, rnd.uniform(1, 6), z, rnd, bloom="ter_flower")
    elif trade == "ops":                                       # a lit truss: neon tubes and looped cable
        m.box(-h + 2, 0, 17, h - 2, 1, 18, "gunmetal2")
        m.box(-h + 2, 0, 17, h - 2, 0.5, 17.5, "gunmetal")
        for i, x in enumerate(np.arange(-h + 2, h - 8, 6)):
            _cord(m, x + 0.5, 0.5, 18, 21, "gunmetal")
            a, b = (18, 21) if i % 2 else (21, 18)
            m.bar((x + 0.5, 0.5, a), (x + 6.5, 0.5, b), 0.42, "gunmetal")
        for k in range(6):
            x = -h + 6 + k * 19
            m.bar((x, -0.5, 15.6), (x + 13, -0.5, 15.6), 0.62, "neon_pink" if k % 2 else "neon_cyan")
            for q in (x - 1, x + 13):
                m.block(q, -1.25, 14.75, q + 1, 1, 18, "steel2")
            m.sag((x + 9, 0.7, 16.6), (x + 18.5, 0.7, 16.6), 4, 0.42, "dark")
    elif trade == "terrazzo":                                  # milk-glass globes on brass stems
        for k in range(8):
            x = -h + 9.5 + k * 14.6
            z = 12 + 3 * (k % 2)
            _cord(m, x, 0.5, z, 21, "brass")
            m.box(x - 0.5, 0, 20, x + 0.5, 1, 21, "gold2")
            _ball(m, x, 0.5, z - 3, (3.2, 3.2), "lamp_white", ry=3.0)
            m.block(x - 1.5, -1, z - 0.5, x + 1.5, 2, z + 0.25, "gold2", r=1)
            m.block(x - 0.75, -0.25, z + 0.25, x + 0.75, 1.25, z + 1.25, "brass")
            _fill(m, (np.abs(Z - z + 3) < 0.3) & (np.hypot(X - x, Y - 0.5) < 3.4) & (np.hypot(X - x, Y - 0.5) > 2.7), "gold2")
    elif trade == "brick":                                     # small banners, and lamps in cages
        for k in range(8):
            x = -h + 9.5 + k * 14.6
            if k % 2 == 0:
                c = ("war_red2", "olive2")[(k // 2) % 2]
                foot = 8 + np.abs(X - x) * 0.8 + 0.5 * (np.mod(X * 1.7, 2) < 0.6)           # a frayed point
                on = (np.abs(X - x) < 4.5) & (Z > foot) & (Z < 20.5)
                fold = 0.5 * (np.sin((X - x) * 1.6) > 0.2)
                _fill(m, on & (Y > -fold) & (Y < 1 - fold), c)
                _fill(m, on & (Y > -0.5) & (Y < 1) & (Z < foot + 0.75), "ochre2")
                q = np.abs(X - x) * 1.4 + np.abs(Z - 14.5)
                _fill(m, (q < 2.8) & (Y > -1) & (Y < 0), "ochre")
                _fill(m, (q < 1.4) & (Y > -1) & (Y < 0), c)
                m.box(x - 5, -0.5, 20, x + 5, 0.5, 21, "gunmetal")
            else:
                _chain(m, x, 0, 14, 21)
                m.block(x - 2, -2, 13, x + 2, 2, 14, "war_gun2", r=1)
                m.block(x - 2.5, -2.5, 12.5, x + 2.5, 2, 13, "war_gun2", r=1)
                m.block(x - 1.5, -1.5, 8, x + 1.5, 1.5, 12.5, "lamp_amber", r=1)
                for q in (-2, 1.5):                     # bars
                    m.box(x + q, -2.25, 7.5, x + q + 0.5, -1.75, 12.5, "war_gun2")
                m.box(x - 2, -2.25, 10, x + 2, -1.75, 10.5, "war_gun2")
                m.block(x - 2, -2.25, 7, x + 2, 1.5, 7.75, "war_gun2", r=1)
    elif trade == "mosaic":                                    # lanterns of coloured glass at every height
        for k in range(11):
            x = -h + 8.5 + k * 10.4
            z = 10 + (k * 5) % 8
            _cord(m, x, 0.5, z + 3, 21, "brass")
            on = _ball(m, x, 0, z, (2.6, 3.2), ("lamp_amber", "neon_red2", "teal_glow", "lamp_white")[k % 4], ry=2.4)
            a = np.arctan2(Y, X - x)
            _fill(m, on & (np.hypot((X - x) / 2.6, Y / 2.4) > 0.3) & (np.mod(a / math.tau * 8 + 0.12, 1) < 0.2), "gold2")      # the leading
            _fill(m, on & (np.abs(Z - z) < 0.3), "gold2")
            m.block(x - 1.25, -1, z + 2.5, x + 1.25, 1, z + 3.25, "gold2")
            m.block(x - 0.75, -0.5, z + 3.25, x + 0.75, 1, z + 4, "gold2")
            m.box(x - 0.75, -0.5, z - 3.5, x + 0.75, 0.5, z - 3, "gold2")
            _cord(m, x, 0, z - 5, z - 3.5, "gold2")
    elif trade == "decking":                                   # bare bulbs on one long cable, and things kept out of the way
        for k in range(5):
            x0 = -h + 3.5 + k * 23
            xs = np.linspace(0, 22.5, 24)
            line = [(x0 + i, 0, 20.5 - 5 * (1 - ((i - 11.25) / 11.25) ** 2)) for i in xs]
            for p, q in zip(line, line[1:]):
                m.bar(p, q, 0.42, "dark")
            for i in (5, 11, 17):
                z = 20.5 - 5 * (1 - ((i - 11.25) / 11.25) ** 2)
                _ball(m, x0 + i, 0, z - 2.4, (1.4, 1.7), "lamp_amber")
                m.box(x0 + i - 0.5, -0.5, z - 1.25, x0 + i + 0.5, 0.5, z, "gunmetal")
        for k in (0, 1, 2, 3):
            x = -h + 25 + k * 23
            if k % 2:                                          # a coil of line
                _cord(m, x, 0.25, 17, 21)
                for y, r in ((-0.6, 3.4), (0.5, 3.1)):
                    _fill(m, np.hypot(np.hypot(X - x, Z - 14) - r, Y - y) < 0.75, "ochre2")
                m.box(x - 0.75, -1.5, 16.5, x + 0.75, 1.5, 17.25, "bark2")
            else:                                              # a stowed crate
                for q in (-3, 3):
                    _cord(m, x + q, 0, 19, 21)
                m.block(x - 4, -1, 11, x + 4, 1, 19, "teal2")
                m.box(x - 3.5, -1, 11.5, x + 3.5, -0.5, 18.5, 0)
                m.box(x - 3.5, -0.5, 11.5, x + 3.5, 0, 18.5, "teal2")
                for q in (-2.25, 1.75):
                    m.box(x + q, -1, 11.5, x + q + 0.5, -0.5, 18.5, "teal2")
                m.box(x - 3, -1.5, 14, x + 3, -0.5, 16, "stencil")
                m.box(x - 2.25, -1.5, 14.75, x + 1, -1, 15.25, "dark")
                HB.dots(m, [(x + a, -1.5, b) for a in (-4, 3.5) for b in (11, 18.5)], "steel2")
    else:                                                      # brass lamps and hung notice boards
        for k in range(7):
            x = -h + 11.5 + k * 16.3
            if k % 2 == 0:
                _cord(m, x, 0.5, 14, 21)
                X2, Y2 = HB.xy(m)
                d = np.hypot(X2 - x, Y2)
                for i in range(8):                             # a bell of a shade
                    m.col(d < 1.2 + i * 0.36, 13.5 - i * 0.5, 14 - i * 0.5, "brass")
                m.col((d < 3.8) & (d > 3.1), 9.5, 10, "gold2")
                m.box(x - 0.75, -0.25, 14, x + 0.75, 1.25, 15, "gold2")
                _ball(m, x, -0.4, 9.6, 1.4, "lamp_amber")
            else:
                for q in (-5, 5):
                    _cord(m, x + q, 0.5, 15, 21)
                m.block(x - 6.5, -1, 5, x + 6.5, 1, 15, "gunmetal2")
                m.box(x - 6, -1, 5.5, x + 6, -0.5, 14.5, 0)
                m.box(x - 6, -0.5, 5.5, x + 6, 0, 14.5, "corv_navy2")
                m.box(x - 4.5, -0.5, 12, x + 2.5, 0, 12.75, "window_dim")
                m.box(x - 5, -0.5, 10.75, x + 5, 0, 11, "corv_navy")
                for z, c, ends in ((9.5, "orange", (2, 4.5)), (8, "window_dim", (-1.5, 3)), (6.5, "window_dim", (0.5, 4))):
                    m.box(x - 4.5, -0.5, z, x - 3.5, 0, z + 0.5, c)
                    m.box(x - 3, -0.5, z, x + ends[0], 0, z + 0.5, c)
                    m.box(x + ends[1], -0.5, z, x + 5, 0, z + 0.5, c)
    return m


# =================================================================== walls


def build_wall(st):
    """Between two shops, beside their counters only: full height at the
    back, a step down at its end, a light set in each step. In front of it
    you walk straight from shop to shop."""
    s = D.STYLES[st]
    m = HB.tile(5, 34, 30)
    for y0, y1, z in ((-2, 17, 28), (-17, -2, 18)):
        m.box(-2, y0, 0, 2, y1, z, s["body"])
        m.box(-2.5, y0, z - 2, 2.5, y1, z - 0.5, s["dark"])               # the cap stands over it
        m.box(-2, y0, z - 0.5, 2, y1, z, s["dark"])
        m.paint_top(HB.rect(m, -2.5, y0, 2.5, y1) & ~HB.rect(m, -2, y0, 2, y1), s["body"], 0.5)
        m.box(-1, y0 + 2.5, z - 0.5, 1, y1 - 1, z, 0)                     # a channel along it, a stud light now and then
        m.box(-1, y0 + 2.5, z - 1, 1, y1 - 1, z - 0.5, s["dark"])
        for y in range(y0 + 3, y1 - 2, 6):
            m.box(-0.5, y, z - 1, 0.5, y + 1, z, s["dim"])
            m.box(-1, y - 0.5, z - 0.5, 1, y, z, s["trim"])
            m.box(-1, y + 1, z - 0.5, 1, y + 1.5, z, s["trim"])
        m.box(-2, y0, z - 0.5, 2, y0 + 2, z, s["trim"])
        # its end, the face the camera sees
        m.box(-2, y0, z - 0.5, 2, y0 + 0.5, z, 0)
        m.box(-2, y0, z - 2.5, 2, y0 + 0.5, z - 2, s["trim"])
        m.box(-1.5, y0, max(z - 7, 1), 1.5, y0 + 0.5, z - 2.5, 0)
        m.box(-1.5, y0 + 0.5, max(z - 7, 1), 1.5, y0 + 1, z - 2.5, s["dark"])
        m.box(-1, y0 + 0.5, max(z - 6, 2), 1, y0 + 1, z - 3, s["glow"])
        m.box(-1.5, y0, z - 4.75, 1.5, y0 + 0.5, z - 4.25, s["trim"])
        HB.dots(m, [(x, y0, z - 8.5) for x in (-1.5, 1)], s["trim"])
        for y in np.arange(y0 + 5, y1 - 1, 5):                            # plate joints down both sides
            for x in (-2, 1.5):
                m.box(x, y, 1, x + 0.5, y + 0.5, z - 2, 0)
    m.box(-2.5, -17, 0, 2.5, 17, 1.5, s["dark"])
    m.box(-2, -17, 2, 2, -16.5, 9, s["body"])
    m.box(-1.5, -17, 3, 1.5, -16.5, 8, 0)
    m.box(-1.5, -16.5, 3, 1.5, -16, 8, s["dark"])
    m.block(-2, -17, 18, 2, -14, 20, s["trim"], r=1)
    m.box(-1, -16, 19.5, 1, -15, 20, s["dark"])
    return m


def build_wall_low(st):
    s = D.STYLES[st]
    m = HB.tile(5, 34, 10)
    m.box(-2, -17, 0, 2, 17, 8, s["body"])
    m.box(-2.5, -17, 0, 2.5, 17, 1.5, s["dark"])
    m.box(-2.5, -17, 7, 2.5, 17, 7.5, s["dark"])
    m.box(-2, -17, 7.5, 2, 17, 8, s["trim"])
    m.box(-1.5, -14, 7.5, 1.5, 14, 8, s["dark"])
    m.box(-1, -14, 7.5, 1, 14, 8, 0)
    m.box(-1, -14, 7, 1, 14, 7.5, s["dark"])
    for y in range(-12, 14, 8):
        m.box(-0.5, y, 7, 0.5, y + 1, 8, s["dim"])
        m.box(-1, y - 0.5, 7.5, 1, y, 8, s["trim"])
        m.box(-1, y + 1, 7.5, 1, y + 1.5, 8, s["trim"])
    for y in (-17, 14):
        m.block(-2, y, 8, 2, y + 3, 9.5, s["body"])
        m.block(-1.5, y + 0.5, 9.5, 1.5, y + 2.5, 10, s["body"])
        m.box(-2, y, 9, 2, y + 0.5, 9.5, s["trim"], only_solid=True)
    for y in range(-10, 12, 5):
        for x in (-2, 1.5):
            m.box(x, y, 1.5, x + 0.5, y + 0.5, 7, 0)
    m.box(-1.5, -17, 2.5, 1.5, -16.5, 6.5, 0)
    m.box(-1.5, -16.5, 2.5, 1.5, -16, 6.5, s["dark"])
    m.box(-1, -16.5, 3, 1, -16, 6, s["glow"])
    m.box(-1.5, -17, 4.25, 1.5, -16.5, 4.75, s["trim"])
    return m


def build_bar(st):
    """Across the gap between a counter and the shop's side wall: a solid
    barrier as high as the counter (11 voxels), so what you can't walk into
    looks it. 45 long (showroom.gd _counter), a post at each end."""
    s = D.STYLES[st]
    m = HB.tile(45, 6, 13)
    m.box(-22.5, -2, 0, 22.5, 2, 10, s["body"])
    m.box(-22.5, -3, 0, 22.5, 3, 1.5, s["dark"])                     # kick plate
    m.box(-22.5, -2.5, 1.5, 22.5, 2.5, 2, s["dark"])
    for y in (-1, 1):                                                # both sides are seen
        for k in range(4):                                           # sunk panels, a lit line in each
            x = -20.5 + k * 10.5

            def face(x0, z0, x1, z1, a, b, mat):
                m.box(x0, min(y * a, y * b), z0, x1, max(y * a, y * b), z1, mat)
            face(x, 3, x + 9, 8, 1, 2, 0)
            face(x, 3, x + 9, 8, 0.5, 1, s["dark"])
            face(x + 0.5, 3.5, x + 8.5, 7.5, 1, 1.5, s["body"])
            face(x + 1, 4.5, x + 8, 6.5, 1, 1.5, 0)
            face(x + 1.5, 5, x + 7.5, 6, 0.5, 1, s["glow"])
            HB.dots(m, [(x + q, -1.5 if y < 0 else 1, 3.5) for q in (0.5, 8)], s["trim"])
    m.box(-22.5, -3, 9, 22.5, 3, 10.5, s["trim"])                    # the cap you lean on, its edges rolled
    m.box(-22.5, -2.5, 10.5, 22.5, 2.5, 11, s["trim"])
    m.box(-19, -2, 10.5, 19, 2, 11, s["dark"])
    m.box(-22.5, -3, 9, 22.5, -2.5, 9.5, 0)
    for x0 in (-22.5, 19.5):
        m.block(x0, -3, 0, x0 + 3, 3, 12, s["body"])
        m.box(x0 + 1, -3, 3, x0 + 2, -2.5, 8, s["dark"])
        m.block(x0, -3, 12, x0 + 3, 3, 12.5, s["trim"])
        m.block(x0 + 0.5, -2.5, 12, x0 + 2.5, 2.5, 13, s["body"])
    return m


def build_ledge(st):
    s = D.STYLES[st]
    m = HB.tile(16, 4, 8)
    m.box(-8, -1, 0, 8, 2, 6, s["body"])
    m.box(-8, -1.5, 0, 8, -1, 1, s["dark"])
    m.box(-6.5, -1, 1.5, 6.5, -0.5, 3.5, s["dark"])                  # a slot, its light at the back
    m.box(-6.5, -1, 1.5, 6.5, -0.5, 3.5, 0)
    m.box(-6.5, -0.5, 1.5, 6.5, 0, 3.5, s["dark"])
    m.box(-6, -0.5, 2, 6, 0, 3, s["dim"])
    m.box(-8, -2, 5, 8, 2, 7, s["dark"])
    m.box(-8, -2, 6.5, 8, -1.5, 7, 0)
    m.box(-8, -2, 5, 8, -1.5, 5.5, 0)
    m.box(-8, -1.5, 6.5, 8, -1, 7, s["trim"])
    m.box(-8, -2, 6, 8, -1.5, 6.5, s["trim"])
    m.box(-7, 0.5, 6.5, 8, 1, 7, 0)
    m.box(-8, -2, 0, -7, 2, 7, s["trim"], only_solid=True)
    m.box(-7, -1, 0, -6.5, -0.5, 6, 0)
    return m


def build_room(trade):
    """A city shop's whole floor in one piece, laid in its shell
    (vx_city_shop_shell, 8 x 5 tiles): floor, stage, riser and trench. Its
    floor level is CH voxels up."""
    m = HB.tile(120, 80, CH + 6)

    def lay(t, x0, y0, z0):                                    # world voxels from the south-west corner
        i, j, k = int(x0 * 2), int(y0 * 2), int(z0 * 2)
        a, b, top = max(i, 0), min(i + t.sx, m.sx), min(t.sz, m.sz - k)
        part = t.g[a - i:b - i, :, :top]
        dst = m.g[a:b, j:j + t.sy, k:k + top]
        dst[part > 0] = part[part > 0]
        return slice(a, b), slice(j, j + t.sy)

    for i in range(8):
        for r in range(5):                                     # r: tiles from the back wall
            trench = r == 4 and 0 < i < 7
            if r < 2:
                t, dz = build_stage(trade), CH + 2
            elif trench:
                t, dz = build_trench(trade, i % 2), 0
            else:
                t, dz = build_floor(trade, (i * 5 + r * 3) % 4 == 0), CH - 2
            at = lay(t, i * 16 - 4, 64 - r * 16, dz)
            if not trench:                                     # solid below the paving
                m.g[at[0], at[1], :dz * 2] = M["floor2"]
    for i in range(8):
        lay(build_riser(), i * 16 - 4, 46, CH - 2)
    m.g[:, :8, :] = 0                                          # the shell's own lit sill shows here
    m.g[:, 8:10, :CH * 2] = M["dark"]
    return m


MODELS = {"vx_sd_riser": build_riser}
for _t in TRADES + LOCAL:
    for _v in range(2):
        _x = "_v2" if _v else ""
        MODELS["vx_sd_floor_%s%s" % (_t, _x)] = lambda t=_t, v=_v: build_floor(t, v)
        MODELS["vx_sd_trench_%s%s" % (_t, _x)] = lambda t=_t, v=_v: build_trench(t, v)
    MODELS["vx_sd_stage_%s" % _t] = lambda t=_t: build_stage(t)
    if _t in TRADES:
        MODELS["vx_sd_room_%s" % _t] = lambda t=_t: build_room(t)
    MODELS["vx_sd_hang_%s" % _t] = lambda t=_t: build_hang(t)
for _s in D.STYLES:
    for _n, _b in (("wall", build_wall), ("wall_low", build_wall_low), ("ledge", build_ledge), ("bar", build_bar)):
        if _s == "oruun" and _n != "bar":
            continue                                         # the quarter uses the plain ones
        MODELS["vx_sd_%s%s" % (_n, "_" + _s if _s else "")] = lambda s=_s, b=_b: b(s)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_sd_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
