"""Galaxy at Large: the houses of the ice cities (Hearthmoor, Earshot), for
city_houses.py: painted boards, fuel tanks, dishes and cut ice, with snow on
whatever holds still. Colours: voxlib.py book "h_ice".
"""
import math

import numpy as np

from buildkit import PAINT, STOREY as S, TRIM, Build
from city_hive import grow, limb
from city_rust import lattice

G = 3
LIT = ("hi_lamp", "hi_lamp", "hi_hot", "hi_lamp2", "hi_lamp")
FRAME = "hi_snow2"


def start(low, high, seed):
    b = Build(118, 70 if low else 94, high, "h_ice", seed)
    b.put(-58, 58, -(33 if low else 45), 34 if low else 46, 0, G, "hi_snow2")
    n = b.noise(b.sx, b.sy, 4)
    on = b.g[:, :, G - 1] > 0
    b.g[:, :, G - 1][on & (n > 0.55)] = b.m("hi_snow3")
    return b


def boards(b, a=PAINT, c=TRIM):
    return b.lap(a, a, c, 5)


def logs(b):
    return b.lap("hi_pine", "hi_pine2", "hi_pine3", 6)


def slabs(b):
    return b.flags("hi_stone", "hi_stone2", "hi_steel3", 10)


def cutice(b):
    return b.brick("hi_ice", "hi_ice2", "hi_ice4", "hi_ice3", 15, 9)


def white(b):
    return b.panels("hi_white", "hi_white", "hi_steel", 24, 20, "hi_white2")


def snow(b, z0, k=0.4, deep=2, x0=-60, x1=60, y0=-60, y1=60):
    """Snow on every top above z0 where the noise is over k: it fills hollows
    and rounds off steps, thin at the edge of a patch."""
    n = b.noise(b.sx, b.sy, 11) * 0.75 + b.noise(b.sx, b.sy, 5) * 0.25
    full = b.g > 0
    top = np.where(full.any(axis=2), b.sz - 1 - np.argmax(full[:, :, ::-1], axis=2), 0)
    p = np.pad(top, 2, mode="edge").astype(float)
    near = np.stack([p[2 + i:2 + i + b.sx, 2 + j:2 + j + b.sy] for i in range(-2, 3) for j in range(-2, 3)])
    even = np.where(np.abs(near - top) < 9, near, top).mean(0)
    a, c = b.m("hi_snow"), b.m("hi_snow2")
    for x in range(max(x0 + b.ox, 0), min(x1 + b.ox, b.sx)):
        for y in range(max(y0 + b.oy, 0), min(y1 + b.oy, b.sy)):
            t = int(top[x, y])
            if t < z0 or n[x, y] < k or t + deep + 1 >= b.sz:
                continue
            h = max(1, int(round(even[x, y])) - t + 1 + int(min((n[x, y] - k) * 9, deep - 1)))
            b.g[x, y, t + 1:t + 1 + h] = c if n[x, y] < k + 0.04 else a


def icicles(b, x0, x1, y, z, k=0.5):
    x = x0
    while x < x1:
        if b.r.random() < k:
            h = b.r.randint(3, 8)
            b.put(x, x + 2, y, y + 1, z - h // 2, z, "hi_ice4")
            b.put(x, x + 1, y, y + 1, z - h, z, "hi_ice")
        x += b.r.randint(3, 6)


def globe(b, x, y, z, r, a, seam, h=1.0):
    """A ball of triangles, as they put over a dish."""
    for i in range(-r, r + 1):
        for j in range(-r, r + 1):
            d = i * i + j * j
            if d > r * r:
                continue
            q = int(math.sqrt(r * r - d) * h)
            an, rr = math.atan2(j, i), math.sqrt(d) / r
            for k in range(-q, q + 1):
                v = k / (r * h)
                la = math.asin(max(-1, min(1, v))) * 5 / math.pi * 2
                lo = an * 10 / math.tau
                e = min(abs(la - round(la)), abs((lo + la / 2) - round(lo + la / 2)) * max(rr, 0.2), abs((lo - la / 2) - round(lo - la / 2)) * max(rr, 0.2))
                b.dot(x + i, y + j, z + k, seam if e < 0.07 else a)


def bowl(b, x, y, z, r, a, c, lean=0.8):
    """A great dish tipped toward the street."""
    for i in range(-r, r + 1):
        for j in range(-r, r + 1):
            d = math.hypot(i, j)
            if d <= r:
                up = d * d / (r * 2.6)
                m = c if d > r - 1.5 or int(d) % 9 == 0 or abs(i) < 1 or abs(j) < 1 else a
                yy, zz = j * math.cos(lean) - up * math.sin(lean), j * math.sin(lean) + up * math.cos(lean)
                b.put(x + i, x + i + 1, y + yy - 1, y + yy + 1, z + zz - 1, z + zz + 1, m)
    f = (y - r * 0.75 * math.sin(lean), z + r * 0.75 * math.cos(lean))
    for i, j in ((-r * 0.8, 0), (r * 0.8, 0), (0, -r * 0.8)):
        up = r * 0.25
        b.bar((x + i, y + j * math.cos(lean) - up * math.sin(lean), z + j * math.sin(lean) + up * math.cos(lean)), (x, f[0], f[1]), c, 1)
    b.ball(x, f[0], f[1], 3, 3, 3, "hi_glow")


# -------------------------------------------------------------------- tall

def i_lodge():
    """A lodge that is nearly all roof."""
    b = start(False, 150, 3)
    b.block(-52, 52, -34, 42, G, 40, logs(b))
    b.gable(-57, 57, -39, 46, 26, 104, b.lap("hi_pine2", "hi_pine3", "hi_dark", 6), "y", "hi_pine", logs(b))
    for x, z, w, h in ((-13, 14, 11, 26), (2, 14, 11, 26), (-13, 44, 11, 22), (2, 44, 11, 22), (-6, 72, 12, 20)):
        b.window(x, z, -34, w, h, "plain", FRAME, False, b.r.choice(LIT))
    b.window(-40, 12, -34, 12, 18, "grid", FRAME, True, "hi_lamp")
    b.door(26, -34, G, "hi_pine", PAINT)
    b.balcony(-20, 20, -36, 41, "hi_pine", 8)
    b.block(20, 34, 6, 20, 60, 122, slabs(b))
    b.put(22, 32, 8, 18, 118, 123, "hi_glow")
    snow(b, 42, 0.34, 3)
    icicles(b, -52, -22, -39, 32)
    icicles(b, 24, 52, -39, 32)
    b.cut(0)
    return b


def i_stilts():
    """Station modules on legs, jacked up a little more every winter."""
    b = start(False, 128, 7)
    cols = ((PAINT, TRIM), ("hi_red", "hi_red2"), (PAINT, TRIM))
    for i, (x0, x1, y0, z) in enumerate(((-55, -20, -26, 32), (-17, 18, -32, 40), (21, 55, -24, 30))):
        a, c = cols[i]
        for x in (x0 + 6, x1 - 8):
            for y in (y0 + 8, 30):
                b.put(x, x + 3, y, y + 3, G, z, "hi_steel")
                b.put(x - 2, x + 5, y - 2, y + 5, G, G + 3, "hi_steel2")
        b.bar((x0 + 7, y0 + 8, G + 2), (x1 - 7, y0 + 8, z), "hi_steel2", 2)
        b.bar((x1 - 7, y0 + 8, G + 2), (x0 + 7, y0 + 8, z), "hi_steel2", 2)
        tex = b.panels(a, a, c, 17, 60, c)
        b.block(x0, x1, y0 + 4, 40, z, z + 8, b.panels(c, c, "hi_dark", 17, 20, c))
        b.block(x0, x1, y0, 44, z + 8, z + 40, tex)
        b.block(x0 + 3, x1 - 3, y0 + 4, 40, z + 40, z + 46, tex, a)
        b.deck(x0 + 3, x1 - 3, y0 + 4, 40, z + 46, b.ribs(a, a, 9, c))
        w = x1 - x0
        b.put(x0 + 5, x1 - 5, y0 - 1, y0 + 2, z + 16, z + 33, "hi_white")
        b.put(x0 + 6, x1 - 6, y0 - 2, y0, z + 17, z + 32, 0)
        b.put(x0 + 6, x1 - 6, y0, y0 + 1, z + 17, z + 32, ("hi_lamp", "hi_hot", "hi_lamp2")[i])
        for x in range(x0 + 13, x1 - 6, 9):
            b.put(x, x + 1, y0 - 1, y0 + 1, z + 17, z + 32, "hi_white")
        b.put(x0 + 8, x0 + 11, y0, y0 + 1, z + 17, z + 26, "hi_dark")
        b.put(x0 + w // 2 - 8, x0 + w // 2 + 8, 4, 22, z + 46, z + 48, "hi_steel2")
        b.put(x0 + w // 2 - 6, x0 + w // 2 + 6, 6, 20, z + 47, z + 49, ("hi_cyan", "hi_lamp", "hi_cyan")[i])
    for x in (-20, 17):                                     # the ways between
        b.block(x - 1, x + 5, -8, 12, 46, 66, b.ribs("hi_white", "hi_white2", 4, "hi_steel"))
    for i in range(12):
        b.put(-4, 6, -36 - i // 2, -34, G + i * 3, G + i * 3 + 1, "hi_steel")
    b.put(-5, -4, -40, -34, G, 44, "hi_steel2")
    b.put(6, 7, -40, -34, G, 44, "hi_steel2")
    b.mast(44, 32, 76, 24)
    snow(b, 60, 0.58, 2)
    for x0, x1, y, z in ((-52, -24, -26, 40), (-14, 15, -32, 48), (24, 52, -24, 38)):
        icicles(b, x0, x1, y + 3, z, 0.6)
    return b


def i_dish():
    """The dish crew live under it, and hear it turn at night."""
    b = start(False, 176, 11)
    b.block(-55, 55, -34, 44, G, 60, white(b))
    b.put(-56, 56, -35, 45, 31, 34, PAINT)
    b.windows(-52, -8, -34, G, 2, "plain", 14, 16, 7, 10, S, "hi_steel", LIT, 0.8, True)
    b.windows(24, 54, -34, G, 2, "plain", 14, 16, 7, 10, S, "hi_steel", LIT, 0.8, True)
    b.door(4, -34, G, "hi_steel", PAINT)
    b.flat(-56, 56, -35, 45, 60, b.panels("hi_steel", "hi_steel2", "hi_steel3", 20, 20, "hi_steel2"), "hi_white2", 5, "hi_white")
    b.tube(0, 18, 60, 72, 20, "hi_steel2", 15)
    b.put(-8, 9, 12, 26, 72, 104, "hi_steel")
    b.put(-12, 13, 20, 28, 84, 98, "hi_steel2")
    bowl(b, 0, 14, 112, 40, "hi_white", "hi_steel", 0.72)
    globe(b, -42, -16, 68, 9, "hi_white", "hi_steel")
    for x, h in ((44, 26), (50, 34), (38, 18)):
        b.mast(x, -18 + (x % 5) * 3, 60, h)
    snow(b, 60, 0.6, 2, y0=-34, y1=4)
    b.cut(-10)
    return b


def i_sphere():
    """A fuel ball with flats round its waist, always warm."""
    b = start(False, 134, 17)
    b.block(-55, 55, -30, 44, G, 20, slabs(b))
    b.deck(-55, 55, -30, 44, 20, b.flags("hi_snow2", "hi_snow", "hi_snow3", 12))
    globe(b, 0, 4, 78, 42, PAINT, TRIM, 1.0)
    for i in range(12):
        a = i * math.tau / 12
        b.bar((math.cos(a) * 40, 4 + math.sin(a) * 37, 20), (math.cos(a) * 41, 4 + math.sin(a) * 38, 76), "hi_white2", 3)
    for i in range(700):                                    # the ring of flats
        a = i * math.tau / 700
        x, y = math.cos(a) * 48, 4 + math.sin(a) * 42
        b.put(x - 3, x + 3, y - 3, y + 3, 64, 90, "hi_white")
        b.put(x * 0.94 - 5, x * 0.94 + 5, 4 + (y - 4) * 0.94 - 3, 4 + (y - 4) * 0.94 + 3, 88, 91, "hi_steel")
    for i in range(-3, 4):
        a = i * 0.36
        x, y = math.sin(a) * 48, 4 - math.cos(a) * 42
        c = b.r.choice(LIT)
        b.put(x - 6, x + 7, y - 4, y + 2, 69, 85, 0)
        b.put(x - 6, x + 7, y + 1, y + 3, 69, 85, c)
        b.put(x, x + 1, y - 1, y + 2, 69, 85, "hi_white2")
        b.put(x - 7, x + 8, y - 6, y - 2, 66, 68, TRIM)
    b.put(-54, 54, 2, 6, 64, 67, "hi_steel2")
    b.put(-8, 9, -34, -28, G, 23, "hi_white")
    b.door(-6, -34, G, "hi_steel", TRIM, h=19)
    b.put(-6, 7, -26, -18, 20, 66, "hi_white2")               # the lift
    b.put(-4, 5, -27, -26, 24, 62, "hi_cyan")
    for z in range(30, 62, 8):
        b.put(-5, 6, -28, -25, z, z + 1, "hi_steel")
    b.tube(0, 4, 119, 126, 8, "hi_steel")
    b.tube(0, 4, 125, 127, 5, "hi_glow")
    snow(b, 100, 0.42, 2)
    b.cut(-20)
    return b


def i_iceblock():
    """Rooms cut into one great block of clear ice."""
    b = start(False, 134, 23)
    n = b.noise(118, 134, 6)
    b.block(-54, 54, -34, 44, G, 104, b.panels("hi_ice", "hi_ice2", "hi_ice3", 40, 33, "hi_ice2"), "hi_ice2")
    for i in range(108):                                     # worn corners
        x = i - 54
        for z in range(G, 104):
            e = int(3 * n[i, z] + max(0, abs(x) - 44) ** 1.4 * 0.22 + max(0, z - 92) ** 1.3 * 0.25)
            b.put(x, x + 1, -34, -34 + e, z, z + 1, 0)
    for z in range(94, 104):
        e = int((z - 93) ** 1.3 * 0.7)
        b.put(-54, -54 + e, -34, 44, z, z + 1, 0)
        b.put(54 - e, 54, -34, 44, z, z + 1, 0)
    for x, z, w, h, k in ((-46, 12, 18, 20, 0), (-18, 10, 16, 23, 1), (10, 14, 22, 17, 2), (-44, 42, 22, 18, 3), (-10, 44, 15, 22, 0), (16, 40, 26, 20, 1), (-40, 70, 15, 18, 2), (-16, 74, 26, 16, 0), (20, 68, 20, 20, 3)):
        lit = LIT[k]
        for u in range(-3, w + 3):                          # light through the ice round it
            for v in range(-3, h + 3):
                q = max(abs(u - w / 2.0) / (w / 2.0), abs(v - h / 2.0) / (h / 2.0))
                y = -34
                while y < -20 and not b.g[b.at(x + u, x + u + 1, y, y + 1, z + v, z + v + 1)].any():
                    y += 1
                if q < 1 and math.hypot((u - w / 2.0) / (w / 2.0), (v - h / 2.0) / (h / 2.0)) < 1.18:
                    b.put(x + u, x + u + 1, -34, -24, z + v, z + v + 1, 0)
                    b.put(x + u, x + u + 1, -24, -23, z + v, z + v + 1, lit)
                    if v < 3 or (v < 9 and 4 < u < 10):
                        b.put(x + u, x + u + 1, -27, -24, z + v, z + v + 1, ("hi_red", "hi_blue", "hi_must", TRIM)[k])
                else:
                    b.put(x + u, x + u + 1, y, y + 1, z + v, z + v + 1, "hi_ice4")
    b.door(-4 + 38, -33, G, "hi_steel", PAINT)
    b.flat(-46, 46, -28, 40, 104, b.flags("hi_snow", "hi_snow2", "hi_snow3", 14), "hi_ice", 3, "hi_ice4")
    b.glasshouse(-34, 6, -8, 24, 104, 22, "hi_white", ("leaf1", "leaf2", "leaf3"), "hi_lamp", 6)
    b.tube(28, 14, 104, 120, 7, "hi_steel")
    b.tube(28, 14, 118, 122, 5, "hi_glow")
    b.parasol(30, -14, 104, PAINT, 9)
    snow(b, 100, 0.62, 2)
    b.cut(-10)
    return b


def i_windmills():
    """Flats under four rotors; the lights dim when the wind drops."""
    b = start(False, 178, 29)
    b.block(-55, 55, -36, 44, G, 66, boards(b, "hi_blue", "hi_blue2"))
    for x in (-55, -2, 52):
        b.put(x, x + 4, -38, -34, G, 68, "hi_snow2")
    b.windows(-50, -2, -36, G, 2, "grid", 12, 18, 8, 9, S, FRAME, LIT, 0.8, True)
    b.windows(4, 34, -36, G, 1, "grid", 12, 18, 8, 9, S, FRAME, LIT, 0.8, True)
    b.windows(4, 52, -36, G + S, 1, "grid", 12, 18, 8, 9, S, FRAME, LIT, 0.8, True)
    b.door(37, -36, G, FRAME, "hi_must")
    b.flat(-56, 56, -37, 45, 66, b.felt("hi_steel3", "hi_dark", "hi_steel2"), "hi_white2", 5, "hi_snow2")
    for x, y, h, r, a0 in ((-36, 26, 140, 21, 0.3), (8, 30, 148, 23, 1.1), (38, 6, 112, 19, 0.7)):
        for z in range(66, h):
            b.tube(x, y, z, z + 1, 4.6 - 2.4 * (z - 66) / (h - 66.0), "hi_white" if (z // 9) % 4 else PAINT)
        b.put(x - 3, x + 4, y - 9, y + 5, h - 3, h + 4, "hi_white2")
        for k in range(3):
            a = a0 + k * math.tau / 3
            for t in range(3, r):
                w = 3.2 * (1 - t / (r * 1.25))
                u, v = x + math.cos(a) * t, h + math.sin(a) * t * 1.12
                b.put(u - w, u + w, y - 11, y - 10, v - w, v + w, "hi_white" if t < r - 6 else "hi_red")
        b.ball(x, y - 11, h, 3, 3, 3, "hi_steel2")
    b.put(-46, -20, -26, -6, 66, 78, "hi_must")              # batteries
    for x in range(-44, -21, 6):
        b.put(x, x + 4, -27, -26, 69, 75, "hi_cyan")
    b.seats(12, -20, 66)
    snow(b, 66, 0.6, 2, y1=20)
    b.cut(-8)
    return b


def i_palmhouse():
    """A summer kept under glass."""
    b = start(False, 128, 31)
    b.block(-55, 55, -34, 44, G, 32, slabs(b))
    b.windows(-54, -14, -34, G, 1, "arch", 12, 20, 8, 5, S, "hi_white", LIT, 0.8, True)
    b.windows(16, 54, -34, G, 1, "arch", 12, 20, 8, 5, S, "hi_white", LIT, 0.8, True)
    b.door(-6, -34, G, "hi_white", "hi_moss", w=14, h=25)
    b.flat(-56, 56, -35, 45, 32, b.flags("hi_snow2", "hi_snow", "hi_snow3", 12), "hi_stone2", 4, "hi_white2")
    X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
    for cx, r, h in ((0, 34, 78), (-41, 14, 34), (41, 14, 34)):          # the leaves inside, then the ribs
        d = np.hypot(X + 0.5 - cx, Y - 5.5)
        an = np.arctan2(Y - 5.5, X + 0.5 - cx) / math.tau * (24 if r > 20 else 12)
        for z in range(h):
            q = r * math.sqrt(max(1 - (max(z - h * 0.35, 0) / (h * 0.65)) ** 2, 0))
            on = (d < q) & (d > q - 1.7)
            rib = on & ((np.abs(an - np.round(an)) < 0.13) | (z % 13 == 0))
            b.g[:, :, 32 + z][(d <= q - 1.7)] = b.m("hi_dark2") if z < 3 else 0
            b.g[:, :, 32 + z][rib] = b.m("hi_white")
    for x, y, h, r in ((-10, -4, 40, 13), (12, 6, 50, 14), (0, 22, 36, 10), (-18, 14, 26, 9), (20, -8, 24, 9)):
        b.put(x, x + 2, y, y + 2, 32, 32 + h, "hi_pine")
        for k in range(9):
            a = k * math.tau / 9 + h
            limb(b, [(x, y, 32 + h), (x + math.cos(a) * r * 0.6, y + math.sin(a) * r * 0.6, 35 + h), (x + math.cos(a) * r, y + math.sin(a) * r, 28 + h)], 1.6, 0.8, ("leaf2", "leaf3", "hi_moss")[k % 3])
    for i in range(80):
        a, q = b.r.random() * math.tau, b.r.random() ** 0.5 * 30
        b.ball(math.cos(a) * q, 6 + math.sin(a) * q, 36 + b.r.randint(0, 8), 4, 4, 5, b.r.choice(("leaf1", "leaf2", "leaf3", "hi_moss", "ter_flower")))
    for x in (-41, 41):
        b.ball(x, 6, 40, 9, 9, 12, "leaf2")
        for k in range(14):
            b.dot(x + b.r.randint(-8, 8), -2 + b.r.randint(0, 3), 40 + b.r.randint(-4, 8), "hi_glow")
    b.put(-3, 4, -2, 4, 33, 38, "hi_hot")
    b.tube(0, 6, 109, 116, 6, "hi_white")
    b.tube(0, 6, 115, 121, 1.5, "hi_gold")
    snow(b, 34, 0.5, 2, y1=-24)
    return b


def i_grand():
    """Corvane's grand hotel: white, curved, and cleaned twice a day."""
    b = start(False, 150, 37)
    for i, (w, y, z0, z1) in enumerate(((56, -32, G, 40), (48, -22, 40, 72), (38, -10, 72, 104))):
        for x in range(-w, w):
            e = int(26 * (abs(x) / float(w)) ** 4)
            b.put(x, x + 1, y + e, 44, z0, z1, "hi_white")
            b.put(x, x + 1, y + e - 2, y + e, z1 - 4, z1 + 3, "hi_gold" if z1 > 100 else "hi_white2")
            u = (x + w) % 13
            f = z0 + 7
            if 2 <= u < 11 and abs(x) < w - 5:
                lit = LIT[((x + w) // 13 * 7 + i * 3) % 5]
                b.put(x, x + 1, y + e, y + e + 2, f, f + 21, 0)
                b.put(x, x + 1, y + e + 2, y + e + 3, f, f + 21, lit if u != 6 else "hi_white2")
                b.put(x, x + 1, y + e - 4, y + e - 3, f, f + 5, "hi_cyan" if i == 1 else "hi_gold")
            b.put(x, x + 1, y + e - 5, y + e, f - 3, f, "hi_white2")
    for w, y, z in ((56, -32, 40), (48, -22, 72), (38, -10, 104)):    # paved terraces
        t, _r = b.tiles("hi_snow2", "hi_white2", "hi_steel", 8, True)(118, 80, 0, 0)
        for x in range(-w, w):
            for q in range(y + int(26 * (abs(x) / float(w)) ** 4), 44):
                if not b.g[x + b.ox, q + b.oy, z + 1]:
                    b.g[x + b.ox, q + b.oy, z] = t[x + w, q - y]
    b.board(-28, 29, -36, 38, 50, "hi_cyan", "hi_hot")
    b.put(-10, 11, -38, -30, G, 33, "hi_gold")
    b.put(-8, 9, -39, -30, G, 31, 0)
    b.put(-8, 9, -31, -30, G, 31, "hi_hot")
    b.put(-14, 15, -44, -34, 33, 35, PAINT)
    for x in (-13, 12):
        b.put(x, x + 2, -44, -42, G, 33, "hi_gold")
    for x in range(-27, 28):                                 # the roof pool, steaming
        for y in range(-1, 25):
            if (x / 27.0) ** 4 + ((y - 12) / 12.5) ** 4 < 1:
                b.put(x, x + 1, y, y + 1, 105, 106, "hi_cyan" if (x * 3 + y * 5 + int(3 * math.sin(y * 0.6))) % 11 else "hi_ice4")
            elif (x / 30.0) ** 4 + ((y - 12) / 14.0) ** 4 < 1.1:
                b.put(x, x + 1, y, y + 1, 105, 108, "hi_white")
    for x in (-44, 44):
        b.tree(x, 2, 73, 5, 8, ("hi_moss", "leaf1", "leaf2"))
        b.parasol(x * 0.9, -8, 41, PAINT, 7) if x < 0 else None
    b.parasol(-24, -6, 105, PAINT, 8)
    snow(b, 104, 0.72, 2)
    b.cut(-20)
    b.cut(-8)
    return b


def i_light():
    """A light for the tankers, with its keepers' row leaning on it."""
    b = start(False, 180, 41)
    for i, (x0, x1, c, d, h) in enumerate(((-55, -20, "hi_red", "hi_red2", 48), (20, 55, "hi_must", "hi_must2", 56))):
        b.block(x0, x1, -30, 40, G, h, boards(b, c, d))
        b.gable(x0 - 2, x1 + 2, -34, 44, h, 26, b.lap("hi_steel2", "hi_steel3", "hi_dark", 5), "y", "hi_snow2", boards(b, c, d))
        b.windows(x0 + 2, x1 - 2, -30, G, 1, "grid", 10, 16, 6, 8, S, FRAME, LIT, 0.9, True)
        b.window(x0 + 12, 38 + i * 6, -30, 11, 15, "arch", FRAME, True, "hi_lamp")
        b.block(x0 + 5, x0 + 14, 10, 19, h, h + 34, slabs(b))
    grow(b, 0, 0, G, 128, lambda t: 21 - 9 * t ** 0.8, b.plaster("hi_white", slabs(b), "hi_white2"), core="hi_white2")
    X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
    A = np.arctan2(Y, X + 0.5) / math.tau
    for z in range(20, 128):                                 # a stripe wound round it
        on = (b.g[:, :, z] > 0) & (np.hypot(X, Y) < 23) & (((A * 1 + z / 44.0) % 1) < 0.42)
        b.g[:, :, z][on] = b.m(PAINT)
    for z, x in ((44, -2), (74, 2), (102, -1)):
        b.put(x - 4, x + 5, -22, 0, z - 1, z + 14, 0)
        b.put(x - 4, x + 5, -13 + (z > 90) * 3, 0, z - 1, z + 14, "hi_lamp")
        b.put(x, x + 1, -14 + (z > 90) * 3, 0, z - 1, z + 14, "hi_white2")
    b.door(-6, -22, G, "hi_stone", TRIM)
    b.tube(0, 0, 130, 134, 18, "hi_steel2")
    for i in range(80):
        a = i * math.tau / 80
        b.dot(math.cos(a) * 17, math.sin(a) * 17, 141, "hi_white")
        if i % 5 == 0:
            b.put(math.cos(a) * 17, math.cos(a) * 17 + 1, math.sin(a) * 17, math.sin(a) * 17 + 1, 134, 141, "hi_white")
    b.tube(0, 0, 134, 154, 10, "hi_hot")
    for i in range(8):
        a = (i + 0.5) * math.tau / 8
        b.put(math.cos(a) * 10.5 - 1, math.cos(a) * 10.5 + 1, math.sin(a) * 10.5 - 1, math.sin(a) * 10.5 + 1, 134, 154, "hi_steel2")
    b.tube(0, 0, 154, 168, 13, TRIM, 2)
    b.tube(0, 0, 167, 175, 1.3, "hi_gold")
    snow(b, 50, 0.45, 2, y0=-60)
    icicles(b, -56, -20, -34, 47)
    icicles(b, 20, 56, -34, 55)
    b.cut(20)
    return b


def i_dug():
    """A town house dug into the glacier: the front is all there is of it."""
    b = start(False, 126, 43)
    n = b.noise(118, 94, 9) * 0.7 + b.noise(118, 94, 4) * 0.3
    for x in range(-57, 57):
        for y in range(-30, 45):
            k = n[x + b.ox, y + b.oy]
            h = int(58 + 38 * min((y + 30) / 60.0, 1) ** 0.7 + k * 16 - (abs(x) / 57.0) ** 4 * 16)
            f = int(-30 + 4 * n[x + b.ox, 20])
            if y >= f:
                b.put(x, x + 1, y, y + 1, G, h, "hi_ice2" if k < 0.45 else "hi_ice")
                b.put(x, x + 1, y, y + 1, h - 3, h, "hi_snow2" if k < 0.36 else "hi_snow")
    for i in range(5):                                      # blue cracks
        limb(b, [(-50 + i * 24, -24 + i * 3, 90), (-44 + i * 23, -28, 60), (-48 + i * 25, -29, 30)], 1.5, 1, "hi_ice3")
    b.block(-34, 34, -37, -20, G, 66, logs(b))
    b.gable(-39, 39, -42, -14, 60, 34, b.lap(PAINT, PAINT, TRIM, 6), "y", "hi_snow2", boards(b))
    b.windows(-32, 32, -37, G + S, 1, "grid", 13, 18, 8, 5, S, FRAME, LIT, 0.9, True)
    b.window(-30, G + 7, -37, 13, 17, "grid", FRAME, True, "hi_lamp")
    b.window(17, G + 7, -37, 13, 17, "grid", FRAME, True, "hi_hot")
    b.door(-7, -37, G, FRAME, "hi_red", w=14, h=25)
    b.window(-6, 62, -37, 12, 15, "round", FRAME, False, "hi_lamp")
    for x, y, h in ((-40, 10, 30), (30, 20, 34), (44, -6, 24), (-12, 26, 24)):      # stove pipes come up through the snow
        b.tube(x, y, 60, 88 + h, 3, "hi_steel2")
        b.tube(x, y, 86 + h, 90 + h, 5, "hi_steel")
        b.tube(x, y, 87 + h, 91 + h, 2, "hi_glow")
    for x, y in ((8, 4), (-28, -8)):                          # a skylight dug clear
        b.put(x, x + 16, y, y + 14, 74, 120, 0)
        b.put(x, x + 16, y, y + 14, 74, 78, "hi_steel2")
        b.put(x + 1, x + 15, y + 1, y + 13, 77, 80, "hi_lamp")
        b.put(x + 7, x + 8, y, y + 14, 77, 81, "hi_steel2")
    snow(b, 60, 0.5, 2, y1=-14)
    icicles(b, -38, 38, -42, 60, 0.7)
    return b


# --------------------------------------------------------------------- low

def il_igloos():
    """Igloos for people who can afford any house they like."""
    b = start(True, 64, 53)
    for i, (x, y, r, h, lit) in enumerate(((-34, 4, 22, 36, "hi_lamp"), (12, 8, 24, 42, "hi_hot"), (44, -6, 13, 23, "hi_cyan"))):
        b.dome(x, y, G, r, h, b.brick("hi_snow", "hi_snow2", "hi_ice4", "hi_snow3", 11, 7))
        w = 7 if r > 15 else 5
        for q in range(-w - 3, w + 4):
            z = int(math.sqrt(max((w + 3) ** 2 - q * q, 0)) * 1.5)
            b.put(x + q, x + q + 1, y - r - 9, y - r + 8, G, G + z, "hi_snow2")
        for q in range(-w, w + 1):
            z = int(math.sqrt(w * w - q * q) * 1.6)
            b.put(x + q, x + q + 1, y - r - 9, y - r + 3, G, G + z, 0)
            b.put(x + q, x + q + 1, y - r + 3, y - r + 4, G, G + z, lit)
            b.put(x + q, x + q + 1, y - r - 9, y - r - 5, G, G + 1, PAINT)
        if r > 15:
            for a in (-0.75, 0.75):                          # a clear brick here and there
                b.put(x + math.sin(a) * r - 3, x + math.sin(a) * r + 4, y - math.cos(a) * r - 1, y - math.cos(a) * r + 6, 14, 23, "hi_ice4")
                b.put(x + math.sin(a) * r - 2, x + math.sin(a) * r + 3, y - math.cos(a) * r - 2, y - math.cos(a) * r + 5, 15, 22, "hi_lamp")
            b.tube(x + 5, y + 4, h - 4, h + 14, 2.4, "hi_steel2")
            b.tube(x + 5, y + 4, h + 13, h + 16, 4, "hi_steel")
    b.put(-10, -8, -26, -24, G, 26, "hi_pine")
    b.put(-14, -4, -27, -25, 20, 26, PAINT)
    return b


def il_cabins():
    """Fishermen's cabins, though the fish went long ago."""
    b = start(True, 80, 59)
    for x0, x1, y, h, c, d in ((-56, -20, -20, 30, "hi_red", "hi_red2"), (-17, 18, -26, 34, "hi_must", "hi_must2"), (21, 56, -18, 28, "hi_blue", "hi_blue2")):
        b.block(x0, x1, y, 30, G, h, boards(b, c, d))
        for x in (x0, x1 - 2):
            b.put(x, x + 2, y - 1, y + 2, G, h, "hi_snow2")
        b.gable(x0 - 2, x1 + 2, y - 4, 33, h, 24, b.lap("hi_moss", "hi_steel3", "hi_dark", 4), "y", "hi_snow", boards(b, c, d))
        b.window(x0 + 4, G + 8, y, 10, 14, "grid", FRAME, True, b.r.choice(LIT))
        b.door(x1 - 15, y, G, FRAME, "hi_steel3", w=10, h=21)
        b.window((x0 + x1) // 2 - 4, h + 2, y, 8, 9, "plain", FRAME, False, "hi_lamp")
        b.block(x0 + 6, x0 + 13, 4, 12, h, h + 30, b.brick("hi_red", "hi_red2", "hi_pine", "hi_dark", 6, 4))
    snow(b, 26, 0.36, 3)
    return b


def il_sauna():
    """A public sauna: barrels in a row, a cold tub outside."""
    b = start(True, 66, 61)
    b.deck(-57, 57, -30, 33, G, b.lap("hi_pine", "hi_pine2", "hi_pine3", 7))
    for i, x in enumerate((-40, -8, 24)):
        lit = ("hi_glow", "hi_lamp", "hi_glow")[i]
        for u in range(-15, 16):
            for v in range(-17, 18):
                q = math.hypot(u / 15.0, v / 17.0)
                if q <= 1:
                    z = 22 + v
                    b.put(x + u, x + u + 1, -18, 30, z, z + 1, "hi_pine" if (u + 40) % 5 else "hi_pine3")
                    if q < 0.86:
                        b.put(x + u, x + u + 1, -18, -14, z, z + 1, 0)
                        b.put(x + u, x + u + 1, -14, -13, z, z + 1, "hi_pine2" if abs(u) > 6 or v > 10 else (lit if (u + 6) % 6 else "hi_pine3"))
                    for y in (-10, 8, 25):
                        if q > 0.92:
                            b.put(x + u * 1.05, x + u * 1.05 + 1, y, y + 2, 22 + v * 1.05, 23 + v * 1.05, PAINT)
        b.tube(x, 14, 38, 56, 3, "hi_steel2")
        b.tube(x, 14, 55, 58, 4.6, "hi_steel")
        b.tube(x, 14, 56, 59, 2, "hi_glow")
    b.tube(49, 2, G, 15, 9, "hi_pine2", 9)
    b.tube(49, 2, 13, 16, 10, "hi_steel2")
    b.tube(49, 2, 14, 17, 8, "hi_ice2")
    b.washing(42, 57, -20, G, 20)
    b.lanterns((-56, -24, 32), (40, -24, 32), 7, ("hi_lamp", "hi_hot"), 9)
    snow(b, 36, 0.48, 2)
    return b


def il_drift():
    """Snowed in to the chimneys, and staying in."""
    b = start(True, 62, 67)
    n = b.noise(118, 70, 12) * 0.75 + b.noise(118, 70, 5) * 0.25
    for x in range(-57, 57):
        for y in range(-30, 34):
            k = n[x + b.ox, y + b.oy]
            e = min(57 - abs(x), y + 31, 34 - y) / 14.0
            h = int((22 + 16 * k) * min(1, max(e, 0)) ** 0.6) + G
            b.put(x, x + 1, y, y + 1, G, h, "hi_snow" if k > 0.42 else "hi_snow2")
    for x, y, w, c in ((-46, -8, 24, PAINT), (-6, -14, 24, "hi_must"), (32, -6, 20, "hi_red")):       # gables looking out
        b.block(x, x + w, y, 20, 14, 38, boards(b, c, TRIM if c == PAINT else c + "2"))
        b.gable(x - 3, x + w + 3, y - 3, 22, 38, 14, b.lap("hi_steel2", "hi_steel3", "hi_dark", 4), "y", "hi_snow", boards(b, c, TRIM if c == PAINT else c + "2"))
        b.window(x + w // 2 - 6, 28, y, 12, 14, "grid", FRAME, False, b.r.choice(LIT))
        b.tube(x + w - 4, 12, 40, 58, 2.4, "hi_steel2")
        b.tube(x + w - 4, 12, 57, 60, 4, "hi_steel")
    b.put(-10, 4, -30, -14, G, 24, 0)                         # a way dug to the door
    b.put(-10, 4, -30, -14, G, G + 1, "hi_pine2")
    b.door(-9, -14, G, FRAME, "hi_blue", h=20)
    b.put(38, 39, -26, -25, 20, 38, "hi_red")                 # a stick, to find the bench by
    snow(b, 36, 0.4, 3)
    return b


def il_depot():
    """Coolant tanks lying in cradles, a porthole in the empty one."""
    b = start(True, 64, 71)
    for i, (x, c, d) in enumerate(((-39, PAINT, TRIM), (0, "hi_white", "hi_white2"), (39, "hi_must", "hi_must2"))):
        for u in range(-17, 18):
            for v in range(-19, 20):
                q = math.hypot(u / 17.0, v / 19.0)
                if q <= 1:
                    z = 25 + v
                    f = int(-24 - 5 * math.sqrt(1 - q * q))
                    b.put(x + u, x + u + 1, f, 32, z, z + 1, c)
                    for y in (-16, 2, 20):
                        if q > 0.9:
                            b.put(x + u * 1.04, x + u * 1.04 + 1, y, y + 3, 25 + v * 1.04, 26 + v * 1.04, d)
                    if i == 1 and q < 0.62:
                        b.put(x + u, x + u + 1, f - 1, -20, z, z + 1, 0 if q < 0.5 else "hi_steel")
                        b.put(x + u, x + u + 1, -21, -20, z, z + 1, "hi_lamp" if abs(u) > 0 and abs(v) > 0 else "hi_steel")
                    elif i != 1 and 0.42 < q < 0.5:
                        b.put(x + u, x + u + 1, f - 1, f + 1, z, z + 1, "hi_snow2")
                    elif i != 1 and q < 0.2:
                        b.put(x + u, x + u + 1, f - 2, f + 1, z, z + 1, "hi_glow")
        for y in (-18, 16):
            b.put(x - 15, x + 16, y, y + 6, G, 13, "hi_steel2")
        b.tube(x, -2, 43, 48, 6, "hi_steel")
        b.tube(x, -2, 48, 50, 4, "hi_steel2")
    limb(b, [(-39, 14, 44), (-30, 14, 54), (-8, 14, 54), (0, 14, 44)], 2.5, 2.5, "hi_steel")
    limb(b, [(0, 18, 44), (8, 18, 56), (30, 18, 56), (39, 18, 44)], 2.5, 2.5, "hi_red")
    snow(b, 36, 0.5, 2)
    return b


def il_kennels():
    """Kennels: every roof has somebody asleep on it."""
    b = start(True, 62, 73)
    b.put(-57, 57, -30, 33, G - 1, G + 1, "hi_snow")
    k = 0
    for y in (-14, 14):
        for x in (-44, -15, 14, 43):
            c = (PAINT, "hi_red", "hi_must", "hi_blue", TRIM, "hi_blue", PAINT, "hi_red")[k]
            b.block(x - 12, x + 12, y - 10, y + 13, G, 22, boards(b, c, {"hi_red": "hi_red2", "hi_must": "hi_must2", "hi_blue": "hi_blue2"}.get(c, TRIM)))
            for q in range(-5, 6):
                b.put(x + q, x + q + 1, y - 11, y - 5, G, 9 + int(math.sqrt(25 - q * q) * 1.5), 0)
                b.put(x + q, x + q + 1, y - 5, y - 4, G, 9 + int(math.sqrt(25 - q * q) * 1.5), "hi_dark2")
            b.put(x - 7, x + 8, y - 11, y - 9, 18, 20, "hi_lamp" if k % 3 == 0 else "hi_snow2")
            b.gable(x - 14, x + 14, y - 13, y + 15, 22, 9, b.lap("hi_steel2", "hi_steel3", "hi_dark", 4), "x", "hi_snow2")
            if k in (1, 3, 4, 6):                             # the somebody
                f = ("hi_stone2", "hi_white2", "hi_pine", "hi_snow2")[k % 4]
                b.ball(x, y - 3, 30, 7, 5, 4, f)
                b.ball(x + 7, y - 6, 31, 3, 3, 3, f)
                b.put(x + 6, x + 7, y - 7, y - 6, 33, 36, "hi_dark")
                b.put(x + 9, x + 10, y - 7, y - 6, 33, 36, "hi_dark")
                b.ball(x - 8, y - 5, 29, 3, 3, 2, "hi_snow")
            elif k in (0, 7):
                b.ball(x + 1, y - 13, 10, 3, 3, 3, "hi_stone2")
                b.dot(x, y - 16, 11, "hi_dark2")
                b.dot(x + 2, y - 16, 11, "hi_dark2")
            k += 1
    snow(b, 22, 0.7, 2, y0=20)
    return b


def il_domes():
    """A listening post: three white domes nobody will explain."""
    b = start(True, 86, 79)
    b.block(-56, 56, -27, 33, G, 28, white(b))
    b.put(-57, 57, -28, 34, 24, 27, PAINT)
    b.windows(-54, 14, -27, G, 1, "plain", 16, 11, 7, 7, S, "hi_steel", ("hi_cyan", "hi_lamp", "hi_cyan"), 0.9, False)
    b.door(28, -27, G, "hi_steel", TRIM, h=20)
    b.flat(-57, 57, -28, 34, 28, b.panels("hi_steel", "hi_steel2", "hi_steel3", 16, 16, "hi_steel2"), "hi_white2", 4, "hi_white")
    for x, y, r in ((-34, 6, 20), (8, 12, 17), (40, -2, 13)):
        b.tube(x, y, 28, 34, r * 0.8, "hi_steel2")
        globe(b, x, y, 32 + r, r, "hi_white", "hi_white2")
    b.mast(22, -14, 28, 18)
    b.fan(-8, -14, 28, 6)
    snow(b, 28, 0.6, 2)
    return b


def il_hothouse():
    """A long hothouse in a snowfield, lamps on all night."""
    b = start(True, 64, 83)
    b.block(-56, 56, -26, 33, G, 14, slabs(b))
    b.deck(-56, 56, -26, 33, 14, b.flags("hi_snow2", "hi_snow", "hi_snow3", 12))
    b.glasshouse(-52, -14, -22, 28, 14, 34, "hi_white", ("leaf1", "leaf2", "leaf3"), "hi_glow", 5)
    b.glasshouse(-9, 53, -18, 4, 14, 26, "hi_white", ("hi_red", "leaf2", "leaf3"), "hi_lamp", 5)
    b.glasshouse(-9, 53, 9, 30, 14, 26, "hi_white", ("hi_must", "leaf1", "leaf2"), "neon_violet", 5)
    for x in (-40, 20):
        b.put(x, x + 12, -28, -24, G, 14, "hi_steel2")
        b.put(x + 2, x + 10, -29, -26, G, 13, "hi_lamp")
    return b


def il_garage():
    """A garage for the crawlers; one is always half in the snow."""
    b = start(True, 74, 89)
    b.barrel(-57, 57, -24, 33, G + 8, 30, b.ribs(PAINT, TRIM, 7, "hi_steel2"), "x", "hi_steel2")
    b.block(-56, 56, -26, -12, G, 34, b.ribs("hi_steel", "hi_steel2", 6, "hi_steel3"))
    b.put(-57, 57, -28, -10, 33, 36, "hi_snow2")
    for x, u in ((-50, 0.2), (-14, 0.9), (22, 0.0)):
        b.roller(x, x + 28, -26, G, 26, ("hi_must", "hi_red", "hi_blue")[(x + 50) // 36], "hi_steel3", up=u)
    b.put(-11, 11, -32, -20, 6, 18, "hi_red")                 # the crawler
    b.put(-9, 9, -30, -20, 18, 25, "hi_white")
    b.put(-7, 7, -31, -29, 19, 24, "hi_cyan")
    for x in (-14, 8):
        b.put(x, x + 7, -32, -18, G, 11, "hi_dark")
        for y in range(-32, -18, 3):
            b.put(x, x + 7, y, y + 1, 11, 12, "hi_steel2")
    b.put(-9, -5, -33, -32, 11, 14, "hi_hot")
    b.put(5, 9, -33, -32, 11, 14, "hi_hot")
    for x in (-36, 4, 40):
        b.put(x - 6, x + 7, 0, 10, 36, 44, "hi_steel2")
        b.tube(x, 5, 42, 46, 5, "hi_dark")
    snow(b, 34, 0.5, 3)
    return b


def il_school():
    """A school with a slide off the roof, by popular demand."""
    b = start(True, 80, 97)
    b.block(-56, 56, -22, 33, G, 36, boards(b, "hi_must", "hi_must2"))
    for i, x in enumerate((-52, -34, -16)):
        b.window(x, G + 8, -22, 14, 17, "grid", FRAME, True, "hi_hot")
    b.door(2, -22, G, FRAME, "hi_red")
    b.hip(-59, 26, -26, 34, 36, 22, b.scales("hi_blue", "hi_blue2", "hi_steel3", 7), 0, "hi_snow2")
    b.flat(26, 57, -23, 34, 36, b.lap("hi_pine", "hi_pine2", "hi_pine3", 6), "hi_must2", 5, "hi_snow2")
    b.block(-26, -10, -8, 8, 50, 68, boards(b, "hi_white", "hi_white2"))
    b.put(-23, -13, -10, -6, 54, 64, 0)
    b.ball(-18, -7, 60, 3, 3, 3, "hi_gold")
    b.gable(-28, -8, -11, 10, 68, 9, b.scales("hi_red", "hi_red2", "hi_dark", 5), "y", "hi_snow2", boards(b, "hi_white", "hi_white2"))
    for i in range(90):                                      # the slide
        t = i / 89.0
        x, z = 52 - t * 44, 38 - 34 * (t * 1.15 if t < 0.75 else 0.8625 + (t - 0.75) * 0.55)
        b.put(x, x + 1, -32, -23, z, z + 2, "hi_ice")
        b.put(x, x + 1, -33, -32, z - 1, z + 5, PAINT)
        if i in (18, 42):
            b.put(x, x + 2, -31, -29, G, z, "hi_steel2")
    b.put(50, 57, -33, -22, 36, 38, "hi_pine")
    for x, y, c in ((34, 10, "hi_red"), (40, 13, "hi_blue"), (48, 6, PAINT)):       # snowmen in scarves
        b.ball(x, y, 39, 3.4, 3.4, 3, "hi_snow")
        b.ball(x, y, 44, 2.6, 2.6, 2.4, "hi_snow")
        b.put(x - 2, x + 3, y - 3, y + 2, 41, 43, c)
    snow(b, 36, 0.5, 2)
    icicles(b, -56, 24, -26, 36)
    return b


HOUSES = (("lodge", i_lodge), ("stilts", i_stilts), ("dish", i_dish), ("sphere", i_sphere), ("iceblock", i_iceblock), ("windmills", i_windmills), ("palmhouse", i_palmhouse),
    ("grand", i_grand), ("light", i_light), ("dug", i_dug),
    ("low_igloos", il_igloos), ("low_cabins", il_cabins), ("low_sauna", il_sauna), ("low_drift", il_drift), ("low_depot", il_depot), ("low_kennels", il_kennels),
    ("low_domes", il_domes), ("low_hothouse", il_hothouse), ("low_garage", il_garage), ("low_school", il_school))
