"""The flowers of the giant stag's meadow (godot/src/planets/meadow.gd), each drawn petal by petal and
already leaning a little with the wind. The game bends them the rest of the way.

    lily, cup, bells, lavender, daisy, clock (a seed head), tuft (long grass)

Cells are half a voxel. Colours: voxlib.py BOOKS "meadow". Needs numba, as scene3d.py does.

    python3 art/voxel/pipeline/stag_meadow.py [plant ...]
"""
import math
import sys

import numpy as np

import voxlib as V
from scene3d import Scene

BOOK = "meadow"
NO = {n: V.BOOK0 + i for i, (n, *_r) in enumerate(V.BOOKS[BOOK])}
WIND, SIDE = np.array((.93, -.36, 0.)), np.array((.36, .93, 0.))
UP = np.array((0, 0, 1.))
SIZE = 150


class Plant:
    def __init__(s, seed):
        s.s = Scene(SIZE, SIZE, 72)
        s.r = np.random.default_rng(seed)

    def m(s, c):
        return NO[c] if isinstance(c, str) else tuple(NO[q] for q in c)

    def bar(s, a, b, r, c, r2=None, mode=0):
        s.s.bar(a, b, r, s.m(c), r2=r2, mode=mode)

    def blob(s, p, r, c, mode=0):
        s.s.blob(p, r, s.m(c), mode=mode)

    def stem(s, h, stiff=1.0, x=0., y=0.):
        """How the stalk goes, 0 at the ground to 1: over with the wind, more towards its top."""
        a = .20 / stiff + s.r.normal(0, .05)
        j = SIDE * s.r.normal(0, .07) * h
        o = np.array((SIZE / 2 + x, SIZE / 2 + y, 0))
        return lambda t: o + UP * h * (t - .22 * a * t * t) + WIND * h * a * t ** 1.9 + j * t

    def line(s, f, r0, r1, c, a=0., b=1., n=5):
        P = [f(a + (b - a) * i / n) for i in range(n + 1)]
        for i in range(n):
            s.bar(P[i], P[i + 1], r0 + (r1 - r0) * i / n, c, r0 + (r1 - r0) * (i + 1) / n, 1)

    def frame(s, f):
        d = f(1.) - f(.86)
        d /= np.linalg.norm(d)
        a = np.cross(d, (.2, 1, .1))
        a /= np.linalg.norm(a)
        return d, a, np.cross(d, a)

    def leaf(s, f, t, L, c):
        p, a = f(t), s.r.uniform(0, math.tau)
        o = np.array((math.cos(a), math.sin(a), 0)) * .7 + WIND * .45
        s.line(lambda u: p + o * L * u + UP * L * (.75 * u - .85 * u * u), 1.5, .5, c, n=3)

    def lily(s):
        """Six long petals curling back, gold in the middle."""
        h = s.r.uniform(29, 40)
        f = s.stem(h)
        s.line(f, 1.0, .8, ("mg2", "mg4", "mg1"))
        s.leaf(f, .1, h * .6, "mg2")
        s.leaf(f, .2, h * .5, "mg1")
        d, a, b = s.frame(f)
        p = f(1.)
        d = d * .7 + np.array((0, -.25, .5))
        R, k0 = s.r.uniform(9, 12.5), s.r.uniform(0, 1)
        for k in range(6):
            t = k0 + k * math.tau / 6
            o = a * math.cos(t) + b * math.sin(t)
            c = "ml1" if k % 2 else "ml2"
            q = [p, p + o * R * .42 + d * R * .42, p + o * R * .85 + d * R * .40, p + o * R * 1.12 + d * R * .06]
            for u, r0, r1, cc in ((0, 1.0, 2.0, "ml3"), (1, 2.0, 1.7, c), (2, 1.7, .5, c)):
                s.bar(q[u], q[u + 1], r0, cc, r1, 0 if u else 1)
            if k % 2:
                s.bar(p + d * 2, p + d * R * .8 + o * R * .22, .6, "ml4")
        s.blob(p + d * 2, 1.7, "ml4")

    def cup(s):
        """A poppy's silk cup, light through its rim."""
        h = s.r.uniform(23, 33)
        f = s.stem(h, .85)
        s.line(f, .8, .7, ("mg4", "mg2", "mg4"))
        s.leaf(f, .06, h * .45, "mg1")
        d, a, b = s.frame(f)
        p = f(1.)
        d = d * .6 + np.array((0, -.2, .6))
        R, n, w0 = s.r.uniform(6, 8.2), 13, s.r.uniform(0, 6)
        for k in range(n):
            t = k * math.tau / n
            o = a * math.cos(t) + b * math.sin(t)
            w = 1 + .13 * math.sin(t * 4 + w0)
            q1, q2 = p + o * R * .72 + d * R * .45, p + o * R * w + d * R * 1.15
            s.bar(p, q1, 1.2, "mr2", 1.7)
            s.bar(q1, q2, 1.7, "mr1", 1.2)
            s.blob(q2, 1.25, "mr3")
        s.blob(p + d * R * .35, 2.2, "mr4")
        for k in range(5):
            t = k * 1.256
            s.blob(p + d * R * .75 + (a * math.cos(t) + b * math.sin(t)) * 2.3, .8, "ml4")

    def bells(s):
        """An arching stem with a row of bells."""
        h = s.r.uniform(33, 46)
        f0 = s.stem(h, .8)
        f = lambda t: f0(t) - UP * h * .60 * max(0, t - .5) ** 1.5     # noqa: E731
        s.line(f, 1.1, .5, ("mg1", "mg2", "mg1"), n=8)
        s.leaf(f, .05, h * .6, "mg2")
        s.leaf(f, .08, h * .5, "mg1")
        for i, t in enumerate(np.linspace(.45, 1, 5)):
            p = f(t)
            k = 1.15 - .5 * (t - .48) / .52
            o = SIDE * (2.4 if i % 2 else -2.4) + WIND * 1.8
            q = p + o * .8 - UP * 2.2
            e = q + o * .35 - UP * 6.8 * k
            s.bar(p, q, .5, "mg1")
            s.bar(q, (q + e) / 2, 1.3 * k, "mb2", 2.4 * k)
            s.bar((q + e) / 2, e, 2.4 * k, "mb1", 2.8 * k)
            for g in range(6):
                a = g * math.tau / 6
                s.blob(e + np.array((math.cos(a), math.sin(a), 0)) * 3.2 * k - UP * .8, .95, "mb3")

    def lavender(s):
        """A tuft of slender spikes."""
        for _ in range(int(s.r.integers(4, 7))):
            f = s.stem(s.r.uniform(20, 33), .9, *s.r.normal(0, 3.4, 2))
            s.line(f, .7, .6, "mg4", b=.6, n=2)
            for t in np.linspace(.50, 1, 10):
                s.blob(f(t), 1.95 - 1.2 * (t - .5) / .5, ("mv3", "mv1", "mv2", "mv4")[min(3, int((t - .5) * 7 + s.r.random()))])

    def daisy(s):
        """Small and white, by the handful."""
        for _ in range(int(s.r.integers(3, 6))):
            f = s.stem(s.r.uniform(11, 20), 1.0, *s.r.normal(0, 6, 2))
            s.line(f, .6, .6, "mg4", n=2)
            d, a, b = s.frame(f)
            p = f(1.)
            for k in range(8):
                t = k * math.tau / 8
                o = a * math.cos(t) + b * math.sin(t)
                s.bar(p + o * 1.2, p + o * 4.6 + d * .5, .8, "mw1" if k % 2 else "mw2", .75)
            s.blob(p + d * .7, 1.4, "mw3")

    def clock(s):
        """A seed head coming apart downwind."""
        f = s.stem(s.r.uniform(26, 37), .9)
        s.line(f, .8, .6, "mg4")
        p, R = f(1.), s.r.uniform(6, 7.8)
        s.blob(p, 1.3, "mg5")
        for k in range(52):
            z = 1 - 2 * (k + .5) / 52
            t = k * 2.39996
            o = np.array((math.cos(t) * math.sqrt(1 - z * z), math.sin(t) * math.sqrt(1 - z * z), z))
            if o @ WIND < .55:
                s.blob(p + o * R, .8, "ms1" if k % 3 else "ms2", 1)

    def tuft(s):
        """Long grass, a dozen blades that all go the same way."""
        for _ in range(int(s.r.integers(10, 14))):
            f = s.stem(s.r.uniform(12, 25), .5, *(s.r.uniform(-1, 1, 2) * (13, 10)))
            s.line(f, 1.05, .45, ("mg1", "mg2", "mg3", "mg4", "mg5")[int(s.r.choice(5, p=(.32, .28, .2, .13, .07)))], n=4)


KINDS = {"lily": 3, "cup": 3, "bells": 3, "lavender": 3, "daisy": 3, "clock": 2, "tuft": 4}       # how many of each


def build(kind, v):
    s = Plant(list(KINDS).index(kind) * 17 + v * 5 + 3)
    getattr(s, kind)()
    g = s.s.g.astype(np.uint8)
    c = SIZE // 2
    x, y, z = np.nonzero(g)
    w, d = (int(max(c - q.min(), q.max() + 1 - c)) for q in (x, y))     # it stands on the middle of its model
    g = g[c - w:c + w, c - d:c + d, :z.max() + 1]
    m = V.Model(*g.shape)
    m.g[:] = g
    m.book, m.soft = BOOK, False
    m.extra["fine"] = .5
    name = "vx_fl_st_" + kind + ("_v%d" % (v + 1) if v else "")
    m.export(name, blend=False, preview=False)
    print(name, g.shape)


if __name__ == "__main__":
    for n in sys.argv[1:] or KINDS:
        for i in range(KINDS[n]):
            build(n, i)
