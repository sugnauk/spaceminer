"""Galaxy at Large: LANDMARK kit for the stations' decks
(stations/station_plans.gd says where each landmark stands). The set pieces
you see on a station's roof from space, as you meet them on foot: dry docks,
gardens under glass, listening dishes, domed courts, the clans' breaker's
yard, the hive's hatcheries, brewing vats and warship cradle, plus the
tower's foot, the docks' gates, housing and the street trams.

Run from the repo root:
    python3 art/voxel/pipeline/station_marks.py [names...] [--fast]

Grid as in interior.py: 16 voxels to a floor tile, x = east, +y = NORTH,
z = up; the camera sees top and SOUTH (-y) faces. The first five come in the
hall kits' five looks (depth.py STYLES), the rest belong to one or two
stations and have one.

| Model | Size | What |
|---|---|---|
| vx_sm_core | 100x100x62 | the tower's foot: lift doors, buttresses, light bands |
| vx_sm_gate | 104x14x58 | the arch at the end of a street, dock beyond |
| vx_sm_house, _v2, _v3 | 16x6x32 | housing front, a tile wide (door, window, balcony) |
| vx_sm_roof, _v2.._v4 | 16x16x8 | housing roof, a tile |
| vx_sm_tram | 72x24x28 | street tram, faces +x |
| vx_sm_rail | 16x12x2 | its track |
| vx_sm_pit | 16x4x18 | wall of a sunken floor, faces south |
| vx_sm_block | 22x34x12 | keel block a hull rests on |
| vx_sm_leg | 18x26x74 | portal crane leg |
| vx_sm_girder | 118x12x18 | portal crane beam |
| vx_sm_hoist | 18x16x44 | its trolley, chain and hook |
| vx_sm_scaffold | 40x16x46 | staging along a hull |
| vx_sm_rib, vx_sm_pane | | greenhouse rib and glazed wall |
| vx_sm_bed, _v2.._v4 | 52x28x22 | growing beds |
| vx_sm_lawn, _v2, _v3 | 16x16x6 | grass, a tile |
| vx_sm_pond | 60x44x8 | lily pond |
| vx_sm_dish | 116x104x66 | listening dish on its mount |
| vx_sm_scrap, _v2 | 56x42x26 | scrap heap |
| vx_sm_claw | 44x26x66 | the yard's grab crane |
| vx_sm_vat, _v2 | 46x46x50 | brewing vat |
| vx_sm_eggs, _v2 | 46x40x30 | a clutch of eggs |
| vx_sm_clamp | 26x20x52 | the cradle's grown arm, leans to +x |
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
import voxlib as V  # noqa: E402
from depth import LEAF, STYLES, name_seed, vine, vox  # noqa: E402

M = V.M
line3 = KL.line3
LEAVES = ("leaf1", "leaf2", "leaf3", "leaf2")


def bush(m, x, y, z, r, rnd, mats=LEAVES):
    for _ in range(4):
        m.ellipsoid((x + rnd.uniform(-r, r) * 0.4, y + rnd.uniform(-r, r) * 0.4, z + rnd.uniform(0, r) * 0.6),
                    (r * rnd.uniform(0.55, 0.85), r * rnd.uniform(0.5, 0.8), r * rnd.uniform(0.5, 0.8)), rnd.choice(mats), only_empty=True)


# ============================================================ the five looks


def build_core(st):
    s = STYLES[st]
    m = V.Model(100, 100, 62)
    rnd = random.Random(name_seed(st) + 5)
    X, Y = K.xy(m)
    a = np.arctan2(Y, X)
    R = np.hypot(X, Y)
    KI.disc_slab(m, 0, 0, 48, 0, 3, s["dark"])
    KI.disc_slab(m, 0, 0, 47, 3, 4, s["trim"], r0=45)
    KI.disc_slab(m, 0, 0, 43, 3, 5, s["slab"][0])
    n = {"": 8, "white": 12, "clan": 7, "hive": 9, "gilt": 10}[st]
    for z in range(5, 58):
        t = (z - 5) / 53.0
        r = {"": 31, "white": 30 - 4 * math.sin(t * math.pi), "clan": 33 - 7 * t, "hive": 27 + 9 * abs(t - 0.45) ** 1.3 * 2,
             "gilt": 31 - 2 * (int(t * 4) % 2)}[st]
        KI.disc_slab(m, 0, 0, r, z, z + 1, s["body"], r0=max(r - 6, 0))
    KI.disc_slab(m, 0, 0, 26, 5, 56, s["dark"], r0=18)
    rib_a, rib_b = (s["body"], s["trim"]) if st == "gilt" else (s["trim"], s["body"])
    # buttresses, and a tall lit window between each pair
    rib = (np.abs(((a * n / math.tau) % 1.0) - 0.5) * R * math.tau / n) < 2.6
    for z in range(5, 58):
        t = (z - 5) / 53.0
        out = 43 - 8 * t if st != "hive" else 40 - 14 * math.sin(t * math.pi) + 2 * math.sin(z)
        m.g[rib & (R < out) & (R > 24), z] = M[rib_a if z % 13 > 1 else rib_b]
    win = (np.abs((((a + math.pi / n) * n / math.tau) % 1.0) - 0.5) * R * math.tau / n) < (4.5 if st != "clan" else 3)
    for z in list(range(26, 38)) + list(range(42, 52)):
        occ = m.g[:, :, z] != 0
        skin = occ & ~K.erode(occ, 1) & (R > 22)
        m.g[skin & win, z] = M[s["dim"] if z % 6 else s["dark"]]
        if z % 6 == 3:
            m.g[skin & win & ((np.floor(X) + np.floor(Y)) % 5 == 0), z] = M[s["glow"]]
    for z, mat in ((22, s["trim"]), (23, s["dim"]), (24, s["trim"]), (39, s["trim"]), (40, s["dim"]), (54, s["trim"]), (55, s["dim"])):
        occ = m.g[:, :, z] != 0
        m.g[occ & ~K.erode(occ, 1) & (R > 22), z] = M[mat]
    # the lift doors you see, to the south, under a canopy
    m.box(-15, -46, 3, 15, -28, 23, s["body"])
    m.box(-17, -48, 21, 17, -28, 25, s["trim"])
    KI.face_paint(m, -16, 16, 22, 24, s["dim"])
    for x in (-8, 8):
        m.box(x - 5.5, -47, 5, x + 5.5, -44, 19, s["dark"])
        m.box(x - 4.5, -46, 5, x - 0.5, -43, 18, "steel")
        m.box(x + 0.5, -46, 5, x + 4.5, -43, 18, "steel")
        m.box(x - 3, -46.9, 19, x + 3, -45, 20, s["glow"])
    m.box(-0.9, -47, 8, 0.9, -45, 15, s["glow"])
    if st == "clan":                                         # patched plate and a totem of scrap
        for _ in range(16):
            aa, z = rnd.uniform(0, math.tau), rnd.randint(8, 50)
            m.ellipsoid((math.cos(aa) * 31, math.sin(aa) * 31, z), (4, 4, 4), rnd.choice(("olive", "rusty", "ochre2", "opt_iron")), only_solid=True)
        for x in (-22, 22):
            m.box(x - 5, -37, 26, x + 5, -35, 46, "banner")
            KI.disc_xz(m, x, 37, 3.4, -38, -35, "ochre")
    elif st == "hive":
        for k in range(18):
            aa = k * math.tau / 18
            m.ellipsoid((math.cos(aa) * 40, math.sin(aa) * 40, 6), (4, 4, rnd.uniform(4, 8)), "red2" if k % 3 else "red_glow_dim")
    elif st in ("white", "gilt"):
        for k in range(n):                                   # planting between the buttresses
            aa = (k + 0.5) * math.tau / n + math.pi / n * 0
            if not -2.1 < math.atan2(math.sin(aa), math.cos(aa)) < -1.0:
                bush(m, math.cos(aa) * 39, math.sin(aa) * 39, 6, 5, rnd)
                vox(m, math.cos(aa) * 39, math.sin(aa) * 39 - 2, 11, LEAF[st][0])
    else:
        for k in range(6):
            aa = 0.4 + k * math.tau / 6
            m.cylinder((math.cos(aa) * 36, math.sin(aa) * 36, 3), 2.2, 52, "z", "copper" if k % 2 else "pipe")
        K.hazard(m, (R < 48) & (R > 46))
    KI.disc_slab(m, 0, 0, 24, 56, 59, rib_a, r0=14)
    KI.disc_slab(m, 0, 0, 24, 58, 59, s["trim"], r0=22)      # it runs on up out of sight
    KI.disc_slab(m, 0, 0, 14, 30, 57, s["dark"])
    KI.disc_slab(m, 0, 0, 10, 56, 58, s["dim"], r0=8)
    return KR.finish(m, seed=name_seed(st) % 89, dapple=0.1, light=0.45)


def build_gate(st):
    s = STYLES[st]
    m = V.Model(104, 14, 58)
    rnd = random.Random(name_seed(st) + 9)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 50, sx * 38))
        KI.round_box(m, x0 - 1, -7, 0, x1 + 1, 7, 6, s["dark"], r=0)
        if st == "hive":
            for z in range(6, 50):
                c = sx * (44 - 5 * math.sin(z / 50.0 * math.pi))
                w = 4.5 + 1.5 * (z % 7 < 2)
                m.box(c - w, -4, z, c + w, 4, z + 1, "umbra_violet" if z % 7 < 2 else "umbra_black")
        else:
            KI.round_box(m, x0, -5, 6, x1, 5, 48, s["body"])
            m.box(x0 + 3, -6, 10, x1 - 3, -4, 44, s["dark"])
            for z in range(12, 44, 5):
                m.box(x0 + 4, -5.9, z, x1 - 4, -4, z + 2, s["dim"])
        vox(m, sx * 44, -5.5, 46, "lamp_red")
        m.ellipsoid((sx * 44, 0, 52), (3, 3, 4), s["trim"])
        vox(m, sx * 44, 0, 55, "lamp_amber")
    for z in range(40, 54):                                  # the span, a shallow arch
        X, Y = K.xy(m)
        lo = 40 + 6 * (1 - (X / 40.0) ** 2)
        m.g[(np.abs(X) < 40) & (np.abs(Y) < 4) & (z >= lo) & (z < 53), z] = M[s["body"]]
    KI.shell_paint(m, 52, 53, s["trim"])
    m.box(-26, -6, 45, 26, -4, 53, "dark")                   # its board: arrows and a berth bar
    for x in range(-22, 23, 9):
        for k in range(3):
            for sx in (-1, 1):
                vox(m, x + sx * k + 0.5, -5.5, 47 + k, "lamp_amber")
    if st == "clan":
        for x in (-33, 33):
            m.box(x - 4, -5, 26, x + 4, -4, 44, "banner")
            m.box(x - 2, -6, 32, x + 2, -4, 37, "ochre")
        line3(m, (-26, -4, 42), (26, -4, 42), "steel2")
    elif st in ("white", "gilt"):
        for x in (-34, -30, 30, 34):
            vine(m, x, -4, rnd.randint(24, 32), 44, rnd, st)
    elif st == "":
        X, Y = K.xy(m)
        K.hazard(m, (np.abs(X) > 36) & (np.abs(Y) > 4))
    return KR.finish(m, seed=name_seed(st) % 83, dapple=0.12, light=0.4)


def build_house(st, v):
    s = STYLES[st]
    m = V.Model(16, 6, 32)
    m.box(-8, -1, 0, 8, 3, 30, s["body"])
    m.box(-8, -2, 0, 8, 3, 2, s["dark"])
    m.box(-8, -2, 15, 8, 3, 16, s["trim"])
    m.box(-8, -2, 29, 8, 3, 31, s["trim"])
    m.box(-8, -1, 2, -7, 0, 29, s["dark"])
    warm = "window" if st != "hive" else "red_glow"
    soft = "window_dim" if st != "hive" else "red_glow_dim"
    if v == 0:                                               # a front door and a lit room over it
        m.box(-4, -1, 1, 4, 0, 13, s["dark"])
        m.box(-3, -1, 1, 3, 0, 12, "rusty" if st != "white" else "teal2")
        m.box(-3, -1.9, 13, 3, -1, 14, s["glow"])
        m.box(-5, -1, 19, 5, 0, 26, s["dark"])
        m.box(-4, -1, 20, 4, 0, 25, soft)
        m.box(-0.9, -1, 19, 0, 0, 26, s["trim"])
    elif v == 1:                                             # shuttered window, plants
        for z in (4, 19):
            m.box(-5, -1, z, 5, 0, z + 8, s["dark"])
            m.box(-4, -1, z + 1, 4, 0, z + 7, soft if z > 10 else "glass")
            m.box(0, -1, z + 1, 1, 0, z + 7, s["trim"])
        rnd = random.Random(name_seed(st))
        m.box(-5, -3, 17, 5, -1, 19, s["dark"])
        for x in range(-4, 5):
            vox(m, x, -2, 19 + rnd.randint(0, 1), rnd.choice(LEAVES) if st not in ("hive", "clan") else s["trim"])
        vox(m, 2, -0.5, 6, warm)
    else:                                                    # a balcony, a pipe, washing
        m.box(-5, -1, 18, 5, 0, 27, soft)
        m.box(-6, -3, 16, 6, 0, 17, s["trim"])
        for x in range(-6, 7, 2):
            m.box(x - 0.5, -3, 17, x + 0.5, -2.1, 20, s["dark"])
        m.box(-6, -3, 20, 6, -2.1, 21, s["trim"])
        m.box(5, -2, 2, 7, -1, 29, "copper" if st != "hive" else "umbra_violet")
        for x, c in ((-4, "fabric_rust"), (-1, "fabric_oat"), (2, "fabric_sage")):
            m.box(x, -3, 11, x + 2, -2.1, 15, c)
        m.box(-5, -1, 3, 3, 0, 10, s["dark"])
        m.box(-4, -1, 4, 2, 0, 9, "glass")
    return KR.finish(m, seed=v + 3, dapple=0.1, light=0.4)


def build_roof(st, v):
    s = STYLES[st]
    m = V.Model(16, 16, 9)
    rnd = random.Random(name_seed(st) + v * 7)
    m.box(-8, -8, 0, 8, 8, 2, s["dark"])
    X, Y = K.xy(m)
    m.g[(np.floor(X) % 8 == 0) | (np.floor(Y) % 8 == 0), 1] = M[s["body"]]
    if v == 1:                                               # an air plant
        KI.round_box(m, -5, -5, 2, 5, 5, 6, s["trim"])
        KI.disc_slab(m, 0, 0, 3.4, 5, 6, "dark")
        m.box(-3, -0.5, 5, 3, 0.5, 6, "steel")
        m.box(-0.5, -3, 5, 0.5, 3, 6, "steel")
    elif v == 2:                                             # a roof garden (or a heap)
        KI.round_box(m, -7, -5, 2, 7, 6, 4, s["trim"], r=0)
        for _ in range(5):
            bush(m, rnd.uniform(-5, 5), rnd.uniform(-3, 4), 4, 2.6, rnd, LEAVES if st not in ("clan", "hive") else (s["body"], s["trim"], s["dim"]))
    elif v == 3:                                             # a skylight
        m.box(-5, -4, 2, 5, 5, 4, s["trim"])
        m.box(-4, -3, 3, 4, 4, 4, s["dim"])
        m.box(-0.5, -3, 3, 0.5, 4, 5, s["trim"])
    return KR.finish(m, seed=v, dapple=0.14, light=0.35)


def build_lawn(v):
    """A tile of the gardens' grass, mown short: blades, clover, a few flowers."""
    m = V.Model(16, 16, 6)
    rnd = random.Random(410 + v)
    m.box(-8, -8, 0, 8, 8, 2, "ter_grass3")
    for x in range(-8, 8):
        for y in range(-8, 8):
            k = rnd.random()
            if k < 0.7:
                m.box(x, y, 1, x + 1, y + 1, 2, "ter_grass1" if k < 0.45 else "ter_grass2")
            if rnd.random() < 0.16:
                m.box(x, y, 2, x + 1, y + 1, 3, "ter_grass2")
            elif v and rnd.random() < 0.05 * v:
                m.box(x, y, 2, x + 1, y + 1, 3, "ter_grass1")
                m.box(x, y, 3, x + 1, y + 1, 4, ("ivory", "red", "opt_yellow")[rnd.randrange(3)])
    return KR.finish(m, seed=v + 60, dapple=0.1, light=0.2)


def build_tram(st):
    s = STYLES[st]
    m = V.Model(72, 24, 28)
    paint = {"": "opt_yellow", "white": "ivory", "clan": "olive", "hive": "red", "gilt": "teal2"}[st]
    X, Y = K.xy(m)
    m.box(-32, -8, 1, 32, 8, 4, "dark")
    for z in range(4, 23):
        nose = 35 - (0 if z < 10 else (z - 10) * 0.55)
        w = 11 if z < 19 else 11 - (z - 18)
        m.g[(np.abs(X) < nose) & (np.abs(Y) < w) & (np.abs(X) + np.abs(Y) * 0.7 < nose + 4), z] = M[paint if z < 11 or z > 18 else "glass"]
    KI.shell_paint(m, 10, 11, s["trim"])
    KI.shell_paint(m, 7, 8, s["dim"])
    for x in (-24, -12, 0, 12, 24):                          # pillars between lit windows
        for y in (-10.5, 10.5):
            m.box(x - 5, y - 0.5, 12, x + 3, y + 0.5, 18, "window_dim")
        m.box(x + 4, -11, 11, x + 6, 11, 19, paint)
    for x in (-14, 14):                                      # doors
        for y in (-10.5, 10.5):
            m.box(x - 4, y - 0.5, 4, x + 4, y + 0.5, 18, s["dark"])
            m.box(x - 3, y - 0.5, 8, x - 1, y + 0.5, 17, "window")
            m.box(x + 1, y - 0.5, 8, x + 3, y + 0.5, 17, "window")
    m.box(-22, -5, 23, -10, 5, 25, "steel2")
    m.box(8, -4, 23, 20, 4, 25, s["dark"])
    m.box(-4, -1, 23, 2, 1, 26, "brass")
    for y in (-6, 6):
        m.box(33, y - 1, 7, 36, y + 1, 9, "lamp_white")
        m.box(-36, y - 1, 7, -33, y + 1, 9, "lamp_red")
    if st == "clan":
        for x in (-30, 30):
            m.box(x - 2, -11, 12, x + 2, 11, 18, "opt_iron")
    return KR.finish(m, seed=6, dapple=0.1, light=0.4)


def build_rail(st):
    s = STYLES[st]
    m = V.Model(16, 12, 3)
    m.box(-8, -6, 0, 8, 6, 1, s["dark"])
    for y in (-4.5, 4.5):
        m.box(-8, y - 0.5, 1, 8, y + 0.5, 2, "steel")
        m.box(-8, y + (0.5 if y < 0 else -1.5), 0, 8, y + (1.5 if y < 0 else -0.5), 1, "dark")
    m.box(-8, -0.5, 1, -2, 0.5, 2, s["dim"])
    for x in (-6, 2):
        m.box(x, -4, 0, x + 2, -1, 1, s["body"])
        m.box(x, 1, 0, x + 2, 4, 1, s["body"])
    return m


# ================================================================ dry docks


def build_pit():
    m = V.Model(16, 4, 18)
    m.box(-8, 0, 0, 8, 2, 17, "gunmetal2")
    m.box(-8, -1, 14, 8, 2, 17, "steel2")
    KI.stripes(m, K.rect_mask(m, -8, -1, 8, 0), "hazard", "hazard_k")
    m.box(-8, -1, 2, -5, 0, 14, "gunmetal")
    m.box(3, -1, 2, 4, 0, 14, "copper")
    m.box(-3, 0, 9, 1, 1, 10, "lamp_amber")
    m.box(-4, 0, 3, 2, 1, 7, "dark")
    return KR.finish(m, seed=4, dapple=0.2, light=0.3)


def build_block():
    m = V.Model(22, 34, 13)
    KI.round_box(m, -10, -16, 0, 10, 16, 4, "gunmetal", r=0)
    m.box(-7, -14, 4, 7, 14, 8, "wood_warm2")
    m.box(-8, -15, 8, 8, 15, 10, "rusty")
    m.box(-6, -13, 10, 6, 13, 12, "dark")
    K.hazard(m, K.ring_of_rect(m, -10, -16, 10, 16))
    return KR.finish(m, seed=5, dapple=0.25, light=0.3, grain=0.4)


def build_leg():
    m = V.Model(18, 26, 74)
    KI.round_box(m, -8, -12, 0, 8, 12, 7, "opt_yellow2")
    for y in (-9, 9):
        m.cylinder((-8, y, 3), 3, 16, "x", "dark")
    for z in range(7, 68):
        t = (z - 7) / 61.0
        for sy in (-1, 1):
            c = sy * (9 - 4 * t)
            m.box(-4, c - 2.5, z, 4, c + 2.5, z + 1, "opt_yellow" if (z // 9) % 4 else "opt_iron")
    for z in range(12, 62, 12):
        line3(m, (0, -8, z), (0, 7, z + 10), "opt_iron", r=1)
        m.box(-3, -8, z, 3, 8, z + 1.5, "opt_iron")
    KI.round_box(m, -8, -9, 66, 8, 9, 72, "opt_iron")
    for z in range(8, 66, 3):                                # ladder
        m.box(-6, -13, z, -1, -11, z + 1, "steel")
    m.box(-4, -12.9, 58, 4, -10, 64, "window_dim")
    vox(m, 0, 0, 72, "lamp_red")
    return KR.finish(m, seed=7, dapple=0.2, light=0.35, livery=0.1)


def build_girder():
    m = V.Model(118, 12, 19)
    for y in (-4.5, 4.5):
        for z in (1, 14):
            m.box(-59, y - 1.5, z, 59, y + 1.5, z + 3, "opt_yellow")
        for k in range(8):
            x = -59 + k * 14.75
            line3(m, (x, y, 3), (x + 7.4, y, 14), "opt_iron", r=1)
            line3(m, (x + 7.4, y, 14), (x + 14.7, y, 3), "opt_iron", r=1)
    m.box(-59, -4, 14, 59, 4, 15, "gunmetal")
    for x in range(-52, 58, 26):
        m.box(x - 2, -6, 0, x + 2, -4, 2, "lamp_amber")
    for x in (-40, 40):
        m.box(x - 6, -6, 6, x + 6, -5, 12, "hazard_k")
        KI.disc_xz(m, x, 9, 2.4, -6, -5, "opt_yellow")
    return KR.finish(m, seed=8, dapple=0.2, light=0.35, livery=0.1)


def build_hoist():
    m = V.Model(18, 16, 44)
    KI.round_box(m, -8, -7, 34, 8, 7, 42, "opt_iron")
    m.box(-5, -8, 36, 5, -6, 40, "window_dim")
    for x in (-3, 3):
        for z in range(12, 34):
            vox(m, x + (z % 2) * 0.6, 0, z, "steel" if z % 2 else "steel2")
    KI.round_box(m, -5, -3, 8, 5, 3, 13, "opt_yellow", r=0)
    KI.ring_xz(m, 0, 4, 2.4, 4.4, -1.5, 1.5, "steel")
    m.box(-6, -2, 4, -2, 2, 7, "empty")
    vox(m, 0, -7.5, 34, "lamp_red")
    return KR.finish(m, seed=9, dapple=0.15, light=0.4)


def build_scaffold():
    m = V.Model(40, 16, 46)
    for x in (-18, -6, 6, 18):
        for y in (-6, 6):
            m.box(x - 0.9, y - 0.9, 0, x + 0.9, y + 0.9, 44, "steel")
    for z in (14, 28, 42):
        m.box(-19, -7, z, 19, 7, z + 1.5, "ter_path")
        for x in range(-18, 19, 5):
            m.box(x, -7, z + 1, x + 0.9, 7, z + 1.9, "bark")
        if z < 40:
            m.box(-19, -7, z + 7, 19, -6, z + 8, "steel2")
    for k, z in enumerate((0, 15, 29)):
        a, b = (-18, -6) if k % 2 else (18, 6)
        line3(m, (a, -6, z), (b, -6, z + 13), "steel2")
        for q in range(12):                                  # ladder
            m.box(-1.5, 5, z + q + 0.5, 1.5, 6, z + q + 1, "ochre" if q % 3 == 0 else "empty")
    m.box(9, -4, 15, 15, 2, 20, "opt_yellow2")
    m.box(-15, -3, 29, -10, 3, 33, "war_red2")
    KI.disc_slab(m, -2, 1, 2.6, 29, 35, "blue2")
    m.box(-12, -7.5, 36, -9, -6, 38, "lamp_amber")
    m.box(9, -7.5, 23, 12, -6, 25, "lamp_amber")
    m.box(2, -8, 17, 8, -7, 27, "fabric_oat")               # a dust sheet
    return KR.finish(m, seed=10, dapple=0.2, light=0.4)


# ================================================================== gardens


def build_rib():
    m = V.Model(10, 30, 60)
    KI.round_box(m, -5, 4, 0, 5, 15, 5, "ivory2")
    for z in range(5, 58):                                   # leans in over the beds (to -y)
        y = 11 - 22 * (1 - math.cos(z / 57.0 * math.pi / 2))
        m.box(-2, y - 2, z, 2, y + 2, z + 1, "ivory" if z % 11 else "gold2")
        if 12 < z < 56 and z % 11 == 6:
            m.box(-1, y - 3, z, 1, y - 2, z + 2, "lamp_amber")
    rnd = random.Random(2)
    vine(m, 0, 6, 12, 40, rnd, "white")
    return KR.finish(m, seed=2, dapple=0.1, light=0.5)


def build_pane():
    m = V.Model(32, 4, 34)
    m.box(-16, -2, 0, 16, 2, 5, "ivory2")
    m.box(-16, -2, 5, 16, -1, 6, "gold2")
    for x in (-16, -5.5, 5, 15):
        m.box(x, -1, 5, x + 1, 1, 33, "ivory")
    for z in (14, 23, 32):
        m.box(-16, -1, z, 16, 1, z + 1, "ivory")
    X = np.arange(32)
    for z in range(6, 32):                                   # glass that catches the light in streaks
        for i in X:
            if m.g[i, 2, z] == 0:
                m.g[i, 2, z] = M["glass" if (i + z) % 13 < 9 else "rock_ice"]
    rnd = random.Random(4)
    for x in range(-14, 15, 4):
        for k in range(rnd.randint(3, 9)):
            vox(m, x + rnd.uniform(-1.5, 1.5), -1.5, 6 + k, rnd.choice(LEAVES))
    return m


def build_bed(v):
    m = V.Model(52, 28, 30)
    rnd = random.Random(60 + v)
    KI.round_box(m, -26, -14, 0, 26, 14, 7, "wood_warm2", r=0)
    m.box(-26, -14, 6, 26, 14, 7, "bark")
    m.box(-24, -12, 5, 24, 12, 7, "ter_soil")
    m.box(-24, -12, 6, 24, 12, 7, "empty")
    m.box(-26, -14, 3, 26, -13, 4, "lamp_amber" if v == 1 else "bark")
    if v == 0:                                               # rows of greens and tomatoes on canes
        for y in (-9, -3, 3, 9):
            for x in range(-22, 23, 4):
                h = rnd.randint(3, 5) if y < 0 else rnd.randint(9, 15)
                for z in range(6, 6 + h):
                    vox(m, x, y, z, "leaf2")
                    for _ in range(3):
                        vox(m, x + rnd.uniform(-1.9, 1.9), y + rnd.uniform(-1.6, 1.6), z, rnd.choice(LEAVES))
                if y > 0:
                    m.box(x, y, 6, x + 0.9, y + 0.9, 7 + h, "wood_warm2")
                    for _ in range(3):
                        vox(m, x + rnd.uniform(-2, 2), y - 1.8, 7 + rnd.uniform(1, h), rnd.choice(("war_red", "ochre", "war_red")))
                elif rnd.random() < 0.5:
                    m.ellipsoid((x, y, 8), (1.6, 1.5, 1.6), rnd.choice(("leaf3", "umbra_violet")))
    elif v == 1:                                             # two fruit trees
        for x in (-13, 12):
            line3(m, (x, 1, 5), (x + 1, 1, 17), "bark", r=1.4)
            for k in range(3):
                a = k * 2.1
                line3(m, (x + 1, 1, 14), (x + math.cos(a) * 6, 1 + math.sin(a) * 5, 20), "bark2", r=0.6)
            for k in range(8):
                a = k * math.tau / 7
                bush(m, x + math.cos(a) * 6 * (k < 7), 1 + math.sin(a) * 5 * (k < 7), 20 + (k % 2) * 2, 4.6, rnd)
            for _ in range(16):
                a = rnd.uniform(math.pi, math.tau)
                vox(m, x + math.cos(a) * rnd.uniform(5, 10), 1 + math.sin(a) * rnd.uniform(5, 9), rnd.randint(16, 25), rnd.choice(("orange", "ochre")))
        for _ in range(20):
            vox(m, rnd.uniform(-23, 23), rnd.uniform(-11, -7), 6, rnd.choice(LEAVES + ("ivory",)))
    elif v == 2:                                             # flowers in drifts
        for _ in range(230):
            x, y = rnd.uniform(-23, 23), rnd.uniform(-11, 11)
            h = rnd.randint(2, 5) + int(max(y, 0) / 3)
            c = ("war_red", "ochre", "ivory", "umbra_violet", "fabric_rust")[int((x + 24 + y * 0.6) / 10) % 5]
            for z in range(6, 6 + h):
                vox(m, x, y, z, rnd.choice(LEAVES))
            vox(m, x, y, 6 + h, c)
    else:                                                    # palms and broad leaves
        for x, h in ((-16, 17), (0, 21), (15, 15)):
            line3(m, (x, 2, 5), (x + 2, 2, h), "bark", r=1.1)
            for k in range(9):
                a = k * math.tau / 9 + x
                for q in range(9):
                    m.box(x + 2 + math.cos(a) * q - 0.8, 2 + math.sin(a) * q - 0.8, h + 2.6 - (q - 3) ** 2 * 0.16,
                          x + 2 + math.cos(a) * q + 0.8, 2 + math.sin(a) * q + 0.8, h + 3.9 - (q - 3) ** 2 * 0.16, rnd.choice(LEAVES))
        for x in range(-21, 22, 7):
            bush(m, x, -8, 7, 3.6, rnd)
            vox(m, x + 1, -10.5, 9, "war_red")
    return KR.finish(m, seed=v, dapple=0.12, light=0.5)


def build_pond():
    m = V.Model(60, 44, 9)
    rnd = random.Random(8)
    e = KI.ellipse_mask(m, 29, 21)
    w = KI.ellipse_mask(m, 25, 17)
    m.g[e, 0:4] = M["rock3"]
    m.g[w, 0:4] = 0
    m.g[w, 0:2] = M["blue2"]
    X, Y = K.xy(m)
    m.g[w & (np.sin(X * 0.7 + Y * 1.3) > 0.8), 1] = M["teal"]
    for _ in range(34):
        a = rnd.uniform(0, math.tau)
        m.ellipsoid((math.cos(a) * 27, math.sin(a) * 19, 3), (rnd.uniform(2, 3.6), rnd.uniform(2, 3), rnd.uniform(1.6, 3)), rnd.choice(("rock1", "rock4", "rock2", "ter_moss")))
    for _ in range(9):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.2, 0.85)
        x, y = math.cos(a) * 24 * r, math.sin(a) * 16 * r
        KI.disc_slab(m, x, y, rnd.uniform(2, 3.3), 2, 3, rnd.choice(LEAVES))
        if rnd.random() < 0.5:
            m.box(x - 1, y - 1, 3, x + 1, y + 1, 4, "ivory")
            vox(m, x, y, 4, "ochre")
    for x, y in ((-6, 3), (8, -5), (3, 8)):                  # koi
        m.box(x, y, 1, x + 4, y + 1, 2, "orange")
        vox(m, x + 4, y, 1, "ivory")
    return m


# ================================================================ the dish


def build_dish():
    m = V.Model(116, 104, 68)
    x, y, z = m._grid()
    X, Y = K.xy(m)
    KI.disc_slab(m, 0, 4, 40, 0, 3, "gunmetal2")
    KI.disc_slab(m, 0, 4, 40, 3, 4, "steel2", r0=38)
    KI.disc_slab(m, 0, 4, 34, 3, 5, "gunmetal", r0=30)       # its turning ring
    m.cylinder((0, 4, 3), 24, 9, "z", "opt_iron", r2=17)
    m.cylinder((0, 4, 12), 13, 12, "z", "gunmetal", r2=10)
    for k in range(10):
        a = k * math.tau / 10
        m.box(math.cos(a) * 21 - 2, 4 + math.sin(a) * 21 - 2, 3, math.cos(a) * 21 + 2, 4 + math.sin(a) * 21 + 2, 9, "opt_yellow2")
    # the bowl: a paraboloid that looks up and to the south
    n = np.array([0.12, -0.55, 0.83])
    n /= np.linalg.norm(n)
    c = np.array([0.0, 12.0, 25.0])
    d = (x - c[0]) * n[0] + (y - c[1]) * n[1] + (z - c[2]) * n[2]
    r2 = (x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2 - d ** 2
    r = np.sqrt(np.maximum(r2, 0))
    R = 48.0
    curve = r2 / 130.0
    bowl = (r < R) & (d >= curve - 1.6) & (d < curve + 1.3)
    m.fill(bowl, "white")
    m.fill(bowl & (d < curve - 0.4), "steel2")               # its ribbed back
    u = np.cross(n, [0, 0, 1.0])
    u /= np.linalg.norm(u)
    w = np.cross(n, u)
    a = np.arctan2((x - c[0]) * w[0] + (y - c[1]) * w[1] + (z - c[2]) * w[2], (x - c[0]) * u[0] + (y - c[1]) * u[1] + (z - c[2]) * u[2])
    face = bowl & (d >= curve - 0.4)
    m.fill(face & ((np.abs(((a * 16 / math.tau) % 1) - 0.5) * r * math.tau / 16 < 0.6) | (np.abs(r % 12 - 6) < 0.5)), "steel")
    m.fill(face & (r > R - 2.4), "war_red2")
    m.fill(face & (r < 7), "gunmetal")
    m.fill(face & (np.abs(r - 9) < 1), "cyan_dim")
    f = c + n * 36.0                                         # the horn on its three struts
    for k in range(3):
        aa = k * math.tau / 3 + 0.5
        q = c + (u * math.cos(aa) + w * math.sin(aa)) * 34 + n * (34 * 34 / 130.0)
        line3(m, tuple(q), tuple(f), "steel", r=0.9)
    m.ellipsoid(tuple(f), (4.5, 4.5, 4.5), "opt_iron")
    m.ellipsoid(tuple(f - n * 4), (2.4, 2.4, 2.4), "cyan")
    for sx in (-1, 1):                                       # yoke
        line3(m, (sx * 14, 6, 14), (sx * 17, 17, 34), "opt_yellow", r=2.6)
    m.box(-34, -30, 4, -22, -22, 12, "gunmetal")             # control cabin by the steps
    m.box(-33, -31, 7, -23, -29, 11, "window_dim")
    m.box(-35, -31, 12, -21, -21, 13, "steel2")
    m.box(20, -30, 4, 30, -24, 9, "opt_iron")
    m.box(21, -31, 6, 29, -29, 8, "lamp_green_dim")
    return KR.finish(m, seed=12, dapple=0.1, light=0.45)


# =========================================================== breaker's yard


def build_scrap(v):
    m = V.Model(56, 42, 28)
    rnd = random.Random(30 + v)
    mats = ("rusty", "steel2", "olive2", "opt_iron", "rust_streak", "ochre2", "red2", "gunmetal", "rust2")
    m.ellipsoid((0, 0, 0), (26, 19, 13), "soot")
    for k in range(64):
        a, r = rnd.uniform(0, math.tau), math.sqrt(rnd.random())
        x, y = math.cos(a) * 24 * r, math.sin(a) * 17 * r
        z = 15 * (1 - r * r) + rnd.uniform(-2, 2)
        w, d, h = rnd.uniform(2, 6), rnd.uniform(1.5, 4), rnd.uniform(1, 4)
        q = rnd.random()
        c = rnd.choice(mats)
        if q < 0.55:
            m.box(x - w, y - d, max(z - h, 0), x + w, y + d, z + h * 0.5, c)
        elif q < 0.8:
            line3(m, (x - w * 1.6, y, max(z - 3, 0)), (x + w * 1.6, y + d, z + rnd.uniform(0, 7)), c, r=1.2)
        else:
            KI.ring_xz(m, x, z + 2, 2.4, 4.8, y - 2, y + 1, c)
    if v == 0:                                               # a nozzle and a cockpit sticking out
        m.cylinder((-10, -8, 12), 7, 11, "z", "gunmetal", r2=4)
        m.cylinder((-10, -8, 19), 4, 4, "z", "engine_dim")
        m.ellipsoid((12, -6, 11), (8, 5, 5), "glass")
        m.box(4, -7, 11, 20, -6, 12, "steel2")
    else:
        for q in range(4):
            line3(m, (-16 + q * 5, 2, 6), (-20 + q * 5, -3, 25 - q * 3), "red_dark", r=1.6)
        KI.disc_xz(m, 10, 13, 7, -14, -11, "olive")
        KI.ring_xz(m, 10, 13, 4, 5, -15, -11, "ochre")
    return KR.finish(m, seed=v, dapple=0.3, light=0.35)


def build_claw():
    m = V.Model(56, 26, 68)
    KI.round_box(m, -26, -12, 0, 2, 12, 6, "dark")
    for y in (-10, 10):
        m.box(-27, y - 3, 0, 3, y + 3, 7, "opt_iron")
    KI.round_box(m, -24, -9, 7, 0, 9, 24, "ochre2")
    m.box(-12, -10, 12, -1, -8, 22, "window_dim")
    m.box(-24, -10, 9, -14, -8, 20, "rusty")
    KI.disc_xz(m, -19, 15, 3, -11, -8, "green_glow_dim")
    line3(m, (-10, 0, 22), (2, 0, 62), "ochre", r=2.6)
    line3(m, (2, 0, 62), (19, 0, 46), "ochre", r=2.2)
    line3(m, (-4, 0, 26), (4, 0, 54), "steel", r=1.2)
    for z in range(30, 46, 1):
        vox(m, 19, 0, z, "steel2")
    m.ellipsoid((19, 0, 29), (4, 4, 3), "opt_iron")
    for k in range(5):                                       # grab
        a = k * math.tau / 5
        p = (19 + math.cos(a) * 8, math.sin(a) * 8, 22)
        line3(m, (19, 0, 29), p, "steel2", r=1.3)
        line3(m, p, (19 + math.cos(a) * 3, math.sin(a) * 3, 13), "steel", r=1.1)
    vox(m, 2, 0, 65, "lamp_red")
    return KR.finish(m, seed=14, dapple=0.3, light=0.35)


# ================================================================ the hive


def build_vat(v):
    m = V.Model(46, 46, 52)
    rnd = random.Random(70 + v)
    KI.disc_slab(m, 0, 0, 22, 0, 4, "umbra_black2")
    for z in range(4, 44):
        t = (z - 4) / 40.0
        r = 14 + 6 * math.sin(t * math.pi * (0.9 if v else 0.75) + 0.2) + (1.2 if z % 8 < 2 else 0)
        KI.disc_slab(m, 0, 0, r, z, z + 1, "umbra_violet" if z % 8 < 2 else "umbra_black")
    KI.disc_slab(m, 0, 0, 12.5, 40, 46, 0)
    glow, dim = ("red_glow", "red_glow_dim") if v == 0 else ("green_glow", "green_glow_dim")
    KI.disc_slab(m, 0, 0, 12.5, 38, 41, dim)
    for _ in range(14):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 11)
        m.ellipsoid((math.cos(a) * r, math.sin(a) * r, 41), (2.2, 2, 1.8), dim if rnd.random() < 0.7 else glow)
    X, Y = K.xy(m)
    for z in range(12, 34):                                  # a slot that shows the brew
        occ = m.g[:, :, z] != 0
        skin = occ & ~K.erode(occ, 2)
        w = 5 * math.sin((z - 11) / 23.0 * math.pi)
        m.g[skin & (Y < 0) & (np.abs(X) < w), z] = M[dim]
    for k in range(6):
        a = k * math.tau / 6 + 0.3
        line3(m, (math.cos(a) * 21, math.sin(a) * 21, 2), (math.cos(a) * 17, math.sin(a) * 17, 44), "red_dark", r=1.6)
    for sx in (-1, 1):
        line3(m, (sx * 20, -6, 4), (sx * 21, -8, 26), "red2", r=1.4)
        line3(m, (sx * 21, -8, 26), (sx * 12, -10, 42), "red2", r=1.4)
    return KR.finish(m, seed=v + 15, dapple=0.15, light=0.35)


def build_eggs(v):
    m = V.Model(46, 40, 32)
    rnd = random.Random(80 + v)
    m.g[KI.ellipse_mask(m, 22, 19), 0:2] = M["umbra_black2"]
    for k in range(18):
        a = k * math.tau / 18
        m.ellipsoid((math.cos(a) * 20, math.sin(a) * 17, 2), (3.6, 3.2, 3.2), "umbra_violet" if k % 3 else "umbra_black")
    spots = [(-10, 6, 1.0), (2, 9, 1.25), (12, 5, 0.95), (-3, -2, 1.1), (9, -6, 0.9), (-13, -6, 0.85)]
    for i, (x, y, s) in enumerate(spots):
        s *= rnd.uniform(0.9, 1.1)
        m.ellipsoid((x, y, 10 * s), (6 * s, 5.6 * s, 10 * s), "red2" if (i + v) % 3 else "red")
        for q in range(4):                                   # veins that glow through the shell
            z = 5 * s + q * 3.4 * s
            m.ellipsoid((x + rnd.uniform(-2, 2), y - 5 * s, z), (1.6, 1.6, 1.2), "red_glow_dim", only_solid=True)
        if (i + v) % 4 == 1:                                 # one has opened
            m.ellipsoid((x, y, 19 * s), (4.4 * s, 4.4 * s, 5 * s), "empty")
            m.ellipsoid((x, y, 13 * s), (3.4 * s, 3.4 * s, 2), "red_glow")
        else:
            vox(m, x, y, 20 * s, "red_glow")
    return KR.finish(m, seed=v + 20, dapple=0.15, light=0.35)


def build_clamp():
    m = V.Model(40, 22, 56)
    KI.disc_slab(m, -10, 0, 9.5, 0, 4, "umbra_black2")
    for z in range(3, 54):
        t = z / 53.0
        x = -12 + 26 * t ** 2.2 - 3 * math.sin(t * math.pi)
        w = 6.5 - 4 * t + (1 if z % 7 < 2 else 0)
        m.box(x - w, -w * 0.8, z, x + w, w * 0.8, z + 1, "umbra_violet" if z % 7 < 2 else "umbra_black")
        if z % 7 == 4:
            m.box(x - 1.5, -w * 0.8 - 0.9, z, x + 1.5, -w * 0.8 + 0.6, z + 2, "red_glow_dim")
    m.ellipsoid((14, 0, 52), (4, 4, 3), "red2")
    vox(m, 17.5, 0, 51, "red_glow")
    return KR.finish(m, seed=22, dapple=0.15, light=0.35)


MODELS = {}
for _st in STYLES:
    _x = "_" + _st if _st else ""
    for _n, _b in (("core", build_core), ("gate", build_gate), ("tram", build_tram), ("rail", build_rail)):
        MODELS["vx_sm_%s%s" % (_n, _x)] = lambda s=_st, b=_b: b(s)
    for _v in range(3):
        MODELS["vx_sm_house%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_house(s, v)
    for _v in range(4):
        MODELS["vx_sm_roof%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_roof(s, v)
for _n, _b in (("pit", build_pit), ("block", build_block), ("leg", build_leg), ("girder", build_girder), ("hoist", build_hoist),
               ("scaffold", build_scaffold), ("rib", build_rib), ("pane", build_pane), ("pond", build_pond), ("dish", build_dish),
               ("claw", build_claw), ("clamp", build_clamp)):
    MODELS["vx_sm_" + _n] = _b
for _n, _b, _c in (("bed", build_bed, 4), ("lawn", build_lawn, 3), ("scrap", build_scrap, 2), ("vat", build_vat, 2), ("eggs", build_eggs, 2)):
    for _v in range(_c):
        MODELS["vx_sm_%s%s" % (_n, "_v%d" % (_v + 1) if _v else "")] = lambda b=_b, v=_v: b(v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_sm_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        if not n.startswith(("vx_sm_roof", "vx_sm_house", "vx_sm_pit", "vx_sm_rail", "vx_sm_block", "vx_sm_lawn")):
            m.extra["true_shade"] = True                     # arms, crowns and arches: light passes under them
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
