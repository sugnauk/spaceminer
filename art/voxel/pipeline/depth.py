"""Galaxy at Large: DEPTH kit (stations/hall_depth.gd). What gives a station
hall height and layers: raised island terraces with a lit kerb, grated
channels sunk into the floor, tall columns with lights strung between them,
things trailing over the mezzanine edge and a centrepiece on each plaza.

Run from the repo root:
    python3 art/voxel/pipeline/depth.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. Every model comes
in five looks, the plain colony one and one per regional hall kit (_white
Concord, _clan Rustbanner, _hive Vharr, _gilt free port), and the looks
differ in shape, not only in colour.

| Model | Size | What |
|---|---|---|
| vx_int_dp_isle, _v2.._v4 | 16x16x4 | terrace paving, drawn ISLE_Z up |
| vx_int_dp_kerb | 16x4x6 | terrace riser with a light under its lip |
| vx_int_dp_step | 32x8x3 | a broad half step up to a terrace |
| vx_int_dp_channel, _v2 | 16x16x14 | a grated channel; its top 2 voxels are floor level |
| vx_int_dp_column | 14x14x44 | column with a lit capital |
| vx_int_dp_festoon | 114x5x20 | lights strung from column to column |
| vx_int_dp_drape, _v2, _v3 | 16x5x20 | trails from the mezzanine edge |
| vx_int_dp_trough | 32x9x15 | low planting (or scrap, or pods) at a wall's foot |
| vx_int_dp_centre | 34x30x34 | the plaza centrepiece |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import hall_bits as HB  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_station as K  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
line3 = KL.line3

# body: big surfaces, dark: recesses, trim: edges, glow / dim: light lines,
# slab: paving tones, joint: paving seams
STYLES = {
    "": dict(body="gunmetal", dark="gunmetal2", trim="steel2", glow="lamp_amber", dim="window_dim",
             slab=("wood_warm2",), joint="bark", inlay="brass"),
    "white": dict(body="ivory2", dark="rock2", trim="ivory", glow="lamp_amber", dim="window_dim",
                  slab=("rock4", "rock4", "ore_grey"), joint="rock1", inlay="gold2"),
    "clan": dict(body="rusty", dark="soot", trim="ochre2", glow="furnace", dim="ember",
                 slab=("rust_streak", "rust_streak", "rusty"), joint="grime", inlay="ochre2"),
    "hive": dict(body="umbra_black", dark="umbra_black2", trim="umbra_violet", glow="red_glow", dim="red_glow_dim",
                 slab=("umbra_black", "red_dark", "umbra_black"), joint="umbra_black2", inlay="umbra_violet"),
    "gilt": dict(body="corv_navy", dark="corv_navy2", trim="corv_gold", glow="lamp_amber", dim="window_dim",
                 slab=("bark",), joint="bark2", inlay="corv_gold2"),
    # the Oruun quarter (stations/oruun_quarter.gd): pale stone, plum and gold
    "oruun": dict(body="oru_plum", dark="oru_plum3", trim="gold", glow="oru_glow", dim="oru_glow2",
                  slab=("fabric_oat2",) * 5 + ("oru_stone3", "oru_lilac2"), joint="oru_stone2", inlay="gold"),
}
LEAF = {"white": ("ivory", "teal_glow_dim"), "oruun": ("oru_orchid", "oru_glow"), "gilt": ("war_red", "corv_gold"), "": ("ochre", "ivory2")}


def vox(m, x, y, z, mat):
    K.vox(m, x, y, int(math.floor(z)), mat)


def name_seed(s):
    return sum((i + 1) * ord(c) for i, c in enumerate(s)) % 9973


# ================================================================= terrace


def build_isle(st, v):
    """Paving in staggered courses, a fine open joint between them; one variant
    carries an inlaid stud."""
    s = STYLES[st]
    m = HB.tile(16, 16, 4)
    rnd = random.Random(name_seed(st) + v * 17)
    m.box(-8, -8, 0, 8, 8, 2, s["slab"][0])
    X, Y = HB.xy(m)

    def cut_in(on):
        m.col(on, 1.5, 2, 0)
        m.col(on, 1, 1.5, s["joint"])

    if st == "hive":
        # grown, not laid: cells round scattered seeds, the joints alive here and there
        pts = [(rnd.uniform(-8, 8), rnd.uniform(-8, 8)) for _ in range(9)]
        d = np.stack([np.hypot(X - a, Y - b) for a, b in pts])
        near = np.argmin(d, axis=0)
        d = np.sort(d, axis=0)
        gap = d[1] - d[0]
        for k in range(9):
            m.paint_top(near == k, s["slab"][0], 0.5)
        m.paint_top((gap < 1.5) & (gap >= 0.8), "umbra_black", 0.5)
        cut_in(gap < 0.8)
        live = F.noise3((m.sx, m.sy, 1), 5, v + 40)[:, :, 0] > 0.72
        m.col((gap < 0.4) & live, 1, 1.5, s["inlay"])
        return m
    rows = ((-8, 8),) if st in ("white", "clan") else ((-8, -4), (-4, 0), (0, 4), (4, 8))
    for r, (y0, y1) in enumerate(rows):
        band = (Y > y0) & (Y < y1)
        cut = (-3 if (r + v) % 2 else 4) + (v % 2)
        joined = len(rows) == 1 or (r + v) % 3 == 0          # planks run on past most tiles
        for side in (X < cut, X >= cut):
            m.paint_top(band & side, rnd.choice(s["slab"]), 0.5)
        cut_in(band & (Y < y0 + 0.5))
        if joined:
            cut_in(band & (np.abs(X - cut - 0.25) < 0.3))
        if st in ("", "gilt"):                               # boards: a line or two of grain, pegs at the ends
            for _ in range(2):
                a, b, n = rnd.uniform(-8, 3), y0 + rnd.choice((1.25, 1.75, 2.25, 2.75, 3.25)), rnd.uniform(3, 8)
                m.paint_top(band & (X > a) & (X < a + n) & (np.abs(Y - b) < 0.25), s["joint"], 0.5)
            if joined:
                HB.dots(m, [(cut + dx, y0 + dy, 1.5) for dx in (-1, 1.5) for dy in (1, 3)], s["joint"])
        if st == "oruun":                                    # dressed stone: a pale edge on the lit side
            m.paint_top(band & (Y > y1 - 0.5) & (m.g[:, :, 3] > 0), "oru_stone3" if r % 2 else "fabric_oat2", 0.5)
        if st == "white":
            m.paint_top(band & ((Y > y1 - 0.5) | ((X > cut + 0.5) & (X < cut + 1))), "rock1", 0.5)
        if st == "clan":                                     # rivets, and rust run from them
            for x in (cut - 2, cut + 2):
                for y in (y0 + 2, y1 - 2.5):
                    m.box(x - 0.25, y - 1, 1.5, x + 0.25, y, 2, "rust2")
                    m.dot(x + 0.25, y + 0.25, 2.1, "ochre2", 0.6)
    if v == 3:
        c = (-3 if (len(rows) // 2 + v) % 2 else 4) + (v % 2) + 0.25
        q = np.abs(X - c) + np.abs(Y - 0.25)
        m.col(q < 3.2, 1.5, 2, s["joint"])
        m.col(q < 2.6, 1.5, 2, s["inlay"])
        m.col(q < 1.2, 1.5, 2, s["slab"][0])
        m.col(q < 0.6, 1.5, 2, s["inlay"])
    return m


def build_kerb(st):
    s = STYLES[st]
    m = HB.tile(16, 4, 6)
    m.box(-8, -0.5, 0, 8, 2, 5, s["dark"])
    m.box(-8, -1, 0, 8, 0, 1, s["body"])
    m.box(-8, -1, 0.5, 8, -0.5, 1, s["trim"])
    for x0 in (-7.5, 0.5):                                   # two plates to a tile, bolted
        m.box(x0, -1, 1.5, x0 + 7, -0.5, 3, s["body"])
        HB.dots(m, [(x0 + 0.5, -1, 2), (x0 + 6, -1, 2)], s["trim"])
    m.box(-7.5, -1, 3, 7.5, -0.5, 4, s["dim"])
    m.box(-8, -2, 4, 8, 2, 6, s["body"])                     # the lip overhangs its light
    m.box(-8, -2, 5.5, 8, -1.5, 6, 0)                        # its nose rolled
    m.box(-8, -2, 4, 8, -1.5, 4.5, 0)
    m.box(-8, -1.5, 5.5, 8, -1, 6, s["trim"])
    m.box(-8, -2, 5, 8, -1.5, 5.5, s["trim"])
    m.box(-8, -2, 4, -7.5, 2, 6, s["dark"], only_solid=True)          # joint
    for x in (-4.5, 0.5, 5.5):
        m.box(x - 0.75, -1.5, 3, x + 0.75, -0.5, 4, s["glow"])
    return m


def build_step(st):
    s = STYLES[st]
    m = HB.tile(32, 8, 4)
    m.box(-16, -3.5, 0, 16, 4, 3, s["slab"][0])
    m.box(-16, -4, 2, 16, -3, 3, s["trim"])                  # nosing, standing over the light
    m.box(-16, -4, 2.5, 16, -3.5, 3, 0)
    m.box(-15, -4, 1, 15, -3.5, 1.5, s["dim"])
    m.box(-16, -4, 0, 16, -3.5, 0.5, s["dark"])
    for x0 in (-16, 15):
        m.box(x0, -3, 0, x0 + 1, 4, 3, s["dark"])
        m.box(x0 + 0.25, -2.5, 2.5, x0 + 0.75, 3.5, 3, s["trim"])
    for y in (-1.5, 0, 1.5, 3):                              # tread grip: grooves, not lines of paint
        on = HB.rect(m, -14, y, 14, y + 0.5)
        m.col(on, 2.5, 3, 0)
        m.col(on, 2, 2.5, s["dark"])
    return m


# ================================================================= channel

CH = 14
BED = 8


def build_channel(st, v):
    """A trench a tile wide under an open grate. Its bed is BED voxels up:
    any deeper and the camera sees only the far wall."""
    s = STYLES[st]
    m = HB.tile(16, 16, CH)
    rnd = random.Random(name_seed(st) + 91 + v)
    m.box(-8, -8, 0, 8, 8, CH, s["dark"])
    X, Y = HB.xy(m)
    pit = HB.rect(m, -8, -6, 8, 6)
    m.col(pit, BED, CH, 0)
    # the far wall, the one the camera sees: plates, a lit line, two posts
    m.box(-8, 6, 1, 8, 7, CH - 1, s["body"])
    m.box(-8, 6, 10, 8, 6.5, 10.5, s["dark"])
    m.box(-8, 6, 11, 8, 6.5, 12, s["dim"])
    for x in (-7, 1):
        m.box(x, 5.5, BED, x + 1, 6, CH - 2, s["trim"])
        m.box(x + 0.25, 5, BED, x + 0.75, 5.5, CH - 3, s["body"])
        HB.dots(m, [(x + 2.5, 6, 9), (x + 6.5, 6, 9)], s["trim"])
    if st in ("white", "gilt", "oruun"):                     # a planted stream
        m.col(pit, 1, BED + 1, "liq_violet" if st == "oruun" else "liq_water")
        for _ in range(5):                                   # tufts of reed and round leaves on the water
            x, y = rnd.uniform(-6.5, 6.5), rnd.uniform(-4, 4.5)
            for _q in range(5):
                a = rnd.uniform(0, math.tau)
                m.bar((x + math.cos(a) * 0.5, y + math.sin(a) * 0.5, BED + 0.5),
                      (x + math.cos(a) * 1.5, y + math.sin(a) * 1.2, BED + rnd.uniform(1.6, 3.6)), 0.42, rnd.choice(("leaf1", "leaf3", "leaf2")), only_empty=True)
        for _ in range(4):
            x, y = rnd.uniform(-6.5, 6.5), rnd.uniform(-4.5, 4.5)
            HB.disc(m, x, y, rnd.uniform(0.9, 1.5), BED + 1, BED + 1.5, rnd.choice(("leaf1", "leaf3")))
        x = rnd.uniform(-6, 6)
        m.dot(x, 1, BED + 1.9, LEAF[st][0], 0.8)
        m.dot(x, 1, BED + 2.4, s["glow"], 0.4)
        m.dot(rnd.uniform(-6, 6), -3, BED + 1.4, s["glow"], 0.7)
    elif st == "clan":                                       # slag running through rubble
        run = pit & (np.abs(Y - 1.4 * np.sin((X + 8) * math.tau / 16)) < 2.6)
        m.col(pit, 1, BED + 1, "soot")
        m.col(run, 1, BED + 1, "liq_lava")
        for _ in range(16):
            x, y = rnd.uniform(-7.5, 7.5), rnd.choice((-1, 1)) * rnd.uniform(3.6, 5.6)
            r = rnd.uniform(0.7, 1.7)
            m.ellipsoid((x, y, BED + 0.8), (r * 1.1, r * 0.9, r), rnd.choice(("rock3", "rock4", "rusty")))
    elif st == "hive":                                       # a vein, with eggs along it
        m.col(pit, 1, BED + 1, "red_dark")
        w = np.abs(Y - np.sin((X + 8) * math.tau / 16))
        m.col(pit & (w < 2.0), BED, BED + 1.5, "red2")
        m.col(pit & (w < 1.2), BED, BED + 1.5, "red_glow_dim")
        for q in range(7):                                   # its branches
            x = -8 + q * 2.4
            y = math.sin((x + 8) * math.tau / 16)
            m.bar((x, y, BED + 0.8), (x + rnd.uniform(-2, 2), y + rnd.choice((-1, 1)) * 4, BED + 0.8), 0.45, "red2")
        for _ in range(4):
            x, y = rnd.uniform(-6, 6), rnd.choice((-3.6, 3.8))
            m.ellipsoid((x, y, BED + 2), (1.8, 1.6, 2.6), "red2")
            m.ellipsoid((x, y - 0.4, BED + 2.2), (1.0, 1.4, 1.6), "red_glow_dim")
            m.dot(x, y - 1.5, BED + 3, "red_glow", 0.6)
    else:                                                    # the station's plumbing
        m.cylinder((-8, 3, BED + 2), 2.1, 16, "x", "pipe")
        m.cylinder((-8, -2.5, BED + 1.2), 1.5, 16, "x", "copper")
        for x, y, r, h, a, b in ((-3 + 6 * v, 3, 2.1, 2, "steel2", "gunmetal2"), (4 - 7 * v, -2.5, 1.5, 1.2, "brass", "gold2")):
            for dx in (0, 1.25):                             # a flange pair with its bolts
                m.cylinder((x + dx, y, BED + h), r + 0.7, 0.75, "x", a)
            m.cylinder((x + 0.75, y, BED + h), r + 0.4, 0.5, "x", b)
        for x in (-6.5, 5.5):
            m.box(x, 0.5, BED, x + 1, 5.5, BED + 1, "gunmetal")
        for y, mat in ((0.5, "war_red2"), (5.4, "blue2"), (1.2, "ochre2")):
            m.sag((-8, y, BED + 0.6), (0, y - 0.6, BED + 0.6), -0.2, 0.36, mat, 4)
            m.sag((0, y - 0.6, BED + 0.6), (8, y, BED + 0.6), -0.2, 0.36, mat, 4)
        m.box(-3, 5.5, BED + 2.5, 0, 6, BED + 5, "gunmetal2")
        m.box(-1.75, 5, BED + 3.5, -1.25, 5.5, BED + 4, "lamp_green")
    # the grate you walk on: bars across, one spar along, a wire between
    for x in (-8, 0):
        m.box(x, -6, CH - 2, x + 1, 6, CH - 1, s["body"])
        m.box(x + 0.5, -6, CH - 1.5, x + 1, 6, CH - 1, s["trim"])
    for x in (-3.75, 4.25):
        m.box(x, -6, CH - 1.5, x + 0.5, 6, CH - 1, s["body"])
    m.box(-8, 0, CH - 2, 8, 1, CH - 1, s["body"])
    for y in (-8, 6):
        m.box(-8, y, CH - 1, 8, y + 2, CH, s["body"])
        HB.dots(m, [(x, y + 0.75, CH - 0.5) for x in (-6, -2, 2, 6)], s["dark"])
    m.paint_top(HB.rect(m, -8, -6.5, 8, -6) | HB.rect(m, -8, 6, 8, 6.5), s["trim"], 0.5)
    return m


# ================================================================= height


def vine(m, x, y, z0, z1, rnd, st):
    """Leaves trailing from z1 down to z0, thinning out at the tip."""
    n = max(int(z1 - z0), 1)
    for k in range(n):
        z = z1 - 1 - k
        x += rnd.choice((-0.4, 0, 0, 0.4))
        w = 1.6 * (1 - k / n) + 0.4
        for _ in range(3):
            vox(m, x + rnd.uniform(-w, w), y - rnd.uniform(0, w), z, rnd.choice(("leaf1", "leaf2", "leaf3", "leaf2")))
        if rnd.random() < 0.13:
            vox(m, x, y - w, z, LEAF.get(st, LEAF[""])[0])


def build_column(st):
    s = STYLES[st]
    m = F.Model(14, 14, 44)
    m.soft = False
    rnd = random.Random(name_seed(st) + 7)
    X, Y, Z = m._grid()
    if st == "hive":                                         # a grown spine with ribs
        cx = 0.6 * np.sin(Z * 0.2)
        rib = np.clip(np.cos(Z / 6 * math.tau) * 1.6, 0, 1)
        r = np.minimum(3.0 + 2.6 * np.abs(Z / 43.0 - 0.5) ** 1.5 * 2.4 + rib * 1.0, 6.6)
        d = np.hypot(X - cx, Y)
        a = np.arctan2(Y, X - cx)
        m.fill(d < r, "umbra_black")
        m.fill((d < r) & ((rib > 0.55) | (Z > 42)), "umbra_violet")
        m.fill((d < r) & (d > r - 0.5) & (rib < 0.3) & (Z < 42) & (np.mod(a / (math.tau / 16), 1) < 0.3), "umbra_black2")
        for z in range(9, 39, 6):
            for x in (-1.5, 1.5):
                m.ellipsoid((x + 0.6 * math.sin(z * 0.2), -3.3, z), (0.7, 1.4, 1.4), "red_glow_dim")
        for x in (-3, 3):
            m.ellipsoid((x, -3, 38), (2.2, 2, 3), "red2")
            m.ellipsoid((x, -3.6, 38), (1.5, 1.8, 2.2), "red_glow_dim")
        for q in range(5):                                   # sinews down to the floor
            b = -0.4 - q * 0.6
            m.bar((math.cos(b) * 3.4, math.sin(b) * 3.4, 7), (math.cos(b) * 6.3, math.sin(b) * 6.3, 0), 0.7, "umbra_violet")
        return m
    m.block(-7, -7, 0, 7, 7, 2, s["dark"], r=1)
    m.block(-6.5, -6.5, 2, 6.5, 6.5, 3, s["trim"], r=1)
    m.block(-6, -6, 3, 6, 6, 6, s["body"], r=1)
    m.block(-5.5, -5.5, 6, 5.5, 5.5, 7, s["body"], r=1.5, top=s["trim"])
    m.box(-4, -6, 4, 4, -5.5, 5, s["dark"])
    round_ = st in ("white", "gilt", "oruun")
    if round_:                                               # a fluted shaft that swells a little
        r = 4.5 - np.clip((Z - 7) / 29, 0, 1) * 0.4
        d, a = np.hypot(X, Y), np.arctan2(Y, X)
        on = (Z > 6) & (Z < 36) & (d < r)
        m.fill(on, s["body"])
        flute = on & (d > r - 0.55) & (Z > 8.5) & (Z < 34.5) & (np.mod(a / (math.tau / 14) + 0.25, 1) < 0.45)
        m.fill(flute, 0)
        m.fill(on & (d > r - 1.2) & (d <= r - 0.55) & (Z > 8.5) & (Z < 34.5) & (np.mod(a / (math.tau / 14) + 0.25, 1) < 0.45), s["dark"])
    else:
        m.box(-3.5, -3.5, 7, 3.5, 3.5, 36, s["body"])
        m.box(-3, -4, 7, 3, 4, 36, s["body"])
        m.box(-2, -4, 9, 2, -3, 34, 0)
        m.box(-2, -3, 9, 2, -2.5, 34, s["dark"])
        for z in range(9, 33, 4):                            # cross bracing in the recess
            m.bar((-1.7, -3.2, z), (1.7, -3.2, z + 4), 0.4, s["trim"])
            m.bar((1.7, -3.2, z), (-1.7, -3.2, z + 4), 0.4, s["trim"])
        for x in (-4, 3):
            m.box(x, -5, 7, x + 1, -4, 36, s["trim"])
            HB.dots(m, [(x + 0.25, -5, z) for z in range(9, 36, 5)], s["dark"])
    for z in (12, 27):                                       # collars
        if round_:
            HB.disc(m, 0, 0, 5.2, z + 0.5, z + 1.5, s["trim"])
            HB.disc(m, 0, 0, 4.8, z, z + 2, s["trim"])
        else:
            m.block(-5, -5, z, 5, 5, z + 2, s["trim"], r=0.5)
            m.box(-4, -5, z + 0.75, 4, -4.5, z + 1.25, s["dark"])
    # capital: flared, with its light tucked under the top plate
    m.block(-4.5, -4.5, 36, 4.5, 4.5, 37, s["trim"], r=1)
    m.block(-5, -5, 37, 5, 5, 38, s["trim"], r=1)
    m.block(-5, -5, 38, 5, 5, 40, s["dim"], r=1)
    for x in (-3.25, 0, 3.25):
        m.box(x - 0.75, -5, 38, x + 0.75, -4.5, 40, s["glow"])
    m.block(-6.5, -6.5, 40, 6.5, 6.5, 41, s["body"], r=1)
    m.block(-7, -7, 41, 7, 7, 42.5, s["body"], r=1)
    m.block(-6.5, -6.5, 42.5, 6.5, 6.5, 43, s["trim"], r=1)
    m.block(-5.5, -5.5, 42.5, 5.5, 5.5, 43, s["slab"][0], r=1)
    m.box(-5, -7, 41.5, 5, -6.5, 42, s["trim"])
    if st == "clan":                                         # chains and a scrap shield
        for a, b in (((-4, -5, 34), (3.5, -5.4, 24)), ((3.5, -5.4, 24), (-3.5, -5.4, 15))):
            m.sag(a, b, 1.2, 0.5, "steel2", 10)
        HB.wheel(m, 0, 20, 3.9, -6, -5, "ochre2")
        HB.wheel(m, 0, 20, 3.2, -6.5, -5, "olive")
        HB.wheel(m, 0, 20, 1.4, -7, -5, "gunmetal2")
        HB.wheel(m, 0, 20, 1.0, -7, -5, "green_glow_dim")
        for k in range(8):
            b = k * math.tau / 8
            m.box(math.cos(b) * 2.6 - 0.25, -7, 20 + math.sin(b) * 2.6 - 0.25, math.cos(b) * 2.6 + 0.25, -6.5, 20 + math.sin(b) * 2.6 + 0.25, "ochre2")
        for z0 in (8, 30):                                   # welded patches
            m.box(-3, -4.5, z0, 0.5, -4, z0 + 3, "rust2")
    elif st != "":
        for x in (-3.2, -0.4, 2.8):
            HB.vine(m, x, -4.9, rnd.randint(14, 23), 36, rnd, bloom=LEAF[st][0])
    else:
        m.bar((5, -1, 5), (5, -1, 37), 0.9, "copper")        # a riser pipe and a call panel
        for z in (10, 21, 32):
            m.box(3.5, -2.2, z, 6, 0.2, z + 1, "steel2")
        m.box(-2, -4.5, 15, 2, -3.5, 22, "dark")
        m.box(-1.5, -5, 17.5, 1.5, -4.5, 21, "cyan_dim")
        m.box(-1, -5, 19, 0.5, -4.5, 19.5, "dark")
        m.box(-1.5, -5, 15.5, -0.5, -4.5, 16.5, "lamp_amber")
        HB.stripes(m, HB.ring(m, -7, -7, 7, 7, 0.5) & (m.g[:, :, 3] > 0), period=3)
        HB.face_stripes(m, -6, 6, 0.5, 2, -7, period=3)
    return m


FEST_L = 114


def build_festoon(st):
    """Two slack lines from column to column and what hangs on them."""
    s = STYLES[st]
    m = F.Model(FEST_L, 5, 20)
    m.soft = False
    rnd = random.Random(name_seed(st) + 3)
    h = FEST_L / 2.0 - 0.6

    def sag(x, drop):
        return 18.5 - drop * (1 - (x / h) ** 2)

    wire = {"white": "gold2", "clan": "steel2", "hive": "umbra_violet", "gilt": "corv_gold2", "oruun": "gold2"}.get(st, "dark")
    for y, drop in ((-1.2, 9.0), (1.2, 5.0)):
        xs = np.linspace(-h, h, 40)
        for a, b in zip(xs, xs[1:]):
            m.bar((a, y, sag(a, drop)), (b, y, sag(b, drop)), 0.36, wire)
    colours = ("war_red", "opt_yellow", "teal", "umbra_violet", "ochre")
    X, Y, Z = m._grid()
    for k in range(9):
        x = -h + 2 * h * (k + 1) / 10.0
        z = sag(x, 9.0)
        if st == "gilt":                                     # paper lanterns, ribbed, lit from inside
            c = colours[k % 5]
            body = ((X - x) / 2.9) ** 2 + ((Y + 1) / 1.45) ** 2 + ((Z - z + 3.4) / 2.7) ** 2 <= 1
            m.fill(body, c)
            m.fill(body & (np.mod(Z - z, 1.5) < 0.5), "lamp_amber")
            for dz in (-0.9, -6.0):
                m.box(x - 1, -1.8, z + dz - 0.5, x + 1, -0.2, z + dz, "corv_gold")
            m.box(x - 0.25, -1.25, z - 8.5, x + 0.25, -0.75, z - 6.4, "corv_gold")
        elif st == "oruun":                                  # round lamps, no two on one level
            n = 1 + (k * 3) % 5
            m.box(x - 0.25, -1.25, z - n, x + 0.25, -0.75, z, "gold2")
            m.ellipsoid((x, -1, z - n - 2.2), (2.6, 1.5, 2.5), "oru_glow" if k % 2 else "oru_glow2")
            m.box(x - 1.2, -1.7, z - n - 0.5, x + 1.2, -0.3, z - n + 0.5, "oru_plum")
            m.fill((((X - x) / 2.7) ** 2 + ((Y + 1) / 1.5) ** 2 <= 1.05) & (np.abs(Z - (z - n - 2.2)) < 0.3), "gold")
            m.box(x - 0.25, -1.25, z - n - 5.4, x + 0.25, -0.75, z - n - 4.5, "gold2")
        elif st == "clan":                                   # pennants cut from sheet and sail
            c = ("banner", "ochre2", "war_red2")[k % 3]
            n = rnd.randint(5, 8)
            w = 2.7 * (1 - (z - 0.4 - Z) / n)
            flag = (Z < z - 0.4) & (Z > z - 0.4 - n) & (np.abs(X - x) < w) & (np.abs(Y + 1 - 0.4 * np.sin(Z)) < 0.4)
            m.fill(flag, c)
            m.fill(flag & (np.abs(X - x) > w - 0.6), {"banner": "olive2", "ochre2": "rusty", "war_red2": "red_dark"}[c])
            m.fill(flag & (np.abs(Z - (z - 2.6)) < 0.3) & (np.abs(X - x) < 1.2), "ivory2")
            if k % 3 == 1:                                   # a caged lamp
                m.box(x + 4, -2, z - 3.5, x + 6, 0, z - 1, "gunmetal2")
                m.box(x + 4.5, -2, z - 3, x + 5.5, 0, z - 1.5, "furnace")
        elif st == "hive":
            q = rnd.uniform(1.8, 3.2)
            m.ellipsoid((x, -1, z - 2.5), (1.6, 1.4, q), "red2")
            m.ellipsoid((x, -1.5, z - 2.9), (0.9, 1.0, q * 0.55), "red_glow_dim")
            m.dot(x, -2.2, z - 3, "red_glow", 0.55)
            m.bar((x, -1, z), (x + 0.6, -1, z - 2.5 - q - 1.5), 0.3, "umbra_violet")
        elif st == "white":                                  # glass drops on fine stems
            n = 2 + (k * 2) % 4
            m.box(x - 0.25, -1.25, z - n, x + 0.25, -0.75, z, "gold2")
            m.ellipsoid((x, -1, z - n - 1.4), (1.3, 1.2, 1.4), "lamp_amber")
            m.cylinder((x, -1, z - n - 0.6), 1.0, 1.2, "z", "lamp_amber", r2=0.3)
            m.box(x - 0.5, -1.5, z - n + 0.3, x + 0.5, -0.5, z - n + 0.8, "gold2")
        else:                                                # a bulb under a tin shade
            m.box(x - 0.25, -1.25, z - 1, x + 0.25, -0.75, z, "gunmetal")
            m.cylinder((x, -1, z - 2), 1.45, 1.2, "z", "gunmetal", r2=0.6)
            m.ellipsoid((x, -1, z - 2.6), (1.1, 1.1, 1.2), "lamp_amber")
            m.dot(x, -1.8, z - 2.6, "window", 0.5)
    for k in range(6):
        x = -h + 2 * h * (k + 1) / 7.0
        m.dot(x, 1.2, sag(x, 5.0) - 0.8, s["glow"], 0.6)
    return m


def build_drape(st, v):
    m = F.Model(16, 5, 20)
    m.soft = False
    rnd = random.Random(name_seed(st) + 31 * (v + 1))
    s = STYLES[st]
    if st == "clan":
        if v == 1:                                           # chains and a hook
            for x, n in ((-4, 12), (3, 16)):
                for k in range(n):                           # links, flat and on edge in turn
                    z = 19.5 - k
                    if k % 2:
                        m.box(x - 0.25, -0.75, z - 1, x + 0.25, 0.25, z + 0.5, "steel2")
                    else:
                        m.box(x - 0.75, -0.5, z - 1, x + 0.75, 0, z + 0.5, "steel2")
                        m.box(x - 0.25, -0.5, z - 0.5, x + 0.25, 0, z, 0)
            HB.wheel(m, 3.2, 2.4, 1.9, -0.75, 0.25, "rusty", r0=1.0)
            m.box(3.2, -0.75, 2.4, 6, 0.25, 3.6, 0)
            m.box(2.5, -0.75, 3.4, 3.5, 0.25, 5, "rusty")
        else:                                                # torn cloth over the rail
            c, d = (("banner", "olive2"), ("war_red2", "red_dark"), ("ochre2", "rusty"))[v]
            X, Y, Z = m._grid()
            drop = 12.5 + 3.5 * F.noise3((m.sx, 1, 1), 3.2, v + 5)[:, :1, :1] + 1.2 * np.sin(X * 2.1) - 3 * (np.abs(X) > 6)
            fold = 0.75 * np.sin(X * 1.5 + v)
            on = (np.abs(X) < 7) & (Z > 20 - drop) & (np.abs(Y + 0.6 - fold) < 0.55)
            m.fill(on, c)
            m.fill(on & (np.sin(X * 1.5 + v) > 0.45), d)     # the back of each fold in shade
            m.fill(on & (Z > 13) & (Z < 14.5), "ivory2")
            m.fill(on & (Z > 12) & (Z < 12.5), "ivory2")
            m.fill(on & ((X - 2) ** 2 + (Z - 9.5) ** 2 < 1.6), 0)
        return m
    if st == "hive":
        for k in range(8):
            x, n = rnd.uniform(-7, 7), rnd.randint(6, 17)
            m.bar((x, -0.4, 20), (x + rnd.uniform(-0.8, 0.8), -0.6, 20 - n), 1.5, "umbra_black" if k % 2 else "red_dark", r2=0.4)
            m.dot(x, -0.7, 19.6 - n, "red_glow", 0.6)
        for k in range(4):                                   # webs between them
            a = rnd.uniform(-6, 2)
            m.sag((a, -0.3, 19), (a + rnd.uniform(3, 5), -0.3, 18), rnd.uniform(3, 6), 0.35, "umbra_violet")
        return m
    # a planted trough on the edge with vines over it
    m.box(-7, -0.5, 16, 7, 2, 19, s["body"])
    m.box(-7, -1, 16, 7, -0.5, 16.5, s["trim"])
    m.box(-7, -1, 18.5, 7, -0.5, 19, s["trim"])
    for x in (-7, -2.5, 2, 6.5):
        m.box(x, -1, 16, x + 0.5, -0.5, 19, s["trim"])
    on = HB.leaves(m, [((x, 0.2, 18.5), (1.8, 1.9, 1.7)) for x in np.arange(-6.2, 7, 1.6)], seed=v + 11, rag=0.4)
    HB.flowers(m, on, 5, rnd, LEAF.get(st, LEAF[""]), 0.5)
    for k in range(5 + v):
        HB.vine(m, -5.6 + 11.2 * k / (4 + v) + rnd.uniform(-0.6, 0.6), -1.4, rnd.randint(1, 11), 19, rnd, bloom=LEAF.get(st, LEAF[""])[0])
    return m


def build_trough(st):
    s = STYLES[st]
    m = F.Model(32, 9, 15)
    m.soft = False
    rnd = random.Random(name_seed(st) + 57)
    if st == "clan":                                         # offcuts stacked against the wall
        for k in range(8):
            x, z, w = rnd.uniform(-14, 9), rnd.randint(4, 11), rnd.randint(3, 7)
            y = -1 + k % 3
            c, d = rnd.choice((("rusty", "rust2"), ("olive", "olive2"), ("opt_iron", "opt_iron2"), ("ochre2", "rusty")))
            m.box(x, y, 0, x + w, y + 0.75, z, c)
            m.box(x, y, z - 0.5, x + w, y + 0.75, z, d)
            m.box(x + 0.5, y, 1, x + 1, y + 0.5, z - 1, d)
            m.box(x + w - 1.5, y, z - 1.5, x + w, y + 0.75, z, 0)          # a corner cut off
            HB.dots(m, [(x + 0.5, y, z - 1.5), (x + w - 2, y, 1.5)], "bare_metal")
        for y, z, r, x, n, c in ((-2.5, 1.6, 1.6, -14, 20, "steel2"), (-2.0, 4.4, 1.3, -12, 17, "rust2")):
            m.cylinder((x, y, z), r, n, "x", c)              # pipes, open ended
            m.cylinder((x, y, z), r - 0.6, 1.5, "x", 0)
            m.cylinder((x + 1, y, z), r - 0.6, 0.5, "x", "dark")
            m.cylinder((x + n - 1, y, z), r + 0.3, 1, "x", "gunmetal2")
        HB.wheel(m, 11, 4, 4.2, -3, -1, "dark", r0=2.2)      # a wheel
        for k in range(12):
            a = k * math.tau / 12
            m.box(11 + math.cos(a) * 4 - 0.5, -3, 4 + math.sin(a) * 4 - 0.5, 11 + math.cos(a) * 4 + 0.5, -1, 4 + math.sin(a) * 4 + 0.5, "umbra_black")
        HB.wheel(m, 11, 4, 2.3, -2.5, -1, "steel2")
        HB.wheel(m, 11, 4, 1.4, -2.5, -1.5, "gunmetal2")
        HB.wheel(m, 11, 4, 0.6, -3, -1.5, "ochre2")
        return m
    if st == "hive":
        m.ellipsoid((0, 1, 0), (15.5, 3.4, 2.2), "red_dark")
        for k in range(8):
            x, y, h = -13 + k * 3.7, rnd.uniform(-1, 1.6), rnd.uniform(3.8, 7.2)
            c, d = ("umbra_violet", "umbra_black") if k % 3 else ("red2", "red_dark")
            m.ellipsoid((x, y, 3.6), (2.5, 2.3, h), c)
            for q in range(3):                               # veins over it
                a = -0.5 - q * 1.05
                for t in np.linspace(0.1, 1.45, 9):
                    m.dot(x + 2.5 * math.cos(t) * math.cos(a), y + 2.3 * math.cos(t) * math.sin(a), 3.6 + h * math.sin(t), d, 0.42)
            m.dot(x, y - 2.1, 5, "red_glow", 0.8)
        return m
    m.box(-16, -2.5, 0, 16, 4, 4, s["body"])
    m.box(-15.5, -3, 1, 15.5, -2.5, 2, s["dim"])
    m.box(-16, -3, 0, 16, -2.5, 1, s["dark"])
    for x0 in (-15.5, -5, 5.5):                              # its panels
        m.box(x0, -3, 2.5, x0 + 10, -2.5, 4, s["body"])
        m.box(x0 + 0.5, -3, 3, x0 + 9.5, -2.5, 3.5, s["dark"])
    m.box(-16, -3, 4, 16, 4, 5, s["trim"])
    m.box(-15, -2, 4, 15, 3, 5, "ter_soil")
    blobs = []
    for k in range(13):
        blobs.append(((-13.5 + k * 2.25, rnd.uniform(-0.8, 1.4), 5.6), (rnd.uniform(1.6, 2.6), 2.2, rnd.uniform(2, 6.5))))
    on = HB.leaves(m, blobs, seed=name_seed(st) % 50, rag=0.5, zmin=5)
    for k in range(9):                                       # blades that stand out of it
        x = rnd.uniform(-13, 13)
        m.bar((x, -0.5, 6), (x + rnd.uniform(-2, 2), rnd.uniform(-2, 0), rnd.uniform(9.5, 13.5)), 0.5, rnd.choice(("leaf1", "leaf3")), r2=0.25)
    HB.flowers(m, on, 20, rnd, LEAF[st], 0.6)
    return m


def build_centre(st):
    """The plaza's centrepiece: a fountain, a forge, a brood tree, a gilt
    armillary, or the colony's first reactor core kept as a monument."""
    s = STYLES[st]
    m = F.Model(34, 30, 34)
    m.soft = False
    rnd = random.Random(name_seed(st) + 77)
    X, Y, Z = m._grid()
    R, A = np.hypot(X, Y), np.arctan2(Y, X)
    HB.disc(m, 0, 0, 14.5, 0, 1.5, s["dark"])
    HB.disc(m, 0, 0, 14, 1.5, 2, s["body"])
    if st == "white":
        HB.disc(m, 0, 0, 14, 2, 6, "rock4", r0=11.5)
        m.fill((R > 13.4) & (R < 14.2) & (Z > 2.5) & (Z < 5.5) & (np.abs(np.mod(A / (math.tau / 24), 1) - 0.5) > 0.44), "rock2", only_solid=True)
        m.fill((R > 13.4) & (R < 14.2) & (Z > 3.5) & (Z < 4), "rock1", only_solid=True)
        HB.disc(m, 0, 0, 14.3, 6, 7, "atlas_cream2", r0=11)
        HB.disc(m, 0, 0, 14, 6.5, 7, "ivory2", r0=13.4)
        HB.disc(m, 0, 0, 11.5, 2, 5, "liq_water")
        m.fill((R < 2.2 + 1.2 * np.clip((8 - Z) / 3, 0, 1)) & (Z > 5) & (Z < 13), "ivory2")
        m.fill((R < 2.4) & (R > 1.7) & (Z > 7) & (Z < 12) & (np.mod(A / (math.tau / 10), 1) < 0.35), "rock1", only_solid=True)
        for r, z, h in ((7.0, 12.0, 3.0), (3.6, 20.5, 2.5)):              # two bowls, turned
            bowl = (Z > z) & (Z < z + h) & (R < r * np.sqrt(np.clip((Z - z) / h, 0, 1) * 0.8 + 0.2))
            m.fill(bowl, "ivory")
            m.fill((R < r) & (R > r - 0.6) & (Z > z + h - 1) & (Z < z + h), "atlas_cream2")
            m.fill((R < r - 0.8) & (Z > z + h - 1) & (Z < z + h - 0.0), 0)
            m.fill((R < r - 0.8) & (Z > z + h - 1.5) & (Z < z + h - 0.5), "liq_water" if r > 5 else "teal_glow_dim")
        m.fill((R < 1.3) & (Z > 14) & (Z < 21), "ivory2")
        for r, z0, z1, n in ((7.3, 5, 14.5, 22), (3.9, 14.5, 22.5, 12)):  # water falling off both bowls
            fall = (np.abs(R - r - (z1 - Z) * 0.05) < 0.4) & (Z > z0) & (Z < z1)
            strand = np.mod(A / (math.tau / n), 1) < 0.42
            m.fill(fall & strand, "liq_water")
            m.fill(fall & strand & (np.mod(Z + np.floor(A / (math.tau / n)) * 1.7, 4) < 1.2), "rock_ice")
            ringy = (np.abs(R - r - (z1 - z0) * 0.05) < 0.8) & (Z > z0) & (Z < z0 + 0.5) & (np.mod(A / (math.tau / n), 1) < 0.6)
            m.fill(ringy, "rock_ice", only_empty=True)
        for k in range(9):                                                 # the jet
            a = k * 2.4
            m.dot(math.cos(a) * 0.12 * k, math.sin(a) * 0.12 * k, 22.5 + (9 - k) * 0.6, "rock_ice", 0.65)
        for k in range(8):
            a = k * math.tau / 8 + 0.3
            m.dot(math.cos(a) * 9.5, math.sin(a) * 9.5, 5, "lamp_amber", 0.8)
        return m
    if st == "clan":
        HB.disc(m, 0, 0, 13, 2, 7, "rock3", r0=8)
        for k in range(20):                                  # rough stones round the pit, two courses
            for c in range(2):
                a = (k + c * 0.5) * math.tau / 20
                q = 11.6 - c * 0.8
                m.ellipsoid((math.cos(a) * q, math.sin(a) * q * 0.97, 4 + c * 3), (rnd.uniform(1.8, 2.4), rnd.uniform(1.8, 2.2), rnd.uniform(1.6, 2.2)),
                            rnd.choice(("rock2", "rock4", "rock3")))
        n = F.noise3((m.sx, m.sy, 1), 3, 6)[:, :, 0]
        m.col((R[:, :, 0] < 8.5), 2, 5 + n * 2, "soot")
        m.col((R[:, :, 0] < 8.5) & (n > 0.42), 2, 5 + n * 2, "ember")
        for k in range(6):                                   # logs leant together
            a = k * math.tau / 6 + 0.2
            m.bar((math.cos(a) * 7, math.sin(a) * 6.5, 6), (math.cos(a) * 0.8, math.sin(a) * 0.8, 11), 0.9, "bark2")
            m.dot(math.cos(a) * 6.8, math.sin(a) * 6.4, 6.3, "ember", 1.1)
        for k in range(30):                                  # tongues of fire
            a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 6)
            hh = rnd.uniform(2, 5) if r > 3 else rnd.uniform(4, 9)
            x, y = math.cos(a) * r, math.sin(a) * r
            m.bar((x, y, 6), (x * 0.7 + rnd.uniform(-0.5, 0.5), y * 0.7, 6 + hh), 1.1, "furnace" if hh < 6 else "molten", r2=0.25)
        for a in (0.6, 2.54, 3.9, 5.5):                      # tripod with a cauldron
            m.bar((math.cos(a) * 13, math.sin(a) * 12, 4), (0, 0, 31.5), 0.95, "rusty")
        for z in (30, 30.8):
            HB.disc(m, 0, 0, 1.6, z, z + 0.5, "steel2")
        for k in range(8):                                   # the chain
            z = 22.5 + k
            w = (0.6, 0.25) if k % 2 else (0.25, 0.6)
            m.box(-w[0], -w[1], z, w[0], w[1], z + 1.2, "steel2")
        m.ellipsoid((0, 0, 19), (4.6, 4.4, 3.8), "opt_iron")
        m.fill((R < 4.4) & (Z > 21), 0)
        for a in (0.6, 2.54, 3.9, 5.5):
            m.bar((math.cos(a) * 13, math.sin(a) * 12, 4), (0, 0, 31.5), 0.95, "rusty", only_empty=True)
        HB.disc(m, 0, 0, 4.4, 20.5, 21.5, "opt_iron", r0=3.4)
        HB.disc(m, 0, 0, 4.8, 21.5, 22, "opt_iron2", r0=3.4)
        HB.disc(m, 0, 0, 3.4, 19, 21, "green_glow_dim")
        m.bar((-4, 0, 22), (0, 0, 24.5), 0.35, "steel2")
        m.bar((4, 0, 22), (0, 0, 24.5), 0.35, "steel2")
        for x, y in ((-1.5, -1), (1.2, 0.6), (0.4, -2)):
            m.dot(x, y, 21.1, "green_glow", 0.6)
        return m
    if st == "hive":
        r = 7 * np.clip(1 - Z / 30.0, 0, 1) ** 1.7 + 1.6
        d = np.hypot(X - 1.6 * np.sin(Z * 0.28), Y)
        trunk = (Z > 2) & (Z < 26) & (d < r)
        m.fill(trunk, "umbra_black")
        m.fill(trunk & (np.mod(Z + A * 1.3, 4) < 0.9), "umbra_violet")                # rings that wind up it
        m.fill(trunk & (d > r - 0.6) & (F.noise3(m.g.shape, 4, 3) > 0.72), "red_dark")
        for k in range(9):
            a = k * math.tau / 9
            ca, sa = math.cos(a), math.sin(a)
            top = 24 + 3 * math.sin(k * 2.0)
            m.bar((ca * 3, sa * 3, 6), (ca * 8.5, sa * 7.5, 2.6), 1.5, "umbra_violet", r2=1.0)
            m.bar((ca * 8.5, sa * 7.5, 2.6), (ca * 13.5, sa * 12, 1.2), 1.0, "umbra_violet", r2=0.5)
            m.bar((0, 0, 23), (ca * 7, sa * 6, 27.5 + math.sin(k * 2.0)), 1.1, "umbra_black", r2=0.7)
            m.bar((ca * 7, sa * 6, 27.5 + math.sin(k * 2.0)), (ca * 12, sa * 10, top + 3), 0.7, "umbra_black", r2=0.4)
            m.ellipsoid((ca * 12, sa * 10, top), (2.3, 2.3, 3.2), "red2")
            m.ellipsoid((ca * 12, sa * 10 - 0.6, top - 0.5), (1.4, 2.0, 1.9), "red_glow_dim")
            m.dot(ca * 12, sa * 10 - 2.3, top, "red_glow", 0.7)
            b = a + 0.35
            m.ellipsoid((math.cos(b) * 9.5, math.sin(b) * 8.5, 4), (2.2, 2.1, 3.2), "red_glow_dim" if k % 3 == 0 else "red2")
            for t in np.linspace(-0.2, 1.4, 8):
                m.dot(math.cos(b) * 9.5 + 2.2 * math.cos(t), math.sin(b) * 8.5 - 0.5, 4 + 3.2 * math.sin(t), "red_dark", 0.4)
        return m
    if st == "gilt":
        HB.disc(m, 0, 0, 12, 2, 5, "corv_navy")
        m.fill((R > 11.4) & (R < 12.2) & (Z > 2.5) & (Z < 4.5) & (np.abs(np.mod(A / (math.tau / 12), 1) - 0.5) > 0.42), "corv_gold2", only_solid=True)
        HB.disc(m, 0, 0, 12.5, 5, 6, "corv_gold", r0=10.5)
        HB.disc(m, 0, 0, 10.5, 5, 5.5, "corv_navy2")
        for k in range(24):                                  # hour marks on the dial
            a = k * math.tau / 24
            m.bar((math.cos(a) * 6.6, math.sin(a) * 6.6, 5.3), (math.cos(a) * (8 if k % 2 else 8.8), math.sin(a) * (8 if k % 2 else 8.8), 5.3), 0.3, "corv_gold2")
        m.fill((Z > 5) & (Z < 9) & (R < 5 - (Z - 5) * 0.6), "corv_gold2")
        HB.disc(m, 0, 0, 5.2, 5, 6, "corv_gold2")
        m.cylinder((0, 0, 8), 1.3, 4, "z", "corv_gold")
        HB.disc(m, 0, 0, 1.9, 10, 10.5, "corv_gold2")
        cz = 21.5
        rr = np.sqrt(X ** 2 + Y ** 2 + (Z - cz) ** 2)
        m.fill(rr < 4.2, "lamp_amber")
        m.fill((rr < 4.5) & (np.abs(Z - cz) < 0.5), "corv_gold")
        m.fill((rr < 4.5) & (np.abs(X) < 0.3), "corv_gold")
        for (a, b, c, r0) in ((0, 0.35, 1, 11), (1, 0.2, 0.5, 9.4), (-0.8, 0.6, 0.6, 7.6)):   # its rings
            n = math.sqrt(a * a + b * b + c * c)
            off = np.abs((X * a + Y * b + (Z - cz) * c) / n)
            m.fill((off < 0.75) & (np.abs(rr - r0) < 0.45), "corv_gold")
            m.fill((off < 0.3) & (np.abs(rr - r0) < 0.75), "corv_gold2")
        for a, r0, q in ((0.5, 11, 0.9), (2.6, 9.4, 0.8), (4.4, 7.6, 0.7)):   # a world on each
            m.dot(math.cos(a) * r0, math.sin(a) * r0 * 0.9, cz - math.sin(a) * r0 * 0.33, ("teal2", "war_red", "ivory2")[int(a) % 3], q + 0.5)
        for k in range(12):
            a = k * math.tau / 12
            m.box(math.cos(a) * 9.7 - 0.5, math.sin(a) * 9.7 - 0.5, 5, math.cos(a) * 9.7 + 0.5, math.sin(a) * 9.7 + 0.5, 6, "window")
        return m
    m.block(-12, -10, 2, 12, 10, 4.5, "gunmetal", r=1)
    m.block(-11.5, -9.5, 4.5, 11.5, 9.5, 5, "gunmetal2", r=1)
    HB.stripes(m, HB.ring(m, -12, -10, 12, 10, 1.5) & (m.g[:, :, 6] > 0), period=4)
    HB.face_stripes(m, -11, 11, 2.5, 4, -10, period=4)
    m.cylinder((0, 0, 5), 6.4, 22, "z", "opt_iron")
    m.cylinder((0, 0, 9), 7.0, 13, "z", "cyan_dim")
    glass = (R > 6.3) & (R < 7.1) & (Z > 9) & (Z < 22)
    m.fill(glass & (np.mod(Z, 3) < 0.5), "engine_dim")       # rods behind thick glass
    m.fill(glass & (np.mod(A / (math.tau / 30), 1) < 0.3) & (np.mod(Z, 3) >= 0.5), "cyan")
    for k in range(10):
        a = k * math.tau / 10
        m.cylinder((math.cos(a) * 7.2, math.sin(a) * 7.2, 5), 0.85, 22, "z", "steel2")
        for z in (10.5, 18):
            m.cylinder((math.cos(a) * 7.2, math.sin(a) * 7.2, z), 1.15, 0.75, "z", "steel")
    for z in (8, 15, 22):
        c, d = ("brass", "gold2") if z == 15 else ("gunmetal", "steel2")
        HB.disc(m, 0, 0, 8.6, z, z + 2, c)
        HB.disc(m, 0, 0, 8.9, z + 0.5, z + 1.5, c)
        for k in range(20):
            a = (k + 0.5) * math.tau / 20
            m.box(math.cos(a) * 8.9 - 0.25, math.sin(a) * 8.9 - 0.25, z + 0.75, math.cos(a) * 8.9 + 0.25, math.sin(a) * 8.9 + 0.25, z + 1.25, d)
    HB.disc(m, 0, 0, 8, 26, 28, "gunmetal")
    HB.disc(m, 0, 0, 7.4, 28, 29, "gunmetal2")
    m.ellipsoid((0, 0, 29), (5.5, 5.5, 3.4), "opt_iron")
    m.fill((np.abs(X) < 0.3) & (R < 5.6) & (Z > 29) & (m.g > 0), "opt_iron2")
    m.fill((np.abs(Y) < 0.3) & (R < 5.6) & (Z > 29) & (m.g > 0), "opt_iron2")
    m.cylinder((0, 0, 32), 1.1, 0.5, "z", "steel2")
    m.dot(0, 0, 32.9, "lamp_red", 0.7)
    for sx in (-1, 1):                                       # cut pipes and the plaque
        m.cylinder((sx * 10, 3, 5), 1.5, 13, "z", "copper")
        m.bar((sx * 10, 3, 18), (sx * 6, 1, 21), 1.4, "copper")
        m.dot(sx * 10, 3, 18, "copper", 1.7)
        HB.disc(m, sx * 10, 3, 2.3, 5, 5.5, "steel2")
        HB.disc(m, sx * 10, 3, 2.3, 9.25, 10, "steel2")
        HB.disc(m, sx * 10, 3, 2.3, 10.25, 11, "steel2")
        HB.disc(m, sx * 9, -5, 1.7, 5, 5.5, "steel2")        # a sawn-off stub, capped
        HB.disc(m, sx * 9, -5, 1.3, 5.5, 7, "copper")
        HB.disc(m, sx * 9, -5, 1.6, 7, 7.5, "steel2")
    m.box(-5, -10.5, 3, 5, -9, 9, "brass")
    m.box(-5, -11, 3, 5, -10.5, 3.5, "gold2")
    m.box(-5, -11, 8.5, 5, -10.5, 9, "gold2")
    for z, x1 in ((7.25, 4), (6, 2.5), (5, 3.5), (4, 1.5)):
        m.box(-4, -11, z, x1, -10.5, z + 0.5, "ivory")
    HB.dots(m, [(x, -11, z) for x in (-4.75, 4.25) for z in (4, 7.75)], "steel")
    return m


MODELS = {}
for _st in STYLES:
    _x = "_" + _st if _st else ""
    for _v in range(4):
        MODELS["vx_int_dp_isle%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_isle(s, v)
    for _v in range(2):
        MODELS["vx_int_dp_channel%s%s" % ("_v2" if _v else "", _x)] = lambda s=_st, v=_v: build_channel(s, v)
    for _v in range(3):
        MODELS["vx_int_dp_drape%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_drape(s, v)
    for _n, _b in (("kerb", build_kerb), ("step", build_step), ("column", build_column), ("festoon", build_festoon),
                   ("trough", build_trough), ("centre", build_centre)):
        if (_st, _n) == ("oruun", "centre"):
            continue                                         # the Great Chime stands there (oruun.py)
        MODELS["vx_int_dp_%s%s" % (_n, _x)] = lambda s=_st, b=_b: b(s)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_int_dp_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", *F.save(m, n, fast))


if __name__ == "__main__":
    main()
