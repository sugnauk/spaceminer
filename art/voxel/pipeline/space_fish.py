"""Space fish: everything that swims in godot/src/careers/fishing.gd, and the
tackle that catches it. Run from the repo root:

    python3 art/voxel/pipeline/space_fish.py [names ...] [--fast] [--sheet out.png]

A fish is drawn from above, its nose along +x, and leaves here in three
lengths that overlap in a round joint, so the game bends it as it swims
(godot/src/art/fish_body.gd):

    vx_fish_<fish>_0       head and shoulders, with the side fins
    vx_fish_<fish>_1       the middle
    vx_fish_<fish>_2       the tail
    vx_fish_<other>        jellies, crabs, squid: whole, in poses _0.._2

A length's manifest says where it belongs: "at", its middle seen from the
fish's middle, and "hinge", how far along the fish its front joint is, both in
cells (times "fine" gives voxels). A new fish: a function here, a row in FISH,
and a row in fishing.gd FISH.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from finer import noise3  # noqa: E402

M = V.M
TAU = math.tau


def curve(u, ks):
    """A smooth line through [(u, value), ...]."""
    x = np.array([k[0] for k in ks], float)
    y = np.array([k[1] for k in ks], float)
    d = np.gradient(y, x) if len(ks) > 2 else np.full(2, (y[1] - y[0]) / (x[1] - x[0]))
    flat = np.zeros(len(ks), bool)
    flat[1:-1] = (y[1:-1] - y[:-2]) * (y[2:] - y[1:-1]) <= 0          # no overshoot at a hump
    d = np.where(flat, 0, d)
    u = np.clip(u, x[0], x[-1])
    i = np.clip(np.searchsorted(x, u, "right") - 1, 0, len(ks) - 2)
    h = x[i + 1] - x[i]
    t = (u - x[i]) / h
    return ((2 * t ** 3 - 3 * t ** 2 + 1) * y[i] + (t ** 3 - 2 * t ** 2 + t) * h * d[i]
            + (3 * t ** 2 - 2 * t ** 3) * y[i + 1] + (t ** 3 - t ** 2) * h * d[i + 1])


class Fish:
    """long: nose to where the tail fin starts; width and height are half
    sizes along it (0 nose .. 1 tail), in cells."""

    def __init__(self, book, long, width, height, room=(30, 30), tall=None, fine=0.4, joints=(0.42, 0.72), seed=1, zc=None):
        self.book, self.fine, self.joints, self.seed = book, fine, joints, seed
        self.L = long
        top = max(k[1] for k in height)
        self.zc = zc or int(math.ceil(top)) + 5
        self.sx = int(long + room[0] * 2)
        self.sy = int(max(k[1] for k in width) * 2 + room[1] * 2)
        self.sz = tall or int(self.zc + top + 8)
        self.g = np.zeros((self.sx, self.sy, self.sz), np.uint8)
        self.own = np.full(self.g.shape, 9, np.uint8)              # whose cell: 0..2 a fin of that length, 9 the body
        ax = np.arange(self.sx) + 0.5 - self.sx / 2.0
        ay = np.arange(self.sy) + 0.5 - self.sy / 2.0
        az = np.arange(self.sz) + 0.5 - self.zc
        self.X, self.Y, self.Z = np.meshgrid(ax, ay, az, indexing="ij", sparse=True)
        self.U = (long / 2.0 - self.X) / long                      # 0 nose, 1 tail
        self.wk, self.hk = width, height
        self.W = np.where((self.U >= 0) & (self.U <= 1), curve(self.U, width), 0)
        self.H = np.where((self.U >= 0) & (self.U <= 1), curve(self.U, height), 0)

    # ------------------------------------------------------------- the body

    def body(self, back, belly, side=None, pw=2.1):
        w, h = np.maximum(self.W, 1e-3), np.maximum(self.H, 1e-3)
        z = np.where(self.Z < 0, self.Z * 1.25, self.Z)            # flatter below
        self.R = (np.abs(self.Y / w) ** pw + np.abs(z / h) ** pw) ** (1 / pw)
        self.on = (self.R < 1) & (self.W > 0.4)
        self.A = np.abs(np.arctan2(self.Y / w, z / h)) / math.pi   # 0 its back, 1 its belly
        self.A = np.broadcast_to(self.A, self.g.shape)
        self.N = noise3(self.g.shape, 9, self.seed)
        self.F = noise3(self.g.shape, 2.4, self.seed + 1)
        self.put(self.on, back)
        if side:
            self.put(self.on & (self.A + 0.10 * (self.N - 0.5) > 0.26), side)
        self.put(self.on & (self.A + 0.10 * (self.N - 0.5) > 0.50), belly)
        return self

    def put(self, mask, mat, own=9):
        mask = np.broadcast_to(mask, self.g.shape)
        self.g[mask] = M[mat]
        self.own[mask] = own

    def skin(self, mask, mat):
        """Colour on the body only."""
        self.g[np.broadcast_to(mask, self.g.shape) & self.on] = M[mat]

    def scales(self, mat, size=4.0, k=0.5, amax=0.5, cut=0.16):
        row = np.floor(self.U * self.L / size)
        lap = self.U * self.L / size - row
        a = self.A * np.maximum(self.W, 1) * math.pi / size + (row % 2) * 0.5
        c = np.abs(a - np.floor(a) - 0.5) * 2
        self.skin((np.abs(lap - 0.45 * (1 - c ** 2)) < cut) & (self.A < amax) & (self.F > 1 - k - 0.2) & (self.U > 0.24), mat)

    def eyes(self, u, a, r, iris, ball, up=0.35):
        x = self.L / 2 - u * self.L
        w, h = float(curve(np.array(u), self.wk)), float(curve(np.array(u), self.hk))
        for s in (-1, 1):
            y, z = s * w * math.sin(a * math.pi) * 0.96, h * math.cos(a * math.pi) * 0.96
            d = (self.X - x) ** 2 + (self.Y - y) ** 2 + (self.Z - z - up) ** 2
            self.put(d < (r + 0.9) ** 2, iris, 0)
            d2 = (self.X - x - r * 0.25) ** 2 + (self.Y - y - s * r * 0.55) ** 2 + (self.Z - z - up - r * 0.55) ** 2
            self.put((d2 < r ** 2) & (d < (r + 1.2) ** 2), ball, 0)

    # ------------------------------------------------------------- its fins

    def fan(self, own, root, mid, spread, long, mats, z=0.0, rise=0.0, rays=7, thick=1.0, dark=None, tip=None, notch=0.0, curl=0.0, both=True, edge=0.10, lap=0.0, wave=0.0):
        """A fin that opens from root: mid, the way it points (radians from
        straight back, outwards), spread either side of that; long, its
        length at places from its front edge to its back one [(0..1, cells)]."""
        for s in ((-1, 1) if both else (1,)):
            dx, dy = self.X - root[0], self.Y * s - root[1]
            r = np.hypot(dx, dy)
            a = np.arctan2(dy, -dx) - curl * r / 40.0              # 0 straight back, pi/2 out to the side
            t = (mid + spread - a) / (2 * spread)                  # 0 front edge, 1 back edge
            far = curve(t, long)
            rib = np.abs((t * rays) - np.round(t * rays)) * 2      # 0 on a ray
            far = far * (1 - notch * rib ** 2)
            f = r / np.maximum(far, 1e-3)
            zz = z + rise * r + wave * np.sin(t * rays * math.pi) * np.clip(f, 0, 1)
            th = thick * (1.25 - 0.5 * np.clip(f, 0, 1))
            on = (t >= 0) & (t <= 1) & (f < 1) & (r > lap) & (np.abs(self.Z - zz) < th)
            on = np.broadcast_to(on, self.g.shape) & ((self.own != 9) | (self.g == 0))
            f3 = np.broadcast_to(f + 0.08 * (noise3(self.g.shape, 4, self.seed + 5) - 0.5), self.g.shape)
            for i, mt in enumerate(mats):
                self.put(on & (f3 >= i / len(mats)), mt, own)
            if dark:
                self.put(on & np.broadcast_to((rib < 0.26) & (f < 0.93), self.g.shape), dark, own)
            if tip:
                self.put(on & np.broadcast_to(f > 1 - edge, self.g.shape), tip, own)

    def keel(self, u0, u1, high, mat, tip=None, own=None, teeth=0, lean=0.0):
        """The fin on its back, seen edge on: a thin ridge, high [(0..1, cells)]."""
        t = (self.U - u0) / (u1 - u0)
        h = curve(t, high)
        if teeth:
            q = t * teeth
            h = h * (0.35 + 0.65 * (1 - (q - np.floor(q))))
        z0 = self.H * 0.86
        on = (t >= 0) & (t <= 1) & (np.abs(self.Y) < 1.0) & (self.Z > z0) & (self.Z < z0 + h)
        for k in range(3):
            if own is not None and own != k:
                continue
            a = 0 if k == 0 else self.joints[k - 1]
            b = 1.01 if k == 2 else self.joints[k]
            part = on & (((self.U >= a) & (self.U < b)) if own is None else True)
            self.put(part, mat, k)
            if tip:
                self.put(part & (self.Z > z0 + h - 1.6), tip, k)

    def whisker(self, own, pts, r0, r1, mat, tip=None, both=True):
        """A smooth thread through points [(x, y, z), ...]."""
        p = np.asarray(pts, float)
        k = np.linspace(0, len(p) - 1, 10 * len(p))
        q = np.stack([curve(k, list(zip(range(len(p)), p[:, i]))) for i in range(3)], 1)
        for s in ((-1, 1) if both else (1,)):
            for i, c in enumerate(q):
                r = r0 + (r1 - r0) * i / (len(q) - 1)
                n = int(r) + 2
                lo = [int(c[0] + self.sx / 2) - n, int(s * c[1] + self.sy / 2) - n, int(c[2] + self.zc) - n]
                box = tuple(slice(max(0, l), l + 2 * n + 1) for l in lo)
                X, Y, Z = np.ix_(*(np.arange(self.g.shape[a])[box[a]] for a in range(3)))
                d = (X + 0.5 - self.sx / 2 - c[0]) ** 2 + (Y + 0.5 - self.sy / 2 - s * c[1]) ** 2 + (Z + 0.5 - self.zc - c[2]) ** 2
                on = (d <= r * r) & ((self.g[box] == 0) | (self.own[box] != 9))
                self.g[box][on] = M[tip if tip and i > len(q) * 0.88 else mat]
                self.own[box][on] = own

    def ball(self, c, r, mat, own=9, sq=(1, 1, 1)):
        d = ((self.X - c[0]) / sq[0]) ** 2 + ((self.Y - c[1]) / sq[1]) ** 2 + ((self.Z - c[2]) / sq[2]) ** 2
        self.put(d < r * r, mat, own)

    # --------------------------------------------------------------- export

    def lengths(self):
        """[(grid, corner x, corner y, hinge)] of the three lengths."""
        out = []
        x = np.arange(self.sx) + 0.5 - self.sx / 2.0
        cut = [self.L / 2 - j * self.L for j in self.joints]
        for k in range(3):
            front = cut[k - 1] if k else 1e9
            back = cut[k] if k < 2 else -1e9
            keep = np.broadcast_to(((x <= front) & (x > back))[:, None, None], self.g.shape).copy()
            for c in ([front] if k else []) + ([back] if k < 2 else []):
                i = int(np.argmin(np.abs(x - c)))
                w = float(np.ravel(self.W[i])[0])
                keep |= np.broadcast_to((self.X - c) ** 2 + self.Y ** 2 < (w * 0.98) ** 2, self.g.shape)
            on = np.where(self.own == 9, keep, self.own == k) & (self.g > 0)
            g = np.where(on, self.g, 0)
            a, b, _ = np.nonzero(g)
            i0, i1, j0, j1 = a.min(), a.max() + 1, b.min(), b.max() + 1
            out.append((g[i0:i1, j0:j1], (i0 + i1) / 2 - self.sx / 2, (j0 + j1) / 2 - self.sy / 2, 0.0 if k == 0 else front))
        return out

    def export(self, name):
        for k, (g, ax, ay, hinge) in enumerate(self.lengths()):
            save("vx_fish_%s_%d" % (name, k), g, self.book, self.fine, self.zc, {"at": [round(ax, 1), round(-ay, 1)], "hinge": round(hinge, 1), "long": round(self.L, 1)})


def save(name, g, book, fine, zc=0, extra=None):
    top = int(np.nonzero(g.any((0, 1)))[0].max()) + 2
    low = int(np.nonzero(g.any((0, 1)))[0].min())
    g = np.pad(g, ((0, 0), (0, 0), (0, 1)))[:, :, low:top]
    m = V.Model(*g.shape)
    m.g[:] = g
    m.book = book
    m.extra.update({"fine": fine, "true_shade": True, "base": low - zc})
    m.extra.update(extra or {})
    m.export(name, blend=False, preview=False)


# ------------------------------------------------------------- the ice rings


def sprat():
    f = Fish("fish1", 44, [(0, 0.6), (0.12, 3.6), (0.36, 5.6), (0.7, 3.4), (1, 1.3)], [(0, 0.6), (0.14, 3.6), (0.36, 5.6), (0.7, 3.4), (1, 1.4)], (18, 12), seed=3)
    f.body("f1_blue", "f1_belly", "f1_silver")
    f.skin(np.abs(f.A - 0.24) < 0.05, "f1_glow")
    f.scales("f1_blue2", 3.2, 0.45, 0.2)
    f.eyes(0.13, 0.34, 1.3, "f1_frost", "f1_eye")
    f.fan(0, (9, 3), 0.62, 0.36, [(0, 9), (0.5, 8), (1, 3)], ["f1_fin", "f1_fin2"], rays=4, thick=0.8)
    f.fan(2, (-20, 0), 0.42, 0.36, [(0, 14), (0.4, 11), (1, 4)], ["f1_blue", "f1_fin", "f1_fin2"], rays=4, thick=0.9)
    f.keel(0.4, 0.62, [(0, 0), (0.3, 4), (1, 0)], "f1_fin", "f1_fin2")
    return f


def char_():
    f = Fish("fish1", 76, [(0, 1), (0.1, 5.4), (0.34, 9.6), (0.7, 5.6), (1, 1.8)], [(0, 1), (0.1, 5), (0.34, 9), (0.7, 5.2), (1, 1.8)], (28, 22), seed=5)
    f.body("f1_glass", "f1_frost", "f1_glass2")
    # see through: spine, ribs and roe shine through its sides
    f.skin((f.A < 0.055) & (f.U > 0.16), "f1_bone")
    rib = np.abs(((f.U * 26 - f.A * 3.0) % 1) - 0.5) < 0.17
    f.skin(rib & (f.A < 0.30) & (f.U > 0.24) & (f.U < 0.86), "f1_bone")
    q = ((f.U - 0.36) / 0.10) ** 2 + ((f.A - 0.24) / 0.10) ** 2
    f.skin((q < 1) & (f.F > 0.36), "f1_roe")
    f.skin((q < 1) & (f.F > 0.62), "f1_warm")
    f.skin((q < 1.2) & (f.F <= 0.36), "f1_roe2")
    f.skin((f.U < 0.17) & (f.A < 0.45), "f1_silver2")
    f.skin((np.abs(f.U - 0.18 - 0.05 * f.A) < 0.012), "f1_blue")
    f.eyes(0.11, 0.33, 2.0, "f1_warm", "f1_eye")
    f.fan(0, (18, 6), 0.80, 0.42, [(0, 25), (0.4, 21), (1, 9)], ["f1_glass2", "f1_glass", "f1_fin2", "f1_frost"], rays=6, dark="f1_frost2", rise=-0.05)
    f.fan(1, (-9, 6), 0.75, 0.32, [(0, 12), (0.5, 9), (1, 3)], ["f1_glass", "f1_frost"], rays=4, dark="f1_frost2")
    f.fan(2, (-35, 0), 0.40, 0.38, [(0, 29), (0.35, 24), (1, 9)], ["f1_glass2", "f1_glass", "f1_fin2", "f1_frost"], rays=6, dark="f1_frost2")
    f.keel(0.38, 0.62, [(0, 0), (0.25, 8), (1, 1)], "f1_fin2", "f1_frost")
    return f


def pike():
    f = Fish("fish1", 132, [(0, 1.6), (0.07, 3.4), (0.15, 4.4), (0.24, 8.4), (0.5, 9.6), (0.78, 6.6), (1, 2.4)], [(0, 1), (0.1, 3.2), (0.24, 7.6), (0.5, 9), (0.78, 6), (1, 2.4)], (26, 24), seed=8)
    f.body("f1_blue2", "f1_silver", "f1_blue")
    bar = np.sin(f.U * 46 + 1.6 * np.sin(f.A * 9) + 1.5 * (f.N - 0.5))
    f.skin((bar > 0.45) & (f.A < 0.46) & (f.U > 0.2), "f1_night")
    f.skin((bar < -0.72) & (f.A > 0.13) & (f.A < 0.45) & (f.U > 0.2), "f1_frost2")
    f.skin((f.A < 0.04) & (f.U > 0.2), "f1_night")
    f.skin((f.U < 0.2) & (f.A < 0.12), "f1_night")
    f.skin((np.abs(f.U - 0.205 - 0.03 * f.A) < 0.008), "f1_silver2")
    f.skin((np.abs(f.A - 0.42) < 0.05) & (f.U < 0.14), "f1_tooth")
    f.eyes(0.15, 0.26, 2.0, "f1_glow", "f1_eye")
    # a ridge of ice grown along its back
    f.keel(0.26, 0.92, [(0, 1.5), (0.3, 7), (0.75, 5), (1, 1.5)], "f1_frost2", "f1_frost", teeth=11)
    f.fan(0, (30, 6), 0.74, 0.34, [(0, 18), (0.5, 15), (1, 6)], ["f1_blue2", "f1_fin", "f1_fin2"], rays=5, dark="f1_blue")
    f.fan(2, (-34, 5), 0.72, 0.36, [(0, 19), (0.4, 16), (1, 6)], ["f1_blue2", "f1_fin", "f1_fin2"], rays=5, dark="f1_blue")
    f.fan(2, (-62, 0), 0.42, 0.36, [(0, 30), (0.3, 25), (1, 10)], ["f1_blue2", "f1_blue", "f1_fin", "f1_fin2"], rays=6, dark="f1_blue2", tip="f1_frost")
    return f


def rime():
    """Old Rime: a sturgeon as old as the ring it swims in, plated in ice."""
    f = Fish("fish1", 250, [(0, 1.5), (0.05, 8), (0.13, 17), (0.26, 27), (0.5, 24), (0.78, 12), (1, 4)], [(0, 1.5), (0.06, 7), (0.16, 15), (0.3, 22), (0.55, 18), (0.8, 10), (1, 4)], (52, 52), seed=11, fine=0.5)
    f.body("f1_blue2", "f1_silver2", "f1_blue")
    f.skin((f.N > 0.58) & (f.A < 0.5), "f1_night")
    f.skin((f.F > 0.80) & (f.A < 0.6), "f1_silver2")
    f.skin((f.U < 0.13) & (f.F > 0.45) & (f.A < 0.4), "f1_silver2")
    f.skin((np.abs(f.U - 0.215 + 0.045 * np.cos(f.A * 7)) < 0.006), "f1_night")
    # five rows of ice plates
    for a0, wide, n in ((0.0, 0.085, 15), (0.24, 0.075, 19), (0.43, 0.05, 21)):
        t = (f.U - 0.21) / 0.72 * n
        c = t - np.floor(t)
        size = 0.6 + 0.4 * np.sin(np.clip((f.U - 0.2) / 0.75, 0, 1) * math.pi)
        q = np.abs(f.A - a0) / (wide * size) + np.abs(c - 0.5) * 1.7
        out = f.R - 1
        lift = np.clip(1 - q, 0, 1) * (0.26 if a0 == 0 else 0.17)
        band = (f.U > 0.21) & (f.U < 0.93)
        shell = band & (q < 1) & (f.R < 1 + lift)
        f.put(shell & ~(out > 0) & (f.R > 0.8), "f1_frost2")
        f.put(shell & (out > 0), "f1_frost2")
        f.put(shell & (q < 0.52), "f1_frost")
        f.put(shell & (q > 0.86), "f1_silver2")
    f.on = f.on | (f.g > 0)
    f.skin((np.abs(f.A - 0.335) < 0.012) & (f.U > 0.2), "f1_glow")
    f.eyes(0.115, 0.30, 3.0, "f1_glow", "f1_eye")
    for k, (x, y) in enumerate(((112, 7), (106, 11))):
        f.whisker(0, [(x, y, -6), (x + 9 - k * 3, y + 9 + k * 3, -9), (x + 4 - k * 8, y + 20 + k * 6, -9), (x - 12 - k * 10, y + 24 + k * 8, -7)], 1.7, 0.8, "f1_silver2", "f1_glow")
    f.fan(0, (62, 20), 0.80, 0.42, [(0, 58), (0.35, 50), (1, 22)], ["f1_blue2", "f1_blue", "f1_fin", "f1_fin2"], z=-5, rays=9, dark="f1_blue2", tip="f1_frost", notch=0.12, thick=1.5, rise=-0.04)
    f.fan(1, (-34, 16), 0.72, 0.34, [(0, 27), (0.4, 23), (1, 9)], ["f1_blue2", "f1_fin", "f1_fin2"], z=-3, rays=6, dark="f1_blue2", tip="f1_frost", notch=0.12, thick=1.3)
    f.fan(2, (-118, 0), 0.36, 0.34, [(0, 60), (0.25, 48), (1, 18)], ["f1_blue2", "f1_blue", "f1_fin", "f1_fin2"], rays=9, dark="f1_blue2", tip="f1_frost", notch=0.12, thick=1.5)
    return f


# -------------------------------------------------------------- dead ships


def biter():
    f = Fish("fish1", 60, [(0, 5.5), (0.1, 9.5), (0.34, 12.5), (0.7, 7), (1, 2.2)], [(0, 3.5), (0.1, 7), (0.34, 11), (0.7, 6.5), (1, 2.2)], (22, 18), seed=14)
    f.body("f1_rust", "f1_iron", "f1_rust2")
    f.skin((f.N > 0.55) & (f.A < 0.4), "f1_rust3")
    # hull plate it has eaten, grown into its back
    t = f.U * 7.0
    plate = (f.A < 0.22) & (f.U > 0.22) & (f.U < 0.84)
    f.skin(plate, "f1_iron")
    f.skin(plate & (np.abs(t - np.round(t)) < 0.11), "f1_dark")
    f.skin(plate & (np.abs(f.A - 0.155) < 0.018) & (np.abs(t * 2 - np.floor(t * 2) - 0.5) < 0.2), "f1_copper")
    f.skin((np.abs(f.A - 0.22) < 0.014) & (f.U > 0.22) & (f.U < 0.84), "f1_dark")
    f.skin((f.U < 0.035) & (f.A < 0.7), "f1_dark")
    for y in np.arange(-6, 7, 3.0):
        f.ball((30 - abs(y) * 0.35, y, -0.5), 1.35, "f1_tooth", 0, (1.6, 0.8, 1))
    f.eyes(0.13, 0.28, 2.1, "f1_warm", "f1_eye")
    f.fan(0, (10, 9), 0.88, 0.42, [(0, 19), (0.5, 16), (1, 8)], ["f1_rust2", "f1_rust", "f1_rust3"], rays=5, dark="f1_dark", notch=0.2)
    f.fan(2, (-27, 0), 0.42, 0.42, [(0, 22), (0.4, 18), (1, 8)], ["f1_rust2", "f1_rust", "f1_rust3"], rays=5, dark="f1_dark", notch=0.2)
    return f


def gar():
    f = Fish("fish1", 128, [(0, 0.8), (0.18, 2.0), (0.25, 5), (0.5, 6.2), (0.8, 4.4), (1, 1.8)], [(0, 0.8), (0.18, 2.0), (0.25, 5), (0.5, 6.2), (0.8, 4.4), (1, 1.8)], (22, 18), seed=17)
    f.body("f1_copper", "f1_iron", "f1_rust")
    tw = (f.U * 20 + f.A * 1.6) % 1
    f.skin((tw < 0.5) & (f.U > 0.24) & (f.A < 0.55), "f1_dark")
    f.skin((np.abs(tw - 0.5) < 0.06) & (f.U > 0.24) & (f.A < 0.55), "f1_rust3")
    f.skin((f.U < 0.22), "f1_iron")
    f.skin((f.U < 0.17) & (np.abs(((f.U * 60) % 1) - 0.5) < 0.22) & (f.A > 0.25), "f1_tooth")
    f.eyes(0.225, 0.30, 1.5, "f1_lamp", "f1_eye")
    f.fan(0, (22, 4), 0.8, 0.32, [(0, 13), (0.5, 11), (1, 5)], ["f1_rust", "f1_copper", "f1_rust3"], rays=4, dark="f1_rust2")
    f.fan(2, (-42, 3), 0.62, 0.34, [(0, 15), (0.5, 12), (1, 5)], ["f1_rust", "f1_copper", "f1_rust3"], rays=4, dark="f1_rust2")
    f.fan(2, (-60, 0), 0.36, 0.40, [(0, 19), (0.5, 17), (1, 13)], ["f1_rust", "f1_copper", "f1_rust3"], rays=5, dark="f1_rust2")
    return f


def lamper():
    f = Fish("fish1", 74, [(0, 9), (0.08, 15), (0.3, 19.5), (0.55, 14), (0.8, 6), (1, 2.6)], [(0, 4), (0.1, 10), (0.32, 15), (0.6, 10), (1, 2.6)], (34, 22), seed=20)
    f.body("f1_mud", "f1_mud3", "f1_mud2")
    f.skin((f.N > 0.60) & (f.A < 0.5), "f1_mud3")
    f.skin((f.N < 0.38) & (f.A < 0.5), "f1_mud2")
    f.skin((f.U < 0.05) & (f.A < 0.8), "f1_dark2")
    for y in np.arange(-9, 10, 3.0):
        f.ball((37 - abs(y) * 0.33, y, 1.0), 1.5, "f1_tooth", 0, (2.1, 0.65, 1))
    f.eyes(0.17, 0.27, 2.2, "f1_lamp2", "f1_eye")
    for k in range(7):
        a = 0.17 + 0.03 * (k % 2)
        x = 14 - k * 6.5
        u = (37 - x) / 74
        w, h = float(curve(np.array(u), f.wk)), float(curve(np.array(u), f.hk))
        for s in (-1, 1):
            f.ball((x, s * w * math.sin(a * math.pi), h * math.cos(a * math.pi)), 1.1, "f1_lamp")
    f.whisker(0, [(24, 0, 12), (34, 0, 21), (46, 0, 20), (54, 0, 13)], 1.3, 0.8, "f1_mud3", both=False)
    f.ball((55, 0, 11), 4.6, "f1_lamp2", 0)
    f.ball((55, 0, 12), 3.9, "f1_lamp", 0)
    f.fan(0, (6, 16), 0.95, 0.44, [(0, 22), (0.5, 20), (1, 11)], ["f1_mud2", "f1_mud", "f1_mud3"], rays=6, dark="f1_dark2", notch=0.22)
    f.fan(2, (-34, 0), 0.36, 0.42, [(0, 26), (0.5, 24), (1, 18)], ["f1_mud2", "f1_mud", "f1_mud3"], rays=6, dark="f1_dark2", notch=0.22)
    return f


def master():
    """The Harbourmaster: it hangs in dead ships behind a lamp as green as a dock's."""
    f = Fish("fish1", 190, [(0, 26), (0.06, 39), (0.28, 50), (0.52, 37), (0.78, 15), (1, 6)], [(0, 9), (0.08, 22), (0.3, 35), (0.6, 22), (1, 6)], (74, 40), seed=23, fine=0.5)
    f.body("f1_mud", "f1_mud3", "f1_mud2")
    big = noise3(f.g.shape, 20, 77) + 0.12 * (f.F - 0.5)
    f.skin((big > 0.60) & (f.A < 0.45), "f1_mud3")
    f.skin((big < 0.38) & (f.A < 0.45), "f1_mud2")
    f.skin((np.abs(f.U - 0.24 + 0.05 * np.cos(f.A * 6)) < 0.008) & (f.A < 0.6), "f1_dark")
    f.skin((f.U < 0.045) & (f.A < 0.85), "f1_dark2")
    for i, y in enumerate(np.arange(-26, 27, 5.2)):
        f.ball((94 - abs(y) ** 1.5 * 0.055, y, 3.0), 3.0, "f1_tooth", 0, (2.6 if i % 2 else 3.4, 0.62, 1))
    # pieces of ships that have grown into it
    for (x, y, lx, ly, a, mt) in ((8, 14, 17, 11, 0.3, "f1_iron"), (-18, -12, 14, 10, -0.4, "f1_rust"), (32, -20, 11, 9, 0.8, "f1_iron")):
        px = (f.X - x) * math.cos(a) + (f.Y - y) * math.sin(a)
        py = -(f.X - x) * math.sin(a) + (f.Y - y) * math.cos(a)
        on = (np.abs(px) < lx) & (np.abs(py) < ly) & (f.R < 1.06) & (f.R > 0.8) & (f.Z > 0)
        f.put(on, mt)
        f.put(on & ((np.abs(px) > lx - 1.6) | (np.abs(py) > ly - 1.6)), "f1_dark")
        f.put(on & (np.abs(np.abs(px) - lx + 3.5) < 0.9) & (np.abs((py % 5) - 2.5) < 0.9), "f1_copper")
        f.put(on & (f.F > 0.76), "f1_rust2")
    f.on = f.on | (f.g > 0)
    f.eyes(0.16, 0.24, 4.6, "f1_lamp2", "f1_eye")
    for k in range(9):
        a = 0.12 + 0.05 * (k % 2)
        x = 40 - k * 13
        u = (95 - x) / 190
        w, h = float(curve(np.array(u), f.wk)), float(curve(np.array(u), f.hk))
        for s in (-1, 1):
            f.ball((x, s * w * math.sin(a * math.pi), h * math.cos(a * math.pi)), 1.9, "f1_lamp")
    # somebody's harpoons
    f.whisker(0, [(20, 26, 22), (4, 39, 37)], 1.3, 1.3, "f1_iron", "f1_copper", both=False)
    f.whisker(1, [(-26, -20, 20), (-46, -29, 33)], 1.3, 1.3, "f1_iron", "f1_copper", both=False)
    f.whisker(0, [(58, 0, 26), (78, 0, 44), (108, 0, 42), (128, 0, 28)], 2.6, 1.6, "f1_mud3", both=False)
    f.ball((130, 0, 23), 9.5, "f1_iron2", 0, (1, 1, 0.5))
    f.ball((130, 0, 24), 8.0, "f1_lamp2", 0)
    f.ball((130, 0, 26), 7.2, "f1_lamp", 0)
    f.fan(0, (14, 40), 0.95, 0.46, [(0, 50), (0.5, 47), (1, 27)], ["f1_mud2", "f1_mud", "f1_mud3"], rays=8, dark="f1_dark2", notch=0.24, thick=1.6)
    f.fan(2, (-52, 12), 0.75, 0.36, [(0, 32), (0.5, 30), (1, 15)], ["f1_mud2", "f1_mud", "f1_mud3"], rays=6, dark="f1_dark2", notch=0.24, thick=1.4)
    f.fan(2, (-90, 0), 0.34, 0.42, [(0, 56), (0.5, 52), (1, 38)], ["f1_mud2", "f1_mud", "f1_mud3"], rays=8, dark="f1_dark2", notch=0.24, thick=1.6)
    return f


# ------------------------------------------------------------- gas giants


def bream():
    f = Fish("fish2", 66, [(0, 2), (0.1, 9), (0.36, 17.5), (0.72, 9), (1, 2.6)], [(0, 1.5), (0.1, 6), (0.38, 11), (0.72, 6), (1, 2.4)], (26, 20), seed=26)
    f.body("f2_cream", "f2_white", "f2_peach")
    b = f.U * 13 + 0.9 * np.sin(f.Y * 0.22 + 1.0) + 1.3 * (f.N - 0.5)             # belts and zones, like the planet
    s = np.sin(b * 1.7)
    f.skin((s > -0.2) & (f.A < 0.55) & (f.U > 0.17), "f2_peach")
    f.skin((s > 0.35) & (f.A < 0.55) & (f.U > 0.17), "f2_clay")
    f.skin((s > 0.88) & (f.A < 0.55) & (f.U > 0.17), "f2_brick")
    q = ((f.U - 0.52) / 0.075) ** 2 + ((f.Y - 5.5) / 3.6) ** 2                      # and its storm
    f.skin((q < 1.5) & (f.Z > 0), "f2_cream")
    f.skin((q < 1) & (f.Z > 0), "f2_brick")
    f.skin((q < 0.25) & (f.Z > 0), "f2_clay")
    f.eyes(0.14, 0.30, 2.0, "f2_gold", "f2_eye")
    f.fan(0, (9, 13), 0.80, 0.44, [(0, 23), (0.5, 19), (1, 9)], ["f2_clay", "f2_peach", "f2_cream"], rays=6, dark="f2_clay")
    f.fan(2, (-30, 0), 0.42, 0.42, [(0, 26), (0.4, 21), (1, 9)], ["f2_brick", "f2_clay", "f2_peach", "f2_cream"], rays=6, dark="f2_brick")
    f.keel(0.26, 0.8, [(0, 0), (0.3, 5), (1, 0)], "f2_clay", "f2_cream")
    return f


def marlin():
    f = Fish("fish2", 150, [(0, 1.4), (0.11, 1.8), (0.21, 2.8), (0.27, 6.5), (0.42, 11), (0.72, 6), (1, 2)], [(0, 1.4), (0.11, 1.8), (0.21, 2.8), (0.27, 6), (0.42, 10.5), (0.72, 6), (1, 2)], (34, 30), seed=29, joints=(0.52, 0.78))
    f.body("f2_storm", "f2_sail2", "f2_storm3")
    f.skin((np.abs(((f.U * 24 + f.A * 1.0) % 1) - 0.5) < 0.13) & (f.A > 0.08) & (f.A < 0.42) & (f.U > 0.33), "f2_sail2")
    f.skin((np.abs(f.A - 0.36 + 0.03 * np.sin(f.U * 40)) < 0.022) & (f.U > 0.26), "f2_bolt")
    f.skin(f.U < 0.215, "f2_sail2")
    f.eyes(0.262, 0.30, 1.9, "f2_bolt", "f2_eye")
    # the sail along its back lies over to one side as it turns
    f.keel(0.30, 0.82, [(0, 3), (0.12, 14), (0.45, 9), (1, 2)], "f2_sail", "f2_bolt2")
    f.fan(0, (24, 8), 0.86, 0.26, [(0, 34), (0.4, 26), (1, 9)], ["f2_storm", "f2_storm3", "f2_sail", "f2_sail2"], rays=5, dark="f2_storm", curl=0.25)
    f.fan(1, (-18, 7), 0.62, 0.24, [(0, 15), (0.5, 11), (1, 4)], ["f2_storm", "f2_sail"], rays=3)
    f.fan(2, (-72, 0), 0.78, 0.24, [(0, 41), (0.3, 26), (1, 7)], ["f2_storm", "f2_storm3", "f2_sail"], rays=6, dark="f2_storm", curl=-0.35, tip="f2_sail2", edge=0.06)
    return f


def cock():
    """The Weathercock: a dragon of the high cloud, all sails and bands."""
    f = Fish("fish2", 180, [(0, 5), (0.07, 15), (0.24, 25), (0.52, 21), (0.8, 10), (1, 4.5)], [(0, 4), (0.08, 12), (0.26, 20), (0.55, 16), (0.8, 9), (1, 4)], (74, 74), seed=32, fine=0.5)
    f.body("f2_cream", "f2_white", "f2_peach")
    b = f.U * 13 + 0.7 * np.sin(f.Y * 0.14 + 1.0) + 1.0 * (f.N - 0.5)
    s = np.sin(b * 2.0)
    band = (f.U > 0.1)
    f.skin((s > -0.05) & band, "f2_clay")
    f.skin((s > 0.30) & band, "f2_brick")
    f.skin((np.abs(s - 0.30) < 0.10) & band & (f.A < 0.5), "f2_gold")
    f.skin((f.U < 0.1) & (f.N > 0.5), "f2_peach")
    f.skin(f.U < 0.025, "f2_brick")
    f.eyes(0.115, 0.26, 3.2, "f2_bolt", "f2_eye")
    for y0, k in ((8, 0), (13, 1)):
        f.whisker(0, [(72 - k * 7, y0, 11), (80 - k * 8, y0 + 7 + k * 5, 17), (76 - k * 12, y0 + 15 + k * 9, 20)], 1.7, 0.8, "f2_clay", "f2_bolt")
    f.fan(0, (32, 19), 1.12, 0.62, [(0, 62), (0.3, 66), (0.7, 58), (1, 34)], ["f2_brick", "f2_clay", "f2_cream", "f2_clay", "f2_cream", "f2_peach"], rays=11, dark="f2_brick", tip="f2_gold", edge=0.05, notch=0.34, thick=1.4, rise=0.10, wave=1.2)
    f.fan(1, (-20, 16), 0.78, 0.36, [(0, 38), (0.5, 36), (1, 20)], ["f2_brick", "f2_clay", "f2_cream", "f2_peach"], rays=6, dark="f2_brick", tip="f2_gold", edge=0.07, notch=0.34, thick=1.3, rise=0.04)
    f.fan(2, (-84, 0), 0.40, 0.44, [(0, 64), (0.4, 60), (1, 42)], ["f2_brick", "f2_clay", "f2_cream", "f2_clay", "f2_cream", "f2_peach"], rays=9, dark="f2_brick", tip="f2_gold", edge=0.05, notch=0.32, thick=1.5, wave=1.0)
    f.keel(0.16, 0.86, [(0, 6), (0.25, 21), (0.7, 14), (1, 4)], "f2_clay", "f2_gold", teeth=13)
    return f


# -------------------------------------------------------------- hot worlds


def carp():
    f = Fish("fish2", 84, [(0, 3.5), (0.1, 9.5), (0.32, 13.5), (0.7, 7.5), (1, 2.6)], [(0, 2.5), (0.1, 7.5), (0.32, 11.5), (0.7, 7), (1, 2.6)], (30, 24), seed=35)
    f.body("f2_crust", "f2_ember", "f2_crust2")
    f.skin((f.N > 0.6) & (f.A < 0.5), "f2_crust3")
    # its crust cracks as it bends, and it glows between
    n = noise3(f.g.shape, 7, 90)
    c = np.abs(n - 0.5)
    hot = (f.A < 0.55) & (f.U > 0.18)
    f.skin((c < 0.055) & hot, "f2_ember")
    f.skin((c < 0.032) & hot, "f2_lava")
    f.skin((c < 0.013) & hot & (f.N > 0.42), "f2_lava2")
    f.skin((np.abs(f.U - 0.185 - 0.04 * f.A) < 0.010), "f2_lava")
    f.eyes(0.125, 0.30, 2.1, "f2_lava2", "f2_eye")
    f.whisker(0, [(39, 4, -2), (44, 9, -3), (41, 14, -3)], 1.1, 0.6, "f2_crust3", "f2_lava")
    f.fan(0, (18, 10), 0.84, 0.44, [(0, 26), (0.45, 19), (1, 9)], ["f2_crust", "f2_fire3", "f2_fire2", "f2_fire"], rays=6, dark="f2_crust2", notch=0.1)
    f.fan(1, (-12, 8), 0.75, 0.34, [(0, 14), (0.5, 12), (1, 5)], ["f2_fire3", "f2_fire2", "f2_fire"], rays=4, dark="f2_crust2")
    f.fan(2, (-39, 0), 0.42, 0.42, [(0, 35), (0.35, 30), (1, 13)], ["f2_crust", "f2_fire3", "f2_fire2", "f2_fire"], rays=7, dark="f2_crust2", notch=0.12)
    return f


def gurnard():
    f = Fish("fish2", 78, [(0, 4.5), (0.1, 9), (0.26, 10.5), (0.6, 6.4), (1, 2)], [(0, 3), (0.1, 7), (0.26, 9), (0.6, 6), (1, 2)], (26, 40), seed=38)
    f.body("f2_fire3", "f2_pale", "f2_brick")
    f.skin((f.N > 0.55) & (f.A < 0.45), "f2_brick")
    f.skin((f.U < 0.24) & (f.A < 0.36), "f2_ash2")
    f.skin((f.U < 0.24) & (f.A < 0.36) & (f.F > 0.55), "f2_ash")
    f.skin((np.abs(f.A - 0.30) < 0.02) & (f.U > 0.24), "f2_gold")
    f.eyes(0.13, 0.20, 2.0, "f2_teal2", "f2_eye")
    f.keel(0.3, 0.9, [(0, 7), (0.5, 4), (1, 1)], "f2_brick", "f2_gold", teeth=8)
    # wings: rust outside, a peacock's edge
    f.fan(0, (15, 8), 1.12, 0.66, [(0, 34), (0.3, 38), (0.7, 35), (1, 20)], ["f2_brick", "f2_fire3", "f2_fire2", "f2_teal", "f2_teal2"], rays=9, dark="f2_crust", tip="f2_gold", edge=0.06, notch=0.08, rise=0.05)
    f.fan(2, (-37, 0), 0.38, 0.40, [(0, 21), (0.4, 18), (1, 12)], ["f2_fire3", "f2_fire2", "f2_fire"], rays=5, dark="f2_brick")
    return f


def furnace():
    """Old Furnace: a catfish the size of a freighter's boiler, and as hot."""
    f = Fish("fish2", 210, [(0, 23), (0.05, 34), (0.2, 42), (0.45, 32), (0.75, 17), (1, 6)], [(0, 8), (0.06, 17), (0.22, 27), (0.5, 21), (0.8, 13), (1, 6)], (66, 50), seed=41, fine=0.5)
    f.body("f2_crust", "f2_ember", "f2_crust2")
    f.skin((f.N > 0.58) & (f.A < 0.5), "f2_crust3")
    f.skin((f.F > 0.76) & (f.A < 0.5), "f2_ash2")
    n = noise3(f.g.shape, 17, 91)
    c = np.abs(n - 0.5)
    hot = (f.A < 0.58) & (f.U > 0.17)
    f.skin((c < 0.050) & hot, "f2_ember")
    f.skin((c < 0.032) & hot, "f2_lava")
    f.skin((c < 0.014) & hot, "f2_lava2")
    gill = np.abs(((f.U - 0.05 * np.cos(f.A * 5)) * 42) % 1 - 0.5) < 0.24
    f.skin(gill & (f.U > 0.17) & (f.U < 0.245) & (f.A > 0.16) & (f.A < 0.5), "f2_lava2")
    f.skin((f.U < 0.035) & (f.A < 0.9), "f2_lava")
    f.skin((f.U < 0.018) & (f.A < 0.9), "f2_lava2")
    f.skin((f.U < 0.06) & (f.A < 0.17), "f2_crust2")
    f.eyes(0.115, 0.26, 3.2, "f2_lava2", "f2_eye")
    f.whisker(0, [(98, 24, 2), (124, 40, 4), (118, 62, 5), (92, 76, 5)], 2.6, 1.0, "f2_crust3", "f2_lava2")
    f.whisker(0, [(102, 12, -3), (126, 20, -5), (134, 34, -5)], 1.9, 0.9, "f2_crust3", "f2_lava2")
    f.whisker(0, [(84, 13, 17), (92, 20, 24), (86, 30, 27)], 1.7, 0.9, "f2_crust3", "f2_lava2")
    f.fan(0, (42, 34), 0.88, 0.46, [(0, 58), (0.45, 53), (1, 27)], ["f2_crust2", "f2_crust", "f2_fire3", "f2_fire2", "f2_fire"], rays=8, dark="f2_crust2", notch=0.14, thick=1.6)
    f.fan(1, (-26, 22), 0.75, 0.34, [(0, 28), (0.5, 25), (1, 11)], ["f2_crust", "f2_fire3", "f2_fire2", "f2_fire"], rays=5, dark="f2_crust2", notch=0.14, thick=1.4)
    f.fan(2, (-99, 0), 0.40, 0.44, [(0, 58), (0.45, 54), (1, 37)], ["f2_crust2", "f2_crust", "f2_fire3", "f2_fire2", "f2_fire"], rays=8, dark="f2_crust2", notch=0.16, thick=1.6)
    f.keel(0.30, 0.55, [(0, 3), (0.25, 13), (1, 2)], "f2_crust3", "f2_lava")
    return f


# ---------------------------------------------------------------- nebulae


def silkfin():
    f = Fish("fish3", 58, [(0, 1.6), (0.12, 5.4), (0.36, 8), (0.72, 5), (1, 2.4)], [(0, 1.6), (0.12, 5), (0.36, 7.5), (0.72, 5), (1, 2.4)], (50, 40), seed=44)
    f.body("f3_plum", "f3_pink", "f3_plum2")
    f.scales("f3_violet", 3.4, 0.7, 0.45, 0.2)
    f.skin((f.U < 0.17), "f3_night")
    f.skin((np.abs(f.A - 0.3) < 0.03) & (f.U > 0.17), "f3_glow")
    f.eyes(0.125, 0.30, 1.6, "f3_mint", "f3_eye")
    sail = ["f3_plum2", "f3_violet2", "f3_pink2", "f3_pink", "f3_pink3"]
    f.fan(0, (10, 5), 0.95, 0.42, [(0, 26), (0.5, 28), (1, 17)], sail, rays=7, dark="f3_plum2", notch=0.18, wave=0.7)
    f.fan(1, (-6, 6), 0.50, 0.32, [(0, 30), (0.5, 34), (1, 25)], sail, rays=6, dark="f3_plum2", notch=0.2, z=-1, wave=0.8)
    f.fan(2, (-25, 0), 0.52, 0.56, [(0, 42), (0.3, 50), (0.75, 47), (1, 40)], sail, rays=10, dark="f3_plum2", notch=0.2, wave=1.0, z=0.5)
    f.keel(0.25, 0.9, [(0, 2), (0.6, 11), (1, 7)], "f3_pink2", "f3_pink3")
    return f


def eel():
    f = Fish("fish3", 176, [(0, 2), (0.05, 5), (0.12, 6), (0.5, 5.6), (0.85, 3.4), (1, 1)], [(0, 2), (0.05, 5), (0.12, 6.2), (0.5, 6), (0.85, 3.6), (1, 1)], (16, 22), seed=47, joints=(0.33, 0.66))
    f.body("f3_night", "f3_plum2", "f3_night")
    f.skin((f.N > 0.6) & (f.A < 0.5), "f3_plum2")
    note = np.abs(((f.U * 15) % 1) - 0.5)
    f.skin((np.abs(f.A - 0.27) < 0.055) & (note < 0.20) & (f.U > 0.12), "f3_teal")
    f.skin((np.abs(f.A - 0.27) < 0.035) & (note < 0.13) & (f.U > 0.12), "f3_mint")
    f.eyes(0.05, 0.30, 1.5, "f3_mint", "f3_eye")
    # one ribbon of fin runs down each side
    for s in (-1, 1):
        e = f.W + 1.0 + 5.5 * np.clip((f.U - 0.10) / 0.08, 0, 1) * np.clip((1 - f.U) / 0.25, 0, 1) * (1 + 0.16 * np.sin(f.U * 60))
        zz = 0.9 * np.sin(f.U * 60 + 1)
        on = (f.Y * s > 0) & (np.abs(f.Y) < e) & (f.U > 0.10) & (f.U < 0.995) & (np.abs(f.Z - zz) < 1.0) & (f.g == 0)
        k = (np.abs(f.Y) - f.W) / np.maximum(e - f.W, 1)
        for i, mt in enumerate(["f3_plum", "f3_violet2", "f3_violet", "f3_lilac"]):
            f.put(on & (k >= i / 4), mt)
    f.W = f.W + 6.5 * np.clip((f.U - 0.10) / 0.08, 0, 1) * np.clip((1 - f.U) / 0.25, 0, 1)
    f.fan(0, (72, 5), 1.0, 0.45, [(0, 10), (0.5, 9), (1, 5)], ["f3_violet2", "f3_violet", "f3_lilac"], rays=4)
    return f


def bride():
    """The Bride: nobody has seen all of her train."""
    f = Fish("fish3", 170, [(0, 3), (0.08, 12), (0.28, 21), (0.6, 14), (1, 5)], [(0, 3), (0.08, 10), (0.28, 18), (0.6, 13), (1, 5)], (84, 72), seed=50, fine=0.5)
    f.body("f3_pearl", "f3_white", "f3_pearl2")
    f.scales("f3_gold", 6.0, 0.9, 0.42, 0.10)
    f.skin((f.N > 0.66) & (f.A < 0.24) & (f.U > 0.12), "f3_gold")
    f.skin((np.abs(f.U - 0.155 - 0.06 * f.A) < 0.008), "f3_gold2")
    f.skin((f.U < 0.10) & (f.A < 0.16), "f3_gold")
    f.eyes(0.10, 0.28, 2.8, "f3_glow", "f3_eye")
    f.whisker(0, [(80, 7, 2), (98, 16, 5), (98, 30, 7), (82, 42, 7)], 1.6, 0.8, "f3_gold", "f3_glow")
    veil = ["f3_pearl", "f3_pearl2", "f3_lilac", "f3_violet", "f3_pink", "f3_pink3", "f3_white"]
    f.fan(0, (40, 15), 0.92, 0.46, [(0, 58), (0.45, 66), (1, 38)], veil, rays=10, dark="f3_pearl2", tip="f3_gold", edge=0.04, notch=0.16, thick=1.3, wave=1.3, z=1)
    f.fan(1, (-8, 15), 0.46, 0.30, [(0, 62), (0.5, 72), (1, 56)], veil, rays=7, dark="f3_pearl2", tip="f3_gold", edge=0.04, notch=0.18, thick=1.3, wave=1.3, z=-2)
    f.fan(2, (-78, 0), 0.44, 0.50, [(0, 70), (0.3, 84), (0.75, 80), (1, 66)], veil, rays=12, dark="f3_pearl2", tip="f3_gold", edge=0.035, notch=0.16, thick=1.4, wave=1.5)
    f.keel(0.2, 0.92, [(0, 4), (0.55, 17), (1, 9)], "f3_lilac", "f3_white")
    return f


# ------------------------------------------- the ones that do not swim like fish


def grid(sx, sy, sz):
    g = np.zeros((sx, sy, sz), np.uint8)
    x, y, z = np.meshgrid(np.arange(sx) + 0.5 - sx / 2, np.arange(sy) + 0.5 - sy / 2, np.arange(sz) + 0.5, indexing="ij")
    return g, x, y, z


def rod(g, x, y, z, a, b, r0, r1, mat):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / (d @ d), 0, 1)
    q = (x - a[0] - t * d[0]) ** 2 + (y - a[1] - t * d[1]) ** 2 + (z - a[2] - t * d[2]) ** 2
    on = q <= (r0 + (r1 - r0) * t) ** 2
    g[on] = M[mat]
    return on


def squid(pose):
    """Lantern squid: it flies backwards, mantle first."""
    g, x, y, z = grid(112, 60, 22)
    open_ = [0.0, 0.5, 1.0][pose]
    u = (50 - x) / 52                                              # the mantle, its point at +x
    w = np.where((u >= 0) & (u <= 1), curve(u, [(0, 0.5), (0.3, 6), (0.75, 8.6 + open_), (1, 7.4)]), 0)
    zc = 10
    r = np.hypot(y / np.maximum(w, 1e-3), (z - zc) / np.maximum(w * 0.86, 1e-3))
    on = (r < 1) & (w > 0.4)
    n = noise3(g.shape, 6, 60)
    g[on] = M["f2_rose"]
    g[on & (n > 0.55)] = M["f2_rose2"]
    g[on & (np.abs(y) < 0.18 * w) & (z > zc)] = M["f2_brick"]
    dots = (np.abs((u * 9) % 1 - 0.5) < 0.26) & (np.abs(np.abs(y) - 0.55 * w) < 1.4) & (z > zc) & (u > 0.2)
    g[on & dots] = M["f2_bolt"]
    fin = (u > 0.02) & (u < 0.50) & (np.abs(y) < w + 13 * np.sin(np.clip(u / 0.50, 0, 1) * math.pi) ** 0.8) & (np.abs(z - zc - np.abs(y) * (0.10 - 0.18 * open_)) < 1.1) & ~on
    g[fin] = M["f2_rose"]
    g[fin & (np.abs(y) > w + 5)] = M["f2_rose2"]
    head = ((x + 5) / 6.5) ** 2 + (y / 6.2) ** 2 + ((z - zc) / 5) ** 2 < 1
    g[head] = M["f2_rose2"]
    for s in (-1, 1):
        for rad, mt in ((2.7, "f2_gold"), (1.8, "f2_eye")):
            g[(x + 5) ** 2 + (y - s * 5.2) ** 2 + (z - zc - 1.6) ** 2 < rad ** 2] = M[mt]
    for i in range(6):                                             # arms trail out behind
        a = (i - 2.5) / 2.5
        sp = 3.2 + 6.5 * open_
        long = 34 if i in (0, 5) else 24
        p = [np.array((-8, a * 4, zc - 0.5))]
        for k in range(1, 6):
            t = k / 5
            p.append(np.array((-8 - long * t, a * (4 + sp * math.sin(t * 2.2)), zc - 0.5 + 0.8 * math.sin(t * 5 + i))))
        for k in range(5):
            rod(g, x, y, z, p[k], p[k + 1], 1.9 - 0.25 * k, 1.65 - 0.25 * k, "f2_rose" if k % 2 == 0 else "f2_rose2")
        if i in (0, 5):
            e = p[-1]
            g[((x - e[0]) / 4) ** 2 + ((y - e[1]) / 2.4) ** 2 + ((z - e[2]) / 2) ** 2 < 1] = M["f2_bolt"]
    return g, "fish2", 0.4, 10


def jelly(pose):
    """Bell drifter, from above: a bell of cloud with a flower in it."""
    k = [1.0, 0.93, 0.84][pose]
    g, x, y, z = grid(76, 76, 24)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    big = 27 * k * (1 + 0.035 * np.cos(a * 16))
    top = 8 + 13 * (1 + (1 - k) * 1.4) * np.sqrt(np.clip(1 - (r / big) ** 2, 0, 1))
    on = (r < big) & (z < top) & (z > top - 4.5)
    f = r / big
    for lim, mt in ((0, "f3_bell"), (0.45, "f3_bell2"), (0.80, "f3_violet2"), (0.90, "f3_lilac")):
        g[on & (f >= lim)] = M[mt]
    g[on & (np.abs(np.sin(a * 8)) < 0.13) & (f > 0.42)] = M["f3_bell3"]
    pet = np.abs(((a / (TAU / 4)) % 1) - 0.5) * 2                  # four rings, the flower
    c = np.stack([np.cos(np.floor(a / (TAU / 4)) * TAU / 4 + TAU / 8), np.sin(np.floor(a / (TAU / 4)) * TAU / 4 + TAU / 8)])
    d = np.hypot(x - c[0] * 8.5 * k, y - c[1] * 8.5 * k)
    g[on & (d < 6.0)] = M["f3_pink2"]
    g[on & (np.abs(d - 5.0) < 1.3)] = M["f3_glow"]
    assert pet is not None
    rng = np.random.default_rng(5)
    for i in range(18):                                            # threads that float out from under the rim
        b = i / 18 * TAU
        q = np.array((math.cos(b), math.sin(b)))
        nn = np.array((-q[1], q[0]))
        r0 = 26 * k
        long = 9 + rng.random() * 3 + (1 - k) * 14
        p = [np.array((*(q * (r0 + long * t) + nn * 2.0 * math.sin(t * 5 + i * 1.7 + pose)), 6.5 - 2.5 * t)) for t in (0, 0.33, 0.66, 1)]
        for j in range(3):
            rod(g, x, y, z, p[j], p[j + 1], 0.95, 0.8, "f3_lilac" if j < 2 else "f3_glow")
    return g, "fish3", 0.42, 10


def crab(pose):
    """Slag crab: walks on hot rock, holds on to anything."""
    g, x, y, z = grid(84, 88, 26)
    n = noise3(g.shape, 6, 66)
    sw = [-0.16, 0.0, 0.16][pose]
    for s in (-1, 1):
        for i in range(4):                                         # legs
            b = 1.15 + i * 0.36 + (sw if (i + (s > 0)) % 2 else -sw)
            q = np.array((math.cos(b), s * math.sin(b)))
            p0, p1, p2 = q * 14, q * 26 + np.array((0, 0)), q * 35 - np.array((3.0, 0))
            rod(g, x, y, z, (*p0, 8), (*p1, 14), 2.6, 2.0, "f2_crust3")
            rod(g, x, y, z, (*p1, 14), (*p2, 3), 1.9, 0.8, "f2_ember")
        c0, c1, c2 = (13, s * 13, 8), (25, s * 22, 10), (33, s * 15, 9)
        rod(g, x, y, z, c0, c1, 3.0, 3.0, "f2_crust3")
        big = 1.25 if s > 0 else 0.95
        q = ((x - c2[0]) / (9.5 * big)) ** 2 + ((y - c2[1]) / (6.2 * big)) ** 2 + ((z - c2[2]) / (5 * big)) ** 2
        cl = q < 1
        g[cl] = M["f2_crust"]
        g[cl & (n > 0.5)] = M["f2_crust3"]
        g[cl & (x > c2[0] + 1) & (np.abs(y - c2[1] + s * 1.0) < 1.5)] = 0       # the gap of its claw
        g[cl & (x > c2[0] + 1) & (np.abs(np.abs(y - c2[1] + s * 1.0) - 2.0) < 0.7) & (g > 0)] = M["f2_lava"]
    r = np.hypot(x / 15.5, y / 19.5)
    top = 7 + 10 * np.sqrt(np.clip(1 - r ** 2.4, 0, 1))
    on = (r < 1) & (z < top) & (z > 4)
    g[on] = M["f2_crust"]
    g[on & (n > 0.56)] = M["f2_crust3"]
    c = np.abs(noise3(g.shape, 8, 67) - 0.5)
    g[on & (c < 0.05)] = M["f2_ember"]
    g[on & (c < 0.03)] = M["f2_lava"]
    g[on & (c < 0.012)] = M["f2_lava2"]
    g[on & (r > 0.93)] = M["f2_ash2"]
    for s in (-1, 1):
        rod(g, x, y, z, (13, s * 5, 11), (18, s * 6, 16), 1.2, 1.2, "f2_crust3")
        g[(x - 18.5) ** 2 + (y - s * 6) ** 2 + (z - 17) ** 2 < 5] = M["f2_lava2"]
    return g, "fish2", 0.42, 9


# ------------------------------------------------------------------- tackle


def lure(kind):
    """What hangs on the end of the line, its eye to the front (+x): each made
    for its own water."""
    g, x, y, z = grid(56, 40, 24)
    c = 12
    d = z - c
    rnd = np.random.RandomState(7)

    def ball(at, r, mat, sq=(1, 1, 1)):
        g[((x - at[0]) / sq[0]) ** 2 + ((y - at[1]) / sq[1]) ** 2 + ((d - at[2]) / sq[2]) ** 2 < r * r] = M[mat]

    def line(a, b, r0, r1, mat):
        rod(g, x, y, z, (a[0], a[1], a[2] + c), (b[0], b[1], b[2] + c), r0, r1, mat)

    def hooks(at, r=7.0):
        for k in range(3):
            q = TAU * k / 3 + 0.5
            u, v = math.cos(q), math.sin(q)
            line((at, 0, 0), (at - 5, u * r * 0.45, v * r * 0.45), 1.0, 0.9, "steel")
            line((at - 5, u * r * 0.45, v * r * 0.45), (at - 5.4, u * r, v * r), 0.9, 0.9, "steel")
            line((at - 5.4, u * r, v * r), (at - 1.5, u * r * 1.05, v * r * 1.05), 0.9, 0.5, "steel")

    def eye(at):
        ring = np.hypot(x - at, y)
        g[(ring < 2.7) & (ring > 1.4) & (np.abs(d) < 0.9)] = M["steel"]

    if kind == "spoon":                                  # a dished leaf of bright steel with a red stripe
        t = (x + 13) / 26
        w = 8.6 * np.sqrt(np.clip(t * (1 - t) * 4, 0, 1)) * (1.15 - 0.5 * t)
        dish = d - 0.8 - 0.055 * y ** 2 + 1.0 * np.cos(t * math.pi)
        leaf = (t > 0) & (t < 1) & (np.abs(y) < w) & (np.abs(dish) < 1.1)
        g[leaf] = M["radiator"]
        g[leaf & (np.abs(y) > w - 1.3)] = M["steel"]
        g[leaf & (np.abs(y - 0.5 * x - 0.5) < 1.7)] = M["war_red"]
        line((11, 0, 1.8), (14, 0, 0), 1.0, 0.9, "steel")
        hooks(-14)
        eye(15.6)
    elif kind == "ice":                                  # a lead head with long shards of ice behind it
        for k in range(9):
            q = TAU * k / 9
            r = 2.8 + 1.6 * (k % 3)
            line((8, math.cos(q) * 1.4, math.sin(q) * 1.4), (-9 - 5.0 * (k % 3), math.cos(q) * r * 1.5, math.sin(q) * r), 2.3, 0.4, ("helix_white", "helix_cyan", "helix_glow")[k % 3])
        ball((9, 0, 0), 4.6, "steel2")
        ball((9, 0, 0), 4.7, "helix_cyan", (0.35, 1, 1))
        for s in (-1, 1):
            ball((11, s * 3.2, 1.8), 1.5, "helix_glow")
        hooks(-10, 6.0)
        eye(15)
    elif kind == "spark":                                # a fly: striped body, hackle, two bright wings
        for k in range(46):
            q, up = rnd.uniform(0, TAU), rnd.uniform(5.5, 9.0)
            line((5, 0, 0), (1 - rnd.uniform(0, 5), math.cos(q) * up, math.sin(q) * up), 0.75, 0.5, "opt_yellow" if k % 3 else "war_gun2")
        for s in (-1, 1):
            t = np.hypot((x + 4) / 11, (y - s * 8.5 - s * 0.35 * (-x - 4)) / 3.8)
            g[(t < 1) & (np.abs(d - 3) < 0.8)] = M["radiator"]
            g[(t < 1) & (t > 0.72) & (np.abs(d - 3) < 0.8)] = M["lamp_amber"]
        body = (x / 13) ** 2 + (y / 3.1) ** 2 + (d / 3.1) ** 2 < 1
        g[body] = M["war_gun2"]
        g[body & (np.abs((x * 0.22) % 1 - 0.5) < 0.24)] = M["opt_yellow"]
        ball((10, 0, 0), 3.6, "lamp_amber")
        hooks(-12, 6.0)
        eye(15)
    elif kind == "ember":                                # a fat black plug, cracked and alight inside, with a diving lip
        t = np.clip((x + 13) / 25, 0, 1)
        r = 7.0 * np.sin(np.pi * np.clip(t * 0.86 + 0.10, 0, 1)) ** 0.7
        body = (x > -13) & (x < 12) & (y ** 2 + (d * 1.1) ** 2 < r ** 2)
        g[body] = M["war_gun2"]
        n = noise3(g.shape, 5.0, 3)
        g[body & (np.abs(n - 0.5) < 0.045)] = M["furnace"]
        g[body & (np.abs(x - 6) < 1.0)] = M["copper"]
        g[body & (np.abs(x + 9) < 1.0)] = M["copper"]
        lip = (x > 9) & (x < 19) & (np.abs(y) < 5.6 - 0.02 * (x - 14) ** 2 * 3) & (np.abs(d + 1 + (x - 9) * 0.55) < 0.9)
        g[lip] = M["copper"]
        for s in (-1, 1):
            ball((8, s * 4.0, 3.0), 1.9, "lamp_white")
            ball((8.6, s * 4.6, 3.6), 1.2, "furnace")
        hooks(-12)
        eye(14)
    elif kind == "bloom":                                # a night flower folded shut over its light
        for k in range(6):
            q = TAU * k / 6
            u, v = math.cos(q), math.sin(q)
            for i in range(12):
                t = i / 11
                r = 1.4 + 6.6 * math.sin(t * 2.5) ** 1.2
                ball((10 - 22 * t, u * r, v * r), 2.5 - 1.3 * t, "umbra_violet" if t < 0.72 else "umbra_seam", (1, 1, 1))
            line((10, u * 1.5, v * 1.5), (-1, u * 9.2, v * 9.2), 0.7, 0.6, "corv_gold")
        ball((-6, 0, 0), 3.6, "umbra_seam")
        ball((11, 0, 0), 2.7, "corv_gold")
        hooks(-10, 6.0)
        eye(15)
    else:                                                # a berth lamp: green glass in a brass cage
        glass = (np.abs(x) < 7.5) & (y ** 2 + d ** 2 < 5.0 ** 2)
        g[glass] = M["green_glow"]
        for k in range(6):
            q = TAU * k / 6 + 0.3
            line((-8, math.cos(q) * 5.8, math.sin(q) * 5.8), (8, math.cos(q) * 5.8, math.sin(q) * 5.8), 0.9, 0.9, "brass")
        for at, r in ((-8.4, 6.6), (8.4, 6.6), (0, 6.2), (10.4, 4.6), (12.2, 2.6)):
            g[(np.abs(x - at) < (0.7 if at == 0 else 1.1)) & (y ** 2 + d ** 2 < r * r) & ((at != 0) | (y ** 2 + d ** 2 > 25))] = M["brass" if at in (0, 10.4) else "rust2"]
        hooks(-9)
        eye(15)
    return g, None, 0.4, c


def boom(part):
    """The fishing boom that unfolds on your hull: its foot with the reel, and the rod."""
    if part == "foot":
        g, x, y, z = grid(36, 30, 24)
        r = np.hypot(x, y)
        g[(r < 11) & (z < 3)] = M["gunmetal"]
        g[(r < 11) & (r > 9.3) & (z < 4)] = M["steel2"]
        g[(np.abs(y) > 5.5) & (np.abs(y) < 8) & (np.abs(x) < 8 - z * 0.18) & (z < 18) & (z > 2)] = M["steel2"]
        d = np.hypot(x, z - 11)
        g[(d < 8) & (np.abs(y) < 5.5)] = M["cyan_dim"]
        g[(d < 8) & (np.abs(y) < 5.5) & (np.abs((y * 0.9) % 1 - 0.5) < 0.22)] = M["cyan"]
        g[(d < 9.5) & (np.abs(np.abs(y) - 5.0) < 0.9)] = M["brass"]
        g[(d < 2) & (np.abs(y) < 12) & (np.abs(y) > 7)] = M["brass"]
        return g, None, 0.4, 0
    g, x, y, z = grid(132, 14, 16)
    c = 7
    t = (x + 64) / 128
    wide = 3.6 - 2.6 * t
    on = (np.abs(y) < wide) & (np.abs(z - c) < wide) & (t > 0) & (t < 1)
    g[on] = M["ivory"]
    g[on & (t < 0.16)] = M["gunmetal2"]
    for k in range(6):
        g[on & (np.abs(t - 0.2 - k * 0.15) < 0.014)] = M["brass"]
        q = 0.2 + k * 0.15
        ring = np.hypot(y, z - c - (3.6 - 2.6 * q) - 1.6)
        g[(np.abs(t - q) < 0.008) & (ring < 2.4) & (ring > 1.2)] = M["steel"]
    g[(x - 62) ** 2 + y ** 2 + (z - c) ** 2 < 5] = M["lamp_amber"]
    return g, None, 0.4, c


FISH = {"sprat": sprat, "char": char_, "pike": pike, "rime": rime, "biter": biter, "gar": gar, "lamper": lamper, "master": master,
        "bream": bream, "marlin": marlin, "cock": cock, "carp": carp, "gurnard": gurnard, "furnace": furnace, "silkfin": silkfin, "eel": eel, "bride": bride}
POSED = {"squid": squid, "jelly": jelly, "crab": crab}
LURES = ["spoon", "ice", "spark", "ember", "bloom", "lamp"]


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    for n, fn in FISH.items():
        if not want or n in want:
            fn().export(n)
            print(n)
    for n, fn in POSED.items():
        if not want or n in want:
            for p in range(3):
                g, book, fine, zc = fn(p)
                save("vx_fish_%s_%d" % (n, p), g, book, fine, zc)
            print(n)
    for k in LURES:
        if not want or "lures" in want:
            g, book, fine, zc = lure(k)
            save("vx_fish_lure_" + k, g, book, fine, zc)
    for k in ("foot", "rod"):
        if not want or "boom" in want:
            g, book, fine, zc = boom(k)
            save("vx_fish_boom_" + k, g, book, fine, zc)


if __name__ == "__main__":
    main()
