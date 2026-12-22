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

import clutter as CL  # noqa: E402
import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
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
    """Paving in staggered courses; one variant carries an inlaid stud."""
    s = STYLES[st]
    m = V.Model(16, 16, 4)
    rnd = random.Random(name_seed(st) + v * 17)
    m.box(-8, -8, 0, 8, 8, 2, s["slab"][0])
    X, Y = K.xy(m)
    if st == "hive":
        # grown, not laid: cells round scattered seeds
        pts = [(rnd.uniform(-8, 8), rnd.uniform(-8, 8)) for _ in range(7)]
        d = np.sort(np.stack([np.hypot(X - a, Y - b) for a, b in pts]), axis=0)
        m.g[(d[1] - d[0]) < 0.9, 1] = M[s["joint"]]
        m.g[(d[1] - d[0] < 0.9) & (np.random.RandomState(v).rand(16, 16) < 0.12), 1] = M[s["inlay"]]
        return m
    rows = ((-8, 8),) if st in ("white", "clan") else ((-8, -4), (-4, 0), (0, 4), (4, 8))
    for r, (y0, y1) in enumerate(rows):
        band = (Y > y0) & (Y < y1)
        cut = (-3 if (r + v) % 2 else 4) + (v % 2)
        for side in (X < cut, X >= cut):
            m.g[band & side, 1] = M[rnd.choice(s["slab"])]
        m.g[band & (Y < y0 + 1), 1] = M[s["joint"]]
        if len(rows) == 1 or (r + v) % 3 == 0:               # planks run on past most tiles
            m.g[band & (np.abs(X - cut - 0.5) < 0.6), 1] = M[s["joint"]]
        if st == "clan":                                     # rivets
            for x in (cut - 2, cut + 2):
                for y in (y0 + 2, y1 - 2):
                    vox(m, x + 0.5, y + 0.5, 2, "ochre2")
    if v == 3:
        m.g[(np.abs(X - cut - 0.5) + np.abs(Y - 0.5)) < 2.2, 1] = M[s["inlay"]]     # a stud on the joint
    return m


def build_kerb(st):
    s = STYLES[st]
    m = V.Model(16, 4, 6)
    m.box(-8, -1, 0, 8, 2, 5, s["dark"])
    m.box(-8, -1, 0, 8, 0, 1, s["body"])
    KI.face_cells(m, -7, 7, 3, 4, s["dim"], j=1)
    m.box(-8, -2, 4, 8, 2, 6, s["body"])                     # the lip overhangs its light
    m.paint_top(K.rect_mask(m, -8, -2, 8, -1), s["trim"])
    m.paint_top(K.rect_mask(m, -8, -2, -7, 2), s["dark"])    # joint
    for x in (-4.5, 0.5, 5.5):
        vox(m, x, -0.5, 3, s["glow"])
    return m


def build_step(st):
    s = STYLES[st]
    m = V.Model(32, 8, 4)
    m.box(-16, -4, 0, 16, 4, 3, s["slab"][0])
    KI.face_cells(m, -15, 15, 1, 2, s["dim"])
    m.paint_top(K.rect_mask(m, -16, -4, 16, -3), s["trim"])
    m.paint_top(K.rect_mask(m, -16, -3, -15, 4) | K.rect_mask(m, 15, -3, 16, 4), s["dark"])
    X, Y = K.xy(m)
    m.paint_top((np.abs(X) < 14) & (np.floor(Y) % 2 == 0) & (Y > -2), s["dark"])   # tread grip
    return m


# ================================================================= channel

CH = 14
BED = 8


def build_channel(st, v):
    """A trench a tile wide under an open grate. Its bed is BED voxels up:
    any deeper and the camera sees only the far wall."""
    s = STYLES[st]
    m = V.Model(16, 16, CH)
    rnd = random.Random(name_seed(st) + 91 + v)
    m.box(-8, -8, 0, 8, 8, CH, s["dark"])
    X, Y = K.xy(m)
    pit = K.rect_mask(m, -8, -6, 8, 6)
    m.g[pit, BED:] = 0
    # the far wall, the one the camera sees
    j = K.idx(m, 0, 6.5)[1]
    m.g[:, j, 1:CH - 1] = M[s["body"]]
    m.g[:, j, 11] = M[s["dim"]]
    for x in (-7, 1):
        i = K.idx(m, x + 0.5, 0)[0]
        m.g[i, j - 1, 1:CH - 2] = M[s["trim"]]
    if st in ("white", "gilt", "oruun"):                     # a planted stream
        m.g[pit, 1:BED + 1] = M[{"white": "blue2", "gilt": "teal2"}.get(st, "oru_indigo")]
        rip = pit & (np.sin(X * 0.8 + Y * 1.7 + v) > 0.75)
        m.g[rip, BED] = M[{"white": "teal_glow_dim", "gilt": "teal"}.get(st, "oru_lilac2")]
        for _ in range(5):
            x, y = rnd.uniform(-7, 7), rnd.uniform(-4, 4.5)
            m.ellipsoid((x, y, BED + 1), (1.6, 1.3, rnd.uniform(1, 2.6)), rnd.choice(("leaf1", "leaf3", "leaf2")))
        vox(m, rnd.uniform(-6, 6), 1, BED + 1, LEAF[st][0])
        vox(m, rnd.uniform(-6, 6), -3, BED + 1, s["glow"])
    elif st == "clan":                                       # slag running through rubble
        run = pit & (np.abs(Y - 1.4 * np.sin((X + 8) * math.tau / 16)) < 2.6)
        m.g[pit, 1:BED + 1] = M["soot"]
        m.g[run, BED] = M["ember"]
        m.g[run & (np.random.RandomState(v + 5).rand(16, 16) < 0.35), BED] = M["furnace"]
        for _ in range(6):
            x, y = rnd.uniform(-7, 7), rnd.choice((-4.5, 4.5))
            m.ellipsoid((x, y, BED + 1), (1.8, 1.4, 1.8), rnd.choice(("rock3", "rusty")))
    elif st == "hive":                                       # a vein, with eggs along it
        m.g[pit, 1:BED + 1] = M["red_dark"]
        m.g[pit & (np.abs(Y - np.sin((X + 8) * math.tau / 16)) < 1.5), BED] = M["red_glow_dim"]
        for _ in range(4):
            x, y = rnd.uniform(-6, 6), rnd.choice((-3.6, 3.8))
            m.ellipsoid((x, y, BED + 2), (1.9, 1.7, 2.6), "red2")
            vox(m, x, y - 1.4, BED + 3, "red_glow")
    else:                                                    # the station's plumbing
        m.cylinder((-8, 3, BED + 2), 2.2, 16, "x", "pipe")
        m.cylinder((-8, -2.5, BED + 1), 1.6, 16, "x", "copper")
        m.cylinder((-3 + 6 * v, 3, BED + 2), 2.9, 1.5, "x", "steel2")
        m.cylinder((4 - 7 * v, -2.5, BED + 1), 2.2, 1.5, "x", "brass")
        for y, mat in ((0.5, "war_red2"), (5.4, "blue2")):
            line3(m, (-8, y, BED), (0, y - 0.6, BED), mat)
            line3(m, (0, y - 0.6, BED), (7.9, y, BED), mat)
        vox(m, -1.5, 5.5, BED + 4, "lamp_green")
    # the grate you walk on: thin bars across, one spar along
    for x in (-8, 0):
        m.box(x, -6, CH - 2, x + 1, 6, CH - 1, s["body"])
    m.box(-8, 0, CH - 2, 8, 1, CH - 1, s["body"])
    for y in (-8, 6):
        m.box(-8, y, CH - 1, 8, y + 2, CH, s["body"])
    m.paint_top(K.rect_mask(m, -8, -6.9, 8, -6) | K.rect_mask(m, -8, 6, 8, 6.9), s["trim"])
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
    m = V.Model(14, 14, 44)
    rnd = random.Random(name_seed(st) + 7)
    if st == "hive":                                         # a grown spine with ribs
        for z in range(44):
            r = 3.0 + 2.6 * abs(z / 43.0 - 0.5) ** 1.5 * 2.4 + (0.9 if z % 6 < 2 else 0)
            KI.disc_slab(m, 0.6 * math.sin(z * 0.2), 0, min(r, 6.6), z, z + 1, "umbra_violet" if z % 6 < 2 else "umbra_black")
        for z in range(8, 38, 6):
            for x in (-1.5, 1.5):
                m.box(x - 0.5, -6, z, x + 0.5, -2, z + 1, "red_glow_dim")
        for x in (-3, 3):
            m.ellipsoid((x, -3, 38), (2.2, 2, 3), "red_glow_dim")
        return KR.finish(m, seed=5, dapple=0.15, light=0.3)
    KI.round_box(m, -7, -7, 0, 7, 7, 3, s["dark"], r=0)
    KI.round_box(m, -6, -6, 3, 6, 6, 7, s["body"])
    round_ = st in ("white", "gilt", "oruun")
    if round_:
        m.cylinder((0, 0, 6), 4.4, 30, "z", s["body"])
        X, Y = K.xy(m)
        a = np.arctan2(Y, X)
        flute = (np.hypot(X, Y) > 3.4) & (np.hypot(X, Y) <= 4.6) & (np.floor((a + 9) * 8 / math.pi) % 2 == 0)
        m.g[flute, 8:34] = M[s["dark"]]
    else:
        m.box(-4, -4, 7, 4, 4, 36, s["body"])
        m.box(-2, -4, 9, 2, -3, 34, s["dark"])
        for z in range(10, 34, 4):                           # cross bracing in the recess
            line3(m, (-1.5, -2.6, z), (1.5, -2.6, z + 3), s["trim"])
        for x in (-4, 3):
            m.box(x, -5, 7, x + 1, -4, 36, s["trim"])
    for z in (12, 27):                                       # collars
        if round_:
            KI.disc_slab(m, 0, 0, 5.2, z, z + 2, s["trim"])
        else:
            KI.round_box(m, -5, -5, z, 5, 5, z + 2, s["trim"], r=0)
    # capital: flared, with its light tucked under the top plate
    KI.round_box(m, -5, -5, 36, 5, 5, 38, s["trim"], r=0)
    m.box(-5, -5, 38, 5, 5, 40, s["dim"])
    for x in (-3.5, 0.5, 3.5):
        for z in (38, 39):
            vox(m, x, -4.5, z, s["glow"])
    KI.round_box(m, -7, -7, 40, 7, 7, 43, s["body"], r=1)
    m.paint_top(K.ring_of_rect(m, -6, -6, 6, 6), s["trim"])
    m.paint_top(K.rect_mask(m, -5, -5, 5, 5), s["slab"][0])
    if st == "clan":                                         # bands, chains and a scrap shield
        line3(m, (-4, -4.6, 34), (3, -5, 24), "steel2")
        line3(m, (3, -5, 24), (-3, -5, 15), "steel2")
        KI.disc_xz(m, 0, 20, 3.6, -6, -5, "olive")
        KI.ring_xz(m, 0, 20, 2.8, 3.8, -6, -5, "ochre2")
        KI.disc_xz(m, 0, 20, 1.2, -7, -5, "green_glow_dim")
    elif st != "":
        for x in (-3, 0, 3):
            vine(m, x, -4.4, rnd.randint(16, 24), 36, rnd, st)
    else:
        m.box(4, -2, 5, 6, 0, 37, "copper")                  # a riser pipe and a call panel
        m.box(-2, -5, 15, 2, -4, 22, "dark")
        KI.face_cells(m, -1.6, 1.6, 17, 21, "cyan_dim", j=2)
        K.hazard(m, K.ring_of_rect(m, -7, -7, 7, 7))
    return KR.finish(m, seed=name_seed(st) % 97, dapple=0.12, light=0.4)


FEST_L = 114


def build_festoon(st):
    """Two slack lines from column to column and what hangs on them."""
    s = STYLES[st]
    m = V.Model(FEST_L, 5, 20)
    rnd = random.Random(name_seed(st) + 3)
    h = FEST_L / 2.0 - 0.6

    def sag(x, drop):
        return 18.5 - drop * (1 - (x / h) ** 2)

    wire = {"white": "gold2", "clan": "steel2", "hive": "umbra_violet", "gilt": "corv_gold2", "oruun": "gold2"}.get(st, "dark")
    for y, drop in ((-1.2, 9.0), (1.2, 5.0)):
        prev = None
        for k in range(58):
            x = -h + 2 * h * k / 57.0
            p = (x, y, sag(x, drop))
            if prev:
                line3(m, prev, p, wire)
            prev = p
    colours = ("war_red", "opt_yellow", "teal", "umbra_violet", "ochre")
    for k in range(9):
        x = -h + 2 * h * (k + 1) / 10.0
        z = sag(x, 9.0)
        if st == "gilt":                                     # paper lanterns
            m.ellipsoid((x, -1, z - 3), (2.9, 2.0, 2.7), colours[k % 5])
            m.box(x - 1, -3, z - 4, x + 1, -2, z - 2, "lamp_amber")
            vox(m, x, -1, z - 6, "corv_gold")
        elif st == "oruun":                                  # round lamps, no two on one level
            n = 1 + (k * 3) % 5
            m.box(x - 0.4, -1.4, z - n, x + 0.4, -0.6, z, "gold2")
            m.ellipsoid((x, -1, z - n - 2), (2.7, 2.0, 2.5), "oru_glow" if k % 2 else "oru_glow2")
            m.box(x - 1, -1.6, z - n, x + 1, -0.4, z - n + 1, "oru_plum")
        elif st == "clan":                                   # pennants cut from sheet and sail
            c = ("banner", "ochre2", "war_red2")[k % 3]
            n = rnd.randint(5, 8)
            for d in range(n):
                w = 2.6 * (1 - d / n) + 0.3
                m.box(x - w, -1.6, z - 1 - d, x + w, -0.6, z - d, c)
            if k % 3 == 1:
                m.box(x + 4, -2, z - 3, x + 6, 0, z - 1, "furnace")
        elif st == "hive":
            m.ellipsoid((x, -1, z - 2.5), (1.6, 1.6, rnd.uniform(1.8, 3.2)), "red2")
            vox(m, x, -2.4, z - 3, "red_glow")
        elif st == "white":                                  # glass drops on fine stems
            n = 2 + (k * 2) % 4
            m.box(x - 0.4, -1.4, z - n, x + 0.4, -0.6, z, "gold2")
            m.ellipsoid((x, -1, z - n - 1), (1.4, 1.4, 1.6), "lamp_amber")
        else:
            vox(m, x, -1, z - 1, "gunmetal")
            m.box(x - 1, -2, z - 3, x + 1, 0, z - 1, "lamp_amber")
            vox(m, x + 0.5, -1.5, z - 2, "window")
    for k in range(6):
        x = -h + 2 * h * (k + 1) / 7.0
        vox(m, x, 1.2, sag(x, 5.0) - 1, s["glow"])
    return m


def build_drape(st, v):
    m = V.Model(16, 5, 20)
    rnd = random.Random(name_seed(st) + 31 * (v + 1))
    s = STYLES[st]
    if st == "clan":
        if v == 1:                                           # chains and a hook
            for x, n in ((-4, 12), (3, 16)):
                for k in range(n):
                    vox(m, x + (0.5 if k % 3 == 1 else 0), -0.5, 19 - k, "steel2" if k % 3 else "ochre2")
            m.box(2, -1.5, 1, 5, 0, 4, "rusty")
        else:                                                # torn cloth over the rail
            c = ("banner", "war_red2", "ochre2")[v]
            for i in range(14):
                x = -6.5 + i
                n = 11 + rnd.randint(0, 6) - (4 if i in (0, 13) else 0)
                m.box(x - 0.5, -0.8 - (0.9 if i % 4 < 2 else 0), 20 - n, x + 0.5, 0.2, 20, c)
            KI.face_paint(m, -6.5, 6.5, 13, 15, "ivory2")
        return KR.finish(m, seed=v + 3, dapple=0.15, light=0.3)
    if st == "hive":
        for k in range(6):
            x, n = rnd.uniform(-7, 7), rnd.randint(6, 17)
            for z in range(n):
                r = 0.5 + 1.1 * (1 - z / n)
                m.box(x - r, -1.2, 19 - z, x + r, 0.4, 20 - z, "umbra_black" if k % 2 else "red_dark")
            vox(m, x, -0.6, 19 - n, "red_glow")
        return m
    # a planted trough on the edge with vines over it
    m.box(-7, -1, 16, 7, 2, 19, s["body"])
    KI.face_paint(m, -7, 7, 16, 17, s["trim"])
    for x in np.arange(-6.5, 7, 1.7):
        m.ellipsoid((x, 0, 18.6), (1.7, 1.7, 1.5), rnd.choice(("leaf1", "leaf2", "leaf3")))
    for k in range(4 + v):
        vine(m, rnd.uniform(-6, 6), -0.8, rnd.randint(1, 11), 19, rnd, st)
    return m


def build_trough(st):
    s = STYLES[st]
    m = V.Model(32, 9, 15)
    rnd = random.Random(name_seed(st) + 57)
    if st == "clan":                                         # offcuts stacked against the wall
        for k in range(7):
            x, z = rnd.uniform(-14, 10), rnd.randint(4, 11)
            m.box(x, -1 + k % 3, 0, x + rnd.randint(3, 7), k % 3, z, rnd.choice(("rusty", "olive", "opt_iron", "ochre2")))
        m.cylinder((-14, -2.5, 1.5), 1.6, 20, "x", "steel2")
        m.cylinder((-12, -2.0, 4.2), 1.4, 17, "x", "rust2")
        KI.ring_xz(m, 11, 4, 1.6, 4.2, -3, -1, "dark")       # a wheel
        KI.disc_xz(m, 11, 4, 1.7, -3, -1, "steel2")
        return KR.finish(m, seed=9, dapple=0.25, light=0.35)
    if st == "hive":
        m.box(-15, -2, 0, 15, 4, 2, "red_dark")
        for k in range(8):
            x = -13 + k * 3.7
            m.ellipsoid((x, rnd.uniform(-1, 2), 4), (2.6, 2.4, rnd.uniform(3.5, 7.5)), "umbra_violet" if k % 3 else "red2")
            vox(m, x, -2.2, 5, "red_glow")
        return KR.finish(m, seed=9, dapple=0.2, light=0.3)
    m.box(-16, -3, 0, 16, 4, 5, s["body"])
    KI.face_paint(m, -15, 15, 1, 2, s["dim"])
    m.paint_top(K.rect_mask(m, -15, -2, 15, 3), "ter_soil")
    m.paint_top(K.ring_of_rect(m, -16, -3, 16, 4), s["trim"])
    before = m.g.copy()
    for k in range(13):
        x = -13.5 + k * 2.25
        m.ellipsoid((x, rnd.uniform(-1, 1.6), 6), (rnd.uniform(1.6, 2.6), 2.2, rnd.uniform(2, 6.5)),
                    rnd.choice(("leaf1", "leaf2", "leaf3", "leaf1")), only_empty=True)
    new = (m.g != before) & (np.random.RandomState(4).rand(*m.g.shape) < 0.16)
    m.g[new] = 0
    h = m.heights()
    for _ in range(14):
        i, j = rnd.randrange(m.sx), rnd.randrange(m.sy)
        if h[i, j] > 6:
            m.g[i, j, h[i, j] - 1] = M[rnd.choice(LEAF[st])]
    return KR.finish(m, seed=9, dapple=0.15, light=0.5)


def build_centre(st):
    """The plaza's centrepiece: a fountain, a forge, a brood tree, a gilt
    armillary, or the colony's first reactor core kept as a monument."""
    s = STYLES[st]
    m = V.Model(34, 30, 34)
    rnd = random.Random(name_seed(st) + 77)
    X, Y = K.xy(m)
    KI.disc_slab(m, 0, 0, 14.5, 0, 2, s["dark"])
    if st == "white":
        KI.disc_slab(m, 0, 0, 14, 2, 6, "rock4", r0=11.5)
        KI.disc_slab(m, 0, 0, 14, 6, 7, "atlas_cream2", r0=11)
        KI.disc_slab(m, 0, 0, 11.5, 2, 5, "blue2")
        d = np.hypot(X, Y)
        m.g[(d < 11) & (np.sin(d * 2.1) > 0.6), 4] = M["teal"]
        m.cylinder((0, 0, 5), 2.2, 9, "z", "ivory2")
        KI.disc_slab(m, 0, 0, 7, 13, 15, "ivory")
        KI.disc_slab(m, 0, 0, 6, 14, 15, "teal")
        m.cylinder((0, 0, 15), 1.3, 7, "z", "ivory2")
        KI.disc_slab(m, 0, 0, 3.6, 21, 23, "ivory")
        KI.disc_slab(m, 0, 0, 2.4, 22, 23, "teal_glow_dim")
        for k in range(14):                                  # water falling off both bowls
            a = k * math.tau / 14
            for r, z0, z1 in ((7.4, 5, 14), (3.9, 15, 22)):
                if r > 5 or k % 2:
                    for z in range(z0, z1):
                        if (z + k) % 4:
                            vox(m, math.cos(a) * r, math.sin(a) * r, z, "rock_ice" if (z + k) % 3 else "blue")
        for z, n in ((23, 5), (24, 4), (25, 2)):
            for _ in range(n):
                vox(m, rnd.uniform(-1.6, 1.6), rnd.uniform(-1.6, 1.6), z, "rock_ice")
        for k in range(8):
            a = k * math.tau / 8 + 0.3
            vox(m, math.cos(a) * 9.5, math.sin(a) * 9.5, 5, "lamp_amber")
        return KR.finish(m, seed=3, dapple=0.08, light=0.5)
    if st == "clan":
        KI.disc_slab(m, 0, 0, 13, 2, 8, "rock3", r0=8)
        for k in range(18):                                  # rough stones round the pit
            a = k * math.tau / 18
            m.ellipsoid((math.cos(a) * 11.5, math.sin(a) * 11, 7), (2.4, 2.2, 2.4), rnd.choice(("rock2", "rock4", "rock3")))
        KI.disc_slab(m, 0, 0, 8.5, 2, 6, "ember")
        for _ in range(26):
            a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 7)
            hh = rnd.randint(1, 5) if r > 3 else rnd.randint(3, 9)
            m.box(math.cos(a) * r - 0.5, math.sin(a) * r - 0.5, 6, math.cos(a) * r + 0.5, math.sin(a) * r + 0.5, 6 + hh,
                  "furnace" if hh < 5 else "molten")
        for a in (0.6, 2.54, 3.9, 5.5):                      # tripod with a cauldron
            line3(m, (math.cos(a) * 13, math.sin(a) * 12, 4), (0, 0, 31), "rusty", r=0.9)
        line3(m, (0, 0, 30), (0, 0, 22), "steel2")
        m.ellipsoid((0, 0, 19), (4.6, 4.4, 3.6), "opt_iron")
        KI.disc_slab(m, 0, 0, 3.6, 21, 23, "green_glow_dim")
        return KR.finish(m, seed=3, dapple=0.2, light=0.35)
    if st == "hive":
        for z in range(2, 26):
            r = 7 * (1 - z / 30.0) ** 1.7 + 1.6
            KI.disc_slab(m, 1.6 * math.sin(z * 0.28), 0, r, z, z + 1, "umbra_black" if z % 5 else "umbra_violet")
        for k in range(9):
            a = k * math.tau / 9
            line3(m, (math.cos(a) * 3, math.sin(a) * 3, 6), (math.cos(a) * 13.5, math.sin(a) * 12, 1), "umbra_violet", r=0.9)
            line3(m, (0, 0, 24), (math.cos(a) * 12, math.sin(a) * 10, 27 + 3 * math.sin(k * 2.0)), "umbra_black", r=0.6)
            m.ellipsoid((math.cos(a) * 12, math.sin(a) * 10, 24 + 3 * math.sin(k * 2.0)), (2.3, 2.3, 3.2), "red2")
            vox(m, math.cos(a) * 12, math.sin(a) * 10 - 2.2, 24 + 3 * math.sin(k * 2.0), "red_glow")
            m.ellipsoid((math.cos(a + 0.35) * 9.5, math.sin(a + 0.35) * 8.5, 4), (2.4, 2.2, 3.2), "red_glow_dim" if k % 3 == 0 else "red2")
        return KR.finish(m, seed=3, dapple=0.15, light=0.3)
    if st == "gilt":
        KI.disc_slab(m, 0, 0, 12, 2, 5, "corv_navy")
        KI.disc_slab(m, 0, 0, 12.5, 5, 6, "corv_gold", r0=10.5)
        KI.disc_slab(m, 0, 0, 5, 5, 9, "corv_gold2")
        m.cylinder((0, 0, 9), 1.4, 4, "z", "corv_gold")
        x, y, z = m._grid()
        cz = 21.5
        rr = np.sqrt(x ** 2 + y ** 2 + (z - cz) ** 2)
        m.fill(rr < 4.2, "lamp_amber")
        m.fill((rr < 4.6) & (np.abs(z - cz) < 1), "corv_gold")
        for (a, b, c, r0) in ((0, 0.35, 1, 11), (1, 0.2, 0.5, 9.4), (-0.8, 0.6, 0.6, 7.6)):   # its rings
            n = math.sqrt(a * a + b * b + c * c)
            m.fill((np.abs((x * a + y * b + (z - cz) * c) / n) < 0.75) & (np.abs(rr - r0) < 0.75), "corv_gold")
        for k in range(12):
            a = k * math.tau / 12
            vox(m, math.cos(a) * 9, math.sin(a) * 9, 5, "window")
        return KR.finish(m, seed=3, dapple=0.08, light=0.5)
    KI.round_box(m, -12, -10, 2, 12, 10, 5, "gunmetal", r=0)
    K.hazard(m, K.ring_of_rect(m, -12, -10, 12, 10))
    m.cylinder((0, 0, 5), 6.4, 22, "z", "opt_iron")
    m.cylinder((0, 0, 9), 7.2, 13, "z", "cyan_dim")
    for k in range(10):
        a = k * math.tau / 10
        m.cylinder((math.cos(a) * 7, math.sin(a) * 7, 5), 1.0, 22, "z", "steel2")
    for z in (8, 15, 22):
        KI.disc_slab(m, 0, 0, 8.6, z, z + 2, "brass" if z == 15 else "gunmetal")
    KI.disc_slab(m, 0, 0, 8, 26, 29, "gunmetal")
    m.ellipsoid((0, 0, 29), (5.5, 5.5, 3.6), "opt_iron")
    vox(m, 0.5, 0.5, 32, "lamp_red")
    for sx in (-1, 1):                                       # cut pipes and the plaque
        m.cylinder((sx * 10, 3, 5), 1.7, 13, "z", "copper")
        line3(m, (sx * 10, 3, 18), (sx * 6, 1, 21), "copper", r=1.3)
        KI.disc_slab(m, sx * 10, 3, 2.4, 9, 11, "steel2")
    m.box(-5, -11, 3, 5, -9, 9, "brass")
    KI.face_paint(m, -4, 4, 7, 8, "ivory")
    KI.face_paint(m, -4, 2, 5, 6, "ivory2")
    return KR.finish(m, seed=3, dapple=0.15, light=0.35)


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
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
