"""Galaxy at Large: SHOP DEPTH kit (stations/shop_depth.gd). What makes a
station or city shop a room with levels instead of a coloured carpet: walls
beside the counters between neighbours, a floor of its trade's own material, a
raised stage with a lit riser, a grated trench across the entrance with the
trade's workings in it, and a rail overhead with things hung from it.

Run from the repo root:
    python3 art/voxel/pipeline/shop_depth.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. "orange" and
"orange2" take the shop's livery. Trades (TRADES): timber (barber, clothes,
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
_gilt; see depth.py STYLES).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import depth as D  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
line3 = KL.line3
vox = D.vox
TRADES = ("timber", "tile", "steel", "works", "stone", "office", "ops")
# what the stations' own shops (stations/local_shops.gd) stand on instead: one a
# culture (shop_depth.gd LOCAL): the Concord, the Clans, the free ports, the rest
LOCAL = ("terrazzo", "brick", "mosaic", "decking")
CH, BED = D.CH, D.BED


# ================================================================== floors


def _planks(m, rnd, tones, joint, w=4):
    X, Y = K.xy(m)
    for r, y0 in enumerate(range(-8, 8, w)):
        band = (Y > y0) & (Y < y0 + w)
        cut = rnd.choice((-5, -2, 2, 5))
        for side in (X < cut, X >= cut):
            m.g[band & side, 1] = M[rnd.choice(tones)]
        m.g[band & (Y < y0 + 1), 1] = M[joint]
        m.g[band & (np.abs(X - cut - 0.5) < 0.6), 1] = M[joint]


def _cobbles(m, rnd, tones, joint, n=11):
    X, Y = K.xy(m)
    pts = [(rnd.uniform(-8, 8), rnd.uniform(-8, 8)) for _ in range(n)]
    d = np.stack([np.hypot(X - a, Y - b) for a, b in pts])
    near = d.argmin(axis=0)
    s = np.sort(d, axis=0)
    for i in range(n):
        m.g[near == i, 1] = M[tones[i % len(tones)]]
    m.g[(s[1] - s[0]) < 1.0, 1] = M[joint]


def build_floor(trade, v):
    m = V.Model(16, 16, 4)
    m.box(-8, -8, 0, 8, 8, 2, "floor2")
    rnd = random.Random(D.name_seed(trade) + v * 13)
    X, Y = K.xy(m)
    edge = (X < -7) | (Y < -7)
    if trade == "timber":
        _planks(m, rnd, ("bark", "bark", "wood_warm2"), "bark2")
    elif trade == "tile":
        odd = (np.floor(X / 8) + np.floor(Y / 8)) % 2 == 0
        m.g[odd, 1] = M["rock2"]
        m.g[~odd, 1] = M["floor3"]
        m.g[(np.floor(X) % 8 == 0) | (np.floor(Y) % 8 == 0), 1] = M["floor2"]
    elif trade == "steel":
        m.g[:, :, 1] = M["floor3"]
        m.g[edge, 1] = M["dark"]
        m.g[(np.abs(X) < 5) & (np.floor(Y) % 3 == 0) & (np.abs(Y) < 5), 1] = M["floor2"]   # rubber ribs
        for x in (-5.5, 6.5):
            for y in (-5.5, 6.5):
                vox(m, x, y, 1, "steel2")
    elif trade == "works":
        m.g[:, :, 1] = M["floor"]
        dia = ((np.floor(X) + np.floor(Y)) % 4 == 0) & (np.floor(X) % 2 == 0)              # tread plate
        m.g[dia, 1] = M["hdeck2"]
        m.g[edge, 1] = M["dark"]
        if v:
            K.vox(m, 3.5, 3.5, 1, "grime")
            m.g[(np.hypot(X - 2, Y + 1) < 2.4), 1] = M["grime"]                             # an old oil stain
    elif trade == "stone":
        _cobbles(m, rnd, ("rock2", "rock1", "rock3"), "ter_moss" if v else "leaf2")
    elif trade == "ops":                                       # bevelled dark plates, studs of light in some
        m.g[:, :, 1] = M["floor3"]
        m.g[np.abs(X) + np.abs(Y) > 11.5, 1] = M["floor2"]
        m.g[edge, 1] = M["umbra_black2"]
        if v:
            for x in (-5.5, 6.5):
                for y in (-5.5, 6.5):
                    vox(m, x, y, 1, "neon_cyan2")
            m.g[(np.abs(X) < 4) & (np.floor(Y) % 3 == 0) & (np.abs(Y) < 4), 1] = M["umbra_black"]
    elif trade == "terrazzo":                                  # pale stone full of chips, thin brass between the slabs
        m.g[:, :, 1] = M["rock3"]
        for _ in range(9):                                     # chips no brighter than the slab needs
            x, y = rnd.randint(-7, 6), rnd.randint(-7, 6)
            c = M[rnd.choice(("rock4", "rock2", "rock4", "fabric_rust", "teal2"))]
            m.g[(np.floor(X) >= x) & (np.floor(X) <= x + rnd.randint(0, 1)) & (np.floor(Y) >= y) & (np.floor(Y) <= y + 1), 1] = c
        m.g[edge, 1] = M["brass"]
    elif trade == "brick":                                     # firebricks, sooty where the feet go
        row = np.floor((Y + 8) / 4).astype(int)
        x = X + 8 + np.where(row % 2 == 0, 0, 4)
        n = (np.floor(x / 8).astype(int) * 5 + row * 3 + v * 2) % 4
        for i, t in enumerate(("fabric_rust", "rust", "fabric_rust", "rusty")):
            m.g[n == i, 1] = M[t]
        m.g[(np.floor(x) % 8 == 0) | (np.floor(Y + 8) % 4 == 0), 1] = M["soot"]
    elif trade == "mosaic":                                    # small tiles laid as an eight-pointed star
        a, b = np.abs(X), np.abs(Y)
        star = np.minimum(np.maximum(a, b), (a + b) / 1.414)
        m.g[:, :, 1] = M["floor3"]
        m.g[star < 6.6, 1] = M["corv_navy2" if v else "teal2"]
        m.g[star < 5.0, 1] = M["bark"]
        m.g[star < 2.4, 1] = M["gold2"]
        m.g[edge, 1] = M["bark2"]
    elif trade == "decking":                                   # old deck plates, patched and painted over
        m.g[:, :, 1] = M["gunmetal"]
        m.g[(np.floor(X) % 8 == 0) | (np.floor(Y) % 8 == 0), 1] = M["gunmetal2"]
        for x in (-6.5, 1.5):
            for y in (-6.5, 1.5):
                vox(m, x, y, 1, "steel2")
        if v:
            m.g[(np.abs(X - 1) < 5) & (np.abs(Y) < 4), 1] = M["ochre2"]
            m.g[(np.abs(X - 1) < 4) & (np.abs(Y) < 3), 1] = M["rusty"]
        else:
            m.g[(np.sin(X * 0.7 + 1) * np.sin(Y * 0.5) > 0.6), 1] = M["steel2"]
    else:
        m.g[:, :, 1] = M["floor3"]
        m.g[edge, 1] = M["floor2"]
        m.g[(np.abs(np.abs(X) - 5) < 0.6) & (np.abs(Y) < 5.6) | (np.abs(np.abs(Y) - 5) < 0.6) & (np.abs(X) < 5.6), 1] = M["orange2"]
    return m


def build_stage(trade):
    """The stage: the same trade, laid finer, with a livery inlay."""
    m = V.Model(16, 16, 4)
    m.box(-8, -8, 0, 8, 8, 2, "floor2")
    rnd = random.Random(D.name_seed(trade) + 5)
    X, Y = K.xy(m)
    if trade == "timber":                                      # herringbone
        a = np.floor((X + 8) / 4).astype(int) % 2 == 0
        s = np.where(a, X + Y, X - Y)
        k = np.floor((s + 32) / 3).astype(int)
        for i, t in enumerate(("wood_warm2", "bark", "wood_warm2", "bark")):
            m.g[k % 4 == i, 1] = M[t]
        m.g[np.floor(X + 8) % 4 == 0, 1] = M["bark2"]
    elif trade == "tile":
        m.g[:, :, 1] = M["rock4"]
        m.g[(np.floor(X) % 4 == 0) | (np.floor(Y) % 4 == 0), 1] = M["rock2"]
        m.g[(np.abs(X) < 2) & (np.abs(Y) < 2), 1] = M["orange2"]
    elif trade == "stone":
        _planks(m, rnd, ("wood_warm2", "bark"), "ter_soil")
    elif trade == "office":
        _planks(m, rnd, ("bark", "bark2"), "dark", w=8)
    elif trade == "ops":                                       # a dark grating over lit cable
        m.g[:, :, 1] = M["umbra_black"]
        m.g[(np.floor(X) % 4 == 0) | (np.floor(Y) % 8 == 0), 1] = M["gunmetal"]
        m.g[(np.floor(X) % 4 == 2) & (np.floor(Y) % 8 == 4), 1] = M["neon_pink2"]
    elif trade == "terrazzo":                                  # pale boards
        _planks(m, rnd, ("fabric_oat2", "wood_warm"), "bark", w=8)
    elif trade == "brick":                                     # tread plate with a worn edge
        m.g[:, :, 1] = M["war_gun"]
        m.g[((np.floor(X) + np.floor(Y)) % 4 == 0) & (np.floor(X) % 2 == 0), 1] = M["bare_metal"]
        m.g[Y < -6, 1] = M["orange2"]
    elif trade == "mosaic":                                    # a carpet, gold along its lines
        m.g[:, :, 1] = M["red2"]
        m.g[np.abs(np.abs(X) + np.abs(Y) - 6) < 0.8, 1] = M["gold2"]
        m.g[np.abs(X) + np.abs(Y) < 2.4, 1] = M["orange2"]
    elif trade == "decking":                                   # pallet boards, gaps and all
        _planks(m, rnd, ("wood_warm2", "bark", "ochre2"), "soot")
    else:
        m.g[:, :, 1] = M["hdeck2" if trade == "works" else "floor3"]
        m.g[(X < -7) | (Y < -7), 1] = M["dark"]
        if trade == "works":                                   # an open grating
            m.g[(np.floor(X) % 3 == 0) & (Y > -7), 1] = M["floor2"]
        else:
            m.g[np.abs(np.abs(X) + np.abs(Y) - 6) < 0.8, 1] = M["orange2"]
    return m


def build_riser():
    m = V.Model(16, 4, 6)
    m.box(-8, -1, 0, 8, 2, 5, "gunmetal2")
    for x in (-7, -2, 3):
        KI.face_cells(m, x, x + 4, 2, 4, "window_dim", j=1)
    m.box(-8, -2, 4, 8, 2, 6, "orange2")
    m.paint_top(K.rect_mask(m, -8, -2, 8, -1), "orange")
    m.paint_top(K.rect_mask(m, -8, -2, -7, 2), "dark")
    return m


# ================================================================ trenches


def build_trench(trade, v):
    m = V.Model(16, 16, CH)
    rnd = random.Random(D.name_seed(trade) + 41 + v)
    m.box(-8, -8, 0, 8, 8, CH, "gunmetal2")
    X, Y = K.xy(m)
    if trade in LOCAL:
        trade = {"terrazzo": "stone", "mosaic": "tile", "decking": "works"}.get(trade, trade)
    pit = K.rect_mask(m, -8, -6, 8, 6)
    m.g[pit, BED:] = 0
    j = K.idx(m, 0, 6.5)[1]
    m.g[:, j, 1:CH - 1] = M["gunmetal"]
    m.g[:, j, 11] = M["window_dim"]
    if trade in ("tile", "stone"):                             # a stream: carp, or ferns
        m.g[pit, 1:BED + 1] = M["teal2" if trade == "tile" else "blue2"]
        m.g[pit & (np.sin(X * 0.8 + Y * 1.7 + v) > 0.8), BED] = M["teal"]
        if trade == "tile":
            for x, y, c in ((-4, 2.5, "orange"), (3, -2, "ivory"), (6, 3, "war_red"))[v:v + 2]:
                m.box(x - 2, y - 1, BED + 1, x + 1, y + 1, BED + 2, c)
                vox(m, x + 1.5, y, BED + 1, c)
                vox(m, x - 1.5, y, BED + 1, "ivory")
        for _ in range(2 if trade == "tile" else 7):
            m.ellipsoid((rnd.uniform(-7, 7), rnd.choice((-4.4, 4.6)), BED + 1), (1.7, 1.3, rnd.uniform(1.4, 3)),
                        rnd.choice(("leaf1", "leaf2", "leaf3")))
    elif trade == "timber":                                    # raked gravel, stones and small lamps
        m.g[pit, 1:BED + 1] = M["fabric_oat2"]
        m.g[pit & (np.floor(Y + 0.9 * np.sin(X * math.tau / 16)) % 3 == 0), BED] = M["ter_sand"]
        for x, r in ((-3 + 5 * v, 2.6), (1.5 + 3 * v, 1.6)):
            m.ellipsoid((x, 1.5, BED + 1), (r, r * 0.8, r), "rock2")
        vox(m, 5.5 - 9 * v, -2, BED + 1, "gunmetal")
        vox(m, 5.5 - 9 * v, -2, BED + 2, "lamp_amber")
    elif trade == "steel":                                     # racked shells and belts of rounds
        m.g[pit, 1:BED + 1] = M["dark"]
        for x in np.arange(-7, 8, 3):
            m.cylinder((x, 2.8, BED), 1.2, 3, "z", "brass")
            vox(m, x, 2.5, BED + 3, "war_red" if v else "steel")
        for x in np.arange(-7.5, 8, 2):
            m.box(x, -4, BED, x + 1, -1, BED + 2, "brass")
            vox(m, x + 0.5, -4.5, BED + 1, "copper")
        m.box(-8, -2.6, BED, 8, -2, BED + 2, "gunmetal")
    elif trade == "works":                                     # pipes, a turning shaft and its gears
        m.g[pit, 1:BED + 1] = M["soot"]
        m.cylinder((-8, 3.2, BED + 2), 1.8, 16, "x", "copper")
        m.cylinder((-8, -2, BED + 2), 1.0, 16, "x", "steel")
        x = -3 + 6 * v
        m.cylinder((x, -2, BED + 2), 3.4, 2, "x", "brass")
        m.cylinder((x + 3, -2, BED + 2), 2.4, 1.5, "x", "steel2")
        vox(m, 6 - 11 * v, 0.6, BED + 1, "lamp_green")
        vox(m, 5 - 11 * v, 0.6, BED + 1, "lamp_amber")
    elif trade == "ops":                                       # tubes of neon and coolant between cables
        m.g[pit, 1:BED + 1] = M["umbra_black2"]
        for y, c, r in ((-4.4, "gunmetal", 1.0), (-2, "neon_pink", 0.7), (0.4, "war_red2", 0.6), (2.6, "neon_cyan", 0.7), (4.6, "gunmetal", 1.0)):
            m.cylinder((-8, y, BED + 1.5), r, 16, "x", c)
        for x in (-5 + 8 * v, 4 - 8 * v):
            m.box(x, -5.6, BED, x + 1.4, 5.6, BED + 3, "steel2")
    elif trade == "brick":                                     # a bed of coals, still going
        m.g[pit, 1:BED + 1] = M["soot"]
        for _ in range(46):
            x, y = rnd.uniform(-7.5, 7.5), rnd.uniform(-5, 5)
            m.ellipsoid((x, y, BED + 0.6), (1.3, 1.2, 1.0), rnd.choice(("soot", "fire_deep", "soot", "fire_orange", "opt_iron2")))
    else:                                                      # cable runs and blinking racks
        m.g[pit, 1:BED + 1] = M["dark"]
        for k, c in enumerate(("blue2", "war_red2", "olive", "ochre2")):
            y = -4.5 + k * 1.7
            line3(m, (-8, y, BED), (0, y + 0.8 * (v - 0.5), BED), c)
            line3(m, (0, y + 0.8 * (v - 0.5), BED), (7.9, y, BED), c)
        m.box(-6, 2.5, BED, 6, 5.5, BED + 3, "gunmetal")
        for x in range(-5, 6, 2):
            vox(m, x + 0.5, 3, BED + 2, rnd.choice(("lamp_green", "lamp_amber", "cyan_dim", "gunmetal2")))
    for x in (-8, 0):                                          # the grate you walk on
        m.box(x, -6, CH - 2, x + 1, 6, CH - 1, "steel2")
    m.box(-8, 0, CH - 2, 8, 1, CH - 1, "steel2")
    m.paint_top(K.rect_mask(m, -8, -7, 8, -6) | K.rect_mask(m, -8, 6, 8, 7), "orange2")
    return m


# ================================================================ overhead

HANG_L = 120


def build_hang(trade):
    """A rail from wall to wall; its goods hang down to z = 0."""
    m = V.Model(HANG_L, 7, 24)
    rnd = random.Random(D.name_seed(trade) + 71)
    h = HANG_L // 2
    rail = {"timber": "wood_warm2", "stone": "bark", "tile": "wood_warm2", "terrazzo": "brass", "mosaic": "bark"}.get(trade, "steel2")
    m.box(-h, 0, 21, h, 2, 23, rail)
    for x in (-h, h - 2):
        m.box(x, -1, 19, x + 2, 3, 24, "gunmetal")
    if trade == "timber":                                      # swags of cloth between globe lamps
        cloth = ("orange", "fabric_oat", "orange2", "fabric_oat2")
        for k in range(6):
            x0 = -h + 4 + k * 19
            for i in range(17):
                d = 5.5 * (1 - ((i - 8) / 8.5) ** 2)
                m.box(x0 + i, -1, 20 - d - 3, x0 + i + 1, 0, 22 - d * 0.5, cloth[k % 4])
        for k in range(5):
            x = -h + 22 + k * 19
            m.box(x, 0, 12, x + 1, 1, 21, "dark")
            m.ellipsoid((x + 0.5, 0, 10), (2.4, 2.4, 2.4), "lamp_amber")
    elif trade == "tile":                                      # paper lanterns and copper pans
        for k in range(9):
            x = -h + 9 + k * 12.8
            z = 13 + 2 * (k % 3)
            m.box(x, 0, z, x + 1, 1, 21, "dark")
            if k % 2 == 0:
                m.ellipsoid((x + 0.5, 0, z - 3), (3.6, 3.0, 3.4), "orange" if k % 4 else "war_red")
                m.box(x - 1.5, -3, z - 5, x + 2.5, -2, z - 1, "window_dim")
                vox(m, x + 0.5, -2.5, z - 3, "lamp_amber")
                m.box(x - 1, -1, z - 8, x + 2, 1, z - 6, "gold2")
            else:
                KI.disc_xz(m, x + 0.5, z - 2, 2.8, -1, 1, "copper")
                KI.disc_xz(m, x + 0.5, z - 2, 1.8, -2, 0, "brass")
    elif trade == "steel":                                     # spotlights, and chained targets and plates
        for k in range(7):
            x = -h + 11 + k * 16.3
            m.box(x, -1, 17, x + 1, 1, 21, "gunmetal")
            m.box(x - 2, -2, 12, x + 3, 2, 17, "gunmetal2")
            m.box(x - 1, -3, 12, x + 2, 0, 14, "lamp_amber")
        for k in (0, 2, 3, 5):
            x = -h + 19 + k * 16.3
            for z in range(12, 21):
                vox(m, x + (0.5 if z % 2 else 0), 0, z, "steel")
            if k % 2:
                KI.disc_xz(m, x, 7, 4.4, -1, 1, "ivory")
                KI.ring_xz(m, x, 7, 2, 3.2, -2, 0, "orange")
                vox(m, x, -1.5, 7, "war_red")
            else:
                m.box(x - 4, -1, 5, x + 4, 1, 12, "orange2")
                m.box(x - 3, -2, 3, x + 3, 0, 11, "orange")
                m.box(x - 0.5, -2, 4, x + 0.5, -1, 11, "steel2")
    elif trade == "works":                                     # a chain hoist with engine parts on hooks
        for k in range(6):
            x = -h + 13 + k * 18.8
            m.box(x - 3, -2, 18, x + 3, 3, 21, "opt_yellow2" if k % 3 == 0 else "gunmetal")
            low = (10, 12, 9)[k % 3]
            for z in range(low, 18):
                vox(m, x + (0.5 if z % 2 else 0), -0.5, z, "steel")
            if k % 3 == 0:                                     # a turbine disc
                KI.disc_xz(m, x, low - 4, 4.6, -2, 1, "steel2")
                for a in range(8):
                    vox(m, x + 3.4 * math.cos(a * math.pi / 4), -2.5, low - 4 + 3.4 * math.sin(a * math.pi / 4), "steel")
                KI.disc_xz(m, x, low - 4, 1.8, -3, -1, "orange")
            elif k % 3 == 1:                                   # a coil of hose
                KI.ring_xz(m, x, low - 4, 2.4, 4.4, -2, 1, "orange2")
            else:                                              # a work lamp
                m.box(x - 5, -2, low - 3, x + 5, 1, low, "gunmetal2")
                m.box(x - 4, -3, low - 4, x + 4, 0, low - 2, "lamp_amber")
    elif trade == "stone":                                     # baskets trailing vines
        for k in range(8):
            x = -h + 9 + k * 14.6
            z = 12 + 2 * (k % 2)
            for s in (-2.5, 2.5):
                line3(m, (x + s, 0, z), (x, 0, 21), "dark")
            m.box(x - 3, -2, z - 3, x + 3, 2, z, "bark")
            for _ in range(5):
                m.ellipsoid((x + rnd.uniform(-3, 3), rnd.uniform(-1, 1), z + 0.5), (1.9, 1.8, 1.8), rnd.choice(("leaf1", "leaf2", "leaf3")))
            for _ in range(4):
                D.vine(m, x + rnd.uniform(-3, 3), -1.6, rnd.randint(1, 6), z, rnd, "")
            vox(m, x, -2.5, z + 1, "ter_flower")
    elif trade == "ops":                                       # a lit truss: neon tubes and looped cable
        for x in np.arange(-h + 2, h - 2, 6):
            m.box(x, 0, 18, x + 1, 1, 21, "gunmetal")
        m.box(-h, 0, 17, h, 1, 18, "gunmetal2")
        for k in range(6):
            x = -h + 6 + k * 19
            m.box(x, -1, 15, x + 13, 0, 16, "neon_pink" if k % 2 else "neon_cyan")
            m.box(x - 1, -1, 15, x, 1, 18, "steel2")
            m.box(x + 13, -1, 15, x + 14, 1, 18, "steel2")
            for i in range(10):
                vox(m, x + 9 + i, 0.5, int(16 - 4 * (1 - ((i - 4.5) / 4.5) ** 2)), "dark")
    elif trade == "terrazzo":                                  # milk-glass globes on brass stems
        for k in range(8):
            x = -h + 9 + k * 14.6
            z = 12 + 3 * (k % 2)
            m.box(x, 0, z, x + 1, 1, 21, "brass")
            m.ellipsoid((x + 0.5, 0.5, z - 3), (3.2, 3.0, 3.2), "lamp_white")
            m.box(x - 1, -1, z - 0.5, x + 2, 2, z + 1, "gold2")
    elif trade == "brick":                                     # small banners, and lamps in cages
        for k in range(8):
            x = -h + 9 + k * 14.6
            if k % 2 == 0:
                c = ("war_red2", "olive2")[(k // 2) % 2]
                for i in range(9):
                    m.box(x - 4 + i, 0, 8 + abs(i - 4) * 0.8, x - 3 + i, 1, 21, c)
                m.box(x - 1, -1, 12, x + 2, 0, 17, "ochre")
            else:
                for z in range(14, 21):
                    vox(m, x + (0.5 if z % 2 else 0), 0, z, "steel")
                m.box(x - 2, -2, 7, x + 3, 2, 14, "war_gun2")
                m.box(x - 1, -3, 8, x + 2, 1, 13, "lamp_amber")
    elif trade == "mosaic":                                    # lanterns of coloured glass at every height
        for k in range(11):
            x = -h + 8 + k * 10.4
            z = 10 + (k * 5) % 8
            m.box(x, 0, z + 3, x + 1, 1, 21, "brass")
            m.ellipsoid((x + 0.5, 0, z), (2.6, 2.4, 3.2), ("lamp_amber", "neon_red2", "teal_glow", "lamp_white")[k % 4])
            m.box(x - 1, -1, z + 2.5, x + 2, 1, z + 4, "gold2")
            m.box(x, 0, z - 5, x + 1, 1, z - 3, "gold2")
    elif trade == "decking":                                   # bare bulbs on one long cable, and things kept out of the way
        for k in range(5):
            x0 = -h + 3 + k * 23
            for i in range(23):
                vox(m, x0 + i, 0, int(20 - 5 * (1 - ((i - 11) / 11.0) ** 2)), "dark")
            for i in (5, 11, 17):
                z = int(20 - 5 * (1 - ((i - 11) / 11.0) ** 2))
                m.ellipsoid((x0 + i, 0, z - 2), (1.5, 1.5, 1.9), "lamp_amber")
        for k in (0, 1, 2, 3):
            x = -h + 25 + k * 23
            if k % 2:
                KI.ring_xz(m, x, 14, 2.4, 4.2, -1, 1, "ochre2")
            else:
                m.box(x - 4, -1, 11, x + 4, 1, 19, "teal2")
                m.box(x - 3, -2, 14, x + 3, -1, 16, "stencil")
    else:                                                      # brass lamps and hung notice boards
        for k in range(7):
            x = -h + 11 + k * 16.3
            m.box(x, 0, 14, x + 1, 1, 21, "dark")
            if k % 2 == 0:
                for i in range(4):
                    KI.disc_slab(m, x + 0.5, 0, 1.4 + i * 0.7, 13 - i, 14 - i, "brass")
                m.box(x - 1, -2, 9, x + 2, 1, 10, "lamp_amber")
            else:
                m.box(x - 6, -1, 5, x + 7, 1, 15, "gunmetal2")
                KI.face_paint(m, x - 5, x + 6, 6, 14, "corv_navy2")
                KI.face_paint(m, x - 4, x + 3, 11, 12, "window_dim")
                KI.face_paint(m, x - 4, x + 5, 9, 10, "orange")
                KI.face_paint(m, x - 4, x + 1, 7, 8, "window_dim")
    return m


# =================================================================== walls


def build_wall(st):
    """Between two shops, beside their counters only: full height at the
    back, a step down at its end, a light set in each step. In front of it
    you walk straight from shop to shop."""
    s = D.STYLES[st]
    m = V.Model(5, 34, 30)
    steps = ((-2, 17, 28), (-17, -2, 18))
    for y0, y1, z in steps:
        m.box(-2, y0, 0, 2, y1, z, s["body"])
        m.box(-2, y0, z - 2, 2, y1, z, s["dark"])
        m.paint_top(K.rect_mask(m, -1, y0 + 2, 1, y1 - 1), s["dark"])
        for y in range(y0 + 3, y1 - 2, 6):                    # a stud light now and then along the cap
            m.paint_top(K.rect_mask(m, -1, y, 1, y + 1), s["dim"])
        m.paint_top(K.rect_mask(m, -2, y0, 2, y0 + 2), s["trim"])
        KI.face_cells(m, -1, 1, max(z - 6, 2), z - 3, s["glow"], j=K.idx(m, 0, y0 + 0.5)[1])
    m.box(-2, -17, 18, 2, -14, 20, s["trim"])
    return KR.finish(m, seed=4, dapple=0.1, light=0.3)


def build_wall_low(st):
    s = D.STYLES[st]
    m = V.Model(5, 34, 10)
    m.box(-2, -17, 0, 2, 17, 8, s["body"])
    m.paint_top(K.rect_mask(m, -2, -17, 2, 17), s["trim"])
    m.paint_top(K.rect_mask(m, -1, -15, 1, 15), s["dark"])
    for y in range(-12, 14, 8):
        m.paint_top(K.rect_mask(m, -1, y, 1, y + 1), s["dim"])
    for y in (-17, 14):
        m.box(-2, y, 8, 2, y + 3, 10, s["body"])
    KI.face_cells(m, -1, 1, 3, 6, s["glow"], j=0)
    return KR.finish(m, seed=4, dapple=0.1, light=0.3)


def build_bar(st):
    """Across the gap between a counter and the shop's side wall: a solid
    barrier as high as the counter (11 voxels), so what you can't walk into
    looks it. 45 long (showroom.gd _counter), a post at each end."""
    s = D.STYLES[st]
    m = V.Model(45, 6, 13)
    m.box(-22.5, -2, 0, 22.5, 2, 10, s["body"])
    m.box(-22.5, -3, 0, 22.5, 3, 2, s["dark"])                       # kick plate
    for k in range(4):                                               # sunk panels, a lit line in each
        x = -20.5 + k * 10.5
        m.box(x, -2, 3, x + 9, -1, 8, 0)
        KI.face_cells(m, x + 1, x + 7, 5, 6, s["glow"], j=2)
    m.box(-22.5, -3, 9, 22.5, 3, 11, s["trim"])                      # the cap you lean on
    m.paint_top(K.rect_mask(m, -21, -2, 21, 2), s["dark"])
    for x0 in (-22.5, 19.5):
        m.box(x0, -3, 0, x0 + 3, 3, 12, s["body"])
        m.box(x0, -3, 12, x0 + 3, 3, 13, s["trim"])
    return KR.finish(m, seed=4, dapple=0.1, light=0.3)


def build_ledge(st):
    s = D.STYLES[st]
    m = V.Model(16, 4, 8)
    m.box(-8, -1, 0, 8, 2, 6, s["body"])
    m.box(-8, -2, 5, 8, 2, 7, s["dark"])
    m.paint_top(K.rect_mask(m, -8, -2, 8, -1), s["trim"])
    KI.face_cells(m, -6, 6, 2, 3, s["dim"], j=1)
    m.box(-8, -2, 0, -7, 2, 7, s["trim"])
    return m


def build_room(trade):
    """A city shop's whole floor in one piece, laid in its shell
    (vx_city_shop_shell, 8 x 5 tiles): floor, stage, riser and trench. Its
    floor level is CH voxels up."""
    m = V.Model(120, 80, CH + 6)
    rows = 5
    for i in range(8):
        for r in range(rows):                                  # r: tiles from the back wall
            if r < 2:
                t, dz = build_stage(trade), CH + 2
            elif r == 4 and 0 < i < 7:
                t, dz = build_trench(trade, i % 2), 0
            else:
                t, dz = build_floor(trade, (i * 5 + r * 3) % 4 == 0), CH - 2
            x0, y0 = i * 16 - 4, 64 - r * 16                    # grid cell of the tile's corner
            for z in range(t.sz):
                a = max(x0, 0)
                b = min(x0 + 16, 120)
                part = t.g[a - x0:b - x0, :, z]
                if z + dz < m.sz:
                    dst = m.g[a:b, y0:y0 + 16, z + dz]
                    dst[part > 0] = part[part > 0]
            if r < 2 or not (r == 4 and 0 < i < 7):             # solid below the paving
                m.g[max(x0, 0):min(x0 + 16, 120), y0:y0 + 16, :dz] = M["floor2"]
    rs = build_riser()
    for i in range(8):
        x0 = i * 16 - 4
        a, b = max(x0, 0), min(x0 + 16, 120)
        for z in range(rs.sz):
            part = rs.g[a - x0:b - x0, :, z]
            dst = m.g[a:b, 46:50, z + CH - 2]
            dst[part > 0] = part[part > 0]
    m.g[:, :4, :] = 0                                           # the shell's own lit sill shows here
    KI.face_cells(m, -60, 60, 0, CH, "dark", j=4)
    return m


MODELS = {"vx_sd_riser": build_riser}
for _t in TRADES + LOCAL:
    for _v in range(2):
        _x = "_v2" if _v else ""
        MODELS["vx_sd_floor_%s%s" % (_t, _x)] = KR.floor_tile(lambda t=_t, v=_v: build_floor(t, v), seed=7 + _v, grit=0)
        MODELS["vx_sd_trench_%s%s" % (_t, _x)] = lambda t=_t, v=_v: build_trench(t, v)
    MODELS["vx_sd_stage_%s" % _t] = KR.floor_tile(lambda t=_t: build_stage(t), seed=9, grit=0)
    if _t in TRADES:
        MODELS["vx_sd_room_%s" % _t] = lambda t=_t: build_room(t)
    MODELS["vx_sd_hang_%s" % _t] = lambda t=_t: build_hang(t)
for _s in D.STYLES:
    for _n, _b in (("wall", build_wall), ("wall_low", build_wall_low), ("ledge", build_ledge), ("bar", build_bar)):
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
