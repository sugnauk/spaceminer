"""Small helpers for the halls' older pieces at the player's block size
(interior.py, station_hall.py, ship_interior.py, ship_storage.py, depth.py,
characters.py, decor.py, suits.py). Everything takes a finer.Model, so
coordinates are world voxels in half steps and a cell is 0.5.
"""
import math
import random

import numpy as np

import finer as F

TAU = math.tau


def tile(sx=16, sy=16, sz=2):
    """A piece that stands end to end with its neighbours: no softened rims."""
    m = F.Model(sx, sy, sz)
    m.soft = False
    return m


def xy(m):
    X, Y, _z = m._grid()
    return np.broadcast_to(X[:, :, 0], (m.sx, m.sy)), np.broadcast_to(Y[:, :, 0], (m.sx, m.sy))


def rect(m, x0, y0, x1, y1):
    X, Y = xy(m)
    return (X >= x0) & (X <= x1) & (Y >= y0) & (Y <= y1)


def ring(m, x0, y0, x1, y1, w=0.5):
    return rect(m, x0, y0, x1, y1) & ~rect(m, x0 + w, y0 + w, x1 - w, y1 - w)


def disc(m, x, y, r, z0, z1, mat, r0=0.0):
    """Round slab (or ring r0..r) from z0 to z1."""
    X, Y = xy(m)
    d = np.hypot(X - x, Y - y)
    on = (d < r) & (d >= r0)
    m.col(on, z0, z1, mat)
    return on


def wheel(m, x, z, r, y0, y1, mat, r0=0.0):
    """The same standing up, facing south."""
    X, Y, Z = m._grid()
    d = np.hypot(X - x, Z - z)
    return m.fill((d < r) & (d >= r0) & (Y > y0) & (Y < y1), mat)


def stripes(m, on, a="hazard", b="hazard_k", period=4.0, depth=0.5):
    """Slanting paint on the top of the columns in `on`."""
    X, Y = xy(m)
    s = np.mod(X + Y, period) < period / 2
    m.paint_top(on & s, a, depth)
    m.paint_top(on & ~s, b, depth)


def face_stripes(m, x0, x1, z0, z1, y, a="hazard", b="hazard_k", period=4.0, deep=0.5):
    X, Y, Z = m._grid()
    on = (X > x0) & (X < x1) & (Z > z0) & (Z < z1) & (Y > y) & (Y < y + deep)
    s = np.mod(X + Z, period) < period / 2
    m.fill(on & s, a, only_solid=True)
    m.fill(on & ~s, b, only_solid=True)


def dots(m, pts, mat, s=0.5):
    for x, y, z in pts:
        m.box(x, y, z, x + s, y + s, z + s, mat)


def panel(m, x0, x1, z0, z1, y, mat, foot=None, lip=None):
    """A plate half a voxel proud of a south face that stands at y."""
    m.box(x0, y - 0.5, z0, x1, y, z1, mat)
    if foot:
        m.box(x0, y - 0.5, z0, x1, y, z0 + 0.5, foot)
    if lip:
        m.box(x0, y - 0.5, z1 - 0.5, x1, y, z1, lip)


def screws(m, x0, x1, z0, z1, y, mat="steel"):
    dots(m, [(x, y, z) for x in (x0 + 0.5, x1 - 1) for z in (z0 + 0.5, z1 - 1)], mat)


def both(m):
    """The south half's work, on the north side too."""
    n = m.g[:, ::-1]
    half = m.sy // 2
    m.g[:, half:] = n[:, half:]
    return m


def across(a):
    """A piece along x, turned to run along y."""
    m = F.Model(a.sy * a.f, a.sx * a.f, a.sz * a.f)
    m.g = np.ascontiguousarray(a.g.transpose(1, 0, 2))
    m.soft = a.soft
    m.extra = dict(a.extra)
    return m


def leaves(m, blobs, seed=1, tones=("leaf2", "leaf1", "leaf3"), rag=0.5, zmin=0.0):
    """Leaf masses: ragged rims, clumps of one tone each, the light one on top."""
    X, Y, Z = m._grid()
    d = np.full(m.g.shape, 9.0)
    for c, r in blobs:
        d = np.minimum(d, np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2))
    a = F.noise3(m.g.shape, 2.6, abs(seed))
    b = F.noise3(m.g.shape, 3.4, abs(seed) + 1)
    on = (d < 1.08 - rag * a) & (m.g == 0) & (Z > zmin)
    m.fill(on, tones[0])
    m.fill(on & (b > 0.42), tones[1])
    up = on.copy()
    up[:, :, :-1] &= ~on[:, :, 1:]
    m.fill(up & (b > 0.5), tones[2])
    return on


def flowers(m, on, n, rnd, mats, r=0.55):
    """Blooms on the south and top side of what leaves() put down."""
    open_ = on.copy()
    open_[:, 1:, :] &= ~on[:, :-1, :]
    at = np.argwhere(open_)
    for _ in range(n if len(at) else 0):
        i, j, k = at[rnd.randrange(len(at))]
        m.dot((i + 0.5 - m.sx / 2) * m.f, (j + 0.5 - m.sy / 2) * m.f, (k + 0.5) * m.f, rnd.choice(mats), r)


def vine(m, x, y, z0, z1, rnd, tones=("leaf1", "leaf2", "leaf3"), bloom=None):
    """A stem trailing from z1 down to z0, leaves left and right in turn."""
    z, side = z1, 1
    while z > z0:
        w = 0.5 + 0.8 * (z - z0) / max(z1 - z0, 1)
        m.box(x - 0.25, y - 0.25, z - 1, x + 0.25, y + 0.25, z, "leaf2")
        m.dot(x + side * w, y - 0.3, z - 0.4, rnd.choice(tones), 0.45 + 0.35 * w)
        if bloom and rnd.random() < 0.12:
            m.dot(x + side * w, y - 0.8, z - 0.4, bloom, 0.45)
        x += rnd.choice((-0.5, 0, 0, 0.5))
        side = -side
        z -= 1.0


def rng(*k):
    return random.Random("/".join(map(str, k)))
