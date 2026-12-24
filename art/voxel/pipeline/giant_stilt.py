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
BLOOM, BLOOM2 = "sw_bloom", "sw_bloom2"
SOIL, SOIL2, FUNGUS, ROPE, DEEP = "sw_soil", "sw_soil2", "sw_fungus", "sw_rope", "sw_deep"

TH, SH, FT, SP = 112.0, 148.0, 70.0, 80.0      # thigh, shank, foot, spear: joint to joint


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


def limb(m, pts, rs, seed, wob=3.0, strands=4, spread=1.0, n=54, moss_on=0.0, tip=False):
    """A limb as it grew: several roots wound together, thick and thin, that
    come apart and join again. Returns its line and how thick it is there."""
    g = np.random.default_rng(seed)
    pts = np.asarray(pts, float)
    t = np.linspace(0, len(pts) - 1, n)
    P = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    for _ in range(int(n / len(pts) * 0.9)):
        P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
    u = np.linspace(0, 1, n)
    for j in (1, 2, 3):                                                  # slow waves, nothing at its ends
        P += np.sin(u[:, None] * math.pi * (j + 1) * g.uniform(0.8, 1.2, 3) + g.uniform(0, 6.28, 3)) * (wob / j) * (np.sin(u * math.pi) ** 0.7)[:, None]
    r = np.interp(t, range(len(pts)), rs) * (1 + 0.09 * np.sin(u * 15 + g.uniform(0, 6)) * np.sin(u * math.pi) + 0.05 * np.sin(u * 37 + g.uniform(0, 6)))
    for i in range(n - 1):
        m.bar(P[i], P[i + 1], r[i] * 0.80, BARK2 if i % 9 else RIM, r2=r[i + 1] * 0.80)
    far = np.linalg.norm(pts[-1] - pts[0]) / max(rs) * 0.19              # short thick wood turns less
    for k in range(strands):
        a0, tw, q0 = k * math.tau / strands + g.uniform(0, 0.9), min(g.uniform(0.7, 2.3), far * g.uniform(0.6, 1.2)) * (1 if g.random() < 0.75 else -1), g.uniform(0.30, 0.52) * (1 if strands < 7 else 0.78)
        L, R, O = [], [], []
        for i in range(n):
            d = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
            d = d / max(np.linalg.norm(d), 1e-6)
            v = np.cross(d, (0.17, 0.31, 0.93) if abs(d[2]) < 0.9 else (0.93, 0.31, 0.17))
            v /= max(np.linalg.norm(v), 1e-6)
            w = np.cross(d, v)
            a = a0 + tw * u[i] * 3
            o = v * math.cos(a) + w * math.sin(a)
            O.append(o)
            L.append(P[i] + o * r[i] * (0.54 + 0.13 * spread * math.sin(u[i] * (11 if far > 0.9 else 5) + k * 2)))
            R.append(max(0.7, r[i] * q0 * (1.15 + 0.17 * math.sin(u[i] * (9 if far > 0.9 else 4) + k))))
        c = (BARK, BARK3, BARK, BARK2, BARK, BARK3)[k % 6]
        for i in range(n - 1):
            m.bar(L[i], L[i + 1], R[i], c, r2=R[i + 1])
        for b in (-0.5, 0.45):                                           # the grain of it, a few long lines
            for i in range(2, n - 2):
                if math.sin(i * 0.55 + k * 1.7 + b * 4) > -0.35 and R[i] > 1.8:
                    side = np.cross(O[i], (P[i + 1] - P[i]) / max(np.linalg.norm(P[i + 1] - P[i]), 1e-6))
                    q = L[i] + (O[i] + side * b) / math.hypot(1, b) * R[i] * 0.93
                    q2 = L[i + 1] + (O[i] + side * b) / math.hypot(1, b) * R[i + 1] * 0.93
                    m.bar(q, q2, 0.62, RIDGE if b > 0 and c != BARK2 else RIM)
    if tip:
        for i in range(int(n * 0.72), n - 1):
            m.bar(P[i], P[i + 1], r[i] * 0.95, BARK3 if i < n * 0.86 else RIDGE, r2=r[i + 1] * 0.95)
    if moss_on > 0:
        f = 0.8 * noise3(m.g.shape, 13.0 / m.cell, seed + 5) + 0.2 * noise3(m.g.shape, 3.0 / m.cell, seed + 6)
        up = np.zeros(m.g.shape, bool)
        up[:, :, :-1] = (m.g[:, :, :-1] > 0) & (m.g[:, :, 1:] == 0)
        for _ in range(2):
            up[:, :, 1:] |= up[:, :, :-1] & (f[:, :, 1:] > 1 - moss_on)
        m.fill(up & (f > 1 - moss_on), MOSS)
        m.fill(up & (f > 1 - moss_on * 0.7), MOSS2)
        m.fill(up & (f > 1 - moss_on * 0.35), MOSS3)
    return P, r


def burl(m, p, r, seed):
    """A knot grown over an old wound."""
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4.0 / m.cell, seed)
    d = np.sqrt((X - p[0]) ** 2 + ((Y - p[1]) * 1.1) ** 2 + ((Z - p[2]) * 1.15) ** 2) / r
    on = d < 0.88 + 0.30 * n
    m.fill(on, BARK)
    a = np.sin(d * 11 + 5 * n)
    m.fill(on & (a > 0.45), BARK3)
    m.fill(on & (a < -0.6), BARK2)


def roots(m, P, r, seed, count, at=(0.2, 0.9), long=(8, 20), down=0.5):
    """Rootlets that let go of it, no two the same."""
    g = np.random.default_rng(seed)
    for _ in range(count):
        i = int(g.uniform(*at) * (len(P) - 1))
        v = g.normal(0, 1, 3) * (0.7, 1, 0.6) + (0.7, 0, -down)
        v /= np.linalg.norm(v)
        l = g.uniform(*long)
        tube(m, [P[i], P[i] + v * l * 0.5, P[i] + v * l * 0.85 + (0, 0, -l * 0.12), P[i] + v * l + (2, 0, -l * 0.4)], [r[i] * 0.42, r[i] * 0.26, 1.4, 0.55], [BARK2, BARK, BARK3], n=12)


def thigh(k=0):
    m = Fine(152, 56, 48, 0.72)
    g = np.random.default_rng(300 + k)
    ax, x0 = 23.0, -56.0
    P, r = limb(m, [(x0, 0, ax), (x0 + 31, g.uniform(-4, 4), ax + 3), (x0 + 72, g.uniform(-4, 4), ax + 1), (x0 + TH, 0, ax)], [16.5, 12.0, 10.4, 12.0], 310 + k, 2.6, 5, 1.2, moss_on=0.34)
    burl(m, P[int(g.uniform(14, 40))] + (0, (-9, 9, -8)[k], 4), (6.5, 8.5, 5.5)[k], 320 + k)
    roots(m, P, r, 330 + k, (3, 5, 4)[k], (0.3, 0.85), (9, 18))
    return m


def cap(k=0):
    """The knee: old wood swollen over the joint, and a shoot or two on it."""
    m = Fine(60, 54, 62, 0.62)
    ax = 20.0
    g = np.random.default_rng(340 + k)
    bole(m, [(-13, 0, ax - 3), (-2, 1, ax + 3), (12, 0, ax - 2)], [10.0, 12.5, 9.5], 341 + k, 9, 0.8, (2.4, 4.4), n=26)
    burl(m, (3, (6, -7)[k], ax + 6), (7.0, 8.5)[k], 343 + k)
    for i in range(3 + k):                                               # snapped twigs and one that still grows
        a = g.uniform(0, 6.28)
        v = np.array((math.cos(a) * 0.7, math.sin(a) * 0.7, g.uniform(0.5, 1.0)))
        p = np.array((0, 0, ax + 6.0)) + v * 7
        l = g.uniform(6, 15)
        tube(m, [p, p + v * l * 0.6, p + v * l + (g.uniform(-3, 3), 0, 1)], [3.4, 2.2, 0.7], [BARK2, BARK, BARK3], n=10)
        if i == 0:
            for j in range(9):
                c = p + v * l + g.normal(0, 3.6, 3) * (1, 1, 0.5)
                m.bar(c, c + g.normal(0, 1.6, 3), g.uniform(1.6, 2.9), (LEAF, LEAF2, LEAF3)[j % 3])
    return m


def shank(k=0):
    m = Fine(184, 62, 44, 0.78)
    g = np.random.default_rng(350 + k)
    ax, x0 = 21.0, -74.0
    P, r = limb(m, [(x0, 0, ax), (x0 + 28, g.uniform(-4, 4), ax + 2), (x0 + 78, g.uniform(-8, 8), ax - 2), (x0 + 116, g.uniform(-4, 4), ax + 1), (x0 + SH, 0, ax)],
                [13.0, 10.2, 8.8, 7.0, 8.6], 360 + k, 3.4, 5, 1.6, n=70, moss_on=0.20)
    # a second root that leaves it on the way down, and joins again, or does not
    a = P[14 + 5 * k]
    sd = (1, -1, 1)[k]
    if k < 2:
        e = P[60] + (0, sd * 3, 0)
        tube(m, [a, a + (18, sd * 13, 2), (a + e) / 2 + (6, sd * 15, 1), e], [6.5, 5.0, 4.0, 3.6], [BARK2, BARK, BARK3, BARK], n=30)
    tube(m, [P[34], P[34] + (16, -sd * 13, -3), P[34] + (34, -sd * 19, -6), P[34] + (56 - 9 * k, -sd * 17, -8)], [5.6, 4.2, 2.8, 0.7], [BARK2, BARK, BARK3], n=26)
    burl(m, P[(44, 22, 50)[k]] + (0, sd * 5, 3), (6.5, 7.5, 5.5)[k], 370 + k)
    roots(m, P, r, 380 + k, 4, (0.15, 0.9), (7, 17), 0.2)
    return m


def stump(_=None):
    """A leg torn off below the knee: split timber, amber running out."""
    m = Fine(84, 40, 40, 0.6)
    ax, x0 = 20.0, -24.0
    limb(m, [(x0, 0, ax), (x0 + 18, 1, ax + 1), (x0 + 40, -1, ax)], [14.5, 11.5, 10.5], 361, 1.5, 5, 1.4, n=30)
    X, Y, Z = m._grid()
    a = np.arctan2(Y, Z - ax)
    cut = x0 + 32 + 7 * np.sin(a * 3 + 1) + 13 * (noise3(m.g.shape, 9, 41) - 0.5)
    R = np.hypot(Y, Z - ax)
    m.fill((m.g > 0) & (X > cut), 0)
    raw = (m.g > 0) & (X > cut - 5) & (R < 8.6)
    m.fill(raw, WOOD2)
    m.fill(raw & (noise3(m.g.shape, 5, 42) > 0.5), WOOD)
    m.fill(raw & (R < 4.0), GLOW2)
    m.fill(raw & (R < 2.2), GLOW)
    rng = np.random.default_rng(43)
    for i in range(12):
        b = rng.uniform(0, math.tau)
        k = rng.uniform(5, 9)
        p = np.array((x0 + 26, math.cos(b) * k, ax + math.sin(b) * k))
        m.bar(p, p + (rng.uniform(7, 23), math.cos(b) * 1.6, math.sin(b) * 1.6), 1.8, (WOOD, WOOD2, BARK3)[i % 3], r2=0.4)
    return m


def knot(gone=False):
    """The joint above the foot: the wood has split round it and its light
    shows. The one place on a leg worth a bullet."""
    m = Fine(52, 44, 44, 0.5)
    ax = 20.0
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 13, 51)
    d = np.sqrt((X / 11.0) ** 2 + (Y / 10.2) ** 2 + ((Z - ax) / 10.2) ** 2)
    core = d < 0.92 + 0.16 * n
    m.fill(core, BARK2 if gone else GLOW2)
    if gone:
        m.fill(core & (n > 0.55), WOOD2)
    else:
        m.fill(core & (n > 0.52), GLOW)
        m.fill(core & (n < 0.30), GLOW3)
    rng = np.random.default_rng(52)
    for i in range(7):                                                   # what still holds it: roots, bowed out, of every thickness
        b = i * math.tau / 7 + rng.uniform(-0.25, 0.25)
        tw, k, w = rng.uniform(-0.5, 0.7), rng.uniform(10.6, 12.6), rng.uniform(1.5, 3.3)
        if gone and i % 2:
            continue
        q = [(x, math.sin(b + tw * x / 14) * c, ax + math.cos(b + tw * x / 14) * c) for x, c in ((-16, 6.5), (-9, k * 0.88), (0, k), (9, k * 0.86), (16, 5.0))]
        tube(m, q, [w * 1.3, w * 1.15, w, w * 1.1, w * 1.2], [BARK, BARK3, BARK, BARK2] if i % 2 else [BARK3, BARK, BARK3], n=22)
    for i in range(3):
        b = rng.uniform(0, 6.28)
        p = np.array((-9.0 + 8 * i, math.sin(b) * 11, ax + math.cos(b) * 11))
        tube(m, [p, p + (4, math.sin(b) * 5, math.cos(b) * 5), p + (10, math.sin(b) * 7, math.cos(b) * 7)], [2.6, 1.7, 0.6], [BARK, BARK3], n=9)
    return m


def shut_knot():
    """That joint with the wood grown shut over it, as it is on a tree."""
    m = Fine(56, 46, 46, 0.5)
    ax = 20.0
    bole(m, [(-15, 0, ax), (0, 1, ax), (15, 0, ax)], [9.0, 13.0, 8.5], 56, 9, 0.9, (3.0, 5.0), n=26)
    return m


def foot(long=False, k=0):
    """From the joint to the ground: roots that run together to a point."""
    m = Fine(112, 48, 42, 0.6)
    L = SP if long else FT
    ax, x0 = 20.0, -40.0
    P, r = limb(m, [(x0, 0, ax), (x0 + L * 0.3, (2, -3)[k], ax + 1), (x0 + L * 0.65, (-2, 2)[k], ax - 0.5), (x0 + L, 0, ax)], [10.5, 8.6, 6.0, 0.8] if long else [10.2, 7.8, 6.6, 3.2], (391 if long else 395) + k, 1.8, 4, 1.7, n=46, tip=long)
    roots(m, P, r, 397 + k + (5 if long else 0), 3 if long else 5, (0.05, 0.6), (8, 19), 0.1)
    return m


def toes(folded=False):
    m = Fine(84, 38, 38, 0.6) if folded else Fine(112, 112, 34, 0.7)
    rng = np.random.default_rng(71)
    for k in range(7 if not folded else 5):
        b = k * math.tau / (7 if not folded else 5) + rng.uniform(-0.3, 0.3)
        u = rng.uniform(20, 48) if not folded else rng.uniform(12, 26)
        v = np.array((math.cos(b), math.sin(b), 0.0))
        w = np.array((-v[1], v[0], 0.0)) * rng.uniform(-9, 9)
        thick = rng.uniform(0.75, 1.25)
        if folded:                                                       # shut round the point, pointing down the leg
            c = np.array((0.0, math.cos(b), math.sin(b)))
            tube(m, [(-24, 0, 18) + c * 4, (-10, 0, 18) + c * 7, (2, 0, 18) + c * 8, (4 + u, 0, 18) + c * rng.uniform(1, 9)], [3.6 * thick, 4.2 * thick, 3.2 * thick, 0.8], [BARK2, BARK, BARK3], n=18)
            continue
        tube(m, [v * 1 + (0, 0, 27), v * 6 + (0, 0, 15), v * 15 + w * 0.4 + (0, 0, 7.0), v * u * 0.75 + w + (0, 0, 4.0), v * u + w * 1.7 + (0, 0, 0.2)], [4.6 * thick, 5.6 * thick, 4.8 * thick, 3.0 * thick, 0.8],
             [BARK2, BARK, BARK3 if k % 2 else BARK, BARK3, BARK], n=24)
        if u > 30:                                                       # the long ones fork
            tube(m, [v * u * 0.5 + w * 0.7 + (0, 0, 5), v * u * 0.75 + w * 0.2 + (0, 0, 3.4), v * u * 0.95 - w * 0.9 + (0, 0, 0.2)], [3.2, 2.2, 0.7], [BARK, BARK3], n=12)
        tube(m, [v * 6 + (0, 0, 19.5), v * 13 + w * 0.4 + (0, 0, 12), v * u * 0.6 + w * 0.8 + (0, 0, 7.5)], [0.9, 0.9, 0.6], RIDGE, n=12)
    if not folded:
        m.fill(np.broadcast_to(m._grid()[2] < 0, m.g.shape), 0)
    return m


# --------------------------------------------------------------------- body


HIPS = ((33, 15), (13, 19), (-8, 20), (-27, 17))          # where the legs hang, front to rear: along, out


def bole(m, pts, rs, seed, count, twist, thick=(3.4, 6.4), n=44):
    """A thick length of trunk: long roots lying side by side over it, each
    its own width, some under others."""
    g = np.random.default_rng(seed)
    pts = np.asarray(pts, float)
    t = np.linspace(0, len(pts) - 1, n)
    P = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    r = np.interp(t, range(len(pts)), rs)
    for _ in range(6):
        P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
        r[1:-1] = (r[:-2] + r[1:-1] * 2 + r[2:]) / 4
    slim = [min(1, 0.62 + 3.2 * u, 0.62 + 3.2 * (1 - u)) for u in np.linspace(0, 1, n)]      # its ends are the ends of its roots
    for i in range(n - 1):
        m.bar(P[i], P[i + 1], r[i] * 0.90 * slim[i], BARK if i < 3 or i > n - 5 else RIM if i % 7 == 3 else BARK2, r2=r[i + 1] * 0.90 * slim[i + 1])
    order = list(range(count))
    g.shuffle(order)
    for k in order:
        a0, w, tw, ph = k * math.tau / count + g.uniform(-0.12, 0.12), g.uniform(*thick), twist * g.uniform(0.6, 1.5), g.uniform(0, 6)
        i0, i1 = int(g.uniform(0, 0.07) * n), int(g.uniform(0.93, 1.0) * n)
        L, R, O = [], [], []
        for i in range(i0, i1):
            u = i / (n - 1)
            d = P[min(i + 1, n - 1)] - P[max(i - 1, 0)]
            d /= np.linalg.norm(d)
            v = np.cross((0.0, 1.0, 0.0), d)
            v /= np.linalg.norm(v)
            y = np.cross(d, v)
            a = a0 + tw * u + 0.10 * math.sin(u * 7 + ph)
            o = v * math.cos(a) + y * math.sin(a)
            O.append(o)
            L.append(P[i] + o * (r[i] * slim[i] * 0.93 - 0.25 * w + 1.3 * math.sin(u * 5 + ph)))
            R.append(w * (0.82 + 0.25 * math.sin(u * 4 + ph * 2)) * min(1, 0.75 + 3 * u, 0.75 + 3 * (1 - u)))
        c = (BARK, BARK3, BARK, BARK2, BARK)[k % 5]
        for i in range(len(L) - 1):
            m.bar(L[i], L[i + 1], R[i], c, r2=R[i + 1])
        for i in range(2, len(L) - 3):
            if c != BARK2 and math.sin(i * 0.4 + ph) > -0.5:
                m.bar(L[i] + O[i] * R[i] * 0.95, L[i + 1] + O[i + 1] * R[i + 1] * 0.95, 0.7, RIDGE)
    return P, r


def patch(m, seed, much):
    """Moss where water would lie."""
    f = 0.8 * noise3(m.g.shape, 13.0 / m.cell, seed) + 0.2 * noise3(m.g.shape, 3.0 / m.cell, seed + 1)
    up = np.zeros(m.g.shape, bool)
    up[:, :, :-1] = (m.g[:, :, :-1] > 0) & (m.g[:, :, 1:] == 0)
    for _ in range(2):
        up[:, :, 1:] |= up[:, :, :-1]
    for t, c in ((1.0, MOSS), (0.75, MOSS2), (0.45, MOSS3)):
        m.fill(up & (f > 1 - much * t), c)


def waist():
    """The length of old trunk its legs hang from: narrow behind the head,
    swollen, twisted, with the roots of its legs running into it."""
    m = Fine(140, 96, 76, 0.84)
    ax = 32.0
    P, r = bole(m, [(50, 1, ax), (30, -3, ax + 3), (4, 3, ax), (-24, -2, ax + 3), (-46, 2, ax + 5)], [15, 21, 26, 25, 22], 401, 17, 0.9)
    g = np.random.default_rng(402)
    for hx, hy in HIPS:                                                  # each leg's roots run up over its back
        for sd in (-1, 1):
            for j in range(4):
                w = g.uniform(3.4, 6.4)
                x = hx + (j - 1.5) * 5 + g.uniform(-2, 2)
                tube(m, [(hx * 0.6 - 12 + 6 * j, -sd * g.uniform(2, 9), ax + 23), (x * 0.9, sd * hy * 0.5, ax + 25), (x, sd * (hy + 3), ax + 17), (x, sd * (hy + 11), ax + 4)], [w * 0.4, w * 0.9, w * 1.1, w],
                     (BARK, BARK3, BARK, BARK2)[j], n=22)
    for x, sd, z, rr in ((38, 1, 12, 5), (18, -1, 22, 6.5), (-33, -1, 18, 7)):
        burl(m, (x, sd * 11, ax + z), rr, 420 + int(x))
    roots(m, P, r * 0.6, 404, 9, (0.15, 0.85), (22, 32), 2.6)
    patch(m, 406, 0.40)
    return m


SEG_L = 36.0


def seg(k):
    """Its rear turns up, narrows, and is a tree. Turns on x = 14."""
    m = Fine(94, 92, 80, 0.74)
    ax = 34.0
    r0, r1 = ((23, 23), (23, 18), (18, 12))[k]
    P, r = bole(m, [(22, 0, ax), (4, (3, -4, 2)[k], ax + 2), (-10, (-2, 3, -2)[k], ax), (14 - SEG_L, 0, ax)], [r0 * 0.94, r0 * 1.04, (r0 + r1) / 2, r1], 430 + k, (15, 14, 11)[k], 0.7, (3.2, 5.8) if k < 2 else (2.8, 4.6))
    for i, (x, a, rr) in enumerate((((-6, 1.1, 7),), ((6, -1.3, 8), (-12, 0.6, 5)), ((0, 0.9, 5.5),))[k]):
        burl(m, (x + 4, math.sin(a) * r0 * 0.9, ax + math.cos(a) * r0 * 0.9), rr, 440 + k * 3 + i)
    if k == 0:
        roots(m, P, r * 0.6, 446, 5, (0.2, 0.9), (16, 26), 2.0)
    g = np.random.default_rng(447 + k)
    for i in range(3):                                                   # boughs that broke off, long ago
        a = g.uniform(-1.6, 1.6)
        c = np.array((-0.6, math.sin(a), math.cos(a)))
        p = np.array((g.uniform(-12, 10), math.sin(a) * r0 * 0.85, ax + math.cos(a) * r0 * 0.85))
        l = g.uniform(6, 13)
        tube(m, [p, p + c * l], [4.2, 2.4], [BARK2, BARK3], n=6)
        m.bar(p + c * l, p + c * (l + 0.8), 1.8, WOOD2)
    patch(m, 448 + k, (0.36, 0.32, 0.2)[k])
    return m


BOUGH = 118.0
# where a spray of leaves sits on each bough: along, to its left, up, size, turn
TWIGS = (((116, 0, 4, 1.15, 0.3), (92, 34, 12, 0.95, 1.9), (70, -31, 17, 1.0, 4.0), (47, 23, 24, 0.75, 5.2)),
         ((117, 2, 2, 1.0, 2.2), (98, -29, 15, 1.1, 0.7), (76, 36, 8, 1.05, 3.3), (52, -14, 29, 0.7, 5.9)),
         ((114, -2, 6, 1.2, 4.4), (84, 28, 24, 0.85, 2.7), (88, -36, 5, 0.95, 1.2), (44, -26, 15, 0.72, 0.2)))


def bough(k):
    """A bough: crooked, forked, thin at its ends. From x = -58 on."""
    m = Fine(138, 100, 62, 0.78)
    ax, x0 = 21.0, -58.0
    g = np.random.default_rng(450 + k)
    P, r = limb(m, [(x0, 0, ax), (x0 + 28, (5, -7, 4)[k], ax - 3), (x0 + 62, (-6, 5, 8)[k], ax + 3), (x0 + 94, (4, 2, -5)[k], ax - 1), (x0 + BOUGH, 0, ax + 3)], [10.5, 8.4, 6.2, 4.2, 1.6], 451 + k, 4.2, 3, 1.4, n=60)
    for x, y, z, _s, _t in TWIGS[k][1:]:
        i = int(np.clip((x / BOUGH - 0.24) * 59, 3, 50))
        e = np.array((x0 + x, y, ax + z))
        mid = P[i] * 0.45 + e * 0.55 + (4, g.uniform(-5, 5), -5)
        limb(m, [P[i], mid, e], [r[i] * 0.72, r[i] * 0.5, 1.3], 460 + k * 5 + int(x), 2.6, 1, 1.0, n=26)
        for j in range(3):                                               # twigs
            q = P[i] * (0.5 - 0.2 * j) + e * (0.5 + 0.2 * j)
            v = g.normal(0, 1, 3) + (0.6, 0, 0.3)
            tube(m, [q, q + v * 5, q + v * 8 + (0, 0, 2)], [1.9, 1.2, 0.5], [BARK, BARK3], n=8)
    return m


def neck():
    m = Fine(74, 54, 48, 0.62)
    ax = 21.0
    bole(m, [(-19, 0, ax), (0, 1, ax + 1), (19, 0, ax)], [15.0, 14.0, 14.0], 471, 12, 0.7, (2.6, 4.6), n=26)
    return m


EYES = ((25, 8.5, 6, 6.4), (20, 19.5, 9.5, 4.4), (13, 10.5, 18.0, 4.0), (5, 22.0, 15.5, 3.1))


def head(broken=False, shut=False):
    """The root end of that trunk: roots run over it and shut like fingers
    round eight eyes, none quite where the other side has it."""
    m = Fine(88, 74, 56, 0.58)
    X, Y, Z = m._grid()
    ax = 24.0
    n = noise3(m.g.shape, 15, 141)
    d = np.sqrt((X / 29.0) ** 2 + ((Y - 1) / 27.0) ** 2 + ((Z - ax) / 21.0) ** 2)
    m.fill(d < 0.90 + 0.16 * n, BARK2)
    mouth = np.sqrt(((X - 20) / 11.0) ** 2 + (Y / 9.5) ** 2 + ((Z - ax + 13) / 7.0) ** 2)
    m.fill(mouth < 1, GUM2)
    m.fill((mouth < 0.8) & (n > 0.6), GUM2)
    m.fill((mouth < 1) & (mouth >= 0.8), DEEP)
    g = np.random.default_rng(142)
    for i in range(8):                                                   # splinters for teeth
        b = -1.6 + i * 0.45
        p = np.array((20 + 13.0 * math.cos(b), 12.0 * math.sin(b), ax - 13.0))
        m.bar(p, p + (g.uniform(-1, 2), g.uniform(-1, 1), -g.uniform(3, 9)), g.uniform(1.1, 2.0), WOOD2 if i % 3 else WOOD, r2=0.4)
    for k in range(15):
        a = (k - 7) * 0.26 + g.uniform(-0.08, 0.08)
        q = 1 + g.uniform(-0.09, 0.12)
        w = g.uniform(3.0, 6.2)
        if broken and k in (3, 4, 5):                                    # torn off, on its left
            continue
        c = (BARK, BARK3, BARK, BARK, BARK2, BARK3)[k % 6]
        pts = [(-29, math.sin(a) * 15, ax + 13 * math.cos(a)), (-14, math.sin(a - 0.1) * 26 * q, ax + 19 * math.cos(a - 0.1) * q), (6, math.sin(a + 0.06) * 27 * q, ax + 21 * math.cos(a) * q),
               (22, math.sin(a) * 19 * q, ax + 14 * math.cos(a) * q - 1), (30, math.sin(a) * 9, ax + 4 * math.cos(a) - 2)]
        tube(m, pts, [w * 0.9, w, w * 1.05, w * 0.8, w * 0.45], c, n=26)
        up = np.array((0, math.sin(a), math.cos(a))) * w * 0.95
        if c != BARK2:
            tube(m, [np.array(p) + up * f for p, f in zip(pts[1:4], (1, 1.05, 0.8))], [0.7, 0.8, 0.5], RIDGE, n=20)
    burl(m, (-12, 14, ax + 17), 7.5, 143)
    burl(m, (-4, -21, ax + 9), 6.0, 144)
    if broken:
        raw = (d < 1.0) & (Y > 5) & (Y < 24) & (Z > ax) & (X > -20) & (X < 20)
        m.fill(raw & (m.g == V.M[BARK2]), WOOD2)
        m.fill(raw & (m.g == V.M[WOOD2]) & (n > 0.55), WOOD)
        v = np.abs(noise3(m.g.shape, 16, 146) - 0.5)
        m.fill(raw & (m.g > 0) & (v < 0.05), GLOW2)
        m.fill(raw & (m.g > 0) & (v < 0.02), GLOW)
        for i in range(7):
            p = np.array((g.uniform(-18, 14), g.uniform(6, 22), ax + 15))
            m.bar(p, p + (g.uniform(-6, 6), g.uniform(-2, 5), g.uniform(4, 10)), 1.7, WOOD if i % 2 else BARK3, r2=0.4)
    for sd in (-1, 1):
        for i, (ex, ey, ez, r) in enumerate(EYES):
            if broken and sd > 0 and i in (1, 2):
                continue
            e = np.array((ex + sd * (0.8, -1.5, 1.2, 0)[i], sd * ey + (0, 1.0, -0.8, 0.6)[i], ez + sd * (0.5, -0.8, 1.0, -1.2)[i]))
            nrm = e / (29.0, 27.0, 21.0)
            nrm = nrm / np.linalg.norm(nrm)
            k = np.linalg.norm(e / (30.5, 28.5, 22.5))
            p = e / k + (0, 0, ax)                                       # on the skin
            for j in range(9):                                           # a socket: wood grown round it
                b = j * math.tau / 9
                s = np.cross(nrm, (0.1, 0.2, 1.0))
                s /= np.linalg.norm(s)
                t = np.cross(nrm, s)
                q = p + (s * math.cos(b) + t * math.sin(b)) * (r + 1.5)
                high = 1.35 if t[2] * math.sin(b) > 0.3 else 0.85        # heavier over the eye: it frowns
                m.bar(q - nrm * 2, q + nrm * (1.4 * high), (1.7 + 0.13 * r) * high, (BARK, BARK3, BARK2)[(i + j) % 3])
            c = p + nrm * 1.0
            D = np.sqrt((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2)
            if shut:
                m.fill(D < r + 1.6, BARK)
                m.fill((D < r + 1.8) & (np.abs(Z - c[2] + 0.3 * r + 0.10 * (Y - c[1]) ** 2 / r) < 0.6), RIM)
                continue
            m.fill(D < r, GLOW2)
            f = c + nrm * r * 0.55
            m.fill((D < r + 0.05) & (np.sqrt((X - f[0]) ** 2 + (Y - f[1]) ** 2 + (Z - f[2]) ** 2) < r * 0.62), GLOW)
    return m


def feeler(k=0, cut=False):
    """One of the two thin arms beside its fangs: from the origin of the
    box's left end forward, out, and down. Drawn for its left side."""
    m = Fine(96, 50, 66, 0.6)
    o = np.array((-38.0, -14.0, 40.0))
    pts = [o, o + (22, 15, 9), o + (46, 21, 5), o + (62, 15, -14), o + (66, 7, -36)] if k == 0 else [o, o + (18, 17, 13), o + (43, 25, 11), o + (64, 20, -6), o + (72, 14, -26)]
    rs = [6.6, 5.8, 5.0, 3.6, 0.8]
    if cut:
        pts, rs = pts[:2], [6.6, 5.0]
    P, r = limb(m, pts, rs, 481 + k, 1.6, 2, 1.2, n=36 if not cut else 14)
    if cut:
        for i in range(5):
            m.bar(P[-1], P[-1] + (6 + 2 * (i % 3), i - 2, 2 - i % 3), 1.7, WOOD if i % 2 else WOOD2, r2=0.4)
        return m
    roots(m, P, r, 485 + k, 5, (0.3, 0.8), (6, 13), 0.3)
    for i in (15, 26):
        burl(m, P[i], r[i] * 1.35, 488 + i)
    return m


def jaw(cut=False):
    """The left one of its two fangs: a crooked root, out from beside the
    mouth, then down and in to a point. Hinge at the left end."""
    m = Fine(80, 56, 76, 0.66)
    o = np.array((-28.0, -10.0, 56.0))
    pts = [o, o + (15, 10, 2), o + (31, 13, -8), o + (39, 7, -28), o + (34, -7, -47)]
    rs = [8.5, 9.6, 8.8, 5.8, 0.9]
    if cut:
        P, r = limb(m, pts[:3], rs[:3], 491, 1.0, 4, 1.3, n=20)
        for i in range(8):
            m.bar(P[-1] + (0, i % 3 * 3 - 3, i % 2 * 4 - 2), P[-1] + (4 + i % 3 * 2, i % 3 * 4 - 4, -8 - 3 * (i % 4)), 2.0, WOOD if i % 2 else WOOD2, r2=0.4)
        m.bar(P[-1], P[-1] + (3, 0, -4), 4.0, GLOW2)
        return m
    P, r = limb(m, pts, rs, 491, 1.0, 5, 1.3, n=48, tip=True)
    for i, l in ((24, 6), (29, 9), (33, 5), (37, 7)):                   # thorns down the inside, uneven
        m.bar(P[i] + (0, -r[i] * 0.6, 0), P[i] + (2, -r[i] * 0.6 - l, -2), 2.2, RIDGE, r2=0.4)
    burl(m, P[13] + (0, 6, 4), 6.0, 495)
    return m


# ------------------------------------------------------------- leaves, vines


def leaf(k):
    """A spray of leaves on the end of a bough: loose drifts of them, thin at
    the edge, with gaps to see through, and no two alike."""
    m = Fine(96, 90, 34, 0.7)
    rng = np.random.default_rng(500 + k)
    st = (1.35, 1.1, 1.55, 1.2)[k]
    lobes = []
    for c in range((4, 5, 4, 3)[k]):                                     # a few drifts of different size
        a = c * 2.1 + rng.uniform(-0.5, 0.5)
        d = rng.uniform(10, 21) if c else 0
        cx, cy, w = math.cos(a) * d * st, math.sin(a) * d, rng.uniform(8, 14) if c else 15
        for _ in range(int(w * 1.7)):
            b, q = rng.uniform(0, 6.28), w * rng.random() ** 0.6
            r = rng.uniform(2.6, 5.8) * (1.12 - 0.4 * q / w)
            lobes.append((cx + math.cos(b) * q * 1.15, cy + math.sin(b) * q, 11 + 8 * (1 - (q / w) ** 2) * w / 15 + rng.uniform(-2, 3), r))
    X, Y, Z = m._grid()
    f = noise3(m.g.shape, 3.4, 504 + k)
    D = np.full(m.g.shape, 9.0)
    up = np.zeros(m.g.shape)
    for x, y, z, r in lobes:
        e = np.sqrt((X - x) ** 2 + (Y - y) ** 2 + ((Z - z) * 1.45) ** 2) / r
        here = e < D
        D = np.where(here, e, D)
        up = np.where(here, (Z - z) / r + (z - 13) * 0.05, up)
    on = D < 0.80 + 0.50 * (f - 0.3)
    t = up + 1.0 * (f - 0.5)
    m.fill(on, LEAF)
    m.fill(on & (t < 0.0), LEAF2)
    m.fill(on & (t < -0.42), LEAF4)
    m.fill(on & (t > 0.50), LEAF3)
    for i in range((3, 1, 2, 4)[k]):                                     # blossom, here and there
        x, y, z, r = lobes[int(rng.integers(len(lobes)))]
        q = np.sqrt((X - x) ** 2 + (Y - y) ** 2 + (Z - z - r * 0.7) ** 2)
        m.fill(q < 2.3, BLOOM)
        m.fill((q < 2.5) & (f > 0.6), BLOOM2)
    for i in range(5):                                                   # the twigs that hold it
        x, y, z, r = lobes[int(rng.integers(len(lobes)))]
        tube(m, [(0, 0, 6), (x * 0.5, y * 0.5, 7), (x, y, z - r * 0.4)], [1.9, 1.3, 0.6], [BARK, BARK3], n=12)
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
    tube(m, [(-9, 0, 5), (-6, 0, 18), (0, 0, 31), (10, 0, 40), (17, 0, 41)], [6.6, 6.0, 4.8, 2.6, 0.7], [BARK2, BARK, BARK3, RIDGE], n=34)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 251)
    a = np.arctan2(Y, X + 6)
    base = np.broadcast_to((np.hypot((X + 7) / 11.5, Y / 11.0) < 1 + 0.06 * np.cos(7 * a)) & (Z < 7 + 3 * np.sin(a * 2 + 1)), m.g.shape)
    m.fill(base, BARK)
    m.fill(base & (np.cos(7 * a + 2 * n) > 0.5), BARK3)
    m.fill(base & (Z > 4.5) & (n > 0.55), MOSS)
    m.fill((m.g > 0) & (Z > 10) & (Z < 13) & (np.abs(n - 0.5) < 0.05), GLOW2)
    return m


PARTS = {"knot": knot, "knot_x": lambda: knot(True), "knot_s": shut_knot, "toes": toes, "toes_f": lambda: toes(True), "stump": stump,
         "waist": waist, "neck": neck, "head": head, "head_x": lambda: head(True), "head_s": lambda: head(False, True), "head_xs": lambda: head(True, True),
         "jaw": jaw, "jaw_x": lambda: jaw(True), "log": log, "knock": knock, "knock_x": lambda: knock(1), "hole": hole, "wreck": wreck, "rub": rub, "fang": fang}
for _n, _make, _many in (("thigh", thigh, 3), ("shank", shank, 3), ("cap", cap, 2), ("seg", seg, 3), ("bough", bough, 3), ("leaf", leaf, 4), ("feeler", feeler, 2)):
    PARTS.update({"%s_%d" % (_n, k): (lambda k=k, f=_make: f(k)) for k in range(_many)})
PARTS.update({"foot_%d" % k: (lambda k=k: foot(False, k)) for k in range(2)})
PARTS.update({"spear_%d" % k: (lambda k=k: foot(True, k)) for k in range(2)})
PARTS.update({"feeler_%d_x" % k: (lambda k=k: feeler(k, True)) for k in range(2)})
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
