"""Galaxy at Large: what the WONDERS (wonders.py, wonders_cities.py) are drawn
with: round bars, tufts and tails of leaf, water flowers, eight-sided floors.
Greens are the "ads" book's, which stay green under a city's violet sky."""
import math

import numpy as np

import buildkit
import finer

TAU = math.tau
GREENS = ("ad_pine", "ad_teal", "ad_green", "ad_lime")


class Fine(finer.Model):
    """A finer.Model for the wonders: in the calm colours, and quick at the
    hundreds of small boxes and balls they are planted with."""

    def __init__(self, sx, sy, sz, book="calm"):
        super().__init__(sx, sy, sz)
        self.book = book

    def _near(self, lo, hi):
        half = np.array((self.sx / 4.0, self.sy / 4.0, 0.0))
        a = np.clip(np.floor((np.asarray(lo, float) + half) * 2) - 1, 0, None).astype(int)
        b = np.minimum(np.ceil((np.asarray(hi, float) + half) * 2) + 1, self.g.shape).astype(int)
        if (b <= a).any():
            return None
        X, Y, Z = (np.arange(p, q) * 0.5 + 0.25 - h for p, q, h in zip(a, b, half))
        return tuple(slice(p, q) for p, q in zip(a, b)), X[:, None, None], Y[None, :, None], Z[None, None, :]

    def box(self, x0, y0, z0, x1, y1, z1, mat, **kw):
        if kw:
            return super().box(x0, y0, z0, x1, y1, z1, mat, **kw)
        n = self._near((x0, y0, z0), (x1, y1, z1))
        if n:
            cut, X, Y, Z = n
            self.g[cut][(X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1) & (Z >= z0) & (Z <= z1)] = finer.mat_id(mat)
        return self

    def ellipsoid(self, c, r, mat, **kw):
        if kw:
            return super().ellipsoid(c, r, mat, **kw)
        c, r = np.asarray(c, float), np.asarray(r, float)
        n = self._near(c - r, c + r)
        if n:
            cut, X, Y, Z = n
            self.g[cut][((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2 <= 1] = finer.mat_id(mat)
        return self


def noise(m, scale, seed):
    """finer.noise3 with its scale in world voxels, coarse model or fine."""
    return finer.noise3(m.g.shape, scale / m.extra.get("fine", 1.0), seed)


def grid(m):
    return np.broadcast_arrays(*m._grid())


def limb(m, a, b, r0, r1, mat):
    """A round bar from a to b, r0 thick to r1."""
    if hasattr(m, "bar"):                                        # a finer.Model has a quick one
        m.bar(a, b, r0, mat, r1)
        return
    X, Y, Z = m._grid()
    a, b = np.asarray(a, float), np.asarray(b, float)
    v = b - a
    t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
    d = (X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + (Z - a[2] - t * v[2]) ** 2
    m.fill(d <= (r0 + (r1 - r0) * t) ** 2, mat)


def water_flower(m, x, y, z, c, k=1.0):
    """A water flower open flat, a light in its heart."""
    for ring, (n, r, up) in enumerate(((8, 4.6, 1.6), (6, 2.9, 3.2))):
        for i in range(n):
            a = i * TAU / n + ring * 0.4
            limb(m, (x, y, z), (x + math.cos(a) * r * k, y + math.sin(a) * r * k, z + up * k), 1.3 * k, 0.8 * k, "ad_white" if ring and c == "ad_pink" else c)
    m.ellipsoid((x, y, z + 2.4 * k), (1.5 * k, 1.5 * k, 1.8 * k), "neon_amber")


def tuft(m, rnd, x, y, z, tall, reach=6.0, mats=GREENS):
    """Blades arching out from (x, y, z); the last of `mats` on a few tips."""
    for _ in range(5):
        b = rnd.uniform(0, TAU)
        p = (x, y, z)
        for q in range(1, 5):
            t = q / 4.0
            e = (x + math.cos(b) * reach * t ** 1.5, y + math.sin(b) * reach * 0.85 * t ** 1.5, z + tall * (1.3 * t - 0.4 * t * t))
            limb(m, p, e, 0.9 - 0.3 * t, 0.7 - 0.3 * t, mats[3 if q == 4 and rnd.random() < 0.2 else min(2, q - 1)])
            p = e


def trail(m, rnd, x, y, z1, z0, mats=GREENS):
    """A tail of leaf hanging down a face from z1 to z0."""
    if hasattr(m, "bar"):                                        # fine enough for a stem with a leaf to each side
        z, a = float(z1), rnd.uniform(0, TAU)
        z0 = max(0.0, z0)
        for k in range(4):                                       # a tuft where it goes over the edge
            m.ellipsoid((x + rnd.uniform(-2, 2), y + rnd.uniform(-0.6, 0.8), z1 + rnd.uniform(-0.6, 0.6)), (1.3, 1.2, 0.8), mats[k % 3])
        while z > z0:
            t = (z1 - z) / max(1.0, z1 - z0)
            sx = x + 0.7 * math.sin(z * 0.5 + a)
            m.dot(sx, y - 0.4, z, mats[0], 0.45)
            for s in (-1, 1):
                w = 1.7 - 1.0 * t
                m.bar((sx, y - 0.5, z), (sx + s * w, y - 0.9, z - 0.7), 0.55, mats[1 if s < 0 else 2], 0.3)
            z -= rnd.uniform(1.1, 1.7)
        return
    for z in range(max(0, int(z0)), int(z1) + 1):
        if rnd.random() < 0.85:
            dx = rnd.randint(-1, 0)
            m.box(x + dx, y - 1, z, x + 1, y, z + 1, rnd.choice(mats[:3]))
    m.ellipsoid((x, y, z1), (2.6, 2.2, 1.8), rnd.choice(mats[:3]))


def bloom(m, x, y, z0, z1, c):
    if hasattr(m, "bar"):                                        # five petals and a heart
        m.bar((x, y, z0), (x, y, z1), 0.35, "ad_green")
        m.bar((x, y, z0 + (z1 - z0) * 0.4), (x + 1.5, y - 0.4, z0 + (z1 - z0) * 0.6), 0.45, "ad_green", 0.3)
        for q in range(5):
            m.dot(x + math.cos(q * TAU / 5 + z1) * 1.15, y + math.sin(q * TAU / 5 + z1) * 1.0, z1 + 0.7, c, 0.8)
        m.dot(x, y, z1 + 1.2, "ad_yellow" if c != "ad_yellow" else "ad_rust", 0.55)
        return
    m.box(x, y, z0, x + 1, y + 1, z1, "ad_green")
    m.ellipsoid((x + 0.5, y + 0.5, z1 + 1), (2.0, 2.0, 1.5), c)


def crown(m, rnd, balls, mats, thick=1.0):
    """The crown of a tree: a dark heart and leaf clumps all over it, `mats`
    from the shade under it to the light on top."""
    for x, y, z, r in balls:
        m.ellipsoid((x, y, z), (r * 0.8, r * 0.8, r * 0.62), mats[0])
    for x, y, z, r in sorted(balls, key=lambda q: q[2]):
        for i in range(int(r * r * 1.1 * thick)):
            a, h = i * 2.399, 1 - 2 * (i + 0.5) / int(r * r * 1.1 * thick)
            w, k = math.sqrt(1 - h * h), r * rnd.uniform(0.78, 1.04)
            t = min(0.999, max(0.0, 0.5 + 0.5 * h + rnd.uniform(-0.16, 0.16)))
            q = rnd.uniform(1.3, 2.3)
            m.ellipsoid((x + math.cos(a) * w * k, y + math.sin(a) * w * k, z + h * k * 0.76), (q, q, q * 0.75), mats[int(t ** 1.3 * len(mats))])


def aged(m, seed=1):
    """Brass that has stood in the weather: dull, darker in patches, and the
    same for the other metals and stones it stands among."""
    n = noise(m, 5, seed)
    f = noise(m, 1.3, seed + 1)
    q = n * 0.75 + f * 0.25
    g = m.g
    was = g.copy()
    if m.book == "calm":
        gold = was == finer.M["corv_gold2"]
        g[gold] = finer.M["ca_brass"]
        g[gold & (n * 0.45 + f * 0.55 > 0.63)] = finer.M["ca_brass2"]
        g[was == finer.M["corv_gold"]] = finer.M["corv_gold2"]
    for a, b, c in (("steel2", "steel", 0.72), ("opt_iron2", "opt_iron", 0.62), ("rusty", "rust_streak", 0.64), ("ter_rego1", "ter_rego2", 0.63), ("oru_stone3", "oru_stone", 0.64), ("wood_warm", "wood_warm2", 0.72)):
        g[(was == finer.M[a]) & (q > c)] = finer.M[b]
    return m


def cut8(X, Y, w, h, c):
    """Inside a w by h half-size rectangle with its corners cut off by c."""
    return (np.abs(X) < w) & (np.abs(Y) < h) & (np.abs(X) + np.abs(Y) < w + h - c)


def slab(m, x0, y0, z0, x1, y1, z1, mat, r=1.0):
    """A box with its upright corners rounded by r."""
    X, Y, Z = m._grid()
    d = np.hypot(X - np.clip(X, x0 + r, x1 - r), Y - np.clip(Y, y0 + r, y1 - r))
    m.fill((d <= r) & (Z >= z0) & (Z <= z1), mat)


def studs(m, rx, ry, z, n, mat="bare_metal", r=0.7, off=0.0):
    """Rivet heads in a round, rx by ry."""
    for k in range(n):
        t = (k + off) * TAU / n
        m.dot(rx * math.cos(t), ry * math.sin(t), z, mat, r)


def joints(m, on, rx, ry, n, mat="umbra_black", w=0.25, off=0.0):
    """Upright joints in the side of something round: where its n plates or
    stones meet."""
    X, Y, _ = grid(m)
    a = (np.arctan2(Y / ry, X / rx) * n / TAU + off + 0.5) % 1 - 0.5
    m.fill(on & (np.abs(a) * TAU / n * np.hypot(X, Y) < w), mat)


def bricks(m, on, along, rows, h, w, mats, seed=1):
    """Courses of brick over `on`: `along` runs round or along the face, `rows`
    up it; each brick its own tone of `mats`, the last of them the mortar."""
    row = np.floor(rows / h)
    c = along / w + 0.5 * (row % 2)
    tone = (np.floor(c) * 7 + row * 13 + seed) % 11
    m.fill(on, mats[0])
    m.fill(on & (tone > 6), mats[1])
    m.fill(on & ((rows % h < 0.5) | ((c % 1) * w < 0.5)), mats[-1])


def finish(m, name):
    """Write a finer.Model of a wonder. One too big for a single sheet goes out
    in slabs the way a house does (buildkit.py save()): voxel.gd put() draws
    them as one, as long as it is not turned."""
    m.book = m.book or "ads"
    if m.soft:
        m.soften()
    m.soft = False
    top = int(m.heights().max()) + 1
    if (m.sx + 2) * (top + 1) <= 16384 and top < 254 and not hasattr(m, "most"):
        m.extra["true_shade"] = True
        return m.export(name, blend=False, preview=False)
    b = buildkit.Build(m.sx, m.sy, top, m.book)
    b.g[:, :, :min(top, m.sz)] = m.g[:, :, :top]
    b.extra["fine"] = m.extra["fine"]
    b.hollow = True
    b.most = getattr(m, "most", b.most)
    b.save(name)
