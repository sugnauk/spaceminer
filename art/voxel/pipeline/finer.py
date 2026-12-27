"""Twice the voxels at the same size, for scripts written in world voxels.

A `finer.Model(36, 12, 16)` is 36 x 12 x 16 world voxels, kept as cells of
half a voxel (manifest "fine": 0.5, so the game draws it the same size and
every footprint and anchor stays put). Coordinates stay world voxels and now
take half steps: `m.box(-3, -5, 2.5, 3, -4.5, 3, "steel")` is a half-voxel
lip. Cylinders, ellipsoids and masks come out round at the finer cell.

K, KI and KL are kit_station, kit_int and kit_lm with the helpers that index
cells directly replaced by ones that know the finer grid, so a script swaps
its imports and keeps its calls:

    from finer import K, KI, KL, V

`export()` also rolls off the upper rims of solid bodies by one fine voxel
(soften), which is what makes a box read as an object and not a tile, and
trims empty layers above the model. Set `m.soft = False` for flat pieces and
anything that must keep a hard rim.
"""
import math
import random
import types

import numpy as np

import kit_int
import kit_lm
import kit_station
import voxlib

M = voxlib.M
KEEP = [M[k] for k in ("lamp_red", "lamp_green", "lamp_amber", "lamp_white", "lamp_blue", "cyan", "umbra_seam", "red_glow", "teal_glow", "helix_glow")]
MAX_SHEET = 16384                 # the widest texture every GPU takes


def mat_id(mat):
    return M[mat] if isinstance(mat, str) else mat


def _inner(mask, n=1):
    for _ in range(n):
        p = np.pad(mask, 1)
        mask = mask & p[2:, 1:-1] & p[:-2, 1:-1] & p[1:-1, 2:] & p[1:-1, :-2]
    return mask


def _grow(mask, n=1):
    for _ in range(n):
        p = np.pad(mask, 1)
        mask = mask | p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2]
    return mask


def noise3(shape, scale, seed):
    """Smooth value noise in 0..1 over a grid (trilinear on a coarse lattice)."""
    rng = np.random.default_rng(seed)
    sx, sy, sz = shape
    gx, gy, gz = int(sx / scale) + 2, int(sy / scale) + 2, int(sz / scale) + 2
    lat = rng.random((gx, gy, gz))
    x = np.arange(sx)[:, None, None] / scale
    y = np.arange(sy)[None, :, None] / scale
    z = np.arange(sz)[None, None, :] / scale
    x0, y0, z0 = np.floor(x).astype(int), np.floor(y).astype(int), np.floor(z).astype(int)
    fx, fy, fz = x - x0, y - y0, z - z0
    fx, fy, fz = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy), fz * fz * (3 - 2 * fz)

    def L(i, j, k):
        return lat[x0 + i, y0 + j, z0 + k]
    c00 = L(0, 0, 0) * (1 - fx) + L(1, 0, 0) * fx
    c10 = L(0, 1, 0) * (1 - fx) + L(1, 1, 0) * fx
    c01 = L(0, 0, 1) * (1 - fx) + L(1, 0, 1) * fx
    c11 = L(0, 1, 1) * (1 - fx) + L(1, 1, 1) * fx
    c0 = c00 * (1 - fy) + c10 * fy
    c1 = c01 * (1 - fy) + c11 * fy
    return c0 * (1 - fz) + c1 * fz


class Model(voxlib.Model):
    """f: the size of a cell in world voxels. Two thirds instead of a half is
    for a piece too long and tall for one sheet (MAX_SHEET): keep its lips and
    slabs 0.7 or thicker there, or they fall between two cells."""

    def __init__(self, sx, sy, sz, f=0.5):
        super().__init__(int(round(sx / f)), int(round(sy / f)), int(round(sz / f)))
        self.f = f
        self.extra["fine"] = round(f, 6)
        self.soft = True

    def _grid(self):
        x, y, z = super()._grid()
        return x * self.f, y * self.f, z * self.f

    # -------------------------------------------------------------- shapes

    def paint_top(self, mask2d, mat, depth=1):
        """Repaint the top `depth` world voxels (0.5 = one fine cell)."""
        return super().paint_top(mask2d, mat, max(1, int(round(depth / self.f))))

    def dot(self, x, y, z, mat, r=0.5):
        """A bead: every cell within r of the point (r 0.5: about 2 x 2 x 2)."""
        X, Y, Z = self._grid()
        return self.fill((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2 <= r * r, mat)

    def bar(self, a, b, r, mat, r2=None, **kw):
        """A round bar (or cone r -> r2) between two points."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        if not kw:                                                       # only the cells it can reach
            f = self.f
            half = np.array((self.sx * f / 2, self.sy * f / 2, 0.0))
            far = max(r, r if r2 is None else r2) + 1.0
            lo = np.maximum(np.floor((np.minimum(a, b) - far + half) / f), 0).astype(int)
            hi = np.minimum(np.ceil((np.maximum(a, b) + far + half) / f), (self.sx, self.sy, self.sz)).astype(int)
            if (hi <= lo).any():
                return self
            cut = tuple(slice(p, q) for p, q in zip(lo, hi))
            X, Y, Z = (np.arange(p, q) * f + f / 2 - h for p, q, h in zip(lo, hi, half))
            X, Y, Z = X[:, None, None], Y[None, :, None], Z[None, None, :]
            v = b - a
            t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
            d2 = (X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + (Z - a[2] - t * v[2]) ** 2
            rr = r if r2 is None else r + (r2 - r) * t
            self.g[cut][d2 <= rr * rr] = mat_id(mat)
            return self
        X, Y, Z = self._grid()
        v = b - a
        t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
        d2 = (X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + (Z - a[2] - t * v[2]) ** 2
        rr = r if r2 is None else r + (r2 - r) * t
        return self.fill(d2 <= rr * rr, mat, **kw)

    def sag(self, a, b, drop, r, mat, n=14):
        """A hanging cable from a to b, its middle `drop` lower."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        pts = [a + (b - a) * t - np.array([0, 0, 4 * drop * t * (1 - t)]) for t in np.linspace(0, 1, n + 1)]
        for p, q in zip(pts, pts[1:]):
            self.bar(p, q, r, mat)

    def col(self, mask2d, z0, z1, mat, **kw):
        """Columns of mask2d filled z0..z1 (numbers or per-column arrays)."""
        Z = self._grid()[2]
        lo, hi = (np.atleast_3d(np.broadcast_to(np.asarray(q, float), mask2d.shape)) for q in (z0, z1))
        return self.fill(mask2d[:, :, None] & (Z > lo) & (Z < hi), mat, **kw)

    def block(self, x0, y0, z0, x1, y1, z1, mat, r=0.5, top=None):
        """A box with its upright corners rounded by r, and an optional lid tone."""
        X, Y, Z = self._grid()
        d = np.hypot(X - np.clip(X, x0 + r, x1 - r), Y - np.clip(Y, y0 + r, y1 - r))
        on = (d <= r) & (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1) & (Z >= z0) & (Z <= z1)
        self.fill(on, mat)
        if top:
            self.fill(on & (Z > z1 - self.f), top)
        return self

    def sink(self, x0, x1, z0, z1, y, depth, mat):
        """A panel sunk `depth` into the south face that stands at y."""
        self.box(x0, y - 0.01, z0, x1, y + depth, z1, 0)
        return self.box(x0, y + depth, z0, x1, y + depth + self.f, z1, mat, only_solid=True)

    # -------------------------------------------------------------- finish

    def soften(self):
        """Roll off the open upper rim of every body at least 3 voxels wide."""
        g = self.g
        solid = g > 0
        for z in range(self.sz):
            s = solid[:, :, z]
            if not s.any():
                continue
            up = solid[:, :, z + 1] if z + 1 < self.sz else np.zeros_like(s)
            wide = _grow(_inner(s, 3), 3)
            under = solid[:, :, z - 1] if z else np.zeros_like(s)
            cut = s & ~_inner(s) & wide & ~up & under & ~np.isin(g[:, :, z], KEEP)
            g[cut, z] = 0

    def export(self, name, blend=True, preview=True, pad=1):
        if self.soft:
            self.soften()
        top = max(2, int(self.heights().max())) + 1                  # one empty layer over the roof, or it draws dark
        self.g = np.pad(self.g, ((0, 0), (0, 0), (0, 1)))[:, :, :top]
        self.sz = top
        if (self.sx + 2 * pad) * (top + 1) > MAX_SHEET:
            raise SystemExit("%s: %d x %d layers is wider than %d" % (name, self.sx, top, MAX_SHEET))
        return super().export(name, blend=blend, preview=preview, pad=pad)


# ------------------------------------------------------- the kits' helpers


def cell(m, x, y):
    """Lower fine indices of the world voxel that holds (x, y)."""
    return int(math.floor(x + m.sx / 4.0)) * 2, int(math.floor(y + m.sy / 4.0)) * 2


def vox(m, x, y, z, mat):
    """One world voxel (2 x 2 x 2 cells); (x, y) is any point inside it."""
    i, j = cell(m, x, y)
    k = int(math.floor(z)) * 2
    if 0 <= i < m.sx and 0 <= j < m.sy and 0 <= k < m.sz:
        m.g[i:i + 2, j:j + 2, k:k + 2] = mat_id(mat)


def column(m, x, y, z0, z1, mat):
    i, j = cell(m, x, y)
    if 0 <= i < m.sx and 0 <= j < m.sy:
        m.g[i:i + 2, j:j + 2, max(0, int(round(z0 * 2))):max(0, int(round(z1 * 2)))] = mat_id(mat)


def face_cells(m, x0, x1, z0, z1, mat, j=0):
    """kit_int.face_cells: whole world voxels of row j (0 = the -y face)."""
    n = m.sx // 2
    c = np.arange(n) + 0.5 - n / 2.0
    cols = np.repeat((c >= x0) & (c <= x1), 2)
    m.g[np.nonzero(cols)[0][:, None], np.arange(j * 2, j * 2 + 2)[None, :], int(z0 * 2):int(z1 * 2)] = mat_id(mat)


def line3(m, p0, p1, mat, r=0.0, only_empty=False):
    up = np.array([0, 0, 0.5])
    m.bar(np.asarray(p0, float) + up, np.asarray(p1, float) + up, max(r, 0.55), mat, only_empty=only_empty)


def antenna(m, x, y, z0, z1, tip="lamp_red", mat="steel"):
    m.bar((x, y, z0), (x, y, z1), 0.36, mat)
    m.dot(x, y, z1 + 0.3, tip, 0.7)


def greebles(m, mask2d, base_h, n, seed=7, mats=("gunmetal", "steel2", "pipe", "gunmetal2", "white2")):
    """Small vents, boxes and tanks on the columns whose top is base_h."""
    rnd = random.Random(seed)
    free = _inner(mask2d & (m.heights() == int(base_h * 2)))
    cand = list(zip(*np.nonzero(free)))
    rnd.shuffle(cand)
    used = np.zeros_like(free)
    done = 0
    for (i, j) in cand:
        if done >= n * 2:
            break
        w, d = rnd.choice([(2, 2), (4, 2), (2, 4), (5, 4), (3, 3), (7, 2), (2, 6)])
        i0, i1, j0, j1 = max(i - 1, 0), i + w + 1, max(j - 1, 0), j + d + 1
        if i1 >= m.sx or j1 >= m.sy or not free[i:i + w, j:j + d].all() or used[i0:i1, j0:j1].any():
            continue
        z, h = int(base_h * 2), rnd.choice([1, 2, 2, 3])
        m.g[i:i + w, j:j + d, z:z + h] = M[rnd.choice(mats)]
        if w > 3 and d > 1 and h > 1:                          # a grille or a lid line
            m.g[i + 1:i + w - 1:2, j:j + d, min(z + h, m.sz) - 1] = M["dark"]
        used[i:i + w, j:j + d] = True
        done += 1
    return done


def radiator(m, x0, y0, x1, y1, z, along="x"):
    X, Y = kit_station.xy(m)
    area = kit_station.rect_mask(m, x0, y0, x1, y1)
    a = np.floor((X if along == "x" else Y) * 2)
    m.col(area, z, z + 0.5, "steel2")
    m.col(area & (a % 3 > 0), z + 0.5, z + 1.5, "radiator")
    m.col(kit_station.ring_of_rect(m, x0, y0, x1, y1), z, z + 1, "steel2")


class Lights(kit_lm.Lights):
    def add(self, m, x, y, z, mat="lamp_amber"):
        vox(m, x, y, int(z), mat)
        self.pts.append((x, y, int(z)))
        return (x, y)

    def top(self, m, x, y, mat="lamp_amber", dz=0):
        i, j = cell(m, x, y)
        return self.add(m, x, y, (int(m.heights()[i, j]) + 1) // 2 + dz, mat)

    def finish(self, m, beacon=True):
        glow = kit_lm.EMISSIVE
        live = []
        for (x, y, z) in self.pts:
            i, j = cell(m, x, y)
            if z * 2 < m.sz and int(m.g[i, j, z * 2]) in glow and (x, y, z) not in live:
                live.append((x, y, z))
        for (x, y, z) in live:
            m.anchor("lights", x, y)
        if beacon and live:
            x, y, z = max(live, key=lambda p: (p[2], -abs(p[0]) - abs(p[1])))
            m.anchor("beacon", x, y)
            m.extra["beacon_z"] = z
        return live


def _kit(mod, **new):
    ns = types.SimpleNamespace(**{k: v for k, v in vars(mod).items() if not k.startswith("__")})
    for k, v in new.items():
        setattr(ns, k, v)
    return ns


K = _kit(kit_station, vox=vox, column=column, antenna=antenna, greebles=greebles, radiator=radiator)
KI = _kit(kit_int, face_cells=face_cells)
KL = _kit(kit_lm, line3=line3, Lights=Lights)
V = _kit(voxlib, Model=Model)
