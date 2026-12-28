"""What grows, or freezes, on the ground where the planet giants are fought (godot/src/planets/meadow.gd FIELDS), made like
the flowers of stag_meadow.py and laid out by the thousand like them.

    dry, scrub       the Great worm's dunes: long dry grass blown over, a low thorny bush
    frost, reed      the Ice kraken's lake: flowers of frost on the bare ice, reeds round the shore
    sedge, cushion   the Stone stingray's slate: wiry grass and cushions of moss in the joints
    cc ct cp cv ca   the Spotted eagle ray's crystals: white, teal, pink, violet, amber
    ..._x            what is left of a thing that breaks
    chip_...         what flies off: water, frost, grass, moss, and a splinter of each crystal

    python3 art/voxel/pipeline/boss_plants.py [plant ...]        (needs numba)
"""
import math
import sys

import numpy as np

import voxlib as V
from stag_meadow import SIDE, SIZE, UP, WIND, Plant

KINDS = {"dry": 4, "scrub": 2, "frost": 4, "frost_x": 2, "reed": 3, "sedge": 3, "cushion": 2,
         "cc": 3, "ct": 3, "cp": 3, "cv": 3, "ca": 2, "cc_x": 1, "ct_x": 1, "cp_x": 1, "cv_x": 1, "ca_x": 1,
         "chip_w": 1, "chip_f": 2, "chip_g": 2, "chip_m": 1, "chip_cc": 1, "chip_ct": 1, "chip_cp": 1, "chip_cv": 1, "chip_ca": 1}
MID = np.array((SIZE / 2, SIZE / 2, 0.))


class Thing(Plant):
    def m(s, c):
        return V.M[c] if isinstance(c, str) else tuple(V.M[q] for q in c)

    def blade(s, h, over, x, y, r, c, r2=.4):
        """One blade, its top `over` its height downwind."""
        q = MID + (x, y, 0)
        j = SIDE * s.r.normal(0, .16) * h
        s.line(lambda t: q + UP * h * (t - .30 * over * t * t) + WIND * h * over * t ** 1.8 + j * t, r, r2, c, n=5)

    def dry(s):
        for _ in range(int(s.r.integers(11, 16))):
            s.blade(s.r.uniform(13, 28), s.r.uniform(.45, .95), *(s.r.normal(0, 4.2, 2)), .95, ("pl_g1", "pl_g1", "pl_g2", "pl_g3")[int(s.r.integers(4))])

    def scrub(s):
        for i in range(9):
            a, h = i * 2.4 + s.r.uniform(-.3, .3), s.r.uniform(7, 15)
            o = np.array((math.cos(a), math.sin(a), 0))
            p, q = MID + o * h * .55 + UP * h * .55, MID + o * h * .95 + UP * h + WIND * 3
            s.bar(MID, p, 1.1, "pl_r5", .9)
            s.bar(p, q, .8, "pl_g3", .5)
            for k in range(4):
                e = p + (q - p) * k / 3
                s.bar(e, e + s.r.normal(0, 3.2, 3) + UP * 1.5, .6, ("pl_g3", "pl_g2", "pl_g1")[k % 3], .4)

    def frost(s, k=1.0):
        """A flower of frost: feathers of ice standing out of the lake every way."""
        for c in range(int(s.r.integers(1, 3))):
            o = MID + (*s.r.normal(0, 4.5 * c, 2), 0)
            R, n, a0 = s.r.uniform(10, 15) * k * (.65 if c else 1), int(s.r.integers(7, 11)), s.r.uniform(0, 6.3)
            for i in range(n):
                a, e = a0 + i * math.tau / n, s.r.uniform(.30, 1.05)
                d = np.array((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
                w = np.array((-d[1], d[0], 0))
                s.bar(o, o + d * R, .95, "pl_f2", .6)
                for u in (.42, .62, .82):
                    for sd in (-1, 1):
                        v = o + d * R * u
                        s.bar(v, v + (w * sd * .75 + d * .55 + UP * .2) * R * .36 * (1.25 - u), .65, "pl_f1", .4)
            s.blob(o + UP, 1.8, "pl_f1")

    def frost_x(s):
        for _ in range(12):
            p = MID + (*s.r.normal(0, 6, 2), .6)
            s.bar(p, p + (*s.r.normal(0, 2.6, 2), s.r.uniform(0, 1.6)), .7, "pl_f1" if s.r.random() < .5 else "pl_f2", .4)

    def reed(s):
        for i in range(int(s.r.integers(5, 9))):
            h, x, y = s.r.uniform(20, 38), *s.r.normal(0, 4, 2)
            s.blade(h, s.r.uniform(.08, .32), x, y, .8, "pl_g2" if i % 3 else "pl_g3", .5)
            if i % 2 == 0:
                s.bar(MID + (x, y, h * .80), MID + (x, y, h * .98) + WIND * 1.6, 1.6, "pl_u2", 1.2)
                s.blob(MID + (x, y, h) + WIND * 1.7, 1.3, "pl_s1")

    def sedge(s):
        for _ in range(int(s.r.integers(8, 13))):
            s.blade(s.r.uniform(9, 21), s.r.uniform(.2, .7), *s.r.normal(0, 2.8, 2), .7, ("pl_m2", "pl_m3", "pl_m1")[int(s.r.integers(3))])

    def cushion(s):
        for _ in range(9):
            r = s.r.uniform(2, 4.6)
            s.blob(MID + (*(s.r.normal(0, 4.6, 2) * (1.3, .8)), r * .3), (r * 1.2, r, r * .8), ("pl_m1", "pl_m2", "pl_m1"))
        for _ in range(5):
            p = MID + (*s.r.normal(0, 4, 2), 3)
            s.bar(p, p + UP * s.r.uniform(2, 5), .5, "pl_m3", .5)

    def prism(s, p, d, r, L, k, turn, n=5, cut=None):
        """One crystal, a colour a side: lit from the west, dark on the east, its point lightest."""
        d = np.asarray(d, float) / np.linalg.norm(d)
        u = np.cross(d, (.3, .9, .2))
        u /= np.linalg.norm(u)
        v = np.cross(d, u)
        lo, hi = (np.floor(np.minimum(p, p + d * L) - r - 2).astype(int), np.ceil(np.maximum(p, p + d * L) + r + 2).astype(int))
        lo = np.maximum(lo, 0)
        hi = np.minimum(hi, s.s.g.shape)
        P = np.stack(np.meshgrid(*[np.arange(a, b) + .5 for a, b in zip(lo, hi)], indexing="ij"), -1) - p
        t, a = P @ d, np.arctan2(P @ v, P @ u) - turn
        f = np.floor((a % math.tau) / math.tau * n).astype(int) % n
        m = (f + .5) / n * math.tau + turn
        lim = np.where(t < L * .62, r, r * (L - t) / (L * .38)) if cut is None else np.full(t.shape, r)
        on = (t > -2) & (t < (L if cut is None else L * cut + np.sin(a * 3) * r * .5)) & ((P @ u) * np.cos(m) + (P @ v) * np.sin(m) <= lim * .95)
        side = np.cos(m)[..., None] * u + np.sin(m)[..., None] * v
        lit = side @ np.array((-.62, -.35, .55))
        c = np.where(lit > .38, 2, np.where(lit > -.25, 3, 4))
        c = np.where((t > L * .74) & (c < 4), c - 1, c)
        ids = np.array([0] + [V.M["cy_%s%d" % (k, i)] for i in (1, 2, 3, 4)], np.uint16)
        box = s.s.g[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
        box[on] = ids[np.clip(c, 1, 4)][on]

    def cluster(s, k, broken=False):
        R, n = s.r.uniform(17, 30), int(s.r.integers(5, 9))
        for i in range(n):
            a, o = s.r.uniform(0, math.tau), (i / n) ** .7
            L = R * (1.2 - .65 * o) * s.r.uniform(.75, 1.1)
            s.prism(MID + (math.cos(a) * o * R * .30, math.sin(a) * o * R * .30, -1), (math.cos(a) * o * .75 + .10, math.sin(a) * o * .75 - .05, 1), max(1.5, L * .088), L, k,
                    s.r.uniform(0, 1), cut=s.r.uniform(.10, .30) if broken else None)
        if broken:
            for _ in range(7):
                q = MID + (*s.r.normal(0, 7, 2), .5)
                s.prism(q, (*s.r.normal(0, 1, 2), .12), 1.3, s.r.uniform(4, 9), k, 0.)


    def chip_w(s):
        s.blob(MID + UP * 3, 1.9, "pl_f2")
        s.blob(MID + UP * 4, 1.0, "pl_f1")

    def chip_f(s):
        for _ in range(3):
            d = s.r.normal(0, 1, 3)
            s.bar(MID + UP * 4 - d * 2, MID + UP * 4 + d * 2, .8, "pl_f1", .5)

    def chip_g(s):
        d = np.array((*s.r.normal(0, 1, 2), .3))
        s.bar(MID + UP * 4 - d * 3, MID + UP * 4 + d * 3, .7, "pl_g1", .5)

    def chip_m(s):
        s.blob(MID + UP * 3, (1.8, 1.4, 1.2), "pl_m2")


for _k in "ctpva":
    setattr(Thing, "chip_c" + _k, lambda s, k=_k: s.prism(MID + (-3, 0, 3), (1, .3, .25), 1.7, 8, k, 0.))
    setattr(Thing, "c" + _k, lambda s, k=_k: s.cluster(k))
    setattr(Thing, "c%s_x" % _k, lambda s, k=_k: s.cluster(k, True))


def build(kind, v):
    s = Thing(list(KINDS).index(kind) * 17 + v * 5 + 3)
    getattr(s, kind)()
    g = s.s.g.astype(np.uint8)
    c = SIZE // 2
    x, y, z = np.nonzero(g)
    w, d = (int(max(c - q.min(), q.max() + 1 - c)) for q in (x, y))
    g = g[c - w:c + w, c - d:c + d, :z.max() + 1]
    m = V.Model(*g.shape)
    m.g[:] = g
    m.book, m.soft = "crystals" if kind != "cushion" and kind.replace("chip_c", "c")[0] == "c" and kind.replace("chip_c", "c")[1] in "ctpva" else "places", False
    m.extra["fine"] = .5
    name = "vx_fl_bp_" + kind + ("_v%d" % (v + 1) if v else "")
    m.export(name, blend=False, preview=False)
    print(name, g.shape)


if __name__ == "__main__":
    for n in sys.argv[1:] or KINDS:
        for i in range(KINDS[n]):
            build(n, i)
