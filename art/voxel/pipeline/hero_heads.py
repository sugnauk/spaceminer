"""Galaxy at Large: HERO HEADS, whole heads made by hand. Face, hair and
beard are sculpted as one design; the player picks one and changes its
colours (personal.gd draw_head, look key "hero").

Run from the repo root:
    python3 art/voxel/pipeline/hero_heads.py [names...] [--fast]

vx_chr_hero_<key>      the face: skin slot, eyes, scars, metal
vx_chr_herohair_<key>  hair, brows and beard: hair slot, ties and rings

Everything is measured in the armour's blocks (x forward, y left, z up; head
x, y -5..5, z 28..39, the size of a helmet) and drawn on the grid of heads.py,
two cells to a block, so the face can match the armour's planes while hair is
built from finer voxels. Hair is made of locks (Hair.lock): tapering strands
laid over the skull, dark where two of them meet.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import heads as H  # noqa: E402
import voxlib as V  # noqa: E402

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


# ------------------------------------------------------------------- faces


def face(iris, jaw=4.0, chin=2.0, fem=False, lips="wood_warm2", old=False, stubble=False):
    """A head cut in planes: a brow shelf over sunk eyes, cheekbones, a jaw."""
    m = H.model()
    put(m, b(-3, 2, -3, 3, 26, 29.5), SH)                            # neck
    s = b(-5, 5, -5, 5, 31.5, 39)
    for ax in (np.abs(X), ):
        s &= ~((ax > 4.5) & (AY > 3.5)) & ~((ax > 4) & (AY > 4)) & ~((ax > 3.5) & (AY > 4.5))
        e = np.maximum(ax, AY)
        s &= ~((Z > 38.5) & (e > 3.5)) & ~((Z > 38) & (e > 4)) & ~((Z > 37) & (e > 4.5))
        s &= ~((Z > 37.5) & (ax > 3.5) & (AY > 3.5))
    put(m, s, SK)
    half = np.interp(Z, (28, 29, 31, 32), (chin, chin + 1.0, jaw, jaw + 0.5))
    front = np.interp(Z, (28, 28.5, 32), (4.5, 5, 5))
    back = np.interp(Z, (28, 30, 32), (0, -2.5, -4.5))
    j = (AY < half) & (X < front - (AY > half - 1) * 0.5 - (AY > half - 0.5) * 0.5) & (X > back) & (Z > 28) & (Z < 32)
    put(m, j, SK)
    put(m, j & (Z < 28.5), SH)
    put(m, j & (X < 1.5) & (Z < 30), SH)                             # under the jaw
    # brow, sockets and eyes
    put(m, bb(4, 5, 0.8, 4, 33, 35), 0)
    put(m, bb(3.5, 4, 0.8, 4, 33, 35), SH)
    put(m, bb(3.5, 4.5, 1, 3.5, 33, 34), "white")
    put(m, bb(4, 4.5, 1.5, 2.5, 33, 34), iris)
    put(m, bb(4, 4.5, 1.5, 2, 33.5, 34), "dark")
    put(m, bb(3.5, 4.5, 1, 4, 34.5, 35), SK if not fem else SH)         # a heavy lid and its lash line
    put(m, bb(4, 5 if fem else 4.5, 1, 4 if fem else 3.5, 34, 34.5), "dark")
    if fem:
        put(m, bb(4, 5, 3.5, 4.5, 34.5, 35), "dark")
    put(m, bb(4.5, 5, 0.8, 4.2, 35, 35.5), SK)
    if not fem:
        put(m, bb(4.5, 5.5, 0.5, 4, 35.5, 36), SK)
    # nose
    w = 0.5 if fem else 1.0
    put(m, bb(4, 5.5, 0, w, 32, 35.5), SK)
    put(m, bb(5, 6, 0, 0.5 if fem else 1, 31.5, 33.5 if not fem else 33), SK)
    if not fem:
        put(m, bb(6, 6.5, 0, 0.5, 32, 33), SK)
        put(m, bb(4.5, 5.5, 1, 1.5, 31.5, 32.5), SK)
    put(m, bb(4.5, 6, 0, 1, 31.5, 32), SH)
    # cheekbones and the hollow under them
    put(m, bb(4, 5, 2, 4, 32, 33), SK)
    put(m, bb(4.5, 5.5, 2.5, 4, 31.5, 32.5), SK)
    put(m, bb(3.5, 5, 3, 5, 30.5, 31.5) & (m.g != 0), SH)
    # mouth and chin
    if fem:
        put(m, b(4.5, 5.5, -1, 1, 30, 30.5), lips)
        put(m, b(4.5, 5.5, -1.5, 1.5, 30.5, 31), lips)
    else:
        put(m, b(4, 5, -2, 2, 30, 30.5), lips)
        put(m, b(4.5, 5.5, -1.5, 1.5, 29.5, 30), SH)
    put(m, b(4, 5.5, -1.5, 1.5, 28.5, 29.5) if not fem else b(4, 5.5, -1, 1, 28.5, 29.5), SK)
    # ears
    put(m, bb(-1, 1, 5, 6, 32, 35), SK)
    put(m, bb(-1.5, 0, 5, 5.5, 33, 35.5), SK)
    put(m, bb(0, 0.5, 5.5, 6, 32.5, 34.5), SH)
    if old:
        put(m, bb(4.5, 5, 0, 2.5, 36.5, 37), SH)                      # furrows, bags, laughter lines
        put(m, bb(4.5, 5, 0, 1.5, 37.5, 38) & (m.g != 0), SH)
        put(m, bb(4.5, 5, 1.5, 3, 32.5, 33), SH)
    if stubble:
        put(m, j & (X > 1) & (Z < 30), SH)
    return m


# -------------------------------------------------------------------- hair


def _axes(d, g):
    n = (np.abs(d[0] / 5.0) ** 4 + np.abs(d[1] / 5.0) ** 4 + np.abs(d[2] / 5.6) ** 4) ** 0.25
    return tuple(c + q * (1 / n + g) for c, q in zip((0, 0, 33.5), d))


def lane(a, s, g=0.4):
    """A point on the skull: a degrees over the top from the front, s across."""
    a, c = np.radians(a), np.sqrt(max(0.0, 1 - s * s))
    return _axes((np.cos(a) * c, s, np.sin(a) * c), g)


def surf(th, el, g=0.4):
    """A point on the skull: th degrees round from the front, el up."""
    th, el = np.radians(th), np.radians(el)
    return _axes((np.cos(el) * np.cos(th), np.cos(el) * np.sin(th), np.sin(el)), g)


def smooth(pts, n=5):
    """The same path with its corners rounded (Catmull-Rom)."""
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-2]]


class Hair:
    def __init__(self):
        self.best = np.full(X.shape, 9.0)
        self.next = np.full(X.shape, 9.0)
        self.under = np.zeros(X.shape, bool)
        self.extra = []

    def lock(self, pts, r=1.0, tip=0.35, root=None):
        """One strand along pts: root radius, full radius, tapering to its tip."""
        p = np.array(smooth(pts))
        n = len(p) - 1
        root = r * 0.8 if root is None else root
        rad = np.interp(np.linspace(0, 1, n + 1), (0, 0.25, 0.6, 1), (root, r, r * 0.95, tip))
        lo, hi = p.min(0) - r - 1, p.max(0) + r + 1
        ii = tuple(slice(max(0, int((lo[k] + c) * 2)), max(0, int((hi[k] + c) * 2) + 1)) for k, c in enumerate((H.SX / 4, H.SY / 4, 0)))
        x, y, z = X[ii], Y[ii], Z[ii]
        d = np.full(x.shape, 9.0)
        for i in range(n):
            a, q = p[i], p[i + 1] - p[i]
            t = np.clip(((x - a[0]) * q[0] + (y - a[1]) * q[1] + (z - a[2]) * q[2]) / max(q @ q, 1e-6), 0, 1)
            e = np.sqrt((x - a[0] - q[0] * t) ** 2 + (y - a[1] - q[1] * t) ** 2 + (z - a[2] - q[2] * t) ** 2)
            d = np.minimum(d, e / (rad[i] + (rad[i + 1] - rad[i]) * t))
        old = self.best[ii]
        self.next[ii] = np.where(d < old, old, np.minimum(self.next[ii], d))
        self.best[ii] = np.minimum(old, d)

    def both(self, pts, *a, **k):
        for s in (1, -1):
            self.lock([(q[0], q[1] * s, q[2]) for q in pts], *a, **k)

    def add(self, sel, mat):
        """A tie, a ring, a band: painted last."""
        self.extra.append((sel, mat))

    def scalp(self, sel):
        """A thin dark coat under the locks, so no skin shows between them."""
        shell = (np.abs(X) < 5.5) & (AY < 5.5) & (Z < 39.5) & ~((np.abs(X) > 4.5) & (AY > 4.5)) & ~((Z > 38.5) & (np.maximum(np.abs(X), AY) > 4.5))
        self.under |= shell & sel

    def plait(self, a, z0, r=0.9, tie="gold"):
        """A three-strand plait hanging from point a down to z0."""
        z, k = a[2], 0
        while z > z0 + 0.8:
            o = 0.45 * (1 if k % 2 else -1)
            self.lock([(a[0], a[1] - o, z), (a[0] + 0.25, a[1] + o * 1.2, z - 1.3)], r, r * 0.55)
            z, k = z - 1.0, k + 1
        ring = b(a[0] - r - 0.1, a[0] + r + 0.4, a[1] - r - 0.1, a[1] + r + 0.1, z - 0.3, z + 0.7)
        self.lock([(a[0], a[1], z), (a[0], a[1], z - 1.8)], r * 0.8, 0.3)
        self.add(ring, tie)

    def finish(self, skin):
        m = H.model()
        put(m, self.under & (skin.g == 0), SH)
        s = (self.best < 1) & (skin.g == 0)
        put(m, s, SK)
        put(m, s & (self.next < 1.12) & (self.next - self.best < 0.3), SH)   # where two locks meet
        for sel, mat in self.extra:
            put(m, sel & (skin.g == 0), mat)
        H._crumbs(m.g, 6)
        m.g[((skin.g != 0) | H.trunk()) & (m.g == 0)] = H.MASK
        return H.crop(m, True)


def brows(h, y0=0.9, y1=4.0, z0=35.4, z1=36.0, r=0.6, x=5.1):
    for s in (1, -1):
        h.add(rod([(x, y0 * s, z0), (x, (y0 * 0.4 + y1 * 0.6) * s, z1 + 0.1), (x - 0.6, y1 * s, z1 - 0.3)], r, r * 0.8), SK)


def swept(h, ends, n=9, a0=52, r=1.05, wave=0.0, out=0.55, wide=0.93):
    """Hair combed straight back from the hairline and hanging behind."""
    for i, s in enumerate(np.linspace(-wide, wide, n)):
        k = abs(s)
        start = a0 - 12 * k
        w = wave * (1 if i % 2 else -1)
        g = out + 0.3 * (i % 2)
        y = s * 5.6
        z1 = ends + 1.3 * k + 0.9 * (i % 2)
        h.lock([lane(start, s, 0.2), lane(start + 22, s, g + 0.35), lane(95, s, g + 0.1), lane(140, s, g), (-5.9 - g * 0.6, y, 34), (-6.2 - g * 0.6, y + w, 30.5),
                (-6.6 - g * 0.4, y - w, (30 + z1) / 2 - 1), (-6.4, y + w * 0.5, z1)], r, 0.4)


def corsair():
    m = face("blue", jaw=4.0, chin=2.5)
    put(m, b(4, 5.5, -3.8, -0.8, 32.5, 35.5), "dark")                 # the patch and its strap
    put(m, b(5, 6, -3.3, -1.3, 33, 35), "gunmetal2")
    put(m, b(5.5, 6, -2.6, -2, 33.6, 34.4), "brass")
    h = Hair()
    h.scalp((X < 1) & (Z > 29) & ((X < -1.5) | (Z > 35)) | (Z > 38))
    swept(h, 24.5, wave=0.45)
    for s in (1, -1):                                                  # sides, over the ears and down
        h.lock([lane(38, 0.8 * s, 0.1), (1, 5.4 * s, 36.6), (-2, 6 * s, 34.6), (-4, 6.1 * s, 31), (-4.6, 5.8 * s, 27)], 1.0, 0.4)
        h.lock([(2.6, 5.1 * s, 36.5), (-1, 5.8 * s, 36), (-3, 6.1 * s, 33), (-3.2, 6 * s, 29.5)], 0.8, 0.35)
    strap = (np.abs(Z - 36.3 - (Y + 1) * 0.12) < 0.45) & (np.maximum(np.abs(X), AY) > 4.4) & (X > -1)
    h.add(strap & (X > 2) & (np.maximum(np.abs(X), AY) < 5.6), "dark")
    brows(h)
    for y in (0.6, 1.8, 3.0):                                          # beard
        h.both([(5, y, 30.0 if y > 1 else 29.3), (5.7, y * 0.95, 28.4), (5.6, y * 0.8, 26.2)], 0.85, 0.4)
    h.both([(1, 5, 33), (2, 5, 31), (3.2, 4.3, 28.8), (4.2, 3.4, 26.8)], 0.95, 0.4)
    h.both([(3, 4.8, 31.6), (4.2, 4, 30), (4.9, 3.6, 28), (5, 2.8, 26.5)], 0.85, 0.4)
    h.both([(5.6, 0.3, 31.3), (5.8, 1.6, 31.1), (5.4, 3, 30.2), (5.0, 3.7, 28.8)], 0.7, 0.3)
    h.plait((5.6, 0, 27.4), 21.5, 0.9)
    h.plait((5.0, 2.5, 27), 23.5, 0.7)
    h.plait((5.0, -2.5, 27), 23.5, 0.7)
    h.add(rod([(0.2, 6.2, 32), (0.2, 6.6, 31.2), (0.2, 6.2, 30.5)], 0.4), "gold")
    return m, h


def pilot():
    m = face("teal", jaw=3.5, chin=1.5, fem=True, lips="war_red2")
    put(m, bb(4.5, 5.5, 2, 4, 32, 32.5), "teal")
    put(m, b(4.5, 5.5, 2.5, 3, 31, 32), "teal")
    h = Hair()
    h.scalp((X < 1) & (Z > 30) | (Z > 38))
    top = lambda s: (1.5, 1.4 + 0.5 * s, 39.6)
    for th in range(75, 290, 17):                                      # from the parting, down to a blunt line
        y = np.sin(np.radians(th))
        x = np.cos(np.radians(th))
        g = 0.6 + 0.25 * ((th // 17) % 2)
        c = (min(1.5, 2.5 * x + 0.5), 1.4 if y > 0 else 0.6, 39.5)
        low = surf(th, 0, g + 0.2)
        h.lock([c, surf(th, 55, g), surf(th, 28, g + 0.25), low, (low[0] * 1.04, low[1] * 1.04, 31), (low[0] * 0.92, low[1] * 0.92, 28.8)], 1.1, 0.75)
    for s, z in ((1, 29), (-1, 28)):                                   # two long front pieces
        h.lock([(2.5, 1.2 * s, 39.4), surf(48 * s, 42, 0.5), (3.6, 5 * s, 35), (3.5, 5.5 * s, 32), (3.8, 4.9 * s, z)], 1.05, 0.6)
    h.lock([(2.6, 1.8, 39.4), (5.1, 0.2, 38.6), (5.7, -2, 37.2), (4.8, -4.4, 35.6)], 1.05, 0.5)   # the fringe, swept over
    h.lock([(1.8, 1.6, 39.6), (4.8, -0.9, 39), (5.1, -3.2, 37.7), (4, -5, 36)], 0.95, 0.5)
    h.lock([(3.2, 2, 39.2), (5.5, 1.2, 37.9), (5.8, -0.6, 36.7), (5.4, -2.2, 35.9)], 0.75, 0.35)
    h.lock([(2.6, 1.9, 39.4), (5, 2.9, 38.2), (4.9, 4.2, 36.6)], 0.95, 0.5)
    brows(h, y1=3.8, z0=35.5, z1=35.9, r=0.38, x=5.0)
    return m, h


def reaver():
    m = face("ochre", jaw=4.5, chin=2.8)
    side = (m.g == V.M[SK]) & (Z > 34) & ((X < 0.5) | (Z > 37.5)) & ~((AY > 5) & (X > -2)) & (X < 3)
    put(m, side, SH)                                                   # shaved sides
    put(m, bb(4.5, 5, 0.8, 4.5, 32.5, 33) & (m.g != 0), "dark")        # war paint
    put(m, bb(1, 4.5, 4.2, 5, 33, 35) & (m.g != 0), "dark")
    put(m, bb(4, 5.5, 2, 2.6, 29, 33) & (m.g != 0), "dark")
    put(m, bb(-0.6, 0.6, 5.5, 7, 30.5, 32), "ivory")
    put(m, b(6, 6.6, -1, 1, 31, 32), "gold")
    h = Hair()
    h.scalp((AY < 1.5) & (X < 3.5) & ((Z > 38) | (X < -4)) & (Z > 31))
    for i, a in enumerate(range(48, 200, 14)):                         # a crest of flames
        up = np.interp(a, (48, 80, 120, 170, 200), (3.2, 5.4, 5.8, 4.0, 2.4))
        lean = np.interp(a, (48, 120, 200), (8, 24, 14))
        for s in (0.55, -0.55) if i % 2 else (0,):
            p0, p1, p2 = lane(a, s / 5, 0), lane(a + lean * 0.4, s / 5, up * 0.55), lane(a + lean, s / 6, up)
            h.lock([(p0[0], s, p0[2]), (p1[0], s * 1.6, p1[2]), (p2[0], s, p2[2])], 1.35, 0.3, 1.2)
    h.lock([(-6, 0, 33), (-7, 0, 31), (-7.4, 0, 28), (-7, 0, 25.5)], 1.1, 0.4)
    h.add(b(-8.6, -5.6, -1.3, 1.3, 29.6, 30.6), "gold")
    brows(h, z0=35.2, z1=36.2, r=0.55)
    for y in (0.6, 1.7):                                               # chin tuft
        h.both([(5.1, y, 29.4), (5.6, y * 0.8, 28), (5.5, y * 0.4, 25.6)], 0.75, 0.3)
    return m, h


def captain():
    m = face("blue", jaw=4.0, chin=2.5, old=True)
    for z in (31.5, 32, 35, 35.5, 36, 36.5, 37, 37.5):                  # the scar
        put(m, b(4, 6, -3 + (z - 31) * 0.1, -2.4 + (z - 31) * 0.1, z, z + 0.5) & (m.g != 0), "war_red2")
    h = Hair()
    h.scalp((X < 1) & (Z > 29) & ((X < -1.5) | (Z > 35)) | (Z > 38))
    swept(h, 27, n=9, a0=56, r=1.1, wave=0.15, out=0.6)
    for s in (1, -1):
        h.lock([lane(42, 0.85 * s, 0.1), (1, 5.5 * s, 36.6), (-2, 6.1 * s, 34.8), (-4, 6.2 * s, 31.5), (-4.8, 5.8 * s, 28.5)], 1.1, 0.4)
        h.lock([(2.6, 5.1 * s, 36.4), (-0.6, 5.9 * s, 36.2), (-2.6, 6.2 * s, 33.6), (-3, 6 * s, 30.5)], 0.85, 0.4)
    brows(h, r=0.75, x=5.3, z0=35.5, z1=36.2)
    h.both([(1.2, 5, 34), (1.8, 5.2, 31.5), (2.8, 4.8, 28.8), (4, 3.6, 25.8)], 1.05, 0.5)
    h.both([(3, 4.8, 31.8), (4.2, 4.2, 30), (5, 3.6, 27.6), (5.3, 2.2, 24.6)], 1.0, 0.5)
    for y in (0.0, 1.1, 2.2, 3.2):
        for s in ((1,) if not y else (1, -1)):
            h.lock([(4.8, y * s, 29.6), (5.9, y * s, 28), (6.2, y * 0.85 * s, 25.5), (6, y * 0.55 * s, 22.6 + y * 0.3)], 0.95, 0.5)
    h.add((X > 4) & (np.hypot(X - 5.7, Y) < 2.4) & (Z > 23.6) & (Z < 24.6), "gold")
    h.both([(5.8, 0.3, 31.4), (6.1, 1.6, 31.3), (5.9, 3.2, 30.3), (5.4, 4.6, 29.6), (5.0, 5.2, 30.4)], 0.8, 0.3)
    return m, h


def duellist():
    m = face("gold", jaw=3.4, chin=1.5, fem=True, lips="war_red")
    put(m, bb(4.5, 5.5, 2, 4.5, 32, 32.5) & (m.g != 0), "war_red")
    put(m, bb(2, 4.5, 4, 5, 33.5, 34) & (m.g != 0), "war_red")
    put(m, b(4.5, 5, -0.5, 0.5, 36.5, 37.5), "war_red")
    h = Hair()
    h.scalp((X < 1) & (Z > 30) & ((X < -1.5) | (Z > 35)) | (Z > 37.5))
    knot = (-4.2, 0, 40.2)
    for s in np.linspace(-0.9, 0.9, 8):                                # drawn back from the brow
        h.lock([lane(50 - 12 * abs(s), s, 0.1), lane(75, s, 0.6), lane(105, s * 0.7, 0.7), knot], 0.95, 0.7)
    for th in (105, 125, 145, 165, 180, 195, 215, 235, 255):           # and up from the nape
        h.lock([surf(th, -36 if 140 < th < 220 else -22, 0.1), surf(th, 5, 0.5), surf(th * 0.7 + 54, 35, 0.6), knot], 0.95, 0.7)
    h.add(rod([(-4.6, 0, 40.4), (-6, 0, 42)], 1.7), "war_red")
    h.add(rod([(-5.0, 0, 40.9), (-5.3, 0, 41.2)], 1.95), "gold")
    for k in range(8):                                                 # the tail
        q = k * np.pi / 4
        o, u = np.cos(q), np.sin(q)
        f = 0.8 + 0.4 * (k % 2)
        h.lock([(-5.6, o * 0.8, 41.4 + u * 0.6), (-8 - u * 0.6, o * 1.3, 43.6 + u), (-10.6 - u * 0.9, o * 1.6, 40.6 + u * 0.6), (-11.4 - u * 0.9, o * 1.7 + 0.4, 35.5),
                (-10.6 - u * 0.7, o * 1.4 - 0.4, 30), (-9.8 - u * 0.4, o * 0.6 + 0.3, 25.5 - f)], 1.05, 0.3)
    for s in (1, -1):                                                  # loose strands by the cheeks
        h.lock([lane(52, 0.42 * s, 0.2), (5.2, 3.8 * s, 37), (4.4, 5 * s, 34), (3.9, 5.2 * s, 31), (4.3, 4.6 * s, 27.6)], 0.8, 0.3)
    brows(h, y1=4, z0=35.4, z1=36.1, r=0.38, x=5.0)
    return m, h


def bruiser():
    m = face("green_glow_dim", jaw=5.0, chin=3.4)
    put(m, b(-3, 5.5, -5.5, -0.8, 35.5, 39.5) & (m.g != 0), "steel2")    # the plate
    put(m, b(-3, 5.5, -1.3, -0.8, 35.5, 39.5) & (m.g != 0), "gunmetal2")
    put(m, b(-3.5, -3, -5.5, -0.8, 35.5, 39.5) & (m.g != 0), "gunmetal2")
    for x in (-2, 0.5, 3):
        put(m, b(x, x + 0.5, -2.2, -1.7, 38, 39.5) & (m.g != 0), "brass")
    put(m, b(3.5, 5.5, -4.2, -0.8, 32.5, 36), "gunmetal")
    put(m, (np.hypot(Y + 2.5, Z - 34.2) < 1.5) & (X > 4) & (X < 6.5), "gunmetal2")
    put(m, (np.hypot(Y + 2.5, Z - 34.2) < 0.9) & (X > 5.5) & (X < 6.5), "red_glow_dim")
    put(m, (np.abs(Z - 34) < 0.5) & (Y < -4) & (X > -2) & (X < 4) & (m.g != 0), "gunmetal")
    put(m, bb(-5, 0, 0, 2.6, 28, 32) & (X < -3) & (m.g != 0), SH)
    put(m, bb(0, 0.6, 5.8, 6.5, 31.5, 32.5), "gold")
    for z in (31, 33.2):                                               # folds at the back of a thick neck
        put(m, b(-5.5, -3.5, -3, 3, z, z + 0.5) & (m.g != 0), SH)
    h = Hair()
    h.add(rod([(5.4, 0.9, 35.3), (5.4, 2.8, 36.0), (4.8, 4, 35.6)], 0.75), SK)
    for k, x in enumerate((0.6, 1.8, 3.0)):                            # mutton chops, combed forward
        h.both([(x - 0.4, 5.1, 34.6 - k * 0.9), (x + 0.4, 5.5, 32), (x + 1.4, 5.3, 29.8), (x + 2.2, 4.6 - k * 0.3, 27.6 + k * 0.3)], 1.0, 0.45)
    h.both([(4.2, 4.6, 31.2), (4.9, 4, 29.6), (5.2, 3.4, 27.4)], 0.9, 0.4)
    h.both([(5.7, 0.2, 31.5), (6.1, 1.4, 31.4), (5.8, 2.8, 30.4), (5.5, 3.2, 28.6), (5.3, 3.1, 26.6)], 0.95, 0.4)
    return m, h


HEROES = {"corsair": corsair, "pilot": pilot, "reaver": reaver, "captain": captain, "duellist": duellist, "bruiser": bruiser}
MODELS = {}
for _k in HEROES:
    MODELS["vx_chr_hero_" + _k] = (lambda k=_k: H.crop(HEROES[k]()[0]))
    MODELS["vx_chr_herohair_" + _k] = (lambda k=_k: (lambda f: f[1].finish(f[0]))(HEROES[k]()))


def main():
    fast = "--fast" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    todo = [k for k in MODELS if not names or any(k.startswith(n) for n in names)]
    for n in todo:
        MODELS[n]().export(n, blend=not fast, preview=not fast)
    print("built", len(todo))


if __name__ == "__main__":
    main()
