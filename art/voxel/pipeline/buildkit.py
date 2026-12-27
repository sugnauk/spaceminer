"""Parts for drawing buildings: wall and roof textures, windows, roofs of
every shape and what stands on them. city_houses.py puts them together; use
the same parts for outposts, stations and bases.

    from buildkit import Build
    b = Build(116, 92, 130, "h_neon", seed=4)     # one cell = one world unit
    b.block(-50, 50, -40, 40, 4, 100, b.brick("a", "b", "c", "mortar"))
    b.windows(-50, 50, -40, 4, 3, kind="arch")
    b.hip(-54, 54, -44, 44, 100, 26, b.pantile("r", "r2", "dark"))
    b.cut(0)                                       # a raised part starts here
    b.save("vx_ho_neon_gate")

Cells are 1 world unit (2/3 of a world voxel, manifest "fine"): x = east,
+y = NORTH, z = up. All boxes are half open: x0 <= x < x1. The camera sees
tops and SOUTH faces and never turns, so only those are worked on, and
save() leaves out what no one can see: it cuts the model into slabs from
south to north at every cut(y), each no taller and no deeper than what shows,
and lists them in the manifest ("cuts": [model, east, south, up]), which
voxel.gd put() draws as one. A front may rise 134 cells before it steps back.

A texture is a function (w, h, u0, v0) -> (materials, relief): ids for every
cell of a wall (u along it, v up) or roof (u east, v north), and how far each
one stands out (0 or 1). `paint` materials ("orange", "orange2") take the
colour the game gives the house (art/houses.gd).
"""
import json
import math
import os
import random

import numpy as np

import voxlib as V

M = V.M
FINE = 2.0 / 3.0
TAN = 0.9                         # the on-foot camera, 42 degrees
SUN = (-0.55, 0.6, 0.58)          # toward the sun, y north
PAINT, TRIM = "orange", "orange2"
STOREY = 32


def mid(name):
    return M[name] if isinstance(name, str) else name


class Build(V.Model):
    def __init__(self, sx, sy, sz, book=None, seed=1, names=None):
        super().__init__(sx, sy, sz)
        self.ox, self.oy = sx // 2, sy // 2
        self.book = book
        self.names = names or {}              # short names for this look's colours
        self.r = random.Random(seed)
        self.np = np.random.default_rng(seed)
        self.extra["fine"] = round(FINE, 6)
        self.cuts = []
        self.most = 253                      # layers to a slab; lower saves room in something that leans or steps back
        self.hollow = False                  # parts of it hang free over others: a slab goes by its own tops

    def m(self, name):
        return mid(self.names.get(name, name))

    # ------------------------------------------------------------- shapes

    def _s(self, a, b, o, n):
        return slice(max(0, int(a) + o), max(0, min(n, int(b) + o)))

    def at(self, x0, x1, y0, y1, z0, z1):
        return (self._s(x0, x1, self.ox, self.sx), self._s(y0, y1, self.oy, self.sy), self._s(z0, z1, 0, self.sz))

    def put(self, x0, x1, y0, y1, z0, z1, mat):
        self.g[self.at(x0, x1, y0, y1, z0, z1)] = 0 if mat == 0 else self.m(mat)

    def dot(self, x, y, z, mat):
        self.put(x, x + 1, y, y + 1, z, z + 1, mat)

    def tube(self, x, y, z0, z1, r, mat, r2=None):
        """An upright round body, r at its foot and r2 at its top."""
        X, Y = np.ogrid[-self.ox:self.sx - self.ox, -self.oy:self.sy - self.oy]
        d = np.hypot(X + 0.5 - x, Y + 0.5 - y)
        for z in range(int(z0), min(int(z1), self.sz)):
            t = (z - z0) / max(z1 - z0 - 1, 1)
            self.g[:, :, z][d <= (r if r2 is None else r + (r2 - r) * t)] = self.m(mat)

    def ball(self, x, y, z, rx, ry, rz, mat):
        x0, x1, y0, y1, z0, z1 = (int(math.floor(q)) for q in (x - rx, x + rx + 1, y - ry, y + ry + 1, max(0, z - rz), z + rz + 1))
        s = self.at(x0, x1, y0, y1, z0, z1)
        X = np.arange(s[0].start, s[0].stop)[:, None, None] - self.ox + 0.5
        Y = np.arange(s[1].start, s[1].stop)[None, :, None] - self.oy + 0.5
        Z = np.arange(s[2].start, min(s[2].stop, self.sz))[None, None, :] + 0.5
        on = ((X - x) / rx) ** 2 + ((Y - y) / ry) ** 2 + ((Z - z) / rz) ** 2 <= 1
        self.g[s][on] = self.m(mat)

    def bar(self, a, b, mat, t=1):
        """A thin straight bar between two points."""
        n = int(max(abs(q - p) for p, q in zip(a, b))) + 1
        for i in range(n + 1):
            x, y, z = (int(round(p + (q - p) * i / n)) for p, q in zip(a, b))
            self.put(x, x + t, y, y + t, z, z + t, mat)

    def cable(self, a, b, drop, mat="dark"):
        p = a
        for i in range(1, 13):
            t = i / 12
            q = [a[k] + (b[k] - a[k]) * t for k in range(3)]
            q[2] -= 4 * drop * t * (1 - t)
            self.bar(p, q, mat)
            p = q

    # ----------------------------------------------------------- textures

    def _tex(self, w, h, base):
        return np.full((w, h), self.m(base), np.uint8), np.zeros((w, h), np.int8)

    def noise(self, w, h, s):
        """Soft blotches, 0 to 1."""
        lat = self.np.random((int(w / s) + 3, int(h / s) + 3))
        u, v = np.arange(w) / s, np.arange(h) / s
        a, c = u.astype(int), v.astype(int)
        fu, fv = (u - a)[:, None], (v - c)[None, :]
        q = lambda i, j: lat[np.ix_(a + i, c + j)]
        return (q(0, 0) * (1 - fu) + q(1, 0) * fu) * (1 - fv) + (q(0, 1) * (1 - fu) + q(1, 1) * fu) * fv

    def brick(self, a, b, c, mortar, bw=9, bh=4):
        def f(w, h, u0=0, v0=0):
            t, r = self._tex(w, h, a)
            U, W = np.arange(w)[:, None] + u0 + 500, np.arange(h)[None, :] + v0
            row = W // bh
            uu = U + (row % 2) * (bw // 2)
            tone = np.sin((uu // bw) * 12.9 + row * 78.2) * 43758.5
            tone = tone - np.floor(tone)
            t = np.where(tone < 0.24, self.m(b), np.where(tone > 0.88, self.m(c), t))
            t = np.where((uu % bw == 0) | (W % bh == 0), self.m(mortar), t)
            return t.astype(np.uint8), r
        return f

    def tiles(self, a, b, grout, s=6, checks=False, c=None):
        """Glazed tiles: a sheen here and there, or a chequer."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
            i, j = U // s, W // s
            q = np.sin(i * 7.3 + j * 31.7) * 9341.3
            q = q - np.floor(q)
            on = (i + j) % 2 == 0 if checks else q < 0.2
            t = np.where(on, self.m(b), self.m(a))
            if c:
                t = np.where(q > 0.93, self.m(c), t)
            t = np.where((U % s == 0) | (W % s == 0), self.m(grout), t)
            return t.astype(np.uint8), np.zeros((w, h), np.int8)
        return f

    def panels(self, a, b, seam, pw=24, ph=16, stain="grime"):
        """Cast panels with seams, bolts and rain marks."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
            i, j = U // pw, W // ph
            t = np.where((i * 3 + j * 5) % 4 == 0, self.m(b), self.m(a))
            if stain:
                run = self.noise(w, 1, 3)[:, :1] * 0.7 + self.noise(w, h, 14) * 0.45
                t = np.where(run > 0.86, self.m(stain), t)
            uu, ww = U % pw, W % ph
            bolt = np.isin(uu, (3, pw - 3)) & np.isin(ww, (3, ph - 3))
            t = np.where((uu == 0) | (ww == 0) | bolt, self.m(seam), t)
            return t.astype(np.uint8), np.zeros((w, h), np.int8)
        return f

    def sheets(self, cols, rust="rust_streak", p=4, sw=20, sh=22):
        """Corrugated sheets, each its own colour, ribbed, rusting at the laps."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
            i = U // sw
            j = (W + (i % 3) * 7) // sh
            q = np.sin(i * 17.1 + j * 5.3 + u0) * 733.7
            q = q - np.floor(q)
            ids = np.array([self.m(c) for c in cols], np.uint8)
            t = ids[(q * len(cols)).astype(int) % len(cols)]
            lap = (W + (i % 3) * 7) % sh
            t = np.where((lap < 3) & (self.noise(w, h, 4) > 0.45), self.m(rust), t)
            t = np.where(lap == 0, self.m("dark"), t)
            return t.astype(np.uint8), np.broadcast_to((U % p < p // 2), (w, h)).astype(np.int8)
        return f

    def plaster(self, a, under, crack="grime", k=0.8):
        """Render coming off: what is under it shows in patches."""
        def f(w, h, u0=0, v0=0):
            n = self.noise(w, h, 11) * 0.7 + self.noise(w, h, 4) * 0.3
            t = np.full((w, h), self.m(a), np.uint8)
            u, _r = under(w, h, u0, v0)
            t = np.where(n > k - 0.03, self.m(crack), t)
            t = np.where(n > k, u, t)
            return t.astype(np.uint8), (n <= k - 0.03).astype(np.int8)
        return f

    def lap(self, a, b, dark, p=5):
        """Boards or plates lapped over each other, level."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
            t = np.where(((U + (W // p) * 13) // 27 + W // p) % 3 == 0, self.m(b), self.m(a))
            t = np.where((W % p == 0) | (((U + (W // p) * 13) % 27 == 0)), self.m(dark), t)
            return t.astype(np.uint8), np.broadcast_to((W % p == p - 1), (w, h)).astype(np.int8)
        return f

    def scales(self, a, b, dark, s=8, c=None):
        """Fish scales, for walls and steep roofs."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
            row = W // (s // 2)
            uu = (U + (row % 2) * (s // 2)) % s - s / 2 + 0.5
            vv = W % (s // 2)
            edge = vv <= (np.abs(uu) / (s / 2)) ** 2 * (s // 2 - 1)
            q = np.sin(((U + (row % 2) * (s // 2)) // s) * 3.3 + row * 9.1) * 517.3
            q = q - np.floor(q)
            t = np.where(q < 0.35, self.m(b), self.m(a))
            if c:
                t = np.where(q > 0.9, self.m(c), t)
            t = np.where(edge & (vv < 1 + (np.abs(uu) > s / 3)), self.m(dark), t)
            return t.astype(np.uint8), np.zeros((w, h), np.int8)
        return f

    def ribs(self, a, b, p=8, seam=None):
        """Standing seam metal, or cladding: raised ribs every p."""
        def f(w, h, u0=0, v0=0):
            U = np.arange(w)[:, None] + u0 + 600
            t = np.where(self.noise(w, h, 16) > 0.62, self.m(b), self.m(a))
            t = np.where(U % p == 0, self.m(seam or b), t)
            return t.astype(np.uint8), np.broadcast_to(U % p == 0, (w, h)).astype(np.int8)
        return f

    def felt(self, a, b, patch, seam=22):
        """Flat roofing: strips of felt, patches, damp."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0 + 600
            t = np.where(self.noise(w, h, 9) > 0.6, self.m(b), self.m(a))
            t = np.where(W % seam == 0, self.m(b), t)
            t = t * np.ones((w, h), np.uint8)
            for _k in range(max(1, w * h // 1400)):
                i, j = self.r.randrange(w), self.r.randrange(h)
                t[i:i + self.r.randint(6, 14), j:j + self.r.randint(5, 10)] = self.m(patch)
            return t.astype(np.uint8), np.zeros((w, h), np.int8)
        return f

    def flags(self, a, b, grout, s=9):
        return self.tiles(a, b, grout, s)

    # -------------------------------------------------------------- bodies

    def wall(self, x0, x1, y, z0, z1, tex):
        """Texture the south face that stands at y."""
        x0, x1, z0, z1 = int(x0), int(x1), int(z0), int(z1)
        t, r = tex(x1 - x0, z1 - z0, x0, z0)
        a = self.ox + x0
        t, r = t[max(0, -a):self.sx - a], r[max(0, -a):self.sx - a]
        self.g[max(a, 0):a + x1 - x0, y + self.oy, z0:z1] = t
        lay = self.g[max(a, 0):a + x1 - x0, y - 1 + self.oy, z0:z1]
        lay[r > 0] = t[r > 0]

    def deck(self, x0, x1, y0, y1, z, tex):
        """Texture a flat top whose upper side is at z."""
        x0, x1, y0, y1 = int(x0), int(x1), int(y0), int(y1)
        t, r = tex(x1 - x0, y1 - y0, x0, y0)
        self.g[self.at(x0, x1, y0, y1, z - 1, z)] = t[:, :, None]
        lay = self.g[x0 + self.ox:x1 + self.ox, y0 + self.oy:y1 + self.oy, z]
        lay[r > 0] = t[r > 0]

    def block(self, x0, x1, y0, y1, z0, z1, tex, core=None):
        """A body with its south face textured."""
        self.put(x0, x1, y0, y1, z0, z1, core or "dark")
        self.wall(x0, x1, y0, z0, z1, tex)

    def flat(self, x0, x1, y0, y1, z, tex, rim, high=5, cope=None, wide=3):
        """A flat roof behind a parapet with a coping stone."""
        self.deck(x0, x1, y0, y1, z, tex)
        for q in ((x0, x1, y0, y0 + wide), (x0, x1, y1 - wide, y1), (x0, x0 + wide, y0, y1), (x1 - wide, x1, y0, y1)):
            self.put(*q, z, z + high, rim)
            self.put(*q, z + high - 1, z + high, cope or rim)
        self.put(x0 - 1, x1 + 1, y0 - 1, y0, z + high - 2, z + high, cope or rim)

    def field(self, x0, x1, y0, y1, z, H, tex, along="y", under=None):
        """A roof from heights: H[i, j] above z for every column. tex runs up
        the slope: u across it, v along `along`."""
        x0, x1, y0, y1 = int(x0), int(x1), int(y0), int(y1)
        w, d = x1 - x0, y1 - y0
        t, r = tex(w, d, x0, y0) if along == "y" else (q.T for q in tex(d, w, y0, x0))
        hh = np.round(H).astype(int)
        top = np.where(hh > 0, hh + (r > 0), 0)
        for i in range(w):
            for j in range(d):
                if hh[i, j] > 0:
                    a, c = i + x0 + self.ox, j + y0 + self.oy
                    self.g[a, c, z:z + top[i, j]] = t[i, j] if under is None else self.m(under)
                    self.g[a, c, max(z, z + top[i, j] - 3):z + top[i, j]] = t[i, j]

    def pantile(self, a, b, dark, p=6, q=8, c=None):
        """Round roof tiles: rolls down the slope, a step at every course."""
        def f(w, h, u0=0, v0=0):
            U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0 + 600
            n = np.sin((U // p) * 5.7 + (W // q) * 11.9) * 351.7
            n = n - np.floor(n)
            t = np.where(n < 0.25, self.m(b), self.m(a))
            if c:
                t = np.where(n > 0.94, self.m(c), t)
            roll = U % p < p - 2
            t = np.where(~roll, self.m(dark), t)
            t = np.where((W % q == 0) & roll, self.m(b), t)
            return t.astype(np.uint8), (roll & (W % q != 0)).astype(np.int8) * np.ones((w, h), np.int8)
        return f

    def _xy(self, x0, x1, y0, y1):
        X = np.arange(int(x0), int(x1))[:, None] + 0.5
        Y = np.arange(int(y0), int(y1))[None, :] + 0.5
        return X, Y

    def hip(self, x0, x1, y0, y1, z, h, tex, curl=0.0, ridge=None):
        """A hipped roof, its eaves curling up at the corners by `curl`."""
        X, Y = self._xy(x0, x1, y0, y1)
        dx = np.minimum(X - x0, x1 - X)
        dy = np.minimum(Y - y0, y1 - Y)
        d = np.minimum(dx, dy)
        full = min(x1 - x0, y1 - y0) / 2.0
        s = d / full
        H = 2 + (h - 2) * (s ** 1.35 if curl else s)
        if curl:
            H = H + curl * np.clip(1 - np.hypot(dx, dy) / 26.0, 0, 1) ** 2
        t1, r1 = tex(int(x1 - x0), int(y1 - y0), int(x0), 0)
        t2, r2 = tex(int(y1 - y0), int(x1 - x0), int(y0), 0)
        side = np.broadcast_to(dx < dy, H.shape)
        T, R = np.where(side, t2.T, t1), np.where(side, r2.T, r1)
        self.field(x0, x1, y0, y1, z, H, lambda *q: (T, R))
        if ridge:
            on = np.abs(dx - dy) < 1.3
            on = np.broadcast_to(on | (d > full - 1.6), H.shape)
            for i, j in zip(*np.nonzero(on)):
                k = z + int(round(H[i, j]))
                self.put(x0 + i, x0 + i + 1, y0 + j, y0 + j + 1, k, k + 3, ridge)
        return H

    def gable(self, x0, x1, y0, y1, z, h, tex, axis="y", ridge=None, front=None):
        """A pitched roof; its ridge runs along `axis`."""
        X, Y = self._xy(x0, x1, y0, y1)
        a, lo, hi = (X, x0, x1) if axis == "y" else (Y, y0, y1)
        s = 1 - np.abs(a - (lo + hi) / 2.0) / ((hi - lo) / 2.0)
        H = np.broadcast_to(2 + (h - 2) * s, (int(x1 - x0), int(y1 - y0)))
        self.field(x0, x1, y0, y1, z, H, tex, "x" if axis == "y" else "y")
        c = int((lo + hi) / 2)
        if ridge:
            q = (c - 2, c + 2, y0, y1) if axis == "y" else (x0, x1, c - 2, c + 2)
            self.put(*q, z + h - 1, z + h + 2, ridge)
        if front and axis == "y":                            # the wall under it
            for i in range(int(x0) + 3, int(x1) - 3):
                k = int(H[i - int(x0), 0]) - 2
                self.wall(i, i + 1, int(y0) + 2, z, z + max(1, k), front)
                self.put(i, i + 1, y0, y0 + 2, z, z + max(1, k), 0)

    def barrel(self, x0, x1, y0, y1, z, h, tex, axis="y", end=None):
        """A round vault along `axis`, its end wall `end` a little back."""
        X, Y = self._xy(x0, x1, y0, y1)
        a, lo, hi = (X, x0, x1) if axis == "y" else (Y, y0, y1)
        s = np.sqrt(np.clip(1 - ((a - (lo + hi) / 2.0) / ((hi - lo) / 2.0)) ** 2, 0, 1))
        H = np.broadcast_to(1 + (h - 1) * s, (int(x1 - x0), int(y1 - y0)))
        self.field(x0, x1, y0, y1, z, H, tex, "x" if axis == "y" else "y")
        if end and axis == "y":
            for i in range(int(x0) + 3, int(x1) - 3):
                k = int(H[i - int(x0), 0]) - 3
                if k > 0:
                    self.put(i, i + 1, y0, y0 + 2, z, z + k, 0)
                    self.wall(i, i + 1, int(y0) + 2, z, z + k, end)

    def dome(self, x, y, z, r, h, tex, ribs=0, rib=None):
        """A dome: tex in rings (u round it, v up)."""
        X, Y = self._xy(x - r, x + r, y - r, y + r)
        d = np.hypot(X - x, Y - y) / r
        H = np.where(d < 1, h * np.sqrt(np.clip(1 - d ** 2, 0, 1)), 0)
        a = (np.arctan2(Y - y, X - x) + math.pi) / math.tau
        t, _r = tex(int(math.tau * r) + 1, int(h) + 2, 0, 0)
        T = t[np.clip((a * math.tau * r).astype(int), 0, t.shape[0] - 1), np.clip(H.astype(int), 0, t.shape[1] - 1)]
        R = np.zeros(T.shape, np.int8)
        if ribs:
            on = (np.abs(((a * ribs) % 1) - 0.5) * math.tau * r / ribs * np.clip(d, 0.15, 1) < 1.4) & (d < 1)
            T = np.where(on, self.m(rib), T)
            R = on.astype(np.int8)
        self.field(int(x - r), int(x + r), int(y - r), int(y + r), z, H, lambda *q: (T.astype(np.uint8), R))

    # ------------------------------------------------------------- windows

    def window(self, x, z, y, w=12, h=18, kind="plain", frame="steel2", sill=True, lit=None):
        """One window let into the south face at y. kind: plain, arch, round,
        slit, grid, bay, shut. lit: the light inside, or None for dark."""
        r = self.r
        g = self.g
        if kind == "round":                          # walls are seen from above, which flattens a circle
            z, h = z - h // 8, h + h // 4
        I = np.arange(w)[:, None] + 0.5
        K = np.arange(h)[None, :] + 0.5
        on = np.ones((w, h), bool)
        if kind == "arch":
            on = (K < h - w / 2) | (np.hypot(I - w / 2, K - (h - w / 2)) < w / 2)
        elif kind == "round":
            on = np.hypot((I - w / 2) / (w / 2), (K - h / 2) / (h / 2)) < 1
        ax, ay, az = x + self.ox, y + self.oy, z
        p = np.pad(on, 1)
        ring = (np.pad(p, 1)[2:, 1:-1] | np.pad(p, 1)[:-2, 1:-1] | np.pad(p, 1)[1:-1, 2:] | np.pad(p, 1)[1:-1, :-2]) & ~p
        fr = g[ax - 1:ax + w + 1, ay - 1, az - 1:az + h + 1]
        fr[ring] = self.m(frame)
        g[ax - 1:ax + w + 1, ay, az - 1:az + h + 1][ring] = self.m(frame)
        g[ax:ax + w, ay - 1, az:az + h][on] = 0
        deep = 0 if kind == "shut" else 2
        for q in range(deep):
            g[ax:ax + w, ay + q, az:az + h][on] = 0
        back = np.full((w, h), self.m(lit or "glass"), np.uint8)
        if kind == "shut":
            back[:, ::2] = self.m("steel2")
            back[:, 1::2] = self.m("opt_iron2")
        elif lit:
            self._room(back, w, h)
        else:
            sheen = (np.arange(w)[:, None] + np.arange(h)[None, :]) % 17
            back[sheen < 3] = self.m("engine_halo" if r.random() < 0.3 else "st_belly2")
        g[ax:ax + w, ay + deep, az:az + h][on] = back[on]
        if kind == "grid":
            for i in range(0, w, 4):
                g[ax + i, ay + 1, az:az + h] = self.m(frame)
            for k in range(0, h, 6):
                g[ax:ax + w, ay + 1, az + k] = self.m(frame)
        elif kind in ("plain", "arch") and w >= 9:
            g[ax + w // 2, ay + 1, az:az + h][on[w // 2]] = self.m(frame)
            g[ax:ax + w, ay + 1, az + h * 2 // 3][on[:, h * 2 // 3]] = self.m(frame)
        if sill and kind != "round":
            self.put(x - 2, x + w + 2, y - 3, y, z - 3, z - 1, frame)

    def _room(self, back, w, h):
        """What stands behind a lit window: shelves, a plant, a person, a blind."""
        r = self.r
        dk = self.m("dark")
        k = r.randrange(6)
        if k == 0:
            a = r.randrange(1, max(2, w - 5))
            back[a:a + 5, 0:min(h, 9)] = dk
            back[a + 1:a + 4, 9:min(h, 13)] = dk
        elif k == 1:
            for q in range(3, h, 6):
                back[:, q] = dk
                for i in range(0, w, 2):
                    if r.random() < 0.6:
                        back[i, q:q + r.randint(2, 4)] = self.m(r.choice(("fabric_rust", "teal2", "red", "fabric_oat2", "blue2")))
        elif k == 2:
            back[1:w - 1, 0:3] = self.m("bark2")
            for _q in range(16):
                back[r.randrange(w), r.randrange(3, max(4, h // 2 + 2))] = self.m(r.choice(("leaf1", "leaf3")))
        elif k == 3:
            back[:, h // 2:] = self.m(r.choice(("fabric_oat2", "fabric_sage", "fabric_rust", "oru_lilac2")))
            back[:, h // 2::3] = self.m("smoke")
        elif k == 4:
            back[:3] = self.m("oru_plum")
            back[w - 3:] = self.m("oru_plum")

    def windows(self, x0, x1, y, z0, n, kind="plain", w=12, h=18, gap=9, up=8, storey=STOREY, frame="steel2", lit=("window_dim",), k=0.5, extras=True, skip=()):
        """Storeys of windows across a face, with what people hang on it."""
        step = w + gap
        c = max(1, int((x1 - x0 - 6) // step))
        off = (x1 - x0 - (c * step - gap)) // 2
        r = self.r
        for s in range(n):
            for i in range(c):
                if (s, i) in skip:
                    continue
                x, z = x0 + off + i * step, z0 + s * storey + up
                q = r.random()
                kd = kind if isinstance(kind, str) else kind[(i + s) % len(kind)]
                self.window(x, z, y, w, h, "shut" if q > 0.95 and kd != "round" else kd, frame, True, r.choice(lit) if r.random() < k else None)
                if extras:
                    e = r.random()
                    if e < 0.13:
                        self.ac(x + 1, y, z - 3)
                    elif e < 0.27:
                        self.balcony(x - 3, x + w + 3, y, z - 3, frame)
                    elif e < 0.36:
                        self.canopy(x - 1, x + w + 1, y, z + h + 1, r.choice(("red", "teal2", "fabric_rust", PAINT)))
                    elif e < 0.45:
                        self.planter(x, x + w, y, z - 2)

    # ------------------------------------------------- what hangs on a wall

    def ac(self, x, y, z):
        self.put(x, x + 9, y - 5, y, z - 7, z, "steel")
        self.put(x + 1, x + 6, y - 6, y - 5, z - 6, z - 1, "dark")
        self.put(x + 7, x + 8, y - 6, y - 5, z - 5, z - 3, "lamp_green_dim")
        self.put(x + 4, x + 5, y - 1, y, max(0, z - 18), z - 7, "pipe")

    def planter(self, x0, x1, y, z):
        self.put(x0, x1, y - 5, y - 1, z - 1, z + 2, "rust2")
        for i in range(x0, x1):
            for q in range(2):
                k = self.r.randint(0, 4)
                self.put(i, i + 1, y - 5 + q * 2, y - 3 + q * 2, z + 2, z + 2 + k, self.r.choice(("leaf1", "leaf2", "leaf3", "leaf3", "oru_orchid")))
            if self.r.random() < 0.3:
                self.put(i, i + 1, y - 6, y - 5, z - self.r.randint(1, 5), z + 1, "leaf2")

    def balcony(self, x0, x1, y, z, frame, deep=7):
        self.put(x0, x1, y - deep, y, z - 1, z + 1, frame)
        self.put(x0, x1, y - deep, y - deep + 1, z + 8, z + 9, frame)
        for i in range(x0, x1, 3):
            self.put(i, i + 1, y - deep, y - deep + 1, z, z + 9, frame)
        k = self.r.randrange(3)
        if k == 0:
            self.planter(x0 + 2, x0 + 9, y - 1, z + 2)
        elif k == 1:
            for i, c in enumerate(self.r.sample(("red", "fabric_oat", "blue", "fabric_sage", "oru_orchid"), 3)):
                self.put(x0 + 2 + i * 5, x0 + 6 + i * 5, y - deep - 1, y - deep, z + 1, z + 9, c)

    def canopy(self, x0, x1, y, z, col, out=7, two="ivory2"):
        """A striped awning."""
        for k in range(out):
            for i in range(int(x0), int(x1)):
                self.put(i, i + 1, y - 1 - k, y - k, z - k // 2, z + 1 - k // 2, col if (i // 4) % 2 else two)
        self.put(x0, x1, y - out, y - out + 1, z - out // 2 - 2, z - out // 2, col)

    def pipe(self, x, y, z0, z1, mat="copper", t=3):
        self.put(x, x + t, y - t, y, z0, z1, mat)
        for z in range(int(z0) + 8, int(z1), 20):
            self.put(x - 1, x + t + 1, y - t - 1, y, z, z + 2, "opt_iron2")

    def sign(self, x, y, z0, z1, a, b, w=13):
        """An upright neon sign standing off the wall, characters lit."""
        self.put(x, x + w, y - 5, y, z0, z1, "umbra_black2")
        for q in ((x, x + w, z0, z0 + 1), (x, x + w, z1 - 1, z1), (x, x + 1, z0, z1), (x + w - 1, x + w, z0, z1)):
            self.put(q[0], q[1], y - 6, y - 5, q[2], q[3], a)
        z = z0 + 4
        while z + 9 < z1:
            self.glyph(x + 3, y - 6, z, w - 6, 8, b)
            z += 11

    def glyph(self, x, y, z, w, h, mat):
        r = self.r
        for k in range(0, h, 3):
            a = r.randint(0, 2)
            self.put(x + a, x + w - r.randint(0, 2), y, y + 1, z + k, z + k + 1, mat)
        for _q in range(2):
            a = r.randrange(w)
            self.put(x + a, x + a + 1, y, y + 1, z, z + h - r.randint(0, 3), mat)

    def board(self, x0, x1, y, z0, z1, a, b):
        """A wide sign over a shop."""
        self.put(x0, x1, y - 4, y, z0, z1, "umbra_black2")
        for q in ((x0, x1, z0, z0 + 1), (x0, x1, z1 - 1, z1), (x0, x0 + 1, z0, z1), (x1 - 1, x1, z0, z1)):
            self.put(q[0], q[1], y - 5, y - 4, q[2], q[3], a)
        x = x0 + 4
        while x + 8 < x1:
            self.glyph(x, y - 5, z0 + 3, 7, max(4, z1 - z0 - 5), b)
            x += 10

    def shop(self, x0, x1, y, z, lit, glow, name, col=None, h=22):
        """A lit shop behind glass: counter, shelves, somebody in it, a door."""
        w = x1 - x0
        self.put(x0, x1, y - 1, y + 5, z, z + h, 0)
        self.put(x0, x1, y + 5, y + 6, z, z + h, lit)
        self.put(x0, x1, y, y + 5, z, z + 1, "floor3")
        for q in range(z + 9, z + h - 3, 6):                    # shelves
            self.put(x0 + 2, x1 - 14, y + 3, y + 5, q, q + 1, "dark")
            for i in range(x0 + 3, x1 - 15, 2):
                if self.r.random() < 0.75:
                    self.put(i, i + 1, y + 4, y + 5, q + 1, q + self.r.randint(2, 5), self.r.choice(("red", "teal", "hazard", "blue", "ivory", "oru_orchid")))
        self.put(x0 + 3, x1 - 16, y + 1, y + 3, z, z + 7, "steel2")
        self.put(x0 + 3, x1 - 16, y + 1, y + 3, z + 7, z + 8, "ivory2")
        for i in list(range(x0, x1, max(9, w // 4))) + [x1 - 1]:
            self.put(i, i + 1, y, y + 1, z, z + h, "opt_iron")
        self.put(x1 - 13, x1 - 2, y, y + 1, z, z + h - 3, "dark")
        self.put(x1 - 11, x1 - 4, y, y + 1, z + 7, z + h - 5, glow)
        if col:
            self.canopy(x0 - 1, x1 + 1, y, z + h + 1, col, 9)
        self.board(x0, x1, y, z + h + 2, z + h + 12, glow, name)

    def door(self, x, y, z, frame, col, lamp="lamp_amber", w=12, h=24):
        self.put(x - 2, x + w + 2, y - 2, y, z, z + h + 3, frame)
        self.put(x, x + w, y - 2, y + 2, z, z + h, 0)
        self.put(x, x + w, y + 2, y + 3, z, z + h, col)
        self.put(x + 2, x + w - 2, y + 1, y + 2, z + 14, z + h - 3, "window_dim")
        self.put(x + w - 3, x + w - 2, y + 1, y + 2, z + 10, z + 12, "brass")
        self.put(x - 3, x + w + 3, y - 5, y - 2, z, z + 2, "ter_conc2")
        self.put(x + w // 2 - 1, x + w // 2 + 2, y - 4, y - 2, z + h + 3, z + h + 6, lamp)

    def roller(self, x0, x1, y, z, h, col, frame="opt_iron2", up=0.0):
        """A roller door, open by `up` of its height with light behind."""
        self.put(x0 - 2, x1 + 2, y - 2, y, z, z + h + 4, frame)
        self.put(x0, x1, y - 2, y + 2, z, z + h, 0)
        k = z + int(h * up)
        self.put(x0, x1, y + 2, y + 3, z, k, "window_dim")
        for q in range(k, z + h):
            self.put(x0, x1, y, y + 1, q, q + 1, "dark" if q % 4 == 0 else col)
        for i in range(x0, x1, 6):
            self.put(i, i + 3, y, y + 1, k, k + 2, "hazard")

    def escape(self, x0, x1, y, z0, n, mat="opt_iron", storey=STOREY, deep=9):
        """Fire escape: a landing a storey, flights zigzag between them."""
        for s in range(n):
            z = z0 + s * storey
            for i in range(x0, x1):
                for j in range(deep):
                    if (i + j) % 2 == 0 or j == 0:
                        self.dot(i, y - 1 - j, z, mat)
            self.put(x0, x1, y - deep, y - deep + 1, z + 9, z + 10, mat)
            for i in range(x0, x1, 5):
                self.put(i, i + 1, y - deep, y - deep + 1, z, z + 10, mat)
            if s + 1 < n:
                a, b = (x0 + 3, x1 - 4) if s % 2 == 0 else (x1 - 4, x0 + 3)
                for q in range(storey):
                    x = int(a + (b - a) * q / storey)
                    self.put(x, x + 3, y - deep + 1, y - deep + 5, z + q, z + q + 1, "bare_metal" if q % 3 == 0 else mat)

    # ----------------------------------------------- what stands on a roof

    def tank(self, x, y, z, r=10, h=20, body="steel", band="steel2", cap=PAINT):
        for a in (-1, 1):
            for b in (-1, 1):
                self.put(x + a * r * 0.6 - 1, x + a * r * 0.6 + 1, y + b * r * 0.6 - 1, y + b * r * 0.6 + 1, z, z + 9, "opt_iron")
        self.tube(x, y, z + 8, z + 10, r + 1, "opt_iron2")
        self.tube(x, y, z + 10, z + 10 + h, r, body)
        for q in range(z + 13, z + 10 + h, 6):
            self.tube(x, y, q, q + 1, r + 0.8, band)
        self.tube(x, y, z + 10 + h, z + 16 + h, r + 1.4, cap, 1.5)
        self.pipe(int(x + r - 2), int(y - r * 0.6), z, z + 14, "copper", 2)

    def fan(self, x, y, z, r=8):
        """An air plant with its fan turned up to the sky."""
        self.put(x - r - 2, x + r + 2, y - r - 1, y + r + 1, z, z + 9, "steel2")
        for i in range(int(x - r), int(x + r), 3):
            self.put(i, i + 1, y - r - 2, y - r - 1, z + 2, z + 7, "dark")
        self.tube(x, y, z + 9, z + 11, r, "steel")
        self.tube(x, y, z + 9, z + 12, r - 1.6, 0)
        self.tube(x, y, z + 8, z + 9, r - 1.6, "dark")
        for a in range(4):
            q = a * math.pi / 2 + 0.4
            self.bar((x, y, z + 9), (x + math.cos(q) * (r - 3), y + math.sin(q) * (r - 3), z + 9), "steel", 2)

    def duct(self, x0, x1, y, z, mat="pipe"):
        self.put(x0, x1, y, y + 7, z + 3, z + 10, mat)
        for i in range(int(x0), int(x1), 9):
            self.put(i, i + 1, y - 1, y + 8, z + 2, z + 11, "steel2")
            self.put(i + 4, i + 5, y + 1, y + 2, z, z + 3, "opt_iron")

    def hut(self, x, y, z, tex, roof, lamp="lamp_amber", w=22, d=18, h=26):
        """The way out onto the roof."""
        self.block(x - w // 2, x + w // 2, y - d // 2, y + d // 2, z, z + h, tex)
        self.put(x - w // 2 - 2, x + w // 2 + 2, y - d // 2 - 3, y + d // 2 + 1, z + h, z + h + 2, roof)
        self.put(x - 5, x + 5, y - d // 2 - 1, y - d // 2 + 1, z, z + 20, "dark")
        self.put(x - 4, x + 4, y - d // 2 - 1, y - d // 2, z, z + 19, "window_dim")
        self.put(x - 1, x + 1, y - d // 2 - 3, y - d // 2 - 1, z + 22, z + 24, lamp)

    def solar(self, x0, x1, y0, y1, z, rows=2):
        """Panels tipped to the south."""
        d = (y1 - y0) // rows
        for q in range(rows):
            for j in range(d - 4):
                k = z + 3 + j // 2
                y = y0 + q * d + j
                for i in range(int(x0), int(x1)):
                    line = (i - x0) % 13 == 0 or j == 0 or j == d - 5
                    self.dot(i, y, k, "solar_line" if line else ("solar" if ((i - x0) // 13 + q) % 5 or (i + j) % 11 else "engine_halo"))
            for i in range(int(x0) + 2, int(x1), 24):
                self.put(i, i + 2, y0 + q * d + d - 8, y0 + q * d + d - 6, z, z + 3 + (d - 8) // 2, "opt_iron")

    def bed(self, x0, x1, y0, y1, z, side="steel2", plants=("leaf1", "leaf2", "leaf3"), bloom=("oru_orchid", "ter_flower"), high=9):
        """A raised bed full of plants."""
        self.put(x0, x1, y0, y1, z, z + 5, side)
        self.put(x0 + 1, x1 - 1, y0 + 1, y1 - 1, z + 4, z + 5, "ter_soil")
        n = self.noise(int(x1 - x0), int(y1 - y0), 5)
        for i in range(int(x0) + 1, int(x1) - 1):
            for j in range(int(y0) + 1, int(y1) - 1):
                k = int((n[int(i - x0), int(j - y0)] - 0.22) * high * 1.6 + self.r.random() * 2)
                if k > 0:
                    self.put(i, i + 1, j, j + 1, z + 5, z + 5 + k, self.r.choice(plants))
                    if self.r.random() < 0.08:
                        self.dot(i, j, z + 5 + k, self.r.choice(bloom))

    def tree(self, x, y, z, r=9, h=14, leaves=("leaf1", "leaf2", "leaf3")):
        self.put(x - 1, x + 2, y - 1, y + 2, z, z + h, "bark")
        for k in range(16):
            a, q = self.r.random() * math.tau, self.r.random() * r * 0.75
            s = r * self.r.uniform(0.3, 0.5)
            self.ball(x + math.cos(a) * q, y + math.sin(a) * q, z + h + self.r.uniform(-2, r * 0.7), s, s, s * 0.8, self.r.choice(leaves))

    def dish(self, x, y, z, r=9, mat="helix_white2"):
        self.put(x - 1, x + 2, y - 1, y + 2, z, z + 11, "steel2")
        for i in range(-r, r + 1):
            for k in range(-r, r + 1):
                d = math.hypot(i, k)
                if d <= r:
                    j = int((d / r) ** 2 * 5)
                    self.put(x + i, x + i + 1, y - 3 - j + k // 2, y - 1 - j + k // 2, z + 13 + k, z + 14 + k, mat if d < r - 1.2 else "steel")
        self.bar((x, y - 4, z + 13), (x, y - 13, z + 17), "steel2")
        self.put(x - 1, x + 2, y - 14, y - 12, z + 16, z + 19, "lamp_red_dim")

    def mast(self, x, y, z, h, lamp="lamp_red", arms=3):
        self.put(x, x + 2, y, y + 2, z, z + h, "steel2")
        for k in range(arms):
            q = z + h - 5 - k * 7
            self.put(x - 6 + k, x + 8 - k, y, y + 1, q, q + 1, "steel")
        self.put(x, x + 2, y, y + 2, z + h, z + h + 2, lamp)

    def washing(self, x0, x1, y, z, h=20):
        for i in (x0, x1 - 1):
            self.put(i, i + 1, y, y + 1, z, z + h, "steel2")
        self.put(x0, x1, y, y + 1, z + h - 1, z + h, "dark")
        x = int(x0) + 3
        while x < x1 - 8:
            w, k = self.r.randint(5, 9), self.r.randint(8, 13)
            c = self.r.choice(("red", "fabric_oat", "fabric_sage", "blue", "oru_orchid", "hazard", "ivory", "teal"))
            self.put(x, min(x + w, x1 - 2), y, y + 1, z + h - 1 - k, z + h - 1, c)
            if self.r.random() < 0.4:
                self.put(x, min(x + w, x1 - 2), y - 1, y, z + h - 5, z + h - 3, "ivory")
            x += w + self.r.randint(1, 5)

    def lanterns(self, a, b, drop, cols, n=6):
        self.cable(a, b, drop)
        for i in range(1, n):
            t = i / n
            p = [a[k] + (b[k] - a[k]) * t for k in range(3)]
            z = p[2] - 4 * drop * t * (1 - t)
            self.ball(p[0], p[1], z - 3, 2.2, 2.2, 2.6, cols[i % len(cols)])

    def parasol(self, x, y, z, col, r=10, two="ivory"):
        self.put(x, x + 1, y, y + 1, z, z + 16, "steel2")
        for i in range(-r, r + 1):
            for j in range(-r, r + 1):
                d = math.hypot(i, j)
                if d <= r:
                    k = int(6 * (1 - d / r))
                    s = int((math.atan2(j, i) + math.pi) / math.tau * 8) % 2
                    self.put(x + i, x + i + 1, y + j, y + j + 1, z + 14 + k, z + 16 + k, col if s else two)

    def seats(self, x, y, z, col="wood_warm"):
        self.tube(x, y, z, z + 6, 1.5, "steel2")
        self.tube(x, y, z + 6, z + 8, 4.5, "ivory2")
        for a, b in ((-8, 0), (8, 0)):
            self.put(x + a - 2, x + a + 2, y + b - 2, y + b + 2, z, z + 4, col)

    def glasshouse(self, x0, x1, y0, y1, z, h, frame="steel", grow=("leaf1", "leaf2", "leaf3"), lamp="neon_violet", base=8):
        """A greenhouse: ribs and ridge with open panes, beds and lamps in it."""
        self.put(x0, x1, y0, y1, z, z + base, "ter_conc2")
        self.put(x0 + 2, x1 - 2, y0 + 2, y1 - 2, z + 2, z + base, 0)
        d = y1 - y0
        for q in range(2):
            self.bed(x0 + 4, x1 - 4, y0 + 3 + q * d // 2, y0 + d // 2 - 2 + q * d // 2, z + 1, "wood_warm2", grow, ("lamp_white", "oru_orchid", "ter_flower"), 12)
            self.put(x0 + 4, x1 - 4, y0 + d // 4 + q * d // 2, y0 + d // 4 + 1 + q * d // 2, z + h - 6, z + h - 5, lamp)
        c = (y0 + y1) / 2.0
        for i in list(range(int(x0), int(x1), 11)) + [int(x1) - 1]:
            for j in range(int(y0), int(y1)):
                k = z + base + int((h - base) * (0.45 + 0.55 * (1 - abs(j + 0.5 - c) / (d / 2.0))))
                self.put(i, i + 1, j, j + 1, k - 1, k + 1, frame)
            self.put(i, i + 1, y0, y0 + 1, z + base, z + base + int((h - base) * 0.45), frame)
        for t in (0, 0.5, 1):
            k = z + base + int((h - base) * (0.45 + 0.55 * t))
            j = int(y0 + d / 2.0 * t)
            self.put(x0, x1, j, j + 1, k - 1, k + 1, frame)
            self.put(x0, x1, int(y1) - 1 - (j - int(y0)), int(y1) - (j - int(y0)), k - 1, k + 1, frame)
        self.put(x0, x1, y0, y0 + 1, z + base, z + base + 1, frame)

    # -------------------------------------------------------------- ending

    def cut(self, y):
        """A part that stands higher starts at y: its slab is its own model."""
        self.cuts.append(int(y))

    def _seen(self):
        """What the camera can see: open above or to the south, and nothing in the way."""
        full = self.g > 0
        up = np.zeros_like(full)
        up[:, :, :-1] = full[:, :, 1:]
        south = np.zeros_like(full)
        south[:, 1:] = full[:, :-1]
        see = full & ~(up & south)
        hid = np.zeros_like(full)
        for tan in (TAN * 0.85, TAN * 1.1):
            h2 = np.zeros_like(full)
            for t in range(2, self.sy):
                k = int(round(t / tan))
                if k >= self.sz:
                    break
                h2[:, t:, :self.sz - k] |= full[:, :-t, k:]
            hid = h2 if tan < TAN else hid & h2
        return see & ~hid

    def _light(self):
        """Open sky for every top, less where the building's own shade falls."""
        ao = self.ao()
        h = self.heights()
        full = self.g > 0
        ii, jj = np.nonzero(h)
        hh = h[ii, jj].astype(float)
        dark = np.zeros(len(ii), bool)
        for t in range(9, 70):
            x, y, z = np.round(ii + SUN[0] * t).astype(int), np.round(jj + SUN[1] * t).astype(int), np.round(hh + SUN[2] * t).astype(int)
            ok = (x >= 0) & (y < self.sy) & (z < self.sz)
            if not ok.any():
                break
            dark[ok] |= full[x[ok], y[ok], z[ok]]
        sh = np.zeros(h.shape)
        sh[ii, jj] = dark
        p = np.pad(sh, 1, mode="edge")
        sh = sum(p[1 + a:p.shape[0] - 1 + a, 1 + b:p.shape[1] - 1 + b] for a in (-1, 0, 1) for b in (-1, 0, 1)) / 9
        return ao * (1 - 0.42 * sh)

    def save(self, name):
        """Write the slabs, south to north; the first carries the list."""
        from PIL import Image
        self.g[:, :, -1] = 0
        see, light, heights = self._seen(), self._light(), self.heights()
        ys = sorted({0, self.sy} | {c + self.oy for c in self.cuts if 0 < c + self.oy < self.sy})
        slabs, cells = [], 0
        for y0, y1 in zip(ys, ys[1:]):
            s = see[:, y0:y1]
            if y0:                                                # the footing at its sides is not worth a slab down to the ground
                s = s.copy()
                s[:, :, :5] = False
            if not s.any():
                continue
            xs, zs = np.nonzero(s.any((1, 2)))[0], np.nonzero(s.any((0, 1)))[0]
            js = np.nonzero(s.any((0, 2)))[0]
            if y0:                                                # not for the sake of a sliver of footing at the sides
                n = np.cumsum(s.sum((0, 1)))
                zs = zs[zs >= np.searchsorted(n, n[-1] * 0.03)]
            box = [int(q) for q in (xs[0], xs[-1] + 1, y0 + js[0], y0 + js[-1] + 1, max(0, zs[0] - 2), zs[-1] + 1)]
            most = min(self.most, 16384 // (box[1] - box[0] + 2) - 2)
            while box[5] - box[4] > most:                         # too tall: more than one, parted where least shows
                n = s.sum((0, 1))
                low, high = max(box[4] + 8, box[5] - most + 1), min(box[5] - 8, box[4] + most - 1)
                if low >= high:                                   # two won't do: as much as one holds off the top
                    high = low + 24
                z = min(range(low, high), key=lambda k: n[k - 1:k + 1].sum())
                slabs.append((*box[:4], z, box[5]))
                box[5] = z
            slabs.append(tuple(box))
        if self.most < 253:                                       # each cut down to what is seen of it
            for i, (x0, x1, y0, y1, z0, z1) in enumerate(slabs):
                s = see[x0:x1, y0:y1, z0:z1]
                js, ks = np.nonzero(s.any((0, 2)))[0], np.nonzero(s.any((1, 2)))[0]
                if len(js):
                    slabs[i] = (x0 + int(ks[0]), x0 + int(ks[-1]) + 1, y0 + int(js[0]), y0 + int(js[-1]) + 1, z0, z1)
        cuts = []
        for n, (x0, x1, y0, y1, z0, z1) in enumerate(slabs):
            w, d, h = x1 - x0, y1 - y0, z1 - z0 + 1               # an empty layer on top, or it draws dark
            if (w + 2) * (h + 1) > 16384 or h > 254:
                raise SystemExit("%s: slab %d is %d x %d x %d: cut it, or step the front back" % (name, n, w, d, h))
            g = np.pad(self.g, ((1, 1), (1, 1), (0, 1)))[x0:x1 + 2, y0:y1 + 2, z0:z0 + h]
            H = np.clip(np.pad(heights, 1)[x0:x1 + 2, y0:y1 + 2].astype(int) - z0, 0, h - 1)
            if self.hollow:
                f = g[:, :, :h - 1] > 0
                H = np.where(f.any(2), h - 1 - f[:, :, ::-1].argmax(2), 0)
            L = np.pad(light, 1)[x0:x1 + 2, y0:y1 + 2]
            I, J = np.indices(H.shape)
            top = np.where(H > 0, g[I, J, np.maximum(H - 1, 0)], 0)
            page = np.stack([H, top, np.clip(L * 255, 0, 255), np.where((H > 0) & (top > 0), 255, 0)], -1).astype(np.uint8)
            page[0, 0] = page[-1, 0] = page[0, -1] = page[-1, -1] = 0
            out = np.zeros((d + 2, (w + 2) * (h + 1), 4), np.uint8)
            out[:, :w + 2] = page.transpose(1, 0, 2)[::-1]
            g = g.copy()
            g[0] = g[-1] = 0                                       # the rim only lends its heights to the bevels
            g[:, 0] = g[:, -1] = 0
            for z in range(h):
                sl = g[:, :, z].T[::-1]
                o = (w + 2) * (1 + z)
                out[:, o:o + w + 2, 0] = sl
                out[:, o:o + w + 2, 3] = np.where(sl > 0, 255, 0)
            if self.book:
                out[0, 0, 3] = V.BOOK_NO[self.book]
            nm = name + ("" if n == 0 else "_s%d" % n)
            Image.fromarray(out, "RGBA").save(os.path.join(V.OUT, nm + ".png"))
            cells += out.shape[0] * out.shape[1]
            u = V.VOXEL * self.extra["fine"]                     # world units a cell: 1 unless the model says otherwise
            at = [round(((x0 + x1) / 2.0 - self.ox) * u, 1), round((self.oy - (y0 + y1) / 2.0) * u, 1), int(z0) if abs(u - 1) < 0.01 else round(z0 * u, 2)]
            cuts.append([nm] + at)
            man = {"name": nm, "voxel": V.VOXEL, "w": w + 2, "h": d + 2, "pad": 1, "depth": h, "volume_atlas": True, "anchors": {}, "parts": {}, "fine": self.extra["fine"]}
            if n:
                self._json(nm, man)
            else:
                first = man
        first["cuts"] = cuts
        J = np.arange(self.sy)[None, :]                             # how far behind itself it hides the ground, world units
        first["reach"] = int(max(0, (heights * TAN - (self.sy - 1 - J))[heights > 0].max()))
        self._json(name, first)
        V.write_vox(self.g, os.path.join(V.SOURCE, name + ".vox"), self.book)
        return cells * 4 / 1e6, slabs

    @staticmethod
    def _json(nm, man):
        with open(os.path.join(V.OUT, nm + ".json"), "w") as f:
            json.dump(man, f)

    def picture(self, paint=("#8a3f6a", "#5a2a4a"), k=4):
        """A quick look without the game: the same angle, flat light."""
        pal = np.zeros((256, 3))
        for i, q in enumerate(V.MATERIALS):
            pal[i] = V.hex_rgb(q[1])
        for i, q in enumerate(V.BOOKS.get(self.book, [])):
            pal[V.BOOK0 + i] = V.hex_rgb(q[1])
        glow, soft = np.zeros(256, bool), np.zeros(256)
        glow[list(GLOWS)] = True
        for i, q in enumerate(V.BOOKS.get(self.book, [])):
            glow[V.BOOK0 + i] = q[2] > 0.2
            soft[V.BOOK0 + i] = min(q[2], 0.2)
        for i, q in enumerate(V.LIQUIDS):
            pal[V.LIQ0 + i] = V.hex_rgb(q[1])
        pal[3], pal[4] = V.hex_rgb(paint[0]), V.hex_rgb(paint[1])
        L = np.clip(self._light(), 0.2, 1)
        a, c = 3, 3
        img = np.full(((self.sy + self.sz) * 3 + 6, self.sx * 4, 3), 58, np.uint8)
        full = self.g > 0
        base = self.sy * a
        tot = img.shape[0]
        for j in range(self.sy - 1, -1, -1):
            col = self.g[:, j]
            for z in np.nonzero(col.any(0))[0]:
                row = col[:, z]
                on = row > 0
                y = tot - 3 - (j * a + z * c)
                t = pal[row] * np.where(glow[row], 1.15, 1.05 * L[:, j])[:, None]
                f = pal[row] * np.where(glow[row], 1.1, 0.72 + soft[row])[:, None]
                up = on & ~(full[:, j, z + 1] if z + 1 < self.sz else False)
                for q, rows in ((t, range(y - c - a, y - c)), (f, range(y - c, y))):
                    sel = np.repeat(up if q is t else on, 4)
                    px = np.repeat(np.clip(q, 0, 255), 4, 0).astype(np.uint8)
                    for r in rows:
                        if 0 <= r < tot:
                            img[r][sel] = px[sel]
        return img


GLOWS = {i for i, q in enumerate(V.MATERIALS) if q[2] > 0.2}
