"""Galaxy at Large: PLAIN HEADS, about twenty people you can be. One smooth
skull for everyone, so every hairstyle, beard and mark fits every face; hair
in a few broad locks; clear eyes, a strong brow, a small nose; and one thing
to remember each of them by.

    python3 art/voxel/pipeline/plain_heads.py [names...] [--fast]

vx_chr_hero_<key>      the face: skin, eyes, marks
vx_chr_herohair_<key>  hair, brows and beard

Measured in the armour's blocks like hero_heads.py (x forward, y left, z up;
the skull is x, y -4.5..4.5, z 28.5..39). HEADS puts a person together from
HAIR, BEARD and MARK.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import heads as H  # noqa: E402
from hero_heads import AY, SH, SK, X, Y, Z, b, bb, put, rod  # noqa: E402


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


HAIR = {"mane": mane, "bob": bob, "buzz": buzz, "crew": crew, "swept": swept, "parted": parted, "shag": shag, "mohawk": mohawk, "ponytail": ponytail,
        "topknot": topknot, "raider": raider, "bun": bun, "afro": afro, "dreads": dreads, "pigtails": pigtails, "undercut": undercut, "pompadour": pompadour,
        "straight": straight, "pixie": pixie, "curls": curls, "ring": fringe_ring, "": lambda: []}


# ------------------------------------------------------------------ beards

MOUTH = b(4, 7, -1.3, 1.3, 30, 30.7)
BURNS = bb(0.2, 1.4, 4, 5, 31, 34)


def beard(st):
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
    if st == "moustache":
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


# ------------------------------------------------------------------- marks
# One thing to remember them by: painted on the face (or standing off it).


def mark(m, h, st, iris):
    on = m.g != 0
    if st == "patch":
        put(m, rb(4, 5.5, -3.8, -0.9, 32, 35, 0.4), "dark")
        put(m, (AY > 4.2) & (Y < 0) & (AY < 5.2) & (X > 0) & (X < 5) & (np.abs(Z - 34.6) < 0.5), "dark")
    elif st == "stripe":
        put(m, b(4, 6, -4, 4, 31.3, 32.1) & on, "teal")
    elif st == "band":                                  # black paint across both eyes
        put(m, b(3.4, 5, -4.6, 4.6, 32.2, 35) & on & (m.g == H.M[SK]), "dark")
    elif st == "scar":
        put(m, b(4, 5, 2.1, 2.8, 30.6, 37) & on & (m.g == H.M[SK]), "wood_warm2")
        put(h, b(4, 5.4, 2.1, 2.8, 35, 36.4), 0)
    elif st == "scarlet":                               # a red mark on the brow
        put(m, b(4, 5, -0.5, 0.5, 35.8, 37.6) & on, "war_red")
        put(m, b(4, 5, -1, 1, 36.4, 37) & on, "war_red")
    elif st == "plate":
        put(m, b(-5, 5, -5, -0.8, 35.8, 39.5) & on, "steel2")
        put(m, b(-5, 5, -1.3, -0.8, 35.8, 39.5) & on, "gunmetal2")
        put(m, b(3.6, 5, -4.6, -0.8, 35.8, 36.3) & on, "gunmetal2")
    elif st == "goggles":
        put(h, rb(-5.9, 5.9, -5.9, 5.9, 30, 40.4, 2) & (np.abs(Z - 37.4) < 0.6), "dark")
        for sg in (1, -1):
            q = np.hypot(Y - 2.1 * sg, Z - 37.5)
            put(h, (q < 1.9) & (X > 4.6) & (X < 7), "gunmetal2")
            put(h, (q < 1.2) & (X > 6) & (X < 7.1), "teal_glow_dim")
    elif st == "glasses":
        for sg in (1, -1):
            ring = np.maximum(np.abs(Y - 2.3 * sg), np.abs(Z - 33.6))
            put(m, (ring > 1.4) & (ring < 1.95) & (X > 4.9) & (X < 5.6), "gold")
            put(m, (np.abs(Y - 4.7 * sg) < 0.4) & (X > -1) & (X < 5.6) & (np.abs(Z - 34.6) < 0.3), "gold")
        put(m, b(4.9, 5.6, -0.6, 0.6, 33.8, 34.3), "gold")
    elif st == "hoops":
        for sg in (1, -1):
            q = np.hypot(X, Z - 30.6)
            put(h, (q > 0.9) & (q < 1.7) & (np.abs(Y - 5.4 * sg) < 0.4), "gold")
    elif st == "freckles":
        for y, z in ((1.6, 31.7), (2.6, 32), (3.4, 31.4), (2.3, 31)):
            put(m, bb(4, 5, y - 0.25, y + 0.25, z - 0.25, z + 0.25) & on, "wood_warm2")
    elif st == "chrome":                                # a lens for a right eye
        q = np.hypot(Y + 2.3, Z - 33.6)
        put(m, (q < 2.1) & (X > 3.5) & (X < 5.2), "steel2")
        put(m, (q < 1.3) & (X > 3.5) & (X < 5.8), "gunmetal2")
        put(m, (q < 0.8) & (X > 5) & (X < 5.9), "red_glow")
        put(m, b(-1, 4.6, -5, -4, 33.2, 34) & on, "steel2")
    elif st == "warpaint":                              # three blue fingers down one side
        for y in (1.2, 2.3, 3.4):
            put(m, b(4, 5, y - 0.3, y + 0.3, 29.5, 38) & on & (m.g == H.M[SK]), "blue")
    elif st == "nosering":
        put(m, b(4.8, 5.6, -0.7, 0.7, 31, 31.6), "gold")
        put(m, b(4, 5.5, 0.3, 0.8, 31.4, 32), "gold")
        put(m, bb(4, 5, 2, 3, 31, 31.6) & on & (Y > 0), "war_red")
    elif st == "bandana":
        wrap = rb(-5.6, 5.6, -5.6, 5.6, 30, 41, 2.4) & (Z > 36.6 - (X < 0) * 0.9)
        put(h, wrap, "war_red")
        put(h, wrap & (Z < 37.4 - (X < 0) * 0.9), "war_red2")
        put(h, rb(-7.4, -5, 0.2, 2.6, 34, 36.6, 0.7) | rb(-7, -5, -2, 0, 31.6, 36.2, 0.7), "war_red")
    elif st == "tattoo":                                # lines round one eye and down the cheek
        put(m, b(4, 5, -4, -3.4, 29.8, 35.4) & on, "teal2")
        put(m, b(4, 5, -4, -1, 31.4, 32) & on, "teal2")
        put(m, b(-1, 4, -5, -4, 31.4, 32) & on, "teal2")


# ------------------------------------------------------------------- faces


def face(fem=False):
    m = H.model()
    put(m, rb(-3, 2.5, -3, 3, 25, 31, 1), SH)
    s = rb(-4.5, 4.5, -4.5, 4.5, 28.5, 39, 1.6)
    if fem:                                             # the jaw narrows to a chin
        s &= (AY < np.interp(Z, (28.5, 31.5), (2.6, 4.5))) & (X > np.interp(Z, (28.5, 31.5), (-2, -4.5)))
    put(m, s, SK)
    on = m.g != 0
    put(m, rb(-1, 1, -5.5, 5.5, 32, 34.5, 0.7), SK)
    put(m, b(4, 5, -0.5, 0.5, 31.8, 33) if fem else b(4, 5.2, -0.8, 0.8, 31.6, 33.4), SK)
    put(m, bb(4, 5, 1.2, 3.5, 32.6, 34.6) & on, "white")
    put(m, bb(4, 5, 1.2, 2.5, 32.6, 34.6) & on, "dark")
    if fem:
        put(m, bb(4, 5, 1, 4, 34.5, 35.1) & on, "dark")
    return m


# key: (fem, hair, beard, mark, brow)
HEADS = {
    "corsair": (False, "mane", "full", "patch", "heavy"),
    "pilot": (True, "bob", "", "stripe", "fine"),
    "reaver": (False, "mohawk", "goatee", "band", "angry"),
    "captain": (False, "swept", "full", "scar", "heavy"),
    "duellist": (True, "ponytail", "", "scarlet", "angry"),
    "bruiser": (False, "", "chops", "plate", "heavy"),
    "mechanic": (True, "bun", "", "goggles", "fine"),
    "drifter": (False, "shag", "stubble", "", "heavy"),
    "medic": (True, "pixie", "", "glasses", "fine"),
    "gunslinger": (False, "parted", "moustache", "", "heavy"),
    "hermit": (False, "ring", "long", "", "heavy"),
    "singer": (True, "afro", "", "hoops", "fine"),
    "smuggler": (False, "dreads", "short", "", "heavy"),
    "rookie": (True, "pigtails", "", "freckles", "fine"),
    "sergeant": (False, "crew", "", "scar", "angry"),
    "racer": (True, "undercut", "", "nosering", "angry"),
    "gambler": (False, "pompadour", "stubble", "", "heavy"),
    "oracle": (True, "straight", "", "tattoo", "fine"),
    "cutter": (False, "buzz", "", "chrome", "angry"),
    "raider": (False, "raider", "forked", "warpaint", "heavy"),
    "deckhand": (False, "", "short", "bandana", "heavy"),
    "navigator": (True, "curls", "", "", "fine"),
}


def person(key):
    fem, hair, chin, sign, brow = HEADS[key]
    m, h = face(fem), H.model()
    for sel, mat in HAIR[hair]():
        put(h, sel, mat)
    for sel, mat in beard(chin):
        put(h, sel, mat)
    if brow == "fine":
        put(h, bb(4, 5.2, 1, 3.8, 35.6, 36.2), SK)
    elif brow == "angry":
        put(h, bb(4, 5.4, 0.8, 3.9, 35, 36) & (Z - 35.1 > (AY - 2) * 0.35) & (Z - 35.1 < (AY - 2) * 0.35 + 0.9) | bb(4, 5.4, 0.8, 2, 34.8, 35.6), SK)
    else:
        put(h, bb(4, 5.4, 0.8, 3.9, 35.2, 36.2), SK)
    mark(m, h, sign, "dark")
    h.g[m.g != 0] = 0
    h.g[((m.g != 0) | H.trunk()) & (h.g == 0)] = H.MASK
    return m, h


MODELS = {}
for _k in HEADS:
    MODELS["vx_chr_hero_" + _k] = (lambda k=_k: H.crop(person(k)[0]))
    MODELS["vx_chr_herohair_" + _k] = (lambda k=_k: H.crop(person(k)[1], True))


def main():
    fast = "--fast" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(q) for q in names)]
    for n in todo:
        MODELS[n]().export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
