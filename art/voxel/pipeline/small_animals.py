"""Small peaceful animals (vx_an_*), in fine voxels (see finer.py), each for
the kind of place it lives in: godot/src/planets/quiet_life.gd (planets and
cities), onfoot/pets.gd (stations and outposts).

Run from the repo root:
    python3 art/voxel/pipeline/small_animals.py [names...] [--fast]

They are made of the same blocks as a person's armour, 0.75 world units: the
drawing below is in fine voxels, SIZE is how big the game draws each, and a
block is that much coarser (`Model`). So nothing here is finer than you are.

Every animal faces +x and stands on z 0. All have the bare name (standing),
`_w0`..`_w3` (a full stride) and `_d`, `_d2` (dead, on either side); then

| Pose | Who | What |
|---|---|---|
| _e | goat, ibex, tortoise, heron, flamingo, pig | head down |
| _s | raccoon, squirrel, ferret, meerkat, monkey | up on its haunches |
| _l | pig, capybara | lying |
| _z | ferret, tortoise, hedgehog, pangolin, pillbug | curled up or drawn in |
| _swim | duck, duck_v2, duckling, otter, capybara | on the water, whose surface is z 0 |

`fly_heron`, `fly_flamingo`: on the wing, `_w0`..`_w3` and `_g` gliding.
`wallow`: the mud a pig lies in.
`pet_*` at the end: the dead of the animals people keep (pets.py; cats and dogs: own_pets.py).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import V  # noqa: E402
from nature import noise  # noqa: E402
import fauna  # noqa: E402
import pets  # noqa: E402
from pets import leg, legs, phase, snug, tail, tube  # noqa: E402

M = V.M
# as SIZE in godot/src/planets/wildlife.gd and KINDS in onfoot/pets.gd
SIZE = {"raccoon": 0.72, "squirrel": 0.6, "hedgehog": 0.6, "meerkat": 0.7, "tortoise": 0.8, "ibex": 0.92, "monkey": 0.76, "turtle": 0.85, "pangolin": 0.8, "salamander": 0.7,
        "pillbug": 0.72, "capybara": 0.85, "otter": 0.74, "duck": 0.66, "duck_v2": 0.66, "duckling": 0.66, "heron": 0.8, "flamingo": 0.82, "fly_heron": 0.8, "fly_flamingo": 0.82,
        "goat": 0.8, "pig": 0.85, "piglet": 0.5, "ferret": 0.65}
S = 1.0                           # the one being drawn


class Model(V.Model):
    """A fine Model with cells of 0.5 / S: draw as ever, in fine voxels."""

    def __init__(self, sx, sy, sz):
        super().__init__(*(math.ceil(round(q * S, 3)) for q in (sx, sy, sz)))
        self.extra["fine"] = 0.5 / S

    def _grid(self):
        return tuple(q / S for q in super()._grid())

    def bar(self, a, b, r, mat, r2=None, **kw):
        r, r2 = (None if q is None else max(q, 0.38 / S) for q in (r, r2))      # never thinner than a cell
        return super().bar(a, b, r, mat, r2=r2, only_empty=False, **kw)

    def ellipsoid(self, c, r, mat, **kw):
        return super().ellipsoid(c, [max(q, 0.3 / S) for q in r], mat, **kw)

    def dot(self, x, y, z, mat, r=0.5):
        if r >= 0.5 / S:
            return super().dot(x, y, z, mat, r)
        at = [math.floor(q * 2 * S + 1e-6) + (n // 2 if i < 2 else 0) for i, (q, n) in enumerate(zip((x, y, z), self.g.shape))]
        if all(0 <= q < n for q, n in zip(at, self.g.shape)):
            self.g[tuple(at)] = M[mat]
        return self


V.Model = Model


def go(pose, i, step):
    """How far foot i of a crawler is ahead, and how high, in the stride."""
    ph = phase(pose)
    if ph is None:
        return 0.0, 0.0
    a = ph + i * math.pi
    return math.sin(a) * step, max(0.0, math.cos(a)) * step * 0.4


def eyes(m, h, dx, dy, dz, r=0.42, mat="dark"):
    for sd in (-1, 1):
        m.dot(h[0] + dx, h[1] + sd * dy, h[2] + dz, mat, r)


def speckle(m, coat, mats, scale, seed):
    """Break one coat colour up into tones: mats = [(from, to, colour)]."""
    n = noise(m, scale, seed)
    body = m.g == M[coat]
    for lo, hi, c in mats:
        m.fill(body & (n > lo) & (n <= hi), c)


# ------------------------------------------------------------------ cities
def raccoon(pose):
    """Grey, masked, ringed tail. _s up on its haunches with something in its paws."""
    m = V.Model(34, 16, 22)
    X, Y, Z = m._grid()
    ph = phase(pose)
    c, dk, pale = "steel2", "umbra_black", "ivory2"
    if pose == "_s":
        tube(m, ((-2.6, 0, 3.2), (-1.4, 0, 6.0), (0.4, 0, 9.4)), (3.4, 3.2, 2.2), c)
        for sd in (-1, 1):
            m.ellipsoid((-0.8, sd * 2.4, 2.1), (2.7, 1.4, 2.1), c)
            m.ellipsoid((2.0, sd * 2.4, 0.6), (1.7, 0.8, 0.6), dk)
            tube(m, ((0.8, sd * 2.0, 8.6), (3.0, sd * 2.0, 6.6), (4.3, sd * 0.7, 7.6)), (1.05, 0.85, 0.7), dk)
        m.fill((m.g == M[c]) & (X > 0.6 - (Z - 6) * -0.25) & (np.abs(Y) < 1.9) & (Z < 9), pale)
        m.ellipsoid((5.0, 0, 7.9), (1.0, 1.1, 0.9), "war_red")
        h = (1.8, 0, 12.3)
        tl = [(-4.6 - 0.95 * k, 0.1 * k * k * 0.4, 1.6) for k in range(10)]
    else:
        bob = 0.0 if ph is None else 0.25 * math.cos(ph * 2)
        legs(m, ph, 3.4, -4.0, 1.7, 4.4 + bob, 0.8, 1.9, c, dk, 1.1)
        tube(m, ((-4.6, 0, 6.2 + bob), (-1.4, 0, 6.9 + bob), (3.6, 0, 5.8 + bob)), (2.8, 3.2, 2.4), c)
        m.bar((3.8, 0, 6.0 + bob), (6.4, 0, 7.0 + bob), 2.2, c, r2=1.8)
        h = (7.0, 0, 7.2 + bob)
        tl = [(-6.8 - 0.95 * k, 0, 6.0 - 0.32 * k) for k in range(10)]
    speckle(m, c, [(0.62, 1, "steel"), (-1, 0.33, "opt_iron")], 1.3, 3)
    for i, (a, b) in enumerate(zip(tl, tl[1:])):
        m.bar(a, b, 1.35 if i < 7 else 1.05, dk if i % 2 else c)
    m.ellipsoid(h, (2.2, 2.35, 2.0), c)
    m.bar((h[0] + 1.2, 0, h[2] - 0.7), (h[0] + 3.4, 0, h[2] - 1.2), 1.15, pale, r2=0.65)
    m.dot(h[0] + 3.8, 0, h[2] - 0.9, "dark", 0.55)
    X, Y, Z = m._grid()
    near = (m.g > 0) & ((X - h[0]) ** 2 + (Y) ** 2 + (Z - h[2]) ** 2 < 9)
    m.fill(near & (X > h[0] + 0.7) & (Z > h[2] + 0.8) & (Z < h[2] + 1.5), pale)
    m.fill(near & (X > h[0] + 0.3) & (np.abs(Y) > 0.6) & (np.abs(Z - h[2] - 0.1) < 0.75), dk)
    for sd in (-1, 1):
        m.bar((h[0] - 0.7, sd * 1.6, h[2] + 1.3), (h[0] - 0.9, sd * 2.0, h[2] + 2.5), 0.8, c, r2=0.6)
        m.dot(h[0] - 0.9, sd * 2.0, h[2] + 2.9, pale, 0.5)
        m.dot(h[0] + 1.75, sd * 1.1, h[2] + 0.3, "dark", 0.4)
    return m


def squirrel(pose):
    m = V.Model(26, 12, 20)
    X, Y, Z = m._grid()
    c, pale = "rust2", "ivory"
    if pose == "_s":                                   # upright over a nut, tail up its back
        tube(m, ((-1.4, 0, 2.6), (-0.6, 0, 4.6), (0.8, 0, 6.8)), (2.5, 2.3, 1.6), c)
        for sd in (-1, 1):
            m.ellipsoid((-0.2, sd * 1.7, 1.7), (2.1, 1.0, 1.7), c)
            m.ellipsoid((1.8, sd * 1.7, 0.45), (1.4, 0.55, 0.45), "rust")
            tube(m, ((1.2, sd * 1.3, 6.0), (2.7, sd * 1.2, 5.0), (3.4, sd * 0.5, 5.8)), (0.7, 0.55, 0.45), c)
        m.fill((m.g == M[c]) & (X > 0.7) & (np.abs(Y) < 1.2) & (Z < 6.6) & (Z > 1.2), pale)
        m.ellipsoid((3.8, 0, 6.1), (0.75, 0.8, 0.8), "bark")
        h = (2.0, 0, 8.9)
        tl = [(-3.0, 0, 1.6), (-4.8, 0, 3.0), (-5.6, 0, 5.4), (-5.4, 0, 7.8), (-5.0, 0, 9.8), (-5.6, 0, 11.6), (-7.0, 0, 12.6)]
    else:
        ph = phase(pose)
        legs(m, ph, 2.4, -2.6, 1.2, 2.6, 0.6, 1.6, c, "rust", 0.9)
        tube(m, ((-3.0, 0, 3.6), (0, 0, 4.0), (2.8, 0, 3.8)), (2.1, 2.0, 1.6), c)
        m.fill((m.g == M[c]) & (Z < 2.8) & (np.abs(Y) < 1.2), pale)
        h = (4.8, 0, 5.2)
        tl = [(-4.4, 0, 3.8), (-6.4, 0, 4.4), (-8.4, 0, 5.4), (-10.0, 0, 5.8), (-11.4, 0, 5.4)]
    rr = [0.9, 1.5, 2.0, 2.2, 2.0, 1.6, 0.9][:len(tl)]
    tube(m, tl, rr, "rust")
    speckle(m, "rust", [(0.6, 1, "wood_warm")], 0.9, 8)
    m.ellipsoid(h, (1.75, 1.5, 1.45), c)
    m.bar((h[0] + 0.8, 0, h[2] - 0.4), (h[0] + 2.0, 0, h[2] - 0.7), 0.85, pale, r2=0.5)
    m.dot(h[0] + 2.3, 0, h[2] - 0.5, "dark", 0.38)
    eyes(m, h, 0.7, 1.2, 0.3, 0.5)
    for sd in (-1, 1):
        m.bar((h[0] - 0.5, sd * 0.95, h[2] + 1.0), (h[0] - 0.8, sd * 1.2, h[2] + 2.7), 0.6, c, r2=0.3)
    return m


def duck(pose, hen=False):
    """On the water (z 0 is the surface); pose "" stands on its feet."""
    m = V.Model(24, 12, 16)
    X, Y, Z = m._grid()
    body, breast, hood = ("wood_warm2", "wood_warm", "bark") if hen else ("radiator", "bark", "atlas_green2")
    up = 0.0 if pose == "_swim" else 2.8
    if up:
        for sd in (-1, 1):
            dx, dz = go(pose, sd > 0, 1.5)
            m.bar((-0.2, sd * 1.2, 3.0), (dx, sd * 1.3, 0.5 + dz), 0.42, "orange2")
            m.box(-0.3 + dx, min(sd * 0.6, sd * 2.0), dz, 2.2 + dx, max(sd * 0.6, sd * 2.0), 0.5 + dz, "orange2")
    q = (X / 5.4) ** 2 + (Y / 2.9) ** 2 + ((Z - 1.4 - up - np.clip(-X - 2.5, 0, 9) * 0.35) / 2.5) ** 2 < 1
    m.fill(q, body)
    m.fill(q & (X > 2.0), breast)
    m.fill(q & (X < -3.4), "umbra_black" if not hen else "ivory2")
    for sd in (-1, 1):
        w = ((X + 0.8) / 4.0) ** 2 + ((Y - sd * 2.2) / 1.1) ** 2 + ((Z - 2.6 - up) / 1.5) ** 2 < 1
        m.fill(w, "steel" if not hen else "bark")
        m.fill(w & (X < -1.6) & (X > -2.9) & (Z < 3.0 + up), "blue2")
    h = (4.6, 0, 6.4 + up)
    m.bar((3.4, 0, 2.6 + up), h, 1.35, breast if hen else hood, r2=1.2)
    if not hen:
        m.fill((m.g == M[hood]) & (Z > 3.5 + up) & (Z < 4.1 + up), "ivory")
    m.ellipsoid(h, (1.8, 1.45, 1.5), hood)
    m.fill((m.g > 0) & (X > h[0] + 1.3) & (X < h[0] + 3.7) & (np.abs(Y) < 0.9) & (np.abs(Z - h[2] + 0.5) < 0.5), 0)
    m.box(h[0] + 1.3, -0.8, h[2] - 0.9, h[0] + 3.4, 0.8, h[2] - 0.1, "opt_yellow2")
    eyes(m, h, 0.7, 1.25, 0.35, 0.38)
    if not hen:
        m.bar((-4.6, 0, 3.6 + up), (-4.2, 0, 4.9 + up), 0.45, "umbra_black")
    m.soft = False
    return m


def duckling(pose):
    m = V.Model(12, 8, 9)
    X, Y, Z = m._grid()
    m.ellipsoid((-0.4, 0, 1.2), (2.6, 1.7, 1.7), "gold")
    m.ellipsoid((1.5, 0, 3.5), (1.3, 1.2, 1.2), "gold")
    m.fill((m.g > 0) & (X < 0.2) & (Z > 1.6) & (np.abs(Y) < 1.3), "ochre2")
    m.bar((2.4, 0, 3.2), (3.3, 0, 3.1), 0.42, "deck")
    eyes(m, (1.5, 0, 3.5), 0.6, 0.95, 0.3, 0.36)
    m.soft = False
    return m


# ---------------------------------------------------------------- stations
def ferret(pose):
    m = V.Model(36, 12, 16)
    X, Y, Z = m._grid()
    c, dk, pale = "fabric_oat2", "bark2", "ivory"
    if pose == "_z":                                    # curled up, nose on its tail
        tube(m, [(3.3 * math.cos(a), 2.7 * math.sin(a), 1.7) for a in np.linspace(0.6, 5.2, 13)], [1.4 + 0.4 * math.sin(k / 12 * math.pi) for k in range(13)], c)
        speckle(m, c, [(0.72, 1, "ivory2"), (-1, 0.22, "ter_path")], 1.0, 4)
        tail(m, [(4.0 * math.cos(a), 3.3 * math.sin(a), 0.9) for a in np.linspace(5.0, 7.0, 8)], 0.75, dk)
        h = (2.9, 1.7, 2.3)
        m.ellipsoid(h, (1.6, 1.4, 1.2), pale)
        m.ellipsoid((h[0] + 0.5, h[1] - 1.2, h[2] - 0.2), (0.7, 0.8, 0.6), dk)
        return m
    if pose == "_s":                                    # stood up to look round
        tube(m, ((-3.0, 0, 2.0), (-1.2, 0, 3.6), (0.2, 0, 7.4), (0.5, 0, 10.2)), (1.8, 2.0, 1.6, 1.3), c)
        for sd in (-1, 1):
            m.ellipsoid((-1.6, sd * 1.4, 1.2), (1.7, 0.8, 1.2), dk)
            m.ellipsoid((0.2, sd * 1.4, 0.45), (1.3, 0.55, 0.45), dk)
            tube(m, ((0.9, sd * 1.1, 8.0), (2.2, sd * 1.0, 6.9), (2.4, sd * 0.8, 6.0)), (0.7, 0.6, 0.5), dk)
        h = (1.4, 0, 11.2)
        tl = [(-4.4 - 0.9 * k, 0, 0.95) for k in range(8)]
    else:
        ph = phase(pose)
        legs(m, ph, 4.4, -4.8, 1.05, 2.4, 0.62, 1.4, dk, dk, 0.8)
        tube(m, ((-5.6, 0, 3.4), (-2.6, 0, 5.0), (1.2, 0, 4.0), (4.8, 0, 3.6), (7.0, 0, 5.0)), (1.6, 1.8, 1.65, 1.6, 1.15), c)
        h = (8.0, 0, 5.4)
        tl = [(-6.6 - 0.9 * k, 0, 3.2 - 0.2 * k) for k in range(9)]
    speckle(m, c, [(0.72, 1, "ivory2"), (-1, 0.22, "ter_path")], 1.0, 4)
    tail(m, tl, 0.8, dk)
    m.ellipsoid(h, (1.7, 1.35, 1.25), pale)
    m.bar((h[0] + 0.9, 0, h[2] - 0.3), (h[0] + 2.2, 0, h[2] - 0.5), 0.8, pale, r2=0.5)
    m.dot(h[0] + 2.6, 0, h[2] - 0.4, "fabric_rust", 0.4)
    X, Y, Z = m._grid()
    m.fill((m.g == M[pale]) & (X > h[0] + 0.2) & (X < h[0] + 1.3) & (Z > h[2] - 0.35) & (Z < h[2] + 0.7) & (np.abs(Y) > 0.35), dk)
    eyes(m, h, 0.95, 1.05, 0.25, 0.34)
    for sd in (-1, 1):
        m.dot(h[0] - 0.6, sd * 1.15, h[2] + 0.95, pale, 0.6)
    m.fill((m.g > 0) & (X > h[0] - 2.2) & (X < h[0] - 1.2) & (np.abs(Z - h[2]) < 2) & (pose != "_s"), "teal2")      # a crew collar
    if pose == "_s":
        m.fill((m.g > 0) & (np.abs(Z - 9.4) < 0.45), "teal2")
    return m


def tortoise(pose):
    m = V.Model(26, 18, 13)
    X, Y, Z = m._grid()
    skin, skin2 = "ore_grey", "rock1"
    shut = pose == "_z"                                 # drawn in
    for x, sd in ((3.6, -1), (3.6, 1), (-3.8, -1), (-3.8, 1)):
        dx, dz = go(pose, (sd > 0) == (x > 0), 1.4)
        if shut:
            m.ellipsoid((x, sd * 3.4, 1.4), (1.3, 1.2, 1.1), skin2)
        else:
            m.bar((x, sd * 3.0, 2.8), (x + 0.9 + dx, sd * 4.6, 0.9 + dz), 1.35, skin2, r2=1.15)
    q = (X / 6.8) ** 2 + (Y / 5.2) ** 2 + ((Z - 2.4) / 5.6) ** 2
    dome = (q < 1) & (Z > 2.0)
    m.fill(dome, "ochre2")
    # plates: a ridge row and a row down each side, each ringed
    u = X / 6.8
    k = np.round(X / 3.1)
    mid = np.abs(Y) < 2.1
    ex = np.abs(X - k * 3.1)
    k2 = np.floor(X / 3.1) + 0.5
    ex2 = np.abs(X - k2 * 3.1)
    seam = (mid & (ex > 1.2)) | (~mid & (ex2 > 1.2)) | (np.abs(np.abs(Y) - 2.1) < 0.3)
    m.fill(dome & seam, "bark2")
    m.fill(dome & ((mid & (ex < 0.55) & (np.abs(Y) < 1.0)) | (~mid & (ex2 < 0.55) & (Z > 4.0) & (Z < 5.4))), "ochre")
    m.fill((q < 1.12) & (Z > 1.6) & (Z < 2.7), "bark")
    m.fill((q < 0.9) & (Z > 1.2) & (Z < 1.8), "ivory2")
    if shut:
        m.ellipsoid((5.9, 0, 2.4), (1.2, 1.3, 1.1), skin)
        return m
    h = (8.8, 0, 4.4) if pose != "_e" else (9.0, 0, 1.7)
    m.bar((5.4, 0, 3.0), h, 1.15, skin, r2=1.0)
    m.ellipsoid(h, (1.7, 1.35, 1.25), skin)
    m.dot(h[0] + 1.4, 0, h[2] - 0.5, skin2, 0.8)
    eyes(m, h, 0.6, 1.1, 0.35, 0.36)
    m.bar((-6.4, 0, 2.2), (-7.8, 0, 1.4), 0.6, skin2, r2=0.3)
    return m


# ---------------------------------------------------------------- outposts
def goat(pose, ibex=False):
    m = V.Model(40, 18, 30)
    X, Y, Z = m._grid()
    ph = phase(pose)
    c, pale, dk = ("fabric_oat2", "ivory", "bark2") if ibex else ("ivory", "ivory2", "smoke")
    G = 7.4 if ibex else 6.4
    legs(m, ph, 4.6, -5.0, 1.9, G, 0.85, 2.4, c, dk, 1.2)
    zb = G + 1.8
    tube(m, ((-5.2, 0, zb + 0.2), (-0.6, 0, zb - 0.1), (4.4, 0, zb + 0.4)), (3.0, 3.35, 3.1), c)
    n = noise(m, 1.4, 9)
    b = m.g == M[c]
    if ibex:
        m.fill(b & (n > 0.6), "wood_warm")
        m.fill(b & (Z < zb - 1.6) & (Z > G - 1.2), pale)
        m.fill(b & (np.abs(Z - zb + 1.3) < 0.5) & (np.abs(X) < 5.5), dk)
        m.fill(b & (Z < 3.4) & (n > 0.3), dk)
    else:                                              # patches and a shaggy skirt
        big = noise(m, 4.2, 21)
        m.fill(b & (big > 0.56), "wood_warm2")
        m.fill((np.abs(X) < 5.6) & (np.abs(Y) > 1.6) & (np.abs(Y) < 3.1) & (Z < zb - 1.5) & (Z > zb - 4.2 - n) & (n > 0.4) & (m.g == 0), pale)
    h = (10.0, 0, 3.6) if pose == "_e" else (8.8, 0, zb + 6.0)
    m.bar((5.0, 0, zb + 1.2), h, 2.3, c, r2=1.6)
    m.ellipsoid(h, (2.0, 1.6, 1.75), c)
    e = (h[0] + 3.4, 0, h[2] - 1.7)
    m.bar((h[0] + 0.8, 0, h[2] - 0.4), e, 1.4, c, r2=0.95)
    m.dot(e[0] + 0.5, 0, e[2], dk, 0.7)
    eyes(m, h, 1.2, 1.35, 0.25, 0.42)
    for sd in (-1, 1):
        m.bar((h[0] - 0.4, sd * 1.4, h[2] + 0.4), (h[0] - 1.0, sd * 3.7, h[2] - 0.3), 0.75, pale if ibex else "wood_warm2", r2=0.4)
        R, turn, r0 = (4.3, 2.4, 0.95) if ibex else (3.6, 1.5, 0.75)
        a = [(h[0] - 0.3 - R + R * math.cos(t), sd * (0.85 + t * (0.75 if ibex else 0.5)), h[2] + 1.0 + R * math.sin(t)) for t in np.linspace(0, turn, 10)]
        for i, (p, q) in enumerate(zip(a, a[1:])):
            m.bar(p, q, r0 * (1 - i * 0.07), "ore_grey" if i % 2 or not ibex else "rock1")
    m.bar((e[0] - 0.7, 0, e[2] - 0.6), (e[0] - 1.1, 0, e[2] - 2.9), 0.65, pale if not ibex else dk, r2=0.3)      # beard
    m.bar((-7.8, 0, zb + 1.4), (-9.4, 0, zb + 2.4), 0.85, dk if ibex else c, r2=0.5)
    if not ibex:
        X, Y, Z = m._grid()
        t = (X - 5.0) * 0.55 + (Z - zb - 1.2) * 0.83
        if pose != "_e":
            m.fill((m.g > 0) & (np.abs(t - 3.2) < 0.45) & (X < 9.6) & (X > 4), "fabric_rust")
            m.dot(8.9, 0, zb + 1.9, "brass", 0.75)
    return m


def pig(pose):
    m = V.Model(36, 16, 18)
    m.book = "fish2"
    X, Y, Z = m._grid()
    ph = phase(pose)
    c, dk = "f2_rose2", "bark2"
    down = pose == "_l"
    zb = 2.9 if down else 6.4
    if down:
        for sd in (-1, 1):
            tube(m, ((4.2, sd * 2.4, 1.6), (7.0, sd * 2.8, 0.7)), (1.3, 0.8), c)
            m.ellipsoid((-5.0, sd * 3.0, 1.6), (2.8, 1.2, 1.6), c)
    else:
        legs(m, ph, 4.4, -4.8, 1.9, 4.0, 0.95, 1.8, c, dk, 0.7)
    tube(m, ((-5.0, 0, zb), (0, 0, zb - 0.1), (4.4, 0, zb + 0.2)), (3.4, 3.8, 3.3), c)
    h = (8.6, 0, zb + (0.6 if pose != "_e" else -2.6))
    m.bar((4.6, 0, zb + 0.5), h, 3.0, c, r2=2.2)
    m.bar(h, (h[0] + 2.9, 0, h[2] - 0.9), 2.1, c, r2=1.35)
    big = noise(m, 3.4, 12)
    body = m.g == M[c]
    m.fill(body & (big > 0.58), "smoke")
    m.fill(body & (np.abs(X - 3.2) < 1.5), "fabric_oat")            # a saddle band
    m.cylinder((h[0] + 3.2, 0, h[2] - 0.9), 1.4, 0.9, "x", "f2_rose")
    for sd in (-1, 1):
        m.dot(h[0] + 3.8, sd * 0.55, h[2] - 0.9, "dark", 0.36)
        m.dot(h[0] + 1.1, sd * 1.65, h[2] + 0.8, "dark", 0.44)
        m.bar((h[0] - 0.5, sd * 1.5, h[2] + 1.7), (h[0] + 1.5, sd * 2.3, h[2] + 2.1), 1.0, "smoke", r2=0.5)
    m.bar((-8.2, 0, zb + 0.8), (-9.2, 0.5, zb + 1.8), 0.45, c)
    m.bar((-9.2, 0.5, zb + 1.8), (-9.9, -0.2, zb + 1.0), 0.42, c)
    return m


# ----------------------------------------------------------- dry and rocky
def meerkat(pose):
    m = V.Model(26, 10, 18)
    X, Y, Z = m._grid()
    c, pale, dk = "wood_warm", "fabric_oat", "bark2"
    if pose == "_s":                                    # on guard
        tube(m, ((-0.8, 0, 2.4), (-0.4, 0, 5.4), (0.0, 0, 9.0)), (1.9, 1.9, 1.35), c)
        for sd in (-1, 1):
            tube(m, ((-0.6, sd * 1.2, 2.4), (0.3, sd * 1.3, 1.0), (1.4, sd * 1.3, 0.45)), (1.0, 0.65, 0.5), c)
            tube(m, ((0.7, sd * 1.35, 8.0), (1.4, sd * 1.45, 6.0), (1.9, sd * 0.8, 4.8)), (0.65, 0.55, 0.45), c)
        m.fill((m.g == M[c]) & (X > 0.45) & (np.abs(Y) < 1.2) & (Z > 2.2), pale)
        h = (0.6, 0, 11.0)
        tl = [(-2.0 - 0.9 * k, 0, max(0.6, 1.6 - 0.4 * k)) for k in range(8)]
    else:
        ph = phase(pose)
        legs(m, ph, 2.6, -2.8, 1.0, 3.0, 0.55, 1.5, c, dk, 0.9)
        tube(m, ((-3.2, 0, 4.0), (0, 0, 4.4), (3.0, 0, 4.0)), (1.7, 1.75, 1.45), c)
        h = (5.2, 0, 5.4)
        tl = [(-4.4 - 0.85 * k, 0, 4.2 + 0.25 * k) for k in range(8)]
    m.fill((m.g == M[c]) & (X < -0.5) & (np.mod(X * (pose != "_s") + Z * (pose == "_s"), 1.7) < 0.55), "wood_warm2")
    tail(m, tl, 0.6, c, dk)
    m.ellipsoid(h, (1.5, 1.35, 1.35), pale)
    X, Y, Z = m._grid()
    m.fill((m.g == M[pale]) & (Z > h[2] + 0.5) & (np.abs(X - h[0]) < 2), c)
    m.bar((h[0] + 0.8, 0, h[2] - 0.2), (h[0] + 2.3, 0, h[2] - 0.45), 0.75, pale, r2=0.45)
    m.dot(h[0] + 2.6, 0, h[2] - 0.35, "dark", 0.42)
    for sd in (-1, 1):
        m.dot(h[0] + 0.85, sd * 0.95, h[2] + 0.3, dk, 0.62)
        m.dot(h[0] + 1.15, sd * 1.05, h[2] + 0.35, "dark", 0.35)
        m.dot(h[0] - 0.4, sd * 1.4, h[2] + 0.35, dk, 0.5)
    return m


# ------------------------------------------------------------ wet and warm
def capybara(pose):
    m = V.Model(36, 16, 20)
    X, Y, Z = m._grid()
    ph = phase(pose)
    c = "wood_warm2"
    sit = pose == "_l"
    zb = 3.6 if sit else 7.0
    if sit:
        for sd in (-1, 1):
            m.ellipsoid((-4.4, sd * 2.8, 1.7), (2.7, 1.3, 1.7), c)
            tube(m, ((4.0, sd * 2.0, 2.0), (6.6, sd * 2.2, 0.7)), (1.2, 0.8), "bark")
    else:
        legs(m, ph, 4.0, -4.8, 1.9, 4.2, 0.95, 1.9, c, "bark2", 0.8)
    tube(m, ((-5.2, 0, zb - 0.2), (-1.0, 0, zb), (4.2, 0, zb)), (3.6, 3.9, 3.2), c)
    h = (8.0, 0, zb + 3.2)
    m.bar((4.0, 0, zb + 0.8), h, 2.9, c, r2=2.2)
    m.box(h[0] - 0.4, -1.8, h[2] - 2.2, h[0] + 3.9, 1.8, h[2] + 1.4, c)        # the square muzzle
    speckle(m, c, [(0.6, 1, "wood_warm"), (-1, 0.33, "bark")], 1.2, 6)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (X > h[0] + 3.0), "bark2")
    m.fill((m.g > 0) & (X > h[0] + 2.0) & (Z < h[2] - 1.4), "wood_warm")
    for sd in (-1, 1):
        m.dot(h[0] + 0.5, sd * 1.95, h[2] + 0.7, "dark", 0.5)
        m.dot(h[0] + 3.8, sd * 0.7, h[2] + 0.7, "dark", 0.4)
        m.ellipsoid((h[0] - 1.6, sd * 1.8, h[2] + 1.9), (0.55, 0.45, 0.6), "bark2")
    return m


def soaking(pose):
    """A capybara standing in water to its belly: what shows above it."""
    m = capybara("")
    k = round(5 * S)
    m.g[:, :, :-k] = m.g[:, :, k:]
    m.g[:, :, -k:] = 0
    return m


def monkey(pose):
    """_s sitting with fruit, bare name on all fours, tail up in a hook."""
    m = V.Model(34, 14, 24)
    X, Y, Z = m._grid()
    c, skin, pale = "bark2", "wood_warm", "fabric_oat2"
    if pose == "_s":
        tube(m, ((-1.6, 0, 2.8), (-0.8, 0, 5.6), (0.4, 0, 8.4)), (2.6, 2.4, 2.0), c)
        for sd in (-1, 1):
            tube(m, ((-1.0, sd * 1.8, 2.0), (1.8, sd * 2.7, 4.2), (2.6, sd * 2.5, 0.8)), (1.25, 0.9, 0.7), c)
            m.ellipsoid((3.4, sd * 2.5, 0.5), (1.4, 0.7, 0.5), skin)
        tube(m, ((0.6, -1.8, 8.0), (2.2, -2.7, 5.6), (3.4, -2.6, 5.0)), (1.0, 0.8, 0.65), c)
        tube(m, ((0.6, 1.8, 8.0), (2.8, 2.2, 6.6), (3.8, 0.8, 8.4)), (1.0, 0.8, 0.65), c)
        m.ellipsoid((4.6, 0.6, 8.9), (1.0, 0.95, 0.95), "orange")
        m.fill((m.g == M[c]) & (X > 0.6) & (np.abs(Y) < 1.3) & (Z > 3) & (Z < 8), pale)
        h = (1.2, 0, 11.6)
        tl = [(-3.8, 0, 1.2), (-6.0, 0.4, 0.9), (-8.2, 1.4, 0.9), (-9.6, 3.0, 0.9), (-8.8, 4.4, 0.9), (-7.4, 3.8, 0.9)]
    else:
        ph = phase(pose)
        legs(m, ph, 3.4, -3.8, 1.5, 5.6, 0.8, 2.2, c, skin, 1.4)
        tube(m, ((-4.0, 0, 7.4), (0, 0, 7.4), (3.6, 0, 7.6)), (2.1, 2.1, 2.1), c)
        h = (6.4, 0, 9.6)
        tl = [(-5.6, 0, 8.0), (-8.0, 0, 9.4), (-9.4, 0, 12.0), (-9.4, 0, 15.0), (-8.0, 0, 16.6), (-6.4, 0, 15.8)]
    tube(m, tl, (0.85, 0.8, 0.75, 0.7, 0.65, 0.6), c)
    m.ellipsoid(h, (2.0, 2.0, 1.95), c)
    m.ellipsoid((h[0] + 1.0, 0, h[2] - 0.1), (1.3, 1.6, 1.4), pale)
    m.ellipsoid((h[0] + 1.9, 0, h[2] - 0.7), (0.95, 1.0, 0.7), skin)
    X, Y, Z = m._grid()
    m.fill((m.g == M[pale]) & (Z > h[2] + 0.75) & (np.abs(Y) < 0.5), c)
    eyes(m, h, 2.05, 0.75, 0.3, 0.42)
    for sd in (-1, 1):
        m.ellipsoid((h[0] - 0.1, sd * 2.1, h[2]), (0.6, 0.55, 0.8), skin)
    return m


def wader(pose, pink=False):
    """Heron (grey, straight bill, crest) and flamingo (pink, bent bill, one leg up)."""
    m = V.Model(34, 14, 36)
    X, Y, Z = m._grid()
    c, c2, dk, lg = ("", "", "umbra_black", "f2_rose") if pink else ("vapour2", "steel", "corv_navy", "ochre2")
    if pink:
        m.book = "fish2"
        c, c2 = "f2_rose2", "f2_rose2"
    G = 11.0 if pink else 9.5
    zb = G + 2.6
    dx, dz = go(pose, 0, 2.6)
    m.bar((0.4, -0.8, zb - 1.6), (-0.3 + dx * 0.4, -0.8, G * 0.52 + dz), 0.5, lg)
    m.bar((-0.3 + dx * 0.4, -0.8, G * 0.52 + dz), (0.4 + dx, -0.8, 0.4 + dz), 0.42, lg)
    for q in (-1.1, 0, 1.1):
        m.bar((0.3 + dx, -0.8, 0.3 + dz), (2.2 + dx, -0.8 + q, 0.3 + dz), 0.33, lg)
    if pink and pose == "":                           # the other tucked up
        m.bar((0.4, 0.9, zb - 1.6), (2.6, 0.9, zb - 4.4), 0.5, lg)
        m.bar((2.6, 0.9, zb - 4.4), (-1.0, 0.9, zb - 5.2), 0.42, lg)
    else:
        dx, dz = go(pose, 1, 2.6)
        rest = -1.6 if phase(pose) is None else 0.4
        m.bar((0.2, 0.9, zb - 1.6), (-0.6 + dx * 0.4, 0.9, G * 0.52 + dz), 0.5, lg)
        m.bar((-0.6 + dx * 0.4, 0.9, G * 0.52 + dz), (rest + dx, 0.9, 0.4 + dz), 0.42, lg)
        for q in (-1.1, 0, 1.1):
            m.bar((rest + dx, 0.9, 0.3 + dz), (rest + 1.8 + dx, 0.9 + q, 0.3 + dz), 0.33, lg)
    tube(m, ((-4.6, 0, zb - 0.6), (-0.6, 0, zb), (2.6, 0, zb + 0.9)), (1.2, 2.7, 1.9), c2)
    for sd in (-1, 1):
        w = ((X + 1.3) / 4.8) ** 2 + ((Y - sd * 1.9) / 1.2) ** 2 + ((Z - zb - 0.5 - (X + 1) * 0.16) / 2.2) ** 2 < 1
        m.fill(w, c)
        m.fill(w & (Z < zb - 0.3 + (X + 1) * 0.3), dk if not pink else "f2_rose")
        m.bar((-4.0, sd * 1.3, zb), (-6.6, sd * 0.4, zb - 1.0), 0.8, dk, r2=0.4)
    # the neck, an S
    if pose == "_e":
        nk = [(3.0, 0, zb + 1.0), (5.6, 0, zb + 1.6), (7.6, 0, zb - 1.6), (8.4, 0, zb - 5.6), (9.0, 0, 4.0)]
    else:
        nk = [(2.8, 0, zb + 1.0), (5.2, 0, zb + 2.0), (5.6, 0, zb + 4.4), (3.6, 0, zb + 7.4), (2.8, 0, zb + 10.6), (4.4, 0, zb + 12.8)]
        nk = nk if pink else [(2.8, 0, zb + 1.0), (4.9, 0, zb + 2.4), (4.6, 0, zb + 4.6), (3.0, 0, zb + 6.8), (2.8, 0, zb + 9.4), (4.2, 0, zb + 11.4)]
    tube(m, nk, (1.4, 1.1, 0.88, 0.8, 0.78, 0.85), c2 if pink else "helix_white2")
    h = nk[-1]
    m.ellipsoid(h, (1.5, 1.05, 1.1), c2 if pink else "helix_white")
    dn = 1.0 if pose == "_e" else 0.0
    if pink:
        a = (h[0] + 2.0 - dn * 0.6, 0, h[2] - 0.6 - dn * 0.6)
        m.bar((h[0] + 1.0, 0, h[2]), a, 0.8, "ivory", r2=0.75)
        m.bar(a, (a[0] + 0.5 - dn, 0, a[2] - 2.0), 0.75, dk, r2=0.4)
    else:
        m.bar((h[0] + 1.0, 0, h[2]), (h[0] + 5.4 - dn * 2, 0, h[2] - 0.5 - dn * 3), 0.62, "opt_yellow2", r2=0.3)
        for sd in (-1, 1):
            m.bar((h[0] + 0.6, sd * 0.85, h[2] + 0.5), (h[0] - 1.4, sd * 0.6, h[2] + 0.7), 0.42, dk)
        m.bar((h[0] - 1.2, 0, h[2] + 0.6), (h[0] - 3.8, 0, h[2] - 0.3), 0.42, dk)
        m.bar((3.6, 0, zb - 0.2), (4.0, 0, zb - 2.2), 0.7, "helix_white2", r2=0.3)
    eyes(m, h, 0.7, 0.85, 0.2, 0.32, "opt_yellow" if not pink else "dark")
    m.soft = False
    return m


def turtle(pose):
    m = V.Model(34, 26, 11)
    X, Y, Z = m._grid()
    sk = "ter_grass3"
    for sd in (-1, 1):                                  # long flippers, short hind ones
        dx, dz = go(pose, 0, 2.6)                       # hauls itself along, both sides at once
        tube(m, ((4.0, sd * 3.6, 1.6), (4.6 + dx * 0.6, sd * 7.0, 1.4 + dz), (1.2 + dx * 1.4, sd * 10.2, 0.6 + dz * 0.6)), (1.5, 1.35, 0.7), sk)
        tube(m, ((-5.0, sd * 3.0, 1.2), (-7.6 - dx * 0.4, sd * 4.6, 0.6)), (1.3, 0.7), sk)
    X, Y, Z = m._grid()
    m.fill((m.g == M[sk]) & (np.mod(np.floor(X * 1.0) + np.floor(Y * 1.0), 2) == 0), "ter_moss")
    w = 5.8 * np.sqrt(np.clip(1 - ((X - 0.8) / 7.6) ** 2, 0, 1)) * np.where(X < 0, 1 + X * 0.045, 1)
    q = (np.abs(Y) / np.maximum(w, 0.01)) ** 2 + ((Z - 1.2) / 4.0) ** 2
    s = (q < 1) & (w > 0.6) & (Z > 1.0)
    m.fill(s, "ochre2")
    ex, ey = np.abs(X - np.round(X / 3) * 3), np.abs(np.abs(Y) - 2.0)
    m.fill(s & ((ex > 1.2) | (ey < 0.35)), "bark2")
    m.fill(s & (ex < 0.5) & (np.abs(Y) < 0.9), "ochre")
    m.fill(s & (Z < 1.9), "ochre")
    h = (10.2, 0, 2.8)
    m.bar((6.4, 0, 2.0), h, 1.4, sk, r2=1.2)
    m.ellipsoid(h, (2.0, 1.55, 1.4), sk)
    m.fill((m.g == M[sk]) & (X > 9.4) & (Z > 3.0) & (np.abs(Y) < 1.2), "ter_moss")
    m.dot(h[0] + 1.8, 0, h[2] - 0.4, "ivory2", 0.7)
    eyes(m, h, 0.8, 1.35, 0.3, 0.42)
    return m


# ------------------------------------------------------------ green country
def otter(pose):
    """_swim floats on its back (z 0 is the surface)."""
    m = V.Model(38, 12, 16)
    X, Y, Z = m._grid()
    c, pale = "bark", "fabric_oat2"
    if pose == "_swim":
        tube(m, ((-5.4, 0, 0.6), (0, 0, 0.8), (5.0, 0, 1.0)), (1.8, 2.6, 2.0), c)
        m.fill((m.g == M[c]) & (Z > 1.9) & (np.abs(Y) < 1.6), pale)
        for sd in (-1, 1):
            tube(m, ((3.4, sd * 1.7, 2.4), (1.8, sd * 1.5, 3.7), (2.4, sd * 0.5, 4.2)), (0.8, 0.65, 0.6), c)
            m.bar((-5.6, sd * 1.2, 1.4), (-7.6, sd * 1.9, 2.8), 0.8, "bark2", r2=0.7)
        m.ellipsoid((2.6, 0, 4.7), (0.95, 0.8, 0.6), "rock_ice")
        h = (7.4, 0, 2.6)
        m.ellipsoid(h, (1.9, 1.8, 1.7), c)
        m.ellipsoid((h[0] - 0.5, 0, h[2] + 1.1), (1.3, 1.3, 0.9), pale)
        m.dot(h[0] - 0.7, 0, h[2] + 2.1, "dark", 0.55)
        eyes(m, h, 0.3, 0.95, 1.5, 0.4)
        tail(m, [(-7.0 - 1.0 * k, 0, 0.6) for k in range(8)], 0.95, c)
        return m
    ph = phase(pose)
    legs(m, ph, 4.0, -4.6, 1.4, 2.6, 0.8, 1.6, c, "bark2", 0.8)
    tube(m, ((-5.0, 0, 4.2), (-1.4, 0, 5.0), (3.6, 0, 4.4), (6.0, 0, 6.2)), (2.2, 2.4, 2.1, 1.6), c)
    m.fill((m.g == M[c]) & (Z < 3.6) & (np.abs(Y) < 1.4) & (Z > 2), pale)
    h = (7.4, 0, 7.0)
    m.ellipsoid(h, (2.0, 1.75, 1.55), c)
    m.ellipsoid((h[0] + 1.4, 0, h[2] - 0.6), (1.1, 1.3, 0.85), pale)
    m.fill((m.g == M[c]) & (X > 5.2) & (Z < h[2] - 1.0), pale)
    m.dot(h[0] + 2.4, 0, h[2] - 0.1, "dark", 0.55)
    eyes(m, h, 1.2, 1.15, 0.55, 0.4)
    for sd in (-1, 1):
        m.dot(h[0] - 0.7, sd * 1.6, h[2] + 0.6, "bark2", 0.6)
    tube(m, ((-6.4, 0, 4.0), (-9.6, 0, 2.6), (-14.0, 0, 1.2)), (1.6, 1.1, 0.5), c)
    return m


def hedgehog(pose):
    m = V.Model(20, 14, 11)
    X, Y, Z = m._grid()
    rng = np.random.default_rng(4)
    if pose == "_z":                                    # a ball of quills
        m.ellipsoid((0, 0, 3.6), (3.7, 3.5, 3.5), "bark2")
        for _ in range(190):
            a, b = rng.uniform(-math.pi, math.pi), rng.uniform(-0.7, 1.45)
            n = np.array((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)))
            p = n * 3.6 + (0, 0, 3.6)
            m.bar(p, p + n * 0.9, 0.36, "bark")
            m.dot(*(p + n * 0.9), "fabric_oat2", 0.3)
        m.soft = False
        return m
    for x, sd in ((2.6, -1), (2.6, 1), (-2.6, -1), (-2.6, 1)):
        dx, dz = go(pose, (sd > 0) == (x > 0), 1.0)
        m.bar((x, sd * 1.7, 2.0), (x + 0.5 + dx, sd * 2.0, 0.5 + dz), 0.65, "wood_warm2")
    m.ellipsoid((0, 0, 3.0), (4.8, 3.2, 2.7), "wood_warm")
    q = ((X + 0.6) / 5.0) ** 2 + (Y / 3.7) ** 2 + ((Z - 3.2) / 3.4) ** 2
    m.fill((q < 1) & (Z > 1.9) & (X < 3.4), "bark2")
    for _ in range(130):                                # quills lie back
        a, b = rng.uniform(-math.pi, math.pi), rng.uniform(0.0, 1.35)
        n = np.array((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)))
        p = n * (4.9, 3.6, 3.3) + (-0.6, 0, 3.2)
        if p[0] > 3.0:
            continue
        e = p + n * 0.9 + (-0.7, 0, 0.1)
        m.bar(p - n * 0.3, e, 0.36, "bark")
        m.dot(*e, "fabric_oat2", 0.3)
    m.bar((3.8, 0, 3.0), (6.4, 0, 2.2), 1.6, "fabric_oat2", r2=0.6)
    m.dot(6.9, 0, 2.3, "dark", 0.55)
    eyes(m, (4.6, 0, 3.2), 0.4, 1.1, 0.45, 0.4)
    for sd in (-1, 1):
        m.dot(3.6, sd * 1.7, 4.2, "wood_warm", 0.6)
    m.soft = False
    return m


# ----------------------------------------------------------- fire and fungus
def pangolin(pose):
    m = V.Model(44, 16, 16)
    X, Y, Z = m._grid()
    c = "wood_warm2"
    if pose == "_z":                                    # rolled into a ball
        r = np.hypot(X, Z - 5.0)
        s = (r ** 2 / 25 + Y ** 2 / 14) < 1
        m.fill(s, c)
        a = np.arctan2(Z - 5.0, X)
        t = np.mod(a * 9 / math.pi + 40, 1.0)
        row = np.floor(np.arctan2(Y, r) * 4.5 + 0.5)
        t = np.mod(a * 9 / math.pi + 40 + 0.5 * np.mod(row, 2), 1.0)
        m.fill(s & (t < 0.3), "bark2")
        m.fill(s & (t > 0.78), "ochre")
        m.fill((r < 2.0) & (np.abs(Y) < 3.6) & (np.abs(Y) > 2.6), "bark2")
        return m
    ph = phase(pose)
    legs(m, ph, 3.6, -3.8, 1.8, 3.4, 0.95, 1.6, "bark", "fabric_oat2", 0.7)
    pts = ((-16.0, 0, 1.0), (-11.0, 0, 1.9), (-6.6, 0, 4.0), (-2.0, 0, 6.2), (2.6, 0, 5.4), (6.4, 0, 4.0))
    tube(m, pts, (0.9, 1.9, 2.9, 3.5, 2.9, 1.7), c)
    top = m.g == M[c]
    row = np.floor(np.abs(Y) / 1.25)
    u = np.mod(X - Z * 0.35 + 0.9 * np.mod(row, 2) + 40, 1.8)
    m.fill(top & (u < 0.55), "bark2")
    m.fill(top & (u > 1.35), "ochre")
    m.fill(top & (Z < 2.7) & (X > -5), "fabric_oat2")
    m.bar((6.0, 0, 3.9), (10.4, 0, 2.6), 1.45, "fabric_oat2", r2=0.6)
    m.dot(10.9, 0, 2.6, "dark", 0.45)
    eyes(m, (7.4, 0, 3.7), 0.2, 1.15, 0.4, 0.4)
    return m


def salamander(pose):
    m = V.Model(34, 16, 9)
    X, Y, Z = m._grid()
    c = "umbra_black"
    ph = phase(pose) or 0.0
    pts = [(9.0 - 1.5 * k, 1.5 * math.sin(k * 0.55 + ph) * min(1.0, 0.25 + k * 0.12 if ph else 1.0), 1.8 - max(0, k - 9) * 0.11) for k in range(17)]
    rr = [1.5, 1.35, 1.6, 1.8, 1.9, 1.9, 1.85, 1.7, 1.5, 1.35, 1.2, 1.05, 0.9, 0.8, 0.65, 0.5, 0.4]
    for i, sd in ((3, -1), (3, 1), (8, -1), (8, 1)):
        p = pts[i]
        dx, dz = go(pose, (sd > 0) == (i == 3), 1.8)
        k = (p[0] + (dx if pose[:2] == "_w" else 1.6 if (sd > 0) == (i == 3) else -1.0), p[1] + sd * 4.4, 0.5 + dz)
        m.bar(p, (k[0] - 0.3, p[1] + sd * 3.4, 1.8), 0.75, c, r2=0.6)
        m.bar((k[0] - 0.3, p[1] + sd * 3.4, 1.8), k, 0.6, c)
        for q in (-0.8, 0, 0.8):
            m.bar(k, (k[0] + 0.9, k[1] + q + sd * 0.4, 0.4), 0.33, "teal2")
    tube(m, pts, rr, c)
    m.ellipsoid((9.6, 0.1, 2.0), (2.2, 1.9, 1.4), c)
    for i in range(1, 14):                              # lit spots down its back
        p = pts[i]
        m.dot(p[0], p[1] + (0.75 if i % 2 else -0.75) * rr[i] / 1.7, p[2] + rr[i] * 0.88, "teal_glow" if i % 3 else "green_glow", 0.62 if i < 10 else 0.42)
    eyes(m, (10.2, 0.1, 2.6), 0.2, 1.3, 0.45, 0.5, "opt_yellow")
    m.soft = False
    return m


def pillbug(pose):
    m = V.Model(20, 14, 10)
    X, Y, Z = m._grid()
    if pose != "_z":
        for k in range(6):
            for sd in (-1, 1):
                dx, dz = go(pose, k + (sd > 0), 0.8)
                m.bar((-3.6 + k * 1.5, sd * 2.4, 1.6), (-3.8 + k * 1.6 + dx, sd * 3.9, 0.3 + dz), 0.33, "rock_ice")
        q = (X / 5.8) ** 2 + (Y / 3.6) ** 2 + ((Z - 0.9) / 4.0) ** 2
        s = (q < 1) & (Z > 0.8)
        m.fill(s, "rock_metal")
        m.fill(s & (np.mod(X + 0.12 * Y * Y + 30, 1.5) < 0.5), "vapour2")
        for sd in (-1, 1):
            tube(m, ((5.2, sd * 0.9, 2.0), (7.0, sd * 1.8, 2.8), (8.2, sd * 2.2, 1.8)), (0.4, 0.36, 0.33), "rock_ice")
        eyes(m, (5.0, 0, 2.4), 0.0, 1.5, 0.0, 0.42, "dark")
    else:
        r = np.hypot(X, Z - 3.6)
        s = r ** 2 / 13 + Y ** 2 / 11 < 1
        m.fill(s, "rock_metal")
        m.fill(s & (np.mod(np.arctan2(Z - 3.6, X) * 8 / math.pi + 40, 1.0) < 0.3), "vapour2")
    m.soft = False
    return m


def wallow(pose):
    """Wet mud, trodden soft at the edge."""
    m = V.Model(52, 36, 4)
    X, Y, Z = m._grid()
    r = np.hypot(X / 23.0, Y / 15.0) + 0.09 * np.sin(np.arctan2(Y, X) * 5 + 1.0) + 0.06 * np.sin(np.arctan2(Y, X) * 9)
    m.fill((r < 0.98) & (Z < 0.6), "bark2")
    m.fill((r > 0.8) & (r < 0.95) & (Z < 1.1) & (np.sin(X * 1.1) + np.cos(Y * 1.4) > -0.6), "bark2")
    m.fill((r < 0.72) & (Z < 0.6), "bark")
    m.soft = False
    return m


# --------------------------------------------------------------- on the wing
HERON = dict(body="steel", belly="vapour2", mantle="vapour2", bar="steel", tips="corv_navy", spots="corv_navy", neck="helix_white2", hood="helix_white",
             beak="opt_yellow2", tip="opt_yellow2", legs="ochre2", tail="vapour2", band="steel",
             fat=0.95, high=0, head=1.4, bill=(4.4, 0.3), leg=0, tails=(3.4, 1.5), span=20.0, chord=6.2, point=0.35)
FLAMINGO = dict(body="f2_rose2", belly="f2_rose2", mantle="f2_rose2", bar="f2_rose", tips="umbra_black", spots="umbra_black", neck="f2_rose2", hood="f2_rose2",
                beak="ivory", tip="ivory", legs="f2_rose", tail="f2_rose2", band="f2_rose",
                fat=0.9, high=0, head=1.3, bill=(1.0, 0.4), leg=0, tails=(3.0, 1.4), span=18.0, chord=5.2, point=0.5)


def fly_wader(pose, b):
    """fauna.py's bird in the air, its long legs trailing; a heron folds its
    neck, a flamingo holds it out."""
    fauna.BIRDS.append(b)
    try:
        short = fauna.fly_bird(pose, len(fauna.BIRDS) - 1)
    finally:
        fauna.BIRDS.pop()
    m = V.Model(44, short.sy / 2 / S, short.sz / 2 / S)
    if b is FLAMINGO:
        m.book = "fish2"
        short.g[np.broadcast_to(short._grid()[0], short.g.shape) > 3.6] = 0                           # its head goes further out
    x = (m.sx - short.sx) // 2
    m.g[x:x + short.sx] = short.g
    if b is FLAMINGO:
        h = (15.4, 0, 11.4)
        tube(m, ((2.6, 0, 11.4), (7.0, 0, 11.0), (11.4, 0, 11.0), h), (1.5, 1.0, 0.8, 0.85), "f2_rose2")
        m.ellipsoid(h, (1.5, 1.05, 1.1), "f2_rose2")
        m.bar((h[0] + 1.0, 0, h[2]), (h[0] + 2.0, 0, h[2] - 0.6), 0.8, "ivory", r2=0.75)
        m.bar((h[0] + 2.0, 0, h[2] - 0.6), (h[0] + 2.5, 0, h[2] - 2.4), 0.75, "umbra_black", r2=0.4)
        eyes(m, h, 0.7, 0.85, 0.2, 0.32)
    for sd in (-1, 1):
        m.bar((-3.0, sd * 0.7, 10.2), (-14.5, sd * 0.8, 10.0), 0.45, b["legs"], r2=0.36)
        m.bar((-14.5, sd * 0.8, 10.0), (-16.6, sd * 0.9, 9.7), 0.5, b["legs"])
    m.soft = False
    return m


W = pets.WALK
MODELS = {
    "wallow": (wallow, ("",)),
    "raccoon": (raccoon, W + ("_s",)), "squirrel": (squirrel, W + ("_s",)), "duck": (duck, W + ("_swim",)),
    "duck_v2": (lambda p: duck(p, True), W + ("_swim",)), "duckling": (duckling, ("_swim",)),
    "ferret": (ferret, W + ("_s", "_z")), "tortoise": (tortoise, W + ("_e", "_z")),
    "goat": (goat, W + ("_e",)), "pig": (pig, W + ("_e", "_l")), "piglet": (pig, W + ("_e", "_l")),
    "ibex": (lambda p: goat(p, True), W + ("_e",)), "meerkat": (meerkat, W + ("_s",)),
    "capybara": (lambda p: soaking(p) if p == "_swim" else capybara(p), W + ("_l", "_swim")), "monkey": (monkey, W + ("_s",)),
    "heron": (wader, W + ("_e",)), "flamingo": (lambda p: wader(p, True), W + ("_e",)), "turtle": (turtle, W),
    "otter": (otter, W + ("_swim",)), "hedgehog": (hedgehog, W + ("_z",)),
    "pangolin": (pangolin, W + ("_z",)), "salamander": (salamander, W), "pillbug": (pillbug, W + ("_z",)),
}
FLY = {"fly_heron": HERON, "fly_flamingo": FLAMINGO}
ON_BACK = ("tortoise", "turtle", "pillbug")                                 # hunting.gd ON_BACK
KEPT = {"vx_pet_" + n: make for n, (make, _p) in pets.MODELS.items()}       # these too can die now
KEPT.update({"vx_an_" + n: fauna.MODELS[n][0] for n in ("cat", "cat_v2", "dog", "dog_v2", "rat", "bird", "bird_v2", "bird_v3")})


def whole(do, m, *a):
    """do(m), which works in cells and not in voxels."""
    global S
    keep, S = S, 1.0
    out = do(m, *a)
    S = keep
    out.extra["fine"] = 0.5 / S
    return out


def dead(n, make):
    if n == "wallow":
        return
    for pose in ("_d",) if n in ON_BACK else ("_d", "_d2"):
        live = make("_w0" if n == "flamingo" else "_swim" if n == "duckling" else "")
        m = whole(fauna.lying, live, n in ON_BACK, pose == "_d2")
        m.book = live.book
        for lamp in ("teal_glow", "green_glow"):
            m.g[m.g == M[lamp]] = M["teal2"]
        yield pose, m


def main():
    global S
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    kw = dict(blend="--fast" not in sys.argv, preview="--fast" not in sys.argv)

    def out(name, raw):
        m = whole(snug, raw)
        m.book, m.soft = raw.book, raw.soft
        m.extra["true_shade"] = True
        m.export(name, **kw)
    for n, (make, poses) in MODELS.items():
        if args and n not in args:
            continue
        S = SIZE.get(n, 1.0)
        for pose in poses:
            out("vx_an_" + n + pose, make(pose))
        for pose, m in dead(n, make):
            out("vx_an_" + n + pose, m)
        print(n)
    for n, b in FLY.items():
        S = SIZE[n]
        if not args or n in args:
            for pose in fauna.WING:
                out("vx_an_" + n + pose, fly_wader(pose, b))
    S = 1.0
    for n, make in KEPT.items():
        if not args or n in args:
            for pose, m in dead(n, make):
                out(n + pose, m)


if __name__ == "__main__":
    main()
