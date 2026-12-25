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
| vx_sm_core_l, _m, _r | 78x234x176 each | the tower's foot: three drums, terraces, a porch with lift doors |
| vx_sm_gate | 182x16x88 | the arch at the end of a street, dock beyond |
| vx_sm_house, _v2.._v6 | 16x6x32 | a storey of housing, a tile wide: door, window, balcony, blank plate, arcade, sign |
| vx_sm_roof, _v2.._v5 | 16x16x14 | housing roof, a tile |
| vx_sm_parapet | 16x4x7 | its edge |
| vx_sm_tram | 156x38x46 | street tram, faces +x, hollow, doorways open |
| vx_sm_tramdoor | 10x4x28 | one leaf of its doors |
| vx_sm_rail | 16x44x3 | its track, let into the paving |
| vx_sm_railend | 44x46x22 | the end of a track: round kerb and buffer, track to -x |
| vx_sm_stop, vx_sm_stopend, vx_sm_stopendw | 16x26x4 | a tile of platform, track to +y; its east and west ends |
| vx_sm_stoppost | 22x8x58 | the stop's sign |
| vx_sm_pit | 16x4x18 | wall of a sunken floor, faces south |
| vx_sm_block | 22x34x12 | keel block a hull rests on |
| vx_sm_leg | 34x48x150 | portal crane leg |
| vx_sm_girder | 118x22x34 | portal crane beam |
| vx_sm_hoist | 34x30x70 | its trolley, chain and hook |
| vx_sm_scaffold | 64x22x104 | staging along a hull |
| vx_sm_arch | 9x110x64 | a ring of the tube over two tracks, which run along x |
| vx_sm_rib, vx_sm_pane | | greenhouse rib and glazed wall |
| vx_sm_bed, _v2.._v4 | 52x28x22 | growing beds |
| vx_sm_lawn, _v2, _v3 | 16x16x6 | grass, a tile |
| vx_sm_pond | 60x44x8 | lily pond |
| vx_sm_dish_l, _r | 102x182x118 each | listening dish on its mount |
| vx_sm_scrap, _v2 | 56x42x26 | scrap heap |
| vx_sm_claw | 44x26x66 | the yard's grab crane |
| vx_sm_vat, _v2 | 84x84x94 | brewing vat |
| vx_sm_eggs, _v2 | 46x40x30 | a clutch of eggs |
| vx_sm_clamp | 72x40x102 | the cradle's grown arm, leans to +x |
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


class Big:
    """Draws on a model with every length times f: a crane or a vat at its
    real size, its curves cut in the same fine voxels as everything else."""

    def __init__(self, m, f):
        self.m, self.f = m, f

    def box(self, x0, y0, z0, x1, y1, z1, mat, **kw):
        f = self.f
        self.m.box(x0 * f, y0 * f, z0 * f, x1 * f, y1 * f, z1 * f, mat, **kw)

    def round_box(self, x0, y0, z0, x1, y1, z1, mat):
        f = self.f
        KI.round_box(self.m, *(round(v * f) for v in (x0, y0, z0, x1, y1, z1)), mat)

    def slab(self, x, y, r, z0, z1, mat, r0=0.0):
        f = self.f
        KI.disc_slab(self.m, x * f, y * f, r * f, round(z0 * f), round(z1 * f), mat, r0=r0 * f)

    def line(self, a, b, mat, r=0.5):
        line3(self.m, tuple(v * self.f for v in a), tuple(v * self.f for v in b), mat, r=r * self.f)

    def ball(self, c, r, mat, **kw):
        self.m.ellipsoid(tuple(v * self.f for v in c), tuple(v * self.f for v in r), mat, **kw)


def bush(m, x, y, z, r, rnd, mats=LEAVES):
    for _ in range(4):
        m.ellipsoid((x + rnd.uniform(-r, r) * 0.4, y + rnd.uniform(-r, r) * 0.4, z + rnd.uniform(0, r) * 0.6),
                    (r * rnd.uniform(0.55, 0.85), r * rnd.uniform(0.5, 0.8), r * rnd.uniform(0.5, 0.8)), rnd.choice(mats), only_empty=True)


# ============================================================ the five looks


def porch(m, st, rnd, rib_a, rib_b):
    """The tower's way in."""
    s = STYLES[st]
    # the way in, to the south: a porch two storeys high, four lift doors
    m.box(-44, -106, 3, 44, -80, 42, s["body"])
    m.box(-48, -113, 38, 48, -80, 43, s["dark"])
    KI.shell_paint(m, 38, 43, s["trim"])
    for x in range(-42, 43, 12):                             # its roof is planted, or patched
        if st in ("white", "gilt"):
            bush(m, x, -98, 43, 4.5, rnd)
        else:
            KI.round_box(m, x - 4, -103, 43, x + 4, -92, 46 + (x // 12) % 2 * 2, rib_b if x % 24 else rib_a)
    KI.face_paint(m, -47, 47, 39, 41, s["dim"])
    m.box(-34, -107, 27, 34, -105, 36, s["dark"])            # its board
    for x in range(-30, 31, 6):
        m.box(x, -107.9, 29, x + 3.4, -106, 34, s["glow"] if x % 4 else s["dim"])
    for x in (-32, -11, 11, 32):
        m.box(x - 8, -107, 5, x + 8, -104, 26, s["dark"])
        m.box(x - 6.5, -106, 5, x - 0.5, -103, 24, "steel")
        m.box(x + 0.5, -106, 5, x + 6.5, -103, 24, "steel")
        m.box(x - 0.6, -107, 9, x + 0.6, -105, 20, s["glow"])
    for x in (-46, 46):                                      # pillars of the porch
        m.box(x - 3, -112, 3, x + 3, -106, 39, rib_a)
        m.box(x - 1, -112.9, 8, x + 1, -111, 34, s["glow"])


def build_core(st):
    """The tower's foot, as wide as the tower is from space: three drums, each
    set back from the one below, terraces on the setbacks, rows of lit
    storeys (a storey is 20 voxels, a person 26), a shaft that runs on up."""
    s = STYLES[st]
    m = V.Model(234, 234, 176)
    rnd = random.Random(name_seed(st) + 5)
    X, Y = K.xy(m)
    a = np.arctan2(Y, X)
    R = np.hypot(X, Y)
    KI.disc_slab(m, 0, 0, 116, 0, 3, s["dark"])
    KI.disc_slab(m, 0, 0, 115, 3, 4, s["trim"], r0=112)
    KI.disc_slab(m, 0, 0, 111, 3, 5, s["slab"][0])
    n = {"": 16, "white": 24, "clan": 13, "hive": 15, "gilt": 20, "oruun": 20}[st]
    rib_a, rib_b = (s["body"], s["trim"]) if st == "gilt" else (s["trim"], s["body"])
    near = np.abs(((a * n / math.tau) % 1.0) - 0.5) * R * math.tau / n
    mid = np.abs((((a + math.pi / n) * n / math.tau) % 1.0) - 0.5) * R * math.tau / n
    drums = ((5, 68, 92), (68, 124, 68), (124, 170, 46))
    for d, (z0, z1, r1) in enumerate(drums):
        for z in range(z0, z1):
            t = (z - z0) / float(z1 - z0)
            r = {"": r1, "white": r1 - 5 * math.sin(t * math.pi), "clan": r1 + 3 - 8 * t,
                 "hive": r1 - 7 + 10 * abs(2 * t - 0.9) ** 1.4, "gilt": r1 - 3 * (int(t * 4) % 2), "oruun": r1 - 3 * math.sin(t * math.pi)}[st]
            KI.disc_slab(m, 0, 0, r, z, z + 1, s["body"], r0=max(r - 9, 0))
            skin = (R < r) & (R > r - 2)
            f = (z - z0) % 20                                # storeys: a lit row, a sill, a band of light
            if 8 <= f < 16 and z < z1 - 6:
                w = mid < (6.5 if st != "clan" else 5)
                lit = (np.floor((a + math.pi) * n / math.tau + 0.5) * 7 + d * 5 + (z - z0) // 20 * 3) % 5
                bar = (np.floor(X) + np.floor(Y)) % 7 == 0
                m.g[skin & w, z] = M[s["dark"]]
                m.g[skin & w & ~bar & (lit > 0.5), z] = M[s["dim"]]
                m.g[skin & w & ~bar & (lit > 3.5) & (f < 14), z] = M[s["glow"]]
            elif f in (17, 19):
                m.g[skin, z] = M[s["trim"]]
            elif f == 18:
                m.g[skin, z] = M[s["dim"]]
            out = r1 + (18 - 13 * t if st != "hive" else 14 - 12 * math.sin(t * math.pi) + 2 * math.sin(z)) * (1.0 if d == 0 else 0.55)
            rib = (near < (3.4 if d == 0 else 2.6)) & (R < out) & (R > r - 4) & ~((Y < 0) & (np.abs(X) < 52) & (z < 44))
            m.g[rib, z] = M[rib_a if z % 20 > 1 else rib_b]
        # the setback: a floor, a parapet, something growing (or stacked) on it
        KI.disc_slab(m, 0, 0, r1 + 3, z1 - 3, z1, s["dark"])
        KI.disc_slab(m, 0, 0, r1 + 3, z1 - 1, z1, s["slab"][0])
        KI.disc_slab(m, 0, 0, r1 + 4, z1 - 3, z1 + 3, s["trim"], r0=r1 + 2)
        if d < 2:
            for k in range(n):
                aa = (k + 0.5) * math.tau / n
                q = r1 - 8
                if st in ("clan", ""):
                    if k % 3 == 0:
                        KI.round_box(m, round(math.cos(aa) * q) - 5, round(math.sin(aa) * q) - 4, z1, round(math.cos(aa) * q) + 5, round(math.sin(aa) * q) + 4, z1 + 6, s["trim"])
                    elif k % 3 == 1:
                        m.cylinder((math.cos(aa) * q, math.sin(aa) * q, z1), 3.2, 9, "z", "copper" if st == "" else "opt_iron")
                elif st == "hive":
                    m.ellipsoid((math.cos(aa) * q, math.sin(aa) * q, z1), (5, 5, rnd.uniform(5, 9)), "red2" if k % 3 else "red_glow_dim")
                else:
                    bush(m, math.cos(aa) * q, math.sin(aa) * q, z1 + 1, 5.5, rnd)
                if k % 2 == 0:
                    vox(m, math.cos(aa) * (r1 + 3), math.sin(aa) * (r1 + 3), z1 + 3, "lamp_amber" if st != "hive" else "red_glow")
    KI.disc_slab(m, 0, 0, 30, 168, 171, s["dark"])
    KI.disc_slab(m, 0, 0, 34, 168, 175, rib_a, r0=26)        # it runs on up out of sight
    KI.disc_slab(m, 0, 0, 34, 174, 175, s["trim"], r0=32)
    KI.disc_slab(m, 0, 0, 20, 170, 172, s["dim"], r0=16)
    KI.disc_slab(m, 0, 0, 8, 170, 173, s["glow"], r0=5)
    porch(m, st, rnd, rib_a, rib_b)
    if st == "clan":                                         # patched plate, banners, trophies
        for _ in range(60):
            aa, z = rnd.uniform(0, math.tau), rnd.randint(8, 160)
            q = next(r1 for z0, z1, r1 in drums if z < z1)
            m.ellipsoid((math.cos(aa) * q, math.sin(aa) * q, z), (6, 6, 5), rnd.choice(("olive", "rusty", "ochre2", "opt_iron")), only_solid=True)
        for x in (-64, 64):
            m.box(x - 9, -88, 14, x + 9, -84, 62, "banner")
            KI.disc_xz(m, x, 44, 6, -89, -84, "ochre")
            KI.disc_xz(m, x, 44, 3, -89.5, -84, "banner")
    elif st in ("white", "gilt"):
        for k in range(n):
            aa = (k + 0.5) * math.tau / n
            if not -2.25 < math.atan2(math.sin(aa), math.cos(aa)) < -0.9:
                bush(m, math.cos(aa) * 104, math.sin(aa) * 104, 6, 7, rnd)
                vox(m, math.cos(aa) * 104, math.sin(aa) * 104 - 2, 14, LEAF[st][0])
        for k in range(0, n, 2):
            aa = k * math.tau / n
            if math.sin(aa) < 0.2:
                vine(m, math.cos(aa) * 70, math.sin(aa) * 70, 84, 122, rnd, st)
    elif st == "":
        for k in range(9):
            aa = 0.35 + k * math.tau / 9
            m.cylinder((math.cos(aa) * 97, math.sin(aa) * 97, 3), 3.4, 64, "z", "copper" if k % 2 else "pipe")
        K.hazard(m, (R < 116) & (R > 113))
    else:
        for k in range(26):
            aa = k * math.tau / 26
            m.ellipsoid((math.cos(aa) * 104, math.sin(aa) * 104, 6), (6, 6, rnd.uniform(6, 12)), "red2" if k % 3 else "red_glow_dim")
    return KR.finish(m, seed=name_seed(st) % 89, dapple=0.1, light=0.45)


def build_gate(st):
    s = STYLES[st]
    m = V.Model(182, 16, 88)
    rnd = random.Random(name_seed(st) + 9)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 88, sx * 72))
        KI.round_box(m, x0 - 1, -7, 0, x1 + 1, 7, 6, s["dark"], r=0)
        if st == "hive":
            for z in range(6, 80):
                c = sx * (80 - 6 * math.sin(z / 80.0 * math.pi))
                w = 6 + 1.5 * (z % 7 < 2)
                m.box(c - w, -4, z, c + w, 4, z + 1, "umbra_violet" if z % 7 < 2 else "umbra_black")
        else:
            KI.round_box(m, x0, -5, 6, x1, 5, 76, s["body"])
            m.box(x0 + 3, -6, 10, x1 - 3, -4, 72, s["dark"])
            for z in range(12, 72, 6):
                m.box(x0 + 4, -5.9, z, x1 - 4, -4, z + 2, s["dim"])
        vox(m, sx * 80, -5.5, 74, "lamp_red")
        m.ellipsoid((sx * 80, 0, 82), (5, 5, 6), s["trim"])
        vox(m, sx * 80, 0, 88, "lamp_amber")
    for z in range(62, 84):                                  # the span, a shallow arch
        X, Y = K.xy(m)
        lo = 62 + 9 * (1 - (X / 76.0) ** 2)
        m.g[(np.abs(X) < 76) & (np.abs(Y) < 5) & (z >= lo) & (z < 83), z] = M[s["body"]]
    KI.shell_paint(m, 82, 83, s["trim"])
    m.box(-46, -6.5, 71, 46, -4, 83, "dark")                   # its board: arrows and a berth bar
    for x in range(-40, 41, 10):
        for k in range(4):
            for sx in (-1, 1):
                vox(m, x + sx * k + 0.5, -6, 74 + k, "lamp_amber")
    if st == "clan":
        for x in (-60, 60):
            m.box(x - 7, -6, 36, x + 7, -4, 68, "banner")
            m.box(x - 3, -6.9, 48, x + 3, -4, 56, "ochre")
        line3(m, (-60, -4, 60), (60, -4, 60), "steel2")
    elif st in ("white", "gilt"):
        for x in (-70, -64, -57, 57, 64, 70):
            vine(m, x, -4, rnd.randint(34, 50), 68, rnd, st)
    elif st == "":
        X, Y = K.xy(m)
        K.hazard(m, (np.abs(X) > 70) & (np.abs(Y) > 4))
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
    elif v == 3:                                             # blank plate: pipes, a vent, a cable tray
        m.box(-8, -1.9, 2, 8, 3, 29, s["body"])
        for z in (9, 22):
            m.box(-8, -2, z, 8, -1, z + 1, s["dark"])
        m.box(-6, -3, 0, -4, -1, 31, "copper" if st != "hive" else "umbra_violet")
        m.box(-3, -3, 0, -1.5, -1, 31, "pipe" if st != "hive" else "red_dark")
        m.box(1, -2.9, 12, 7, -1, 20, s["dark"])
        for z in range(13, 20, 2):
            m.box(1.5, -3, z, 6.5, -2, z + 1, s["trim"])
        m.box(4, -2.9, 25, 6, -2, 27, s["glow"])
    elif v == 4:                                             # an arcade: tall lit glass, an awning
        m.box(-7, -1, 1, 7, 0, 21, s["dark"])
        m.box(-6, -1, 2, 6, 0, 20, warm)
        for x in (-3, 0, 3):
            m.box(x - 0.5, -1, 2, x + 0.5, 0, 20, s["trim"])
        m.box(-6, -1, 9, 6, 0, 10, s["trim"])
        for z in range(4):
            m.box(-8, -3 + z * 0.6, 21 + z, 8, 0, 22 + z, {"": "opt_yellow2", "white": "teal2", "clan": "banner", "hive": "red_dark", "gilt": "corv_gold2"}.get(st, "teal2"))
        m.box(-8, -3, 21, 8, -2, 22, s["trim"])
        for x, h in ((-5, 7), (2, 8), (4, 6)):               # who is in there
            m.box(x, -1, 2, x + 2, 0, 2 + h, "dark")
    elif v == 5:                                             # a sign two rooms high (one tile of it)
        m.box(-7, -3, 3, 7, -1, 28, "dark")
        KI.face_paint(m, -7, 7, 3, 4, s["trim"])
        KI.face_paint(m, -7, 7, 27, 28, s["trim"])
        rnd = random.Random(name_seed(st) + 31)
        hot = {"": "lamp_amber", "white": "cyan", "clan": "furnace", "hive": "red_glow", "gilt": "corv_gold"}.get(st, "cyan")
        for x in (-5, -1, 3):                                # a word nobody can read from here
            for z in (7, 12, 17, 22):
                if rnd.random() < 0.8:
                    m.box(x, -3, z, x + 2 + rnd.randint(0, 1), -2, z + rnd.randint(1, 3), hot if rnd.random() < 0.75 else s["dim"])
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
    m = V.Model(16, 16, 15)
    rnd = random.Random(name_seed(st) + v * 7)
    m.box(-8, -8, 0, 8, 8, 2, s["slab"][0] if st != "white" else "rock3")
    X, Y = K.xy(m)
    m.g[(np.floor(X) % 16 == 0) | (np.floor(Y) % 16 == 0), 1] = M[s["joint"]]
    if v == 1:                                               # an air plant
        KI.round_box(m, -7, -6, 2, 7, 6, 9, s["body"])
        KI.shell_paint(m, 3, 7, s["dark"])
        KI.disc_slab(m, 0, 0, 5, 8, 10, s["trim"])
        KI.disc_slab(m, 0, 0, 4, 9, 10, "dark")
        m.box(-4, -0.5, 9, 4, 0.5, 10, "steel")
        m.box(-0.5, -4, 9, 0.5, 4, 10, "steel")
    elif v == 2:                                             # a roof garden (or a heap)
        KI.round_box(m, -7, -5, 2, 7, 6, 5, s["body"], r=0)
        for _ in range(6):
            bush(m, rnd.uniform(-5, 5), rnd.uniform(-3, 4), 5, 3.4, rnd, LEAVES if st not in ("clan", "hive") else (s["body"], s["trim"], s["dim"]))
    elif v == 3:                                             # a skylight
        m.box(-6, -5, 2, 6, 6, 5, s["trim"])
        m.box(-5, -4, 4, 5, 5, 5, s["dim"])
        m.box(-0.5, -4, 4, 0.5, 5, 6, s["trim"])
    elif v == 4:                                             # a water tank on legs
        for x in (-4, 4):
            for y in (-4, 4):
                m.box(x - 0.6, y - 0.6, 2, x + 0.6, y + 0.6, 6, "steel")
        KI.disc_slab(m, 0, 0, 6.6, 5, 13, s["trim"] if st != "white" else "copper")
        KI.disc_slab(m, 0, 0, 6.8, 8, 9, "steel2")
        KI.disc_slab(m, 0, 0, 4, 13, 14, s["dark"])
    return KR.finish(m, seed=v, dapple=0.14, light=0.35)


def build_parapet(st):
    """The edge of a roof, a tile long; it stands on the roof's south side."""
    s = STYLES[st]
    m = V.Model(16, 4, 7)
    m.box(-8, -2, 0, 8, 1, 6, s["body"])
    m.box(-8, -2, 5, 8, 2, 7, s["trim"])
    vox(m, -7.5, -1.5, 3, s["dim"])
    return KR.finish(m, seed=3, dapple=0.1, light=0.35)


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
    """Two cars and a bellows: a person comes up to its window sills. Hollow,
    with a floor and seats, so the game can cut the roof away (voxel.gd cut)
    while you are aboard. Its four doorways are open holes; the leaves are
    vx_sm_tramdoor, hung outside and slid along the car (stations/carriage.gd
    knows where the doorways, the floor and the sills are)."""
    s = STYLES[st]
    m = V.Model(156, 38, 46)
    paint = {"": "opt_yellow", "white": "ivory", "clan": "olive", "hive": "red", "gilt": "teal2"}[st]
    X, Y = K.xy(m)
    ax, ay = np.abs(X), np.abs(Y)
    m.box(-70, -12, 1, 70, 12, 5, "dark")
    for x in (-56, -22, 22, 56):                             # bogies
        for y in (-12, 12):
            m.box(x - 8, y - 2, 1, x + 8, y + 2, 4, "gunmetal2")
    for z in range(5, 39):
        nose = 76 - (0 if z < 14 else (z - 14) * 0.7)
        w = 17 if z < 33 else 17 - (z - 32) * 0.9
        body = (ax < nose) & (ay < w) & (ax + ay * 0.7 < nose + 6)
        m.g[body, z] = M[paint if z < 19 or z > 31 else "glass"]
        m.g[body & (ax < 4), z] = M["dark" if int(z) % 2 else "gunmetal"]
    KI.shell_paint(m, 5, 7, s["dark"])
    KI.shell_paint(m, 11, 12, s["dim"])
    KI.shell_paint(m, 17, 18, s["trim"])
    KI.shell_paint(m, 32, 33, s["trim"])
    for sx in (-1, 1):
        for k in range(5):                                   # lit windows, heads in some of them
            x = sx * (12 + k * 12)
            for y in (-16.5, 16.5):
                m.box(x - 4.5, y - 0.5, 20, x + 4.5, y + 0.5, 30, "window_dim")
                if (k + (sx > 0)) % 2:
                    m.box(x - 1.5, y - 0.5, 20, x + 1.5, y + 0.5, 25, "dark")
            m.box(x - 6.5, -17, 19, x - 5, 17, 32, paint)
    # inside: a floor, a cab wall at each end, benches along the sides, poles
    room = (ax < 60) & (ay < 15)
    m.g[room, 6:33] = 0
    m.g[room, 5] = M["wood_warm2" if st in ("", "gilt") else "rock2" if st == "white" else s["dark"]]
    m.g[room & (np.mod(np.floor(X), 12) == 0), 5] = M[s["joint"]]
    m.g[(ax < 62) & (ax >= 60) & (ay < 15), 6:33] = M[s["trim"]]
    for sx in (-1, 1):
        m.g[(np.abs(X - sx * 36) < 9) & (ay < 15) & (ay > 13), 5] = M["opt_yellow"]
        for x0, x1 in ((10, 26), (46, 59)):
            for y in (-1, 1):
                a, b = sorted((sx * x0, sx * x1))
                m.box(a, min(y * 15, y * 10), 6, b, max(y * 15, y * 10), 10, s["dark"])
                m.box(a, min(y * 15, y * 10), 10, b, max(y * 15, y * 10), 11, "fabric_oat2" if st == "white" else "war_red2" if st == "clan" else "teal2")
                m.box(a, min(y * 15, y * 13.5), 11, b, max(y * 15, y * 13.5), 17, "fabric_oat2" if st == "white" else "war_red2" if st == "clan" else "teal2")
        for x in (24, 48):
            m.box(sx * x - 0.5, -0.5, 6, sx * x + 0.5, 0.5, 33, "brass")
    for sx in (-1, 1):
        for y in (-16.5, 16.5):                              # a doorway to a car on each side, its frame
            m.box(sx * 36 - 9, y - 1.5, 5, sx * 36 + 9, y + 1.5, 33, s["dark"])
            m.box(sx * 36 - 8, y - 2.5, 6, sx * 36 + 8, y + 2.5, 32, 0)
            m.box(sx * 36 - 8, y - 0.5, 5, sx * 36 + 8, y + 0.5, 6, "opt_yellow")
        KI.round_box(m, sx * 40 - 14, -9, 38, sx * 40 + 14, 9, 42, "steel2")
        for q in range(-10, 11, 4):
            m.box(sx * 40 + q, -7, 41, sx * 40 + q + 1.4, 7, 42, "dark")
        m.box(sx * 14 - 4, -6, 38, sx * 14 + 4, 6, 41, s["dark"])
    line3(m, (-6, 0, 38), (4, 0, 45), "brass", r=0.9)
    m.box(2, -8, 44, 5, 8, 46, "brass")
    for y in (-9, 9):
        m.box(73, y - 2.4, 9, 77, y + 2.4, 13, "lamp_white")
        m.box(-77, y - 2.4, 9, -73, y + 2.4, 13, "lamp_red")
    if st == "clan":
        for x in (-62, 62):
            m.box(x - 3, -17, 19, x + 3, -15, 31, "opt_iron")
            m.box(x - 3, 15, 19, x + 3, 17, 31, "opt_iron")
    return KR.finish(m, seed=6, dapple=0.1, light=0.4)


def build_tramdoor(st):
    """One leaf of a tram's door: frame, tall lit window, a lit edge."""
    s = STYLES[st]
    m = V.Model(10, 4, 28)
    m.box(-4.5, -1, 0, 4.5, 1, 27, s["trim"])
    m.box(-4.5, -1, 0, 4.5, 1, 2, s["dark"])
    for y in (-0.5, 0.5):
        m.box(-3, y - 0.5, 8, 3, y + 0.5, 24, "window")
        m.box(-3, y - 0.5, 15, 3, y + 0.5, 16, s["dark"])
        m.box(-4.5, y - 0.5, 2, -3.5, y + 0.5, 27, s["dim"])
    return m


BED = 21                                                     # half the width of the track's bed


def build_rail(st):
    """A tile of tram track let into the paving: a kerb each side, grooved
    rails, a lit strip down the middle. Laid closer than a tile in a bend."""
    s = STYLES[st]
    m = V.Model(16, 44, 3)
    m.box(-8, -BED, 0, 8, BED, 1, s["dark"])
    for y in (-1, 1):
        m.box(-8, y * (BED - 1.5) - 1.5, 0, 8, y * (BED - 1.5) + 1.5, 2, s["slab"][0])
        m.box(-8, y * 9 - 2, 1, 8, y * 9 + 2, 2, "gunmetal2")
        m.box(-8, y * 9 - 1, 1, 8, y * 9 + 1, 2, "steel")
        m.box(-8, y * 9 - 0.5 - y, 1, 8, y * 9 + 0.5 - y, 2, "dark")
    m.box(-3, -1, 0, 3, 1, 2, s["dim"])
    return m


def build_railend(st):
    """Where a track stops: the bed closes in a round kerb, and a sprung
    buffer with red lamps stands across the rails. Its track is to -x."""
    s = STYLES[st]
    m = V.Model(44, 46, 22)
    X, Y = K.xy(m)
    r = np.hypot(np.maximum(X + 1, 0), Y)
    on = (X > -22) & (np.abs(Y) < BED) & (r < BED)
    m.g[on, 0:1] = M[s["dark"]]
    m.g[on & ((np.abs(Y) > BED - 3) | (r > BED - 3)), 0:2] = M[s["slab"][0]]
    KI.stripes(m, on & (X > 6) & (r < BED - 3), "hazard", "hazard_k", z=0)
    for y in (-1, 1):
        m.box(-22, y * 9 - 2, 1, 2, y * 9 + 2, 2, "gunmetal2")
        m.box(-22, y * 9 - 1, 1, 2, y * 9 + 1, 2, "steel")
        line3(m, (10, y * 9, 1), (1, y * 9, 11), "steel2", r=1.2)
        m.box(-6, y * 8 - 2.5, 7, -3, y * 8 + 2.5, 12, "dark")
        m.box(-3, y * 8 - 1.5, 8, 0, y * 8 + 1.5, 11, "steel")
    KI.round_box(m, 0, -15, 5, 5, 15, 15, s["body"], r=0)
    m.box(0, -15, 9, 5, 15, 10, s["trim"])
    KI.stripes(m, K.rect_mask(m, 0, -15, 5, 15), "hazard", "hazard_k")
    for y in (-12, 12):
        m.box(1, y - 1.5, 15, 4, y + 1.5, 19, "gunmetal2")
        m.box(0, y - 1, 16, 5, y + 1, 18, "lamp_red")
    return m


def build_stop(st, end):
    """A tile of tram platform, the track to +y: paving, studs along the edge,
    a lit line. The end tiles have a corner cut off and a kerb."""
    s = STYLES[st]
    m = V.Model(16, 26, 4)
    m.box(-8, -13, 0, 8, 13, 2, s["slab"][0])
    for x in (-8, 0):
        m.box(x, -11, 1, x + 0.6, 8, 2, s["joint"])
    m.box(-8, -2, 1, 8, -1, 2, s["joint"])
    m.box(-8, -13, 0, 8, -11, 3, s["trim"])
    m.box(-8, 8, 0, 8, 11, 2, "opt_yellow")
    X, Y = K.xy(m)
    m.g[(np.mod(np.floor(X), 2) == 0) & (np.floor(Y) == 9), 2] = M["opt_yellow"]
    m.box(-8, 11, 0, 8, 12, 2, s["glow"])
    m.box(-8, 12, 0, 8, 13, 2, s["dark"])
    if end:                                                  # 1 the east end, -1 the west
        m.box(min(end * 6, end * 8), -13, 0, max(end * 6, end * 8), 13, 3, s["trim"])
        m.g[end * X + np.abs(Y) > 17, :] = 0
    return m


def build_stoppost(st):
    """The stop's sign: a slim post with the line's round mark, both faces."""
    s = STYLES[st]
    m = V.Model(22, 8, 58)
    KI.round_box(m, -5, -3, 0, 5, 3, 3, s["dark"], r=0)
    m.box(-1.5, -1.5, 3, 1.5, 1.5, 40, s["body"])
    m.box(-1.5, -1.5, 14, 1.5, 1.5, 15, s["glow"])
    KI.round_box(m, -9, -2, 38, 9, 2, 56, s["dark"], r=0)
    for y in (-2.5, 2.5):
        for i in range(-8, 8):
            for z in range(39, 55):
                d = math.hypot(i + 0.5, z + 0.5 - 47)
                if d < 7.5:
                    m.box(i, y - 0.5, z, i + 1, y + 0.5, z + 1, "steel2" if d > 5.7 or abs(z + 0.5 - 47) < 1.2 and d < 4.5 else "corv_navy2" if st == "white" else s["dim"])
    m.box(-10, -3, 56, 10, 3, 57, s["trim"])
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
    m = V.Model(34, 48, 150)
    KI.round_box(m, -15, -23, 0, 15, 23, 13, "opt_yellow2")
    for y in (-17, 0, 17):
        m.cylinder((-16, y, 5), 5, 32, "x", "dark")
        m.cylinder((-16.5, y, 5), 2, 33, "x", "steel")
    K.hazard(m, K.ring_of_rect(m, -15, -23, 15, 23))
    for z in range(13, 138):
        t = (z - 13) / 125.0
        for sy in (-1, 1):
            c = sy * (18 - 8 * t)
            m.box(-8, c - 4, z, 8, c + 4, z + 1, "opt_yellow" if (z // 16) % 4 else "opt_iron")
            if z % 16 == 0:
                m.box(-8, c - 4, z, 8, c + 4, z + 1, "gunmetal")
    for z in range(20, 128, 22):
        line3(m, (0, -16, z), (0, 13, z + 20), "opt_iron", r=1.6)
        line3(m, (0, 16, z), (0, -13, z + 20), "opt_iron", r=1.6)
        m.box(-5, -16, z, 5, 16, z + 2.5, "opt_iron")
    KI.round_box(m, -15, -17, 134, 15, 17, 146, "opt_iron")
    for z in range(14, 134, 3):                              # a ladder a person can climb
        m.box(-12, -23, z, -5, -21, z + 1, "steel")
    KI.round_box(m, -2, -23, 108, 12, -11, 128, "opt_yellow2")
    m.box(-1, -23.9, 113, 11, -22, 124, "window_dim")
    vox(m, 0, 0, 146, "lamp_red")
    return KR.finish(m, seed=7, dapple=0.2, light=0.35, livery=0.1)


def build_girder():
    m = V.Model(118, 22, 34)
    for y in (-8.5, 8.5):
        for z in (1, 27):
            m.box(-59, y - 2.5, z, 59, y + 2.5, z + 5, "opt_yellow")
        for k in range(5):
            x = -59 + k * 23.6
            line3(m, (x, y, 5), (x + 11.8, y, 27), "opt_iron", r=1.6)
            line3(m, (x + 11.8, y, 27), (x + 23.6, y, 5), "opt_iron", r=1.6)
    m.box(-59, -7, 27, 59, 7, 29, "gunmetal")
    for x in range(-56, 58, 5):
        m.box(x, -7, 28, x + 1, 7, 29, "gunmetal2")
    for x in range(-52, 58, 26):
        m.box(x - 3, -11, 0, x + 3, -8, 3, "lamp_amber")
    for x in (-40, 40):
        m.box(x - 10, -11, 9, x + 10, -10, 22, "hazard_k")
        KI.disc_xz(m, x, 15.5, 4.6, -11, -10, "opt_yellow")
    return KR.finish(m, seed=8, dapple=0.2, light=0.35, livery=0.1)


def build_hoist():
    m = V.Model(34, 30, 70)
    KI.round_box(m, -15, -13, 54, 15, 13, 68, "opt_iron")
    m.box(-9, -14, 57, 9, -12, 65, "window_dim")
    for x in (-6, 6):
        for z in range(22, 54):
            m.box(x - 1 + (z % 4 < 2), -1, z, x + 1 + (z % 4 < 2), 1, z + 1, "steel" if z % 4 < 2 else "steel2")
    KI.round_box(m, -10, -6, 14, 10, 6, 23, "opt_yellow", r=0)
    m.box(-10, -6.5, 17, 10, -5, 19, "hazard_k")
    KI.ring_xz(m, 0, 7, 4, 7.4, -2.5, 2.5, "steel")
    m.box(-9, -3, 7, -3, 3, 12, "empty")
    m.box(-1, -14.9, 53, 1, -12, 55, "lamp_red")
    return KR.finish(m, seed=9, dapple=0.15, light=0.4)


def build_scaffold():
    m = V.Model(64, 22, 104)
    for x in (-30, -10, 10, 30):
        for y in (-9, 9):
            m.box(x - 1, y - 1, 0, x + 1, y + 1, 102, "steel")
    for z in (32, 64, 96):                                   # a lift is a person's height and a bit
        m.box(-31, -10, z, 31, 10, z + 2, "ter_path")
        for x in range(-30, 31, 5):
            m.box(x, -10, z + 1, x + 0.9, 10, z + 1.9, "bark")
        if z < 90:
            for q in (9, 14):
                m.box(-31, -10, z + q, 31, -9, z + q + 1, "steel2")
    for k, z in enumerate((0, 33, 65)):
        x0 = -29 if k % 2 else 11
        line3(m, (x0, -9, z), (x0 + 18, -9, z + 30), "steel2", r=0.8)
        line3(m, (-x0 - 18, 9, z), (-x0, 9, z + 30), "steel2", r=0.8)
        for q in range(0, 31, 3):                            # ladders
            m.box(-3, 7, z + q, 3, 8, z + q + 1, "ochre")
        for x in (-3, 3):
            m.box(x - 0.6, 7, z, x + 0.6, 8, z + 32, "ochre")
    KI.round_box(m, 14, -6, 34, 25, 4, 44, "opt_yellow2")
    KI.round_box(m, -26, -5, 66, -15, 5, 74, "war_red2")
    KI.disc_slab(m, -4, 1, 4, 66, 77, "blue2")
    for x, z in ((-20, 84), (20, 52), (-20, 20)):
        m.box(x - 2, -11, z, x + 2, -9, z + 3, "lamp_amber")
    m.box(6, -11, 38, 22, -10, 62, "fabric_oat")             # dust sheets
    m.box(-28, -11, 70, -16, -10, 92, "fabric_rust")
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


def build_arch(st):
    """One ring of the tube, over both its tracks: slim enough to see the train
    pass under it, a thread of light along its edge."""
    s = STYLES[st]
    m = V.Model(9, 110, 64)
    for y in (-1, 1):
        KI.round_box(m, -4, y * 51 - 3.5, 0, 4, y * 51 + 3.5, 5, s["slab"][0], r=1)
        m.box(-3, y * 51 - 2.5, 5, 3, y * 51 + 2.5, 6, s["trim"])
    n = 260
    for i in range(n + 1):
        a = math.pi * i / n
        c, q = math.cos(a), math.sin(a)
        y = 50.5 * math.copysign(abs(c) ** 0.62, c)
        z = 3 + 56 * abs(q) ** 0.62
        m.box(-2, y - 1.5, z - 1.5, 2, y + 1.5, z + 1.5, s["body"])
        if i % 40 > 3:
            m.box(-1, y - 0.5, z + 1.5, 1, y + 0.5, z + 2.5, s["glow"])
    for i in range(-2, 3):
        m.box(-3, i * 17 - 2, 56, 3, i * 17 + 2, 58, s["trim"])
    return m


def build_loop():
    """A piece of the tube as space sees it: white ribs over glass, lit inside."""
    m = V.Model(20, 14, 9)
    m.box(-10, -7, 0, 10, 7, 2, "ivory2")
    m.box(-10, -6, 2, 10, 6, 3, "teal_glow_dim")
    for y in (-1, 1):
        m.box(-10, y * 6 - 1, 2, 10, y * 6 + 1, 5, "ivory")
        m.box(-10, y * 6 - 0.5, 5, 10, y * 6 + 0.5, 6, "gold2")
    for x in (-9, 0):
        for y, z in ((-5, 5), (-3, 7), (0, 8), (3, 7), (5, 5)):
            m.box(x, y - 2, z - 1, x + 2, y + 2, z, "ivory")
    return m


def build_train():
    """One car of its trains, from space."""
    m = V.Model(18, 7, 7)
    m.box(-9, -3, 0, 9, 3, 5, "ivory")
    m.box(-8, -2, 5, 8, 2, 6, "ivory2")
    m.box(-8, -3, 2, 8, 3, 4, "gold2")
    for x in range(-7, 8, 4):
        m.box(x, -3, 2, x + 2, 3, 4, "lamp_amber")
    m.box(-6, -1, 6, 6, 1, 7, "lamp_white")
    return m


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
    F = 1.75
    m = V.Model(204, 182, 118)
    x, y, z = (q / F for q in m._grid())
    b = Big(m, F)
    b.slab(0, 4, 40, 0, 3, "gunmetal2")
    b.slab(0, 4, 40, 3, 4, "steel2", r0=38)
    b.slab(0, 4, 34, 3, 5, "gunmetal", r0=30)       # its turning ring
    m.cylinder((0, 4 * F, 3 * F), 24 * F, 9 * F, "z", "opt_iron", r2=17 * F)
    m.cylinder((0, 4 * F, 12 * F), 13 * F, 12 * F, "z", "gunmetal", r2=10 * F)
    for k in range(10):
        a = k * math.tau / 10
        b.box(math.cos(a) * 21 - 2, 4 + math.sin(a) * 21 - 2, 3, math.cos(a) * 21 + 2, 4 + math.sin(a) * 21 + 2, 9, "opt_yellow2")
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
    m.fill(face & ((np.abs(((a * 24 / math.tau) % 1) - 0.5) * r * math.tau / 24 < 0.4) | (np.abs(r % 8 - 4) < 0.3)), "steel")
    m.fill(face & (r > R - 2.4), "war_red2")
    m.fill(face & (r < 7), "gunmetal")
    m.fill(face & (np.abs(r - 9) < 1), "cyan_dim")
    f = c + n * 36.0                                         # the horn on its three struts
    for k in range(3):
        aa = k * math.tau / 3 + 0.5
        q = c + (u * math.cos(aa) + w * math.sin(aa)) * 34 + n * (34 * 34 / 130.0)
        b.line(tuple(q), tuple(f), "steel", r=0.9)
    b.ball(tuple(f), (4.5, 4.5, 4.5), "opt_iron")
    b.ball(tuple(f - n * 4), (2.4, 2.4, 2.4), "cyan")
    for sx in (-1, 1):                                       # yoke
        b.line((sx * 14, 6, 14), (sx * 17, 17, 34), "opt_yellow", r=2.6)
    b.box(-34, -30, 4, -22, -22, 12, "gunmetal")             # control cabin by the steps
    b.box(-33, -31, 7, -23, -29, 11, "window_dim")
    b.box(-35, -31, 12, -21, -21, 13, "steel2")
    b.box(20, -30, 4, 30, -24, 9, "opt_iron")
    b.box(21, -31, 6, 29, -29, 8, "lamp_green_dim")
    for k in range(9):                                       # the way up to the mount
        b.box(-6, -34 + k * 1.6, 3 + k, 6, -32 + k * 1.6, 4 + k, "steel2")
    for sx in (-1, 1):
        for q in range(4):
            m.box(sx * 11 - 0.6, (-34 + q * 4.2) * F, (4 + q * 2.6) * F, sx * 11 + 0.6, (-34 + q * 4.2) * F + 1.2, (4 + q * 2.6) * F + 14, "opt_yellow2")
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
    F = 1.8
    m = V.Model(84, 84, 94)
    b = Big(m, F)
    rnd = random.Random(70 + v)
    b.slab(0, 0, 22, 0, 4, "umbra_black2")
    for zz in range(int(4 * F), int(44 * F)):
        z = zz / F
        t = (z - 4) / 40.0
        r = 14 + 6 * math.sin(t * math.pi * (0.9 if v else 0.75) + 0.2) + (1.2 if z % 8 < 2 else 0)
        KI.disc_slab(m, 0, 0, r * F, zz, zz + 1, "umbra_violet" if z % 8 < 1.4 else "umbra_black")
    b.slab(0, 0, 12.5, 40, 46, 0)
    glow, dim = ("red_glow", "red_glow_dim") if v == 0 else ("green_glow", "green_glow_dim")
    b.slab(0, 0, 12.5, 38, 41, dim)
    for _ in range(14):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0, 11)
        b.ball((math.cos(a) * r, math.sin(a) * r, 41), (2.2, 2, 1.8), dim if rnd.random() < 0.7 else glow)
    X, Y = K.xy(m)
    for zz in range(int(12 * F), int(34 * F)):                                  # a slot that shows the brew
        z = zz / F
        occ = m.g[:, :, zz] != 0
        skin = occ & ~K.erode(occ, 2)
        w = 5 * math.sin((z - 11) / 23.0 * math.pi)
        m.g[skin & (Y < 0) & (np.abs(X) < w * F), zz] = M[dim]
    for k in range(6):
        a = k * math.tau / 6 + 0.3
        b.line((math.cos(a) * 21, math.sin(a) * 21, 2), (math.cos(a) * 17, math.sin(a) * 17, 44), "red_dark", r=1.6)
    for z in range(3, 44, 2):                                # rungs up the side
        b.box(13, -21, z, 17, -20, z + 0.6, "umbra_violet")
    for sx in (-1, 1):
        b.line((sx * 20, -6, 4), (sx * 21, -8, 26), "red2", r=1.4)
        b.line((sx * 21, -8, 26), (sx * 12, -10, 42), "red2", r=1.4)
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
    F = 1.8
    m = V.Model(72, 40, 102)
    b = Big(m, F)
    b.slab(-10, 0, 9.5, 0, 4, "umbra_black2")
    for zz in range(int(3 * F), int(54 * F)):
        z = zz / F
        t = z / 53.0
        x = -12 + 26 * t ** 2.2 - 3 * math.sin(t * math.pi)
        w = 6.5 - 4 * t + (1 if z % 7 < 1.6 else 0)
        m.box((x - w) * F, -w * 0.8 * F, zz, (x + w) * F, w * 0.8 * F, zz + 1, "umbra_violet" if z % 7 < 1.6 else "umbra_black")
        if 4 <= z % 7 < 5.2:
            m.box((x - 1.5) * F, -w * 0.8 * F - 0.9, zz, (x + 1.5) * F, -w * 0.8 * F + 0.6, zz + 1, "red_glow_dim")
    b.ball((14, 0, 52), (4, 4, 3), "red2")
    m.box(17 * F, -1, 50 * F, 18 * F, 1, 52 * F, "red_glow")
    return KR.finish(m, seed=22, dapple=0.15, light=0.35)


MODELS = {}
for _st in STYLES:
    _x = "_" + _st if _st else ""
    for _n, _b in (("core", build_core), ("gate", build_gate), ("tram", build_tram), ("tramdoor", build_tramdoor), ("rail", build_rail),
                   ("railend", build_railend), ("stop", lambda s: build_stop(s, 0)), ("stopend", lambda s: build_stop(s, 1)), ("stopendw", lambda s: build_stop(s, -1)),
                   ("stoppost", build_stoppost), ("arch", build_arch)):
        MODELS["vx_sm_%s%s" % (_n, _x)] = lambda s=_st, b=_b: b(s)
    for _v in range(6):
        MODELS["vx_sm_house%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_house(s, v)
    MODELS["vx_sm_parapet%s" % _x] = lambda s=_st: build_parapet(s)
    for _v in range(5):
        MODELS["vx_sm_roof%s%s" % ("_v%d" % (_v + 1) if _v else "", _x)] = lambda s=_st, v=_v: build_roof(s, v)
for _n, _b in (("pit", build_pit), ("block", build_block), ("leg", build_leg), ("girder", build_girder), ("hoist", build_hoist),
               ("scaffold", build_scaffold), ("rib", build_rib), ("pane", build_pane), ("loop", build_loop), ("train", build_train), ("pond", build_pond), ("dish", build_dish),
               ("claw", build_claw), ("clamp", build_clamp)):
    MODELS["vx_sm_" + _n] = _b
for _n, _b, _c in (("bed", build_bed, 4), ("lawn", build_lawn, 3), ("scrap", build_scrap, 2), ("vat", build_vat, 2), ("eggs", build_eggs, 2)):
    for _v in range(_c):
        MODELS["vx_sm_%s%s" % (_n, "_v%d" % (_v + 1) if _v else "")] = lambda b=_b, v=_v: b(v)


def strips(m, name, ends, fast):
    """Too wide for one texture (16384 texels, w x layers): cut from west to
    east into equal strips that stand side by side (station_deck.gd add_big)."""
    base, _, look = name[len("vx_sm_"):].partition("_")
    w = m.sx // len(ends)
    for i, e in enumerate(ends):
        q = V.Model(w, m.sy, m.sz)
        q.g[:] = m.g[i * w:(i + 1) * w]
        q.extra.update(m.extra)
        n = "vx_sm_%s_%s%s" % (base, e, "_" + look if look else "")
        man = q.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (q.sx, q.sy, q.sz), "img", man["w"], man["h"])


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_sm_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        if not n.startswith(("vx_sm_roof", "vx_sm_house", "vx_sm_pit", "vx_sm_rail", "vx_sm_stop", "vx_sm_block", "vx_sm_lawn", "vx_sm_parapet")):
            m.extra["true_shade"] = True                     # arms, crowns and arches: light passes under them
        if n.startswith(("vx_sm_core", "vx_sm_dish")):
            strips(m, n, "lmr" if "core" in n else "lr", fast)
            continue
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
