"""The giant stag of the glow meadow, in parts for the game to pose (godot/src/planets/giants/stag_body.gd).

    trunk_r _m _f   its body in three lengths, back to front; `_l`: its spots burning
    neck, head      the elk's ruff hangs from the neck
    beam, palm      one antler, its left: the short beam with the brow points, and the broad palm; `_1` waking, `_2` burning
    arm, cannon     a foreleg; thigh, shank, hock a hind leg; hoof all four

Everything is in its own directions: x forward, y to its left, z up, U cells to the
shoulder. A right-hand part is its left one turned over by the game. The palm lies flat
(x outward, y up its face, z forward) to keep its sheet under 16384 pixels.
Colours are a book of their own (voxlib.py BOOKS "stag"). Needs numba, as scene3d.py does.

    python3 art/voxel/pipeline/giant_stag.py [part ...]
"""
import math
import sys

import numba as nb
import numpy as np

import voxlib as V
from scene3d import _bar, _blob, _h, aim, smooth, vn

U = 220.0
FINE = 0.5
BOOK = "stag"
NO = {n: V.BOOK0 + i for i, (n, *_r) in enumerate(V.BOOKS[BOOK])}
COAT = np.array([NO["st_c%d" % i] for i in range(10)], np.uint8)
BONE = np.array([NO["st_b%d" % i] for i in range(6)], np.uint8)
GLOW = np.array([NO["st_g%d" % i] for i in range(10)], np.uint8)


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


@nb.njit(cache=True, parallel=True)
def _sculpt(g, pr, col, seed, sc):
    """Round cones melted together. A row: a, b, ra, rb, across (unit), how flat across, tone a, tone b, melt."""
    n = len(pr)
    for x in nb.prange(g.shape[0]):
        for y in range(g.shape[1]):
            for z in range(g.shape[2]):
                s = w = tn = 0.0
                for i in range(n):
                    p = pr[i]
                    vx, vy, vz = p[3] - p[0], p[4] - p[1], p[5] - p[2]
                    dx, dy, dz = x + .5 - p[0], y + .5 - p[1], z + .5 - p[2]
                    t = min(1.0, max(0.0, (dx * vx + dy * vy + dz * vz) / max(vx * vx + vy * vy + vz * vz, 1e-6)))
                    ex, ey, ez = dx - t * vx, dy - t * vy, dz - t * vz
                    q = (ex * p[8] + ey * p[9] + ez * p[10]) * (p[11] - 1)
                    ex, ey, ez = ex + q * p[8], ey + q * p[9], ez + q * p[10]
                    d = math.sqrt(ex * ex + ey * ey + ez * ez) - (p[6] + (p[7] - p[6]) * t)
                    if d > 60:
                        continue
                    s += math.exp(-d / p[14])
                    e = math.exp(-abs(d) / 6.0)
                    w += e
                    tn += e * (p[12] + (p[13] - p[12]) * t)
                if s < 1.0:
                    continue
                q = tn / max(w, 1e-9) + (vn(x / sc, y / sc, z / (sc * 1.6), seed) - .5) * .17 + (_h(x, y, z, seed + 4) - .5) * .10
                g[x, y, z] = col[min(len(col) - 1, max(0, int(q * len(col))))]


@nb.njit(cache=True)
def _horn(G, P, R, T, N, W, tt, k, tw, deep, lit, hot, old, seed):
    """A length of antler: gutters along it with the light down in them, bone on the ridges, burning through at the points."""
    for i in range(len(P)):
        r = R[i] * 1.2 + 1
        t = tt[i]
        for x in range(max(0, int(P[i, 0] - r)), min(G.shape[0], int(P[i, 0] + r) + 2)):
            for y in range(max(0, int(P[i, 1] - r)), min(G.shape[1], int(P[i, 1] + r) + 2)):
                for z in range(max(0, int(P[i, 2] - r)), min(G.shape[2], int(P[i, 2] + r) + 2)):
                    a, b, c = x + .5 - P[i, 0], y + .5 - P[i, 1], z + .5 - P[i, 2]
                    if abs(a * T[i, 0] + b * T[i, 1] + c * T[i, 2]) > 1.1:
                        continue
                    v = a * N[i, 0] + b * N[i, 1] + c * N[i, 2]
                    w = a * W[i, 0] + b * W[i, 1] + c * W[i, 2]
                    n = vn(x / 7., y / 7., z / 7., seed)
                    f = math.cos(k * math.atan2(w, v) + tw * i + (n - .5) * 1.6)
                    if math.sqrt(v * v + w * w) > max(R[i] * (1 + deep * f * min(1., R[i] / 4)), .75):
                        continue
                    gut = max(0., -f + .15) / 1.15
                    e1 = min(1., max(0., (t - .02) / .30))
                    e2 = min(1., max(0., (t - .42) / .58))
                    e2 = e2 * e2 * (3 - 2 * e2)
                    g = e1 * (.12 + .62 * gut) + e2 * (.62 + .2 * gut) + (n - .5) * .10
                    if lit == 1:
                        g *= .62
                    elif lit == 0:
                        g = max(0., t - .74) * 1.4 * (.4 + gut)
                    if g > .17:
                        G[x, y, z] = hot[min(len(hot) - 1, int(g * (len(hot) - 1) + .5))]
                    else:
                        G[x, y, z] = old[min(len(old) - 1, max(0, int((.56 + .30 * f + (n - .5) * .5 - (.30 if t < .08 else 0)) * len(old))))]


class Part:
    """A model being built in a part's own space: lo and hi are its corners, in shoulder heights."""

    def __init__(s, lo, hi):
        s.lo = np.floor(np.array(lo) * U)
        n = (np.ceil(np.array(hi) * U) - s.lo).astype(int)
        n[:2] += n[:2] % 2
        s.g = np.zeros(tuple(n), np.uint8)
        s.pr = []
        s.rng = np.random.default_rng(5)

    def p(s, q):
        return np.asarray(q, float) * U - s.lo

    def c(s, a, b, ra, rb, ta=.3, tb=None, flat=1.0, melt=5.0):
        s.pr.append([*s.p(a), *s.p(b), ra * U, rb * U, 0, 1, 0, flat, ta, ta if tb is None else tb, melt])

    def melt(s):
        _sculpt(s.g, np.array(s.pr, float), COAT, 3, 13.0)

    def bar(s, a, b, r, m, r2=None):
        _bar(s.g, np.asarray(a, float), np.asarray(b, float), float(r), float(r if r2 is None else r2), np.array(m, s.g.dtype), 4.0, 3, 0.0, 0, 1.0)

    def blob(s, c, r, m, A=None, pw=2.0, mode=0):
        A = np.eye(3) if A is None else np.ascontiguousarray(np.asarray(A, float).T)
        _blob(s.g, np.asarray(c, float), A, np.asarray(r, float) * np.ones(3), pw, np.array(m, s.g.dtype), 6.0, 3, 0.0, mode, np.array((-9, 9, -9, 9, -9, 9), float))

    def tube(s, pts, rs, m, n=12):
        P, R = smooth(pts, rs, n)
        for i in range(n - 1):
            s.bar(P[i], P[i + 1], R[i], m, R[i + 1])

    def march(s, c, d, far):
        """In from outside along d to the hide."""
        for v in np.arange(far, 0, -.005):
            q = s.p(np.asarray(c) + np.asarray(d) * v)
            i = tuple(q.astype(int))
            if min(i) >= 0 and all(a < b for a, b in zip(i, s.g.shape)) and s.g[i]:
                return q

    def fur(s, H):
        """Locks laid over the hide: (place, way, length, thickness, tone)."""
        n = len(COAT)
        tones = [[COAT[int(np.clip((t + q) * n, 0, n - 1))] for q in (0, .07, -.07)] for *_x, t in H]
        for (q, _d, _l, _r, _t), m in zip(H, tones):
            s.blob(q, 6, m, mode=2)
        for (q, d, L, r, _t), m in zip(H, tones):
            a = q - unit(d) * 2
            b = a + d * L * .55
            s.tube([a, b, b + unit(d + np.array((0, 0, -.5))) * L * .45], [r, r * .8, .5], m, 7)

    def horn(s, pts, rs, t0, t1, lit, k=5, tw=.012, deep=.17):
        L = [s.p(p) for p in pts]
        n = int(sum(np.linalg.norm(b - a) for a, b in zip(L, L[1:])) / .7) + 8
        P, R = smooth(L, np.array(rs) * U, n)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None]
        N = np.zeros_like(T)
        v = unit(np.cross(T[0], (.3, .5, .8)))
        for i in range(n):
            v = unit(v - T[i] * (v @ T[i]))
            N[i] = v
        _horn(s.g, P, R, T, N, np.cross(T, N), np.linspace(t0, t1, n), k, tw, deep, lit, GLOW, BONE, 3)

    def export(s, name):
        m = V.Model(*s.g.shape)
        m.g[:] = s.g
        m.book, m.soft = BOOK, False
        m.extra["fine"] = FINE
        m.export("vx_gb_stag_" + name, blend=False, preview=False)
        a = s.lo * FINE
        b = (s.lo + s.g.shape) * FINE
        wide = (s.g.shape[0] + 2) * (s.g.shape[2] + 1)
        print("%-10s %s sheet %d  middle and foot at (%.1f, %.1f, %.1f)" % (name, s.g.shape, wide, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, a[2]), flush=True)
        assert wide <= 16384, name


def spine(x):
    """Its back: how high at x, along it."""
    return float(np.interp(x, (-.56, -.44, -.2, .05, .28, .4), (.88, .965, .93, .945, 1.02, .96)))


def trunk(lit):
    s = Part((-.62, -.26, .42), (.50, .26, 1.13))
    h, f = spine, 1.42
    s.c((.26, 0, h(.28) - .215), (.02, 0, h(.02) - .20), .200, .184, .36, .33, f, 9)          # the barrel of the ribs
    s.c((.02, 0, h(.02) - .195), (-.24, 0, h(-.24) - .155), .182, .143, .33, .33, f, 9)       # loin, the belly tucked up behind
    s.c((-.24, 0, h(-.24) - .165), (-.40, 0, h(-.40) - .165), .16, .16, .33, .36, 1.3, 9)     # croup
    s.c((.30, 0, h(.28) - .055), (-.44, 0, h(-.44) - .045), .05, .042, -.02, .0, 1.3, 9)      # spine, darker
    s.c((.24, 0, h(.28) - .37), (.06, 0, h(.06) - .345), .075, .07, .66, .66, 1.1, 8)         # brisket and pale belly
    s.c((.06, 0, h(.06) - .345), (-.22, 0, h(-.22) - .26), .07, .06, .66, .74, 1.1, 8)
    s.c((.38, 0, h(.38) - .25), (.36, 0, h(.36) - .33), .115, .09, .30, .34, 1.0, 8)          # chest
    s.c((.28, 0, h(.28) - .085), (.10, 0, h(.10) - .09), .095, .07, .06, .1, 1.35, 9)         # the moose's weight over the shoulders
    for g in (-1, 1):
        s.c((.27, g * .10, h(.27) - .13), (.37, g * .125, h(.37) - .32), .095, .092, .36, .38, 1.8, 7)      # shoulder blade
        s.c((.37, g * .125, .68), (.275, g * .135, .575), .078, .062, .36, .32, 1.2, 6)                   # and down to the elbow
        s.c((-.36, g * .085, h(-.36) - .13), (-.33, g * .11, h(-.36) - .29), .135, .115, .36, .40, 1.6, 7)  # haunch
        s.c((-.47, g * .062, h(-.46) - .13), (-.47, g * .07, h(-.46) - .22), .068, .062, .95, .98, 1.0, 5)  # pale rump
    t = [(-.505, 0, h(-.5) - .075), (-.575, 0, h(-.5) - .11), (-.60, 0, h(-.5) - .23)]
    s.c(t[0], t[1], .034, .036, .1, .1, 1, 4)
    s.c(t[1], t[2], .038, .018, .1, .9, 1, 4)
    s.melt()
    R = s.rng
    H = []
    for x in np.linspace(-.06, .44, 560):                    # longer hair lying back along the withers
        x += R.normal(0, .01)
        a = math.radians(R.uniform(-24, 24) * (.55 + .9 * (x + .06)))
        q = s.march((x, 0, spine(x) - .2), (0, math.sin(a), math.cos(a)), .3)
        if q is not None:
            H.append((q, unit((-1, math.sin(a) * .35, -.10 - .3 * abs(math.sin(a)))), U * .08 * (.6 + .5 * R.random()), 3.3, .24 + R.normal(0, .06)))
    s.fur(H)
    # spots as a fallow fawn's: large along the back, small and close lower down, never in rows
    R = np.random.default_rng(12)
    for g in (-1, 1):
        got = []
        for _ in range(2600):
            x, th = R.uniform(-.47, .33), R.uniform(9, 104)
            r = np.interp(th, (9, 60, 104), (7.6, 5.6, 2.8)) * R.uniform(.72, 1.2)
            if th > 80 and not -.42 < x < .28:
                continue
            a = math.radians(th)
            q = s.march((x, 0, spine(x) - .20), (0, g * math.sin(a), math.cos(a)), .34)
            if q is None or any(np.linalg.norm(q - p) < (r + e) * 1.55 + 4.5 for p, e in got):
                continue
            got.append((q, r))
            spot(s.g, q, r * (1 if lit else .8), 1.0 if lit else .52)
    out = []
    n = s.g.shape[0]
    for k, name in enumerate(("r", "m", "f")):
        a, b = max(0, n * k // 3 - 5), min(n, n * (k + 1) // 3 + 5)
        b -= (b - a) % 2
        q = Part((0, 0, 0), (.01, .01, .01))
        q.g, q.lo = s.g[a:b].copy(), s.lo + np.array((a, 0, 0))
        out.append(("trunk_" + name + ("_l" if lit else ""), q))
    return out


def spot(G, q, R, most):
    """One spot, burning in the middle and dying away into the hide."""
    r = int(R * 1.9) + 2
    lo = np.maximum(q.astype(int) - r, 0)
    hi = np.minimum(q.astype(int) + r + 1, G.shape)
    for x in range(lo[0], hi[0]):
        for y in range(lo[1], hi[1]):
            for z in range(lo[2], hi[2]):
                old = G[x, y, z]
                if not old:
                    continue
                a, b, c = x + .5 - q[0], y + .5 - q[1], z + .5 - q[2]
                d = math.sqrt((a / 1.25) ** 2 + b * b + c * c) / R + (vn(x / 4., y / 4., z / 4., 5) - .5) * .5
                g = min(1.32 - d * 1.05, 1.0) * most
                if g > .10:
                    m = GLOW[min(9, int(g * 9.99))]
                    if not (GLOW[0] <= old <= GLOW[9] and old > m):
                        G[x, y, z] = m


NECK = .56                                                  # from its root to behind the skull


def neck():
    """Along x, its back up; the ruff hangs under and behind."""
    s = Part((-.17, -.17, -.29), (.60, .17, .15))
    s.c((0, 0, 0), (.27, 0, -.01), .150, .100, .24, .2, 1.25, 8)
    s.c((.27, 0, -.01), (NECK, 0, 0), .100, .072, .2, .2, 1.2, 7)
    s.c((-.03, 0, -.115), (.25, 0, -.062), .115, .078, .30, .36, 1.1, 8)
    s.c((.25, 0, -.062), (NECK - .02, 0, -.03), .078, .052, .36, .38, 1.1, 7)
    s.melt()
    R, H = s.rng, []
    for i in range(1050):
        x = NECK * (.93 - .98 * i / 1050)
        a = R.uniform(-1.9, 1.9)
        o = np.array((0, math.sin(a), -math.cos(a)))
        q = s.march((x, 0, -.03), o, .22)
        if q is None:
            continue
        k = 1 - x / NECK
        H.append((q, unit(np.array((-1, 0, -.30)) + o * .16), U * .115 * (.6 + .5 * R.random()) * (.55 + .6 * k) * (1.2 if math.cos(a) > .3 else .75), 3.3, .30 + .36 * max(math.cos(a), 0) * k + R.normal(0, .06)))
    s.fur(H)
    return s


def head():
    """x down its face, z out of its brow; its root is behind the skull."""
    s = Part((-.12, -.24, -.14), (.40, .24, .12))
    s.c((0, 0, -.01), (.10, 0, -.012), .070, .066, .2, .2, 1.05, 4)
    s.c((.08, 0, -.018), (.29, 0, -.042), .060, .041, .18, .12, 1.12, 4)
    s.c((.25, 0, -.045), (.325, 0, -.056), .043, .043, .1, .05, .95, 4)                # a little of the moose's heavy muzzle
    s.c((.05, 0, -.070), (.28, 0, -.078), .048, .024, .36, .55, 1.2, 4)
    for g in (-1, 1):
        s.c((.055, g * .038, .024), (.12, g * .042, .012), .022, .017, .1, .13, 1, 3)
        s.c((.05, g * .036, -.045), (.09, g * .034, -.05), .037, .028, .27, .27, 1, 4)
    s.melt()
    dark, eye = [NO["st_nose"]] * 3, [NO["st_eye"]] * 3
    s.blob(s.p((.358, 0, -.048)), (4.5, 7.6, 6.2), dark, pw=2.4)
    F, N = np.array((1., 0, 0)), np.array((0, 0, 1.))
    for g in (-1, 1):
        s.blob(s.p((.366, g * .025, -.044)), (3, 2.4, 1.8), eye)
        s.tube([s.p((.350, g * .030, -.082)), s.p((.29, g * .038, -.076)), s.p((.24, g * .038, -.068))], 1.1 * np.ones(3), dark)
        e = s.p((.105, g * .059, .004))
        s.blob(e, (6.4, 3.8, 5.0), eye)
        s.blob(e + np.array((1.4, g * 3.2, 2.2)), 1.3, [NO["st_glint"]] * 3)
        er = unit((-.45, g * .9, .12))
        r0, L = s.p((-.012, g * .058, .0)), .165 * U
        A = np.column_stack([er, unit(np.cross(N, er)), N])
        for t in np.linspace(0, 1, 26):
            wd = 9.5 * math.sin(math.pi * min(1, .16 + t * .84)) ** .8 + .6
            c = r0 + er * L * t + N * 4 * math.sin(t * 2.4)
            s.blob(c, (3, wd, 3.2), COAT[[2, 3, 2]], A)
            if .12 < t < .86:
                s.blob(c + unit(F * .8 - N * .1) * 2.2, (2.4, wd * .55, 2.6), [NO["st_ear"]] * 3, A)
    return s


def beam(lit):
    """The antler's foot, in the head's own space, on its left."""
    s = Part((-.13, .0, -.0), (.37, .40, .32))
    s.blob(s.p((-.005, .04, .055)), (4.5, 10, 10), BONE[[1, 2, 0]], aim((-.2, .5, .8)))
    s.horn([(0, .038, .04), (-.045, .13, .10), (-.06, .24, .145), (-.055, .33, .185)], [.050, .046, .046, .052], 0, .42, lit, 7)
    s.horn([(-.02, .07, .075), (.09, .115, .075), (.21, .145, .12), (.30, .13, .225)], [.030, .027, .020, .003], .08, 1, lit, 4)
    s.horn([(-.04, .13, .12), (.06, .20, .14), (.17, .255, .20), (.235, .255, .31)], [.028, .024, .017, .003], .16, 1, lit, 4)
    s.horn([(.05, .20, .14), (.12, .27, .15), (.19, .33, .20), (.215, .345, .28)], [.022, .019, .014, .003], .26, 1, lit, 4)
    return s


PALM = dict(at=(.29, .165), th=(-.42, 1.92), points=11)


def palm(lit):
    """A moose's palm: one broad sheet, hollow to the front, with short strong points all along its edge.
    Made lying flat: x outward from the head, y up its face, z forward."""
    s = Part((.20, -.23, -.11), (1.115, 1.005, .165))
    c0 = np.array(PALM["at"])
    a0, a1 = PALM["th"]
    n = PALM["points"]
    TH = np.linspace(a0, a1, n)
    lean = .62                                                      # it is longest this way: out and up
    web = lambda th: .60 * (1 - .40 * abs((th - lean) / 1.32) ** 2.3)     # noqa: E731
    long = lambda i: (.155 if i % 2 == 0 else .115) * (1 - .25 * abs((TH[i] - lean) / 1.32))     # noqa: E731

    def at(th, r):
        """The hollow face: how far out, up and forward."""
        return np.array((c0[0] + math.cos(th) * r, c0[1] + math.sin(th) * r, -.055 + .30 * r * r + .035 * math.sin(th * 2.2) * r))
    na, nr = 760, 250
    for i in range(na):
        th = a0 + (a1 - a0) * i / (na - 1)
        j = (th - a0) / (a1 - a0) * (n - 1)
        near = abs(j - round(j))
        e = web(th) * (1 - .115 * math.sin(math.pi * near) ** 1.3)
        for u in np.linspace(.01, 1, nr):
            v = vn(i / 26., u * 9, 3., 2)
            w = near * u * e * U * (a1 - a0) / (n - 1)
            # ribs run in to where the palm leaves the beam, two and two together
            j2 = j / 2
            deepr = max(0, 1 - abs(j2 - round(j2)) * 2 * u * e * U * (a1 - a0) / (n - 1) / 6.5)
            rib = max(max(0, 1 - w / 5.0) * min(1, max(0, (u - .34) / .25)), deepr * (1 - .35 * u))
            y2 = (u * 8.5 + w * .045 + v * .5) % 1
            fine = max(0, 1 - min(y2, 1 - y2) * 6.5) * (1 - rib) * min(1, u * 1.6)
            edge = max(0, (u - .90) / .10)
            p = s.p(at(th, e * u))
            q = (.12 + .60 * rib * (.55 + .45 * u) + .24 * fine + .34 * edge + .12 * (u - .4) + (v - .5) * .18) * min(1, .25 + u * 2.2)
            if lit == 2:
                m = GLOW[int(np.clip(q, 0, .999) * 10)]
            elif lit == 1 and q > .42:
                m = GLOW[int(np.clip(q * .62, 0, .999) * 10)]
            else:
                m = BONE[int(np.clip(.80 - .50 * rib - .30 * fine + (v - .5) * .45 - .12 * edge, 0, .99) * 6)]
            r = 2.1 + 2.6 * rib * (1.25 - .5 * u) + 1.2 * edge + 2.6 * max(0, .25 - u) * 4
            lo = np.maximum(np.floor(p - r).astype(int), 0)
            hi = np.ceil(p + r).astype(int) + 1
            gx, gy, gz = np.ogrid[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
            box = s.g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
            on = (gx + .5 - p[0]) ** 2 + (gy + .5 - p[1]) ** 2 + (gz + .5 - p[2]) ** 2 <= r * r
            box[on[:box.shape[0], :box.shape[1], :box.shape[2]]] = m
    for i, th in enumerate(TH):
        r0, L = web(th), long(i)
        turn = .10 if th > lean else -.05                             # they bend up, away from the middle
        s.horn([at(th, r0 * .80), at(th, r0 * .98), at(th + turn * .3, r0 + L * .55) + (0, .006, .010), at(th + turn, r0 + L) + (0, .025, .035)],
               [.016, .027, .019, .003], .10, 1, lit, 3)
    return s


def leg(L, rs, tones, back=.0, extra=None):
    """A bone of a leg: z up from its lower joint to its upper one, L long."""
    top, bot = rs[0], rs[-1]
    w = max(rs) + .03
    s = Part((-w - max(0, back), -w, -bot - .02), (w + max(0, -back), w, L + top + .02))
    n = len(rs) - 1
    for i in range(n):
        a, b = 1 - i / n, 1 - (i + 1) / n
        s.c((-back * math.sin(math.pi * a), 0, L * a), (-back * math.sin(math.pi * b), 0, L * b), rs[i], rs[i + 1], tones[i], tones[i + 1], 1.1, 3.5)
    if extra:
        extra(s)
    s.melt()
    return s


ARM, CANNON, THIGH, SHANK, HOCK, PASTERN = .27, .21, .235, .325, .247, .05


def hoof():
    """From the fetlock down, toes forward: two of them, and two dew claws."""
    s = Part((-.07, -.075, -.085), (.13, .075, .04))
    s.c((0, 0, 0), (.030, 0, -.045), .030, .028, .10, .10, 1.0, 3)
    s.melt()
    m = [NO["st_hoof"], NO["st_hoof2"], NO["st_hoof"]]
    for g in (-1, 1):
        a = s.p((.030, g * .020, -.042))
        s.bar(a, a + (9, g * 2.0, -4), 7.4, m, 5.4)
        s.bar(a + (8, g * 2, -5), a + (16, g * 2.6, -6), 5.2, m, 2.6)
        b = s.p((-.028, g * .02, -.018))
        s.bar(b, b - (1, 0, 5), 2.6, m, 1.4)
    s.g[:, :, :2] = 0
    return s


PARTS = {
    "trunk": lambda: trunk(False), "trunk_l": lambda: trunk(True), "neck": neck, "head": head,
    "beam": lambda: beam(0), "beam_1": lambda: beam(1), "beam_2": lambda: beam(2),
    "palm": lambda: palm(0), "palm_1": lambda: palm(1), "palm_2": lambda: palm(2),
    "arm": lambda: leg(ARM, [.062, .050, .034, .031], [.34, .30, .22, .18]),
    "cannon": lambda: leg(CANNON, [.034, .021, .020, .029], [.18, .13, .11, .10]),
    "thigh": lambda: leg(THIGH, [.115, .112, .082], [.36, .37, .34]),
    "shank": lambda: leg(SHANK, [.082, .068, .044, .031], [.34, .32, .26, .19], .012),
    "hock": lambda: leg(HOCK, [.035, .024, .022, .030], [.18, .13, .11, .10], extra=lambda s: s.c((-.024, 0, HOCK + .012), (-.012, 0, HOCK - .05), .017, .012, .16, .14, 1, 3)),
    "hoof": hoof,
}

if __name__ == "__main__":
    for n in sys.argv[1:] or PARTS:
        q = PARTS[n]()
        for name, part in q if isinstance(q, list) else [(n, q)]:
            part.export(name)
