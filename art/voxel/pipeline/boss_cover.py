"""What stands where the planet giants are fought: the cover, and what others left there
(godot/src/planets/giants/giant_hunt.gd slabs, den_floor.gd SCENERY). Cells are half a voxel.

    shelf_0, _1       the Great worm's dunes: a shelf of layered sandstone, the ground it can't come up through
    ridge_0, _1       the Ice kraken's lake: old thick ice, with slabs the lake has pushed up round it
    crag_0, _1        the Stone stingray's shelf: beds of slate standing on end, glass where lightning went in; _h lit
    geode_0, _1       the Spotted eagle ray's country: a cluster of great crystals; _h lit
                      each _c cracked, _r broken down
    ribs_0, _1, mast  half under the sand: something the worm ate, and a drilling mast
    rig               a drill rig pressed flat, one clean hole through its middle
    scope_0, _1       a star watcher's telescope, its lamp still on
    boots_0, _1       a pair of work boots, and nobody in them (den_home.gd, as the two below)
    bench             planks across two drums, to sit on
    lamp_out          an ice road's lamp (vx_os_lamp) with nobody left to light it
    show              the eagle ray off its trophy (trophies.py), without the ground under it

    python3 art/voxel/pipeline/boss_cover.py [part ...]        (needs numba)
"""
import math
import os
import sys

import numpy as np

import scene3d as S
import voxlib as V
from boss_ground import rnd, voro
from finer import Model, export_cut

M = V.M


def rot(yaw, pitch=0., roll=0.):
    return S.Frame((0, 0, 0), yaw, pitch, roll).R


class Piece(S.Scene):
    """A model in the making; x east, y north, its foot on z = 0, its middle at the origin."""

    def __init__(s, nx, ny, nz, seed):
        super().__init__(nx, ny, nz)
        s.r = np.random.default_rng(seed)
        s.X, s.Y = (q.astype(np.float32) for q in np.mgrid[0:nx, 0:ny])
        s.X -= nx / 2
        s.Y -= ny / 2
        s.o = np.array((nx / 2, ny / 2, 0.))
        s.dith = s.r.random((nx, ny))

    def _m(s, m):
        m = (m,) if isinstance(m, str) else tuple(m)
        m = [M[q] for q in m]
        return np.array((m + [m[0]] * 2)[:3], np.uint16)

    def n(s, sc, seed):
        return S.noise2(*s.g.shape[:2], sc, seed)

    def slab(s, p, B, size, m, rough=.5):
        s.blob(s.o + p, size, m, f=B, pw=8, rough=rough, sc=9)

    def rock(s, p, r, m, flat=.7):
        s.blob(s.o + p + (0, 0, r * flat * .3), (r, r * s.r.uniform(.6, .95), r * flat), m, f=rot(s.r.uniform(0, 360)), pw=3.2, rough=r * .22, sc=4)

    def rod(s, a, b, r, m, r2=None):
        s.bar(s.o + a, s.o + b, r, m, r2=r2)

    def ground(s, h, T, under):
        """Fills columns up to h with the colour T on top and the rows of `under` in its sides."""
        for z in range(int(h.max()) + 1):
            on = h > z
            s.g[:, :, z][on] = np.where(z >= h - 1.5, T, under(z))[on]

    def row(s, v, names):
        t = np.array([M[q] for q in names], np.uint16)
        return t[np.clip((v * len(names)).astype(int), 0, len(names) - 1)]

    def out(s, name, book):
        g = s.g.astype(np.uint8)
        for ax in (0, 1):
            for e in (0, -1):
                if np.take(g, e, axis=ax).any():
                    print("  %s touches the edge of its box" % name)
        m = Model(*(q / 2 for q in g.shape))
        m.g[:] = g[:, :, :m.sz]
        m.book, m.soft = book, False
        m.extra["true_shade"] = True
        print(name, g.shape, export_cut(m, name))


def shelf(k, state):
    s = Piece(356, 262, 40, 30 + k)
    q = np.hypot(s.X / 142, s.Y / 99) + (s.n(70, 80 + k) - .5) * .42 + (s.n(24, 84 + k) - .5) * .16
    I, E, CX, CY = voro(*s.g.shape[:2], 52, 5 + k, 40)
    d = np.clip((1.0 - q) * 9, 0, 3.99).astype(int)                 # its layers, each a step back from the one below
    top = np.array((3, 6, 9, 10))[d] + (rnd(I, 2) * 2.4 - 1) * (d > 1)
    wide = (1.6, 3.2, 6)[state]
    top = np.where(E < wide, top - (5, 9, 14)[state], top)
    if state == 2:
        top = top - rnd(I, 3) * 9 + (s.X - CX + 178) * (rnd(I, 4) - .5) * .22 + (s.Y - CY + 131) * (rnd(I, 5) - .5) * .22
    top = np.where((q < 1) & (top > 0), top + (s.n(8, 31) - .5) * 1.4, 0)
    T = s.row(np.clip(s.n(28, 61) * .6 + rnd(I, 1) * .4 + (s.dith - .5) * .25, 0, .99), ("pl_r3", "pl_r2", "pl_r1", "pl_r2", "pl_r4", "pl_r1"))
    T = np.where(E < wide, M["pl_r5"], T)
    T = np.where((s.n(34, 63) + (s.dith - .5) * .2 > .70) & (state < 2), s.row(s.dith, ("pl_w3", "pl_w1", "pl_w3")), T)
    s.ground(top, T, lambda z: M[("pl_r3", "pl_r2", "pl_r5", "pl_r1", "pl_r2")[z % 5]])
    for i in range(150 + 60 * state):                                # loose slabs at its foot
        a = s.r.uniform(0, math.tau)
        u = s.r.uniform(.80, 1.0) if i % 3 else s.r.uniform(.3, 1) * (state == 2) + .9 * (state < 2)
        s.rock((math.cos(a) * 158 * u, math.sin(a) * 112 * u, 0), s.r.uniform(2.5, 10), ("pl_r2", "pl_r1", "pl_r3"), .5)
    for i in range(3):                                               # sand the wind has laid against it
        a = -.6 + s.r.normal(0, .9)
        s.blob(s.o + (math.cos(a) * 130, math.sin(a) * 92, -3), (34, 20, 8), ("pl_w1", "pl_w1", "pl_w3"), rough=1.5, mode=1)
    return s, "places"


def ridge(k, state):
    s = Piece(370, 300, 64 if state < 2 else 30, 50 + k)
    q = np.hypot(s.X / 134, (s.Y + 8) / 90) + (s.n(66, 80 + k) - .5) * .36 + (s.n(20, 84 + k) - .5) * .14
    I, E, CX, CY = voro(*s.g.shape[:2], 60, 9 + k, 30)
    top = np.where(q > .93, 5, 9) + rnd(I, 2) * 2
    if state:
        top = np.where(E < (0, 2.6, 5)[state], top - 9, top)
    if state == 2:
        top = top - rnd(I, 3) * 9 + (s.X - CX + 178) * (rnd(I, 4) - .5) * .2 + (s.Y - CY + 140) * (rnd(I, 5) - .5) * .2
    top = np.where((q < 1) & (top > 0), top, 0)
    n = s.n(30, 61) * .6 + rnd(I, 1) * .3 + s.dith * .1
    T = s.row(np.clip(n, 0, .99), ("pl_b3", "pl_b2", "pl_b2", "pl_b1", "pl_b4"))
    lines = np.abs(s.n(26, 66) - .5) < .012
    T = np.where(lines, M["pl_f1"], T)
    snow = s.n(48, 63) + .3 * s.n(12, 64) > .80
    T = np.where(snow & (E > 2), s.row(np.clip(.4 + np.sin(s.X * .3 + s.n(40, 65) * 9) * .3 + (s.dith - .5) * .3, 0, .99), ("pl_s1", "pl_s1", "pl_s2")), T)
    s.ground(top + 1.5 * (snow & (top > 0) & (E > 2)), T, lambda z: M[("pl_b3", "pl_b3", "pl_b2", "pl_b2", "pl_b1")[min(4, z // 2)]])
    for i in range((92, 92, 40)[state]):                             # slabs shoved up all round it, high at the back
        a = s.r.uniform(-.45, math.pi + .45) if i % 5 else s.r.uniform(0, math.tau)
        back = max(0., math.sin(a))
        u = s.r.uniform(.80, 1.0)
        L = s.r.uniform(8, 16) * (.8 + 1.05 * back) * (1 if state < 2 else .7)
        B = rot(math.degrees(a) + s.r.normal(0, 30), (s.r.uniform(18, 60) * (1 if s.r.random() < .7 else -1)) * (1 if state < 2 else .3), s.r.normal(0, 14))
        p = np.array((math.cos(a) * 150 * u, math.sin(a) * 102 * u - 8, 3 + L * .35 * (state < 2)))
        th = s.r.uniform(2.6, 4.6)
        s.slab(p, B, (L, L * s.r.uniform(.5, .95), th), ("pl_b2", "pl_b1", "pl_b3"), .4)
        s.slab(p + B[:, 2] * th * (1 if B[2, 2] > 0 else -1), B, (L * .93, L * .55, 1.3), ("pl_s1", "pl_b4", "pl_s1"), .3)
    for i in range(70):
        a, u = s.r.uniform(0, math.tau), s.r.uniform(.92, 1.08)
        s.rock((math.cos(a) * 150 * u, math.sin(a) * 104 * u - 8, 0), s.r.uniform(1.5, 5), ("pl_b1", "pl_b4", "pl_b2"), .6)
    return s, "places"


def crag(k, state, hot=False):
    s = Piece(196, 132, (150, 150, 48)[state], 70 + k)
    yaw = (18, -20)[k]
    for i in range(9):                                               # beds of it, each leaning like the next
        u = (i + .5) / 9 * 2 - 1
        h = (126 if k == 0 else 116) * (1 - abs(u) ** 1.7 * .72) * s.r.uniform(.68, 1.05)
        lean, L, th = s.r.normal(15, 4), s.r.uniform(30, 46) * (1 - .4 * abs(u)), s.r.uniform(7, 10.5)
        at, off = u * 58, s.r.normal(0, 8)
        c = (("pl_k2", "pl_k1", "pl_k3"), ("pl_k3", "pl_k2", "pl_k5"), ("pl_k1", "pl_k4", "pl_k2"), ("pl_u2", "pl_k3", "pl_u1"))[int(s.r.integers(4))]
        if state == 1 and i % 3 == 1:
            h *= .55
        if state == 2:
            h, lean = s.r.uniform(14, 30), s.r.normal(40, 16)
        B = rot(yaw) @ rot(0, lean, 0)
        p = rot(yaw) @ np.array((at, off, 0)) + (0, 0, -8)
        s.slab(p + B[:, 2] * h * .5, B, (th, L * .62, h * .58), c, .7)
        for j in range(3):                                           # it splits in leaves
            z = h * s.r.uniform(.2, .95)
            s.slab(p + B[:, 2] * z + B[:, 0] * th * .55 * (-1) ** j, B, (th * .5, L * s.r.uniform(.3, .5), h * .16), c[::-1], .5)
        if s.r.random() < .8 and state < 2:
            s.slab(p + B[:, 2] * h * 1.05, B, (th * .8, L * .42, 1.8), ("pl_m1", "pl_m2", "pl_m3"), .4)
        if k + i in (2, 4, 7) and state < 2:                         # the glass lightning left, down the front of it
            q = p + B[:, 2] * h * 1.03 - B[:, 1] * L * .63
            for j in range(9):
                e = q - B[:, 2] * h * .115 + B[:, 0] * s.r.normal(0, th * .5)
                s.rod(q, e, 3.1, "pl_gd", 2.8)
                s.rod(q - B[:, 1] * 1.8, e - B[:, 1] * 1.8, 1.9, "pl_gl" if hot else "pl_gd", 1.6)
                if j % 3 == 1:
                    f = e + B[:, 0] * th * s.r.choice((-1, 1)) - B[:, 2] * h * .1
                    s.rod(e - B[:, 1] * 1.5, f - B[:, 1] * 1.0, 1.7, "pl_gl" if hot else "pl_gd", .9)
                q = e
    for _ in range(60 + 40 * state):
        a, u = s.r.uniform(0, math.tau), s.r.uniform(.72, 1.0) if state < 2 else s.r.uniform(.2, 1)
        s.slab((math.cos(a) * 82 * u, math.sin(a) * 50 * u, 1), rot(s.r.uniform(0, 360), s.r.normal(0, 16), s.r.normal(0, 10)), (s.r.uniform(4, 12), s.r.uniform(3, 8), s.r.uniform(1.5, 3.4)), ("pl_k2", "pl_k1", "pl_k3"), .4)
    return s, "places"


def prism(s, p, d, r, L, k, turn=0., n=6, cut=None, hot=False):
    """A crystal, a colour a side, its edges and its point lighter."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    u = np.cross(d, (.3, .9, .2))
    u /= np.linalg.norm(u)
    v = np.cross(d, u)
    p = s.o + p
    lo = np.maximum(np.floor(np.minimum(p, p + d * L) - r - 2).astype(int), 0)
    hi = np.minimum(np.ceil(np.maximum(p, p + d * L) + r + 2).astype(int), s.g.shape)
    P = np.stack(np.meshgrid(*[np.arange(a, b) + .5 for a, b in zip(lo, hi)], indexing="ij"), -1) - p
    t, x, y = P @ d, P @ u, P @ v
    a = (np.arctan2(y, x) - turn) % math.tau
    f = np.floor(a / math.tau * n).astype(int) % n
    m = (f + .5) / n * math.tau + turn
    out = x * np.cos(m) + y * np.sin(m)
    end = L if cut is None else L * cut
    lim = np.where(t < L * .66, r * (.88 + .12 * t / L), r * (L - t) / (L * .34)) if cut is None else np.full(t.shape, r)
    on = (t > -9) & (t < end + (0 if cut is None else np.sin(a * 2) * r * .45)) & (out <= lim * .95)
    lit = (np.cos(m)[..., None] * u + np.sin(m)[..., None] * v) @ np.array((-.62, -.30, .55))
    c = np.where(lit > .52, 2, np.where(lit > -.02, 3, 4)).astype(int)
    e = np.minimum(a % (math.tau / n), math.tau / n - a % (math.tau / n)) * np.maximum(np.hypot(x, y), 1)
    c = np.where((e < .8) | (t > L * .88), np.maximum(c - 1, 1), c)
    ids = np.array([0] + [M["cy_%s%d" % (k, i)] for i in (1, 2, 3, 4)], np.uint16)
    ids = ids[c]
    if cut is not None:
        ids = np.where(t > end - 3, M["cy_%s1" % k], ids)
    if hot:
        ids = np.where((np.hypot(x, y) < r * 1.2) & (np.abs(np.sin(t * .13 + f * 1.7 + np.sin(a * 5) * .5)) < .13) & (c < 4) | (e < .8) & (t > L * .60), M["cy_h"], ids)
    s.g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]][on] = ids[on]


def geode(k, state, hot=False):
    s = Piece(196, 160, (156, 150, 44)[state], 90 + k)
    tone = "tpvc"[k] if k < 4 else "c"
    for i in range(17):
        a, o = i * 2.4 + s.r.uniform(-.3, .3), (i / 16) ** .8
        L = 138 * (1.0 - .62 * o) * s.r.uniform(.85, 1.05)
        cut = None
        if state == 1 and i % 3 == 0:
            cut = s.r.uniform(.4, .6)
        if state == 2:
            cut = s.r.uniform(.10, .22)
        prism(s, (math.cos(a) * o * 40, math.sin(a) * o * 32, -4), (math.cos(a) * o * .72, math.sin(a) * o * .62, 1), max(5, L * .115), L, tone, s.r.uniform(0, 1), cut=cut, hot=hot and i % 2 == 0)
    if state:
        for i in range(9 + 12 * (state - 1)):                        # lengths of it on the ground
            a = s.r.uniform(0, math.tau)
            u = s.r.uniform(.45, .8)
            prism(s, (math.cos(a) * 62 * u, math.sin(a) * 48 * u, 4), (*s.r.normal(0, 1, 2), .06), s.r.uniform(4, 8), s.r.uniform(14, 24), tone, 0.)
    for i in range(26):
        a, u = s.r.uniform(0, math.tau), s.r.uniform(.70, 1.0)
        L = s.r.uniform(8, 26)
        prism(s, (math.cos(a) * 72 * u, math.sin(a) * 56 * u, -1), (math.cos(a) * .5, math.sin(a) * .5, 1), max(1.8, L * .11), L, tone if i % 5 else "a", 0., 5, cut=.3 if state == 2 and i % 2 else None)
    for i in range(34):
        a, u = s.r.uniform(0, math.tau), s.r.uniform(.6, 1.0)
        s.rock((math.cos(a) * 76 * u, math.sin(a) * 58 * u, 0), s.r.uniform(2, 6), ("cy_e2", "cy_g1", "cy_e1"), .5)
    return s, "crystals"


def ribs(k):
    """Something nearly the worm's own size, picked clean and half under."""
    s = Piece((262, 224)[k], (150, 120)[k], (104, 74)[k], 110 + k)
    n, R, gap = ((8, 52, 30), (8, 38, 26))[k]
    for i in range(n):
        q = math.sin(math.pi * (i + 1.2) / (n + 1.6)) ** .6
        x = (i - (n - 1) / 2) * gap
        c = np.array((x, 0, -2.))
        s.blob(s.o + c + (0, 0, 5), (gap * .32, 10 * q, 9 * q), ("pl_bd", "pl_bn", "pl_bd"), rough=1.2)
        s.rod(c + (0, 0, 8), c + (-7, 0, 26 * q + 6), 3.2 * q, ("pl_bn", "pl_bd", "pl_bn"), 1.2)
        if i:
            s.rod(c + (-gap, 0, 5), c + (0, 0, 5), 4.5 * q, ("pl_bd", "pl_bn", "pl_bd"))
        for sd in (-1, 1):
            f = 1 if s.r.random() < .72 else s.r.uniform(.45, .8)
            P = [s.o + c + (gap * .22 * t, sd * R * q * math.sin(t * 2.5), 2 + R * 1.05 * q * (1 - math.cos(t * 2.3)) * .62) for t in np.linspace(0, 1.12 * f, 8)]
            s.tube(P, [4, 4.3, 4.3, 4, 3.6, 3.1, 2.4, 1.3], ("pl_bn", "pl_bd", "pl_bn"), rough=.5, sc=7)
    for _ in range(5):
        s.blob(s.o + (s.r.uniform(-.38, .38) * s.g.shape[0], s.r.normal(0, 12), -4), (26, 15, 8), ("pl_w1", "pl_w1", "pl_w3"), rough=1.5, mode=1)
    return s, "places"


def mast():
    s = Piece(300, 130, 70, 120)
    a, b = np.array((-124, -34, -6.)), np.array((122, 36, 40.))
    for j in range(4):
        o = np.array((0, (-9, 9, 9, -9)[j], (0, 0, 18, 18)[j]))
        s.rod(a + o, b + o * .6, 2.0, ("rusty", "rusty", "steel2"))
    for i in range(12):
        p, q = a + (b - a) * i / 12, a + (b - a) * (i + 1) / 12
        for y in (-1, 1):
            s.rod(p + (0, 8.5 * y, 0), q + (0, 7.5 * y, 16), 1.2, "rusty")
        s.rod(p + (0, -8.5, 17), p + (0, 8.5, 17), 1.2, "steel2")
    s.blob(s.o + b + (4, 1, 8), (9, 8, 8), ("rusty", "gunmetal2", "rusty"), pw=5)
    s.blob(s.o + (-108, -30, -5), (34, 24, 12), ("pl_w1", "pl_w1", "pl_w3"), rough=2, mode=0)
    return s, "places"


def rig():
    s = Piece(236, 170, 26, 130)
    B = rot(-14)
    s.slab((0, 0, 3), B, (76, 46, 4), ("pl_u1", "pl_u2", "pl_u1"), .5)
    for k in range(-3, 4):
        s.slab(np.array((0, 0, 8.)) + B @ np.array((k * 20, 0, 0)), B, (2.4, 45, 3), ("pl_u2", "pl_k5", "pl_u2"), .8)
    for sd in (-1, 1):
        s.slab(np.array((0, 0, 7.)) + B @ np.array((0, sd * 44, 0)), B, (80, 4.4, 5), ("yellow", "pl_u1", "yellow") if "yellow" in M else ("pl_g1", "pl_u1", "pl_g1"), .4)
    for _ in range(16):
        a = s.r.uniform(0, math.tau)
        s.rod((math.cos(a) * 66, math.sin(a) * 40, 2), (math.cos(a) * s.r.uniform(92, 108), math.sin(a) * s.r.uniform(60, 74), s.r.uniform(1, 13)), 1.8, ("pl_u1", "steel2", "pl_u2"))
    X, Y = s.X, s.Y
    hole = np.hypot(X, Y * 1.1) < 17
    s.g[hole] = 0
    s.g[:, :, 0][hole] = M["pl_k5"]
    rim = (np.hypot(X, Y * 1.1) < 20) & ~hole
    s.g[:, :, :9][rim] = M["pl_k5"]
    s.blob(s.o + (56, -14, 10), (2.6, 2.6, 2.6), "lamp_red")
    return s, "places"


def scope(k):
    """A telescope on three legs, left pointing at where the stars moved."""
    s = Piece(90, 84, 84, 140 + k)
    for a in (.3, 2.4, 4.5):
        s.rod((17 * math.cos(a), 17 * math.sin(a), 0), (0, 0, 38), 1.5, "cy_wd")
    d = rot((130, 35)[k]) @ np.array((.62, 0, .78))
    c = np.array((0, 0, 41.))
    s.rod(c - d * 18, c + d * 27, 5.2, ("cy_wh", "cy_wh", "cy_e1"), 7.2)
    s.rod(c + d * 26, c + d * 29, 8.2, "cy_br")
    s.rod(c - d * 4, c - d * 1, 6.8, "cy_br")
    s.rod(c - d * 25, c - d * 18, 2.8, "cy_wd")
    x = 28 if k else -28
    s.rod((x, -8, 0), (x, -8, 27), 1.2, "cy_wd")
    s.blob(s.o + (x, -8, 29), 3.4, "cy_am")
    s.slab((x * .4, -22, 3), rot(12), (9, 6, 3), ("cy_br", "cy_wd", "cy_br"), .3)
    return s, "crystals"


def boots(k):
    """Stood side by side as somebody left them, sand drifting up against them."""
    s = Piece(28, 26, 24, 150 + k)
    skin = (("pl_u1", "pl_u2", "pl_u1"), ("pl_r3", "pl_r5", "pl_r3"))[k]
    for sd in (-1, 1):
        B = rot(sd * (4, 11)[k] + (0, 6)[k])
        c = np.array((sd * 5., (0, sd)[k], 0))
        s.slab(c + (0, -2, .8), B, (3.5, 6.4, 1.2), "pl_k5", 0)
        s.slab(c + (0, -2.2, 3), B, (3, 5.8, 2.2), skin, .2)
        lean = np.array((0, 0, 0)) if k == 0 or sd < 0 else np.array((2.6, .8, 0))
        s.rod(c + (0, 2, 3), c + (0, 2, 13) + lean, 2.9, skin, 3.4)
        s.rod(c + (0, 2, 13) + lean, c + (0, 2, 14) + lean, 3.7, "pl_r5")
        s.rod(c + (0, 2, 14.4) + lean, c + (0, 2, 15.4) + lean, 1.9, "pl_k5" if sd < 0 else "pl_w1")
        for i in range(2):
            s.slab(c + (0, -1.4, 6 + i * 3), B, (1.9, .7, .6), "pl_bn", 0)
    s.blob(s.o + (0, .5, -2), (11.5, 10, 4), ("pl_w1", "pl_w1", "pl_w3"), rough=.8, mode=1)
    return s, "places"


def bench():
    s = Piece(118, 40, 26, 160)
    for x in (-38, 38):
        s.rod((x, 0, 0), (x, 0, 11), 5.5, ("pl_u1", "pl_u2", "pl_u1"))
        for z in (3, 12):
            s.rod((x, 0, z), (x, 0, z + 1.2), 6.3, "pl_k2")
    for y in (-9, 0, 9):
        s.slab((s.r.uniform(-1.5, 1.5), y, 17.5), rot(s.r.uniform(-.8, .8)), (54, 4.1, 2.2), ("pl_bd", "pl_g2", "pl_bd"), .5)
    return s, "places"


def lamp_out():
    g = V.read_vox(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "source", "vx_os_lamp.vox"))
    g[g == M["lamp_amber"]] = M["gunmetal2"]
    m = Model(*((k + 1) / 2 for k in g.shape))
    m.g[:g.shape[0], :g.shape[1], :g.shape[2]] = g
    m.soft = False
    m.extra["true_shade"] = True
    print("lamp_out", g.shape, m.export("vx_bp_lamp_out")["w"])


def show():
    """The beast alone: the piece of the trophy that hangs in the air, off its rod."""
    from scipy.ndimage import label
    g = V.read_vox(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "source", "vx_gb_trophy_spotted.vox"))
    X, Y = (q - (g.shape[i] - 1) / 2 for i, q in enumerate(np.mgrid[0:g.shape[0], 0:g.shape[1]]))
    for z in range(int(27 * 2)):
        g[:, :, z][np.hypot(X, Y) < 2] = 0
    l, _ = label(g > 0, np.ones((3, 3, 3)))
    hung = [i for i in range(1, l.max() + 1) if np.nonzero(l == i)[2].min() > 20]
    top = max(hung, key=lambda i: (l == i).sum())
    g[l != top] = 0
    q = [np.nonzero(g.any(axis=a))[0] for a in ((1, 2), (0, 2), (0, 1))]
    g = g[q[0][0]:q[0][-1] + 1, q[1][0]:q[1][-1] + 1, q[2][0]:q[2][-1] + 1]
    m = Model(*(k / 2 + 1 for k in g.shape))
    m.g[1:1 + g.shape[0], 1:1 + g.shape[1], :g.shape[2]] = g
    m.soft, m.book = False, "rayspotted"
    m.extra["true_shade"] = True
    print("show", g.shape, m.export("vx_bp_show"))


PARTS = {"boots_0": lambda: boots(0), "boots_1": lambda: boots(1), "bench": bench, "ribs_0": lambda: ribs(0), "ribs_1": lambda: ribs(1), "mast": mast, "rig": rig, "scope_0": lambda: scope(0), "scope_1": lambda: scope(1)}
for _f, _n, _ks in ((shelf, "shelf", 2), (ridge, "ridge", 2), (crag, "crag", 2), (geode, "geode", 4)):
    for _k in range(_ks):
        for _i, _s in enumerate(("", "_c", "_r")):
            PARTS["%s_%d%s" % (_n, _k, _s)] = lambda f=_f, k=_k, i=_i: f(k, i)
            if _f in (crag, geode) and _i < 2:
                PARTS["%s_%d%s" % (_n, _k, ("_h", "_ch")[_i])] = lambda f=_f, k=_k, i=_i: f(k, i, True)

if __name__ == "__main__":
    for n in [a for a in sys.argv[1:]] or list(PARTS) + ["show", "lamp_out"]:
        if n in ("show", "lamp_out"):
            {"show": show, "lamp_out": lamp_out}[n]()
            continue
        s, book = PARTS[n]()
        s.out("vx_bp_" + n, book)
