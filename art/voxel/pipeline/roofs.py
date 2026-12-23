"""Over the city: the roofs of a capital's housing blocks and the top floor of
a maker's tower (godot/src/planets/high_place.gd, rooftops.gd, after_hours.gd).

Run from the repo root:
    python3 art/voxel/pipeline/roofs.py [names...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. Fine voxels (finer.py).

| Model | What |
|---|---|
| vx_rf_tar, _pave, _metal, _v2.. | roof floors: felt with patches, slabs, standing seam |
| vx_rf_marble, _parquet, _carpet | floors of the tower's top storey |
| vx_rf_face_<a..c>, _v2, _v3 | one tile of a housing block's street wall, four storeys |
| vx_rf_para_<n,s,w>, _neon | a roof's edge |
| vx_rf_plank, _v2, _end | gangplanks two tiles wide and what holds them |
| vx_rf_tread | half a tile of a fire stair, two tiles wide |
| vx_rf_tower, _lamp | water tower with a lookout's deck, its searchlight |
| vx_rf_hut | the head of a lift, on a roof |
| vx_rf_streetlift | the same lift down in the street |
| vx_rf_mast, _cut | a jammer on its mast, and sawn off |
| vx_rf_post, _car | cable car: its post and wheel, the car |
| vx_rf_pad | landing marks on a roof |
| vx_rf_solar, _dish, _garden, _washing, _tarp, _tank, _coop, _skylight | what stands on roofs |
| vx_rf_wall_<home,works>, _low | thick inner walls, cut low where they would hide a floor |
| vx_rf_glass, _low, _side | window walls |
| vx_rf_safe, _open | the penthouse's prize |
| vx_rf_drawing | the design office's prize: a drawing table |
| vx_rf_rope | the way up through a skylight |
| vx_rf_shutter | a door shut by the alarm |
| vx_rf_sculpt_<0,1> | art worth stealing |
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as V  # noqa: E402

MODELS = {}


def model(name):
    def put(fn):
        MODELS["vx_rf_" + name] = fn
        return fn
    return put


def grid(m):
    """The model's coordinates, full size, so a mask may name one axis only."""
    return np.broadcast_arrays(*m._grid())


def cyl(m, c, r, length, axis, mat, **kw):
    """A cylinder round its own middle."""
    c = list(c)
    c["xyz".index(axis)] -= length / 2.0
    return m.cylinder(tuple(c), r, length, axis, mat, **kw)


def flat(sx=16, sy=16, h=3):
    m = V.Model(sx, sy, h)
    m.soft = False
    return m


# ------------------------------------------------------------------- floors


def tar(k):
    """Roofing felt laid in strips, with patches, a puddle or a drain."""
    m = flat()
    X, Y, Z = grid(m)
    rnd = random.Random(k * 7 + 1)
    m.fill(Z < 1, "floor2")
    m.fill((Z > 0.5) & (Z < 1) & (np.abs(np.mod(Y + 8, 8)) < 0.5), "floor")
    n = V.noise3(m.g.shape, 9, 50 + k)
    m.fill((Z < 1) & (Z > 0.5) & (n > 0.7), "floor3")
    if k == 1:
        m.block(-4, -5, 0.5, 5, 3, 1.5, "gunmetal2", 1)
        for x in (-3, 0, 3):
            m.box(x, -5, 1, x + 0.5, 3, 1.5, "floor3")
    if k == 2:
        m.fill((Z < 1) & (Z > 0.4) & ((X / 6.5) ** 2 + ((Y + 1) / 4.2) ** 2 + (n - 0.5) * 1.2 < 0.9), "liq_puddle")
    if k == 3:
        cyl(m, (0, 0, 0.7), 3, 1.4, "z", "steel2")
        for a in (-1.5, 0, 1.5):
            m.box(a - 0.3, -2, 1, a + 0.3, 2, 1.5, "dark")
    for _ in range(3 if k else 0):
        m.dot(rnd.uniform(-7, 7), rnd.uniform(-7, 7), 1, rnd.choice(("grime", "steel2", "ter_moss")), 0.7)
    return m


def pave(k):
    """Slabs on pads, gravel or moss in the joints."""
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 0.6, "ter_basalt")
    rnd = random.Random(90 + k)
    for i in (-8, 0):
        for j in (-8, 0):
            t = rnd.choice(("hdeck2", "hdeck2", "floor3", "deck2"))
            if k == 1 and i == 0 and j == 0:
                continue
            m.block(i + 0.4, j + 0.4, 0, i + 7.6, j + 7.6, 1, t, 0.8)
    if k == 1:
        for _ in range(26):
            m.dot(rnd.uniform(0.6, 7.4), rnd.uniform(0.6, 7.4), 0.8, rnd.choice(("ter_moss", "leaf2", "leaf3", "ter_flower")), rnd.uniform(0.5, 1.1))
    if k == 2:
        m.bar((-6, -7, 1), (-1, -2, 1), 0.35, "dark")
        m.bar((-3, -4, 1), (-6, -2, 1), 0.3, "dark")
    return m


def metal(k):
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "deck2")
    for x in (-8, -2.7, 2.7):
        m.box(x, -8, 1, x + 0.6, 8, 1.6, "steel2")
    for y in (-6, 6):
        for x in (-5.4, 0, 5.4):
            m.dot(x, y, 1, "steel", 0.5)
    if k == 1:
        n = V.noise3(m.g.shape, 7, 9)
        m.fill((Z < 1) & (Z > 0.4) & (n > 0.6), "rusty")
    return m


for _k in range(4):
    model("tar" + ("" if _k == 0 else "_v%d" % (_k + 1)))(lambda k=_k: tar(k))
for _k in range(3):
    model("pave" + ("" if _k == 0 else "_v%d" % (_k + 1)))(lambda k=_k: pave(k))
for _k in range(2):
    model("metal" + ("" if _k == 0 else "_v%d" % (_k + 1)))(lambda k=_k: metal(k))


def stone(k, dark=False):
    """Polished stone: big calm slabs, a hairline joint, now and then a vein."""
    m = flat()
    X, Y, Z = grid(m)
    a, joint, vein = ("umbra_black", "gunmetal2", "steel2") if dark else ("ivory2", "steel2", "corv_gold2")
    m.fill(Z < 1, a)
    top = (Z < 1) & (Z > 0.4)
    if k == 1:                       # a vein that starts and ends inside the slab
        w = Y - X * 0.7 + 1.6 * np.sin(X * 0.55)
        m.fill(top & (np.abs(w) < 0.42) & (np.abs(X) < 5.5), vein)
        m.fill(top & (np.abs(Y + 2 - X * 0.2) < 0.3) & (X > -1) & (X < 4), vein)
    if k == 2:                       # an inlaid stud where four slabs meet
        m.box(-8, -8, 0.5, -5.6, -5.6, 1, "cyan_dim" if dark else "corv_gold2")
    m.box(-8, -8, 0.5, 8, -7.7, 1, joint)
    m.box(-8, -8, 0.5, -7.7, 8, 1, joint)
    return m


for _k in range(3):
    _v = "" if _k == 0 else "_v%d" % (_k + 1)
    model("marble" + _v)(lambda k=_k: stone(k))
    model("basalt" + _v)(lambda k=_k: stone(k, True))


@model("parquet")
def parquet():
    m = flat()
    rnd = random.Random(5)
    for i in range(4):
        for j in range(4):
            for q in range(4):
                c = rnd.choice(("wood_warm", "wood_warm2", "wood_warm2"))
                x, y = -8 + i * 4, -8 + j * 4
                if (i + j) % 2:
                    m.box(x, y + q, 0, x + 3.9, y + q + 0.9, 1, c)
                else:
                    m.box(x + q, y, 0, x + q + 0.9, y + 3.9, 1, c)
    X, Y, Z = grid(m)
    m.fill((Z < 0.5) & (m.g == 0), "bark2")
    return m


@model("carpet")
def carpet():
    m = flat()
    X, Y, Z = grid(m)
    m.fill(Z < 1, "corv_navy")
    d = np.abs(np.mod(X, 8) - 4) + np.abs(np.mod(Y, 8) - 4)
    m.fill((Z > 0.4) & (Z < 1) & (np.abs(d - 3) < 0.4), "corv_navy2")
    m.fill((Z > 0.4) & (Z < 1) & (d < 0.7), "corv_gold2")
    return m


# ------------------------------------------------------------ street walls

WALLS = {"a": ("umbra_black", "gunmetal2", "steel2", "neon_cyan"), "b": ("ter_basalt", "rusty", "copper", "neon_amber"), "c": ("st_slate", "st_ash", "corv_gold2", "neon_pink")}
LIT = ("window_dim", "window_dim", "cyan_dim", "neon_amber2", "neon_pink2")


def face(look, k):
    """Four storeys straight down: windows, sills, pipes, a balcony, a sign."""
    H = 56
    m = V.Model(16, 9, H)
    wall, two, trim, neon = WALLS[look]
    rnd = random.Random(ord(look) * 31 + k)
    m.box(-8, 0, 0, 8, 4.5, H, wall)
    for f in range(4):
        z = f * 14
        m.box(-8, -0.6, z + 12.6, 8, 0.5, z + 14, two)
        for x in (-6.6, 1.4):
            lit = rnd.random() < 0.55
            c = rnd.choice(LIT) if lit else "glass"
            m.box(x - 0.6, -0.4, z + 2.4, x + 5.8, 0.5, z + 11, trim)
            m.box(x, -0.5, z + 3, x + 5.2, 0.9, z + 10.4, 0)
            m.box(x, 0.9, z + 3, x + 5.2, 1.5, z + 10.4, c)
            m.box(x + 2.4, 0.4, z + 3, x + 2.9, 0.9, z + 10.4, trim)
            r = rnd.random()
            if lit and r < 0.4:                                   # someone at the window, or a blind
                m.box(x + 0.5, 0.6, z + 3, x + 2, 0.9, z + 7, "dark")
                m.dot(x + 1.2, 0.8, z + 7.4, "dark", 0.8)
            elif r < 0.6:
                m.box(x, 0.5, z + 7.4, x + 5.2, 0.9, z + 10.4, rnd.choice(("fabric_oat2", "fabric_rust", "fabric_sage")))
            elif r < 0.8:                                         # a balcony and its pots
                m.box(x - 1, -3.6, z + 1.8, x + 6.2, 0, z + 2.5, two)
                for q in np.arange(-0.8, 6.2, 1.1):
                    m.bar((x + q, -3.3, z + 2.5), (x + q, -3.3, z + 6), 0.28, trim)
                m.bar((x - 0.8, -3.3, z + 6), (x + 6, -3.3, z + 6), 0.42, trim)
                for q in range(4):
                    m.dot(x + 0.6 + q * 1.3, -2, z + 3.4, rnd.choice(("leaf1", "leaf3", "leaf2")), 1.0)
            elif r < 0.9:
                m.block(x, -2.8, z + 0.6, x + 4.4, 0, z + 3.6, "steel2", 0.5)
                cyl(m, (x + 2.2, -2.8, z + 2.1), 1.2, 0.5, "y", "dark")
    x = rnd.choice((-0.6, 7.2))
    m.bar((x, -0.5, 0), (x, -0.5, H), 0.6, "pipe")
    if k == 1:                                                   # a tall sign on its bracket
        m.box(-2.2, -4, 18, 1.6, -2.6, 44, "dark")
        for q in range(5):
            m.box(-1.4, -4.4, 20 + q * 4.6, 0.8, -4, 23 + q * 4.6, neon)
        m.box(-0.8, -2.6, 24, 0, 0, 25, "steel2")
        m.box(-0.8, -2.6, 38, 0, 0, 39, "steel2")
    if k == 2:
        m.box(-8, -0.9, 27.5, 8, -0.3, 28.2, neon)
    m.soft = False
    return m


for _l in WALLS:
    for _k in range(3):
        model("face_" + _l + ("" if _k == 0 else "_v%d" % (_k + 1)))(lambda l=_l, k=_k: face(l, k))


# -------------------------------------------------------------- roof edges


def para(side, neon):
    """The low wall round a roof: rendered block under a metal coping."""
    if side == "w":
        m = V.Model(4, 16, 9)
        m.box(-1.4, -8, 0, 1.4, 8, 6, "gunmetal2")
        m.box(-1.9, -8, 6, 1.9, 8, 7, "steel2")
        for y in (-4, 4):
            m.box(-1.6, y - 0.4, 0, 1.6, y + 0.4, 6, "gunmetal")
        if neon:
            m.box(-0.4, -8, 7, 0.4, 8, 7.5, neon)
    else:
        m = V.Model(16, 4, 9)
        h = 6 if side == "n" else 4.5
        m.box(-8, -1.4, 0, 8, 1.4, h, "gunmetal2")
        m.box(-8, -1.9, h, 8, 1.9, h + 1, "steel2")
        for x in (-4, 4):
            m.box(x - 0.4, -1.7, 0, x + 0.4, 1.7, h, "gunmetal")
        m.box(-1.5, -1.6, 0.5, 1.5, -1.3, 1.6, "dark")
        if neon:
            m.box(-8, -2.0, h - 1.4, 8, -1.6, h - 0.7, neon)
    m.soft = False
    return m


for _s in ("n", "s", "w"):
    model("para_" + _s)(lambda s=_s: para(s, None))
    for _c in ("cyan", "pink", "amber"):
        model("para_%s_%s" % (_s, _c))(lambda s=_s, c=_c: para(s, "neon_" + c))


def plank(k=0):
    """Scaffold boards two tiles wide lashed over poles, a rope either side."""
    m = V.Model(16, 34, 12)
    rnd = random.Random(3 + k)
    for y in (-11, 0, 11):
        m.bar((-8, y, 0.6), (8, y, 0.6), 0.6, "steel2")
    x = -8.0
    while x < 8:
        w = rnd.uniform(2.2, 3.1)
        c = rnd.choice(("wood_warm", "wood_warm2", "wood_warm2", "bark"))
        m.box(x, -14 + rnd.uniform(-0.8, 0.8), 1, min(8, x + w - 0.3), 14 + rnd.uniform(-0.8, 0.8), 1.8, c)
        x += w
    for y in (-14.6, 14.6):
        m.bar((-8, y, 1), (-8, y, 9), 0.5, "steel2")
        m.sag((-8, y, 8.6), (8, y, 8.6), 1.6, 0.4, "fabric_oat2")
    m.box(-1, -14, 1.8, 0.2, 14, 2.1, "ter_paint")
    m.soft = False
    m.extra["true_shade"] = True
    return m


model("plank")(lambda: plank())
model("plank_v2")(lambda: plank(4))


@model("plank_end")
def plank_end():
    """What is left on the edge once a plank is kicked away."""
    m = V.Model(12, 34, 8)
    m.block(-3, -14.5, 0, 0, 14.5, 2, "steel2", 0.4)
    for y in (-13, 13):
        m.bar((-1.5, y, 2), (-1.5, y, 6), 0.6, "steel2")
        m.sag((-1.5, y, 5.6), (4.5, y + 0.6, 1), 1, 0.4, "fabric_oat2")
    m.block(0, -2, 0.6, 5, 0.6, 1.4, "wood_warm2", 0.4)
    return m


@model("tread")
def tread():
    """Half a tile of iron stair, two tiles wide: open grates between stringers."""
    m = V.Model(36, 9, 14)
    for q in (0, 1):
        y = -4 + q * 4
        for i in np.arange(-15, 15, 1.0):
            m.box(i, y, 0.6 + q * 1.5, i + 0.55, y + 3.6, 1.2 + q * 1.5, "steel2")
        m.box(-15.4, y, 0.4 + q * 1.5, 15.4, y + 0.7, 1.4 + q * 1.5, "ter_paint" if q == 0 else "steel")
    for x in (-16, 16):
        m.bar((x, -4, 0.6), (x, 4.4, 3.4), 0.8, "gunmetal2")
        m.bar((x, -4, 9.4), (x, 4.4, 12.4), 0.6, "steel")
        m.bar((x, 0, 2), (x, 0, 11), 0.4, "steel2")
    m.soft = False
    m.extra["true_shade"] = True
    return m


# ----------------------------------------------------------- what stands up


@model("tower")
def tower():
    """A water tower with a plank deck and a rail on its roof (z 34..)."""
    m = V.Model(38, 36, 46)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bar((sx * 12, sy * 11, 0), (sx * 10, sy * 9.4, 13), 1.0, "opt_iron")
            m.block(sx * 12 - 2, sy * 11 - 2, 0, sx * 12 + 2, sy * 11 + 2, 1.4, "gunmetal2", 0.5)
    for a, b in (((-12, -11, 1), (10, -9.4, 12)), ((12, -11, 1), (-10, -9.4, 12))):
        m.bar(a, b, 0.5, "steel2")
    m.fill((r < 13.6) & (Z > 12) & (Z < 14), "opt_iron2")
    ang = np.arctan2(Y, X)
    stave = np.mod(np.floor(ang / 0.17), 3)
    body = (r < 13) & (Z >= 14) & (Z < 32)
    m.fill(body, "wood_warm2")
    m.fill(body & (stave == 1), "bark")
    m.fill(body & (stave == 2) & (r > 12.4), "wood_warm")
    for z in (16, 22, 28):
        m.fill((r < 13.6) & (r > 12) & (Z > z) & (Z < z + 1), "steel2")
    m.fill((r < 16.6) & (Z >= 32) & (Z < 34), "bark2")
    m.fill((r < 16.6) & (Z >= 33.4) & (Z < 34) & (np.abs(np.mod(X, 3)) > 0.5), "wood_warm2")
    for i in range(14):
        a = i * np.pi / 7
        x, y = 15.6 * np.cos(a), 15.6 * np.sin(a)
        m.bar((x, y, 34), (x, y, 42), 0.45, "steel2")
        b = a + np.pi / 7
        for z in (38, 42):
            m.bar((x, y, z), (15.6 * np.cos(b), 15.6 * np.sin(b), z), 0.45, "steel")
    # its ladder, and the overflow pipe
    for x in (-2.4, 2.4):
        m.bar((x, -14.6, 0), (x, -14.6, 34), 0.5, "steel2")
    for z in np.arange(2, 34, 2.6):
        m.bar((-2.4, -14.6, z), (2.4, -14.6, z), 0.35, "steel")
    m.bar((9, -10, 15), (9, -11.5, 2), 0.9, "pipe")
    m.box(-7, -13.6, 23.4, -3.4, -12, 26.8, "stencil", only_solid=True)
    m.soft = False
    m.extra["true_shade"] = True
    return m


@model("lamp")
def lamp():
    """Searchlight head; it looks along +x."""
    m = V.Model(12, 12, 12)
    m.bar((0, 0, 0), (0, 0, 3), 0.8, "steel2")
    cyl(m, (0, 0, 6), 3.4, 7, "x", "opt_iron")
    cyl(m, (3.6, 0, 6), 3.9, 1.4, "x", "steel")
    cyl(m, (4.2, 0, 6), 2.9, 1, "x", "lamp_white")
    for x in (-2, 0, 2):
        cyl(m, (x, 0, 6), 3.7, 0.5, "x", "gunmetal2")
    return m


def hut(street):
    """A lift's head house: ribbed doors, a call lamp, a sign over them."""
    m = V.Model(46, 28, 42)
    wall, two = ("gunmetal2", "gunmetal") if not street else ("umbra_black", "steel2")
    m.block(-20, -8, 0, 20, 12, 32, wall, 1.5)
    for x in np.arange(-18, 19, 4.5):
        if abs(x) > 11:
            m.box(x - 0.6, -8.5, 2, x + 0.6, -7.8, 30, two)
    m.block(-21, -9, 32, 21, 13, 34, "steel2", 1.5)
    # the doors stand open a hand's breadth, lit from inside
    m.box(-11, -9.4, 0, 11, -8, 27, "steel2")
    m.box(-9, -9.6, 0, 9, -6, 25, 0)
    m.box(-9, -6.4, 0, 9, -5.8, 25, "window_dim")
    m.box(-9, -8.4, 0, -1, -7.2, 25, "steel")
    m.box(1, -8.4, 0, 9, -7.2, 25, "steel")
    for x in (-7, -5, -3, 3, 5, 7):
        m.box(x - 0.3, -8.7, 1, x + 0.3, -8.4, 24, "gunmetal")
    m.box(12.6, -8.8, 11, 15.4, -8, 17, "dark")
    m.dot(14, -8.9, 15.4, "lamp_green", 0.7)
    m.dot(14, -8.9, 12.8, "lamp_amber", 0.6)
    # the sign: an arrow up
    neon = "neon_cyan"
    m.box(-9, -10.4, 28, 9, -8.6, 39, "dark")
    m.box(-9, -10.8, 28, 9, -10.4, 28.8, neon)
    m.box(-9, -10.8, 38.2, 9, -10.4, 39, neon)
    X, Y, Z = grid(m)
    up = (np.abs(Y + 10.6) < 0.3)
    m.fill(up & (np.abs(X) < 0.9) & (Z > 30) & (Z < 34), neon)
    m.fill(up & (Z > 33) & (Z < 37) & (np.abs(X) < (37 - Z) * 0.95), neon)
    if not street:
        cyl(m, (13, 4, 36), 3.4, 4, "z", "steel2")
        cyl(m, (13, 4, 38.3), 2.4, 0.8, "z", "dark")
        m.block(-16, 0, 34, -6, 8, 39, "opt_iron", 1)
        m.bar((-11, 4, 39), (-11, 4, 41.5), 0.5, "steel")
    else:
        m.box(-22, -11, 0, 22, -8, 1, "steel2")
        for x in (-17, 17):
            m.bar((x, -9, 22), (x, -11, 24), 0.6, "steel2")
            m.dot(x, -11, 23.4, "lamp_amber", 1.2)
    return m


model("hut")(lambda: hut(False))
model("streetlift")(lambda: hut(True))


def mast(cut):
    """A lattice mast with the jammer's box and horns on it."""
    m = V.Model(26, 24, 76)
    m.block(-7, -6, 0, 7, 6, 2, "gunmetal", 1)
    top = 72 if not cut else 11
    n = 0
    for z in np.arange(2, top, 5.0):
        w0, w1 = 4.2 - z * 0.03, 4.2 - (z + 5) * 0.03
        zt = min(top, z + 5)
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            m.bar((sx * w0, sy * w0, z), (sx * w1, sy * w1, zt), 0.6, "neon_red2" if n % 4 == 3 else "steel2")
        s = 1 if n % 2 else -1
        m.bar((-s * w0, -w0, z), (s * w1, -w1, zt), 0.4, "steel")
        m.bar((-w0, -s * w0, z), (-w1, s * w1, zt), 0.4, "steel2")
        m.bar((w0, s * w0, z), (w1, -s * w1, zt), 0.4, "steel2")
        n += 1
    # the box at its foot, with a cable you can get at
    m.block(-6.4, -8.6, 2, 6.4, -4.4, 13, "opt_yellow2", 0.8)
    m.box(-5, -9, 4, 1, -8.4, 11, "dark")
    for q in range(3):
        m.box(-4.4, -9.2, 5 + q * 2, 0.4, -9, 5.8 + q * 2, "neon_red" if not cut else "gunmetal")
    m.dot(4, -8.8, 10, "red_glow" if not cut else "dark", 1.0)
    m.sag((5, -7, 13), (3.6, -3.6, 18 if not cut else 11), 1.5, 0.6, "dark")
    if cut:
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            m.dot(sx * 4, sy * 4, 11, "fire_orange", 0.9)
    else:
        for z, a in ((44, 1), (52, -1), (60, 1)):
            m.bar((0, 0, z), (a * 8, -2, z + 1), 0.7, "steel")
            cyl(m, (a * 9.5, -2, z + 1), 3.2, 1.6, "x", "gunmetal2")
            cyl(m, (a * 10.6, -2, z + 1), 2, 0.8, "x", "neon_red")
        m.dot(0, 0, 73, "red_glow", 1.5)
    m.soft = False
    m.extra["true_shade"] = True
    return m


model("mast")(lambda: mast(False))
model("mast_cut")(lambda: mast(True))


@model("post")
def post():
    """Cable car post: an A frame, its wheel on top, a plate to board from."""
    m = V.Model(36, 28, 56)
    m.block(-16, -12, 0, 16, 4, 1.4, "steel2", 1)
    for x in np.arange(-15, 15, 3):
        m.box(x, -12, 1, x + 1.2, -10.8, 1.8, "ter_paint")
    for s in (-1, 1):
        m.bar((s * 11, 8, 0), (s * 1.5, 6, 48), 1.2, "opt_iron")
    m.bar((-7.5, 7.4, 18), (7.5, 7.4, 18), 0.8, "steel2")
    m.bar((-4.6, 6.6, 33), (4.6, 6.6, 33), 0.7, "steel2")
    cyl(m, (0, 4, 48), 6, 2, "y", "gunmetal2")
    cyl(m, (0, 3, 48), 4.6, 1, "y", "ter_paint")
    cyl(m, (0, 2.4, 48), 1.4, 1.4, "y", "steel")
    m.block(9, -2, 1, 14, 3, 12, "opt_iron2", 0.6)
    m.dot(11.5, -2.2, 10, "lamp_green", 0.9)
    m.dot(11.5, -2.2, 7, "lamp_amber", 0.7)
    m.soft = False
    m.extra["true_shade"] = True
    return m


@model("car")
def car():
    """An open car hung from two wheels: a floor, a rail and a roof of canvas."""
    m = V.Model(34, 24, 52)
    m.block(-15, -10, 0, 15, 10, 1.6, "opt_iron2", 1.5)
    m.block(-15, -10, 1.6, 15, -8.8, 8, "neon_pink2", 0.5)
    m.block(-15, 8.8, 1.6, 15, 10, 8, "war_red2", 0.5)
    for x in (-13, 0, 13):
        m.box(x - 0.5, -10.3, 2.4, x + 0.5, -9.8, 7.2, "stencil")
    for s in (-1, 1):
        m.bar((s * 14, 9, 1), (s * 14, 9, 30), 0.7, "steel2")
        m.bar((s * 14, 9, 30), (s * 5, 3, 44), 0.8, "steel2")
        cyl(m, (s * 5, 3, 46), 2.6, 1.4, "y", "gunmetal2")
        m.bar((s * 14, -9.4, 8), (s * 14, 9.4, 8), 0.5, "steel")
    m.bar((-14, 9, 30), (14, 9, 30), 0.7, "steel2")
    m.bar((-5, 3, 44), (5, 3, 44), 0.8, "steel2")
    m.dot(0, 9, 29, "neon_pink", 1.1)
    m.soft = False
    m.extra["true_shade"] = True
    return m


@model("pad")
def pad():
    m = V.Model(112, 112, 3)
    X, Y, Z = grid(m)
    r = np.hypot(X, Y)
    m.fill((r < 55) & (Z < 1.4), "gunmetal2")
    m.fill((r < 55) & (r > 53) & (Z < 2), "steel2")
    m.fill((np.abs(r - 47) < 1.6) & (Z < 1.7), "ter_paint")
    a = np.mod(np.arctan2(Y, X), np.pi / 6)
    m.fill((np.abs(r - 50.4) < 1) & (np.abs(a - 0.26) < 0.05) & (Z < 2.2), "neon_red")
    for s in (-1, 1):
        m.box(s * 14 - 2.5, -17, 1, s * 14 + 2.5, 17, 1.7, "stencil")
    m.box(-14, -2.5, 1, 14, 2.5, 1.7, "stencil")
    m.soft = False
    return m


@model("solar")
def solar():
    m = V.Model(34, 22, 18)
    X, Y, Z = grid(m)
    top = 5 + (Y + 9) * 0.5
    m.fill((np.abs(X) < 15) & (np.abs(Y) < 9) & (np.abs(Z - top) < 0.9), "corv_navy")
    g = (np.abs(np.mod(X, 5) - 2.5) > 2.1) | (np.abs(np.mod(Y, 4.5) - 2.25) > 1.9)
    m.fill((np.abs(X) < 15) & (np.abs(Y) < 9) & (np.abs(Z - top) < 0.9) & g, "steel2")
    for x in (-12, 12):
        m.bar((x, -7, 0), (x, -7, 5), 0.7, "steel2")
        m.bar((x, 7, 0), (x, 7, 12.6), 0.7, "steel2")
    m.soft = False
    return m


@model("dish")
def dish():
    m = V.Model(28, 26, 32)
    X, Y, Z = grid(m)
    m.block(-6, -4, 0, 6, 6, 3, "gunmetal2", 1)
    m.bar((0, 1, 3), (0, 2, 15), 1.3, "steel2")
    ax = np.array([0.34, -0.62, 0.7])
    ax /= np.linalg.norm(ax)
    P = [X - 0, Y - 1, Z - 17]
    t = sum(p * a for p, a in zip(P, ax))
    d = np.sqrt(np.maximum(0, sum(p * p for p in P) - t * t))
    bowl = d * d / 22.0
    m.fill((d < 11.5) & (t > bowl - 0.9) & (t < bowl + 0.6), "white2")
    m.fill((d < 11.8) & (d > 11) & (t > bowl - 1.2) & (t < bowl + 0.9), "steel2")
    c = np.array([0, 1, 17.0])
    m.bar(tuple(c), tuple(c + ax * 10), 0.5, "steel")
    m.dot(*(c + ax * 10.5), "red_glow", 1.1)
    m.soft = False
    return m


@model("garden")
def garden():
    """Somebody's vegetables, in fish crates."""
    m = V.Model(36, 22, 20)
    rnd = random.Random(8)
    for i, (x, y) in enumerate(((-10, 4), (3, 4), (-9, -5), (6, -5))):
        w = 11 if i % 2 else 9
        m.block(x - w / 2 - 1, y - 3.6, 0, x + w / 2 + 1, y + 3.6, 4.4, ("wood_warm2", "neon_cyan2", "rusty", "wood_warm")[i], 0.6)
        m.box(x - w / 2, y - 2.8, 3.6, x + w / 2, y + 2.8, 4.8, "ter_soil")
        for _ in range(13):
            px, py = x + rnd.uniform(-w / 2, w / 2), y + rnd.uniform(-2.5, 2.5)
            h = rnd.uniform(2, 9 if i == 1 else 5)
            m.bar((px, py, 4), (px + rnd.uniform(-1, 1), py, 4.6 + h), 0.35, "leaf2")
            m.dot(px, py, 5 + h, rnd.choice(("leaf1", "leaf3", "leaf2")), rnd.uniform(0.9, 1.6))
            if i in (1, 3) and rnd.random() < 0.5:
                m.dot(px + 0.8, py - 0.8, 4.2 + h, ("red", "opt_yellow")[i // 2], 0.8)
    m.block(15, -6, 0, 17.6, -3.4, 4, "atlas_green", 0.8)
    m.bar((16, -6, 3), (14, -8, 4.4), 0.4, "atlas_green2")
    return m


@model("washing")
def washing():
    m = V.Model(62, 10, 34)
    for x in (-29, 29):
        m.bar((x, 0, 0), (x, 0, 30), 0.8, "steel2")
        m.block(x - 2, -2, 0, x + 2, 2, 1.4, "gunmetal2", 0.5)
        m.bar((x, -4, 28), (x, 4, 28), 0.5, "steel2")
    rnd = random.Random(4)
    for y in (-3, 3):
        m.sag((-29, y, 28), (29, y, 28), 3, 0.35, "fabric_oat2")
        x = -26.0
        while x < 22:
            w = rnd.uniform(4, 9)
            z = 28 - 3 * (1 - (x + w / 2) ** 2 / 841.0)
            h = rnd.uniform(7, 14)
            c = rnd.choice(("fabric_oat", "fabric_rust", "fabric_sage", "corv_navy", "white2", "red2", "ochre"))
            X, Y, Z = grid(m)
            wob = np.sin(X * 0.9 + x) * 0.5
            m.fill((X > x) & (X < x + w) & (np.abs(Y - y - wob) < 0.55) & (Z > z - h) & (Z < z), c)
            x += w + rnd.uniform(1, 3)
    m.soft = False
    m.extra["true_shade"] = True
    return m


@model("tarp")
def tarp():
    """A gang's shelter: a sheet over poles, crates and a stove under it."""
    m = V.Model(60, 42, 34)
    X, Y, Z = grid(m)
    z = 25 + 2.4 * np.cos(X * 0.11) + (Y + 18) * 0.12 - 1.6 * np.abs(np.sin(X * 0.21)) * (Y < -10)
    m.fill((np.abs(X) < 27) & (Y > 2) & (Y < 19) & (np.abs(Z - z) < 0.8), "fabric_rust")
    m.fill((np.abs(X) < 27) & (Y > 2) & (Y < 19) & (np.abs(Z - z) < 0.8) & (np.abs(np.mod(X, 13) - 6) < 1.6), "war_red2")
    for x in (-26, 26):
        for y in (3, 18):
            m.bar((x, y, 0), (x, y, 28), 0.8, "bark")
    m.block(-22, 8, 0, -11, 16, 8, "wood_warm2", 0.6)
    m.block(-20, 9, 8, -13, 15, 13, "gunmetal2", 0.6)
    m.block(8, 9, 0, 23, 17, 4.6, "fabric_sage", 1.4)
    m.block(8, 14.6, 4, 23, 17.4, 10, "fabric_sage", 1.2)
    cyl(m, (-2, 10, 3.6), 3.4, 7, "z", "rusty")
    cyl(m, (-2, 10, 7), 2.5, 0.8, "z", "fire_orange")
    m.block(1, -14, 0, 9, -8, 5, "ochre2", 0.5)
    m.block(-10, -15, 0, -4, -9, 4, "steel2", 0.5)
    m.dot(-7, -12, 5, "neon_cyan", 0.9)
    m.soft = False
    m.extra["true_shade"] = True
    return m


@model("tank")
def tank():
    m = V.Model(40, 20, 24)
    for s in (-1, 1):
        m.block(s * 11 - 2, -7, 0, s * 11 + 2, 7, 6, "gunmetal2", 0.5)
    cyl(m, (0, 0, 12), 8, 34, "x", "atlas_green2")
    for x in (-15, -5, 5, 15):
        cyl(m, (x, 0, 12), 8.4, 1, "x", "steel2")
    cyl(m, (0, 0, 21), 2, 3, "z", "steel")
    m.bar((12, -8, 9), (12, -8, 1), 0.7, "pipe")
    m.box(-3, -8.7, 10, 3, -7.8, 14, "ter_paint", only_solid=True)
    return m


@model("coop")
def coop():
    """Pigeon loft."""
    m = V.Model(34, 22, 28)
    m.block(-15, -6, 0, 15, 9, 20, "wood_warm2", 0.6)
    m.polygon([(-16, -8), (16, -8), (16, 10), (-16, 10)], 20, 21.6, "rusty")
    m.box(-13, -6.6, 7, 13, -4, 17, "dark")
    for x in np.arange(-13, 13.5, 1.7):
        m.bar((x, -6.6, 7), (x, -6.6, 17), 0.28, "steel2")
    rnd = random.Random(6)
    for x in (-10, -5, 1, 7, 11):
        m.dot(x, -5, 8.6, rnd.choice(("white2", "steel", "gunmetal")), 1.5)
        m.dot(x + 1, -5.6, 10.2, "steel", 0.8)
    for x in (-8, 9):
        m.dot(x, 1, 22.8, "steel", 1.4)
        m.dot(x + 1, 0.4, 24.3, "white2", 0.8)
    return m


@model("skylight")
def skylight():
    m = V.Model(50, 30, 12)
    X, Y, Z = grid(m)
    m.block(-23, -13, 0, 23, 13, 4, "steel2", 1)
    top = 4 + np.minimum((13 - np.abs(Y)) * 0.42, (23 - np.abs(X)) * 0.42)
    m.fill((np.abs(X) < 22) & (np.abs(Y) < 12) & (Z > 3) & (Z < top), "window_dim")
    n = V.noise3(m.g.shape, 8, 3)
    m.fill((np.abs(X) < 22) & (np.abs(Y) < 12) & (Z > top - 1) & (Z < top) & (Z > 3) & (n > 0.52), "copper")
    rib = (np.abs(np.mod(X, 7.3) - 3.6) > 3.2) | (np.abs(Y) < 0.6)
    m.fill((np.abs(X) < 22) & (np.abs(Y) < 12) & (Z > top - 0.9) & (Z < top + 0.4) & (Z > 3) & rib, "steel")
    m.soft = False
    return m


# --------------------------------------------------------- the tower's top


def wall(kind, high):
    """A tile of wall right through, dressed on the south side."""
    H = 23 if high else 7
    m = V.Model(16, 16, H + 1)
    body, cap = ("wood_warm2", "bark2") if kind == "home" else ("steel2", "gunmetal2")
    m.box(-8, -8, 0, 8, 8, H, "st_ink")
    m.box(-8, -8, 0, 8, -7, H, body)
    if kind == "home":
        for x in np.arange(-8, 8, 2.0):
            m.box(x, -8, 1.6, x + 0.45, -7.5, H - 1, "bark")
    else:
        for x in (-8, 0):
            m.box(x, -8, 1.6, x + 0.45, -7.5, H - 1, "steel2")
    m.box(-8, -8, 0, 8, -7.4, 1.6, "gold2" if kind == "home" else "gunmetal2")
    m.box(-8, -8, H - 1, 8, 8, H, cap)
    m.box(-8, -8, H - 1, 8, -7.2, H - 0.4, "oru_glow2" if kind == "home" else "cyan_dim")
    m.soft = False
    return m


for _n in ("home", "works"):
    model("wall_" + _n)(lambda n=_n: wall(n, True))
    model("wall_%s_low" % _n)(lambda n=_n: wall(n, False))


def glass(side, H):
    m = V.Model(4, 16, H + 1) if side else V.Model(16, 4, H + 1)
    if side:
        m.box(-1, -8, 0, 1, 8, 1.4, "gunmetal")
        m.box(-1, -8, H - 1, 1, 8, H, "steel2")
        m.box(-1, -8, 0, 1, -7, H, "steel2")
        m.box(-0.4, -7, 1.4, 0.4, 8, 2, "glass")
    else:
        m.box(-8, -1, 0, 8, 1, 1.4, "gunmetal")
        m.box(-8, -1, H - 1, 8, 1, H, "steel2")
        m.box(-8, -1, 0, -7, 1, H, "steel2")
        if H > 10:                       # the city's light in it
            X, Y, Z = grid(m)
            m.box(-7, -0.4, 1.4, 8, 0.4, H - 1, "st_slate")
            rnd = random.Random(2)
            for _ in range(16):
                m.box(*(lambda x, z: (x, -1, z, x + 1, 0, z + rnd.choice((1, 2))))(rnd.uniform(-6.5, 7), rnd.uniform(2, H * 0.55)), rnd.choice(LIT))
        else:
            m.box(-7, -0.4, 1.4, 8, 0.4, 2, "glass")
    m.soft = False
    m.extra["true_shade"] = True
    return m


model("glass")(lambda: glass(False, 23))
model("glass_low")(lambda: glass(False, 7))
model("glass_side")(lambda: glass(True, 7))


def safe(opened):
    """A wall safe the size of a wardrobe behind a painting swung aside."""
    m = V.Model(36, 22, 34)
    m.block(-11, -4, 0, 11, 8, 28, "war_gun", 1)
    m.box(-9, -4.4, 2, 9, -3.6, 26, "steel2")
    if opened:
        m.box(-8, -4.6, 3, 8, 5, 25, 0)
        for z in (3, 10, 17):
            m.box(-8, -3, z, 8, 5, z + 0.8, "gunmetal2")
        rnd = random.Random(1)
        for z in (3.8, 10.8, 17.8):
            for x in np.arange(-6.5, 6.6, 2.6):
                m.block(x - 1, -1, z, x + 1, 3, z + rnd.uniform(1.5, 4), rnd.choice(("gold", "gold2", "ivory", "umbra_violet")), 0.3)
        m.block(9, -16 + 6, 3, 11, -4, 25, "war_gun", 0.5)
        m.dot(0, 3, 22, "oru_glow", 1)
    else:
        cyl(m, (0, -5, 14), 5.4, 1.4, "y", "gunmetal2")
        cyl(m, (0, -5.8, 14), 3.4, 1.2, "y", "steel")
        for a in range(5):
            t = a * 2 * np.pi / 5
            m.bar((0, -6.6, 14), (4.8 * np.cos(t), -6.6, 14 + 4.8 * np.sin(t)), 0.6, "steel")
        m.dot(6.6, -4.8, 22, "red_glow", 0.9)
    # the painting it hid behind
    m.box(-17, -8, 6, -12, -7, 24, "gold2")
    m.box(-16.4, -8.4, 7, -12.4, -8, 23, "oru_indigo")
    m.dot(-14.4, -8.4, 16, "ember", 1.3)
    m.soft = False
    return m


model("safe")(lambda: safe(False))
model("safe_open")(lambda: safe(True))


@model("drawing")
def drawing():
    """A design table: a lit top with a ship's lines on it, a case in its side."""
    m = V.Model(50, 28, 18)
    m.block(-22, -11, 0, 22, 11, 3, "gunmetal2", 2)
    m.block(-18, -8, 3, 18, 8, 9, "helix_white2", 2)
    m.block(-23, -12, 9, 23, 12, 11, "war_gun2", 2)
    m.box(-20, -9.5, 11, 20, 9.5, 11.5, "neon_cyan2")
    X, Y, Z = grid(m)
    hull = np.abs(Y) - (6.5 * np.clip(1 - ((X + 3) / 16.0) ** 2, 0, 1) ** 0.7)
    on = (Z > 11) & (Z < 12)
    m.fill(on & (np.abs(hull) < 0.5) & (np.abs(X + 3) < 15.6), "cyan")
    m.fill(on & (np.abs(Y) < 0.3) & (np.abs(X) < 17), "cyan")
    m.fill(on & (np.abs(X + 8) < 0.3) & (np.abs(Y) < 6), "cyan")
    m.block(9, 4, 11, 16, 8, 13, "opt_yellow", 0.4)
    m.box(-4, -8.6, 4, 4, -8, 8, "dark")
    m.dot(2.6, -8.7, 6, "red_glow", 0.7)
    m.soft = False
    return m


@model("rope")
def rope():
    m = V.Model(14, 14, 60)
    m.bar((0, 0, 1), (0, 0, 59), 0.7, "fabric_oat")
    for z in range(4, 58, 7):
        m.dot(0, 0, z, "fabric_oat2", 1.3)
    cyl(m, (0, 0, 0.8), 4, 1.4, "z", "fabric_oat2")
    cyl(m, (0, 0, 1.2), 2.4, 1.4, "z", 0)
    m.soft = False
    return m


@model("shutter")
def shutter():
    m = V.Model(42, 6, 26)
    m.box(-20, -1.6, 0, 20, 1.6, 25, "war_gun2")
    for z in np.arange(1, 24, 2.4):
        m.box(-19, -2.2, z, 19, -1.4, z + 1.5, "steel2")
    for x in (-20, 18):
        m.box(x, -2.4, 0, x + 2, 2, 25.5, "ter_paint")
    m.box(-6, -2.8, 9, 6, -2, 15, "dark")
    m.box(-4.6, -3, 10.6, 4.6, -2.7, 13.4, "neon_red")
    m.soft = False
    return m


def sculpt(k):
    m = V.Model(20, 20, 38)
    m.block(-6, -6, 0, 6, 6, 10, "gunmetal2", 0.6)
    m.box(-4, -6.5, 2, 4, -5.8, 8, "steel2")
    m.box(-2.6, -6.7, 4, 2.6, -6.2, 6, "corv_gold2")
    m.block(-6.6, -6.6, 9.4, 6.6, 6.6, 10.6, "gold2", 0.6)
    if k == 0:                                                   # a knot of gold
        pts = [(5 * np.sin(2 * t) * 0.8 + 1.6 * np.sin(t), 4.6 * np.cos(2 * t) * 0.7, 23 + 8.4 * np.cos(t)) for t in np.linspace(0, 2 * np.pi, 34)]
        for a, b in zip(pts, pts[1:]):
            m.bar(a, b, 1.7, "gold")
        m.dot(0, 0, 23, "oru_glow", 1.6)
    else:                                                        # a ship's nose in white stone
        X, Y, Z = grid(m)
        r = np.hypot(X * 1.0, Y * 1.5)
        m.fill((Z > 10) & (Z < 36) & (r < 6 * np.sqrt(np.clip((36 - Z) / 26.0, 0, 1))), "ivory")
        m.fill((Z > 12) & (Z < 24) & (np.abs(X) < 10 * np.clip((25 - Z) / 13.0, 0, 1)) & (np.abs(Y) < 0.9), "ivory2")
    return m


model("sculpt_0")(lambda: sculpt(0))
model("sculpt_1")(lambda: sculpt(1))


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    want = [a for a in args if not a.startswith("--")]
    for n in MODELS:
        if not want or any(n.startswith("vx_rf_" + w) or n.startswith(w) for w in want):
            MODELS[n]().export(n, blend=False, preview=not fast)
            print("built", n)


if __name__ == "__main__":
    main()
