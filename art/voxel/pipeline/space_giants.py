"""Designs for the giants you fight in a small ship (not in the game yet): the
way in that only a small hull fits, then the beast.

    python3 art/voxel/pipeline/space_giants.py out_dir [scenes...] [--draft]

| Scene | What |
|---|---|
| crack | Moon worm: down a split moon, through the tunnels it chewed |
| core | Moon worm: the fight in the hollow middle, round the crystal heart |
| reef | Nebula leviathan: through the bones of an older one |
| breach | Nebula leviathan: it comes up out of a sea of cloud |
| gullet | Nebula leviathan: swallowed, and the run to its heart |

Solid things are scene3d.py voxels. Cloud, dust and shafts of light are a
coarse volume (`Air`) lit by the same sun and lamps and marched over them.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numba as nb  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image, ImageFilter  # noqa: E402

import scene3d as s3  # noqa: E402
from giants import bolt  # noqa: E402
from scene3d import M, Scene, aim, mat, noise2, smooth  # noqa: E402

Q = 4                                      # cells of the picture to one of air
SHIP = 0.36                                # a small ship, about 62 cells long


def hexf(c):
    return np.array([int(c[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


def ramp(name, cols, n, e0=0.0, e1=0.0):
    """n stuffs from the first colour to the last."""
    C = np.array([hexf(c) for c in cols])
    o = []
    for i in range(n):
        t = i / (n - 1)
        q = [np.interp(t, np.linspace(0, 1, len(C)), C[:, k]) for k in range(3)]
        o.append(mat("%s%d" % (name, i), "#%02x%02x%02x" % tuple(int(v * 255) for v in q), e0 + (e1 - e0) * t))
    return o


for _n, _c, _e in (
        ("mw_hide", "#2b2a35", 0), ("mw_hide2", "#23222c", 0), ("mw_hide3", "#373543", 0), ("mw_edge", "#6d6880", 0),
        ("mw_bone", "#d9d2c4", 0), ("mw_bone2", "#b3a998", 0), ("mw_skin", "#5a2347", 0), ("mw_glow", "#f03f96", 1.0), ("mw_hot", "#ff9fd0", 1.45), ("mw_dim", "#a32468", 0.7),
        ("mw_maw", "#3a1026", 0), ("moon", "#8d8f98", 0), ("moon2", "#7c7e88", 0), ("moon3", "#9b9da5", 0), ("moon_d", "#4a4c58", 0), ("moon_d2", "#3f414c", 0), ("moon_d3", "#565866", 0),
        ("cx", "#4fb4e6", 0.30), ("cx2", "#256fb4", 0.16), ("cx3", "#8adcff", 0.5), ("cx4", "#d8f8ff", 1.2),
        ("lv_hide", "#17303a", 0), ("lv_hide2", "#122730", 0), ("lv_hide3", "#1f3d48", 0), ("lv_edge", "#4f8a94", 0), ("lv_belly", "#7f9c9a", 0),
        ("lv_bone", "#e4d9bd", 0), ("lv_bone2", "#c2b591", 0), ("lv_bone3", "#efe7d0", 0), ("lv_gold", "#ffb638", 1.35), ("lv_hot", "#fff0b8", 1.8), ("lv_dim", "#b8701c", 0.6), ("lv_dark", "#0b161b", 0),
        ("old", "#c9bd9f", 0), ("old2", "#b0a37f", 0), ("old3", "#ddd3ba", 0), ("coral", "#2fd3b4", 0.7), ("coral2", "#1a8f86", 0.35), ("coral3", "#b0fff0", 1.2),
        ("ht", "#ff8a2a", 0.85), ("ht2", "#d8541c", 0.6), ("ht3", "#ffc860", 1.05), ("fl", "#5b2036", 0), ("fl2", "#4b1a30", 0), ("fl3", "#6e2a40", 0), ("fl_rim", "#a04a58", 0),
        ("shot", "#9ff3ff", 1.8), ("shot2", "#38c8ff", 1.2), ("jet", "#8fdcff", 1.7)):
    mat(_n, _c, _e)

HIDE = ("mw_hide", "mw_hide3", "mw_hide2")
BONE = ("mw_bone", "mw_bone", "mw_bone2")
MOON = ("moon", "moon3", "moon2")
DEEP = ("moon_d", "moon_d3", "moon_d2")
LV = ("lv_hide", "lv_hide3", "lv_hide2")
LB = ("lv_bone", "lv_bone3", "lv_bone2")
OLD = ("old", "old3", "old2")
FL = ("fl", "fl3", "fl2")
VEIL = ramp("veil", ["#17303a", "#1c4550", "#246a70", "#3a8a80", "#8a8a50", "#d99a3c"], 14, 0.0, 0.5)


# ------------------------------------------------------------------ the air


@nb.njit(cache=True, parallel=True)
def _coarse(G, q):
    n = (G.shape[0] // q + 1, G.shape[1] // q + 1, G.shape[2] // q + 1)
    o = np.zeros(n, np.uint8)
    for i in nb.prange(G.shape[0] // q):
        for j in range(G.shape[1] // q):
            for k in range(G.shape[2] // q):
                if G[i * q + q // 2, j * q + q // 2, k * q + q // 2]:
                    o[i, j, k] = 1
    return o


@nb.njit(cache=True, parallel=True)
def _noise3(n, sc, seed, oct):
    o = np.zeros(n, np.float32)
    for i in nb.prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                a, f, t, w = 0.5, 1.0 / sc, 0.0, 0.0
                for m in range(oct):
                    t += a * s3.vn(i * f + 31 * m, j * f + 17 * m, k * f * 1.25, seed + m)
                    w += a
                    a *= 0.5
                    f *= 2.07
                o[i, j, k] = t / w
    return o


@nb.njit(cache=True, parallel=True)
def _light(D, S, sun, sunc, amb, lamps, q, thick):
    nx, ny, nz = D.shape
    o = np.zeros((nx, ny, nz, 3), np.float32)
    for i in nb.prange(nx):
        for j in range(ny):
            for k in range(nz):
                if D[i, j, k] <= 0.002:
                    continue
                t, a = 1.0, 0.0
                while t < 90:
                    x, y, z = int(i + sun[0] * t), int(j + sun[1] * t), int(k + sun[2] * t)
                    if x < 0 or y < 0 or x >= nx or y >= ny or z >= nz or z < 0:
                        break
                    if S[x, y, z]:
                        a = 99.0
                        break
                    a += D[x, y, z] * 1.3
                    t += 1.3
                T = math.exp(-a * thick) * 0.85 + math.exp(-a * thick * 0.22) * 0.15
                up = 0.35 + 0.65 * k / nz
                for c in range(3):
                    o[i, j, k, c] = sunc[c] * T + amb[c] * up
                for m in range(lamps.shape[0]):
                    dx, dy, dz = lamps[m, 0] / q - i, lamps[m, 1] / q - j, lamps[m, 2] / q - k
                    d = math.sqrt(dx * dx + dy * dy + dz * dz) * q
                    R = lamps[m, 3] * 1.25
                    if d < R:
                        w = (1 - d / R) ** 2.4
                        for c in range(3):
                            o[i, j, k, c] += lamps[m, 4 + c] * w * 0.9
    return o


def _soft(L, D):
    """Light evened out over its neighbours, so shafts have no steps."""
    w = (D > 0.002).astype(np.float32)[..., None]
    L, D = L * w, w
    for ax in (0, 1, 2):
        for _ in range(2):
            L = (np.roll(L, 1, ax) + L * 2 + np.roll(L, -1, ax)) / 4
            D = (np.roll(D, 1, ax) + D * 2 + np.roll(D, -1, ax)) / 4
    return (L / np.maximum(D, 1e-3)).astype(np.float32)


@nb.njit(cache=True, parallel=True, fastmath=True)
def _march(col, back, hit, depth, D, L, W, H, px, ox, oy, st, ct, q, top, thick):
    out = np.zeros((H, W, 3), np.float32)
    tk = st / ct
    nx, ny, nz = D.shape
    for v in nb.prange(H):
        for u in range(W):
            x = (ox + u / px) / q - 0.5
            gy = oy - v / px / ct
            z1 = depth[v, u] if hit[v, u] else -40.0
            T = 1.0
            r = g = b = 0.0
            z = top - s3._h(u, v, 7, 3) * 3.0
            dl = 3.0 / ct / q
            while z > z1 and T > 0.012:
                y = (gy - z * tk) / q - 0.5
                w = max(z / q - 0.5, 0.0)
                i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(w))
                if 0 <= i < nx - 1 and 0 <= j < ny - 1 and 0 <= k < nz - 1:
                    fx, fy, fz = x - i, y - j, w - k
                    d = l0 = l1 = l2 = 0.0
                    for a in range(2):
                        for e in range(2):
                            for f in range(2):
                                h = (fx if a else 1 - fx) * (fy if e else 1 - fy) * (fz if f else 1 - fz)
                                dd = D[i + a, j + e, k + f]
                                d += h * dd
                                h *= dd
                                l0 += h * L[i + a, j + e, k + f, 0]
                                l1 += h * L[i + a, j + e, k + f, 1]
                                l2 += h * L[i + a, j + e, k + f, 2]
                    if d > 0.002:
                        al = 1 - math.exp(-d * thick * dl)
                        r += T * al * l0 / d
                        g += T * al * l1 / d
                        b += T * al * l2 / d
                        T *= 1 - al
                z -= 3.0
            s = col if hit[v, u] else back
            out[v, u, 0] = r + T * s[v, u, 0]
            out[v, u, 1] = g + T * s[v, u, 1]
            out[v, u, 2] = b + T * s[v, u, 2]
    return out


def sky(W, H, cols, seed, k=1.0, dust=0.5):
    """Stars and far nebula behind everything."""
    n = noise2(W, H, W / 3.2, seed) * 0.55 + noise2(W, H, W / 8, seed + 1) * 0.28 + noise2(W, H, W / 22, seed + 2) * 0.17
    m = noise2(W, H, W / 4, seed + 5) * 0.6 + noise2(W, H, W / 12, seed + 6) * 0.4
    a, b, c = (hexf(q) for q in cols)
    n, m = n.T, m.T
    f = np.clip((n - 0.38) * 3.2, 0, 1)[..., None] ** 1.5
    g = np.clip((m - 0.45) * 3.5, 0, 1)[..., None]
    o = a + (b * (1 - g) + c * g) * f * k
    r = np.random.default_rng(seed)
    st = np.zeros((H, W, 3))
    for i in range(int(W * H / 2600)):
        x, y = int(r.random() * W), int(r.random() * H)
        q = r.random() ** 5
        st[y:y + 1 + (q > 0.4), x:x + 1 + (q > 0.4)] = (0.25 + 1.3 * q) * np.array((0.85 + 0.15 * r.random(), 0.92, 1.0))
    im = Image.fromarray((np.clip(st, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
    return (o + st * (1 - 0.5 * f) + np.asarray(im) / 255.0 * 1.2).astype(np.float32)


def shoot(s, out, px, view, size, back, dens, thick, sun, sunc, amb, fill, air_sun, air_amb, tilt=42.0, bloom=0.6, gamma=0.86, lamps=1.0, shade_min=0.0):
    W, H = size
    t = math.radians(tilt)
    st, ct = math.sin(t), math.cos(t)
    ox, oy = view[0] - W / 2 / px, view[1] + H / 2 / px / ct
    sun = np.array(sun, float) / np.linalg.norm(sun)
    top = int(np.nonzero(s.g.any(axis=(0, 1)))[0][-1]) + 1
    L = np.array(s.lights, float).reshape(-1, 7)
    f3 = lambda c: np.array(c, float)  # noqa: E731
    col, glow, depth = s3._render(s.g, s.g, W, H, float(px), float(ox), float(oy), st, ct, sun, f3(sunc), f3(amb), f3(fill), s3.RGB.astype(float), s3.EMIT.astype(float), s3.METAL.astype(float), L, shade_min, top, 0)
    hit = col.sum(2) > 0
    # what glows spreads before the cloud covers it, so light under cloud stays soft
    S = _coarse(s.g, Q)
    A = _light(dens, S, sun, f3(air_sun), f3(air_amb), L * np.array([1, 1, 1, 1] + [lamps] * 3), Q, thick * Q)
    A = _soft(A, dens)
    zt = float(dens.shape[2] * Q)
    col = _march(col, back(W, H), hit, depth, dens, A, W, H, float(px), float(ox), float(oy), st, ct, Q, zt, thick)
    g = np.where(hit[..., None], glow, 0)
    e = np.exp(-np.clip(getattr(s, "sea", -99) - depth, 0, 999) / 26.0)[..., None]     # glow drowned in cloud
    g = Image.fromarray((np.clip(g * e, 0, 1) * 255).astype(np.uint8)).resize((W // 4, H // 4), Image.BILINEAR)
    k = px / 3
    b = sum(np.asarray(g.filter(ImageFilter.GaussianBlur(r * k)).resize((W, H), Image.BILINEAR), np.float32) / 255.0 * w for r, w in ((3, 0.9), (10, 0.9), (34, 0.9)))
    col = col + b * bloom
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    vig = 1 - 0.4 * np.clip(np.hypot((xx - W / 2) / W * 1.3, (yy - H / 2) / H * 1.3) - 0.3, 0, 1) ** 1.3 * 1.6
    col = col * vig[..., None]
    col = 1.12 * col / (1 + 0.16 * col)
    Image.fromarray((np.clip(col, 0, 1) ** gamma * 255).astype(np.uint8)).save(out)


# ----------------------------------------------------------------- shared


def ship(s, x, y, z, yaw, name="vx_ship_kestrel", k=SHIP, jet=34):
    s.stamp(name, x, y, z, yaw, k=k)
    a = math.radians(yaw)
    d = np.array((math.cos(a), math.sin(a), 0))
    n = np.array((-d[1], d[0], 0))
    g = s3.model(name).shape
    c = np.array((x, y, z + g[2] * k * 0.45))
    b = c - d * g[0] * k * 0.46
    for sd in (-1, 1):
        p = b + n * sd * 5
        s.bar(p, p - d * jet, 3.4, "shot2", r2=0.6, mode=1)
        s.bar(p, p - d * jet * 0.6, 2.0, "jet", r2=0.5)
    s.light(b - d * 12, 120, "#6fd0ff", 2.2)
    s.light(c + (0, 0, 60), 110, "#dfeaff", 1.5)
    return c, d


def shots(s, c, d, to, n=3, seed=1):
    to = np.array(to, float)
    v = (to - c) / np.linalg.norm(to - c)
    w = np.cross(v, (0, 0, 1))
    r = np.random.default_rng(seed)
    L = np.linalg.norm(to - c)
    for i in range(n):
        for sd in (-1, 1):
            q = c + v * (36 + (L - 44) * (i + 0.5 * (sd > 0) + 0.2) / n) + w * sd * 9
            s.bar(q, q + v * 17, 2.2, "shot2")
            s.bar(q + v * 3, q + v * 18, 1.2, "shot")
    s.blob(to, 7, "shot")
    s.light(to, 90, "#8fe8ff", 2.0)
    for i in range(16):
        e = r.normal(0, 1, 3)
        e = e / np.linalg.norm(e) * (8 + 18 * r.random())
        s.bar(to + e * 0.5, to + e, 1.3, "shot2", r2=0.6)


def rocks(s, pts, m, seed, size=(4, 18)):
    r = np.random.default_rng(seed)
    for p in pts:
        b = size[0] + (size[1] - size[0]) * r.random() ** 2.4
        A = aim(r.normal(0, 1, 3))
        s.blob(p, (b, b * (0.6 + 0.3 * r.random()), b * (0.55 + 0.3 * r.random())), m, A, pw=3.2, rough=b * 0.22, sc=8)


@nb.njit(cache=True, parallel=True)
def _prism(G, p, A, L, r, m, seed):
    R = L + r + 2
    lo = np.floor(np.minimum(p, p + A[:, 0] * L) - r - 2).astype(np.int64)
    hi = np.ceil(np.maximum(p, p + A[:, 0] * L) + r + 2).astype(np.int64)
    for x in nb.prange(max(lo[0], 0), min(hi[0], G.shape[0])):
        for y in range(max(lo[1], 0), min(hi[1], G.shape[1])):
            for z in range(max(lo[2], 0), min(hi[2], G.shape[2])):
                dx, dy, dz = x + 0.5 - p[0], y + 0.5 - p[1], z + 0.5 - p[2]
                u = dx * A[0, 0] + dy * A[1, 0] + dz * A[2, 0]
                v = dx * A[0, 1] + dy * A[1, 1] + dz * A[2, 1]
                w = dx * A[0, 2] + dy * A[1, 2] + dz * A[2, 2]
                if u < 0 or u > L or u > R:
                    continue
                t = u / L
                rr = r * (0.82 + 0.25 * t) if t < 0.72 else r * (1.0 - (t - 0.72) / 0.29)
                b0, b1, k0 = -1e9, -1e9, 0
                for k in range(6):
                    q = v * math.cos(k * math.pi / 3 + 0.3) + w * math.sin(k * math.pi / 3 + 0.3)
                    if q > b0:
                        b1, b0, k0 = b0, q, k
                    elif q > b1:
                        b1 = q
                if b0 > rr:
                    continue
                c = m[(k0 * 2 + seed) % 3]
                if r > 10 and b0 - b1 < 0.05 * r + 0.5 and b0 > rr - 1.6 or t > 0.94:
                    c = m[3]
                G[x, y, z] = c


def crystal(s, p, d, L, r, seed=0):
    """A six-sided spike: flat faces, bright edges, a lit tip."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    _prism(s.g, np.asarray(p, float), np.ascontiguousarray(aim(d, (0.3, 0.2, 1) if abs(d[2]) < 0.9 else (1, 0, 0))), float(L), float(r), np.array([M[q] for q in ("cx", "cx2", "cx3", "cx4")], np.int64), seed)


def cluster(s, p, up, n, L, seed, light=1.0):
    r = np.random.default_rng(seed)
    up = np.asarray(up, float) / np.linalg.norm(up)
    for i in range(n):
        v = up + r.normal(0, 0.45, 3) * (i > 0)
        q = L * (1 if i == 0 else 0.3 + 0.55 * r.random())
        crystal(s, np.asarray(p) + r.normal(0, L * 0.12, 3) * (i > 0), v, q, max(2.6, q * 0.15), i)
    if light:
        s.light(np.asarray(p, float) + up * L * 0.6, 60 + L * 2.0, "#5cc8ff", light)


def sheet(s, A, B, mats, n, bow=(0, 0, 0), r=1.5, scallop=0.0, rays=9):
    """A thin fin from the line A to the line B, stuffs along the way out."""
    P, _ = smooth(A, 1, n)
    E, _ = smooth(B, 1, n)
    bow = np.array(bow, float)
    m = len(mats)
    for i in range(n):
        ph = (i * rays / n) % 1.0
        ray = min(ph, 1 - ph) < 0.09
        e = P[i] + (E[i] - P[i]) * (1 - scallop * math.sin(math.pi * ph))
        for j in range(m):
            a, b = j / m, (j + 1) / m
            p = P[i] + (e - P[i]) * a + bow * math.sin(a * math.pi)
            q = P[i] + (e - P[i]) * b + bow * math.sin(b * math.pi)
            s.bar(p, q, r * (1.9 if ray else 1.0), mats[min(j + (2 if ray else 0), m - 1)])


# -------------------------------------------------------------- moon worm


def worm_body(s, pts, rs, seg, back=(0, 0, 1), n=300, fins=True, light=2, hurt=()):
    """Smooth lapping plates, a band of light between each two, a comet's
    crest swept back along the spine. Returns the line and its radii."""
    P, R = smooth(pts, rs, n)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    for i in range(n - 1):
        s.bar(P[i], P[i + 1], R[i] * 0.86, ("mw_skin", "mw_maw", "mw_skin"), r2=R[i + 1] * 0.86, sc=9)
    K = int(L[-1] / seg)
    for k in range(K):
        i = min(int(np.searchsorted(L, (k + 0.5) * L[-1] / K)), n - 2)
        d = P[min(i + 2, n - 1)] - P[max(i - 2, 0)]
        d = d / np.linalg.norm(d)
        A = aim(d, back)
        r, w = R[i], L[-1] / K
        out = k in hurt
        s.blob(P[i] - d * w * 0.5, (w * 0.17, r * 0.95, r * 0.95), "mw_glow" if not out else "mw_maw", A, pw=2.2)
        s.blob(P[i] - d * w * 0.5, (w * 0.075, r * 0.985, r * 0.985), "mw_hot" if not out else "mw_skin", A, pw=2.2)
        s.blob(P[i] - d * w * 0.02, (w * 0.42, r * 1.01, r * 1.01), "mw_edge", A, pw=2.6)
        s.blob(P[i] + d * w * 0.05, (w * 0.40, r * 1.05, r * 1.05), HIDE, A, pw=2.6, sc=16)
        if not out and light and k % light == 0:
            u = A[:, 2]
            s.light(P[i] - d * w * 0.5 + u * r * 1.5, r * 2.2, "#ff4fa3", 1.15)
        for a in (-0.95, 0.95):                                     # two pale keels, long and low
            v = A @ np.array((0, math.sin(a), math.cos(a)))
            p = P[i] + v * r * 1.0
            s.tube([p + d * w * 0.62, p + v * r * 0.1, p + v * r * 0.3 - d * w * 0.95], [1.4, r * 0.062, 0.8], BONE, n=14)
        if fins:
            v = A[:, 2]
            p = P[i] + v * r * 0.98
            h = r * (0.62 + 0.2 * math.sin(k * 1.7))
            s.tube([p + d * w * 0.35, p + v * h * 0.5 - d * w * 0.25, p + v * h - d * w * 1.25], [r * 0.12, r * 0.085, 1.0], HIDE, n=12)
            s.tube([p + v * h * 0.45 - d * w * 0.2, p + v * h - d * w * 1.25, p + v * h * 1.06 - d * w * 1.5], [1.6, 1.6, 0.8], "mw_glow", n=9)
    return P, R


def worm_head(s, p, d, r, up=(0, 0, 1)):
    """A drill: three rings of teeth going down into a lit throat, and a crown
    of long bone blades swept back from its lip."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    A = aim(d, up)
    g = lambda x, y, z: p + A @ np.array((x, y, z), float) * r  # noqa: E731
    s.blob(g(-0.15, 0, 0), (r * 0.7, r * 1.12, r * 1.12), HIDE, A, pw=2.6, sc=16)
    s.blob(g(0.32, 0, 0), (r * 0.3, r * 1.2, r * 1.2), "mw_edge", A, pw=3)
    s.blob(g(0.36, 0, 0), (r * 0.3, r * 1.16, r * 1.16), HIDE, A, pw=3)
    s.blob(g(0.66, 0, 0), (r * 0.24, r * 1.0, r * 1.0), "mw_skin", A, pw=3)
    # hollow it, light at the bottom
    for i in range(26):
        t = i / 25
        s.blob(g(0.95 - t * 1.0, 0, 0), (r * 0.09, r * (0.92 - 0.52 * t), r * (0.92 - 0.52 * t)), 0, A, pw=2)
    for i in range(20):
        t = i / 19
        q = 0.92 - 0.52 * t
        for a in np.linspace(0, math.tau, 40, endpoint=False):
            v = np.array((0, math.cos(a), math.sin(a)))
            if i % 6 == 5:
                s.blob(g(0.9 - t * 0.95, *(v[1:] * q)), r * 0.05, "mw_dim")
    s.blob(g(-0.16, 0, 0), (r * 0.1, r * 0.46, r * 0.46), "mw_glow", A)
    s.blob(g(-0.08, 0, 0), (r * 0.07, r * 0.3, r * 0.3), "mw_hot", A)
    s.light(g(0.35, 0, 0), r * 2.2, "#ff5fae", 2.6)
    s.light(g(1.3, 0, 0), r * 3.4, "#ff5fae", 1.8)
    for n, x, q, ln, w, sp in ((20, 0.80, 0.98, 0.40, 0.05, 0.0), (16, 0.5, 0.80, 0.34, 0.045, 0.2), (11, 0.18, 0.62, 0.26, 0.04, 0.4)):
        for k in range(n):
            a = (k + sp) * math.tau / n
            v = np.array((0, math.cos(a), math.sin(a)))
            t = np.array((0, -math.sin(a), math.cos(a)))
            a0, a1, a2 = v * q + (x, 0, 0), v * (q - ln * 0.35) + t * 0.07 + (x + 0.30, 0, 0), v * (q - ln) + t * 0.2 + (x + 0.36, 0, 0)
            s.tube([g(*a0), g(*a1), g(*a2)], [r * w * 1.3, r * w, 0.9], BONE, n=12)
    for k in range(11):                                              # the crown
        a = (k + 0.5) * math.tau / 11
        v = np.array((0, math.cos(a), math.sin(a)))
        b = 1.0 + 0.35 * max(0.0, math.sin(a))
        J = [g(*(v * 1.02 + (0.42, 0, 0))), g(*(v * 1.42 + (0.2, 0, 0))), g(*(v * 1.66 * b + (-0.65, 0, 0))), g(*(v * 1.6 * b + (-1.75 * b, 0, 0)))]
        s.tube(J, [r * 0.17, r * 0.14, r * 0.085, 1.0], BONE, n=44)
        s.tube([j + A @ (v * r * 0.1) for j in J[1:]], [2.0, 1.6, 0.8], "mw_glow", n=30)


def scene_core():
    nx, ny, nz = 880, 1190, 400
    s = Scene(nx, ny, nz)
    X, Y = np.mgrid[0:nx, 0:ny].astype(float)
    c = np.array((440.0, 640.0))
    a = np.arctan2(Y - c[1], X - c[0])
    q = np.hypot((X - c[0]) / 1.0, (Y - c[1]) / 1.08)
    e = noise2(nx, ny, 90, 3) * 70 + noise2(nx, ny, 30, 4) * 22 + 16 * np.sin(a * 5 + 1)
    wall = np.clip((q + e - 395) / 78, 0, 1)
    back = np.clip((Y - c[1] + 160) / 380, 0, 1)                      # low in front, so you see in
    base = 14 + noise2(nx, ny, 60, 5) * 26 + noise2(nx, ny, 18, 6) * 7
    ter = np.floor(wall * 7) / 7 * 0.75 + wall * 0.25
    H = base + ter * (60 + 300 * back)
    s.ground(np.clip(H, 1, nz - 14), MOON, "moon_d", sc=60)
    # inside it is dark rock; only the high lip is grey dust
    k = np.nonzero(H < 300)
    s.g[k[0], k[1]] = np.where(s.g[k[0], k[1]] == M["moon"], M["moon_d"], np.where(s.g[k[0], k[1]] == M["moon2"], M["moon_d2"], np.where(s.g[k[0], k[1]] == M["moon3"], M["moon_d3"], s.g[k[0], k[1]])))

    def hole(x, y, z, r, d, L=110):
        d = np.array(d, float) / np.linalg.norm(d)
        p = np.array((x, y, z), float)
        A = aim(d)
        for i in range(12):                                         # rings its teeth cut
            s.blob(p - d * i * 9, (6, r + 10 - (i % 2) * 5, r + 10 - (i % 2) * 5), DEEP, A, mode=2)
        s.bar(p + d * 40, p - d * L, r, 0)
        s.bar(p - d * L * 0.4, p - d * L, r * 0.8, 0)
    hole(150, 860, 190, 74, (0.7, -0.75, 0.05))
    hole(730, 900, 200, 70, (-0.55, -0.8, 0.0))
    hole(455, 1010, 150, 62, (0, -1, 0.1))
    r = np.random.default_rng(4)
    # the heart: a great standing cluster in the middle
    h = np.array((440.0, 660.0, 30.0))
    for i in range(26):
        b = i * 2.399
        t = (i / 26) ** 0.7
        v = np.array((math.cos(b) * t * 1.15, math.sin(b) * t * 1.15, 1.0))
        L = 205 * (1 - 0.62 * t) * (0.85 + 0.3 * r.random())
        crystal(s, h + (math.cos(b) * 38 * t, math.sin(b) * 38 * t, 0), v, L, 21 * (1 - 0.5 * t), i)
    s.light(h + (0, -60, 110), 400, "#3f9cf0", 1.5)
    s.light(h + (0, 0, 250), 300, "#8fd8ff", 0.8)
    for i in range(34):                                             # and seams of it round the walls
        b = r.random() * math.tau
        ra = 255 + 120 * r.random()
        x, y = c[0] + math.cos(b) * ra, c[1] + math.sin(b) * ra * 1.05
        if not (10 < x < nx - 10 and 10 < y < ny - 10) or (x > 520 and y < 420) or math.hypot(x - 318, y - 290) < 105:
            continue
        cluster(s, (x, y, s.at(x, y) - 3), (-math.cos(b) * 0.9, -math.sin(b) * 0.9, 1), 5, 26 + 34 * r.random(), i, 1.1 if i % 3 == 0 else 0)
    # out of the left wall, round behind the heart, over and down at you
    P, R = worm_body(s, [(60, 950, 185), (150, 860, 190), (262, 770, 214), (420, 800, 262), (590, 792, 290), (694, 668, 290), (672, 530, 262), (590, 436, 236)],
                     [58, 62, 66, 69, 70, 69, 66, 60], 47, n=420, hurt=(7,))
    worm_head(s, P[-1], np.array((-0.42, -0.86, 0.14)), 64)
    # its tail end, still going into the far hole
    worm_body(s, [(800, 1010, 196), (742, 930, 206), (760, 820, 170), (830, 740, 120), (900, 700, 70)], [46, 44, 38, 28, 16], 38, n=150, light=3)
    i = 250
    cc, d = ship(s, 318, 262, 205, 48)
    t = P[395] + np.array((-22, -48, 18))
    shots(s, cc, d, t, 3)
    pts = [np.array((c[0] + r.normal(0, 190), c[1] + r.normal(-30, 200), 90 + 240 * r.random())) for _ in range(60)]
    rocks(s, [p for p in pts if np.linalg.norm(p[:2] - (318, 262)) > 90 and np.linalg.norm(p - P[-1]) > 120], DEEP, 6, (2.5, 14))
    rocks(s, [np.array((100 + r.normal(70, 45), 850 + r.normal(-20, 45), 190 + r.normal(20, 60))) for _ in range(34)], MOON, 8, (3, 15))
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    D = np.clip(_noise3(n, 26.0, 5, 4) - 0.36, 0, 1) * 0.26 + 0.008
    return s, dict(view=(455, 742), px=2, dens=D.astype(np.float32), thick=0.011, sun=(-0.5, 0.55, 0.9), sunc=(1.0, 0.98, 1.08), amb=(0.10, 0.12, 0.22), fill=(0.13, 0.17, 0.3),
                   air_sun=(1.5, 1.55, 1.8), air_amb=(0.03, 0.05, 0.1), back=lambda W, H: sky(W, H, ("#04050c", "#152040", "#301a44"), 4, 0.6))


def scene_crack():
    nx, ny, nz = 880, 1290, 300
    s = Scene(nx, ny, nz)
    X, Y = np.mgrid[0:nx, 0:ny].astype(float)
    top = 232 + noise2(nx, ny, 130, 11) * 22 + noise2(nx, ny, 30, 12) * 5
    r = np.random.default_rng(3)
    for i in range(76):                                              # craters
        x, y, q = r.random() * nx, r.random() * ny, 8 + 62 * r.random() ** 4
        d = np.hypot(X - x, Y - y) / q
        top = top + q * 0.24 * (np.exp(-((d - 1) / 0.2) ** 2) - 1.25 * np.clip(1 - d ** 2.4, 0, 1))
    way = [(-60, 250), (90, 300), (230, 285), (345, 400), (330, 560), (440, 690), (600, 700), (690, 830), (650, 1000), (560, 1120), (600, 1340)]
    P, W = smooth([(x, y, 0) for x, y in way], [100, 84, 78, 66, 88, 112, 100, 72, 84, 78, 100], 150)
    D = np.full((nx, ny), 1e9)
    for i in range(150):
        D = np.minimum(D, np.hypot(X - P[i][0], Y - P[i][1]) - W[i])
    side, _ = smooth([(880, 560, 0), (740, 610, 0), (600, 700, 0), (440, 690, 0), (300, 760, 0), (130, 800, 0), (-40, 780, 0)], 1, 90)  # its own tunnel, across yours
    D = D + noise2(nx, ny, 34, 13) * 34 - 17 + noise2(nx, ny, 11, 14) * 10 - 5
    cut = np.clip(D / 46, 0, 1)
    led = np.floor(cut * 6) / 6 * 0.7 + cut * 0.3
    H = 12 + noise2(nx, ny, 40, 15) * 24 + led * (top - 30)
    H = np.where(cut >= 1, top, np.minimum(H, top))
    s.ground(np.clip(H, 1, nz - 6), MOON, "moon_d", sc=70)
    k = np.nonzero(cut < 0.97)
    g = s.g[k[0], k[1]]
    for a, b in (("moon", "moon_d"), ("moon2", "moon_d2"), ("moon3", "moon_d3")):
        g[g == M[a]] = M[b]
    s.g[k[0], k[1]] = g
    for i in range(0, 89):                                           # that tunnel, ringed by its teeth
        a, b = side[i], side[i + 1]
        z = 128
        s.bar((a[0], a[1], z), (b[0], b[1], z), 78 if i % 3 else 71, 0)
    # it is going through, right in front of you
    B, _r = worm_body(s, [(x, y, 128) for x, y in ((960, 545), (740, 610), (600, 700), (440, 690), (300, 760), (130, 800), (-40, 780))], 56, 44, n=330, light=1)
    for i in range(46):
        j = int(r.random() * 149)
        b = r.random() * math.tau
        v = np.array((math.cos(b), math.sin(b)))
        q = W[j] * (0.96 + 0.1 * r.random())
        x, y = P[j][:2] + v * q
        if not (6 < x < nx - 6 and 6 < y < ny - 6) or np.min(np.hypot(side[:, 0] - x, side[:, 1] - y)) < 90:
            continue
        cluster(s, (x, y, min(s.at(x, y), 40 + 140 * r.random())), (-v[0], -v[1], 0.7), 5, 22 + 34 * r.random(), i, 1.2 if i % 2 == 0 else 0)
    for j in range(4, 150, 13):                                      # light down in the bottom
        s.light((P[j][0], P[j][1], 60), 170, "#3f9ff0", 1.1)
    cc, d = ship(s, 306, 338, 172, 62, "vx_ship_talon", 0.38)
    for sd in (-1, 1):                                               # its lamps
        s.light(cc + d * 95 + (sd * 12, 0, -10), 120, "#fff2d8", 1.5)
    rocks(s, [np.array((P[j][0] + r.normal(0, 34), P[j][1] + r.normal(0, 34), 90 + 100 * r.random())) for j in r.integers(66, 146, 40)], DEEP, 6, (2.5, 13))
    rocks(s, [np.array((540 + r.normal(0, 80), 600 + r.normal(0, 26), 170 + 60 * r.random())) for _ in range(34)], DEEP, 7, (2, 9))
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    A = np.clip(_noise3(n, 20.0, 8, 4) - 0.34, 0, 1) * 0.6 + 0.02
    lid = np.clip((230 - np.arange(n[2]) * Q) / 60, 0, 1)
    return s, dict(view=(440, 815), px=2, dens=(A * lid).astype(np.float32), thick=0.012, sun=(-0.62, 0.35, 0.62), sunc=(1.75, 1.7, 1.62), amb=(0.12, 0.15, 0.25), fill=(0.13, 0.16, 0.26),
                   air_sun=(0.9, 0.95, 1.1), air_amb=(0.02, 0.05, 0.1), back=lambda W, H: sky(W, H, ("#04050c", "#152040", "#301a44"), 4, 0.6))


# ------------------------------------------------------------- leviathan


def lev_body(s, pts, rs, back=None, n=300, seg=30, sails=True, lamps=True):
    """Long and smooth: small lapping scales, a run of lamps down each flank, a
    sail along the back whose edge is lit."""
    P, R = smooth(pts, rs, n)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    F = []
    u0 = None
    for i in range(n):
        d = P[min(i + 2, n - 1)] - P[max(i - 2, 0)]
        d = d / np.linalg.norm(d)
        b = np.array((0, 0, 1.0)) if back is None else np.array(back(i / (n - 1)), float)
        A = aim(d, b)
        if u0 is not None and A[:, 2] @ u0 < 0:
            A[:, 1:] *= -1
        u0 = A[:, 2]
        F.append(A)
    for i in range(n - 1):
        s.bar(P[i], P[i + 1], R[i], LV, r2=R[i + 1], sc=22)
        s.bar(P[i] - F[i][:, 2] * R[i] * 0.3, P[i + 1] - F[i + 1][:, 2] * R[i + 1] * 0.3, R[i] * 0.8, ("lv_belly", "lv_belly", "lv_hide3"), r2=R[i + 1] * 0.8, sc=12)
    K = int(L[-1] / seg)
    for k in range(K):
        i = min(int(np.searchsorted(L, (k + 0.5) * L[-1] / K)), n - 2)
        A, r, w = F[i], R[i], L[-1] / K
        d = A[:, 0]
        s.blob(P[i] - d * w * 0.1, (w * 0.5, r * 1.04, r * 1.04), "lv_edge", A, pw=2.2, cut=(-9, 9, -9, 9, 0.05, 9))
        s.blob(P[i] + d * w * 0.02, (w * 0.52, r * 1.065, r * 1.065), LV, A, pw=2.2, sc=20, cut=(-9, 9, -9, 9, 0.02, 9))
        if lamps:
            for sd in (-1, 1):
                for a, m, q in ((1.5, "lv_gold", 0.115), (1.08, "lv_dim", 0.07)):
                    v = A @ np.array((0, sd * math.sin(a), math.cos(a)))
                    p = P[i] + v * r * 1.06
                    B = aim(d, v)
                    s.blob(p, (r * q * 1.9, r * q, r * 0.05 + 1), m, B)
                    if a > 1.2:
                        s.blob(p + v * 1.2, (r * q * 1.1, r * q * 0.5, r * 0.05 + 1), "lv_hot", B)
                if k % 3 == 0:
                    s.light(P[i] + A[:, 1] * sd * r * 1.6, r * 2.0, "#ffb638", 1.1)
    if sails:
        lo, hi = int(n * 0.1), int(n * 0.97)
        m = 26
        I = np.linspace(lo, hi, m).astype(int)
        hgt = [R[i] * 1.25 * math.sin(math.pi * min(1, 0.12 + 0.88 * j / (m - 1))) ** 0.6 + 3 for j, i in enumerate(I)]
        sheet(s, [P[i] + F[i][:, 2] * R[i] * 0.98 for i in I], [P[i] + F[i][:, 2] * (R[i] + h) - F[i][:, 0] * h * 0.8 for i, h in zip(I, hgt)], VEIL, int((L[hi] - L[lo]) / 1.3), scallop=0.24, rays=24)
    return P, R, F


def lev_head(s, p, d, r, up=(0, 0, 1), gape=0.5, feelers=True):   # feelers and gills: not on the bones
    """A long skull of pale bone over dark hide, antlers with live wire between
    them, feelers, and a lit throat."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    A = aim(d, up)
    g = lambda x, y, z: p + A @ np.array((x, y, z), float) * r  # noqa: E731

    def tilt(a):
        c, q = math.cos(a), math.sin(a)
        return A @ np.array([[c, 0, -q], [0, 1, 0], [q, 0, c]])
    s.blob(g(0.1, 0, 0), (r * 1.1, r * 1.02, r * 0.98), LV, A, pw=2.2, sc=20)
    U, D = tilt(gape * 0.42), tilt(-gape * 0.62)
    hu, hd = g(0.5, 0, 0.12), g(0.4, 0, -0.3)
    ju = lambda x, y, z: hu + U @ np.array((x, y, z), float) * r  # noqa: E731
    jd = lambda x, y, z: hd + D @ np.array((x, y, z), float) * r  # noqa: E731
    # skull
    for x, w, h in ((0.1, 0.92, 0.6), (0.5, 0.86, 0.54), (0.95, 0.72, 0.44), (1.4, 0.55, 0.35), (1.8, 0.4, 0.28), (2.1, 0.27, 0.22)):
        s.blob(ju(x, 0, 0.2), (r * 0.42, r * w, r * h), LV, U, pw=2.3, sc=20)
    for x in np.linspace(0.0, 2.16, 40):
        w, h = np.interp(x, (0, 0.5, 0.95, 1.4, 1.8, 2.16), (0.60, 0.57, 0.46, 0.36, 0.28, 0.2)), np.interp(x, (0, 0.95, 2.16), (0.48, 0.38, 0.2))
        s.blob(ju(x, 0, 0.42), (r * 0.12, r * w, r * h), LB, U, pw=2.2, sc=22)
    for sd in (-1, 1):                                              # sutures, and the nostrils
        s.tube([ju(0.0, sd * 0.3, 0.86), ju(0.7, sd * 0.26, 0.82), ju(1.3, sd * 0.2, 0.68), ju(1.9, sd * 0.12, 0.6)], [1.5, 2.4, 2.4, 1.2], "lv_bone2", n=40)
        s.blob(ju(1.98, sd * 0.15, 0.5), (r * 0.12, r * 0.05, r * 0.06), "lv_dark", U)
    s.tube([ju(-0.2, 0, 0.92), ju(0.6, 0, 0.94), ju(1.4, 0, 0.74), ju(2.2, 0, 0.56)], [r * 0.12, r * 0.1, r * 0.07, 2], "lv_bone3", n=40)
    s.tube([ju(2.1, 0, 0.35), ju(2.42, 0, 0.2), ju(2.5, 0, -0.18)], [r * 0.24, r * 0.17, 1.4], LB, n=16)
    for x, w, h in ((0.1, 0.78, 0.3), (0.5, 0.7, 0.26), (0.95, 0.55, 0.22), (1.4, 0.4, 0.18), (1.75, 0.27, 0.16)):
        s.blob(jd(x, 0, -0.12), (r * 0.42, r * w, r * h), LV, D, pw=2.3, sc=20)
        s.blob(jd(x, 0, 0.06), (r * 0.4, r * w * 0.76, r * h * 0.7), ("fl", "fl3", "fl2"), D, pw=2.3)
        s.blob(ju(x, 0, -0.1), (r * 0.4, r * w * 0.76, r * h * 0.9), ("fl", "fl3", "fl2"), U, pw=2.3)
    s.blob(g(0.55, 0, -0.08), (r * 0.3, r * 0.52, r * 0.3), "lv_gold", A)
    s.blob(g(0.75, 0, -0.08), (r * 0.2, r * 0.34, r * 0.2), "lv_hot", A)
    s.light(g(1.3, 0, -0.1), r * 3.0, "#ffb638", 3.0)
    for sd in (-1, 1):
        for i in range(8):
            t = i / 7
            x, w = 0.45 + 1.6 * t, 0.74 - 0.5 * t
            q = r * (0.1 - 0.035 * t)
            s.tube([ju(x, sd * w, -0.02), ju(x + 0.05, sd * w * 1.02, -0.26), ju(x - 0.06, sd * w * 0.9, -0.56 + 0.18 * t)], [q, q * 0.8, 0.9], LB, n=10)
            if i < 7:
                s.tube([jd(x - 0.05, sd * w * 0.9, 0.02), jd(x, sd * w * 0.92, 0.22), jd(x - 0.1, sd * w * 0.8, 0.44)], [q * 0.9, q * 0.7, 0.9], LB, n=9)
        # eye deep under a brow
        s.blob(ju(0.62, sd * 0.68, 0.42), (r * 0.3, r * 0.16, r * 0.2), "lv_dark", U)
        s.blob(ju(0.68, sd * 0.76, 0.5), (r * 0.2, r * 0.13, r * 0.13), "lv_gold", U)
        s.blob(ju(0.74, sd * 0.82, 0.54), (r * 0.1, r * 0.08, r * 0.08), "lv_hot", U)
        s.light(ju(0.8, sd * 1.1, 0.5), r * 1.1, "#ffc050", 1.6)
        s.tube([ju(-0.1, sd * 0.62, 0.74), ju(0.35, sd * 0.74, 0.82), ju(0.95, sd * 0.6, 0.66)], [r * 0.12, r * 0.1, 1.6], LB, n=24)
        # antlers
        T = [ju(-0.1, sd * 0.5, 0.8), ju(-0.7, sd * 0.95, 1.5), ju(-1.5, sd * 1.35, 1.9), ju(-2.4, sd * 1.3, 2.5), ju(-3.1, sd * 1.0, 3.2)]
        E, K = smooth(T, [r * 0.17, r * 0.14, r * 0.11, r * 0.07, 1.4], 70)
        for i in range(69):
            s.bar(E[i], E[i + 1], K[i], LB, r2=K[i + 1])
        for i, (b, q) in enumerate(((16, 0.95), (29, 1.2), (43, 0.95), (55, 0.6))):
            v = U @ np.array((0.35, sd * 0.75, 0.75 if i % 2 else 0.35))
            s.tube([E[b], E[b] + v * r * q * 0.55, E[b] + (v + U @ np.array((-0.1, 0, 0.5))) * r * q], [K[b] * 0.8, K[b] * 0.55, 1.1], LB, n=18)
        # feelers off the jaw
        if feelers:
            s.tube([jd(1.0, sd * 0.5, -0.1), jd(1.3, sd * 1.1, -0.7), jd(0.7, sd * 1.7, -0.9), jd(-0.4, sd * 2.0, -0.5), jd(-1.5, sd * 2.5, -0.7)], [r * 0.08, r * 0.06, r * 0.05, r * 0.035, 1.3], LV, n=70)
            s.blob(jd(-1.5, sd * 2.5, -0.7), r * 0.09, "lv_gold")
        # gills: four lit slits
        for i in range(4 if feelers else 0):
            q = 1.03 - i * 0.02
            C = [g(-0.35 - i * 0.26, sd * math.sin(a) * q * 1.04, math.cos(a) * q * 1.04) for a in np.linspace(0.7, 2.0, 9)]
            s.tube(C, [1.5, r * 0.05, r * 0.07, r * 0.075, r * 0.075, r * 0.075, r * 0.07, r * 0.05, 1.5], "lv_gold", n=30)
    return ju


def scene_breach():
    nx, ny, nz = 900, 1210, 430
    s = Scene(nx, ny, nz)
    sea = 118
    s.sea = sea
    # up out of the cloud, over, and its jaws coming down at you
    top = [(-90, 960, 30), (40, 930, 130), (190, 840, 250), (372, 705, 316), (520, 590, 300), (560, 500, 270)]
    P, R, F = lev_body(s, top, [66, 70, 74, 74, 68, 60], back=lambda t: (-0.55 + 0.4 * t, 0.62 - 0.25 * t, 0.75), n=330)
    lev_head(s, P[-1], np.array((0.16, -0.95, 0.04)), 64, up=(0, 0.1, 1), gape=1.15)
    # great veiled fins
    for sd, i, sp in ((-1, 246, 1.0), (1, 240, 1.1)):
        A, p, r = F[i], P[i], R[i]
        rt = [P[i + k] + F[i + k][:, 1] * sd * R[i + k] * 0.9 for k in (26, 8, -12, -34)]
        out = A[:, 1] * sd
        up = np.array((0, 0, 1.0))
        tip = [p + out * 215 * sp + A[:, 0] * 70 + up * 66, p + out * 255 * sp - A[:, 0] * 30 + up * 42, p + out * 212 * sp - A[:, 0] * 130 + up * 6, p + out * 120 * sp - A[:, 0] * 190 - up * 26]
        sheet(s, rt, tip, VEIL, 520, bow=up * 30, scallop=0.2, rays=9, r=1.6)
        s.light(p + out * 170 + up * 60, 170, "#ffb040", 0.45)
    # the rest of it, looping through the cloud behind
    lev_body(s, [(520, 1080, 40), (610, 1040, 130), (716, 960, 176), (790, 860, 120), (816, 780, 30)], [58, 60, 56, 48, 40], n=170)
    lev_body(s, [(700, 520, 30), (770, 480, 100), (820, 400, 128), (812, 320, 90), (760, 270, 40)], [32, 28, 22, 15, 9], n=110)
    T = [np.array((760, 262, 70)), np.array((700, 236, 118)), np.array((640, 250, 150))]
    for sd in (-1, 1):                                                # tail fluke lifting out
        sheet(s, [(790, 300, 88), (770, 272, 84), (752, 262, 76)], [(720 + sd * 60, 190 + sd * 50, 170), (690 + sd * 60, 178 + sd * 46, 150), (680 + sd * 40, 200 + sd * 30, 120)], VEIL, 130, r=1.5, scallop=0.15, rays=5)
    del T
    # live wire between the antlers and out into the cloud
    h = P[-1]
    bolt(s, h + (-86, 170, 150), h + (92, 165, 150), 1.7, 5, 3)
    bolt(s, h + (-96, 130, 140), (300, 520, sea + 4), 2.0, 9, 4)
    bolt(s, h + (120, 130, 130), (806, 640, sea + 4), 2.0, 12, 4)
    cc, d = ship(s, 372, 196, 226, 70)
    shots(s, cc, d, P[284] + np.array((-52, -34, -6)), 3)
    r = np.random.default_rng(4)
    rocks(s, [np.array((r.random() * nx, 100 + r.random() * 1000, sea + 30 + 90 * r.random())) for _ in range(16)], DEEP, 3, (4, 20))
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    X, Y = np.mgrid[0:n[0], 0:n[1]].astype(float) * Q
    hgt = sea - 34 + noise2(n[0], n[1], 34, 21) * 66 + noise2(n[0], n[1], 13, 22) * 34
    for x, y, q, up in ((20, 900, 110, 84), (604, 1040, 70, 46), (806, 806, 66, 40), (712, 516, 52, 40), (770, 262, 40, 26)):     # thrown up round the body
        dd = np.hypot(X - x, Y - y) / q
        hgt = hgt + up * np.exp(-((dd - 0.95) / 0.42) ** 2)
    dd = np.hypot(X - 500, Y - 300)                                  # a ring rolling out under its head
    hgt = hgt + 34 * np.exp(-((dd - 250) / 26) ** 2) - 34 * np.exp(-(dd / 150) ** 2)
    N = _noise3(n, 15.0, 31, 5)
    Z = np.arange(n[2])[None, None] * Q
    D = np.clip((hgt[..., None] - Z) / 34 + (N - 0.5) * 5.2, 0, 1) * np.clip(1.15 - 0.004 * (sea - Z), 0.2, 1)
    wisps = np.clip(N - 0.56, 0, 1) * 0.5 * np.exp(-np.clip(Z - sea, 0, None) / 70.0)
    return s, dict(view=(450, 700), px=2, dens=(D + wisps + 0.004).astype(np.float32), thick=0.075, sun=(0.62, 0.5, 0.6), sunc=(1.7, 1.42, 1.3), amb=(0.26, 0.3, 0.46), fill=(0.22, 0.3, 0.42),
                   air_sun=(2.0, 1.12, 1.06), air_amb=(0.12, 0.22, 0.42), lamps=0.55, back=lambda W, H: sky(W, H, ("#0a1230", "#1d3a66", "#4a2458"), 9, 0.9))


def scene_reef():
    nx, ny, nz = 900, 1210, 400
    s = Scene(nx, ny, nz)
    s.sea = 60
    r = np.random.default_rng(6)
    # the spine lies along the way through, ribs standing up either side
    C, _ = smooth([(262, 470, 74), (330, 570, 74), (420, 680, 76), (520, 800, 78), (620, 930, 80), (690, 1070, 80), (720, 1240, 80)], 1, 240)
    for i in range(12, 238, 11):
        d = C[min(i + 2, 239)] - C[i - 2]
        A = aim(d)
        s.blob(C[i], (15, 25, 19), OLD, A, pw=2.8, rough=3)
        s.blob(C[i] - (0, 0, 8), (8, 44, 7), OLD, A, pw=2.6, rough=2)
        s.blob(C[i] + (0, 0, 17), (5, 6, 20), OLD, A, pw=2.4, rough=1.5)
        s.bar(C[i - 4], C[i], 13, OLD, rough=2)
    before = s.g.copy()                                             # its skull: you came in through the jaws
    d = np.array((-0.30, -0.95, 0.0))
    o = C[0] + np.array((0, 0, 34))
    lit = len(s.lights)
    lev_head(s, o, d, 74, up=(0, 0.1, 1), gape=1.1, feelers=False)
    del s.lights[lit:]
    new = s.g != before
    lut = np.arange(1024, dtype=np.uint16)
    for a, b in (("lv_hide", "old"), ("lv_hide2", "old2"), ("lv_hide3", "old3"), ("lv_bone", "old"), ("lv_bone2", "old2"), ("lv_bone3", "old3"), ("fl", "old2"), ("fl2", "old2"), ("fl3", "old"),
                 ("lv_gold", "coral2"), ("lv_hot", "coral"), ("lv_dark", "lv_dark")):
        lut[M[a]] = M[b]
    s.g[new] = lut[s.g[new]]
    del before, new
    A = aim(d)
    for sd in (-1, 1):
        s.light(o + A @ np.array((60, sd * 100, 100)), 150, "#34e0c0", 2.0)
    s.light(o + A @ np.array((150, 0, 30)), 260, "#34e0c0", 0.9)
    tips = []
    for k, i in enumerate(range(36, 236, 30)):
        d = C[min(i + 2, 239)] - C[i - 2]
        A = aim(d)
        sz = 1.0 + 0.22 * math.sin(math.pi * i / 239)
        for sd in (-1, 1):
            v = lambda y, z, x=0: C[i] + A @ np.array((x, sd * y * sz, z * sz), float)  # noqa: E731
            J = [v(14, 4), v(92, -6, 6), v(158, 60, 4), v(166, 152, -8), v(130, 226, -34), v(84, 282, -70)]
            full = 1.0
            if (k * 2 + (sd > 0)) in (5, 10, 13):
                full = 0.62                                       # some are broken short
            E, K = smooth(J, [19, 17, 14, 11, 7.5, 1.6], 90)
            m = int(89 * full)
            for q in range(m):
                s.bar(E[q], E[q + 1], K[q] * 1.05, OLD, r2=K[q + 1] * 1.05, rough=0.7, sc=20)
            for b in range(16, m - 6, 9):                          # what has grown on them
                if r.random() < 0.36:
                    p = E[b]
                    u = (0.4 * r.normal(), 0.4 * r.normal(), 1)
                    for _ in range(6):
                        w = np.array(u) + r.normal(0, 0.6, 3)
                        w /= np.linalg.norm(w)
                        L = 10 + 20 * r.random()
                        s.tube([p + w * K[b] * 0.7, p + w * (K[b] + L * 0.5) + r.normal(0, 2.5, 3), p + w * (K[b] + L)], [2.8, 2.1, 1.4], ("coral2", "coral", "coral2"), n=9)
                        s.blob(p + w * (K[b] + L), 2.7, "coral3")
                    if r.random() < 0.75:
                        s.light(p + np.array((0, -10, 26)), 95, "#34e0c0", 1.7)
            tips.append(E[m])
    # hulls that did not fit, caught in the ribs
    s.stamp("vx_ship_packhorse", 236, 800, 120, 205, k=0.6)
    s.stamp("vx_ship_stevedore", 742, 800, 110, 118, k=0.55)
    # small lit eels asleep along the spine, one awake
    for x, y, z, a, q in ((640, 700, 190, 2.2, 1.0), (530, 1010, 190, 1.2, 1.1), (150, 640, 170, 2.0, 0.9), (720, 960, 236, 0.2, 1.0)):
        T = [np.array((x, y, z)) + q * np.array((math.cos(a) * t * 15 - math.sin(a) * 16 * math.sin(t * 1.15), math.sin(a) * t * 15 + math.cos(a) * 16 * math.sin(t * 1.15), 5 * math.cos(t))) for t in range(8)]
        s.tube(T, [2, 5, 6.4, 7, 6.4, 5, 3.4, 1.2], LV, n=60)
        E, _ = smooth(T, 1, 60)
        for e in range(6, 56, 5):
            s.blob(E[e] + (0, 0, 6), 2.0, "lv_gold")
        s.light(T[3] + (0, 0, 16), 90, "#ffb638", 1.6)
    cc, d = ship(s, 378, 790, 172, 50, "vx_ship_kestrel")
    s.light(cc + d * 90, 130, "#fff2d8", 1.7)
    # and under it all, far down, the living one going by
    lev_body(s, [(960, 330, 6), (800, 360, 14), (640, 330, 18), (520, 230, 18), (430, 120, 12), (330, 0, 4)], [30, 40, 44, 42, 34, 20], n=220, sails=False)
    for x, y in ((800, 360), (640, 330), (520, 230)):
        s.light((x, y, 70), 190, "#ffb638", 2.6)
    bolt(s, (120, 980, 70), (330, 1050, 90), 2.2, 6, 4)
    bolt(s, (850, 900, 60), (800, 1100, 90), 2.0, 8, 4)
    rocks(s, [np.array((r.random() * nx, r.random() * ny, 60 + 200 * r.random())) for _ in range(26)], OLD, 3, (3, 13))
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    N = _noise3(n, 17.0, 41, 5)
    Z = np.arange(n[2])[None, None] * Q
    hgt = 44 + noise2(n[0], n[1], 30, 23) * 74 + noise2(n[0], n[1], 12, 24) * 30 - 24
    D = np.clip((hgt[..., None] - Z) / 40 + (N - 0.5) * 5.0, 0, 1) * 0.7
    W = np.clip(N - 0.5, 0, 1) * 0.55 * np.exp(-np.clip(Z - 60, 0, None) / 90.0)
    return s, dict(view=(440, 720), px=2, dens=(D + W + 0.006).astype(np.float32), thick=0.07, sun=(-0.6, 0.5, 0.62), sunc=(1.35, 1.2, 1.35), amb=(0.2, 0.26, 0.42), fill=(0.18, 0.28, 0.4),
                   air_sun=(1.25, 0.72, 1.3), air_amb=(0.03, 0.2, 0.34), lamps=0.6, back=lambda W, H: sky(W, H, ("#081028", "#17305c", "#3c1f52"), 12, 0.9))


def scene_gullet():
    nx, ny, nz = 880, 900, 330
    s = Scene(nx, ny, nz)
    X, Y = np.mgrid[0:nx, 0:ny].astype(float)
    mid = 420 + 34 * np.sin(X / 130.0 + 0.4)
    q = np.abs(Y - mid)
    wid = 176 + 16 * np.cos(X * math.tau / 86.0) + 74 * np.exp(-((X - 690) / 150) ** 2)
    t = np.clip((q - wid * 0.42) / (wid * 0.62), 0, 1.4)
    fold = 6 * np.cos(X * math.tau / 86.0) + noise2(nx, ny, 26, 3) * 9 + 3.5 * np.sin(q * 0.32 + 4 * noise2(nx, ny, 60, 5))
    H = 24 + fold + 200 * t ** 1.7 * np.where(Y > mid, 1.25, 0.5)
    s.ground(np.clip(H, 1, nz - 40), FL, "fl2", sc=40)
    r = np.random.default_rng(9)
    cy = lambda x: 420 + 34 * math.sin(x / 130.0 + 0.4)  # noqa: E731
    for x in range(26, nx, 86):                                      # ribs lying on the walls, their tips free over the way
        w = 192 + 74 * math.exp(-((x - 690) / 150) ** 2)
        for sd in (-1, 1):
            J = []
            for a in np.linspace(0.16, 0.86, 12):
                y = cy(x) + sd * a * w
                J.append((x + 26 - 58 * a * a, y, s.at(x, y) + 5))
            e = np.array(J[-1])
            J += [tuple(e + (-3, sd * 4, 40)), tuple(e + (-8, -sd * 22, 84)), tuple(e + (-14, -sd * 62, 112))] if sd > 0 else [tuple(e + (-4, 8, 30)), tuple(e + (-10, 34, 52))]
            m = len(J)
            s.tube(J, [3 + 8 * math.sin(math.pi * min(1, 0.1 + 0.9 * i / (m - 1))) ** 0.7 for i in range(m)], LB, n=110, rough=0.6, sc=18)
    for k in range(6):                                               # lit veins, all running to the heart
        a = -0.62 + 1.5 * k / 5
        for x in np.arange(0, 650, 1.6):
            y = cy(x) + a * 176 * (1 - 0.75 * (x / 660) ** 4) + 4 * math.sin(x / 47 + k * 2) + 1.5 * math.sin(x / 13 + k)
            z = s.at(x, y)
            s.blob((x, y, z), (2.6, 3.6, 3.0), "lv_dim")
            s.blob((x, y, z + 2), (2.2, 1.7, 2.0), "lv_gold")
    for x in range(60, 640, 95):
        s.light((x, 470, 120), 190, "#ff9a3a", 0.95)
    # the heart, slung between eight cords, plates of bone half shut over it
    h = np.array((700.0, 432.0, 158.0))
    for a in np.linspace(0, math.tau, 8, endpoint=False):
        v = np.array((math.cos(a) * 0.55, math.sin(a), 0.55 * math.sin(a * 2) - 0.1))
        s.tube([h + v * 60, h + v * 130 + (0, 0, -18), h + v * 236 + (0, 0, -8)], [13, 6, 11], ("fl3", "fl_rim", "fl"), n=50, rough=1.5)
    s.blob(h, (70, 76, 74), ("ht", "ht3", "ht2"), rough=5, sc=22)
    for i in range(16):
        a, b = i * 2.399, math.acos(1 - 2 * (i + 0.5) / 16)
        v = np.array((math.cos(a) * math.sin(b), math.sin(a) * math.sin(b), math.cos(b)))
        w = np.cross(v, (0.3, 0.5, 0.8))
        s.tube([h + v * 80, h + (v + w * 0.5) / np.linalg.norm(v + w * 0.5) * 82, h + (v + w * 1.2) / np.linalg.norm(v + w * 1.2) * 78], [9, 7, 3], ("fl3", "fl", "fl3"), n=30)
    for a in np.linspace(0.35, math.tau + 0.35, 6, endpoint=False):    # bone talons half shut over it
        v = np.array((0, math.cos(a), math.sin(a)))
        s.tube([h + (92, 0, 0), h + v * 74 + (62, 0, 0), h + v * 108 + (0, 0, 0), h + v * 86 + (-64, 0, 0), h + v * 46 + (-96, 0, 0)], [22, 19, 14, 9, 1.6], LB, n=70)
    s.light(h + (-130, -50, 60), 420, "#ffa038", 1.9)
    s.light(h + (0, 0, 180), 300, "#ffc070", 0.9)
    cc, d = ship(s, 300, 372, 150, 6, "vx_ship_kestrel")
    shots(s, cc, d, h + np.array((-78, -8, 6)), 4)
    for i in range(44):                                              # sparks of it adrift
        p = np.array((r.random() * nx, 420 + r.normal(0, 100), 90 + 170 * r.random()))
        s.blob(p, 1.4 + 1.8 * r.random(), ("lv_gold", "lv_hot", "lv_gold"))
    n = (nx // Q + 1, ny // Q + 1, nz // Q + 1)
    N = _noise3(n, 20.0, 51, 4)
    return s, dict(view=(440, 590), px=2, dens=(np.clip(N - 0.38, 0, 1) * 0.6 + 0.03).astype(np.float32), thick=0.011, sun=(-0.4, 0.4, 0.82), sunc=(0.55, 0.5, 0.62), amb=(0.2, 0.15, 0.24), fill=(0.2, 0.15, 0.24),
                   air_sun=(0.35, 0.2, 0.3), air_amb=(0.05, 0.02, 0.05), shade_min=0.3, size=(1680, 1080), back=lambda W, H: sky(W, H, ("#050308", "#1a0a18", "#1a0a18"), 12, 0.3))


SCENES = {"core": scene_core, "crack": scene_crack, "breach": scene_breach, "reef": scene_reef, "gullet": scene_gullet}

if __name__ == "__main__":
    out = sys.argv[1]
    for nm in [a for a in sys.argv[2:] if not a.startswith("--")] or list(SCENES):
        s, kw = SCENES[nm]()
        size = kw.pop("size", (1680, 1380))
        if "--draft" in sys.argv:
            size, kw["px"] = (size[0] // 2, size[1] // 2), kw["px"] // 2
        shoot(s, os.path.join(out, nm + ".png"), size=size, **kw)
        print(nm, flush=True)
