"""Galaxy at Large: SITE DEPTH kit (stations/site_depth.gd). What gives the
on-foot mission sites and the puzzle chambers height and layers: the solid
mass the rooms are cut into (it steps up from the walls), things standing on
it, raised platforms, grated channels in the floor, pillars along the back
walls with something strung between them, wall dressing and tall pieces that
stand in the rooms.

Run from the repo root:
    python3 art/voxel/pipeline/site_depth.py [names...] [--fast]

Same grid as interior.py: a floor tile is 16 x 16 voxels, x = east, +y voxel
= NORTH, z = up; the camera sees top and SOUTH (-y) faces. Six looks, one per
site theme: ds deserted station, fc corporate facility, bk bunker, cv cave
(and Gravelock's rock), op frontier outpost, lb field engineering chamber.

| Model (vx_sd_<look>_*) | Size | What |
|---|---|---|
| top, _v2, _v3 | 16x16x29 | one tile of the mass; its top is at 28 |
| feat, _v2, _v3 | up to 30x26x20 | stands on the mass |
| chan, _v2 | 16x16x14 | a grated channel; its top 2 voxels are floor level |
| isle, _v2 | 16x16x5 | platform paving, drawn ISLE_Z up |
| kerb | 16x4x6 | platform riser, a light under its lip |
| pil | 10x7x27 | pillar against a back wall |
| span | 62x6x15 | strung between two pillars, hangs from its top |
| hang, _v2 | 20x5x14 | on a back wall between pillars |
| stand, _v2 | about 20x16x40 | tall, stands in a room |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import kit_int as KI  # noqa: E402
import kit_lm as KL  # noqa: E402
import kit_rough as KR  # noqa: E402
import kit_station as K  # noqa: E402
import prison as P  # noqa: E402
import voxlib as V  # noqa: E402

M = V.M
line3 = KL.line3
TOP = 28

# body: big surfaces, dark: recesses, trim: edges, glow / dim: lights,
# wire: what hangs, slab: platform paving
ST = {
    "ds": dict(body="gunmetal", dark="gunmetal2", trim="steel2", glow="lamp_red_dim", dim="lamp_red_dim", wire="grime", slab="deck2"),
    "fc": dict(body="hdeck", dark="gunmetal", trim="white2", glow="helix_glow", dim="cyan_dim", wire="gunmetal2", slab="hdeck3"),
    "bk": dict(body="olive2", dark="bark2", trim="bark", glow="lamp_amber", dim="window_dim", wire="grime", slab="bark"),
    "cv": dict(body="rock2", dark="rock3", trim="bark", glow="lamp_amber", dim="window_dim", wire="bark2", slab="bark"),
    "op": dict(body="hdeck2", dark="gunmetal2", trim="ochre2", glow="lamp_amber", dim="window_dim", wire="grime", slab="hdeck2"),
    "lb": dict(body="gunmetal", dark="gunmetal2", trim="brass", glow="lamp_amber", dim="window_dim", wire="grime", slab="wood_warm2"),
}
EARTH = ("bk", "cv", "op")


def vox(m, x, y, z, mat):
    K.vox(m, x, y, int(math.floor(z)), mat)


def rng(st, n, v=0):
    return random.Random(sum((i + 1) * ord(c) for i, c in enumerate(st + n)) * 7 + v * 131)


def ids(names):
    return np.array([M[n] for n in names], np.uint8)


# =================================================================== mass


def build_top(st, v):
    """A tile of the mass. Its south face shows where it steps down."""
    s = ST[st]
    m = V.Model(16, 16, TOP + 6)
    r = np.random.RandomState(sum(map(ord, st)) + v * 17)
    X, Y = K.xy(m)
    if st in EARTH:
        tones = {"bk": ids(("ter_soil", "ter_dirt2", "bark2", "ter_dirt2")), "cv": ids(("rock3", "rock2", "ter_basalt", "rock3")),
                 "op": ids(("rock2", "ter_dirt2", "rock1", "rock2"))}[st]
        n = 0.6 * P._noise2(16, 16, 11 + v * 5, 5) + 0.4 * P._noise2(16, 16, 31 + v, 2)
        for z in range(TOP):                                 # strata, a little wavy
            k = np.floor(z / 4.0 + P._noise2(16, 16, 5 + v, 4) * 1.6).astype(int) % 4
            m.g[:, :, z] = tones[k]
        top = tones[np.clip((n * 4).astype(int), 0, 3)]
        m.g[:, :, TOP - 1] = top
        edge = K.ring_of_rect(m, -8, -8, 8, 8)
        for lv, cut in ((0, 0.56), (1, 0.7)):
            up = (n > cut) & ~edge
            m.g[up, TOP + lv] = top[up]
        # the face is broken: ledges and hollows on every side
        for z in range(2, TOP - 1):
            for i in range(16):
                if r.rand() < 0.16:
                    m.g[i, 0, z] = 0
                if r.rand() < 0.08:
                    m.g[i, 15, z] = 0
        if st == "bk":                                       # roots and buried stones
            for _ in range(4):
                i = r.randint(1, 15)
                for z in range(TOP - 2, TOP - 3 - r.randint(3, 9), -1):
                    m.g[i, 0, z] = M["bark"]
                    i = int(np.clip(i + r.randint(-1, 2), 0, 15))
        elif st == "cv" and v == 2:                          # a seam of glowing growth
            for _ in range(4):
                x, y, q = r.normal(-1, 2.6), r.normal(1, 2.4), r.uniform(1.0, 1.9)
                z = float(m.heights()[K.idx(m, x, y)])
                m.ellipsoid((x, y, z), (0.7, 0.7, 1.6), "rock_ice", only_empty=True)
                m.ellipsoid((x, y, z + 1.6), (q, q, 0.9), "teal2")
                vox(m, x, y, z + 2, "teal_glow_dim")
        return m
    # built: plating with a service recess, panels down its face
    m.box(-8, -8, 0, 8, 8, TOP, s["dark"])
    m.box(-8, -7, 0, 8, 8, TOP, s["body"])
    for z in range(3, TOP - 2):
        if z % 8 == 0:
            m.g[:, 0, z] = M[s["trim"]]
    m.g[0, 0, :TOP - 1] = M["dark"]
    if st == "fc":                                           # a lit slot under the brow
        m.g[3:13, 0, TOP - 5] = M[s["dim"]]
        m.g[:, 0, TOP - 2:TOP] = M[s["trim"]]
    elif st == "lb":
        for x in (3, 4, 7, 8, 11, 12):
            m.g[x, 0, TOP - 7:TOP - 4] = M["window_dim" if (x + v) % 3 else "dark"]
    else:
        for x in (4, 11):
            m.g[x, 0, TOP - 9:TOP - 1] = M["rust_streak"]
    top = K.rect_mask(m, -8, -8, 8, 8)
    seam = (X < -7) | (Y < -7)
    m.paint_top(top & seam, "dark")
    if v == 0:
        m.g[1:15, 1:15, TOP] = M[s["body"]]                  # a raised plate with its bolts
        for i in (2, 13):
            for j in (2, 13):
                m.g[i, j, TOP] = M[s["trim"]]
        m.g[5:11, 7:9, TOP] = M[s["dark"]]
    elif v == 1:                                             # a grille
        m.g[2:14, 3:13, TOP - 1] = 0
        m.g[2:14, 3:13, TOP - 2] = M["dark"]
        m.g[2:14:2, 3:13, TOP - 1] = M[s["trim"]]
    else:                                                    # conduits running through
        for j, mat in ((3, "pipe"), (4, "pipe"), (8, "copper"), (11, s["trim"])):
            m.g[:, j, TOP] = M[mat]
        m.g[6:8, 2:13, TOP] = M[s["dark"]]
        m.g[6:8, 3:5, TOP + 1] = M[s["dark"]]
    return KR.finish(m, seed=v + 3, dapple=0.14, light=0.35) if st != "fc" else m


def rock(m, c, r, st, rnd):
    mats = {"bk": ("ter_dirt2", "ter_gravel", "bark2"), "cv": ("rock3", "rock2", "ter_basalt"), "op": ("rock2", "rock1", "ter_dirt2")}[st]
    m.ellipsoid(c, r, rnd.choice(mats))


def spire(m, x, y, z, h, r, rnd, mats=("rock3", "rock2", "ter_basalt")):
    """A stalagmite: rings that shrink and wander."""
    for k in range(int(h)):
        q = r * (1 - k / float(h)) ** 1.25 + 0.5
        x += rnd.uniform(-0.25, 0.25)
        m.cylinder((x, y, z + k), q, 0.9, "z", mats[(k // 3) % len(mats)])


def build_feat(st, v):
    s = ST[st]
    rnd = rng(st, "feat", v)
    m = V.Model(30, 26, 22)
    if st in EARTH:
        if v == 0:                                           # boulders
            for _ in range(9):
                a, q = rnd.uniform(0, math.tau), rnd.uniform(0, 8)
                rr = rnd.uniform(2.4, 5.4) * (1.1 - q / 14)
                rock(m, (math.cos(a) * q * 1.2, math.sin(a) * q, rr * 0.4), (rr * 1.2, rr, rr), st, rnd)
        elif st == "cv":
            for _ in range(6 if v == 1 else 4):
                spire(m, rnd.uniform(-10, 10), rnd.uniform(-8, 8), 0, rnd.uniform(9, 20), rnd.uniform(2.2, 3.8), rnd)
            if v == 2:                                       # crystals among them
                for _ in range(7):
                    x, y = rnd.uniform(-9, 9), rnd.uniform(-9, 2)
                    line3(m, (x, y, 0), (x + rnd.uniform(-3, 3), y, rnd.uniform(5, 11)), rnd.choice(("teal_glow_dim", "teal2", "teal")), r=0.9)
        elif st == "bk":
            if v == 1:                                       # a sandbag parapet with a wire coil
                for lay in range(3):
                    for k in range(5 - lay % 2):
                        m.ellipsoid((-11 + k * 5.4 + (lay % 2) * 2.7, -3, 1.6 + lay * 2.6), (3.0, 2.8, 1.7), rnd.choice(("fabric_oat2", "ter_path", "fabric_oat2")))
                for k in range(40):
                    a = k * 0.8
                    vox(m, -13 + k * 0.66, 4 + math.cos(a) * 2.6, 4 + math.sin(a) * 2.8, "steel2")
            else:                                            # a vent stack and its cowl
                KI.round_box(m, -7, -6, 0, 7, 7, 5, "ter_conc2", r=1)
                m.cylinder((0, 0, 5), 3.4, 9, "z", "olive2")
                m.cylinder((0, 0, 14), 4.8, 3, "z", "olive")
                m.cylinder((0, 0, 15), 3, 2, "z", "dark")
                KI.face_cells(m, -4, 4, 2, 4, "dark", j=1)
        else:
            if v == 1:                                       # a relay mast with a dish
                KI.round_box(m, -5, -5, 0, 5, 5, 3, "ter_conc2", r=0)
                m.box(-1, -1, 3, 1, 1, 20, "steel2")
                for z in (7, 12):
                    line3(m, (-5, -5, z - 4), (0, 0, z), "steel2")
                    line3(m, (5, -5, z - 4), (0, 0, z), "steel2")
                m.ellipsoid((4, -3, 14), (4.6, 1.6, 4.6), "white2")
                m.ellipsoid((4, -4.4, 14), (3.2, 1.2, 3.2), "steel2")
                vox(m, 0, 0, 20, "lamp_red")
            else:                                            # water tanks on a frame
                for x in (-7, 6):
                    m.cylinder((x, 1, 4), 5.2, 12, "z", "hdeck2" if x < 0 else "ochre2")
                    KI.disc_slab(m, x, 1, 5.6, 9, 10, "steel2")
                    KI.disc_slab(m, x, 1, 3.4, 16, 17, "gunmetal")
                    for dx in (-4, 3):
                        m.box(x + dx, -3, 0, x + dx + 1, 5, 4, "gunmetal2")
                m.box(-2, -4, 6, 2, -2, 8, "pipe")
        return KR.finish(m, seed=v + 2, dapple=0.2, light=0.4)
    if v == 0:                                               # an air handler with its fans
        KI.round_box(m, -13, -8, 0, 13, 9, 9, s["body"], r=1)
        for x in (-6.5, 6.5):
            KI.disc_slab(m, x, 0.5, 5.4, 8, 10, s["trim"], r0=4.2)
            m.cylinder((x, 0.5, 6), 4.2, 3, "z", "dark")
            for a in range(4):
                line3(m, (x, 0.5, 8), (x + 3.6 * math.cos(a * 1.57 + 0.5), 0.5 + 3.6 * math.sin(a * 1.57 + 0.5), 8), s["trim"])
        for z in (3, 5, 7):
            KI.face_paint(m, -11, 11, z, z + 1, s["dark"])
        KI.face_paint(m, 8, 11, 3, 4, s["dim"])
    elif v == 1:                                             # ducts turning a corner
        m.box(-15, 1, 2, 5, 8, 9, s["trim"])
        m.box(-2, -12, 2, 5, 8, 9, s["body"])
        for x in range(-13, -2, 5):
            m.box(x, 0, 1, x + 1, 9, 10, s["dark"])
        for y in (-9, -4):
            m.box(-3, y, 1, 6, y + 1, 10, s["dark"])
        for z in (3, 5, 7):
            m.box(-1, -13, z, 4, -12, z + 1, "dark")
        m.cylinder((9, -12, 3), 2, 24, "y", "copper")
    else:                                                    # an aerial cluster, or a skylight
        if st == "lb":
            KI.round_box(m, -11, -8, 0, 11, 8, 4, s["trim"], r=1)
            m.box(-9, -6, 3, 9, 6, 5, "window_dim")
            for x in (-4, 3):
                m.box(x, -7, 4, x + 1, 7, 6, s["dark"])
        else:
            KI.round_box(m, -9, -7, 0, 9, 7, 3, s["dark"], r=0)
            for x, h in ((-6, 19), (-1, 13), (5, 16)):
                m.box(x, 0, 3, x + 1, 1, h, s["trim"])
                m.box(x - 2, 0, h - 5, x + 3, 1, h - 4, s["trim"])
                vox(m, x + 0.5, 0.5, h, "lamp_red" if st == "fc" else "lamp_red_dim")
            m.ellipsoid((3, -4, 7), (4, 1.6, 4), "white2" if st == "fc" else "steel2")
    return KR.finish(m, seed=v + 2, dapple=0.14 if st != "ds" else 0.25, light=0.35)


# =============================================================== the floor

CH = 14
BED = 8


def build_chan(st, v):
    s = ST[st]
    m = V.Model(16, 16, CH)
    rnd = rng(st, "chan", v)
    earth = st in ("bk", "cv")
    edge = {"bk": "ter_dirt2", "cv": "rock3"}.get(st, s["dark"])
    m.box(-8, -8, 0, 8, 8, CH, edge)
    X, Y = K.xy(m)
    pit = K.rect_mask(m, -8, -6, 8, 6)
    m.g[pit, BED:] = 0
    j = K.idx(m, 0, 6.5)[1]                                  # the far wall, the one you see
    m.g[:, j, 1:CH - 1] = M[{"bk": "ter_soil", "cv": "rock2"}.get(st, s["body"])]
    if not earth:
        m.g[:, j, 11] = M[s["dim"]]
    w = 1.4 * np.sin((X + 8) * math.tau / 16)
    if st == "cv":                                           # a stream with glowing growth on its banks
        m.g[pit, 1:BED + 1] = M["rock3"]
        run = pit & (np.abs(Y - w) < 3)
        m.g[run, BED] = M["blue2"]
        m.g[run & (np.random.RandomState(v + 3).rand(16, 16) < 0.05), BED] = M["teal_glow_dim"]
        for _ in range(5):
            x, y = rnd.uniform(-7, 7), rnd.choice((-4.6, 4.8))
            m.ellipsoid((x, y, BED + 1), (1.7, 1.2, 1.8), rnd.choice(("rock1", "rock2")))
            if rnd.random() < 0.5:
                vox(m, x, y - 0.6, BED + 3, "teal_glow")
    elif st == "bk":                                         # standing water in a drain
        m.g[pit, 1:BED] = M["bark2"]
        m.g[pit & (np.abs(Y - w) < 4), BED - 1] = M["dark"]
        m.g[pit & (np.sin(X * 0.9 + Y * 2.1 + v) > 0.8), BED - 1] = M["heat_blue"]
        for _ in range(4):
            m.ellipsoid((rnd.uniform(-7, 7), rnd.choice((-5, 5)), BED), (1.8, 1.2, 1.6), rnd.choice(("ter_gravel", "ter_dirt2")))
    elif st == "ds":                                         # burst plumbing, dead cable
        m.cylinder((-8, 3, BED + 2), 2.2, 16 if v else 10, "x", "pipe")
        m.cylinder((-8, -2.5, BED + 1), 1.6, 16, "x", "rusty")
        for y, mat in ((0.4, "war_red2"), (5.2, "grime")):
            line3(m, (-8, y, BED), (-1, y - 1.2, BED + 1), mat)
            line3(m, (0 if v else 2, y - 1, BED), (7.9, y, BED), mat)
        vox(m, 3.5, 3, BED + 1, "lamp_red_dim")
    elif st == "fc":                                         # coolant under glass-bright strips
        m.g[pit, 1:BED + 1] = M["corv_navy2"]
        m.g[pit & (np.abs(Y) < 1.2), BED] = M["cyan_dim"]
        for y in (-4, 4):
            m.cylinder((-8, y, BED + 1), 1.4, 16, "x", "white2")
        m.box(2 - 6 * v, -6, BED, 4 - 6 * v, 6, BED + 3, "steel2")
    else:                                                    # cables, pipes and valves
        m.cylinder((-8, 3, BED + 2), 2.2, 16, "x", "copper" if st == "lb" else "pipe")
        m.cylinder((-8, -2.5, BED + 1), 1.6, 16, "x", "steel2" if st == "lb" else "ochre2")
        m.cylinder((-3 + 6 * v, 3, BED + 2), 2.9, 1.5, "x", "brass")
        line3(m, (-8, 0.5, BED), (0, -0.4, BED), "war_red2")
        line3(m, (0, -0.4, BED), (7.9, 0.5, BED), "war_red2")
        vox(m, -1.5, 5.5, BED + 4, "lamp_green")
    # what you walk on
    if earth:                                                # loose boards laid across
        for k, x in enumerate((-7, -2, 3)):
            dy = rnd.uniform(-0.8, 0.8)
            m.box(x, -7 + dy, CH - 2, x + 2, 7 + dy, CH - 1, "bark" if k % 2 else "bark2")
        m.g[K.rect_mask(m, -8, -8, 8, -6) | K.rect_mask(m, -8, 6, 8, 8), CH - 1] = 0
        return m
    for x in (-8, 0):
        m.box(x, -6, CH - 2, x + 1, 6, CH - 1, s["body"])
    m.box(-8, 0, CH - 2, 8, 1, CH - 1, s["body"])
    for y in (-8, 6):
        m.box(-8, y, CH - 1, 8, y + 2, CH, s["body"])
    m.paint_top(K.rect_mask(m, -8, -6.9, 8, -6) | K.rect_mask(m, -8, 6, 8, 6.9), s["trim"])
    return m


def build_isle(st, v):
    s = ST[st]
    m = V.Model(16, 16, 5)
    rnd = rng(st, "isle", v)
    m.box(-8, -8, 0, 8, 8, 2, s["dark"])
    X, Y = K.xy(m)
    if st in ("cv", "bk", "lb"):                             # planks
        for k in range(4):
            y0 = -8 + k * 4
            mat = rnd.choice(("bark", "wood_warm2", "bark") if st != "lb" else ("wood_warm2", "wood_warm2", "wood_warm"))
            m.g[(Y > y0) & (Y < y0 + 4), 1] = M[mat]
            m.g[(Y > y0) & (Y < y0 + 1), 1] = M["bark2"]
            if (k + v) % 2:
                m.g[(Y > y0) & (Y < y0 + 4) & (np.abs(X - rnd.randint(-5, 5) - 0.5) < 0.6), 1] = M["bark2"]
    else:
        m.g[:, :, 1] = M[s["slab"]]
        m.g[(X < -7) | (Y < -7), 1] = M[s["dark"]]
        if st == "op" or v:                                  # tread plate
            m.g[(np.floor(X) + np.floor(Y) * 2) % 5 == 0, 1] = M[s["body"]]
        if v and st == "fc":
            m.g[K.ring_of_rect(m, -4, -4, 4, 4), 1] = M["cyan_dim"]
    return KR.finish(m, seed=v + 5, dapple=0.08, light=0.4)


def build_kerb(st):
    s = ST[st]
    m = V.Model(16, 4, 7)
    m.box(-8, -1, 0, 8, 2, 5, s["dark"])
    KI.face_cells(m, -7, 7, 3, 4, s["dim"], j=1)
    m.box(-8, -2, 4, 8, 2, 6, s["body"] if st not in ("bk", "cv") else "bark")
    m.paint_top(K.rect_mask(m, -8, -2, 8, -1), s["trim"])
    if st == "op":
        K.hazard(m, K.rect_mask(m, -8, -2, 8, -1))
    m.paint_top(K.rect_mask(m, -8, -2, -7, 2), "dark")
    if st != "ds":
        for x in (-4.5, 0.5, 5.5):
            vox(m, x, -0.5, 3, s["glow"])
    return m


# ================================================================== height


def build_pil(st):
    """Stands against the back wall, half as tall again as it."""
    s = ST[st]
    m = V.Model(12, 8, 28)
    rnd = rng(st, "pil")
    if st in ("bk", "cv"):                                   # timber props with a cross head
        for x in (-4, 2):
            m.box(x, -1, 0, x + 2, 2, 23, "bark")
            m.box(x, -1, 0, x + 1, 0, 23, "wood_warm2")
        m.box(-6, -2, 21, 6, 3, 24, "bark")
        m.box(-6, -2, 23, 6, -1, 24, "wood_warm2")
        line3(m, (-3, -1.5, 4), (3, -1.5, 17), "bark2")
        for x in (-3, 3):
            vox(m, x, -1.6, 22, "steel2")
        if st == "bk":
            m.box(-6, -3, 0, 6, 3, 3, "fabric_oat2")
            m.box(-5, -2, 3, 5, 3, 5, "ter_path")
        else:
            m.ellipsoid((-3, 0, 1), (3.4, 3, 2.6), "rock2")
            m.ellipsoid((3, -1, 0), (2.6, 2.4, 2.2), "rock1")
        return KR.finish(m, seed=4, dapple=0.2, light=0.4)
    KI.round_box(m, -6, -4, 0, 6, 4, 3, s["dark"], r=0)
    m.box(-4, -2, 3, 4, 4, 23, s["body"])
    m.box(-2, -2, 5, 2, -1, 21, s["dark"])
    for x in (-4, 3):
        m.box(x, -3, 3, x + 1, -2, 23, s["trim"])
    if st == "fc":
        m.box(-1, -2, 6, 1, -1, 20, "cyan_dim")
    elif st == "ds":
        for z in range(6, 20, 4):
            line3(m, (-1.5, -1.5, z), (1.5, -1.5, z + 3), "steel2")
        m.box(4, -1, 0, 5, 1, 14, "rusty")
        for _ in range(8):
            vox(m, rnd.uniform(-4, 4), -2.5, rnd.uniform(4, 22), "rust_streak")
    elif st == "op":
        K.hazard(m, K.ring_of_rect(m, -6, -4, 6, 4))
        m.box(-2, -3, 13, 2, -2, 17, "ochre2")
        m.box(-1, -4, 14, 1, -3, 16, "lamp_amber")
    else:
        m.box(-1, -2, 6, 1, -1, 20, "wood_warm")
        for z in (8, 13, 18):
            m.box(-1, -3, z, 1, -2, z + 1, "window")
    KI.round_box(m, -6, -4, 23, 6, 4, 26, s["body"], r=1)
    m.paint_top(K.ring_of_rect(m, -6, -4, 6, 4), s["trim"])
    if st in ("fc", "lb"):
        KI.face_paint(m, -4, 4, 24, 25, s["glow"])
    return KR.finish(m, seed=4, dapple=0.1 if st == "fc" else 0.2, light=0.35)


SL = 62


def build_span(st):
    """Hangs between two pillars four tiles apart; its top is their head."""
    s = ST[st]
    m = V.Model(SL, 6, 16)
    rnd = rng(st, "span")
    h = SL / 2.0 - 0.6

    def sag(x, drop):
        return 13.5 - drop * (1 - (x / h) ** 2)

    def rope(y, drop, mat, x0=-1.0, x1=1.0):
        prev = None
        for k in range(33):
            u = x0 + (x1 - x0) * k / 32.0
            q = (u * h, y, sag(u * h, drop))
            if prev:
                line3(m, prev, q, mat)
            prev = q

    if st in ("fc", "op", "lb"):                             # a light truss
        for z in (11, 14):
            m.box(-h, 0, z, h, 1, z + 1, s["trim"] if z == 14 else s["body"])
        for k in range(10):
            x = -h + 6.1 * k
            line3(m, (x, 0.5, 11.5), (x + 3, 0.5, 14.5), s["body"])
            line3(m, (x + 3, 0.5, 14.5), (x + 6, 0.5, 11.5), s["body"])
    if st == "fc":
        for x in (-19, 0, 19):
            m.box(x - 7, -1, 9, x + 7, 1, 11, "white2")
            m.box(x - 6, -1, 8, x + 6, 0, 9, "lamp_white")
        rope(1.5, 4, "gunmetal2")
    elif st == "op":
        for x in (-18, 0, 18):
            m.box(x - 0.5, 0, 9, x + 0.5, 1, 11, "gunmetal")
            m.box(x - 3, -2, 6, x + 3, 1, 9, "ochre2")
            m.box(x - 2, -2, 5, x + 2, 0, 6, "lamp_amber")
        rope(1.5, 7, "war_red2")
    elif st == "lb":
        for k, x in enumerate((-22, -11, 0, 11, 22)):
            n = 4 + k % 2 * 3
            m.box(x - 0.4, 0, 11 - n, x + 0.4, 1, 11, "brass")
            if k % 2:                                        # a hanging planter
                m.box(x - 2, -1, 2, x + 2, 2, 5, "fabric_rust")
                for _ in range(16):
                    vox(m, x + rnd.uniform(-3, 3), rnd.uniform(-2, 2), rnd.uniform(1, 7), rnd.choice(("leaf1", "leaf3", "leaf2")))
            else:
                m.ellipsoid((x, 0, 7), (2.4, 2, 2), "brass")
                m.ellipsoid((x, 0, 5.5), (1.7, 1.5, 1.4), "lamp_amber")
    elif st == "ds":                                         # torn cable, a pipe that let go
        rope(-1, 9, "grime", -1.0, 0.15)
        rope(-1, 11, "grime", 0.45, 1.0)
        rope(1.5, 5, "gunmetal2")
        line3(m, (-h, 0.5, 13), (6, 0.5, 9), "rusty", r=0.9)
        for k in range(7):
            vox(m, 4 + rnd.uniform(-1, 1), -1, 5 - k * 0.7, "war_red2" if k % 2 else "copper")
        vox(m, -12, -1, sag(-12, 9) - 1, "lamp_red_dim")
    else:                                                    # a string of lanterns
        rope(0, 6, s["wire"])
        rope(1.6, 3, "grime")
        for k, x in enumerate((-20, -7, 7, 20)):
            z = sag(x, 6)
            m.box(x - 1.5, -1.5, z - 2, x + 1.5, 1.5, z - 1, "steel2")
            m.box(x - 1, -1, z - 5, x + 1, 1, z - 2, "lamp_amber")
            vox(m, x, 0, z - 6, "steel2")
        if st == "bk":                                       # scraps of netting
            for k in range(46):
                x = rnd.uniform(-h, h)
                for d in range(rnd.randint(1, 4)):
                    vox(m, x, 1.6, sag(x, 3) - 1 - d, rnd.choice(("olive", "olive2", "banner")))
    return m


def build_hang(st, v):
    s = ST[st]
    m = V.Model(20, 5, 15)
    rnd = rng(st, "hang", v)
    if st == "cv":
        if v == 0:                                           # a shelf of glowing caps
            for _ in range(7):
                x, z, r = rnd.uniform(-8, 8), rnd.uniform(2, 11), rnd.uniform(1.4, 2.8)
                m.ellipsoid((x, 1.4, z), (r, r * 0.9, 1.0), "teal_glow_dim")
                m.ellipsoid((x, 1.8, z - 1), (r * 0.5, 1, 1), "rock_ice")
        else:                                                # roots
            for k in range(6):
                x = -8 + k * 3.1
                for z in range(14, 14 - rnd.randint(5, 13), -1):
                    x += rnd.choice((-0.5, 0, 0.5))
                    vox(m, x, 0.5 + rnd.random(), z, rnd.choice(("bark", "bark2", "ter_moss")))
    elif st == "bk":
        if v == 0:                                           # a map board
            m.box(-8, 1, 2, 8, 2, 13, "bark")
            m.box(-7, 0, 3, 7, 1, 12, "fabric_oat2")
            for _ in range(5):
                line3(m, (rnd.uniform(-6, 6), -0.5, rnd.uniform(4, 11)), (rnd.uniform(-6, 6), -0.5, rnd.uniform(4, 11)), rnd.choice(("war_red2", "olive2")))
        else:                                                # helmets and packs on pegs
            m.box(-9, 0, 10, 9, 2, 11, "bark")
            for x in (-6, 0, 6):
                if x:
                    m.ellipsoid((x, 0, 8), (2.8, 2, 2.4), "olive")
                else:
                    m.box(-2, -1, 3, 2, 2, 9, "ter_path")
                    m.box(-2, -2, 4, 2, -1, 6, "olive2")
    elif st == "ds":
        if v == 0:                                           # a panel hanging off its hinge
            m.box(-7, 1, 2, 7, 2, 13, "dark")
            for x in (-5, -2, 2, 5):
                line3(m, (x, 0.5, 12), (x + rnd.uniform(-1.5, 1.5), 0.2, 3), rnd.choice(("war_red2", "copper", "blue2")))
            line3(m, (6, -1, 11), (9, -2, 0), "steel2", r=1.1)
        else:                                                # cable loops
            for x, n in ((-6, 9), (-1, 12), (5, 7)):
                for k in range(26):
                    a = math.pi * k / 25.0
                    vox(m, x + 2.6 * math.cos(a), 0.5, 13 - n * math.sin(a), "grime" if x < 0 else "rust2")
    elif st == "fc":
        if v == 0:                                           # a data panel
            KI.round_box(m, -8, 0, 3, 8, 2, 13, "white2", r=0)
            m.box(-7, -1, 4, 7, 0, 12, "dark")
            for k in range(6):
                x = -6 + k * 2.2
                m.box(x, -1, 5, x + 1, 0, 6 + rnd.randint(0, 5), "cyan_dim" if k % 3 else "helix_glow")
        else:                                                # a planted wall
            m.box(-9, 0, 1, 9, 2, 13, "gunmetal")
            for _ in range(150):
                vox(m, rnd.uniform(-9, 9), rnd.uniform(-1.4, 1), rnd.uniform(1, 13), rnd.choice(("leaf1", "leaf2", "leaf3", "leaf2")))
            for _ in range(5):
                vox(m, rnd.uniform(-8, 8), -1.5, rnd.uniform(2, 12), "helix_white")
    elif st == "op":
        if v == 0:                                           # tools on a rack
            m.box(-9, 1, 2, 9, 2, 13, "hdeck2")
            for k, x in enumerate((-7, -3, 1, 5)):
                m.box(x, 0, 3, x + 1, 1, 11, "wood_warm2" if k % 2 else "steel2")
                m.box(x - 1, -1, 9 if k % 2 else 3, x + 2, 1, 11 if k % 2 else 5, "steel2" if k % 2 else "ochre2")
        else:                                                # pipes and a gauge
            for z, mat in ((4, "pipe"), (8, "ochre2"), (11, "copper")):
                m.cylinder((-10, 1, z), 1.4, 20, "x", mat)
            KI.disc_xz(m, 2, 7, 3.4, -1, 1, "white2")
            line3(m, (2, -1.5, 7), (4, -1.5, 9), "war_red")
    else:
        if v == 0:                                           # a lit shelf of parts and books
            m.box(-9, 0, 5, 9, 2, 6, "wood_warm")
            m.box(-9, 1, 11, 9, 2, 12, "brass")
            for k in range(8):
                x = -8 + k * 2
                m.box(x, 0, 6, x + 1, 2, 8 + rnd.randint(0, 2), rnd.choice(("fabric_rust", "teal2", "ochre", "ivory2")))
            m.box(-7, 0, 10, 7, 1, 11, "window_dim")
        else:                                                # a pinned schematic
            m.box(-8, 1, 2, 8, 2, 13, "brass")
            m.box(-7, 0, 3, 7, 1, 12, "corv_navy")
            for q in (((-5, 5), (3, 5)), ((3, 5), (3, 10)), ((3, 10), (-2, 10)), ((-5, 5), (-5, 9))):
                line3(m, (q[0][0], -0.5, q[0][1]), (q[1][0], -0.5, q[1][1]), "cyan_dim")
    return m


def build_stand(st, v):
    s = ST[st]
    rnd = rng(st, "stand", v)
    m = V.Model(24, 20, 42)
    if st == "cv":
        spire(m, 0, 0, 0, 39 if v else 27, 7.5 if v else 6.5, rnd)
        for _ in range(5):
            a = rnd.uniform(0, math.tau)
            spire(m, 7.5 * math.cos(a), 5.5 * math.sin(a), 0, rnd.uniform(8, 18), rnd.uniform(2, 3.2), rnd)
        for _ in range(6):
            a = rnd.uniform(-2.6, -0.5)
            m.ellipsoid((8 * math.cos(a), 7 * math.sin(a), 1), (1.4, 1.2, 1.6), "teal_glow_dim")
    elif st == "bk":
        if v == 0:                                           # an A-frame of timber with a lamp
            for x in (-9, 9):
                line3(m, (x, 0, 0), (x * 0.15, 0, 34), "bark", r=1.3)
            m.box(-7, -1, 12, 7, 1, 14, "wood_warm2")
            m.box(-1, -1, 32, 1, 1, 38, "bark")
            m.box(-2, -3, 24, 2, 0, 29, "steel2")
            m.box(-1, -4, 25, 1, -3, 28, "lamp_amber")
        else:                                                # a stack of ammunition and fuel
            for z in range(0, 24, 6):
                w = 9 - z // 6
                m.box(-w, -6, z, w, 6, z + 5, "olive2" if z % 12 else "olive")
                m.box(-w, -6, z + 5, w, 6, z + 6, "bark2")
                m.box(-3, -7, z + 1, 3, -6, z + 3, "fabric_oat2")
        for k in range(6):
            m.ellipsoid((-9 + 3.6 * k, -7, 1.5), (2.6, 2, 1.8), "fabric_oat2")
    elif st == "op":                                         # a floodlight mast, or a drill rig
        KI.round_box(m, -8, -7, 0, 8, 7, 4, "hdeck2", r=0)
        K.hazard(m, K.ring_of_rect(m, -8, -7, 8, 7))
        for x in (-3, 2):
            m.box(x, -1, 4, x + 1, 1, 35, "steel2")
        for z in range(5, 33, 5):
            line3(m, (-2.5, -0.5, z), (2.5, -0.5, z + 4), "steel2")
        if v == 0:
            m.box(-10, -2, 34, 10, 1, 36, "gunmetal")
            for x in (-7, 0, 7):
                m.box(x - 3, -4, 35, x + 3, 0, 40, "ochre2")
                m.box(x - 2, -5, 36, x + 2, -4, 39, "lamp_white")
        else:
            m.cylinder((0, -3, 4), 2.2, 20, "z", "ochre")
            m.cylinder((0, -3, 24), 3.6, 6, "z", "gunmetal")
            KI.round_box(m, -6, -4, 34, 6, 4, 38, "ochre2", r=0)
            vox(m, 0, 0, 38, "lamp_red")
    elif st == "ds":                                         # a girder that came down
        for z in range(0, 38):
            x = -8 + z * 0.42
            m.box(x, -2, z, x + 4, -1, z + 1, "steel2")
            m.box(x, 1, z, x + 4, 2, z + 1, "gunmetal2")
            m.box(x + 1, -1, z, x + 3, 1, z + 1, "rusty" if (z // 4) % 3 else "gunmetal")
        for _ in range(9):
            a = rnd.uniform(0, math.tau)
            m.ellipsoid((9 * math.cos(a), 6 * math.sin(a), 1), (rnd.uniform(1.4, 3), 2, rnd.uniform(1, 2.6)), rnd.choice(("gunmetal2", "rusty", "steel2")))
        if v:
            m.box(-11, 2, 0, -3, 8, 12, "gunmetal2")
            m.box(-10, 1, 3, -4, 2, 10, "dark")
        for _ in range(4):
            line3(m, (6, 0, 34), (6 + rnd.uniform(0, 5), -2, rnd.uniform(18, 26)), rnd.choice(("grime", "copper")))
    else:                                                    # fc, lb: a lit column
        KI.disc_slab(m, 0, 0, 8.5, 0, 3, s["dark"])
        KI.disc_slab(m, 0, 0, 7.5, 3, 5, s["trim"])
        m.cylinder((0, 0, 5), 4.4, 30, "z", s["body"] if v else "cyan_dim" if st == "fc" else "window_dim")
        for a in range(6):
            q = a * math.tau / 6
            m.cylinder((5 * math.cos(q), 5 * math.sin(q), 5), 1.1, 30, "z", "white2" if st == "fc" else "brass")
        for z in (12, 22, 33):
            KI.disc_slab(m, 0, 0, 6.4, z, z + 2, s["dark"])
        KI.disc_slab(m, 0, 0, 8, 35, 38, s["body"])
        KI.disc_slab(m, 0, 0, 6, 38, 39, s["trim"])
    return KR.finish(m, seed=v + 9, dapple=0.18, light=0.4)


MODELS = {}
for _st in ST:
    for _n, _b, _k in (("top", build_top, 3), ("feat", build_feat, 3), ("chan", build_chan, 2), ("isle", build_isle, 2),
                       ("hang", build_hang, 2), ("stand", build_stand, 2)):
        for _v in range(_k):
            MODELS["vx_sd_%s_%s%s" % (_st, _n, "_v%d" % (_v + 1) if _v else "")] = lambda s=_st, b=_b, v=_v: b(s, v)
    for _n, _b in (("kerb", build_kerb), ("pil", build_pil), ("span", build_span)):
        MODELS["vx_sd_%s_%s" % (_st, _n)] = lambda s=_st, b=_b: b(s)


def trim(m):
    """Drop empty layers over the model, all but the one it needs."""
    top = int(m.heights().max())
    m.g = m.g[:, :, :top + 1] if top < m.sz else np.concatenate([m.g, np.zeros((m.sx, m.sy, 1), np.uint8)], axis=2)
    m.sz = m.g.shape[2]
    return m


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or any(n.startswith("vx_sd_" + a) or n == a for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = trim(MODELS[n]())
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
