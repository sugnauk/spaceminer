"""Design pictures of things too big for one model sheet: a whole scene in one
grid of fine voxels (half a world voxel, the size the game draws), lit and seen
from the on-foot camera's own angle. For showing a design before it is built;
nothing here is exported to the game.

    s = Scene(620, 640, 280)
    s.ground(height, ("ter_sand", "ter_dirt", "ter_path"))
    s.stamp("vx_fl_dead", 80, 200)                 # any model the game has
    s.bar((x, y, z), (x, y, z), r, "rusty", r2=4)  # or shapes: bar, blob, tube
    s.render("out.png", ...)

Coordinates are fine cells: x right, y up the picture, z up. You stand 52 tall.
"""
import json
import math
import os

import numba as nb
import numpy as np
from PIL import Image, ImageFilter

import voxlib

M = dict(voxlib.M)
RGB = np.zeros((1024, 3), np.float32)
EMIT = np.zeros(1024, np.float32)
METAL = np.zeros(1024, np.float32)
for _i, (_n, _c, _e, _m) in list(enumerate(voxlib.MATERIALS)) + [(voxlib.LIQ0 + k, q) for k, q in enumerate(voxlib.LIQUIDS)]:
    RGB[_i] = [(v / 255.0) for v in voxlib.hex_rgb(_c)]
    EMIT[_i], METAL[_i] = _e, _m

FREE = list(range(256, 1024))


def mat(name, col=None, emit=0.0, metal=0.0):
    """A new colour (or a change to one the palette has)."""
    if name not in M:
        M[name] = FREE.pop(0)
    i = M[name]
    if col:
        RGB[i] = [v / 255.0 for v in voxlib.hex_rgb(col)]
        EMIT[i], METAL[i] = emit, metal
    return i


@nb.njit(cache=True, inline="always")
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 1274126177 + s * 1103515245) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


@nb.njit(cache=True)
def vn(x, y, z, s):
    i, j, k = math.floor(x), math.floor(y), math.floor(z)
    fx, fy, fz = x - i, y - j, z - k
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)
    r = 0.0
    for a in range(2):
        for b in range(2):
            for c in range(2):
                r += _h(i + a, j + b, k + c, s) * (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
    return r


@nb.njit(cache=True, inline="always")
def _pick(m, x, y, z, sc, s):
    """Three tones of a stuff, in patches and flecks."""
    if m[0] == m[1] and m[0] == m[2]:
        return m[0]
    n = 0.62 * vn(x / sc, y / sc, z / sc, s) + 0.38 * _h(int(x), int(y), int(z), s + 9)
    return m[1] if n > 0.6 else (m[2] if n < 0.38 else m[0])


@nb.njit(cache=True, parallel=True)
def _bar(G, a, b, r1, r2, m, sc, seed, rough, mode, flat):
    v = b - a
    vv = max((v * v).sum(), 1e-9)
    R = max(r1, r2) + rough + 1
    lo = np.floor(np.minimum(a, b) - R).astype(np.int64)
    hi = np.ceil(np.maximum(a, b) + R).astype(np.int64) + 1
    for x in nb.prange(max(lo[0], 0), min(hi[0], G.shape[0])):
        for y in range(max(lo[1], 0), min(hi[1], G.shape[1])):
            for z in range(max(lo[2], 0), min(hi[2], G.shape[2])):
                if mode == 1 and G[x, y, z] != 0:
                    continue
                if mode == 2 and G[x, y, z] == 0:
                    continue
                px, py, pz = x + 0.5 - a[0], y + 0.5 - a[1], z + 0.5 - a[2]
                t = min(1.0, max(0.0, (px * v[0] + py * v[1] + pz * v[2]) / vv))
                dx, dy, dz = px - t * v[0], py - t * v[1], (pz - t * v[2]) * flat
                r = r1 + (r2 - r1) * t
                if rough > 0:
                    r += rough * 2 * (vn(x / 6.0, y / 6.0, z / 6.0, seed) - 0.5)
                if r > 0 and dx * dx + dy * dy + dz * dz <= r * r:
                    G[x, y, z] = _pick(m, x, y, z, sc, seed)


@nb.njit(cache=True, parallel=True)
def _blob(G, c, A, rad, pw, m, sc, seed, rough, mode, cut):
    """A superellipsoid: A rows are its own axes; pw 2 round, 8 boxy; cut: its
    own-axis limits lo/hi (-1..1), so half shells and slabs."""
    R = np.sqrt((A[0] * rad[0]) ** 2 + (A[1] * rad[1]) ** 2 + (A[2] * rad[2]) ** 2) * (1.0 if pw <= 2 else 1.75) + rough + 1
    lo, hi = np.floor(c - R).astype(np.int64), np.ceil(c + R).astype(np.int64) + 1
    for x in nb.prange(max(lo[0], 0), min(hi[0], G.shape[0])):
        for y in range(max(lo[1], 0), min(hi[1], G.shape[1])):
            for z in range(max(lo[2], 0), min(hi[2], G.shape[2])):
                if mode == 1 and G[x, y, z] != 0:
                    continue
                if mode == 2 and G[x, y, z] == 0:
                    continue
                px, py, pz = x + 0.5 - c[0], y + 0.5 - c[1], z + 0.5 - c[2]
                u = (px * A[0, 0] + py * A[0, 1] + pz * A[0, 2]) / rad[0]
                v = (px * A[1, 0] + py * A[1, 1] + pz * A[1, 2]) / rad[1]
                w = (px * A[2, 0] + py * A[2, 1] + pz * A[2, 2]) / rad[2]
                if u < cut[0] or u > cut[1] or v < cut[2] or v > cut[3] or w < cut[4] or w > cut[5]:
                    continue
                q = (abs(u) ** pw + abs(v) ** pw + abs(w) ** pw) ** (1.0 / pw)
                if rough > 0:
                    q -= rough * 2 * (vn(x / 9.0, y / 9.0, z / 9.0, seed) - 0.5) / min(rad[0], rad[1], rad[2])
                if q <= 1.0:
                    G[x, y, z] = _pick(m, x, y, z, sc, seed)


@nb.njit(cache=True, parallel=True)
def _ground(G, H, T, D):
    for x in nb.prange(G.shape[0]):
        for y in range(G.shape[1]):
            h = min(int(H[x, y]), G.shape[2])
            for z in range(h):
                G[x, y, z] = T[x, y] if z >= h - 2 else D[x, y]


@nb.njit(cache=True, parallel=True)
def _stamp(G, S, tr, cx, cy, z0, c, s, k):
    r = int(math.hypot(S.shape[0], S.shape[1]) * 0.5 * k) + 2
    for x in nb.prange(max(0, int(cx) - r), min(G.shape[0], int(cx) + r)):
        for y in range(max(0, int(cy) - r), min(G.shape[1], int(cy) + r)):
            dx, dy = (x + 0.5 - cx) / k, (y + 0.5 - cy) / k
            i = math.floor(dx * c + dy * s + S.shape[0] * 0.5)
            j = math.floor(-dx * s + dy * c + S.shape[1] * 0.5)
            if i < 0 or j < 0 or i >= S.shape[0] or j >= S.shape[1]:
                continue
            for z in range(int(S.shape[2] * k)):
                m = S[i, j, int(z / k)]
                if m and 0 <= z + z0 < G.shape[2]:
                    G[x, y, z + z0] = tr[m]


@nb.njit(cache=True, inline="always")
def _solid(G, x, y, z):
    return 0 <= x < G.shape[0] and 0 <= y < G.shape[1] and 0 <= z < G.shape[2] and G[x, y, z] != 0


@nb.njit(cache=True, parallel=True, fastmath=True)
def _render(G, S, W, H, px, ox, oy, st, ct, sun, sunc, amb, fill, rgb, emit, metal, lights, shade_min, top, water):
    out = np.zeros((H, W, 3), np.float32)
    glow = np.zeros((H, W, 3), np.float32)
    depth = np.zeros((H, W), np.float32)
    NX, NY, NZ = G.shape
    k = st / ct
    dirs = np.empty((14, 3))
    for i in range(14):
        a = i * 2.399963
        zz = 0.15 + 0.8 * (i + 0.5) / 14
        r = math.sqrt(1 - zz * zz)
        dirs[i] = (math.cos(a) * r, math.sin(a) * r, zz)
    for v in nb.prange(H):
        for u in range(W):
            fx = ox + u / px
            x = int(math.floor(fx))
            if x < 0 or x >= NX:
                continue
            gy = oy - v / px / ct                     # where this pixel meets z = 0
            z = float(top)
            y = gy - z * k                            # up the ray toward the camera
            hit = False
            side = False
            iy, iz = int(math.floor(y)), top - 1
            while iz >= 0 and iy < NY:
                if iy >= 0 and G[x, iy, iz] != 0:
                    hit = True
                    break
                # next: the wall at iy+1 or the floor at iz
                zy = (gy - (iy + 1)) / k               # height where the ray reaches y = iy+1
                if zy > iz:
                    iy += 1
                    side = True
                    z = zy
                else:
                    z = float(iz)
                    iz -= 1
                    side = False
            if not hit:
                continue
            m = G[x, iy, iz]
            hy = float(iy) if side else gy - z * k
            # shape from the voxels round it, so big round things read round
            nx = ny = nz = 0.0
            for a in range(-3, 4):
                for b in range(-3, 4):
                    for c in range(-3, 4):
                        if a * a + b * b + c * c <= 10 and _solid(G, x + a, iy + b, iz + c):
                            nx -= a
                            ny -= b
                            nz -= c
            q = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            nx, ny, nz = nx / q, ny / q, nz / q
            w = 0.62
            nx, ny, nz = nx * w, ny * w - (0.38 if side else 0), nz * w + (0 if side else 0.38)
            # the bevel every voxel has
            if px >= 3:
                e = 1.0 / px
                f1 = fx - x
                if f1 < e and not _solid(G, x - 1, iy, iz + (0 if side else 0)):
                    nx -= 0.35
                if f1 > 1 - e and not _solid(G, x + 1, iy, iz):
                    nx += 0.35
            q = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            nx, ny, nz = nx / q, ny / q, nz / q
            p0, p1, p2 = fx + nx * 0.9, hy + ny * 0.9 - (0.05 if side else 0), z + (0.05 if not side else 0) + nz * 0.9
            occ = 0.0
            for i in range(14):
                dd = dirs[i]
                t = 1.2
                while t < 30:
                    if _solid(G, int(p0 + dd[0] * t), int(p1 + dd[1] * t), int(p2 + dd[2] * t)):
                        occ += 1 - t / 34.0
                        break
                    t *= 1.32
            ao = 1 - occ / 14.0
            ao = ao * ao * 0.55 + ao * 0.45
            sh = 1.0
            dl = nx * sun[0] + ny * sun[1] + nz * sun[2]
            if dl > 0:
                hits = 0
                for i in range(3):
                    j1 = (_h(x, iy, iz, 40 + i) - 0.5) * 0.045
                    j2 = (_h(x, iy, iz, 50 + i) - 0.5) * 0.045
                    sx, sy, sz = sun[0] + j1, sun[1] + j2, sun[2]
                    t = 1.5
                    while True:
                        c = p2 + sz * t
                        if c >= S.shape[2]:
                            break
                        if _solid(S, int(p0 + sx * t), int(p1 + sy * t), int(c)):
                            hits += 1
                            break
                        t += 0.9
                sh = 1 - hits / 3.0
            sh = shade_min + (1 - shade_min) * sh
            fl = max(0.0, nx * 0.18 - ny * 0.72 + nz * 0.55)
            jit = 0.93 + 0.14 * _h(x, iy, iz, 3)
            if m >= 154 and m <= 161:
                jit = 1.0
            for ch in range(3):
                al = rgb[m, ch] * jit
                al = al ** 1.25
                L = amb[ch] * (0.25 + 0.95 * ao) + fill[ch] * fl * ao + sunc[ch] * max(dl, 0.0) * sh
                L += sunc[ch] * metal[m] * max(0.0, 0.5 * nz + dl * 0.6) ** 14 * 0.6 * sh
                for i in range(lights.shape[0]):
                    lx, ly, lz = lights[i, 0] - p0, lights[i, 1] - p1, lights[i, 2] - p2
                    d = math.sqrt(lx * lx + ly * ly + lz * lz) + 1e-3
                    if d < lights[i, 3]:
                        at = (1 - d / lights[i, 3]) ** 2
                        L += lights[i, 4 + ch] * at * max(0.0, 0.25 + 0.75 * (nx * lx + ny * ly + nz * lz) / d) * (0.35 + 0.65 * ao)
                c0 = al * L
                if emit[m] > 0:
                    e2 = min(emit[m], 1.6)
                    c0 = c0 * 0.4 + al * e2 * (0.85 + 0.3 * _h(x, iy, iz, 8))
                    glow[v, u, ch] = al * e2
                out[v, u, ch] = c0
            depth[v, u] = z
    return out, glow, depth


_cache = {}


def model(name):
    """A game model's own voxels, as cells of half a voxel, y up the picture."""
    if name not in _cache:
        f = os.path.join(voxlib.OUT, name)
        man = json.load(open(f + ".json"))
        im = np.asarray(Image.open(f + ".png").convert("RGBA"))
        w, d, p = man["w"], man["depth"], man["pad"]
        g = np.zeros((w, man["h"], d), np.uint8)
        for z in range(d):
            sl = im[:, w * (1 + z):w * (2 + z)]
            g[:, :, z] = np.where(sl[:, :, 3] > 127, sl[:, :, 0], 0)[::-1].T
        if man.get("fine", 1.0) == 1.0:
            g = g.repeat(2, 0).repeat(2, 1).repeat(2, 2)
        _cache[name] = g[p:-p, p:-p].copy()
    return _cache[name]


class Frame:
    """Somewhere to build at: an origin, a heading, a lean."""

    def __init__(self, o, yaw=0.0, pitch=0.0, roll=0.0, k=1.0):
        a, b, c = (math.radians(v) for v in (yaw, pitch, roll))
        Rz = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
        Ry = np.array([[math.cos(b), 0, -math.sin(b)], [0, 1, 0], [math.sin(b), 0, math.cos(b)]])
        Rx = np.array([[1, 0, 0], [0, math.cos(c), -math.sin(c)], [0, math.sin(c), math.cos(c)]])
        self.R, self.o, self.k = Rz @ Ry @ Rx, np.array(o, float), k

    def p(self, x, y, z):
        return self.o + self.R @ (np.array((x, y, z), float) * self.k)

    def d(self, x, y, z):
        return self.R @ np.array((x, y, z), float)


class Scene:
    def __init__(self, nx, ny, nz):
        self.g = np.zeros((nx, ny, nz), np.uint16)
        self.shadow = None
        self.lights = []
        self.H = np.zeros((nx, ny))
        self.seed = 1

    def _m(self, m):
        m = (m,) if isinstance(m, (str, int)) else tuple(m)
        m = [M[q] if isinstance(q, str) else q for q in m]
        return np.array((m + [m[0]] * 2)[:3] if len(m) < 3 else m[:3], np.uint16)

    def bar(self, a, b, r, m, r2=None, sc=5.0, rough=0.0, mode=0, flat=1.0):
        self.seed += 1
        _bar(self.g, np.asarray(a, float), np.asarray(b, float), float(r), float(r if r2 is None else r2), self._m(m), sc, self.seed % 7, float(rough), mode, float(flat))

    def tube(self, pts, rs, m, n=None, **kw):
        """A smooth body through points; rs its radius at each."""
        P, R = smooth(pts, rs, n or 6 * len(pts))
        for i in range(len(P) - 1):
            self.bar(P[i], P[i + 1], R[i], m, r2=R[i + 1], **kw)
        return P, R

    def blob(self, c, r, m, f=None, pw=2.0, sc=6.0, rough=0.0, mode=0, cut=(-9, 9, -9, 9, -9, 9)):
        """f: a Frame or a 3x3 whose columns are the blob's axes."""
        self.seed += 1
        A = np.eye(3) if f is None else np.ascontiguousarray((f.R if isinstance(f, Frame) else np.asarray(f, float)).T)
        _blob(self.g, np.asarray(c, float), A, np.asarray(r, float) * np.ones(3), float(pw), self._m(m), sc, self.seed % 7, float(rough), mode, np.array(cut, float))

    def ground(self, H, top, deep="rock2", sc=26.0, seed=5):
        nx, ny = self.g.shape[:2]
        self.H = np.clip(np.broadcast_to(H, (nx, ny)), 1, None)
        n = noise2(nx, ny, sc, seed) * 0.6 + noise2(nx, ny, sc / 5, seed + 1) * 0.25 + np.random.default_rng(seed).random((nx, ny)) * 0.15
        q = np.quantile(n, np.linspace(0, 1, len(top) + 1)[1:-1])
        T = np.array([M[t] for t in top], np.uint16)[np.digitize(n, q)]
        self.T = T
        _ground(self.g, self.H.astype(np.int64), T, np.full((nx, ny), M[deep], np.uint16))

    def at(self, x, y):
        return int(self.H[min(max(int(x), 0), self.H.shape[0] - 1), min(max(int(y), 0), self.H.shape[1] - 1)])

    def stamp(self, name, x, y, z=None, yaw=0.0, swap=None, k=1.0, grid=None):
        S = model(name) if grid is None else grid
        tr = np.arange(256, dtype=np.uint16)
        for a, b in (swap or {}).items():
            tr[M[a]] = M[b]
        a = math.radians(yaw)
        _stamp(self.g, S, tr, float(x), float(y), self.at(x, y) if z is None else int(z), math.cos(a), math.sin(a), float(k))

    def you(self, x, y, yaw, z=None, key="bastion", legs="idle", gun="rifle"):
        """You, in armour with a rifle up."""
        sw = {"orange": "you_a", "orange2": "you_b"}
        z = self.at(x, y) if z is None else z
        for n in ("vx_chr_body_rifle", "vx_chr_legs_%s_%s" % (key, legs), "vx_chr_torso_" + key, "vx_chr_arms_%s_rifle" % key, "vx_chr_gun_" + gun, "vx_chr_helmet_" + key):
            self.stamp(n, x, y, z, yaw, sw)

    def light(self, p, r, col, k=1.0):
        c = [v / 255.0 * k for v in voxlib.hex_rgb(col)]
        self.lights.append([*p, r, *c])

    def render(self, out, px=3, view=None, size=None, sun=(-0.55, 0.5, 0.67), sunc=(1.5, 1.38, 1.18), amb=(0.34, 0.4, 0.52), fill=(0.34, 0.35, 0.38),
               shade_min=0.0, haze=None, bloom=0.55, tilt=42.0, gamma=0.86):
        """view: (x, y) the ground point in the middle; size: picture px."""
        W, H = size
        t = math.radians(tilt)
        st, ct = math.sin(t), math.cos(t)
        ox, oy = view[0] - W / 2 / px, view[1] + H / 2 / px / ct
        sun = np.array(sun, float) / np.linalg.norm(sun)
        zs = np.nonzero(self.g.any(axis=(0, 1)))[0]
        L = np.array(self.lights, float).reshape(-1, 7)
        col, glow, depth = _render(self.g, self.g if self.shadow is None else self.shadow, W, H, float(px), float(ox), float(oy), st, ct, sun, np.array(sunc, float), np.array(amb, float),
                                   np.array(fill, float), RGB.astype(float), EMIT.astype(float), METAL.astype(float), L, float(shade_min), int(zs[-1]) + 1, 0)
        if haze:                                              # colour, strength at the ground, height it thins over
            c, k, h = haze
            f = (k * np.exp(-depth / h))[..., None]
            col = col * (1 - f) + np.array([v / 255.0 for v in voxlib.hex_rgb(c)]) * f
        if bloom:
            g = Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).resize((W // 4, H // 4), Image.BILINEAR)
            b = sum(np.asarray(g.filter(ImageFilter.GaussianBlur(r)).resize((W, H), Image.BILINEAR), np.float32) / 255.0 * k for r, k in ((3, 0.9), (10, 0.9), (30, 0.8)))
            col = col + b * bloom
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
        vig = 1 - 0.22 * np.clip(np.hypot((xx - W / 2) / W * 1.3, (yy - H / 2) / H * 1.3) - 0.3, 0, 1) ** 1.3 * 1.6
        col = col * vig[..., None]
        col = 1.12 * col / (1 + 0.16 * col)                    # soft shoulder
        img = Image.fromarray((np.clip(col, 0, 1) ** gamma * 255).astype(np.uint8))
        if out:
            img.save(out)
        self.ox, self.oy, self.px, self.ct, self.st = ox, oy, px, ct, st
        return img

    def spot(self, x, y, z):
        """Where a point lands in the last picture."""
        return (x - self.ox) * self.px, (self.oy - y) * self.ct * self.px - z * self.st * self.px


mat("you_a", "#e0631c")
mat("you_b", "#b84a16")


def smooth(pts, rs, n):
    P = np.array(pts, float)
    R = np.array(rs, float) if np.ndim(rs) else np.full(len(P), float(rs))
    Q = np.column_stack([P, R])
    Q = np.vstack([2 * Q[0] - Q[1], Q, 2 * Q[-1] - Q[-2]])
    o = []
    for t in np.linspace(0, len(P) - 1, n):
        i = min(int(t), len(P) - 2)
        f = t - i
        a, b, c, d = Q[i], Q[i + 1], Q[i + 2], Q[i + 3]
        o.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    o = np.array(o)
    return o[:, :3], np.maximum(o[:, 3], 0.4)


def noise2(nx, ny, sc, seed):
    rng = np.random.default_rng(seed)
    a = rng.random((int(nx / sc) + 3, int(ny / sc) + 3))
    x, y = np.arange(nx) / sc, np.arange(ny) / sc
    i, j = x.astype(int), y.astype(int)
    f, g = x - i, y - j
    f, g = (f * f * (3 - 2 * f))[:, None], (g * g * (3 - 2 * g))[None]
    return (a[i][:, j] * (1 - f) + a[i + 1][:, j] * f) * (1 - g) + (a[i][:, j + 1] * (1 - f) + a[i + 1][:, j + 1] * f) * g


def aim(d, up=(0, 0, 1)):
    """Axes (columns) for something pointing along d, its back towards up."""
    d = np.asarray(d, float)
    d = d / np.linalg.norm(d)
    s = np.cross(up, d)
    s = s / max(np.linalg.norm(s), 1e-6)
    return np.column_stack([d, s, np.cross(d, s)])
