"""The Nebula leviathan in loose parts (godot/src/galaxy/deep/levi_body.gd
strings and turns them), its heart, the eels that live round it and the lumps
of cloud it throws up.

    ring_a to ring_d a length of body: lapping scales, a lamp low on each flank
                     and a small one over it. No two alike.
    ring_o           one whose lamps have swollen open: where it can be hurt
    ring_x           one whose lamps have been shot out
    sail_0..2        the veil along its back, a length each; sail_t the ragged one
    fin_l, fin_r     the great veiled fins behind its head
    skull, jaw       its head: a mask of old bone over dark hide
    antler_l, _r     what its lightning jumps from; _x broken short
    feel, bead       a length of feeler, and the lamp at the end of it
    tail, fluke      the last length, and the fins at the end of it
    heart, claw      its heart, and one of the bones shut over it
    eel_h, _b, _t    a small eel: head, length, tail
    puff_0..2        cloud, thrown up

Style (Angus): dark hide in few tones, long flowing lines, old pale bone, one
hot light. The design is space_giants.py scenes "breach" and "gullet".

    python3 art/voxel/pipeline/giant_leviathan.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

from finer import V, noise3
from giant_moonworm import wave
from giant_worm import Body, one_piece, polar

HIDE, HIDE2, HIDE3, EDGE, BELLY, BELLY2 = "le_hide", "le_hide2", "le_hide3", "le_edge", "le_belly", "le_belly2"
GOLD, HOT, DIM, DEAD, DEAD2 = "le_gold", "le_hot", "le_dim", "le_dead", "le_dead2"
VEIL = ["le_veil%d" % i for i in range(7)]
BONE, BONE2, BONE3, DARK = "le_bone", "le_bone2", "le_bone3", "le_dark"
GUM, GUM2, GUM3 = "le_gum", "le_gum2", "le_gum3"
HEART, HEART2, HEART3, HEART4 = "le_heart", "le_heart2", "le_heart3", "le_heart4"
AX = 46.0                      # the body's middle line above a part's foot
R0 = 35.0                      # its shell
LOW = 1.42                     # where round it the big lamps sit, from its back
HIGH = 0.98                    # ... and the small ones


def tube(m, pts, rs, mat, n=22, seed=0):
    """A smooth taper through the points; mat a colour or a list root to tip."""
    pts = np.asarray(pts, float)
    k = np.linspace(0, len(pts) - 1, n)
    q = np.stack([np.interp(k, range(len(pts)), pts[:, i]) for i in range(3)], 1)
    for _ in range(3):
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    r = np.interp(k, range(len(pts)), rs)
    for i in range(n - 1):
        m.bar(q[i], q[i + 1], r[i], mat if isinstance(mat, str) else mat[min(len(mat) - 1, int(i / (n - 1) * len(mat)))], r2=r[i + 1])
    return q


def egg(m, c, rad, mat, pw=2.0, tilt=0.0, only=None):
    """An ellipsoid, squarer as pw grows, its nose up by tilt."""
    X, Y, Z = m._grid()
    x, y, z = X - c[0], Y - c[1], Z - c[2]
    a, b = math.cos(tilt), math.sin(tilt)
    u, w = (x * a + z * b) / rad[0], (z * a - x * b) / rad[2]
    on = np.abs(u) ** pw + np.abs(y / rad[1]) ** pw + np.abs(w) ** pw < 1
    if only is not None:
        on = on & only
    m.fill(on, mat)
    return on


def hide(m, on, X, A, R, top, seed):
    """Scales: rows that lap and shift, each a little its own tone."""
    n = noise3(m.g.shape, 16, seed)
    f = noise3(m.g.shape, 3, seed + 1)
    row = np.floor((X + 40) / 4.1)
    u = A * 7.6 + (row % 2) * 0.5
    cut = np.abs(u - np.floor(u) - 0.5) * 2                              # 1 at the seam between two
    along = (X + 40) / 4.1 - row
    lap = along - 0.42 * (1 - cut ** 2)                                  # round-ended, pointing back
    m.fill(on, HIDE)
    m.fill(on & (n + 0.25 * (f - 0.5) > 0.60), HIDE3)
    m.fill(on & (n + 0.25 * (f - 0.5) < 0.36), HIDE2)
    m.fill(on & (np.abs(lap) < 0.14) & (R > top - 1.4), HIDE2)
    m.fill(on & (np.abs(A) < 0.28) & (R > top - 2) & (f > 0.35), HIDE2)   # darker along the spine


def lamp(m, X, A, R, x, a, lx, la, r, kind, rng, swell=0.0):
    """One of its lamps, set in a dark lid: a long oval, hot in the middle."""
    q = ((X - x) / lx) ** 2 + ((A - a) / la) ** 2
    out = r + swell * np.sqrt(np.clip(1 - q, 0, 1))
    lid = (q < 1.75) & (R < r + 0.9) & (R > r - 5)
    m.fill(lid & (m.g > 0) | (lid & (R < r + 0.6)), DARK if kind != "dead" else DEAD2)
    on = (q < 1) & (R < out + 0.6) & (R > r - 6)
    if kind == "dead":
        m.fill(on & (R < r - 1.6), DEAD)
        m.fill(on & (R > r - 2.2), 0)
        return
    m.fill(on, DIM if kind == "small" else GOLD)
    if kind == "small":
        m.fill(on & (q < 0.35), GOLD)
    else:
        m.fill(on & (q > 0.80), DIM)
        m.fill(on & (q < (0.34 if swell > 2 else 0.12)), HOT)


def ring(kind):
    rng = np.random.default_rng({"a": 3, "b": 14, "c": 25, "d": 36, "o": 47, "x": 69}[kind])
    m = Body(60, 104, 100)
    X, A, R = polar(m, AX)
    m.fill((np.abs(X) < 24) & (R < R0 - 4.5), HIDE2)
    front, rear = 15.5, -13.5 + 1.6 * wave(A, rng, 4)
    t = np.clip((front - X) / (front - rear), 0, 1)
    top = R0 - 3.2 + 4.6 * t ** 1.35 + 0.35 * np.sin(A * 9 + rng.uniform(0, 6))
    under = np.abs(A) > 2.05
    on = (X < front) & (X > rear) & (R < top) & (R > R0 - 9)
    hide(m, on, X, A, R, top, 5 + ord(kind))
    rib = on & under
    m.fill(rib, BELLY2)
    m.fill(rib & (np.sin(X * 0.95) > -0.1), BELLY)
    m.fill(rib & (np.abs(A) < 2.05 + 0.10 + 0.05 * np.sin(X * 0.7)), HIDE2)
    # the lapping edge: a thin pale line, dark under it
    lip = on & (X < rear + 1.5) & ~under
    m.fill(lip & (R > top - 2.0), EDGE)
    m.fill(on & (X < rear + 2.2) & (R < top - 2.2), DARK)
    # freckles of light along the flank, uneven
    sparks = on & (R > top - 1.3) & (np.abs(np.abs(A) - 1.76) < 0.20) & (noise3(m.g.shape, 3, 90 + ord(kind)) > 0.83)
    if kind != "x":
        m.fill(sparks, DIM)
    for sd in (-1, 1):
        j = rng.uniform(-0.6, 0.6)
        k = 1 + rng.uniform(-0.08, 0.08)
        surf = R0 + 0.2
        if kind == "o":
            lamp(m, X, A, R, -2.4 + j, sd * LOW, 9.6 * k, 0.33 * k, surf, "gold", rng, 5.5)
            lamp(m, X, A, R, -2 - j, sd * HIGH, 5.6, 0.12, surf - 0.4, "gold", rng, 1.6)
        elif kind == "x":
            lamp(m, X, A, R, -2.4 + j, sd * LOW, 8.8, 0.27, surf, "dead", rng)
            lamp(m, X, A, R, -2 - j, sd * HIGH, 4.4, 0.08, surf - 0.4, "dead", rng)
        else:
            lamp(m, X, A, R, -2.4 + j, sd * LOW, 7.8 * k, 0.205 * k, surf, "gold", rng, 1.4)
            lamp(m, X, A, R, -2 - j, sd * HIGH, 4.4 * k, 0.085, surf - 0.4, "small", rng, 0.6)
    return m


def cloth(m, on, t, ray, seed, lit=True):
    """The veil's colours: t 0 at the root to 1 at the edge, ray 0 on a ray."""
    n = noise3(m.g.shape, 11, seed)
    k = np.clip(t * 6.4 + (n - 0.5) * 1.3 - 0.35 * (ray > 0.55), 0, 6.2 if lit else 4).astype(int)
    for i in range(7):
        m.fill(on & (k == i), VEIL[i])
    m.fill(on & (ray < 0.14), HIDE3)
    m.fill(on & (ray < 0.14) & (t > 0.45), VEIL[4])
    m.fill(on & (ray < 0.14) & (t > 0.72), VEIL[5])


def sail(kind):
    """Root along x at z = 3; it leans back as it rises."""
    m = Body(66, 9, 48)
    X, Y, Z = m._grid()
    z = Z - 3
    H = {0: 36.0, 1: 41.0, 2: 32.0, 3: 30.0}[kind]
    x0 = X + z * 0.42                                                    # straight up again
    t = np.clip(z / H, 0, 1.2)
    u = (x0 + 14.5) / 9.7
    ph = u - np.floor(u)
    ray = np.minimum(ph, 1 - ph) * 2
    edge = 1.0 - 0.30 * np.sin(np.pi * ph) ** 1.0 * 1.0 + 0.05 * math.sin(kind * 2.0)
    if kind == 3:
        tear = noise3((m.g.shape[0], 1, m.g.shape[2]), 9, 5)
        edge = edge * (0.45 + 0.9 * tear)
    w = 1.0 + 0.9 * np.sin(x0 * 0.21 + kind * 1.3) * t                       # it ripples
    thick = 1.15 * (1 - 0.55 * t) + 0.9 * (ray < 0.2) * (1 - t * 0.6)
    on = (np.abs(x0) < 14.8) & (z > -3) & (t < edge) & (np.abs(Y - (w - 1.0)) < thick)
    cloth(m, on, t / np.maximum(edge, 0.3), ray, 60 + kind)
    return m


def fin(side):
    """A fan on a hinge at its front corner (x = 40, y = 0): rays that spread
    back and out, webbed, each ending in a point."""
    m = Body(150, 136, 20)
    X, Y, Z = m._grid()
    x, y = 44.0 - X, (Y * side + 62.0)                                     # back from the hinge, out from the body
    a = np.arctan2(y, np.maximum(x, 1e-3) * 1.0)
    a = np.where(x < 0, math.pi - np.arctan2(y, -x), a)
    r = np.hypot(x, y)
    lo, hi = 0.12, 1.86                                                   # its rear edge, its leading edge
    N = 9
    u = (a - lo) / (hi - lo) * N
    ph = u - np.floor(u)
    ray = np.minimum(ph, 1 - ph) * 2
    L = 118.0 - 26.0 * np.clip((u / N - 0.72) / 0.28, 0, 1) ** 1.5 - 34.0 * np.clip((0.34 - u / N) / 0.34, 0, 1)
    edge = L * (1 - 0.23 * np.sin(np.pi * ph) ** 0.9)
    t = r / np.maximum(L, 1)
    z0 = 7.0 + 5.0 * np.sin(np.clip(t, 0, 1) * 2.4) + 0.9 * np.cos(u * math.tau)
    thick = 1.2 + 1.5 * (ray < 0.24) * (1 - t * 0.7) + 2.6 * np.exp(-r / 15.0)
    on = (u > 0.0) & (u < N) & (r < edge) & (np.abs(Z - z0) < thick) & (y > -7)
    cloth(m, on, np.clip(r / np.maximum(edge, 1), 0, 1), ray, 71)
    lead = on & (u > N - 0.5)
    m.fill(lead, HIDE3)
    m.fill(lead & (t > 0.35), VEIL[3])
    m.fill(lead & (t > 0.68), VEIL[5])
    egg(m, (44, side * -58.0, 8.0), (11, 9, 7.5), HIDE)
    return m


SK = 30.0                      # a head's own unit, in voxels (drawn BIG times larger: levi_body.gd)
SX = -29.0                     # where in its model the neck ends


def skull():
    """From the neck forward: hide, and a mask of bone with a ridge down it.
    Hinges at (SX, 0, 21)."""
    m = Body(125, 76, 66)
    X, Y, Z = m._grid()
    g = lambda x, y, z: np.array((SX + x * SK, y * SK, 21 + z * SK))  # noqa: E731
    s = SK
    n = noise3(m.g.shape, 14, 3)
    f = noise3(m.g.shape, 3, 4)
    egg(m, g(0.05, 0, 0.12), (0.92 * s, 1.0 * s, 0.86 * s), HIDE, 2.2)
    prof = ((0.1, 0.92, 0.60), (0.5, 0.86, 0.54), (0.95, 0.72, 0.44), (1.4, 0.55, 0.35), (1.8, 0.40, 0.28), (2.1, 0.27, 0.22))
    for x, w, h in prof:
        egg(m, g(x, 0, 0.2), (0.42 * s, w * s, h * s), HIDE, 2.3)
    k = m.g == V.M[HIDE]
    m.fill(k & (n > 0.58), HIDE3)
    m.fill(k & (n < 0.38), HIDE2)
    # the gums and what the teeth stand in
    for x, w, h in ((0.5, 0.70, 0.24), (0.95, 0.57, 0.22), (1.4, 0.42, 0.19), (1.8, 0.29, 0.17)):
        egg(m, g(x, 0, -0.08), (0.4 * s, w * s, h * s), GUM, 2.3)
    m.fill((m.g == V.M[GUM]) & (np.sin(X * 0.8) > 0.4), GUM2)
    # the mask
    for x in np.linspace(-0.06, 2.16, 34):
        w = np.interp(x, (0, 0.5, 0.95, 1.4, 1.8, 2.16), (0.62, 0.60, 0.48, 0.37, 0.29, 0.21))
        h = np.interp(x, (0, 0.95, 2.16), (0.47, 0.38, 0.2))
        egg(m, g(x, 0, 0.42), (0.13 * s, w * s, h * s), BONE, 2.2)
    b = m.g == V.M[BONE]
    m.fill(b & (n + 0.3 * (f - 0.5) > 0.60), BONE2)
    m.fill(b & (np.abs(noise3(m.g.shape, 19, 8) - 0.5) < 0.012), BONE3)       # old cracks
    m.fill(b & (np.abs(Y) > 0.50 * s) & (f > 0.55), BONE2)
    for sd in (-1, 1):
        tube(m, [g(0.0, sd * 0.33, 0.84), g(0.7, sd * 0.29, 0.80), g(1.3, sd * 0.21, 0.67), g(1.9, sd * 0.13, 0.58)], [1.0, 1.9, 1.7, 0.8], BONE3, 40)
        egg(m, g(1.98, sd * 0.16, 0.5), (0.13 * s, 0.055 * s, 0.06 * s), DARK)
    tube(m, [g(-0.2, 0, 0.90), g(0.6, 0, 0.93), g(1.4, 0, 0.73), g(2.2, 0, 0.55)], [0.11 * s, 0.10 * s, 0.07 * s, 1.6], BONE, 40)
    # a hooked beak
    tube(m, [g(2.0, 0, 0.36), g(2.36, 0, 0.22), g(2.5, 0, -0.02), g(2.48, 0, -0.30)], [0.24 * s, 0.17 * s, 0.10 * s, 0.7], [BONE2, BONE, BONE], 20)
    rng = np.random.default_rng(6)
    for sd in (-1, 1):
        for i in range(8):                                             # long teeth, uneven
            t = i / 7
            x, w = 0.45 + 1.6 * t, 0.74 - 0.5 * t
            q = s * (0.092 - 0.03 * t) * rng.uniform(0.8, 1.1)
            L = (0.54 - 0.16 * t) * rng.uniform(0.7, 1.08)
            tube(m, [g(x, sd * w, 0.02), g(x + 0.05, sd * w * 1.02, -L * 0.5), g(x - 0.06, sd * w * 0.9, -L)], [q, q * 0.8, 0.5], [BONE2, BONE, BONE], 10)
        # eye deep under a brow
        egg(m, g(0.62, sd * 0.70, 0.42), (0.30 * s, 0.17 * s, 0.20 * s), DARK)
        egg(m, g(0.70, sd * 0.79, 0.45), (0.19 * s, 0.11 * s, 0.13 * s), GOLD)
        egg(m, g(0.76, sd * 0.85, 0.46), (0.10 * s, 0.07 * s, 0.10 * s), HOT)
        tube(m, [g(-0.12, sd * 0.62, 0.72), g(0.35, sd * 0.78, 0.80), g(1.0, sd * 0.62, 0.62)], [0.11 * s, 0.10 * s, 1.0], [BONE2, BONE], 24)
        tube(m, [g(0.05, sd * 0.60, 0.66), g(-0.10, sd * 0.86, 0.94), g(-0.46, sd * 1.02, 1.12)], [0.13 * s, 0.085 * s, 0.6], [BONE2, BONE, BONE], 16)   # a brow horn
        egg(m, g(-0.1, sd * 0.44, 0.80), (0.2 * s, 0.17 * s, 0.13 * s), BONE2)     # where the antlers stand
    # a throat with fire at the back of it
    egg(m, g(0.42, 0, -0.18), (0.24 * s, 0.46 * s, 0.22 * s), GOLD)
    egg(m, g(0.50, 0, -0.20), (0.2 * s, 0.28 * s, 0.15 * s), HOT)
    return m


def jaw():
    """Hinge at (SX, 0, 17); its upper side is the floor of the mouth."""
    m = Body(117, 66, 37)
    X, Y, Z = m._grid()
    s = SK
    g = lambda x, y, z: np.array((SX + x * s, y * s, 17 + z * s))  # noqa: E731
    n = noise3(m.g.shape, 13, 13)
    for x, w, h in ((0.1, 0.78, 0.30), (0.5, 0.72, 0.27), (0.95, 0.57, 0.23), (1.4, 0.42, 0.19), (1.8, 0.29, 0.16), (2.0, 0.22, 0.13)):
        egg(m, g(x, 0, -0.10), (0.42 * s, w * s, h * s), HIDE, 2.3)
    k = m.g > 0
    m.fill(k & (n > 0.58), HIDE3)
    m.fill(k & (n < 0.38), HIDE2)
    m.fill(k & (Z < 17 - 0.20 * s) & (np.sin(X * 0.8) > -0.2), BELLY2)
    for x, w, h in ((0.1, 0.60, 0.19), (0.5, 0.55, 0.18), (0.95, 0.43, 0.16), (1.4, 0.31, 0.13), (1.75, 0.2, 0.11)):
        egg(m, g(x, 0, 0.06), (0.4 * s, w * s, h * s), GUM, 2.3)
    m.fill((m.g == V.M[GUM]) & (np.sin(X * 0.55 + np.cos(Y * 0.25)) > 0.45), GUM2)
    tube(m, [g(0.3, 0, 0.2), g(0.9, 0, 0.24), g(1.5, 0, 0.17), g(1.8, 0, 0.18)], [0.26 * s, 0.24 * s, 0.16 * s, 0.06 * s], [GUM2, GUM, GUM3], 30)       # the tongue
    rng = np.random.default_rng(16)
    for sd in (-1, 1):
        for x0, x1, w0, w1 in ((0.1, 0.9, 0.70, 0.60), (0.9, 1.7, 0.60, 0.34), (1.7, 2.2, 0.34, 0.06)):
            tube(m, [g(x0, sd * w0, 0.0), g((x0 + x1) / 2, sd * (w0 + w1) / 2 * 1.04, 0.02), g(x1, sd * w1, 0.0)], [0.085 * s] * 3, [BONE2, BONE, BONE2], 16)
        for i in range(8):
            t = i / 7
            x, w = 0.42 + 1.62 * t, 0.66 - 0.5 * t
            q = s * (0.085 - 0.03 * t) * rng.uniform(0.8, 1.1)
            L = (0.46 - 0.12 * t) * rng.uniform(0.7, 1.1)
            tube(m, [g(x, sd * w, 0.0), g(x + 0.03, sd * w, L * 0.5), g(x - 0.08, sd * w * 0.88, L)], [q, q * 0.75, 0.5], [BONE2, BONE, BONE], 10)
    return m


def antler(side, broken=False):
    """Foot at (38, side * -14, 5), sweeping back and up; its tines stand outward."""
    m = Body(94, 56, 74)
    P = [(38, side * -14, 5), (30, side * -7, 16), (10, side * 5, 27), (-13, side * 11, 39), (-34, side * 4, 63)]
    r = [6.4, 5.2, 4.2, 2.8, 0.6]
    if broken:
        q = tube(m, P[:3], r[:3], [BONE3, BONE2, BONE2], 22)
        rng = np.random.default_rng(7 + side)
        for _ in range(7):
            v = rng.normal(0, 1, 3) * 1.8
            m.bar(q[-2] + v, q[-1] + v * 1.2 + (q[-1] - q[-2]) * rng.uniform(0.6, 2.6), 1.7, BONE, r2=0.3)
        m.bar(q[-3], q[-1], 2.4, DARK)
        return m
    q = tube(m, P, r, [BONE3, BONE2, BONE2, BONE, BONE, BONE], 60)
    for i, (b, L) in enumerate(((13, 24), (25, 30), (36, 24), (47, 15))):
        v = np.array((0.32, side * 0.8, 0.45 + 0.45 * (i % 2)))
        v = v / np.linalg.norm(v)
        w = np.interp(b, (0, 15, 30, 45, 59), r)
        tube(m, [q[b], q[b] + v * L * 0.55, q[b] + v * L + (-0.12 * L, 0, 0.34 * L)], [w * 0.8, w * 0.5, 0.5], [BONE2, BONE, BONE], 14)
    k = np.isin(m.g, [V.M[BONE], V.M[BONE2]])
    m.fill(k & (noise3(m.g.shape, 6, 30) > 0.72), BONE3)
    one_piece(m.g)
    return m


def feel():
    m = Body(22, 9, 9)
    m.bar((-9, 0, 4.5), (9, 0, 4.5), 2.9, HIDE)
    m.fill((m.g > 0) & (noise3(m.g.shape, 5, 2) > 0.6), HIDE3)
    return m


def bead():
    m = Body(14, 14, 14)
    egg(m, (0, 0, 7), (5.4, 5.4, 5.4), GOLD)
    egg(m, (0, 0, 8), (4.0, 4.0, 4.6), HOT)
    return m


def tail():
    """Tapers from the last ring to nothing; made a little small, for its sheet."""
    m = Body(86, 64, 70)
    X, A, R = polar(m, 36.0)
    x = 41 - X
    t = np.clip(x / 78, 0, 1)
    row = x / 14.0 + 0.05 * np.sin(A * 3)
    f = row - np.floor(row)
    body = R0 * 0.82 * (1 - t) ** 0.85 + 1.2
    top = body * (0.90 + 0.12 * f)
    on = (x > 0) & (x < 78) & (R < top)
    hide(m, on, X, A, R, top, 88)
    m.fill(on & (np.abs(A) > 2.0) & (R > top - 5), BELLY2)
    m.fill(on & (f > 0.90) & (R > top - 1.7) & (np.abs(A) < 2.0), EDGE)
    for sd in (-1, 1):
        q = ((f - 0.42) / 0.30) ** 2 + ((A - sd * LOW) / 0.24) ** 2
        lit = on & (q < 1) & (R > top - 3) & (t < 0.82)
        m.fill(lit, GOLD)
        m.fill(lit & (q < 0.12), HOT)
    return m


def fluke():
    """Two swept fans off the end of its tail. Hinge at x = 44."""
    m = Body(104, 112, 14)
    X, Y, Z = m._grid()
    x, y = 44.0 - X, np.abs(Y)
    a, r = np.arctan2(y, np.maximum(x, 1e-3)), np.hypot(x, y)
    N = 5
    u = np.clip((a - 0.10) / 0.98, 0, 1.2) * N
    ph = u - np.floor(u)
    ray = np.minimum(ph, 1 - ph) * 2
    L = (0.46 + 0.54 * np.sin(np.clip(u / N, 0, 1) * 2.2)) * 88
    edge = L * (1 - 0.24 * np.sin(np.pi * ph))
    on = (x > 0) & (u < N) & (r < edge) & (np.abs(Z - 6 - 1.2 * np.cos(u * 3)) < 1.1 + 1.0 * (ray < 0.25) + 2.5 * np.exp(-r / 10))
    cloth(m, on, np.clip(r / np.maximum(edge, 1), 0, 1), ray, 73)
    return m


def heart():
    """It hangs in the middle of its box, a fist of muscle with light in it."""
    m = Body(82, 78, 80)
    X, Y, Z = m._grid()
    z = Z - 40
    n, n2, f = noise3(m.g.shape, 26, 40), noise3(m.g.shape, 11, 41), noise3(m.g.shape, 3, 42)
    d = np.sqrt((X / 1.06) ** 2 + Y ** 2 + z ** 2)
    v = np.abs(n + 0.35 * (n2 - 0.5) - 0.5)                              # the seams its light comes through
    top = 36.0 + 4.4 * (n - 0.5) + 2.6 * np.clip(v / 0.10, 0, 1)
    on = d < top
    m.fill(on, HEART2)
    m.fill(on & (v > 0.075), HEART4)
    m.fill(on & (v > 0.12) & (n2 + 0.3 * (f - 0.5) > 0.52), GUM2)
    m.fill(on & (v < 0.045), HEART)
    m.fill(on & (v < 0.017), HEART3)
    for i in range(7):                                                 # stumps of the great vessels
        a, b = i * 2.399, math.acos(1 - 2 * (i + 0.5) / 7)
        w = np.array((math.cos(a) * math.sin(b), math.sin(a) * math.sin(b), math.cos(b)))
        c = np.array((0, 0, 40.0))
        m.bar(c + w * 31, c + w * 38.4, 6.0, GUM, r2=4.3)
        m.bar(c + w * 37.5, c + w * 39, 2.9, HEART4)
    return m


def claw():
    """One of the bones over it: hinge at x = -44, bowed up over the middle."""
    m = Body(112, 24, 50)
    q = tube(m, [(-46, 0, 8), (-30, 0, 26), (-4, 1, 40), (24, 0, 34), (46, -1, 12)], [8.4, 8.0, 6.4, 4.2, 0.7], [BONE3, BONE2, BONE, BONE, BONE, BONE], 60)
    n = noise3(m.g.shape, 8, 50)
    k = np.isin(m.g, [V.M[BONE], V.M[BONE2]])
    m.fill(k & (n > 0.66), BONE2)
    m.fill(k & (np.abs(noise3(m.g.shape, 15, 51) - 0.5) < 0.014), BONE3)
    m.bar((-50, 0, 5), (-40, 0, 14), 9.5, GUM, r2=8.0)
    del q
    return m


def eel(part):
    m = Body(32, 14, 15)
    X, A, R = polar(m, 7)
    if part == "h":
        t = np.clip((X + 13) / 26, 0, 1)
        on = (np.abs(X) < 13) & (R < 5.6 * np.sqrt(np.clip(1 - t ** 3, 0, 1)) + 0.4)
    elif part == "b":
        on = (np.abs(X) < 9) & (R < 5.4)
    else:
        t = np.clip((X + 14) / 26, 0, 1)
        on = (X > -14) & (X < 12) & (R < 5.0 * t ** 0.7 + 0.4)
    m.fill(on, HIDE)
    m.fill(on & (np.abs(A) < 0.7), HIDE2)
    m.fill(on & (np.abs(A) > 2.0), BELLY2)
    m.fill(on & (np.abs(np.abs(A) - 1.2) < 0.36) & (np.sin(X * 0.95) > 0.1) & (R > 3), GOLD)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 0.8) & (Z > 11) & (Z < 14 - 0.10 * np.abs(X)) & (np.abs(X) < (9 if part != "h" else 7)), VEIL[4])
    if part == "h":
        for sd in (-1, 1):
            egg(m, (5, sd * 3.6, 9), (1.9, 1.6, 1.6), HOT)
    return m


PARTS = {"ring_%s" % q: (lambda q=q: ring(q)) for q in "abcdox"}
PARTS.update({"sail_%d" % k: (lambda k=k: sail(k)) for k in range(3)})
PARTS.update({"sail_t": lambda: sail(3), "fin_l": lambda: fin(1), "fin_r": lambda: fin(-1), "skull": skull, "jaw": jaw, "antler_l": lambda: antler(1), "antler_r": lambda: antler(-1),
              "antler_l_x": lambda: antler(1, True), "antler_r_x": lambda: antler(-1, True), "feel": feel, "bead": bead, "tail": tail, "fluke": fluke, "heart": heart, "claw": claw,
              "eel_h": lambda: eel("h"), "eel_b": lambda: eel("b"), "eel_t": lambda: eel("t")})


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        m.soft = False
        m.book = "leviathan"
        if n.split("_")[0] in ("ring", "skull", "jaw", "tail", "heart", "puff"):
            m.extra["true_shade"] = True
        if n[:4] in ("sail", "fin_", "fluk"):
            one_piece(m.g)
        for ax in range(3):
            for side in (0, -1):
                if np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_dp_levi_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1), flush=True)


if __name__ == "__main__":
    main()
