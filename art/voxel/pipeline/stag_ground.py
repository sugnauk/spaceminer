"""What stands and lies in the giant stag's meadow besides the flowers (godot/src/planets/giants/giant_hunt.gd,
den "meadow").

    tree_0, _1        a great old tree; _c split by a blow, _r the stump it leaves
    crown_0, _1       its boughs, hung with blossom
    rattle, rattle_x  the bait: two shed antlers slung from a stand, that knock like a rival; trodden flat
    tracks, rub, snag the three signs: where it ran, where it rubbed its brow, a tree it was stuck in
    chip_0..3         splinters and blossom in the air
    clod_0, _1        earth it throws, with the flowers still in it

A block is one voxel, as on the stag. Colours: voxlib.py BOOKS "meadow".

    python3 art/voxel/pipeline/stag_ground.py [part ...]
"""
import math
import sys

import numpy as np

import voxlib as V
from finer import noise3
from giant_ray import Fine
from giant_worm import tube

BARK, BARK2, BARK3, DARK, LICHEN, WOOD, WOOD2 = "mk1", "mk2", "mk3", "mk4", "mk5", "mk6", "mk7"
LEAVES = ("mg2", "mg1", "mg3", "mg4")
HANGS = (("mv1", "mv2", "mv4", "ml1"), ("mv3", "mv1", "mv2", "mv4"), ("mb2", "mb1", "mv4", "ml1"))
SOIL, SOIL2 = "mg5", "mk4"


def strand(m, p, L, r, tones):
    """Blossom hanging in a long tassel, dark where it hangs from and pale at its end."""
    n = max(4, int(L / 2.2))
    for i in range(n):
        u = i / (n - 1)
        w = r * (0.55 + 0.75 * math.sin(math.pi * min(1, u * 1.25 + 0.12))) * (1 - 0.55 * u)
        m.dot(p[0] + 0.7 * math.sin(i * 1.9), p[1] + 0.7 * math.cos(i * 2.3), p[2] - L * u, tones[min(3, int(u * 4))], max(0.8, w))


def trunk(m, k, state, tall, wide=1.0):
    X, Y, Z = m._grid()
    n, f = noise3(m.g.shape, 17, 191 + k), noise3(m.g.shape, 5, 193 + k)
    lean = ((0.06, -0.03), (-0.05, 0.02))[k]
    cx, cy = lean[0] * Z, lean[1] * Z
    a, R = np.arctan2(Y - cy, X - cx), np.hypot(X - cx, Y - cy)
    twist = a + 0.016 * Z + 0.8 * (n - 0.5)
    s = np.cos((7, 6)[k] * twist)
    r = wide * (12.5 + 16.0 * np.exp(-Z / 8.5) * (0.62 + 0.38 * np.cos(5 * a + k * 2)) - 0.045 * Z + 1.5 * s)
    end = tall + 5 * (f - 0.5) if state < 2 else 15 + 6 * np.sin(a * 3 + k) + 15 * (f - 0.5)
    on = np.broadcast_to((R < r) & (Z < end), m.g.shape)
    for where, mat in ((on, BARK), (on & (s > 0.5), BARK3), (on & (s > 0.92) & (f > 0.45), LICHEN), (on & (s < -0.5), BARK2), (on & (s < -0.9), DARK)):
        m.fill(where, mat)
    core = on & (R < r - 3.4) & (Z > end - 6)
    m.fill(core, WOOD2)
    m.fill(core & (np.sin(R * 2.4) > 0.3), WOOD)
    moss = on & (R > r - 1.4) & (Z < 4 + 12 * f) & (f > 0.42)
    m.fill(moss, "mg1")
    m.fill(moss & (f > 0.6), "mg2")
    for i in range(16 if state < 2 else 7):                        # flowers that grow on its roots
        b = i * 2.39996 + k
        q = 21 - 0.6 * (i % 5)
        m.dot(math.cos(b) * q, math.sin(b) * q, 4 + (i * 5) % 9, ("ml1", "mr1", "mb1", "mr3")[i % 4], 1.4)
    if state == 1:                                                  # split from the top: a white wound
        w = np.abs((X - cx) * math.cos(0.5 + k) + (Y - cy) * math.sin(0.5 + k) * 0.4 + 4 * np.sin(Z * 0.13) + 5 * (f - 0.5))
        gap = 0.3 + 4.4 * np.clip((Z - 22) / 70, 0, 1)
        front = np.broadcast_to((w < gap + 2.6) & (Y - cy < 0) | (w < gap + 2.6) & (Y - cy > 0), m.g.shape) & (m.g > 0) & np.broadcast_to(Z < tall - 6, m.g.shape)
        m.fill(front, WOOD2)
        m.fill(front & (f > 0.45), WOOD)
        m.fill(front & np.broadcast_to((w < gap) & (R > r - 5), m.g.shape), DARK)
    if state == 2:
        rng = np.random.default_rng(196 + k)
        for i in range(13):
            b = i * math.tau / 13 + rng.uniform(-0.2, 0.2)
            p = np.array((math.cos(b) * 8.5, math.sin(b) * 8.5, 9.0))
            m.bar(p, p + (math.cos(b) * 2.5, math.sin(b) * 2.5, rng.uniform(9, 24)), 2.0, (WOOD, WOOD2, BARK3)[i % 3], r2=0.6)
    return lean


TALL = (104, 96)
CROWN = 62                                                          # its crown's model begins this high (giant_hunt.gd CROWN)


def tree(k, state=0):
    """Older than anything else there: roots and a twisted trunk. Its crown is a model of its own."""
    m = Fine(66, 66, 118 if state < 2 else 42, 1.0)
    trunk(m, k, state, TALL[k])
    return m


def crown(k):
    """Low, wide and full of holes to see the sky through: a few boughs, leaves over them, and blossom
    hanging out of them in long tassels."""
    m = Fine(152, 124, 92, 1.0)
    lean = ((0.06, -0.03), (-0.05, 0.02))[k]
    rng = np.random.default_rng(40 + k)
    n = 8
    spots = []
    for i in range(n):                                              # its boughs: out, up, and over
        b = i * math.tau / n + rng.uniform(-0.25, 0.25) + k
        z = TALL[k] - 8 + rng.uniform(-9, 5)
        L = rng.uniform(42, 58) * (1.0 if i % 2 else 0.78)
        v = np.array((math.cos(b), math.sin(b) * 0.82, 0))
        p = np.array((lean[0] * z, lean[1] * z, z - CROWN))
        up = rng.uniform(16, 28)
        pts = [p, p + v * L * 0.35 + (0, 0, up * 0.8), p + v * L * 0.75 + (0, 0, up), p + v * L + (0, 0, up * 0.62)]
        tube(m, pts, [6.8, 5.0, 3.2, 1.4], [BARK, BARK3] if i % 2 else [BARK2, BARK], n=22)
        for j in range(6):
            u = (0.40 + 0.62 * j / 5 + rng.uniform(-0.04, 0.04)) * 3
            a = min(2, int(u))
            q = pts[a] + (pts[a + 1] - pts[a]) * (u - a) if u < 3 else pts[3]
            spots.append((i, j, q + np.array((rng.uniform(-7, 7), rng.uniform(-7, 7), rng.uniform(0, 4)))))
    for i, j, q in spots:                                           # a thin roof of leaves
        for _ in range(3):
            e = q + (rng.uniform(-6, 6), rng.uniform(-5, 5), rng.uniform(1, 4))
            m.dot(*e, LEAVES[(i + j) % 3], rng.uniform(2.2, 3.8))
        for c in range(5):                                          # sprays of blossom lying over it
            e = q + (rng.uniform(-8, 8), rng.uniform(-7, 7), rng.uniform(3, 6))
            m.dot(*e, HANGS[(i + (j > 2)) % 3][1 + c % 3], rng.uniform(1.7, 3.0))
    for i, j, q in spots:                                           # and under it more blossom than leaves
        for _ in range(4):
            e = q + (rng.uniform(-7, 7), rng.uniform(-7, 7), rng.uniform(-3, 0))
            strand(m, e, min(rng.uniform(16, 36), e[2] - 2), rng.uniform(1.9, 2.9), HANGS[(i + (j > 2)) % 3])
    return m


def antler(m, p, a, k, up=0.0):
    """A shed one, a hand's work long: the beam, the palm, its tines."""
    def at(x, y, z=0.0):
        c, s = math.cos(a), math.sin(a)
        return (p[0] + (x * c - y * s) * k, p[1] + (x * s + y * c) * k * (1 - up), p[2] + z * k + (x * s + y * c) * k * up)
    m.bar(at(0, 0), at(9, 3), 1.7 * k, "ms2", r2=1.3 * k)
    m.bar(at(9, 3), at(16, 9), 1.5 * k, "ms1", r2=3.2 * k)
    m.bar(at(16, 9), at(19, 17), 3.2 * k, "ms1", r2=2.4 * k)
    for x, y in ((24, 13), (26, 20), (21, 26), (14, 24)):
        m.bar(at(17, 13), at(x, y, 2), 1.5 * k, "ml1", r2=0.6)
    m.bar(at(4, 1), at(8, -7, 3), 1.2 * k, "ms1", r2=0.6)


def rattle(state=0):
    m = Fine(60, 40, 58, 1.0)
    if state:
        antler(m, (-14, -6, 2), 0.3, 0.9)
        antler(m, (6, 8, 2), 2.5, 0.8)
        for q in (((-22, 6, 2), (6, 2, 3)), ((-4, -12, 2), (22, -4, 2)), ((10, 10, 2), (24, 2, 2))):
            m.bar(*q, 1.7, WOOD2, r2=1.4)
        return m
    for x in (-19, 19):
        m.bar((x - 5, 0, 0), (x, 0, 46), 1.8, BARK3, r2=1.5)
        m.bar((x + 4, 5, 0), (x, 0, 40), 1.5, BARK, r2=1.2)
    m.bar((-23, 0, 46), (23, 0, 46), 1.6, WOOD2)
    for x, a in ((-9, 0.2), (9, 1.9)):
        m.bar((x, 0, 46), (x + (3 if x < 0 else -3), 1, 32), 0.7, WOOD)
        antler(m, (x + (3 if x < 0 else -3) - 9 * math.cos(a), 2, 18), a, 0.78, 0.85)
    return m


def tracks():
    """Cloven prints in pairs, deep, a long way apart: it was at a gallop."""
    m = Fine(120, 56, 5, 1.0)
    X, Y, Z = m._grid()
    f = noise3(m.g.shape, 5, 61)
    for x, y in ((-46, 7), (-37, -6), (-8, 8), (1, -7), (34, 7), (44, -5)):
        y0 = y + x * 0.10
        for g in (-1, 1):                                          # two long toes, a rim of earth pushed up behind
            d = np.hypot((X - x) / 8.0, (Y - y0 - g * (3.4 - 0.10 * (X - x))) / 2.5)
            ring = np.broadcast_to((d < 1.5) & (d + 0.5 * f > 0.8) & (Z < 1.2 + 1.6 * (X < x - 4) * f), m.g.shape)
            m.fill(ring, BARK)
            m.fill(ring & (f > 0.5), BARK3)
        for g in (-1, 1):
            d = np.hypot((X - x) / 8.0, (Y - y0 - g * (3.4 - 0.10 * (X - x))) / 2.5)
            m.fill(np.broadcast_to(d < 0.95, m.g.shape), 0)
            m.fill(np.broadcast_to((d < 0.95) & (Z < 1), m.g.shape), DARK)
    return m


def rub():
    """A young tree scraped white at twice your height, strips of hide hanging from it."""
    m = Fine(44, 44, 84, 1.0)
    X, Y, Z = m._grid()
    f = noise3(m.g.shape, 5, 71)
    cx = 3.0 * np.sin(Z * 0.035)
    R = np.hypot(X - cx, Y)
    a = np.arctan2(Y, X - cx)
    r = 5.4 + 7 * np.exp(-Z / 5) * (0.7 + 0.3 * np.cos(4 * a)) - 0.03 * Z + 0.5 * np.cos(6 * a)
    on = np.broadcast_to((R < r) & (Z < 78 + 8 * (f - 0.5)), m.g.shape)
    m.fill(on, BARK)
    m.fill(on & (np.cos(6 * a) > 0.5), BARK3)
    raw = on & (Z > 34 + 12 * f) & (Z < 70 - 10 * f) & (Y < 2)
    m.fill(raw, WOOD)
    m.fill(raw & (np.sin(X * 2.2 + f * 4) > 0.55), WOOD2)
    for i in range(7):
        x = -6 + i * 2.1
        z = 44 + (i * 7) % 17
        m.bar((x, -6.5, z), (x + 0.6, -8.0, z - 9 - i % 3 * 4), 0.9, ("mb2", "mv1", "mb1")[i % 3])
    for i in range(3):
        b = i * 2.2 + 0.5
        m.bar((0, 0, 72), (math.cos(b) * 13, math.sin(b) * 11, 80), 1.6, BARK, r2=0.8)
        m.dot(math.cos(b) * 13, math.sin(b) * 11, 80, LEAVES[i], 3.4)
    return m


def snag():
    """A stump with the end of a tine still in it, and the trampled ring where it pulled."""
    m = Fine(84, 66, 44, 1.0)
    trunk(m, 1, 2, 0, 0.92)
    m.bar((9, 10, 17), (25, 19, 21), 2.2, "ms1", r2=1.0)
    m.bar((15, 13, 18), (18, 22, 26), 1.4, "ml1", r2=0.6)
    rng = np.random.default_rng(81)
    for i in range(15):
        b = rng.uniform(0.1, 2.6)
        q = rng.uniform(26, 34)
        m.dot(math.cos(b) * q * 1.1, math.sin(b) * q * 0.9 - 1, 0.6, (SOIL, BARK2, SOIL2)[i % 3], rng.uniform(1.4, 3.0))
    return m


def chip(k):
    m = Fine(10, 10, 8, 1.0)
    if k < 2:
        m.bar((-3.5, -1, 3), (3.5, 1.5, 4), 1.4, (WOOD, BARK3)[k], r2=0.7)
    else:
        for i in range(5):
            b = i * math.tau / 5
            m.dot(math.cos(b) * 1.9, math.sin(b) * 1.9, 3, ("mv4", "ml1")[k - 2], 1.2)
        m.dot(0, 0, 3.6, "ml4", 0.8)
    return m


def clod(k):
    m = Fine(30, 30, 26, 1.0)
    X, Y, Z = m._grid()
    f = noise3(m.g.shape, 5, 90 + k)
    d = np.sqrt((X / 10) ** 2 + (Y / 9) ** 2 + ((Z - 10) / 8) ** 2) + 0.7 * (f - 0.5)
    m.fill(d < 1, SOIL)
    m.fill((d < 1) & (f > 0.55), BARK2)
    m.fill((d < 1) & (f < 0.35), SOIL2)
    for i in range(9):
        b, q = i * 2.4 + k, 2.5 + (i % 3) * 2.6
        p = np.array((math.cos(b) * q, math.sin(b) * q, 15.0))
        e = p + (math.cos(b) * 2, math.sin(b) * 2, 4 + i % 4)
        m.bar(p, e, 0.8, LEAVES[i % 4])
        if i % 2 == 0:
            m.dot(*e, ("ml1", "mr1", "mb1", "mv2", "mr3")[i // 2], 1.6)
    return m


PARTS = {"rattle": rattle, "rattle_x": lambda: rattle(1), "tracks": tracks, "rub": rub, "snag": snag}
for _k in range(2):
    for _s, _n in enumerate(("", "_c", "_r")):
        PARTS["tree_%d%s" % (_k, _n)] = lambda k=_k, s=_s: tree(k, s)
    PARTS["crown_%d" % _k] = lambda k=_k: crown(k)
    PARTS["clod_%d" % _k] = lambda k=_k: clod(k)
PARTS.update({"chip_%d" % k: (lambda k=k: chip(k)) for k in range(4)})

if __name__ == "__main__":
    for n in sys.argv[1:] or PARTS:
        m = PARTS[n]()
        w = (m.sx + 2) * (m.sz + 1)
        assert w <= 16384, "%s: a sheet of %d is too wide" % (n, w)
        m.book = "meadow"
        m.export("vx_gb_stag_" + n, blend=False, preview=False)
        print(n, m.g.shape, w)
