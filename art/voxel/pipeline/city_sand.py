"""Galaxy at Large: the houses of the walled desert cities (Bannerhold,
Grindhollow, Keelyard and the rest), for city_houses.py: mud laid by hand,
wind towers, glazed domes, shade cloth, mirrors, red rock, old hulls and older
bones, with sand blown into the corners. Colours: voxlib.py book "h_sand".
"""
import math

import numpy as np

from buildkit import PAINT, STOREY as S, TRIM, Build
from city_hive import grow, limb
from city_rust import lattice

G = 3
LIT = ("hs_lamp", "hs_lamp", "hs_hot", "hs_lamp2", "hs_lamp")
FRAME = "hs_wood2"
LINEN = "hs_lime"


def start(low, high, seed):
    b = Build(118, 70 if low else 94, high, "h_sand", seed)
    b.put(-58, 58, -(33 if low else 45), 34 if low else 46, 0, G, "hs_sand2")
    n = b.noise(b.sx, b.sy, 5)
    on = b.g[:, :, G - 1] > 0
    b.g[:, :, G - 1][on & (n > 0.52)] = b.m("hs_sand")
    return b


# ---------------------------------------------------------------- textures

def mud(b, a="hs_mud", c="hs_mud2", d="hs_mud3", step=9):
    """Mud put on by the handful, a day's work to a course."""
    def f(w, h, u0=0, v0=0):
        n = b.noise(w, h, 7) * 0.6 + b.noise(w, h, 3) * 0.4
        t = np.where(n < 0.36, b.m(c), np.where(n > 0.66, b.m(d), b.m(a)))
        lay = (np.arange(h)[None, :] + v0 + (b.noise(w, 1, 9) * 4).astype(int)) % step == 0
        t = np.where(lay & (n < 0.58), b.m(c), t)
        return t.astype(np.uint8), np.zeros((w, h), np.int8)
    return f


def lime(b):
    return mud(b, "hs_lime", "hs_lime2", "hs_bone", 14)


def rock(b):
    """Red sandstone in the bands it was laid down in."""
    def f(w, h, u0=0, v0=0):
        bend = (b.noise(w, 1, 22) * 9).astype(int)
        k = np.arange(h)[None, :] + v0 + bend
        q = np.sin((k // 4) * 12.7) * 437.5
        q = q - np.floor(q)
        t = np.where(q < 0.3, b.m("hs_rock2"), np.where(q > 0.7, b.m("hs_rock3"), b.m("hs_rock")))
        t = np.where((q > 0.93), b.m("hs_lime2"), t)
        return t.astype(np.uint8), (q > 0.7).astype(np.int8)
    return f


def rug(b, a, c, d, p=14):
    """Woven lozenges, bordered."""
    def f(w, h, u0=0, v0=0):
        U, W = np.arange(w)[:, None], np.arange(h)[None, :]
        k = np.abs(U % p - p // 2) + np.abs(W % p - p // 2)
        t = np.where(k < 3, b.m(d), np.where(k < 5, b.m(a), np.where(k < 7, b.m(c), b.m(a))))
        e = np.minimum(np.minimum(U, w - 1 - U), np.minimum(W, h - 1 - W))
        t = np.where(e < 3, b.m(c), np.where(e < 4, b.m(d), t))
        return t.astype(np.uint8), np.zeros((w, h), np.int8)
    return f


# ------------------------------------------------------------------ pieces

def blown(b, z0, z1, k=0.55, x0=-60, x1=60, y0=-60, y1=60):
    """Sand on the level tops between z0 and z1 where the noise is over k:
    a skin in the open, heaped against whatever stands in its way."""
    n = b.noise(b.sx, b.sy, 12) * 0.75 + b.noise(b.sx, b.sy, 5) * 0.25
    full = b.g > 0
    top = np.where(full.any(axis=2), b.sz - 1 - np.argmax(full[:, :, ::-1], axis=2), 0)
    p = np.pad(top, 5, mode="edge")
    wall = sum((p[5 + i:5 + i + b.sx, 5 + j:5 + j + b.sy] > top + 5).astype(int) for i, j in ((-5, 0), (5, 0), (0, 5), (0, -5), (-2, 0), (2, 0), (0, 2), (-3, 3), (3, 3)))
    for x in range(max(x0 + b.ox, 0), min(x1 + b.ox, b.sx)):
        for y in range(max(y0 + b.oy, 0), min(y1 + b.oy, b.sy)):
            t = int(top[x, y])
            q = n[x, y] + min(wall[x, y], 4) * 0.05
            if z0 <= t <= z1 and q > k:
                b.g[x, y, t + 1:t + 2 + min(wall[x, y], 3) * (q > k + 0.05)] = b.m("hs_sand2" if q < k + 0.05 or (y + int(n[x, y] * 14)) % 6 == 0 else "hs_sand")


def frieze(b, x0, x1, y, z, h, a, c="hs_lime", kind=0):
    """A painted band: teeth, lozenges or a running key."""
    for x in range(int(x0), int(x1)):
        for k in range(h):
            u = (x - int(x0)) % (h + (h % 2))
            m = abs(u - h // 2)
            on = (m * 2 <= h - k, m + abs(k - h // 2) <= h // 2 - 1, (u in (0, 1) or k in (0, h - 1)) and not (u > h // 2 and k == 0))[kind]
            b.put(x, x + 1, y - 1, y, z + k, z + k + 1, a if on else c)


def beams(b, x0, x1, y, z, gap=8, out=5):
    for x in range(int(x0) + 3, int(x1) - 2, gap):
        b.put(x, x + 2, y - out, y, z, z + 2, "hs_wood")
        b.put(x, x + 2, y - out - 1, y - out, z, z + 2, "hs_wood2")


def rim(b, x0, x1, y0, y1, z, tex="hs_mud3", high=4, horns=True):
    """A soft parapet, a horn on every corner."""
    for q in ((x0, x1, y0, y0 + 3), (x0, x1, y1 - 3, y1), (x0, x0 + 3, y0, y1), (x1 - 3, x1, y0, y1)):
        b.put(*q, z, z + high, tex)
    if horns:
        for x in (x0, x1 - 4):
            for y in (y0, y1 - 4):
                for k in range(8):
                    q = k // 3
                    b.put(x + q * 0.6, x + 4 - q * 0.6, y + q * 0.6, y + 4 - q * 0.6, z + high + k - 1, z + high + k, tex)


def cloth(b, p, cols, sag=5, stripe=6):
    """A shade cloth between four corners: p0-p1 along the front, p2-p3 behind."""
    P = [np.array(q, float) for q in p]
    n = int(max(np.linalg.norm(P[1] - P[0]), np.linalg.norm(P[3] - P[2])) * 1.4) + 2
    m = int(max(np.linalg.norm(P[2] - P[0]), np.linalg.norm(P[3] - P[1])) * 1.4) + 2
    for i in range(n + 1):
        u = i / n
        for j in range(m + 1):
            v = j / m
            q = (P[0] * (1 - u) + P[1] * u) * (1 - v) + (P[2] * (1 - u) + P[3] * u) * v
            z = q[2] - sag * 4 * max(u * (1 - u), v * (1 - v)) * (0.5 + 2 * u * (1 - u) * 4 * v * (1 - v) / 2)
            b.put(q[0], q[0] + 1, q[1], q[1] + 1, z, z + 1, cols[int(u * n / 1.4 / stripe) % len(cols)])


def keyholes(b, x0, x1, y, z, n, w=8, h=15, gap=8, lit=LIT, frame="hs_lime", k=0.8):
    c = max(1, int((x1 - x0 - 4) // (w + gap)))
    off = (x1 - x0 - (c * (w + gap) - gap)) // 2
    for s in range(n):
        for i in range(c):
            b.window(int(x0 + off + i * (w + gap)), int(z + s * S), int(y), w, h, "arch", frame, True, b.r.choice(lit) if b.r.random() < k else None)


def jar(b, x, y, z, r, h, tex, neck=0.45):
    grow(b, x, y, z, h, lambda t: r * (0.62 + 0.55 * math.sin(min(t * 1.25, 1) * math.pi * 0.72)) if t < 0.72 else r * (neck + (1.02 - neck) * max(0, (0.86 - t) / 0.14) + max(0, t - 0.92) * 2.2), tex, wob=0.01, core="hs_mud4")


# -------------------------------------------------------------------- tall

def s_windtower():
    """Two wind catchers bring the night down into the bedrooms."""
    b = start(False, 160, 3)
    b.block(-54, 54, -34, 44, G, 66, mud(b))
    frieze(b, -54, 54, -34, 56, 8, PAINT, "hs_mud3")
    beams(b, -54, 54, -34, 33)
    keyholes(b, -50, -8, -34, G + 8, 1)
    keyholes(b, 14, 52, -34, G + 8, 1)
    keyholes(b, -52, 52, -34, G + 8 + S, 1, 8, 14, 9)
    b.door(-5, -34, G, "hs_lime", PAINT, w=14, h=26)
    b.deck(-54, 54, -34, 44, 66, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99))
    rim(b, -54, 54, -34, 44, 66)
    for x, y, w, top in ((-32, 20, 15, 142), (30, 6, 13, 118)):
        b.block(x - w, x + w, y - w, y + w, 66, top, mud(b, "hs_mud3", "hs_mud", "hs_lime2"))
        beams(b, x - w, x + w, y - w, top - 46, 7, 4)
        beams(b, x - w, x + w, y - w, top - 60, 7, 4)
        for i in range(4):                                   # tall slots, lit from below
            u = x - w + 3 + i * (2 * w - 4) // 4
            b.put(u, u + 4, y - w - 1, y - w + 6, top - 36, top - 6, 0)
            b.put(u, u + 4, y - w + 6, y - w + 7, top - 36, top - 6, "hs_dark")
            b.put(u, u + 4, y - w + 5, y - w + 6, top - 36, top - 28, "hs_lamp2")
        frieze(b, x - w, x + w, y - w, top - 44, 6, TRIM, "hs_lime", 1)
        b.put(x - w - 2, x + w + 2, y - w - 2, y + w + 2, top - 3, top, "hs_lime")
        b.put(x - w + 2, x + w - 2, y - w + 2, y + w - 2, top - 3, top + 2, "hs_mud")
        b.put(x - 1, x + 1, y - w, y + w, top, top + 4, "hs_mud3")
        b.put(x - w, x + w, y - 1, y + 1, top, top + 4, "hs_mud3")
    cloth(b, ((-14, -30, 92), (16, -28, 96), (-15, 8, 100), (16, 4, 98)), (PAINT, LINEN), 7)
    for x, y in ((-14, -30), (16, -28)):
        b.put(x, x + 2, y, y + 2, 66, 97, "hs_wood")
    b.put(-10, 12, -18, 0, 66, 68, "hs_red")
    b.seats(0, -10, 67, "hs_saf")
    jar(b, 44, 34, 66, 7, 18, mud(b, "hs_rock3", "hs_rock", "hs_mud3"))
    jar(b, 30, 36, 66, 6, 14, mud(b, "hs_rock", "hs_rock2", "hs_rock3"))
    b.washing(-52, -20, -18, 66, 18)
    blown(b, 64, 67, 0.56)
    b.cut(-16)
    return b


def s_mudtowers():
    """Mud towers, limewashed at the top where the rain would start."""
    b = start(False, 176, 7)
    for x, y, w0, w1, h, a, c in ((-36, 6, 21, 15, 138, "hs_mud", "hs_mud2"), (4, 14, 20, 15, 164, "hs_mud3", "hs_mud"), (40, -2, 18, 14, 112, "hs_mud", "hs_mud4")):
        t, _r = mud(b, a, c)(2 * w0, h, 0, 0)
        for z in range(h):
            w = w0 + (w1 - w0) * z / h
            q = z > h - 30 - (3 if (z // 2) % 2 else 0)
            b.put(x - w, x + w, y - w * 1.45, y + w * 1.2, G + z, G + z + 1, "hs_lime" if q else c)
            if not q:
                n = int(2 * w)
                b.g[int(x - w) + b.ox:int(x - w) + b.ox + n, int(y - w * 1.45) + b.oy, G + z] = t[:n, z]
        f = lambda z: int(y - (w0 + (w1 - w0) * z / h) * 1.45)
        for s in range((h - 10) // 23):
            z = 10 + s * 23
            w = int(w0 + (w1 - w0) * z / h)
            for u in (-w + 5, w - 13) if s % 3 else (-4,):
                b.window(x + u, G + z, f(z), 8, 14, "arch", "hs_lime", False, b.r.choice(LIT) if b.r.random() < 0.8 else None)
            if s % 2:
                frieze(b, x - w, x + w, f(z - 5), G + z - 6, 4, PAINT if h > 150 else TRIM, "hs_lime", 0)
        top = G + h
        rim(b, x - w1, x + w1, int(y - w1 * 1.45), int(y + w1 * 1.2), top, "hs_lime")
        b.put(x - 6, x + 6, y, y + 12, top, top + 1, "hs_wood2")
    b.door(-42, -24, G, "hs_lime", PAINT)
    b.put(-46, -26, -24, -23, G, G + 1, "hs_wood")
    b.block(-14, 24, -34, -8, G, 38, mud(b))
    b.deck(-14, 24, -34, -8, 38, b.flags("hs_mud3", "hs_lime2", "hs_mud2", 9))
    b.shop(-10, 20, -34, G, "hs_lamp", "hs_neon", "hs_hot", PAINT, 18)
    for z, d in ((74, 5), (92, 8)):                         # bridges and lines between
        b.put(-22, -8, 2, 9, z, z + 3, "hs_wood")
        b.put(-22, -8, 1, 2, z + 3, z + 9, "hs_wood2")
    b.lanterns((-16, -18, 104), (28, -20, 88), 9, ("hs_lamp", "hs_glow", "hs_hot"), 6)
    b.bar((24, -6, 100), (18, -8, 128), "hs_wood", 2)
    blown(b, 110, 113, 0.60)
    return b


def s_mound():
    """Learned from the termites: it breathes, and never needs a fan."""
    b = start(False, 168, 11)
    tex = mud(b, "hs_rock3", "hs_rock", "hs_mud3", 12)
    for x, y, r, h in ((-6, 12, 40, 118), (28, 18, 24, 142), (-34, 20, 22, 104), (4, -8, 24, 88), (-22, -14, 17, 60), (38, -14, 17, 72)):
        grow(b, x, y, G, h, lambda t, r=r: r * ((1 - t) ** 0.55 * 0.72 + 0.28), tex, 7, 0.07, 0.07, core="hs_dark")
        for z in range(h - 8, h + 6):                       # an open throat
            b.tube(x, y, G + z, G + z + 1, r * 0.2, 0)
        b.tube(x, y, G + h - 9, G + h - 7, r * 0.2, "hs_glow")
    X = {}
    for k in range(34):                                      # round windows wherever one was wanted
        x, z = b.r.randint(-44, 46), b.r.randint(12, 104)
        if any(abs(x - p) < 13 and abs(z - q) < 17 for p, q in X):
            continue
        col = b.g[x + b.ox, :, z + 5]
        on = np.nonzero(col)[0]
        if len(on) == 0 or on[0] - b.oy > 26:
            continue
        y = int(on[0]) - b.oy
        X[(x, z)] = 1
        lit = b.r.choice(LIT)
        for u in range(-6, 7):
            for v in range(-7, 8):
                q = math.hypot(u / 5.0, v / 6.5)
                if q < 1.25:
                    b.put(x + u, x + u + 1, y - 4, y + (4 if q < 1 else 1), z + v + 5, z + v + 6, 0 if q < 1 else "hs_lime")
                    if q < 1:
                        b.put(x + u, x + u + 1, y + 4, y + 5, z + v + 5, z + v + 6, lit if u else FRAME)
        if len(X) % 3 == 0:
            b.put(x - 7, x + 8, y - 6, y, z - 4, z - 2, "hs_wood")
            b.planter(x - 6, x + 7, y - 1, z - 2)
    b.put(-12, 13, -36, -10, G, 34, "hs_mud3")
    b.put(-13, 14, -37, -10, 32, 35, PAINT)
    b.door(-7, -36, G, "hs_lime", PAINT, w=14, h=26)
    b.lanterns((-44, -26, 44), (46, -30, 50), 10, ("hs_lamp", "hs_neon", "hs_glow"), 10)
    return b


def s_hull():
    """The front half of a freighter that came down here. Nobody paid to move it."""
    b = start(False, 150, 17)
    pan = b.panels(PAINT, PAINT, TRIM, 19, 15, "hs_mud2")
    t, _r = pan(118, 150, 0, 0)
    for z in range(G, 126):                                  # the nose, standing in the sand
        k = (z - G) / 123.0
        w = 46 * (1 - max(0, k - 0.45) ** 2 * 2.1) - 3 * (1 - k)
        d = 38 * (1 - max(0, k - 0.45) ** 2 * 2.2)
        for x in range(int(-w), int(w)):
            e = (1 - (abs(x) / w) ** 3) ** 0.5
            y0, y1 = int(6 - d * e), int(8 + d * 0.9 * e)
            b.put(x + 2, x + 3, y0, y1, z, z + 1, "hs_iron2")
            b.put(x + 2, x + 3, y0, min(y0 + 3, y1), z, z + 1, t[x + 59, z] if False else "hs_iron")
            b.g[x + 2 + b.ox, max(y0 + b.oy, 0):max(min(y0 + 3, y1) + b.oy, 0), z] = t[x + 59, z]
            if z > 70:
                b.g[x + 2 + b.ox, max(y0 + b.oy, 0):y1 + b.oy, z] = t[x + 59, z]
    for z, c in ((44, "hs_lime"), (47, "hs_lime"), (97, "hs_saf")):
        on = b.g[:, :, z] > 0
        for q in range(3):
            b.g[:, :, z + q][on & (b.g[:, :, z + q] > 0)] = b.m(c)
    def face(x, z):
        on = np.nonzero(b.g[x + b.ox, :, z])[0]
        return int(on[0]) - b.oy if len(on) else 0
    for z, h, a in ((12, 17, 5), (54, 16, 5), (76, 14, 4)):   # windows cut with a torch
        for i in range(-a // 2, a // 2 + 1):
            x = 2 + i * 15 + (z % 5)
            y = max(face(x - 5, z + 4), face(x + 5, z + 4))
            if abs(x) > 38 or (z == 12 and abs(x) < 10):
                continue
            b.put(x - 6, x + 7, -45, y + 3, z - 1, z + h + 1, 0)
            b.put(x - 7, x + 8, y + 1, y + 2, z - 2, z + h + 2, "hs_brass")
            b.put(x - 5, x + 6, y + 1, y + 3, z, z + h, 0)
            b.put(x - 5, x + 6, y + 3, y + 4, z, z + h, b.r.choice(LIT))
            b.put(x, x + 1, y + 2, y + 4, z, z + h, "hs_iron2")
    for u in range(-30, 35):                                 # the old bridge glass, somebody's best room
        y = face(u, 106)
        if abs(u - 2) < 27:
            b.put(u, u + 1, y - 1, y + 2, 102, 114, "hs_hot" if (u + 40) % 9 else "hs_iron2")
            b.put(u, u + 1, y - 3, y + 1, 100, 102, "hs_iron")
            b.put(u, u + 1, y - 3, y + 1, 114, 116, "hs_iron")
    b.put(-9, 13, -40, -20, G, 32, 0)
    b.door(-5, -24, G, "hs_brass", "hs_lamp2", w=14, h=26)
    b.board(-14, 18, -33, 32, 43, "hs_neon", "hs_hot")
    b.block(-57, -36, -30, 30, G, 38, mud(b))                 # lean-tos
    b.deck(-57, -36, -30, 30, 38, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99))
    rim(b, -57, -36, -30, 30, 38)
    keyholes(b, -57, -36, -30, G + 8, 1)
    b.block(42, 57, -24, 34, G, 54, mud(b, "hs_mud3", "hs_mud", "hs_lime2"))
    b.deck(42, 57, -24, 34, 54, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99))
    rim(b, 42, 57, -24, 34, 54)
    keyholes(b, 41, 58, -24, G + 8, 2)
    cloth(b, ((-57, -29, 58), (-32, -31, 56), (-57, 12, 62), (-34, 6, 70)), ("hs_saf", LINEN), 5)
    b.put(-57, -55, -29, -27, 38, 59, "hs_wood")
    b.mast(2, 8, 122, 20)
    b.tube(24, 20, 90, 112, 5, "hs_iron2")
    b.escape(24, 40, -26, G + 44, 2)
    blown(b, 34, 37, 0.50)
    b.cut(-34)
    return b


def s_terraces():
    """Four families, four terraces, one argument about the awnings."""
    b = start(False, 150, 23)
    cols = (("hs_mud", "hs_mud2", "hs_mud3"), ("hs_lime", "hs_lime2", "hs_bone"), ("hs_rock3", "hs_rock", "hs_mud3"), ("hs_mud3", "hs_mud", "hs_lime2"))
    for i, (x0, x1, y0, z0, z1) in enumerate(((-56, 56, -36, G, 34), (-48, 50, -16, 34, 64), (-38, 54, 4, 64, 94), (-22, 44, 20, 94, 122))):
        b.block(x0, x1, y0, 45, z0, z1, mud(b, *cols[i]))
        keyholes(b, x0 + 2, x1 - 2, y0, z0 + 8, 1, 9, 15, 9)
        b.deck(x0, x1, y0, 45, z1, b.flags("hs_mud3", "hs_lime2", "hs_mud2", 9) if i % 2 else b.tiles("hs_tile", "hs_lime", "hs_tile2", 6, True))
        rim(b, x0, x1, y0, 45, z1, cols[i][2], 4, i in (0, 3))
        frieze(b, x0, x1, y0, z1 - 6, 5, (PAINT, TRIM, "hs_blue", PAINT)[i], cols[i][2], i % 3)
    b.door(-7, -36, G, "hs_lime", PAINT, w=14, h=26)
    for p, c in ((((-52, -34, 54), (-14, -33, 50), (-46, -14, 66), (-12, -14, 64)), (PAINT, LINEN)),
            (((6, -14, 86), (44, -12, 80), (4, 5, 94), (46, 5, 92)), ("hs_saf", LINEN, "hs_red")),
            (((-36, 6, 112), (-2, 6, 110), (-34, 30, 116), (-4, 22, 120)), (TRIM, LINEN))):
        cloth(b, p, c, 5)
        for q in p[:2]:
            b.put(q[0], q[0] + 2, q[1], q[1] + 2, q[2] - 20, q[2] + 1, "hs_wood")
    for x, y, z in ((28, -28, 34), (38, -26, 34), (-40, -6, 64), (-28, 12, 94)):
        b.tree(x, y, z, 6, 10, ("leaf1", "leaf2", "leaf3"))
        b.tube(x, y, z, z + 4, 4, "hs_rock3")
    b.put(-6, 30, 26, 42, 122, 124, "hs_tile")
    b.put(-4, 28, 28, 40, 123, 125, "hs_tile3")
    b.washing(12, 42, -24, 34, 16)
    b.seats(-26, -4, 64, "hs_red")
    blown(b, 120, 123, 0.64)
    b.cut(-24)
    b.cut(8)
    return b


def s_domes():
    """Glazed domes, washed by whoever lives furthest up."""
    b = start(False, 170, 29)
    b.block(-55, 55, -34, 44, G, 58, lime(b))
    for x0, x1, h in ((-54, -22, 40), (22, 54, 40)):
        keyholes(b, x0, x1, -34, G + 6, 2, 9, 16, 7)
    b.block(-20, 20, -38, -20, G, 72, b.tiles("hs_tile", "hs_blue", "hs_tile2", 5, False, "hs_saf"))      # the tall gate
    for u in range(-13, 14):
        h = 56 - int((abs(u) / 13.0) ** 2.2 * 24)
        b.put(u, u + 1, -40, -26, G, h, 0)
        b.put(u, u + 1, -26, -25, G, h, "hs_tile3" if (u + 40) % 6 < 3 else "hs_tile2")
        b.put(u, u + 1, -39, -37, h, h + 3, "hs_saf")
    b.deck(-20, 20, -38, -20, 72, b.tiles("hs_tile3", "hs_lime", "hs_tile2", 6, True))
    b.lanterns((-12, -32, 52), (13, -32, 52), 4, ("hs_lamp", "hs_hot"), 4)
    b.door(-7, -26, G, "hs_brass", PAINT, w=14, h=28)
    frieze(b, -20, 20, -38, 64, 7, "hs_lime", "hs_blue", 1)
    frieze(b, -55, -20, -34, 50, 7, "hs_tile", "hs_lime", 1)
    frieze(b, 20, 55, -34, 50, 7, "hs_tile", "hs_lime", 1)
    b.deck(-55, 55, -34, 44, 58, b.flags("hs_lime2", "hs_mud3", "hs_mud2", 11))
    rim(b, -55, 55, -34, 44, 58, "hs_lime", 4, False)
    for x, y, r, h, z, tex, rib in ((2, 14, 28, 48, 78, b.scales(PAINT, PAINT, TRIM, 8, "hs_lime"), "hs_saf"), (-39, -14, 13, 22, 66, b.tiles("hs_tile", "hs_tile3", "hs_tile2", 5), "hs_lime"), (41, -14, 13, 22, 66, b.tiles("hs_tile", "hs_tile3", "hs_tile2", 5), "hs_lime"), (-41, 28, 11, 18, 64, b.tiles("hs_saf", "hs_brass", "hs_mud2", 5), "hs_lime"), (44, 28, 11, 18, 64, b.tiles("hs_saf", "hs_brass", "hs_mud2", 5), "hs_lime")):
        b.tube(x, y, 58, z, r - 1, "hs_lime")
        for i in range(int(r * 1.0)):                        # lit slots round the drum
            a = i * math.tau / int(r * 1.0)
            px, py = x + math.cos(a) * (r - 1), y + math.sin(a) * (r - 1)
            b.put(px - 1, px + 1, py - 1, py + 1, z - (12 if r > 20 else 6), z - 3, "hs_lamp")
        b.dome(x, y, z, r, h, tex, 10 if r > 20 else 0, rib)
        b.tube(x, y, z + h - 1, z + h + 5, 2, "hs_brass", 1)
        b.ball(x, y, z + h + 7, 2.4, 2.4, 2.4, "hs_brass")
    return b


def s_sunflower():
    """Mirrors follow the sun all day and look at their feet all night."""
    b = start(False, 176, 31)
    b.block(-54, 54, -32, 44, G, 56, b.brick("hs_mud3", "hs_mud", "hs_lime2", "hs_mud4", 13, 7))
    keyholes(b, -52, -10, -32, G + 7, 2, 9, 15, 8)
    keyholes(b, 14, 52, -32, G + 7, 2, 9, 15, 8)
    b.door(-5, -32, G, "hs_iron2", PAINT, w=13, h=26)
    b.put(-55, 55, -34, -32, 29, 32, PAINT)
    b.flat(-55, 55, -33, 45, 56, b.felt("hs_mud2", "hs_mud4", "hs_mud"), "hs_lime2", 5, "hs_lime")
    b.tube(0, 20, 56, 118, 8, "hs_iron2", 5)
    for z in range(62, 116, 10):
        b.tube(0, 20, z, z + 2, 9 - (z - 56) / 25.0, TRIM)
    cx, cy, cz = 0, 16, 124
    lean = 0.62
    def leaf(a, r0, r1, w, m, rm):
        for i in range(int((r1 - r0) * 1.5)):
            t = i / ((r1 - r0) * 1.5)
            r = r0 + (r1 - r0) * t
            ww = w * math.sin(math.pi * min(0.15 + t * 0.85, 1)) ** 0.7
            for k in range(int(-ww * 1.5), int(ww * 1.5) + 1):
                q = k / 1.5
                u, v = math.cos(a) * r - math.sin(a) * q, math.sin(a) * r + math.cos(a) * q
                up = r * r / 120.0
                y, z = cy + v * math.cos(lean) - up * math.sin(lean), cz + v * math.sin(lean) + up * math.cos(lean)
                edge = abs(q) > ww - 1.2 or t > 0.95
                b.put(cx + u, cx + u + 1, y, y + 1, z, z + 1, rm if edge else ("hs_iron2" if abs(q) < 0.4 else m))
    for i in range(12):
        leaf(i * math.tau / 12 + 0.13, 12, 44, 8.5, "hs_mirror", "hs_iron")
    for i in range(12):
        leaf(i * math.tau / 12, 7, 26, 5, "hs_saf" if i % 2 else PAINT, "hs_brass")
    b.ball(cx, cy, cz + 2, 9, 7, 7, "hs_brass")
    b.ball(cx, cy - 3, cz + 4, 6, 5, 5, "hs_glow")
    for x, y in ((-42, -18), (42, -18), (-42, 34), (43, 34)):           # small ones on the corners
        b.put(x - 1, x + 1, y, y + 2, 56, 72, "hs_iron2")
        for u in range(-9, 10):
            for v in range(-7, 8):
                if abs(u) / 9.5 + abs(v) / 7.5 < 1.45:
                    b.put(x + u, x + u + 1, y + v * 0.8, y + v * 0.8 + 1, 72 + v * 0.6, 73 + v * 0.6, "hs_mirror" if (u + 9) % 6 and (v + 7) % 5 else "hs_iron2")
    b.tank(-20, -16, 56, 8, 16, "hs_red", "hs_red2")
    blown(b, 54, 57, 0.62, y0=10)
    b.cut(-10)
    return b


def s_cliff():
    """A front cut into red rock, much older than the city, with flats behind."""
    b = start(False, 148, 37)
    b.block(-57, 57, -30, 45, G, 122, rock(b), "hs_rock2")
    n = b.noise(118, 94, 13) * 0.7 + b.noise(118, 94, 4) * 0.3
    lay = ("hs_rock3", "hs_rock", "hs_rock2", "hs_rock", "hs_lime2")
    for x in range(-57, 57):                                 # a worn top, in steps of its own layers
        for y in range(-30, 45):
            h = 122 - int((1 - n[x + b.ox, y + b.oy]) * 26) // 5 * 5 - int((abs(x) / 57.0) ** 6 * 28) // 4 * 4 + int((y + 30) / 9.0)
            h = min(h, 145)
            b.put(x, x + 1, y, y + 1, h, 148, 0)
            if h > 122:
                b.put(x, x + 1, y, y + 1, 122, h, "hs_rock")
            b.put(x, x + 1, y, y + 1, h - 1, h, lay[(h // 4) % 5])
    b.put(-41, 42, -31, -22, G, 104, 0)                       # the cut-back front
    b.wall(-41, 42, -22, G, 104, mud(b, "hs_rock3", "hs_rock", "hs_mud3", 30))
    for x in (-38, -21, 16, 33):                              # columns
        b.tube(x + 2, -24, G, 50, 3.4, "hs_rock3")
        b.put(x - 3, x + 8, -30, -21, 48, 53, "hs_mud3")
        b.put(x - 3, x + 8, -30, -21, G, 7, "hs_mud3")
        b.tube(x + 2, -24, 62, 88, 2.8, "hs_rock3")
        b.put(x - 2, x + 7, -29, -21, 86, 90, "hs_mud3")
    b.put(-42, 43, -31, -21, 53, 60, "hs_mud3")
    frieze(b, -42, 43, -31, 54, 5, PAINT, "hs_mud3", 1)
    b.put(-42, 43, -31, -21, 90, 94, "hs_mud3")
    for u in range(-41, 42):                                  # the pediment, broken in the middle
        h = int((41 - abs(u)) * 0.42)
        if abs(u) > 9:
            b.put(u, u + 1, -31, -22, 94, 94 + h, "hs_rock3")
            b.put(u, u + 1, -32, -22, 93 + h, 96 + h, "hs_mud3")
    jar(b, 0, -26, 94, 6, 20, mud(b, "hs_mud3", "hs_lime2", "hs_lime"))
    b.put(-10, 12, -26, -14, G, 45, 0)
    b.put(-10, 12, -14, -13, G, 45, "hs_lamp2")
    b.door(-6, -14, G, "hs_lime", PAINT, w=14, h=30)
    for x in (-32, 22):
        b.window(x + 1, 12, -22, 10, 26, "arch", "hs_mud3", True, "hs_lamp")
    for x in (-32, -5, 22):
        b.window(x + 1, 64, -22, 11, 20, "arch", "hs_mud3", True, "hs_hot" if x == -5 else "hs_lamp")
    for x, z, k in ((-52, 20, 0), (48, 34, 1), (-51, 58, 2), (47, 70, 3), (-50, 84, 1)):            # later windows
        b.window(x - 1, z, -30, 7, 12, "arch", FRAME, True, LIT[k])
    b.put(-30, 6, 6, 30, 100, 148, 0)                         # a court sunk in the top
    b.deck(-30, 6, 6, 30, 101, b.tiles("hs_tile", "hs_lime", "hs_tile2", 6, True))
    b.tree(-20, 18, 101, 7, 12)
    b.seats(-4, 16, 101, "hs_red")
    b.bar((8, 8, 118), (2, 8, 101), "hs_wood", 2)
    b.tube(34, 22, 110, 134, 4, "hs_mud3", 3)
    b.tube(34, 22, 132, 135, 2, "hs_glow")
    blown(b, 98, 101, 0.54)
    return b


def s_waterjars():
    """The quarter's water, kept in jars as it always was, only larger."""
    b = start(False, 150, 41)
    b.block(-55, 55, -28, 44, G, 46, mud(b, "hs_rock", "hs_rock2", "hs_rock3"))
    keyholes(b, -53, -12, -28, G + 8, 1, 9, 16, 8)
    keyholes(b, 14, 53, -28, G + 8, 1, 9, 16, 8)
    b.door(-6, -28, G, "hs_lime", TRIM, w=14, h=26)
    beams(b, -55, 55, -28, 38, 9, 5)
    b.deck(-55, 55, -28, 44, 46, b.flags("hs_mud3", "hs_mud", "hs_mud4", 10))
    rim(b, -55, 55, -28, 44, 46, "hs_rock3", 4, False)
    def band(x, y, r, z0, z1, m, p):
        X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5 - x, np.arange(b.sy) - b.oy + 0.5 - y, indexing="ij")
        A, D = np.arctan2(Y, X), np.hypot(X, Y)
        for z in range(z0, z1):
            q = np.abs(((A / math.tau * p) % 1) - 0.5) * 2 * (z1 - z0)
            on = (b.g[:, :, z] > 0) & (D < r * 1.3) & ((q < z - z0) | (z in (z0, z1 - 1)))
            b.g[:, :, z][on] = b.m(m)
    for x, y, r, h, c, m in ((-26, 14, 26, 92, ("hs_mud3", "hs_mud", "hs_lime2"), PAINT), (28, 16, 24, 76, ("hs_lime", "hs_lime2", "hs_bone"), "hs_blue"), (2, -10, 13, 44, ("hs_rock3", "hs_rock", "hs_mud3"), TRIM)):
        jar(b, x, y, 46, r, h, mud(b, *c, 16))
        band(x, y, r, 46 + int(h * 0.42), 46 + int(h * 0.56), m, 14)
        band(x, y, r, 46 + int(h * 0.16), 46 + int(h * 0.22), m, 22)
        top = 46 + h
        b.tube(x, y, top - 4, top, r * 0.42, 0)
        b.tube(x, y, top - 5, top - 3, r * 0.42, "hs_tile3")
        for z in (0.34, 0.66)[:1 if r < 20 else 2]:          # somebody lives in the wall of it
            zz = 46 + int(h * z)
            on = np.nonzero(b.g[int(x) + b.ox, :, zz])[0]
            f = int(on[0]) - b.oy
            b.put(x - 5, x + 6, f - 2, f + 4, zz - 6, zz + 8, 0)
            b.put(x - 5, x + 6, f + 4, f + 5, zz - 6, zz + 8, "hs_lamp")
            b.put(x, x + 1, f + 3, f + 5, zz - 6, zz + 8, FRAME)
            b.put(x - 7, x + 8, f - 3, f + 3, zz - 8, zz - 6, "hs_wood")
    limb(b, [(-26, 14, 122), (-10, 6, 136), (14, 8, 134), (28, 16, 114)], 2.2, 2.2, "hs_brass")
    for i in range(30):
        b.put(-55 + i // 3, -51 + i // 3, 20 - i, 22 - i, 46 + i * 2, 47 + i * 2, "hs_wood")
    b.bar((-50, -8, 106), (-55, 20, 46), "hs_wood2", 1)
    b.lanterns((-52, -24, 66), (52, -24, 66), 9, ("hs_lamp", "hs_neon", "hs_hot"), 10)
    blown(b, 44, 47, 0.50, y1=0)
    b.cut(-8)
    return b


def s_dyers():
    """The dyers hang the week's cloth down the front: it is also the sign."""
    b = start(False, 150, 43)
    b.block(-54, 54, -32, 44, G, 100, mud(b, "hs_lime", "hs_lime2", "hs_mud3"))
    keyholes(b, -52, 52, -32, G + 8 + S, 2, 9, 15, 10)
    b.shop(-48, -8, -32, G, "hs_lamp", "hs_glow", "hs_hot", None, 21)
    b.door(4, -32, G, "hs_wood", PAINT, w=13, h=26)
    b.window(26, G + 8, -32, 18, 16, "arch", "hs_wood", True, "hs_hot")
    beams(b, -54, 54, -32, 92, 6, 7)
    cols = ((PAINT, "hs_lime", TRIM), ("hs_saf", "hs_red", "hs_lime"), ("hs_blue", "hs_tile3", "hs_lime"), ("hs_red", "hs_saf", "hs_plum"), ("hs_plum", PAINT, "hs_saf"))
    for i, (x, w, z) in enumerate(((-50, 15, 40), (-30, 12, 54), (-13, 16, 42), (8, 11, 34), (24, 14, 56), (42, 11, 44))):
        t, _r = rug(b, *cols[i % 5], (15, 12, 16, 11, 14)[i % 5])(w, 92 - z, 0, 0)
        for u in range(w):
            for q in range(92 - z):
                y = -38 - int(round(1.3 * math.sin(u * 0.55 + q * 0.06)))
                b.g[x + u + b.ox, y + b.oy, z + q] = t[u, q]
            b.put(x + u, x + u + 1, -39, -38, z - 3, z, "hs_lime" if u % 2 else 0)
        b.put(x - 1, x + w + 1, -40, -37, 91, 94, "hs_wood")
    b.flat(-54, 54, -32, 44, 100, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99), "hs_mud", 5, "hs_mud3")
    for i, (x, y, c) in enumerate(((-38, -12, "hs_red"), (-14, -14, "hs_saf"), (10, -12, "hs_blue"), (-26, 10, PAINT), (-2, 10, "hs_tile3"), (22, 9, "hs_plum"))):        # vats
        b.tube(x, y, 100, 108, 10, "hs_mud2")
        b.tube(x, y, 106, 109, 10, "hs_mud3")
        b.tube(x, y, 105, 110, 8, 0)
        b.tube(x, y, 104, 106, 8, c)
        b.put(x - 3, x + 2, y - 2, y - 1, 106, 107, "hs_bone")
    for y, k in ((26, 0), (36, 2)):
        for x in (-50, 48):
            b.put(x, x + 2, y, y + 2, 100, 136, "hs_wood")
        b.put(-50, 50, y, y + 1, 134, 135, "hs_dark")
        x = -46
        while x < 40:
            w = b.r.randint(12, 18)
            c = ("hs_red", "hs_saf", "hs_blue", PAINT, "hs_tile3", "hs_plum", "hs_lime")[(k + x // 9) % 7]
            for u in range(min(w, 46 - x)):
                q = y + int(round(math.sin((x + u) * 0.4)))
                b.put(x + u, x + u + 1, q, q + 1, 108 + k, 134, c)
            x += w + 2
    b.hut(44, 0, 100, mud(b), "hs_mud4", "hs_lamp", 16, 16, 22)
    blown(b, 98, 101, 0.62, x0=30)
    b.cut(-26)
    return b


# --------------------------------------------------------------------- low

def sl_beehives():
    """Beehive houses: cool below, hot air out of the top."""
    b = start(True, 92, 53)
    for x, y, r, h, k in ((-36, 6, 21, 66, 0), (6, 13, 19, 76, 1), (41, 4, 16, 56, 2), (-10, -13, 13, 40, 1), (22, -14, 12, 36, 0)):
        c = (("hs_mud", "hs_mud2", "hs_mud3"), ("hs_mud3", "hs_mud", "hs_lime2"), ("hs_lime", "hs_lime2", "hs_bone"))[k]
        grow(b, x, y, G, h, lambda t, r=r: r * max(1 - t ** 1.7, 0) ** 0.62 + 1.6, mud(b, *c, 8), wob=0.012, core="hs_mud4")
        for i in range(5):                                   # stones left standing out, to climb by
            for a in range(9):
                t = 0.2 + i * 0.14
                q = r * (1 - t ** 1.7) ** 0.62 + 2
                an = a * math.tau / 9 + i * 0.35
                b.put(x + math.cos(an) * q - 1, x + math.cos(an) * q + 1, y + math.sin(an) * q - 1, y + math.sin(an) * q + 1, G + h * t, G + h * t + 2, "hs_wood")
        b.tube(x, y, G + h - 3, G + h + 1, 2.4, "hs_dark")
        w, f = (6, int(y - r)) if r > 15 else (5, int(y - r))
        b.put(x - w - 2, x + w + 3, f - 3, f + 6, G, 24, c[2])
        b.put(x - w - 2, x + w + 3, f - 4, f + 6, 23, 26, PAINT if k else TRIM)
        b.put(x - w, x + w + 1, f - 4, f + 3, G, 21, 0)
        b.put(x - w, x + w + 1, f + 3, f + 4, G, 21, ("hs_lamp", "hs_hot", "hs_lamp2")[k])
        b.put(x - 1, x + w + 1, f + 1, f + 3, G, 19, ("hs_red", "hs_blue", "hs_saf")[k])
    jar(b, 52, -22, G, 5, 14, mud(b, "hs_rock3", "hs_rock", "hs_mud3"))
    jar(b, -52, -22, G, 5, 12, mud(b, "hs_rock", "hs_rock2", "hs_mud3"))
    blown(b, G - 2, G, 0.64)
    return b


def sl_souk():
    """A covered row of stalls under whatever cloth there was."""
    b = start(True, 60, 59)
    b.block(-56, 56, 8, 33, G, 34, mud(b))
    b.deck(-56, 56, 8, 33, 34, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99))
    rim(b, -56, 56, 8, 33, 34, "hs_mud3", 4, False)
    for x in range(-53, 50, 21):
        lit = b.r.choice(("hs_lamp", "hs_hot", "hs_lamp"))
        b.put(x, x + 17, 6, 12, G, 26, 0)
        b.put(x, x + 17, 12, 13, G, 26, lit)
    goods = ("hs_red", "hs_saf", "hs_tile3", "hs_plum", "leaf3", "hs_bone")
    for i, x in enumerate(range(-55, 50, 22)):
        b.put(x, x + 18, -30, -16, G, 11, "hs_wood")
        for k in range(3):                                   # heaps of spice and fruit
            b.ball(x + 3 + k * 6, -25 + (k % 2) * 3, 11, 3.2, 4, 4 + k % 2, goods[(i * 2 + k) % 6])
    cols = ((PAINT, LINEN), ("hs_red", LINEN), ("hs_saf", "hs_mud"), (TRIM, LINEN), ("hs_blue", LINEN))
    for i, x in enumerate(range(-57, 52, 23)):
        h = (32, 38, 34, 40, 33)[i]
        cloth(b, ((x, -32 + (i % 2) * 3, h - 5), (x + 22, -31, h - 4), (x, 12, h + 9), (x + 22, 12, h + 8)), cols[i], 5, 4 + i % 3)
        for q in (x, x + 21):
            b.put(q, q + 2, -32, -30, G, h - 3, "hs_wood2")
    for x in (-46, -2, 40):
        b.ball(x, -33, 20, 2.6, 2.6, 3.2, "hs_lamp")
    b.solar(18, 50, 14, 30, 34, 1)
    b.ac(-30, 22, 36)
    blown(b, 32, 35, 0.54, y0=12)
    return b


def sl_tannery():
    """Honeycomb of dye pits; the neighbours have asked twice."""
    b = start(True, 48, 61)
    b.block(-56, 56, -30, 33, G, 15, mud(b, "hs_mud", "hs_mud2", "hs_mud3"))
    b.deck(-56, 56, -30, 33, 15, mud(b, "hs_lime2", "hs_mud3", "hs_lime", 99))
    cols = ("hs_red", "hs_saf", "hs_lime", "hs_blue", "hs_plum", PAINT, "hs_mud4", "hs_tile3", "hs_glow")
    k = 0
    for j, y in enumerate((-20, -5, 10)):
        for x in range(-46 + (j % 2) * 8, 34, 16):
            c = cols[(k * 4 + j * 2) % 9] if cols[(k * 4 + j * 2) % 9] != "hs_glow" else "hs_red"
            b.tube(x, y, 14, 18, 7.6, "hs_mud3")
            b.tube(x, y, 12, 19, 5.8, 0)
            b.tube(x, y, 11, 14, 5.8, c)
            b.dot(x - 2, y - 2, 14, "hs_bone")
            k += 1
    for x, c in ((-48, "hs_red"), (-28, "hs_mud3"), (-8, PAINT), (12, "hs_saf"), (32, "hs_mud")):       # hides on frames
        b.put(x, x + 1, 24, 26, 15, 40, "hs_wood")
        b.put(x + 16, x + 17, 24, 26, 15, 40, "hs_wood")
        b.put(x, x + 17, 24, 26, 38, 40, "hs_wood")
        for u in range(2, 15):
            e = int(3 * abs(math.sin(u * 0.9)))
            b.put(x + u, x + u + 1, 24, 25, 18 + e, 37 - e // 2, c)
    b.block(36, 56, -30, 20, 15, 40, mud(b, "hs_mud3", "hs_mud", "hs_lime2"))
    b.deck(36, 56, -30, 20, 40, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99))
    b.dome(46, 2, 40, 9, 9, b.tiles("hs_tile", "hs_tile3", "hs_tile2", 5))
    rim(b, 36, 56, -30, 20, 40, "hs_mud3", 3, False)
    b.window(40, 20, -30, 11, 14, "arch", "hs_lime", True, "hs_lamp")
    for x in (-48, -28, -8, 12):
        b.window(x, G + 2, -30, 8, 7, "plain", FRAME, False, "hs_lamp2")
    return b


def sl_tents():
    """The caravan people have been leaving next week for forty years."""
    b = start(True, 70, 67)
    b.put(-57, 57, -30, 33, G - 1, G, "hs_sand2")
    X = np.arange(-59, 59)
    def tent(x0, x1, y0, y1, poles, h, a, c, seed):
        H = np.zeros((x1 - x0, y1 - y0))
        for x in range(x0, x1):
            for y in range(y0, y1):
                e = min(x - x0, x1 - x, (y - y0) * 1.3, (y1 - y) * 1.3)
                k = max(math.exp(-(math.hypot(x - p, (y - q) * 1.1) / 13.0) ** 1.15) for p, q in poles)
                H[x - x0, y - y0] = (10 + (h - 12) * k) * min(1, 0.45 + e / 12.0)
        def tex(w, d, u0=0, v0=0):
            U = np.arange(w)[:, None] * np.ones((1, d), int)
            t = np.where((U // 5) % 4 == 0, b.m(c), b.m(a))
            t = np.where((U // 5) % 8 == 6, b.m("hs_lime"), t)
            return t.astype(np.uint8), np.zeros((w, d), np.int8)
        b.field(x0, x1, y0, y1, G, H, tex)
        for p, q in poles:
            b.put(p, p + 2, q, q + 2, G + h - 6, G + h + 6, "hs_wood")
            b.put(p + 2, p + 8, q, q + 1, G + h + 2, G + h + 6, PAINT)
        m = (x0 + x1) // 2
        b.put(m - 9, m + 9, y0 - 2, y0 + 10, G, G + 12, 0)
        b.put(m - 9, m + 9, y0 + 10, y0 + 11, G, G + 13, "hs_lamp")
        b.put(m - 9, m + 9, y0 - 6, y0 + 10, G, G + 1, "hs_red")
        for u in range(-8, 9, 4):
            b.put(m + u, m + u + 2, y0 - 6, y0 + 9, G, G + 1, "hs_saf")
        for x in (x0, x1 - 1):
            for y in (y0, y1 - 1):
                b.bar((x, y, G + 4), (x + (-5 if x == x0 else 5), y + (-4 if y == y0 else 3), G), "hs_bone", 1)
    tent(-54, 4, -14, 32, ((-40, 8), (-12, 12)), 44, "hs_wood2", PAINT, 1)
    tent(12, 54, -2, 32, ((33, 14),), 48, TRIM, "hs_saf", 2)
    b.tube(22, -20, G, 6, 6, "hs_iron2")                       # the fire
    b.tube(22, -20, 5, 7, 4, "hs_glow")
    b.ball(22, -20, 9, 2, 2, 4, "hs_hot")
    for x, y, c in ((10, -22, "hs_red"), (34, -22, "hs_blue"), (24, -29, "hs_saf")):
        b.ball(x, y, 5, 5, 3.5, 3, c)
    b.lanterns((-50, -20, 34), (52, -10, 34), 8, ("hs_lamp", "hs_glow"), 9)
    for x, y in ((-51, -20), (51, -10)):
        b.put(x, x + 2, y, y + 2, G, 36, "hs_wood")
    return b


def sl_garden():
    """A wall all round, and everything worth seeing inside it."""
    b = start(True, 70, 71)
    b.block(-56, 56, -28, 33, G, 30, lime(b))
    b.deck(-56, 56, -28, 33, 30, mud(b, "hs_mud3", "hs_mud", "hs_lime2", 99))
    rim(b, -56, 56, -28, 33, 30, "hs_lime", 4)
    b.put(-36, 36, -12, 26, 30, 33, "hs_tile")
    b.put(-34, 34, -10, 24, 5, 40, 0)                         # the court
    b.deck(-34, 34, -10, 24, 6, b.tiles("hs_tile", "hs_lime", "hs_tile2", 6, True))
    b.wall(-34, 34, 24, 6, 30, lime(b))
    for x in range(-31, 28, 12):                              # arches along the far side
        b.window(x, 7, 24, 9, 19, "arch", "hs_tile", False, "hs_lamp" if x % 8 else "hs_hot")
    b.put(-24, 24, 2, 12, 5, 8, "hs_lime")
    b.put(-22, 22, 4, 10, 6, 8, "hs_tile3")
    b.put(-22, 22, 4, 10, 7, 9, 0)
    for x in (-27, 27):
        for y in (-2, 16):
            b.tree(x, y, 6, 7, 18, ("leaf1", "leaf2", "leaf3"))
    for x, y in ((-14, -4), (14, -4), (0, 18)):
        b.ball(x, y, 9, 4, 3, 4, b.r.choice(("leaf2", "leaf3")))
        b.ball(x + 2, y - 1, 12, 1.5, 1.5, 1.5, "oru_orchid")
    b.door(-6, -28, G, "hs_tile", PAINT, w=13, h=24)
    frieze(b, -56, 56, -28, 23, 6, PAINT, "hs_lime", 2)
    keyholes(b, -54, -12, -28, G + 5, 1, 7, 12, 10)
    keyholes(b, 12, 54, -28, G + 5, 1, 7, 12, 10)
    b.dome(-45, 10, 30, 9, 14, b.tiles("hs_tile", "hs_tile3", "hs_tile2", 5))
    b.dome(45, 10, 30, 9, 14, b.tiles("hs_tile", "hs_tile3", "hs_tile2", 5))
    b.cut(-8)
    return b


def sl_buggies():
    """Dune buggies, fixed under a dune."""
    b = start(True, 58, 73)
    n = b.noise(118, 70, 15) * 0.8 + b.noise(118, 70, 4) * 0.2
    for x in range(-57, 57):
        for y in range(-12, 34):
            e = min(57 - abs(x), 34 - y, y + 24) / 16.0
            h = G + int((28 + 14 * n[x + b.ox, y + b.oy]) * min(1, max(e, 0)) ** 0.7)
            rip = (y + int(4 * math.sin(x * 0.12)) + int(n[x + b.ox, y + b.oy] * 9)) % 7 == 0
            b.put(x, x + 1, y, y + 1, G, h, "hs_sand2" if rip else "hs_sand")
    for x, c in ((-52, PAINT), (-15, "hs_mud3"), (22, TRIM)):              # doorways
        b.put(x, x + 32, -18, 10, G, 32, "hs_mud2")
        b.barrel(x - 1, x + 33, -19, 12, 26, 13, mud(b), "y", None)
        b.put(x + 3, x + 29, -20, 2, G, 27, 0)
        b.put(x + 3, x + 29, 2, 3, G, 27, "hs_lamp")
        b.put(x, x + 32, -21, -18, 28, 34, c)
        for u in range(4, 28, 6):
            b.glyph(x + u, -22, 29, 4, 4, "hs_hot")
        b.put(x + 6, x + 10, 1, 2, 8, 20, "hs_wood")
        b.put(x + 14, x + 26, 1, 2, 14, 16, "hs_iron")
    for x, y, c in ((-36, -16, "hs_red"), (38, -14, "hs_saf")):             # and the buggies
        for u in (-9, 9):
            for v in (-6, 8):
                b.ball(x + u, y + v, 8, 3, 4.5, 5, "hs_dark")
                b.ball(x + u * 1.25, y + v, 8, 1.4, 2, 2.4, "hs_iron")
        b.put(x - 6, x + 7, y - 9, y + 10, 8, 13, c)
        b.put(x - 5, x + 6, y - 2, y + 5, 13, 15, "hs_dark")
        for u in (-6, 6):
            b.bar((x + u, y - 4, 13), (x + u, y, 22), "hs_iron", 1)
            b.bar((x + u, y, 22), (x + u, y + 9, 13), "hs_iron", 1)
        b.put(x - 6, x + 7, y, y + 1, 21, 23, "hs_iron")
        b.put(x - 5, x - 2, y - 10, y - 9, 10, 12, "hs_hot")
        b.put(x + 3, x + 6, y - 10, y - 9, 10, 12, "hs_hot")
    b.tube(0, 22, 26, 52, 3, "hs_iron")
    b.tube(0, 22, 50, 53, 5, "hs_iron2")
    b.mast(44, 20, 30, 18)
    return b


def sl_bakery():
    """The bakery: bread cools on the roof, under guard."""
    b = start(True, 78, 79)
    b.block(-56, 56, -26, 33, G, 34, mud(b, "hs_mud3", "hs_mud", "hs_lime2"))
    b.shop(-30, 14, -26, G, "hs_hot", "hs_glow", "hs_hot", "hs_red", 20)
    b.door(24, -26, G, "hs_lime", PAINT)
    b.window(-50, 12, -26, 11, 15, "arch", "hs_lime", True, "hs_lamp")
    b.deck(-56, 56, -26, 33, 34, mud(b, "hs_lime2", "hs_mud3", "hs_lime", 99))
    rim(b, -56, 56, -26, 33, 34, "hs_mud", 4)
    for x, y, r, h in ((-38, 14, 15, 26), (2, 18, 13, 22), (38, 16, 14, 24)):               # ovens
        b.dome(x, y, 34, r, h, b.brick("hs_rock3", "hs_mud2", "hs_mud3", "hs_mud4", 8, 5))
        b.put(x - 5, x + 6, y - r - 2, y - r + 7, 34, 45, "hs_mud4")
        b.put(x - 4, x + 5, y - r - 3, y - r + 6, 34, 44, 0)
        b.put(x - 4, x + 5, y - r + 6, y - r + 7, 34, 44, "hs_glow")
        b.put(x - 2, x + 3, y - r + 5, y - r + 6, 34, 38, "hs_hot")
        b.tube(x + 3, y + 4, 34 + h - 6, 34 + h + 12, 3, "hs_mud2")
        b.tube(x + 3, y + 4, 34 + h + 10, 34 + h + 13, 1.8, "hs_dark")
    for x0 in (-24, 12):                                      # trays of loaves
        b.put(x0, x0 + 24, -20, -6, 38, 40, "hs_wood")
        for i in range(4):
            for j in range(2):
                b.ball(x0 + 3 + i * 6, -17 + j * 7, 41, 2.4, 2.8, 2.4, "hs_saf" if (i + j) % 3 else "hs_mud2")
    b.put(-48, -44, -18, -14, 34, 44, "hs_blue")               # the guard, asleep on a stool
    b.ball(-46, -16, 47, 3, 3, 3, "hs_mud4")
    b.put(-51, -41, -21, -11, 49, 50, "hs_lime")
    return b


def sl_bones():
    """Something died here before there was a city. It makes a good roof."""
    b = start(True, 74, 83)
    b.block(-46, 48, -12, 28, G, 18, mud(b))
    H = np.zeros((96, 44))
    for i in range(96):
        for j in range(44):
            H[i, j] = 34 * max(1 - ((j - 22) / 22.0) ** 2, 0) ** 0.5 * (0.72 + 0.28 * math.sin((i + 6) / 108.0 * math.pi)) - 2.2 * abs(math.sin(i * math.pi / 13.0)) * (j % 44 > 2)
    b.field(-47, 49, -15, 29, 16, H, rug(b, PAINT, TRIM, "hs_saf", 16))
    for i in range(8):                                        # ribs over a roof of rugs
        x = -44 + i * 13
        k = 0.78 + 0.22 * math.sin((i + 0.7) / 8.0 * math.pi)
        limb(b, [(x, -27 * k, G), (x - 1, -22 * k, 30 * k), (x, -8, 50 * k), (x, 7, 56 * k)], 1.7, 2.7, "hs_bone")
        limb(b, [(x, 33 * k, G), (x - 1, 30 * k, 30 * k), (x, 20, 50 * k), (x, 7, 56 * k)], 1.7, 2.7, "hs_bone")
        b.ball(x, 7, 56 * k, 4.5, 4, 4.5, "hs_lime")
        b.put(x - 1, x + 2, 5, 10, 57 * k, 57 * k + 6, "hs_lime")
    b.ball(-52, 4, 14, 6, 13, 12, "hs_bone")
    for x, lit in ((-34, "hs_lamp"), (-8, "hs_hot"), (18, "hs_lamp"), (31, "hs_lamp")):
        b.put(x, x + 9, -18, -9, G, 18, 0)
        b.put(x, x + 9, -10, -9, G, 18, lit)
        b.put(x - 1, x + 10, -19, -14, 18, 20, "hs_wood")
    b.lanterns((-46, -25, 26), (48, -25, 26), 5, ("hs_lamp", "hs_glow"), 8)
    blown(b, G - 2, G, 0.60)
    return b


def sl_sundial():
    """An observatory of stone: the ramp's shadow has been right for nine hundred years."""
    b = start(True, 78, 89)
    b.block(-56, 56, -29, 33, G, 12, rock(b))
    b.deck(-56, 56, -29, 33, 12, b.flags("hs_lime2", "hs_mud3", "hs_mud2", 11))
    for i in range(62):                                       # the great ramp, a stair up its back
        x = -22 + i
        h = 12 + int(i * 0.98)
        b.put(x, x + 1, -2, 10, 12, h, "hs_rock3")
        b.put(x, x + 1, -3, 0, h - 1, h + 3, "hs_lime")
        b.put(x, x + 1, 8, 11, h - 1, h + 3, "hs_lime")
        b.put(x, x + 1, 0, 8, h - 1 - i % 3, h - i % 3, "hs_rock2" if i % 3 else "hs_mud3")
    for x in (-8, 4, 16, 28):
        h = 12 + int((x + 22) * 0.98) - 9
        for u in range(9):
            q = h - int(abs(u - 4) ** 1.7)
            if q > 14:
                b.put(x + u, x + u + 1, -4, 2, 12, q, 0)
                b.put(x + u, x + u + 1, 2, 3, 12, q, "hs_lamp2" if x % 8 else "hs_lamp")
    for side in (-1, 1):                                      # the scales it falls on
        for a in range(0, 90):
            t = math.radians(a)
            x = 4 + math.cos(t * 1.9 + 0.05) * 34
            z = 14 + (1 - math.sin(t * 1.9 + 0.05)) * 30
            y = -14 if side < 0 else 20
            b.put(x - 2, x + 2, y - 5, y + 5, 12, max(z, 13), "hs_mud3")
            b.put(x - 2, x + 2, y - 5, y + 5, max(z, 13) - 1, max(z, 13), "hs_blue" if (a // 6) % 2 else "hs_lime")
    b.dome(-41, 14, 12, 13, 26, b.scales(PAINT, PAINT, TRIM, 7, "hs_brass"), 8, "hs_brass")
    b.put(-46, -36, -4, 4, 12, 26, 0)
    b.put(-46, -36, 4, 5, 12, 26, "hs_lamp")
    for i in range(60):                                       # a ring to look at stars through
        a = i * math.tau / 60
        b.put(48 + math.cos(a) * 7, 50 + math.cos(a) * 7, -16, -14, 24 + math.sin(a) * 9, 26 + math.sin(a) * 9, "hs_brass")
    b.put(48, 50, -16, -14, 12, 16, "hs_brass")
    return b


def sl_stepwell():
    """Steps down to the oldest water in the city."""
    b = start(True, 64, 97)
    b.block(-56, 56, -30, 33, G, 40, mud(b, "hs_rock3", "hs_rock", "hs_mud3"))
    keyholes(b, -54, -10, -30, G + 10, 1, 9, 15, 8, frame="hs_lime")
    keyholes(b, 12, 54, -30, G + 10, 1, 9, 15, 8, frame="hs_lime")
    b.door(-6, -30, G, "hs_lime", PAINT, w=13, h=25)
    b.deck(-56, 56, -30, 33, 40, b.flags("hs_mud3", "hs_lime2", "hs_mud2", 10))
    for k in range(9):                                        # the steps, in zigzags
        x, y0, y1, z = 44 - k * 4, -22 + int(k * 2.9), 27 - int(k * 1.6), 40 - k * 2
        b.put(-x, x, y0, y1, z - 2, z, 0)
        b.put(-x, x, y0, y1, z - 3, z - 2, "hs_mud3" if k % 2 else "hs_lime2")
        for u in range(-x, x):
            if ((u + 200) // 4 + k) % 2 and k < 8:
                b.put(u, u + 1, y1 - 2, y1, z - 2, z, "hs_rock")
    b.put(-10, 10, 2, 13, 18, 22, "hs_tile3")
    for x in (-46, 42):
        for y in (-24, 24):
            b.put(x, x + 4, y, y + 4, 40, 54, "hs_lime")
    b.hip(-52, -36, 16, 33, 54, 8, b.tiles(PAINT, "hs_lime", TRIM, 5), 0, "hs_brass")
    b.hip(36, 52, 16, 33, 54, 8, b.tiles(PAINT, "hs_lime", TRIM, 5), 0, "hs_brass")
    b.lanterns((-44, 25, 54), (44, 25, 54), 9, ("hs_lamp", "hs_neon", "hs_hot"), 9)
    rim(b, -56, 56, -30, 33, 40, "hs_mud3", 3, False)
    b.cut(-20)
    return b


HOUSES = (("windtower", s_windtower), ("mudtowers", s_mudtowers), ("mound", s_mound), ("hull", s_hull), ("terraces", s_terraces), ("domes", s_domes), ("sunflower", s_sunflower),
    ("cliff", s_cliff), ("waterjars", s_waterjars), ("dyers", s_dyers),
    ("low_beehives", sl_beehives), ("low_souk", sl_souk), ("low_tannery", sl_tannery), ("low_tents", sl_tents), ("low_garden", sl_garden), ("low_buggies", sl_buggies),
    ("low_bakery", sl_bakery), ("low_bones", sl_bones), ("low_sundial", sl_sundial), ("low_stepwell", sl_stepwell))
