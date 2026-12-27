"""Galaxy at Large: what the WONDERS (wonders.py, wonders_cities.py) are drawn
with: round bars, tufts and tails of leaf, water flowers, eight-sided floors.
Greens are the "ads" book's, which stay green under a city's violet sky."""
import math

import numpy as np

import buildkit

TAU = math.tau
GREENS = ("ad_pine", "ad_teal", "ad_green", "ad_lime")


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
    for z in range(max(0, int(z0)), int(z1) + 1):
        if rnd.random() < 0.85:
            dx = rnd.randint(-1, 0)
            m.box(x + dx, y - 1, z, x + 1, y, z + 1, rnd.choice(mats[:3]))
    m.ellipsoid((x, y, z1), (2.6, 2.2, 1.8), rnd.choice(mats[:3]))


def bloom(m, x, y, z0, z1, c):
    m.box(x, y, z0, x + 1, y + 1, z1, "ad_green")
    m.ellipsoid((x + 0.5, y + 0.5, z1 + 1), (2.0, 2.0, 1.5), c)


def cut8(X, Y, w, h, c):
    """Inside a w by h half-size rectangle with its corners cut off by c."""
    return (np.abs(X) < w) & (np.abs(Y) < h) & (np.abs(X) + np.abs(Y) < w + h - c)


def slab(m, x0, y0, z0, x1, y1, z1, mat, r=1.0):
    """A box with its upright corners rounded by r."""
    X, Y, Z = m._grid()
    d = np.hypot(X - np.clip(X, x0 + r, x1 - r), Y - np.clip(Y, y0 + r, y1 - r))
    m.fill((d <= r) & (Z >= z0) & (Z <= z1), mat)


def finish(m, name):
    """Write a finer.Model of a wonder. One too big for a single sheet goes out
    in slabs the way a house does (buildkit.py save()): voxel.gd put() draws
    them as one, as long as it is not turned."""
    m.book = m.book or "ads"
    top = int(m.heights().max()) + 1
    if (m.sx + 2) * (top + 1) <= 16384 and top < 254:
        m.extra["true_shade"] = True
        return m.export(name, blend=False, preview=False)
    m.soften()
    b = buildkit.Build(m.sx, m.sy, top, m.book)
    b.g[:] = m.g[:, :, :top]
    b.extra["fine"] = m.extra["fine"]
    b.hollow = True
    b.save(name)
