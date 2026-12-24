"""Galaxy at Large: the hand-drawn decks of the Thessil's two ships
(vx_sk_<ship>_*), in the "thessil" colours. Same rules as ship_decks.py, which
builds them; plans in godot/src/stations/ship_decks_thessil.gd. Their cabin
kit is "ths" in ship_cabin.py.

| Ship | What she is | Her own pieces |
|---|---|---|
| samara | a seed with room for one, out in both wings | nest (bed), sill (seedlings, a kettle), couch, study, basket |
| arbour | a garden with a kitchen at one end | hearth, bower, bed_a, bed_b, tree, pod (berth), drawers, vats, press, pond, couch |
"""
import math

from ship_cabin import S
from ship_decks import Deck, K, M, front, line3, model, np, part, rod, rr_mask
from ship_decks_small import grain

THS = S["ths"]
GREENS = (("th_deep", "th_deep2", "th_lime2"), ("th_lime2", "th_deep", "th_lime"), ("th_sage2", "th_deep2", "th_sage"), ("th_dark", "th_dark2", "th_deep"))


def booked(m):
    m.book = "thessil"
    return m


class Grown(Deck):
    """A deck painted in their own colours."""

    def slabs(self, ship):
        return {n: (lambda f=f: booked(f())) for n, f in super().slabs(ship).items()}


def boards(d, q, seed, along="y"):
    d.planks(q, ("wood_warm", "wood_warm2", "wood_warm"), "th_bark2", 8, along, seed)


def moss(d, q, seed):
    """Short moss, with paler tufts and a flower here and there."""
    n = grain(d, seed)
    soft = np.sin(d.X * 5.1 + seed) * np.sin(d.Y * 4.3 + seed * 2)
    d.put(q, "th_deep2")
    d.put(q & (n + soft * 0.3 > 0.72), "th_deep")
    d.put(q & (n + soft * 0.3 > 1.02), "th_lime2", 1)
    for i in range(int(q.sum() / 1024 * 1.6)):
        k = np.random.RandomState(seed * 97 + i)
        ys, xs = np.nonzero(q)
        j = k.randint(len(xs))
        d.put(q & (np.hypot(d.u - xs[j], d.v - ys[j]) < 1.5), ("th_petal", "th_cream", "th_eye")[i % 3], 1)


def leaf_inlay(d, q, x0, y0, x1, y1, w, mats=("th_deep", "th_deep2", "th_copper")):
    """A leaf laid into the boards, ribs in copper."""
    L = math.hypot(x1 - x0, y1 - y0)
    dx, dy = (x1 - x0) / L, (y1 - y0) / L
    t = ((d.X - x0) * dx + (d.Y - y0) * dy) / L
    u = (d.X - x0) * -dy + (d.Y - y0) * dx
    wide = w * np.sin(np.pi * np.clip(t, 0, 1) ** 0.75)
    on = q & (t > 0) & (t < 1) & (np.abs(u) < wide)
    d.put(on, mats[0])
    d.put(on & (np.mod(t * L * 2.6 - np.abs(u) * 1.6, 1) > 0.55), mats[1])
    d.put(on & (np.mod(t * L * 2.6 - np.abs(u) * 1.6, 1) < 0.1), mats[2])
    d.put(on & (np.abs(u) < 0.045), mats[2])
    d.put(on & (wide - np.abs(u) < 0.05), "th_lime2")


# ================================================================ growing things


def foliage(m, x, y, z, r, g=0, seed=1, squash=0.85):
    """A leafy ball in three greens, lit on top."""
    gx, gy, gz = m._grid()
    a, b, c = GREENS[g % len(GREENS)]
    e = ((gx - x) ** 2 + (gy - y) ** 2) / r ** 2 + ((gz - z) / (r * squash)) ** 2
    lump = 0.25 * np.sin(gx * 1.1 + seed) * np.sin(gy * 1.2 + seed * 2) * np.sin(gz * 1.3 + seed)
    q = e + lump < 1
    n = np.random.RandomState(seed).rand(*m.g.shape)
    m.fill(q, a)
    m.fill(q & (n > 0.72), b)
    m.fill(q & (gz > z + r * 0.2) & (n < 0.34), c)


def bloom(m, x, y, z, mat="th_petal", r=2.0):
    gx, gy, gz = m._grid()
    m.fill((np.hypot(gx - x, gy - y) < r) & (gz > z) & (gz < z + 2), mat)
    m.fill((np.hypot(gx - x, gy - y) < r * 0.45) & (gz > z) & (gz < z + 3), "th_eye")


def blade(m, a, b, w, mat="th_deep", rib="th_lime2"):
    """One long leaf from a to b, arching."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    n = int(np.linalg.norm(b - a) * 2) + 2
    s = np.cross(b - a, (0, 0, 1.0))
    s = s / max(np.linalg.norm(s), 1e-6)
    for t in np.linspace(0, 1, n):
        p = a + (b - a) * t + (0, 0, math.sin(t * math.pi) * np.linalg.norm(b - a) * 0.2)
        k = w * math.sin(math.pi * min(t * 0.92 + 0.08, 1)) ** 0.8
        for u in np.arange(-k, k + 0.5, 0.5):
            i, j, q = int(p[0] + s[0] * u + m.cx), int(p[1] + s[1] * u + m.cy), int(p[2])
            if 0 <= i < m.sx and 0 <= j < m.sy and 0 <= q < m.sz:
                m.g[i, j, q] = M[rib if abs(u) < 0.5 else mat]


def trough(m, x0, y0, x1, y1, h, r=5):
    """A planter: a wooden wall bound in copper, dark soil. Its soil's mask."""
    p = rr_mask(m, x0, y0, x1, y1, r)
    q = K.erode(p, 2)
    m.g[p, 0:h] = M["wood_warm2"]
    X, Y = K.xy(m)
    m.g[p & (np.mod(np.floor(X + 200), 7) == 0), 1:h - 2] = M["th_bark2"]
    m.g[p & ~K.erode(p, 1), h - 2:h] = M["th_copper"]
    m.g[p & ~K.erode(p, 1), 2:4] = M["th_copper2"]
    m.g[q, h - 2:h] = 0
    m.g[q, h - 3] = M["th_bark2"]
    n = np.random.RandomState(int(x1 * 7 + y1)).rand(m.sx, m.sy)
    m.g[q & (n > 0.7), h - 3] = M["th_bark"]
    return q


# ================================================================ the Samara


def samara_deck():
    """Boards the length of the seed and out into both wings; one leaf let into
    them down the middle, a round floor either side of it, and moss where bare
    feet land in the morning."""
    d = Grown(9, 13, "wood_warm2")
    al = d.area(0, 0, 9, 13)
    boards(d, al, 5)
    br = d.area(0, 2, 9, 5)
    for r in (1.15, 1.95, 2.75):
        d.put(br & d.ring(4.5, 1.7, r, r + 0.05), "th_copper")
    hab = d.area(0, 5, 9, 10)
    leaf_inlay(d, hab, 4.5, 9.75, 4.5, 5.25, 0.86)
    q = ((d.X - 1.15) / 0.72) ** 2 + ((d.Y - 8.1) / 1.45) ** 2 + 0.13 * np.sin(d.X * 9 + d.Y * 6) < 1
    moss(d, hab & q & (d.X < 1.75), 3)
    for x, y in ((2.55, 8.05), (7.0, 8.1)):
        for r0, r1, c in ((0, 1.12, "th_deep2"), (0.98, 1.03, "th_lime2"), (1.12, 1.18, "th_copper")):
            d.put(hab & d.ring(x, y, r0, r1), c)
    for x0, x1 in ((0, 0.12), (8.88, 9)):
        d.put(d.area(x0, 5, x1, 10), "th_copper2", 1)
    ho = d.area(2, 10, 7, 13)
    boards(d, ho, 9, "x")
    d.put(ho & (np.abs(np.abs(d.X - 4.5) - 1.32) < 0.05), "th_copper", 1)
    n = grain(d, 6)
    d.put(ho & (np.abs(d.X - 4.5) < 1.2) & (n > 0.94), "th_bark")
    for x, y, a in ((3.7, 11.2, 0.4), (5.3, 11.9, 2.2), (4.3, 12.4, 1.2)):                 # winged seeds that got away
        c, s = math.cos(a), math.sin(a)
        u, v = (d.X - x) * c + (d.Y - y) * s, (d.Y - y) * c - (d.X - x) * s
        d.put(ho & ((u / 0.2) ** 2 + (v / 0.07) ** 2 < 1), "th_oat", 1)
        d.put(ho & (np.hypot(u + 0.17, v) < 0.06), "th_terra2", 1)
    d.outline([(0, 5, 3), (10, 13, 2)])
    d.wear(al & (d.h == 0) & ~q, "th_bark", 12, 3, 0.3)
    return d


def nest():
    """Where the pilot sleeps: a bowl woven of root and copper, lined with
    moss, a leaf for a blanket."""
    m = model(40, 70, 44)
    X, Y = K.xy(m)
    e = np.sqrt((X / 17.0) ** 2 + (Y / 32.0) ** 2)
    a = np.arctan2(Y / 32.0, X / 17.0)
    for z in range(0, 13):
        k = 0.82 + 0.18 * (z / 12.0) ** 0.6
        m.g[(e < k), z] = M["th_bark"]
        weave = np.mod(np.floor(a * 9 / math.pi + z * 0.5), 2) == 0
        m.g[(e < k) & (e > k - 0.09) & weave, z] = M["wood_warm2"]
    m.g[(e < 1) & (e > 0.84), 13] = M["th_copper"]
    m.g[(e < 0.84), 8:13] = 0
    n = np.random.RandomState(4).rand(m.sx, m.sy)
    m.g[(e < 0.86), 8] = M["th_deep2"]
    m.g[(e < 0.86) & (n > 0.5), 9] = M["th_deep"]
    m.g[(e < 0.8) & (n > 0.88), 10] = M["th_sage"]
    p = rr_mask(m, -9, 14, 9, 25, 4)
    m.g[p, 9:14] = M["th_oat"]
    m.g[K.erode(p, 1), 14] = M["th_cream"]
    u = (Y + 28) / 40.0                                                                   # the leaf
    w = 13.5 * np.sin(math.pi * np.clip(u * 0.86 + 0.14, 0, 1)) ** 0.6
    q = (u > 0) & (u < 1) & (np.abs(X) < w)
    m.g[q, 11:13] = M["th_deep"]
    m.g[q & (np.mod(np.floor(Y + np.abs(X) * 0.8 + 90), 8) < 2), 12] = M["th_lime2"]
    m.g[q & (np.abs(X) < 1), 12:14] = M["th_lime"]
    line3(m, (-14, 27, 10), (-9, 29, 34), "th_bark", r=1.2)                               # a lamp flower over the pillow
    line3(m, (-9, 29, 34), (0, 23, 38), "th_deep2", r=1.0)
    m.ellipsoid((1, 21, 35), (4, 4, 4), "th_petal")
    m.ellipsoid((1, 20, 33), (2.6, 3, 2.6), "th_bloom")
    return m


def sill():
    """A long trough under the wall: seedlings in rows, one that got ahead,
    and a copper kettle on its own warm stone."""
    m = model(32, 66, 46)
    soil = trough(m, -13, -14, 13, 31, 14)
    X, Y = K.xy(m)
    for i, y in enumerate(range(-9, 28, 6)):
        for k, x in enumerate((-7, 0, 7)):
            h = 3 + (i * 5 + k * 3) % 5
            line3(m, (x, y, 11), (x, y, 11 + h), "th_lime2", r=0.6)
            for s in (-1, 1):
                blade(m, (x, y, 11 + h), (x + s * 3, y - 1, 13 + h), 1.0, "th_lime" if (i + k) % 3 else "th_deep")
            if (i * 3 + k) % 5 == 0:
                bloom(m, x, y, 12 + h, "th_petal", 1.6)
    line3(m, (7, 24, 12), (6, 25, 34), "th_deep2", r=0.9)
    for t, dx, dy in ((20, -8, -3), (25, 5, -7), (30, -7, 2), (34, 3, -6)):
        blade(m, (6, 25, t), (6 + dx, 25 + dy, t + 5), 2.6, "th_deep", "th_lime")
    m.box(-12, -31, 0, 12, -16, 9, "th_bark")
    front(m, -11, 11, 2, 7, "wood_warm2", proud=1)
    front(m, -2, 2, 4, 5, "th_copper", proud=1)
    m.g[rr_mask(m, -13, -32, 13, -15, 4), 9:11] = M["th_oat2"]
    rod(m, -3, -24, 6, 11, 12, "th_bloom")
    rod(m, -3, -24, 5, 12, 18, "th_copper")
    rod(m, -3, -24, 3.4, 18, 20, "th_copper2")
    line3(m, (2, -25, 15), (7, -27, 19), "th_copper", r=0.8)
    line3(m, (-7, -22, 18), (-3, -21, 24), "th_bark2", r=0.7)
    line3(m, (-3, -21, 24), (2, -22, 18), "th_bark2", r=0.7)
    rod(m, 8, -21, 2, 11, 15, "th_cream")
    return m


def basket():
    """The day's gathering, in the basket it was gathered in."""
    m = model(30, 28, 26)
    X, Y = K.xy(m)
    r = np.hypot(X, Y)
    for z in range(0, 12):
        k = 9 + z * 0.28
        m.g[r < k, z] = M["wood_warm2"]
        m.g[(r < k) & (np.mod(np.floor(np.degrees(np.arctan2(Y, X)) / 18) + z // 2, 2) == 0), z] = M["th_oat2"]
    m.g[(r < 12.4) & (r > 10), 12] = M["th_copper"]
    for i, (x, y, c) in enumerate(((-4, 3, "th_petal"), (4, 4, "th_eye"), (0, -4, "th_petal2"), (6, -3, "th_lime"), (-6, -3, "th_eye"), (0, 1, "th_petal"))):
        m.ellipsoid((x, y, 12 + i % 2), (4, 4, 3.6), c)
        m.g[int(x + m.cx), int(y + m.cy), 15:18] = M["th_deep2"]
    blade(m, (8, 6, 12), (13, 0, 17), 2.4)
    return m


def couch(col="th_teal", pillows=("th_petal2", "th_eye2")):
    """A seat in a half moon round a low table, facing the wing's windows."""
    m = model(68, 56, 30)
    X, Y = K.xy(m)
    r = np.hypot(X, (Y + 6) * 1.18)
    on = (r < 31) & (r > 17) & (Y > -4)
    m.g[on, 0:7] = M["gunmetal2"]
    m.g[on, 6] = M["th_copper"]
    m.g[K.erode(on, 1), 7:11] = M[col]
    a = np.arctan2(Y + 6, X)
    m.g[on & (np.mod(a, math.pi / 5) < 0.05), 9:11] = 0
    back = on & (r > 25.5)
    m.g[back, 7:20] = M["th_deep2"]
    m.g[back, 20] = M["th_lime2"]
    for s, c in ((-1, pillows[0]), (1, pillows[1])):
        q = rr_mask(m, s * 18 - 5, 6, s * 18 + 5, 12, 3)
        m.g[q, 11:18] = M[c]
    rod(m, 0, -8, 3, 0, 9, "gunmetal2")
    rod(m, 0, -8, 11, 9, 11, "wood_warm")
    m.g[(np.hypot(X, Y + 8) < 11) & (np.hypot(X, Y + 8) > 9.6), 10] = M["th_copper"]
    rod(m, -4, -6, 2.2, 11, 14, "th_cream")
    rod(m, 4, -10, 2.6, 11, 13, "th_copper")
    m.ellipsoid((4, -10, 14), (2, 2, 2), "th_bloom")
    return m


def study():
    """The desk she maps from: a chart table lit from under, sample jars above."""
    m = model(62, 34, 46)
    m.box(-29, -8, 0, -23, 11, 13, "gunmetal2")
    m.box(23, -8, 0, 29, 11, 13, "gunmetal2")
    m.box(-30, -10, 13, 30, 12, 15, "th_dark2")
    for x0, x1 in ((-30, 30),):
        front(m, x0, x1, 13, 15, "th_copper")
    m.g[rr_mask(m, -25, -8, 6, 6, 3), 15] = M["engine_dim"]
    X, Y = K.xy(m)
    t = rr_mask(m, -24, -7, 5, 5, 2)
    m.g[t & (np.mod(np.floor(np.hypot(X + 14, Y + 1)), 5) == 0), 15] = M["th_teal"]
    for x, y in ((-17, -3), (-8, 2), (0, -4)):
        rod(m, x, y, 1.4, 15, 17, "th_petal")
    m.box(-29, 8, 15, 29, 12, 38, "th_dark2")
    for z in (24, 32):
        m.box(-29, 3, z, 29, 9, z + 1, "th_copper2")
        for i, x in enumerate(range(-24, 28, 8)):
            rod(m, x, 6, 2.4, z + 1, z + 5, ("th_lime2", "th_teal", "th_petal", "th_eye", "th_sage")[(i + z) % 5])
            rod(m, x, 6, 2.0, z + 5, z + 6, "th_cream")
    rod(m, 18, -2, 3, 15, 17, "gunmetal2")
    line3(m, (18, -2, 17), (21, 1, 27), "th_copper", r=0.8)
    line3(m, (21, 1, 27), (14, -4, 29), "th_copper", r=0.8)
    m.ellipsoid((13, -5, 28), (3, 3, 2), "th_eye")
    return m


# ================================================================ the Arbour


def pond():
    """Still water in a round stone rim, lilies on it."""
    m = model(68, 60, 14)
    X, Y = K.xy(m)
    r = np.hypot(X, Y * 1.14)
    m.g[r < 31, 0:7] = M["th_oat2"]
    m.g[(r < 31) & (np.mod(np.arctan2(Y, X), math.pi / 9) < 0.06), 2:7] = M["th_bark2"]
    m.g[(r < 31) & (r > 29.4), 7] = M["th_copper"]
    m.g[r < 26, 5:7] = 0
    m.g[r < 26, 4] = M["th_teal"]
    m.g[(r < 26) & (np.mod(r + 2 * np.sin(np.arctan2(Y, X) * 3), 9) < 0.9), 4] = M["th_sage"]
    for i, (x, y, w) in enumerate(((-11, 6, 6), (8, 10, 5), (12, -6, 6), (-6, -10, 5), (-18, -3, 3.4))):
        q = np.hypot(X - x, Y - y)
        m.g[(q < w) & ~((np.abs(Y - y) < 1) & (X > x)), 5] = M[("th_deep", "th_lime2")[i % 2]]
        if i % 2 == 0:
            m.ellipsoid((x - 1, y + 1, 7), (2.4, 2.4, 1.8), "th_petal")
    return m



def arbour_deck():
    """Boards fore and aft, and between them a garden floor from wing to wing: moss, a stream
    that runs from bed to bed, and stepping stones nobody cut to match."""
    d = Grown(11, 23, "wood_warm2")
    boards(d, d.area(0, 0, 11, 9), 12)
    br = d.area(0, 2, 11, 5)
    for r in (1.3, 2.2, 3.1):
        d.put(br & d.ring(5.5, 1.6, r, r + 0.05), "th_copper")
    hab = d.area(0, 5, 11, 9)
    d.put(hab & d.ring(3.75, 7.45, 0, 1.45), "th_terra")
    for r0, r1, c in ((1.3, 1.38, "th_oat"), (0.95, 1.0, "th_copper"), (1.45, 1.52, "th_bark2")):
        d.put(hab & d.ring(3.75, 7.45, r0, r1), c)
    leaf_inlay(d, hab, 5.7, 8.9, 5.95, 5.2, 0.6)
    ga = d.area(0, 9, 11, 15)
    moss(d, ga, 7)
    run = 5.0 + 0.95 * np.sin((d.Y - 9.0) * 1.05)                                          # the stream
    a = np.abs(d.X - run)
    st = ga & (d.Y > 10.35) & (d.Y < 14.3)
    d.put(st & (a < 0.42), "th_oat2")
    d.put(st & (a < 0.33), "th_teal", -1)
    d.put(st & (a < 0.33) & (np.mod(d.Y * 3 + np.sin(d.X * 8) * 0.4, 1) < 0.12), "th_sage")
    n = grain(d, 11)
    for x, y, r in ((6.5, 9.45, 0.36), (6.65, 10.2, 0.34), (6.75, 11.0, 0.36), (6.75, 11.85, 0.33), (6.6, 12.7, 0.36), (6, 13.4, 0.34),
                    (5.2, 13.95, 0.36), (4.55, 14.6, 0.36), (5.6, 9.75, 0.28), (4.6, 9.9, 0.3), (3.6, 10.05, 0.3), (7.6, 10.0, 0.28), (8.4, 9.95, 0.28), (2.6, 10.1, 0.3), (1.7, 10.2, 0.28), (9.3, 10.1, 0.3)):
        q = np.hypot(d.X - x, (d.Y - y) * 1.25) + 0.05 * np.sin(d.X * 13 + d.Y * 9) < r
        d.put(ga & q, "th_oat2", 1)
        d.put(ga & q & (n > 0.72), "th_oat", 1)
    cr = d.area(0, 15, 11, 18)
    boards(d, cr, 23, "x")
    rug = d.area(1.6, 16.0, 9.4, 17.5, 0.3)
    d.put(rug, "th_oat", 1)
    d.put(rug & (np.mod(d.X, 0.5) < 0.2), "th_petal2", 1)
    d.put(rug & (np.mod(d.X + 0.25, 0.5) < 0.06), "th_deep", 1)
    ho = d.area(0, 18, 11, 23)
    boards(d, ho, 31)
    for x in (4.06, 6.94):
        d.put(ho & (d.Y > 19.4) & (np.abs(d.X - x) < 0.05), "th_copper", 1)
    d.put(ho & (np.abs(d.X - 5.5 - 0.2 * np.sin(d.Y * 1.7)) < 0.5) & (n > 0.86), "th_bark")
    for x0, x1 in ((2.05, 3.95), (7.05, 8.95)):
        q = d.area(x0, 20.03, x1, 22.95, 0.15) & ~d.area(x0 + 0.07, 20.1, x1 - 0.07, 22.88, 0.1)
        d.put(q, "th_lime2")
    d.outline([(0, 5, 3), (5, 9, 2), (18, 23, 2)])
    d.wear((hab | cr | ho) & (d.h == 0), "th_bark", 26, 4, 0.4)
    return d


def hearth():
    """A low round table grown in one piece, supper on it and four cushions."""
    m = model(70, 62, 26)
    X, Y = K.xy(m)
    for x, y, c in ((-24, 8, "th_petal2"), (24, 8, "th_sage"), (-20, -16, "th_eye2"), (20, -16, "th_teal")):
        rod(m, x, y, 8, 0, 7, "wood_warm2")
        rod(m, x, y, 8.4, 7, 10, c)
        rod(m, x, y, 7, 10, 11, c)
    rod(m, 0, 0, 5, 0, 13, "th_bark")
    for t in range(6):
        c, s = math.cos(t * math.pi / 3), math.sin(t * math.pi / 3)
        line3(m, (c * 12, s * 12, 0), (c * 3, s * 3, 11), "th_bark2", r=1.4)
    r = np.hypot(X, Y)
    m.g[r < 16, 13:16] = M["wood_warm"]
    m.g[(r < 16) & (np.mod(np.floor(r), 4) == 0), 15] = M["wood_warm2"]
    m.g[(r < 17) & (r > 15), 13:16] = M["th_copper"]
    rod(m, 0, 2, 5, 16, 20, "th_copper")
    rod(m, 0, 2, 4, 19, 20.5, "th_lime2")
    bloom(m, 1, 2, 19, "th_petal", 1.6)
    for x, y, c in ((-9, 5, "th_eye"), (9, 4, "th_petal"), (-7, -8, "th_lime"), (8, -8, "th_eye")):
        rod(m, x, y, 3.4, 16, 17, "th_cream")
        rod(m, x, y, 2.2, 17, 18.4, c)
    return m


def bower():
    """A seat under an arch of copper and leaves, for two or for one lying down."""
    m = model(48, 60, 52)
    X, Y = K.xy(m)
    p = rr_mask(m, -10, -25, 21, 25, 6)
    m.g[p, 0:8] = M["wood_warm2"]
    m.g[p & ~K.erode(p, 1), 6:8] = M["th_copper"]
    m.g[K.erode(p, 1), 8:12] = M["th_oat"]
    m.g[K.erode(p, 2), 12] = M["th_cream"]
    m.g[K.erode(p, 1) & (np.abs(Y) < 1), 11:13] = 0
    b = p & (X > 13)
    m.g[b, 8:22] = M["th_deep2"]
    m.g[b & (np.mod(np.floor(Y + 60), 6) < 1), 8:22] = M["th_dark"]
    m.g[b, 22] = M["th_lime2"]
    for y in (-24, 24):
        for t in np.linspace(0, math.pi * 0.62, 26):
            m.ellipsoid((19 - math.sin(t) * 24 * 0.7, y, 8 + 34 * math.sin(min(t, math.pi / 2)) - max(0, t - math.pi / 2) * 8), (1.5, 1.5, 1.5), "th_copper")
    line3(m, (17, -24, 41), (17, 24, 41), "th_copper2", r=1.0)
    for i, y in enumerate(range(-22, 24, 7)):
        foliage(m, 16 - (i % 2) * 4, y, 41 - i % 3, 5, i, 20 + i, 0.6)
        if i % 2:
            bloom(m, 13, y - 1, 43, "th_petal")
    for y, c in ((-15, "th_petal2"), (14, "th_eye2")):
        q = rr_mask(m, 6, y - 6, 13, y + 6, 3)
        m.g[q, 12:19] = M[c]
    return m


def garden_bed(v):
    """One of the long beds under the ribs: a crop row by row, sticks and
    string, and something in fruit at the end."""
    m = model(48, 104, 62)
    trough(m, -21, -49, 21, 49, 15, 9)
    k = np.random.RandomState(31 + v)
    for i, y in enumerate(range(-40, 42, 11)):
        kind = (i + v * 2) % 4
        for x in (-12, 0, 12):
            if kind == 0:                                                   # heads of something leafy
                foliage(m, x, y, 15, 5, 1, 33 + i + x, 0.6)
                foliage(m, x, y, 18, 2.6, 2, 5 + i, 0.8)
            elif kind == 1:                                                 # tall canes with fruit
                h = 34 + k.randint(8)
                line3(m, (x, y, 12), (x, y, h), "wood_warm", r=0.7)
                for z in range(18, h - 2, 6):
                    s = 1 if (z // 6) % 2 else -1
                    blade(m, (x, y, z), (x + s * 5, y - 3, z + 3), 2.0, "th_deep", "th_lime2")
                    m.ellipsoid((x - s * 2, y - 2.6, z + 1), (1.8, 1.8, 1.8), ("th_petal", "th_eye")[v])
            elif kind == 2:                                                 # flowers
                foliage(m, x, y, 15, 4.4, 0, 40 + i + x, 0.7)
                for q in range(4):
                    bloom(m, x + k.uniform(-4, 4), y + k.uniform(-4, 4), 18 + k.randint(3), ("th_petal", "th_cream", "th_bloom")[q % 3], 1.7)
            else:                                                           # ferns
                for t in range(6):
                    a = t * math.pi / 3 + i + x
                    blade(m, (x, y, 13), (x + math.cos(a) * 7, y + math.sin(a) * 5, 19 + t % 3 * 2), 1.5, "th_sage2", "th_sage")
        if kind == 1:
            line3(m, (-14, y, 33), (14, y, 33), "th_oat", r=0.6)
    for y in (-46, 46):                                                     # lamps on copper stems
        line3(m, (18, y, 12), (18, y, 46), "th_copper", r=1.1)
        line3(m, (18, y, 46), (8, y, 52), "th_copper", r=1.0)
        m.ellipsoid((6, y, 50), (4, 3.4, 3), "th_petal")
        m.ellipsoid((6, y, 48.6), (3, 2.6, 2.2), "th_bloom")
    return m


def tree():
    """The oldest thing aboard. The ship was grown round it."""
    m = model(96, 84, 92)
    X, Y = K.xy(m)
    r = np.hypot(X, Y * 1.25)
    m.g[r < 21, 0:3] = M["th_oat2"]
    m.g[r < 18, 0:5] = M["th_bark2"]
    m.g[(r < 18) & (np.random.RandomState(6).rand(m.sx, m.sy) > 0.6), 4] = M["th_deep"]
    for t in range(7):
        a = t * 0.9
        line3(m, (math.cos(a) * 15, math.sin(a) * 11, 4), (math.cos(a) * 3, math.sin(a) * 3, 13), "th_bark", r=2.0)
    P = [(0, 0, 4), (2, 1, 20), (-2, 2, 36), (1, 3, 52)]
    for i, w in enumerate((6.4, 5.0, 4.0)):
        line3(m, P[i], P[i + 1], "th_bark", r=w)
    line3(m, (3, -3, 6), (-3, -1, 40), "wood_warm2", r=1.4)
    for i, (x, y, z, w) in enumerate(((-24, 4, 58, 15), (22, 6, 60, 15), (-3, 16, 66, 17), (2, -14, 62, 13), (-14, -8, 68, 12), (13, -6, 70, 12), (0, 4, 76, 14))):
        line3(m, (0, 3, 44), (x * 0.8, y * 0.8, z), "th_bark", r=2.0)
        foliage(m, x, y, z, w, (0, 1, 3, 0, 1, 0, 1)[i], 60 + i, 0.72)
    k = np.random.RandomState(9)
    h = m.heights()
    for i in range(34):
        x, y = k.uniform(-34, 34), k.uniform(-24, 28)
        z = h[int(np.clip(x + m.cx, 0, m.sx - 1)), int(np.clip(y + m.cy, 0, m.sy - 1))]
        if 50 < z < m.sz - 4:
            bloom(m, x, y, z - 1, ("th_petal", "th_cream", "th_petal")[i % 3], 1.8)
    for x, z in ((-20, 46), (17, 47), (4, 45)):                             # lanterns
        line3(m, (x, -8, z), (x, -8, z + 10), "th_oat", r=0.5)
        m.ellipsoid((x, -8, z - 2), (3, 3, 3.6), "th_copper")
        m.ellipsoid((x, -9, z - 2), (2.4, 2.6, 2.8), "th_bloom")
    return m


def pod():
    """A berth like half a seed case, moss inside and a leaf that shuts."""
    m = model(38, 68, 42)
    X, Y = K.xy(m)
    e = np.sqrt((X / 15.5) ** 2 + (Y / 32.0) ** 2)
    for z in range(0, 24):
        k = 0.86 + 0.14 * math.sin(min(z / 14.0, 1) * 1.57)
        wall = (e < k) & ((e > k - 0.16) | (z < 9))
        if z > 13:
            wall &= Y > 4 + (z - 13) * 1.4
        m.g[wall, z] = M["th_terra"]
        m.g[wall & (np.mod(np.floor(np.arctan2(Y, X) * 5), 2) == 0), z] = M["th_terra2"]
    h = m.heights()
    rim = (e < 1) & (e > 0.83)
    for i, j in zip(*np.nonzero(rim & (h > 0))):
        m.g[i, j, h[i, j] - 1] = M["th_copper"]
    m.g[e < 0.84, 9:11] = M["th_deep2"]
    p = rr_mask(m, -8, 12, 8, 23, 4)
    m.g[p, 11:14] = M["th_cream"]
    q = (e < 0.8) & (Y < 8)
    m.g[q, 11:14] = M["th_sage2"]
    m.g[q & (np.mod(np.floor(Y + np.abs(X) * 0.7 + 90), 7) < 2), 13] = M["th_sage"]
    m.g[q & (np.abs(X) < 1), 13] = M["th_lime2"]
    m.g[q & (Y > 5), 14] = M["th_oat"]
    m.ellipsoid((0, 27, 27), (3.4, 3.4, 3.4), "th_petal")
    m.ellipsoid((0, 25.6, 26), (2.4, 2.6, 2.4), "th_bloom")
    return m


def drawers():
    """Forty small drawers of seed, each with a pressed leaf for a label."""
    m = model(30, 24, 44)
    m.box(-14, -5, 0, 14, 10, 34, "wood_warm2")
    for i in range(5):
        for j in range(4):
            x, z = -13 + i * 5.4, 2 + j * 8
            front(m, x, x + 4.4, z, z + 6, "wood_warm", proud=1)
            front(m, x + 1, x + 3, z + 3, z + 5, ("th_deep", "th_lime2", "th_petal2", "th_teal")[(i * 3 + j) % 4])
            front(m, x + 2, x + 3, z + 1, z + 2, "th_copper", proud=1)
    m.box(-15, -6, 34, 15, 11, 36, "th_copper2")
    rod(m, -8, 3, 4, 36, 41, "th_cream")
    foliage(m, 6, 3, 38, 4.6, 1, 8, 0.8)
    return m


def vats():
    """Where hull patches grow: two copper vats of green, one skinning over."""
    m = model(64, 40, 44)
    for x, c, c2 in ((-16, "th_lime", "th_lime2"), (16, "th_petal", "th_petal2")):
        rod(m, x, 2, 14, 0, 4, "th_bark2")
        rod(m, x, 2, 13, 4, 22, "th_copper")
        for z in (7, 17):
            rod(m, x, 2, 13.8, z, z + 2, "th_copper2")
        rod(m, x, 2, 11, 18, 22, "empty")
        rod(m, x, 2, 11, 17, 20, c2)
        X, Y = K.xy(m)
        q = np.hypot(X - x, Y - 2) < 10.6
        n = np.sin(X * 0.7 + x) * np.sin(Y * 0.8)
        m.g[q & (n > 0.25), 20] = M[c]
        front(m, x - 4, x + 4, 10, 15, "glass", proud=1)
        front(m, x - 3, x + 3, 11, 13, c)
    line3(m, (-16, 12, 20), (-16, 14, 36), "th_copper", r=1.4)
    line3(m, (-16, 14, 36), (16, 14, 36), "th_copper", r=1.4)
    line3(m, (16, 14, 36), (16, 12, 20), "th_copper", r=1.4)
    rod(m, 0, 14, 4, 32, 40, "th_copper2")
    front(m, -2, 2, 34, 38, "th_bloom", proud=1)
    return m


def press():
    """The bench where they are pressed flat, a finished pile of leaf plate."""
    m = model(72, 40, 40)
    m.box(-32, -9, 0, 32, 11, 11, "th_bark")
    for x in (-30, -9, 12):
        front(m, x, x + 18, 2, 9, "wood_warm2", proud=1)
        front(m, x + 7, x + 11, 6, 7, "th_copper", proud=1)
    m.box(-34, -11, 11, 34, 13, 14, "wood_warm")
    for x in (-26, -4):
        rod(m, x, 2, 1.6, 14, 34, "th_copper")
    m.box(-28, -7, 14, -2, 10, 16, "th_copper2")
    m.box(-27, -6, 16, -3, 9, 18, "th_deep")
    m.box(-28, -7, 22, -2, 10, 25, "th_copper")
    m.box(-29, -1, 34, -1, 5, 37, "th_copper2")
    rod(m, -15, 2, 2.2, 25, 38, "th_oat2")
    for i in range(5):
        c = ("th_deep", "th_lime2", "th_deep2")[i % 3]
        m.box(6 + i % 2, -6, 14 + i * 2, 24 + i % 2, 9, 16 + i * 2, c)
        front(m, 6, 25, 14 + i * 2, 15 + i * 2, "th_dark")
    rod(m, 29, -3, 2.6, 14, 21, "th_cream")
    blade(m, (29, -3, 21), (24, -8, 28), 2.0)
    blade(m, (29, -3, 21), (33, 1, 29), 2.0, "th_lime2", "th_lime")
    return m


PIECES = {s: {n: (lambda f=f: booked(f())) for n, f in d.items()} for s, d in {
    "samara": {"part": lambda: part(THS), "nest": nest, "sill": sill, "couch": couch, "study": study, "basket": basket},
    "arbour": {"part": lambda: part(THS), "hearth": hearth, "bower": bower, "bed_a": lambda: garden_bed(0), "bed_b": lambda: garden_bed(1),
               "tree": tree, "pod": pod, "drawers": drawers, "vats": vats, "press": press, "pond": pond, "couch": lambda: couch("th_sage", ("th_eye2", "th_petal2"))},
}.items()}
DECKS = {"samara": samara_deck, "arbour": arbour_deck}
