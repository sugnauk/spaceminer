"""Designs for the Ring eel (not in the game yet): the third giant you fight in
a small ship, a race round a gas giant through the lane it keeps open in the ice.

    python3 art/voxel/pipeline/ring_eel.py out_dir [scenes...] [--draft]

| Scene | What |
|---|---|
| eel | the beast by itself, cold and hot |
| rings | the planet from far off, and where it runs |
| lane | the start: its lane through the rings, and you in its wake |
| beside | neck and neck, its ice coming off and the vents open |
| berg | through a mountain of ice, down the hole it burns |
| jaws | it has turned: now it is behind you |

Built with scene3d.py and the air of space_giants.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numba as nb  # noqa: E402
import numpy as np  # noqa: E402

import scene3d as s3  # noqa: E402
import space_giants as sg  # noqa: E402
from scene3d import M, Scene, aim, mat, noise2, smooth  # noqa: E402

Q = sg.Q
for _n, _c, _e in (
        ("el", "#1d2430", 0), ("el2", "#161b26", 0), ("el3", "#29323f", 0), ("el_edge", "#54657a", 0), ("el_belly", "#4a3a40", 0), ("el_groove", "#0d1018", 0),
        ("el_bone", "#ddd8cb", 0), ("el_bone2", "#b5ad9f", 0), ("el_bone3", "#f0ece2", 0), ("el_eye", "#07080c", 0),
        ("el_dim", "#8e1a10", 0.6), ("el_glow", "#ff3a1e", 1.05), ("el_hot", "#ffc49a", 1.6), ("el_maw", "#3a0d10", 0), ("el_maw2", "#561516", 0),
        ("ice", "#7ba6c6", 0), ("ice2", "#5f8bb0", 0), ("ice3", "#98c0d8", 0), ("ice_e", "#d4ecf8", 0.05), ("ice_d", "#3f688c", 0), ("ice_d2", "#365a7a", 0), ("ice_m", "#ff7a4a", 0.7)):
    mat(_n, _c, _e)

# starting every core for a bar a few cells wide costs more than drawing it
_bar_all, _bar_one = s3._bar, nb.njit(cache=True)(s3._bar.py_func)


def _bar(G, a, b, r1, r2, *k):
    (_bar_all if max(r1, r2) > 14 else _bar_one)(G, a, b, r1, r2, *k)


s3._bar = _bar

EL = ("el", "el3", "el2")
CFIN = sg.ramp("elcold", ["#161b26", "#1b2430", "#26384a", "#3f6684", "#8fc0dc"], 12, 0.0, 0.0)
EB = ("el_bone", "el_bone3", "el_bone2")
ICE = ("ice", "ice3", "ice2")
FIN = sg.ramp("elfin", ["#161b26", "#1a1d28", "#241c26", "#38181e", "#7a1c12", "#ff4a22"], 12, 0.0, 0.95)
RED = "#ff4a26"


# ------------------------------------------------------------------- ice


@nb.njit(cache=True, parallel=True)
def _berg(G, c, N, D, r, m, seed, layer):
    """A lump cut by flat faces, its edges bright, old dirt in layers."""
    lo = np.floor(c - r * 1.05).astype(np.int64)
    hi = np.ceil(c + r * 1.05).astype(np.int64) + 1
    for x in nb.prange(max(lo[0], 0), min(hi[0], G.shape[0])):
        for y in range(max(lo[1], 0), min(hi[1], G.shape[1])):
            for z in range(max(lo[2], 0), min(hi[2], G.shape[2])):
                if G[x, y, z]:
                    continue
                dx, dy, dz = x + 0.5 - c[0], y + 0.5 - c[1], z + 0.5 - c[2]
                n = (s3.vn(x / 9.0, y / 9.0, z / 9.0, seed) - 0.5) * min(3.0, r * 0.12)
                b0, b1 = -1e9, -1e9
                for k in range(N.shape[0]):
                    q = dx * N[k, 0] + dy * N[k, 1] + dz * N[k, 2] - D[k]
                    if q > b0:
                        b1, b0 = b0, q
                    elif q > b1:
                        b1 = q
                if b0 + n > 0:
                    continue
                t = dx * layer[0] + dy * layer[1] + dz * layer[2]
                w = s3.vn(x / 40.0, y / 40.0, z / 40.0, seed + 3) * 16
                b = 0.45 * math.sin((t + w * 1.6) / 9.0) + 2.4 * (s3.vn(x / 15.0, y / 15.0, z / 15.0, seed + 7) - 0.5) + 0.5 * (s3._h(x, y, z, 8) - 0.5)
                k = m[1] if b > 0.55 else (m[2] if b < -0.45 else m[0])
                if r > 26 and math.sin((t + w * 1.8) / 19.0) > 0.95:
                    k = m[4]
                if r > 9 and b1 > b0 - 0.035 * min(r, 40.0) and b0 + n > -1.8 and s3.vn(x / 7.0, y / 7.0, z / 7.0, seed + 5) > 0.36:
                    k = m[3]
                G[x, y, z] = k


_berg_one = nb.njit(cache=True)(_berg.py_func)


def berg(s, p, r, rg, flat=0.72, faces=11):
    A = np.linalg.qr(rg.normal(0, 1, (3, 3)))[0]
    k = np.arange(faces + 9) + 0.5                                   # faces spread evenly, then knocked about
    b, a = np.arccos(1 - 2 * k / len(k)), k * 2.399963
    N = np.column_stack([np.cos(a) * np.sin(b), np.sin(a) * np.sin(b), np.cos(b)]) @ A + rg.normal(0, 0.22, (len(k), 3))
    N /= np.linalg.norm(N, axis=1)[:, None]
    q = np.array((1.0, rg.uniform(0.6, 1.0), flat))
    N = N / q
    D = r * rg.uniform(0.66, 0.97, len(k))
    y = rg.normal(0, 1, 3)
    (_berg if r > 30 else _berg_one)(s.g, np.asarray(p, float), N, D, float(r), np.array([M[q] for q in ("ice", "ice3", "ice2", "ice_e", "ice_d")], np.int64), int(rg.integers(1, 90)), y / np.linalg.norm(y))


class Ring:
    """The rings: everything goes round one far centre."""

    def __init__(self, c, r0, half, z=110):
        self.c, self.r0, self.half, self.z = np.array(c, float), r0, half, z

    def at(self, deg, dr=0.0, z=None):
        a = math.radians(deg)
        return np.array((self.c[0] + (self.r0 + dr) * math.cos(a), self.c[1] + (self.r0 + dr) * math.sin(a), self.z if z is None else z))

    def along(self, p):
        d = np.asarray(p[:2], float) - self.c
        d /= np.linalg.norm(d)
        return np.array((d[1], -d[0], 0.0))                       # the way everything goes: clockwise

    def fill(self, s, n, seed, size=(5, 70), keep=(), spread=520, zs=34, power=3.2, lane=True):
        """Lumps either side of the lane, biggest at its edge."""
        rg = np.random.default_rng(seed)
        nx, ny, nz = s.g.shape
        big = []
        for _ in range(n * 14):
            if n <= 0:
                break
            x, y = rg.random() * (nx + 80) - 40, rg.random() * (ny + 80) - 40
            dr = math.hypot(x - self.c[0], y - self.c[1]) - self.r0
            r = size[0] + (size[1] - size[0]) * rg.random() ** power
            if lane and abs(dr) < self.half + r * 0.7:
                continue
            if rg.random() > math.exp(-max(0, abs(dr) - self.half) / spread):
                continue
            z = self.z + rg.normal(0, zs)
            p = np.array((x, y, z))
            if z - r * 0.7 < 2 or z + r * 0.7 > nz - 2:
                continue
            if any(np.linalg.norm(p[:2] + (0, 0.9 * (z - q[2])) - np.array(q[:2])) < q[3] + r for q in keep):
                continue
            if any(np.linalg.norm(p - b[0]) < (r + b[1]) * 0.8 for b in big):
                continue
            if r > 14:
                big.append((p, r))
            berg(s, p, r, rg)
            n -= 1

    def grit(self, s, n, seed, keep=(), lane=0.15, streak=1.0):
        """Gravel and frost, drawn out along the way you race."""
        rg = np.random.default_rng(seed)
        for _ in range(n):
            x, y = rg.random() * s.g.shape[0], rg.random() * s.g.shape[1]
            dr = math.hypot(x - self.c[0], y - self.c[1]) - self.r0
            if abs(dr) < self.half and rg.random() > lane:
                continue
            p = np.array((x, y, self.z + rg.normal(0, 46)))
            if any(np.linalg.norm(p[:2] + (0, 0.9 * (p[2] - q[2])) - np.array(q[:2])) < q[3] for q in keep):
                continue
            q = rg.random()
            if q < 0.5:
                berg(s, p, 2.5 + 5 * rg.random() ** 2, rg, faces=6)
            else:
                d = self.along(p) * (5 + 26 * rg.random() ** 2) * streak
                s.bar(p, p + d, 0.7 + 0.7 * rg.random(), ("ice", "ice_d", "ice2"), mode=1)

    def dust(self, n, seed, k=1.0, lane=0.12, thick=34.0):
        """Grooves of fine ice, as rings have."""
        X, Y = np.mgrid[0:n[0], 0:n[1]].astype(float) * Q
        dx, dy = X - self.c[0], Y - self.c[1]
        dr = np.hypot(dx, dy) - self.r0
        a = np.arctan2(dy, dx) * self.r0
        rg = np.random.default_rng(seed)
        o = np.zeros(X.shape)
        for wr, wa, w in ((46, 1500, 0.42), (17, 700, 0.33), (24, 130, 0.25)):
            T = rg.random((400, 80))
            u, v = (dr + 4000) / wr, (a - a.min()) / wa
            i, j = u.astype(int) % 398, v.astype(int) % 78
            f, g = u % 1, v % 1
            f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
            o += w * ((T[i, j] * (1 - f) + T[i + 1, j] * f) * (1 - g) + (T[i, j + 1] * (1 - f) + T[i + 1, j + 1] * f) * g)
        o = np.clip((o - 0.30) * 3.0, 0.04, 1.3)
        e = np.clip((np.abs(dr) - self.half * 0.82) / 40, 0, 1)
        o = o * (lane + (1 - lane) * e)
        Z = np.arange(n[2])[None, None] * Q
        N = sg._noise3(n, 13.0, seed, 4)
        return (o[..., None] * np.exp(-((Z - self.z) / thick) ** 2) * np.clip(0.35 + (N - 0.35) * 3.0, 0.1, 1.6) * k).astype(np.float32)


def giant(cx, cy, R, seed=5, rot=-18.0, sun=(-0.62, -0.42, 0.66), k=1.0, cols=("#0b1730", "#16305a", "#27507e", "#4f86ac", "#1b2c58"), shadow=None):
    """The gas giant behind it all; cx, cy, R in picture widths."""
    def f(W, H):
        o = sg.sky(W, H, ("#03050c", "#0c1a34", "#1a1c40"), seed + 3, 0.7)
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        x, y = (xx - cx * W) / (R * W), (yy - cy * W) / (R * W)
        q = np.hypot(x, y)
        a = math.radians(rot)
        z = np.sqrt(np.clip(1 - q * q, 0, 1))
        u, v = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
        w = noise2(W, H, W / 7, seed).T * 0.6 + noise2(W, H, W / 26, seed + 1).T * 0.3 + noise2(W, H, W / 70, seed + 2).T * 0.1 - 0.5
        lon = np.arctan2(u, z + 0.15)
        lat = v + w * 0.035 + 0.004 * np.sin(lon * 17 + 50 * v + 9 * w) + 0.0025 * np.sin(lon * 41 + 130 * v + 14 * w)
        rg = np.random.default_rng(seed)
        T = rg.random(90)
        t = np.zeros_like(lat)
        for n, g in ((8, 0.42), (21, 0.33), (33, 0.25)):
            p = (lat + 1.3) * n
            i = np.clip(p.astype(int), 0, 88) % 88
            h = p % 1
            h = h * h * (3 - 2 * h)
            t += g * (T[i] * (1 - h) + T[i + 1] * h)
        C = np.array([sg.hexf(c) for c in cols])
        ix = np.clip((t - 0.2) / 0.6, 0, 1) * (len(C) - 1)
        P = np.stack([np.interp(ix, np.arange(len(C)), C[:, c]) for c in range(3)], -1)
        sx = np.array(sun) / np.linalg.norm(sun)
        L = np.clip(x * sx[0] + y * sx[1] + z * sx[2], 0, 1) ** 1.5
        P = P * (0.03 + 1.25 * L[..., None]) * k
        if shadow:                                                 # the rings' own shadow over it
            for s0, wd, dk in shadow:
                P = P * (1 - dk * np.exp(-(((v - s0 - 0.10 * u * u) / wd) ** 4)))[..., None]
        rim = np.exp(-np.clip(1 - q, 0, 1) / 0.018) * (0.15 + L * 2.0)
        P = P + rim[..., None] * np.array((0.25, 0.55, 0.9)) * 0.7 * k
        m = np.clip((1 - q) * R * W / 1.5, 0, 1)[..., None]
        halo = np.exp(-np.clip(q - 1, 0, 9) / 0.022)[..., None] * np.array((0.16, 0.4, 0.75)) * 0.55 * np.clip(0.3 - x * 0.6 - y * 0.5, 0.05, 1)[..., None]
        return (o * (1 - m) + P * m + halo * (1 - m)).astype(np.float32)
    return f


# ------------------------------------------------------------------- eel


@nb.njit(cache=True, parallel=True)
def _skin(G, P, A, R, L, m, seg, crust, hot0, hot1, seed, tall, W):
    """Its hide, a slice at a time: chevrons of muscle, slanted vents, and a
    crust of old ice down its back."""
    n = P.shape[0]
    for i in range(n - 1):
        r = R[i]
        h = (L[min(i + 1, n - 1)] - L[max(i - 1, 0)]) * 0.75 + 0.9
        B = r * 1.45 + 3
        lo = np.floor(P[i] - B).astype(np.int64)
        hi = np.ceil(P[i] + B).astype(np.int64) + 1
        for x in nb.prange(max(lo[0], 0), min(hi[0], G.shape[0])):
            for y in range(max(lo[1], 0), min(hi[1], G.shape[1])):
                for z in range(max(lo[2], 0), min(hi[2], G.shape[2])):
                    dx, dy, dz = x + 0.5 - P[i, 0], y + 0.5 - P[i, 1], z + 0.5 - P[i, 2]
                    u = dx * A[i, 0, 0] + dy * A[i, 1, 0] + dz * A[i, 2, 0]
                    if abs(u) > h:
                        continue
                    v = (dx * A[i, 0, 1] + dy * A[i, 1, 1] + dz * A[i, 2, 1]) / (r * W)
                    w = (dx * A[i, 0, 2] + dy * A[i, 1, 2] + dz * A[i, 2, 2]) / (r * tall)
                    q = math.sqrt(v * v + w * w)
                    if q > 1.42:
                        continue
                    a = abs(math.atan2(v, w))
                    s = L[i] + u
                    t = s / L[n - 1]
                    # a chevron: runs back from the flank, both up and down
                    c = (s + (math.sqrt((a - 1.45) ** 2 + 0.10) + 0.22 * (a - 1.45)) * r * 0.60) / seg
                    k = math.floor(c)
                    f = c - k
                    e = 1.0 + 0.035 * f                             # each laps the one behind
                    vent = False
                    on = hot0 < t < hot1 and (k % 4) < 2 and seg > 5
                    mid = 1.42 + 0.16 * (s3._h(k, 3, 1 if v > 0 else 2, seed) - 0.5)
                    ln = 0.44 + 0.26 * s3._h(k, 5, 1 if v > 0 else 2, seed)
                    if on and abs(a - mid) < ln:
                        g = 1 - abs((a - mid) / ln) ** 1.6          # widest in the middle, drawn out to points
                        if abs(f - 0.5) < 0.27 * g + 0.02:
                            vent = True
                            e = 0.93
                    ice = 0.0
                    if crust > 0 and a < 1.5:
                        g = 0.65 * s3.vn(s / (r * 0.55), a * 2.6, (3.0 if v > 0 else 9.0), seed) + 0.35 * s3.vn(s / (r * 0.16), a * 8.0, (3.0 if v > 0 else 9.0), seed + 1)
                        g = g - 0.62 + crust * 0.42 - 0.13 * a
                        if g > 0:
                            ice = 0.07 + min(0.20, math.floor(g * 14) * 0.035)
                            e = e + ice
                    if q > e:
                        continue
                    if ice > 0 and q > 1.0:
                        j = m[8 + int(s3._h(int(s / 6), int(a * 5), int(ice * 60), seed) * 2.99)]
                        if q > e - 0.022 and s3._h(x, y, z, 5) > 0.8:
                            j = m[11]
                    elif vent:
                        j = m[6] if abs(f - 0.5) < 0.15 * (1 - abs((a - mid) / ln) ** 1.6) - 0.02 else m[5]
                    elif on and abs(a - mid) < ln + 0.08 and abs(f - 0.5) < 0.30 * (1 - abs((a - mid) / (ln + 0.09)) ** 1.6) + 0.07:
                        j = m[7]
                    elif f > 0.90:
                        j = m[3]
                    elif f < 0.07:
                        j = m[4]
                    else:
                        g = 0.7 * s3.vn(s / 26.0, a * 3.0, 1.0, seed) + 0.3 * s3._h(x, y, z, 9)
                        if a > 2.35:
                            j = m[12]
                        else:
                            j = m[1] if g > 0.60 else (m[2] if g < 0.36 else m[0])
                    G[x, y, z] = j


SKIN = ("el", "el3", "el2", "el_edge", "el_groove", "el_glow", "el_hot", "el_groove", "ice", "ice3", "ice2", "ice_e", "el_belly")


def eel_body(s, pts, rs, back=(0, 0, 1), seg=None, crust=0.5, hot=(0.0, 1.0), fin=1.0, mats=FIN, n=520, seed=3, light=1.0, wave=0.0):
    """pts from the tail to the neck."""
    P, R = smooth(pts, rs, n)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    F = np.zeros((n, 3, 3))
    for i in range(n):
        d = P[min(i + 3, n - 1)] - P[max(i - 3, 0)]
        F[i] = aim(d, np.array(back(i / (n - 1)) if callable(back) else back, float))
    seg = seg or max(rs) * 0.36
    I = np.linspace(int(n * 0.015), int(n * 0.955), 60).astype(int)
    for sd, k in ((1, 1.0), (-1, 0.62)):                             # two ribbons, one above, one below
        A, B = [], []
        for j, i in enumerate(I):
            t = j / 59
            h = R[i] * k * fin * (0.35 + 1.0 * math.sin(math.pi * min(1, 0.10 + 0.9 * t)) ** 0.6) + 5 * fin * (1 - t) + max(rs) * 0.42 * fin * (1 - t) ** 2
            u, o = F[i][:, 2] * sd, F[i][:, 1]
            A.append(P[i] + u * R[i] * 0.95)
            B.append(P[i] + u * (R[i] + h) - F[i][:, 0] * h * 1.1 + o * h * 0.28 * math.sin(t * 34 + sd))
        sg.sheet(s, A, B, mats, int(L[-1] / 1.2), scallop=0.16, rays=int(L[-1] / (max(rs) * 0.42)), r=1.25)
    _skin(s.g, P, F, R, L, np.array([M[q] for q in SKIN], np.int64), float(seg), float(crust), float(hot[0]), float(hot[1]), seed, 1.06, 0.84)
    if light:
        for i in range(0, n, max(1, int(n * max(rs) * 1.5 / L[-1]))):
            if hot[0] < i / n < hot[1]:
                for sd in (-1, 1):
                    s.light(P[i] + F[i][:, 1] * sd * R[i] * 1.7, R[i] * 4.2 + 30, RED, 0.8 * light)
    return P, R, F


def eel_head(s, p, d, r, up=(0, 0, 1), gape=0.5, flare=0.5, lit=1.0, crust=True, mats=FIN):
    """A ram of bone for breaking ice, a long underslung jaw of needles, and
    four gill plates a side that stand open like air brakes when it runs hot."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    A = aim(d, up)
    g = lambda x, y, z: p + A @ np.array((x, y, z), float) * r  # noqa: E731

    def tilt(a):
        c, q = math.cos(a), math.sin(a)
        return A @ np.array([[c, 0, -q], [0, 1, 0], [q, 0, c]])
    U, D = tilt(gape * 0.34), tilt(-gape * 0.66)
    hu, hd = g(0.45, 0, 0.0), g(0.40, 0, -0.22)
    ju = lambda x, y, z: hu + U @ np.array((x * 0.82, y * 1.06, z * 1.06), float) * r  # noqa: E731
    jd = lambda x, y, z: hd + D @ np.array((x * 0.82, y * 1.06, z * 1.06), float) * r  # noqa: E731
    maw = lambda x: "el_maw" if lit <= 0 or x % 0.24 < 0.07 or x > 1.75 else (("el_maw2", "el_maw2", "el_maw") if x > 1.25 else (("el_dim", "el_dim", "el_maw2") if x > 0.8 else ("el_glow", "el_glow", "el_dim")))  # noqa: E731
    # neck, and the fire inside it
    for x in np.linspace(-0.5, 0.62, 30):
        w = np.interp(x, (-0.5, 0.1, 0.62), (0.84, 0.90, 0.72))
        s.blob(g(x, 0, 0), (r * 0.05, r * w, r * np.interp(x, (-0.5, 0.1, 0.62), (1.06, 1.0, 0.74))), EL, A, sc=20)
    # skull: a wedge
    xs = (-0.35, 0.2, 0.7, 1.3, 1.9, 2.4, 2.66)
    W, T = (0.86, 0.90, 0.80, 0.60, 0.46, 0.36, 0.20), (0.98, 0.90, 0.74, 0.54, 0.42, 0.34, 0.18)
    for x in np.linspace(-0.35, 2.66, 110):
        w, h = np.interp(x, xs, W), np.interp(x, xs, T)
        s.blob(ju(x, 0, 0), (r * 0.035, r * w, r * h), EL, U, pw=2.3, sc=20, cut=(-9, 9, -9, 9, -0.30, 9))
        s.blob(ju(x, 0, -0.02), (r * 0.035, r * w * 0.74, r * h * 0.3), maw(x), U, cut=(-9, 9, -9, 9, -9, 0))
        if x > 0.35:                                                 # the ram along its top
            q = np.interp(x, (0.35, 0.7, 1.1, 1.6, 2.2, 2.66), (0.12, 0.62, 0.86, 1.00, 1.10, 1.25))
            s.blob(ju(x, 0, h * 0.12), (r * 0.035, r * w * q, r * h * 1.0), EB, U, pw=2.6, sc=24, cut=(-9, 9, -9, 9, 0.22, 9))
    s.tube([ju(0.2, 0, 0.84), ju(0.9, 0, 0.62), ju(1.7, 0, 0.42), ju(2.5, 0, 0.30), ju(2.74, 0, 0.10), ju(2.70, 0, -0.16)], [2, r * 0.07, r * 0.07, r * 0.09, r * 0.13, r * 0.05], "el_bone3", n=70)
    for sd in (-1, 1):
        s.tube([ju(0.62, sd * 0.10, 0.80), ju(1.0, sd * 0.24, 0.66), ju(1.5, sd * 0.20, 0.55), ju(2.0, sd * 0.26, 0.43), ju(2.3, sd * 0.20, 0.37)], [1.0, r * 0.028, r * 0.035, r * 0.028, 0.9], "el_groove", n=60)
        s.tube([ju(1.0, sd * 0.24, 0.66), ju(1.12, sd * 0.42, 0.56), ju(1.05, sd * 0.56, 0.42)], [r * 0.028, r * 0.028, 0.9], "el_groove", n=24)
    # lower jaw, longer than the upper
    xj, wj, hj = (0.0, 0.6, 1.3, 2.0, 2.6, 2.9), (0.80, 0.74, 0.56, 0.43, 0.36, 0.16), (0.58, 0.48, 0.36, 0.28, 0.24, 0.10)
    for x in np.linspace(0.0, 2.9, 110):
        w, h = np.interp(x, xj, wj), np.interp(x, xj, hj)
        s.blob(jd(x, 0, 0), (r * 0.035, r * w, r * h), EL, D, pw=2.3, sc=20, cut=(-9, 9, -9, 9, -9, 0.25))
        s.blob(jd(x, 0, 0.04), (r * 0.035, r * w * 0.72, r * h * 0.5), maw(x), D, cut=(-9, 9, -9, 9, 0, 9))
        s.blob(jd(x, 0, -h * 0.72), (r * 0.035, r * w * 0.22, r * h * 0.4), EB, D)
    for sd in (-1, 1):
        for (f, xs2, ws, k, top) in ((ju, xs, W, 11, -1), (jd, xj, wj, 13, 1)):  # needles, long and short
            for i in range(k):
                x = 0.62 + (2.0 if top < 0 else 2.18) * i / (k - 1)
                w = np.interp(x, xs2, ws) * 0.84
                ln = (0.50 if i % 3 == 1 else 0.28) * (1.0 if top > 0 else 0.86) * (0.8 + 0.4 * i / k)
                q = r * (0.052 if i % 3 == 1 else 0.038)
                s.tube([f(x, sd * w, 0), f(x + 0.05, sd * w * 1.10, top * ln * 0.5), f(x - 0.07, sd * w * 0.96, top * ln)], [q, q * 0.8, 0.8], EB, n=12)
        # brow, and an eye set deep and low under it
        s.blob(ju(0.70, sd * 0.70, 0.28), (r * 0.34, r * 0.13, r * 0.19), "el_eye", U)
        s.blob(ju(0.76, sd * 0.76, 0.29), (r * 0.21, r * 0.11, r * 0.11), "el_glow", U)
        s.blob(ju(0.80, sd * 0.82, 0.29), (r * 0.12, r * 0.07, r * 0.065), "el_hot", U)
        s.light(ju(0.9, sd * 0.95, 0.3), r * 0.8, RED, 1.4)
        s.tube([ju(2.2, sd * 0.34, 0.16), ju(1.5, sd * 0.52, 0.28), ju(0.90, sd * 0.72, 0.44), ju(0.35, sd * 0.84, 0.54), ju(-0.35, sd * 0.86, 0.64)], [1.5, r * 0.09, r * 0.14, r * 0.12, 1.2], EB, n=60)
        # gill plates
        for i in range(4):
            x0 = 0.10 - i * 0.36
            lift = 0.05 + 0.34 * flare
            for b in np.linspace(0.50, 2.45, 60):
                m = max(0.0, math.sin(math.pi * (b - 0.50) / 1.95)) ** 0.5
                out = np.array((0, sd * math.sin(b), math.cos(b)))
                rt = out * (0.90, 0.88, 1.0) + (x0 + 0.12 * m, 0, 0)
                e = rt + out * (0.04 + lift * m) + (-0.17 - 0.07 * m, 0, 0)
                if lit > 0 and 0.72 < b < 2.25:
                    q = rt + out * 0.01
                    k = max(0.0, 1 - abs((b - 1.45) / 0.80) ** 2)
                    s.bar(g(*(q + (-0.30 + 0.10 * k, 0, 0))), g(*(q + (-0.32, 0, 0))), r * (0.02 + 0.03 * k), "el_glow")
                    if k > 0.55 and flare > 0.3:
                        s.bar(g(*(q + out * 0.025 + (-0.265, 0, 0))), g(*(q + out * 0.025 + (-0.285, 0, 0))), r * 0.03, "el_hot")
                s.bar(g(*(rt + out * 0.02)), g(*e), r * 0.05, EL, r2=r * 0.035)
                s.blob(g(*e), r * 0.034, "el_edge" if 0.7 < b < 2.2 else "el")
            if lit > 0:
                s.light(g(x0 - 0.3, sd * 1.6, 0.2), r * 1.9, RED, 0.9 * lit)
        # two long vanes it steers with
        q = [g(-0.95, sd * 0.80, -0.30), g(-1.2, sd * 0.86, -0.34), g(-1.7, sd * 0.82, -0.38)]
        e = [g(-2.4, sd * 2.25, -0.10), g(-2.75, sd * 2.18, -0.14), g(-2.75, sd * 1.5, -0.30)]
        sg.sheet(s, q, e, mats, int(r * 2.2), r=1.4, scallop=0.10, rays=5, bow=A[:, 2] * r * 0.16)
        s.tube([q[0], (q[0] + e[0]) / 2 + A[:, 2] * r * 0.18 + A[:, 0] * r * 0.10, e[0]], [r * 0.10, r * 0.075, 1.2], EB, n=50)
    if lit > 0:
        s.blob(g(0.55, 0, -0.12), (r * 0.2, r * 0.42, r * 0.30), "el_glow", A)
        s.blob(g(0.68, 0, -0.12), (r * 0.14, r * 0.27, r * 0.19), "el_hot", A)
        s.light(ju(1.1, 0, -0.45), r * 2.6, RED, 2.4 * lit)
        s.light(ju(2.6, 0, -0.9), r * 3.0, RED, 1.2 * lit)
    if crust:                                                        # ice it hasn't shaken off
        rg = np.random.default_rng(5)
        for i in range(16):
            x, b = -0.45 + 0.9 * rg.random(), rg.normal(0, 0.55)
            berg(s, g(x, math.sin(b) * 0.86, math.cos(b) * 0.98), r * (0.07 + 0.13 * rg.random()), rg)
    return ju, jd


def shed(s, P, R, F, n, seed, lo=0.2, hi=1.0, far=1.6, size=(3, 13)):
    """Plates of ice coming off it and falling behind."""
    rg = np.random.default_rng(seed)
    for _ in range(n):
        i = int(len(P) * (lo + (hi - lo) * rg.random())) - 1
        a = rg.normal(0, 0.9)
        v = F[i] @ np.array((-0.5 * rg.random(), math.sin(a), math.cos(a)))
        o = 1.25 + far * rg.random() ** 1.7
        berg(s, P[i] + v * R[i] * o - F[i][:, 0] * R[i] * (o - 1) * 0.9, size[0] + (size[1] - size[0]) * rg.random() ** 2, rg, faces=8)


def racer(s, x, y, z, yaw, k=0.36, jet=62):
    return sg.ship(s, x, y, z, yaw, "vx_ship_stiletto", k, jet)


COLD = dict(sun=(-0.60, 0.42, 0.68), sunc=(1.55, 1.55, 1.62), amb=(0.10, 0.14, 0.24), fill=(0.12, 0.18, 0.30), air_sun=(0.55, 0.95, 1.5), air_amb=(0.015, 0.045, 0.10))


def scene_eel():
    """By itself: cold and shut above, hot and open below."""
    nx, ny, nz = 860, 1100, 330
    s = Scene(nx, ny, nz)
    for y0, z0, hot, cr, gp, fl in ((760, 170, 0, 0.95, 0.06, 0.05), (270, 170, 1, 0.22, 1.0, 1.0)):
        pts = [(24, y0 + 60, z0 - 30), (110, y0 + 30, z0 - 20), (215, y0 - 34, z0), (335, y0 - 10, z0 + 6), (455, y0 + 48, z0 + 4), (560, y0 + 30, z0), (635, y0, z0)]
        P, R, F = eel_body(s, pts, [5, 18, 33, 44, 51, 54, 52], back=(0, 0.42, 1), crust=cr, hot=(0.12, 1.0) if hot else (2, 3), light=hot, mats=FIN if hot else CFIN)
        eel_head(s, P[-1], P[-1] - P[-12], 54, up=(0, 0.42, 1), gape=gp, flare=fl, lit=hot, crust=not hot, mats=FIN if hot else CFIN)
        if hot:
            shed(s, P, R, F, 60, 3)
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    kw = dict(COLD)
    kw.update(amb=(0.16, 0.20, 0.30), fill=(0.26, 0.32, 0.44))
    return s, dict(view=(430, 650), px=2, size=(1680, 1340), dens=np.full(n, 0.004, np.float32), thick=0.01, back=lambda W, H: sg.sky(W, H, ("#070b14", "#10203a", "#1a2040"), 7, 0.7), **kw)


def scene_lane():
    nx, ny, nz = 880, 1300, 330
    s = Scene(nx, ny, nz)
    ring = Ring((1400, 230), 1150, 128, 120)
    pts, rs = [], []
    for i, a in enumerate(np.linspace(167, 135.5, 9)):
        pts.append(ring.at(a, 34 * math.sin(i * 1.25 + 0.4), 128 + 10 * math.sin(i * 1.1)))
        rs.append(np.interp(i, (0, 1, 3, 5, 8), (4, 13, 26, 35, 38)))
    P, R, F = eel_body(s, pts, rs, crust=0.62, hot=(0.12, 1.0), light=1.2)
    eel_head(s, P[-1], P[-1] - P[-12], 39, gape=0.35, flare=0.55)
    shed(s, P, R, F, 70, 4, lo=0.05, size=(2, 9), far=2.4)
    c = ring.at(173.5, 6, 132)
    v = ring.along(c)
    cc, d = racer(s, c[0], c[1], c[2], math.degrees(math.atan2(v[1], v[0])) - 2, 0.34, 80)
    keep = [(c[0], c[1], 132, 62)]
    ring.fill(s, 34, 2, (34, 104), keep, spread=300, zs=22, power=1.6)
    ring.fill(s, 330, 3, (6, 40), keep, spread=420, zs=30)
    ring.grit(s, 2300, 5, keep + [(c[0], c[1] + 60, 132, 40)], lane=0.10)
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    return s, dict(view=(450, 765), px=2, dens=ring.dust(n, 7, 1.0), thick=0.030, back=giant(0.98, 0.80, 0.86, k=0.95, shadow=((0.02, 0.05, 0.6), (0.16, 0.035, 0.45))), **COLD)


def scene_beside():
    nx, ny, nz = 900, 1010, 350
    s = Scene(nx, ny, nz)
    ring = Ring((420, -2600), 3190, 232, 120)
    pts = [(-190, 560, 120), (-60, 640, 130), (90, 676, 150), (240, 630, 168), (390, 575, 176), (520, 580, 172), (606, 588, 166)]
    P, R, F = eel_body(s, pts, [40, 50, 58, 64, 67, 67, 63], back=(0, 0.55, 1), crust=0.20, hot=(0, 1.0), light=1.25, n=600)
    eel_head(s, P[-1], P[-1] - P[-12] + np.array((0, -0.5, 0)), 65, up=(0, 0.45, 1), gape=0.62, flare=1.0)
    shed(s, P, R, F, 120, 8, lo=0.25, far=1.9, size=(3, 17))
    cc, d = racer(s, 330, 352, 172, 14, 0.40, 110)
    t = P[int(len(P) * 0.80)] + np.array((26, -62, 6))
    sg.shots(s, cc, d, t, 3)
    keep = [(330, 352, 172, 92), (460, 440, 172, 70), (230, 330, 172, 60)]
    ring.fill(s, 26, 12, (40, 110), keep, spread=300, zs=20, power=1.4)
    ring.fill(s, 170, 13, (6, 40), keep, spread=400, zs=30)
    ring.grit(s, 1900, 15, keep, lane=0.22, streak=1.9)
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    return s, dict(view=(445, 610), px=2, size=(1680, 1180), dens=ring.dust(n, 17, 0.7), thick=0.018, back=giant(0.30, 0.95, 0.80, seed=9, rot=8, k=0.9, shadow=((-0.3, 0.05, 0.6), (-0.12, 0.03, 0.4))), **COLD)


def scene_berg():
    nx, ny, nz = 900, 1290, 390
    s = Scene(nx, ny, nz)
    ring = Ring((1500, -500), 1500, 150, 120)
    rg = np.random.default_rng(8)
    # a mountain of ice, whole but for the way it has just burned
    for p, r in (((250, 700, 150), 250), ((520, 860, 140), 270), ((170, 960, 130), 200), ((700, 1080, 130), 200), ((330, 560, 120), 150)):
        berg(s, p, r, rg, flat=0.62, faces=22)
    way = [(120, 330, 170), (215, 470, 176), (300, 620, 182), (400, 730, 186), (520, 760, 190), (640, 690, 194), (700, 560, 196)]
    W, _ = smooth(way, 1, 160)
    for i in range(0, 159):                                          # its lid is gone; the walls still run
        a = W[i] + np.array((0, 0, 0))
        for zz in np.arange(0, 230, 34):
            s.bar(a + (0, 0, zz), W[i + 1] + (0, 0, zz), 82 + 5 * math.sin(i * 0.9) + zz * 0.10, 0)
    G = s.g
    _melt(G, W, 97.0, np.array([M["el_glow"], M["el_dim"], M["el_hot"]], np.int64))
    pts = [(300, 620, 178), (360, 700, 182), (450, 752, 186), (550, 746, 190), (640, 684, 194), (690, 590, 196), (690, 500, 194)]
    P, R, F = eel_body(s, pts, [6, 24, 40, 52, 58, 60, 57], crust=0.12, hot=(0.1, 1), light=1.3)
    eel_head(s, P[-1], P[-1] - P[-12] + np.array((-0.6, 0, 0)), 58, gape=0.75, flare=0.85)
    shed(s, P, R, F, 60, 9, lo=0.5, far=1.6, size=(3, 14))
    h = P[-1]
    for i in range(120):                                             # what it threw out ahead of it
        a = rg.normal(-math.pi / 2, 0.75)
        q = 215 + 190 * rg.random() ** 0.8
        berg(s, h + np.array((math.cos(a) * q, math.sin(a) * q, rg.normal(0, 40))), 4 + 26 * rg.random() ** 2.6, rg, faces=9)
    cc, d = racer(s, 232, 505, 192, 58, 0.38, 90)
    for q in (0.12, 0.3, 0.45, 0.6):
        s.light(W[int(159 * q)] + (0, 0, -30), 190, RED, 1.5)
    keep = [(232, 505, 192, 110), (680, 420, 190, 130)]
    ring.fill(s, 130, 23, (5, 34), keep, zs=34, lane=False)
    ring.grit(s, 1500, 25, keep, lane=0.6, streak=1.4)
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    N = sg._noise3(n, 11.0, 61, 4)
    X, Y, Z = np.meshgrid(*[np.arange(k) * Q for k in n], indexing="ij")
    st = np.zeros(n)                                                 # steam standing in the cut
    for i in range(0, 160, 6):
        st = np.maximum(st, np.exp(-(((X - W[i][0]) ** 2 + (Y - W[i][1]) ** 2 + (Z - W[i][2] - 10) ** 2) / 78.0 ** 2)))
    st = st * np.clip((N - 0.45) * 4, 0, 1) * 0.55
    return s, dict(view=(450, 745), px=2, dens=(ring.dust(n, 27, 0.45, lane=0.6) + st).astype(np.float32), thick=0.016, back=giant(0.12, 0.92, 0.55, seed=15, rot=24, k=0.9, shadow=((0.1, 0.05, 0.6),)), **COLD)


@nb.njit(cache=True, parallel=True)
def _melt(G, W, R, m):
    """Ice near where it went: red hot at the edge of the hole."""
    for x in nb.prange(G.shape[0]):
        for y in range(G.shape[1]):
            b, zc = 1e9, 0.0
            for i in range(W.shape[0]):
                q = (x - W[i, 0]) ** 2 + (y - W[i, 1]) ** 2
                if q < b:
                    b, zc = q, W[i, 2]
            if b > (R + 12) ** 2:
                continue
            for z in range(max(0, int(zc) - 110), min(G.shape[2], int(zc) + 90)):
                if G[x, y, z] == 0:
                    continue
                dz = min(z - zc, 0.0)
                n = 0.8 * s3.vn(x / 27.0, y / 27.0, z / 50.0, 4) + 0.2 * s3.vn(x / 8.0, y / 8.0, z / 14.0, 6)
                if math.sqrt(b + dz * dz) < R + (n - 0.5) * 16:
                    e = abs(n - 0.5)                                 # veins of it still running
                    if e < 0.055:
                        G[x, y, z] = m[2] if e < 0.014 else (m[0] if e < 0.034 else m[1])


def scene_jaws():
    nx, ny, nz = 900, 1290, 370
    s = Scene(nx, ny, nz)
    ring = Ring((-900, 500), 1370, 170, 120)
    pts = [(120, 1330, 100), (300, 1240, 120), (470, 1130, 140), (590, 1000, 160), (600, 850, 176), (520, 730, 184), (470, 640, 186)]
    P, R, F = eel_body(s, pts, [28, 40, 52, 62, 68, 70, 66], crust=0.18, hot=(0, 1), light=1.25)
    d = np.array((-0.10, -1.0, -0.06))
    eel_head(s, P[-1], d, 70, up=(0, 0.25, 1), gape=1.35, flare=1.0)
    shed(s, P, R, F, 80, 10, lo=0.4, far=1.5, size=(3, 15))
    cc, _d = racer(s, 420, 292, 178, -98, 0.38, 60)
    rg = np.random.default_rng(31)
    # the gap: you fit, it doesn't
    berg(s, (215, 175, 150), 165, rg, flat=0.8, faces=20)
    berg(s, (640, 150, 150), 178, rg, flat=0.8, faces=20)
    keep = [(420, 292, 178, 85), (430, 180, 178, 60), (455, 470, 180, 170)]
    ring.fill(s, 22, 32, (36, 96), keep, spread=300, zs=20, power=1.5)
    ring.fill(s, 210, 33, (6, 36), keep, spread=420, zs=32)
    ring.grit(s, 1800, 35, keep, lane=0.25, streak=1.6)
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    return s, dict(view=(440, 690), px=2, dens=ring.dust(n, 37, 0.7), thick=0.018, back=giant(0.0, 0.55, 0.62, seed=21, rot=-30, k=0.95, shadow=((0.0, 0.05, 0.6), (0.14, 0.03, 0.4))), **COLD)


def rings(W, H):
    """The whole planet from far off, its rings, and one red spark running round
    them."""
    q = 3                                                            # drawn as coarse as the game's planets
    w, h = W // q, H // q
    cx, cy, R, tilt, k = 0.44 * w, 0.52 * h, 0.27 * h, math.radians(-17), 0.34
    o = giant(0.44, 0.52 * H / W, 0.27 * H / W, seed=9, rot=-17, sun=(-0.75, -0.35, 0.5), k=1.35, shadow=((0.10, 0.10, 0.75),))(w, h)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = (xx - cx) / R, (yy - cy) / R
    u, v = x * math.cos(tilt) + y * math.sin(tilt), (-x * math.sin(tilt) + y * math.cos(tilt)) / k
    d, a = np.hypot(u, v), np.arctan2(v, u)
    rg = np.random.default_rng(12)
    T = np.interp(np.arange(0, 2400), np.arange(0, 2400, 7), rg.random(343)) * 0.6 + np.interp(np.arange(0, 2400), np.arange(0, 2400, 29), rg.random(83)) * 0.6
    t = T[np.clip((d * 600).astype(int), 0, 2399)]
    A = np.clip(0.42 + (t - 0.3) * 0.75, 0.30, 0.95) * np.clip((d - 1.28) / 0.05, 0, 1) * np.clip((2.62 - d) / 0.08, 0, 1)
    A *= 1 - np.exp(-((d - 1.98) / 0.070) ** 6)                # its lane
    A *= 1 - 0.75 * np.exp(-((d - 1.52) / 0.018) ** 4)
    A = np.clip(A * (0.72 + 0.5 * rg.random((h, w))), 0, 1)
    c = np.array((0.55, 0.76, 0.95)) * (0.45 + 0.75 * t[..., None])
    sh = np.where(u * 0.92 + v * 0.38 > 0, np.clip((1.0 - np.abs(-u * 0.38 + v * 0.92)) / 0.10, 0, 1), 0)   # the planet's shadow across them
    c = c * (1 - 0.92 * sh)[..., None]
    hide = (np.hypot(x, y) < 1) & (v < 0)
    A = np.where(hide, 0, A)[..., None]
    o = o * (1 - A) + c * A
    b = (a - 1.42) % math.tau                                         # from its head back along the lane
    f = np.where(hide, 0, np.exp(-b / 0.17))
    g = np.exp(-((d - 1.98) / 0.016) ** 2)
    gl = np.exp(-((d - 1.98) / 0.11) ** 2) * np.where(hide, 0, np.exp(-b / 0.30))
    o = o + gl[..., None] * np.array((1.0, 0.16, 0.06)) * 0.9 + (g * f)[..., None] * np.array((2.2, 0.8, 0.45))
    o = 1.12 * o / (1 + 0.16 * o)
    im = sg.Image.fromarray((np.clip(o, 0, 1) ** 0.86 * 255).astype(np.uint8))
    return im.resize((w * q, h * q), sg.Image.NEAREST)


SCENES = {"eel": scene_eel, "lane": scene_lane, "beside": scene_beside, "berg": scene_berg, "jaws": scene_jaws}

if __name__ == "__main__":
    out = sys.argv[1]
    for nm in [a for a in sys.argv[2:] if not a.startswith("--")] or ["rings"] + list(SCENES):
        if nm == "rings":
            rings(1680, 1000).save(os.path.join(out, "rings.png"))
            continue
        s, kw = SCENES[nm]()
        size = kw.pop("size", (1680, 1380))
        if "--draft" in sys.argv:
            size, kw["px"] = (size[0] // 2, size[1] // 2), kw["px"] // 2
        sg.shoot(s, os.path.join(out, nm + ".png"), size=size, **kw)
        print(nm, flush=True)
