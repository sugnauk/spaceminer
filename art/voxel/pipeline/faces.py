"""Galaxy at Large: FACES. Everything on a person from the neck up, in one
plain style that goes with the armour: one smooth skull for everyone, so every
hairstyle, beard and mark fits every face; hair in a few broad locks; clear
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
    s = locks([(25.5, 0, -7.6, 4.2), (28, 0, -7.4, 5.2), (33, 3, -6.4, 5.6), (36.4, 5.4, -5.9, 5.6), (38.6, 6, -5.4, 5.3), (40, 5.6, -4.4, 4.5), (41, 4.6, -2.5, 3.4)], along=Y)
    return [((s | CAP) & ~window(36.6, 0.8, -1.2), SK)]


def bob():
    s = locks([(26.8, 2.8, -4.8, 5), (28.6, 3.4, -5.6, 5.8), (30, 3.8, -6, 6.2), (33, 4.4, -6.2, 6), (36.5, 5.8, -5.9, 5.5), (39, 5.6, -5, 4.9), (40.2, 4.6, -3.8, 3.9), (41, 3, -2.4, 2.6)], 2.2, 2.4)
    s = tips(s | CAP, 26.8, 2.4)
    return [(s & ~((X > np.where(AY > 4.4, 2.6, 0)) & (Z < 36.2 + 0.3 * Y)), SK)]


SHORT = [(30, 3, -5.2, 4.9), (34, 4.4, -5.6, 5.3), (37, 5.6, -5.6, 5.4), (39.3, 5.4, -5, 4.8), (40.4, 4.2, -3.8, 3.7)]


def short(rows=None, line=36.8, slant=0.0, wide=2.2, along=None):
    return (locks(rows or SHORT, 1.8, wide, along) | CAP) & ~window(line, 0.8, slant=slant) & (Z > 30 + (X > -3) * 1.5)


def buzz():
    return [(rb(-4.9, 4.9, -4.9, 4.9, 31, 39.4, 1.6) & ~window(37, 0.6) & (Z > 31 + (X > -3) * 2), SK)]


def crew():
    return [(rb(-4.9, 4.9, -4.9, 4.9, 31, 39.4, 1.6) & ~window(37, 0.6) & (Z > 31 + (X > -3) * 2), SH),
            (locks([(37.6, 5.2, -4.9, 4.4), (39.6, 5.4, -4.9, 4.4), (40.6, 5.2, -4.4, 4)], 1.2, 2.2, Y), SK)]


def swept():
    """Combed straight back, a high front."""
    return [(short([(29, 1, -6, 4.6), (33, 3, -6.2, 5.2), (36.6, 5, -6, 5.3), (38.8, 5.8, -5.6, 5), (40.4, 5.6, -4.6, 4.2), (41.4, 4.4, -2.6, 3.2)], along=Y), SK)]


def parted():
    s = short([(30, 3, -5.2, 4.9), (34, 4.4, -5.6, 5.4), (37, 5.7, -5.6, 5.6), (39.2, 5.6, -5, 5.2), (40.6, 4.6, -3.8, 4)], 37.0, 0.25, along=X)
    return [(s & ~((np.abs(Y + 2.6) < 0.4) & (Z > 38.6)), SK), (CAP & (np.abs(Y + 2.6) < 0.4) & (Z > 38.6), SH)]


def shag():
    s = locks([(27.5, 1.6, -6.4, 5.2), (30, 2.6, -6.6, 6), (34, 4.6, -6.4, 6.2), (37, 6.2, -6, 6), (39.4, 5.8, -5.2, 5.2), (40.8, 4.6, -3.8, 4), (41.5, 3, -2, 2.4)], 2.0, 1.9, depth=0.7)
    s = tips(s | CAP, 27.5, 1.9, 1.5)
    front = (X > np.where(AY > 4.4, 1.6, 0)) & (Z < 36 + 0.9 * (np.floor((Y + 20) / 1.9) % 2))
    return [(s & ~front, SK)]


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
    p = [(short([(30, 1.4, -5.2, 4.7), (34, 3.8, -5.5, 5.2), (37, 5.6, -5.5, 5.4), (39.2, 5.4, -5, 4.8), (40.4, 4.2, -3.8, 3.7)], 36.4, along=Y) & ~((AY < 0.35) & (Z > 38)), SK)]
    for sg in (1, -1):
        for i in range(5):
            x = -1.6 + (0.4 if i % 2 else -0.4)
            y0, y1 = sorted((4.6 * sg, 7.2 * sg))
            p.append((rb(x - 1.5, x + 1.5, y0, y1, 31.4 - i * 2, 34 - i * 2, 1), SK))
        y0, y1 = sorted((4.8 * sg, 7 * sg))
        p += [(rb(-2.8, -0.4, y0, y1, 22.4, 23.6, 0.4), "teal"), (rb(-2.4, -0.8, y0, y1, 20.6, 22.6, 0.6), SK)]
    return p


def undercut():
    """Everything swept over to the left, the other side shaved."""
    shaved = rb(-4.8, 4.8, -4.8, 4.8, 32, 39.3, 1.6) & ~window(37.2, 0.4) & (Z > 32 + (X > -3) * 1.5)
    top = locks([(28.6, 1.6, -4.6, 5), (32, 3.6, -5.6, 6.2), (36, 5.8, -5.8, 6), (38.8, 5.9, -5.4, 5.4), (40.6, 5, -4.2, 4.2), (41.6, 3.4, -2.4, 2.4)], 2.0, 2.2, X)
    top &= (Y > -2.6) & ~((X > np.where(Y > 4.4, 2.6, 0)) & (Z < 36.8 - 0.5 * Y))
    return [(shaved, SH), (tips(top, 28.6, 2.2, 1.2, X), SK)]


def pompadour():
    roll = np.sqrt(((X - 3.6) / 3.8) ** 2 + ((Z - 40.6) / 3.2) ** 2) < 1
    s = short([(31, 2.6, -5.3, 4.9), (34, 4, -5.6, 5.2), (37, 5.2, -5.6, 5.2), (39.4, 5.2, -5.2, 4.7), (40.8, 3.6, -4.4, 3.8)], 37, along=Y)
    return [(s, SK), (roll & (AY < 4.2 - 0.4 * (np.floor((Y + 20.7) / 1.5) % 2)) & ~((AY > 3.4) & (Z > 42.4)), SK)]


def straight():
    """Long, straight and level, a blunt fringe."""
    s = locks([(21.5, -2.6, -7.6, 5.4), (28, 1.6, -7.2, 5.9), (33, 3.6, -6.4, 5.9), (36.6, 5.8, -5.9, 5.6), (39, 5.6, -5, 4.9), (40.4, 4.4, -3.6, 3.7)], 2.0, 2.4)
    s = (s | CAP) & ~((X > np.where(AY > 4.4, 2.8, 0)) & (Z < 35.8))
    return [(s & ((X < -1.4) | (Z > 27.5)), SK)]


def pixie():
    s = short([(30.4, 2.6, -5.2, 4.8), (34, 4.4, -5.8, 5.4), (37, 5.9, -5.8, 5.5), (39.4, 5.6, -5, 4.9), (40.8, 4.2, -3.4, 3.6)], 36.4, 0.35, 1.9, X)
    return [(s | (b(0.6, 2.4, 4.2, 5.4, 32, 37) | b(0.6, 2.4, -5.4, -4.2, 32, 37)), SK)]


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
    p = [(short(along=Y), SK)]
    for i, (x, y) in enumerate([(a, c) for a in (4, 1.6, -1, -3.6) for c in (-3, 0, 3)]):
        p.append((rod([(x * 0.9, y * 0.9, 38.5), (x * 1.25 + 0.6, y * 1.35, 43.4 + (i % 2) * 1.3)], 1.5, 0.45), SK))
    return p


def faux():
    """A low crest, short sides."""
    s = locks([(37, 5.8, -5.6, 2.6), (39.5, 6.2, -5.4, 2.4), (41.8, 6, -4.4, 1.9), (43, 4.8, -2.6, 1.2)], 1.0, 1.7, X, 0.6)
    return [(SHAVED, SH), (s & ~window(37.2, 0.8), SK), (rb(-5.8, -4, -1.6, 1.6, 32.5, 39, 0.8), SK)]


def rows():
    """Cornrows: tight plaits front to back, tied at the neck."""
    s = CAP & ~window(36.8, 0.6) & (Z > 30.5 + (X > -3) * 1.5)
    row = np.floor((np.where(Z > 38, Y, np.where(AY > np.abs(X), np.sign(Y) * (4.6 + (39 - Z)), Y)) + 30.75) / 1.5) % 2 == 0
    p = [(s, SH), ((s | (rb(-5.4, 5.2, -5.4, 5.4, 30, 40, 1.6) & ~window(36.8, 0.6) & (Z > 30.5 + (X > -3) * 1.5))) & row, SK)]
    for y, z in ((-2.6, 27), (-0.9, 25.6), (0.9, 26.4), (2.6, 27.4)):
        p += [(rod([(-5, y, 32), (-6, y, z)], 0.8), SK), (rod([(-6, y, z + 0.6), (-6, y, z)], 0.95), "gold")]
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
        s = rod([(5, -3.6, 32), (5.4, -3, 30.6), (5.5, -1.4, 31.1), (5.6, 0, 31.4), (5.5, 1.4, 31.1), (5.4, 3, 30.6), (5, 3.6, 32)], 0.85, 0.85)
        return [(s, SK)]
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
    return s


BONE = {k: bone(k) for k in SHAPES}
NECK = rb(-3, 2.5, -3, 3, 25, 31, 1)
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
    return layer([(NECK, SK), (BONE[k], SK)])


def neck(_k):
    """What shows below a closed helmet."""
    return layer([(NECK | (BONE["slim"] & (Z < 30)), SK)])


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
    if k in ("glasses", "shades"):
        for sg in (1, -1):
            ring = np.maximum(np.abs(Y - 2.3 * sg), np.abs(Z - 33.6))
            if k == "shades":
                put(m, (ring < 1.9) & (X > 4.6) & (X < 5.6), "umbra_black")
            put(m, (ring > 1.4) & (ring < 1.95) & (X > 4.6) & (X < 5.6) & ((Z > 34.9) | (k == "glasses")), SK)
            put(m, (np.abs(Y - 4.8 * sg) < 0.4) & (X > -1) & (X < 5.6) & (np.abs(Z - 34.6) < 0.3), SK)
        put(m, b(4.6, 5.6, -0.6, 0.6, 33.8, 34.3), SK)
    elif k == "patch":
        put(m, rb(4, 5.5, -3.8, -0.9, 32, 35, 0.4), "umbra_black")
        put(m, strap & (np.abs(Z - 35.2 - Y * 0.18) < 0.5) & ~b(4, 9, -3.8, -0.9, 32, 35), "umbra_black")
    elif k == "optic":                                  # one bar of light across both eyes
        put(m, rb(-1.5, 5.8, -5.4, 5.4, 32, 35.2, 0.6), SK)
        put(m, b(5, 6.2, -4.2, 4.2, 33.1, 34.1), "cyan_dim")
    elif k == "goggles":                                # pushed up over the hairline
        put(m, rb(-6, 6, -6, 6, 30, 40.6, 2) & (np.abs(Z - 37.6) < 0.7), "umbra_black2")
        for sg in (1, -1):
            q = np.hypot(Y - 2.2 * sg, Z - 37.7)
            put(m, (q < 2.1) & (X > 5) & (X < 7.4), SK)
            put(m, (q < 1.3) & (X > 6) & (X < 7.5), "teal_glow_dim")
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
    elif k == "lens":                                   # a targeting eye
        q = np.hypot(Y + 2.3, Z - 33.6)
        put(m, (q < 2.1) & (X > 4) & (X < 5.4), "steel2")
        put(m, (q < 1.3) & (X > 4) & (X < 6), "gunmetal2")
        put(m, (q < 0.8) & (X > 5) & (X < 6.1), "red_glow")
        put(m, bb(-1, 4.8, 4, 5, 33.2, 34) & (Y < 0), "steel2")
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
    return masked(m)


HATS = ("cap", "beanie", "bandana", "stetson", "tricorn", "cavalier")
PARTS = (("skin", SHAPES, skin), ("neck", ("bare",), neck), ("head", SHAPES, head), ("eyes", EYES, eyes), ("eyer", [k for k in EYES if k != "odd"], eye_right), ("lid", [k for k in LIDS if k != "open"], lid),
         ("nose", NOSES, nose_part), ("mouth", MOUTHS, mouth), ("ear", ("round", "pointed", "chrome"), ear), ("brow", BROWS, brow), ("beard", BEARDS, beard),
         ("detail", DETAILS, skin_detail), ("paint", PAINTS, paint), ("mark", tuple(MARKS) + ("plate",), mark), ("jewel", ("hoops", "stud", "nosering", "browring", "tusks"), jewel),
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
