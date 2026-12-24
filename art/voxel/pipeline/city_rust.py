"""Galaxy at Large: the houses of the furnace cities (Anvilgate, Smeltgate,
Ashport, Shaftside), for city_houses.py: brick, riveted iron and fire, made
out of whatever the works had left over. Colours: voxlib.py book "h_rust".
"""
import math

import numpy as np

from buildkit import PAINT, STOREY as S, TRIM, Build
from city_hive import grow, limb

G = 3
LIT = ("hr_lamp", "hr_lamp", "hr_lamp2", "hr_hot", "hr_cold")
FRAME = "hr_cream2"


def start(low, high, seed):
    b = Build(118, 70 if low else 94, high, "h_rust", seed)
    b.put(-58, 58, -(33 if low else 45), 34 if low else 46, 0, G, "hr_stone3")
    return b


def red(b, bw=9):
    return b.brick("hr_brick", "hr_brick2", "hr_brick3", "hr_mortar", bw, 4)


def iron(b, a="hr_iron", c="hr_iron2"):
    """Riveted plate."""
    f0 = b.panels(a, c, "hr_soot", 22, 16, "hr_rust")

    def f(w, h, u0=0, v0=0):
        m, r = f0(w, h, u0, v0)
        U, W = np.meshgrid(np.arange(w) + u0, np.arange(h) + v0, indexing="ij")
        on = (W % 16 == 3) & (U % 5 == 2)
        m[on], r[on] = b.m("hr_bolt"), 1
        return m, r
    return f


def tin(b, *c):
    return b.sheets(c or ("hr_rust", "hr_rust2", "hr_iron3", "hr_rust3"), p=5, sw=18, sh=24)


def stack(b, x, y, z0, z1, r=6, band=PAINT, tex=None):
    """A chimney: brick, a painted band and a glow down its throat."""
    grow(b, x, y, z0, z1 - z0, lambda t: r * (1.18 - 0.3 * t), tex or red(b, 6), core="hr_soot2")
    b.tube(x, y, z1 - 12, z1 - 7, r * 0.98 + 1, band)
    b.tube(x, y, z1 - 2, z1 + 2, r * 0.92 + 1.6, "hr_stone")
    b.tube(x, y, z1 - 7, z1 + 3, r * 0.6, 0)
    b.tube(x, y, z1 - 8, z1 - 6, r * 0.6, "hr_ember")


def lattice(b, a, c, w, mat, n=8, t=2):
    """A flat girder from a to c, w wide across x, crossed."""
    A, C = np.array(a, float), np.array(c, float)
    o = np.array((w / 2.0, 0, 0))
    for q in (-1, 1):
        b.bar(A + q * o, C + q * o, mat, t)
    for i in range(n):
        p, k = A + (C - A) * i / n, A + (C - A) * (i + 1) / n
        b.bar(p - o * (1 if i % 2 else -1), k + o * (1 if i % 2 else -1), mat, 1)
        b.bar(p - o, p + o, mat, 1)


def wheel(b, x, y, z, r, mat, hub="hr_ochre"):
    """An upright wheel seen from the front."""
    for i in range(int(r * 7)):
        a = i * math.tau / int(r * 7)
        b.put(x + math.cos(a) * r - 1, x + math.cos(a) * r + 1, y, y + 3, z + math.sin(a) * r * 1.15 - 1, z + math.sin(a) * r * 1.15 + 1, mat)
    for i in range(6):
        a = i * math.pi / 6
        b.bar((x - math.cos(a) * r, y + 1, z - math.sin(a) * r * 1.15), (x + math.cos(a) * r, y + 1, z + math.sin(a) * r * 1.15), mat, 1)
    b.put(x - 2, x + 3, y - 1, y + 4, z - 2, z + 3, hub)


def heap(b, x, y, z, rx, ry, h, a, c, lit=None):
    """A heap of loose stuff."""
    n = b.noise(b.sx, b.sy, 3)
    for i in range(int(x - rx), int(x + rx + 1)):
        for j in range(int(y - ry), int(y + ry + 1)):
            d = math.hypot((i - x) / rx, (j - y) / ry)
            if d < 1:
                k = n[(i + b.ox) % b.sx, (j + b.oy) % b.sy]
                t = int(h * (1 - d) ** 0.8 + k * 4)
                b.put(i, i + 1, j, j + 1, z, z + t, lit if lit and k > 0.72 else (a if k > 0.45 else c))


# -------------------------------------------------------------------- tall

def r_furnace():
    """Rooms round a blast furnace, its tap running past the front door."""
    b = start(False, 178, 3)
    b.block(-55, 55, -14, 44, G, 46, red(b))
    b.flat(-56, 56, -15, 45, 46, b.flags("hr_stone2", "hr_stone3", "hr_soot"), "hr_brick2", 4, "hr_stone")
    b.windows(20, 54, -14, G, 1, "arch", 11, 22, 8, 8, S, FRAME, LIT, 0.8, False)
    b.door(24, -14, G, "hr_stone", PAINT)
    prof = lambda t: 26 * (1.0 - 0.30 * abs(t - 0.28) ** 0.9 * (1 if t > 0.28 else 0.7) * 1.6)
    grow(b, -20, 6, G, 142, prof, iron(b, PAINT, TRIM), core="hr_soot2")
    for z in (52, 84, 116):                                 # walkways round it
        q = prof((z - G) / 142.0)
        b.tube(-20, 6, z, z + 2, q + 6, "hr_iron2")
        for i in range(24):
            a = i * math.tau / 24
            b.put(-20 + math.cos(a) * (q + 5), -19 + math.cos(a) * (q + 5), 6 + math.sin(a) * (q + 5), 7 + math.sin(a) * (q + 5), z + 2, z + 9, "hazard")
        for i in range(60):
            a = i * math.tau / 60
            b.dot(-20 + math.cos(a) * (q + 5), 6 + math.sin(a) * (q + 5), z + 9, "hazard")
    b.tube(-20, 6, 141, 150, 14, "hr_iron", 9)
    b.tube(-20, 6, 146, 152, 7, 0)
    b.tube(-20, 6, 144, 147, 7, "hr_glow")
    limb(b, [(-14, 14, 140), (6, 18, 166), (28, 20, 158), (36, 20, 110), (36, 20, 50)], 6, 6, "hr_rust", "hr_iron2")
    b.block(-38, -4, -30, -10, G, 34, red(b))               # the cast house, fire in the door
    b.gable(-40, -2, -32, -8, 34, 12, tin(b), "x", "hr_iron3")
    b.put(-31, -11, -32, -28, G, 26, 0)
    b.put(-31, -11, -28, -27, G, 26, "hr_ember")
    b.put(-26, -16, -28, -27, G, 20, "hr_hot")
    b.put(-25, -17, -44, -28, G, G + 1, "hr_glow")
    b.put(-23, -19, -44, -28, G, G + 2, "hr_hot")
    b.put(-28, -25, -44, -28, G, G + 4, "hr_stone2")
    b.put(-17, -14, -44, -28, G, G + 4, "hr_stone2")
    b.fan(48, 34, 46, 7)
    b.tank(48, 2, 46, 8, 16, "hr_verdi", "hr_verdi2", "hr_verdi2")
    b.cut(-15)
    return b


def r_coolers():
    """Two cooling towers, flats in the wall of the one that was shut down."""
    b = start(False, 160, 7)
    b.block(-55, 55, -40, 44, G, 32, red(b, 11))
    b.shop(-50, -14, -41, G, "hr_lamp", "hr_glow", "hr_hot", None, 18)
    b.roller(-4, 18, -40, G, 24, PAINT, up=0.4)
    b.windows(24, 54, -40, G, 1, "arch", 11, 20, 8, 5, S, FRAME, LIT, 0.8, False)
    b.flat(-56, 56, -41, 45, 32, b.felt("hr_soot", "hr_slate2", "hr_stone3"), "hr_brick2", 4, "hr_stone")
    for i, (x, y, r, h, c) in enumerate(((-27, 8, 29, 146, ("hr_cream", "hr_cream2")), (31, 16, 24, 112, (PAINT, TRIM)))):
        t = b.ribs(*c, 7, "hr_stone3")
        grow(b, x, y, 32, h - 32, lambda t, r=r: r * (0.66 + 0.95 * (t - 0.68) ** 2 * (0.78 if t < 0.68 else 1.7)), t, core="hr_soot2")
        q = r * (0.66 + 0.95 * 0.1024 * 1.7)
        b.tube(x, y, h - 4, h, q + 2, "hr_stone")
        for z in range(h - 20, h + 2):
            k = min((z - 32) / (h - 32.0), 1)
            b.tube(x, y, z, z + 1, r * (0.66 + 0.95 * (k - 0.68) ** 2 * 1.7) - 3, 0)
        b.tube(x, y, h - 21, h - 19, r * 0.66 - 1.5, "hr_glow" if i else "hr_soot2")
    # the flats
    for z in range(48, 110, 26):
        for x in (-42, -30, -18):
            col = b.g[x + b.ox + 5, :, z + 8]
            y = int(np.nonzero(col)[0][0]) - b.oy + 1 if col.any() else None
            if y is not None:
                lit = b.r.choice(LIT) if b.r.random() < 0.75 else "glass"
                b.put(x - 1, x + 11, y - 3, y + 4, z - 1, z + 19, FRAME)
                b.put(x, x + 10, y - 4, y + 1, z, z + 18, 0)
                b.put(x, x + 10, y + 1, y + 2, z, z + 18, lit)
                b.put(x + 5, x + 6, y, y + 1, z, z + 18, FRAME)
                b.put(x - 2, x + 12, y - 7, y - 2, z - 3, z - 1, "hr_iron2")
                b.planter(x, x + 10, y - 3, z - 1) if b.r.random() < 0.5 else None
    b.tree(48, -28, 32, 6, 9)
    b.seats(10, -28, 32)
    b.washing(-10, 20, -20, 32, 19)
    b.cut(-22)
    return b


def r_headframe():
    """A winding house: the wheels still turn over the shaft."""
    b = start(False, 172, 11)
    b.block(-54, 54, -36, 44, G, 62, red(b))
    b.windows(-52, -14, -36, G, 1, "arch", 12, 24, 8, 6, S, FRAME, LIT, 0.8, True)
    b.windows(16, 52, -36, G, 1, "arch", 12, 24, 8, 6, S, FRAME, LIT, 0.8, True)
    b.windows(-52, 52, -36, G + S - 2, 1, "arch", 11, 17, 8, 6, S, FRAME, LIT, 0.6, True)
    b.put(-54, 54, -38, -36, 32, 34, "hr_stone")
    b.roller(-12, 13, -37, G, 27, PAINT, up=0.55)
    b.board(-18, 19, -37, 34, 46, "hr_glow", "hr_hot")
    b.gable(-57, 57, -40, 4, 62, 20, b.lap("hr_slate", "hr_slate2", "hr_soot", 5), "x", "hr_cream2")
    b.flat(-55, 55, 4, 45, 62, b.felt("hr_soot", "hr_slate2", "hr_stone3"), "hr_brick2", 5, "hr_stone")
    for x in (-20, 20):                                     # the frame straddles the roof
        lattice(b, (x, 10, 62), (x * 0.42, 24, 150), 8, PAINT, 9)
        lattice(b, (x, 42, 62), (x * 0.42, 28, 150), 8, TRIM, 9)
    for z, w in ((88, 17), (116, 12)):
        b.put(-w, w + 1, 14 + z // 14, 17 + z // 14, z, z + 3, PAINT)
    b.put(-17, 18, 18, 36, 148, 152, "hr_iron2")
    for x in (-9, 9):
        wheel(b, x, 20, 160, 9, "hr_iron3")
    b.put(-18, 19, 18, 20, 152, 157, "hazard")
    for x in (-9, 9):
        b.bar((x, 22, 152), (x * 1.0, 22, 66), "dark", 1)
    b.put(-6, 7, 16, 28, 66, 82, "hr_ochre")                 # the cage
    b.put(-4, 5, 15, 16, 69, 80, "hr_lamp")
    stack(b, 44, 30, 62, 128, 7)
    b.cut(4)
    return b


def r_foundry():
    """A foundry hall: a glazed lantern along the ridge, fire in every arch."""
    b = start(False, 126, 17)
    b.block(-55, 55, -38, 44, G, 58, red(b))
    for i in range(5):
        x = -50 + i * 21
        b.window(x, G + 5, -38, 15, 38, "arch", "hr_stone", False, ("hr_glow", "hr_hot", "hr_glow", "hr_ember", "hr_glow")[i] if i != 2 else "hr_hot")
        b.put(x - 5, x - 2, -41, -37, G, 60, "hr_stone2")
    b.put(52, 55, -41, -37, G, 60, "hr_stone2")
    b.put(-56, 56, -41, -37, 55, 59, "hr_stone")
    b.gable(-58, 58, -42, 46, 59, 34, b.lap(PAINT, PAINT, TRIM, 6), "x", "hr_iron3")
    b.put(-46, 46, -8, 12, 80, 100, "hr_iron2")              # the lantern
    for i in range(-45, 45, 9):
        b.put(i, i + 7, -9, -7, 83, 97, b.r.choice(("hr_hot", "hr_glow", "hr_lamp", "hr_glow")))
    b.gable(-49, 49, -11, 15, 99, 10, tin(b, "hr_iron3", "hr_iron", "hr_slate"), "x", "hr_cream2")
    for x in (-40, 40):
        b.tube(x, -26, 64, 92, 4, "hr_iron")
        b.tube(x, -26, 90, 94, 6, "hr_iron3")
        b.tube(x, -26, 92, 95, 3, "hr_ember")
    b.cut(-9)
    return b


def r_skips():
    """The council hall at Shaftside: old ore skips, stacked and wired up."""
    b = start(False, 150, 23)
    cols = (PAINT, "hr_ochre", "hr_verdi", "hr_rust", TRIM, "hr_slate", "hr_copper")
    rows = ((-40, 0, 32, (0, 1, 2)), (-28, 32, 30, (3, 4, 5)), (-14, 62, 30, (6, 0)), (0, 92, 28, (1,)))
    for n, (y, z, h, c) in enumerate(rows):
        w = 36
        x = -len(c) * w // 2 - 1
        for i, k in enumerate(c):
            x0 = x + i * w + b.r.randint(0, 2)
            for q in range(h):                              # a tub: wider at its lip
                e = int(5 - 5 * q / h)
                b.put(x0 + e, x0 + w - 1 - e, y + e, 44, G + z + q, G + z + q + 1, "hr_soot2" if q > 3 else cols[k])
                b.put(x0 + e, x0 + w - 1 - e, y + e, y + e + 2, G + z + q, G + z + q + 1, cols[k])
                for u in (8, 18, 28):
                    if u > e:
                        b.put(x0 + u, x0 + u + 2, y + e - 1, y + e + 1, G + z + q, G + z + q + 1, "hr_iron2")
            b.put(x0 - 1, x0 + w, y - 1, y + 3, G + z + h - 4, G + z + h - 1, "hr_iron3")
            for u in range(3, w - 3, 6):
                b.dot(x0 + u, y - 2, G + z + h - 3, "hr_bolt")
            lit = b.r.choice(LIT)
            if z:
                b.put(x0 + 10, x0 + 18, y - 1, y + 4, G + z + 9, G + z + 23, 0)
                b.put(x0 + 10, x0 + 18, y + 4, y + 5, G + z + 9, G + z + 23, lit)
                b.put(x0 + 20, x0 + 28, y - 1, y + 4, G + z + 9, G + z + 23, 0)
                b.put(x0 + 20, x0 + 28, y + 4, y + 5, G + z + 9, G + z + 23, b.r.choice(LIT))
                b.put(x0 + 8, x0 + 30, y - 2, y + 1, G + z + 6, G + z + 8, FRAME)
        nxt = rows[n + 1] if n < 3 else None
        b.deck(x, x + len(c) * w, y + 2, 44, G + z + h, b.lap("wood_warm", "wood_warm2", "bark", 6))
        b.put(x, x + len(c) * w, y - 1, y + 1, G + z + h - 1, G + z + h + 1, "hr_iron3")
    b.door(-7, -39, G, "hr_iron3", TRIM, w=14, h=25)
    b.put(-9, 9, -43, -38, G + 27, G + 29, "hazard")
    b.window(-44, G + 9, -38, 14, 14, "grid", FRAME, True, "hr_lamp")
    b.window(30, G + 9, -38, 14, 14, "grid", FRAME, True, "hr_lamp")
    b.tree(40, -4, G + 60, 6, 10)
    b.seats(-42, 0, G + 60)
    b.parasol(-30, 6, G + 60, PAINT, 9)
    b.put(-1, 1, 24, 26, G + 118, G + 146, "steel2")         # their flag
    for i in range(18):
        k = int(2 * math.sin(i * 0.6))
        b.put(1 + i, 2 + i, 24 + k, 25 + k, G + 130, G + 144, PAINT if i % 9 < 6 else "hr_cream")
    b.cut(-16)
    b.cut(-2)
    return b


def r_gasholder():
    """Flats round the inside of an old gasholder, its cage still standing."""
    b = start(False, 128, 29)
    b.tube(0, 2, G, 22, 47, "hr_stone3")
    grow(b, 0, 2, G, 18, lambda t: 46, red(b), core="hr_soot2")
    grow(b, 0, 2, 20, 62, lambda t: 40, iron(b, PAINT, TRIM), core="hr_soot2")
    X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
    d = np.hypot(X + 0.5, Y - 1.5)
    a = np.arctan2(Y - 1.5, X + 0.5) / math.tau
    for k in range(9):                                      # a shallow crown, seamed like an orange
        on = d < 40 * math.sqrt(1 - (k / 11.0) ** 2)
        b.g[:, :, 82 + k][on] = b.m("hr_iron3")
        b.g[:, :, 82 + k][on & (((a * 20) % 1) < 0.09)] = b.m("hr_iron")
        b.g[:, :, 82 + k][on & (np.abs(d - 22) < 1)] = b.m("hr_iron")
    b.tube(0, 2, 88, 96, 8, "hr_glow", 6)
    b.tube(0, 2, 95, 98, 9, "hr_rust")
    for z in (28, 55):
        for i in range(-3, 4):
            q = i * 0.33
            x, y = math.sin(q) * 40, 2 - math.cos(q) * 40
            c = b.r.choice(LIT) if b.r.random() < 0.75 else "glass"
            b.put(x - 5, x + 5, y - 1, y + 4, z - 1, z + 18, FRAME)
            b.put(x - 4, x + 4, y - 2, y + 1, z, z + 17, 0)
            b.put(x - 4, x + 4, y + 1, y + 2, z, z + 17, c)
        for i in range(120):
            q = i * math.tau / 120
            x, y = math.cos(q) * 44, 2 + math.sin(q) * 44
            b.put(x - 1, x + 1, y - 1, y + 1, z - 4, z - 2, "hr_iron2")
            if i % 4 == 0:
                b.put(x, x + 1, y, y + 1, z - 2, z + 5, "hazard")
            b.dot(x, y, z + 5, "hazard")
    for i in range(14):                                     # the cage
        q = (i + 0.5) * math.tau / 14
        x, y = math.cos(q) * 47, 2 + math.sin(q) * 42.5
        b.put(x - 1, x + 2, y - 1, y + 2, G, 112, "hr_iron2")
        b.put(x - 2, x + 3, y - 2, y + 3, 110, 116, "hr_ochre")
    for z in (72, 110):
        for i in range(200):
            q = i * math.tau / 200
            b.put(math.cos(q) * 47 - 1, math.cos(q) * 47 + 1, 1 + math.sin(q) * 42.5, 3 + math.sin(q) * 42.5, z, z + 2, "hr_iron2")
    b.door(-6, -44, G, "hr_stone", TRIM)
    return b


def r_row():
    """Workers' houses, back to back: steep roofs, a chimney each, one gone blue."""
    b = start(False, 132, 31)
    skins = (red(b), b.plaster("hr_cream", red(b), "hr_stone3"), b.brick("hr_stone", "hr_stone2", "hr_cream2", "hr_stone3", 12, 6), b.plaster(PAINT, red(b), "hr_soot"))
    roofs = (("hr_slate", "hr_slate2", "hr_soot"), (TRIM, "hr_brick2", "hr_mortar"), ("hr_verdi", "hr_verdi2", "hr_soot"), ("hr_brick3", "hr_brick", "hr_mortar"))
    for i, (x0, x1, h) in enumerate(((-56, -29, 72), (-29, 0, 82), (0, 28, 66), (28, 56, 78))):
        y = -38 + (i % 2) * 3
        b.block(x0, x1, y, 42, G, h, skins[i])
        b.gable(x0 - 1, x1 + 1, y - 3, 44, h, 24, b.pantile(*roofs[i], 5, 6), "y", roofs[i][1], skins[i])
        for n in range(2):
            b.window(x0 + 4, G + 34 + n * 22 if h > 70 else G + 33 + n * 18, y, 8, 14, ("arch", "plain")[i % 2], FRAME, True, b.r.choice(LIT))
            b.window(x1 - 12, G + 34 + n * 22 if h > 70 else G + 33 + n * 18, y, 8, 14, ("arch", "plain")[i % 2], FRAME, True, b.r.choice(LIT + ("glass",)))
        b.door(x0 + 4, y, G, "hr_stone", (PAINT, "hr_verdi", "hr_ochre", "hr_slate")[i], w=9, h=22)
        b.window(x1 - 13, G + 8, y, 9, 15, "grid", FRAME, True, "hr_lamp")
        b.block(x0 + 2, x0 + 12, 6 + i * 3, 16 + i * 3, h, h + 34, red(b, 6))
        for q in (0, 5):
            b.tube(x0 + 5 + q, 11 + i * 3, h + 33, h + 40, 2.4, "hr_copper")
        b.put(x0 + 4, x0 + 6, y - 6, y - 4, G, 12, "hr_iron") if i % 2 else None
    b.washing(-26, 26, -41, 34, 14)
    return b


def r_boilers():
    """Three boilers set on end-walls: each a house with a fire door."""
    b = start(False, 140, 37)
    b.block(-55, 55, -34, 44, G, 40, iron(b, "hr_soot", "hr_iron2"))
    for i, (x, c) in enumerate(((-36, (PAINT, TRIM)), (0, ("hr_verdi", "hr_verdi2")), (36, ("hr_copper", "hr_copper2")))):
        b.barrel(x - 18, x + 18, -36, 44, 30, 42 + (i == 1) * 10, b.lap(c[0], c[0], c[1], 13), "y", iron(b, c[0], c[1]))
        z = 32 + (i == 1) * 6
        for u in range(-15, 16):                             # its round front, bolted
            for v in range(-17, 18):
                q = math.hypot(u / 15.0, v / 17.0)
                if q < 1:
                    k = "hr_iron3" if q > 0.88 else ("hr_iron2" if q > 0.55 else ("hr_ember" if q > 0.45 else ("hr_glow" if q > 0.26 else "hr_hot")))
                    if 0.68 < q < 0.78 and int(math.atan2(v, u) * 16 / math.tau + 32) % 2:
                        k = "hr_bolt"
                    b.put(x + u, x + u + 1, -38 if q > 0.55 else -36, -34, z + v, z + v + 1, k)
        b.put(x - 1, x + 1, -39, -37, z - 9, z + 9, "hr_iron")
        b.put(x - 9, x + 9, -39, -37, z - 1, z + 1, "hr_iron")
        b.tube(x, 8, 66, 96 + i * 13, 5, "hr_iron")
        b.tube(x, 8, 94 + i * 13, 98 + i * 13, 7, "hr_ochre")
        b.tube(x, 8, 95 + i * 13, 100 + i * 13, 3.6, 0)
        for y in (-22, 26):
            b.put(x - 3, x + 4, y - 3, y + 4, 60, 74 + (i == 1) * 10, "hr_iron2")
            b.put(x - 2, x + 3, y - 4, y - 3, 71, 73 + (i == 1) * 10, "hr_lamp") if i != 1 else None
    limb(b, [(-36, 10, 86), (-18, 14, 112), (0, 10, 92)], 3, 3, "hr_copper", "hr_copper2")
    limb(b, [(0, 12, 100), (18, 16, 126), (36, 10, 106)], 3, 3, "hr_copper", "hr_copper2")
    b.cut(-3)
    return b


def r_crane():
    """A machine shop: the gantry on its roof has had the same anvil up for years."""
    b = start(False, 160, 41)
    b.block(-55, 55, -38, 44, G, 68, iron(b, PAINT, TRIM))
    b.roller(-50, -22, -38, G, 28, "hr_ochre", up=0.7)
    b.put(-46, -26, -36, -35, G, 16, "hr_glow")
    b.shop(-14, 22, -39, G, "hr_lamp", "hr_cold", "hr_hot", None, 18)
    b.door(32, -38, G, "hr_iron3", "hr_verdi")
    b.windows(-52, 52, -38, G + S, 1, "grid", 18, 20, 7, 6, S, "hr_iron3", LIT, 0.7, False)
    b.escape(24, 48, -38, G + S, 1, "hr_iron2")
    b.flat(-56, 56, -39, 45, 68, b.panels("hr_iron3", "hr_iron", "hr_soot", 18, 14, "hr_rust"), "hr_iron2", 5, "hazard")
    for x in (-46, 46):                                     # the gantry
        for y in (-6, 34):
            lattice(b, (x, y, 68), (x, y + (4 if y < 0 else -4), 120), 7, "hr_ochre", 5)
    for y in (0, 30):
        b.put(-52, 53, y, y + 3, 118, 124, "hr_ochre")
        for x in range(-50, 50, 10):
            b.put(x, x + 5, y - 1, y, 119, 123, "hr_soot")
    b.put(-8, 12, -3, 34, 124, 132, "hr_iron2")
    b.put(-4, 8, -5, -3, 125, 131, "hr_hot")
    for x in (-6, 8):
        b.bar((x, 6, 124), (x * 1.4, 6, 101), "dark", 1)
    b.put(-14, 17, 0, 14, 94, 102, "hr_soot")                # the anvil
    b.put(-24, -14, 3, 11, 96, 102, "hr_soot")
    b.put(-30, -24, 5, 9, 98, 102, "hr_soot")
    b.put(-14, 17, 0, 14, 101, 103, "hr_iron3")
    b.put(-28, -14, 4, 10, 101, 103, "hr_iron3")
    b.put(-6, 9, 3, 11, 86, 94, "hr_soot")
    b.put(-11, 14, 1, 13, 81, 86, "hr_soot")
    heap(b, 30, 16, 68, 13, 10, 13, "hr_rust", "hr_iron3")
    b.tube(-34, -20, 68, 78, 6, "hr_rust3")
    b.tube(-22, -24, 68, 78, 6, "hr_verdi")
    b.cut(-8)
    return b


def r_hull():
    """A freighter that never left the breakers: cut in half, let by the deck."""
    b = start(False, 150, 43)
    b.block(-52, 52, -30, 42, G, 30, red(b))
    b.shop(-46, -12, -31, G, "hr_lamp", "hr_glow", "hr_hot", None, 18)
    b.windows(-4, 50, -30, G, 1, "arch", 11, 19, 8, 5, S, FRAME, LIT, 0.8, False)
    X, Z = np.meshgrid(np.arange(-56, 57), np.arange(0, 104), indexing="ij")
    out = (np.abs(X) / 55.0) ** 3.2 + (np.abs(Z - 50) / 51.0) ** 2.6            # the cut end, decks showing
    t, r = iron(b, PAINT, TRIM)(118, 90, 0, 0)
    for i in range(113):
        x = i - 56
        top = np.nonzero(out[i] < 1)[0]
        if not len(top):
            continue
        lo, hi = int(top[0]), int(top[-1])
        b.put(x, x + 1, -34, 42, 30 + lo, 30 + hi + 1, "hr_soot2")
        for y in range(-34, 42):
            b.g[x + b.ox, y + b.oy, 30 + hi - 2:31 + hi + int(r[i, y + 34])] = t[i, y + 34]
        for z in range(lo, hi + 1):
            q = out[i, z]
            c = "hr_iron3" if q > 0.86 else ("hr_iron2" if q > 0.76 else None)
            if c:
                b.put(x, x + 1, -36, -32, 30 + z, 31 + z, c)
            else:
                b.put(x, x + 1, -34, -27, 30 + z, 31 + z, 0)
    # three decks, rooms along each
    for k, z in enumerate((36, 62, 88)):
        b.put(-49, 50, -34, -26, z - 3, z, "hr_iron")
        b.put(-49, 50, -35, -34, z - 3, z, "hazard" if k == 1 else "hr_iron3")
        x = -46
        while x < 42:
            w = b.r.randint(13, 21)
            c = b.r.choice(LIT + ("hr_verdi2", "hr_brick"))
            b.put(x, min(x + w, 47), -27, -26, z, z + 21, c)
            b.put(x - 2, x, -34, -26, z, z + 21, "hr_iron2")
            if b.r.random() < 0.6:
                b.put(x + 4, x + 8, -28, -27, z, z + 13, "hr_soot2")
            if b.r.random() < 0.5:
                b.put(x + 1, x + w - 3, -34, -33, z + 1, z + 7, b.r.choice((TRIM, "hr_verdi", "hr_cream2")))
            x += w
    for y, r2, h in ((6, 8, 24), (28, 6, 16)):
        b.tube(-26, y, 128, 130 + h, r2, "hr_iron2")
        b.tube(-26, y, 128 + h, 132 + h, r2 + 1.5, "hr_rust3")
        b.tube(-26, y, 129 + h, 133 + h, r2 - 2, "hr_ember")
    b.mast(20, 14, 132, 14)
    return b


def r_clock():
    """The works office: a copper roof, and a clock everybody argues with."""
    b = start(False, 172, 47)
    b.block(-55, 55, -36, 44, G, 70, red(b))
    b.put(-56, 56, -38, 45, G, G + 8, "hr_stone")
    b.put(-56, 56, -38, 45, 35, 38, "hr_stone")
    b.windows(-54, -16, -36, G, 2, "arch", 11, 20, 8, 11, S, "hr_cream", LIT, 0.75, True)
    b.windows(17, 55, -36, G, 2, "arch", 11, 20, 8, 11, S, "hr_cream", LIT, 0.75, True)
    b.hip(-59, 59, -41, 46, 70, 28, b.scales("hr_verdi", "hr_verdi2", "hr_soot", 8), 0, "hr_cream2")
    b.block(-15, 16, -42, -6, G, 116, red(b))                # the tower
    for x in (-15, 12):
        b.put(x, x + 4, -44, -40, G, 118, "hr_stone")
    b.put(-9, 10, -45, -38, G, 30, 0)
    b.put(-11, 12, -44, -40, G, 33, "hr_stone")
    b.put(-7, 8, -45, -39, G, 28, 0)
    b.put(-7, 8, -39, -38, G, 28, PAINT)
    b.put(0, 1, -40, -39, G, 28, "hr_soot")
    b.window(-6, 44, -42, 12, 24, "arch", "hr_cream", True, "hr_lamp")
    for u in range(-13, 14):                                 # the clock
        for v in range(-15, 16):
            q = math.hypot(u / 13.0, v / 15.0)
            if q <= 1:
                a = math.atan2(v, u) / math.tau * 12
                b.put(u, u + 1, -46, -41, 95 + v, 96 + v, "hr_ochre" if q > 0.86 else ("hr_soot" if 0.66 < q < 0.82 and abs(a - round(a)) < 0.12 else "hr_hot"))
    b.bar((0, -47, 95), (0, -47, 104), "hr_soot", 2)
    b.bar((0, -47, 95), (7, -47, 91), "hr_soot", 2)
    b.put(-18, 19, -46, -3, 116, 120, "hr_stone")
    b.hip(-19, 20, -47, -2, 120, 34, b.scales(PAINT, TRIM, "hr_soot", 7), 3, "hr_ochre")
    b.tube(0, -24, 150, 164, 1.4, "hr_ochre")
    b.ball(0, -24, 165, 3, 3, 3, "hr_ochre")
    for x in (-44, 44):
        b.block(x - 5, x + 5, 10, 20, 70, 108, red(b, 6))
        b.put(x - 6, x + 6, 9, 21, 106, 109, "hr_stone")
    b.cut(-5)
    return b


# --------------------------------------------------------------------- low

def rl_smithy():
    """A smithy: the hearth breathes through a hole in the roof."""
    b = start(True, 84, 53)
    b.block(-56, 56, -27, 33, G, 40, b.brick("hr_stone", "hr_stone2", "hr_cream2", "hr_stone3", 13, 6))
    b.put(-40, 2, -29, -20, G, 30, 0)                         # its open front
    b.put(-40, 2, -20, -19, G, 30, "hr_ember")
    b.put(-28, -12, -21, -19, G, 20, "hr_glow")
    b.put(-24, -16, -22, -19, G, 13, "hr_hot")
    b.put(-6, 0, -27, -23, G, 9, "hr_soot")
    b.put(-9, 2, -28, -22, 9, 13, "hr_iron3")
    b.put(-42, 4, -31, -26, 30, 34, "wood_warm2")
    b.window(16, G + 9, -27, 13, 17, "arch", FRAME, True, "hr_lamp")
    b.door(38, -27, G, "hr_stone3", PAINT)
    b.hip(-58, 58, -31, 35, 40, 22, b.lap("hr_slate", "hr_slate2", "hr_soot", 5), 0, "hr_cream2")
    b.put(-33, -7, -12, 14, 48, 84, 0)
    b.put(-35, -5, -14, 16, 40, 56, "hr_brick2")
    b.put(-32, -8, -11, 13, 50, 84, 0)
    b.put(-32, -8, -11, 13, 48, 50, "hr_ember")
    heap(b, -20, 1, 50, 10, 10, 6, "hr_glow", "hr_ember", "hr_hot")
    for x in (-34, -8):
        for y in (-13, 13):
            b.put(x, x + 2, y, y + 2, 56, 68, "hr_iron2")
    stack(b, 34, 14, 46, 78, 6)
    return b


def rl_wagons():
    """Two retired ore wagons and a carriage on a siding, all lived in."""
    b = start(True, 64, 59)
    b.put(-58, 58, -31, 33, G, G + 2, "hr_stone2")
    n = b.noise(118, 70, 3)
    b.g[:, :, G + 1][(b.g[:, :, G + 1] > 0) & (n > 0.55)] = b.m("hr_stone3")
    for y0, set_ in ((-26, ((-55, 14, PAINT, TRIM), (18, 56, "hr_verdi", "hr_verdi2"))), (6, ((-56, -20, "hr_ochre", "hr_ochre2"), (-16, 55, "hr_brick", "hr_brick2")))):
        for x in range(-57, 56, 7):
            b.put(x, x + 4, y0 - 4, y0 + 24, G + 2, G + 3, "bark")
        for y in (y0 + 1, y0 + 17):
            b.put(-58, 58, y, y + 2, G + 3, G + 5, "hr_iron3")
        for k, (x0, x1, c, e) in enumerate(set_):
            for x in (x0 + 6, x0 + 14, x1 - 16, x1 - 8):
                for u in range(-4, 5):
                    h = int(math.sqrt(max(20 - u * u, 0)))
                    b.put(x + u, x + u + 1, y0, y0 + 3, 12 - h, 12 + h, "hr_iron")
                b.put(x - 1, x + 2, y0 - 1, y0, 11, 14, "hr_bolt")
            b.block(x0, x1, y0, y0 + 20, 13, 42, b.lap(c, c, e, 6))
            for q in range(20):
                b.put(x0 - 1, x1 + 1, y0 + q, y0 + q + 1, 42, 43 + int(5 * math.sqrt(1 - ((q - 9.5) / 10.5) ** 2)), "hr_iron3" if ((q // 3) % 2) else "hr_slate")
            b.put(x0 - 1, x1 + 1, y0 - 1, y0, 41, 43, "hr_cream2")
            for x in range(x0 + 5, x1 - 10, 13):
                if (x - x0) // 13 == 1:
                    b.door(x, y0, 14, "hr_iron3", e, w=9, h=22)
                else:
                    b.window(x, 21, y0, 9, 13, "plain", FRAME, True, b.r.choice(LIT))
            b.tube((x0 + x1) // 2 + 6, y0 + 10, 46, 58, 2.4, "hr_iron")
            b.tube((x0 + x1) // 2 + 6, y0 + 10, 56, 59, 3.6, "hr_iron2")
        b.planter(-48, -34, y0 - 1, 13)
    return b


def rl_hoppers():
    """Four ore hoppers over a drive-through, one planted."""
    b = start(True, 78, 61)
    b.block(-56, 56, -26, 33, G, 30, iron(b))
    for x in (-50, -22, 6, 34):
        b.put(x, x + 18, -28, -20, G, 24, 0)
        b.put(x, x + 18, -20, -19, G, 24, "hr_soot2")
        b.put(x - 1, x + 19, -28, -26, 24, 27, "hazard")
        b.put(x + 6, x + 12, -23, -20, G, G + 8, b.r.choice(("hr_ochre", "hr_verdi", "hr_rust")))
    b.deck(-56, 56, -27, 33, 30, b.panels("hr_iron", "hr_iron2", "hr_soot", 14, 14, "hr_rust"))
    fill = (("hr_rust3", "hr_rust", None), ("hr_soot", "hr_iron2", "hr_ember"), ("leaf2", "leaf1", "ter_flower"), ("hr_ochre", "hr_ochre2", "hr_hot"))
    for i, x in enumerate((-41, -13, 15, 43)):
        c = (PAINT, "hr_iron3", TRIM, "hr_verdi")[i]
        for q in range(30):
            w = 6 + q * 0.27 if q < 20 else 12
            b.put(x - w, x + w + 1, 3 - w * 2.1, 3 + w * 2.1, 32 + q, 33 + q, c)
        b.put(x - 10, x + 11, -19, 25, 55, 66, 0)
        b.put(x - 13, x + 14, -23, -21, 60, 63, "hr_iron2")
        b.put(x - 13, x + 14, 27, 29, 60, 63, "hr_iron2")
        for y in range(-20, 28, 9):
            b.put(x - 13, x - 11, y, y + 2, 34, 62, "hr_iron2")
        heap(b, x, 3, 53, 11, 23, 13, *fill[i])
    return b


def rl_anvil():
    """The smiths' guild: there is no mistaking the roof."""
    b = start(True, 88, 67)
    b.block(-56, 56, -27, 33, G, 38, red(b))
    b.windows(-54, -14, -27, G, 1, "arch", 12, 20, 7, 8, S, FRAME, LIT, 0.9, True)
    b.windows(16, 54, -27, G, 1, "arch", 12, 20, 7, 8, S, FRAME, LIT, 0.9, True)
    b.door(-7, -27, G, "hr_stone", PAINT, w=15, h=26)
    b.flat(-57, 57, -28, 34, 38, b.flags("hr_stone2", "hr_stone3", "hr_soot", 13), "hr_brick2", 5, "hr_stone")
    b.put(-26, 27, -8, 22, 38, 44, "hr_stone")
    b.put(-20, 21, -4, 18, 44, 50, "hr_iron2")
    b.put(-13, 14, 0, 14, 50, 60, "hr_iron")
    b.put(-22, 31, -6, 20, 60, 73, "hr_iron")
    for k in range(24):                                     # its horn
        w = 12 * math.sqrt(1 - k / 24.0)
        b.put(-23 - k, -22 - k, 7 - w, 7 + w, 73 - int(4 + w * 0.6), 73, "hr_iron")
    b.put(-22, 31, -6, 20, 72, 74, "hr_iron3")
    b.put(-34, -22, 0, 14, 72, 73, "hr_iron3")
    b.put(20, 25, 2, 7, 70, 75, 0)
    b.put(-6, 12, 3, 10, 74, 78, "hr_glow")                  # a bar still hot
    b.put(-2, 8, 4, 9, 78, 79, "hr_hot")
    b.put(38, 52, -14, -2, 38, 48, "hr_ochre")
    b.tube(-46, 20, 38, 50, 6, "hr_verdi")
    b.tube(-46, 20, 49, 50, 5, "hr_cold")
    return b


def rl_canteen():
    """A canteen in a glasshouse of furnace doors, tables outside on the roof."""
    b = start(True, 78, 71)
    b.block(-56, 56, -27, 33, G, 36, tin(b, PAINT, "hr_rust", TRIM, "hr_iron3"))
    b.shop(-48, 14, -28, G, "hr_lamp", "hr_glow", "hr_hot", PAINT, 20)
    b.door(34, -27, G, "hr_iron3", "hr_ochre")
    b.flat(-57, 57, -28, 34, 36, b.lap("wood_warm", "wood_warm2", "bark", 7), "hr_iron2", 5, "hazard")
    for x, y in ((-40, -10), (-14, -14), (10, -8), (-28, 14)):
        b.tube(x, y, 36, 45, 5, "hr_rust")                    # drums for tables
        b.tube(x, y, 45, 47, 7.5, "hr_iron3")
        b.put(x - 2, x, y - 1, y + 1, 47, 50, "hr_hot")
        for q in (-11, 9):
            b.put(x + q, x + q + 4, y - 2, y + 3, 36, 42, "hr_ochre")
    b.lanterns((-54, -22, 62), (54, -22, 62), 9, ("hr_hot", "hr_glow", "hr_lamp"), 11)
    b.lanterns((-54, 26, 66), (54, 26, 66), 9, ("hr_hot", "hr_glow", "hr_lamp"), 11)
    for x in (-55, 54):
        for y in (-23, 25):
            b.put(x, x + 1, y, y + 1, 36, 66, "steel2")
    b.block(24, 52, 2, 28, 36, 58, red(b))                   # the kitchen
    b.window(30, 42, 2, 15, 10, "grid", FRAME, True, "hr_glow")
    b.gable(22, 54, 0, 30, 58, 9, tin(b), "x", "hr_iron3")
    b.tube(46, 18, 58, 76, 3, "hr_iron")
    return b


def rl_slag():
    """A slag yard: the ladle over the pit is never quite empty."""
    b = start(True, 84, 73)
    b.block(-56, 56, -26, 33, G, 32, b.brick("hr_stone2", "hr_stone3", "hr_stone", "hr_soot", 15, 8))
    b.deck(-56, 56, -26, 33, 32, b.flags("hr_soot", "hr_stone3", "hr_soot2", 11))
    for i in range(-44, 22):                                # the pool
        for j in range(-18, 26):
            d = math.hypot((i + 11) / 32.0, (j - 4) / 21.0) + 0.05 * math.sin(i * 0.5) + 0.05 * math.sin(j * 0.7)
            if d < 1:
                b.put(i, i + 1, j, j + 1, 26, 40, 0)
                k = math.sin(i * 0.35 + math.sin(j * 0.4) * 2) + math.sin(j * 0.5 + i * 0.1)
                b.put(i, i + 1, j, j + 1, 25, 28, "hr_soot" if k > 1.25 else ("hr_ember" if k > 0.75 else ("hr_glow" if k > -0.5 else "hr_hot")))
            elif d < 1.12:
                b.put(i, i + 1, j, j + 1, 30, 36, "hr_stone")
    for x in (18, 48):                                      # the ladle in its frame
        lattice(b, (x, 10, 32), (x, 10, 70), 6, "hr_ochre", 5)
    b.put(12, 54, 9, 13, 70, 75, "hr_ochre")
    b.tube(33, 10, 46, 66, 9, PAINT, 12)
    b.tube(33, 10, 62, 67, 10, "hr_glow")
    b.tube(33, 10, 58, 60, 12.6, "hr_iron3")
    b.bar((33, 10, 66), (33, 10, 72), "dark", 2)
    limb(b, [(22, 8, 64), (16, 7, 52), (13, 6, 30)], 2.2, 1.6, "hr_hot")
    for x in (-50, -30, 30):
        b.window(x, G + 7, -26, 12, 16, "arch", FRAME, True, b.r.choice(LIT))
    b.roller(-10, 14, -26, G, 24, TRIM, up=0.35)
    b.put(-10, 14, -25, -24, G, 9, "hr_ember")
    for x in range(-54, 56, 9):
        b.put(x, x + 1, -25, -24, 32, 40, "hazard")
    b.put(-54, 56, -25, -24, 40, 41, "hazard")
    return b


def rl_pipes():
    """Six great pipes nobody laid, each end glazed and let."""
    b = start(True, 74, 79)
    rows = ((( -38, 17), (0, 17), (38, 17)), ((-19, 50), (19, 50)))
    cols = ((PAINT, TRIM), ("hr_stone", "hr_stone2"), ("hr_rust", "hr_rust2"), ("hr_verdi", "hr_verdi2"), ("hr_iron3", "hr_iron"))
    k = 0
    for row in rows:
        for x, z in row:
            a, c = cols[k]
            for u in range(-18, 19):
                for v in range(-18, 19):
                    q = math.hypot(u, v)
                    if q <= 18.4:
                        y0 = -27 + (z > 20) * 5
                        if q > 14:
                            for y in range(y0, 32):
                                b.g[x + u + b.ox, y + b.oy, max(z + v + 3, 0)] = b.m(c if (y - y0) % 14 < 2 else a) if y > y0 + 2 else b.m(c)
                        else:
                            b.put(x + u, x + u + 1, y0 + 6, 32, z + v + 3, z + v + 4, "hr_soot2")
                            lit = ("hr_lamp", "hr_cold", "hr_hot", "hr_lamp", "hr_lamp2")[k]
                            edge = abs(u) < 1 or abs(v - 2) < 1
                            b.put(x + u, x + u + 1, y0 + 5, y0 + 6, z + v + 3, z + v + 4, FRAME if edge else (lit if v > -12 else "hr_soot"))
            b.put(x - 5, x + 5, (-27 + (z > 20) * 5) + 3, (-27 + (z > 20) * 5) + 6, z - 11, z + 3, ("hr_ochre", "hr_brick", PAINT, "hr_rust3", "hr_verdi")[k])
            k += 1
    for x in (-20, 16):
        b.put(x, x + 4, -30, -26, G, 9, "wood_warm")
    b.washing(-50, -22, 8, 40, 15)
    b.tree(46, 6, 38, 6, 8)
    return b


def rl_coal():
    """A coal merchant's: heaps by size, a belt up to the bunker."""
    b = start(True, 80, 83)
    b.block(-56, 56, -26, 33, G, 28, red(b, 11))
    b.windows(-54, 0, -26, G, 1, "grid", 12, 15, 7, 7, S, FRAME, LIT, 0.8, True)
    b.roller(10, 34, -26, G, 23, "hr_ochre", up=0.5)
    b.door(42, -26, G, "hr_stone", TRIM, h=21)
    b.flat(-57, 57, -27, 34, 28, b.felt("hr_soot", "hr_soot2", "hr_stone3"), "hr_brick2", 6, "hr_stone")
    heap(b, -36, -6, 28, 17, 15, 21, "hr_soot", "hr_soot2", "hr_iron3")
    heap(b, -4, -10, 28, 14, 12, 14, "hr_rust", "hr_rust2", "hr_rust3")
    heap(b, -32, 20, 28, 15, 10, 13, "hr_slate", "hr_slate2", "hr_iron3")
    for x in (-19, 11):
        b.put(x, x + 2, -22, 28, 28, 37, "wood_warm2")
    b.block(22, 52, 0, 30, 28, 60, tin(b, PAINT, TRIM, "hr_rust"))
    b.gable(20, 54, -2, 32, 60, 10, tin(b), "x", "hr_iron3")
    b.board(25, 49, 0, 46, 57, "hr_glow", "hr_hot")
    for i in range(46):                                      # the belt
        x, z = -22 + i, 34 + i * 0.62
        b.put(x, x + 1, 12, 22, z, z + 2, "hr_iron2")
        b.put(x, x + 1, 13, 21, z + 2, z + 3 + (i % 9 < 5) * 2, "hr_soot" if i % 9 < 5 else "dark")
        b.put(x, x + 1, 11, 12, z, z + 4, "hr_ochre")
        if i % 14 == 3:
            b.put(x, x + 2, 12, 14, 28, z, "hr_iron2")
    return b


def rl_bunks():
    """A bunkhouse for the night shift: a long roof patched with number plates."""
    b = start(True, 80, 89)
    b.block(-56, 56, -26, 33, G, 34, b.lap("wood_warm2", "wood_warm2", "bark", 6))
    b.windows(-54, -8, -26, G, 1, "shut", 12, 16, 6, 8, S, FRAME, LIT, 0.4, False)
    b.windows(10, 54, -26, G, 1, "plain", 12, 16, 6, 8, S, FRAME, LIT, 0.8, True)
    b.door(-5, -26, G, "hr_iron3", PAINT, w=11)
    b.gable(-59, 59, -31, 35, 34, 26, tin(b, PAINT, "hr_rust", "hr_iron3", "hr_ochre2", TRIM, "hr_verdi2"), "x", "hr_iron3")
    for x, y, h in ((-40, -8, 74), (-14, 8, 78), (22, -4, 72), (44, 10, 76)):       # a stove each
        b.tube(x, y, 40, h, 2.6, "hr_iron")
        b.tube(x, y, h - 2, h + 1, 5, "hr_iron2")
        b.tube(x, y, h - 1, h, 1.5, "hr_ember")
    for x in (-28, 8, 34):                                   # skylights
        b.put(x, x + 11, -22, -8, 44, 53, "hr_iron2")
        b.put(x + 1, x + 10, -23, -9, 45, 54, b.r.choice(LIT[:4]))
        b.put(x + 5, x + 6, -24, -8, 45, 55, "hr_iron2")
    return b


def rl_market():
    """A tin market under three brick arches."""
    b = start(True, 78, 97)
    for i, x in enumerate((-37, 0, 37)):
        c = ((PAINT, TRIM), ("hr_cream", "hr_cream2"), ("hr_verdi", "hr_verdi2"))[i]
        b.block(x - 18, x + 19, -26, 33, G, 26, red(b))
        b.barrel(x - 19, x + 20, -30, 34, 24, 26, b.lap(c[0], c[0], c[1], 6), "y", red(b))
        b.put(x - 13, x + 14, -28, -21, G, 22, 0)
        b.put(x - 13, x + 14, -21, -20, G, 22, ("hr_lamp", "hr_hot", "hr_glow")[i])
        b.put(x - 13, x + 14, -28, -24, G, 11, "wood_warm2")
        for k in range(8):
            b.ball(x - 11 + k * 3.2, -26, 12, 1.8, 1.8, 2.2, b.r.choice(("hr_ochre", "hr_brick3", "leaf3", "hr_cream", PAINT)))
        b.canopy(x - 15, x + 16, -26, 25, (PAINT, "hr_ochre", "hr_verdi")[i], 7)
        b.tube(x + 1, 6, 48, 58, 4, "hr_iron2")
        b.tube(x + 1, 6, 57, 60, 6, "hr_iron3")
    return b


HOUSES = (("furnace", r_furnace), ("coolers", r_coolers), ("headframe", r_headframe), ("foundry", r_foundry), ("skips", r_skips), ("gasholder", r_gasholder), ("row", r_row),
    ("boilers", r_boilers), ("crane", r_crane), ("hull", r_hull), ("clock", r_clock),
    ("low_smithy", rl_smithy), ("low_wagons", rl_wagons), ("low_hoppers", rl_hoppers), ("low_anvil", rl_anvil), ("low_canteen", rl_canteen), ("low_slag", rl_slag),
    ("low_pipes", rl_pipes), ("low_coal", rl_coal), ("low_bunks", rl_bunks), ("low_market", rl_market))
