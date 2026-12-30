"""The gentle animals of open space (godot/src/flight/gentle.gd): star whales, the
garden turtle, leaf dragons and painted cuttlefish. Run from the repo root:

    python3 art/voxel/pipeline/space_gentle.py [whale turtle dragon cuttle]

Each is drawn whole, its nose along +x, and leaves here in parts that the game
turns at their joints (vx_gen_<animal>_<part>). A part's manifest has "joint",
where that is on the animal, and "pivot", the same point from the part's own
middle and foot, both in voxels with y down the picture; "spots" are places for
loose parts on it (leaves, the skirt): [x, y, z, which way, how big].
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numba as nb  # noqa: E402
import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from finer import noise3  # noqa: E402
from scene3d import Scene, smooth  # noqa: E402

M = V.M
FINE = 0.5


@nb.njit(cache=True, parallel=True)
def _near(lo, hi, P, F, W, Hu, Hd, pw, idx, th, sr):
    """Which point of the line each cell of a body belongs to, and where round it."""
    n = len(P)
    for x in nb.prange(lo[0], hi[0]):
        for y in range(lo[1], hi[1]):
            for z in range(lo[2], hi[2]):
                a, b, c = x + .5, y + .5, z + .5
                best, k = 1e18, 0
                for i in range(n):
                    d = (a - P[i, 0]) ** 2 + (b - P[i, 1]) ** 2 + (c - P[i, 2]) ** 2
                    if d < best:
                        best, k = d, i
                p0, p1, p2 = a - P[k, 0], b - P[k, 1], c - P[k, 2]
                if (k == 0 or k == n - 1) and abs(p0 * F[k, 0, 0] + p1 * F[k, 0, 1] + p2 * F[k, 0, 2]) > 1.6:
                    continue
                s = (p0 * F[k, 1, 0] + p1 * F[k, 1, 1] + p2 * F[k, 1, 2]) / W[k]
                u = p0 * F[k, 2, 0] + p1 * F[k, 2, 1] + p2 * F[k, 2, 2]
                u /= Hu[k] if u > 0 else Hd[k]
                if abs(s) ** pw + abs(u) ** pw <= 1:
                    i0, i1, i2 = x - lo[0], y - lo[1], z - lo[2]
                    idx[i0, i1, i2], th[i0, i1, i2], sr[i0, i1, i2] = k, math.atan2(s, u), s


class Beast:
    """A canvas with its middle at (0, 0, 0)."""

    def __init__(self, sx, sy, sz, seed=1):
        self.s = Scene(sx, sy, sz)
        self.o = np.array((sx / 2, sy / 2, sz / 2))
        self.n1, self.n2 = noise3((sx, sy, sz), 13, seed), noise3((sx, sy, sz), 3.2, seed + 1)

    @property
    def g(self):
        return self.s.g

    def p(self, *q):
        return np.array(q, float) + self.o

    def blob(self, c, r, m, f=None, **kw):
        self.s.blob(self.p(*c), r, m, f, **kw)

    def tube(self, pts, rs, m, n=None):
        self.s.tube([self.p(*q) for q in pts], rs, m, n)

    def loft(self, pts, ts, W, Hu, Hd, paint, up=(0, 0, 1), n=140, pw=2.1):
        """A body along a line; paint(t, th, n1, n2, s): t along it, th round it
        (0 its back, pi its belly), two noises, s across it (-1..1). Gives at(t, th)."""
        P, _ = smooth([self.p(*q) for q in pts], 1, n)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None]
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        t = L / L[-1]
        U = np.tile(np.asarray(up, float), (n, 1))
        sd = np.cross(U, T)
        sd /= np.linalg.norm(sd, axis=1)[:, None]
        F = np.stack([T, sd, np.cross(T, sd)], 1)
        w, a, b = (np.maximum(np.interp(t, ts, v), .6) for v in (W, Hu, Hd))
        R = max(w.max(), a.max(), b.max()) + 2
        lo = np.maximum(np.floor(P.min(0) - R), 0).astype(np.int64)
        hi = np.minimum(np.ceil(P.max(0) + R), self.g.shape).astype(np.int64)
        idx = np.full(tuple(hi - lo), -1, np.int16)
        th, sr = np.zeros(idx.shape, np.float32), np.zeros(idx.shape, np.float32)
        _near(lo, hi, P, F, w, a, b, pw, idx, th, sr)
        q = np.nonzero(idx >= 0)
        k = idx[q]
        X = tuple(q[j] + lo[j] for j in range(3))
        self.g[X] = paint(t[k], th[q], self.n1[X], self.n2[X], sr[q])

        def at(v, an, r=1.0):
            i = int(np.argmin(abs(t - v)))
            h = a[i] if math.cos(an) > 0 else b[i]
            return P[i] - self.o + (F[i, 1] * math.sin(an) * w[i] + F[i, 2] * math.cos(an) * h) * r
        at.P, at.F, at.t, at.w = P - self.o, F, t, w
        return at

    def save(self, name, joint=(0, 0, 0), keep=None, spots=None):
        g = np.where(keep, self.g, 0) if keep is not None else self.g
        q = [np.nonzero(g.any(a))[0] for a in ((1, 2), (0, 2), (0, 1))]
        lo, hi = np.array([v[0] for v in q]), np.array([v[-1] + 1 for v in q])
        m = V.Model(*(int(v) for v in hi - lo + (0, 0, 1)))
        m.g[:, :, :-1] = g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        m.book = "gentle"
        mid = np.array(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2])) - self.o
        flip = np.array((1, -1, 1)) * FINE
        r = lambda v: [round(float(c), 2) for c in v]  # noqa: E731
        m.extra.update({"fine": FINE, "true_shade": True, "joint": r(np.array(joint) * flip), "pivot": r((np.array(joint) - mid) * flip)})
        if spots:
            m.extra["spots"] = [r(np.array(q[:3]) * flip) + [round(-q[3], 3), round(q[4], 3)] for q in spots]
        m.export("vx_gen_" + name, blend=False, preview=False)
        print(name, m.g.shape, flush=True)

    def grid(self):
        return np.meshgrid(*(np.arange(n) + .5 - n / 2 for n in self.g.shape), indexing="ij", sparse=True)


def tones(names, v):
    q = np.array([M[n] for n in names], np.uint16)
    return q[np.clip((np.asarray(v) * len(q)).astype(int), 0, len(q) - 1)]


# ---------------------------------------------------------------- star whale

WB = ("gn_dark", "gn_back", "gn_back2", "gn_back3")
WL = 300


def whale():
    b = Beast(330, 90, 100, 3)
    ts = [0, .015, .05, .12, .22, .34, .46, .60, .74, .86, .94, 1]

    def skin(t, th, n, f, s):
        a = np.abs(th)
        o = tones(WB, .42 + .5 * (n - .5) + .45 * (f - .5) + .10 * np.cos(th))
        edge = 1.75 + .3 * (n - .5) + .75 * np.clip((t - .5) / .25, 0, 1)
        be = a > edge
        o[be] = M["gn_pale"]
        o[be & (f < .42)] = M["gn_pale2"]
        o[be & (t < .56) & (np.abs((a * 7.2) % 1 - .5) < .16)] = M["gn_back2"]
        o[(t < .2) & (np.abs(a - (1.55 + 1.6 * np.maximum(t - .08, 0))) < .05)] = M["gn_dark"]
        return o
    at = b.loft([(150, 0, -3), (60, 0, 2), (-40, 0, 3), (-150, 0, -2)], ts, [3, 9, 15, 21, 27, 29, 27.5, 21, 13, 6.5, 4, 3], [2, 5, 8, 13, 20, 24, 23, 18, 12, 8, 6, 3], [2, 8, 13, 20, 24, 25, 22, 16, 10, 7, 5, 3], skin, n=200)
    r = np.random.default_rng(3)
    for q in (-1, 1):
        b.blob(at(.175, q * 1.7, .97), 2.6, "gn_back3")
        b.blob(at(.175, q * 1.7, 1.03), 1.9, "g_eye")
        for j in range(26):                                      # its stars, two lines down each side
            t = .22 + .70 * j / 26
            b.blob(at(t, q * (.98 + .14 * math.sin(j * .9))), 1.75 - .8 * j / 26 + (.5 if j % 4 == 0 else 0), "gn_star")
            if j % 2 and j < 20:
                b.blob(at(t, q * (.45 + .10 * math.sin(j * .7 + 1))), .95, "gn_star")
        for _ in range(9):
            b.blob(at(r.uniform(.24, .66), q * r.uniform(.15, 1.3)), r.uniform(.6, .9), "gn_star")
    for _ in range(20):                                          # the knobs on its snout
        b.blob(at(r.uniform(.03, .15), r.uniform(-1.2, 1.2)), r.uniform(.9, 1.7), "gn_back3")
    for c, a in ((.05, .5), (.09, -1.0), (.30, .7), (.37, -.4)):
        for _ in range(9):
            b.blob(at(c + r.normal(0, .02), a + r.normal(0, .14)), r.uniform(.8, 1.5), "gn_barn")
    b.blob(at(.225, 0), (4, 2.4, 2), "gn_back3")
    b.blob(at(.225, 0, 1.03), (3, 1, 2), "g_eye")
    b.loft([(-54, 0, 16), (-62, 0, 26), (-74, 0, 36)], [0, .5, 1], [2, 1.5, .8], [13, 8, 1.5], [10, 6, 1.5], lambda t, th, n, f, s: tones(WB, .3 + .5 * n), (1, 0, 0), 30)
    X, Y, Z = b.grid()
    at_x = [-45, -100]
    cuts = []
    for x in at_x:
        i = int(np.argmin(abs(at.P[:, 0] - x)))
        cuts.append((x, float(at.P[i, 2]), float(at.w[i])))
    ball = lambda c: (X - c[0]) ** 2 + Y ** 2 + (Z - c[1]) ** 2 < (c[2] * .98) ** 2  # noqa: E731
    b.save("whale_0", (0, 0, 0), (X > cuts[0][0]) | ball(cuts[0]) & (X > cuts[0][0] - 60))
    b.save("whale_1", (cuts[0][0], 0, cuts[0][1]), (X <= cuts[0][0]) & (X > cuts[1][0]) | ball(cuts[1]) | ball(cuts[0]) & (X < cuts[0][0]))
    # the last length carries the flukes
    q = Beast(200, 160, 60, 4)
    q.g[:] = 0
    k = (X <= cuts[1][0]) | ball(cuts[1])
    src = np.where(k, b.g, 0)
    i, j, z = np.nonzero(src)
    q.g[i - 165 + 100 + 100, j - 45 + 80, z - 50 + 30] = src[i, j, z]      # its joint at x = -100 comes to 0
    for s in (-1, 1):
        q.loft([(-44, 0, -2), (-54, s * 18, 0), (-66, s * 40, 2), (-84, s * 54, 4)], [0, .3, .65, 1], [9, 13, 9, 1.5], [3, 2.4, 1.7, .8], [3, 2.4, 1.7, .8],
               lambda t, th, n, f, w: np.where(np.abs(w) > .84, M["gn_pale2"], tones(WB, .42 + .5 * (n - .5) + .3 * (f - .5))).astype(np.uint16), n=70)
    q.save("whale_2", (0, 0, cuts[1][1]))
    import json
    f = os.path.join(V.OUT, "vx_gen_whale_2.json")               # its joint is told from the whale's middle
    man = json.load(open(f))
    man["joint"] = [round(at_x[1] * FINE, 2), 0.0, round(cuts[1][1] * FINE, 2)]
    json.dump(man, open(f, "w"))
    w = Beast(110, 130, 40, 5)                                    # a flipper: the left one, the right is it mirrored

    def fin(t, th, n, f, s):
        o = tones(WB, .42 + .5 * (n - .5) + .3 * (f - .5))
        o[np.abs(th) > 1.75] = M["gn_pale"]
        o[np.abs(s) > .80] = M["gn_pale2"]
        return o
    w.loft([(38, -52, 0), (32, -28, 1), (12, 12, 1), (-28, 48, -4)], [0, .15, .35, .6, .85, 1], [9, 12, 11, 8.5, 5.5, 1.5], [4.5, 4, 3, 2.3, 1.6, .7], [4.5, 4, 3, 2.3, 1.6, .7], fin, n=90)
    w.save("whale_fin", (38, -50, 0))


# ------------------------------------------------------------- garden turtle


def turtle():
    def skin(t, th, n, f, s):
        o = tones(("gt_skin", "gt_skin2"), .5 + 1.2 * (n - .5))
        o[np.abs(f - .5) < .055] = M["gt_seam"]
        o[np.abs(s) > .90] = M["gt_seam"]
        return o
    b = Beast(170, 156, 90, 5)
    X, Y, Z = b.grid()
    q = np.abs(X / 75) ** 2.3 + np.abs(Y / (67 - .12 * X)) ** 2.3
    q2 = q[:, :, 0]
    x, y = np.broadcast_to(X[:, :, 0], q2.shape), np.broadcast_to(Y[:, :, 0], q2.shape)
    cen = [(c, 0) for c in (59, 33, 3, -27, -56)] + [(c, s * d) for c, d in ((46, 31), (17, 35), (-14, 35), (-43, 30)) for s in (-1, 1)]
    cen += [(59 - 17 * i, s * (67 - .12 * (59 - 17 * i)) * max(0, 1 - abs((59 - 17 * i) / 75) ** 2.3) ** .43 * .96) for i in range(8) for s in (-1, 1)]
    D = np.sort(np.stack([np.hypot(x - u, y - v) for u, v in cen]), 0)
    seam = D[1] - D[0]
    n, f = b.n1[:, :, 40], b.n2[:, :, 40]
    H = 37 * np.clip(1 - q2, 0, 1) ** .55 + 3.5 * np.clip(seam / 11, 0, 1) + 4 * (n - .5) - 8
    base = -17 - 9 * np.clip(1 - q2, 0, 1) ** .5
    on = (q2 < 1)[:, :, None] & (Z < H[:, :, None]) & (Z > base[:, :, None])
    col = tones(("gt_rock", "gt_rock2"), .5 + 1.3 * (f - .5) + .4 * (n - .5))
    moss = (.6 * n + .4 * noise3((170, 156, 8), 20, 9)[:, :, 3] > .49) & (q2 < .84)
    col[moss] = tones(("gt_moss", "gt_moss2"), .5 + 1.5 * (f - .5))[moss]
    col[q2 > .86] = M["gt_rim"]
    col[seam < 1.8] = M["gt_dark"]
    b.g[:] = np.where(on, np.where(Z < -9, M["gt_rim"], col[:, :, None]), 0)
    h = lambda u, v: float(H[int(u + 85), int(v + 78)])  # noqa: E731
    r = np.random.default_rng(5)

    def spike(p, d, L, w):
        d = d / np.linalg.norm(d)
        b.s.bar(b.p(*p), b.p(*(p + d * L * .72)), w, ("gt_cx", "gt_cx2", "gt_cx"), r2=w * 1.15, sc=3)
        b.s.bar(b.p(*(p + d * L * .72)), b.p(*(p + d * L)), w * 1.1, "gt_cx", r2=.5)
    for u, v, k, L in ((20, 14, 7, 30), (-30, -18, 6, 25), (42, -22, 5, 18), (-10, 41, 5, 18), (-52, 13, 4, 15)):
        for i in range(k):
            d = np.array((0, 0, 1.)) + r.normal(0, .42, 3) * (i > 0)
            spike(np.array((u, v, h(u, v) - 3)) + r.normal(0, 2, 3) * (1, 1, 0) * (i > 0), d, L * (1 if i == 0 else r.uniform(.4, .8)), 2.7 if i == 0 else 1.8)
    for u, v, k in ((1, -5, 1.2), (-17, 13, 1.0), (31, 33, .85), (6, -37, .9), (-46, -8, .85), (-33, 31, .8), (52, 5, .75)):
        z = h(u, v) - 2
        b.tube([(u, v, z), (u - 2, v, z + 9 * k), (u - 7 * k, v, z + 16 * k)], [1.7 * k, 1.3 * k, 1 * k], "gt_dark", 10)
        for _ in range(8):
            b.blob(np.array((u - 7 * k, v, z + 17 * k)) + r.normal(0, 3.4, 3) * k, r.uniform(2.6, 4.4) * k, ("gt_leaf", "gt_leaf", "gt_leaf2"), sc=3)
    crust = [(u, v, h(u, v), r.uniform(0, 6), r.uniform(.8, 1.3)) for u, v in ((46, 20), (28, -8), (-4, 22), (-18, -34), (10, -20), (-44, 34), (-58, -14), (-34, -2), (36, -38), (8, 48))]
    b.save("turtle_shell", (0, 0, -10), spots=crust)
    c = Beast(30, 30, 20, 6)                                      # a crust of ore that grows on it
    for i in range(9):
        a = i * 2.4
        c.blob((math.cos(a) * 1.9 * math.sqrt(i), math.sin(a) * 1.9 * math.sqrt(i), 0), (3.4, 3.2, 4.6 - .3 * i), ("gn_barn", "gt_rock2", "gn_barn"), sc=3)
    c.blob((0, 0, 4), 1.6, "gt_cx")
    c.save("turtle_crust", (0, 0, -3))
    d = Beast(110, 60, 60, 7)                                     # head and neck
    d.loft([(-44, 0, -3), (-14, 0, 1), (6, 0, 5), (22, 0, 5), (36, 0, 0)], [0, .25, .5, .72, .9, 1], [17, 15, 18, 17, 11, 4], [13, 12, 16, 15, 9, 3], [12, 11, 13, 12, 8, 4], skin)
    d.blob((32, 0, -2), (6, 8, 6), "gt_dark", pw=2.4)
    for s in (-1, 1):
        d.blob((19, s * 14.5, 8.5), (6, 3.5, 5.5), "gt_seam")
        d.blob((20, s * 16.5, 9), (4.2, 2.6, 4), "g_eye")
        d.blob((21.5, s * 18.4, 10.6), 1.1, "gn_pale")
    d.save("turtle_head", (-40, 0, -3))
    e = Beast(120, 150, 40, 8)                                    # a front flipper, the left one
    e.loft([(16, -56, -4), (38, -22, -2), (30, 18, 2), (-10, 52, 4)], [0, .2, .45, .75, 1], [16, 20, 18, 11, 2], [6, 5, 3.6, 2.4, 1], [6, 5, 3.6, 2.4, 1], skin, n=100)
    e.save("turtle_fin", (16, -52, -4))
    e = Beast(90, 60, 30, 9)
    e.loft([(24, -18, 0), (0, 4, 0), (-28, 16, 2)], [0, .5, 1], [11, 14, 4], [5, 4, 1.4], [5, 4, 1.4], skin, n=60)
    e.save("turtle_hind", (24, -16, 0))


# --------------------------------------------------------------- leaf dragon


def dragon():
    b = Beast(230, 250, 50, 2)
    line = [(76, 85), (46, 103), (14, 99), (-10, 68), (-32, 33), (-59, 0), (-76, -37), (-64, -77), (-28, -95), (6, -85), (16, -59), (-2, -43)]
    pts = [(x, y, 6 * math.sin(i * .5)) for i, (x, y) in enumerate(line)]
    ts = [0, .05, .11, .17, .24, .34, .44, .52, .60, .75, .9, 1]

    def skin(t, th, n, f, s):
        o = tones(("gd_hide", "gd_hide2"), .42 + 1.1 * (n - .5) + .5 * (f - .5) + .15 * (np.abs(th) > 1.9))
        o[np.abs((t * 58) % 1 - .5) < .10] = M["gd_hide"]
        o[(np.abs((t * 14.5) % 1 - .5) < .10) & (t > .16)] = M["gd_band"]
        return o
    R = [7, 8, 8, 9, 12, 15.5, 15, 10, 7.5, 5.5, 3.4, 1.4]
    at = b.loft(pts, ts, R, [.9 * v for v in R], [.9 * v for v in R], skin, n=260)
    P, F, t, w = at.P, at.F, at.t, at.w
    i_ = lambda v: int(np.argmin(abs(t - v)))  # noqa: E731
    out = lambda i: -F[i, 1]  # noqa: E731                        its outer side: the line turns away from it
    for v in np.arange(.14, .97, .026):
        i = i_(v)
        for s in (-1, 1):
            b.s.bar(b.p(*(P[i] + out(i) * s * w[i] * .85)), b.p(*(P[i] + out(i) * s * (w[i] + 4.5))), 1.4, "gd_band", r2=.6)
    # the head: a long snout, a ringed eye each side
    hd = np.array((math.cos(-.36), math.sin(-.36), 0))
    hu = np.array((-hd[1], hd[0], 0))
    A = np.column_stack([hd, hu, (0, 0, 1)])
    H = lambda x, y, z=0: P[0] + hd * x + hu * y + np.array((0, 0, z))  # noqa: E731
    b.blob(H(3, 1), (16, 12.5, 10.5), ("gd_hide2", "gd_hide2", "gd_hide"), A, sc=5)
    b.tube([H(10, -1), H(26, -4), H(44, -7), H(55, -8)], [8, 4.6, 3.8, 5], ("gd_hide2", "gd_hide2", "gd_hide"), 30)
    b.blob(H(57, -8), (2, 4.4, 4), "g_eye", A)
    for s in (-1, 1):
        b.blob(H(8, 4, s * 7.5), (6, 6, 4), "gd_hide", A)
        b.blob(H(8.5, 4, s * 9.5), (4.6, 4.6, 3.4), "gd_band", A)
        b.blob(H(9, 4, s * 11.5), (2.8, 3, 2.6), "g_eye", A)
        b.blob(H(8, 5.8, s * 13.4), .9, "gd_vein")
    X, Y, Z = b.grid()
    leaves = {0: [], 1: [], 2: []}

    def leaf(part, p, d, k):
        leaves[part].append((*p, math.atan2(d[1], d[0]), k))
    for v, s, k, back in ((.13, 1, .8, .3), (.16, -1, .5, .3), (.21, 1, .65, .5), (.29, 1, 1.05, .5), (.29, -1, .9, .3), (.38, 1, .75, .7), (.41, -1, 1.15, .5), (.47, 1, 1.05, .6), (.52, -1, .65, .5), (.57, 1, .9, .6), (.65, 1, .72, .7),
                          (.72, 1, .8, .7), (.80, 1, .55, .6), (.87, 1, .5, .5)):
        i = i_(v)
        d = out(i) * s + F[i, 0] * back
        leaf(0 if v < .235 else 1 if v < .515 else 2, P[i] + out(i) * s * w[i] * .8, d, k)
    leaf(0, H(-1, 11), hu - hd * .5, .75)
    leaf(0, H(7, 11), hu + hd * .35, .5)
    leaf(0, H(8, -9), -hu - hd * .5, .6)
    T = np.zeros(b.g.shape, np.float32) + 9                       # which length a cell is of: by the nearest point of the line
    q = np.nonzero(b.g)
    c = np.stack([q[j] + .5 - b.o[j] for j in range(3)], 1)
    near = np.concatenate([np.argmin(((e[:, None] - P[None]) ** 2).sum(2), 1) for e in np.array_split(c, max(1, len(c) // 20000))])
    T[q] = t[near]
    a, z = i_(.235), i_(.515)
    ball = lambda i: (X - P[i, 0]) ** 2 + (Y - P[i, 1]) ** 2 + (Z - P[i, 2]) ** 2 < (w[i] * .9) ** 2  # noqa: E731
    b.save("dragon_0", P[a], (T <= .235) | ball(a), leaves[0])
    b.save("dragon_1", (0, 0, 0), (T > .235) & (T <= .515) | ball(a) | ball(z), leaves[1])
    b.save("dragon_2", P[z], (T > .515) & (T < 5) | ball(z), leaves[2])
    f = Beast(80, 50, 24, 4)                                      # one leaf on its stalk, along +x
    E, _ = smooth([(-34, 0, 0), (-12, 2, 0), (10, -1, 1), (34, 2, -3)], 1, 60)
    f.tube([(-34, 0, 0), (-22, 1.4, 0), (-10, 2, 0)], [1.7, 1.4, 1.1], "gd_hide2", 14)
    for i in range(14, 60):
        u = (i - 14) / 45
        tn = E[min(i + 1, 59)] - E[i - 1]
        tn /= np.linalg.norm(tn)
        sv = np.array((-tn[1], tn[0], 0))
        for s in (-1, 1):
            lob = .55 + .45 * abs(math.sin(u * 7.5 + s * .6))
            v = 15 * math.sin(math.pi * min(1, u * .86 + .12)) ** .75 * lob
            e = E[i] + (sv * s * .86 + tn * .45) * v - np.array((0, 0, v * .2))
            m = E[i] * .4 + e * .6
            f.s.bar(f.p(*E[i]), f.p(*m), 1.0, "gd_leaf")
            f.s.bar(f.p(*m), f.p(*e), .9, "gd_leaf2", r2=.8)
        f.s.bar(f.p(*(E[i - 1] + (0, 0, 1.1))), f.p(*(E[i] + (0, 0, 1.1))), .75, "gd_vein")
    f.save("dragon_leaf", (-34, 0, 0))


# -------------------------------------------------------- painted cuttlefish


def cuttle():
    b = Beast(230, 90, 60, 9)

    def skin(t, th, n, f, s, x0=0.0, x1=0.0):
        u = x0 + (x1 - x0) * t
        q = np.sin((u + 6 * np.sin(s * 3) + 26 * (n - .5)) / 4.6)
        o = tones(("gc_dark", "gc_mid", "gc_tan"), .52 + .42 * np.clip(q * 2.2, -1, 1) + .35 * (f - .5))
        o[np.abs(th) > 2.3] = M["gc_tan"]
        return o
    part = lambda a, z: (lambda t, th, n, f, s: skin(t, th, n, f, s, a, z))  # noqa: E731
    at = b.loft([(-92, 0, -2), (-55, 0, 2), (-10, 0, 3), (26, 0, 2), (40, 0, 1)], [0, .06, .2, .42, .65, .85, 1], [3, 12, 26, 35, 36, 30, 25], [2, 8, 16, 22, 23, 20, 16], [2, 6, 11, 14, 14, 13, 11], part(-92, 40), n=160, pw=2.2)
    b.loft([(35, 0, 0), (49, 0, 1), (63, 0, 0), (74, 0, -2)], [0, .2, .5, .8, 1], [18, 21, 24, 19, 14], [13, 15, 16, 13, 9], [10, 12, 13, 11, 8], part(35, 74), n=60)
    for s in (-1, 1):
        n = np.array((.1, s * .8, .6))
        n /= np.linalg.norm(n)
        x = np.array((1., 0, 0)) - n * n[0]
        x /= np.linalg.norm(x)
        A = np.column_stack([x, np.cross(n, x), n])
        o = np.array((56., s * 18.5, 6.5))
        b.blob(o, (9.5, 6.5, 5.5), "gc_dark", A)
        b.blob(o + n * 2.4, (6.8, 4.4, 4.4), "gt_leaf", A)
        v = np.cross(n, x)
        b.tube([o + n * 6.4 + x * p + v * q for p, q in ((-4.6, 1.2), (-2.5, -1.2), (0, .8), (2.5, -1.2), (4.6, 1.2))], 1.15, "g_eye", 30)
    r = np.random.default_rng(9)
    for i, (y, z) in enumerate(((-14, 2), (-9, 6), (-3.4, 8), (3.4, 8), (9, 6), (14, 2), (-8, -5), (8, -5))):
        k, sw, L = y / 14, r.uniform(-3, 3), 26 + 9 * (i % 2)
        b.loft([(68, y * .85, z), (82, y * 1.1, z * .8 - 1), (74 + L * .75, y * 1.15 + sw, z * .4 - 5), (74 + L, y * 1.6 + sw + 2 * k, -9), (72 + L, y * 2 + sw + 3 * k, -13)], [0, .3, .7, 1], [5.4, 5, 3, .8], [4.4, 4, 2.6, .8], [4.4, 4, 2.6, .8], part(68, 74 + L), n=70)
    spots = []
    N = 13
    for s in (-1, 1):                                             # where the flaps of its skirt hang
        for i in range(N):
            v = .05 + .88 * i / (N - 1)
            j = int(np.argmin(abs(at.t - v)))
            p = at.P[j] + np.array((0, s * at.w[j] * .86, -1))
            lean = math.atan2(s, -.9 + 1.0 * v) if v < .25 else math.atan2(s, -.12)
            spots.append((*p, lean, .62 + .42 * math.sin(math.pi * min(1, v * .9 + .09)) ** .6))
    X, Y, Z = b.grid()
    j = int(np.argmin(abs(at.P[:, 0] - 34)))
    b.save("cuttle_0", (34, 0, 0), (X > 34) | ((X - 34) ** 2 + Y ** 2 + Z ** 2 < (at.w[j] * .8) ** 2))
    b.save("cuttle_1", (0, 0, 0), X <= 36, spots)
    f = Beast(50, 40, 16, 3)                                      # one flap, reaching out along +x
    X, Y, Z = f.grid()
    far = 17 - .10 * Y ** 2
    on = (np.abs(Z) < 1.3) & (X > -20) & (X < far) & (np.abs(Y) < 11.5 - .06 * (X + 20))
    f.g[np.broadcast_to(on, f.g.shape)] = M["gc_mid"]
    f.g[np.broadcast_to(on & (np.abs((X + 20) % 9 - 4.5) < 1.6), f.g.shape)] = M["gc_dark"]
    f.g[np.broadcast_to(on & (X > far - 3), f.g.shape)] = M["gc_rim"]
    f.save("cuttle_flap", (-19, 0, 0))


ALL = {"whale": whale, "turtle": turtle, "dragon": dragon, "cuttle": cuttle}


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    V.write_palette()
    for n, make in ALL.items():
        if not want or n in want:
            make()


if __name__ == "__main__":
    main()
