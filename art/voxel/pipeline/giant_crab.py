"""The Volcano crab, and the lava country it wades through.

A crab as broad as a house with a small volcano grown on its back, in loose
parts the game poses itself (godot/src/art/limbs.gd, strung together by
godot/src/planets/giants/crab_body.gd). Asleep it lies in the lava with only
the volcano above it. Parts of a limb lie along x from the joint they turn on,
front at +x, the creature's left at +y.

    shell            the broad carapace
    belly            what its legs hang from, under it
    cone_0..4[_x]    the volcano, in five slabs that hinge open at their foot
                     (_x: shot away to a stub)
    core             the molten back under them
    face, plate      its front with the throat, and the left of the two mouth plates
    stalk[_s]        an eye on its stalk (_s: shut)
    thigh_0..1, shin_0..1, toe_0..1   a walking leg
    arm, wrist       of a claw
    hand_0..1[_x], finger_0..1        0 the heavy crusher, 1 the long cutter
                     (_x: its shell cracked off, burning underneath)
    col_0..1[_c|_r]  basalt columns, cracked, down
    tracks, moult, wreck   what it leaves behind
    chill[_x], tip   the bait; the trophy
    bomb_0..1, chip_0..3, jet_0..5, crust_0..2   what flies and floats

Style: the bar Angus set. Basalt in few dark tones that follows the form, dark
hide under it, bone only at the points, lava for light and nothing else bright.
Drawn on a real crab: shell broader than long, legs flattened, claws unequal.
No two spines alike.

    python3 art/voxel/pipeline/giant_crab.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

import voxlib
from finer import noise3
from giant_ray import Fine
from giant_worm import tube

ROCK, ROCK2, ROCK3, ROCK4, RIM = "cr_rock", "cr_rock2", "cr_rock3", "cr_rock4", "cr_rim"
HIDE, HIDE2, HIDE3, HIDE4 = "cr_hide", "cr_hide2", "cr_hide3", "cr_hide4"
BONE, BONE2, BONE3 = "cr_bone", "cr_bone2", "cr_bone3"
GLOW, GLOW2, GLOW3, GLOW4, PUPIL = "cr_glow", "cr_glow2", "cr_glow3", "cr_glow4", "cr_pupil"
GUM, GUM2 = "cr_gum", "cr_gum2"
ASH, ASH2, ASH3, GLASS, GLASS2 = "cr_ash", "cr_ash2", "cr_ash3", "cr_glass", "cr_glass2"
SULPH, SULPH2, CHAR, IRON, IRON2 = "cr_sulph", "cr_sulph2", "cr_char", "cr_iron", "cr_iron2"

TH, SH, TO = 84.0, 74.0, 62.0                  # thigh, shin, toe: joint to joint
ARM, WRI, PALM = 74.0, 30.0, 62.0              # arm, wrist, and palm to the finger's hinge


def curve(x, at, vals):
    """A smooth line through vals at places `at` (monotone, no overshoot)."""
    at, v = np.asarray(at, float), np.asarray(vals, float)
    h = np.diff(at)
    d = np.diff(v) / h
    s = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / np.where(d[:-1] + d[1:] == 0, 1, d[:-1] + d[1:]), 0), [d[-1]]])
    x = np.clip(np.asarray(x, float), at[0], at[-1])
    k = np.clip(np.searchsorted(at, x) - 1, 0, len(at) - 2)
    t = (x - at[k]) / h[k]
    t2, t3 = t * t, t * t * t
    return v[k] * (2 * t3 - 3 * t2 + 1) + h[k] * s[k] * (t3 - 2 * t2 + t) + v[k + 1] * (3 * t2 - 2 * t3) + h[k] * s[k + 1] * (t3 - t2)


def n3(m, size, seed):
    return noise3(m.g.shape, size / m.cell, seed)


def cells(m, size, seed, squash=(1, 1, 1)):
    """Distance to the nearest edge between cells of cracked rock, and which cell."""
    X, Y, Z = m._grid()
    warp = [(n3(m, size * 0.9, seed + 7 + i) - 0.5) * size * 0.8 for i in range(3)]
    P = [(q + w) / (size * k) for q, w, k in zip((X, Y, Z), warp, squash)]
    base = [np.floor(p).astype(int) for p in P]
    best = np.full(m.g.shape, 9.0)
    nxt = np.full(m.g.shape, 9.0)
    who = np.zeros(m.g.shape)

    def h(i, j, k, s):
        v = np.sin(i * 127.1 + j * 311.7 + k * 74.7 + s * 53.3 + seed) * 43758.5453
        return v - np.floor(v)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                i, j, k = base[0] + a, base[1] + b, base[2] + c
                d = np.sqrt((i + h(i, j, k, 1) - P[0]) ** 2 + (j + h(i, j, k, 2) - P[1]) ** 2 + (k + h(i, j, k, 3) - P[2]) ** 2)
                near = d < best
                nxt = np.where(near, best, np.minimum(nxt, d))
                who = np.where(near, h(i, j, k, 4), who)
                best = np.where(near, d, best)
    return nxt - best, who


def rock(m, on, seed, tone=None, big=15.0, cracks=0.0, crust=0.5):
    """Basalt: broad plates of a few tones, dark seams, worn pale along edges.
    tone: -1..1 per voxel, lighter up. cracks: how wide the seams burn."""
    e, who = cells(m, big, seed)
    t = (0 if tone is None else tone) + 0.55 * (who - 0.5) + 0.7 * (n3(m, 7, seed + 3) - 0.5)
    m.fill(on, ROCK)
    m.fill(on & (t > 0.34), ROCK3)
    m.fill(on & (t < -0.30), ROCK2)
    seam = e < 0.075
    m.fill(on & seam, RIM)
    m.fill(on & ~seam & (e < 0.15) & (t > 0.12), ROCK4)
    if cracks > 0:
        hot = n3(m, 34, seed + 5)
        m.fill(on & (e < 0.13 * cracks) & (hot > crust), GLOW4)
        m.fill(on & (e < 0.085 * cracks) & (hot > crust), GLOW3)
        m.fill(on & (e < 0.045 * cracks) & (hot > crust + 0.06), GLOW2)
    return e


def limb(m, L, at, wide, high, seed, bow=0.0, side=0.0, keel=0.12, p=2.2, crust=0.1, ax=None, x0=None, cy=None):
    """A flattened limb along x, from its joint at x0: basalt over its back,
    hide below, folds round its ends. Returns (surface 0..1, x, up)."""
    X, Y, Z = m._grid()
    x = X - x0
    u = np.clip(x / L, at[0], at[-1])
    w, h = curve(u, at, wide), curve(u, at, high)
    f = np.clip(u, 0, 1)
    yy = Y - side * np.sin(f * math.pi) - (0 if cy is None else cy)
    zz = Z - ax - bow * np.sin(f * math.pi)
    n = n3(m, 11, seed)
    a = np.arctan2(yy / w, zz / h)                                       # 0 up
    end = np.clip(np.maximum(at[0] * L - x, x - at[-1] * L), 0, None)
    R = (np.abs(yy / w) ** p + np.abs(zz / h) ** p) ** (1 / p)
    R = R - keel * np.exp(-(a / 0.34) ** 2) - 0.10 * (n - 0.5) + end * 0.3
    on = R < 1
    m.fill(on, HIDE)
    up = np.cos(a)
    stripe = np.sin(x * 0.33 + 3.0 * n3(m, 20, seed + 1) + 0.5 * np.abs(a) * 3)
    m.fill(on & (up + 0.3 * n < -0.35), HIDE2)
    m.fill(on & (np.abs(up - 0.05) < 0.30) & (stripe > 0.15), HIDE3)
    m.fill(on & (np.abs(up - 0.08) < 0.17) & (stripe > 0.72), HIDE4)
    edge = up + 0.55 * (n3(m, 9, seed + 2) - 0.5) - 0.12 * np.sin(x * 0.21 + seed)
    plate = on & (edge > crust)
    rock(m, plate, seed + 11, 0.9 * (up - 0.55), 12.0)
    m.fill(on & (np.abs(edge - crust) < 0.07), RIM)
    return R, x, a


def spine(m, p, v, l, r, tip=BONE2):
    """A thorn of rock, worn to bone at its point."""
    p, v = np.asarray(p, float), np.asarray(v, float)
    v = v / np.linalg.norm(v)
    b = v + np.array((0.25, 0, 0.1))
    b /= np.linalg.norm(b)
    m.bar(p - v * r, p + v * l * 0.5, r, ROCK2, r2=r * 0.66)
    m.bar(p + v * l * 0.42, p + v * l * 0.5 + b * l * 0.28, r * 0.68, ROCK3, r2=r * 0.42)
    m.bar(p + v * l * 0.5 + b * l * 0.26, p + v * l * 0.5 + b * l * 0.5, r * 0.42, tip, r2=0.35)




# --------------------------------------------------------------- walking legs


def thigh(k=0):
    m = Fine(116, 44, 52, 0.62)
    ax, x0 = 22.0, -42.0
    g = np.random.default_rng(100 + k)
    at = (-0.12, -0.04, 0.12, 0.45, 0.80, 0.98, 1.07)
    limb(m, TH, at, (5, 8.5, 10.5, 11.5, 10.5, 9.5, 5), (6, 10, 13.5, 16.0, 13.5, 11.0, 6), 101 + k * 20, 3.0, (2, -2)[k], 0.16, crust=0.18, ax=ax, x0=x0)
    for i in range(6):                                                   # along its upper edge, bigger toward the knee
        u = 0.2 + 0.13 * i + g.uniform(-0.04, 0.04)
        if g.random() < 0.2:
            continue
        spine(m, (x0 + u * TH, g.uniform(-3, 3), ax + 16.5 + 3 * math.sin(u * 3.14) - 7 * max(0, u - 0.6)), (0.5, g.uniform(-0.35, 0.35), 1), g.uniform(5, 8) * (0.7 + 0.8 * u), 2.0 + 1.3 * u)
    m.g = m.g[::-1].copy()                                               # its hip at the right: the game leaves out what is under the shell
    return m


def shin(k=0):
    """Wrist of the leg and the length under it, as one: a knob, then a blade."""
    m = Fine(114, 42, 52, 0.60)
    ax, x0 = 22.0, -40.0
    g = np.random.default_rng(140 + k)
    at = (-0.16, -0.06, 0.08, 0.20, 0.32, 0.62, 0.94, 1.07)
    limb(m, SH, at, (5, 10, 11.5, 10.5, 8.0, 9.0, 7.0, 4), (6, 11, 13.0, 12.0, 9.5, 12.0, 8.0, 5), 141 + k * 20, 1.0, (1.5, -1.5)[k], 0.15, crust=0.05, ax=ax, x0=x0)
    X, Y, Z = m._grid()
    fold = np.abs(X - x0 - 0.255 * SH + 0.15 * (Z - ax)) < 1.0            # the fold below that knob: a little light
    n = n3(m, 7, 143 + k)
    m.fill((m.g > 0) & fold, GLOW4)
    m.fill((m.g > 0) & fold & (n > 0.56), GLOW3)
    for i in range(3):
        spine(m, (x0 + (0.02, 0.10, 0.19)[i] * SH, (4, -5, 2)[i], ax + 13), ((-0.2, 0.1, 0.4)[i], (0.3, -0.5, 0.1)[i], 1), (9, 12, 8)[(i + k) % 3], 3.4)
    for i in range(4):
        u = 0.42 + 0.14 * i + g.uniform(-0.04, 0.04)
        spine(m, (x0 + u * SH, g.uniform(-2, 2), ax + 11 - 6 * max(0, u - 0.6)), (0.6, g.uniform(-0.4, 0.4), 1), g.uniform(4, 8), 2.0)
    return m


def toe(k=0):
    """The last length: a curved spike, bone for its last third."""
    m = Fine(88, 34, 40, 0.55)
    ax, x0 = 22.0, -34.0
    X, Y, Z = m._grid()
    at = (-0.10, 0.0, 0.10, 0.4, 0.72, 0.92, 1.0)
    R, x, a = limb(m, TO, at, (4.5, 7.5, 8.0, 6.6, 4.4, 2.2, 0.7), (5, 8.5, 9.5, 8.0, 5.2, 2.6, 0.8), 180 + k * 20, 5.0, 0, 0.08, crust=0.25, ax=ax, x0=x0)
    on = m.g > 0
    u = x / TO + 0.10 * (n3(m, 5, 183 + k) - 0.5) - 0.05 * np.cos(a * 2)
    line = np.sin(a * 6 + 0.04 * x)
    m.fill(on & (u > 0.52), BONE3)
    m.fill(on & (u > 0.62), BONE2)
    m.fill(on & (u > 0.62) & (line > 0.8), BONE3)
    m.fill(on & (u > 0.80), BONE)
    spine(m, (x0 + 9, 0, ax + 9), (0.5, 0.2, 1), 6 + 3 * k, 2.2)
    return m


# --------------------------------------------------------------------- claws


def arm():
    m = Fine(118, 58, 66, 0.68)
    ax, x0 = 23.0, -40.0
    at = (-0.14, -0.04, 0.12, 0.45, 0.80, 1.0, 1.10)
    limb(m, ARM, at, (6, 11, 14, 16.5, 17.0, 14, 7), (7, 12, 15, 18.0, 19.0, 15, 8), 210, 3.0, 2.0, 0.10, crust=0.05, ax=ax, x0=x0)
    for x, y, z, vy, l, r in ((12, 5, 17, 0.4, 9, 3.0), (30, -4, 21, -0.3, 14, 3.8), (44, 8, 21, 0.6, 9, 3.0), (60, 0, 20, 0.0, 17, 4.4), (66, 13, 11, 1.4, 11, 3.4)):
        spine(m, (x0 + x, y, ax + z), (0.35, vy, 1), l, r)
    m.g = m.g[::-1].copy()                                               # as the thighs
    return m


def wrist():
    m = Fine(74, 60, 62, 0.62)
    ax, x0 = 26.0, -16.0
    at = (-0.42, -0.2, 0.15, 0.6, 1.0, 1.3)
    limb(m, WRI, at, (7, 14, 18, 18, 14, 7), (8, 14, 18, 18, 14, 8), 230, 2.0, 0, 0.08, crust=-0.05, ax=ax, x0=x0)
    X, Y, Z = m._grid()
    for q in (-6.5, 25.0):                                               # both folds glow
        d = np.abs(X - x0 - q + 0.10 * (Z - ax))
        n = n3(m, 8, 233)
        m.fill((m.g > 0) & (d < 1.0), GLOW4)
        m.fill((m.g > 0) & (d < 1.0) & (n > 0.54), GLOW3)
    for x, y, z, vx, vy, l, r in ((2, 9, 16, -0.2, 0.5, 13, 4.2), (14, -7, 18, 0.3, -0.3, 10, 3.6), (18, 16, 9, 0.5, 1.6, 12, 3.8)):
        spine(m, (x0 + x, y, ax + z), (vx, vy, 1), l, r)
    return m


def teeth(m, line, down, seed, sizes):
    """Blunt grinding teeth along a finger's inner edge, no two alike."""
    g = np.random.default_rng(seed)
    n = len(sizes)
    for i, s in enumerate(sizes):
        t = (i + 0.5) / n * (len(line) - 1)
        k = int(t)
        p = np.asarray(line[k], float) * (1 - t + k) + np.asarray(line[min(k + 1, len(line) - 1)], float) * (t - k)
        v = np.asarray(down, float) + (g.uniform(-0.3, 0.3), 0, g.uniform(-0.2, 0.2))
        m.bar(p - v * s, p + v * s * 0.9, s, BONE3, r2=s * 0.75)
        m.bar(p + v * s * 0.8, p + v * s * 1.5, s * 0.72, BONE2, r2=s * 0.45)


HAND = (                                       # palm half widths (y), heights, and its fixed finger
    dict(w=(9, 17, 25, 30, 29, 24), h=(9, 15, 20, 23, 21, 16), finger=((PALM - 8, 15, 0), (PALM + 14, 31, -1), (PALM + 40, 30, -2), (PALM + 58, 12, -2)), r=(14, 10.5, 7.6, 1.2), teeth=(5.0, 6.4, 4.4, 5.2, 3.0)),
    dict(w=(8, 13, 18, 20.5, 19, 16), h=(8, 13, 16, 17, 16, 13), finger=((PALM - 8, 10, 0), (PALM + 22, 18, -1), (PALM + 48, 17, -2), (PALM + 70, 5, -2)), r=(11, 8.6, 6, 0.9), teeth=(2.6, 3.4, 2.2, 3.0, 2.0, 2.6, 1.6)),
)


def hand(k=0, cracked=False):
    """Palm and the finger that does not move (on its left, +y). The claw
    opens flat, side to side, as the game sees it from above."""
    q = HAND[k]
    m = Fine((164, 176)[k], (112, 82)[k], (72, 58)[k], (0.80, 0.74)[k])
    ax, x0 = (30.0, 25.0)[k], (-62.0, -68.0)[k]
    X, Y, Z = m._grid()
    x = X - x0
    at = (-0.16, 0.0, 0.28, 0.62, 0.95, 1.12)
    u = np.clip(x / PALM, at[0], at[-1])
    w, h = curve(u, at, q["w"]), curve(u, at, q["h"])
    yy = Y - 2.0
    zz = Z - ax
    end = np.clip(np.maximum(at[0] * PALM - x, x - at[-1] * PALM), 0, None)
    n = n3(m, 13, 250 + k)
    a = np.arctan2(yy / w, zz / h)
    R = (np.abs(yy / w) ** 2.3 + np.abs(zz / h) ** 2.3) ** (1 / 2.3) - 0.10 * (n - 0.5) + end * 0.14
    F = np.array(q["finger"]) + (x0, 0, ax)
    rs = q["r"]
    t = np.linspace(0, 3, 34)
    C = np.stack([curve(t, range(4), F[:, j]) for j in range(3)], 1)
    r = curve(t, range(4), rs)
    best = np.full(m.g.shape, 99.0)
    along = np.zeros(m.g.shape)
    for i in range(33):                                                  # the finger as one swept field, so it runs out of the palm
        v = C[i + 1] - C[i]
        s = np.clip(((X - C[i][0]) * v[0] + (Y - C[i][1]) * v[1] + (Z - C[i][2]) * v[2]) / float(v @ v), 0, 1)
        rr = r[i] + (r[i + 1] - r[i]) * s
        d = np.sqrt((X - C[i][0] - s * v[0]) ** 2 + (Y - C[i][1] - s * v[1]) ** 2 + ((Z - C[i][2] - s * v[2]) * 1.12) ** 2) / rr
        c = d < best
        best = np.where(c, d, best)
        along = np.where(c, t[i] + s * (t[i + 1] - t[i]), along)
    best = best - 0.10 * (n - 0.5)
    J = -np.log(np.exp(-7 * np.minimum(R, 6)) + np.exp(-7 * np.minimum(best, 6))) / 7
    on = J < 1
    teeth(m, [c - (0, r[i] * 0.86, 0) for i, c in enumerate(C)][13:31], (0, -1, 0), 255 + k, q["teeth"])
    m.fill(on, HIDE)
    up = np.where(best < R, (Z - ax) / 11.0, np.cos(a))
    grain = np.sin(x * 0.16 + 5 * n3(m, 24, 257 + k) + 0.10 * Y)
    m.fill(on & (up < -0.25), HIDE2)
    m.fill(on & (np.abs(up - 0.15) < 0.40) & (grain > 0.25), HIDE3)
    m.fill(on & (np.abs(up - 0.18) < 0.24) & (grain > 0.80), HIDE4)
    edge = up + 0.6 * (n3(m, 10, 259 + k) - 0.5) - 0.32 * np.clip(along - 0.9, 0, 3) * (best < R) - 0.05
    slab = on & (edge > 0.28)
    if cracked:                                                          # what lay on it is gone: raw and burning
        hole = slab & (x > 2) & (x < PALM * 1.02) & (n3(m, 16, 262 + k) + 0.25 * (np.abs(yy) < w * 0.7) > 0.45)
        rock(m, slab & ~hole, 260 + k, 0.8 * (up - 0.6), 14.0)
        e, who = cells(m, 9.0, 264 + k)
        deep = hole & (J < 0.90)
        m.fill(hole, 0)
        m.fill(deep, GLOW3)
        m.fill(deep & (e < 0.26), GLOW4)
        m.fill(deep & (e < 0.10), GUM2)
        m.fill(deep & (e > 0.42), GLOW2)
        m.fill(deep & (e > 0.62), GLOW)
    else:
        rock(m, slab, 260 + k, 0.8 * (up - 0.6), 14.0, cracks=1.0, crust=0.60)
    m.fill(on & (m.g > 0) & (np.abs(edge - 0.28) < 0.05), RIM)
    tip = on & (best < R) & (along + 0.25 * (n - 0.5) > 2.05)
    m.fill(tip, BONE3)
    m.fill(tip & (along > 2.28), BONE2)
    m.fill(tip & (along > 2.62), BONE)
    fold = on & (np.abs(x + 1.5 + 0.1 * zz) < 1.4)
    m.fill(fold, GLOW3)
    m.fill(on & (np.abs(x + 1.5 + 0.1 * zz) < 0.6), GLOW2)
    g = np.random.default_rng(270 + k)
    for i in range((6, 7)[k]):                                           # down its outer side
        s = 0.12 + i * 0.17
        if s < 0.95:
            p = (x0 + s * PALM, float(curve(s, at, q["w"])) * 0.92 + 2, ax + g.uniform(-1, 6))
        else:
            c = C[int(min(30, (s - 0.85) * 30))]
            p = (c[0], c[1] + float(rs[0]) * 0.62, c[2] + 2)
        spine(m, p, (g.uniform(-0.1, 0.5), 1, g.uniform(0.1, 0.8)), g.uniform(6, 13) * (1.1, 0.8)[k], g.uniform(2.6, 4.2) * (1.1, 0.8)[k])
    return m


def finger(k=0):
    """The finger that moves, hinge at its left end; closes toward +y."""
    m = Fine((112, 118)[k], (54, 40)[k], (48, 40)[k], (0.70, 0.66)[k])
    ax, x0 = (22.0, 18.0)[k], (-40.0, -46.0)[k]
    L = (60.0, 74.0)[k]
    X, Y, Z = m._grid()
    F = np.array(((-4, 2, 0), (L * 0.3, -9, 1), (L * 0.72, -7, 0), (L, 8, -1)) if k == 0 else ((-4, 1, 0), (L * 0.32, -6, 1), (L * 0.75, -4, 0), (L, 7, -1)), float) + (x0, 0, ax)
    rs = (12.5, 12.0, 8.0, 1.2) if k == 0 else (9.0, 8.2, 5.6, 0.9)
    t = np.linspace(0, 3, 34)
    C = np.stack([curve(t, range(4), F[:, j]) for j in range(3)], 1)
    r = curve(t, range(4), rs)
    teeth(m, [c + (0, r[i] * 0.80, 0) for i, c in enumerate(C)][9:31], (0, 1, 0), 285 + k, (4.4, 5.6, 4.0, 4.8, 2.8) if k == 0 else (2.4, 3.0, 2.0, 2.8, 2.0, 2.4, 1.5))
    best = np.full(m.g.shape, 99.0)
    along = np.zeros(m.g.shape)
    n = n3(m, 11, 280 + k)
    for i in range(33):
        v = C[i + 1] - C[i]
        s = np.clip(((X - C[i][0]) * v[0] + (Y - C[i][1]) * v[1] + (Z - C[i][2]) * v[2]) / float(v @ v), 0, 1)
        d = np.sqrt((X - C[i][0] - s * v[0]) ** 2 + (Y - C[i][1] - s * v[1]) ** 2 + ((Z - C[i][2] - s * v[2]) * 1.05) ** 2) / (r[i] + (r[i + 1] - r[i]) * s)
        c = d < best
        best = np.where(c, d, best)
        along = np.where(c, t[i] + s * (t[i + 1] - t[i]), along)
    on = best - 0.10 * (n - 0.5) < 1
    up = (Z - ax) / 10.0
    grain = np.sin(X * 0.2 + 4 * n3(m, 18, 281 + k))
    m.fill(on, HIDE)
    m.fill(on & (up < -0.25), HIDE2)
    m.fill(on & (np.abs(up - 0.1) < 0.4) & (grain > 0.3), HIDE3)
    m.fill(on & (np.abs(up - 0.1) < 0.2) & (grain > 0.82), HIDE4)
    edge = up + 0.5 * (n3(m, 9, 283 + k) - 0.5) - 0.35 * np.clip(along - 0.8, 0, 3)
    rock(m, on & (edge > 0.22), 284 + k, 0.6 * (up - 0.5), 11.0)
    m.fill(on & (np.abs(edge - 0.22) < 0.05), RIM)
    tip = on & (along + 0.25 * (n - 0.5) > 1.95)
    m.fill(tip, BONE3)
    m.fill(tip & (along > 2.2), BONE2)
    m.fill(tip & (along > 2.6), BONE)
    for i in range(3):
        c = C[7 + i * 6]
        spine(m, (c[0], c[1] - r[7 + i * 6] * 0.8, c[2] + 3), (0.3, -1, 0.5), (10, 7, 5)[i] * (1, 0.8)[k], (3.4, 2.8, 2.0)[i] * (1, 0.8)[k])
    return m


# ---------------------------------------------------------------------- body


# Half its breadth from rear to front, as a real shell has it: widest ahead of
# the middle, drawn in behind.
OUT_X = (-66, -58, -40, -18, 4, 22, 36, 47, 55, 59)
OUT_Y = (20, 40, 62, 82, 95, 98, 90, 72, 44, 6)
CONE = (-14.0, 0.0)                            # where the volcano stands on it
SEAT = 24.0                                    # how high the shell's rim is in its model


def shell():
    m = Fine(150, 232, 64, 0.88)
    X, Y, Z = m._grid()
    x = X
    half = curve(x, OUT_X, OUT_Y) * (1 + 0.05 * (n3(m, 30, 400) - 0.5))
    q = np.abs(Y) / half
    end = np.clip(np.maximum(OUT_X[0] - x, x - OUT_X[-1]), 0, None)
    q = np.maximum(q, 0) + end * 0.6
    body = np.clip(1 - q ** 2.3, 0, None)
    lift = 27.0 * body ** 0.55 * (0.80 + 0.20 * np.cos((x + 8) / 70.0 * 1.3))
    # the lobes every crab's back has, with furrows between them
    lob = 0
    for lx, ly, sx, sy, h in ((30, 0, 17, 22, 5), (24, 40, 15, 20, 4.0), (2, 66, 24, 20, 5.0), (-34, 38, 20, 20, 3.5), (44, 27, 9, 14, 3)):
        for sd in ((0,) if ly == 0 else (-1, 1)):
            lob = lob + h * np.exp(-((x - lx) / sx) ** 2 - ((Y - sd * ly) / sy) ** 2)
    top = SEAT + lift + lob + 3.0 * (n3(m, 12, 401) - 0.5) * (body > 0.02)
    low = SEAT - 9.0 * body ** 0.6 - 1.5
    on = (q < 1) & (Z < top) & (Z > low)
    slope = np.clip(body, 0, 1)
    d = np.hypot(x - CONE[0], Y - CONE[1])
    rock(m, on, 410, 0.75 * (slope - 0.62) + 0.05 * (lob - 1.5), 19.0, cracks=1.15, crust=0.70 - 0.28 * np.exp(-((d - 52) / 24) ** 2) + 0.25 * np.clip((x - 22) / 12, 0, 1))
    under = on & (Z < SEAT - 1.0 + 2 * (n3(m, 8, 402) - 0.5))
    m.fill(under, HIDE)
    m.fill(under & (Z < SEAT - 5), HIDE2)
    m.fill(on & (np.abs(Z - SEAT + 1.0) < 0.8) & (q > 0.8), HIDE4)
    g = np.random.default_rng(420)
    for sd in (-1, 1):                                                   # teeth of its edge: small by the eyes, long at the widest, none behind
        for i, xx in enumerate((50, 43, 35, 26, 15, 3, -11)):
            xx += g.uniform(-2, 2)
            yy = float(curve(xx, OUT_X, OUT_Y))
            t = float(curve(xx + 1, OUT_X, OUT_Y)) - float(curve(xx - 1, OUT_X, OUT_Y))
            nrm = np.array((-t / 2, 1.0)) / math.hypot(t / 2, 1)
            l = (5, 7, 9, 12, 17, 11, 6)[i] * g.uniform(0.85, 1.2)
            r = (2.6, 3.4, 4.2, 5.2, 6.2, 4.4, 3.0)[i]
            spine(m, (xx - nrm[0] * 4, sd * (yy - nrm[1] * 4), SEAT + 3), (nrm[0] + 0.45, sd * nrm[1], 0.18), l + 4, r)
    for i in range(16):                                                  # lumps of old slag, low and few
        b, dd = g.uniform(0, 6.28), g.uniform(50, 76)
        px, py = CONE[0] + math.cos(b) * dd * 0.8, math.sin(b) * dd
        if px > 48 or px < -56 or abs(py) > float(curve(px, OUT_X, OUT_Y)) * 0.85:
            continue
        qq = abs(py) / float(curve(px, OUT_X, OUT_Y))
        z = SEAT + 27 * (1 - qq ** 2.3) ** 0.55
        r = g.uniform(2.6, 5.5)
        D = np.sqrt(((X - px) / 1.3) ** 2 + (Y - py) ** 2 + ((Z - z + 1) * 1.3) ** 2) + 2 * (n3(m, 5, 425) - 0.5)
        m.fill(D < r, ROCK2 if i % 3 else ROCK)
        m.fill((D < r) & (Z > z + r * 0.35), ROCK3)
    return m


def belly():
    """Under the shell: ribbed plates, and the sockets of ten limbs."""
    m = Fine(118, 150, 44, 0.86)
    X, Y, Z = m._grid()
    ax = 22.0
    n = n3(m, 14, 440)
    R = np.sqrt((X / 52.0) ** 2 + (Y / 66.0) ** 2 + ((Z - ax) / 20.0) ** 2)
    m.fill(R < 0.94 + 0.10 * n, HIDE)
    rib = np.sin(X * 0.42 + 0.004 * Y * Y)
    m.fill((R < 0.94 + 0.10 * n) & (rib < -0.55), HIDE2)
    m.fill((R < 0.94 + 0.10 * n) & (rib > 0.75), HIDE3)
    for i, x in enumerate((34, 14, -7, -27, -44)):
        for sd in (-1, 1):
            y = sd * (54, 62, 62, 55, 40)[i]
            D = np.sqrt(((X - x) / 11.5) ** 2 + ((Y - y) / 11.0) ** 2 + ((Z - ax) / 13.0) ** 2) - 0.12 * (n - 0.5)
            m.fill(D < 1, HIDE)
            m.fill((D < 1) & (Z > ax + 5), ROCK)
            m.fill((D < 1) & (np.abs(Z - ax - 5) < 0.6), RIM)
            m.fill((D < 1) & (np.abs(np.abs(Y) - abs(y) - 5.5) < 0.9), GLOW3)
    return m


PET = ((0.15, 0.72), (1.50, 0.60), (2.76, 0.70), (4.02, 0.58), (5.22, 0.66))      # each slab of the volcano: where its middle points, half its angle
RAD, HIGH, LIP = 60.0, 78.0, 14.0              # its foot, its height, its crater


def cone(k=0, gone=False):
    """One slab of the volcano, its middle along +x from the crater's axis at
    x = -34. It turns on its foot, at x = RAD - 34."""
    mid, ha = PET[k]
    m = Fine(80, 100, 104, 0.76)
    X, Y, Z = m._grid()
    x = X + 34
    a = np.arctan2(Y, x)
    r = np.hypot(x, Y)
    n = n3(m, 20, 460 + k)
    f = n3(m, 6, 470 + k)
    gully = np.sin((a + mid) * 9 + 2.2 * n3(m, 26, 480 + k) + 0.03 * r)
    u = np.clip((r - LIP) / (RAD - LIP), 0, 1)
    high = HIGH * (1 + 0.11 * math.sin(mid * 2 + 0.7))
    e, who = cells(m, 17.0, 455 + k, (1, 1, 1.25))                       # blocks of old flows, each standing out its own way
    top = high * (0.80 * (1 - u) ** 1.25 + 0.20 * (1 - u) ** 3) + 7.0 + 2.6 * gully * np.sin(u * math.pi) + 13 * (n - 0.5) * (1 - 0.6 * u) + 2.0 * (f - 0.5)
    top = top + 7.0 * (who - 0.5) - 3.0 * np.clip(1 - e / 0.12, 0, 1)
    lip = r > LIP - 3 + 4 * (n - 0.5) + 0.10 * np.clip(high - Z, 0, 40) * 0.6
    ragged = np.sin(a * 11 + mid) + 1.6 * (n3(m, 7, 490 + k) - 0.5)
    top = top - np.clip(1 - u * 5, 0, 1) * (2 + 4.5 * ragged)
    side = ha - 0.055 - 0.13 * (n3(m, 9, 500 + k) - 0.5) - 0.05 * np.sin(Z * 0.35 + k)
    thick = 11.0 + 4 * u
    on = (Z < top) & (Z > top - thick - 5 * (1 - u)) & lip & (np.abs(a) < side) & (r < RAD + 3 + 4 * (f - 0.5))
    if gone:
        on &= Z < 8 + 9 * np.abs(np.sin(a * 5 + k)) * (0.5 + f) + 4 * (n - 0.5)
    m.fill(on, ROCK2)
    skin = on & (Z > top - 4.5)
    tone = 0.30 * gully + 0.5 * (n - 0.5) + 0.9 * (who - 0.5) + 0.5 * (f - 0.5)
    m.fill(skin, ROCK)
    m.fill(skin & (tone > 0.24), ROCK3)
    m.fill(skin & (tone < -0.24), ROCK2)
    m.fill(skin & (e < 0.16) & (tone > 0.05), ROCK4)
    m.fill(skin & (e < 0.07), RIM)
    inner = on & (Z < top - thick + 3.0)                                 # its underside glows with what lay under it
    m.fill(inner, GLOW4)
    m.fill(inner & (f > 0.55), GLOW3)
    # lava that ran down it and cooled: one live runnel, wandering, thin at the end
    if not gone:
        for j, (a0, l) in enumerate((((0.10, 0.80),), ((-0.16, 0.95),), ((0.22, 0.62), (-0.30, 0.45)), ((0.05, 0.75),), ((-0.22, 0.86), (0.26, 0.40)))[k]):
            w = a - a0 - 0.10 * np.sin(u * 7 + k + j) - 0.10 * (n3(m, 12, 510 + k + j) - 0.5)
            w = np.abs(w) * r
            wide = 3.1 * (1 - 0.55 * u / l) * (1 + 0.35 * np.sin(u * 19 + j))
            run = skin & (u < l)
            m.fill(run & (w < wide + 1.9), RIM)
            m.fill(run & (w < wide), GLOW3)
            m.fill(run & (w < wide * 0.62), GLOW2)
            m.fill(run & (w < wide * 0.28) & (u < l * 0.7), GLOW)
        mouth = on & (r < LIP + 5.5) & (Z > 26) & (Z < top - 3.5)          # its lip, lit from inside, a crust of sulphur outside
        m.fill(mouth, GLOW3)
        m.fill(mouth & (r < LIP + 1.0), GLOW2)
        m.fill(skin & (u > 0.06) & (u < 0.22) & (n3(m, 8, 520 + k) > 0.66), SULPH2)
        m.fill(skin & (u > 0.06) & (u < 0.17) & (n3(m, 8, 520 + k) > 0.76), SULPH)
    return m


def core(cold=False):
    """What the volcano stands on: its soft back, molten, skinned over in
    places. cold: gone out, a crust with the last of it down the cracks."""
    m = Fine(104, 104, 58, 0.74)
    X, Y, Z = m._grid()
    n = n3(m, 17, 540)
    a = np.arctan2(Y, X)
    r = np.hypot(X, Y)
    top = 47 * np.clip(1 - (r / 47.0) ** 2.0, 0, None) ** 0.62 * (0.88 + 0.24 * n) + 2.4 * np.cos(a * 7 + 3 * n)
    on = (Z < top) & (r < 47)
    e, who = cells(m, 13.0, 545)
    hot = np.clip(1 - r / 47.0, 0, 1) + 0.45 * (n - 0.5)
    m.fill(on, GLOW3)
    m.fill(on & (e > 0.20) & (hot > 0.18), GLOW2)
    m.fill(on & (e > 0.42) & (hot > 0.34), GLOW)
    m.fill(on & (e < 0.13), GLOW4)
    m.fill(on & (e < 0.055), GUM2)
    m.fill(on & (r > 38) & (who > 0.45), ROCK2)
    m.fill(on & (r > 38) & (who > 0.45) & (e < 0.15), GLOW3)
    if cold:
        rock(m, on, 548, 0.5 * (n - 0.5), 13.0)
        m.fill(on & (e < 0.16), CHAR)
        m.fill(on & (e < 0.10) & (hot > 0.25), GLOW4)
        m.fill(on & (e < 0.045) & (hot > 0.5), GLOW3)
    return m


def face():
    """Its front, under the edge of the shell: brow, cheeks, a burning throat."""
    m = Fine(66, 92, 52, 0.60)
    X, Y, Z = m._grid()
    ax = 24.0
    n = n3(m, 12, 560)
    R = np.sqrt(((X + 6) / 25.0) ** 2 + (Y / 40.0) ** 2 + ((Z - ax) / 19.5) ** 2) - 0.10 * (n - 0.5)
    on = R < 1
    m.fill(on, HIDE)
    fold = np.sin(np.abs(Y) * 0.5 + 0.18 * Z + 2 * n)
    m.fill(on & (fold > 0.5), HIDE3)
    m.fill(on & (fold > 0.9), HIDE4)
    m.fill(on & (fold < -0.6), HIDE2)
    brow = on & (Z > ax + 7 + 2.5 * np.cos(Y * 0.14) + 3 * (n - 0.5))
    rock(m, brow, 565, 0.4 * (n - 0.3), 10.0)
    D = np.sqrt(((X - 17) / 12.0) ** 2 + (Y / (13.0 + 0.35 * (Z - ax + 5))) ** 2 + ((Z - ax + 5) / 11.0) ** 2)
    m.fill(on & (D < 1.14), RIM)
    m.fill(on & (D < 1.0), GLOW4)
    m.fill(on & (D < 0.88), GLOW3)
    m.fill(on & (D < 0.72), GLOW2)
    m.fill(on & (D < 0.46), GLOW)
    for sd in (-1, 1):                                                   # feelers, short, and the horn over each eye
        tube(m, [(13, sd * 9, ax + 6), (20, sd * 13, ax + 9), (25, sd * (20 + sd), ax + 7), (27, sd * (27 - 2 * sd), ax + 1)], [2.6, 2.0, 1.3, 0.5], [HIDE3, HIDE4, BONE3], n=16)
        spine(m, (8, sd * 25, ax + 13), (0.9, sd * 0.5, 0.75), 13 - sd, 4.4)
        spine(m, (12, sd * 7, ax + 14), (1, sd * 0.1, 0.5), 8 + sd, 3.4)
        spine(m, (4, sd * 35, ax + 5), (0.7, sd, 0.2), 9, 3.4)
    return m


def plate():
    """The left of the two plates that shut over its mouth, hinged at its top
    outer corner; the pair meet in the middle like doors."""
    m = Fine(44, 40, 48, 0.52)
    X, Y, Z = m._grid()
    ax = 36.0
    n = n3(m, 8, 580)
    # a long leaf hanging down from the hinge, bowed forward
    u = (ax - Z) / 30.0
    w = 8.6 * np.sin(np.clip(u * 0.86 + 0.16, 0, 1) * math.pi) ** 0.55
    y0 = -5.5 * np.clip(u, 0, 1) - 1.0
    x0 = -8 + 7 * np.sin(np.clip(u, 0, 1) * 2.4)
    yy, xx = Y - y0, X - x0
    R = np.sqrt((yy / np.maximum(w, 0.1)) ** 2 + (xx / 5.2) ** 2) - 0.12 * (n - 0.5)
    on = (R < 1) & (u > -0.12) & (u < 1.0)
    m.fill(on, HIDE)
    front = on & (xx > 0.5)
    rock(m, front & (np.abs(yy) < w * 0.72), 585, 0.5 * (n - 0.35), 8.0)
    m.fill(front & (np.abs(np.abs(yy) - w * 0.74) < 0.6), HIDE4)
    for i in range(6):                                                   # hairs of bone down its inner edge
        q = 0.24 + i * 0.13
        z = ax - 30 * q
        yq = -5.5 * q - 1 - 8.4 * math.sin(min(1, q * 0.86 + 0.16) * math.pi) ** 0.55
        m.bar((-8 + 7 * math.sin(q * 2.4), yq + 1, z), (-6 + 7 * math.sin(q * 2.4), yq - (2.2 + (i * 5) % 3), z - 2.6), 1.1, BONE2 if i % 2 else BONE3, r2=0.4)
    return m


def stalk(shut=False):
    """The left eye on its stalk: root at the left end, looking along +x and up."""
    m = Fine(44, 28, 28, 0.42)
    X, Y, Z = m._grid()
    ax = 13.0
    n = n3(m, 5, 600)
    tube(m, [(-17, 0, ax), (-8, 0.6, ax + 0.4), (2, 0, ax), (7, 0, ax)], [4.6, 3.9, 4.6, 6.2], [HIDE2, HIDE, HIDE3, HIDE], n=24)
    m.fill((m.g > 0) & (np.sin(X * 1.1 + 2 * n) > 0.75) & (X < 4), HIDE4)
    D = np.sqrt((X - 9) ** 2 + (Y * 1.02) ** 2 + (Z - ax) ** 2)
    eye = D < 6.6
    m.fill(eye, GLOW3)
    m.fill(eye & (np.hypot(Y, Z - ax + 0.5) < 5.4), GLOW2)
    m.fill(eye & (np.hypot(Y, Z - ax + 0.5) < 2.6), GLOW)
    m.fill(eye & (np.abs(Y) < 1.0 * np.sqrt(np.clip(1 - ((Z - ax) / 6.0) ** 2, 0, 1))) & (X > 11), PUPIL)
    over = ax + 0.4 + 0.10 * (X - 9) + 0.55 * Y                          # a heavy lid that slopes in: it scowls
    lid = (D < 8.4) & ((X < 9.0 + 1.2 * np.sin(np.arctan2(Y, Z - ax) * 3)) | (Z > over) | (Z < ax - 4.4) | shut)
    m.fill(lid, ROCK)
    m.fill(lid & (n > 0.60), ROCK3)
    m.fill(lid & (Z > over) & (Z < over + 1.0) & (X > 9), RIM)
    m.fill(lid & (Z < ax - 3), HIDE)
    if shut:
        m.fill((D < 8.5) & (np.abs(Z - ax + 1.5 + 0.03 * Y * Y) < 0.55) & (X > 9), GLOW4)
    spine(m, (8, 0, ax + 8), (-0.5, 0.2, 1), 5, 1.9)
    return m


# --------------------------------------------------------- its lava country


def column(k=0, state=0):
    """Basalt columns, six-sided, as lava leaves them when it cools slowly: the
    only thing here that stops it. state 1: cracked through; 2: down."""
    m = Fine(84, 62, 96 if state < 2 else 30, 0.70)
    X, Y, Z = m._grid()
    n = n3(m, 12, 700 + k)
    f = n3(m, 5, 705 + k)
    g = np.random.default_rng(710 + k)
    size = 7.4
    sites = []
    for i in range(-5, 6):                                               # a honeycomb, each prism a little out of true
        for j in range(-4, 5):
            px, py = (i + 0.5 * (j % 2)) * size * 1.74 + g.uniform(-1, 1), j * size * 1.5 + g.uniform(-1, 1)
            q = math.hypot(px / 36.0, py / 25.0)
            if q < 1.0:
                peak = (84, 74)[k] * (1 - 0.80 * math.hypot((px - (7, -9)[k]) / 40.0, (py + 5) / 34.0) ** 1.15)
                sites.append((px, py, max(5.0, peak + g.uniform(-9, 9)), g.random()))
    best, nxt = np.full(m.g.shape[:2] + (1,), 999.0), np.full(m.g.shape[:2] + (1,), 999.0)
    tall, tone = np.zeros_like(best), np.zeros_like(best)
    for px, py, h, t in sites:
        d = np.hypot(X - px, Y - py)
        near = d < best
        nxt = np.where(near, best, np.minimum(nxt, d))
        tall, tone = np.where(near, h, tall), np.where(near, t, tone)
        best = np.where(near, d, best)
    foot = np.hypot(X / 39.0, Y / 28.0) + 0.10 * (n - 0.5)
    inside = (best < size * 1.12) & (foot < 1)
    if state == 2:
        tall = np.minimum(tall, 6 + 9 * tone + 5 * (n - 0.5))
    slope = tall - 0.18 * (X * (tone - 0.5) + Y * 0.4) + 1.2 * (f - 0.5)
    on = np.broadcast_to(inside, m.g.shape) & (Z < slope)
    if state == 1:
        for h0, sl in ((52, 0.45), (27, -0.35)):
            on &= ~(np.abs(Z - h0 - sl * X - (n - 0.5) * 12) < 1.0)
        on &= ~((Z > 58 + 12 * (n - 0.5)) & (X * (1, -1)[k] > 0))
    seam = (nxt - best) < 1.3
    bed = np.abs(((Z + 17 * tone) % 13.0) - 6.5) < 0.45                  # each column comes away in drums
    m.fill(on, ROCK)
    m.fill(on & (tone > 0.62), ROCK3)
    m.fill(on & (tone < 0.30), ROCK2)
    m.fill(on & (bed | seam), RIM)
    m.fill(on & (Z > slope - 1.2) & ~seam, ROCK4)
    m.fill(on & (Z > slope - 1.2) & ~seam & (f > 0.55), ASH3)
    m.fill(on & seam & (Z < 11 + 16 * (n - 0.35)), GLOW3 if state < 2 else GLOW4)       # still warm at the root
    m.fill(on & seam & (Z < 5 + 9 * (n - 0.35)), GLOW2 if state < 2 else GLOW3)
    m.fill(on & (n3(m, 9, 715 + k) > 0.74) & (Z < 24) & ~seam, SULPH2)
    for _ in range(12 + 18 * state):
        b, d = g.uniform(0, 6.28), g.uniform(0.72, 0.97)
        r = g.uniform(1.2, 2.8 + 1.4 * state)
        m.dot(math.cos(b) * 39 * d, math.sin(b) * 28 * d, r * 0.5, (ROCK, ROCK2, ROCK3)[_ % 3], r)
    return m


def tracks():
    """Where it walked while the ground was soft: two rows of deep pricks and
    the long groove of a claw it lets hang, all turned to black glass."""
    m = Fine(240, 130, 9, 0.80)
    X, Y, Z = m._grid()
    n = n3(m, 16, 730)
    f = n3(m, 5, 731)
    on = np.zeros(m.g.shape, bool)
    lip = np.zeros(m.g.shape, bool)
    pits = [(-90 + 31 * i + (3 * i * i) % 7, sd * (33 + (5 * i + sd) % 6) + (6 if i % 2 else -4)) for i in range(7) for sd in (-1, 1)]
    for i, (x, y) in enumerate(pits):
        d = np.hypot((X - x) / 1.35, Y - y) + 2.6 * (n - 0.5)
        on |= d < 5.5
        lip |= (d >= 5.5) & (d < 10.5)
    c = np.abs(Y - 6 * np.sin(X * 0.035) - 4) + 3.2 * (n - 0.5)
    run = np.abs(X) < 96 + 10 * (n - 0.5)
    on |= (c < 4.2) & run
    lip |= (c >= 4.2) & (c < 9) & run
    lip &= ~on
    m.fill(lip & (Z < 1.4 + 3.2 * f), ASH2)
    m.fill(lip & (Z < 1.4 + 3.2 * f) & (f > 0.55), ASH3)
    m.fill(on & (Z < 0.9), GLASS)
    m.fill(on & (Z < 0.9) & (f > 0.6), GLASS2)
    m.fill(on & (Z < 0.9) & (n > 0.66), GLOW4)
    return m


def moult():
    """The shell of a claw it grew out of, bigger than a hauler's cab, lying
    where it was cast: split down a seam, ash blown into it."""
    m = Fine(190, 128, 58, 0.80)
    X, Y, Z = m._grid()
    old = hand(0)
    g = old.g[:, :, 9:]                                                  # half sunk
    a, b = (m.g.shape[0] - g.shape[0]) // 2, (m.g.shape[1] - g.shape[1]) // 2
    z = min(g.shape[2], m.g.shape[2])
    m.g[a:a + g.shape[0], b:b + g.shape[1], :z] = g[:, :, :z]
    n = n3(m, 14, 740)
    f = n3(m, 5, 741)
    on = m.g > 0
    # a cast shell has no light in it, and no hide
    names = {c: i for c, i in ((c, voxlib.M[c]) for c in (HIDE, HIDE2, HIDE3, HIDE4, GLOW, GLOW2, GLOW3, GLOW4))}
    for c, to in ((HIDE, ASH2), (HIDE2, CHAR), (HIDE3, ASH), (HIDE4, ASH3), (GLOW, RIM), (GLOW2, RIM), (GLOW3, RIM), (GLOW4, RIM)):
        m.fill(on & (m.g == names[c]), to)
    seam = np.abs(Y - 2 - 7 * np.sin(X * 0.07) - 8 * (n - 0.5)) - 2.6 * np.clip((X + 64) / 60, 0, 1)
    m.fill(on & (seam < 0) & (X < 12), 0)
    m.fill(on & (seam >= 0) & (seam < 1.4) & (X < 13), BONE3)
    r = np.hypot((X + 14) / 78, Y / 56)
    drift = 9 * np.clip(1 - r, 0, 1) ** 0.7 + 5 * (n - 0.5)
    m.fill((Z < drift) & (r < 1) & ~(m.g > 0), ASH)
    m.fill((Z < drift) & (r < 1) & (Z > drift - 1.4) & (f > 0.5), ASH3)
    m.fill((Z < drift) & (r < 1) & (f < 0.3), ASH2)
    return m


def wreck():
    """An ore crawler, nipped in two and splashed: lava has set round it."""
    m = Fine(136, 94, 50, 0.66)
    X, Y, Z = m._grid()
    n = n3(m, 14, 750)
    f = n3(m, 5, 751)
    for half in (-1, 1):
        x = X * half - 27 + 3 * (n - 0.5)
        y = Y - half * 5 - 0.14 * half * (X - half * 27)
        z = Z - 4 - 0.20 * (30 - x) * (0.7 if half > 0 else 0.35)
        torn = x > -24 + 5 * np.sin(Z * 0.7 + Y * 0.5) + 4 * (f - 0.5)
        for sd in (-1, 1):                                               # tracks
            t = (np.abs(y - sd * 17) < 5) & (x < 27) & torn & (z > -2) & (z < 10)
            m.fill(t, IRON2)
            m.fill(t & (np.sin(x * 1.3) > 0.4), CHAR)
        body = (np.abs(y) < 14) & (x < 28) & torn & (z > 4) & (z < 16)
        m.fill(body, "hazard")
        m.fill(body & (np.abs(z - 9) < 0.9), IRON2)
        m.fill(body & (x < -20), IRON)
        if half > 0:
            cab = (np.abs(y) < 11) & (x > 6) & (x < 25 - 0.4 * np.clip(z - 22, 0, 99)) & (z > 15) & (z < 31)
            m.fill(cab, "hazard")
            m.fill(cab & (z > 20) & (z < 27) & ((np.abs(y) > 10) | (x > 22)), CHAR)
        else:
            tub = (np.abs(y) < 13) & (x > -16) & (x < 27) & (z > 15) & (z < 25)
            m.fill(tub, IRON2)
            m.fill(tub & (np.abs(y) < 11) & (x > -14) & (x < 25) & (z > 18), 0)
            m.fill(tub & (z > 24), IRON)
            m.fill((np.abs(y) < 11) & (x > -14) & (x < 25) & (z > 16) & (z < 19 + 7 * n), ROCK2)
        m.fill((m.g > 0) & (n > 0.62) & (f > 0.5), CHAR)
    r = np.hypot(X / 60, Y / 40) + 0.20 * (n - 0.5) + 0.05 * (f - 0.5)
    pool = (r < 0.98) & (Z < 1.5 + 6.5 * np.clip(1 - r, 0, 1) + 2.5 * (n - 0.5))
    m.fill(pool, ROCK2)
    e, who = cells(m, 11.0, 755)
    m.fill(pool & (who > 0.6), GLASS)
    m.fill(pool & (e < 0.10), RIM)
    m.fill(pool & (e < 0.10) & (r < 0.55), GLOW4)
    D = np.sqrt((X + 27) ** 2 + (Y + 4) ** 2 + (Z - 23) ** 2) + 3.4 * (f - 0.5)     # and the thing that hit it
    m.fill(D < 8.5, ROCK2)
    m.fill((D < 8.5) & (e < 0.16), GLOW4)
    return m


def chill(state=0):
    """The bait: a canister that freezes the shore. It hates that. 1: crushed."""
    m = Fine(58, 48, 56 if not state else 18, 0.50)
    X, Y, Z = m._grid()
    f = n3(m, 4, 760)
    if state:
        x = X + 0.3 * Y
        q = np.hypot(Y / (9 - 3 * np.cos(x * 0.25)), (Z - 5) / 5.0)
        on = (q < 1) & (np.abs(x) < 19 + 3 * (f - 0.5))
        m.fill(on, IRON)
        m.fill(on & (np.abs(x) > 16), IRON2)
        m.fill(on & (np.sin(x * 0.9) > 0.8), CHAR)
        for i in range(9):
            b = i * 0.7
            m.bar((math.cos(b) * (8 + i), math.sin(b) * (5 + i), 1), (math.cos(b) * (13 + i), math.sin(b) * (8 + i), 1.2 + i % 3), 1.0, IRON if i % 2 else IRON2, r2=0.4)
        return m
    for i in range(3):
        b = i * math.tau / 3 + 0.5
        m.bar((math.cos(b) * 19, math.sin(b) * 17, 0), (math.cos(b) * 8, math.sin(b) * 8, 26), 1.7, IRON2, r2=1.3)
        m.dot(math.cos(b) * 19, math.sin(b) * 17, 1, IRON, 3.0)
    R = np.hypot(X, Y)
    tank = (R < 9.5 - 0.05 * np.clip(Z - 40, 0, 99) ** 2) & (Z > 9) & (Z < 47)
    m.fill(tank, IRON)
    m.fill(tank & (np.abs(Z - 18) < 1.2), IRON2)
    m.fill(tank & (np.abs(Z - 39) < 1.2), IRON2)
    m.fill(tank & (Z > 23) & (Z < 34) & (np.abs(np.arctan2(X, Y)) < 0.8), "cyan")
    m.fill(tank & (Z > 24) & (Z < 33) & (np.abs(np.arctan2(X, Y)) < 0.65) & (np.abs((Z + X * 0.8) % 6 - 3) < 1.0), "white")
    m.bar((0, 0, 46), (0, 0, 52), 3.0, IRON2)
    m.bar((0, 0, 50), (7, 4, 52), 1.2, "hazard")
    m.bar((0, 0, 10), (0, 0, 2), 3.4, IRON2, r2=1.4)
    r = np.hypot(X / 23, Y / 19) + 0.35 * (f - 0.5)                      # frost, running out from its foot
    m.fill((Z < 1.0 + 2.4 * np.clip(1 - r, 0, 1)) & (r < 1) & ~(m.g > 0), "white")
    m.fill((Z < 1.0) & (r < 1) & (f > 0.60), IRON)
    return m


def bomb(k=0):
    """A lump of lava in the air: skinned over, burning in its cracks."""
    m = Fine(26, 24, 22, 0.46)
    X, Y, Z = m._grid()
    n = n3(m, 7, 770 + k)
    D = np.sqrt((X / 1.12) ** 2 + Y ** 2 + ((Z - 11) * 1.05) ** 2) + 5.0 * (n - 0.5)
    on = D < 9.2
    e, who = cells(m, 6.5, 772 + k)
    m.fill(on, ROCK2)
    m.fill(on & (who > 0.6), ROCK)
    m.fill(on & (e < 0.30), GLOW3)
    m.fill(on & (e < 0.17), GLOW2)
    m.fill(on & (e < 0.07), GLOW)
    return m


def chip(k):
    m = Fine(26, 18, 13, 0.6)
    g = np.random.default_rng(780 + k)
    a, b = g.normal(0, 1, 3) * (4, 2, 1.5) + (0, 0, 5), g.normal(0, 1, 3) * (4, 2, 1.5) + (0, 0, 5)
    m.bar(a, b, (2.8, 2.2, 2.4, 2.0)[k], (ROCK, ROCK3, ROCK2, GLOW3)[k], r2=0.7)
    m.dot(0, 0, 5, (ROCK2, ROCK, GLOW4, GLOW2)[k], 2.0)
    return m


def jet(k):
    """Lava thrown up where something big comes through, six moments of it: a
    ragged crown of ropes that stretch, neck, and come apart into drops."""
    m = Fine(100, 100, 88, 0.70)
    g = np.random.default_rng(791)
    t = (0.14, 0.32, 0.52, 0.74, 0.98, 1.22)[k]
    for i in range(38):
        b = i * 2.399 + g.uniform(-0.25, 0.25)
        long = g.random() ** 1.6
        out, up, size = g.uniform(8, 30), 58 + 72 * long, g.uniform(1.5, 3.0) * (0.8 + 0.5 * long)
        off = 5 + 6 * g.random()
        last = None
        for j in range(13):                                              # a rope: later beads left later
            s = t - 0.030 * j * (0.7 + 0.8 * long)
            z = up * s - 62 * s * s
            if s < 0 or z < 0.6 or (t > 0.7 and math.sin(i * 7.3 + j * 2.1) > 1.35 - 0.9 * t):       # it comes apart
                last = None
                continue
            r = max(0.45, size * (1 - 0.055 * j) * (1.1 - 0.42 * t) * (1 + 0.35 * math.sin(i + j * 1.7)))
            p = (math.cos(b) * (off + out * s), math.sin(b) * (off + out * s), z)
            heat = t * 1.5 + 0.13 * j + 0.5 * (r < 1.2)
            c = GLOW if heat < 0.55 else GLOW2 if heat < 1.45 else GLOW3 if heat < 2.3 else GLOW4
            m.dot(*p, c, r)
            if last:
                m.bar(p, last[0], r * 0.8, c, r2=last[1] * 0.8)
            last = (p, r)
    return m


def crust(k):
    """A raft of skin that drifts on the lava."""
    m = Fine(66, 52, 7, 0.70)
    X, Y, Z = m._grid()
    n = n3(m, 15, 800 + k)
    f = n3(m, 5, 803 + k)
    r = np.hypot(X / (27, 21, 24)[k], Y / (17, 19, 14)[k]) + 0.55 * (n - 0.5)
    on = (r < 0.9) & (Z < 2.0 + 2.2 * f)
    e, who = cells(m, 12, 806 + k)
    m.fill(on, ROCK2)
    m.fill(on & (who > 0.55), CHAR)
    m.fill(on & (Z > 2.6) & (f > 0.55), ROCK)
    m.fill(on & (e < 0.10), GLOW4)
    m.fill((r >= 0.86) & (r < 0.96) & (Z < 1.0), GLOW4)
    m.fill((r >= 0.86) & (r < 0.96) & (Z < 1.0) & (f > 0.58), GLOW3)
    return m


def tip():
    """The end of its crusher on a drum of basalt: what you take home."""
    m = Fine(44, 34, 56, 0.55)
    X, Y, Z = m._grid()
    n = n3(m, 8, 820)
    a = np.arctan2(Y, X)
    R = np.hypot(X, Y)
    drum = (R * np.cos((a % (math.pi / 3)) - math.pi / 6) < 12.5) & (Z < 9 + 1.5 * (n - 0.5))
    m.fill(drum, ROCK)
    m.fill(drum & (Z > 7.6), ROCK4)
    m.fill(drum & (np.abs(Z - 4) < 0.5), RIM)
    C = [(-6, 0, 7), (-7, 0, 19), (-4, 0, 31), (5, 0, 41), (14, 0, 43)]
    tube(m, C[:3], [7.4, 7.0, 5.8], [HIDE, HIDE3, BONE3], n=26)
    tube(m, C[2:], [5.8, 3.6, 0.8], [BONE3, BONE2, BONE], n=20)
    up = (m.g > 0) & (Z > 9.5) & (Z < 30 + 8 * (n - 0.5)) & (X < -7.5 + 3 * n)
    rock(m, up, 825, 0.6 * (n - 0.4), 8.0)
    for i, z in enumerate((21, 28, 35)):
        m.dot((0, 2.5, 7)[i], 0, z, BONE2, (3.0, 2.6, 2.0)[i])
    return m


PARTS = {"shell": shell, "belly": belly, "core": core, "core_x": lambda: core(True), "face": face, "plate": plate, "stalk": stalk, "stalk_s": lambda: stalk(True), "arm": arm, "wrist": wrist}
for _n, _make in (("thigh", thigh), ("shin", shin), ("toe", toe), ("hand", hand), ("finger", finger)):
    PARTS.update({"%s_%d" % (_n, k): (lambda k=k, f=_make: f(k)) for k in range(2)})
PARTS.update({"hand_%d_x" % k: (lambda k=k: hand(k, True)) for k in range(2)})
PARTS.update({"cone_%d" % k: (lambda k=k: cone(k)) for k in range(5)})
PARTS.update({"cone_%d_x" % k: (lambda k=k: cone(k, True)) for k in range(5)})
for _k in range(2):
    PARTS.update({"col_%d%s" % (_k, x): (lambda k=_k, i=i: column(k, i)) for i, x in enumerate(("", "_c", "_r"))})
    PARTS["bomb_%d" % _k] = lambda k=_k: bomb(k)
PARTS.update({"tracks": tracks, "moult": moult, "wreck": wreck, "chill": chill, "chill_x": lambda: chill(1), "tip": tip})
PARTS.update({"chip_%d" % k: (lambda k=k: chip(k)) for k in range(4)})
PARTS.update({"jet_%d" % k: (lambda k=k: jet(k)) for k in range(6)})
PARTS.update({"crust_%d" % k: (lambda k=k: crust(k)) for k in range(3)})
STANDS = ("col_", "tracks", "moult", "wreck", "chill", "tip")            # not turned live


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and not any(n == a or a.endswith("*") and n.startswith(a[:-1]) for a in args):
            continue
        m = make()
        m.soft = False
        m.book = "crab"
        if STANDS and n.startswith(STANDS):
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
        m.export("vx_gb_crab_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", wide)


if __name__ == "__main__":
    main()
