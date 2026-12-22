"""War bases (voxel): one per war faction, a fortress built on asteroids. You
fly into the harbour, park and walk aboard. Run from the repo root:

    python3 art/voxel/pipeline/warbases.py [concord vharr rust]

vx_warbase_<fleet>_0..7  the base in pieces side by side, bow at +x
vx_warbase_<fleet>.json  where things are, in world units from its centre
                         (y down): harbour (mouth, berth, half width), engines

Built with titans.py's Big, at a coarser voxel (FINE) so the textures stay
inside the web build's limits. motherships.py builds on the class here.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from titans import Big, PIECE, RUS  # noqa: E402

FINE = 2.0
WU = V.VOXEL * FINE


def smooth(rng, shape, n, octaves=3):
    """Rolling 0..1 noise with lumps about n across."""
    out = np.zeros(shape)
    total = 0.0
    for k in range(octaves):
        c = max(2, n >> k)
        big = rng.random((shape[0] // c + 3, shape[1] // c + 3))
        i = np.arange(shape[0]) / c
        j = np.arange(shape[1]) / c
        a, b = i.astype(int), j.astype(int)
        u, v = (i - a)[:, None], (j - b)[None, :]
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        q = (big[a][:, b] * (1 - u) * (1 - v) + big[a + 1][:, b] * u * (1 - v)
             + big[a][:, b + 1] * (1 - u) * v + big[a + 1][:, b + 1] * u * v)
        out += q * 0.5 ** k
        total += 0.5 ** k
    return out / total


class Mother(Big):
    fine = FINE
    wu = WU

    def __init__(self, seed, sz=130):
        super().__init__(PIECE * 8, 440, sz, seed)
        self.map = {"lamps": []}

    # ------------------------------------------------------------ shapes

    def raise_to(self, mask, z0, top, mat):
        """A solid whose roof follows a height field (domes, shells, rock)."""
        i, j = np.nonzero(mask)
        t = np.clip(np.broadcast_to(top, mask.shape)[i, j], 0, self.g.shape[2]).astype(int)
        z = np.arange(self.g.shape[2])[None, :]
        cols = self.g[i, j]
        cols[(z >= z0) & (z < t[:, None])] = V.M[mat]
        self.g[i, j] = cols

    def patches(self, mask, n, size, mats):
        """Patchwork plating: n plates of size (w0, w1, d0, d1) inside mask."""
        paint = np.zeros(mask.shape, np.uint8)
        i, j = np.nonzero(mask)
        for k in range(n):
            q = self.rng.integers(len(i))
            a, c = self.rng.integers(size[0], size[1]), self.rng.integers(size[2], size[3])
            paint[i[q]:i[q] + a, j[q]:j[q] + c] = V.M[mats[k % len(mats)]]
        h = self.h()
        i, j = np.nonzero(mask & (paint > 0) & (h > 0))
        self.g[i, j, h[i, j] - 1] = paint[i, j]

    def on_top(self, mask, mat, n=1):
        """Add n layers of a material on whatever stands there."""
        h = self.h()
        i, j = np.nonzero(mask & (h > 0) & (h + n <= self.g.shape[2]))
        for q in range(n):
            self.g[i, j, h[i, j] + q] = V.M[mat]

    def block(self, cx, cy, w, d, z0, z1, hull, trim, a=0.0):
        """A building; a turns it. Returns its footprint."""
        c, s = np.cos(a), np.sin(a)
        u = (self.x - cx) * c + (self.y - cy) * s
        v = -(self.x - cx) * s + (self.y - cy) * c
        m = (np.abs(u) < w / 2.0) & (np.abs(v) < d / 2.0)
        self.slab(m, z0, z1, hull, rim=trim)
        return m

    def town(self, mask, z0, step, tall, hulls, trims, lit, a=0.0, gap=3, skip=0.12):
        """Streets of buildings on a deck: tall(x, y) is how high they go."""
        x0, x1 = self.x[mask].min(), self.x[mask].max()
        y0, y1 = self.y[mask].min(), self.y[mask].max()
        inner = self.inset(mask, 2)
        cy = y0
        while cy < y1:
            d = int(self.rng.integers(step - 3, step + 4))
            cx = x0 - self.rng.uniform(0, step)
            while cx < x1:
                w = int(self.rng.integers(step - 3, step + 7))
                m = self.rect(cx, cx + w - gap, cy, cy + d - gap)
                if m.any() and inner[m].all() and self.rng.random() > skip:
                    k = int(self.rng.integers(len(hulls)))
                    t = max(3, tall(cx + w / 2.0, cy + d / 2.0) * self.rng.uniform(0.6, 1.15))
                    top = min(z0 + int(t), self.g.shape[2] - 4)
                    self.slab(m, z0, top, hulls[k], rim=trims[k % len(trims)])
                    # a roof: a smaller storey, a lit skylight or a tank
                    r = self.rect(cx + 2, cx + w - gap - 2, cy + 2, cy + d - gap - 2)
                    pick = self.rng.random()
                    if pick < 0.45:
                        self.slab(r, top, top + int(self.rng.integers(2, 6)), hulls[(k + 1) % len(hulls)], rim=trims[0])
                    elif pick < 0.62:
                        self.slab(r & (np.mod(self.x - cx, 3) < 1), top, top + 1, lit)
                    elif pick < 0.8:
                        self.slab(self.disc(cx + w / 2.0 - 1, cy + d / 2.0 - 1, 1.1), top, top + int(self.rng.integers(5, 12)), "steel2")
                cx += w
            cy += d

    def strip(self, pts, r, z0, z1, mat, **kw):
        """A band along a line of points."""
        d = self.along(pts)[0]
        return self.slab(d < r, z0, z1, mat, **kw)

    def along(self, pts):
        """Distance from a polyline, and how far along it (0..1)."""
        d = np.full(self.x.shape, 1e9)
        t = np.zeros(self.x.shape)
        n = len(pts) - 1
        for k in range(n):
            (ax, ay), (bx, by) = pts[k], pts[k + 1]
            dx, dy = bx - ax, by - ay
            u = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
            q = np.hypot(self.x - ax - u * dx, self.y - ay - u * dy)
            near = q < d
            d[near] = q[near]
            t[near] = (k + u[near]) / n
        return d, t

    @staticmethod
    def bend(a, c, b, n=40):
        t = np.linspace(0, 1, n)
        return [((1 - u) ** 2 * a[0] + 2 * u * (1 - u) * c[0] + u * u * b[0],
                 (1 - u) ** 2 * a[1] + 2 * u * (1 - u) * c[1] + u * u * b[1]) for u in t]

    def arch(self, x0, x1, y0, y1, z0, z1, thick, mat, rim, lit):
        """A square-shouldered gantry across the harbour, standing on z0."""
        m = self.rect(x0, x1, y0, y1)
        leg = m & ((self.y < y0 + thick) | (self.y > y1 - thick))
        self.slab(leg, z0, z1, mat)
        self.slab(m, z1 - 5, z1, mat, rim=rim)
        self.slab(m & (np.abs(self.x - (x0 + x1) / 2.0) < 0.8) & (np.mod(self.y, 6) < 3), z1, z1 + 1, lit)

    def pad(self, cx, cy, r, z, deck, mark, lit):
        """A landing pad: ring, cross marks and lamps."""
        d = np.hypot(self.x - cx, self.y - cy)
        a = np.arctan2(self.y - cy, self.x - cx)
        self.top((d < r), deck)
        self.top((d < r) & (d > r - 1.6), mark)
        self.top((d < r * 0.62) & (d > r * 0.62 - 1.2) & (np.mod(a * 4 / np.pi, 2) < 1), mark)
        self.top((np.abs(self.x - cx) < 1) & (np.abs(self.y - cy) < r * 0.25), mark)
        self.top((d < r + 1.6) & (d > r) & (np.mod(a * 6 / np.pi, 2) < 0.4), lit)

    # ------------------------------------------------- rock and fortress

    def rock(self, lumps, rough=30, warp=46, tones=("rock2", "rock3", "rock4", "rock1")):
        """One craggy mass out of overlapping lumps (cx, cy, rx, ry, height):
        ledges, strata down the cliffs, patchy tops. Returns its mask."""
        n1, n2 = smooth(self.rng, self.x.shape, 70, 4) - 0.5, smooth(self.rng, self.x.shape, 70, 4) - 0.5
        f = np.zeros(self.x.shape)
        for cx, cy, rx, ry, ht in lumps:
            d = np.hypot((self.x + n1 * warp * 2 - cx) / rx, (self.y + n2 * warp * 2 - cy) / ry)
            f = np.maximum(f, np.clip(1 - d ** 2.6, 0, 1) ** 0.55 * ht)
        m = f > 1.5
        n = smooth(self.rng, self.x.shape, 34, 4) - 0.5
        top = 12 + f * 1.3 + n * rough * 1.25
        # broken into ledges, with loose ground between them
        ledge = np.floor(top / 6.0) * 6 + np.clip(np.mod(top, 6) - 4, 0, 2) * 1.5
        top = np.clip(np.where(smooth(self.rng, self.x.shape, 60) > 0.42, ledge, top), 9, 100)
        self.raise_to(self.inset(m, 6), 0, np.minimum(top, 5), tones[1])
        self.raise_to(self.inset(m, 2), 4, np.minimum(top, 12), tones[1])
        self.raise_to(m, 8, top, tones[0])
        sway = smooth(self.rng, self.x.shape, 90)
        own = V.M[tones[0]]
        for z in range(8, 100):
            band = np.mod(z + sway * 26, 13)
            q = self.g[:, :, z]
            if z < 26:                          # the undersides fall away into the dark
                q[(q == own) & (band < 9 - (z - 8) * 0.4)] = V.M["ter_basalt"]
            q[(q == own) & (band < 3)] = V.M[tones[1]]
            q[(q == own) & (band > 10.5)] = V.M[tones[2]]
        s = smooth(self.rng, self.x.shape, 18, 3)
        self.top(m & (s > 0.56), tones[2])
        self.top(m & (s < 0.41), tones[1])
        self.top(m & (s < 0.31), tones[3])
        return m

    def craters(self, mask, n, r0, r1, floor="rock3", lip="rock4"):
        i, j = np.nonzero(self.inset(mask, 8))
        for k in range(n):
            q = self.rng.integers(len(i))
            cx, cy = self.x[i[q], j[q]], self.y[i[q], j[q]]
            r = self.rng.uniform(r0, r1)
            d = np.hypot(self.x - cx, self.y - cy)
            m = (d < r) & mask
            h = self.h()
            z = int(np.median(h[m]))
            self.g[m & (d < r * 0.85), max(6, z - int(r * 0.35)):] = 0
            self.g[m & (d < r * 0.5), max(6, z - int(r * 0.55)):] = 0
            self.top(m & (d < r * 0.85), floor)
            self.top(m & (d >= r * 0.85), lip)

    def level(self, mask, z, fill, top):
        """Cut or build the ground up to one flat level."""
        self.g[mask, z:] = 0
        h = self.h()
        i, j = np.nonzero(mask & (h < z))
        zz = np.arange(self.g.shape[2])[None, :]
        cols = self.g[i, j]
        cols[(zz >= np.maximum(h[i, j], 4)[:, None]) & (zz < z)] = V.M[fill]
        self.g[i, j] = cols
        self.top(mask, top)
        rim = mask & ~self.inset(mask, 1)
        self.top(rim, fill)

    def scatter(self, mask, tries, size, tall, hulls, trims, lit, align=None, flat=1):
        """Buildings wherever the ground is level enough, turned as align
        says; no two share ground."""
        ok = np.argwhere(mask)
        h = self.h()
        free = mask.copy()
        put = 0
        for _ in range(tries):
            i, j = ok[self.rng.integers(len(ok))]
            if not free[i, j]:
                continue
            cx, cy = self.x[i, j], self.y[i, j]
            w, d = self.rng.integers(size[0], size[1], 2)
            a = align(cx, cy) if align else 0.0
            R = int(max(w, d)) + 3
            s = np.s_[max(0, i - R):i + R, max(0, j - R):j + R]
            u = (self.x[s] - cx) * np.cos(a) + (self.y[s] - cy) * np.sin(a)
            v = -(self.x[s] - cx) * np.sin(a) + (self.y[s] - cy) * np.cos(a)
            m = (np.abs(u) < w / 2.0) & (np.abs(v) < d / 2.0)
            if not free[s][m].all() or np.ptp(h[s][m]) > flat:
                continue
            z = int(h[s][m].min())
            t = min(122, z + max(3, int(tall(cx, cy) * self.rng.uniform(0.55, 1.2))))
            k = int(self.rng.integers(len(hulls)))
            g = self.g[s]
            g[m, z:t] = V.M[hulls[k]]
            edge = m & ((np.abs(u) > w / 2.0 - 1.1) | (np.abs(v) > d / 2.0 - 1.1))
            g[edge, t - 1] = V.M[trims[k % len(trims)]]
            in_ = (np.abs(u) < w / 2.0 - 2) & (np.abs(v) < d / 2.0 - 2)
            pick = self.rng.random()
            if pick < 0.4:
                g[in_, t:t + int(self.rng.integers(2, 6))] = V.M[hulls[(k + 1) % len(hulls)]]
            elif pick < 0.5:
                g[in_ & (np.mod(u + 40, 3) < 1), t] = V.M[lit]
            elif pick < 0.68:
                g[(np.abs(u) < 1) & (np.abs(v) < 1), t:min(129, t + int(self.rng.integers(4, 11)))] = V.M["steel2"]
            free[s] &= ~((np.abs(u) < w / 2.0 + 1.6) & (np.abs(v) < d / 2.0 + 1.6))
            put += 1
        return put

    def bulwark(self, pts, r, up, hull, top, trim, lit, tower=5, slits=True):
        """A thick curtain wall riding over the rock: footings, a walkway,
        buttresses and squat towers at its corners."""
        d, t = self.along(pts)
        h = self.h()
        m = d < r
        z = np.zeros(self.x.shape)
        n = len(pts) - 1
        for k in range(n):                      # each stretch keeps one height
            q = m & (t >= k / n) & (t <= (k + 1) / n)
            if q.any():
                z[q] = np.clip(np.percentile(h[q], 80) + up, 34, 104)
        # the ground is made up to its foot, so no wall stands on nothing
        foot = (d < r + 26) & (h < 14)
        self.raise_to(foot & (smooth(self.rng, d.shape, 22) * 34 + 6 > d), 6, 16 + smooth(self.rng, d.shape, 16) * 12, "rock3")
        self.raise_to(m, 5, z, hull)
        self.top(m, top)
        self.top(m & (d > r - 1.3), trim)
        self.top(m & (d < 0.8) & (np.mod(t * n * 9, 1) < 0.25), lit)
        run = t * sum(np.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts, pts[1:]))
        butt = (d >= r) & (d < r + 4) & (np.mod(run, 17) < 5)
        near = np.zeros(self.x.shape)
        for k in range(n):
            q = (t >= k / n) & (t <= (k + 1) / n)
            if (m & q).any():
                near[q] = z[m & q].max()
        self.raise_to(butt & (h > 0), 6, near - 7, hull)
        for k, (cx, cy) in enumerate(pts):
            b = np.maximum(np.abs(self.x - cx), np.abs(self.y - cy)) + 0.35 * np.minimum(np.abs(self.x - cx), np.abs(self.y - cy))
            zt = float(near[self.disc(cx, cy, 3)].max()) + tower
            self.raise_to(b < r + 6, 5, np.full(self.x.shape, zt), hull)
            self.top(b < r + 6, top)
            self.top((b < r + 6) & (b > r + 4.4), trim)
            self.raise_to(b < r + 1, 5, np.full(self.x.shape, zt + 5), hull)
            self.top((b < r + 1) & (b > r - 0.6), trim)

    def scar(self, cx, cy, r, hot=True):
        """A hit that went through the plating: torn decks, soot, a glow."""
        a = np.arctan2(self.y - cy, self.x - cx)
        d = np.hypot(self.x - cx, self.y - cy) / (r * (1 + 0.25 * np.sin(a * 5 + cx) + 0.16 * np.sin(a * 9 + cy)))
        h = self.h()
        z = int(np.median(h[(d < 1) & (h > 0)]))
        self.top((d < 1.7) & (self.rng.random(d.shape) < 0.62 * np.clip(1.8 - d, 0, 1)) & ~self.lit_top(), "soot")
        for f, dz, mat in ((1.0, 4, "gunmetal2"), (0.75, 9, "opt_iron2"), (0.45, 14, "dark")):
            m = (d < f) & (h > 0)
            self.g[m, max(7, z - dz):] = 0
            self.top(m, mat)
            self.top(m & (np.mod(self.x + self.y * 0.3, 7) < 1.2), "steel2")
        if hot:
            self.top((d < 1.0) & (d > 0.86) & (self.rng.random(d.shape) < 0.3), "ember")

    def prune(self):
        """Drop every crumb that is not joined to the main mass."""
        full = self.g.any(axis=2)
        half = full[::2, ::2]
        i, j = np.nonzero(half)
        k = np.argmin(np.hypot(i - half.shape[0] // 2, j - half.shape[1] // 2))
        got = np.zeros(half.shape, bool)
        got[i[k], j[k]] = True
        count = 0
        while got.sum() != count:
            count = got.sum()
            for _ in range(12):
                p = np.pad(got, 1)
                got = half & (p[1:-1, 1:-1] | p[2:, 1:-1] | p[:-2, 1:-1] | p[1:-1, 2:] | p[1:-1, :-2])
        keep = np.repeat(np.repeat(got, 2, 0), 2, 1)
        keep = ~self.inset(~keep, 1)
        self.g[~keep] = 0

    def gun(self, cx, cy, r, look, a):
        if self.h()[self.disc(cx, cy, r)].min() > 12:    # only where there is ground
            super().gun(cx, cy, r, look, a)

    def cliff_lights(self, mats, lit, z0, z1, amount):
        """Dug-in quarters: short rows of windows in the cliff faces."""
        solid = self.g > 0
        dens = smooth(self.rng, self.x.shape, 40) > 1 - amount
        run = np.mod(self.x, 4) < 2
        for z in range(z0, z1, 5):
            side = np.zeros(self.x.shape, bool)
            side[:, 1:] = solid[:, 1:, z] & ~solid[:, :-1, z]
            m = side & dens & run & np.isin(self.g[:, :, z], [V.M[k] for k in mats]) & (self.rng.random(side.shape) < 0.75)
            self.g[m, z] = V.M[lit]

    def girder(self, a, b, r, z0, z1, mat, trim):
        """An open lattice beam from a to b."""
        d, t = self.along([a, b])
        run = t * np.hypot(b[0] - a[0], b[1] - a[1])
        m = d < r
        rail = m & (d > r - 2.4)
        web = m & (np.minimum(np.mod(run + (d * 2), 14), np.mod(run - (d * 2), 14)) < 2.4)
        for z in (z0, z1 - 2):
            self.g[rail | web, z:z + 2] = V.M[mat]
        self.g[rail & (np.mod(run, 14) < 3), z0:z1] = V.M[mat]
        self.g[rail & (np.mod(run, 28) < 3) & (t > 0) & (t < 1), z1 - 1] = V.M[trim]

    def slipway(self, x0, x1, y0, half, wall, deck, plates, edge, line, lit, low):
        """A harbour cut into the rock from x0 (its head) out to x1: sheer
        lined walls, a worn deck. South of it nothing stands above low, so
        ships inside stay in sight."""
        x, yy = self.x, self.y - y0
        cut = (np.abs(yy) < half) & (x > x0)
        self.g[(yy < 0) & (yy > -half - 40) & (x > x0 - 6), low:] = 0
        line_m = (np.abs(yy) < half + 5) & (np.abs(yy) >= half) & (x > x0) & (x < x1)
        h = self.h()
        self.raise_to(line_m, 5, np.maximum(np.minimum(h, 58), 22) + 1, wall)
        self.top(line_m, edge)
        self.g[line_m & (np.mod(x, 23) < 3), 9:60] = np.where(self.g[line_m & (np.mod(x, 23) < 3), 9:60] > 0, V.M[edge], 0)
        self.g[cut] = 0
        d = cut & (x < x1)
        self.slab(self.inset(d, 4), 0, 5, "gunmetal2")
        self.slab(d, 4, 9, "gunmetal", top=deck)
        self.plates(d, plates[0], "gunmetal2", 17, 13)
        self.patches(self.inset(d, 2), 90, (6, 24, 5, 13), plates)
        self.top(d & (x > x1 - 6), "hazard")
        self.top(d & (x > x1 - 6) & (np.mod(self.y + 300, 8) < 4), "hazard_k")
        self.top(d & (np.abs(yy) < 0.8) & (np.mod(x, 14) < 8), line)
        self.top(d & (np.abs(np.abs(yy) - half + 3) < 0.8) & (np.mod(x, 10) < 4), lit)
        # the great door at its head
        door = (np.abs(yy) < half - 5) & (x > x0 - 9) & (x <= x0 + 1)
        self.g[door, 9:30] = 0
        self.g[door & (x < x0 - 6), 9:30] = V.M[lit]
        self.g[(np.abs(np.abs(yy) - half + 3) < 2.5) & (x > x0 - 5) & (x < x0 + 5), 5:36] = V.M[edge]
        return d

    def thruster(self, x0, cy, r, z, house, trim, ring, hot):
        """A tug's drive bolted on where it fitted: housing, straps, bell."""
        m = (self.x > x0 + 8) & (self.x < x0 + 52) & (np.abs(self.y - cy) < r + 5)
        self.raise_to(m, max(2, z - r - 4), z + r + 5 - 0.10 * np.abs(self.y - cy) ** 1.4, house)
        self.top(m & (np.mod(self.x - x0, 15) < 3), trim)
        self.bells(x0, [(cy, z, r)], "opt_iron2", ring, hot)

    # -------------------------------------------------------------- wear

    def grime(self, dirt, chip, amount=1.0):
        """Years of service: dirt that runs off edges and down the walls,
        paint chipped along them. Lit and dark things keep their colour."""
        keep = np.isin(self.g, [V.M[m] for m in ("empty",) + LIT])
        h = self.h()
        big = smooth(self.rng, h.shape, 46)
        fine = self.rng.random(h.shape)
        # on the flat it lies in smears along the hull, not as single specks
        smear = np.repeat(self.rng.random((h.shape[0] // 7 + 1, h.shape[1])), 7, axis=0)[:h.shape[0]]
        i, j = np.nonzero((h > 0) & (big > 0.55) & (smear < 0.13 * amount) & (fine < 0.8))
        ok = ~keep[i, j, h[i, j] - 1]
        self.g[i[ok], j[ok], h[i, j][ok] - 1] = V.M[dirt]
        # streaks down every wall: whole columns, longer where it is dirty
        long = (self.rng.random(h.shape) ** 3 * 16 * (0.35 + big)).astype(int)
        run = self.rng.random(h.shape) < 0.16 * amount
        for z in range(self.g.shape[2]):
            m = run & (h - z > 1) & (h - z < long + 1) & ~keep[:, :, z]
            self.g[m, z] = V.M[dirt]
        edge = np.zeros(h.shape, bool)
        edge[:, 1:] |= h[:, 1:] > h[:, :-1] + 1
        edge[:-1] |= h[:-1] > h[1:] + 1
        i, j = np.nonzero(edge & (fine > 1 - 0.13 * amount))
        ok = ~keep[i, j, h[i, j] - 1]
        self.g[i[ok], j[ok], h[i, j][ok] - 1] = V.M[chip]

    def soot(self, cx, cy, r):
        """Burnt plating round a vent or a drive."""
        m = (np.hypot(self.x - cx, (self.y - cy) * 1.4) < r * (0.5 + self.rng.random(self.x.shape) * 0.6)) & (self.rng.random(self.x.shape) < 0.6)
        self.top(m & ~self.lit_top(), "soot")

    def lit_top(self):
        h = self.h()
        i, j = np.nonzero(h)
        m = np.zeros(h.shape, bool)
        m[i, j] = np.isin(self.g[i, j, h[i, j] - 1], [V.M[k] for k in LIT])
        return m

    def write(self, name, harbour):
        """harbour: mouth and berth along x, its middle in y, half width, deck."""
        x0, x1, y, half, z = harbour
        w = self.wu
        out = dict(self.map, pieces=8, piece=round(PIECE * w, 1), length=round(self.g.shape[0] * w, 1), fine=FINE,
                   harbour={"mouth": [round(x0 * w, 1), round(-y * w, 1)], "berth": [round(x1 * w, 1), round(-y * w, 1)],
                            "half": round(half * w, 1), "deck": round(z * w, 1)})
        out["solid"] = self.solid(x0, x1, y, half, z)
        out["blink"] = self.peaks(12)
        with open(os.path.join(V.OUT, name + ".json"), "w") as f:
            json.dump(out, f, separators=(",", ":"))

    def solid(self, x0, x1, y, half, z, cell=8, most=64):
        """Circles [x, y, r] over everything that stands above the harbour deck,
        biggest first, with the harbour and the way into it left open."""
        w = self.wu
        full = (self.h() > z + 2) & ~((self.x > x1 - half) & (np.abs(self.y - y) < half))
        nx, ny = full.shape[0] // cell, full.shape[1] // cell
        on = full[:nx * cell, :ny * cell].reshape(nx, cell, ny, cell).mean(axis=(1, 3)) > 0.5
        cx, cy = (np.arange(nx) + 0.5) * cell - self.g.shape[0] / 2, (np.arange(ny) + 0.5) * cell - self.g.shape[1] / 2
        px, py = np.meshgrid(cx, cy, indexing="ij")
        ex, ey = np.pad(px, 1, mode="reflect", reflect_type="odd"), np.pad(py, 1, mode="reflect", reflect_type="odd")
        free = ~np.pad(on, 1)
        gap = np.min(np.hypot(px[..., None] - ex[free], py[..., None] - ey[free]), axis=2) * on
        left, out = on.copy(), []
        while left.any() and len(out) < most:
            # the circle that covers the most of what is still bare
            i, j = np.unravel_index(np.argmax(gap * left), gap.shape)
            r = gap[i, j]
            out.append([round(float(px[i, j]) * w, 1), round(-float(py[i, j]) * w, 1), round(float(r) * w, 1)])
            left &= np.hypot(px - px[i, j], py - py[i, j]) > r * 0.8
        return out

    def peaks(self, n, apart=70):
        """The highest points, well apart: [x, y, z] of its warning lights."""
        h, out = self.h().astype(float), []
        for _ in range(n):
            i, j = np.unravel_index(np.argmax(h), h.shape)
            if h[i, j] <= 0:
                break
            out.append([round(float(v) * self.wu, 1) for v in (self.x[i, j], -self.y[i, j], h[i, j])])
            h[np.hypot(self.x - self.x[i, j], self.y - self.y[i, j]) < apart] = 0
        return out


LIT = ("teal_glow", "teal_glow_dim", "red_glow", "red_glow_dim", "green_glow", "green_glow_dim", "lamp_white", "lamp_amber", "window", "window_dim",
       "concord_ring", "vharr_ring", "rust_ring", "engine_hot", "ember", "furnace", "molten", "lamp_red", "glass")


# ------------------------------------------------------------------ Concord


def concord():
    """The Concord's: a dark asteroid with an old halo station sunk into it.
    Slabs of chipped ivory armour are bolted over the rock, a citadel stands
    inside the broken ring, and the harbour is a canyon between the two bow
    crags."""
    b = Mother(21)
    x, y = b.x, b.y
    hy = -10.0
    DARK = ("ter_basalt", "rock3", "rock2", "rock4")
    m = b.rock([(-120, 20, 230, 168, 50), (190, 112, 190, 84, 52), (-300, -52, 118, 104, 46), (170, -128, 190, 62, 26), (360, 80, 90, 84, 40), (360, -90, 80, 66, 26), (-250, 110, 110, 80, 40), (-130, -110, 180, 80, 40)],
               rough=34, tones=DARK)
    b.craters(m & (np.abs(y - hy) > 60), 16, 7, 17, "rock3", "rock2")
    cx, cy = -128.0, 34.0
    dx, dy = x - cx, (y - cy) * 1.06
    d = np.hypot(dx, dy)
    a = np.arctan2(dy, dx)
    PLATE = ["ivory", "ivory2", "ivory2", "ter_conc", "ivory", "steel2"]

    # ---- walls: laid out from two lines only, the halo's circle and the
    # harbour's axis, every block the same as its neighbour
    def block_top(q, u, v, z, cell):
        """One armoured block: dark skirt, ivory roof, seams, gold line."""
        b.g[q, z - 4:] = 0
        b.raise_to(q, 7, np.full(x.shape, z - 4), "ivory2")
        inn = b.inset(q, 3)
        b.raise_to(inn, 7, np.full(x.shape, z), "ivory2")
        b.top(q & ~inn, "gunmetal")
        roof = b.inset(q, 4)
        b.top(roof, "ivory")
        b.patches(roof, max(3, int(q.sum() / 420)), (6, 20, 6, 16), ["ivory2", "ivory2", "ter_conc", "steel2"])
        b.top(roof & ((np.mod(u + 500, cell) < 1.2) | (np.mod(v + 500, cell) < 1.2)), "steel")
        b.top(b.inset(q, 6) & ~b.inset(q, 8), "gold2")

    # the outer wall: twelve equal sectors round the halo, a tower at each
    # joint; the two that would cross the harbour are left out
    SEC = 2 * np.pi / 12
    a0 = np.arctan2((y - 34.0) * 1.06, x + 128.0)
    d0 = np.hypot(x + 128.0, (y - 34.0) * 1.06)
    open_ = (np.abs(y - hy) < 84) & (x > 0)
    for k in range(12):
        mid = (k + 0.5) * SEC
        rel = np.mod(a0 - mid + np.pi, 2 * np.pi) - np.pi
        q = (np.abs(rel) < SEC / 2) & (d0 > 160) & (d0 < 196) & (np.abs(rel) * d0 < SEC / 2 * d0 - 2)
        if (q & open_).any():
            continue
        block_top(q, d0, rel * 178, 50, 18)
        b.slab(b.inset(q, 13), 50, 57, "ivory2", rim="gunmetal")
        b.greeble(b.inset(q, 15), 14, ["gunmetal", "steel2", "ivory2"], "teal_glow", size=(4, 10), tall=6)
    apron = (d0 > 152) & (d0 < 202) & ~open_          # no crag stands over the wall
    b.g[apron, 58:] = 0
    towers = []
    for k in range(12):
        tx, ty = -128 + np.cos(k * SEC) * 180, 34 + np.sin(k * SEC) * 180 / 1.06
        if tx > 0 and abs(ty - hy) < 100:
            continue
        towers.append((tx, ty))
        o2 = np.maximum(np.maximum(np.abs(x - tx), np.abs(y - ty)), (np.abs(x - tx) + np.abs(y - ty)) * 0.72)
        b.slab(o2 < 22, 7, 58, "ivory2", rim="gunmetal")
        b.slab(o2 < 17, 58, 64, "ivory", rim="gold2")
    # the harbour ramparts: a matching straight wall down either side
    for s0, zr in ((1, 58), (-1, 36)):
        v = (y - hy) * s0
        b.g[(v > 50) & (v < 106) & (x > 78) & (x < 384), zr + 4:] = 0
        for k in range(5):
            x0 = 84 + k * 58
            q = (x > x0) & (x < x0 + 54) & (v > 56) & (v < 100)
            block_top(q, x, y, zr, 18)
            b.slab(b.inset(q, 13), zr, zr + 7, "ivory2", rim="gunmetal")
            b.greeble(b.inset(q, 15), 12, ["gunmetal", "steel2", "ivory2"], "teal_glow", size=(4, 10), tall=6)
            q = (x > x0 + 48) & (x < x0 + 64) & (v > 50) & (v < 106)
            b.slab(q, 7, zr + 4, "ivory2", rim="gold2")

    # ---- the plateau inside the halo, in three broad steps
    for r, z in ((104, 60), (74, 72), (47, 85)):
        t = d < r
        b.level(t, z, "ivory2", "ter_conc2")
        b.patches(b.inset(t, 2), 130, (6, 20, 5, 15), ["ter_conc2", "ter_conc", "gunmetal", "steel2"])
        rim = t & ~b.inset(t, 4)
        b.slab(rim, z - 9, z + 3, "ivory2", top="ivory")
        b.top(rim & (np.mod(a * r / 9.0, 1) < 0.16), "gold2")
    ave = (np.abs(np.mod(a * 6 / (2 * np.pi) + 0.25, 1) - 0.5) * d * 2 * np.pi / 6 < 3.6) & (d < 100) & (d > 30)
    ground = b.inset((d < 100) & (d > 34), 4) & ~ave
    b.scatter(ground, 11000, (7, 16), lambda px, py: 5 + 14 * np.exp(-(np.hypot(px - cx, py - cy) / 74.0) ** 2),
              ["ivory", "ivory2", "ivory", "ter_conc", "steel2"], ["gold2", "steel", "gold2", "gunmetal"], "teal_glow_dim", lambda px, py: np.arctan2(py - cy, px - cx))
    h = b.h()
    b.top(ave, "gunmetal")
    b.top(ave & (np.abs(np.mod(d, 11)) < 1.4), "window")
    # the citadel: a stepped octagon with buttresses and a deep lit core
    oc = np.maximum(np.maximum(np.abs(dx), np.abs(dy)), (np.abs(dx) + np.abs(dy)) * 0.72)
    for r, z0, z1, mat in ((33, 82, 98, "ivory2"), (26, 98, 109, "ivory"), (19, 109, 118, "ivory2")):
        b.slab(oc < r, z0, z1, mat, rim="gold")
        b.top((oc < r - 2) & (oc > r - 4), "gunmetal")
    but = (np.abs(np.mod(a * 8 / (2 * np.pi), 1) - 0.5) * d < 2.6) & (oc > 18) & (oc < 45)
    b.raise_to(but, 80, 120 - (oc - 18) * 1.25, "ivory")
    b.top(but & (np.abs(np.mod(a * 8 / (2 * np.pi), 1) - 0.5) * d < 0.9), "gold2")
    b.g[oc < 12, 100:] = 0
    b.slab(oc < 12, 98, 101, "teal_glow_dim")
    b.slab(oc < 6, 98, 114, "gunmetal", rim="gold")
    b.slab(oc < 3.2, 112, 122, "teal_glow")
    b.m.anchor("core", cx, cy)

    # ---- the halo: a station's ring half drowned in the rock, one bite gone
    R, wide = 136.0, 15.0
    off = np.abs(d - R)
    gap = (a > -1.32) & (a < -0.80)
    gap |= (a > 2.30) & (a < 2.52)
    ragged = 0.05 * np.sin(d * 0.9) + 0.03 * np.sin(d * 2.3)
    gap = ((a + ragged > -1.32) & (a + ragged < -0.80)) | ((a + ragged > 2.28) & (a + ragged < 2.56))
    ring = (off < wide) & ~gap & ~((np.abs(y - hy) < 60) & (x > 0))
    lift = 74 + 9 * np.sin(a + 0.7)                      # it lies tilted
    b.raise_to(ring, 10, lift - 6 - np.maximum(0, off - 9) * 0.8, "ivory2")
    b.raise_to(ring & (off < 11), 30, lift, "ivory")
    seg = np.mod(a * 26 / (2 * np.pi), 1)
    b.top(ring & (seg < 0.05), "gunmetal2")
    b.top(ring & (off > 8.4) & (off < 10.6), "gold")
    trough = ring & (off < 4.6)
    zz = (lift - 7).astype(int)
    ii, jj = np.nonzero(trough)
    zg = np.arange(b.g.shape[2])[None, :]
    col = b.g[ii, jj]
    col[zg >= zz[ii, jj][:, None]] = 0
    b.g[ii, jj] = col
    b.top(trough, "gunmetal2")
    b.top(trough & (off < 1.5), "teal_glow")
    b.top(trough & (np.mod(seg * 4, 1) < 0.12), "steel2")
    clamp = (off < wide + 5) & ~gap & (np.mod(a * 13 / (2 * np.pi) + 0.1, 1) < 0.11) & ~((np.abs(y - hy) < 60) & (x > 0))
    b.raise_to(clamp, 8, lift + 7 - off * 0.5, "gunmetal")
    b.top(clamp & (off < 6), "steel2")
    b.top(clamp & (off > 15), "gold2")
    torn = (off < wide - 2) & (np.abs(y - hy) > 0) & ~gap & (((a + ragged > -1.40) & (a + ragged < -0.72)) | ((a + ragged > 2.2) & (a + ragged < 2.64)))
    b.top(torn, "gunmetal2")
    b.top(torn & (b.rng.random(x.shape) < 0.16), "ember")
    b.top((off < 26) & gap & (b.rng.random(x.shape) < 0.35) & ~b.lit_top(), "soot")
    # scaffolding where they are rebuilding it
    pts = [(cx + np.cos(t) * R, cy + np.sin(t) * R / 1.06) for t in (-1.36, -1.18, -0.98, -0.76)]
    for p, q in zip(pts, pts[1:]):
        b.girder(p, q, 8, 62, 74, "ochre2", "lamp_amber")
    for px, py in pts[1:3]:
        b.slab(b.rect(px - 3, px + 3, py - 3, py + 3), 12, 92, "ochre2", rim="hazard_k")
        b.slab(b.rect(px - 2, px + 34, py - 2, py + 2), 88, 92, "ochre", rim="hazard_k")
        b.slab(b.rect(px + 28, px + 34, py - 4, py + 4), 74, 82, "ivory", rim="gold2")

    # ---- the canyon harbour
    b.slipway(56, 356, hy, 46, "ivory2", "hdeck2", ["hdeck", "opt_iron", "hdeck3", "gunmetal", "rust_streak"], "gold2", "lamp_white", "teal_glow_dim", 32)
    for px, r in ((306, 29), (226, 31), (144, 32)):
        b.pad(px, hy, r, 9, "hdeck2", "gold", "lamp_white")
    for w, dp, z0, z1, mat in ((44, 100, 30, 56, "ivory2"), (34, 78, 56, 66, "ivory"), (22, 46, 66, 75, "ivory2")):
        b.block(30, hy + 4, w, dp, z0, z1, mat, "gold")
    b.slab(b.rect(44, 48, hy - 26, hy + 34), 59, 63, "teal_glow")
    b.greeble(b.rect(20, 40, hy - 16, hy + 24), 10, ["gunmetal", "steel2"], "teal_glow", size=(4, 8), tall=5)
    # one heavy bridge over it, and gate bastions of unequal height
    b.block(186, hy, 26, 128, 50, 62, "ivory2", "gold")
    b.block(186, hy, 15, 118, 62, 65, "gunmetal", "steel2")
    b.top(b.rect(185, 187, hy - 58, hy + 58), "teal_glow")
    for ey in (hy - 58, hy + 58):
        b.block(186, ey, 40, 24, 8, 68 if ey > hy else 56, "ivory2", "gold2")
    for gx, gy, w, z in ((384, hy + 78, 56, 72), (384, hy - 78, 56, 44)):
        o2 = np.maximum(np.maximum(np.abs(x - gx), np.abs(y - gy)), (np.abs(x - gx) + np.abs(y - gy)) * 0.72)
        b.slab(o2 < w / 2, 6, z, "ivory2", rim="gunmetal")
        b.slab(o2 < w / 2 - 6, z, z + 9, "ivory", rim="gold")
        b.slab(o2 < w / 2 - 13, z + 9, z + 14, "gunmetal", rim="gold2")
        b.gun(gx, gy, 9, ("ivory", "gunmetal", "gold2", "teal_glow"), 0.3 * np.sign(gy))
    # the crater wood, a green eye in the southern armour
    gx, gy, r = -352.0, -74.0, 32.0
    dg = np.hypot(x - gx, (y - gy) * 1.08)
    b.level(dg < r + 7, 60, "ivory2", "ivory")
    b.top((dg < r + 7) & (dg > r + 4.5), "gold2")
    b.g[dg < r, 40:] = 0
    b.slab(dg < r, 37, 40, "ter_grass3")
    n = smooth(b.rng, x.shape, 12)
    b.top((dg < r) & (n > 0.52), "ter_grass1")
    b.top((dg < r) & (np.abs(n - 0.42) < 0.035), "ter_path")
    for k in range(80):
        q, w = b.rng.uniform(0, 6.28), r * 0.88 * np.sqrt(b.rng.random())
        zt = int(b.rng.integers(5, 12))
        b.slab(b.disc(gx + np.cos(q) * w, gy + np.sin(q) * w, b.rng.uniform(1.6, 3.4)), 40 + zt // 2, 40 + zt, ["leaf1", "leaf2", "leaf3"][k % 3])
    ag = np.arctan2(y - gy, x - gx)
    ribs = (np.abs(np.mod(ag * 4 / np.pi, 1) - 0.5) * dg < 1.6) & (dg < r)
    i, j = np.nonzero(ribs)
    roof = 61 + np.sqrt(np.clip(1 - (dg / r) ** 2, 0, 1)) * 13
    for q in range(3):
        b.g[i, j, roof[i, j].astype(int) + q] = V.M["ivory2"]

    # ---- engines, guns, damage and years
    for x0, ey, er in ((-440, 18, 18), (-436, -32, 15), (-416, 62, 12), (-404, -86, 12)):
        b.thruster(x0, ey, er, 26, "ivory2", "gunmetal", "concord_ring", "teal_glow")
    for px, py, r in ((228, hy + 78, 12), (-218, 188, 12), (-60, -130, 11)):
        b.scar(px, py, r)
    for px, py in towers + [(170, hy + 78), (286, hy + 78), (170, hy - 78), (286, hy - 78)]:
        b.gun(px, py, 10, ("ivory", "gunmetal", "gold2", "teal_glow"), 0.6 * np.sign(py))
    b.ports([13, 20, 27, 34, 41, 48, 54, 60, 67, 78, 90, 95, 103], ("ivory2",), "window", "window_dim", every=6)
    b.cliff_lights(DARK[:3], "window", 14, 60, 0.36)
    b.grime("grime", "bare_metal", 0.8)
    b.grime("rust_streak", "soot", 0.4)
    b.prune()
    b.write("vx_warbase_concord", (356, 144, hy, 46, 9))
    return b


# -------------------------------------------------------------------- Vharr


def vharr():
    """The Vharr's: a hive that has eaten its way through a dead moonlet.
    Chitin has crept over half the rock, thick roots hold it together, squat
    mounds smoke on its back, and the way in is a cave between two lobes."""
    b = Mother(33)
    x, y = b.x, b.y
    m = b.rock([(-90, 14, 270, 176, 54), (-310, -10, 120, 116, 42), (196, 104, 170, 82, 46), (190, -108, 176, 74, 28), (-140, -110, 150, 84, 36)],
               rough=34, tones=("ter_basalt", "rock3", "rock2", "rock4"))
    b.craters(m, 13, 7, 18, "red_dark", "rock2")
    hive = (-150.0, 46.0)
    dh = np.hypot(x - hive[0], (y - hive[1]) * 1.1)
    # chitin: thick by the hive, in creeping tongues further out
    creep = smooth(b.rng, x.shape, 58, 4) + 0.42 * np.exp(-(dh / 130.0) ** 2) + 0.12 * np.exp(-((x - 120) / 90.0) ** 2 - (y / 70.0) ** 2)
    skin = m & (creep > 0.58)
    b.on_top(skin, "red_dark", 2)
    b.on_top(b.inset(skin, 2), "red2", 2)
    ang = np.arctan2(y - hive[1], x - hive[0])
    row = np.floor(dh / 13.0)
    seg = np.mod(ang * np.maximum(row, 1) * 13.0 / 20.0 + (row % 2) * 0.5, 1)
    v = np.mod(dh, 13) / 13.0
    plate = b.inset(skin, 3) & (v > 0.10 + 0.5 * np.abs(seg - 0.5)) & (np.abs(seg - 0.5) < 0.44)
    worn = smooth(b.rng, x.shape, 26, 3)
    plate &= worn < 0.60
    b.on_top(plate, "red2", 1)
    b.on_top(plate & (v < 0.72) & (worn < 0.5), "red", 1)
    b.top(plate & (worn > 0.54), "red_dark")
    # roots: they grip the moonlet and split as they go
    def root(p0, p1, bow, r0, seed):
        q = np.array(p1, float) - np.array(p0, float)
        side = np.array([-q[1], q[0]]) * bow
        mid = (np.array(p0) + np.array(p1)) / 2.0 + side
        d, t = b.along(b.bend(p0, mid, p1, 26))
        r = r0 * (1 - 0.72 * t) * (1 + 0.16 * np.sin(t * 46 + seed))
        on = (d < r) & m
        h = b.h()
        b.raise_to(on, 8, np.minimum(h + np.sqrt(np.clip(1 - (d / np.maximum(r, 0.1)) ** 2, 0, 1)) * r * 0.9 + 1, 114), "red_dark")
        b.top(on & (np.mod(t * 24, 1) > 0.3) & (d < r * 0.7), "red2")
        b.top(on & (d < 0.9) & (np.mod(t * 24, 1) > 0.72), "red_glow_dim")
    for k, (px, py, bow, r0) in enumerate(((90, 170, -0.16, 12), (-60, 190, 0.12, 10), (-330, 100, 0.18, 11), (-410, 10, -0.12, 12), (-350, -110, 0.16, 11), (-230, -180, -0.14, 10),
                                           (-60, -186, 0.12, 12), (120, -150, 0.18, 12), (20, 70, -0.2, 13), (330, 130, -0.12, 12), (-250, 170, -0.1, 9))):
        root(hive, (px, py), bow, r0, k)
    for p0, p1, bow, r0 in (((110, 150), (340, 80), 0.16, 9), ((60, -130), (330, -126), -0.10, 9), ((-300, -60), (-390, -70), 0.2, 7), ((200, 130), (260, 180), 0.2, 6), ((180, -140), (230, -176), 0.2, 6)):
        root(p0, p1, bow, r0, p0[0])
    # the cave: harbour deck between the lobes, half roofed by the hive
    b.slipway(24, 318, 0.0, 44, "red_dark", "hdeck2", ["gunmetal2", "opt_iron2", "gunmetal", "red_dark"], "red2", "red_glow_dim", "red_glow_dim", 30)
    for px, r in ((270, 27), (196, 29), (124, 30)):
        b.pad(px, 0, r, 9, "gunmetal2", "red", "red_glow_dim")
    for k, (x0, hw, lift) in enumerate(((-34, 86, 0), (-4, 76, 5), (26, 66, 10))):
        jag = 6 * np.sin(y * 0.42 + k) + 4 * np.sin(y * 0.19 + k * 2)
        u = (x - x0 + (y / 13.0) ** 2 + jag * 0.6) / 40.0
        q = (u > 0) & (u < 1) & (np.abs(y) < hw)
        b.raise_to(q, 36, 46 + lift + 14 * np.sqrt(np.clip(1 - (y / hw) ** 2, 0, 1)) - 8 * np.clip(u, 0, 1) ** 2 + (worn - 0.5) * 12, "red2")
        b.top(q & (worn > 0.52), "red_dark")
        b.top(q & (u > 0.84), "red_dark")
        b.top(q & (u < 0.8) & (worn < 0.42), "red")
    for fy, ln in ((-40, 30), (-31, 17), (33, 21), (41, 34), (26, 12)):      # stubby worn teeth
        t = (x - 62) / float(ln)
        q = (t > 0) & (t < 1) & (np.abs(y - fy) < 4.6 * (1 - t * 0.7))
        b.raise_to(q, 14, 44 - 12 * np.clip(t, 0, 1), "ivory2")
        b.top(q & (t < 0.3), "red_dark")
    # sinew bridges slung over the harbour
    for sx, z in ((122, 60), (206, 56), (276, 50)):
        dd, t = b.along(b.bend((sx, -56), (sx + 16, 0), (sx - 6, 58)))
        q = dd < 3.4 + 3.4 * np.abs(2 * t - 1) ** 2
        i, j = np.nonzero(q)
        zb = (z - 10 * (1 - (2 * t[i, j] - 1) ** 2)).astype(int)
        for k in range(6):
            b.g[i, j, zb + k] = V.M["red2" if k > 3 else "red_dark"]
        b.raise_to(np.hypot(x - sx, y + 56) < 10, 8, np.full(x.shape, z + 5), "red_dark")
    # rib buttresses along the harbour's north wall
    for rx in range(110, 316, 34):
        q = (np.abs(x - rx) < 4) & (y > 38) & (y < 62)
        b.raise_to(q, 9, 60 - (62 - y) * 0.8, "red2")
        b.top(q & (np.abs(x - rx) < 1), "red_dark")
    # two blunt mandibles off the lobes; the southern one broke long ago
    for pts, r0, cut in (([(286, 128), (400, 150), (436, 62)], 27, 1.0), ([(300, -116), (400, -140), (440, -70)], 23, 0.55)):
        d, t = b.along(b.bend(*pts))
        r = r0 * (1 - t) ** 0.55 + 3 + 1.4 * np.sin(t * 40)
        q = (d < r) & (t < cut + 0.03 * np.sin(y * 0.9))
        b.raise_to(q, 8, 14 + 30 * np.sqrt(np.clip(1 - (d / np.maximum(r, 0.1)) ** 2, 0, 1)) * (1 - 0.45 * t), "red_dark")
        sg = np.mod(t * 9 + d / r0 * 0.4, 1)
        b.on_top(q & (sg > 0.2) & (worn < 0.60), "red2", 2)
        b.on_top(q & (sg > 0.2) & (sg < 0.6) & (worn < 0.5), "red", 1)
        if cut < 1:
            b.top(q & (t > cut - 0.10), "ivory2")
            b.top(q & (t > cut - 0.05) & (d < r * 0.6), "red_dark")
    # mounds: squat, lumpy, open at the top, smoking red inside
    h = b.h()
    for cx, cy, r, tall in ((-150, 46, 46, 50), (-92, 84, 27, 32), (-208, 88, 28, 34), (-214, 20, 25, 28), (-104, 6, 23, 26), (-150, 112, 20, 24), (-266, 56, 18, 20), (-46, 60, 17, 18),
                            (170, 118, 24, 26), (214, 96, 15, 16), (-330, -30, 21, 22), (-60, -110, 18, 20)):
        a = np.arctan2(y - cy, x - cx)
        d = np.hypot(x - cx, y - cy) / (1 + 0.12 * np.sin(a * 5 + cx) + 0.07 * np.sin(a * 11 + cy))
        z0 = int(np.median(h[d < r]))
        t = np.clip(d / r, 0, 1)
        prof = z0 + tall * 1.2 * (1 - t) ** 0.75 + (np.mod(d, 5) < 2) * 1.6 - 2
        q = d < r
        b.raise_to(q, 10, np.minimum(prof, 122), "red2")
        b.top(q & (np.mod(d, 5) < 2), "red_dark")
        b.top(q & (np.mod(a * 7 / np.pi, 1) < 0.18), "red_dark")
        b.top(q & (np.mod(d, 10) > 7) & (np.mod(a * 9 / np.pi + cx, 1) < 0.22), "red_glow_dim")
        zt = int(min(118, z0 + tall * 0.95))
        b.g[d < r * 0.26, zt - 7:] = 0
        b.top(d < r * 0.26, "red_glow_dim")
        b.top(d < r * 0.12, "red_glow")
    b.m.anchor("core", *hive)
    # brood cells in the southern slope, many sealed or dead
    h = b.h()
    for k in range(-7, 8):
        for l in range(-4, 5):
            cx, cy = -190 + k * 17 + (l % 2) * 8.5, -112 + l * 14.5
            if np.hypot((cx + 190) / 1.8, cy + 112) > 50 + 9 * np.sin(k * 1.7 + l):
                continue
            dx, dy = np.abs(x - cx), np.abs(y - cy)
            hexa = np.maximum(dx * 0.87 + dy * 0.5, dy)
            z = int(np.median(h[hexa < 6]))
            b.slab(hexa < 8.2, max(12, z - 9), z + 2, "red_dark", rim="red2")
            st = b.rng.random()
            if st < 0.24:
                b.slab(hexa < 5.6, z, z + 3, "red2", rim="red_dark")
                continue
            b.g[hexa < 5.8, z - 7:] = 0
            b.top(hexa < 5.8, "red_glow_dim" if st > 0.6 else "dark")
            if st > 0.8:
                b.top(hexa < 2.4, "red_glow")
    # captured wreckage grown into the shell: grey hull ribs and plates
    for px, py, a, ln in ((250, 128, 0.5, 60), (-20, 140, -0.3, 74), (110, -128, 0.12, 80), (-350, 60, 1.0, 50)):
        u, w = (x - px) * np.cos(a) + (y - py) * np.sin(a), -(x - px) * np.sin(a) + (y - py) * np.cos(a)
        q = (np.abs(u) < ln / 2) & (np.abs(w) < 13 - np.abs(u) * 0.12) & m
        zz = h + 8 - np.abs(w) * 0.5
        b.raise_to(q & ((np.mod(u, 11) < 3) | (worn > 0.5)), 10, np.minimum(zz, 100), "gunmetal")
        b.top(q & (np.mod(u, 11) < 3), "steel2")
        b.top(q & (worn > 0.56), "rust_streak")
    for x0, ey, er in ((-440, 22, 16), (-446, -20, 13), (-420, -62, 11), (-410, 62, 10)):
        b.thruster(x0, ey, er, 22, "red_dark", "red2", "vharr_ring", "red_glow")
    for px, py, r in ((40, 128, 15), (270, -120, 13), (-280, -96, 14)):
        b.scar(px, py, r, px == 270)
    for px, py in ((120, 160), (326, 110), (0, 170), (40, -160), (210, -150), (-300, 126), (-380, -50), (-120, -176)):
        b.gun(px, py, 7, ("red2", "gunmetal2", "red_dark", "red_glow"), 0.6 * np.sign(py))
    b.cliff_lights(("ter_basalt", "rock3", "rock2"), "red_glow_dim", 14, 60, 0.40)
    b.grime("grime", "bare_metal", 0.8)
    b.grime("dark", "red_dark", 0.5)
    b.prune()
    b.write("vx_warbase_vharr", (318, 124, 0, 44, 9))
    return b


# --------------------------------------------------------------- Rustbanner


def rust():
    """The Clans': four asteroids chained in a clump, with wrecked hulls
    jammed between them for good. A pit town goes down in rings to a lake of
    slag, a foundry smokes on the rock behind, and the dry dock is bitten
    into the southern cliff."""
    b = Mother(47)
    x, y = b.x, b.y
    # hulls first: the rocks close over their ends
    dy = -116.0
    barge = b.rect(60, 330, 20, 96)
    freighter = b.rect(-330, -90, -92, -30) & ~((x < -300) & (y < -70))
    liner = (np.abs((x + 210) * 0.96 + (y - 140) * 0.26) < 130) & (np.abs(-(x + 210) * 0.26 + (y - 140) * 0.96) < 26)
    P1 = ["olive", "rusty", "ochre2", "gunmetal", "olive2", "rust_streak", "opt_iron", "steel2"]
    for q, z, hc, tc in ((barge, 34, "olive2", "olive"), (freighter, 30, "rusty", "ochre2"), (liner, 40, "steel2", "opt_iron")):
        b.slab(b.inset(q, 5), 2, 8, "gunmetal2")
        b.slab(q, 7, z, hc, top=tc, rim="hazard_k")
        b.patches(b.inset(q, 2), 320, (6, 28, 5, 16), P1)
        b.greeble(q & (np.mod(x, 60) < 26), 170, ["gunmetal", "rusty", "opt_iron", "ochre2"], "green_glow_dim", size=(2, 10), tall=7)
    # the rocks: mother lode, the fist, the anvil and a small one
    big = b.rock([(-60, 26, 172, 146, 60), (40, -40, 120, 70, 34)], rough=30)
    fist = b.rock([(330, 70, 118, 112, 66), (276, -6, 96, 66, 44), (180, -34, 80, 46, 34)], rough=34)
    anvil = b.rock([(-328, 20, 122, 128, 48), (-222, -30, 60, 46, 26)], rough=30)
    small = b.rock([(154, 158, 74, 48, 40), (-150, -160, 66, 40, 22), (-250, -136, 100, 50, 14), (-160, 176, 60, 30, 26)], rough=26)
    m = big | fist | anvil | small
    b.craters(fist, 7, 7, 15)
    b.craters(small | (big & (y > 100)), 6, 5, 11)
    # ore showing in the broken faces
    vein = np.abs(smooth(b.rng, x.shape, 64, 3) - 0.5) < 0.012
    b.top(m & vein, "copper")
    # the pit: rings of shanties going down to the slag
    px0, py0 = -62.0, 40.0
    a = np.arctan2(y - py0, x - px0)
    dp = np.hypot((x - px0) * 0.86, (y - py0) * 1.12) / (1 + 0.07 * np.sin(a * 3 + 1) + 0.05 * np.sin(a * 7))
    rings = ((112, 74), (88, 61), (66, 48), (45, 35), (25, 22))
    for r, z in rings:
        q = (dp < r) & big
        b.level(q, z, "rock3", "ter_dirt2")
        b.patches(b.inset(q, 2), 120, (4, 17, 4, 12), ["ter_dirt", "opt_iron", "rusty", "ter_gravel", "gunmetal", "wood_warm2"])
        lip = q & ~b.inset(q, 3)
        b.top(lip, "wood_warm2")
        b.top(lip & (np.mod(a * r / 5.0, 1) < 0.16), "lamp_amber")
    b.slab(dp < 17, 14, 22, "ember")
    b.top((dp < 17) & (smooth(b.rng, x.shape, 9) > 0.5), "furnace")
    ramp = np.abs(np.mod(a / (2 * np.pi) - dp / 300.0, 0.5) - 0.25) * dp < 1.1
    turn = lambda px, py: np.arctan2(py - py0, px - px0)
    b.scatter(b.inset((dp < 110) & (dp > 26) & big, 3) & ~ramp, 12000, (5, 12), lambda px, py: 9,
              ["rusty", "olive", "ochre2", "opt_iron", "olive2", "rust_streak", "red2", "teal2", "wood_warm2"], ["ochre", "hazard_k", "steel2", "ochre2"], "lamp_amber", turn)
    # catwalks slung over it, with the moot hall hanging in the middle
    for p, q, z in (((-172, 40), (54, 40), 80), ((-62, 128), (-62, -46), 86)):
        b.girder(p, q, 5, z, z + 6, "opt_iron", "lamp_amber")
    b.block(px0, py0, 34, 28, 74, 100, "olive2", "ochre")
    b.block(px0, py0, 24, 18, 100, 109, "rusty", "ochre")
    b.slab(b.disc(px0 - 6, py0, 1.6), 109, 129, "steel2")
    b.g[(np.abs(y - py0) < 1.0) & (x < px0 - 6) & (x > px0 - 40), 114:128] = V.M["banner"]
    b.g[(np.abs(y - py0) < 1.0) & (x < px0 - 18) & (x > px0 - 28), 118:124] = V.M["stencil"]
    b.m.anchor("core", px0, py0)
    # the fist: ram plates over its brow, adits, a gun battery dug in
    for k, an in enumerate(np.linspace(-0.95, 1.15, 9)):
        qx, qy = 338 + np.cos(an) * 90, 66 + np.sin(an) * 92
        u, v = (x - qx) * np.cos(an) + (y - qy) * np.sin(an), -(x - qx) * np.sin(an) + (y - qy) * np.cos(an)
        q = (np.abs(u) < 23 + 5 * (k % 3)) & (np.abs(v) < 15) & (x < 474)
        b.raise_to(q, 6, 44 + (k % 2) * 5 - u * 0.55, ["opt_iron", "rusty", "gunmetal", "ochre2"][k % 4])
        b.top(q & (np.abs(np.abs(v) - 12.5) < 1) & (np.mod(u, 6) < 2), "bare_metal")
        b.top(q & (u > 18) & (k % 3 != 1), "hazard")
        b.top(q & (u > 18) & (k % 3 != 1) & (np.mod(v, 7) < 3.5), "hazard_k")
    for cx, cy, r in ((300, 104, 9), (350, 52, 10), (318, 20, 7), (-300, 60, 8), (154, 160, 9), (-14, 146, 7)):
        z = int(np.median(b.h()[b.disc(cx, cy, r)]))
        b.slab(b.disc(cx, cy, r + 3), z - 8, z + 4, "opt_iron", rim="hazard")
        b.g[b.disc(cx, cy, r), z - 6:] = 0
        b.top(b.disc(cx, cy, r), "ember")
        b.top(b.disc(cx, cy, r * 0.5), "furnace")
    b.scatter(m & ~(dp < 116), 5200, (6, 13), lambda px, py: 8, ["rusty", "olive2", "opt_iron", "ochre2", "gunmetal", "wood_warm2"], ["ochre", "hazard_k", "steel2"], "lamp_amber",
              lambda px, py: b.rng.uniform(0, 3.1), flat=3)
    # the anvil: a foundry bedded in the rock
    fd = b.rect(-388, -282, -26, 48) & anvil
    b.level(fd, 46, "opt_iron", "opt_iron")
    b.patches(b.inset(fd, 1), 90, (5, 20, 4, 13), ["gunmetal", "rusty", "opt_iron2", "grime", "hazard_k"])
    pour = np.hypot(x + 330, y - 8)
    b.slab((pour < 23) & (pour > 17), 44, 62, "gunmetal", top="hazard_k")
    b.g[pour < 17, 40:] = 0
    b.slab(pour < 17, 38, 50, "ember")
    b.top((pour < 17) & (smooth(b.rng, x.shape, 9) > 0.5), "furnace")
    for pts in ([(-310, 8), (-284, 8), (-262, -10), (-222, 6), (-172, 24)], [(-346, -4), (-372, -30), (-380, -60)]):
        dd, t = b.along(pts)
        h = b.h()
        b.raise_to(dd < 4, 30, np.maximum(50 - t * 4, 30), "gunmetal")
        b.top(dd < 2.4, "ember")
        b.top((dd < 1.0) & (np.mod(t * 19, 1) < 0.7), "furnace")
    for cx, cy, r, z in ((-372, 40, 11, 108), (-394, 22, 8, 92), (-346, 50, 8, 96), (-300, 44, 7, 82), (-362, -22, 9, 94), (-388, -10, 6, 78), (-296, -22, 6, 74)):
        b.slab(b.disc(cx, cy, r + 3), 24, 58, "gunmetal", rim="ochre2")
        b.slab(b.disc(cx, cy, r), 38, z, "rusty")
        for q in range(62, z, 11):
            b.g[b.disc(cx, cy, r + 0.9), q:q + 2] = V.M["ochre2"]
        b.slab(b.disc(cx, cy, r + 1.2) & ~b.disc(cx, cy, r - 2.4), z - 3, z + 1, "hazard_k")
        b.g[b.disc(cx, cy, r - 2.4), z - 7:] = 0
        b.slab(b.disc(cx, cy, r - 2.4), z - 9, z - 7, "ember", top="furnace")
    # containers piled on the barge's open deck
    cols = ["red2", "ochre", "teal2", "olive", "steel2", "banner", "rusty", "blue2", "ochre2"]
    h = b.h()
    for i, cx in enumerate(range(96, 246, 27)):
        for cy in range(26, 92, 11):
            q = b.rect(cx, cx + 25, cy, cy + 9)
            if (m & q).any() or b.rng.random() < 0.15:
                continue
            for k in range(int(b.rng.integers(1, 5))):
                b.slab(q, 34 + k * 8, 41 + k * 8, cols[int(b.rng.integers(len(cols)))])
                b.top(q & (np.mod(x - cx, 4) < 1), "hazard_k")
    # what holds it together: chains as thick as houses, and girders
    for p, q in (((36, 122), (120, 158)), ((190, 160), (268, 134)), ((30, -8), (262, 10)), ((24, 6), (258, 24)), ((-190, 96), (-270, 90)), ((-196, -8), (-250, -4)), ((-180, -92), (-280, -70))):
        dd, t = b.along([p, q])
        ln = np.hypot(q[0] - p[0], q[1] - p[1])
        lk = np.mod(t * ln / 17.0, 1)
        on = dd < np.where(lk < 0.6, 5.4, 2.4)
        hole = (dd < 2.2) & (lk > 0.14) & (lk < 0.46)
        b.g[on & ~hole, 38:45] = V.M["opt_iron"]
        b.top(on & ~hole & (dd > 3.6), "bare_metal")
    for p, q, z in (((60, 108), (262, 108), 40), ((-200, 132), (-296, 74), 48), ((-128, -60), (-290, -40), 34)):
        b.girder(p, q, 7, z, z + 9, "ochre2", "lamp_amber")
    # the dry dock, bitten into the cliff
    b.slipway(-104, 196, dy, 44, "opt_iron", "hdeck2", ["hdeck2", "rusty", "opt_iron", "hdeck3", "rust_streak", "ochre2"], "hazard_k", "lamp_white", "window_dim", 26)
    for px, r in ((150, 29), (74, 31), (-2, 31)):
        b.pad(px, dy, r, 9, "opt_iron", "hazard", "green_glow_dim")
    b.slab(b.rect(-120, 196, dy - 54, dy - 45), 4, 22, "olive2", top="rusty", rim="hazard_k")
    b.greeble(b.rect(-120, 196, dy - 54, dy - 45), 120, ["rusty", "gunmetal", "ochre2"], "green_glow_dim", size=(3, 9), tall=6)
    for cx, reach in ((-60, 60), (40, 70), (128, 56)):
        b.slab(b.rect(cx - 6, cx + 6, dy + 45, dy + 58), 20, 76, "ochre2", rim="hazard_k")
        jib = b.rect(cx - 3, cx + 3, dy + 50 - reach, dy + 60)
        b.slab(jib, 74, 79, "ochre", rim="hazard_k")
        b.g[jib & (np.mod(y, 9) < 4) & (np.abs(x - cx) < 2), 75:79] = 0
        b.slab(b.rect(cx - 0.8, cx + 0.8, dy + 53 - reach, dy + 55 - reach), 42, 74, "dark")
        b.slab(b.rect(cx - 5, cx + 5, dy + 49 - reach, dy + 59 - reach), 36, 42, "red2", top="hazard_k")
    shelf = b.rect(-318, -140, -164, -98)
    b.level(shelf, 14, "opt_iron", "hdeck2")
    b.patches(b.inset(shelf, 1), 60, (6, 20, 5, 12), ["rusty", "opt_iron", "hdeck3", "ochre2"])
    # a half-built hull in the slip west of it, propped on the small rock
    for k in range(10):
        rx = -300 + k * 15
        w = 25 * np.sin(np.pi * np.clip((k + 1.5) / 11.5, 0, 1)) ** 0.6
        q = (np.abs(x - rx) < 2) & (np.abs(y + 130) < w)
        b.raise_to(q, 13, 20 + 24 * (np.abs(y + 130) / max(w, 1)) ** 2.2, "ochre")
        b.g[q & (np.abs(y + 130) < w - 6), 13:15] = 0
    b.slab(b.rect(-306, -154, -133, -127), 14, 21, "opt_iron", top="ochre2")
    b.girder((-306, -104), (-110, -104), 4, 24, 30, "opt_iron", "lamp_amber")
    # banners down the cliffs
    for bx, by, z0, z1, cloth in ((-10, 58, 30, 60, "red2"), (250, 20, 12, 40, "banner"), (120, -171.5, 6, 21, "red2"), (-30, -171.5, 6, 21, "banner")):
        if by < 0:
            q = (np.abs(x - bx) < 11) & (np.abs(y - by) < 1.3)
            b.g[q, z0:z1] = V.M[cloth]
            b.g[q & (np.abs(x - bx) < 4), z0 + 5:z1 - 4] = V.M["stencil"]
    for x0, ey, er in ((-458, 14, 17), (-448, -26, 13), (-440, 54, 12), (-366, 150, 11), (-372, -58, 9)):
        b.thruster(x0, ey, er, 24, "opt_iron", "hazard_k", "rust_ring", "green_glow")
    for px, py, r in ((-240, 150, 13), (200, 40, 10), (396, 118, 13), (-240, -60, 11)):
        b.scar(px, py, r)
    for px, py in ((388, 88), (398, 40), (362, 126), (296, 146), (30, 130), (-120, 158), (-392, 74), (150, 174), (180, -166), (60, -166)):
        b.gun(px, py, 8, RUS, 0.7 * np.sign(py))
    b.ports([12, 17, 22, 27, 33, 38, 44, 48, 53, 57, 62, 67, 72, 82], ("olive2", "rusty", "olive", "ochre2", "wood_warm2", "steel2"), "lamp_amber", "window_dim", every=4)
    b.cliff_lights(("rock2", "rock3", "rock4"), "window", 14, 66, 0.45)
    b.grime("rust_streak", "bare_metal", 1.0)
    b.grime("grime", "soot", 0.7)
    for cx, cy in ((-436, 10), (-330, 10), (-370, 36)):
        b.soot(cx, cy, 34)
    b.prune()
    b.write("vx_warbase_rust", (196, 74, dy, 44, 9))
    return b


if __name__ == "__main__":
    for f in sys.argv[1:] or ["concord", "vharr", "rust"]:
        {"concord": concord, "vharr": vharr, "rust": rust}[f]().export("vx_warbase_" + f)
