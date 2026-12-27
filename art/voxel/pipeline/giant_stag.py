"""The giant stag of the glow meadow, in parts for the game to pose (godot/src/planets/giants/stag_body.gd).

    trunk_r _m _f   its body in three lengths, back to front
    neck, head      the elk's ruff hangs from the neck
    horn_in, _out   one antler, its left, in two lengths: the beam with the tines by its face, and the palm
    arm, cannon     a foreleg; thigh, shank, hock a hind leg; hoof all four

Everything is in its own directions: x forward, y to its left, z up, U cells to the
shoulder. A right-hand part is its left one turned over by the game. The antler lies flat
(x outward, y up its face, z forward) to keep its sheets under 16384 pixels. "root" in a
part's manifest is where that space begins, as put_limb() wants it. Colours are a book of
their own (voxlib.py BOOKS "stag"); the game turns its light up and down there: g the
antlers', p the spots'. Needs numba, as scene3d.py does.

    python3 art/voxel/pipeline/giant_stag.py [part ...]
"""
import math
import sys

import numba as nb
import numpy as np

import voxlib as V
from scene3d import _bar, _blob, _h, aim, smooth, vn

U = 220.0
CELL = 0.5                                                  # what it is sculpted in, of a voxel
B = 2                                                       # and how many of those make a block of it
FINE = CELL * B
BOOK = "stag"
NO = {n: V.BOOK0 + i for i, (n, *_r) in enumerate(V.BOOKS[BOOK])}
COAT, CLOUD, BONE, GLOW, SPOT = (np.array([NO["st_%s%d" % (c, i)] for i in range(n)], np.uint8) for c, n in (("c", 9), ("v", 4), ("b", 5), ("g", 7), ("p", 4)))
ROSE, STAR, EYE = NO["st_rose"], NO["st_star"], NO["st_eye"]


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


@nb.njit(cache=True, parallel=True)
def _sculpt(g, pr, col, seed, sc, cloud, rose, star, ox, oy, oz):
    """Round cones melted together, coloured like a night with bluebell clouds in it. A row: a, b, ra, rb, across (unit), how flat across, tone a, tone b, melt."""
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
                X, Y, Z = x + ox + 900, y + oy + 900, z + oz + 900
                w1 = vn(X / 44., Y / 44., Z / 44., 25) - .5
                far = vn(X / 58. + w1, Y / 58., Z / 58. - w1, 11) + .22 * (vn(X / 15., Y / 15., Z / 15., 12) - .5) + .10 * (_h(x, y, z, 6) - .5)
                if _h(int(X) // 2, int(Y) // 2, int(Z) // 2, 31) > .9975:
                    g[x, y, z] = star
                elif far > .80 and q > .1:
                    g[x, y, z] = rose
                elif far > .57:
                    g[x, y, z] = cloud[min(len(cloud) - 1, max(0, int(q * 1.5 * len(cloud))))]
                else:
                    g[x, y, z] = col[min(len(col) - 1, max(0, int(q * len(col))))]


@nb.njit(cache=True)
def _horn(G, P, R, T, N, W, tt, k, tw, deep, hot, old, seed):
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
                    if g > .17:
                        G[x, y, z] = hot[min(len(hot) - 1, int(g * (len(hot) - 1) + .5))]
                    else:
                        G[x, y, z] = old[min(len(old) - 1, max(0, int((.56 + .30 * f + (n - .5) * .5 - (.30 if t < .08 else 0)) * len(old))))]


@nb.njit(cache=True)
def _blocks(g, B, coat, cloud, bone, glow):
    X, Y, Z = g.shape[0] // B, g.shape[1] // B, g.shape[2] // B
    o = np.zeros((X, Y, Z), np.uint8)
    for x in range(X):
        for y in range(Y):
            for z in range(Z):
                c = g[B * x:B * x + B, B * y:B * y + B, B * z:B * z + B].copy().ravel()
                if 2 * np.count_nonzero(c) < B ** 3:
                    continue
                best = 0
                for a in c:
                    k = np.count_nonzero(c == a)
                    if a and k > best:
                        best, o[x, y, z] = k, a
    q = o.copy()
    for x in range(X):
        for y in range(Y):
            for z in range(Z):
                m = o[x, y, z]
                for row, by in ((coat, 1.0), (cloud, .6), (bone, .8), (glow, .55)):
                    if not (m and row[0] <= m <= row[-1]):
                        continue
                    full = 0                                 # how much of what is round it is filled: about half on a flat face
                    for a in range(-1, 2):
                        for b in range(-1, 2):
                            for c in range(-1, 2):
                                u, v, w = x + a, y + b, z + c
                                full += 0 <= u < X and 0 <= v < Y and 0 <= w < Z and o[u, v, w] > 0
                    k = by * ((17.5 - full) * .62 + (_h(x, y, z, 77) - .5) * 1.5)
                    q[x, y, z] = min(max(int(math.floor(int(m) - int(row[0]) + k + .5)), 0), len(row) - 1) + row[0]
    return q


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
        _sculpt(s.g, np.array(s.pr, float), COAT, 3, 13.0, CLOUD, ROSE, STAR, *(float(v) for v in s.lo))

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

    def horn(s, pts, rs, t0, t1, k=5, tw=.012, deep=.17):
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
        _horn(s.g, P, R, T, N, np.cross(T, N), np.linspace(t0, t1, n), k, tw, deep, GLOW, BONE, 3)

    def block(s):
        """B cells to a block, each the colour there is most of in it.
        The game lights a limb as if it were round, so the blocks' own steps are painted on:
        light on their edges, dark in the corners."""
        a = (s.lo % B).astype(int)
        n = np.array(s.g.shape) + a
        n = (n + B) // B
        n[:2] += n[:2] % 2
        g = np.zeros(tuple(n * B), np.uint8)
        g[tuple(slice(o, o + k) for o, k in zip(a, s.g.shape))] = s.g
        s.lo, s.g = (s.lo - a) / B, _blocks(g, B, COAT, CLOUD, BONE, GLOW)

    def export(s, name):
        s.block()
        m = V.Model(*s.g.shape)
        m.g[:] = s.g
        m.book, m.soft = BOOK, False
        m.extra["fine"] = FINE
        a, b = s.lo * FINE, (s.lo + s.g.shape) * FINE
        m.extra["root"] = [float(-(a[0] + b[0]) / 2), float((a[1] + b[1]) / 2), float(-a[2])]
        m.export("vx_gb_stag_" + name, blend=False, preview=False)
        wide = (s.g.shape[0] + 2) * (s.g.shape[2] + 1)
        print("%-10s %s sheet %d" % (name, s.g.shape, wide), flush=True)
        assert wide <= 16384, name


def spine(x):
    """Its back: how high at x, along it."""
    return float(np.interp(x, (-.56, -.44, -.2, .05, .28, .4), (.88, .965, .93, .945, 1.02, .96)))


def trunk():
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
        for _ in range(4200):
            x, th = R.uniform(-.47, .33), R.uniform(9, 104)
            r = np.interp(th, (9, 60, 104), (6.0, 4.6, 2.5)) * R.uniform(.72, 1.2)
            if th > 80 and not -.42 < x < .28:
                continue
            a = math.radians(th)
            q = s.march((x, 0, spine(x) - .20), (0, g * math.sin(a), math.cos(a)), .34)
            if q is None or any(np.linalg.norm(q - p) < (r + e) * 1.55 + 4.5 for p, e in got):
                continue
            got.append((q, r))
            spot(s.g, q, r)
    out = []
    n = s.g.shape[0]
    for k, name in enumerate(("r", "m", "f")):
        a, b = max(0, n * k // 3 - 5), min(n, n * (k + 1) // 3 + 5)
        b -= (b - a) % 2
        q = Part((0, 0, 0), (.01, .01, .01))
        q.g, q.lo = s.g[a:b].copy(), s.lo + np.array((a, 0, 0))
        out.append(("trunk_" + name, q))
    return out


def spot(G, q, R):
    """One spot, burning in the middle and dying away into the hide."""
    r = int(R * 1.9) + 2
    lo, hi = np.maximum(q.astype(int) - r, 0), np.minimum(q.astype(int) + r + 1, G.shape)
    for x in range(lo[0], hi[0]):
        for y in range(lo[1], hi[1]):
            for z in range(lo[2], hi[2]):
                old = G[x, y, z]
                if not old:
                    continue
                a, b, c = x + .5 - q[0], y + .5 - q[1], z + .5 - q[2]
                g = 1.32 - (math.sqrt((a / 1.25) ** 2 + b * b + c * c) / R + (vn(x / 4., y / 4., z / 4., 5) - .5) * .5) * 1.05
                if g > .14:
                    m = SPOT[min(3, int(min(g, 1.) * 3.99))]
                    if not (SPOT[0] <= old <= SPOT[3] and old > m):
                        G[x, y, z] = m


NECK = .56                                                  # from its root to behind the skull


def neck():
    """Along x, its back up; the ruff hangs under and behind."""
    s = Part((-.15, -.17, -.27), (.585, .17, .145))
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
        H.append((q, unit(np.array((-1, 0, -.30)) + o * .16), U * .115 * (.6 + .5 * R.random()) * (.55 + .6 * k) * (1.2 if math.cos(a) > .3 else .75), 3.6, .42 + .44 * max(math.cos(a), 0) * k + R.normal(0, .06)))
    s.fur(H)
    return s


def head():
    """x down its face, z out of its brow; its root is behind the skull."""
    s = Part((-.12, -.24, -.14), (.40, .24, .12))
    s.c((0, 0, -.01), (.10, 0, -.012), .070, .066, .30, .40, 1.05, 4)
    s.c((.08, 0, -.018), (.29, 0, -.042), .060, .041, .42, .52, 1.12, 4)
    s.c((.25, 0, -.045), (.325, 0, -.056), .043, .043, .60, .72, .95, 4)                # a little of the moose's heavy muzzle
    s.c((.05, 0, -.070), (.28, 0, -.078), .048, .024, .62, .80, 1.2, 4)
    for g in (-1, 1):
        s.c((.055, g * .038, .024), (.12, g * .042, .012), .022, .017, .1, .13, 1, 3)
        s.c((.05, g * .036, -.045), (.09, g * .034, -.05), .037, .028, .27, .27, 1, 4)
    s.melt()
    dark, eye = [COAT[0]] * 3, [EYE] * 3
    s.blob(s.p((.358, 0, -.048)), (4.5, 7.6, 6.2), dark, pw=2.4)
    F, N = np.array((1., 0, 0)), np.array((0, 0, 1.))
    for g in (-1, 1):
        s.blob(s.p((.366, g * .025, -.044)), (3, 2.4, 1.8), eye)
        s.tube([s.p((.350, g * .030, -.082)), s.p((.29, g * .038, -.076)), s.p((.24, g * .038, -.068))], 1.1 * np.ones(3), dark)
        e = s.p((.105, g * .059, .004))
        s.blob(e, (9.0, 4.4, 7.0), eye)
        s.blob(e + np.array((2.0, g * 4.2, 3.4)), 1.9, [STAR] * 3)
        er = unit((-.45, g * .9, .12))
        r0, L = s.p((-.012, g * .058, .0)), .165 * U
        A = np.column_stack([er, unit(np.cross(N, er)), N])
        for t in np.linspace(0, 1, 26):
            wd = 9.5 * math.sin(math.pi * min(1, .16 + t * .84)) ** .8 + .6
            c = r0 + er * L * t + N * 4 * math.sin(t * 2.4)
            s.blob(c, (3, wd, 3.2), COAT[[2, 3, 2]], A)
            if .12 < t < .86:
                s.blob(c + unit(F * .8 - N * .1) * 2.2, (2.4, wd * .55, 2.6), [CLOUD[3]] * 3, A)
    return s


# along beam and palm: out, up, half its width, half its thickness, forward (all in shoulder heights)
PALM = np.array([(.045, .0, .050, .047, .0), (.17, .080, .047, .043, -.02), (.30, .145, .062, .039, -.035), (.42, .190, .092, .033, -.04), (.55, .245, .126, .028, -.03), (.68, .315, .156, .025, -.005), (.80, .385, .172, .023, .035), (.91, .455, .172, .021, .08)])
ROOTS = np.array([-.92, -.25, .32, .86])      # where across the palm's end the four big tines leave it


@nb.njit(cache=True)
def _palm(G, P, T, W, N, hw, th, cup, L, roots, hot, old, seed):
    """One broad sheet that grows out of the beam, its grain and its light running with the bone."""
    n = len(P)
    for i in range(n):
        t = i / (n - 1)
        r = hw[i] + cup[i] + 4
        for x in range(max(0, int(P[i, 0] - r)), min(G.shape[0], int(P[i, 0] + r) + 2)):
            for y in range(max(0, int(P[i, 1] - r)), min(G.shape[1], int(P[i, 1] + r) + 2)):
                for z in range(max(0, int(P[i, 2] - r)), min(G.shape[2], int(P[i, 2] + r) + 2)):
                    a, b, c = x + .5 - P[i, 0], y + .5 - P[i, 1], z + .5 - P[i, 2]
                    if abs(a * T[i, 0] + b * T[i, 1] + c * T[i, 2]) > .9:
                        continue
                    v = (a * W[i, 0] + b * W[i, 1] + c * W[i, 2]) / hw[i]
                    if abs(v) >= 1.12:
                        continue
                    j = 0
                    while j < 2 and v > roots[j + 1]:
                        j += 1
                    q = min(1., max(0., (v - roots[j]) / (roots[j + 1] - roots[j])))
                    end = 1 - .10 * math.sin(math.pi * q) ** 1.5 - .16 * max(0., v - .25)
                    if t > end:
                        continue
                    u = a * N[i, 0] + b * N[i, 1] + c * N[i, 2] - cup[i] * (v * v - .3)
                    big = vn(x / 30., y / 30., z / 30., seed + 2) - .5
                    w = v * hw[i] + big * 9
                    f2 = vn(t * L / 34., w / 1.7 + 200, 7.5, seed + 1)
                    ridge = .65 * vn(t * L / 70., w / 3.4 + 200, 1.5, seed) + .35 * f2
                    e = 1 - abs(v / (1 + big * .10)) ** 2.6
                    if e <= 0 or abs(u) > th[i] * (.42 + .58 * math.sqrt(e)) * (.80 + .42 * ridge):
                        continue
                    gut = min(1., max(0., (.50 - ridge) / .17))
                    rim = max(0., (abs(v) - .80) / .2)
                    lip = max(0., 1 - (end - t) / .05)
                    e1 = min(1., max(0., (t - .03) / .42))
                    g = (e1 * gut * (.42 + .50 * t) + (.10 + .16 * lip) * e1 * t + .10 * (f2 - .5)) * (1 - .75 * rim * (1 - lip))
                    if g > .19:
                        G[x, y, z] = hot[min(len(hot) - 1, int(g * (len(hot) - 1) + .5))]
                    else:
                        G[x, y, z] = old[min(len(old) - 1, max(0, int((.30 + 1.27 * (ridge - .5) + .34 * (1 - gut) + .10 * rim - (.25 if t < .05 else 0)) * len(old))))]


def horn():
    """Its left antler, a giant Irish elk's: very wide, a thick beam that grows into one long cupped
    palm, uneven tines curving up from the end of it, one great hook forward, and small ones by its face."""
    s = Part((-.01, -.30, -.12), (1.09, 1.03, .37))
    C, D = smooth([s.p((q[0], q[1], q[4])) for q in PALM], PALM[:, 2] * U, 420)
    k = np.linspace(0, 1, 420)
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    W = np.cross((0, 0, 1.), T)
    W /= np.linalg.norm(W, axis=1)[:, None]
    N = np.cross(T, W)
    s.blob(s.p((.05, .0, -.0)), (13, 13, 9), BONE[[1, 2, 1]])                                         # the burr
    _palm(s.g, C, T, W, N * np.sign(N[:, 2])[:, None], D, np.interp(k, np.linspace(0, 1, len(PALM)), PALM[:, 3]) * U, np.interp(k, (0, .3, .6, 1), (0, 0, .06, .085)) * U,
          float(np.linalg.norm(np.diff(C, axis=0), axis=1).sum()), ROOTS, GLOW, BONE, 3)

    def tine(L, R, t0):
        s.horn(L, R, t0, 1, 4, .010, .15)
    tine([(.74, .385, .015), (.865, .53, .075), (.93, .73, .04), (.865 - .02, 1.0 - .09, -.05)], [.016, .043, .029, .003], .36)
    tine([(.78, .375, .03), (.955, .47, .10), (1.06, .68, .06), (1.0, .90 + .04, .0)], [.016, .041, .027, .003], .36)
    tine([(.74, .29, .02), (.92, .325, .16), (1.05, .46, .25), (.995, .69 - .05, .23)], [.016, .045, .033, .003], .36)
    tine([(.66, .38, .01), (.735, .505, .065), (.755, .61, .07), (.72, .70 + .03, .04)], [.016, .034, .022, .003], .38)
    tine([(.58, .32, .0), (.62, .435, .04), (.63, .50, .045), (.605, .56, .03)], [.014, .025, .015, .003], .38)
    tine([(.50, .19, -.03), (.62, .165, .04), (.73, .125, .15), (.745, .20, .27), (.655, .30, .33)], [.018, .040, .046, .032, .003], .30)      # the great hook, forward off the lower edge
    tine([(.29, .135, -.04), (.375, .085, .01), (.43, .0, .09), (.455, -.06, .20)], [.020, .034, .022, .003], .24)      # along the beam: one down and forward, one up
    tine([(.27, .15, -.04), (.325, .245, -.05), (.32, .335, -.055), (.29, .42 - .04, -.04)], [.020, .028, .017, .003], .24)
    s.horn([(.055, -.005, .01), (.095, -.05, .05), (.125, -.115, .085)], [.034, .032, .036], .05, .4, 4, .01, .15)      # the brow tine, forked, beside the face
    tine([(.12, -.10, .08), (.155, -.145, .10), (.215, -.165, .135)], [.034, .022, .003], .35)
    tine([(.12, -.10, .08), (.118, -.17, .10), (.10, -.245, .13)], [.032, .021, .003], .35)
    cut = int(.52 * U - s.lo[0]) & ~1
    out = []
    for name, x0, x1 in (("horn_in", 0, cut + 4), ("horn_out", cut - 4, s.g.shape[0])):
        q = Part((0, 0, 0), (.01, .01, .01))
        q.g, q.lo = s.g[x0:x1].copy(), s.lo + np.array((x0, 0, 0))
        out.append((name, q))
    return out


def leg(L, rs, tones, back=.0, extra=None, flat=1.1):
    """A bone of a leg: z up from its lower joint to its upper one, L long."""
    top, bot = rs[0], rs[-1]
    w = max(rs) + .03
    s = Part((-w - max(0, back), -w, -bot - .02), (w + max(0, -back), w, L + top + .02))
    n = len(rs) - 1
    for i in range(n):
        a, b = 1 - i / n, 1 - (i + 1) / n
        s.c((-back * math.sin(math.pi * a), 0, L * a), (-back * math.sin(math.pi * b), 0, L * b), rs[i], rs[i + 1], tones[i], tones[i + 1], flat, 3.5)
    if extra:
        extra(s)
    s.melt()
    return s


ARM, CANNON, THIGH, SHANK, HOCK, PASTERN = .27, .21, .235, .325, .247, .05


def hoof():
    """From the fetlock down, toes forward: two of them, and two dew claws."""
    s = Part((-.07, -.075, -.085), (.13, .075, .04))
    s.c((0, 0, 0), (.026, 0, -.040), .029, .026, .10, .10, 1.0, 3)
    s.melt()
    m = [COAT[0], COAT[1], COAT[0]]
    for g in (-1, 1):
        a = s.p((.024, g * .013, -.036))
        s.bar(a, a + (6, g * .8, -5), 5.6, m, 5.2)
        s.bar(a + (5, g * .8, -5), a + (12, g * .9, -7), 5.0, m, 2.4)
        b = s.p((-.024, g * .013, -.016))
        s.bar(b, b - (1, 0, 3), 1.9, m, 1.2)
    s.g[:, :, :2] = 0
    return s


def thigh():
    """Flat against the haunch, and spotted like it, so that it reads as one with it."""
    s = leg(THIGH, [.112, .106, .078], [.36, .37, .34], flat=1.55)
    R, got = np.random.default_rng(4), []
    for _ in range(400):
        z, x = R.uniform(.04, .27), R.uniform(-.08, .08)
        for g in (-1, 1):
            q = s.march((x, 0, z), (0, g, 0), .14)
            k = R.uniform(2.0, 3.6)
            if q is not None and all(np.linalg.norm(q - p) > (k + e) * 1.7 + 5 for p, e in got):
                got.append((q, k))
                spot(s.g, q, k)
    return s


PARTS = {
    "trunk": trunk, "neck": neck, "head": head, "horn": horn,
    "arm": lambda: leg(ARM, [.062, .050, .034, .031], [.34, .30, .22, .18]),
    "cannon": lambda: leg(CANNON, [.034, .021, .020, .029], [.18, .13, .11, .10]),
    "thigh": thigh,
    "shank": lambda: leg(SHANK, [.082, .068, .044, .031], [.34, .32, .26, .19], .012),
    "hock": lambda: leg(HOCK, [.035, .024, .022, .030], [.18, .13, .11, .10], extra=lambda s: s.c((-.024, 0, HOCK + .012), (-.012, 0, HOCK - .05), .017, .012, .16, .14, 1, 3)),
    "hoof": hoof,
}

if __name__ == "__main__":
    for n in sys.argv[1:] or PARTS:
        q = PARTS[n]()
        for name, part in q if isinstance(q, list) else [(n, q)]:
            part.export(name)
