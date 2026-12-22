"""Fine hull kit: ship hulls at about twice the old resolution, in the clean
layered-armour style of the suits (suits.py).

Everything here works in *hull units* (one old hull voxel, 1.5 world units),
so a rebuilt ship keeps its size, its anchors and the deck inside it, while
the grid underneath is `f` units a voxel (manifest "fine"). x forward,
y port, z up; origin at the centre, z from 0.

House style: big calm plates in one colour, a bold trim on their rims, dark
structure showing between them, light on edges, one emblem. No speckle: wear
is a few placed marks, never noise.

Shapes take `ay` = |y| by default, so one call builds both sides.
"""
import numpy as np

import voxlib as V

TEX_MAX = 16384               # texture width limit: (w + 2 pad) * (depth + 1)


def pchip(xs, ys, x):
    """Monotone cubic through (xs, ys): smooth hull lines without overshoot."""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    if xs[0] > xs[-1]:
        xs, ys = xs[::-1], ys[::-1]
    h = np.diff(xs)
    d = np.diff(ys) / h
    m = np.zeros_like(ys)
    for i in range(1, len(xs) - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    m[0], m[-1] = d[0], d[-1]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(h) - 1)
    t = np.clip((x - xs[i]) / h[i], 0, 1)
    return ((1 + 2 * t) * (1 - t) ** 2 * ys[i] + t * (1 - t) ** 2 * h[i] * m[i]
            + t * t * (3 - 2 * t) * ys[i + 1] + t * t * (t - 1) * h[i] * m[i + 1])


class Hull(V.Model):
    def __init__(self, sx, sy, sz, f=0.5):
        n = [int(round(s / f)) for s in (sx, sy, sz)]
        n[0] += n[0] % 2
        n[1] += n[1] % 2
        super().__init__(*n)
        self.f = f
        x, y, z = super()._grid()
        self.X, self.Y, self.Z = x * f, y * f, z * f
        self.AY = np.abs(self.Y)
        self.x2, self.y2 = self.X[:, :, 0] + 0 * self.Y[:, :, 0], self.Y[:, :, 0] + 0 * self.X[:, :, 0]
        self.a2 = np.abs(self.y2)
        self.extra["fine"] = f
        self.keep = np.zeros((self.sx, self.sy), bool)      # columns fine_wear.busy() leaves free

    def _grid(self):
        return self.X, self.Y, self.Z

    # ------------------------------------------------------------- solids

    def loft(self, st, mat, yc=0.0, top=2.4, bot=2.4, **kw):
        """Smooth body through stations (x, half width, z bottom, z widest,
        z top); top / bot: roundness (2 = ellipse, 4+ = boxy)."""
        st = np.asarray(st, float)
        x = self.X[:, 0, 0]
        hw, z0, zm, z1 = (pchip(st[:, 0], st[:, k], x)[:, None, None] for k in range(1, 5))
        on = (x >= min(st[0, 0], st[-1, 0])) & (x <= max(st[0, 0], st[-1, 0]))
        dy = np.abs((self.AY if yc else self.Y) - yc) / np.maximum(hw, 1e-3)
        up = self.Z >= zm
        dz = np.where(up, (self.Z - zm) / np.maximum(z1 - zm, 1e-3), (zm - self.Z) / np.maximum(zm - z0, 1e-3))
        p = np.where(up, top, bot)
        mask = (dy ** p + dz ** p <= 1.0) & on[:, None, None]
        self.fill(mask, mat, **kw)
        return mask

    def dist(self, pts, both=True):
        """Signed distance (+ inside) to a polygon in (x, |y|), per column."""
        px, py = self.x2, (self.a2 if both else self.y2)
        inside = np.zeros(px.shape, bool)
        d = np.full(px.shape, 1e9)
        for (x1, y1), (x2, y2) in zip(pts, list(pts[1:]) + [pts[0]]):
            t = np.clip(((px - x1) * (x2 - x1) + (py - y1) * (y2 - y1)) / max((x2 - x1) ** 2 + (y2 - y1) ** 2, 1e-9), 0, 1)
            e = np.hypot(px - x1 - t * (x2 - x1), py - y1 - t * (y2 - y1))
            if not (both and abs(y1) < 1e-6 and abs(y2) < 1e-6):       # the centre line is not a rim
                d = np.minimum(d, e)
            inside ^= ((y1 > py) != (y2 > py)) & (px < (x2 - x1) * (py - y1) / (y2 - y1 + 1e-12) + x1)
        return np.where(inside, d, -d)

    def prism(self, pts, z0, z1, mat, bevel=0.0, under=0.0, trim=None, tw=1.0, both=True):
        """Slab over a polygon, z1 a number or a per-column array; its top rim
        bevelled at 45 degrees, its belly cut in by `under`; `trim` paints
        the rim tw wide. Returns the footprint."""
        d = self.dist(pts, both)
        hi = z1 - np.maximum(bevel - d, 0)
        lo = z0 + np.maximum(under - d, 0)
        mask = (d > 0)[:, :, None] & (self.Z < np.atleast_3d(hi)) & (self.Z > np.atleast_3d(lo))
        self.fill(mask, mat)
        if trim:
            self.fill(mask & (d < tw)[:, :, None] & (self.Z > np.atleast_3d(hi) - max(bevel, 1.0)), trim)
        return d > 0

    def tube(self, a, b, r, mat, r2=None, yside=True, **kw):
        """Round bar (or cone r -> r2) between two points, both sides."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        y = self.AY if yside else self.Y
        v = b - a
        L2 = float(v @ v)
        t = ((self.X - a[0]) * v[0] + (y - a[1]) * v[1] + (self.Z - a[2]) * v[2]) / L2
        d2 = (self.X - a[0] - t * v[0]) ** 2 + (y - a[1] - t * v[1]) ** 2 + (self.Z - a[2] - t * v[2]) ** 2
        rr = r if r2 is None else r + (r2 - r) * np.clip(t, 0, 1)
        mask = (t >= 0) & (t <= 1) & (d2 <= rr * rr)
        self.fill(mask, mat, **kw)
        return mask

    def fin(self, pts, y0, cant, thick, mat, trim=None, tw=1.0, tip=None, tiph=0.0):
        """Upright blade: polygon in (x, z) standing at |y| = y0, leaning out
        by `cant` per unit of height above its foot."""
        xs, zs = self.X[:, :, 0] + 0 * self.Z[:, 0, :], self.Z[:, 0, :] + 0 * self.X[:, :, 0]
        ins = np.zeros(xs.shape, bool)
        d = np.full(xs.shape, 1e9)
        foot = min(p[1] for p in pts)
        head = max(p[1] for p in pts)
        for (x1, z1), (x2, z2) in zip(pts, list(pts[1:]) + [pts[0]]):
            t = np.clip(((xs - x1) * (x2 - x1) + (zs - z1) * (z2 - z1)) / ((x2 - x1) ** 2 + (z2 - z1) ** 2), 0, 1)
            if max(z1, z2) > foot + 0.01:
                d = np.minimum(d, np.hypot(xs - x1 - t * (x2 - x1), zs - z1 - t * (z2 - z1)))
            ins ^= ((z1 > zs) != (z2 > zs)) & (xs < (x2 - x1) * (zs - z1) / (z2 - z1 + 1e-12) + x1)
        body = ins[:, None, :] & (np.abs(self.AY - y0 - (self.Z - foot) * cant) <= thick / 2)
        self.fill(body, mat)
        if tip:
            self.fill(body & (self.Z > head - tiph), tip)
        if trim:
            self.fill(body & (d < tw)[:, None, :], trim)

    # ------------------------------------------------------------ surface

    def top(self):
        """Top height of every column, in hull units."""
        return self.heights() * self.f

    def sheet(self, mask, mat, n=1, trim=None, tw=1.0, d=None):
        """Lay a plate n voxels thick over whatever is there (curved hulls
        too). mask: 2D bool, or a distance field from dist() for a trim."""
        if mask.dtype != bool:
            d, mask = mask, mask > 0
        h = self.heights()
        mask = mask & (h > 0)
        k = np.arange(self.sz)[None, None, :]
        lay = mask[:, :, None] & (k >= h[:, :, None]) & (k < h[:, :, None] + n)
        self.fill(lay, mat)
        self.fill(mask[:, :, None] & (k == h[:, :, None] - 1), mat)
        if trim is not None and d is not None:
            self.fill(lay & (d < tw)[:, :, None], trim)
        return mask

    def ink(self, mask, mat, only=None):
        """Paint the top voxel of the masked columns."""
        h = self.heights()
        ii, jj = np.nonzero(mask & (h > 0))
        kk = h[ii, jj] - 1
        if only is not None:
            ok = np.isin(self.g[ii, jj, kk], [V.M[o] for o in only])
            ii, jj, kk = ii[ok], jj[ok], kk[ok]
        self.g[ii, jj, kk] = V.M[mat]

    def cut(self, mask, depth=1, mat=None):
        """Sink the masked columns by `depth` voxels (panel gaps, wells)."""
        h = self.heights()
        k = np.arange(self.sz)[None, None, :]
        self.g[mask[:, :, None] & (k >= np.maximum(h - depth, 1)[:, :, None])] = 0
        if mat:
            self.ink(mask, mat)

    def shell(self):
        """Voxels with an open face."""
        o = np.pad(self.g != 0, 1)
        c = o[1:-1, 1:-1, 1:-1]
        full = (o[2:, 1:-1, 1:-1] & o[:-2, 1:-1, 1:-1] & o[1:-1, 2:, 1:-1] & o[1:-1, :-2, 1:-1] & o[1:-1, 1:-1, 2:])
        return c & ~full

    def paint(self, mask, mat, only=None):
        """Paint open faces (sides as well as tops) where a 3D mask holds."""
        s = self.shell() & mask
        if only is not None:
            s &= np.isin(self.g, [V.M[o] for o in only])
        self.g[s] = V.M[mat]

    def edges(self, pairs, drop=1.0):
        """Light the exposed top edges: {material: lighter material}, where a
        plate ends in a step down of at least `drop` units."""
        h = self.heights()
        n = max(1, int(round(drop / self.f)))
        e = np.zeros(h.shape, bool)
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            e |= h - np.roll(h, d, ax) >= n
        for a, b in pairs.items():
            self.ink(e, b, only=(a,))

    def rect(self, x0, x1, y0, y1, both=True):
        y = self.a2 if both else self.y2
        return (self.x2 > x0) & (self.x2 < x1) & (y > y0) & (y < y1)

    def vent(self, x0, x1, y0, y1, slat="steel2", gap="dark", step=1.0, axis="x", depth=2):
        """Sunk grille with raised slats, both sides."""
        r = self.rect(x0, x1, y0, y1)
        self.cut(r, depth, gap)
        c = self.x2 if axis == "x" else self.a2
        self.sheet(r & (np.mod(np.floor(c / step + 0.01), 2) == 0), slat, depth - 1)

    def chevrons(self, mask, a="hazard", b="hazard_k", w=2.0, fwd=1):
        """Clean hazard chevrons pointing forward over a 2D mask."""
        i = np.floor((self.x2 * fwd + self.a2) / w)
        self.ink(mask, a)
        self.ink(mask & (np.mod(i, 2) == 0), b)

    def decal(self, rows, x, y, mat, px=None, only=None, dark=None):
        """Stamp a bitmap on the top faces, read with the nose up. '#' = mat,
        'o' = dark. (x, y) is its centre; px the size of a dot in units."""
        px = px or self.f
        r = np.floor((x - self.x2) / px + len(rows) / 2.0).astype(int)
        c = np.floor((y - self.y2) / px + len(rows[0]) / 2.0).astype(int)
        ok = (r >= 0) & (r < len(rows)) & (c >= 0) & (c < len(rows[0]))
        ch = np.array([list(q) for q in rows])
        got = np.where(ok, ch[np.clip(r, 0, len(rows) - 1), np.clip(c, 0, len(rows[0]) - 1)], ".")
        self.ink(got == "#", mat, only)
        if dark:
            self.ink(got == "o", dark, only)

    # -------------------------------------------------------------- parts

    def bell(self, x0, y, zc, r, length=5.0, shell="gunmetal", lip="steel", band=None,
<<<<<<< HEAD
             glow=("engine_halo", "engine_ring", "engine", "engine_hot"), key=True):
=======
             glow=("engine_halo", "engine_ring", "engine", "engine_hot"), key=True, rim="engine_rim"):
>>>>>>> origin/main
        """Thruster bell facing aft, mouth at x0, on both sides of the ship
        (y = 0: one on the centre line): a petalled lip, a bore stepped in
        rings and layered glow round a white-hot heart."""
        rr = np.hypot((self.AY if y else self.Y) - y, self.Z - zc)
        ang = np.arctan2(self.Z - zc, self.AY - y)
        t = (self.X - x0) / length
        on = (t >= 0) & (t <= 1)
        # bell curve: flared mouth, waist, a collar where it meets the hull
        prof = r * (1.0 - 0.22 * np.sin(np.clip(t, 0, 1) * np.pi * 0.62))
        self.fill(on & (rr <= prof), shell)
        ribs = np.mod(np.floor((ang + np.pi) / (np.pi / 6) + 0.5), 2) == 0
        self.fill(on & (rr <= prof) & (rr > prof - self.f * 1.1) & ribs & (t > 0.25), "gunmetal2")
        collar = (t > 0.72) & (t <= 1.0) & (rr <= r * 0.98)
        self.fill(collar, band or shell)
        self.fill((self.X - x0 >= 0) & (self.X - x0 < 1.0) & (rr <= r) & (rr > r - 1.0), lip)
        self.fill((self.X - x0 >= 0) & (self.X - x0 < self.f) & (rr <= r) & (rr > r - 1.0) & ribs, "heat_gold")
        rb = r - 0.8
        depth = min(length - 1.0, max(1.0, r * 0.55))
        self.fill((self.X - x0 >= 0) & (self.X - x0 < depth) & (rr < rb), "empty")
        wall = (self.X - x0 >= self.f) & (self.X - x0 < depth) & (rr >= rb) & (rr < rb + self.f * 1.2)
<<<<<<< HEAD
        self.fill(wall, "engine_rim", only_solid=True)
=======
        self.fill(wall, rim, only_solid=True)
>>>>>>> origin/main
        for k, (mat, q) in enumerate(zip(glow, (1.0, 0.82, 0.58, 0.28))):
            lo = depth - k * self.f * (1 if r > 2.5 else 0)
            self.fill((self.X - x0 >= lo) & (self.X - x0 < depth + 1.0) & (rr < rb * q), mat)
        if key:
            for s in ((1, -1) if y else (1,)):
                self.anchor("engine", x0, y * s)

    def canopy(self, st, frame, bows=(), rib=True, top=2.2, rim=1.0, glass="glass"):
        """Glazed canopy: a loft in glass with frame bows, a base rim and a
        clean two-tone reflection."""
        m = self.loft(st, glass, top=top, bot=4)
        st = np.asarray(st, float)
        z1 = pchip(st[:, 0], st[:, 4], self.X)
        zb = pchip(st[:, 0], st[:, 3], self.X)
        w = pchip(st[:, 0], st[:, 1], self.X)
        k = (self.Z - zb) / np.maximum(z1 - zb, 0.1)
        xm, L = (st[0, 0] + st[-1, 0]) / 2, abs(st[-1, 0] - st[0, 0])
        band = (self.X - xm) + self.Y * 0.9
        self.paint(m & (band > L * 0.06) & (band < L * 0.2) & (k > 0.35), "engine_dim")
        self.paint(m & (band > L * 0.24) & (band < L * 0.28) & (k > 0.35), "engine_dim")
        self.paint(m & (k < rim / np.maximum(z1 - zb, 0.1)), frame)
        for b in bows:
            self.paint(m & (np.abs(self.X - b) < 0.55), frame)
        if rib:
            self.paint(m & (self.AY < 0.55), frame)
        self.paint(m & (self.AY > w - 0.3), frame)
        return m

    def barrel(self, x0, x1, y, z, r, mat="gunmetal", sleeve="steel2", brake="gunmetal2", hot=None):
        """Cannon: sleeve, stepped barrel, slotted muzzle brake. Both sides."""
        L = x1 - x0
        self.tube((x0, y, z), (x1, y, z), r * 0.72, mat)
        self.tube((x0, y, z), (x0 + L * 0.34, y, z), r, sleeve)
        for q in (0.42, 0.5, 0.58):
            self.tube((x0 + L * q, y, z), (x0 + L * q + 0.6, y, z), r * 0.95, sleeve)
        self.tube((x1 - max(2.5, L * 0.12), y, z), (x1, y, z), r * 1.15, brake)
        self.tube((x1 - 1.6, y, z), (x1 - 1.0, y, z), r * 1.2, "dark")
        self.tube((x1 - 0.6, y, z), (x1 + 0.1, y, z), r * 0.5, hot or "dark")
        for s in ((1, -1) if y else (1,)):
            self.anchor("muzzle", x1, y * s)

    def lamp(self, x, y, mat, r=0.5, z=None):
        """A small light on the top face at (x, y)."""
        self.ink((np.abs(self.x2 - x) <= r) & (np.abs(self.y2 - y) <= r), mat)

    def nav(self, x, y, xt, yt=0.0):
        """Red port, green starboard, white tail, as anchors and lamps."""
        for s, c in ((1, "lamp_red"), (-1, "lamp_green")):
            self.lamp(x, y * s, c, 0.75)
            self.anchor("lights", x, y * s)
        self.lamp(xt, yt, "lamp_white", 0.6)
        self.anchor("lights", xt, yt)

    def pad(self, x, y, r, z, mat="steel2", ring="steel"):
        """Flat round mount for a fitted turret, top at z, both sides."""
        d = np.hypot(self.x2 - x, (self.a2 if y else self.y2) - y)
        self.fill((d < r)[:, :, None] & (self.Z < z) & (self.Z > z - 4), mat)
        self.fill((d < r)[:, :, None] & (self.Z >= z), "empty")
        self.ink((d < r) & (d > r - 0.9), ring)
        self.keep |= d < r + 1

    def mast(self, x, y, h, lamp="lamp_red", mat="steel2"):
        i, j = int(x / self.f + self.cx), int(y / self.f + self.cy)
        z = int(self.heights()[i, j])
        n = min(int(h / self.f), self.sz - z - 1)
        self.g[i:i + 1, j:j + 1, z:z + n] = V.M[mat]
        self.g[i - 1:i + 2, j - 1:j + 2, z:z + 2] = V.M["gunmetal2"]
        self.g[i, j, z + n - 1] = V.M[lamp]

<<<<<<< HEAD
    def done(self, name, blend=False, preview=False):
        w = (self.sx + 4) * (self.sz + 1)
        assert w <= TEX_MAX, "%s: atlas %d wide" % (name, w)
        for k in ("muzzle", "engine", "lights", "tractor", "cargo", "seat", "door"):
=======
    def done(self, name, blend=False, preview=False, need=("muzzle", "engine", "lights", "tractor", "cargo", "seat", "door")):
        w = (self.sx + 4) * (self.sz + 1)
        assert w <= TEX_MAX, "%s: atlas %d wide" % (name, w)
        for k in need:
>>>>>>> origin/main
            assert k in self.anchors, (name, k)
        return self.export(name, blend=blend, preview=preview, pad=2)


def auger(m, x0, y, z, r, L):
    """Spiral drill head pointing forward: steel cone wound with a bright
    cutting thread. Both sides, mirrored."""
    dy, dz = m.AY - y, m.Z - z
    rr = np.hypot(dy, dz)
    t = (m.X - x0) / L
    on = (t >= 0) & (t <= 1)
    cone = r * (1 - np.clip(t, 0, 1)) ** 0.75
    m.fill(on & (rr <= cone * 0.86 + 0.4), "opt_iron2")
    turn = np.mod(np.arctan2(dz, dy) / (2 * np.pi) + (m.X - x0) / (L / 3.6), 1.0)
    m.fill(on & (rr <= cone + 0.5) & (turn < 0.42), "steel")
    m.fill(on & (rr <= cone + 0.5) & (rr > cone - 0.5) & (turn < 0.14), "white2")
    m.fill((t > 0.93) & (t <= 1.03) & (rr <= 0.9), "laser")
    for s in (1, -1):
        m.anchor("muzzle", x0 + L, y * s)


SKULL = ["..#########..",
         ".###########.",
         "#############",
         "#############",
         "##ooo###ooo##",
         "##ooo###ooo##",
         "##ooo###ooo##",
         "#####.o.#####",
         ".####ooo####.",
         "..#########..",
         "...#o#o#o#...",
         "...#o#o#o#...",
         "...#.#.#.#..."]
