"""Galaxy at Large: the houses of the crystal cities (Prism Reach, Last Light,
Thousandvoice and the rest), for city_houses.py: grown crystal and cut glass,
geodes, lenses, stained windows, pipes the wind plays. Colours: voxlib.py book
"h_glass"; a crystal takes three shades of one of them.
"""
import math

import numpy as np

from buildkit import PAINT, STOREY as S, TRIM, Build
from city_hive import grow, limb

G = 3
LIT = ("hg_lamp", "hg_lamp", "hg_hot", "hg_lamp2", "hg_pink")
FRAME = "hg_brass2"
VIO, ROSE, SEA, AMB, ICE = (tuple("hg_%s%s" % (q, k) for k in ("", "2", "3")) for q in ("vio", "rose", "sea", "amb", "ice"))
OWN = (PAINT, TRIM, "hg_white")


def start(low, high, seed):
    b = Build(118, 70 if low else 94, high, "h_glass", seed)
    b.put(-58, 58, -(33 if low else 45), 34 if low else 46, 0, G, "hg_slate")
    n = b.noise(b.sx, b.sy, 5)
    on = b.g[:, :, G - 1] > 0
    b.g[:, :, G - 1][on & (n > 0.6)] = b.m("hg_stone2")
    return b


# ---------------------------------------------------------------- textures

def stone(b):
    return b.brick("hg_stone", "hg_stone2", "hg_stone3", "hg_slate", 14, 8)


def dark(b):
    return b.brick("hg_slate", "hg_slate2", "hg_stone2", "hg_dark", 11, 6)


def facets(b, cols, s=16):
    """Glass cut in triangles, each catching the light its own way."""
    def f(w, h, u0=0, v0=0):
        U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
        i, j = U // s, W // s
        u, v = U % s, W % s
        up = np.where((i + j) % 2 == 0, u > v, u + v > s)
        q = np.sin(i * 12.9 + j * 78.2 + up * 37.7) * 437.5
        q = q - np.floor(q)
        t = np.where(q < 0.38, b.m(cols[1]), np.where(q > 0.82, b.m(cols[2]), b.m(cols[0])))
        e = (u == 0) | (v == 0) | np.where((i + j) % 2 == 0, u == v, u + v == s)
        t = np.where(e, b.m(cols[2]), t)
        return t.astype(np.uint8), e.astype(np.int8) * np.ones((w, h), np.int8)
    return f


def shards(b, cols, lead="hg_slate2", s=9):
    """Broken pieces in lead: stained glass, or a mosaic if lead is light."""
    def f(w, h, u0=0, v0=0):
        r = b.r
        n = max(4, w * h // (s * s))
        p = np.array([(r.random() * w, r.random() * h) for _i in range(n)])
        c = np.array([b.m(r.choice(cols)) for _i in range(n)], np.uint8)
        U, W = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5, indexing="ij")
        d = np.stack([np.hypot(U - q[0], W - q[1]) for q in p])
        o = np.argsort(d, axis=0)[:2]
        a, z = (np.take_along_axis(d, o[k:k + 1], 0)[0] for k in (0, 1))
        t = np.where(z - a < 1.0, b.m(lead), c[o[0]])
        return t.astype(np.uint8), np.zeros((w, h), np.int8)
    return f


# ------------------------------------------------------------------ pieces

def crystal(b, x, y, z, r, h, cols, lean=(0.0, 0.0), n=6, turn=0.3, tip=0.28, flat=1.0, cut=True):
    """A grown crystal: h long from (x, y, z), leaning by `lean` a unit of
    height, a shade a side, its edges bright, its end cut to a point."""
    a = np.array((lean[0], lean[1], 1.0))
    a /= np.linalg.norm(a)
    u = np.cross(a, (0.0, 1.0, 0.0))
    u /= np.linalg.norm(u)
    v = np.cross(a, u)
    X, Y, Z = np.meshgrid(np.arange(b.sx) - b.ox + 0.5 - x, np.arange(b.sy) - b.oy + 0.5 - y, np.arange(b.sz) + 0.5 - z, indexing="ij")
    t = X * a[0] + Y * a[1] + Z * a[2]
    p, q = X * u[0] + Y * u[1] + Z * u[2], (X * v[0] + Y * v[1] + Z * v[2]) / flat
    D = np.stack([p * math.cos(turn + k * math.tau / n) + q * math.sin(turn + k * math.tau / n) for k in range(n)])
    side = np.argmax(D, axis=0)
    near = np.sort(D, axis=0)
    k = np.clip((h - t) / (h * tip), 0, 1) if cut else np.ones(t.shape)
    on = (near[-1] <= r * k) & (t >= -r * 0.4) & (t <= h) & (Z > -z + G - 1)
    ids = np.array([b.m(cols[(s * 2 + s // 3) % 3 % 2]) for s in range(n)], np.uint8)
    m = ids[side]
    m = np.where((side + 1) % n == n // 2, b.m(cols[1]), m)
    m = np.where((near[-1] - near[-2] < 0.95) | ((k < 1) & (np.abs(t - h * (1 - tip)) < 1.1)), b.m(cols[2]), m)
    b.g[on] = m[on]


def hexa(b, x, y, z0, z1, r, tex, top=None, rim=None, turn=0.0):
    """An upright six-sided body with textured walls."""
    X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5 - x, np.arange(b.sy) - b.oy + 0.5 - y, indexing="ij")
    D = np.stack([X * math.cos(turn + k * math.pi / 3) + Y * math.sin(turn + k * math.pi / 3) for k in range(6)])
    d, s = D.max(0), D.argmax(0)
    ang = turn + s * math.pi / 3
    along = (-X * np.sin(ang) + Y * np.cos(ang) + r).astype(int)
    t, rel = tex(int(r * 2) + 2, int(z1 - z0), 0, 0)
    skin, on = (d <= r) & (d > r - 2), d <= r
    k = np.clip(along, 0, t.shape[0] - 1)
    for z in range(int(z0), min(int(z1), b.sz)):
        b.g[:, :, z][on] = b.m("hg_dark")
        b.g[:, :, z][skin] = t[k, z - int(z0)][skin]
    z = int(z1)
    if top:
        q, _r = top(b.sx, b.sy, 0, 0)
        b.g[:, :, z - 1][on] = q[on]
    if rim:
        for i in range(4):
            b.g[:, :, z + i][(d <= r + 0.5) & (d > r - 2.2)] = b.m(rim)
    return on


def lit(b, x0, x1, y, z, h, col, deep=4, frame=None, step=6):
    """A long pane with somebody's light behind it."""
    b.put(x0, x1, y - 1, y + deep, z, z + h, 0)
    b.put(x0, x1, y + deep, y + deep + 1, z, z + h, col)
    if frame:
        for x in range(int(x0), int(x1) + 1, step):
            b.put(x, x + 1, y, y + 2, z, z + h, frame)


def arch(b, x, w, y, z, h, tex, frame, deep=2):
    """A pointed window w wide, filled with `tex`."""
    t, _r = tex(w, h, 0, 0)
    for u in range(-1, w + 1):
        e = abs(u + 0.5 - w / 2.0) / (w / 2.0)
        top = int(h - w * 0.9 * min(e, 1) ** 1.8)
        for k in range(-1, h + 1):
            if k > top:
                continue
            if u < 0 or u >= w or k < 0 or k >= top - 1:
                b.put(x + u, x + u + 1, y - 1, y + 1, z + k, z + k + 1, frame)
            else:
                b.put(x + u, x + u + 1, y - 1, y + deep, z + k, z + k + 1, 0)
                b.g[x + u + b.ox, y + deep + b.oy, z + k] = t[u, k]


def glow(b, n, x0, x1, y0, y1, z0, z1, cols):
    for _i in range(n):
        b.dot(b.r.randint(x0, x1), b.r.randint(y0, y1), b.r.randint(z0, z1), b.r.choice(cols))


# -------------------------------------------------------------------- tall

def g_geode():
    """Half a geode, rough outside. The rent is for the inside."""
    b = start(False, 132, 3)
    n = b.noise(118, 132, 9)
    X, Z = np.meshgrid(np.arange(118) - 58.5, np.arange(132) - 56.0, indexing="ij")
    A = np.arctan2(Z, X)
    R = 1 + 0.10 * (n - 0.5) + 0.03 * np.sin(A * 5)
    q = np.hypot(X / 56.0, Z / 66.0) / R
    for y in range(-34, 45):                                 # the shell
        k = math.sqrt(max(0.0, 1 - (max(y - 2, 0) / 44.0) ** 2))
        on = q <= k
        s = b.g[:, y + b.oy, G:]
        s[on[:, :-G]] = b.m("hg_slate")
        m = (np.where(n > 0.6, b.m("hg_stone2"), np.where(n < 0.3, b.m("hg_slate2"), b.m("hg_slate"))))[:, :-G]
        out = (on & (q > k - 0.09))[:, :-G]
        s[out] = m[out]
    k = b.noise(118, 94, 8) * 0.65 + b.noise(118, 94, 3) * 0.35       # weathered, mossy where the rain stays
    full = b.g[:, :, G:] > 0
    top = b.sz - 1 - np.argmax(full[:, :, ::-1], axis=2)
    for x in range(118):
        for y in range(94):
            if full[x, y].any():
                c = "hg_moss" if k[x, y] > 0.62 else "hg_stone2" if k[x, y] > 0.47 else "hg_stone" if k[x, y] < 0.27 else None
                if c:
                    b.g[x, y, top[x, y] - 1:top[x, y] + 1 + (k[x, y] > 0.66)] = b.m(c)
    bands = ("hg_white", "hg_vio2", "hg_rose3", "hg_vio", "hg_white")
    for i, c in enumerate(bands):                            # its layers, sawn and polished
        on = ((q > 0.62 + i * 0.045) & (q <= 0.665 + i * 0.045))[:, :-G]
        b.g[:, -34 + b.oy, G:][on] = b.m(c)
    inner = (q <= 0.62)[:, :-G]
    for y in range(-35, 4):
        b.g[:, y + b.oy, G:][inner] = 0
    b.g[:, 4 + b.oy, G:][inner] = b.m("hg_vio2")
    for i in range(30):                                      # crystals all round, pointing in
        a = i * math.tau / 30 + 0.1
        x, z = math.cos(a) * 33, 59 + math.sin(a) * 39
        L = b.r.randint(11, 20)
        cols = (VIO, VIO, ROSE, ICE)[i % 4]
        for t in range(L * 2):
            k = t / (L * 2.0)
            w = 4.6 * min(1, (1 - k) * 2.2)
            px, pz = x - math.cos(a) * t * 0.5, z - math.sin(a) * t * 0.55
            b.put(px - w, px + w, -14 - w, 4, pz - w, pz + w, cols[0] if i % 2 else cols[1])
            b.put(px - w * 0.3, px + w * 0.3 + 1, -15 - w, -14, pz - w * 0.3, pz + w * 0.3 + 1, cols[2])
    for z, w in ((36, 21), (60, 25), (84, 18)):               # three floors in the hollow
        b.put(-w, w, -16, 4, z - 3, z, "hg_brass2")
        b.put(-w + 2, w - 2, 1, 3, z, z + 17, "hg_hot" if z == 60 else "hg_lamp")
        for x in range(-w + 2, w - 1, 7):
            b.put(x, x + 1, -1, 1, z, z + 17, "hg_brass2")
        b.put(-w, w, -17, -16, z + 6, z + 7, "hg_brass")
        for x in range(-w, w, 4):
            b.put(x, x + 1, -17, -16, z, z + 7, "hg_brass")
        b.put(-w + 5, -w + 9, -6, -2, z, z + 11, PAINT)
        b.ball(w - 7, -8, z + 4, 3, 3, 4, "hg_moss")
    b.put(-10, 11, -38, -4, G, 30, 0)
    b.put(-10, 11, -38, -4, G - 1, G, PAINT)
    b.door(-6, -6, G, "hg_brass", TRIM, w=13, h=24)
    for x in (-13, 11):
        b.put(x, x + 3, -38, -32, G, 34, "hg_stone3")
    b.put(-14, 15, -39, -31, 32, 36, "hg_stone3")
    crystal(b, 20, 20, 106, 7, 24, VIO, (0.25, 0))
    crystal(b, 6, 24, 112, 5, 18, ROSE, (-0.2, 0))
    return b


def g_cluster():
    """Seven crystals, grown to order, let by the facet."""
    b = start(False, 178, 7)
    b.block(-54, 54, -20, 42, G, 20, dark(b))
    b.deck(-54, 54, -20, 42, 20, b.flags("hg_stone2", "hg_stone", "hg_slate", 10))
    for x, y, r, h, c, l in ((4, 16, 21, 158, OWN, (0.02, 0)), (-30, 18, 15, 118, VIO, (-0.13, 0)), (35, 18, 15, 128, ICE, (0.1, 0)), (-14, -4, 13, 94, ICE, (-0.1, -0.03)), (24, -6, 13, 82, VIO, (0.12, -0.04)), (-41, -4, 10, 58, ROSE, (-0.12, -0.05)), (45, -6, 9, 50, SEA, (0.1, -0.08)), (4, -16, 9, 46, ROSE, (0.03, -0.1))):
        crystal(b, x, y, G, r, h, c, l, turn=0.5)
        n = int(h * 0.66 / 20)
        for i in range(n):                                   # a floor lit behind the face
            z = 22 + i * 20
            if z + 14 > h * 0.74 or b.r.random() < 0.2:
                continue
            cx = int(x + l[0] * z)
            w = int(r * 0.45)
            col = b.g[cx + b.ox, :, z + 5]
            on = np.nonzero(col)[0]
            if not len(on):
                continue
            f = int(on[0]) - b.oy
            if f < -33:
                continue
            c2 = b.r.choice(LIT)
            for u in range(-w, w + 1):
                for v in range(13):
                    cc = np.nonzero(b.g[cx + u + b.ox, :, z + v])[0]
                    if len(cc):
                        ff = int(cc[0])
                        if ff - b.oy < f + 5:
                            b.g[cx + u + b.ox, ff, z + v] = b.m("hg_brass2" if v in (0, 12) or abs(u) == w or u == 0 else c2)
    b.door(-6, -30, G, "hg_brass", "hg_amb", w=13, h=24)
    b.put(-9, 10, -29, -20, G, 30, "hg_slate")
    b.put(-10, 11, -31, -20, 28, 31, "hg_brass")
    b.lanterns((-50, -22, 40), (50, -22, 38), 9, ("hg_pink", "hg_lamp", "hg_cyan"), 9)
    return b


def g_organ():
    """The wind plays it. Tenants get used to the low notes first."""
    b = start(False, 164, 11)
    b.block(-55, 55, -34, 44, G, 52, stone(b))
    b.windows(-53, -14, -34, G, 2, "arch", 9, 13, 7, 5, S, "hg_brass", LIT, 0.85, True)
    b.windows(16, 54, -34, G, 2, "arch", 9, 13, 7, 5, S, "hg_brass", LIT, 0.85, True)
    b.door(-6, -34, G, "hg_brass", PAINT, w=14, h=27)
    b.put(-56, 56, -36, 45, 49, 53, "hg_stone3")
    b.deck(-56, 56, -36, 45, 53, b.tiles("hg_stone2", "hg_stone", "hg_slate", 8, True))
    b.block(-52, 52, -8, 40, 53, 76, dark(b))
    b.put(-53, 53, -10, 41, 74, 78, "hg_brass2")
    b.deck(-52, 52, -9, 40, 78, b.lap("hg_slate", "hg_slate2", "hg_dark", 6))
    pal = (ICE, SEA, OWN, VIO, OWN, SEA, ICE)
    for row, (y, k0) in enumerate(((26, 1.0), (4, 0.62))):
        for i in range(9 if row == 0 else 8):
            x = -44 + i * 11 + row * 5
            m = 1 - abs(i - (4 if row == 0 else 3.5)) / 6.0
            top = 78 + int((24 + 26 * m) * k0)
            r = 5.2
            c = pal[(i + row * 3) % 7]
            for z in range(60 if row else 78, top):
                b.tube(x, y, z, z + 1, r, c[1] if (z - 78) % 17 == 0 else c[0])
            X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5 - x, np.arange(b.sy) - b.oy + 0.5 - y, indexing="ij")
            shine = (np.hypot(X, Y) <= r) & (X < -1.4) & (X > -3.4) & (Y < 0)
            b.g[:, :, 78:top][shine] = b.m(c[2])
            b.tube(x, y, top, top + 2, r + 1, "hg_brass")
            b.tube(x, y, top - 7, top + 3, r - 1.6, 0)
            for u in range(-3, 4):                           # the mouth
                b.put(x + u, x + u + 1, y - 7, y - 2, 86 + (row * -6), 92 - abs(u) + (row * -6), 0)
                b.put(x + u, x + u + 1, y - 2, y - 1, 86 + (row * -6), 92 - abs(u) + (row * -6), "hg_lamp" if (i + row) % 3 else "hg_pink")
    for x in (-40, -20, 14, 34):
        b.window(x, 56, -8, 9, 13, "arch", "hg_brass", True, b.r.choice(LIT))
    for x in (-46, 44):
        b.tree(x, -22, 53, 6, 9, ("hg_moss", "leaf2", "leaf3"))
    b.seats(0, -22, 53, PAINT)
    b.cut(-14)
    return b


def g_stained():
    """An old assembly hall; the windows tell a story and leave out the end."""
    b = start(False, 160, 17)
    b.block(-40, 40, -32, 44, G, 90, stone(b))
    b.gable(-44, 44, -36, 45, 88, 46, b.scales(PAINT, PAINT, TRIM, 8, "hg_vio3"), "y", "hg_brass", stone(b))
    fire = ("hg_vio", "hg_rose", "hg_amb", "hg_sea", "hg_ice", "hg_hot", "hg_lamp", "hg_pink", "hg_cyan")
    arch(b, -13, 26, -32, 38, 62, shards(b, fire, "hg_slate2", 7), "hg_brass", 2)
    for x in (-36, 22):
        arch(b, x, 14, -32, 34, 46, shards(b, fire, "hg_slate2", 6), "hg_brass", 2)
        b.window(x + 2, 11, -32, 10, 15, "arch", "hg_brass", True, "hg_lamp")
    for i in range(140):                                      # a rose in the gable
        a = i * math.tau / 140
        for r in range(9):
            c = "hg_brass" if r in (0, 8) or i % 20 == 0 else fire[(i // 10 * 3 + r // 3) % 9]
            x, z = math.cos(a) * r, 110 + math.sin(a) * r * 1.2
            b.put(x, x + 1, -36, -33, z, z + 1, c)
    b.put(-11, 12, -38, -30, G, 33, "hg_stone3")
    b.door(-6, -38, G, "hg_brass", PAINT, w=14, h=26)
    for s in (-1, 1):                                        # buttresses flying to the side houses
        for y in (-24, 0, 24):
            x = 50 * s
            b.put(x - 3, x + 4, y - 3, y + 4, G, 78, "hg_stone")
            b.put(x - 4, x + 5, y - 4, y + 5, 76, 80, "hg_stone3")
            crystal(b, x, y, 80, 4, 16, (VIO, ROSE, SEA)[(y + 24) // 24], tip=0.6)
            limb(b, [(x, y, 66), (x - 5 * s, y, 78), (x - 11 * s, y, 84)], 2, 2, "hg_stone3")
        b.block(min(41 * s, 57 * s), max(41 * s, 57 * s), -20, 40, G, 34, dark(b))
        b.window(int(49 * s - 5), 12, -20, 9, 13, "arch", "hg_brass", True, "hg_lamp")
        b.deck(min(41 * s, 57 * s), max(41 * s, 57 * s), -20, 40, 34, b.scales(PAINT, PAINT, TRIM, 6))
    b.block(-7, 8, 16, 31, 120, 146, stone(b))
    b.put(-5, 6, 14, 18, 128, 142, 0)
    crystal(b, 0, 24, 144, 8, 15, OWN, tip=0.9)
    b.ball(0, 21, 134, 4, 4, 5, "hg_hot")
    return b


def g_lens():
    """It was built to light a mine. Now it finds comets, and warms the baths."""
    b = start(False, 170, 23)
    b.block(-55, 55, -34, 44, G, 62, facets(b, (TRIM, "hg_slate", PAINT), 22))
    for x0, x1 in ((-50, -14), (14, 51)):
        for z in (G + 7, G + 7 + S):
            lit(b, x0, x1, -34, z, 15, b.r.choice(LIT[:3]), 4, "hg_brass2", 9)
            b.put(x0 - 1, x1 + 1, -36, -33, z - 2, z, "hg_brass")
    b.door(-6, -34, G, "hg_brass", "hg_amb", w=13, h=26)
    b.flat(-55, 55, -34, 44, 62, b.tiles("hg_slate", "hg_stone2", "hg_slate2", 8, True), "hg_stone", 5, "hg_brass")
    b.tube(0, 18, 62, 74, 28, "hg_stone2", 26)
    b.tube(0, 18, 74, 77, 27, "hg_brass")
    cx, cy, cz, R, L = 0, 12, 118, 40, 0.75
    for i in range(-R - 6, R + 7):                            # the lens in its ring
        for j in range(-R - 6, R + 7):
            d = math.hypot(i, j)
            if d > R + 5:
                continue
            y, z = cy + j * math.cos(L), cz + j * math.sin(L)
            if d > R:
                b.put(cx + i, cx + i + 1, y - 2, y + 3, z - 2, z + 3, "hg_brass" if int(math.atan2(j, i) * 12) % 5 else "hg_brass2")
            else:
                up = 10 * math.sqrt(max(0, 1 - (d / R) ** 2))
                ring = int(d) in (9, 18, 26, 33)
                m = "hg_ice3" if ring or (i + j * 0.6 + 60) % 37 < 4 else ("hg_ice" if (d + i * 0.4) < 22 else "hg_ice2")
                y, z = y - up * math.sin(L), z + up * math.cos(L)
                b.put(cx + i, cx + i + 1, y, y + 2, z - 1, z + 1, m)
    b.ball(-9, cy - 20, cz + 5, 4, 3, 4, "hg_hot")
    for s in (-1, 1):                                        # the fork it turns in
        limb(b, [(20 * s, 18, 74), (46 * s, 18, 88), (47 * s, 13, 118)], 4, 3, "hg_iron")
        b.ball(46 * s, 12, 118, 5, 5, 6, "hg_brass")
    b.put(-46, -30, -26, -10, 67, 69, "hg_sea3")
    b.put(28, 48, -26, -10, 67, 69, "hg_sea3")
    for x in (-38, 38):
        b.ball(x, -18, 74, 5, 3, 3, "hg_white")
    b.cut(-14)
    return b


def g_brilliant():
    """Cut like a stone for a ring, and priced like one."""
    b = start(False, 168, 29)
    prof = ((G, 34), (34, 50), (74, 52), (120, 40), (150, 22), (160, 14))
    def r_at(z):
        for (a, p), (c, q) in zip(prof, prof[1:]):
            if z <= c:
                return p + (q - p) * (z - a) / (c - a)
        return 0
    X, Y = np.meshgrid(np.arange(118) - 58.5, (np.arange(94) - 46.5 - 4) * 1.32, indexing="ij")
    D = np.stack([X * math.cos(k * math.pi / 4) + Y * math.sin(k * math.pi / 4) for k in range(8)])
    d, s = D.max(0), D.argmax(0)
    ang = s * math.pi / 4
    along = -X * np.sin(ang) + Y * np.cos(ang)
    near = np.sort(D, axis=0)
    for z in range(G, 160):
        R = r_at(z)
        on, skin = d <= R, (d <= R) & (d > R - 3)
        b.g[:, :, z][on] = b.m("hg_dark")
        W = R * 0.41
        k = (z - 34) / 40.0 if z < 74 else (z - 74) / 46.0 if z < 120 else (z - 120) / 40.0
        tri = np.abs(along) < W * (1 - abs(k)) if z >= 34 else np.abs(along) < W * 0.5
        shade = (s * 5 + (0 if z < 74 else 1 if z < 120 else 2)) % 3
        m = np.where(tri, np.where(shade == 0, b.m(PAINT), np.where(shade == 1, b.m("hg_ice"), b.m("hg_vio"))), np.where(shade == 0, b.m(TRIM), np.where(shade == 1, b.m("hg_ice2"), b.m("hg_vio2"))))
        edge = (near[-1] - near[-2] < 1.2) | (np.abs(np.abs(along) - (W * (1 - abs(k)) if z >= 34 else W * 0.5)) < 0.8)
        m = np.where(edge, b.m("hg_white"), m)
        if z in (34, 74, 120):
            m[:] = b.m("hg_brass")
        b.g[:, :, z][skin] = m[skin].astype(np.uint8)
    on = d <= 14
    b.g[:, :, 160][on] = b.m("hg_ice3")
    b.g[:, :, 161][d <= 9] = b.m("hg_hot")
    for z in range(14, 118):                                  # floors, lit, on the front sides
        if (z - 14) % 23 < 14 and abs(z - 34) > 2 and abs(z - 74) > 2:
            R = r_at(z)
            f = int(((-R) / 1.32) + 4)
            w = int(R * 0.41) - 4
            for x in range(-w, w + 1):
                if x % 9 and abs(x) > 1:
                    c = ("hg_lamp", "hg_hot", "hg_lamp", "hg_pink", "hg_lamp2")[(z // 23 * 3 + (x + 60) // 9) % 5]
                    b.put(x, x + 1, f - 2, f + 3, z, z + 1, 0)
                    b.put(x, x + 1, f + 3, f + 4, z, z + 1, c)
    for s in (-1, 1):
        b.block(min(30 * s, 57 * s), max(30 * s, 57 * s), -26, 34, G, 24, dark(b))
        b.deck(min(30 * s, 57 * s), max(30 * s, 57 * s), -26, 34, 24, b.tiles("hg_stone2", "hg_stone", "hg_slate", 7, True))
        b.window(int(44 * s - 6), 8, -26, 12, 11, "plain", "hg_brass", True, "hg_lamp")
        b.tree(47 * s, -14, 24, 5, 8, ("hg_moss", "leaf2", "leaf3"))
    b.put(-12, 13, -34, -16, G, 30, "hg_slate")
    b.put(-13, 14, -36, -16, 28, 32, "hg_brass")
    b.door(-6, -34, G, "hg_brass", PAINT, w=13, h=24)
    return b


def g_blowers():
    """The glass blowers' house, the week's work on the roof to cool."""
    b = start(False, 160, 31)
    b.block(-55, 55, -34, 44, G, 74, b.brick("hg_stone2", "hg_slate", "hg_rose2", "hg_slate2", 9, 5))
    b.windows(-52, -8, -34, G + S, 2, "grid", 12, 14, 7, 5, S, "hg_brass2", LIT, 0.85, True)
    b.windows(8, 54, -34, G + S, 2, "grid", 12, 14, 7, 5, S, "hg_brass2", LIT, 0.85, True)
    b.shop(-50, -8, -34, G, "hg_hot", "hg_pink", "hg_hot", PAINT, 20)
    b.door(4, -34, G, "hg_brass", TRIM)
    b.put(24, 48, -36, -26, G, 27, 0)                         # the glory hole, seen from the street
    b.put(24, 48, -26, -25, G, 27, "hg_slate2")
    b.tube(36, -24, G, 24, 9, "hg_stone2")
    b.put(31, 42, -36, -28, 8, 19, "hg_glow")
    b.put(33, 40, -36, -29, 10, 17, "hg_hot")
    b.flat(-55, 55, -34, 44, 74, b.felt("hg_slate", "hg_slate2", "hg_stone2"), "hg_stone", 5, "hg_stone3")
    b.tube(36, 26, 74, 118, 15, "hg_rose2", 8)                 # the cone
    for z in range(80, 118, 9):
        b.tube(36, 26, z, z + 2, 15.6 - 7 * (z - 74) / 44.0, "hg_brass2")
    b.tube(36, 26, 118, 122, 8, "hg_stone3")
    b.tube(36, 26, 119, 123, 5, "hg_glow")
    for x, y, r, c, k in ((-38, 24, 15, OWN, 0), (-6, 26, 12, AMB, 1), (-40, -12, 11, SEA, 1), (-12, -8, 14, ROSE, 0), (14, -14, 9, VIO, 1), (12, 12, 8, ICE, 0), (40, -12, 10, AMB, 0)):
        z = 78 + r
        b.tube(x, y, 74, 79, r * 0.55, "hg_brass2")
        b.ball(x, y, z, r, r, r * (1.15 if k else 0.95), c[0])
        b.ball(x + r * 0.2, y + 1, z - r * 0.25, r * 0.95, r * 0.95, r * 0.85, c[1])
        b.ball(x - 0.5, y - 0.6, z + 1, r * 0.93, r * 0.94, r * 0.9, c[0])
        b.ball(x - r * 0.42, y - r * 0.5, z + r * 0.55, r * 0.24, r * 0.3, r * 0.24, "hg_white")
        b.tube(x, y, z + r * 0.8, z + r * (1.9 if k else 1.4), r * 0.26, c[0], r * (0.34 if k else 0.2))
        b.tube(x, y, z + r * (1.9 if k else 1.4), z + r * (1.9 if k else 1.4) + 2, r * 0.42, c[2])
    b.cut(-14)
    return b


def g_columns():
    """Stone here grows six-sided. They only flattened the tops."""
    b = start(False, 152, 37)
    r = 12.0
    k = 0
    for j, y in enumerate((30, 9, -12)):
        for i in range(5 if j % 2 else 4):
            x = -48 + i * 24 + (0 if j % 2 else 12)
            h = (86, 106, 94, 78, 0)[i] if j == 0 else (54, 70, 82, 64, 46)[i] if j == 1 else (40, 58, 46, 36, 0)[i]
            c = (dark, stone)[(i + j) % 2](b)
            def tex(w, hh, u0=0, v0=0, c=c):
                t, q = c(w, hh, u0, v0)
                t[(np.arange(w) % 8) == 0] = b.m("hg_slate2")
                return t, q
            hexa(b, x, y, G, G + h, r, tex, None, "hg_stone3", math.pi / 2)
            f = int(y - r)
            top = G + h
            kind = k % 5
            if kind == 0:
                b.tube(x, y, top - 1, top + 1, 9, "hg_moss")
                b.tree(x, y, top, 6, 8, ("hg_moss", "leaf2", "leaf3"))
            elif kind == 1:
                b.tube(x, y, top - 1, top + 1, 9.5, "hg_sea3")
            elif kind == 2:
                b.tube(x, y, top - 1, top + 1, 9.5, "hg_stone2")
                b.seats(x, y, top, PAINT)
            elif kind == 3:
                b.tube(x, y, top - 1, top + 1, 9.5, "hg_slate")
                crystal(b, x, y, top - 2, 5, 17, (VIO, ROSE, SEA)[j], (0.1, 0))
                crystal(b, x + 5, y - 3, top - 2, 3, 10, (ROSE, ICE, VIO)[j], (0.3, 0))
            else:
                b.tube(x, y, top - 1, top + 1, 9.5, PAINT)
                b.parasol(x, y, top, TRIM, 9)
            for z in range(int(top) - 24, G + 6, -23):
                if j < 2 or z < 34:
                    b.window(int(x) - 4, z, f, 8, 14, "arch", "hg_brass", True, b.r.choice(LIT) if b.r.random() < 0.85 else None)
            k += 1
    b.put(-10, 11, -36, -20, G, 32, "hg_slate")
    b.door(-6, -36, G, "hg_brass", PAINT, w=13, h=25)
    b.put(-11, 12, -38, -20, 30, 34, "hg_brass")
    b.lanterns((-50, -26, 40), (50, -26, 40), 8, ("hg_lamp", "hg_pink", "hg_cyan"), 9)
    return b


def g_spiral():
    """A ramp round a pillar of light: you can cycle to the ninth floor."""
    b = start(False, 176, 41)
    b.block(-54, 54, -30, 44, G, 22, stone(b))
    b.deck(-54, 54, -30, 44, 22, b.tiles("hg_stone2", "hg_stone", "hg_slate", 9, True))
    X, Y = np.meshgrid(np.arange(118) - 58.5, np.arange(94) - 46.5 - 8, indexing="ij")
    d, A = np.hypot(X, Y * 1.18), np.arctan2(Y, X) / math.tau
    for z in range(22, 152):
        t = (z - 22) / 130.0
        R = 45 - 25 * t
        w = ((z - 22) / 26.0 - A) % 1.0                        # height within the turn
        wall, deck = w > 0.16, w <= 0.16
        s = b.g[:, :, z]
        room = np.sin(np.floor(A * 8) * 5.3 + np.floor((z - 22) / 26.0 - A) * 9.7) * 911.7
        room = room - np.floor(room)
        s[d <= R - 7] = np.where(room < 0.3, b.m("hg_lamp2"), np.where(room < 0.5, b.m("hg_vio2"), np.where(room < 0.88, b.m("hg_lamp"), b.m("hg_hot"))))[d <= R - 7]
        s[(d <= R - 7) & (((A * 24) % 1) < 0.18)] = b.m("hg_brass2")
        s[(d <= R - 7) & (w > 0.72)] = b.m(PAINT)
        ring = (d <= R) & (d > R - 9) & deck
        s[ring] = b.m("hg_white")
        s[(d <= R) & (d > R - 1.6) & deck] = b.m(TRIM)
        s[(d <= R) & (d > R - 1.4) & (w > 0.16) & (w < 0.4) & (((A * 40) % 1) < 0.25)] = b.m("hg_brass")
        s[(d <= R) & (d > R - 1.4) & (w >= 0.4) & (w < 0.44)] = b.m("hg_brass")
    crystal(b, 0, 8, 148, 11, 26, ICE, tip=0.7)
    for i in range(12):                                       # bushes along the way up
        a, z = i * 2.13 + 3.6, 34 + i * 9
        R = 45 - 25 * (z - 22) / 130.0 - 4
        zz = 22 + 26 * (int((z - 22) / 26.0) + ((a / math.tau + 0.5) % 1.0) - 0.5) + 5
        b.ball(math.cos(a) * R, 8 + math.sin(a) * R / 1.18, zz + 3, 3, 3, 3, "hg_moss" if i % 2 else "leaf3")
    b.windows(-52, -12, -30, G - 4, 1, "arch", 11, 13, 7, 7, S, "hg_brass", LIT, 0.9, False)
    b.windows(14, 54, -30, G - 4, 1, "arch", 11, 13, 7, 7, S, "hg_brass", LIT, 0.9, False)
    b.put(-10, 11, -34, -22, G, 28, "hg_slate")
    b.door(-6, -34, G, "hg_brass", PAINT, w=13, h=22)
    for x in (-46, 46):
        b.tree(x, -20, 22, 6, 10, ("hg_moss", "leaf2", "leaf3"))
    return b


def g_bottles():
    """Walls of old bottles in clay. By night it is the prettiest in the row."""
    b = start(False, 150, 43)
    cols = ("hg_sea", "hg_sea3", "hg_amb", "hg_amb3", "hg_rose", "hg_vio3", "hg_ice3", "hg_hot", "hg_lamp", "hg_moss")
    def tex(w, h, u0=0, v0=0):
        U, W = np.meshgrid(np.arange(w) + u0 + 600, np.arange(h) + v0, indexing="ij")
        row = W // 6
        u = (U + (row % 2) * 3)
        q = np.hypot(u % 6 - 2.5, W % 6 - 2.5)
        n = np.sin((u // 6) * 12.9 + row * 78.2) * 4375.5
        n = n - np.floor(n)
        wave = ((u // 6) * 0.35 + 2.2 * np.sin(row * 0.45)).astype(int) % 5     # drifts of colour
        ids = np.array([b.m(c) for c in cols], np.uint8)
        t = np.where(q < 2.6, ids[(wave * 2 + (n * 2).astype(int)) % 10], b.m("hg_stone2"))
        t = np.where(q < 0.8, b.m("hg_dark"), t)
        t = np.where((n > 0.93) & (q < 2.6), b.m("hg_slate"), t)
        return t.astype(np.uint8), ((q >= 2.6)).astype(np.int8)
    for x0, x1, y0, h in ((-55, -10, -34, 78), (-10, 55, -26, 104)):
        b.block(x0, x1, y0, 44, G, h, tex)
        for x in (x0, x1 - 4):
            b.put(x, x + 4, y0 - 2, y0 + 3, G, h + 4, "hg_stone3")
        b.flat(x0, x1, y0, 44, h, b.lap("hg_slate", "hg_stone2", "hg_slate2", 7), "hg_stone", 5, "hg_stone3")
    for x, z, y, w, h in ((-46, 40, -34, 13, 20), (-28, 40, -34, 11, 20), (-46, 10, -34, 13, 17), (2, 40, -26, 14, 22), (30, 40, -26, 14, 22), (2, 72, -26, 14, 20), (30, 72, -26, 14, 20), (34, 9, -26, 13, 18)):
        b.window(x, z, y, w, h, "arch", "hg_stone3", True, b.r.choice(LIT))
    b.door(8, -26, G, "hg_stone3", PAINT, w=14, h=27)
    b.balcony(-2, 50, -26, 68, "hg_brass2", 8)
    b.barrel(-4, 50, 6, 42, 104, 24, b.scales(PAINT, PAINT, TRIM, 8, "hg_white"), "x", "hg_stone")
    for i, x in enumerate(range(-50, -14, 9)):                # bottles as finials
        c = (SEA, AMB, ROSE, ICE)[i % 4]
        b.tube(x, 20 - (i % 2) * 16, 78, 92, 3.4, c[0])
        b.tube(x, 20 - (i % 2) * 16, 92, 99, 1.6, c[2])
    b.washing(-50, -14, -14, 78, 17)
    b.tank(20, -10, 104, 7, 14, "hg_iron", "hg_slate")
    return b


def g_cubes():
    """Pyrite and salt grow in cubes. Nobody here has a round room."""
    b = start(False, 134, 47)
    for i, (x0, y0, z0, w, d, h, c) in enumerate(((-54, -14, G, 58, 56, 60, "hg_brass"), (2, -4, G, 52, 48, 84, PAINT), (-40, 2, 60, 46, 40, 44, "hg_rose"), (-54, -34, G, 34, 34, 32, "hg_ice"), (10, -34, G, 44, 40, 42, "hg_brass"), (-14, -30, G, 30, 30, 50, "hg_white"), (24, 8, 86, 26, 28, 26, "hg_brass"), (-30, 14, 104, 20, 20, 18, "hg_white"))):
        two, hi = {"hg_brass": ("hg_brass2", "hg_amb3"), PAINT: (TRIM, "hg_white"), "hg_rose": ("hg_rose2", "hg_rose3"), "hg_ice": ("hg_ice2", "hg_ice3"), "hg_white": ("hg_stone3", "hg_white")}[c]
        def lines(ww, hh, u0=0, v0=0, c=c, two=two):           # the fine steps a crystal face grows in
            q = b.noise(1, hh, 3)[:1]
            t = np.where((np.arange(hh)[None, :] % 4 == 0) & (b.noise(ww, hh, 9) > 0.4), b.m(two), b.m(c)) * np.ones((ww, hh), int)
            return t.astype(np.uint8), np.broadcast_to(q > 0.75, (ww, hh)).astype(np.int8)
        b.block(x0, x0 + w, y0, y0 + d, z0, z0 + h, lines, "hg_dark")
        for k in range(3):                                    # tops step in, a corner at a time
            b.put(x0 + k * 3, x0 + w - k * 5, y0 + k * 3, y0 + d - k * 4, z0 + h + k * 2 - 2, z0 + h + k * 2, c if k % 2 else two)
            for q in ((x0 + k * 3, x0 + w - k * 5, y0 + k * 3, y0 + k * 3 + 1), (x0 + k * 3, x0 + k * 3 + 1, y0 + k * 3, y0 + d - k * 4)):
                b.put(*q, z0 + h + k * 2 - 1, z0 + h + k * 2 + 1, hi)
        for q in (x0, x0 + w - 1):
            b.put(q, q + 1, y0 - 1, y0 + 1, z0, z0 + h, hi)
        if h > 24 and i != 5:
            n = max(1, (w - 6) // 18)
            for z in range(int(z0) + (8 if z0 == G else 12), int(z0 + h) - 14, 24):
                for q in range(n):
                    x = int(x0 + (q + 0.5) * w / n) - 6
                    b.window(x, z, y0, 12, 13, "plain", "hg_slate", False, b.r.choice(LIT) if b.r.random() < 0.9 else None)
    b.door(-6, -30, G, "hg_brass", TRIM, w=14, h=27)
    b.window(-5, 37, -30, 12, 11, "plain", "hg_slate", False, "hg_hot")
    b.tree(-38, -18, 39, 6, 9, ("hg_moss", "leaf2", "leaf3"))
    b.seats(32, -14, 49, PAINT)
    return b


def g_nautilus():
    """Mother-of-pearl, room by room, each a little larger than the last."""
    b = start(False, 138, 53)
    b.block(-55, 55, -14, 44, G, 24, stone(b))
    b.deck(-55, 55, -14, 44, 24, b.tiles("hg_sea2", "hg_stone2", "hg_slate", 7, False, "hg_sea"))
    pearl = ("hg_white", "hg_rose3", "hg_ice3", "hg_white", "hg_vio3", "hg_sea3")
    cx, cz = -6, 62
    ga = math.log(3.05) / math.tau                            # how fast it opens
    for x in range(-58, 58):
        for z in range(G, 132):
            dx, dz = x - cx, (z - cz) / 1.12
            r, a = math.hypot(dx, dz), math.atan2(dz, -dx)
            if r < 2:
                continue
            t = (math.log(r / 58.0) / ga - a) / math.tau
            turn = math.ceil(t)                               # which whorl, 0 outermost
            if turn > 0:
                continue
            f = t - math.floor(t) if t != math.floor(t) else 1.0
            ph = a + math.tau * turn                          # along the coil: 0 at the mouth, less inward
            if turn == 0 and a > math.pi * 0.9:
                continue
            bulge = 26 * math.sqrt(max(0.02, 1 - (2 * f - 1) ** 2)) * min(1.0, (r / 40.0) ** 0.6)
            y0, y1 = int(6 - bulge), int(10 + bulge * 1.15)
            room = int(math.floor(ph / 0.42))
            edge = abs(ph / 0.42 - round(ph / 0.42)) * 0.42 * r
            c = pearl[(room * 2 + int(f * 5)) % 6]
            if f < 0.05 or f > 0.96:
                c = "hg_brass"
            elif edge < 1.1:
                c = PAINT
            elif f > 0.72:
                c = TRIM if (int(ph * 40) % 5) < 2 else PAINT  # the striped outer rim
            b.put(x, x + 1, y0, y1, z, z + 1, "hg_dark")
            b.put(x, x + 1, y0, y0 + 3, z, z + 1, c)
            b.put(x, x + 1, y0 + 3, y1, z, z + 1, PAINT if (int(ph * 14) % 3) else TRIM)
            if 0.26 < f < 0.62 and edge > 0.13 * r and r > 13 and room % 5 != 2:       # a window a chamber
                b.put(x, x + 1, y0 - 1, y0 + 2, z, z + 1, 0)
                b.put(x, x + 1, y0 + 2, y0 + 3, z, z + 1, ("hg_lamp", "hg_hot", "hg_lamp", "hg_pink", "hg_lamp2")[room % 5])
    b.ball(cx, -4, cz, 4, 3, 5, "hg_hot")
    b.put(-12, 12, -34, -12, G, 31, "hg_stone")
    b.put(-14, 14, -36, -12, 29, 33, "hg_brass")
    b.door(-7, -34, G, "hg_brass", "hg_vio2", w=14, h=25)
    for x in (-34, 24):
        b.window(x, G + 5, -14, 12, 12, "arch", "hg_brass", True, "hg_lamp")
    for x, y, r in ((-46, -26, 7), (40, -28, 9), (50, -22, 6)):       # small ones on the ground
        b.ball(x, y, 6, r, r * 0.8, r * 0.9, "hg_rose3")
        b.ball(x + r * 0.5, y - 1, 6 + r * 0.4, r * 0.6, r * 0.7, r * 0.7, "hg_white")
    return b


# --------------------------------------------------------------------- low

def gl_pyramids():
    """Glass houses that took the word seriously."""
    b = start(True, 74, 53)
    for x, y, r, h, c, lamp in ((-34, 4, 23, 54, SEA, "hg_lamp"), (11, 9, 23, 62, OWN, "hg_hot"), (44, -3, 14, 36, ROSE, "hg_pink"), (-10, -19, 9, 22, ICE, "hg_lamp")):
        for z in range(h):
            w = r * (1 - z / float(h))
            lamps = 5 < z < h * 0.62 and (z % 14) > 2
            b.put(x - w, x + w, y - w, y + w, G + z, G + z + 1, c[1])
            for u in range(int(-w), int(w) + 1):
                rib = abs(u) > w - 1.5 or (abs(u) + z) % 14 == 0 or z % 14 == 0
                m = c[2] if rib else (lamp if lamps and abs(u) < w - 5 and (abs(u) + z) % 28 < 14 else c[0])
                b.put(x + u, x + u + 1, y - w, y - w + 1, G + z, G + z + 1, m)
                if z % 3 == 0:
                    b.put(x - w, x - w + 1, y + u, y + u + 1, G + z, G + z + 1, c[2])
        b.put(x - 1, x + 1, y - 1, y + 1, G + h - 3, G + h + 4, "hg_brass")
        if r > 15:
            b.put(x - 6, x + 7, y - r - 5, y - r + 8, G, 23, "hg_slate")
            b.door(x - 5, y - r - 5, G, "hg_brass", "hg_amb", w=10, h=19)
    return b


def gl_bells():
    """A foundry for glass bells. Every one is tested, at seven, each morning."""
    b = start(True, 74, 59)
    b.block(-56, 56, 4, 33, G, 34, stone(b))
    b.windows(-54, 54, 4, G - 2, 1, "arch", 11, 17, 7, 8, S, "hg_brass", LIT, 0.95, False)
    b.deck(-56, 56, 4, 33, 34, b.scales(PAINT, PAINT, TRIM, 7))
    b.put(-57, 57, 2, 6, 33, 37, "hg_brass2")
    for i, x in enumerate((-46, -23, 0, 23, 46)):
        c = (SEA, AMB, OWN, ROSE, ICE)[i]
        r, h = (9, 9, 11, 9, 9)[i], (19, 23, 27, 21, 17)[i]
        top = 58
        for q in (x - 11, x + 10):
            b.put(q, q + 2, -16, -14, G, top + 3, "hg_brass2")
        b.put(x - 13, x + 14, -17, -13, top, top + 4, "hg_brass")
        for z in range(h):
            t = z / float(h)
            q = r * (1.0 - 0.45 * t ** 0.7 - 0.55 * max(0, t - 0.75) * 2.2) + max(0, 0.16 - t) * 12
            b.tube(x, -15, top - 4 - h + z, top - 3 - h + z, q, c[2] if z in (2, int(h * 0.6)) else c[0])
        b.put(x - 5, x - 3, -15 - r, -14 - r + 4, top - h + 1, top - 9, c[2])
        b.put(x - 1, x + 1, -16, -14, top - 4 - h - 5, top - 4 - h, "hg_brass")
        b.ball(x, -15, top - h - 9, 2.6, 2.6, 2.6, "hg_brass")
    return b


def gl_mosaic():
    """Nothing on it is straight, on purpose, and it took thirty years."""
    b = start(True, 78, 61)
    H = np.zeros((114, 52))
    for i in range(114):
        for j in range(52):
            x, y = i - 57, j - 22
            H[i, j] = 32 + 9 * math.sin(x * 0.11 + 0.6) + 6 * math.sin(y * 0.15 + x * 0.04) - 0.0011 * x * x
    cols = ("hg_sea", "hg_amb", "hg_ice", "hg_rose", PAINT, "hg_white", "hg_vio")
    b.field(-57, 57, -24, 28, G, H, shards(b, cols, "hg_stone3", 7), "y", "hg_dark")
    clay = b.plaster("hg_stone3", dark(b), "hg_stone2", 0.88)
    for i in range(108):
        x = i - 54
        e = int(3 * math.sin(x * 0.11 + 0.6))
        b.put(x, x + 1, -28, -18 + e, G, G + 60, 0)
        b.wall(x, x + 1, -18 + e, G, int(G + H[i + 3, 6 + e]) - 4, clay)
        z = int(G + H[i + 3, 3])
        b.put(x, x + 1, -26 + e, -16 + e, z - 4, z, TRIM)
        b.put(x, x + 1, -27 + e, -26 + e, z - 3, z + 1, "hg_brass")
    for x, r in ((-44, 7), (-22, 9), (24, 8), (45, 6)):        # windows like eyes
        e = int(3 * math.sin(x * 0.11 + 0.6))
        for u in range(-r - 1, r + 2):
            for v in range(-r - 1, r + 2):
                q = math.hypot(u / float(r), v / (r * 1.1))
                if q < 1.2:
                    b.put(x + u, x + u + 1, -22 + e, -16 + e, 18 + v, 19 + v, 0)
                    b.put(x + u, x + u + 1, -16 + e, -15 + e, 18 + v, 19 + v, "hg_brass" if q > 0.92 else ("hg_lamp" if abs(u) > 0 else "hg_brass"))
    b.door(-6, -17, G, "hg_brass", PAINT, h=22)
    for x, y, h, c in ((-34, 14, 24, AMB), (-24, 18, 17, SEA), (30, 14, 26, ROSE)):   # twisted chimneys
        z0 = int(G + H[x + 57, y + 22]) - 3
        for z in range(h):
            b.tube(x + 1.6 * math.cos(z * 0.35), y + 1.6 * math.sin(z * 0.35), z0 + z, z0 + z + 1, 3.6, c[(z // 3) % 3])
        b.ball(x, y, z0 + h + 3, 5, 5, 4, "hg_white")
    return b


def gl_cutters():
    """The cutters' yard: one stone, two years, nobody sneezes."""
    b = start(True, 76, 67)
    b.block(-56, 56, 10, 33, G, 30, dark(b))
    b.windows(-54, 54, 10, G - 3, 1, "plain", 16, 13, 8, 8, S, "hg_brass", LIT, 0.95, False)
    b.gable(-57, 57, 6, 34, 28, 14, b.sheets((PAINT, TRIM, "hg_slate")), "x", "hg_brass2")
    b.tube(-14, -10, G, 9, 21, "hg_iron")
    b.tube(-14, -10, 8, 11, 19, "hg_slate2")
    crystal(b, -14, -10, 10, 15, 46, ROSE, (0.06, 0), 8, 0.2, 0.42)
    for k in range(-15, 3):                                   # the half that isn't cut yet
        for q in range(-15, 16):
            for z in range(10, 40):
                if b.g[-14 + k + b.ox, -10 + q + b.oy, z] and k < -4 + 3 * math.sin(z * 0.5) + 2 * math.sin(q):
                    b.g[-14 + k + b.ox, -10 + q + b.oy, z] = b.m("hg_stone2" if (z // 3 + q // 4) % 3 else "hg_slate")
    for a in (0.9, 2.3):                                      # arms with saws of light
        x = -14 + math.cos(a) * 30
        limb(b, [(x, 4, G), (x, 2, 34), (-14 + math.cos(a) * 20, -6, 46)], 2.4, 1.6, "hg_iron")
        b.bar((-14 + math.cos(a) * 20, -7, 45), (-14 + math.cos(a) * 9, -14, 36), "hg_pink", 1)
        b.ball(x, 2, 34, 3.4, 3.4, 3.4, "hg_brass")
    for i, c in enumerate((SEA, AMB, VIO, OWN, ICE, ROSE)):      # finished ones in a row
        x, y = 22 + (i % 3) * 13, -22 + (i // 3) * 17
        b.put(x - 5, x + 6, y - 5, y + 6, G, 12, "hg_stone3")
        crystal(b, x, y, 10, 5, 13 + (i * 5) % 7, c, tip=0.6, turn=0.2)
    glow(b, 30, -40, 10, -28, -20, G, G, ROSE)
    return b


def gl_hexes():
    """Six-sided cottages that share their walls, and their arguments."""
    b = start(True, 66, 71)
    roofs = ((PAINT, TRIM), ("hg_vio2", "hg_vio"), (TRIM, PAINT), ("hg_sea2", "hg_sea"), (PAINT, TRIM), ("hg_rose2", "hg_rose"), ("hg_amb2", "hg_amb"))
    k = 0
    for y, xs in ((18, (-42, -14, 14, 42)), (-8, (-28, 0, 28))):
        for x in xs:
            h = (28, 34, 26, 32)[k % 4]
            hexa(b, x, y, G, G + h, 14, stone(b) if k % 2 else dark(b), turn=math.pi / 2)
            X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5 - x, np.arange(b.sy) - b.oy + 0.5 - y, indexing="ij")
            D = np.stack([X * math.cos(math.pi / 2 + q * math.pi / 3) + Y * math.sin(math.pi / 2 + q * math.pi / 3) for q in range(6)])
            near = np.sort(D, axis=0)
            for z in range(20):                               # a six-sided hat
                r = 16 * (1 - z / 20.0)
                on = near[-1] <= r
                b.g[:, :, G + h + z][on] = b.m(roofs[k][1] if z % 4 == 0 else roofs[k][0])
                b.g[:, :, G + h + z][on & (near[-1] - near[-2] < 1)] = b.m("hg_brass")
            b.ball(x, y, G + h + 21, 2.6, 2.6, 3.4, "hg_hot" if k % 2 else "hg_cyan")
            f = int(y - 14)
            if k == 5:
                b.door(x - 5, f, G, "hg_brass", PAINT, w=11, h=22)
            else:
                b.window(x - 5, G + 9, f, 10, 14, "arch", "hg_brass", True, b.r.choice(LIT))
            k += 1
    for x in (-50, 48):
        b.tree(x, -18, G, 6, 11, ("hg_moss", "leaf2", "leaf3"))
    return b


def gl_chimes():
    """A roof of chimes. The neighbours chose the tuning by vote."""
    b = start(True, 74, 73)
    b.block(-56, 56, -26, 33, G, 30, stone(b))
    b.windows(-54, -8, -26, G - 2, 1, "arch", 11, 16, 7, 7, S, "hg_brass", LIT, 0.9, True)
    b.windows(12, 54, -26, G - 2, 1, "arch", 11, 16, 7, 7, S, "hg_brass", LIT, 0.9, True)
    b.door(-5, -26, G, "hg_brass", PAINT, h=22)
    b.deck(-56, 56, -26, 33, 30, b.tiles("hg_slate", "hg_stone2", "hg_slate2", 8, True))
    for q in ((-56, 56, -26, -23), (-56, 56, 30, 33), (-56, -53, -26, 33), (53, 56, -26, 33)):
        b.put(*q, 30, 34, "hg_stone3")
    pal = (SEA, ICE, VIO, ROSE, AMB, OWN)
    for y, n0 in ((22, 0), (4, 3), (-14, 1)):
        for x in (-50, -1, 47):
            b.put(x, x + 2, y, y + 2, 30, 66 - (22 - y) // 3, "hg_brass2")
        top = 65 - (22 - y) // 3
        b.put(-50, 49, y, y + 2, top, top + 2, "hg_brass")
        for i, x in enumerate(range(-45, 46, 7)):
            if abs(x) < 3:
                continue
            c = pal[(i // 2 + n0) % 6]
            L = 9 + int(7 + 7 * math.sin(i * 0.8 + n0))
            b.put(x, x + 1, y, y + 1, top - 3, top, "hg_dark")
            b.put(x - 2, x + 3, y - 1, y + 2, top - 3 - L, top - 3, c[0])
            b.put(x - 1, x, y - 2, y - 1, top - 2 - L, top - 4, c[2])
            b.put(x + 2, x + 3, y - 1, y + 2, top - 3 - L, top - 3, c[1])
    return b


def gl_aviary():
    """A cage of light with somebody singing in it."""
    b = start(True, 78, 79)
    b.block(-56, 56, -24, 33, G, 16, dark(b))
    b.deck(-56, 56, -24, 33, 16, b.tiles("hg_stone2", "hg_stone", "hg_slate", 8, True))
    b.tube(-18, 5, 16, 18, 27, "hg_moss")
    for x, y, h, r in ((-28, 12, 22, 9), (-10, 14, 28, 10), (-20, -4, 14, 7), (-2, 0, 16, 7)):
        b.tree(x, y, 17, r, h, ("hg_moss", "leaf2", "leaf3", "hg_rose3"))
    for x, y, z, c in ((-34, -6, 42, "hg_amb3"), (-8, -10, 48, "hg_cyan"), (-22, -14, 34, "hg_pink"), (2, -8, 38, "hg_hot"), (-16, 0, 58, "hg_amb3")):
        b.put(x - 3, x + 4, y, y + 1, z, z + 1, c)
        b.put(x - 1, x + 1, y - 1, y + 2, z, z + 2, c)
    for k in range(18):                                       # the cage
        a = k * math.tau / 18
        for i in range(60):
            t = i / 59.0 * math.pi / 2
            x, y, z = -18 + math.cos(a) * 28 * math.cos(t), 5 + math.sin(a) * 27 * math.cos(t), 16 + 52 * math.sin(t)
            b.put(x, x + 1, y, y + 1, z, z + 1, "hg_brass")
    for t in (0.25, 0.62, 1.0):
        for i in range(260):
            a = i * math.tau / 260
            b.dot(-18 + math.cos(a) * 28 * math.cos(t), 5 + math.sin(a) * 27 * math.cos(t), 16 + 52 * math.sin(t), "hg_brass")
    b.ball(-18, 5, 70, 3, 3, 3, "hg_brass")
    b.block(17, 54, -14, 30, 16, 44, stone(b))
    b.window(21, 23, -14, 11, 15, "arch", "hg_brass", True, "hg_lamp")
    b.window(39, 23, -14, 11, 15, "arch", "hg_brass", True, "hg_hot")
    b.hip(14, 57, -18, 33, 44, 20, b.scales(PAINT, PAINT, TRIM, 7), 3, "hg_brass")
    b.window(-44, 5, -24, 12, 8, "plain", "hg_brass", False, "hg_lamp2")
    b.door(24, -24, G, "hg_brass", TRIM, w=10, h=12)
    return b


def gl_bottle():
    """A bottle somebody grew a garden in, then somebody else moved into."""
    b = start(True, 64, 83)
    for x in (-34, 0, 24):
        b.put(x - 3, x + 4, -22, 28, G, 11, "hg_brass2")
        b.put(x - 5, x + 6, -24, -18, G, 15, "hg_brass2")
        b.put(x - 5, x + 6, 24, 30, G, 15, "hg_brass2")
    for x in range(-55, 56):                                  # a hull of glass, open where you look in
        r = 24 if x < 22 else 24 - (x - 22) * 0.95 if x < 38 else 8.5
        if x < -50:
            r = 24 - (-50 - x) * 1.2
        if x > 50:
            r = 10.5
        for i in range(260):
            a = i * math.tau / 260
            y, z = 3 + math.cos(a) * r, 33 + math.sin(a) * r * 1.05
            rib = x in (-50, -26, -2, 21, 22) or x > 50
            up = math.sin(a) > -0.1
            if up and not rib and x < 38:
                if 0.62 < math.sin(a) < 0.72 and (x // 7) % 4:
                    b.dot(x, y, z, "hg_white")
                continue
            b.put(x, x + 1, y, y + 1, z, z + 1, "hg_sea2" if rib and x < 50 else SEA[2] if x > 50 else SEA[0] if (x + i // 9) % 9 else SEA[2])
        if x < 38:                                            # earth and path
            w = int(math.sqrt(max(r * r - 49, 0)))
            b.put(x, x + 1, 3 - w + 1, 3 + w, 24, 27, "hg_slate2" if (x // 3) % 2 else "hg_slate")
            b.put(x, x + 1, 3 - w + 1, 3 + w, 27, 28, "hg_moss" if (x * 7) % 5 else "leaf3")
            b.put(x, x + 1, -9 + int(3 * math.sin(x * 0.2)), -4 + int(3 * math.sin(x * 0.2)), 27, 29, "hg_stone3")
    b.block(-34, -10, 0, 16, 28, 41, stone(b))                  # the little house in it
    b.window(-31, 31, 0, 7, 8, "arch", "hg_brass", False, "hg_hot")
    b.put(-19, -13, -1, 0, 28, 38, PAINT)
    b.gable(-37, -7, -3, 19, 41, 11, b.scales(PAINT, PAINT, TRIM, 5), "x", "hg_brass")
    for x, y, r, h in ((-44, 8, 5, 10), (4, 8, 7, 13), (18, 4, 5, 9)):
        b.tree(x, y, 28, r, h, ("hg_moss", "leaf2", "leaf3"))
    b.put(42, 50, -2, 9, 26, 41, "hg_amb2")
    b.lanterns((-46, -10, 48), (18, -10, 48), 6, ("hg_lamp", "hg_pink"), 7)
    for i in range(9):                                        # steps to the neck
        b.put(38 + i, 57, -26 + i * 2, -24 + i * 2, G, G + 2 + i * 2, "hg_stone3" if i % 2 else "hg_stone2")
    return b


def gl_mirrors():
    """Mirror tiles all over: the house nobody can describe to a taxi."""
    b = start(True, 74, 89)
    def sky(w, h, u0=0, v0=0):
        n = b.noise(w, h, 13) * 0.7 + b.noise(w, h, 5) * 0.3
        U, W = np.arange(w)[:, None] + u0 + 600, np.arange(h)[None, :] + v0
        q = np.sin((U // 9) * 7.1 + (W // 9) * 13.7) * 911.3
        n = n + (q - np.floor(q) - 0.5) * 0.28                 # each tile hangs a little askew
        t = np.where(n < 0.32, b.m("hg_ice2"), np.where(n < 0.5, b.m("hg_vio2"), np.where(n < 0.62, b.m("hg_ice"), np.where(n < 0.78, b.m("hg_rose"), b.m("hg_ice3")))))
        t = np.where((U % 9 == 0) | (W % 9 == 0), b.m("hg_slate"), t)
        return t.astype(np.uint8), np.zeros((w, h), np.int8)
    for x0, x1, y0, h in ((-56, -14, -20, 38), (-14, 26, -28, 30), (26, 56, -14, 50)):
        b.block(x0, x1, y0, 33, G, h, sky)
        b.deck(x0, x1, y0, 33, h, sky)
        for q in ((x0, x1, y0 - 1, y0 + 1), (x0, x1, 31, 33), (x0, x0 + 2, y0, 33), (x1 - 2, x1, y0, 33)):
            b.put(*q, h - 1, h + 2, PAINT)
    b.window(-48, 12, -20, 26, 15, "plain", PAINT, False, "hg_hot")
    b.door(-1, -28, G, PAINT, "hg_amb", h=22)
    b.window(34, 20, -14, 14, 20, "plain", PAINT, False, "hg_lamp")
    b.ball(-35, 10, 48, 11, 11, 11, "hg_ice")                   # and a ball, for good measure
    for i in range(240):
        a, k = b.r.random() * math.tau, b.r.random() * math.pi / 2
        b.put(-35 + 11 * math.cos(a) * math.cos(k), -34 + 11 * math.cos(a) * math.cos(k), 10 + 11 * math.sin(a) * math.cos(k), 11 + 11 * math.sin(a) * math.cos(k), 48 + 11 * math.sin(k), 49 + 11 * math.sin(k), b.r.choice(("hg_ice3", "hg_vio", "hg_rose", "hg_ice2")))
    b.tree(6, 14, 30, 8, 12, ("hg_moss", "leaf2", "leaf3"))
    b.seats(-3, -12, 30, PAINT)
    return b


def gl_prisms():
    """Prisms on the roof split the evening into colours, a stripe a table."""
    b = start(True, 72, 97)
    b.block(-56, 56, -28, 33, G, 28, stone(b))
    b.shop(-50, -10, -28, G, "hg_lamp", "hg_cyan", "hg_hot", None, 12)
    b.window(10, 10, -28, 12, 13, "arch", "hg_brass", True, "hg_hot")
    b.door(29, -28, G, "hg_brass", PAINT, h=21)
    b.deck(-56, 56, -28, 33, 28, b.tiles("hg_white", "hg_stone3", "hg_stone", 8, True))
    for q in ((-56, 56, 30, 33), (-56, -53, -28, 33), (53, 56, -28, 33), (-56, 56, -28, -26)):
        b.put(*q, 28, 32, "hg_brass2")
    beams = ("hg_rose", "hg_glow", "hg_amb", "hg_moss", "hg_sea", "hg_ice", "hg_vio")
    for x0 in (-32, 6, 40):
        for y in range(-24, 12):                              # the colours, fanning out over the floor
            w = 4 + (12 - y) * 0.42
            for i in range(int(-w), int(w)):
                k = int((i + w) / (2 * w) * 7)
                b.put(x0 + i, x0 + i + 1, y, y + 1, 27, 28, beams[k])
        crystal(b, x0, 18, 27, 6.5, 40, ICE, (0, 0), 3, -math.pi / 2 + 0.12, 0.3)
        b.tube(x0, 18, 28, 31, 12, "hg_brass")
    for x, y in ((-14, -14), (22, -12), (-44, -16)):
        b.seats(x, y, 28, PAINT)
        b.put(x - 1, x + 1, y, y + 1, 36, 39, "hg_lamp")
    return b


HOUSES = (("geode", g_geode), ("cluster", g_cluster), ("organ", g_organ), ("stained", g_stained), ("lens", g_lens), ("brilliant", g_brilliant), ("blowers", g_blowers),
    ("columns", g_columns), ("spiral", g_spiral), ("bottles", g_bottles), ("cubes", g_cubes), ("nautilus", g_nautilus),
    ("low_pyramids", gl_pyramids), ("low_bells", gl_bells), ("low_mosaic", gl_mosaic), ("low_cutters", gl_cutters), ("low_hexes", gl_hexes), ("low_chimes", gl_chimes),
    ("low_aviary", gl_aviary), ("low_bottle", gl_bottle), ("low_mirrors", gl_mirrors), ("low_prisms", gl_prisms))
