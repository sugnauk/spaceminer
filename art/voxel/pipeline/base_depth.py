"""Galaxy at Large: DEPTH kit for bases and hangars (vx_bd_*). What gives the
home base, the hangars and your outposts height and layers, on top of the
station halls' terraces and channels (depth.py): the hub's dais, arches you
walk under, roof beams with hanging lamps, bay trusses and pillars, the hull
that drops away below the walls, and an outpost's pipe racks, masts and tanks.
Placed by godot/src/stations/deck_depth.gd and planets/claim_depth.gd.

Run from the repo root:
    python3 art/voxel/pipeline/base_depth.py [names...] [--fast]

A floor tile is 16 x 16 voxels, x = east, +y voxel = NORTH, z = up; the camera
sees top and SOUTH (-y) faces. Tall models keep one empty layer on top.

| Model | Size | What |
|---|---|---|
| vx_bd_dais | 102x102x6 | the round dais under the hub's holo table |
| vx_bd_arch | 74x9x46 | a white portal over a four-tile passage |
| vx_bd_beam | 158x9x50 | timber roof beam on two posts, three lamps hung from it |
| vx_bd_pilaster | 12x7x34 | wall rib with a light slot |
| vx_bd_skirt, _v2.._v4 | 16x7x42 | the hull below a south wall |
| vx_bd_pillar | 18x18x64 | hangar column |
| vx_bd_truss, _v2, _v3 | 32x9x14 | bay truss: plain, with a lamp, with looped cable |
| vx_bd_hoist | 26x20x40 | crane trolley with its hook block |
| vx_bd_curb | 16x4x5 | lit coaming along a bay's trench |
| vx_bd_rack, _v2 | 48x12x26 | outpost pipe rack on legs |
| vx_bd_mast | 16x16x58 | outpost floodlight mast |
| vx_bd_tanks | 40x22x24 | outpost storage tanks |
| vx_bd_berm, _v2 | 46x18x16 | rock and spoil heaped at the plot's edge |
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

line3 = KL.line3
vox = K.vox


# ============================================================ the home base


def dais():
    m = V.Model(102, 102, 6)
    KI.disc_slab(m, 0, 0, 50, 0, 2, "rock4")
    KI.disc_slab(m, 0, 0, 50, 1, 2, "ivory2", r0=48.6)
    KI.disc_slab(m, 0, 0, 46.4, 2, 3, "cyan_dim")            # the light under the top step
    KI.disc_slab(m, 0, 0, 45.4, 2, 3, "rock3")
    KI.disc_slab(m, 0, 0, 47, 3, 4, "ivory2")
    KI.disc_slab(m, 0, 0, 47, 3, 4, "gold2", r0=45.6)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    for r0, r1, n, mat in ((33, 45, 24, "rock4"), (20, 32, 16, "ore_grey")):
        ring = (r > r0) & (r < r1)
        m.g[ring & (np.floor((a + math.pi) / math.tau * n) % 2 == 0), 3] = V.M[mat]
    for rr in (32.5, 45.3):
        m.g[np.abs(r - rr) < 0.55, 3] = V.M["rock2"]
    m.g[np.abs(r - 38.5) < 0.6, 3] = V.M["cyan_dim"]
    return m


def arch():
    m = V.Model(74, 9, 46)
    for s in (-1, 1):
        x0 = 34 * s - 3
        m.box(x0, -4, 0, x0 + 6, 4, 4, "rock3")
        m.box(x0 + 0.5, -3, 4, x0 + 5.5, 3, 40, "ivory2")
        m.box(x0 + 2, -4, 6, x0 + 4, -3, 34, "window_dim")   # light slot
        for z in (12, 24):
            m.box(x0, -4, z, x0 + 6, 4, z + 2, "rock4")
        line3(m, (31.0 * s, 0, 32), (23.0 * s, 0, 39), "ivory2", r=1.7)
    m.box(-37, -3, 38, 37, 3, 43, "ivory2")
    m.box(-37, -4, 41, 37, 4, 44, "ivory")
    m.paint_top(K.ring_of_rect(m, -37, -4, 37, 4), "gold2")
    m.paint_top(K.rect_mask(m, -30, -1, 30, 1), "rock3")
    KI.face_cells(m, -28, 28, 39, 40, "window_dim", j=1)
    for x in range(-24, 25, 12):                             # downlights
        m.box(x - 1.5, -2, 36, x + 1.5, 2, 38, "gunmetal")
        m.box(x - 0.5, -2, 36, x + 0.5, -1, 37, "lamp_amber")
    rnd = random.Random(5)
    for x in (-33, 33):                                      # a trailing plant on each shoulder
        for k in range(16):
            z = 40 - k
            for _ in range(2):
                vox(m, x + rnd.uniform(-2.4, 2.4) * (1 - k / 20), -3.6, z, rnd.choice(("leaf1", "leaf2", "leaf3")))
    return m


def beam():
    m = V.Model(158, 9, 50)
    for s in (-1, 1):
        x0 = 76 * s - 2.5
        m.box(x0, -3, 0, x0 + 5, 3, 44, "wood_warm2")
        m.box(x0 - 0.5, -4, 0, x0 + 5.5, 4, 3, "bark2")
        line3(m, (74.0 * s, 0, 31), (62.0 * s, 0, 42), "bark", r=1.5)
    m.box(-79, -3, 42, 79, 3, 48, "wood_warm2")
    X, Y = K.xy(m)
    m.paint_top((np.abs(Y) < 3) & (np.sin(X * 0.21) + np.sin(X * 0.07 + Y) > 0.7), "wood_warm")
    KI.face_paint(m, -79, 79, 42, 43, "bark")
    for x in (-60, -20, 20, 60):
        m.box(x - 1, -4, 41, x + 1, 4, 49, "brass")
    for i, x in enumerate((-40, 0, 40)):                     # lamps on cords
        z = (29, 25, 29)[i]
        m.box(x, 0, z, x + 1, 1, 42, "bark2")
        m.ellipsoid((x + 0.5, 0.5, z), (4.2, 4.0, 3.4), "fabric_oat")
        m.box(x - 2, -2, z - 3, x + 3, 3, z - 2, "lamp_amber")
    return KR.finish(m, seed=4, dapple=0.1, light=0.3)


def pilaster():
    m = V.Model(12, 7, 34)
    m.box(-5, -2, 0, 5, 3, 4, "rock3")
    m.box(-4, -1, 4, 4, 3, 30, "ivory2")
    m.box(-1, -2, 6, 1, -1, 27, "window_dim")
    m.box(-3, -2, 5, -2, -1, 28, "gold2")
    m.box(2, -2, 5, 3, -1, 28, "gold2")
    m.box(-6, -3, 29, 6, 3, 32, "ivory")
    m.paint_top(K.ring_of_rect(m, -6, -3, 6, 3), "gold2")
    return m


def skirt(v):
    """The hull under a south wall: a lip, a deck's worth of plating, then
    ribs and tanks fading out below."""
    m = V.Model(16, 7, 42)
    m.box(-8, 0, 0, 8, 3, 41, "gunmetal2")
    m.box(-8, -3, 36, 8, 3, 41, "gunmetal")
    KI.face_paint(m, -8, 8, 37, 38, "window_dim", depth=1)
    m.box(-8, -1, 17, 8, 0, 34, "opt_iron")
    KI.face_paint(m, -8, 8, 25, 26, "gunmetal2")
    m.box(-8, -2, 14, 8, 0, 17, "steel2")
    if v == 0:
        m.box(-8, -2, 17, -6, 0, 36, "steel2")
        KI.face_paint(m, 0, 1, 18, 34, "gunmetal2")
    elif v == 1:                                             # two cabins' windows
        for x in (-6, 1):
            m.box(x, -2, 27, x + 5, 0, 33, "gunmetal")
            m.box(x + 1, -2, 28, x + 4, -1, 32, "window_dim")
            vox(m, x + 2.5, -1.5, 30, "window")
    elif v == 2:                                             # pipes down the side
        for x, mat in ((-4, "copper"), (0, "pipe"), (4, "steel2")):
            m.cylinder((x, -1.5, 3), 1.5, 32, "z", mat)
        m.box(-6, -3, 22, 6, 0, 24, "gunmetal")
        m.box(-6, -3, 9, 6, 0, 11, "gunmetal")
    else:                                                    # a vent
        m.box(-6, -2, 19, 6, 0, 33, "gunmetal")
        for z in range(21, 32, 2):
            KI.face_paint(m, -5, 5, z, z + 1, "ember")
    for x in (-6, 2):                                        # lower ribs
        m.box(x, -2, 0, x + 3, 0, 14, "gunmetal")
    if v in (0, 3):
        m.cylinder((-8, -1.5, 6), 2.4, 16, "x", "opt_iron")
    vox(m, 6.5, -2.5, 15, "lamp_red_dim" if v % 2 else "cyan_dim")
    return KR.finish(m, seed=v + 11, dapple=0.15, light=0.25)


# ============================================================== the hangars


def pillar():
    m = V.Model(18, 18, 64)
    KI.round_box(m, -9, -9, 0, 9, 9, 4, "gunmetal", r=1)
    K.hazard(m, K.ring_of_rect(m, -8, -8, 8, 8))
    m.box(-6, -6, 4, 6, 6, 8, "gunmetal2")
    m.box(-6, -5, 8, -3, 5, 60, "opt_iron")                  # an H section
    m.box(3, -5, 8, 6, 5, 60, "opt_iron")
    m.box(-3, -1, 8, 3, 1, 60, "gunmetal2")
    for z in range(10, 56, 7):                               # lacing in the web
        line3(m, (-3, -2, z), (3, -2, z + 6), "steel2")
    for x in (-6, 5):
        m.box(x, -6, 8, x + 1, -5, 60, "steel2")
    m.box(-7, -7, 20, 7, 6, 23, "orange2")
    m.box(-4, -7, 26, 4, -5, 37, "gunmetal")                 # the bay's panel
    m.box(-3, -8, 28, 3, -7, 35, "cyan_dim")
    vox(m, -3.5, -6.5, 26, "lamp_green")
    m.cylinder((7.3, 2, 4), 1.3, 54, "z", "copper")
    for z in (14, 32, 48):
        m.box(5, 0, z, 9, 4, z + 1, "steel2")
    KI.round_box(m, -8, -8, 56, 8, 8, 62, "gunmetal", r=1)
    KI.face_cells(m, -6, 6, 58, 60, "lamp_amber", j=1)
    m.paint_top(K.ring_of_rect(m, -7, -7, 7, 7), "steel2")
    return KR.finish(m, seed=21, dapple=0.15, light=0.35)


def truss(v):
    m = V.Model(32, 9, 14)
    for y in (-4, 2):
        m.box(-16, y, 11, 16, y + 2, 13, "steel2")
        m.box(-16, y, 4, 16, y + 2, 6, "opt_iron")
    for k in range(4):
        x = -16 + k * 8
        line3(m, (x, -3, 6), (x + 4, -3, 11), "steel2")
        line3(m, (x + 4, -3, 11), (x + 7.5, -3, 6), "steel2")
        m.box(x, -2, 11, x + 1, 2, 12, "steel2")
    if v == 1:                                               # a work light
        m.box(-7, -3, 1, 7, 3, 4, "gunmetal")
        KI.face_cells(m, -6, 6, 1, 3, "lamp_amber")
        m.box(-6, -2, 0, 6, 2, 1, "lamp_amber")
    elif v == 2:                                             # cable in loops
        for x0, mat, d in ((-13, "orange2", 3.5), (-3, "dark", 4.5), (6, "copper", 3.0)):
            p = None
            for k in range(9):
                x = x0 + k
                q = (x, -4, 5 - d * math.sin(k / 8 * math.pi))
                if p:
                    line3(m, p, q, mat)
                p = q
    return m


def hoist():
    m = V.Model(26, 20, 40)
    m.box(-12, -8, 33, 12, 8, 38, "opt_yellow2")
    K.hazard(m, K.ring_of_rect(m, -12, -8, 12, 8))
    m.box(-5, -5, 37, 5, 5, 39, "gunmetal")
    for x in (-10, 7):
        m.box(x, -9, 31, x + 3, 9, 35, "gunmetal2")
    m.cylinder((-6, 0, 31), 3.4, 12, "x", "steel2")          # the drum
    for x in (-2, 1):
        m.box(x, -1, 14, x + 1, 0, 30, "steel")
    m.box(-4, -3, 8, 4, 3, 14, "opt_yellow2")
    m.box(-4, -3, 10, 4, 3, 12, "hazard_k")
    KI.ring_xz(m, 0, 4, 1.8, 3.8, -1, 1, "steel2")
    vox(m, -9.5, -7.5, 38, "lamp_amber")
    vox(m, 9.5, -7.5, 38, "lamp_amber")
    return m


def curb():
    m = V.Model(16, 4, 5)
    m.box(-8, -2, 0, 8, 2, 4, "gunmetal")
    KI.face_cells(m, -7, 7, 1, 2, "window_dim")
    X, _ = K.xy(m)
    m.paint_top(np.floor((X + 8) / 4) % 2 == 0, "hazard")
    m.paint_top(np.floor((X + 8) / 4) % 2 == 1, "hazard_k")
    return m


# ============================================================= the outposts


def rack(v):
    m = V.Model(48, 12, 26)
    for x in (-20, 19):
        for y in (-5, 4):
            m.box(x, y, 0, x + 2, y + 2, 21, "opt_iron")
        m.box(x, -5, 13, x + 2, 6, 15, "steel2")
        m.box(x - 1, -6, 0, x + 3, 6, 1, "gunmetal")
        line3(m, (x + 1, -4, 2), (x + 1, 4, 12), "steel2")
    m.box(-24, -5, 20, 24, 6, 21, "opt_iron")
    runs = ((-3, 23, 1.9, "white2"), (1.5, 23, 1.5, "copper"), (4.6, 22.5, 1.1, "orange2")) if v == 0 \
        else ((-2.6, 23, 2.3, "teal2"), (3, 23, 2.0, "steel2"))
    for y, z, r, mat in runs:
        m.cylinder((-24, y, z), r, 48, "x", mat)
        for x in (-14, 6):
            m.cylinder((x, y, z), r + 0.8, 1.5, "x", "gunmetal")
    m.cylinder((-24, 0, 16), 1.4, 48, "x", "rusty")
    if v:                                                    # a valve and a cabinet
        KI.ring_xz(m, 4, 16, 1.6, 3.2, -5, -4, "red")
        m.box(-12, -4, 0, -3, 2, 11, "olive")
        m.box(-11, -5, 6, -8, -4, 9, "green_glow_dim")
    return KR.finish(m, seed=v + 31, dapple=0.18, light=0.35)


def mast():
    m = V.Model(16, 16, 58)
    KI.round_box(m, -7, -7, 0, 7, 7, 4, "ter_conc2", r=1)
    K.hazard(m, K.ring_of_rect(m, -5, -5, 5, 5))
    for x in (-3, 2):
        for y in (-3, 2):
            m.box(x, y, 4, x + 1, y + 1, 50, "steel2")
    for k, z in enumerate(range(5, 48, 6)):
        s = 1 if k % 2 else -1
        line3(m, (-2.5 * s, -2.5, z), (2.5 * s, -2.5, z + 6), "opt_iron")
        m.box(-3, -3, z, 3, 3, z + 1, "opt_iron")
    m.box(-8, -4, 49, 8, 4, 51, "gunmetal")
    for x in (-7, -2, 3):
        m.box(x, -6, 50, x + 4, -2, 55, "gunmetal2")
        m.box(x + 1, -7, 51, x + 3, -6, 54, "lamp_amber")
    vox(m, 0.5, 0.5, 55, "lamp_red")
    return m


def tanks():
    m = V.Model(40, 22, 24)
    m.box(-20, -11, 0, 20, 11, 2, "ter_conc2")
    K.hazard(m, K.ring_of_rect(m, -20, -11, 20, 11))
    for i, x in enumerate((-12, 1)):
        m.cylinder((x, 1, 2), 6.3, 16, "z", "white2" if i else "ochre2")
        m.ellipsoid((x, 1, 18), (6.3, 6.3, 3.4), "white2" if i else "ochre2")
        for z in (5, 14):
            m.cylinder((x, 1, z), 6.9, 1.4, "z", "gunmetal")
        m.box(x - 1, -8, 2, x + 2, -5, 20, "steel2")
    line3(m, (-12, -7, 5), (12, -8, 5), "copper", r=1.0)
    m.box(10, -6, 2, 18, 6, 12, "opt_iron")
    m.box(11, -7, 6, 17, -6, 10, "dark")
    m.box(12, -7, 7, 14, -6, 9, "green_glow_dim")
    m.cylinder((14, 0, 12), 2.4, 3, "z", "gunmetal2")
    return KR.finish(m, seed=7, dapple=0.2, light=0.35)


def berm(v):
    m = V.Model(46, 18, 16)
    rnd = random.Random(60 + v)
    for _ in range(9):
        x = rnd.uniform(-17, 17)
        h = rnd.uniform(5, 13) * (1 - abs(x) / 34)
        m.ellipsoid((x, rnd.uniform(-2, 3), 0), (rnd.uniform(4, 8), rnd.uniform(4, 6), h), rnd.choice(("rock2", "rock3", "rock3", "rock4")))
    return KR.finish(m, seed=v + 3, dapple=0.35, light=0.45, nick=0.04)


def drafting():
    """The ship editor's table: a dark glass top ruled like drafting paper
    between two projector rails, on a pedestal, with a key deck in front."""
    m = V.Model(74, 40, 20)
    m.box(-22, -8, 0, 22, 10, 7, "steel2")
    m.box(-18, -9, 2, 18, -8, 5, "dark")
    m.box(-32, -12, 7, 32, 14, 9, "gunmetal2")
    m.box(-30, -10, 9, 30, 12, 10, "dark")
    for x in range(-28, 30, 7):
        m.box(x, -10, 9, x + 1, 12, 10, "teal_glow_dim")
    for y in range(-7, 12, 6):
        m.box(-30, y, 9, 30, y + 1, 10, "teal_glow_dim")
    for x in (-34, 31):
        m.box(x, -12, 5, x + 3, 14, 12, "steel2")
        m.box(x + 1, -9, 12, x + 2, 11, 13, "teal_glow_dim")
    m.box(-16, -17, 6, 16, -12, 8, "steel2")
    for x in range(-14, 14, 4):
        m.box(x, -16, 8, x + 2, -14, 9, "red_glow_dim" if x % 3 == 0 else "teal_glow_dim")
    return KR.finish(m, seed=11, dapple=0.15, light=0.3)


MODELS = {"vx_bd_drafting": drafting, "vx_bd_dais": dais, "vx_bd_arch": arch, "vx_bd_beam": beam, "vx_bd_pilaster": pilaster, "vx_bd_pillar": pillar,
          "vx_bd_hoist": hoist, "vx_bd_curb": curb, "vx_bd_mast": mast, "vx_bd_tanks": tanks}
for _v in range(4):
    MODELS["vx_bd_skirt" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: skirt(v)
for _v in range(3):
    MODELS["vx_bd_truss" + ("_v%d" % (_v + 1) if _v else "")] = lambda v=_v: truss(v)
for _v in range(2):
    MODELS["vx_bd_rack" + ("_v2" if _v else "")] = lambda v=_v: rack(v)
    MODELS["vx_bd_berm" + ("_v2" if _v else "")] = lambda v=_v: berm(v)


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    names = [n for n in MODELS if not want or n in want or any(n.startswith("vx_bd_" + a) for a in want)]
    if not names:
        sys.exit("unknown model (choose from %s)" % ", ".join(MODELS))
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
