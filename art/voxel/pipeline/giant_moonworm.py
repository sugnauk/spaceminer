"""The Moon worm in loose parts (godot/src/galaxy/deep/moon_body.gd strings and
turns them, as giants/worm_body.gd does the Great worm's), the crystal it eats
and the rock it throws.

    ring_a to ring_d a length of body: a loose collar of hide that flares over
                     the band of light behind it. No two alike.
    ring_o, _p       one with its light swollen out: where it can be hurt
    ring_x           one whose light has been shot out
    head             a round maw going down to its fire, teeth in rings
    fang             one of the hooks round the maw: folded in it is shut
    horn_0..2        blades of the crown behind them: laid back, or spread
    fin_0..2         swept back off its spine
    tail             the last length
    crys_0..3, _d    crystal of the heart; _d sucked dry
    rock_0..3        what it breaks loose
    moon             the moon from space, split

Style (Angus): natural, uneven, nothing repeated; dark hide in few tones, old
pale bone, one light. The design is space_giants.py scenes "crack" and "core".

    python3 art/voxel/pipeline/giant_moonworm.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_worm import Body, polar, tube, one_piece

HIDE, HIDE2, HIDE3, EDGE, RIM, DUST = "mo_hide", "mo_hide2", "mo_hide3", "mo_edge", "mo_rim", "mo_dust"
BONE, BONE2, BONE3 = "mo_bone", "mo_bone2", "mo_bone3"
SKIN, SKIN2, MAW = "mo_skin", "mo_skin2", "mo_maw"
GLOW, HOT, DIM, DEAD, DEAD2 = "mo_glow", "mo_hot", "mo_dim", "mo_dead", "mo_dead2"
AX = 46.0                      # the body's middle line above a part's foot
OLD = [HIDE2, BONE3, BONE2, BONE, BONE]


def wave(A, rng, k=4):
    """Something uneven round the body that closes on itself."""
    o = np.zeros_like(A)
    for n in range(1, k + 1):
        o = o + np.sin(A * n + rng.uniform(0, math.tau)) * rng.uniform(0.35, 1.0) / n ** 0.7
    return o / 1.6


def skin_of(m, on, X, A, R, top, rng, seed):
    """Paints hide: long folds along it, worn where it stands out, dust above."""
    n = noise3(m.g.shape, 10, seed)
    fold = np.sin(A * 15 + n * 5 + X * 0.05)
    m.fill(on, HIDE)
    m.fill(on & (fold > 0.50), HIDE3)
    m.fill(on & (fold < -0.62), HIDE2)
    n2 = noise3(m.g.shape, 22, seed + 40)
    grit = noise3(m.g.shape, 3, seed + 41)
    m.fill(on & (np.abs(A) < 1.3) & (n2 + 0.30 * (grit - 0.5) > 0.66 + 0.10 * np.abs(A)) & (R > top - 2.0), HIDE3)
    m.fill(on & (np.abs(A) < 0.9) & (n2 + 0.45 * (grit - 0.5) > 0.76) & (R > top - 1.4), DUST)
    return n


def ring(kind):
    rng = np.random.default_rng({"a": 3, "b": 14, "c": 25, "d": 36, "o": 47, "p": 58, "x": 69}[kind])
    lit, sore = kind != "x", kind in "op"
    m = Body(58, 106, 96)
    X, A, R = polar(m, AX)
    # the soft inside, and the light in it
    n1 = noise3(m.g.shape, 8, 7)
    m.fill((np.abs(X) < 23) & (R < 27.0 + 0.9 * np.sin(X * 1.1)), SKIN)
    m.fill((np.abs(X) < 23) & (R < 27.5) & (np.sin(X * 1.1) < -0.3), SKIN2)
    mid = -13.2 + 1.2 * wave(A, rng)
    wide = (3.9 if not sore else 6.2) + 1.9 * wave(A, rng) + 2.6 * (n1 - 0.5)
    out = 30.6 + 0.6 * wave(A, rng) + (1.6 if sore else 0)
    q = np.abs(X - mid) / np.maximum(wide, 1.4)
    band = (q < 1) & (R < out - 1.4 * q ** 2)
    if lit:
        m.fill(band, DIM)
        m.fill(band & (q < 0.72 + 0.3 * (n1 - 0.5)), GLOW)
        m.fill(band & (q < 0.30 + 0.35 * (n1 - 0.5)), HOT)
    else:
        torn = band & (R < out - 4.5 * n1)
        m.fill(torn, DEAD)
        m.fill(torn & (n1 > 0.55), DEAD2)
        m.fill(torn & (np.abs(noise3(m.g.shape, 15, 9) - 0.5) < 0.012), DIM)
    if lit:                                                            # the light of the one before it, where that is drawn first
        q2 = np.abs(X - mid - 24.5) / np.maximum(wide * 1.1, 1.6)
        b2 = (q2 < 1) & (R < 30.2 - 1.4 * q2 ** 2)
        m.fill(b2, DIM)
        m.fill(b2 & (q2 < 0.72 + 0.3 * (n1 - 0.5)), GLOW)
        m.fill(b2 & (q2 < 0.30 + 0.35 * (n1 - 0.5)), HOT)
    # the collar over it
    front = 7.0 + 0.8 * wave(A, rng)                                     # short of the light of the one before it
    rear = -8.2 + 2.2 * wave(A, rng, 6) + 2.4 * np.clip(noise3(m.g.shape, 7, 21)[:1] - 0.55, 0, 1) * 3
    t = np.clip((front - X) / (front - rear), 0, 1)
    top = 29.0 + 7.4 * np.sqrt(t) * (1 - 0.30 * np.clip((t - 0.80) / 0.2, 0, 1) ** 2) + 1.0 * wave(A, rng, 5) * t + 1.2 * np.sin(A * 9 + rng.uniform(0, 6)) * t
    on = (X < front) & (X > rear) & (R < top) & (R > 26)
    skin_of(m, on, X, A, R, top, rng, 5 + ord(kind))
    lip = on & (X < rear + 2.0) & (R > top - 3.2)
    m.fill(lip, EDGE)
    m.fill(on & (X < rear + 4.2) & (X >= rear + 2.0) & (R > top - 1.2), HIDE3)
    m.fill(on & (X < rear + 2.6) & (R < top - 4.2), RIM)
    und = on & (np.abs(A) > 2.35)
    m.fill(und, SKIN2)
    m.fill(und & (np.sin(X * 0.9 + np.sin(A * 6)) > 0.2), SKIN)
    if sore:                                                           # its light bulges out between the folds
        for i, a in enumerate(np.linspace(-2.0, 2.0, 9).repeat(2) + rng.uniform(-0.16, 0.16, 18)):
            r = rng.uniform(3.4, 6.0)
            o = np.array((-13.0 + 24.5 * (i % 2) + rng.uniform(-2, 1.5), math.sin(a) * 31.0, AX + math.cos(a) * 31.0))
            d2 = (X - o[0]) ** 2 / 1.25 + (m._grid()[1] - o[1]) ** 2 + (m._grid()[2] - o[2]) ** 2
            m.fill(d2 < r * r, DIM)
            m.fill(d2 < (r * 0.93) ** 2, GLOW)
            c = o + np.array((0, math.sin(a), math.cos(a))) * r * 0.55
            m.fill((d2 < r * r) & ((X - c[0]) ** 2 + (m._grid()[1] - c[1]) ** 2 + (m._grid()[2] - c[2]) ** 2 < (r * 0.62) ** 2), HOT)
    # old bone grown out of its flanks, long and low
    for a, k in {"a": ((-1.25, 1.1), (1.75, 0.8)), "b": ((0.8, 0.7), (1.5, 1.25)), "c": ((-1.8, 0.95), (-0.75, 0.6), (1.1, 0.75)),
                 "d": ((-1.0, 0.75), (1.95, 1.1)), "o": ((-1.5, 0.9),), "p": ((1.35, 1.0),), "x": ((-1.1, 0.8), (1.6, 0.6))}[kind]:
        v, w = np.array((0, math.sin(a), math.cos(a))), np.array((0, math.cos(a), -math.sin(a)))
        o = np.array((0, 0, AX)) + v * 32.5
        tube(m, [o + (11, 0, 0), o + v * 1.8 + (2, 0, 0), o + v * (4.8 * k) + w * rng.uniform(-3, 3) + (-9, 0, 0), o + v * (7.5 * k) + w * rng.uniform(-5, 5) + (-13 - 12 * k, 0, 0)],
             [1.0, 2.5 * k, 2.1 * k, 0.5], OLD, n=26, cut=rng.uniform(0.6, 0.85) if rng.random() < 0.3 else 1.0, seed=int(a * 50) + 90)
    return m


def fin(kind):
    """A long blade off its spine. Root at x = 22, up is +z."""
    m = Body(84, 16, 46)
    P = [[(24, 0, 3), (12, 0, 13), (-6, 1, 24), (-24, 0, 31), (-38, -1, 34)], [(24, 0, 3), (14, 0, 11), (-2, -1, 18), (-18, -2, 21), (-31, -2, 21)],
         [(24, 0, 3), (12, 0, 15), (0, 1, 26), (-10, 3, 34), (-22, 3, 40)]][kind]
    tube(m, P, [6.4, 5.4, 4.0, 2.4, 0.5], [HIDE2, HIDE, HIDE, HIDE3, EDGE], n=40, cut=0.62 if kind == 1 else 1.0, seed=kind + 3)
    Q = [(x - 1.5, y, z + 3.4) for x, y, z in P[1:]]
    tube(m, Q if kind != 1 else Q[:2], [1.4, 1.5, 1.1, 0.4] if kind != 1 else [1.4, 0.8], [DIM, GLOW, GLOW, HOT] if kind != 1 else [DIM, DIM], n=40)
    return m


def horn(kind):
    """A blade of the crown. Hinge at x = -40, its outside at +z."""
    m = Body(96, 20, 34)
    L = (86, 74, 80)[kind]
    P = [(-41, 0, 7), (-22, 0, 15 - kind), (4, (0, 1.5, -2)[kind], 20 - 3 * kind), (28, (0, 4, -5)[kind], 17 - 3 * kind), (-41 + L, (0, 6, -7)[kind], 7 + 2 * kind)]
    tube(m, P, [6.6, 6.0, 4.6, 2.9, 0.5], [HIDE2, BONE3, BONE2, BONE2, BONE, BONE], n=54, cut=0.66 if kind == 1 else 1.0, seed=kind + 11)
    m.bar((-44, 0, 6), (-33, 0, 11), 8.2, HIDE2, r2=6.6)
    tube(m, [(-30, 0, 5.2), (-12, 0, 10.4 - kind), (6, (0, 1.4, -2)[kind], 13.6 - 3 * kind), (20, (0, 3, -4)[kind], 13.2 - 3 * kind)], [1.6, 1.9, 1.5, 0.5], [DIM, GLOW, GLOW, HOT], n=40)
    n = noise3(m.g.shape, 6, 40 + kind)
    bone = np.isin(m.g, [V.M[BONE], V.M[BONE2]])
    m.fill(bone & (n > 0.74), BONE3)
    return m


def fang(kind):
    """A hook that closes over the maw. Hinge at x = -26."""
    m = Body(64, 14, 26)
    tube(m, [(-27, 0, 7), (-12, 0, 13), (8, (0, 1)[kind], 13), (27, (0, 2)[kind], 5)], [5.4, 4.6, 3.0, 0.5], OLD, n=34, cut=0.7 if kind else 1.0, seed=6)
    m.bar((-29, 0, 6), (-21, 0, 10), 6.2, SKIN2, r2=5.2)
    return m


HB = -30.0


def head():
    m = Body(66, 104, 98)
    X, A, R = polar(m, AX)
    rng = np.random.default_rng(8)
    x = X - HB
    t = np.clip(x / 46, 0, 1)
    top = 31 + 11.0 * np.sin(np.clip(t * 1.25, 0, 1) * math.pi * 0.5) + 1.1 * wave(A, rng, 6) + 1.0 * np.sin(A * 11 + 1) * t
    front = 46 + 2.0 * wave(A, rng, 7)
    on = (x > 0) & (x < front) & (R < top)
    m.fill(on & (R < 27), SKIN2)
    shell = on & (R >= 25)
    skin_of(m, shell, X, A, R, top, rng, 77)
    for i, x0 in enumerate((13, 27)):                                  # folds of the neck, lapping
        e = x0 + 2.4 * wave(A, rng, 6)
        m.fill(shell & (x > e) & (x < e + 6) & (R > top - 3.0 + (x - e) * 0.5), 0)
        m.fill(shell & (m.g > 0) & (x > e - 2) & (x <= e) & (R > top - 2.4), EDGE)
        m.fill(shell & (m.g > 0) & (x > e) & (x < e + 3.4) & (R > 26), DIM)
        m.fill(shell & (m.g > 0) & (x > e + 0.8) & (x < e + 2.4) & (R > 26), GLOW)
    lip = (x > front - 9) & (x < front + 3) & (R < top - 1.5) & (R > 25)
    m.fill(lip, SKIN)
    m.fill(lip & (np.sin(A * 26 + R * 0.3) > 0.4), SKIN2)
    # down into it: a funnel in steps, each ridge uneven, fire at the bottom
    depth = np.clip((front + 3 - x) / 44, 0, 1)
    bore = 33.0 - 21.0 * depth ** 0.8 + 1.5 * np.sin(depth * 30 + wave(A, rng) * 1.5)
    m.fill((x > 6) & (R < bore), 0)
    wall = (x > 3) & (x < front + 3) & (R >= bore) & (R < bore + 2.6) & (m.g > 0)
    m.fill(wall, SKIN2)
    m.fill(wall & (np.sin(depth * 30 + wave(A, rng) * 1.5) < -0.1), MAW)
    v = np.abs(np.sin(A * 4 + np.sin(depth * 9) * 0.9))
    m.fill(wall & (v < 0.16) & (depth > 0.2), DIM)
    m.fill(wall & (v < 0.07) & (depth > 0.35), GLOW)
    m.fill((x > 2) & (x < 8) & (R < 14), GLOW)
    m.fill((x > 5) & (x < 8) & (R < 9 + 2 * np.sin(A * 5)), HOT)
    for cnt, x0, r0, ln, r in ((21, 45, 33.0, 15, 2.1), (16, 32, 27.0, 13, 1.8), (11, 19, 21.0, 10, 1.5)):
        for k in range(cnt):
            if rng.random() < 0.08:
                continue
            a = (k + rng.uniform(-0.2, 0.2)) * math.tau / cnt
            v3, w3 = np.array((0, math.sin(a), math.cos(a))), np.array((0, math.cos(a), -math.sin(a)))
            g = rng.uniform(0.6, 1.15)
            o = np.array((HB + x0, 0, AX)) + v3 * r0
            tube(m, [o, o - v3 * ln * 0.45 * g + (4 * g, 0, 0), o - v3 * ln * g + w3 * 2.5 + (3 * g, 0, 0)], [r, r * 0.8, 0.4], [BONE2, BONE, BONE], n=10)
    return m


def tail():
    """Tapers to a point; two horns stand off it for a fluke."""
    m = Body(86, 84, 88)
    X, A, R = polar(m, AX)
    rng = np.random.default_rng(12)
    x = 40 - X
    t = np.clip(x / 78, 0, 1)
    k = (x + 2.0 * wave(A, rng, 5)) / 19.0
    f = k - np.floor(k)
    body = 31.0 * (1 - t) ** 0.8 + 2.0
    top = body * (0.86 + 0.18 * np.sqrt(f))
    on = (x > 0) & (x < 80) & (R < top)
    m.fill(on, SKIN2)
    skin_of(m, on & (R > top - 5), X, A, R, top, rng, 88)
    gl = on & (f < 0.24) & (R > top - 4)
    m.fill(gl, DIM)
    m.fill(gl & (f > 0.05) & (f < 0.18), GLOW)
    m.fill(on & (f > 0.90) & (R > top - 2), EDGE)
    return m


def crys(kind, dead=False):
    """A six-sided spike of the heart, standing along x, its foot at the left."""
    L, r = ((112, 13.5), (88, 11.0), (64, 9.0), (42, 6.5))[kind]
    m = Body(L + 6, r * 2.6 + 4, r * 2.6 + 4)
    X, Y, Z = m._grid()
    z = Z - (r * 1.3 + 2)
    t = np.clip((X + L / 2) / L, 0, 1)
    rr = np.where(t < 0.74 + 0.05 * kind, r * (0.80 + 0.26 * t), r * 1.02 * (1 - (t - 0.74 - 0.05 * kind) / (0.27 - 0.05 * kind)))
    qs = np.stack(np.broadcast_arrays(*[Y * math.cos(k * math.pi / 3 + 0.3) + z * math.sin(k * math.pi / 3 + 0.3) + (0.9 if k == kind else 0) for k in range(6)]))
    qs = np.sort(qs, 0)
    k0 = np.argmax(np.stack(np.broadcast_arrays(*[Y * math.cos(k * math.pi / 3 + 0.3) + z * math.sin(k * math.pi / 3 + 0.3) for k in range(6)])), 0)
    on = (qs[-1] < rr) & (np.abs(X) < L / 2)
    c = ("cx_a", "cx_b", "cx_c") if not dead else ("cx_e", "cx_f", "cx_e")
    for i in range(3):
        m.fill(on & ((k0 * 2 + kind) % 3 == i), c[i])
    edge = on & (qs[-1] - qs[-2] < 0.9) & (qs[-1] > rr - 1.5)
    n = noise3(m.g.shape, 9, 50 + kind)
    m.fill(edge & (n > 0.32), "cx_d" if not dead else "cx_b")
    vein = on & (np.abs(noise3(m.g.shape, 16, 60 + kind) - 0.5) < 0.018)
    m.fill(vein, "cx_d" if not dead else "mo_dead")
    if not dead:
        m.fill(on & (t > 0.93), "cx_d")
    return m


def rock(kind):
    r = (21, 14, 9, 5)[kind]
    m = Body(r * 2.9, r * 2.7, r * 2.5)
    X, Y, Z = m._grid()
    z = Z - r * 1.22
    n = noise3(m.g.shape, r * 0.9, 30 + kind)
    n2 = noise3(m.g.shape, 5, 34 + kind)
    rng = np.random.default_rng(kind + 2)
    d = np.sqrt((X / 1.18) ** 2 + Y ** 2 + (z / 0.9) ** 2)
    for _ in range(9):                                                 # flat broken faces
        v = rng.normal(0, 1, 3)
        v = v / np.linalg.norm(v)
        d = np.maximum(d, (X * v[0] + Y * v[1] + z * v[2]) * rng.uniform(1.18, 1.42))
    on = d < r * (0.74 + 0.42 * n)
    m.fill(on, "mr_a")
    m.fill(on & (n2 > 0.60), "mr_c")
    m.fill(on & (n2 < 0.36), "mr_b")
    m.fill(on & (np.abs(n - 0.5) < 0.03), "mr_f")
    m.fill(on & (z > r * 0.35) & (n2 > 0.52), "mr_d")
    return m


def moon():
    """The top half of it: pitted, split from the middle to one side, lit from
    inside. Drawn big (deep/hollow.gd)."""
    m = V.Model(80, 80, 40)
    m.extra = {}
    k = 70.0 / 37.0                                                     # drawn at twice the size
    X, Y, Z = (q * k for q in m._grid())
    r = 70.0
    n = noise3(m.g.shape, 14, 5) * 0.65 + noise3(m.g.shape, 5, 6) * 0.35
    d = np.sqrt(X ** 2 + Y ** 2 + (Z * 1.02) ** 2)
    top = r - 3 + 5 * n
    rng = np.random.default_rng(21)
    for _ in range(46):
        v = rng.normal(0, 1, 3)
        v[2] = abs(v[2])
        v = v / np.linalg.norm(v)
        q = 3 + 13 * rng.random() ** 3.2
        e = np.sqrt((X - v[0] * r) ** 2 + (Y - v[1] * r) ** 2 + (Z - v[2] * r) ** 2) / q
        top = top + q * 0.20 * (np.exp(-((e - 1) / 0.24) ** 2) - 1.3 * np.clip(1 - e ** 2.2, 0, 1))
    on = d < top
    c = 12 * np.sin(X * 0.045 + 0.6) + 5 * np.sin(X * 0.13)              # the split runs along x
    gap = 8.5 * np.clip(1.15 - np.abs(X + 6) / 62.0, 0, 1) ** 0.6 + 5 * (noise3(m.g.shape, 4, 9) - 0.5)
    side = np.abs(Y - c)
    cut = (side < gap) & (Z > 30 + side * 1.2)
    m.fill(on, "mr_d")
    m.fill(on & (n > 0.56), "mr_e")
    m.fill(on & (n < 0.43), "mr_c")
    m.fill(on & (d < top - 3), "mr_a")
    m.fill(on & cut, 0)
    near = on & ~cut & (side < gap + 2.0) & (Z > 28)
    m.fill(near & (d < top - 1.2), "mr_b")
    m.fill(near & (d < top - 12), "cx_b")
    m.fill(near & (d < top - 18), "cx_a")
    m.fill(near & (d < top - 14) & (np.sin(X * 0.21) > 0.62), GLOW)
    m.book = "moonworm"
    m.soft = False
    return m


PARTS = {"ring_%s" % q: (lambda q=q: ring(q)) for q in "abcdopx"}
PARTS.update({"head": head, "tail": tail, "moon": moon, "fang_0": lambda: fang(0), "fang_1": lambda: fang(1)})
for _k in range(3):
    PARTS["fin_%d" % _k] = lambda k=_k: fin(k)
    PARTS["horn_%d" % _k] = lambda k=_k: horn(k)
for _k in range(4):
    PARTS["crys_%d" % _k] = lambda k=_k: crys(k)
    PARTS["crys_%d_d" % _k] = lambda k=_k: crys(k, True)
    PARTS["rock_%d" % _k] = lambda k=_k: rock(k)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        m.soft = False
        m.book = "moonworm"
        if n[:4] in ("ring", "head", "tail", "moon", "rock"):
            m.extra["true_shade"] = True
        if n[:4] in ("horn", "fang", "fin_"):
            one_piece(m.g)
        for ax in range(3):
            for side in (0, -1):
                if np.take(m.g, side, axis=ax).any() and n != "moon":
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_dp_worm_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
