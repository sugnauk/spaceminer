"""The Stiltwalker, and the wood it stands in.

A beast on six legs as long as trees, in loose parts the game poses itself
(godot/src/art/limbs.gd, strung together by
godot/src/planets/giants/stilt_body.gd). Asleep it draws its legs together
under a crown of leaves, and is the biggest tree in the wood. Parts of a limb
lie along x from the joint they turn on, front at +x.

    thigh, cap, shank, knot, foot   a leg from hip to ground; cap: the horned bone
                     on its knee, knot: the joint above the foot, which is what
                     can be broken (knot_x: broken)
    spear            a front foot, longer, all bone at its point
    toes, toes_f     root claws round a foot: spread on the ground, folded
    stump            what is left below a knee once the leg is off
    waist            the body all six legs hang from
    seg_0..6         its back, front to rear: seven plates, each over the next
    neck, head[_x][_s]   _x: half the mask gone, _s: eyes shut
    antler_0..1[_x], jaw[_x]
    leaf_0..2, vine_0..1   its crown asleep, and what hangs off it
    tree_0..1[_c|_r] great dead trees (_c split, _r a stump), log what falls
    knock, knock_x   the bait: a clapper that beats like another one walking
    hole, wreck, rub the three signs
    chip_0..3, fly_0..2   splinters, and leaves in the air
    fang             the trophy

Style: this is the design Angus picked as the bar. Bark in few dark tones that
runs on in long ropes from part to part, bone only where it bends, moss on what
faces the sky, amber for light. No two thorns alike, some snapped off.

    python3 art/voxel/pipeline/giant_stilt.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_ray import Fine
from giant_worm import tube

BARK, BARK2, BARK3, RIM, RIDGE = "sw_bark", "sw_bark2", "sw_bark3", "sw_rim", "sw_ridge"
BONE, BONE2, BONE3 = "sw_bone", "sw_bone2", "sw_bone3"
MOSS, MOSS2, MOSS3 = "sw_moss", "sw_moss2", "sw_moss3"
LEAF, LEAF2, LEAF3, LEAF4 = "sw_leaf", "sw_leaf2", "sw_leaf3", "sw_leaf4"
GLOW, GLOW2, GLOW3, PUPIL = "sw_glow", "sw_glow2", "sw_glow3", "sw_pupil"
GUM, GUM2, WOOD, WOOD2 = "sw_gum", "sw_gum2", "sw_wood", "sw_wood2"
SOIL, SOIL2, FUNGUS, ROPE, DEEP = "sw_soil", "sw_soil2", "sw_fungus", "sw_rope", "sw_deep"

TH, SH, FT, SP = 72.0, 113.0, 70.0, 80.0      # thigh, shank, foot, spear: joint to joint


def flow(x, at, vals):
    """A smooth curve through vals at places `at`."""
    x = np.asarray(x, float)
    k = np.clip(np.searchsorted(at, x) - 1, 0, len(at) - 2)
    a, v = np.asarray(at, float), np.asarray(vals, float)
    f = np.clip((x - a[k]) / (a[k + 1] - a[k]), 0, 1)
    f = f * f * (3 - 2 * f)
    return v[k] * (1 - f) + v[k + 1] * f


def grain(m, on, a, x, q, seed, strands=7, twist=0.022):
    """Bark: long ropes of root running down it, dark between them."""
    n = noise3(m.g.shape, 26, seed)
    s = np.cos(strands * (a + twist * x + 1.1 * (n - 0.5)))
    fine = noise3(m.g.shape, 7, seed + 1)
    m.fill(on, BARK)
    m.fill(on & (s > 0.62), BARK3)
    m.fill(on & (s > 0.93) & (fine > 0.42), RIDGE)
    m.fill(on & (s < -0.42), BARK2)
    m.fill(on & (s < -0.90), RIM)


def rope(a, x, shape, seed, strands=7, twist=0.022):
    """How far those ropes stand out, -1..1."""
    return np.cos(strands * (a + twist * x + 1.1 * (noise3(shape, 26, seed) - 0.5)))


def trunk(m, x0, L, at, rs, ax, seed, dome=(8.0, 8.0), deep=0.10):
    """A length of leg along x, from x0 on, its middle ax up. Returns the grid
    it was drawn from: how far along, the angle round it (0 on top), how far
    out (1 at the skin), and what is solid."""
    X, Y, Z = m._grid()
    x = X - x0
    r = flow(x, at, rs)
    a = np.arctan2(Y, Z - ax)
    end = np.sqrt((np.clip(-x, 0, 99) / dome[0]) ** 2 + (np.clip(x - L, 0, 99) / dome[1]) ** 2)
    s = rope(a, x, m.g.shape, seed)
    q = np.sqrt((np.sqrt(Y ** 2 + (Z - ax) ** 2) / (r * (1 + deep * (s - 0.3)))) ** 2 + end ** 2)
    on = q < 1
    grain(m, on, a, x, q, seed)
    return x, a, q, on, r


def moss(m, on, seed, least=0.5):
    """Moss lying on the solid cells `on`, thick, in clumps."""
    n = noise3(m.g.shape, 9, seed)
    f = noise3(m.g.shape, 2.6, seed + 1)
    grow = on & (n > least)
    m.fill(grow, MOSS)
    m.fill(grow & (f > 0.60), MOSS2)
    m.fill(grow & (f < 0.30), MOSS3)


def thigh(_=None):
    m = V.Model(100, 38, 40)
    ax, x0 = 17.0, -36.0
    x, a, q, on, r = trunk(m, x0, TH, (0, 18, 44, 72), (13.6, 11.6, 9.0, 10.4), ax, 11)
    # moss along the top of it, in cushions
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 11, 14)
    lump = 0.10 + 0.34 * np.clip(n - 0.34, 0, 1)
    top = (np.abs(a) < 0.95 + 0.5 * (n - 0.5)) & (q < 1 + lump) & (q > 0.9) & (x > 4) & (x < 62 + 12 * n)
    moss(m, top, 15, 0.36)
    for i, (px, sd, L) in enumerate(((20, 1, 9), (34, -1, 6.5), (49, 1, 5))):          # snapped twigs
        p = np.array((x0 + px, sd * 8.5, ax + 5))
        tube(m, [p, p + (L * 0.5, sd * L * 0.6, L * 0.45), p + (L * 1.1, sd * L * 0.8, L * 0.9)], [2.4, 1.6, 0.6 if i else 1.1], [BARK, BARK3], n=9)
    return m


def cap():
    """The knee: bark swollen over the joint, a low helm of bone grown on it."""
    m = V.Model(44, 40, 46)
    X, Y, Z = m._grid()
    ax = 20.0
    n = noise3(m.g.shape, 9, 21)
    d = np.sqrt((X / 13.0) ** 2 + (Y / 11.6) ** 2 + ((Z - ax) / 12.4) ** 2)
    a = np.arctan2(Y, X)
    s = np.cos(8 * a + 0.2 * (Z - ax) + 2 * (n - 0.5))
    on = d < 1 + 0.05 * s
    m.fill(on, BARK)
    m.fill(on & (s > 0.55), BARK3)
    m.fill(on & (s < -0.5), BARK2)
    m.fill(on & (s < -0.92), RIM)
    # the helm: longer down the outside, its edge in uneven tongues
    edge = 0.40 - 0.030 * X + 0.17 * np.sin(a * 4 + 1.2) + 0.5 * (n - 0.5)
    helm = (d < 1.13) & (d > 0.84) & ((Z - ax) / 12.4 > edge)
    m.fill(helm, BONE)
    m.fill(helm & ((Z - ax) / 12.4 < edge + 0.20), BONE2)
    m.fill(helm & (np.abs(Y - 2.2 * np.sin(X * 0.3)) < 0.6), BONE3)
    tube(m, [(3, 0, ax + 11), (8, 0, ax + 17), (16, 1, ax + 20)], [4.6, 3.1, 0.7], [BONE2, BONE, BONE], n=14)
    tube(m, [(-6, 6, ax + 6), (-11, 10, ax + 9), (-17, 12, ax + 9)], [3.6, 2.4, 0.8], [BARK2, BARK3], n=11)
    tube(m, [(-3, -8, ax + 5), (-6, -13, ax + 7)], [3.2, 2.0], [BARK2, BARK3], n=7)                            # and one that broke
    return m


def shank(_=None):
    m = V.Model(136, 30, 30)
    ax, x0 = 15.0, -56.5
    x, a, q, on, r = trunk(m, x0, SH, (0, 22, 70, 113), (11.6, 9.2, 7.4, 8.6), ax, 31, (8.5, 7.0))
    n = noise3(m.g.shape, 10, 33)
    top = (np.abs(a) < 0.7 + 0.5 * (n - 0.5)) & (q < 1.0 + 0.22 * n) & (q > 0.9) & (x > 6) & (x < 40)
    moss(m, top, 34, 0.55)
    # lichen, pale, up one side
    m.fill(on & (q > 0.9) & (np.abs(a - 1.7) < 0.5) & (n > 0.66), "sw_bone3")
    return m


def stump(_=None):
    """A leg snapped off below the knee: split timber, amber running out."""
    m = V.Model(74, 30, 30)
    ax, x0 = 15.0, -24.0
    x, a, q, on, r = trunk(m, x0, 40.0, (0, 22, 40), (11.6, 9.2, 8.6), ax, 31, (8.5, 5.0))
    cut = 33 + 9 * np.sin(a * 3 + 1) + 13 * (noise3(m.g.shape, 5, 41) - 0.5)
    m.fill(on & (x > cut), 0)
    X, Y, Z = m._grid()
    raw = on & (x > cut - 5) & (x <= cut) & (q < 0.86)
    m.fill(raw, WOOD2)
    m.fill(raw & (noise3(m.g.shape, 3, 42) > 0.5), WOOD)
    m.fill(raw & (q < 0.36), GLOW2)
    m.fill(raw & (q < 0.20), GLOW)
    rng = np.random.default_rng(43)
    for i in range(11):
        b = rng.uniform(0, math.tau)
        k = rng.uniform(4.5, 7.6)
        p = np.array((x0 + 27, math.cos(b) * k, ax + math.sin(b) * k))
        L = rng.uniform(7, 21)
        m.bar(p, p + (L, math.cos(b) * 1.6, math.sin(b) * 1.6), 1.7, (WOOD, WOOD2, BARK3)[i % 3], r2=0.35)
    return m


def knot(gone=False):
    """The joint above the foot: two cuffs of bone, and its light between them
    behind a few old roots. The one place on a leg worth a bullet."""
    m = V.Model(44, 36, 36)
    X, Y, Z = m._grid()
    ax = 17.0
    n = noise3(m.g.shape, 7, 51)
    a = np.arctan2(Y, Z - ax)
    R = np.hypot(Y, Z - ax)
    core = (R < 9.8 - 0.030 * X * X * 0.5) & (np.abs(X) < 11)
    m.fill(core, BARK2 if gone else GLOW3)
    if gone:
        m.fill(core & (n > 0.55), GUM2)
        for i, b in enumerate((0.2, 1.9, 3.7)):
            p = np.array((-2 + i * 2, math.sin(b) * 8, ax + math.cos(b) * 8))
            m.bar(p, p + (4 - i * 3, math.sin(b) * 5, math.cos(b) * 5), 2.4, BONE2, r2=0.7)
        return m
    m.fill(core & (n > 0.36), GLOW2)
    m.fill(core & (np.abs(X - 1.5 * np.sin(a * 2)) < 2.4 + 2 * (n - 0.5)), GLOW)
    for sd, w, r0 in ((-1, 5.2, 12.0), (1, 4.6, 10.6)):                  # the cuffs, swollen, their edges worn
        c = sd * (7.8 + 0.9 * np.sin(a * 2 + sd))
        lip = 0.7 * np.sin(a * 5 + 2 * sd) + 1.6 * (n - 0.5)
        q = np.sqrt(((X - c) / (w + lip)) ** 2 + (R / (r0 + 0.3 * np.sin(a * 7))) ** 6)
        on = q < 1
        m.fill(on, BONE)
        m.fill(on & (np.abs(X - c) > (w + lip) * 0.62), BONE2)
        m.fill(on & (np.abs(np.sin(a * 3.5 + sd)) < 0.07), BONE3)
    for i in range(7):                                                   # the roots across the light
        b = i * math.tau / 7 + 0.35 * math.sin(i * 2.1)
        k = 10.3
        m.bar((-8, math.sin(b) * k, ax + math.cos(b) * k), (8, math.sin(b + 0.35) * (k - 0.8), ax + math.cos(b + 0.35) * (k - 0.8)), 1.5 + 0.5 * (i % 2), BARK3 if i % 2 else BARK)
    tube(m, [(-10, 6, ax - 8), (-14, 10, ax - 11), (-19, 11, ax - 12)], [2.8, 1.9, 0.6], [BONE2, BONE], n=9)
    return m


def foot(long=False):
    """From the joint to the ground: bark that thins and ends in bone."""
    m = V.Model(104, 26, 26)
    L = SP if long else FT
    ax, x0 = 13.0, -40.0
    at, rs = ((0, 14, 44, 80), (8.4, 7.4, 5.8, 0.7)) if long else ((0, 14, 46, 70), (8.4, 7.0, 5.8, 1.3))
    x, a, q, on, r = trunk(m, x0, L, at, rs, ax, 61, (6.5, 1.0), 0.08)
    n = noise3(m.g.shape, 8, 63)
    edge = (30 if long else 52) + 5 * np.sin(a * 3 + 0.5) + 9 * (n - 0.5)
    tip = on & (x > edge)
    m.fill(tip, BONE)
    m.fill(tip & (rope(a, x, m.g.shape, 61) < -0.45), BONE2)
    m.fill(tip & (x < edge + 2.2), BONE3)
    if long:                                                             # chipped along one side
        m.fill(tip & (np.abs(a - 1.4) < 0.5) & (np.abs(x - 52) < 2.6) & (q > 0.6), 0)
        m.fill(tip & (x > 60) & (n > 0.68), BONE2)
    return m


def toes(folded=False):
    m = V.Model(74, 24, 26) if folded else V.Model(78, 78, 30)
    rng = np.random.default_rng(71)
    for k in range(6):
        b = k * math.tau / 6 + 0.35 + rng.uniform(-0.14, 0.14)
        u = rng.uniform(24, 35)
        v = np.array((math.cos(b), math.sin(b), 0.0))
        w = np.array((-v[1], v[0], 0.0)) * rng.uniform(-5, 5)
        if folded:                                                       # shut round the point, pointing down the leg
            c = np.array((0.0, math.cos(b), math.sin(b)))
            tube(m, [(-26, 0, 13) + c * 5.5, (-14, 0, 13) + c * 7.6, (2, 0, 13) + c * 6.6, (12 + u * 0.4, 0, 13) + c * 2.4], [4.0, 4.6, 3.4, 0.9], [BARK2, BARK, BARK3], n=18)
            continue
        tube(m, [v * 2 + (0, 0, 25), v * 7 + (0, 0, 15), v * 15 + w * 0.4 + (0, 0, 8.0), v * u * 0.75 + w + (0, 0, 4.6), v * u + w * 1.4 + (0, 0, 0.4)], [4.4, 5.4, 4.6, 3.2, 1.0],
             [BARK2, BARK, BARK, BARK3, BARK3], n=22)
        tube(m, [v * 6 + (0, 0, 18), v * 13 + w * 0.4 + (0, 0, 11.6), v * u * 0.6 + w * 0.8 + (0, 0, 8)], [1.6, 1.6, 0.8], RIDGE, n=12)
    if not folded:
        m.fill(np.broadcast_to(m._grid()[2] < 0, m.g.shape), 0)
    return m


# --------------------------------------------------------------------- body


HIPS = ((30, 17), (4, 21), (-22, 18))          # where the legs hang, front to rear: along, out


def waist():
    m = V.Model(94, 72, 45)
    X, Y, Z = m._grid()
    ax = 19.0
    n = noise3(m.g.shape, 14, 81)
    a = np.arctan2(Y, Z - ax)
    d = np.sqrt((X / 42.0) ** 2 + (Y / 23.0) ** 2 + ((Z - ax) / 16.5) ** 2)
    s = np.cos(9 * (a + 0.02 * X + 0.8 * (n - 0.5)))
    on = d < 1 + 0.05 * s
    grain(m, on, a, X, d, 81, 9, 0.02)
    m.fill(on & (np.abs(a) > 2.2) & (n > 0.4), GUM2)                     # its underside
    seam = np.abs(np.abs(Y) - 5 - 3 * np.sin(X * 0.13)) < 1.0
    m.fill(on & (np.abs(a) > 2.2) & seam, GLOW2)
    for hx, hy in HIPS:                                                  # a swelling for each hip
        for sd in (-1, 1):
            c = np.array((hx, sd * hy, ax + 1.5))
            e = np.sqrt(((X - c[0]) / 13.5) ** 2 + ((Y - c[1]) / 13.0) ** 2 + ((Z - c[2]) / 13.5) ** 2)
            b = np.arctan2(Y - c[1], X - c[0])
            hub = e < 1 + 0.06 * np.cos(b * 7)
            m.fill(hub & (d > 0.86), BARK)
            m.fill(hub & (d > 0.86) & (np.cos(b * 7 + 2 * n) > 0.6), BARK3)
            m.fill(hub & (d > 0.86) & (np.cos(b * 7 + 2 * n) < -0.7), BARK2)
    # a ridge of bone down the middle, low and worn
    for i, x in enumerate(range(-30, 34, 11)):
        h = (4, 2.5, 5, 3, 5, 2)[i]
        tube(m, [(x + 5, 0.6 * (i % 2), ax + 14.5), (x - 2, 0, ax + 15 + h), (x - 7, 0, ax + 15.5 + h * 1.4)], [3.6, 2.6, 0.8 if i != 3 else 1.6], [BONE3, BONE2, BONE], n=10)
    top = (np.abs(Y) < 19) & (d < 1.10 + 0.10 * n) & (d > 0.9) & (Z > ax + 6) & (np.abs(Y) > 3)
    moss(m, top, 84, 0.56)
    return m


SEG_W = (24.0, 29.0, 32.5, 33.0, 30.0, 24.5, 17.0)
SEG_H = (17.0, 20.0, 22.5, 23.0, 21.0, 17.0, 12.5)


def seg(k):
    """One length of its back: soft underneath, roofed in a plate that laps
    over the one behind it, its edge bone, thorns out to the sides."""
    m = V.Model(62, 92 if k < 5 else 72, 58)
    X, Y, Z = m._grid()
    ax = 20.0
    w, h = SEG_W[k], SEG_H[k]
    n = noise3(m.g.shape, 13, 91 + k)
    a = np.arctan2(Y / w, (Z - ax) / h)
    d = np.sqrt((X / 15.5) ** 2 + (Y / (w * 0.92)) ** 2 + ((Z - ax) / (h * 0.92)) ** 2)
    m.fill(d < 1, BARK2)
    m.fill((d < 1) & (np.abs(a) > 1.9), GUM2)
    m.fill((d < 1) & (np.sin(X * 1.1 + 2 * n) > 0.7) & (np.abs(a) > 1.4), RIM)
    # the plate: rises and widens to its rear edge, which is scalloped
    t = np.clip((14.0 - X) / 32.0, 0, 1)                                 # 0 at its front, 1 at the rear edge
    edge = -15.5 - 4.5 * np.cos(a * 2.0) + 2.6 * np.sin(a * 5 + k)
    out = 0.90 + 0.17 * t ** 1.4
    q = np.sqrt((Y / w) ** 2 + ((Z - ax) / h) ** 2)
    roof = np.broadcast_to((q < out + 0.0) & (q > out - 0.15) & (np.abs(a) < 1.95) & (X < 15) & (X > edge), m.g.shape)
    keel = np.cos(a * 6 + 0.9 * np.sin(X * 0.06) + 1.2 * (n - 0.5))
    m.fill(roof, BARK)
    m.fill(roof & (keel > 0.55), BARK3)
    m.fill(roof & (keel > 0.93) & (n > 0.4), RIDGE)
    m.fill(roof & (keel < -0.72), BARK2)
    # a rim of bone, thick at the sides, worn to nothing over the top
    lip = roof & (X < edge + 0.6 + 4.2 * np.clip(np.abs(a) / 1.5, 0, 1) ** 0.8 + 3.4 * (n - 0.5))
    m.fill(lip, BONE)
    m.fill(lip & (X > edge + 2.6), BONE2)
    m.fill(lip & (np.abs(np.sin(a * 6.5 + k * 2)) < 0.10), BONE3)
    m.fill(roof & ~lip & (X < edge + 6.5), RIM)
    # moss down the middle, heaped where it lies deepest
    lump = np.sqrt(((X - 1) / 13.0) ** 2 + (Y / (w * 0.36)) ** 2)
    heap = np.broadcast_to((lump < 0.75 + 0.6 * n) & (q >= out - 0.05) & (q < out + 0.26 * np.sqrt(np.clip(1.15 - lump, 0, 1))) & (Z > ax), m.g.shape)
    moss(m, heap, 95 + k, 0.10)
    # thorns, no two the same
    rng = np.random.default_rng(120 + k)
    for sd in (-1, 1):
        L = rng.uniform(0.65, 1.25) * (17 if k < 6 else 12)
        up = rng.uniform(0.3, 1.0)
        y, z = sd * w * 0.90, ax + h * 0.36
        tube(m, [(-4, y, z), (-11 - L * 0.2, y + sd * L * 0.30, z + L * 0.22 * up), (-14 - L * 0.52, y + sd * L * 0.34, z + L * 0.85 * up)], [4.4, 3.2, 0.7], [BONE3, BONE2, BONE, BONE], n=18, cut=1.0)
        if k in (1, 4) and sd == (1 if k == 1 else -1):                  # and one gone, long ago
            m.fill((X < -14) & (Y * sd > w * 0.95) & (Z > z), 0)
    if k == 6:                                                           # its tail end: a few roots, trailing
        for i, (y, z, L) in enumerate(((0, 4, 15), (7, 1, 11), (-8, 0, 13))):
            tube(m, [(-6, y * 0.6, ax + z), (-14, y, ax + z + 1), (-15 - L * 0.8, y * 1.5, ax + z - 4 + i * 4)], [4.2, 2.8, 0.6], [BARK2, BARK3, BARK3], n=12)
    return m


def neck():
    m = V.Model(44, 40, 36)
    X, Y, Z = m._grid()
    ax = 17.0
    a = np.arctan2(Y, Z - ax)
    n = noise3(m.g.shape, 8, 131)
    fold = 0.05 * np.sin(X * 1.05 + 1.2 * np.cos(a))
    d = np.sqrt((X / 17.0) ** 4 + ((Y / 16.0) ** 2 + ((Z - ax) / 14.0) ** 2) ** 2) ** 0.5
    on = d < 1 + fold
    m.fill(on, BARK2)
    m.fill(on & (fold > 0.02), BARK)
    m.fill(on & (fold > 0.042) & (n > 0.4), BARK3)
    m.fill(on & (np.abs(a) > 2.1), GUM2)
    return m


EYES = ((32, 8.0, 5, 2.5), (27, 16.0, 7.5, 5.4), (15, 23.0, 7.0, 3.1), (17, 11.5, 15.0, 2.2))


def head(broken=False, shut=False):
    """A smooth mask of bone over dark bark, four eyes a side along one curve,
    a crest down the middle, the mouth under it."""
    m = V.Model(80, 66, 46)
    X, Y, Z = m._grid()
    ax = 20.0
    x, y, z = X, Y, Z - ax
    n = noise3(m.g.shape, 13, 141)
    ay = np.abs(y)
    a = np.arctan2(y, z)
    q = (np.abs(x / 32.0) ** 2.4 + np.abs(y / 28.0) ** 2.4 + np.abs((z + 3) / 17.0) ** 2.4) ** (1 / 2.4)
    s = np.cos(9 * a + 0.12 * x + 2 * (n - 0.5))
    on = q < 1 + 0.03 * s
    m.fill(on, BARK)
    m.fill(on & (s > 0.6), BARK3)
    m.fill(on & (s < -0.6), BARK2)
    # the mouth, under the front
    mouth = np.sqrt(((x - 24) / 13.0) ** 2 + (y / 13.0) ** 2 + ((z + 13) / 9.0) ** 2)
    m.fill(mouth < 1, GUM)
    m.fill(mouth < 0.72, GUM2)
    m.fill((mouth < 1.0) & (np.abs(np.sin(np.arctan2(y, x - 22) * 6)) < 0.22) & (mouth > 0.7), GUM2)
    for i in range(9):                                                   # little teeth all round it
        b = -1.5 + i * 0.375
        p = np.array((23 + 13.0 * math.cos(b), 13.0 * math.sin(b), ax - 13.5))
        L = 4.0 + 3.0 * ((i * 5) % 4) / 3
        m.bar(p, p + (0.5, 0, -L), 1.5, BONE2, r2=0.4)
    # the mask: a shell of bone that ends in a clean curve behind
    k = (np.abs((x - 4) / 33.0) ** 2.5 + np.abs(y / 26.5) ** 2.5 + np.abs((z - 1) / 17.5) ** 2.5) ** (1 / 2.5)
    back = -15 + 11.0 * (ay / 26) ** 2 - 5.0 * np.exp(-(ay / 5.0) ** 2)
    low = -3.0 - 4.0 * np.clip((x - 6) / 28, 0, 1) + 5 * np.clip((6 - x) / 20, 0, 1)
    shell = np.broadcast_to((k < 1.03) & (k > 0.86) & (x > back) & (z > low), m.g.shape)
    gone = np.zeros(m.g.shape, bool)
    if broken:                                                           # its left cheek and brow are off
        gone = shell & (y + 0.5 * (x - 10) + 14 * (n - 0.5) < -5 + 3 * np.sin(x * 0.7))
    mask = shell & ~gone
    m.fill(mask, BONE)
    line = np.sin(ay * 0.42 + 0.05 * x + 1.5 * (n - 0.5))
    m.fill(mask & (line > 0.965), BONE2)                                 # long faint lines run back over it
    m.fill(mask & ((x < back + 2.2) | (z < low + 1.8)), BONE2)
    m.fill(mask & (np.abs(y - 0.10 * (x - 6) - 7 * np.sin(x * 0.09 + 1)) < 0.55) & (y > 3) & (x < 14), BONE3)      # a crack in it
    if broken:
        m.fill(gone, 0)
        raw = gone | ((k < 0.90) & (k > 0.80) & np.broadcast_to((x > back) & (z > low), m.g.shape) & np.roll(gone, 3, axis=2))
        inner = np.broadcast_to((k < 0.92) & (x > back) & (z > low), m.g.shape) & (y + 0.5 * (x - 10) + 14 * (n - 0.5) < -5 + 3 * np.sin(x * 0.7))
        m.fill(inner & (k > 0.74), GUM2)
        m.fill(inner & (k > 0.74) & (noise3(m.g.shape, 5, 143) > 0.55), GUM)
        v = np.abs(noise3(m.g.shape, 10, 144) - 0.5)
        m.fill(inner & (k > 0.80) & (v < 0.035), GLOW2)
        m.fill(inner & (k > 0.84) & (v < 0.014), GLOW)
        del raw
    # crest
    for i in range(24):
        cx = -14 + i * 1.75
        cz = 1 + 17.5 * (max(0.0, 1 - abs((cx - 4) / 33.0) ** 2.5)) ** (1 / 2.5)
        m.bar((cx, 0, ax + cz - 0.6), (cx + 1.8, 0, ax + cz - 0.8), 1.9 - 0.045 * i, BARK2)
    # the eyes, in sockets of bark
    for sd in (-1, 1):
        for i, (ex, ey, ez, r) in enumerate(EYES):
            c = np.array((ex, sd * ey, 0.0))
            far = abs((ex - 4) / 33.0) ** 2.5 + abs(ey / 26.5) ** 2.5
            zz = 1 + 17.5 * max(0.02, 1 - far) ** (1 / 2.5) if ez > 6 else ez
            zz = min(zz, ez + 3.5)
            nrm = np.array(((ex - 4) / 33.0 * 1.0, sd * ey / 26.5 * 1.0, zz / 17.5 * 0.9))
            nrm = nrm / np.linalg.norm(nrm)
            p = np.array((c[0], c[1], ax + zz)) - nrm * (1.4 if r > 4 else 0.6)
            D = np.sqrt((X - p[0]) ** 2 + (Y - p[1]) ** 2 + (Z - p[2]) ** 2)
            m.fill(D < r + 1.1, BARK2)
            m.fill((D < r + 1.1) & (noise3(m.g.shape, 4, 145) > 0.55), BARK)
            g = p + nrm * 2.6
            D = np.sqrt((X - g[0]) ** 2 + (Y - g[1]) ** 2 + (Z - g[2]) ** 2)
            if shut:
                m.fill(D < r + 0.2, BARK)
                if r > 3:
                    m.fill((D < r + 0.35) & (np.abs(Z - g[2] + 0.4 * r) < 0.5), RIM)
                continue
            m.fill(D < r, GLOW2)
            f = g + nrm * r * 0.52
            m.fill((D < r + 0.05) & ((X - f[0]) ** 2 + (Y - f[1]) ** 2 + (Z - f[2]) ** 2 < (r * 0.60) ** 2), GLOW)
            lid = (Z - g[2]) * 0.62 - (np.abs(Y) - abs(g[1])) * 0.70 + (X - g[0]) * 0.10       # a brow of bone, low towards the middle
            m.fill((D < r + 1.5) & (lid > 0.34 * r), BONE if r < 4 else BONE2)
    return m


def antler(k=0, cut=False):
    """Its left one: grows out, up and forward from the root at the origin of
    the box's lower corner."""
    m = V.Model(54, 64, 72)
    o = np.array((9.0, -24.0, 6.0))
    main = [o, o + (-13, 14, 16), o + (-14, 30, 35), o + (-1, 41, 50), o + (12, 44, 58)]
    if k:
        main = [o, o + (-15, 12, 15), o + (-19, 27, 33), o + (-9, 40, 47), o + (1, 46, 53)]
    bark = [BARK2, BARK, BARK, BARK3, RIDGE, BONE3]
    tube(m, main, [6.8, 5.6, 4.4, 2.7, 0.8 if not k else 1.7], bark, n=34, cut=0.42 if cut else 1.0, seed=k)
    if cut:
        tube(m, [o + (-13, 14, 16), o + (-24, 16, 22)], [3.4, 1.8], [BARK, WOOD2], n=8)
        for i in range(5):
            b = i * 1.3
            p = o + (-13.5, 19, 22)
            m.bar(p, p + (math.cos(b) * 3, 3 + i, 5 + 2 * (i % 3)), 1.6, WOOD if i % 2 else WOOD2, r2=0.4)
        return m
    tube(m, [o + (-13, 14, 16), o + (-27, 17, 27), o + (-33, 25, 38)], [4.3, 3.0, 0.7], bark, n=18)
    tube(m, [o + (-14, 29, 34), o + (-26, 36, 44), o + (-28, 43, 55)], [3.4, 2.3, 0.7], bark, n=16)
    if not k:
        tube(m, [o + (-6, 37, 44), o + (4, 32, 52), o + (13, 32, 56)], [2.4, 1.7, 0.6], bark, n=12)
    else:
        tube(m, [o + (-15, 34, 40), o + (-7, 32, 49)], [2.4, 1.6], bark, n=7)
    n = noise3(m.g.shape, 8, 151 + k)
    X, Y, Z = m._grid()
    under = (m.g > 0) & (n > 0.60) & (Z < 40)
    m.fill(under & (noise3(m.g.shape, 3, 152) > 0.45), MOSS)
    for i, (x, y, z, L) in enumerate(((-9, 12, 12, 15), (-16, 24, 27, 11))):      # moss hanging off it
        p = o + (x, y, z)
        m.bar(p, p + (0.5, 0.5, -min(L, p[2] - 0.6)), 1.1, MOSS2 if i else MOSS, r2=0.4)
    return m


def jaw(cut=False):
    """The left one of the pair it grabs with: out from beside the mouth, then
    in to a hook of bone. Hinge at the left end."""
    m = V.Model(96, 50, 40)
    o = np.array((-38.0, -12.0, 25.0))
    pts = [o, o + (13, 13, -1), o + (33, 21, -3), o + (54, 17, -8), o + (70, 3, -15), o + (76, -8, -18)]
    rs = [9.6, 10.4, 10.2, 8.0, 5.0, 0.8]
    if cut:
        tube(m, pts[:4], rs[:4], [BARK2, BARK, BARK], n=26)
        X, Y, Z = m._grid()
        n = noise3(m.g.shape, 4, 162)
        e = X - (o[0] + 41) + 9 * (n - 0.5)
        m.fill((m.g > 0) & (e > 0), 0)
        end = (m.g > 0) & (e > -5)
        m.fill(end, GUM2)
        m.fill(end & (n > 0.55), WOOD2)
        m.fill(end & (np.abs(n - 0.42) < 0.05), GLOW2)
        for i in range(5):
            p = o + (36, 15 + 3 * i, -8 + 2.4 * (i % 4))
            m.bar(p, p + (6 + 3 * (i % 3), -2, 1), 1.7, BONE2 if i % 2 else WOOD, r2=0.4)
        return m
    P = np.asarray(pts, float)
    tube(m, pts[:5], rs[:5], [BARK2, BARK, BARK, BARK], n=44)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 15, 161)
    b = np.arctan2(Z - (o[2] - 4), Y - (o[1] + 15))
    s = np.cos(6 * b + 0.10 * X + 2.4 * (n - 0.5))
    skin = m.g > 0
    m.fill(skin & (s > 0.6), BARK3)
    m.fill(skin & (s > 0.94), RIDGE)
    m.fill(skin & (s < -0.62), BARK2)
    m.fill(skin & (s < -0.95), RIM)
    tube(m, [P[3] + (6, -4, -2), P[4], P[5]], [7.6, 5.6, 0.8], [BONE2, BONE, BONE], n=18)
    m.fill((m.g > 0) & (np.abs(X - (o[0] + 58.5) - 2 * np.sin(b * 3)) < 1.3) & (Y > o[1] + 4), BONE3)
    for i, (x, y, z, L) in enumerate(((26, 11.5, -5, 8), (36, 11.5, -7, 13), (45, 9.0, -9, 7), (53, 5.5, -11, 11))):       # teeth down the inside, uneven
        p = o + (x, y, z)
        m.bar(p + (0, 2, 0), p + (1.5, -L, -1.5), 2.5, BONE, r2=0.5)
        m.bar(p + (0, 2.4, 0), p + (0.3, -0.5, 0), 3.2, BONE3, r2=2.4)
    return m


# ------------------------------------------------------------- leaves, vines


def leaf(k):
    """A bough's worth of leaves: many small lobes, light on top."""
    m = V.Model(66, 62, 46)
    X, Y, Z = m._grid()
    rng = np.random.default_rng(170 + k)
    n = noise3(m.g.shape, 5.0, 171 + k)
    f = noise3(m.g.shape, 2.4, 174 + k)
    lobes = [((rng.uniform(-14, 14), rng.uniform(-13, 13), rng.uniform(13, 27)), rng.uniform(10.5, 15.5)) for _ in range(9)]
    d = np.full(m.g.shape, 9.0)
    up = np.zeros(m.g.shape)
    for c, r in lobes:
        e = np.sqrt((X - c[0]) ** 2 + (Y - c[1]) ** 2 + ((Z - c[2]) * 1.22) ** 2) / r
        here = e < d
        d = np.where(here, e, d)
        up = np.where(here, (Z - c[2]) / r, up)
    on = d < 0.92 + 0.42 * (f - 0.5) + 0.42 * (n - 0.5)
    m.fill(on, LEAF)
    t = up + 0.9 * (n - 0.5)
    m.fill(on & (t < 0.02), LEAF2)
    m.fill(on & (t < -0.42), LEAF4)
    m.fill(on & (t > 0.52), LEAF3)
    m.fill(on & (d < 0.62), 0)                                           # hollow: nothing there is ever seen
    m.fill(on & (d < 0.70), LEAF4)
    return m


def vine(k):
    m = V.Model(66, 12, 12)
    L = (56, 40)[k]
    x0 = -30.0
    tube(m, [(x0, 0, 6), (x0 + L * 0.5, 0.8, 6.6), (x0 + L, 0, 6)], [1.5, 1.2, 0.5], MOSS2, n=16)
    rng = np.random.default_rng(180 + k)
    for i in range(int(L / 3.6)):
        x = x0 + 4 + i * 3.6
        b = rng.uniform(0, math.tau)
        L2 = rng.uniform(1.6, 3.4) * (1 - 0.5 * i * 3.6 / L)
        m.bar((x, 0, 6), (x + 2.4, math.cos(b) * L2, 6 + math.sin(b) * L2), 1.15, (MOSS, MOSS3, LEAF)[i % 3], r2=0.5)
    return m


# --------------------------------------------------------- the wood it lives in


def tree(k, state=0):
    """A great dead tree, bigger round than any man could reach, its top long
    gone. state 1: split by a blow; 2: the stump it leaves."""
    cell = 0.7
    tall = (88, 80)[k]
    m = Fine(68, 68, 106 if state < 2 else 40, cell)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 24, 191 + k)
    f = noise3(m.g.shape, 7, 193 + k)
    lean = np.array((0.05, -0.03) if k == 0 else (-0.05, 0.02))
    cx, cy = lean[0] * Z, lean[1] * Z
    a = np.arctan2(Y - cy, X - cx)
    R = np.hypot(X - cx, Y - cy)
    s = np.cos((8 if k == 0 else 7) * (a + 0.010 * Z + 0.9 * (n - 0.5)))
    r = 12.0 + 15.0 * np.exp(-Z / 8.5) * (0.62 + 0.38 * np.cos(5 * a + k * 2)) - 0.022 * Z + 1.4 * s
    end = tall + 9 * np.sin(a * 2 + k) + 14 * (f - 0.5)
    if state == 2:
        end = 15 + 6 * np.sin(a * 3 + k) + 15 * (f - 0.5)
    on = np.broadcast_to((R < r) & (Z < end), m.g.shape)
    m.fill(on, BARK)
    m.fill(on & (s > 0.55), BARK3)
    m.fill(on & (s > 0.93) & (f > 0.4), RIDGE)
    m.fill(on & (s < -0.5), BARK2)
    m.fill(on & (s < -0.92), RIM)
    core = on & (R < r - 3.4) & (Z > end - 6)
    m.fill(core, WOOD2)
    m.fill(core & (np.sin(R * 2.4) > 0.3), WOOD if state else BARK3)
    if state < 2:
        m.fill(on & (R < 6.5) & (Z > end - 16), DEEP)                    # hollow, from the top
        m.fill(np.broadcast_to((R < 6.0) & (Z > tall - 14), m.g.shape), 0)
        hole = np.sqrt(((X - cx) / 4.6) ** 2 + ((Z - 46) / 7.5) ** 2)    # and an owl's door, to the south
        m.fill(np.broadcast_to((hole < 1) & (Y > 0), m.g.shape) & on & (R > 5), 0)
        m.fill(np.broadcast_to((hole < 1.35) & (hole > 0.9) & (Y > 0), m.g.shape) & on, BARK3)
        m.fill(np.broadcast_to((hole < 1.0) & (Y > 0) & (R < 7.5), m.g.shape) & on, DEEP)
    # moss on the north and at its feet
    mo = on & (R > r - 1.4) & ((n > 0.62) & (Z < 60) | (Z < 5 + 9 * f) & (f > 0.4))
    m.fill(mo, MOSS)
    m.fill(mo & (f > 0.62), MOSS2)
    m.fill(mo & (f < 0.32), MOSS3)
    rng = np.random.default_rng(196 + k)
    for i in range(6 if state < 2 else 2):                               # brackets of fungus, in steps
        b = rng.uniform(0.2, 2.9)
        z = 14 + i * 5.5 + rng.uniform(-2, 2) if state < 2 else 7 + i * 5
        rr = 12.5 - 0.02 * z + 15 * math.exp(-z / 8.5) * 0.6
        px, py = math.cos(b) * rr + lean[0] * z, math.sin(b) * rr + lean[1] * z
        w = rng.uniform(3.0, 5.4)
        D = np.sqrt(((X - px) / w) ** 2 + ((Y - py) / w) ** 2 + ((Z - z) / 1.5) ** 2)
        m.fill((D < 1) & (Z >= z - 0.5), FUNGUS)
        m.fill((D < 1) & (Z < z - 0.5), BONE2)
    if state < 2:                                                        # what is left of its boughs
        for i, (b, z, L, up) in enumerate((((0.5, 70, 15, 9), (2.5, 60, 17, 12), (4.4, 74, 13, 12)), ((1.2, 58, 16, 11), (3.4, 66, 17, 9), (5.6, 50, 13, 8)))[k]):
            p = np.array((math.cos(b) * 9 + lean[0] * z, math.sin(b) * 9 + lean[1] * z, z))
            v = np.array((math.cos(b), math.sin(b), 0))
            for q0, q1, r0, r1 in ((p, p + v * L * 0.5 + (0, 0, up * 0.35), 4.6, 3.3), (p + v * L * 0.5 + (0, 0, up * 0.35), p + v * L + (0, 0, up), 3.3, 1.5)):
                m.bar(q0, q1, r0, BARK if i % 2 else BARK3, r2=r1)
    if state == 1:                                                       # split: a white wound from the top down
        w = np.abs((X - cx) * math.cos(0.7 + k) + (Y - cy) * math.sin(0.7 + k) + 5 * np.sin(Z * 0.13) + 5 * (f - 0.5))
        gap = 0.4 + 5.2 * np.clip((Z - 14) / 70, 0, 1)
        wound = np.broadcast_to(w < gap + 2.6, m.g.shape) & (m.g > 0)
        m.fill(wound, WOOD2)
        m.fill(wound & (f > 0.5), WOOD)
        m.fill(np.broadcast_to(w < gap, m.g.shape), 0)
    if state == 2:
        for i in range(12):                                              # splinters standing up out of it
            b = i * math.tau / 12 + rng.uniform(-0.2, 0.2)
            p = np.array((math.cos(b) * 8.5, math.sin(b) * 8.5, 9.0))
            m.bar(p, p + (math.cos(b) * 2.5, math.sin(b) * 2.5, rng.uniform(9, 24)), 1.9, (WOOD, WOOD2, BARK3)[i % 3], r2=0.45)
    return m


def log():
    """The rest of it, lying along x with its butt at the left: burst open as
    it hit, low enough to step over."""
    m = V.Model(132, 44, 24)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 18, 201)
    f = noise3(m.g.shape, 6, 202)
    x = X + 62
    wob = 6 * np.sin(x * 0.045) + 6 * (n - 0.5)
    a = np.arctan2(Z - 1, Y - wob)
    s = np.cos(9 * a + 0.05 * x + 3 * (n - 0.5))
    R = np.hypot((Y - wob) / 15.5, (Z - 1) / 10.5)
    r = 1.0 - 0.0026 * x + 0.06 * s
    br = np.abs(((x * 0.036 + 0.35 * f + 0.05 * (Y - wob)) % 1.0) - 0.5)   # broken across in places
    on = np.broadcast_to((R < r) & (R > r - 0.30) & (x > 2 + 8 * f) & (x < 120 - 12 * f) & (Z > 0), m.g.shape) & (br > 0.045)
    m.fill(on, BARK)
    m.fill(on & (s > 0.5), BARK3)
    m.fill(on & (s < -0.5), BARK2)
    m.fill(on & (R < r - 0.13), WOOD2)
    m.fill(on & (br < 0.10), WOOD)
    split = np.abs(Y - wob - 3 * np.sin(x * 0.2) - 3) < 1.0 + 3.2 * np.clip(np.sin(x * 0.055 + 0.6), 0, 1)      # laid open along the top
    m.fill(on & split & (Z > 5), 0)
    m.fill(np.broadcast_to((R < 0.62) & (Z < 2.2) & (x > 6) & (x < 112), m.g.shape) & (f > 0.35), WOOD2)
    mo = on & (Z > 5) & (n > 0.60) & (R > r - 0.12)
    m.fill(mo, MOSS)
    m.fill(mo & (f > 0.55), MOSS2)
    rng = np.random.default_rng(204)
    for i in range(24):
        p = np.array((rng.uniform(-58, 58), rng.choice((-1, 1)) * rng.uniform(12, 18), 0.8))
        b = rng.uniform(-0.6, 0.6)
        L = rng.uniform(3, 9)
        q = p + (math.cos(b) * L, math.sin(b) * L * 0.4, rng.uniform(0, 1.2))
        if abs(q[0]) < 63 and abs(q[1]) < 18.5:
            m.bar(p, q, 1.2, (WOOD, WOOD2, BARK3, BARK)[i % 4], r2=0.4)
    return m


def knock(state=0):
    """A hollow log slung between two posts, and a hammer on a spring that
    beats it like another one walking."""
    m = V.Model(56, 44, 56)
    if state:
        X, Y, Z = m._grid()
        tube(m, [(-18, -8, 1.6), (4, -3, 2.4), (20, 6, 1.6)], [2.0, 2.0, 1.6], WOOD2, n=12)
        tube(m, [(-10, 10, 1.6), (12, 12, 2.0)], [1.8, 1.6], BARK3, n=9)
        for i in range(12):
            b = i * 0.9
            m.bar((math.cos(b) * (5 + i), math.sin(b) * (3 + i * 0.8), 1.0), (math.cos(b) * (9 + i), math.sin(b) * (6 + i * 0.8), 1.4 + (i % 3)), 1.4, (WOOD, WOOD2, BARK)[i % 3], r2=0.5)
        m.dot(2, -10, 2.2, "steel2", 3.0)
        return m
    for sd in (-1, 1):                                                   # two crossed pairs of poles
        for e in (-1, 1):
            m.bar((sd * 21, e * 13, 0), (sd * 15.5, -e * 3, 44), 1.7, BARK3 if e > 0 else BARK, r2=1.4)
        m.bar((sd * 17.2, -3.2, 33), (sd * 17.2, 3.2, 33), 2.5, ROPE)
    m.bar((-19, 0, 35.5), (19, 0, 35.5), 1.9, BARK3)
    X, Y, Z = m._grid()
    a = np.arctan2(Y, Z - 22)
    R = np.hypot(Y, Z - 22)
    log_ = np.broadcast_to((R < 8.4 + 0.5 * np.cos(9 * a)) & (np.abs(X) < 14.5), m.g.shape)
    m.fill(log_, BARK)
    m.fill(log_ & (np.cos(9 * a + 0.1 * X) > 0.5), BARK3)
    m.fill(np.broadcast_to((R < 6.4) & (np.abs(X) < 15), m.g.shape), 0)
    m.fill(np.broadcast_to((R < 7.6) & (R > 6.2) & (np.abs(X) < 15) & (np.abs(X) > 13), m.g.shape), WOOD)
    m.fill(np.broadcast_to((np.abs(X) < 6.5) & (np.abs(Y) < 1.5) & (Z > 26), m.g.shape) & (R < 9), 0)              # the slot it sounds through
    for x in (-10, 10):
        for sd in (-1, 1):
            m.bar((x, sd * 8.6, 23), (x, sd * 1.2, 36), 0.7, ROPE)
    m.bar((0, 16, 3), (0, 12.5, 24), 1.3, "steel2")                      # the hammer, on its spring
    m.bar((0, 14.5, 24), (0, 9.4, 24), 3.4, WOOD)
    m.bar((0, 14.5, 24), (0, 13.4, 24), 3.7, "gunmetal2")
    m.box(-5, 13, 0, 5, 20, 6, "hazard")
    m.box(-4, 14, 6, 4, 19, 7, "gunmetal2")
    m.dot(0, 12.8, 4, "lamp_red", 1.0)
    return m


# ----------------------------------------------------------------- the signs


def hole():
    """Where a leg went in: a deep narrow well, earth thrown out round it."""
    m = V.Model(52, 46, 9)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 211)
    a = np.arctan2(Y, X)
    R = np.hypot(X, Y * 1.12)
    out = 15 + 5 * np.sin(a * 3 + 1) * 0.5 + 9 * (n - 0.5)
    h = 6.0 * np.exp(-((R - 10.5) / 3.6) ** 2) * (0.75 + 0.35 * np.sin(a * 2 + 0.6))
    on = np.broadcast_to((Z < h) & (R < out + 4) & (R > 6), m.g.shape)
    m.fill(on, SOIL)
    m.fill(on & (n > 0.58), SOIL2)
    m.fill(on & (n < 0.28), MOSS2)
    m.fill(np.broadcast_to((R < 7.2) & (Z < 0.8), m.g.shape), DEEP)
    m.fill(np.broadcast_to((R < 8.4) & (R > 6.6) & (Z < 1.6), m.g.shape), SOIL2)
    rng = np.random.default_rng(212)
    for i in range(10):
        b, d = rng.uniform(0, math.tau), rng.uniform(13, 21)
        m.dot(math.cos(b) * d, math.sin(b) * d * 0.9, 0.9, SOIL if i % 2 else SOIL2, rng.uniform(1.0, 2.3))
    return m


def wreck():
    """A logging crawler run through from above, three times, and picked up once."""
    m = Fine(108, 74, 50, 0.6)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8, 221)
    tilt = 0.10 * X + 0.06 * Y + 5
    z = Z - tilt
    for sd in (-1, 1):                                                   # tracks
        t = np.broadcast_to((np.abs(Y - sd * 19) < 6) & (np.abs(X) < 40 - np.abs(z - 5) * 0.9) & (z > -3) & (z < 12), m.g.shape)
        m.fill(t & (Z > 0), "gunmetal2")
        m.fill(t & (Z > 0) & (np.sin(X * 1.25) > 0.45) & ((z > 10.5) | (np.abs(Y - sd * 19) > 5)), "dark")
        for x in (-27, -9, 9, 27):
            m.fill(np.broadcast_to((np.hypot(X - x, z - 4.5) < 4.6) & (np.abs(Y - sd * 24.6) < 1.0), m.g.shape), "steel2")
    m.fill(np.broadcast_to((np.abs(X) < 41) & (np.abs(Y) < 14) & (z > 5) & (z < 16), m.g.shape), "hazard")
    m.fill(np.broadcast_to((np.abs(X) < 41.5) & (np.abs(Y) < 14.5) & (z > 9) & (z < 10.5), m.g.shape), "gunmetal2")
    cab = np.broadcast_to((X > 14) & (X < 38 - np.clip(z - 22, 0, 99) * 0.7) & (np.abs(Y) < 13) & (z > 15) & (z < 33 - 7 * np.clip((Y + 4) / 14, 0, 1)), m.g.shape)
    m.fill(cab, "hazard")
    m.fill(cab & (z > 20) & (z < 28) & (np.abs(np.abs(Y) - 12.6) < 0.8) & (X > 18) & (X < 32), "dark")
    m.fill(cab & (z > 20) & (z < 28) & (X > 30) & (np.abs(Y) < 10), "dark")
    for i, y in enumerate((-8, 0, 8, -4, 4)):                            # its load
        zz = 19.5 if i < 3 else 26.5
        d = np.hypot(Y - y, z - zz)
        lg = np.broadcast_to((d < 4.2) & (X < 12 - (i * 3) % 5) & (X > -44 + (i * 7) % 9), m.g.shape)
        m.fill(lg, BARK if i % 2 else BARK3)
        m.fill(lg & (d < 3.4) & ((X > 10.8 - (i * 3) % 5) | (X < -42.8 + (i * 7) % 9)), WOOD)
    for x, y, r in ((26, 2, 5.4), (-14, -6, 5.0), (-32, 7, 4.6)):        # straight down through all of it
        d = np.hypot(X - x - 0.08 * Z, Y - y) + 2.4 * (n - 0.5)
        m.fill(np.broadcast_to((d < r + 1.6) & (z > 4), m.g.shape) & (m.g > 0), "dark")
        m.fill(np.broadcast_to((d < r) & (Z > 1), m.g.shape), 0)
        for i in range(6):                                               # metal curled in round it
            b = i * math.tau / 6
            p = np.array((x + 0.08 * 18 + math.cos(b) * (r + 1), y + math.sin(b) * (r + 1), 21 + 0.10 * x + 0.06 * y))
            m.bar(p, p + (-math.cos(b) * 2.5, -math.sin(b) * 2.5, -4), 1.0, "steel2", r2=0.5)
    m.fill(np.broadcast_to((np.abs(X) > 34) & (np.abs(Y) > 12) & (n > 0.66), m.g.shape) & (m.g > 0), "rust")
    rng = np.random.default_rng(222)
    for i in range(16):
        b, d = rng.uniform(0, math.tau), rng.uniform(0.80, 0.94)
        p = np.array((math.cos(b) * 50 * d, math.sin(b) * 33 * d, 0.8))
        m.bar(p, p + (rng.uniform(-3.5, 3.5), rng.uniform(-3, 3), rng.uniform(0, 2)), 1.1, ("hazard", "gunmetal2", WOOD, BARK3)[i % 4])
    m.fill(np.broadcast_to(Z < 0, m.g.shape), 0)
    return m


def rub():
    """One of the great trees, bark torn off it and the hook of a jaw broken off
    in the wood."""
    m = tree(1, 0)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 231)
    solid = m.g > 0
    for i, (x, w) in enumerate(((-6, 2.0), (-1, 2.8), (4.5, 2.2))):
        g = np.abs(X - x - 0.06 * (Z - 30) - 3 * np.sin(Z * 0.11 + i)) + 1.6 * (n - 0.5)
        band = np.broadcast_to((g < w) & (Y > 0) & (Z > 13 + 3 * i) & (Z < 46 - 4 * i), m.g.shape) & solid
        m.fill(band, WOOD2)
        m.fill(band & (g < w * 0.55), WOOD)
    m.bar((-2, 6, 31), (3, 15, 27), 3.0, BONE2, r2=2.4)
    m.bar((3, 15, 27), (9, 20, 23), 2.4, BONE, r2=1.1)
    m.bar((-2, 9, 31), (-1, 12, 24), 1.2, GLOW2, r2=0.6)
    return m


def chip(k):
    m = V.Model(26, 16, 14)
    rng = np.random.default_rng(240 + k)
    a, b = rng.normal(0, 1, 3) * (5, 2, 1.6) + (0, 0, 5), rng.normal(0, 1, 3) * (5, 2, 1.6) + (0, 0, 5)
    m.bar(a, b, (2.6, 2.0, 1.7, 2.2)[k], (BARK, BARK3, WOOD, BONE)[k], r2=0.6)
    m.dot(0, 0, 5, (BARK2, WOOD, WOOD2, BONE2)[k], 1.9)
    m.fill(np.broadcast_to(m._grid()[2] < 0.5, m.g.shape), 0)
    return m


def fly(k):
    """A leaf, or two on a twig, on its way down."""
    m = V.Model(12, 10, 6)
    X, Y, Z = m._grid()
    q = np.hypot(X / 3.8, Y / 2.0)
    m.fill(np.broadcast_to((q < 1) & (np.abs(Z - 2 - 0.10 * X * X * 0.5) < 0.55), m.g.shape), (LEAF, LEAF3, LEAF2)[k])
    m.fill(np.broadcast_to((np.abs(Y) < 0.3) & (np.abs(X) < 4.4) & (np.abs(Z - 2 - 0.05 * X * X) < 0.6), m.g.shape), (LEAF2, LEAF, LEAF4)[k])
    return m


def fang():
    """The hook off one of its jaws, on a stand of its own bark."""
    m = V.Model(40, 26, 50)
    tube(m, [(-9, 0, 5), (-6, 0, 18), (0, 0, 31), (10, 0, 40), (17, 0, 41)], [6.6, 6.0, 4.8, 2.6, 0.7], [BONE3, BONE2, BONE, BONE], n=34)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 251)
    a = np.arctan2(Y, X + 6)
    base = np.broadcast_to((np.hypot((X + 7) / 11.5, Y / 11.0) < 1 + 0.06 * np.cos(7 * a)) & (Z < 7 + 3 * np.sin(a * 2 + 1)), m.g.shape)
    m.fill(base, BARK)
    m.fill(base & (np.cos(7 * a + 2 * n) > 0.5), BARK3)
    m.fill(base & (Z > 4.5) & (n > 0.55), MOSS)
    m.fill((m.g > 0) & (Z > 10) & (Z < 13) & (np.abs(n - 0.5) < 0.05), GLOW2)
    return m


PARTS = {"thigh": thigh, "cap": cap, "shank": shank, "knot": knot, "knot_x": lambda: knot(True), "foot": foot, "spear": lambda: foot(True), "toes": toes, "toes_f": lambda: toes(True), "stump": stump,
         "waist": waist, "neck": neck, "head": head, "head_x": lambda: head(True), "head_s": lambda: head(False, True), "head_xs": lambda: head(True, True),
         "antler_0": antler, "antler_1": lambda: antler(1), "antler_0_x": lambda: antler(0, True), "antler_1_x": lambda: antler(1, True), "jaw": jaw, "jaw_x": lambda: jaw(True),
         "log": log, "knock": knock, "knock_x": lambda: knock(1), "hole": hole, "wreck": wreck, "rub": rub, "fang": fang}
PARTS.update({"seg_%d" % k: (lambda k=k: seg(k)) for k in range(7)})
PARTS.update({"leaf_%d" % k: (lambda k=k: leaf(k)) for k in range(3)})
PARTS.update({"vine_%d" % k: (lambda k=k: vine(k)) for k in range(2)})
for _k in range(2):
    for _n, _s in (("", 0), ("_c", 1), ("_r", 2)):
        PARTS["tree_%d%s" % (_k, _n)] = lambda k=_k, s=_s: tree(k, s)
PARTS.update({"chip_%d" % k: (lambda k=k: chip(k)) for k in range(4)})
PARTS.update({"fly_%d" % k: (lambda k=k: fly(k)) for k in range(3)})
STANDS = ("tree", "knock", "hole", "wreck", "rub", "fang", "chip", "fly", "log")      # not turned live


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and not any(n == a or a.endswith("*") and n.startswith(a[:-1]) for a in args):
            continue
        m = make()
        m.soft = False
        m.book = "stilt"
        if n.startswith(STANDS):
            m.extra["true_shade"] = True
        for ax in range(3):                                            # nothing may be cut off at the edge of its box
            for side in (0, -1):
                if not (ax == 2 and side == 0) and np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        high = int(np.nonzero(m.g.any(axis=(0, 1)))[0].max()) + 1       # empty layers on top are left out
        wide = (m.sx + 2) * (high + 1)
        if wide > 16384:
            print("  %s: SHEET TOO WIDE, %d" % (n, wide))
            continue
        m.export("vx_gb_stilt_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", wide)


if __name__ == "__main__":
    main()
