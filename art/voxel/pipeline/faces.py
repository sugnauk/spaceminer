"""Galaxy at Large: FACES. Everything on a person from the neck up, in one
plain style that goes with the armour: one smooth skull for everyone, so every
hairstyle, beard and mark fits every face; hair in separate tufts; clear
eyes, a strong brow; and few, bold marks.

    python3 art/voxel/pipeline/faces.py [names...] [--fast]

A face is stacked from parts (personal.gd FACE_LAYERS); each is a model
vx_chr_<part>_<key>, and PARTS below lists them all:
    skin (the bare head), neck (under a closed helmet), eyes, eyer (the right eye alone), lid, nose, mouth,
    ear, brow, beard, detail, paint, mark, jewel, extra, hair, helmet (hats)
vx_chr_head_<key> is a whole plain face in one model (crowds, shop dummies).

Measured in the armour's blocks (x forward, y left, z up; the skull is x, y
-4.5..4.5, z 28.5..39) on the grid of heads.py, two cells to a block. Skin and
hair are "orange" (the layer's own colour) and "orange2" (its shade). Every
layer carries the skull as an invisible stand-in (heads.py MASK).

Nose, mouth and marks are painted on: anything that sticks out of the face
throws a dark bar down to the chin. personal.gd keeps the names, and FACE_WAS
and HAIR_WAS say what became of the older options.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import heads as H  # noqa: E402
import suits as S  # noqa: E402

X, Y, Z = H.X / 2, H.Y / 2, H.Z / 2
AY = np.abs(Y)
put = H.put
SK, SH = "orange", "orange2"


def b(x0, x1, y0, y1, z0, z1):
    return (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)


def bb(x0, x1, y0, y1, z0, z1):
    return (X > x0) & (X < x1) & (AY > y0) & (AY < y1) & (Z > z0) & (Z < z1)


def rod(pts, r, r1=None):
    return H.rod([tuple(2 * c for c in p) for p in pts], r * 2, None if r1 is None else r1 * 2)


# ------------------------------------------------------------------ shapes


def rb(x0, x1, y0, y1, z0, z1, r):
    """A box with every edge and corner rounded."""
    q = [np.maximum(np.abs(c - (lo + hi) / 2) - (hi - lo) / 2 + r, 0) for c, lo, hi in ((X, x0, x1), (Y, y0, y1), (Z, z0, z1))]
    return np.sqrt(q[0] ** 2 + q[1] ** 2 + q[2] ** 2) < r + 0.1


def loft(rows, r, g=0.0, y=0.0):
    """A shape given by its outline at a few heights: rows of (z, front,
    back, half width), corners rounded by r. g shrinks it (locks); y moves
    its middle sideways."""
    rows = sorted(rows)
    zs = [q[0] for q in rows]
    f, k, w = (np.interp(Z, zs, [q[n] for q in rows]) for n in (1, 2, 3))
    f, k, w = f - g, k + g, w - g
    qx = np.maximum(np.abs(X - (f + k) / 2) - (f - k) / 2 + r, 0)
    qy = np.maximum(np.abs(Y - y) - w + r, 0)
    return (np.sqrt(qx ** 2 + qy ** 2) < r + 0.1) & (Z > zs[0]) & (Z < zs[-1] - g)


AROUND = np.where(Z > 39, Y, np.where(AY - 1 > np.abs(X), X, Y))      # along the hair, front to back and round the sides


def locks(rows, r=2.0, wide=2.2, along=None, depth=0.5, y=0.0):
    """A shape cut into broad locks, every other one set back a little."""
    along = AROUND if along is None else along
    odd = np.floor((along + 20) / wide) % 2 == 1
    return np.where(odd, loft(rows, r, depth, y), loft(rows, r, 0.0, y))


def tips(sel, z, wide=2.2, by=1.0, along=None):
    """Locks of two lengths."""
    along = AROUND if along is None else along
    return sel & (Z > z + by * (np.floor((along + 20) / wide) % 2))


def clumps(paths, r=1.25, end=0.5):
    """Hair in separate tufts: each a path of points, thick at the root and
    thin at the tip. Every third one is in shade, and the gaps between them
    show the close-cut hair beneath, so it never reads as one solid lump."""
    lit, dim = np.zeros(X.shape, bool), np.zeros(X.shape, bool)
    for i, pts in enumerate(paths):
        t = rod(pts, r, end)
        if i % 3 == 1:
            dim |= t
        else:
            lit |= t
    return [(dim, SH), (lit, SK)]


def under(line=36.8, z=31.5, front=0.6):
    """The hair close to the head, in shade, under the tufts."""
    return (rb(-5, 5, -5, 5, 29, 39.5, 1.6) & ~window(line, front) & (Z > z + (X > -3) * 1.5), SH)


def clear(parts, line=35.6, side=1.2):
    """Keep the face free: nothing below the line in front of the ears."""
    return [(q & ~((X > np.where(AY > 4.6, side + 1.4, side)) & (Z < line)), c) for q, c in parts]


def window(line=36.6, side=0.8, low=None, ear=True, slant=0.0):
    """Where the face shows: below the hairline, in front of the sideburns."""
    s = (X > np.where(Z < 33, side if low is None else low, side)) & (Z < line + slant * Y)
    if ear:
        s |= (AY > 4.4) & (X > -1.6) & (Z < 35)
    return s


CAP = rb(-5, 5, -5, 5, 30, 39.5, 1.6)


# -------------------------------------------------------------------- hair
# Each gives [(where, material)], painted in order.


def mane():
    """Pushed back off the forehead and down to the shoulders, loose ends."""
    back = loft([(27.4, -2.4, -6.2, 4.6), (32, -1, -5.8, 5), (37, 0, -5.4, 5)], 2)
    p = []
    for y, h, z1 in ((-3.8, 39.6, 26.8), (3.8, 39.8, 25.8), (0, 41, 25.2), (-1.9, 40.6, 24.6), (1.9, 40.8, 26.4)):
        p.append([(4.4, y * 0.95, 37.8), (2.6, y * 1.05, h), (-1.6, y * 1.1, h), (-5, y * 1.1, 37), (-5.7, y * 1.15, 32), (-6.4, y * 1.1, z1)])
    for sg, a, c in ((1, 26.6, 27.4), (-1, 28, 26)):
        p.append([(3.4, 4 * sg, 38), (0.6, 5 * sg, 36.8), (-1.8, 5.4 * sg, 33), (-2, 5.6 * sg, a)])
        p.append([(1.6, 4.4 * sg, 38.6), (-2.4, 5 * sg, 36.4), (-4.2, 5.2 * sg, 32), (-4.8, 5.4 * sg, c)])
    p.append([(4.6, 2.4, 37.8), (5.5, 3.6, 36.8), (5, 4.8, 34.8)])          # one that got loose
    return [(back & (X < 0), SH), under(z=30)] + clumps(p, 1.55, 1.0)


def bob():
    """Parted on one side, swept over and cut roughly at the jaw."""
    back = loft([(30, 0, -5.4, 4.9), (34, 1, -5.6, 5.1), (38, 1, -5.2, 5)], 2)
    p = []
    for x, z1, k in ((2.4, 31.2, 1.4), (-0.2, 29.2, 0.6), (-2.8, 28.6, -0.6)):
        p.append([(x, -1.8, 40), (x, 2, 40.6), (x * 1.05, 4.6, 38.2), (x + k * 0.2, 5.5, 34), (x + k, 5.6, z1)])
    for x, z1, k in ((1.6, 32.2, 1), (-1, 29.6, 0.6), (-3.4, 28.8, -0.4)):
        p.append([(x, -2.2, 39.8), (x, -4.2, 38.6), (x, -5.2, 35.6), (x + k, -5.4, z1)])
    for y, z1 in ((-2.9, 28.6), (0, 27.8), (2.9, 28.8)):
        p.append([(-1, y * 0.6, 40.2), (-4.4, y, 38.4), (-5.5, y * 1.1, 34), (-5.6, y * 1.1, z1)])
    p += [[(4, -1.8, 39.2), (5.3, 0.8, 38), (5.5, 3.2, 36.6), (4.4, 4.9, 34.4)], [(3.4, -2, 39.6), (4.9, 1.8, 39), (4.8, 4.2, 37.2), (3.4, 5.4, 33)],
          [(4.2, -2.2, 38.8), (5, -3.6, 37.2), (4, -4.9, 35.2)]]
    return [(back & ~((X > 0.6) & (Z < 36.8)), SH), under(z=31)] + clumps(p, 1.4, 1.0)


SHORT = [(30, 3, -5.2, 4.9), (34, 4.4, -5.6, 5.3), (37, 5.6, -5.6, 5.4), (39.3, 5.4, -5, 4.8), (40.4, 4.2, -3.8, 3.7)]


def short(rows=None, line=36.8, slant=0.0, wide=2.2, along=None):
    return (locks(rows or SHORT, 1.8, wide, along) | CAP) & ~window(line, 0.8, slant=slant) & (Z > 30 + (X > -3) * 1.5)


def buzz():
    """Clipped to the scalp, closer still at the sides, a line cut in."""
    s = rb(-4.8, 4.8, -4.8, 4.8, 31, 39.3, 1.6) & ~window(37.4 - 0.5 * (AY < 1), 0.4) & (Z > 32.5 + (X > -3) * 1.5)
    cut = (AY > 4.4) & (np.abs(Z - 36.3 - X * 0.25) < 0.3) & (X > -2.5)
    return [(s & ~cut, SH), (s & (Z > 38.7) & (np.maximum(np.abs(X), AY) < 3.9), SK)]


def crew():
    """High and tight: skin at the sides, a stiff brush on top."""
    side = rb(-4.7, 4.7, -4.7, 4.7, 31, 39.3, 1.6) & ~window(37.6, 0.2) & (Z > 35.6)
    p = [[(x, y, 38.6), (x + 0.5, y * 1.04, 40.4 + 0.22 * x + (0.3 if (i + j) % 2 else 0))] for i, x in enumerate((-3.6, -1.6, 0.4, 2.4, 4)) for j, y in enumerate((-2.9, -1, 1, 2.9))]
    return [(side, SH)] + clumps(p, 1.15, 0.85)


def swept():
    """Combed back in heavy locks, longer at the neck."""
    p = []
    for y, h, z1 in ((-3.6, 39.2, 31.4), (3.6, 39.2, 30.8), (-1.8, 40.4, 30), (1.8, 40.4, 30.4), (0, 40.9, 29.4)):
        p.append([(4.3, y * 0.95, 37.8), (3.4, y, h), (-1.4, y * 1.05, h - 0.2), (-4.6, y * 1.05, 37), (-5.2, y, 33), (-5.8, y, z1)])
    for sg in (1, -1):
        p.append([(2.6, 4.2 * sg, 37.4), (-0.8, 4.8 * sg, 36.4), (-3.8, 4.7 * sg, 33.8), (-4.8, 4.2 * sg, 31)])
    return [under(z=30.5)] + clumps(p, 1.45, 1.0)


def parted():
    s = short([(30, 3, -5.2, 4.9), (34, 4.4, -5.6, 5.4), (37, 5.7, -5.6, 5.6), (39.2, 5.6, -5, 5.2), (40.6, 4.6, -3.8, 4)], 37.0, 0.25, along=X)
    return [(s & ~((np.abs(Y + 2.6) < 0.4) & (Z > 38.6)), SK), (CAP & (np.abs(Y + 2.6) < 0.4) & (Z > 38.6), SH)]


def shag():
    """Never combed: tufts every way, some of it in the eyes."""
    back = loft([(29.4, 0, -5.6, 4.9), (34, 1, -5.6, 5.1), (38, 1, -5.2, 5)], 2)
    p = [[(1, 0.5, 39.6), (3.8, 2, 40), (5.4, 2.8, 38), (5.2, 3.4, 35.8)], [(1, 0, 40), (4, -0.2, 40.2), (5.6, 0.2, 38.2), (5.4, 0.9, 36.4)], [(1, -1, 39.8), (3.8, -2.4, 39.6), (5.4, -2.8, 37.8), (5, -3.8, 35.4)]]
    for sg, d in ((1, 0), (-1, 0.8)):
        p += [[(1.4, 2 * sg, 40), (1.8, 4.6 * sg, 38.4), (1.4, 5.3 * sg, 35), (2, 5.7 * sg, 32.4 - d)], [(-2, 2 * sg, 40.4), (-2.2, 4.8 * sg, 38), (-3, 5.4 * sg, 33.6), (-3.2, 6.4 * sg, 29 + d)]]
    for y, z1, k in ((-2.9, 28, -0.6), (0, 27, 0.3), (2.9, 27.8, 0.6)):
        p.append([(-1, y * 0.6, 40.6), (-4.6, y, 38.4), (-5.6, y * 1.1, 33.4), (-6.8, y * 1.1 + k, z1)])
    p += [[(0, 1, 40), (-1.6, 2.6, 41.4), (-3.6, 3.2, 41)], [(1, -1, 40), (0.2, -2.4, 41.4), (-1.4, -3.6, 41)]]
    return [(back & ~((X > 0) & (Z < 36.8)), SH), under(z=30)] + clumps(p, 1.6, 0.9)


def mohawk():
    sides = rb(-4.8, 4.8, -4.8, 4.8, 32, 39.3, 1.6) & ~window(37.2, 0.4) & (Z > 32 + (X > -3) * 1.5)
    ridge = np.zeros(X.shape, bool)
    for i, (x, z, h) in enumerate(((4.6, 37.2, 4.6), (2.6, 38.8, 5), (0.2, 39, 5.2), (-2.2, 38.6, 5), (-4.4, 37, 4.6), (-5.6, 34.4, 3.6), (-5.8, 31.6, 2.8))):
        a = np.radians((62, 78, 92, 110, 135, 165, 185)[i])
        ridge |= rod([(x, 0, z), (x + np.cos(a) * h, 0, z + np.sin(a) * h)], 1.7, 1.1) & (AY < 1.4)
    return [(sides, SH), (ridge, SK)]


def ponytail():
    s = short([(29.6, 1.4, -5.4, 4.7), (34, 3.6, -5.6, 5.2), (37, 5.4, -5.6, 5.3), (39.2, 5.4, -5.2, 4.8), (40.4, 4.2, -4.4, 3.8)], 37, along=Y)
    tail = np.zeros(X.shape, bool)
    for y, z1 in ((-1.3, 26.5), (0, 24.8), (1.3, 26)):
        tail |= rod([(-4.4, y * 0.4, 40.4), (-7, y * 0.7, 42.4), (-9.2, y, 40.4), (-9.6, y * 1.2, 36), (-8.8, y * 1.1, 31), (-8.2, y * 0.7, z1)], 1.5, 0.7)
    strands = bb(3, 5.3, 4.2, 5.3, 30.6, 37)
    return [(s | strands, SK), (tail, SK), (rb(-6.6, -4, -1.7, 1.7, 39.6, 42.4, 0.8), "gold")]


def topknot():
    crown = locks([(36.4, 5.2, -5.6, 4.6), (38.8, 5.3, -5.2, 4.6), (40.2, 4, -4.4, 3.6)], 1.6, 1.9, Y)
    knot = rb(-4.6, -0.4, -2.1, 2.1, 40.6, 44.4, 1.6)
    return [(rb(-4.8, 4.8, -4.8, 4.8, 32, 39.3, 1.6) & ~window(37.2, 0.4) & (Z > 32 + (X > -3) * 1.5), SH), (crown & ~window(37.4, 0.8), SK), (knot, SK),
            (rb(-4, -1, -1.6, 1.6, 40, 41.2, 0.4), "war_red")]


def raider():
    """Shaved sides, one heavy plait down the back."""
    crown = locks([(36.6, 5.4, -5.8, 3.2), (39, 5.6, -5.6, 3.2), (40.8, 5, -4.6, 2.8), (41.6, 3.4, -3, 2)], 1.4, 1.9, Y)
    p = [(rb(-4.8, 4.8, -4.8, 4.8, 32, 39.3, 1.6) & ~window(37.2, 0.4) & (Z > 32 + (X > -3) * 1.5), SH), (crown & ~window(37.4, 0.8), SK)]
    for i in range(6):
        y = 0.5 if i % 2 else -0.5
        p.append((rb(-8 - (i > 0), -5, y - 1.6, y + 1.6, 34.6 - i * 2.2, 37.4 - i * 2.2, 1.1), SK))
    return p + [(rb(-8.6, -5.4, -1.3, 1.3, 23, 24.4, 0.4), "gold"), (rb(-8.2, -6, -0.9, 0.9, 20.8, 23.2, 0.7), SK)]


def bun():
    s = short([(30, 1.4, -5.2, 4.6), (34, 3.6, -5.5, 5.1), (37, 5.4, -5.5, 5.2), (39.2, 5.3, -5, 4.7), (40.3, 4.1, -3.8, 3.6)], 37, along=Y)
    return [(s, SK), (rb(-9, -4.6, -2.4, 2.4, 34.6, 39.6, 2), SK), (rb(-5.8, -4.8, -1.8, 1.8, 35.2, 39, 0.4), "war_red")]


def afro():
    q = np.sqrt((X / 7.4) ** 2 + (Y / 7.6) ** 2 + ((Z - 37) / 7.2) ** 2)
    n = (np.floor(X / 2.0) + np.floor(Y / 2.0) + np.floor(Z / 2.0)) % 2
    return [((q < 1 - 0.05 * n) & ~((X > 1.6) & (Z < 36.6) & (AY < 5.4)) & ~((X > 1.6 + (Z - 30) * 0.2) & (Z < 36.6)) & (Z > 29.5), SK)]


def dreads():
    s = short([(33, 3, -5.4, 5), (36.6, 5.2, -5.6, 5.4), (39, 5.5, -5.1, 5), (40.6, 4.4, -3.8, 4)], 37, along=Y, wide=1.9)
    p = [(s, SK)]
    for i, (x, y, z1) in enumerate(((-0.6, 5.2, 27.6), (-2.8, 5.4, 25.4), (-5, 4.6, 26.6), (-5.8, 2.4, 24.6), (-6, 0, 26), (-5.8, -2.4, 24.8), (-5, -4.6, 26.4), (-2.8, -5.4, 25), (-0.6, -5.2, 27.4))):
        p.append((rod([(x * 0.9, y * 0.95, 37), (x, y * 1.06, 33), (x * 1.08, y * 1.04, z1)], 1.0, 0.85), SK if i % 2 else SH))
        if i % 3 == 1:
            p.append((rod([(x * 1.06, y * 1.05, z1 + 2.2), (x * 1.07, y * 1.05, z1 + 1.4)], 1.15), "gold"))
    return p


def pigtails():
    """Parted down the middle, a thick bunch tied up on each side."""
    p, ties = [], []
    for sg in (1, -1):
        for x0 in (3.4, 1, -1.6, -3.8):
            p.append([(x0, 0.9 * sg, 39.4), (x0 * 0.9, 3 * sg, 39.6), (x0 * 0.55 - 0.6, 4.6 * sg, 37.8), (-1.4, 5.2 * sg, 36.6)])
        p.append([(4.2, 1.2 * sg, 38.6), (5, 3 * sg, 37.4), (4, 4.6 * sg, 35.6), (2.6, 5.1 * sg, 33.4)])                 # the fringe
        ties.append((rb(-2.8, -0.4, *sorted((5 * sg, 6.6 * sg)), 35.8, 38.2, 0.6), "teal"))
        for dx, dy, z1 in ((1.1, 0, 29.4), (-1.1, 0.2, 28.4), (0, 1.1, 27.2)):
            p.append([(-1.6 + dx * 0.3, 6.4 * sg, 37.2), (-1.6 + dx, (8 + dy) * sg, 37), (-1.6 + dx * 1.3, (8.6 + dy) * sg, 33.4), (-1.6 + dx * 0.8, (8 + dy * 0.6) * sg, z1)])
    return [under(36.8, 31.5)] + clumps(p, 1.35, 0.75) + ties


def undercut():
    """Everything swept over to the left, the other side shaved."""
    shaved = rb(-4.8, 4.8, -4.8, 4.8, 32, 39.3, 1.6) & ~window(37.2, 0.4) & (Z > 32 + (X > -3) * 1.5)
    top = locks([(28.6, 1.6, -4.6, 5), (32, 3.6, -5.6, 6.2), (36, 5.8, -5.8, 6), (38.8, 5.9, -5.4, 5.4), (40.6, 5, -4.2, 4.2), (41.6, 3.4, -2.4, 2.4)], 2.0, 2.2, X)
    top &= (Y > -2.6) & ~((X > np.where(Y > 4.4, 2.6, 0)) & (Z < 36.8 - 0.5 * Y))
    return [(shaved, SH), (tips(top, 28.6, 2.2, 1.2, X), SK)]


def pompadour():
    """Close sides, the top rolled up and back off the forehead."""
    p = []
    for y, h in ((-3, 41.4), (-1, 42.4), (1, 42.6), (3, 41.6)):
        p.append([(4, y, 37.8), (5.6, y * 1.02, 39.8), (4.2, y * 1.02, h), (0.8, y, h - 0.8), (-2.8, y, 39.8), (-4.9, y, 36.8), (-5, y, 33.6)])
    return [(SHAVED, SH)] + clumps(p, 1.3, 0.95)


def straight():
    """Long, straight and level, a blunt fringe."""
    s = locks([(21.5, -2.6, -7.6, 5.4), (28, 1.6, -7.2, 5.9), (33, 3.6, -6.4, 5.9), (36.6, 5.8, -5.9, 5.6), (39, 5.6, -5, 4.9), (40.4, 4.4, -3.6, 3.7)], 2.0, 2.4)
    s = (s | CAP) & ~((X > np.where(AY > 4.4, 2.8, 0)) & (Z < 35.8))
    return [(s & ((X < -1.4) | (Z > 27.5)), SK)]


def pixie():
    """Short and choppy, brushed forward over one brow."""
    p = [[(-1.6, y0, 40), (1.6, y0 * 1.1, 40.4), (4.4, y0 + 0.7, 39), (5.3, y0 + 1.3, z1)] for y0, z1 in ((-3.2, 36.8), (-1.5, 36.4), (0.2, 36), (1.9, 35.4))]
    for sg in (1, -1):
        p += [[(1, 2.8 * sg, 39.8), (1.4, 4.7 * sg, 37.4), (1.8, 4.9 * sg, 34)], [(-2, 2.8 * sg, 39.8), (-2.6, 4.7 * sg, 37), (-3, 4.8 * sg, 33.6)]]
    p += [[(-2, y, 40), (-4.6, y * 1.1, 37.6), (-4.9, y * 1.1, z1)] for y, z1 in ((-2.4, 32.4), (0, 31.8), (2.4, 32.4))]
    return [under(z=31.5)] + clumps(p, 1.35, 0.9)


def curls():
    s = np.zeros(X.shape, bool)
    for k, (x, y, z) in enumerate([(a * 2.6, c * 2.6, 39.6 - 0.5 * (abs(a) + abs(c))) for a in (-1, 0, 1, 2) for c in (-1.6, -0.55, 0.55, 1.6)]
                                  + [(-5, c * 2.5, z) for z in (31.5, 34.2, 36.9) for c in (-1.5, -0.5, 0.5, 1.5)]
                                  + [(x, 5 * sg, z) for sg in (1, -1) for x, z in ((-3.4, 32.6), (-3.2, 35.4), (-0.6, 36.6), (1.8, 37))]):
        s |= np.sqrt((X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2) < 1.9 + 0.2 * (k % 2)
    return [((s | CAP) & ~window(37, 0.8), SK)]


def fringe_ring():
    """Bald on top, a ring left round the back."""
    s = locks([(29.6, 0.6, -5.8, 5), (33, 1, -6, 5.6), (36, 0.6, -5.8, 5.6)], 1.8, 2.0)
    return [(s & ~window(40, 0.4), SK)]


SHAVED = rb(-4.8, 4.8, -4.8, 4.8, 32, 39.3, 1.6) & ~window(37.2, 0.4) & (Z > 32 + (X > -3) * 1.5)


def flat_top():
    """Straight up and level, the sides cut close."""
    top = np.maximum(np.abs(X - 0.2), AY) < np.interp(Z, (36.5, 43), (4.9, 5.5))
    n = np.floor((AROUND + 20) / 1.8) % 2
    return [(SHAVED, SH), (top & (np.hypot(X, Y) < 6.7) & (Z > 37) & (Z < 43.4 - 0.4 * n), SK)]


def spikes():
    """Short and rough, pushed up at the front."""
    p = []
    for i, (x, h) in enumerate(((4, 1.5), (2, 1.6), (-0.2, 1.3), (-2.4, 1), (-4, 0.7))):
        for j, y in enumerate((-3, -1, 1, 3) if i % 2 == 0 else (-2.4, 0, 2.4)):
            d = 0.5 if (i + j) % 2 else -0.2
            p.append([(x * 0.95, y, 38.2), (x + 0.4, y * 1.1, 39.8), (x + 1.3 - i * 0.5, y * 1.2 + d, 39.4 + h + d)])
    return [(SHAVED, SH)] + clumps(p, 1.3, 0.75)


def faux():
    """A short, rough strip down the middle, the sides cut close."""
    p = []
    for i, (x, z, a) in enumerate(((4.4, 37.6, 60), (3, 38.8, 72), (1.4, 39.2, 84), (-0.4, 39.2, 98), (-2.2, 38.8, 112), (-3.8, 37.8, 132), (-4.6, 36, 158), (-4.8, 34, 172))):
        a, h = np.radians(a), 2.2 if i < 5 else 1.5
        for y in ((-0.9, 0.9) if i % 2 else (-1.4, 0, 1.4)):
            p.append([(x, y, z), (x + np.cos(a) * h, y * 1.1, z + np.sin(a) * h)])
    return [(SHAVED, SH)] + clumps(p, 0.95, 0.6)


def rows():
    """Cornrows: tight plaits front to back with the scalp between them,
    tied at the neck."""
    p = []
    for i, y in enumerate((-3.5, -2.1, -0.7, 0.7, 2.1, 3.5)):
        path = [(4.2, y, 37.4), (3.4, y, 38.9), (0, y, 39.3), (-3.4, y, 38.9), (-4.6, y, 37.2), (-4.8, y * 0.95, 33), (-5.2, y * 0.8, 30)]
        p.append((rod(path, 0.55), SK))
        if i in (0, 2, 3, 5):
            z1 = (27.6, 0, 26.4, 27, 0, 26.8)[i]
            p += [(rod([(-5.2, y * 0.8, 30), (-5.6, y * 0.8, z1)], 0.7), SK), (rod([(-5.6, y * 0.8, z1 + 0.5), (-5.6, y * 0.8, z1)], 0.85), "gold")]
    for sg in (1, -1):
        for x, z in ((2.4, 37.2), (1.4, 35.6)):
            p.append((rod([(x, 4.6 * sg, z), (-1.6, 4.75 * sg, z - 0.6), (-4.2, 4.5 * sg, z - 2.4)], 0.6), SK))
    return p


def bowl():
    s = locks([(33.6, 5.4, -5.8, 5.8), (36, 5.9, -6, 5.9), (38.8, 5.7, -5.4, 5.3), (40.4, 4.4, -4, 4), (41.2, 2.8, -2.4, 2.6)], 2.4, 1.7)
    return [((s | (CAP & (Z > 33.6))) & ~((X > 0) & (Z < 35.8) & (AY < 5)) & ~((AY > 4.4) & (np.abs(X) < 1.2) & (Z < 34.6)), SK)]


def mullet():
    p = short([(30, 1, -5.6, 4.7), (34, 3.8, -5.8, 5.2), (37, 5.6, -5.6, 5.3), (39.4, 5.6, -5, 4.7), (40.8, 4.4, -3.6, 3.4)], 37, along=Y)
    tail = locks([(23.5, -4.8, -7.8, 3.4), (27, -3, -7.6, 4.8), (31, -1.6, -6.8, 5.3), (34, -1, -5.8, 5.2)], 1.4, 1.7, Y)
    return [(tips(tail, 23.5, 1.7, 1.4, Y) | p, SK)]


def captain():
    """Combed back and tied low with a ribbon."""
    s = swept()[0][0]
    tail = rod([(-5.6, 0, 30.6), (-7.6, 0, 28.6), (-8, 0, 24), (-7.6, 0, 20.6)], 1.9, 0.8)
    knot = rb(-7.6, -5.2, -2.6, 2.6, 29.2, 31.4, 0.5)
    return [(s, SK), (tail, SK), (knot, "war_red"), (rod([(-7, 1.6, 30), (-8.4, 2.6, 26.6)], 0.6) | rod([(-7, -1.6, 30), (-8.4, -2.8, 27.4)], 0.6), "war_red2")]


def space_buns():
    p = [(short([(30, 1.4, -5.2, 4.7), (34, 3.8, -5.5, 5.2), (37, 5.6, -5.5, 5.4), (39.2, 5.4, -5, 4.8), (40.4, 4.2, -3.8, 3.7)], 36.4, along=Y) & ~((AY < 0.35) & (Z > 38)), SK)]
    for sg in (1, -1):
        y0, y1 = sorted((2.2 * sg, 6.6 * sg))
        p += [(rb(-3, 1.4, y0, y1, 39.6, 44, 1.8), SK), (rb(-2.6, 1, *sorted((2.4 * sg, 6 * sg)), 39.2, 40.4, 0.4), "teal")]
    return p


def braids():
    """Two plaits brought forward over the shoulders."""
    p = [(short([(30, 1.4, -5.2, 4.7), (34, 3.8, -5.5, 5.2), (37, 5.6, -5.5, 5.4), (39.2, 5.4, -5, 4.8), (40.4, 4.2, -3.8, 3.7)], 36.6, along=Y) & ~((AY < 0.35) & (Z > 38)), SK)]
    for sg in (1, -1):
        for i in range(6):
            x, y = 1.2 + i * 1.05, 5.2 + (0.35 if i % 2 else -0.35)
            p.append((rb(x - 1.4, x + 1.4, *sorted(((y - 1.3) * sg, (y + 1.3) * sg)), 31 - i * 1.9, 33.6 - i * 1.9, 0.9), SK))
        p.append((rb(6, 8.4, *sorted((4 * sg, 6.4 * sg)), 19.6, 20.8, 0.4), "gold"))
    return p


def side_plait():
    """One thick plait over the left shoulder."""
    s = short([(30, 1.6, -5.4, 4.8), (34, 4, -5.7, 5.4), (37, 5.7, -5.7, 5.6), (39.2, 5.6, -5, 5), (40.6, 4.4, -3.8, 3.8)], 36.6, -0.25, along=X)
    p = [(s, SK), (rod([(-4.6, 1, 30.6), (-3, 4.6, 30.4), (0, 6, 30)], 1.6), SK)]
    for i in range(6):
        x, y = 1.6 + i * 1.0, 5.8 + (0.4 if i % 2 else -0.4)
        p.append((rb(x - 1.6, x + 1.6, y - 1.6, y + 1.6, 28.4 - i * 1.9, 31.2 - i * 1.9, 1.0), SK))
    return p + [(rb(5.8, 8, 4.6, 7, 17.4, 18.6, 0.4), "teal")]


HAIR = {"buzz": buzz, "crop": crew, "fade": flat_top, "slick": swept, "side": parted, "undercut": undercut, "pomp": pompadour, "spikes": spikes, "fauxhawk": faux,
        "mohawk": mohawk, "topknot": topknot, "viking": raider, "cornrows": rows, "curls": curls, "afro": afro, "dreads": dreads, "bob": bob, "pixie": pixie, "shag": shag,
        "bowl": bowl, "long": mane, "hime": straight, "pony": ponytail, "captain": captain, "mullet": mullet, "bun": bun, "spacebuns": space_buns, "pigtails": pigtails,
        "braids": braids, "sidebraid": side_plait, "tonsure": fringe_ring}


# ------------------------------------------------------------------ beards

MOUTH = b(4, 7, -1.3, 1.3, 30, 30.7)
BURNS = bb(0.2, 1.4, 4, 5, 31, 34)


def _beard(st):
    if st == "full":
        s = locks([(24.8, 5.6, 2.5, 1.6), (26.5, 6, 1, 3.2), (29, 5.9, 0.4, 4.9), (31.4, 5.6, 0.2, 5.0)], 1.2, 1.8, Y + 0.9)
        return [(s & ~MOUTH | BURNS, SK)]
    if st == "long":
        s = locks([(19.5, 6.6, 4, 1), (22, 7, 3, 2.2), (26, 6.6, 1, 3.6), (29, 6, 0.4, 5), (31.4, 5.6, 0.2, 5.0)], 1.2, 1.8, Y + 0.9)
        return [(s & ~MOUTH | BURNS, SK)]
    if st == "short":
        s = loft([(27.8, 5, 1.5, 3.4), (29, 5.4, 0.4, 4.6), (31.4, 5.3, 0.2, 4.9)], 1.4)
        return [(s & ~MOUTH | BURNS, SK)]
    if st == "stubble":
        return [((loft([(28.4, 4.8, 1.5, 3.8), (31.2, 4.8, 0.2, 4.8)], 1.4) & ~MOUTH) | BURNS & (AY < 4.8), SH)]
    if st == "goatee":
        return [(rb(3.6, 6, -1.8, 1.8, 25.6, 30, 0.9) & ~MOUTH | b(4, 5.4, -1.9, 1.9, 30.7, 31.5), SK)]
    if st == "tash":
        s = rod([(4.7, 0, 31.3), (4.8, 1.4, 31.1), (4.7, 2.6, 30.6)], 0.62, 0.35)
        return [(s | s[:, ::-1], SK)]
    if st == "chops":
        s = locks([(27.8, 5, 0.6, 5), (30, 5.6, 0.2, 5.5), (32, 5, 0.2, 5.5), (35, 1.6, 0.2, 5.3)], 1.2, 1.8, X)
        return [(s & (AY > 2) & ~((X > 1.6) & (Z > 32)), SK), (b(4, 5.8, -3, 3, 30.7, 31.8), SK)]
    if st == "forked":
        s = locks([(27, 6, 1, 3.4), (29, 5.9, 0.4, 4.9), (31.4, 5.6, 0.2, 5.0)], 1.2, 1.8, Y + 0.9) & ~MOUTH | BURNS
        p = [(s, SK)]
        for sg in (1, -1):
            y0, y1 = sorted((0.4 * sg, 2.8 * sg))
            p += [(rb(3.8, 6.4, y0, y1, 22.6, 28, 0.8), SK), (rb(3.6, 6.6, *sorted((0.3 * sg, 2.9 * sg)), 24.4, 25.6, 0.3), "gold")]
        return p
    return []


BEARDS = ("stubble", "tash", "goatee", "chops", "short", "full", "long", "forked")


# ------------------------------------------------------------------- faces

SHAPES = ("round", "slim", "broad")


def bone(k="round"):
    s = rb(-4.5, 4.5, -4.5, 4.5, 28.5, 39, 1.6)
    if k == "slim":                                     # the jaw narrows to a chin
        s &= (AY < np.interp(Z, (28.5, 31.5), (2.6, 4.5))) & (X > np.interp(Z, (28.5, 31.5), (-2, -4.5)))
    elif k == "broad":                                  # a jaw like a shovel
        s |= rb(-3.4, 4.5, -4.9, 4.9, 28, 32, 1.0)
    # the jaw climbs from the chin to the ear and the skull stops above the
    # nape, so a neck shows from the side and behind
    return s & (Z > np.interp(X, (-4.5, -0.6, 2.6), (32.2, 31.4, 28)))


BONE = {k: bone(k) for k in SHAPES}
NECK = rb(-3.2, 1.8, -2.7, 2.7, 25, 33, 1.2) | rb(-3.8, 2.3, -3.6, 3.6, 25, 27.8, 0.8)       # wider where it meets the shoulders
EARS = rb(-1, 1, -5.5, 5.5, 32, 34.5, 0.7)
FLAT = BONE["round"] & (X > 4)                          # what can be painted


def layer(parts, only=None):
    """A model of [(where, material)], over the skull's stand-in."""
    m = H.model()
    for sel, mat in parts:
        put(m, sel if only is None else sel & only, mat)
    return m


def masked(m, behind=None):
    m.g[((BONE["round"] | EARS if behind is None else behind) | H.trunk()) & (m.g == 0)] = H.MASK
    return m


def paint_on(parts):
    return masked(layer(parts, FLAT))


def skin(k):
    return layer([(NECK, SK), (NECK & (Z > 29.4), SH), (BONE[k], SK)])       # in the skull's shade higher up


def neck(_k):
    """What shows below a closed helmet."""
    return layer([(NECK & (Z < 31), SK)])


def head(k):
    m = skin(k)
    for p in (ear("round"), eyes("dark"), nose_part("straight"), mouth("level")):
        q = (p.g != 0) & (p.g != H.MASK)
        m.g[q] = p.g[q]
    put(m, bb(4, 5.2, 0.8, 3.8, 35.4, 36.2), "dark")
    return m


# (iris, the light in it)
EYES = {k: v for k, v in H.EYES.items()}


def eyes(k):
    p = [(bb(4, 5, 1.2, 3.5, 32.6, 34.6), "white")]
    c = EYES[k]
    for n, sg in enumerate((1, -1)):
        lo, hi = sorted((1.2 * sg, 2.5 * sg))
        dark, lit = c[2:] if n and len(c) > 2 else c[:2]
        p.append((b(4, 5, lo, hi, 32.6, 34.6), "dark" if k == "dark" else dark))
        if k != "dark":
            p.append((b(4, 5, lo, hi, 32.6, 33.2), lit))
            p.append((b(4, 5, *sorted((1.4 * sg, 2.1 * sg)), 33.2, 34.1), "umbra_black"))
    return paint_on(p)


def eye_right(k):
    m = eyes(k)
    m.g[(Y > 0) & (m.g != 0)] = H.MASK
    return m


LIDS = {
    "open": [],
    "lashes": [(bb(4, 5, 1, 4, 34.5, 35.1), "dark")],
    "narrow": [(bb(4, 5, 1, 3.7, 34, 35), SK), (bb(4, 5, 1.2, 3.5, 33.8, 34.2), SH)],
    "wink": [(b(4, 5, -3.7, -1, 32.4, 34.8), SK), (b(4, 5, -3.6, -1.1, 33.2, 33.7), SH)],
}
NOSES = {
    "straight": [(b(4, 5, -0.9, 0.9, 31.7, 32.6), SH)],
    "button": [(b(4, 5, -0.5, 0.5, 31.9, 32.6), SH)],
    "broad": [(b(4, 5, -1.3, 1.3, 31.6, 32.4), SH), (b(4, 5, -0.6, 0.6, 32.3, 33), SH)],
}
MOUTHS = {
    "level": [(b(4, 5, -1.4, 1.4, 30, 30.5), SH)],
    "smile": [(b(4, 5, -1.4, 1.4, 29.7, 30.2), SH), (bb(4, 5, 1.2, 1.9, 30.2, 30.7), SH)],
    "smirk": [(b(4, 5, -1.6, 1.2, 30, 30.5), SH), (b(4, 5, 1, 1.8, 30.4, 31), SH)],
    "frown": [(b(4, 5, -1.3, 1.3, 30.2, 30.7), SH), (bb(4, 5, 1.2, 1.9, 29.7, 30.2), SH)],
    "grin": [(b(4, 5, -1.9, 1.9, 29.4, 30.8), "dark"), (b(4, 5, -1.6, 1.6, 29.9, 30.6), "white")],
    "goldtooth": [(b(4, 5, -1.9, 1.9, 29.4, 30.8), "dark"), (b(4, 5, -1.6, 1.6, 29.9, 30.6), "white"), (b(4, 5, 0.5, 1.1, 29.9, 30.6), "gold")],
}
BROWS = {
    "straight": [(bb(4, 5.2, 1, 3.8, 35.6, 36.2), SK)],
    "heavy": [(bb(4, 5.4, 0.8, 3.9, 35.2, 36.2), SK)],
    "stern": [(bb(4, 5.4, 0.8, 3.9, 35, 36) & (Z - 35.1 > (AY - 2) * 0.35) & (Z - 35.1 < (AY - 2) * 0.35 + 0.9) | bb(4, 5.4, 0.8, 2, 34.8, 35.6), SK)],
    "slit": [(bb(4, 5.4, 0.8, 3.9, 35.2, 36.2) & ~((Y > 2.1) & (Y < 2.8)), SK)],
}
DETAILS = {
    "lines": [(bb(4, 5, 2.4, 3, 30.4, 31.8), SH), (b(4, 5, -2, 2, 37.2, 37.6), SH), (bb(4, 5, 1.2, 3.5, 32, 32.4), SH)],
    "tired": [(bb(4, 5, 1.2, 3.5, 31.9, 32.6), SH)],
    "hollow": [(bb(4, 5, 2.8, 4.4, 30, 31.4) & (Z < 32.6 - (AY - 2.8)), SH)],
}
PAINTS = {
    "liner": [(bb(4, 5, 1, 4.2, 34.5, 34.9), "dark"), (bb(4, 5, 3.4, 4.2, 33.8, 34.6), "dark")],
    "azure": [(bb(4, 5, 1, 4, 34.5, 35.4), "blue2")],
    "violet": [(bb(4, 5, 1, 4, 34.5, 35.4), "umbra_violet")],
    "gilt": [(bb(4, 5, 1, 4, 34.5, 35.4), "gold2")],
    "redlip": [(b(4, 5, -1.1, 1.1, 29.9, 30.7), "war_red2")],
    "blacklip": [(b(4, 5, -1.1, 1.1, 29.9, 30.7), "umbra_black")],
}
MARKS = {
    "scar": [(b(4, 5, 2.1, 2.8, 30.6, 38), "wood_warm2")],
    "claw": [(b(4, 5, -4.4, 4.4, 30, 37.6) & (np.abs(Y + k + (Z - 34) * 0.35) < 0.3), "war_red2") for k in (0.4, 1.9, 3.4)],
    "freckles": [(bb(4, 5, y - 0.25, y + 0.25, z - 0.25, z + 0.25), "wood_warm2") for y, z in ((1.6, 31.7), (2.6, 32), (3.4, 31.4), (2.3, 31))],
    "warpaint": [(b(4, 5, y - 0.3, y + 0.3, 29.5, 38), "blue") for y in (1.2, 2.3, 3.4)],
    "stripes": [(b(4, 5, -4.5, 4.5, 31.3, 32.1), "teal")],
    "tattoo": [(b(4, 5, -4, -3.4, 29.8, 35.4), "teal2"), (b(4, 5, -4, -1, 31.4, 32), "teal2")],
    "star": [(b(4, 5, -0.5, 0.5, 35.8, 37.6), "war_red"), (b(4, 5, -1, 1, 36.4, 37), "war_red")],
    "kohl": [(bb(4, 5, 1.2, 3.6, 31.4, 32.3), "umbra_black")],
    "raccoon": [(b(3.4, 5, -4.6, 4.6, 32.2, 35), "dark")],
    "halfred": [(b(3, 5, -4.6, 0, 28, 39), "war_red2")],
    "circuit": [(b(4, 5, 3, 3.4, 29.6, 32.2), "cyan_dim"), (b(4, 5, 1.6, 3.4, 31.2, 31.6), "cyan_dim"), (b(4, 5, 1.4, 2, 30.8, 32), "cyan_dim"), (b(4, 5, 3, 4.4, 36.4, 36.8), "cyan_dim")],
}


def lid(k):
    return paint_on(LIDS[k])


def nose_part(k):
    return paint_on(NOSES[k])


def mouth(k):
    return paint_on(MOUTHS[k])


def brow(k):
    return masked(layer(BROWS[k]))


def skin_detail(k):
    return paint_on(DETAILS[k])


def paint(k):
    return paint_on(PAINTS[k])


def mark(k):
    if k == "plate":                                    # a steel plate over the right of the crown
        q = rb(-4.7, 4.7, -4.7, 4.7, 28.5, 39.2, 1.6) & (Y < -0.8) & (Z > 35.8)
        return masked(layer([(q, "steel2"), (q & (Y > -1.3), "gunmetal2"), (q & (Z < 36.3), "gunmetal2")]))
    if k == "cyborg":                                   # the right half rebuilt: plates, a lens, a hinged jaw, cables
        q = rb(-4.8, 4.8, -4.8, 4.8, 28.4, 39.3, 1.6) & (Y < -0.3) & (Z > 28.6)
        eye = np.hypot(Y + 2.4, Z - 33.6)
        p = [(q, "steel2"), (q & (Y > -0.8), "gunmetal2"), (q & (Z > 36.2) & (Z < 36.7), "gunmetal2"), (q & (Z < 31.4) & (Z > 30.9), "gunmetal2"),
             (q & (Z < 30.9), "gunmetal"), (q & (X > 4) & (Z < 30.9) & (np.floor(Y * 2 + 40) % 2 == 0) & (Z > 29.4), "umbra_black2"),
             (q & (np.abs(X - 0.4) < 0.3) & (Z > 34), "gunmetal2"), (q & (np.abs(X + 2.4) < 0.3) & (Z < 36.2), "gunmetal2"),
             (rb(4, 5.4, -4.6, -0.6, 35, 36.1, 0.3), "gunmetal2"),
             (b(4, 5.1, -4.4, -0.4, 31.6, 35.4) & (eye < 2), "umbra_black"), (b(4, 5.2, -5, 0, 31, 36) & (eye < 1.1), "neon_red2"),
             ((np.hypot(X - 0.2, Z - 33.4) < 1.9) & (Y < -4) & (Y > -5.7), "gunmetal2"), ((np.hypot(X - 0.2, Z - 33.4) < 1.0) & (Y < -5) & (Y > -6), "war_red")]
        for d in (0, 1.3):
            p.append((rod([(-1.4, -5.1, 34.4 - d), (-4.4, -4.8 + d * 0.5, 34 - d), (-5.4, -3 + d, 31 - d), (-4, -2 + d, 27)], 0.5), "umbra_black" if d else "war_red2"))
        for x, z in ((2.6, 37.9), (-2, 37.9), (3.4, 32)):
            p.append(((np.hypot(X - x, Z - z) < 0.6) & (Y < -4.4) & (Y > -5.2), "brass"))
        return masked(layer(p))
    return paint_on(MARKS[k])


def ear(k):
    if k == "pointed":
        p = [(EARS & (AY > 4), SK)]
        for sg in (1, -1):
            p.append((rod([(0, 4.6 * sg, 33.2), (-1.2, 6.2 * sg, 35.2), (-2, 7 * sg, 37)], 1.0, 0.35), SK))
        return masked(layer(p), BONE["round"])
    if k == "chrome":
        r = np.hypot(X, Z - 33.4)
        return masked(layer([((r < 1.7) & (AY > 4) & (AY < 5.6), "steel2"), ((r < 1.0) & (AY > 4) & (AY < 5.9), "gunmetal2"), ((r < 0.5) & (AY > 5) & (AY < 6.1), "cyan_dim")]), BONE["round"])
    return masked(layer([(EARS & (AY > 4), SK)]), BONE["round"])


def jewel(k):
    p = []
    if k == "hoops":
        q = np.hypot(X, Z - 30.6)
        p = [((q > 0.9) & (q < 1.7) & (np.abs(AY - 5.4) < 0.4), "gold")]
    elif k == "stud":
        p = [((np.hypot(X, Z - 32.4) < 0.6) & (AY > 5) & (AY < 6.1), "gold")]
    elif k == "nosering":
        p = [(b(4.4, 5.1, -0.7, 0.7, 31, 31.6), "gold"), (b(4.4, 5, 0.3, 0.8, 31.4, 32), "gold")]
    elif k == "browring":
        p = [(b(4.4, 5.8, 2.9, 3.5, 34.8, 36.6), "gold")]
    elif k == "tusks":
        p = [(bb(4.4, 5.6, 1.2, 1.9, 29.8, 31.6), "ivory")]
    return masked(layer(p))


def beard(k):
    return masked(layer(_beard(k)))


def hair(k):
    return masked(layer(HAIR[k]()))


def extra(k):
    """Worn on the face. "orange" is the colour you pick for extras."""
    m = H.model()
    strap = rb(-5.1, 5.1, -5.1, 5.1, 30, 40, 1.8)
    if k == "shades":
        for sg in (1, -1):
            ring = np.maximum(np.abs(Y - 2.3 * sg), np.abs(Z - 33.6))
            put(m, (ring < 1.9) & (X > 4.6) & (X < 5.6), "umbra_black")
            put(m, (ring > 1.4) & (ring < 1.95) & (X > 4.6) & (X < 5.6) & (Z > 34.9), SK)
            put(m, (np.abs(Y - 4.8 * sg) < 0.4) & (X > -1) & (X < 5.6) & (np.abs(Z - 34.6) < 0.3), SK)
        put(m, b(4.6, 5.6, -0.6, 0.6, 33.8, 34.3), SK)
    elif k == "glasses":                                # thin dark wire, half a block proud of the face
        for sg in (1, -1):
            dy, dz = np.abs(Y - 2.4 * sg), np.abs(Z - 33.6)
            rim = (np.maximum(dy, dz) < 2) & (dy + dz < 3.2)
            put(m, rim & ~((np.maximum(dy, dz) < 1.5) & (dy + dz < 2.6)) & (X > 4.5) & (X < 5.1), "gunmetal2")
            put(m, (np.abs(Y - 4.8 * sg) < 0.3) & (X > -0.5) & (X < 5.1) & (Z > 34) & (Z < 34.5), "gunmetal2")
        put(m, b(4.5, 5.1, -0.6, 0.6, 34, 34.5), "gunmetal2")
    elif k == "patch":
        put(m, rb(4, 5.5, -3.8, -0.9, 32, 35, 0.4), "umbra_black")
        put(m, strap & (np.abs(Z - 35.2 - Y * 0.18) < 0.5) & ~b(4, 9, -3.8, -0.9, 32, 35), "umbra_black")
    elif k == "optic":                                  # one bar of light across both eyes
        put(m, rb(-1.5, 5.8, -5.4, 5.4, 32, 35.2, 0.6), SK)
        put(m, b(5, 6.2, -4.2, 4.2, 33.1, 34.1), "cyan_dim")
    elif k == "goggles":                                # pushed up onto the hair, the strap round the back
        put(m, loft([(35, 6, -6, 5.9), (40.4, 5.6, -5.6, 5.5)], 2.2) & ~loft([(34, 5.4, -5.4, 5.3), (41, 5, -5, 4.9)], 2.2) & (np.abs(Z - 38.4 - X * 0.22) < 0.6) & (X < 4.6), "wood_warm2")
        u, w = (X - 4.8) * 0.77 + (Z - 39.6) * 0.64, (Z - 39.6) * 0.77 - (X - 4.8) * 0.64        # out of the lens, and up it
        for sg in (1, -1):
            q = np.hypot(Y - 1.95 * sg, w)
            put(m, (q < 1.8) & (u > -0.8) & (u < 1.3), "gunmetal2")
            put(m, (q < 1.8) & (u > 0.7) & (u < 1.3), "brass")
            put(m, (q < 1.2) & (u > 0.6) & (u < 1.1), "teal2")
            put(m, (np.abs(Y - 1.6 * sg) < 0.35) & (np.abs(w - 0.5) < 0.35) & (u > 0.6) & (u < 1.2), "helix_white")
            put(m, (q > 1.2) & (q < 1.8) & (u > 1.1) & (u < 1.4), "brass")
        put(m, (np.abs(Y) < 0.5) & (np.abs(w) < 0.5) & (u > 0) & (u < 1), "gunmetal2")
    elif k == "headset":
        for sg in (1, -1):
            put(m, (np.hypot(X, Z - 33.6) < 2.2) & (Y * sg > 5) & (Y * sg < 6.8), SK)
            put(m, (np.hypot(X, Z - 33.6) < 1.2) & (Y * sg > 6) & (Y * sg < 7.1), "gunmetal2")
        arch = np.hypot(Y / 6.2, (Z - 34) / 8.2)
        put(m, (arch > 0.94) & (arch < 1.06) & (np.abs(X) < 0.8) & (Z > 34), "gunmetal2")
        put(m, rod([(0.6, 6.2, 32.4), (3.6, 5.8, 30.6), (5.8, 3, 30.2)], 0.4), "gunmetal2")
        put(m, rb(5.2, 6.6, 1.4, 3.2, 29.6, 30.9, 0.3), "umbra_black")
    elif k == "respirator":
        put(m, rb(2, 6.2, -3.4, 3.4, 28.4, 32.2, 1), SK)
        put(m, (np.abs(Z - 31) < 0.5) & strap & (X < 3), "umbra_black2")
        for sg in (1, -1):
            q = np.hypot(Z - 29.8, X - 4.6)
            put(m, (q < 1.5) & (Y * sg > 2.6) & (Y * sg < 5), "gunmetal2")
            put(m, (q < 0.8) & (Y * sg > 4) & (Y * sg < 5.2), "steel")
        put(m, b(5.4, 6.4, -1.2, 1.2, 29.2, 31) & (np.floor(H.Z) % 2 == 0), "umbra_black")
    elif k == "lens":                                   # a gunsight over one eye, strapped on and wired to the ear
        put(m, loft([(30, 5.1, -5.1, 5.1), (41, 5.1, -5.1, 5.1)], 1.8) & ~BONE["round"] & (np.abs(Z - 35.6 - Y * 0.28) < 0.55), "umbra_black2")
        q = np.hypot(Y + 2.4, Z - 33.7)
        put(m, (q < 2.3) & (X > 4) & (X < 5.1), "gunmetal2")
        put(m, (q < 1.9) & (X > 4.6) & (X < 5.6), "steel2")
        put(m, (q < 1.4) & (X > 4.6) & (X < 5.6), "umbra_black")
        put(m, (q < 0.8) & (X > 4.6) & (X < 5.6), "neon_red2")
        for a in (45, 135, 225, 315):
            put(m, (np.hypot(Y + 2.4 - 1.9 * np.cos(np.radians(a)), Z - 33.7 - 1.9 * np.sin(np.radians(a))) < 0.4) & (X > 4.6) & (X < 5.6), "brass")
        put(m, (np.hypot(X, Z - 33.4) < 1.6) & (Y < -4.4) & (Y > -5.7), "gunmetal2")
        put(m, (np.hypot(X, Z - 33.4) < 0.8) & (Y < -5.2) & (Y > -6), "brass")
        put(m, rod([(0, -5.4, 33.4), (3, -5.1, 33.6), (4.6, -4.6, 33.6)], 0.4), "steel2")
    elif k == "scarf":                                  # pulled up over the nose
        s = rb(-5.6, 5.4, -5.4, 5.4, 25.5, 32.6, 1.4) & (Z < 32.4 - np.clip(-X, 0, 9) * 0.25)
        put(m, s, SK)
        put(m, s & (np.floor(Z + np.abs(Y) * 0.4 + 20) % 3 == 0), SH)
        put(m, rb(-8, -5, -1.6, 1.6, 27, 30.6, 0.7) | rb(-7.4, -5.4, 0.4, 2.2, 22.6, 28, 0.6), SK)
    return masked(m)


EXTRAS = ("glasses", "shades", "patch", "optic", "goggles", "headset", "respirator", "lens", "scarf")

# -------------------------------------------------------------------- hats
# Big enough to sit over the hair; TALL_HAIR in personal.gd is cut short first.


def dome(g, z0, top=41.8, r=2.4):
    """A shell that fits over the hair, open below z0."""
    return rb(-6 - g, 6 + g, -6 - g, 6 + g, 28, top + g, r) & (Z > z0)


def badge(m, z, x=5):
    """A small skull on the front."""
    top = m.g != 0
    front = top & ~np.roll(top, -1, 0) & (X > x)
    put(m, front & (AY < 1.5) & (Z > z) & (Z < z + 2), "ivory")
    put(m, front & (AY < 1) & (Z > z - 0.9) & (Z <= z), "ivory")
    put(m, front & (AY > 0.4) & (AY < 1) & (Z > z + 0.4) & (Z < z + 1.1), "umbra_black")


def hat(k):
    m = H.model()
    r = np.hypot(X, Y)
    if k == "cap":
        put(m, dome(0, 36.8), SK)
        put(m, dome(0.15, 36.8) & (Z < 37.6), SH)
        put(m, (X > 4.6) & (np.hypot((X - 4.6) / 6, Y / 5.8) < 1) & (np.abs(Z - 37.3 + (AY / 6) ** 2 * 0.8) < 0.5), SH)
        put(m, rb(-1, 1, -1, 1, 41.4, 42.6, 0.4), SH)
        badge(m, 39)
    elif k == "beanie":
        put(m, dome(0.1, 36.2, 42.6, 3), SK)
        rib = np.floor((np.where(np.abs(X) > AY, Y, X) + 20) / 1.1) % 2 == 0
        put(m, dome(0.6, 35.8) & (Z < 38.4), SK)
        put(m, dome(0.6, 35.8) & (Z < 38.4) & rib, SH)
    elif k == "bandana":
        w = dome(-0.1, 36.4, 41.4) | (dome(-0.1, 35.2, 41.4) & (X < 0))
        put(m, w, SK)
        put(m, w & (Z < 37.4 - (X < 0) * 1.1), SH)
        put(m, rb(-7.8, -5.6, 0.2, 2.6, 33.4, 36.2, 0.7) | rb(-7.4, -5.6, -2, 0, 31, 35.8, 0.7), SK)
        badge(m, 38.8)
    elif k == "stetson":
        lift = (AY / 9.5) ** 2 * 2.6
        put(m, (np.hypot(X / 11.4, Y / 9.6) < 1) & (np.abs(Z - 37 - lift) < 0.6), SK)
        c = rb(-6, 6, -5.8, 5.8, 34, 44.8, 2) & (Z > 37) & ~((AY < 1.6) & (Z > 43.4)) & ~((X > 3) & (AY > 3.4) & (Z > 41.5))
        put(m, c, SK)
        put(m, rb(-6.2, 6.2, -6, 6, 34, 44, 2) & (Z > 37.4) & (Z < 38.9), "umbra_black2")
        put(m, b(5.6, 6.6, -1, 1, 37.4, 38.9), "gold")
    elif k in ("tricorn", "cavalier"):
        a = np.arctan2(Y, X)
        if k == "tricorn":
            rad = 10.6 - 2.4 * np.abs(np.sin(1.5 * a)) ** 1.5
            wall = (r > rad - 1.4) & (r < rad) & (Z > 37) & (Z < 40.8 + 1.4 * np.abs(np.cos(1.5 * a)))
        else:
            rad = np.full(X.shape, 10.2)
            wall = (r > 8.8) & (r < 10.2) & (Y > 1) & (Z > 37) & (Z < 38 + np.clip(Y, 0, 9) * 0.42)
        brim = (r < rad) & (np.abs(Z - 37.2) < 0.6)
        put(m, brim, SK)
        put(m, wall, SK)
        edge = wall & ~np.roll(wall, -1, 2)
        put(m, edge, "gold")
        c = rb(-6, 6, -5.9, 5.9, 34, 43 if k == "tricorn" else 43.8, 2.2) & (Z > 37)
        put(m, c, SK)
        put(m, rb(-6.2, 6.2, -6.1, 6.1, 34, 43, 2.2) & (Z > 37.6) & (Z < 38.8), "war_red2" if k == "tricorn" else "umbra_black2")
        if k == "tricorn":
            badge(m, 38.6, 7)
        else:                                           # one long plume, which swings (cloth.py)
            for i in range(8) if "plume" not in S.LEFT_OFF else ():
                t = i / 7.0
                put(m, rod([(3 - 9 * t, 6.6 + 0.6 * np.sin(t * 3), 40 + 5 * np.sin(t * 2.6)), (2 - 9 * t, 6.6, 39.6 + 5 * np.sin(t * 2.6))], 1.5 - 0.7 * t), "ivory" if i % 2 else "white")
            put(m, rb(2, 4, 5.6, 7.2, 38.4, 40.4, 0.6), "gold")
    elif k == "flapcap":                                # Frontier: a lined cap with ear flaps
        put(m, dome(0.1, 36.8, 42), SK)
        put(m, dome(0.1, 36.8, 42) & (AY < 0.5), SH)
        put(m, dome(0.7, 36.6) & (Z < 39.4) & (X > 2), "fabric_oat")                # the front turned up
        put(m, dome(0.7, 36.6) & (Z < 39.4) & (X > 2) & (np.floor(X + 2 * Y + 3 * Z) % 3 == 0), "fabric_oat2")
        put(m, rb(4.6, 10, -4.8, 4.8, 36.4, 37.4, 0.4), SH)
        fl = rb(-4.6, 2.4, 5.2, 7.4, 30.4, 38.6, 0.9) | rb(-4.6, 2.4, -7.4, -5.2, 30.4, 38.6, 0.9) | rb(-7.4, -5, -6.4, 6.4, 32, 38.6, 0.9)
        put(m, fl, SK)
        put(m, fl & (Z < 32.2 + (X < -4.6) * 1.4), "fabric_oat")
        put(m, H.both(-1.6, -0.6, 6.4, 7.6, 34, 35), "brass")
        badge(m, 37.8)
    elif k == "peaked":                                 # Concord: a pressed officer's cap
        put(m, dome(0, 36.8, 40), "corv_navy")
        put(m, (np.hypot(X / 7.8, Y / 8) < 1) & (Z > 39.6) & (Z < 42.4), "white")
        put(m, (np.hypot(X / 7.8, Y / 8) < 1) & (np.hypot(X / 7.8, Y / 8) > 0.85) & (Z > 39.6) & (Z < 40.6), SK)
        put(m, dome(0.3, 36.8) & (Z < 39.2), SK)
        put(m, dome(0.4, 36.8) & (Z < 37.8), "gold")
        put(m, (X > 4.6) & (np.hypot((X - 4.6) / 4.2, Y / 5.6) < 1) & (np.abs(Z - 37 + (X - 4.6) * 0.22) < 0.5), "umbra_black")
        put(m, rb(5.8, 7.8, -1.4, 1.4, 38.2, 41.6, 0.5), "gold")
        put(m, rb(7, 8.1, -0.6, 0.6, 39.3, 40.5, 0.2), "blue")
    elif k == "wrap":                                   # Rustbanner: a clan scarf wound round, goggles pushed up
        w = dome(0.2, 36.6, 42.2, 2.8) | (dome(0.2, 28.6, 42.2, 2.8) & (X < -1.5))
        put(m, w, SK)
        put(m, w & (np.floor((Z + AY * 0.5 + X * 0.25) / 1.3) % 3 == 0), SH)
        roll = rb(-7, 7, -7, 7, 27, 30.8, 1.2) & ~rb(-5, 5.2, -5, 5, 26, 32, 1)
        put(m, roll, SK)                                                            # and round the neck, under the chin
        put(m, roll & (np.floor((X + Y) / 1.4) % 3 == 0), SH)
        put(m, rb(-8.4, -6, 0.6, 3.6, 25, 33, 0.8), SK)
        put(m, rb(-8.4, -6, 0.6, 3.6, 25, 26, 0.3), "ivory2")
        put(m, dome(0.7, 38) & (Z < 39.2), "wood_warm2")
        for s in (-1, 1):
            q = np.hypot(Y - s * 2.7, Z - 38.9)
            put(m, (q < 2.4) & (X > 4.8) & (X < 7.9), "brass")
            put(m, (q < 1.6) & (X > 6.8) & (X < 8.1), "furnace")
        put(m, b(6, 7.4, -0.8, 0.8, 38.4, 39.4), "brass")
    elif k == "hood":                                   # Vharr: a deep hood of resin cloth, a shell crest on it
        h = rb(-7.4, 5.8, -6.9, 6.9, 27.6, 43, 3) & ~((X > 2) & (AY < 5.2) & (Z < 38.8)) & ~((X > -4.6) & (AY < 5.6) & (Z < 37))
        put(m, h, SK)
        q = Z + AY * 0.5 + np.where(Z > 42.4, X * 0.5, 0)
        put(m, h & (np.floor(q * 2) % 7 == 0), SH)                                      # the edge of each turn
        rim = h & (X > 4.6)
        put(m, rim, SH)
        for i, (x, z) in enumerate(((4.6, 42.4), (1.6, 43.4), (-1.8, 43.4), (-5, 42))):          # plates down the middle
            put(m, H.ball((x, 0, z), (2.3, 2.6 - i * 0.2, 1.7)), "oru_plum2")
            put(m, H.ball((x - 1, 0, z + 0.3), (1.3, 1.6, 1.6)), "umbra_black")
        put(m, H.both(5, 6.4, 5.3, 6.6, 34.6, 36), "lamp_amber")
        put(m, b(5.6, 7, -0.8, 0.8, 39.6, 41.2), "lamp_amber")
    elif k == "widehat":                                # free ports: a very wide silk hat, gold rim, beads at the sides
        cone = 44 - r * 0.46
        s = (r < 10.8) & (np.abs(Z - cone) < 0.62) & (Z > 38)
        put(m, s, SK)
        put(m, s & (np.floor(np.arctan2(Y, X) * 12 / np.pi) % 3 == 0) & (r > 4), SH)
        put(m, (r < 11) & (r > 9.9) & (np.abs(Z - 39.2) < 0.7), "gold")
        put(m, (r < 7) & (r > 6.2) & (np.abs(Z - cone) < 0.75), "gold")
        put(m, dome(-0.2, 37, 41.6), "ivory2")
        put(m, (r < 2.6) & (Z > 42) & (Z < 44.4), "gold")
        put(m, (r < 1.3) & (Z > 44) & (Z < 45.6), "teal_glow")
        for z in (36.6, 35, 33.4):
            put(m, H.ball((-1, 8.8, z), 0.8) | H.ball((-1, -8.8, z), 0.8), "gold" if z != 34.8 else "teal_glow")
        put(m, H.both(-1.5, -0.5, 8.4, 9.2, 36.8, 40), "gold")
    return masked(m)


HATS = ("cap", "beanie", "bandana", "stetson", "tricorn", "cavalier", "flapcap", "peaked", "wrap", "hood", "widehat")   # the last five: one region each
PARTS = (("skin", SHAPES, skin), ("neck", ("bare",), neck), ("head", SHAPES, head), ("eyes", EYES, eyes), ("eyer", [k for k in EYES if k != "odd"], eye_right), ("lid", [k for k in LIDS if k != "open"], lid),
         ("nose", NOSES, nose_part), ("mouth", MOUTHS, mouth), ("ear", ("round", "pointed", "chrome"), ear), ("brow", BROWS, brow), ("beard", BEARDS, beard),
         ("detail", DETAILS, skin_detail), ("paint", PAINTS, paint), ("mark", tuple(MARKS) + ("plate", "cyborg"), mark), ("jewel", ("hoops", "stud", "nosering", "browring", "tusks"), jewel),
         ("extra", EXTRAS, extra), ("hair", HAIR, hair), ("helmet", HATS, hat))
MODELS = {}
for _name, _keys, _fn in PARTS:
    for _k in _keys:
        MODELS["vx_chr_%s_%s" % (_name, _k)] = (lambda fn=_fn, k=_k: H.crop(fn(k)))


def main():
    fast = "--fast" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(q) for q in names)]
    for n in todo:
        MODELS[n]().export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
