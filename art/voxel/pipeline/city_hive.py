"""Galaxy at Large: the houses of a brood city (Kethmaw on Resinhold), for
city_houses.py. The Vharr don't build, they grow: nothing here is square, and
no two are the same animal. Colours are the nest's (voxlib.py book "nest");
paint ("orange") is the shell colour a house is given.
"""
import math

import numpy as np

from buildkit import PAINT, TRIM, Build

G = 3
LIT = ("vn_yolk", "vn_resin3", "vn_yolk", "vn_acid", "vn_vat2")


def start(low, high, seed):
    b = Build(118, 70 if low else 94, high, "nest", seed)
    s = 33 if low else 45
    X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
    q = (np.abs(X) / 58.0) ** 5 + (np.abs(Y) / float(s)) ** 5          # a root pad, not a slab
    n = b.noise(b.sx, b.sy, 7)
    b.g[:, :, 0:2][q <= 1] = b.m("vn_deep")
    b.g[:, :, 2][(q <= 0.96) & (n > 0.42)] = b.m("vn_flesh2")
    b.g[:, :, 2][(q <= 0.96) & (n <= 0.42)] = b.m("vn_shell2")
    return b


# ------------------------------------------------------------------- skins

def hide(b, a, d, vein=None, ridge=None):
    """Living skin: dark folds, and veins if it has any."""
    def f(w, h, u0=0, v0=0):
        m, r = b._tex(w, h, a)
        n = b.noise(w, h, 6)
        m[n < 0.44] = b.m(d)
        k = np.abs(b.noise(w, h, 11) - 0.5)
        if ridge:
            m[k < 0.012] = b.m(ridge)
        if vein:
            m[np.abs(b.noise(w, h, 9) - 0.52) < 0.008] = b.m(vein)
        r[n > 0.6] = 1
        return m, r
    return f


def comb(b, wall, s=11, lit=0.45, wax="vn_resin", cap=0.25):
    """Honeycomb: open cells, lit cells and cells closed with wax."""
    def f(w, h, u0=0, v0=0):
        m, r = b._tex(w, h, wall)
        U, W = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5, indexing="ij")
        best = np.full((w, h), 1e9)
        near = np.zeros((w, h), int)
        ids = 0
        kind = {}
        dy = s * 0.86
        for j in range(-1, int(h / dy) + 2):
            for i in range(-1, int(w / s) + 2):
                cx, cy = i * s + (s / 2 if j % 2 else 0), j * dy
                q = np.abs(U - cx), np.abs(W - cy)
                d = np.maximum(q[0], q[0] * 0.5 + q[1] * 0.866)
                on = d < best
                best[on], near[on] = d[on], ids
                p = b.r.random()
                kind[ids] = b.r.choice(LIT[:3]) if p < lit else (wax if p < lit + cap else "vn_deep")
                ids += 1
        for k, c in kind.items():
            q = (near == k) & (best < s / 2 - 1.2)
            m[q] = b.m(c)
            if c == wax:
                r[q & (best < s / 2 - 2.6)] = 1
                m[(near == k) & (best < 1.6)] = b.m("vn_resin3")
        r[best >= s / 2 - 1.2] = 1
        return m, r
    return f


def grow(b, cx, cy, z0, h, prof, tex, lobes=0, deep=0.0, wob=0.05, lean=(0, 0), core="vn_deep"):
    """A grown body: prof(t) is its radius from foot (0) to top (1)."""
    h = int(h)
    R = max(prof(i / 20) for i in range(21))
    t, rel = tex(int(math.tau * R) + 2, h + 2, 0, 0)
    n = b.noise(64, h + 2, 5)
    X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5, np.arange(b.sy) - b.oy + 0.5, indexing="ij")
    for z in range(h):
        k = z / max(h - 1, 1)
        x, y = X - cx - lean[0] * k * k, Y - cy - lean[1] * k * k
        a = (np.arctan2(y, x) + math.pi) / math.tau
        d = np.hypot(x, y)
        r = prof(k) * (1 + deep * np.cos(a * math.tau * lobes) + wob * 2 * (n[np.minimum((a * 64).astype(int), 63), z] - 0.5))
        u = np.minimum((a * math.tau * R).astype(int), t.shape[0] - 1)
        skin = t[u, z]
        r = r + rel[u, z]
        if z0 + z >= b.sz:
            break
        s = b.g[:, :, z0 + z]
        s[d <= r - 3] = b.m(core)
        q = (d <= r) & (d > r - 3)
        s[q] = skin[q]
        nxt = prof(min(1.0, (z + 1) / max(h - 1, 1)))
        q = (d <= r) & (d >= nxt - 2)
        s[q] = skin[q]
    return b


def blob(b, x, y, z, rx, ry, rz, a, c=None):
    """A smooth round body, a lighter crown on it."""
    b.ball(x, y, z, rx, ry, rz, a)
    if c:
        b.ball(x - rx * 0.16, y - ry * 0.12, z + rz * 0.22, rx * 0.86, ry * 0.9, rz * 0.82, c)


def limb(b, pts, r0, r1, mat, rim=None):
    """A horn, root or rib along points (a smooth line through them)."""
    P = [np.array(p, float) for p in pts]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        n = int(np.linalg.norm(P[i + 1] - P[i])) + 1
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * P[i] + (P[i + 1] - P[i - 1]) * t + (2 * P[i - 1] - 5 * P[i] + 4 * P[i + 1] - P[i + 2]) * t * t + (3 * P[i] - P[i - 1] - 3 * P[i + 1] + P[i + 2]) * t ** 3))
    for k, p in enumerate(out):
        r = r0 + (r1 - r0) * k / len(out)
        b.ball(*p, r, r, r, rim if rim and k % 7 == 0 else mat)
    return out


def web(b, a, c, mat, edge=None, sag=0.0, holes=0.0):
    """Skin stretched between two lines of points."""
    n = max(int(max(np.linalg.norm(np.array(p) - np.array(q)) for p, q in zip(a, c))) + 1, 2)
    A, C = (np.array([np.array(l[min(int(i * len(l) / 90), len(l) - 1)], float) for i in range(90)]) for l in (a, c))
    m = int(n * 1.5)
    hole = b.noise(90, m + 1, 8)
    for i in range(90):
        for k in range(m + 1):
            t = k / m
            p = A[i] + (C[i] - A[i]) * t
            p[2] -= sag * 4 * t * (1 - t)
            if holes and hole[i, k] < holes:
                continue
            b.put(p[0], p[0] + 2, p[1], p[1] + 2, p[2], p[2] + 1, edge if edge and (i % 15 == 0 or k % max(m // 4, 1) == 0) else mat)


def front(b, x, z):
    """How far north the south skin of the house is at x, z."""
    col = b.g[min(max(int(x) + b.ox, 0), b.sx - 1), :, min(max(int(z), 0), b.sz - 1)]
    k = np.nonzero(col)[0]
    return int(k[0]) - b.oy if len(k) else None


def pore(b, x, z, rx, rz=None, lit="vn_yolk", rim="vn_bone2", tall=1.0, drip=0):
    """An opening with a lip in whatever the south skin is there."""
    rz = rz or rx * 1.3
    ys = {}
    for i in range(int(x - rx - 3), int(x + rx + 4)):
        for k in range(int(z - rz - 3), int(z + rz + 4)):
            y = front(b, i, k)
            if y is not None:
                ys[i, k] = y
    for (i, k), y in ys.items():
        if k < G:                                           # not into the root pad
            continue
        d = math.hypot((i + 0.5 - x) / rx, (k + 0.5 - z) / rz)
        e = 1 + 1.8 / rx
        if d < 1:
            b.put(i, i + 1, y, y + 2, k, k + 1, 0)
            c = lit or "vn_deep"
            if lit and d > 0.72:
                c = {"vn_yolk": "vn_resin", "vn_acid": "vn_slime", "vn_vat2": "vn_vat", "vn_resin3": "vn_resin"}.get(lit, lit)
            b.put(i, i + 1, y + 2, y + 4, k, k + 1, c)
        elif d < e:
            b.put(i, i + 1, y - 1, y + 2, k, k + 1, rim)
    if drip:
        for i in range(int(x - rx * 0.6), int(x + rx * 0.7), 2):
            n = b.r.randint(2, drip)
            for k in range(n):
                y = front(b, i, z - rz - k)
                if y is not None and z - rz - k >= G:
                    b.put(i, i + 2, y - 1, y + 1, z - rz - k, z - rz - k + 1, "vn_resin3" if k == n - 1 else "vn_resin")


def mouth(b, x, w=9, h=24, lit="vn_yolk"):
    """A door: muscle round it, half open."""
    pore(b, x, G + h * 0.46, w, h * 0.52, lit, "vn_ridge")
    for q in (-1, 1):
        for k in range(int(h * 0.2), int(h * 0.75)):
            i = x + q * (w - 1 - abs(k - h * 0.46) * 0.05)
            y = front(b, x + q * (w + 1), G + k)
            if y is not None and k % 4 < 2:
                b.put(i - 2, i + 2, y, y + 2, G + k, G + k + 1, "vn_bone")


def pool(b, x, y, z, rx, ry, a="vn_resin3", c="vn_yolk", rim="vn_ridge"):
    """A basin of something warm let into the top there."""
    for i in range(int(x - rx - 3), int(x + rx + 4)):
        for j in range(int(y - ry - 3), int(y + ry + 4)):
            d = math.hypot((i + 0.5 - x) / rx, (j + 0.5 - y) / ry)
            if d < 1:
                b.put(i, i + 1, j, j + 1, z - 3, b.sz, 0)
                b.put(i, i + 1, j, j + 1, z - 4, z - 3, c if d < 0.62 + 0.1 * math.sin(i * 0.7 + j * 0.4) else a)
            elif d < 1 + 3.0 / rx:
                b.put(i, i + 1, j, j + 1, z - 3, z + 2, rim)


def eggs(b, x, y, z, n=6, r=5, spread=12):
    for i in range(n):
        a = i * 2.4
        q = spread * math.sqrt((i + 0.3) / n)
        k = r * b.r.uniform(0.75, 1.1)
        blob(b, x + math.cos(a) * q, y + math.sin(a) * q * 0.8, z + k * 0.7, k, k, k * 1.25, "vn_egg2", "vn_egg")


# -------------------------------------------------------------------- tall

def h_spires():
    """A termite mound of three chimneys, lit through every pore."""
    b = start(False, 178, 3)
    skin = hide(b, PAINT, TRIM, None, "vn_deep")
    for x, y, r, h, l in ((30, 14, 25, 118, 6), (-31, 6, 25, 96, -5), (2, 0, 33, 168, 2)):
        grow(b, x, y, G, h, lambda t, r=r: r * (1 - 0.72 * t ** 0.8) + 2, skin, 7, 0.09, 0.12, (l, 6))
        b.tube(x + l, y + 6, h - 6, h + 6, 5, 0)
        b.tube(x + l, y + 6, h - 8, h - 6, 5, "vn_yolk")
    for k in range(26):
        x, z = b.r.randint(-48, 48), b.r.randint(34, 140)
        if front(b, x - 5, z) is not None and front(b, x + 5, z) is not None:
            pore(b, x, z, b.r.uniform(2.2, 4.2), None, b.r.choice(LIT) if b.r.random() < 0.75 else None)
    mouth(b, 1, 10, 28)
    for x in (-34, 34):
        pore(b, x, 18, 6, 9, "vn_vat2", drip=7)
    b.cut(-12)
    return b


def h_comb():
    """A slab of honeycomb, its top open to the sky."""
    b = start(False, 140, 7)
    skin = comb(b, PAINT, 13, 0.26, cap=0.34)
    t, r = skin(110, 118, 0, 0)
    for i in range(110):
        x = i - 55
        top = int(92 + 14 * math.sin(i * 0.05 + 0.6) + 5 * math.sin(i * 0.17))
        y0 = int(-34 + 7 * (abs(x) / 55.0) ** 2.4 + 2 * math.sin(i * 0.09))
        for k in range(top - G):
            bulge = int(5 * math.sin(math.pi * k / top))
            b.put(x, x + 1, y0 - bulge, 40, G + k, G + k + 1, "vn_deep")
            b.g[x + b.ox, y0 - bulge - r[i, k] + b.oy:y0 - bulge + 2 + b.oy, G + k] = t[i, k]
        t2, r2 = (t, r)
        for j in range(72):
            y = y0 + j
            if y < 40:
                k = (j + 7) % 118
                h = top + r2[i, k] * 2 - 1
                b.g[x + b.ox, y + b.oy, top - 4:h + 1] = t2[i, k]
    b.tube(20, 14, 100, 130, 15, TRIM, 7)
    b.tube(20, 14, 126, 132, 4, "vn_yolk")
    for x in (-44, 44):
        limb(b, [(x, -36, G), (x * 1.08, -40, 34), (x * 1.0, -34, 70), (x * 0.9, -18, 108)], 5, 3, "vn_shell2", "vn_edge")
    mouth(b, -18, 9, 26)
    pore(b, 22, 18, 11, 11, "vn_resin3", "vn_ridge", drip=8)
    return b


def h_ribs():
    """A hall inside a ribcage, skin over the bones and light behind it."""
    b = start(False, 116, 11)
    for j in range(-36, 42):                                # the body: a long vault of skin
        w = 50 - 5 * ((j - 2) / 40.0) ** 2
        for i in range(-52, 53):
            q = 1 - (i / w) ** 2
            if q > 0:
                h = int(20 + 62 * math.sqrt(q))
                s = b.r.random()
                b.put(i, i + 1, j, j + 1, G, h, "vn_deep")
                b.put(i, i + 1, j, j + 1, h - 3, h, "vn_flesh3" if s < 0.5 else "vn_flesh")
                if (j + 36) % 13 in (5, 6, 7) and abs(i) < w * 0.8:
                    b.put(i, i + 1, j, j + 1, h - 3, h, "vn_resin3" if (i // 3 + j) % 5 else "vn_yolk")
    t, r = hide(b, "vn_flesh", "vn_flesh2", "vn_vein2", "vn_ridge")(100, 84, 0, 0)
    for i in range(100):
        for k in range(80):
            y = front(b, i - 50, G + k)
            if y is not None and y < -30:
                b.g[i - 50 + b.ox, y + b.oy, G + k] = t[i, k]
    for n, j in enumerate(range(-37, 41, 13)):                # the ribs
        w = 53 - 5 * ((j - 2) / 40.0) ** 2
        limb(b, [(math.cos(a) * w, j, 12 + math.sin(a) * 74) for a in np.linspace(-0.12, math.pi + 0.12, 13)], 3.4, 3.4, PAINT, "vn_bone")
    limb(b, [(0, -40, 88), (0, 0, 92), (0, 42, 88)], 4, 4, "vn_bone", "vn_bone2")       # the spine
    for j in range(-36, 42, 9):
        limb(b, [(0, j, 90), (0, j + 3, 102)], 2.6, 1, "vn_bone")
    mouth(b, 0, 13, 36)
    for x in (-30, 30):
        pore(b, x, 34, 6, 11, "vn_vat2", "vn_ridge")
    return b


def h_clutch():
    """Dwelling pods stuck together like frogspawn."""
    b = start(False, 150, 17)
    b.put(-40, 40, -20, 38, G, 60, "vn_deep")
    pods = [(-36, -18, 24, 21), (6, -21, 23, 21), (42, -12, 20, 16), (-18, -6, 58, 22), (26, -8, 56, 20), (-42, 14, 54, 16), (2, 6, 90, 22), (40, 14, 84, 17), (-28, 18, 92, 17), (12, 20, 122, 17)]
    for i, (x, y, z, r) in enumerate(pods):
        blob(b, x, y, z, r, r, r * 1.06, (TRIM, "vn_flesh", "vn_resin2")[i % 3], None)
        X, Y, Z = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy, 0:b.sz]     # seams round it, like a gourd
        on = ((X + 0.5 - x) ** 2 + (Y + 0.5 - y) ** 2 + ((Z + 0.5 - z) / 1.06) ** 2) <= r * r
        a = np.arctan2(Y + 0.5 - y, X + 0.5 - x) / math.tau * 14
        b.g[on & np.broadcast_to((a % 1) > 0.16, on.shape)] = b.m((PAINT, "vn_flesh3", "vn_resin")[i % 3])
    for i, (x, y, z, r) in enumerate(pods):
        c = LIT[i % 5] if i % 4 != 2 else None
        pore(b, x + (i % 3 - 1) * 3, z - 3, r * 0.27, r * 0.6, c, "vn_bone2" if i % 3 else "vn_ridge")
    for a, c in ((0, 3), (3, 6), (4, 7), (1, 4), (6, 9)):
        p, q = pods[a], pods[c]
        limb(b, [(p[0], p[1] - p[3], p[2] + 6), ((p[0] + q[0]) / 2 + 9, p[1] - p[3] - 3, (p[2] + q[2]) / 2), (q[0] + 3, q[1] - q[3], q[2] - 9)], 2, 1.4, "vn_tendon2")
    mouth(b, -13, 7, 22)
    b.cut(-6)
    b.cut(10)
    return b


def h_shell():
    """A great coiled shell somebody moved into."""
    b = start(False, 136, 23)
    grow(b, 0, 0, G, 44, lambda t: 53 - 9 * t, hide(b, "vn_flesh", "vn_flesh2", "vn_vein2", "vn_ridge"), 9, 0.04, 0.05)
    X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5, np.arange(b.sy) - b.oy + 0.5, indexing="ij")
    cx, cy = 4, 2
    d, a = np.hypot(X - cx, (Y - cy) * 1.16), (np.arctan2(Y - cy, X - cx) + math.pi) / math.tau
    turn = 17.0                                              # how wide one coil is
    k = d / turn - a
    ring = np.floor(k)
    f = (k - ring) * 2 - 1                                   # -1 to 1 across the coil
    out = (ring + a + 0.5) * turn                            # its middle, from the centre
    H = 38 + np.sqrt(np.clip(1 - f * f, 0, 1)) * 13 + np.clip(1 - out / 54.0, 0, 1) * 58
    on = (d < 52) & (ring >= -1)
    band = ((ring + a) * 24 * np.clip(out / 20, 0.5, 3)).astype(int)
    for i in range(b.sx):
        for j in range(b.sy):
            if on[i, j]:
                h = min(int(H[i, j]), b.sz - 1)
                c = "vn_bone" if abs(f[i, j]) > 0.93 else (PAINT if band[i, j] % 4 else TRIM)
                if abs(f[i, j]) > 0.8 and band[i, j] % 4 == 0:
                    c = "vn_bone2"
                b.g[i, j, 36:h] = b.m("vn_deep")
                b.g[i, j, max(h - 9, 36):h] = b.m(c)
    for i, x in enumerate((-36, -14, 30, 44)):
        pore(b, x, 28, 5.5, 8, LIT[i], "vn_bone2")
    mouth(b, 9, 11, 32)
    for x in (-50, 50):
        limb(b, [(x, -14, 4), (x * 1.04, -22, 18), (x * 0.86, -26, 34)], 4, 2, "vn_shell2", "vn_edge")
    b.cut(-8)
    return b


def h_kiln():
    """A resin forge: a hot belly, two throats and a crucible on top."""
    b = start(False, 160, 29)
    plate = b.scales("vn_shell", "vn_shell2", "vn_rim", 14, "vn_edge")
    grow(b, -8, -2, G, 86, lambda t: 44 * math.sqrt(max(1 - (t * 1.02 - 0.36) ** 2 * 1.35, 0.05)), plate, 0, 0, 0.02)
    pool(b, -8, 0, 84, 21, 18, "vn_ember", "vn_yolk", "vn_shell2")
    for x, y, h, r in ((37, 14, 150, 13), (40, -14, 92, 10)):
        grow(b, x, y, G, h, lambda t, r=r: r * (1.35 - 0.65 * t + 0.35 * t ** 6), b.scales("vn_shell2", "vn_shell", "vn_rim", 10, "vn_edge"), 0, 0, 0.02)
        b.tube(x, y, h - 8, h + 5, r * 0.7, 0)
        b.tube(x, y, h - 9, h - 7, r * 0.7, "vn_ember")
    pore(b, -8, 32, 17, 16, "vn_yolk", "vn_bone", drip=14)
    for q in range(-14, 15, 7):                              # teeth of the furnace mouth
        y = front(b, -8 + q, 47)
        if y is not None:
            limb(b, [(-8 + q, y, 49), (-8 + q, y - 2, 39)], 2, 0.8, "vn_bone")
    for a, c in ((-46, 1), (-30, 1), (16, 1)):
        limb(b, [(a, -30, G), (a - 2, -38, 26), (a * 0.7 - 2, -34, 62), (a * 0.5 - 4, -20, 82)], 4, 2.2, PAINT, TRIM)
    for i in range(3):                                      # plates cooling on hooks
        b.put(20 + i * 12, 30 + i * 12, -41 + i, -39 + i, 10, 30, (PAINT, "vn_resin", TRIM)[i])
        b.put(24 + i * 12, 26 + i * 12, -41 + i, -39 + i, 30, 35, "vn_bone2")
    b.bar((16, -40, 35), (56, -38, 35), "vn_bone", 2)
    for x in (16, 55):
        b.put(x, x + 2, -40, -38, G, 36, "vn_bone")
    b.cut(-16)
    b.cut(4)
    return b


def h_beetle():
    """A hall under a beetle's back, its wing-cases a crack apart."""
    b = start(False, 116, 31)
    X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5, np.arange(b.sy) - b.oy + 0.5, indexing="ij")
    q = 1 - (X / 54.0) ** 2 - ((Y - 2) / 43.0) ** 2
    H = np.where(q > 0, 22 + 66 * np.sqrt(np.clip(q, 0, 1)), 0).astype(int)
    gap = 1.6 + np.clip((22 - Y) / 60.0, 0, 1) * 5
    groove = np.abs((np.abs(X) + (Y - 2) ** 2 / 190.0) % 9 - 4.5)
    n = b.noise(b.sx, b.sy, 6)
    for i in range(b.sx):
        for j in range(b.sy):
            h = H[i, j]
            if h <= 0:
                continue
            y = Y[i, j]
            if abs(X[i, j]) < gap[i, j] and y < 22:
                h -= 9
                c = "vn_yolk" if abs(X[i, j]) < gap[i, j] - 2.5 else "vn_resin"
            elif y > 24:                                     # the neck shield
                c = "vn_shell2" if n[i, j] > 0.4 else "vn_shell"
                h += 4
            else:
                c = TRIM if groove[i, j] < 0.9 else PAINT
                h -= groove[i, j] < 0.9
            b.g[i, j, G:h] = b.m("vn_deep")
            b.g[i, j, max(h - 7, G):h] = b.m(c)
    for x in range(-52, 53):                                 # the rim over the street
        y = front(b, x, 24)
        if y is not None and y < 6:
            b.put(x, x + 1, y - 2, y + 3, 23, 27, "vn_edge")
            for k in range(G, 23):
                y2 = front(b, x, k)
                if y2 is not None:
                    b.put(x, x + 1, y2, y2 + 2, k, k + 1, "vn_flesh" if (x // 5 + k // 9) % 2 else "vn_flesh2")
    for s in (-1, 1):
        for i, (x, y) in enumerate(((22, -44), (38, -34), (50, -16))):   # legs folded in
            limb(b, [(s * x * 0.86, y + 10, 24), (s * (x + 4), y - 1, 30), (s * (x + 1), y - 1, G)], 3.4, 1.8, "vn_shell2", "vn_edge")
    mouth(b, 0, 11, 22)
    return b


def h_horns():
    """Two horns with a skin between them, and floors hung in the skin."""
    b = start(False, 176, 37)
    grow(b, 0, 6, G, 40, lambda t: 50 - 16 * t * t, b.scales("vn_flesh", "vn_flesh2", "vn_deep", 11, "vn_flesh3"), 5, 0.05, 0.04)
    L = [(-40, -6, G), (-49, -8, 50), (-46, 2, 100), (-24, 16, 146), (-8, 22, 166)]
    R = [(40, -6, G), (49, -8, 44), (47, 2, 86), (32, 14, 122), (16, 20, 138)]
    a = limb(b, L, 11, 3, "vn_bone2", "vn_bone")
    c = limb(b, R, 11, 3, "vn_bone2", "vn_bone")
    lo = [p + np.array((0, 4, 0)) for p in a if p[2] > 36]
    hi = [p + np.array((0, 4, 0)) for p in c if p[2] > 36]
    web(b, lo, hi, PAINT, TRIM, 0, 0)
    web(b, [p + np.array((0, 2, 0)) for p in lo], [p + np.array((0, 2, 0)) for p in hi], TRIM)
    for i, (x, z, r) in enumerate(((-18, 62, 11), (14, 58, 9), (-2, 88, 10), (24, 84, 8), (-22, 98, 8), (4, 116, 8))):
        y = front(b, x, z)
        if y is not None:
            blob(b, x, y, z, r, r * 0.8, r * 1.1, "vn_egg2", "vn_egg")
            pore(b, x, z, r * 0.5, r * 0.62, LIT[i % 5], "vn_bone2")
    for x in (-28, 28):
        pore(b, x, 22, 6, 9, "vn_vat2", "vn_ridge")
    mouth(b, 0, 10, 28)
    b.cut(-4)
    return b


def h_shelves():
    """Bracket fungus: shelf over shelf, a warm pool on each."""
    b = start(False, 150, 41)
    grow(b, 4, 18, G, 136, lambda t: 27 - 9 * t, hide(b, "vn_flesh2", "vn_deep", "vn_vein2"), 6, 0.08, 0.08)
    for i, (x, y, z, rx, ry) in enumerate(((-22, -10, 34, 33, 26), (28, -8, 50, 27, 23), (-16, 0, 74, 34, 24), (26, 6, 94, 27, 20), (-8, 12, 118, 30, 19), (12, 20, 138, 20, 13))):
        for k in range(8):                                  # a rim, gills under it
            q = math.sqrt(1 - ((7 - k) / 9.0) ** 2)
            X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
            d = np.hypot((X + 0.5 - x) / (rx * q), (Y + 0.5 - y) / (ry * q))
            on = d <= 1 + 0.04 * np.sin(np.arctan2((Y - y) * 1.0, (X - x) * 1.0) * 9 + i)
            b.g[:, :, z + k][on] = b.m("vn_bone2" if k < 2 else (TRIM if k < 4 else PAINT))
            band = on & (d > 0.86) & (k > 5)
            b.g[:, :, z + k][band] = b.m("vn_bone")
        if i != 5:
            pool(b, x + (-3 if i % 2 else 3), y - 2, z + 8, rx * 0.5, ry * 0.46, ("vn_resin", "vn_vat", "vn_slime")[i % 3], ("vn_resin3", "vn_vat2", "vn_acid")[i % 3], TRIM)
        if i in (0, 2, 3):
            eggs(b, x + (rx * 0.66 if i != 3 else -rx * 0.6), y, z + 8, 3, 3.6, 5)
    for x, z in ((-2, 62), (14, 78), (2, 106), (10, 128)):
        pore(b, x, z, 4, 6, "vn_yolk")
    mouth(b, 6, 8, 25)
    for x in (-40, 44):
        limb(b, [(x, -20, G), (x * 0.9, -14, 18), (x * 0.6, -4, 34)], 5, 4, "vn_flesh", "vn_ridge")
    b.cut(-14)
    b.cut(-2)
    b.cut(10)
    return b


def h_sponge():
    """Vents: a bundle of tubes breathing warm air."""
    b = start(False, 156, 43)
    P = [(-38, -18, 13, 44), (-12, -26, 12, 34), (16, -20, 14, 58), (42, -14, 12, 40), (-26, 0, 15, 84), (4, 0, 15, 102), (36, 10, 15, 88), (-42, 18, 12, 70), (-12, 22, 15, 128), (18, 26, 13, 140)]
    for i, (x, y, r, h) in enumerate(P):
        s = hide(b, PAINT, TRIM, None, "vn_deep") if i % 3 else hide(b, "vn_flesh3", "vn_flesh", "vn_vein2")
        grow(b, x, y, G, h, lambda t, r=r: r * (0.8 + 0.1 * math.sin(t * 9) + 0.3 * t ** 4), s, 8, 0.05, 0.06)
        b.tube(x, y, h - 14, h + 6, r * 0.78, 0)
        b.tube(x, y, h - 15, h - 13, r * 0.78, ("vn_ember", "vn_vat2", "vn_yolk")[i % 3])
        for a in range(40):                                 # a frilled lip
            q = a * math.tau / 40
            rr = r * 1.18
            b.put(x + math.cos(q) * rr - 1, x + math.cos(q) * rr + 1, y + math.sin(q) * rr - 1, y + math.sin(q) * rr + 1, h - 2, h + 3 + a % 3, "vn_tendon")
        if h > 50 and i != 9:
            pore(b, x + 2, h * 0.62, 3.6, 5.6, LIT[i % 5])
    mouth(b, 3, 7, 22)
    b.cut(-10)
    b.cut(10)
    return b


# --------------------------------------------------------------------- low

def hl_blisters():
    """Resin blisters over sleeping rooms, something curled in each."""
    b = start(True, 74, 47)
    grow(b, 0, 2, G, 34, lambda t: 56 - 12 * t * t, hide(b, "vn_flesh", "vn_flesh2", None, "vn_ridge"), 6, 0.0, 0.03)
    X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
    keep = (np.abs(X) / 57.0) ** 4 + (np.abs(Y - 2) / 31.0) ** 4 <= 1
    b.g[~keep] = 0
    b.g[:, :, G:32][keep & (b.g[:, :, 10] == 0)] = b.m("vn_flesh2")
    t, r = hide(b, "vn_flesh", "vn_flesh2", "vn_vein2", "vn_ridge")(b.sx, 40, 0, 0)
    for i in range(b.sx):
        for k in range(G, 32):
            y = front(b, i - b.ox, k)
            if y is not None and y < 0:
                b.g[i, y + b.oy - r[i, k]:y + b.oy + 2, k] = t[i, k]
    for i, (x, y, r) in enumerate(((-36, 0, 18), (0, 8, 20), (36, -1, 18), (-18, -17, 9), (17, -18, 9), (-16, 24, 8), (22, 26, 7))):
        b.ball(x, y, 33, r, r, r * 0.95, "vn_resin2")
        b.ball(x, y, 34, r * 0.94, r * 0.94, r * 0.95, "vn_resin")
        b.ball(x - r * 0.2, y - r * 0.1, 34.5, r * 0.72, r * 0.72, r * 0.95, "vn_resin3")
        if r > 15:                                          # who sleeps in it
            b.ball(x + 1, y + 1, 36, r * 0.5, r * 0.36, r * 0.95, "vn_young")
            b.ball(x + r * 0.34, y - r * 0.2, 36, r * 0.24, r * 0.24, r * 0.9, "vn_young")
        for a in range(0, 360, 6):
            q = math.radians(a)
            b.put(x + math.cos(q) * r, x + math.cos(q) * r + 2, y + math.sin(q) * r, y + math.sin(q) * r + 2, 30, 37, "vn_ridge")
    for x in (-36, 36):
        pore(b, x, 17, 6, 8, "vn_resin3", drip=6)
    mouth(b, 0, 8, 22)
    return b


def hl_comb():
    """A honey store: every cell on the roof full, some closed with wax."""
    b = start(True, 66, 53)
    t, r = comb(b, PAINT, 15, 0.24, "vn_resin", 0.42)(114, 110, 0, 0)
    for i in range(112):
        x = i - 56
        e = (abs(x) / 56.0) ** 4
        y0, y1 = int(-29 + 8 * e), int(33 - 8 * e)
        top = int(41 - 4 * e + 2 * math.sin(i * 0.12))
        b.put(x, x + 1, y0, y1, G, top, "vn_deep")
        for k in range(top - G):
            b.g[x + b.ox, y0 - r[i, k] + b.oy:y0 + 2 + b.oy, G + k] = t[i, k]
        for j in range(y1 - y0):
            k = j + 44
            b.g[x + b.ox, y0 + j + b.oy, top - 5:top - 2 + r[i, k] * 5] = t[i, k]
    for x, y in ((-34, 12), (24, -6)):                       # the ones who fill it
        blob(b, x, y, 47, 6, 4, 4, "vn_shell", "vn_shell2")
        b.ball(x + 7, y, 48, 3, 3, 3, "vn_shell2")
        for q in (-1, 1):
            for l in (-4, 0, 4):
                b.bar((x + l, y + q * 3, 47), (x + l * 1.6, y + q * 8, 44), "vn_edge")
    mouth(b, 2, 9, 24)
    return b


def hl_tents():
    """Skins stretched over tusks: a market of one stall holder."""
    b = start(True, 76, 59)
    for i, (x, c, d) in enumerate(((-37, PAINT, TRIM), (0, "vn_flesh3", "vn_flesh"), (37, PAINT, TRIM))):
        top = 62 - abs(i - 1) * 9
        H = {}
        for a in range(-19, 20):
            for j in range(-28, 32):
                s = max(abs(a) / 19.0, abs(j - 2) / 31.0)
                rad = math.hypot(a / 19.0, (j - 2) / 31.0)
                h = 24 + (top - 24) * max(1 - rad * 0.94, 0) ** 1.6
                if rad < 1.12:
                    q = (math.atan2(j - 2, a) / math.tau * 8) % 1
                    b.put(x + a, x + a + 1, j, j + 1, h - 3, h, "vn_bone2" if q < 0.07 else (d if int(math.atan2(j - 2, a) / math.tau * 16) % 2 else c))
        b.put(x - 13, x + 13, -12, 24, G, 23, "vn_deep")
        b.put(x - 12, x + 12, -13, -12, 9, 20, ("vn_resin3", "vn_yolk", "vn_vat2")[i])
        for a in (-1, 1):
            limb(b, [(x + a * 18, -26, G), (x + a * 19, -30, 16), (x + a * 16, -25, 28)], 2.6, 1.6, "vn_bone", "vn_bone2")
        limb(b, [(x, 2, top - 6), (x + 2, 2, top + 6), (x + 5, 0, top + 12)], 2.4, 1, "vn_bone")
        b.put(x - 15, x + 15, -22, -17, G, 11, "vn_shell2")
        for k in range(6):
            b.ball(x - 12 + k * 5, -20, 12, 2.2, 2.2, 2.6, b.r.choice(("vn_egg", "vn_resin3", "vn_heart3", "vn_vat2", "vn_tendon")))
    return b


def hl_racks():
    """Hull plates grown in beds and cooling on racks of bone."""
    b = start(True, 72, 61)
    top = G + 30
    t = b.scales("vn_shell2", "vn_shell", "vn_rim", 10, "vn_edge")
    b.block(-55, 55, -27, 31, G, top, t)
    b.deck(-55, 55, -27, 31, top, hide(b, "vn_flesh2", "vn_deep", "vn_vein2"))
    for k, y in enumerate((-20, -2, 16)):
        for x in range(-52, 50, 21):
            c = b.r.choice((PAINT, TRIM, "vn_resin", PAINT, "vn_shell2"))
            hot = b.r.random() < 0.3
            for q in range(15):                             # a curved plate leaning back
                w = 9 - abs(q - 6) * 0.35
                b.put(x + 9 - w, x + 9 + w, y + q * 0.7, y + q * 0.7 + 2, top + 2 + q * 0.8, top + 4 + q * 0.8, "vn_ember" if hot and q < 5 else ("vn_edge" if q in (0, 14) else c))
            b.bar((x + 9, y - 1, top + 3), (x + 9, y + 9, top + 15), "vn_edge", 1)
        limb(b, [(-54, y - 2, top), (-54, y - 2, top + 8)], 2, 1.5, "vn_bone")
        limb(b, [(54, y - 2, top), (54, y - 2, top + 8)], 2, 1.5, "vn_bone")
        b.bar((-54, y - 2, top + 5), (54, y - 2, top + 5), "vn_bone2", 2)
    mouth(b, -30, 9, 24, "vn_ember")
    mouth(b, 30, 9, 24, "vn_ember")
    pore(b, 0, 16, 11, 9, "vn_ember", "vn_bone", drip=5)
    return b


def hl_baths():
    """Warm pools under the sky, a wall of fat round them."""
    b = start(True, 60, 67)
    grow(b, 0, 2, G, 32, lambda t: 80, hide(b, "vn_flesh3", "vn_flesh", None, "vn_ridge"), 0, 0, 0.0)
    X, Y = np.ogrid[-b.ox:b.sx - b.ox, -b.oy:b.sy - b.oy]
    a = np.arctan2(Y * 1.7, X * 1.0)
    keep = (np.abs(X) / 56.0) ** 3 + (np.abs(Y - 2) / 31.0) ** 3 <= 1 + 0.07 * np.sin(a * 9)
    b.g[:, :, G:][~keep] = 0
    t, r = hide(b, "vn_flesh3", "vn_flesh", "vn_vein2", "vn_ridge")(118, 70, 0, 0)
    z = G + 32
    for i in range(118):
        for j in range(70):
            if keep[i, j]:
                b.g[i, j, z - 4:z + r[i, j]] = t[i, j]
        for k in range(G, z - 4):
            y = front(b, i - b.ox, k)
            if y is not None and y < 10:
                b.g[i, y + b.oy:y + b.oy + 2, k] = b.m("vn_flesh" if (i // 7 + int(3 * math.sin(k * 0.3))) % 2 else "vn_flesh3")
    for i, (x, y, rx, ry) in enumerate(((-29, 5, 19, 14), (13, 10, 16, 12), (38, -5, 12, 13), (4, -14, 11, 7))):
        pool(b, x, y, z, rx, ry, ("vn_resin", "vn_vat", "vn_slime", "vn_resin")[i], ("vn_resin3", "vn_vat2", "vn_acid", "vn_yolk")[i], PAINT)
    for x, y in ((-36, 8), (17, 13)):                        # a bather
        b.ball(x, y, z - 1, 3.4, 3, 3.4, "vn_shell2")
        b.put(x - 2, x + 2, y - 3, y - 2, z, z + 1, "vn_vein")
    limb(b, [(-52, 18, z), (-46, 20, z + 16), (-34, 14, z + 22), (-30, 10, z + 15)], 3, 1.6, "vn_tendon2", "vn_tendon")
    mouth(b, -8, 8, 24)
    pore(b, 32, 16, 7, 8, "vn_vat2", drip=5)
    return b


def hl_burrow():
    """A mound of spat earth, round doors all over it."""
    b = start(True, 78, 71)
    X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5, np.arange(b.sy) - b.oy + 0.5, indexing="ij")
    H = np.zeros((b.sx, b.sy))
    for x, y, rx, ry, h in ((-26, 0, 33, 32, 50), (24, 2, 34, 31, 40), (2, 10, 30, 24, 62)):
        q = 1 - ((X - x) / rx) ** 2 - ((Y - y) / ry) ** 2
        H = np.maximum(H, h * np.clip(q, 0, 1) ** 0.42)
    n = b.noise(b.sx, b.sy, 4)
    for i in range(b.sx):
        for j in range(b.sy):
            h = int(H[i, j] + (n[i, j] - 0.5) * 7)
            if H[i, j] > 4:
                b.g[i, j, G:h] = b.m("vn_resin2")
                for k in range(G, h):
                    if (k + int(n[i, j] * 9)) % 9 < 2:
                        b.g[i, j, k] = b.m(TRIM)
                    elif n[i, j] > 0.55:
                        b.g[i, j, k] = b.m(PAINT)
    for i, (x, z, r) in enumerate(((-40, 18, 5), (-22, 36, 6), (24, 30, 5.5), (42, 16, 5), (4, 48, 5), (-12, 20, 4), (18, 14, 4))):
        pore(b, x, z, r, r * 1.35, LIT[i % 5] if i != 5 else None, "vn_bone", drip=5 if i % 3 == 0 else 0)
    mouth(b, 3, 8, 22)
    for x, y, h in ((-26, 0, 52), (26, 4, 42)):              # chimneys
        b.tube(x, y, h - 6, h + 12, 6, "vn_resin2", 4)
        b.tube(x, y, h + 4, h + 13, 2.6, 0)
        b.tube(x, y, h + 3, h + 5, 2.6, "vn_ember")
    return b


def hl_maw():
    """A flower that isn't: petals wide open, a throat in the middle."""
    b = start(True, 72, 73)
    grow(b, 0, 2, G, 26, lambda t: 28 + 6 * t, hide(b, "vn_flesh", "vn_flesh2", "vn_vein2", "vn_ridge"), 9, 0.07, 0.05)
    X, Y = np.meshgrid(np.arange(b.sx) - b.ox + 0.5, np.arange(b.sy) - b.oy + 0.5, indexing="ij")
    d = np.hypot(X / 56.0, (Y - 1) / 32.5)
    a = np.arctan2((Y - 1) / 32.5, X / 56.0) / math.tau * 9
    f = np.abs((a % 1) - 0.5) * 2                            # 0 in the middle of a petal
    edge = 1 - 0.32 * f ** 2.4
    H = 30 + 13 * np.sin(np.clip(d, 0, 1) * 2.7) - 5 * f
    for i in range(b.sx):
        for j in range(b.sy):
            if d[i, j] < edge[i, j]:
                h = int(H[i, j])
                c = "vn_bone" if d[i, j] > edge[i, j] - 0.05 else (TRIM if f[i, j] < 0.07 or f[i, j] > 0.93 else (PAINT if d[i, j] > 0.44 else "vn_heart"))
                if 0.5 < d[i, j] < 0.86 and (int(d[i, j] * 40) + int(a[i, j])) % 6 == 0 and f[i, j] < 0.5:
                    c = "vn_tendon"
                b.g[i, j, h - 4:h] = b.m(c)
    pool(b, 0, 2, 36, 17, 11, "vn_resin3", "vn_yolk", "vn_heart3")
    for k in range(18):                                     # teeth round the throat
        q = k * math.tau / 18
        x, y = math.cos(q) * 19, 2 + math.sin(q) * 12.5
        limb(b, [(x, y, 36), (x * 0.9, 2 + (y - 2) * 0.9, 44)], 1.6, 0.7, "vn_bone")
    mouth(b, 0, 8, 20)
    return b


def hl_barnacles():
    """Workers' lodgings: barnacles on a rock, each with a lid."""
    b = start(True, 76, 79)
    b.block(-54, 54, -26, 31, G, G + 14, hide(b, "vn_shell2", "vn_shell", None, "vn_edge"))
    P = [(-40, -10, 15, 34), (-10, -13, 16, 28), (22, -11, 15, 36), (45, -8, 11, 24), (-26, 12, 16, 44), (6, 12, 17, 50), (37, 13, 16, 42), (-48, 18, 9, 30)]
    for i, (x, y, r, h) in enumerate(P):
        s = b.ribs(*((PAINT, TRIM), ("vn_bone", "vn_bone2"), ("vn_flesh3", "vn_flesh"))[i % 3], 5, "vn_deep")
        grow(b, x, y, G + 4, h, lambda t, r=r: r * (1 - 0.42 * t), s, 10, 0.06, 0.02)
        b.tube(x, y, h - 2, h + 8, r * 0.44, 0)
        b.tube(x, y, h - 4, h - 2, r * 0.44, LIT[i % 5])
        if i % 3 == 1:                                      # its lid half shut
            b.put(x - r * 0.42, x, y - r * 0.42, y + r * 0.42, h + 1, h + 3, "vn_shell2")
        if y < 0:
            pore(b, x, 19, 4, 6.5, LIT[(i + 2) % 5], "vn_bone2")
    return b


HOUSES = (("spires", h_spires), ("comb", h_comb), ("ribs", h_ribs), ("clutch", h_clutch), ("shell", h_shell), ("kiln", h_kiln), ("beetle", h_beetle), ("horns", h_horns),
    ("shelves", h_shelves), ("sponge", h_sponge),
    ("low_blisters", hl_blisters), ("low_comb", hl_comb), ("low_tents", hl_tents), ("low_racks", hl_racks), ("low_baths", hl_baths), ("low_burrow", hl_burrow),
    ("low_maw", hl_maw), ("low_barnacles", hl_barnacles))
