"""Wear and mess in the streets (vx_we_*): leaking pipes, washing on lines,
rubbish, street food and strays, and what a rich quarter has instead of them.
godot/src/planets/city_wear.gd says what lies where.

Run from the repo root:
    python3 art/voxel/pipeline/wear.py [names or name starts...] [--fast]

16 voxels to a tile, x = east, +y = NORTH, z = up; the camera sees top and
SOUTH (-y) faces. What lies on the ground is kept a few voxels high: every
layer of a model costs the graphics card.

| Model | What |
|---|---|
| lit_poor, _v2.._v4 | cans, noodle boxes, bottles, wet paper, wrappers in a spill |
| lit_dock, _v2 | strapping, packing foam, bolts, a split pallet |
| lit_mid, _v2 | a cup, a tray, a few papers: a market by evening |
| lit_rich, _v2 | next to nothing: a flyer and a cup; blossom |
| bags, _v2 | tied rubbish bags against a wall |
| skip | an overflowing skip |
| scrap | a dead washing machine, a cracked screen, a tyre |
| bin | a rich quarter's bin: sorted, lit, spotless |
| tub, table | what stands there besides: a clipped tree, a cafe table |
| leak | a rusty wall pipe split at a joint, rust weeping under it |
| spout | a downpipe come apart halfway |
| drip, _f1.._f3 | the drops falling from it |
| vent | a pipe with a cracked valve, patched with tape (steam: city_wear.gd) |
| puddle, _v2 | what gathers under a leak |
| pail | a bucket put under one |
| wash_a, wash_b (_w0, _w1) | washing on a line right across an alley |
| rail_a, rail_b (_w0, _w1) | washing on a pole out of a wall |
| rack | a clothes horse on the pavement |
| drum | an oil drum grill, skewers over the coals |
| wok | a wok stand with towers of steamers |
| bar | a chrome coffee bar with cakes under glass |
| sweeper, sweeper_f1 | the little machine that keeps a rich street clean |
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
from nature import noise  # noqa: E402
from street import wheel  # noqa: E402

TAU = math.tau
CLOTHES = ("war_red2", "fabric_oat", "corv_navy", "ochre", "teal2", "umbra_violet", "helix_white2", "fabric_rust", "fabric_sage")


# --------------------------------------------------------------- the ground

def can(m, rnd, x, y, z=0.0):
    a = rnd.uniform(0, TAU)
    c = rnd.choice(("war_red", "teal2", "opt_yellow", "corv_navy", "leaf2"))
    dx, dy = math.cos(a) * 1.5, math.sin(a) * 1.5
    m.bar((x - dx, y - dy, z + 0.9), (x + dx, y + dy, z + 0.9), 0.95, c)
    m.dot(x + dx * 1.25, y + dy * 1.25, z + 0.9, "bare_metal", 0.7)
    m.dot(x - dx * 1.25, y - dy * 1.25, z + 0.9, "bare_metal", 0.7)


def bottle(m, rnd, x, y, z=0.0):
    a = rnd.uniform(0, TAU)
    dx, dy = math.cos(a), math.sin(a)
    m.bar((x, y, z + 0.9), (x + dx * 2.6, y + dy * 2.6, z + 0.9), 0.95, rnd.choice(("leaf2", "teal", "wood_warm2")))
    m.bar((x + dx * 2.6, y + dy * 2.6, z + 0.8), (x + dx * 4.2, y + dy * 4.2, z + 0.8), 0.45, "teal")


def box_noodles(m, rnd, x, y):
    """A takeaway box on its side, its noodles out."""
    m.block(x - 1.8, y - 1.6, 0, x + 1.8, y + 1.6, 2.6, "helix_white2", 0.4)
    m.box(x - 1.8, y - 1.7, 0.8, x + 1.8, y - 1.4, 1.7, "war_red")
    for k in range(6):
        a = rnd.uniform(-0.8, 0.8)
        p = (x + 1.6, y + rnd.uniform(-1, 1), 0.4)
        m.bar(p, (p[0] + math.cos(a) * rnd.uniform(1.5, 3.6), p[1] + math.sin(a) * 3, 0.3), 0.32, "ochre")


def cup(m, rnd, x, y, c="helix_white"):
    a = rnd.uniform(0, TAU)
    dx, dy = math.cos(a), math.sin(a)
    m.bar((x, y, 0.9), (x + dx * 2.6, y + dy * 2.6, 1.0), 0.75, c, r2=1.15)
    m.dot(x + dx * 2.8, y + dy * 2.8, 1.0, "wood_warm2", 0.8)


def paper(m, rnd, x, y, c="stencil", w=2.6, h=3.4):
    X, Y, Z = m._grid()
    a = rnd.uniform(0, TAU)
    u, v = (X - x) * math.cos(a) + (Y - y) * math.sin(a), (Y - y) * math.cos(a) - (X - x) * math.sin(a)
    curl = 0.5 + 0.5 * (np.abs(u) > w * 0.62) * (v > 0)
    on = (np.abs(u) < w) & (np.abs(v) < h)
    m.fill(on & (Z < curl), c)
    m.fill(on & (Z < 0.5) & (np.abs(u) < w * 0.7) & (np.mod(v + 9, 1.5) < 0.5), "steel")


def spill(m, x, y, rx, ry, seed, mat="grime"):
    """A stain with a ragged edge."""
    X, Y, Z = m._grid()
    n = noise(m, 2.6, seed)
    d = ((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2
    m.fill((Z < 0.5) & (d < 0.45 + 0.9 * n[:, :, :1]), mat, only_empty=True)


def litter(kind, seed):
    m = V.Model(34, 24, 5)
    m.soft = False
    rnd = random.Random("%s%d" % (kind, seed))
    at = lambda: (rnd.uniform(-13, 13), rnd.uniform(-8, 8))
    if kind == "poor":
        for _ in range(5):
            paper(m, rnd, *at(), rnd.choice(("stencil", "fabric_oat2", "ochre2", "fabric_rust")), rnd.uniform(1.4, 2.8), rnd.uniform(1.8, 3.4))
        for _ in range(4):
            can(m, rnd, *at())
        for _ in range(2):
            bottle(m, rnd, *at())
        box_noodles(m, rnd, rnd.uniform(-9, 7), rnd.uniform(-6, 6))
        for _ in range(16):
            x, y = at()
            m.box(x, y, 0, x + rnd.uniform(0.5, 1.5), y + 0.7, 0.5, rnd.choice(("war_red2", "helix_white2", "teal2", "opt_yellow2", "wood_warm")))
        spill(m, rnd.uniform(-5, 5), rnd.uniform(-3, 3), 11, 6, seed + 3)
    elif kind == "dock":
        for k in range(4):
            y = -5 + k * 2.6
            m.box(-10 + rnd.uniform(-1, 1), y, 0.8, 4 + rnd.uniform(-3, 2), y + 1.7, 1.6, "wood_warm2" if k % 2 else "wood_warm")
        for x in (-8.6, 0.6):
            m.box(x, -5, 0, x + 1.6, 4.6, 0.8, "bark2")
        for _ in range(5):
            x, y = at()
            m.block(x, y, 0, x + rnd.uniform(1.5, 3), y + rnd.uniform(1.2, 2.4), rnd.uniform(0.8, 2), "helix_white2", 0.4)
        for _ in range(3):
            x, y = at()
            a = rnd.uniform(0, 6)
            for k in range(9):
                b = a + k * 0.5
                m.bar((x + math.cos(b) * 3.4, y + math.sin(b) * 2.6, 0.4), (x + math.cos(b + 0.5) * 3.4, y + math.sin(b + 0.5) * 2.6, 0.4), 0.38, "opt_yellow")
        for _ in range(9):
            m.dot(*at(), 0.4, rnd.choice(("bare_metal", "rust2", "copper")), 0.6)
        spill(m, 4, 1, 10, 7, seed + 8, "dark")
    elif kind == "mid":
        for _ in range(3):
            paper(m, rnd, *at(), rnd.choice(("stencil", "fabric_oat2")), rnd.uniform(1.4, 2.2), rnd.uniform(1.8, 2.8))
        cup(m, rnd, *at())
        cup(m, rnd, *at(), "war_red")
        can(m, rnd, *at())
        for _ in range(8):
            x, y = at()
            m.box(x, y, 0, x + 1, y + 0.7, 0.5, rnd.choice(("war_red2", "helix_white2", "wood_warm")))
    elif seed == 0:
        paper(m, rnd, -4, 2, "helix_white2", 2.0, 2.8)
        cup(m, rnd, 5, -3)
    else:
        for _ in range(26):
            x, y = at()
            m.box(x, y, 0, x + rnd.choice((0.5, 1)), y + rnd.choice((0.5, 1)), 0.5, rnd.choice(("oru_orchid", "oru_pale", "helix_white")))
    return m


def bag(m, x, y, z, r, mat, tie="opt_yellow"):
    m.ellipsoid((x, y, z + r * 0.72), (r, r * 0.88, r * 0.78), mat)
    m.bar((x, y, z + r * 1.3), (x + 0.4, y, z + r * 1.3 + 1.8), 0.9, mat, r2=1.3)
    m.dot(x + 0.1, y, z + r * 1.42, tie, 1.1)


def crease(m, mats, seed):
    """Light folds over whatever is made of these."""
    n = noise(m, 1.5, seed)
    for a, b in mats:
        m.fill((m.g == V.M[a]) & (n > 0.64), b)


def bags(v):
    m = V.Model(36, 20, 17)
    rnd = random.Random(20 + v)
    spill(m, 0, -5, 15, 4, 31 + v)
    if v == 0:
        spots = ((-10, 2, 0, 5.4), (0, 3, 0, 6.0), (10, 2, 0, 5.0), (-5, 3, 6, 4.6), (5, -4, 0, 4.4))
    else:
        spots = ((-8, 2, 0, 5.8), (3, 2, 0, 5.2), (-2, -4, 0, 4.2))
        m.block(8, -1, 0, 16, 7, 7, "wood_warm", 0.4)
        m.box(8, -1.1, 3, 16, -0.6, 4, "fabric_oat2")
        m.box(9, 0, 6.5, 15, 6, 7, "bark2")
        can(m, rnd, 12, 3, 7)
        bottle(m, rnd, 10, 5, 7)
    for i, (x, y, z, r) in enumerate(spots):
        bag(m, x, y, z, r, ("umbra_black2", "smoke_dark", "corv_navy2")[i % 3], ("opt_yellow", "war_red", "helix_white2")[i % 3])
    crease(m, (("umbra_black2", "gunmetal2"), ("smoke_dark", "gunmetal"), ("corv_navy2", "corv_navy")), 7 + v)
    for _ in range(4):
        can(m, rnd, rnd.uniform(-15, 15), rnd.uniform(-9, -6.5))
    paper(m, rnd, -13, -7, "fabric_oat2", 1.8, 2.2)
    return m


def build_skip():
    m = V.Model(50, 28, 24)
    rnd = random.Random(5)
    spill(m, 2, -9, 22, 5, 12)
    X, Y, Z = m._grid()
    k = np.clip((Z - 1.5) / 11, 0, 1)
    out = (np.abs(X) < 17 + 4 * k) & (np.abs(Y - 1) < 9) & (Z > 1.5) & (Z < 13)
    inn = (np.abs(X) < 16 + 4 * k) & (np.abs(Y - 1) < 8) & (Z > 2.5)
    m.fill(out & ~inn, "teal")
    n = noise(m, 2.2, 4)
    m.fill((m.g == V.M["teal"]) & (n > 0.62), "teal2")
    m.fill((m.g == V.M["teal"]) & (n < 0.3), "rust2")
    m.fill((m.g > 0) & (Z < 4) & (noise(m, 1.6, 9) > 0.5) & (m.g != V.M["grime"]), "rusty")
    m.box(-21.5, -9, 12, 21.5, -7.4, 13.6, "teal2")
    m.box(-21.5, 9.4, 12, 21.5, 11, 13.6, "teal2")
    for x in (-12, 0, 12):
        m.box(x - 0.7, -8.8, 2, x + 0.7, -7.6, 12, "teal2")
    m.box(-9.5, -8.7, 6, -2.5, -8, 9.5, "hazard")
    m.fill((np.abs(X) < 17.5) & (np.abs(Y - 1) < 8) & (Z > 3) & (Z < 11.5), "smoke_dark")
    for i, (x, y, r) in enumerate(((-12, 3, 5.4), (-3, 0, 5.8), (7, 4, 5.2), (13, -1, 4.4), (1, 6, 4.4))):
        bag(m, x, y, 9.5, r, ("umbra_black2", "smoke_dark", "corv_navy2")[i % 3], ("war_red", "opt_yellow")[i % 2])
    crease(m, (("umbra_black2", "gunmetal2"), ("smoke_dark", "gunmetal"), ("corv_navy2", "corv_navy")), 3)
    m.bar((9, -5, 11), (16, -9, 20), 0.6, "wood_warm")
    m.bar((-16, 2, 12), (-20, -3, 19), 0.5, "copper")
    for _ in range(5):
        can(m, rnd, rnd.uniform(-20, 20), rnd.uniform(-12.5, -10.5))
    box_noodles(m, rnd, 12, -11.5)
    return m


def build_scrap():
    m = V.Model(40, 22, 20)
    rnd = random.Random(8)
    spill(m, 0, -4, 17, 6, 40)
    m.block(-16, -3, 0, -4, 8, 14, "fabric_oat", 0.8)                          # a dead washing machine
    m.box(-15.5, -3.2, 11.2, -4.5, -2.6, 13.4, "steel")
    X, Y, Z = m._grid()
    r = np.hypot(X + 10, Z - 6)
    m.fill((r < 4.2) & (Y > -3.6) & (Y < -2.4), "steel2")
    m.fill((r < 3.2) & (Y > -3.6) & (Y < 0), "dark")
    m.dot(-6, -3.3, 12.4, "war_red", 0.6)
    n = noise(m, 1.8, 6)
    m.fill((m.g == V.M["fabric_oat"]) & (n > 0.6) & (Z < 8), "rust_streak")
    m.block(0, 1, 0, 14, 8, 11, "umbra_black", 0.6)                            # a cracked screen
    m.sink(1, 13, 1.5, 10, 1, 0.5, "cyan_dim")
    for a, b in (((3, 9), (7, 5)), ((7, 5), (12, 7)), ((7, 5), (6, 2)), ((7, 5), (11, 2.5))):
        m.bar((a[0], 1.4, a[1]), (b[0], 1.4, b[1]), 0.35, "dark")
    r = np.hypot(X - 9, Y + 5)
    m.fill((r < 5) & (r > 2.3) & (Z < 3), "umbra_black2")                      # a tyre
    m.fill((r < 4.4) & (r > 3) & (Z >= 2.5) & (Z < 3) & (np.mod(np.arctan2(Y + 5, X - 9) * 5, 2) < 1), "gunmetal")
    m.sag((-4, -4, 3), (4, -5, 1), 0.6, 0.4, "war_red2")
    m.sag((13, 2, 4), (18, -4, 0.5), 0.8, 0.4, "dark")
    for _ in range(3):
        can(m, rnd, rnd.uniform(-16, 0), rnd.uniform(-9, -5))
    return m


def build_bin():
    m = V.Model(26, 12, 18)
    m.block(-11, -4, 0, 11, 4, 1.5, "gunmetal2", 0.8)
    m.block(-10.5, -3.6, 1.5, 10.5, 3.6, 14, "helix_white", 1.2)
    m.block(-11, -4.1, 14, 11, 4.1, 15.4, "steel", 1.2)
    for x, c in ((-7, "cyan"), (0, "teal_glow"), (7, "lamp_amber")):
        m.sink(x - 2.4, x + 2.4, 9.5, 12, -3.6, 1.2, "dark")
        m.box(x - 2.4, -4, 12.3, x + 2.4, -3.4, 12.9, c)
        m.sink(x - 2.6, x + 2.6, 2.6, 8.4, -3.6, 0.5, "helix_white2")
    return m


def build_tub():
    """A clipped tree in a marble tub, lit from its foot."""
    m = V.Model(16, 16, 28)
    m.block(-7, -7, 0, 7, 7, 1.5, "corv_gold2", 1.2)
    m.block(-6.4, -6.4, 1.5, 6.4, 6.4, 8, "helix_white", 1.2)
    m.block(-7, -7, 8, 7, 7, 9.4, "helix_white2", 1.2)
    m.box(-6, -6.7, 6.6, 6, -6.3, 7.2, "lamp_amber")
    m.box(-5.4, -5.4, 8.6, 5.4, 5.4, 9.4, "ter_soil")
    for k in range(9):
        a = k * TAU / 9
        m.dot(math.cos(a) * 4.2, math.sin(a) * 4.2, 10, ("oru_orchid", "helix_white", "leaf3")[k % 3], 1.1)
    m.bar((0, 0, 9), (0, 0, 14), 0.9, "bark2")
    n = noise(m, 1.6, 71)
    X, Y, Z = m._grid()
    for z, r in ((17.5, 5.6), (24, 3.4)):
        d = (X ** 2 + Y ** 2 + (Z - z) ** 2) / (r * r)
        m.fill(d < 0.9 + 0.2 * n, "leaf2")
        m.fill((d < 0.9 + 0.2 * n) & (n > 0.56), "leaf1")
        m.fill((d < 0.9 + 0.2 * n) & (n < 0.3), "leaf3")
    m.bar((0, 0, 21), (0, 0, 22.5), 0.8, "bark2")
    return m


def build_table():
    """A cafe table for two, laid."""
    m = V.Model(34, 18, 16)
    m.cylinder((0, 0, 0), 3.0, 0.8, "z", "corv_gold2")
    m.bar((0, 0, 0), (0, 0, 8.5), 0.7, "corv_gold")
    m.cylinder((0, 0, 8.4), 6.0, 0.6, "z", "corv_gold")
    m.cylinder((0, 0, 9), 5.8, 0.8, "z", "helix_white")
    for x, y in ((-3, -1.5), (3, 1)):
        m.cylinder((x, y, 9.8), 1.5, 0.5, "z", "helix_white2")
        m.cylinder((x, y, 10), 0.9, 1.4, "z", "corv_navy")
    m.dot(0, 2.8, 10.8, "oru_orchid", 1.0)
    for s in (-1, 1):
        x = s * 11
        m.cylinder((x, 0, 5.4), 3.2, 1.2, "z", "corv_navy")
        for a in (0.8, 2.4, 3.9, 5.5):
            m.bar((x + math.cos(a) * 2, math.sin(a) * 2, 5.4), (x + math.cos(a) * 3, math.sin(a) * 3, 0), 0.38, "corv_gold")
        for q in (-2.4, 0, 2.4):
            m.bar((x + s * 2.8, q, 6), (x + s * 3.6, q, 13), 0.4, "corv_gold")
        m.bar((x + s * 3.6, -2.6, 13), (x + s * 3.6, 2.6, 13), 0.55, "corv_gold")
    return m


# ---------------------------------------------------------------- the walls

def weep(m, x, z, y, n, rnd, mat="rust_streak"):
    """Rust run down a wall from (x, z): thin tongues one cell thick."""
    for _ in range(n):
        q = x + rnd.uniform(-3.4, 3.4)
        lo = rnd.uniform(0, z * 0.5)
        m.box(q, y, lo, q + rnd.choice((0.5, 0.5, 1.0)), y + 0.5, z, mat, only_empty=True)


def wall_pipe(rnd, joint, mats=("rust", "rust2")):
    m = V.Model(58, 9, 24)
    m.bar((-28, 1.4, 17), (joint - 2.2, 1.4, 17), 1.7, mats[0])
    m.bar((joint + 2.2, 1.0, 16.4), (28, 1.4, 17), 1.7, mats[0])
    m.bar((-28, 1.8, 12.6), (28, 1.8, 12.6), 1.0, "pipe")
    X, Y, Z = m._grid()
    n = noise(m, 1.7, 21 + int(joint))
    old = m.g == V.M[mats[0]]
    m.fill(old & (n > 0.6), mats[1])
    m.fill(old & (n < 0.28), "copper")
    for x in (-24, -11, 12, 25):
        m.box(x - 0.8, 0, 10.5, x + 0.8, 3.6, 19.5, "gunmetal2")
        m.box(x - 0.5, -0.8, 14.4, x + 0.5, 0.2, 15.2, "bare_metal")
    for x in (-17.5, 18.5):
        m.bar((x - 0.9, 1.4, 17), (x + 0.9, 1.4, 17), 2.4, "opt_iron")
    return m


def build_leak():
    rnd = random.Random(2)
    m = wall_pipe(rnd, 0)
    for s in (-1, 1):
        m.bar((s * 2.2, 1.4, 17 - (0.6 if s > 0 else 0)), (s * 3.4, 1.4, 17 - (0.6 if s > 0 else 0)), 2.5, "opt_iron")
    m.box(-2, 0.6, 15.2, 2, 2.2, 17.4, "dark")
    m.bar((-1.6, 0, 15.6), (1.6, 0, 15.2), 0.5, "liq_puddle")
    weep(m, 0, 15, 3.4, 12, rnd)
    weep(m, 1, 14, 3.4, 5, rnd, "ter_moss")
    weep(m, -17.5, 14, 3.4, 5, rnd)
    weep(m, 18.5, 14, 3.4, 4, rnd)
    return m


def build_vent():
    rnd = random.Random(4)
    m = wall_pipe(rnd, 4, ("opt_iron2", "rust2"))
    m.bar((4, 1.2, 12.6), (4, 1.2, 20), 1.5, "copper")
    m.bar((4, 0.2, 20), (4, -2.2, 20), 0.6, "brass")
    X, Y, Z = m._grid()
    r = np.hypot(X - 4, Z - 20)
    m.fill((np.abs(Y + 2.4) < 0.6) & (r < 3.2) & (r > 2.1), "war_red")         # its wheel
    m.fill((np.abs(Y + 2.4) < 0.5) & (r < 3) & ((np.abs(X - 4) < 0.4) | (np.abs(Z - 20) < 0.4)), "war_red2")
    for k in range(5):                                                         # wound round with tape
        m.bar((-8 + k * 1.3, 1.4, 17), (-7.4 + k * 1.3, 1.4, 17), 2.1 + 0.3 * (k % 2), "steel" if k % 2 else "stencil")
    m.bar((-4, 0.2, 14.6), (-4.4, -0.4, 11), 0.5, "stencil")
    weep(m, 4, 12, 3.4, 9, rnd)
    weep(m, -20, 14, 3.4, 4, rnd)
    return m


def build_spout():
    """A downpipe come apart halfway, for the gaps between other things."""
    m = V.Model(14, 9, 24)
    rnd = random.Random(6)
    m.bar((0, 1.4, 14.6), (0, 1.4, 24), 1.8, "rust")
    m.bar((1.0, 0.8, 0), (0.6, 1.2, 10.6), 1.8, "rust")
    m.fill((m.g == V.M["rust"]) & (noise(m, 1.6, 33) > 0.58), "rust2")
    m.bar((0, 1.4, 13.6), (0, 1.4, 15.2), 2.6, "opt_iron")
    m.bar((0.6, 1.2, 9.4), (0.6, 1.2, 10.8), 2.6, "opt_iron")
    m.dot(0, 1.0, 13, "dark", 1.4)
    for z in (5, 20):
        m.box(-3.4, 1, z, 3.8, 3.4, z + 1.4, "gunmetal2")
        m.box(-0.4, -1, z + 0.3, 0.6, 0, z + 1, "bare_metal")
    weep(m, 0, 13, 3.4, 9, rnd)
    weep(m, 1, 12, 3.4, 4, rnd, "ter_moss")
    return m


def drip(k):
    m = V.Model(6, 4, 17)
    m.soft = False
    for i, x in enumerate((-1.2, 0.8)):
        u = (k / 4.0 + i * 0.45) % 1.0
        z = 15.5 - 15.5 * u * u
        m.bar((x, 0, z), (x, 0, z + 0.8 + 1.6 * u), 0.5, "liq_river", r2=0.3)
    if k == 3:
        for a in range(5):
            m.dot(math.cos(a * 1.3) * 2.2, math.sin(a * 1.3) * 1.2, 0.8, "vapour", 0.4)
    return m


def puddle(v):
    m = V.Model(34, 20, 1)
    m.soft = False
    X, Y, Z = m._grid()
    n = noise(m, 4.2, 50 + v)
    d = (X / 15) ** 2 + (Y / 8.4) ** 2 + (n - 0.5) * 1.2
    m.fill((d < 0.95) & (Z < 0.5), "grime")
    m.fill((d < 0.72) & (Z < 0.5), "liq_puddle" if v == 0 else "liq_murk")
    return m


def build_pail():
    m = V.Model(12, 12, 9)
    m.cylinder((0, 0, 0), 3.2, 6.5, "z", "steel2", r2=4.0)
    m.cylinder((0, 0, 1), 2.4, 6, "z", 0, r2=3.3)
    m.cylinder((0, 0, 4), 3.0, 0.8, "z", "liq_puddle")
    m.cylinder((0, 0, 0.8), 3.7, 0.6, "z", "rust2")
    m.sag((-4, -1, 6), (4, -1, 6), 2.4, 0.4, "bare_metal")
    return m


# -------------------------------------------------------------- the washing

def garment(m, kind, x, y, top, c, lean, rnd, seed):
    """One thing on a line whose peg is at (x, y, top); lean: how far the
    wind has its hem out to the south."""
    X, Y, Z = m._grid()
    w, h = {"shirt": (4.2, 9), "sheet": (6.6, 12), "legs": (3.4, 12), "sock": (1.0, 4), "towel": (3.2, 8), "dress": (4.4, 12)}[kind]
    u, v = X - x, top - Z
    t = np.clip(v / h, 0, 1)
    y0 = y - lean * 4.2 * t ** 1.4 + 0.5 * np.sin(u * 1.1 + seed + lean * 2) * (0.3 + t)
    on = (np.abs(Y - y0) < 0.55) & (v > 0) & (v < h + 0.6 * np.sin(u * 1.3 + seed))
    if kind == "shirt":
        shape = (np.abs(u) < 2.8) | ((np.abs(u) < 4.8) & (v < 3.4))
        shape &= ~((np.abs(u) < 1) & (v < 0.9))
    elif kind == "legs":
        shape = (np.abs(u) < 2.8) & ((v < 4) | (np.abs(u) > 0.5))
    elif kind == "dress":
        shape = np.abs(u) < 1.9 + 2.6 * t
    else:
        shape = np.abs(u) < w
    m.fill(on & shape, c)
    trim = {"sheet": (np.mod(v, 4) < 1), "towel": (v > h - 2.4) & (v < h - 1.4), "shirt": (np.abs(u) < 0.4) & (v > 1), "dress": v > h - 1.2}.get(kind)
    if trim is not None:
        m.fill(on & shape & trim, {"war_red2": "helix_white2", "helix_white2": "teal2", "fabric_oat": "war_red2"}.get(c, "fabric_oat"))
    for s in ((-1, 1) if w > 2 else (0,)):
        m.box(x + s * w * 0.62 - 0.25, y - 0.7, top - 0.8, x + s * w * 0.62 + 0.25, y + 0.7, top + 0.8, "wood_warm")


ROOM = {"shirt": 5.4, "sheet": 7.4, "legs": 4.0, "sock": 1.8, "towel": 4.0, "dress": 5.2}


def wash(v, lean):
    """From house to house over an alley four tiles wide."""
    m = V.Model(68, 9, 23)
    rnd = random.Random(60 + v)
    dip = lambda x: 21 - 3.4 * (1 - (x / 33.0) ** 2)
    rows = (("sheet", "shirt", "sock", "sock", "legs", "towel", "dress", "shirt"), ("shirt", "legs", "towel", "sheet", "sock", "shirt", "sock", "towel", "legs"))[v]
    wide = sum(ROOM[k] * 2 for k in rows)
    gap = (62.0 - wide) / (len(rows) - 1) if len(rows) > 1 else 0
    x = -31.0
    for i, k in enumerate(rows):
        x += ROOM[k]
        garment(m, k, x, 2.8, dip(x), CLOTHES[(i * 3 + v * 2) % len(CLOTHES)], lean * rnd.uniform(0.75, 1.2), rnd, i * 1.7)
        x += ROOM[k] + gap
    m.sag((-34, 2.8, 21), (34, 2.8, 21), 3.4, 0.42, "stencil", 24)
    return m


def rail(v, lean):
    """A pole on two brackets out of a wall."""
    m = V.Model(38, 14, 20)
    rnd = random.Random(80 + v)
    for x in (-15, 15):
        m.bar((x, 6, 18), (x, 0.5, 18), 0.6, "gunmetal2")
        m.bar((x, 6, 14), (x, 1.5, 17.6), 0.5, "gunmetal2")
    m.bar((-18, 0.5, 18), (18, 0.5, 18), 0.6, "wood_warm")
    rows = (("shirt", "towel", "legs"), ("sock", "sheet", "sock", "shirt"))[v]
    wide = sum(ROOM[k] * 2 for k in rows)
    gap = (32.0 - wide) / (len(rows) - 1)
    x = -16.0
    for i, k in enumerate(rows):
        x += ROOM[k]
        garment(m, k, x, 0.5, 17.6, CLOTHES[(i * 4 + v * 3 + 1) % len(CLOTHES)], lean * rnd.uniform(0.75, 1.2), rnd, i * 2.1 + v)
        x += ROOM[k] + gap
    return m


def build_rack():
    m = V.Model(34, 16, 18)
    rnd = random.Random(90)
    for x in (-13, 13):
        for s in (-1, 1):
            m.bar((x, s * 5.5, 0), (x, -s * 4, 15), 0.5, "helix_white2")
    for y in (-4, 0, 4):
        m.bar((-13.5, y, 15 if y else 14.2), (13.5, y, 15 if y else 14.2), 0.4, "helix_white2")
    for i, (k, x, y) in enumerate((("towel", -8, 4), ("shirt", 5, 4), ("legs", 9, -4), ("shirt", -2, -4), ("sock", -9, -4), ("sock", -11.6, -4))):
        garment(m, k, x, y, 14.8, CLOTHES[(i * 3 + 1) % len(CLOTHES)], 0.1, rnd, i)
    return m


# ------------------------------------------------------------- street food

def build_drum():
    """Half an oil drum on legs, full of coals, and a crate of the rest."""
    m = V.Model(46, 22, 20)
    rnd = random.Random(13)
    spill(m, -4, -4, 17, 7, 70, "soot")
    X, Y, Z = m._grid()
    r = np.hypot(Y - 1, Z - 11)
    on = (r < 6.2) & (np.abs(X + 6) < 13) & (Z < 11.5)
    m.fill(on, "rust2")
    m.fill(on & (np.mod(X + 6, 8.4) < 0.9), "rusty")
    m.fill(on & (noise(m, 1.6, 14) > 0.62), "soot")
    m.fill((r < 5.2) & (np.abs(X + 6) < 12) & (Z > 8), 0)
    m.fill((np.abs(Y - 1) < 5) & (np.abs(X + 6) < 12) & (Z > 8) & (Z < 9.5), "ember")
    n = noise(m, 1.1, 5)
    m.fill((m.g == V.M["ember"]) & (n > 0.6), "fire_yellow")
    m.fill((m.g == V.M["ember"]) & (n < 0.34), "soot")
    for x in (-17, 5):
        for s in (-1, 1):
            m.bar((x, 1 + s * 3.4, 7), (x, 1 + s * 5, 0), 0.6, "opt_iron")
    for x in np.arange(-18, 7, 1.6):
        m.bar((x, -5, 11.7), (x, 7, 11.7), 0.28, "bare_metal")
    for k in range(7):                                                         # skewers
        x = -16 + k * 3.2
        m.bar((x, -7.5, 12.4), (x, 5, 12.4), 0.3, "wood_warm")
        for q in range(4):
            m.dot(x, -3.4 + q * 2.4, 12.7, ("rusty", "leaf2", "wood_warm2", "war_red2")[(q + k) % 4] if q % 2 else "bark", 1.05)
    m.block(11, -4, 0, 21, 6, 9, "wood_warm2", 0.4)
    for z in (2.6, 5.6):
        m.box(10.9, -4.2, z, 21.1, -3.7, z + 0.6, "bark2")
    m.box(12, -3, 8.5, 20, 5, 9, "dark")
    for _ in range(9):
        m.dot(rnd.uniform(13, 19), rnd.uniform(-2, 4), 9.2, rnd.choice(("leaf2", "war_red", "ochre")), 1.2)
    m.bar((14, 4, 9), (14, 4, 15), 1.2, "war_red")
    m.dot(14, 4, 15.6, "opt_yellow", 0.8)
    return m


def build_wok():
    """A counter with a wok on the flame and towers of bamboo steamers."""
    m = V.Model(46, 20, 30)
    m.block(-20, -6, 0, 20, 6, 10, "gunmetal2", 0.8)
    for x in (-19, -6, 7):
        m.sink(x, x + 12, 1.6, 8, -6, 0.5, "war_red2")
        m.box(x + 5, -6.3, 7, x + 7, -5.7, 7.6, "brass")
    m.block(-21, -7, 10, 21, 7, 11.2, "wood_warm", 0.6)
    m.cylinder((-12, 0, 11.2), 4.4, 1.6, "z", "opt_iron")
    m.cylinder((-12, 0, 12.8), 3.6, 0.5, "z", "jet_blue")
    m.cylinder((-12, 0, 13.2), 3.4, 3.0, "z", "gunmetal", r2=6.2)
    m.cylinder((-12, 0, 14.6), 4.6, 1.8, "z", "ochre2", r2=5.4)
    rnd = random.Random(3)
    for _ in range(22):
        a, q = rnd.uniform(0, TAU), rnd.uniform(0, 4.6)
        m.dot(-12 + math.cos(a) * q, math.sin(a) * q, 16.5, rnd.choice(("leaf2", "ochre", "war_red", "ochre", "fabric_oat")), 0.7)
    m.bar((-6, -1, 16), (0, -3.4, 18.6), 0.55, "wood_warm2")
    for x, n in ((3, 4), (12, 3)):
        for k in range(n):
            z = 11.2 + k * 3.2
            m.cylinder((x, 0.6, z), 4.2, 2.8, "z", "wood_warm" if k % 2 else "fabric_oat2")
            m.cylinder((x, 0.6, z + 2.3), 4.5, 0.7, "z", "wood_warm2")
        z = 11.2 + n * 3.2
        for q in range(5):
            m.dot(x + math.cos(q * 1.26) * 2.2, 0.6 + math.sin(q * 1.26) * 2.2, z + 0.2, "helix_white", 1.2)
    for z, x in ((11.2, 18.6),):
        m.cylinder((x, -3, z), 1.2, 4, "z", "war_red")
        m.cylinder((x, 1, z), 1.2, 4, "z", "ochre")
    m.box(-20, -7.3, 10.2, 20, -6.8, 10.8, "neon_red2")
    return m


def build_bar():
    """The rich quarter's: marble, chrome, cakes under glass."""
    m = V.Model(50, 20, 24)
    m.block(-22, -6, 0, 22, 6, 1.4, "corv_gold2", 1.4)
    m.block(-22, -6, 1.4, 22, 6, 10, "corv_navy", 1.4)
    for x in np.arange(-20.5, 21, 2.4):
        m.box(x, -6.2, 2.4, x + 0.5, -5.7, 9.2, "corv_gold")
    m.block(-23, -7, 10, 23, 7, 11.2, "helix_white", 1.4)
    m.box(-21, -6.6, 9.4, 21, -6.1, 9.9, "lamp_amber")
    m.block(-19, -1, 11.2, -7, 5, 18, "bare_metal", 1.0)                       # the machine
    m.block(-19.4, -2, 18, -6.6, 5.4, 19.2, "corv_gold", 1.0)
    m.sink(-18, -8, 13, 16.6, -1, 0.5, "dark")
    for x in (-15.5, -10.5):
        m.bar((x, -1.4, 15.8), (x, -3, 15), 0.6, "steel")
        m.cylinder((x, -3, 11.2), 1.2, 1.6, "z", "helix_white2")
    for x in (-17, -14, -11, -8.6):
        m.cylinder((x, 2, 19.2), 1.1, 1.3, "z", "helix_white")
    m.block(0, -3.4, 11.2, 17, 4, 11.8, "corv_gold", 0.6)
    for i, x in enumerate((2.6, 6.6, 10.6, 14.6)):
        c = ("oru_orchid", "wood_warm2", "helix_white", "leaf3")[i]
        m.cylinder((x, 0, 11.8), 1.5, 2, "z", c)
        m.cylinder((x, 0, 13.8), 1.2, 0.6, "z", "helix_white")
        m.dot(x, 0, 14.8, "war_red", 0.6)
    X, Y, Z = m._grid()                                                        # just the edges of the glass
    ex, ey = (np.abs(X - 8.5) > 8) & (np.abs(X - 8.5) < 8.5), (np.abs(Y - 0.3) > 3.2) & (np.abs(Y - 0.3) < 3.7)
    m.fill(ex & ey & (Z > 11.8) & (Z < 17.5), "bare_metal")
    m.fill((ex | ey) & (np.abs(X - 8.5) < 8.5) & (np.abs(Y - 0.3) < 3.7) & (Z > 17) & (Z < 17.6), "bare_metal")
    m.cylinder((20, 1, 11.2), 1.3, 3, "z", "helix_white2")
    for k in range(5):
        m.bar((20, 1, 14), (20 + math.cos(k * 1.3) * 1.8, 1 + math.sin(k * 1.3) * 1.8, 18), 0.35, "leaf2")
        m.dot(20 + math.cos(k * 1.3) * 1.8, 1 + math.sin(k * 1.3) * 1.8, 18.4, "oru_orchid", 0.8)
    return m


def sweeper(k):
    """Faces +x."""
    m = V.Model(26, 22, 14)
    m.block(-9, -6, 1.6, 7, 6, 7, "helix_white", 2.6)
    m.block(-7, -4.6, 7, 4, 4.6, 9, "steel", 2.0)
    m.box(-9.3, -3, 4, -8.6, 3, 5.4, "red_glow_dim")
    m.block(4, -4, 4, 7.6, 4, 6.4, "umbra_black", 0.6)
    for s in (-1, 1):
        m.dot(7.6, s * 2.2, 5.2, "cyan", 0.8)
        m.cylinder((8.4, s * 5.6, 0), 1.0, 2.6, "z", "gunmetal")
        for q in range(8):
            a = q * TAU / 8 + k * TAU / 16
            m.bar((8.4, s * 5.6, 0.8), (8.4 + math.cos(a) * 3.9, s * 5.6 + math.sin(a) * 3.9, 0.3), 0.42, "teal2")
        for x in (-5.5, 1.5):
            m.cylinder((x, s * 5.6 - 0.7, 1.8), 1.8, 1.4, "y", "umbra_black2")
    m.box(-6, -4.7, 7.6, 3, -4.4, 8.2, "teal_glow")
    m.box(-6, 4.4, 7.6, 3, 4.7, 8.2, "teal_glow")
    m.cylinder((-1.5, 0, 9), 1.4, 1.0, "z", "gunmetal2")
    m.dot(-1.5, 0, 10.6, "lamp_amber", 1.0)
    return m


LEAN = (("", 0.12), ("_w0", -0.35), ("_w1", 1.0))
MODELS = {
    "lit_poor": lambda: litter("poor", 0), "lit_poor_v2": lambda: litter("poor", 1), "lit_poor_v3": lambda: litter("poor", 2), "lit_poor_v4": lambda: litter("poor", 3),
    "lit_dock": lambda: litter("dock", 0), "lit_dock_v2": lambda: litter("dock", 1),
    "lit_mid": lambda: litter("mid", 0), "lit_mid_v2": lambda: litter("mid", 1),
    "lit_rich": lambda: litter("rich", 0), "lit_rich_v2": lambda: litter("rich", 1),
    "bags": lambda: bags(0), "bags_v2": lambda: bags(1), "skip": build_skip, "scrap": build_scrap, "bin": build_bin, "tub": build_tub, "table": build_table,
    "leak": build_leak, "spout": build_spout, "vent": build_vent, "puddle": lambda: puddle(0), "puddle_v2": lambda: puddle(1), "pail": build_pail,
    "rack": build_rack, "drum": build_drum, "wok": build_wok, "bar": build_bar,
    "sweeper": lambda: sweeper(0), "sweeper_f1": lambda: sweeper(1),
}
for _k in range(4):
    MODELS["drip" + ("_f%d" % _k if _k else "")] = lambda k=_k: drip(k)
for _v in range(2):
    for _n, _l in LEAN:
        MODELS["wash_%s%s" % ("ab"[_v], _n)] = lambda v=_v, q=_l: wash(v, q)
        MODELS["rail_%s%s" % ("ab"[_v], _n)] = lambda v=_v, q=_l: rail(v, q)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)
    for n, make in MODELS.items():
        if args and not any(n.startswith(a) for a in args):
            continue
        m = make()
        m.extra["true_shade"] = True
        man = m.export("vx_we_" + n, **kw)
        print(n, m.g.shape, "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
