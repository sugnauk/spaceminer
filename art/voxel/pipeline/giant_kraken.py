"""The Ice kraken, in loose parts the game poses itself (godot/src/art/limbs.gd),
and the ice of the lake it lives under.

Never drawn as frames: godot/src/planets/giants/kraken_body.gd strings arms and
mantle along curves and turns every part any way it needs. Each part here lies
along x (its front, or the way to an arm's tip, at +x), its back at +z.

    arm_a, arm_b, arm_c   lengths of an arm, domed at both ends and packed close
                     so it bends anywhere; suckers underneath, a light each side
    arm_tip          the last of it: a leaf with bone hooks down both edges
    arm_x            where one has been cut through
    skull            the face: sockets, cheeks, the ring round the beak
    eye, eye_x, lid  an eye that turns by itself, one put out, a lid to close
    brow             a sweep of bone over each eye (the left; mirror it)
    beak_u, beak_l   the beak
    mantle_0..3      the long body behind, front to tail; mantle_N_x: its crown
                     of bone broken off
    fin, fin_x       at its tail end (the left; mirror it)

Style (Angus: the Stiltwalker and the Storm ray are the bar): near-black hide in
two or three tones, long lines that run on from part to part, pale bone, one
glow. Its colours are a book of their own (voxlib.py BOOKS).

    python3 art/voxel/pipeline/giant_kraken.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_worm import tube

HIDE, HIDE2, RIM, LINE = "kr_hide", "kr_hide2", "kr_rim", "kr_line"
BELLY, BELLY2, CUP = "kr_belly", "kr_belly2", "kr_cup"
BONE, BONE2, RAW, RAW2, GLOW, DIM = "kr_bone", "kr_bone2", "kr_raw", "kr_raw2", "kr_glow", "kr_glow2"
TOP, WHITE, BLUE, DEEP, DARK = "ice_top", "ice_white", "ice_blue", "ice_deep", "ice_dark"
AR = 15.0                      # an arm's half thickness
AX = 19.0                      # height of its middle line
MR = 21.0                      # the mantle's
MX = 24.0


def polar(m, ax, y0=0.0):
    X, Y, Z = m._grid()
    return X, np.arctan2(Y - y0, Z - ax), np.hypot(Y - y0, Z - ax)


def hide(m, on, A, seed, fine=9.0):
    """Long streaks that follow the body, the same on every part of it."""
    n = noise3(m.g.shape, 13, seed)
    w = np.broadcast_to(np.sin(A * fine) + 0.55 * np.sin(A * fine * 2.7 + 1.0) + (n - 0.5) * 1.0, on.shape)
    m.fill(on, HIDE)
    m.fill(on & (w < -0.45), HIDE2)
    m.fill(on & (w < -1.15), RIM)
    m.fill(on & (w > 1.02), LINE)


def raw(m, on, seed):
    """Flesh with its light running through it."""
    m.fill(on, RAW)
    n = noise3(m.g.shape, 9, seed) + noise3(m.g.shape, 4, seed + 1) * 0.3
    m.fill(on & (n > 0.86), RAW2)
    v = np.abs(n - 0.65)
    m.fill(on & (v < 0.05), DIM)
    m.fill(on & (v < 0.022), GLOW)


def capsule(X, R, x0, x1, r):
    """A tube with round ends; r may change along it."""
    d = np.where(X < x0, X - x0, np.where(X > x1, X - x1, 0.0))
    return np.sqrt(d * d + R * R) < r


def cup(m, o, v, r):
    """A sucker: a pale ring standing off the skin, dark inside."""
    o, v = np.asarray(o, float), np.asarray(v, float)
    m.bar(o - v * 2.5, o + v * 1.3, r, CUP, r2=r * 0.92)
    m.bar(o + v * 0.4, o + v * 2.2, r * 0.62, RIM)


# ---------------------------------------------------------------- the arms


def under(a):
    """The way out of an arm's underside, a round from the middle of it."""
    return np.array((0, math.sin(a), -math.cos(a)))


def arm(kind):
    m = V.Model(48, 44, 46)
    X, A, R = polar(m, AX)
    B = np.abs(A)
    top = AR + 0.9 * np.exp(-((B - 0.42) / 0.07) ** 2) + 0.8 * np.exp(-((B - 1.12) / 0.07) ** 2)     # two long ribs a side
    top = top - 1.3 * np.clip((B - 1.9) / 0.5, 0, 1)                                                  # flatter below
    on = np.broadcast_to(capsule(X, R, -6.5, 6.5, top), m.g.shape)
    hide(m, on, A, 5)
    und = on & (B > 2.02)
    fold = np.broadcast_to(np.sin(X * 1.15 + B * 2.0), m.g.shape)
    m.fill(und, BELLY)
    m.fill(und & (fold > 0.45), BELLY2)
    m.fill(on & (np.abs(B - 2.02) < 0.05), RIM)
    for s in (-1, 1):                                                  # suckers in two rows
        x = {"a": 2.5, "b": -2.5, "c": 0.0}[kind] * s
        a = s * 0.40
        cup(m, np.array((x, 0, AX)) + under(a) * (AR - 1.6), under(a), 4.4 if kind != "c" else 3.7)
    if kind != "c":                                                    # a light either side
        for s in (-1, 1):
            a = s * 1.12
            o = np.array((1.0 if kind == "a" else -1.0, math.sin(a) * (AR - 0.7), AX + math.cos(a) * (AR - 0.7)))
            r = 3.0 if kind == "a" else 1.9
            m.dot(*o, RIM, r + 1.1)
            m.dot(*(o + (0, s * 0.8, 0.5)), GLOW, r)
    if kind == "a":                                                    # a barb of bone down its back, swept to the root
        tube(m, [(5, 0, AX + AR - 3), (1, 0, AX + AR + 2.5), (-6, 0, AX + AR + 5.5), (-13, 0, AX + AR + 6.6)], [3.6, 3.1, 1.7, 0.4], BONE)
        m.bar((6, 0, AX + AR - 3), (2.5, 0, AX + AR + 0.8), 4.6, HIDE2, r2=3.6)
    return m


def arm_tip():
    """A leaf of muscle: hooks down its edges, the biggest suckers on its face."""
    m = V.Model(88, 62, 34)
    X, Y, Z = m._grid()
    ax = 15.0
    x = X + 38                                                         # 0 at its joint
    t = np.clip(x / 78, 0, 1)
    wide = np.interp(t, [0, 0.16, 0.42, 0.7, 0.9, 1], [11.0, 10.0, 17.5, 12.5, 5.0, 0.6])
    thick = np.interp(t, [0, 0.16, 0.42, 0.7, 0.9, 1], [11.0, 9.0, 7.6, 5.6, 3.0, 0.5])
    z0 = ax + 5.0 * t ** 2
    d = (np.abs(Y) / wide) ** 2.2 + (np.abs(Z - z0) / thick) ** 2
    on = np.broadcast_to((x > -5) & (x < 78) & (d < 1) & ((x > 0) | (np.hypot(x * 2.0, np.hypot(Y, Z - ax)) < 11)), m.g.shape)
    A = np.arctan2(Y / wide, (Z - z0) / thick)
    hide(m, on, A * 1.0, 5)
    und = on & (np.abs(A) > 1.9)
    m.fill(und, BELLY)
    m.fill(und & np.broadcast_to(np.sin(x * 0.9) > 0.5, m.g.shape), BELLY2)
    m.fill(on & np.broadcast_to((np.abs(Y) < 1.1) & (Z > z0) & (x > 6) & (x < 70), m.g.shape), DIM)        # a line of light down its back
    m.fill(on & np.broadcast_to((np.abs(Y) < 0.6) & (Z > z0) & (x > 10) & (x < 62), m.g.shape), GLOW)
    for i, u in enumerate(np.linspace(0.2, 0.88, 9)):
        w = float(np.interp(u, [0, 0.16, 0.42, 0.7, 0.9, 1], [11.0, 10.0, 17.5, 12.5, 5.0, 0.6]))
        k = 0.55 + 0.6 * math.sin(math.pi * min(1, u * 1.05))
        for s in (-1, 1):
            o = np.array((u * 78 - 38, s * (w - 1.6), ax + 5 * u * u - 0.5))
            tube(m, [o, o + (-1.0 * k, s * 5.0 * k, -1.5 * k), o + (-6.0 * k, s * 7.2 * k, -5.0 * k), o + (-11.0 * k, s * 5.0 * k, -7.0 * k)],
                 [3.0 * k, 2.5 * k, 1.6 * k, 0.4], BONE, n=14)
            if i < 6:
                q = float(np.interp(u, [0, 0.16, 0.42, 0.7, 0.9, 1], [11.0, 9.0, 7.6, 5.6, 3.0, 0.5]))
                cup(m, (u * 78 - 34, s * w * 0.40, ax + 5 * u * u - q + 1.6), (0, 0, -1), 3.7 * k)
    return m


def arm_x():
    """Cut through: the ragged end of an arm. Its way to the root is -x."""
    m = V.Model(48, 44, 46)
    X, A, R = polar(m, AX)
    B = np.abs(A)
    n = noise3(m.g.shape, 7, 31)
    end = 7 + 7 * (n - 0.4) + 2.5 * np.sin(A * 5)
    on = np.broadcast_to(capsule(X, R, -6.5, 30, AR) & (X < end), m.g.shape)
    hide(m, on, A, 5)
    m.fill(on & (B > 2.02), BELLY)
    inside = on & (X > end - 3.5) & (R < AR - 1.8)
    raw(m, inside, 33)
    hollow = (X > end - 4.5 - 0.0 * R) & (R < 4.0)
    m.fill(np.broadcast_to(hollow, m.g.shape), 0)
    m.fill(on & (X > end - 6) & (R < 5.0) & (m.g > 0), GLOW)
    m.fill(on & (X > end - 1.6) & (R > AR - 2.4), RIM)
    return m


# ---------------------------------------------------------------- the head

EYE = np.array((9.0, 23.0, 29.0))       # its right eye is at -y in the model, +y in the game
EYE_R = 8.6
JAW = np.array((21.0, 0.0, 15.0))


def skull():
    """A blunt wedge. Joint to the mantle at x = -26, its beak at the front."""
    m = V.Model(66, 66, 50)
    X, Y, Z = m._grid()
    B = np.abs(Y)
    t = np.clip((X + 26) / 52, 0, 1)
    half = np.interp(t, [0, 0.3, 0.62, 0.85, 1], [21.0, 24.0, 26.0, 18.0, 11.0])
    high = np.interp(t, [0, 0.3, 0.62, 0.85, 1], [20.0, 19.0, 16.0, 13.0, 9.0])
    z0 = np.interp(t, [0, 0.3, 0.62, 0.85, 1], [22.0, 22.0, 21.0, 18.0, 16.0])
    d = (B / half) ** 2.3 + (np.abs(Z - z0) / high) ** 2.2
    ends = np.where(X < -26, ((X + 26) / 5.0) ** 2, np.where(X > 26, ((X - 26) / 4.0) ** 2, 0.0))
    ridge = 0.10 * np.exp(-((B - 9.0 * (1.1 - t * 0.5)) / 1.4) ** 2) + 0.08 * np.exp(-((B - 17.0 * (1.08 - t * 0.4)) / 1.5) ** 2)
    on = np.broadcast_to(d + ends < 1 + ridge * (Z > z0), m.g.shape)
    A = np.broadcast_to(np.arctan2(Y, Z - z0), m.g.shape)
    hide(m, on, A, 5, 10.0)
    for s in (-1, 1):                                                  # the cheeks the eyes stand in
        c = EYE * (1, s, 1)
        q = np.sqrt(((X - c[0] + 2) / 1.25) ** 2 + (Y - c[1] + s * 3.0) ** 2 + (Z - c[2] + 1.5) ** 2)
        ball = np.broadcast_to(q < 10.6, m.g.shape)
        hide(m, ball, np.arctan2(Y - c[1], Z - c[2]), 5, 7.0)
        out = np.sqrt((X - c[0] - 1.0) ** 2 + (Y - c[1] - s * 1.0) ** 2 + (Z - c[2] - 1.0) ** 2)
        m.fill(np.broadcast_to(out < EYE_R + 2.0, m.g.shape) & (m.g > 0), RIM)
        m.fill(np.broadcast_to(out < EYE_R + 0.7, m.g.shape), 0)
        for i in range(6):                                             # lights in a curve down the cheek
            u = i / 5.0
            p = np.array((-20 + 33 * u, s * (24.4 - 1.0 * u - 8.0 * u ** 3), 18.5 - 7.0 * u))
            m.dot(*p, RIM, 2.6 - 1.0 * u)
            m.dot(p[0], p[1] + s * 0.9, p[2], GLOW, 1.9 - 0.8 * u)
    # a keel of bone down the forehead, three plates lapped
    for i, x in enumerate((17.0, 5.0, -8.0)):
        h = float(np.interp((x + 26) / 52, [0, 0.3, 0.62, 0.85, 1], [42.0, 41.0, 37.0, 31.0, 25.0]))
        w = (4.0, 6.0, 7.6)[i]
        for s in (-1, 1):
            tube(m, [(x + 6, 0, h - 2.6), (x, s * w * 0.55, h - 0.4), (x - 9, s * w, h - 0.2), (x - 16, s * w * 1.1, h + 1.0)], [2.2, 2.2, 1.8, 0.5], BONE, n=16)
    # the mouth: a pit of raw flesh in a ring of small teeth, lit from the throat
    r = np.sqrt((Y / 1.12) ** 2 + (Z - 13.5) ** 2)
    m.fill(on & (X > 13) & (r < 12.5), RAW)
    m.fill(np.broadcast_to((X > 19) & (r < 10.8), m.g.shape), 0)
    m.fill(np.broadcast_to((X > 10) & (r < 7.5), m.g.shape), 0)
    m.fill(on & (m.g > 0) & (X > 7) & (r < 8.0), DIM)
    m.fill(on & (m.g > 0) & (X > 7) & (r < 4.5), GLOW)
    folds = (np.broadcast_to(np.sin(np.arctan2(Y, Z - 13.5) * 15), m.g.shape) > 0.4) & (m.g == V.M[RAW])
    m.fill(folds, RAW2)
    for k in range(18):
        a = k * math.tau / 18
        v = np.array((0, math.cos(a) * 1.12, math.sin(a)))
        tube(m, [np.array((23.0, 0, 13.5)) + v * 11.0, np.array((26.5, 0, 13.5)) + v * 9.8, np.array((29.0, 0, 13.5)) + v * 7.0], [1.4, 1.1, 0.35], BONE, n=8)
    return m


def eye(dead=False):
    m = V.Model(24, 24, 24)
    X, Y, Z = m._grid()
    z = Z - 12
    r = np.sqrt(X * X + Y * Y + z * z)
    on = r < EYE_R
    off = np.sqrt(Y * Y + z * z)
    front = X > 0
    if dead:
        m.fill(on, BELLY2)
        n = noise3(m.g.shape, 6, 44)
        raw(m, on & front & (off < 7.2 + 2 * n), 45)
        m.fill(on & (X > 4.5 + 2 * n) & (off < 5.0), 0)
        for a, l in ((0.4, 7), (2.1, 9), (3.6, 6), (5.2, 8)):
            m.bar((5, math.cos(a) * 2, 12 + math.sin(a) * 2), (3.5, math.cos(a) * l, 12 + math.sin(a) * l), 0.9, RAW2, r2=0.4)
        return m
    m.fill(on, HIDE2)
    m.fill(on & front & (off < 8.3), RIM)
    m.fill(on & front & (off < 7.4), DIM)
    m.fill(on & front & (off < 6.4), GLOW)
    rays = np.sin(np.arctan2(z, Y) * 14) > 0.35
    m.fill(on & front & (off < 6.9) & (off > 4.4) & rays, DIM)
    m.fill(on & front & ((Y / 1.7) ** 2 + (z / 5.9) ** 2 < 1), "kr_pupil")
    m.dot(7.6, 2.6, 15.6, "ice_spray", 1.3)                            # a glint
    return m


def lid():
    """Half a shell over the eye. Turned about y it shuts: its open edge is x > 0."""
    m = V.Model(26, 26, 26)
    X, Y, Z = m._grid()
    z = Z - 13
    r = np.sqrt(X * X + Y * Y + z * z)
    on = (r < EYE_R + 2.2) & (r > EYE_R + 0.5) & (z > -0.4)
    hide(m, on, np.broadcast_to(np.arctan2(Y, X + 14), on.shape), 5, 12.0)
    m.fill(on & (z < 1.1), LINE)
    return m


def brow():
    """One sweep of bone over the left eye, running back into a horn."""
    m = V.Model(74, 24, 30)
    pts = [(27, -7, 5), (17, -1, 10), (5, 3.5, 14), (-9, 4.5, 16), (-24, 3.5, 19), (-35, 0, 25)]
    tube(m, [(p[0], p[1], p[2] - 1.6) for p in pts[:5]], [2.2, 4.0, 4.8, 4.2, 2.0], HIDE2, n=26)
    tube(m, pts, [1.4, 3.1, 4.1, 3.7, 2.4, 0.5], BONE, n=34)
    X, Y, Z = m._grid()
    grain = np.sin(Y * 2.6 + X * 0.22 + noise3(m.g.shape, 10, 50) * 3)
    m.fill((m.g == V.M[BONE]) & (grain > 0.72), BONE2)
    return m


def beak(upper):
    """Half a beak, hinged at x = -11, its point at the front."""
    m = V.Model(36, 24, 26)
    X, Y, Z = m._grid()
    t = np.clip((X + 12) / 26, 0, 1)
    s = 1.0 if upper else -1.0
    z0 = 13.0 + s * (4.0 - 9.5 * t ** 2.4)                              # curving in to the point
    half = 8.6 * (1 - t ** 1.7) + 0.7
    thick = 5.6 * (1 - t ** 1.9) + 0.8
    on = (X > -14) & (X < 14) & ((Y / half) ** 2 + ((Z - z0) / thick) ** 2 < 1)
    m.fill(on, "kr_beak")
    m.fill(on & (np.sin(X * 0.9 + np.abs(Y) * 0.5) > 0.8), RIM)
    m.fill(on & (t > 0.52), BONE2)
    m.fill(on & (t > 0.66), BONE)
    m.fill(on & (np.abs(Y) < 1.0) & ((Z - z0) * s > 0), BONE2)
    return m


# --------------------------------------------------------------- the mantle

RAIL = 0.50                    # two rails of bone, this far either side of the spine
LEN = 30.0                     # from one length's joint to the next


def mantle(i, broken=False):
    """Front to tail. Two bone rails run down it with a crown of spines on them."""
    a = (0.98, 1.06, 0.92, 0.62)[i]
    b = (1.06, 0.92, 0.62, 0.04)[i]
    long = 46.0 if i == 3 else LEN
    m = V.Model(long + 36, 62, 64)
    X, A, R = polar(m, MX)
    B = np.abs(A)
    x = long * 0.5 - X                                                 # 0 at the front joint
    t = np.clip(x / long, 0, 1)
    k = a + (b - a) * (t if i < 3 else t ** 1.25)
    r = MR * k * (1 + 0.012 * np.sin(x * 0.9))
    r = r + (1.7 * np.exp(-((B - RAIL) / 0.09) ** 2) + 1.0 * np.exp(-((B - 1.2) / 0.06) ** 2) + 0.8 * np.exp(-((B - 1.85) / 0.06) ** 2)) * np.sqrt(k)
    dome = 11.0
    d = np.where(x < 0, -x / dome, np.where(x > long, (x - long) / dome, 0.0))
    on = np.broadcast_to((d < 1) & (R < r * np.sqrt(np.clip(1 - d * d, 0, 1))), m.g.shape)
    hide(m, on, A, 5, 12.0)
    m.fill(on & (B > 2.35), BELLY2)
    m.fill(on & (B > 2.35) & np.broadcast_to(np.sin(A * 26) > 0.4, m.g.shape), HIDE)
    shell = on & (R > r - 2.4)
    if not broken:
        m.fill(shell & (np.abs(B - RAIL) < 0.095), BONE)
        m.fill(shell & (np.abs(B - RAIL) < 0.16) & (np.abs(B - RAIL) > 0.095), RIM)
        m.fill(shell & (B < 0.045 / max(0.3, a)) & np.broadcast_to(np.sin(x * 1.05) > -0.55, m.g.shape), DIM)
        m.fill(shell & (B < 0.02 / max(0.3, a)) & np.broadcast_to(np.sin(x * 1.05) > -0.3, m.g.shape), GLOW)
        for s in (-1, 1):                                              # spines, swept to the tail
            for x0, q in {0: ((8, 1.0), (23, 1.25)), 1: ((8, 1.35), (23, 1.2)), 2: ((8, 1.0), (22, 0.8)), 3: ((8, 0.6),)}[i]:
                u = x0 / long
                rr = MR * (a + (b - a) * u)
                w = np.array((0, math.sin(s * RAIL), math.cos(s * RAIL)))
                o = np.array((long * 0.5 - x0, 0, MX)) + w * (rr - 1.0)
                tube(m, [o, o + w * 5 * q + (-3 * q, 0, 0), o + w * 9.5 * q + (-9.5 * q, 0, 0), o + w * 11.5 * q + (-18 * q, 0, 0)], [3.5 * q, 2.9 * q, 1.7 * q, 0.4], BONE, n=16)
    else:
        n = noise3(m.g.shape, 9, 61 + i)
        torn = shell & (B < 0.86 + (n - 0.5) * 0.8)
        m.fill(torn & (R > r - 1.4), 0)
        raw(m, torn & (R <= r - 1.4), 63)
        rng = np.random.default_rng(7 + i)
        for s in (-1, 1):
            for x0 in ((6, 15, 24) if i < 3 else (6, 14)):
                w = np.array((0, math.sin(s * RAIL), math.cos(s * RAIL)))
                rr = MR * (a + (b - a) * x0 / long)
                o = np.array((long * 0.5 - x0, 0, MX)) + w * (rr - 2.6)
                m.bar(o, o + w * (2 + rng.random() * 3) + (-1, 0, 0), 2.6, BONE2, r2=0.7)
    for s in (-1, 1):                                                  # lights along the flank
        for x0 in ((5, 17, 28) if i < 3 else (5, 16)):
            q = MR * (a + (b - a) * x0 / long)
            aa = s * 1.2
            o = np.array((long * 0.5 - x0, math.sin(aa) * (q - 0.4), MX + math.cos(aa) * (q - 0.4)))
            m.dot(*o, RIM, 2.8 * math.sqrt(a))
            m.dot(o[0], o[1] + s * 0.9, o[2] + 0.4, GLOW, 2.1 * math.sqrt(a))
    return m


def fin(torn=False):
    """The left fin: hinged along y = -20 (the body's side), bone rays fanning back."""
    m = V.Model(66, 50, 12)
    X, Y, Z = m._grid()
    y = Y + 21
    root = (12.0, 0.0)
    a = np.arctan2(y - root[1], root[0] - X)                           # 0 along the body to the tail, pi/2 straight out
    r = np.hypot(y - root[1], root[0] - X)
    rays = np.linspace(0.12, 1.75, 8)
    reach = np.interp(a, [0, 0.35, 0.95, 1.4, 1.8], [38.0, 45.0, 43.0, 31.0, 18.0])
    near = np.min(np.stack([np.abs(a - q) for q in rays]), axis=0) / (rays[1] - rays[0]) * 2
    edge = reach * (1 - 0.17 * np.clip(near, 0, 1) ** 0.8)               # scalloped between the rays
    z0 = 5.0 + 0.0006 * r * r
    on = np.broadcast_to((y > -1) & (a < 1.8) & (a > -0.05) & (r < edge) & (np.abs(Z - z0) < 1.0), m.g.shape)
    if torn:
        n = noise3(m.g.shape, 9, 77)[:, :, :1]
        on = on & np.broadcast_to((r < edge * (0.42 + 0.5 * n)) , m.g.shape)
    m.fill(on, HIDE2)
    band = np.broadcast_to(np.sin(r * 0.55) > 0.72, m.g.shape)
    m.fill(on & band, HIDE)
    m.fill(on & np.broadcast_to(r > edge - 2.2, m.g.shape), RAW if torn else LINE)
    if torn:
        m.fill(on & np.broadcast_to(r > edge - 0.0, m.g.shape), GLOW)
    for q in rays:
        l = float(np.interp(q, [0, 0.35, 0.95, 1.4, 1.8], [38.0, 45.0, 43.0, 31.0, 18.0])) * (0.55 if torn else 1.0)
        d = np.array((-math.cos(q), math.sin(q), 0))
        o = np.array((root[0], -21 + root[1], 5.0))
        m.bar(o + d * 3, o + d * (l - 1.0) + (0, 0, 0.0006 * l * l), 2.0, BONE2 if torn else BONE, r2=0.5)
    m.bar((root[0] + 4, -21, 5), (-24, -21, 5), 3.6, HIDE, r2=2.2)
    return m


# ---------------------------------------------------------------- its lake


def ice(m, on, seed, scale=16):
    """Old ice: white above, blue where it is thick, bands of dirt and bubbles."""
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, scale, seed)
    m.fill(on, BLUE)
    m.fill(on & (n > 0.56), WHITE)
    m.fill(on & (np.sin(Z * 1.5 + n * 7) > 0.78), DEEP)


def snow(m, thick=1.0):
    """A cap of it on every top face."""
    up = np.zeros_like(m.g, bool)
    g = m.g > 0
    up[:, :, :-1] = g[:, :, :-1] & ~g[:, :, 1:]
    n = noise3(m.g.shape, 12, 9)
    for k in range(max(1, int(thick * 2))):
        m.g[np.roll(up, -k, axis=2) & g & (n > 0.30)] = V.M[TOP]


def floe(k, state=0):
    """A raft of old thick ice frozen into the lake: arms can't come up through
    it. state 1: cracked by a blow; 2: broken up."""
    m = V.Model(176, 128, 14)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 34, 80 + k)[:, :, :1] + noise3(m.g.shape, 10, 84 + k)[:, :, :1] * 0.3
    q = np.hypot(X / 82.0, Y / 58.0)
    edge = 0.74 + 0.30 * n
    top = 7.0 + 1.8 * (noise3(m.g.shape, 40, 88 + k)[:, :, :1] > 0.52)
    ridge = np.abs(noise3(m.g.shape, 38, 92 + k)[:, :, :1] - 0.5)       # where two rafts were pushed together
    top = top + 3.6 * np.exp(-(ridge / 0.03) ** 2) * (q < 0.8) * (0.4 + noise3(m.g.shape, 5, 93)[:, :, :1])
    top = np.where(q > edge - 0.05, top - 1.5, top)
    on = (q < edge) & (Z < top)
    rng = np.random.default_rng(90 + k)
    gap = None
    if state:
        pts = np.stack([rng.uniform(-78, 78, 24), rng.uniform(-54, 54, 24)], 1)
        near = np.stack([np.hypot(X[:, :, 0] - a, Y[:, :, 0] - b) for a, b in pts])
        own = np.argmin(near, axis=0)
        d = np.sort(near, axis=0)
        gap = (d[1] - d[0])[:, :, None]
        if state == 1:
            on = on & ~((gap < 2.0) & (Z > 1.0))
        else:
            tilt = rng.normal(0, 0.06, (24, 2))
            sink = rng.uniform(1.0, 7.0, 24)
            c = pts[own]
            z2 = top + (X - c[:, :, 0:1]) * tilt[own][:, :, 0:1] + (Y - c[:, :, 1:2]) * tilt[own][:, :, 1:2] - sink[own][:, :, None]
            on = (q < edge) & (Z < z2) & (gap > 4.0)
    ice(m, np.broadcast_to(on, m.g.shape), 95 + k)
    snow(m, 0.5)
    if state == 1:
        m.fill((m.g > 0) & (gap < 3.2), DEEP)
    return m


def block(m, c, size, yaw, tilt, seed):
    """A broken block of ice, corners knocked off."""
    X, Y, Z = m._grid()
    x, y, z = X - c[0], Y - c[1], Z - c[2]
    x, y = x * math.cos(yaw) + y * math.sin(yaw), -x * math.sin(yaw) + y * math.cos(yaw)
    x, z = x * math.cos(tilt) + z * math.sin(tilt), -x * math.sin(tilt) + z * math.cos(tilt)
    n = noise3(m.g.shape, 7, seed)
    d = np.maximum(np.maximum(np.abs(x) / size[0], np.abs(y) / size[1]), np.abs(z) / size[2])
    e = np.sqrt((x / size[0]) ** 2 + (y / size[1]) ** 2 + (z / size[2]) ** 2)
    on = (d < 0.88 + 0.16 * n) & (e < 1.36)
    ice(m, on, seed, 9)
    m.fill(on & (z > size[2] * 0.62), WHITE)
    m.fill(on & (z > size[2] * 0.62) & (n > 0.42), TOP)
    return on


def lip():
    """Blocks shoved up in a ring round a hole in the ice."""
    m = V.Model(124, 124, 26)
    rng = np.random.default_rng(12)
    for i in range(21):
        a = i * math.tau / 21 + rng.uniform(-0.1, 0.1)
        r = rng.uniform(39, 46)
        s = (rng.uniform(4.5, 7.5), rng.uniform(5.0, 8.0), rng.uniform(2.4, 3.8))
        block(m, (math.cos(a) * r, math.sin(a) * r, rng.uniform(1.5, 4.5)), s, a, rng.uniform(0.15, 0.75), 200 + i)
    for i in range(26):
        a, r = rng.random() * math.tau, rng.uniform(46, 56)
        m.dot(math.cos(a) * r, math.sin(a) * r, 0.6, WHITE if i % 3 else BLUE, rng.uniform(0.8, 2.0))
    return m


def raft(k):
    """What floats in a hole."""
    m = V.Model(40, 34, 10)
    block(m, (0, 0, 3), ((13, 10, 2.6), (9, 9, 2.4), (6, 7.5, 2.2))[k], 0.4 + k, 0.03, 230 + k)
    return m


def chunk():
    """What it throws: a slab torn out of the lake."""
    m = V.Model(52, 42, 24)
    block(m, (0, 0, 11), (19, 14, 6.0), 0.3, 0.12, 240)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (Z < 7.5), DEEP)
    m.fill((m.g > 0) & (Z < 6.0), DARK)
    return m


def shard(k):
    m = V.Model(22, 18, 16)
    s = ((7, 4.5, 2.4), (5, 4, 2.6), (3.6, 2.6, 2.0), (2.4, 2.0, 1.6))[k]
    block(m, (0, 0, 7), s, 0.5 * k, 0.4, 250 + k)
    return m


def spray(k):
    """Water and snow thrown up, five frames: a crown that climbs, opens, falls."""
    u = k / 4.0
    m = V.Model(56, 56, 52)
    X, Y, Z = m._grid()
    r = np.random.default_rng(97)
    for i in range(40):
        a = r.uniform(0, math.tau)
        v, h = r.uniform(0.25, 1.0), r.uniform(0.4, 1.0)
        for j in range(4):                                             # each jet a string of beads, thinning
            w = u + 0.10 - j * 0.045
            if w <= 0:
                continue
            q = 4 + 21 * v * w
            z = 2 + h * 92 * w * (1.02 - w)
            size = (2.9 - 0.45 * j) * (1.15 - 0.75 * u) * (0.7 + 0.5 * h)
            if z > 0.5 and size > 0.4 and z < 48 and q < 25:
                m.dot(math.cos(a) * q, math.sin(a) * q, z, "ice_spray" if (i + j) % 3 else TOP, size)
    return m


def jet(k):
    """The water an arm or the head brings up with it, six frames: a ragged
    wall of it that stands up round a clear middle, leans out and comes down
    in strings."""
    u = k / 5.0
    m = V.Model(68, 68, 58)
    r = np.random.default_rng(131)
    for i in range(46):
        a = i / 46.0 * math.tau + r.uniform(-0.08, 0.08)
        h = r.uniform(0.35, 1.0) ** 0.8
        lean = r.uniform(0.5, 1.0)
        for j in range(9):
            w = 1.15 * u + 0.16 - j * 0.045 * (0.6 + u)
            if w <= 0:
                continue
            q = 12 + 18 * lean * w * w
            z = h * 212 * w * (1.0 - w) * (1.0 if w < 1 else 0)
            size = (2.7 - 0.20 * j) * (1.1 - 0.55 * u) * (0.65 + 0.5 * h)
            if u > 0.55 and (i * 5 + j) % 3 == 0:                           # it comes apart
                continue
            if 1.0 < z < 53 and size > 0.5 and q < 30:
                m.dot(math.cos(a) * q, math.sin(a) * q, z, (TOP, "ice_spray", "ice_spray", "ice_blue")[(i + j) % 4], size)
    return m


def drop(k):
    """Water running off it: a bead with a tail."""
    m = V.Model(8, 8, 14)
    for z in range(2 + k * 2, 11):
        m.dot(0, 0, z, "ice_spray" if z < 6 else "ice_blue", max(0.5, (1.7 - 0.5 * k) * (1 - (z - 3) / 11.0)))
    return m


def wade(k):
    """The water round somebody in it up to the chest, three frames: it hides
    the rest of them."""
    m = V.Model(34, 30, 4)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y * 1.12)
    a = np.arctan2(Y, X)
    n = noise3(m.g.shape, 4, 400 + k)[:, :, :1]
    m.fill(np.broadcast_to((Z < 1.0) & (r < 11.5 + 1.2 * np.sin(a * 5 + k * 2.1)), m.g.shape), "ice_water")
    for q, w in ((5.4 + 0.7 * k, 0.6), (9.6 + 0.5 * k, 0.4)):
        m.fill(np.broadcast_to((Z < 1.6) & (np.abs(r - q - 0.6 * np.sin(a * 7 + k)) < w) & (n > 0.50), m.g.shape), "ice_deep" if q > 8 else "ice_blue")
    return m


def cloud(k):
    """A billow of blown snow, five frames."""
    u = k / 4.0
    m = V.Model(48, 48, 32)
    X, Y, Z = m._grid()
    r = np.random.default_rng(96)
    on = np.zeros(m.g.shape, bool)
    tone = np.zeros(m.g.shape)
    for i in range(15):
        a, d, h = r.uniform(0, 6.283), r.uniform(0.1, 1.0), r.uniform(0.2, 1.0)
        far = d * (5 + 12 * (1 - (1 - u) ** 2))
        at = (math.cos(a) * far, math.sin(a) * far, 3 + h * (5 + 9 * math.sin(math.pi * min(1, u * 0.75 + 0.2))) * (1.15 - 0.5 * d))
        size = (r.uniform(3.6, 5.6) + 1.6 * math.sin(math.pi * min(1, u + 0.25))) * (1 - 0.62 * u ** 1.6)
        q = (X - at[0]) ** 2 + (Y - at[1]) ** 2 + ((Z - at[2]) * 1.1) ** 2
        ball = np.broadcast_to(q < size ** 2, on.shape)
        lift = np.broadcast_to((Z - at[2]) / size, on.shape)
        tone = np.where(ball & (~on | (lift > tone)), lift, tone)
        on |= ball
    on = on & np.broadcast_to(Z >= 0, on.shape)
    m.fill(on, BLUE)
    m.fill(on & (tone > -0.1), WHITE)
    m.fill(on & (tone > 0.52), TOP)
    return m


def blot():
    """Its blood on the ice: a flat splash, alight in the middle."""
    m = V.Model(26, 20, 4)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4.5, 88)
    r = np.broadcast_to(np.sqrt((X / 11.0) ** 2 + (Y / 8.0) ** 2) + (n - 0.5) * 0.9, m.g.shape)
    top = np.broadcast_to(Z < 1.4, m.g.shape)
    m.fill(top & (r < 0.72), "ice_deep")
    m.fill(top & (r < 0.55), DIM)
    m.fill(np.broadcast_to(Z < 1.9, m.g.shape) & (r < 0.26), GLOW)
    return m


# ------------------------------------------------ what it left, and the bait


def rings(m, on, c, r):
    """The mark of a sucker pressed into a face: a pale ring."""
    X, Y, Z = m._grid()
    d = np.sqrt((X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2)
    m.fill(on & (m.g > 0) & (np.abs(d - r) < 0.8), RIM)


def quarter(m, size):
    """Turned to lie along y: a sheet has no room for it along x."""
    t = V.Model(size[1], size[0], size[2])
    t.g = m.g.transpose(1, 0, 2)[:, ::-1].copy()
    return t


def rig():
    """A drill crawler, squeezed until it folded, half down through the ice."""
    m = V.Model(116, 74, 50)
    X, Y, Z = m._grid()
    tilt = Z - (X * 0.30 + 13)                                         # nose up, tail in the water
    waist = 1 - 0.42 * np.exp(-((X - 4) / 9.0) ** 2) - 0.25 * np.exp(-((X + 22) / 6.0) ** 2)
    hull = (np.abs(X) < 44) & (np.abs(Y) < 16 * waist) & (tilt > 0) & (tilt < 19 * waist) & (Z > 0)
    m.fill(hull, "hazard")
    m.fill(hull & (np.abs(Y) > 14.6 * waist), "opt_yellow2")
    m.fill(hull & (np.sin(X * 0.7) > 0.9), "gunmetal")
    m.fill(hull & (tilt < 4), "gunmetal2")
    n = noise3(m.g.shape, 10, 300)
    m.fill(hull & (n > 0.64), "rust")
    m.fill((m.g > 0) & (X > 22) & (X < 41) & (tilt > 10) & (tilt < 16) & (np.abs(Y) > 13.0 * waist), "dark")     # cab windows, out
    m.fill((m.g > 0) & (X > 41.5) & (tilt > 9) & (tilt < 15) & (np.abs(Y) < 11), "dark")
    for s in (-1, 1):                                                  # tracks, one thrown off
        for i in range(9):
            x = -36 + i * 9
            m.bar((x, s * 17, max(1.5, x * 0.30 + 13)), (x, s * 21, max(1.5, x * 0.30 + 13)), 4.0, "gunmetal2")
            m.bar((x, s * 20.6, max(1.5, x * 0.30 + 13)), (x, s * 21.8, max(1.5, x * 0.30 + 13)), 1.6, "steel2")
    tube(m, [(10, 0, 32), (4, 5, 41), (-8, 9, 43), (-20, 16, 36), (-24, 20, 24)], [3.0, 2.7, 2.4, 2.4, 3.6], "steel", n=26)     # its drill mast, bent right over
    for z in np.linspace(0, 1, 7):
        m.dot(10 - 30 * z, 14 * z, 36 + 10 * math.sin(z * 3.1), "rust", 1.4)
    for c, r in (((4, -10, 24), 6.0), ((-8, -11, 20), 5.0), ((17, -13, 28), 4.2), ((26, -15, 24), 3.6), ((2, 0, 31), 5.4)):
        rings(m, hull, c, r)
    rng = np.random.default_rng(31)
    for i in range(16):
        a = i * math.tau / 16
        block(m, (math.cos(a) * 46 + rng.uniform(-4, 4), math.sin(a) * 27, 2.0), (rng.uniform(4, 8), rng.uniform(4, 6), 2.8), a, rng.uniform(0.1, 0.6), 310 + i)
    m.dot(33, 0, 42.5, "lamp_red", 1.4)
    return quarter(m, (116, 74, 50))


def carcass():
    """A woolly beast dragged half under and let freeze, a hook still in it."""
    m = V.Model(104, 66, 44)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 9, 320)
    d = np.sqrt((X / 31.0) ** 2 + (Y / 17.0) ** 2 + ((Z - 8) / 17.0) ** 2) + (n - 0.5) * 0.22
    m.fill(d < 1, "bark2")
    m.fill((d < 1) & (np.sin(X * 1.1 + n * 9) > 0.3), "bark")
    m.fill((d < 1) & (Z > 17 + 4 * n), TOP)
    S = [(-18, -5, 22), (-6, -8, 25), (6, -8, 25), (17, -5, 21)]
    for i, p in enumerate(S):                                          # opened to the ribs along one side
        tube(m, [p, (p[0] - 1, p[1] - 8, p[2] - 5), (p[0] - 2, p[1] - 11, p[2] - 15)], [1.8, 1.6, 0.9], BONE, n=14)
    m.fill((d < 1.0) & (d > 0.7) & (Y < -8) & (np.abs(X) < 21) & (Z > 8) & (n > 0.35), "kr_raw")
    m.bar((30, 3, 12), (42, 5, 9), 9.0, "bark2", r2=6.0)
    m.bar((41, 5, 8), (47, 5, 6), 5.4, "bark", r2=4.0)
    for s in (-1, 1):
        tube(m, [(36, 4 + s * 7, 16), (37, 4 + s * 14, 19), (44, 4 + s * 17, 25), (49, 4 + s * 14, 30)], [2.6, 2.2, 1.5, 0.4], BONE, n=16)
    tube(m, [(-6, 2, 24), (-10, 4, 34), (-19, 6, 38), (-27, 7, 33)], [3.4, 2.9, 1.9, 0.5], BONE, n=20)      # the hook
    m.dot(-5, 2, 23, "kr_glow2", 2.6)
    q = np.hypot(X / 46.0, Y / 27.0)
    base = (Z < 5.5 * (1.05 - q) * (0.7 + n)) & (q < 1)
    keep = m.g.copy()
    ice(m, base, 325, 9)
    m.fill(base & (n > 0.5), TOP)
    m.g[keep > 0] = keep[keep > 0]
    return quarter(m, (104, 66, 44))


def dome():
    """Where it lay with its eyes at the surface: a ring of ice frozen thick
    over the hole, printed all round with suckers."""
    m = V.Model(150, 112, 16)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 12, 330)
    q = np.hypot(X / 60.0, Y / 43.0)
    h = 9.5 * np.exp(-((q - 0.86) / 0.13) ** 2) * (0.7 + 0.6 * n[:, :, :1]) + 1.4 * (q < 0.9)
    on = np.broadcast_to((Z < h) & (h > 0.8), m.g.shape)
    ice(m, on, 331, 11)
    m.fill(on & (q < 0.70), DEEP)
    m.fill(on & (q < 0.70) & (np.abs(noise3(m.g.shape, 15, 333)[:, :, :1] - 0.5) < 0.012), WHITE)
    snow(m, 0.5)
    m.fill(on & (q < 0.66) & (m.g == V.M[TOP]), DARK)
    for i in range(22):
        a = i * math.tau / 22
        for r, s in ((0.80, 4.6), (0.97, 3.4)):
            c = (math.cos(a + r) * r * 60, math.sin(a + r) * r * 43)
            d = np.hypot(X - c[0], Y - c[1])
            m.fill((m.g > 0) & (np.abs(d - s) < 0.75) & (Z > h - 1.6), DEEP)
            m.fill((m.g > 0) & (d < 1.2) & (Z > h - 1.6), DEEP)
    return m


def winch(state=0):
    """The bait: meat on a cable through a drilled hole, under a tripod.
    state 1: what is left of it."""
    m = V.Model(56, 50, 56)
    if state:
        m.bar((-14, 6, 1.5), (12, -4, 2.5), 1.2, "steel2")
        m.bar((2, 12, 1.5), (18, 6, 4.5), 1.2, "steel2")
        m.bar((-4, -10, 2.0), (8, -14, 1.5), 1.2, "rust")
        return m
    for a in (0.5, 2.6, 4.7):
        m.bar((math.cos(a) * 18, math.sin(a) * 16, 0), (math.cos(a) * 1.4, math.sin(a) * 1.4, 44), 1.4, "steel2", r2=1.1)
        m.dot(math.cos(a) * 18, math.sin(a) * 16, 1.0, "gunmetal2", 2.8)
    m.bar((0, 0, 42), (0, 0, 47), 2.8, "gunmetal2")
    m.bar((-5, 0, 24), (5, 0, 24), 4.2, "hazard")
    m.bar((-6, 0, 24), (-5, 0, 24), 5.2, "gunmetal")
    m.bar((5, 0, 24), (6, 0, 24), 5.2, "gunmetal")
    m.bar((0, 0, 42), (0, 0, 28), 0.4, "steel")
    m.bar((0, 0, 20), (0, 0, 15), 0.4, "steel")
    tube(m, [(0, 0, 16), (-0.6, 0, 12), (0.4, 0, 5), (0, 0, 1)], [1.8, 4.4, 5.2, 3.0], "kr_raw", n=14)
    for z in (4, 7, 10):
        m.bar((-3.6, -3.6, z), (3.6, -3.6, z + 0.8), 0.7, BONE)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((Z < 1.6) & (r > 7.5) & (r < 10.5), TOP)
    m.fill((Z < 0.6) & (r < 7.5) & (m.g == 0), DARK)
    m.dot(0, 0, 48.4, "lamp_red", 1.5)
    return m


def hook():
    """One of the great hooks off an arm, on its own: the trophy and the part."""
    m = V.Model(62, 16, 36)
    tube(m, [(20, 0, 5), (10, 0, 5), (-4, 0, 10), (-15, 0, 19), (-20, 0, 30)], [4.8, 5.0, 4.0, 2.4, 0.5], BONE, n=30)
    X, Y, Z = m._grid()
    grain = np.sin(np.hypot(X - 22, Z - 34) * 1.3 + noise3(m.g.shape, 9, 50) * 2)
    m.fill((m.g > 0) & (grain > 0.8), BONE2)
    m.bar((23, 0, 5), (15, 0, 5), 5.6, HIDE, r2=5.0)
    m.fill((m.g == V.M[HIDE]) & (X > 21.5), RAW)
    m.dot(24, 0, 5, GLOW, 2.0)
    return m


PARTS = {"arm_a": lambda: arm("a"), "arm_b": lambda: arm("b"), "arm_c": lambda: arm("c"), "arm_tip": arm_tip, "arm_x": arm_x,
         "skull": skull, "eye": eye, "eye_x": lambda: eye(True), "lid": lid, "brow": brow, "beak_u": lambda: beak(True), "beak_l": lambda: beak(False),
         "fin": fin, "fin_x": lambda: fin(True)}
for _i in range(4):
    PARTS["mantle_%d" % _i] = lambda i=_i: mantle(i)
    PARTS["mantle_%d_x" % _i] = lambda i=_i: mantle(i, True)
for _k in range(2):
    for _s, _n in enumerate(("", "_c", "_r")):
        PARTS["floe_%d%s" % (_k, _n)] = lambda k=_k, s=_s: floe(k, s)
PARTS.update({"lip": lip, "chunk": chunk, "blot": blot, "rig": rig, "carcass": carcass, "dome": dome, "winch": winch, "winch_x": lambda: winch(1), "hook": hook})
PARTS.update({"raft_%d" % k: (lambda k=k: raft(k)) for k in range(3)})
PARTS.update({"shard_%d" % k: (lambda k=k: shard(k)) for k in range(4)})
PARTS.update({"spray_%d" % k: (lambda k=k: spray(k)) for k in range(5)})
PARTS.update({"jet_%d" % k: (lambda k=k: jet(k)) for k in range(6)})
PARTS.update({"drop_%d" % k: (lambda k=k: drop(k)) for k in range(2)})
PARTS.update({"wade_%d" % k: (lambda k=k: wade(k)) for k in range(3)})
PARTS.update({"cloud_%d" % k: (lambda k=k: cloud(k)) for k in range(5)})
LIMBS = ("arm", "skull", "eye", "lid", "brow", "beak", "fin", "mantle")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        m.soft = False
        m.book = "kraken"
        if not n.startswith(LIMBS):
            m.extra["true_shade"] = True
        for ax in range(3):                                            # nothing may be cut off at the edge of its box
            for side in (0, -1):
                if not (ax == 2 and side == 0) and np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_gb_krak_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
