"""The Storm ray, and the storm country it feeds in.

Its body and both wings are one skin that is never cut into joints:
godot/src/art/bent.gd bends it along its span as it flies, so a wingbeat runs
out to the tips without a seam. The rest are loose parts the game poses itself
(godot/src/art/limbs.gd). Front at +x, back at +z.

    skin             wings and body, lying flat
    jaw              the lower jaw, a tray of light behind baleen
    eye, eye_x       and one that is shut
    horn, horn_x     a scoop beside its mouth, straight: bent like the skin; cut short
    tail_a, tail_b, tail_x           lengths of its tail, plain, lit, cut through
    tail_tip         the forked blade at its end
    bust             its head alone, for a wall
    spire_K, _h, _c, _ch, _r   storm spires: iron rock with lightning glass in
                     it; h: charged, c: cracked, r: down
    rod, rod_x       the bait: a lightning mast, and what is left of it
    wreck, roost, scar   the three signs
    scorch_K, shard_K, blade

Style (Angus: the Stiltwalker and the Storm ray are the bar): dark hide in few
tones, long flowing lines, one glow. Its colours are a book of their own
(voxlib.py BOOKS); the first six are its veins, which the game lights one by one.

    python3 art/voxel/pipeline/giant_ray.py [part ...] [--fast]
"""
import math
import sys

import numpy as np

import voxlib
from finer import V, noise3
from giant_worm import tube

HIDE, HIDE2, HIDE3, RIM, LINE, EDGE = "ry_hide", "ry_hide2", "ry_hide3", "ry_rim", "ry_line", "ry_edge"
BELLY, BELLY2, GLOW, GLOW2, GLOW3 = "ry_belly", "ry_belly2", "ry_glow", "ry_glow2", "ry_glow3"
BONE, BONE2, RAW, RAW2 = "ry_bone", "ry_bone2", "ry_raw", "ry_raw2"
ROCK, ROCK2, ROCK3, ROCK4, GLASS, GLASS2, CHAR = "ry_rock", "ry_rock2", "ry_rock3", "ry_rock4", "ry_glass", "ry_glass2", "ry_char"
SPAN = 160.0                   # half its width
K = SPAN / 212.0               # from the design's own measure (giants.py ray())
MID = 12.5                     # height of its middle line in the skin
CELL = 0.64                    # the skin's cells, in voxels: a sheet has no room for half ones
SKIN = (177.0, 330.0, 36.0)      # as fine as a sheet of 16384 holds
BARB0, BARB_GAP, BARBS = 36.0, 12.4, 10          # where its fin rays end: the first, how far apart, how many
SHIFT = -2.0                   # its middle, ahead of the skin model's
VEINS = ((0.12, 0.30, 0.97), (0.32, 0.56, 0.93), (0.55, 0.82, 0.86))        # where each starts and ends, front to back, and how far out


class Fine(V.Model):
    """finer.Model with cells of another size than half a voxel."""

    def __init__(self, sx, sy, sz, cell):
        voxlib.Model.__init__(self, int(round(sx / cell)), int(round(sy / cell)), int(round(sz / cell)))
        self.cell = cell
        self.extra["fine"] = cell
        self.soft = False

    def _grid(self):
        x, y, z = voxlib.Model._grid(self)
        return x * self.cell, y * self.cell, z * self.cell

    def bar(self, a, b, r, mat, r2=None):
        a, b = np.asarray(a, float), np.asarray(b, float)
        c = self.cell
        half = np.array((self.sx, self.sy, 0.0)) * c * 0.5
        far = max(r, r if r2 is None else r2) + 1.0
        lo = np.maximum(np.floor((np.minimum(a, b) - far + half) / c), 0).astype(int)
        hi = np.minimum(np.ceil((np.maximum(a, b) + far + half) / c), self.g.shape).astype(int)
        if (hi <= lo).any():
            return self
        X, Y, Z = ((np.arange(p, q) + 0.5) * c - h for p, q, h in zip(lo, hi, half))
        X, Y, Z = X[:, None, None], Y[None, :, None], Z[None, None, :]
        v = b - a
        t = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1] + (Z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
        d2 = (X - a[0] - t * v[0]) ** 2 + (Y - a[1] - t * v[1]) ** 2 + (Z - a[2] - t * v[2]) ** 2
        rr = r if r2 is None else r + (r2 - r) * t
        self.g[tuple(slice(p, q) for p, q in zip(lo, hi))][d2 <= rr * rr] = V.M[mat]
        return self


# ---------------------------------------------------------------- the skin


def edges(y):
    """At y out along the span: leading and trailing edge, half thickness."""
    t = np.clip(np.abs(y) / SPAN, 0, 1)
    lead = 74 * (1 - t ** 1.7) + 12 * np.sin(t * np.pi) - 62 * t ** 2.4
    trail = -78 * (1 - t) ** 0.8 - 76 * t ** 1.4 + 26 * np.sin(t * np.pi) - 10 * t
    return lead * K, np.minimum(trail, lead - 4) * K, (21 * (1 - t) ** 1.25 + 2.6) * K


def vein_at(k, y):
    """x of vein k at y out."""
    u0, u1, far = VEINS[k]
    a, b, _ = edges(y)
    t = np.clip((np.abs(y) - 13) / (SPAN * far - 13), 0, 1)
    return a + (b - a) * (u0 + (u1 - u0) * t ** 1.4)


def bump(d, w):
    return np.exp(-(d / w) ** 2)


def ray_at(x, y, u):
    """Which of its fin rays a place lies by: 0 at the first barb, 1 at the
    next. They leave the shoulder forward and fan out to the trailing edge."""
    return (np.abs(y) * (1 + 0.60 * np.clip(1 - u, 0, 1)) - BARB0) / BARB_GAP


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def skin():
    m = Fine(*SKIN, CELL)
    X, Y, Z = m._grid()
    X = X + SHIFT
    x, y = np.broadcast_arrays(X[:, :, 0], Y[:, :, 0])
    B = np.abs(y)
    lead, trail, th = edges(y)
    u = (lead - x) / np.maximum(lead - trail, 1.0)                     # 0 at the leading edge, 1 at the trailing
    n = noise3((m.sx, m.sy, 1), 26, 4)[:, :, 0]
    f = ray_at(x, y, u)
    off = np.abs(f - np.round(f)) * 2                                  # 0 on a fin ray, 1 halfway to the next
    on_ray = smooth(u, 0.30, 0.62) * smooth(B, 24, 40)
    sag = np.sqrt(np.clip(1 - (1 - off) ** 2, 0, 1))                   # the membrane hangs between them, and is cut back there
    scallop = 7.5 * sag * smooth(B, 26, 40) * (1 - 0.45 * B / SPAN)
    wing = (u >= 0) & (x >= trail + scallop) & (B < SPAN)
    nose = np.sqrt(np.clip(1 - np.clip(1 - u / 0.16, 0, 1) ** 2, 0, 1))             # rounded in front, thin behind
    prof = th * nose * np.cos(np.pi / 2 * np.clip((u - 0.16) / 0.84, 0, 1)) ** 0.8 + 0.9
    top = np.where(wing, prof, -99.0)
    bot = np.where(wing, -prof * 0.72 - 0.5, 99.0)
    top = top - np.where(wing, 0.9 * sag * on_ray, 0) + np.where(wing, bump(off, 0.24) * on_ray * 1.3, 0)
    # the head: broad and low, and the back that runs from it into the tail
    q = np.abs((x - 42) / 40.0) ** 2.3 + (B / np.interp(x, [30, 60, 82], [35.0, 32.0, 27.0])) ** 2.2
    head = 16.0 * np.clip(1 - q, 0, 1) ** 0.5
    top = np.where(q < 1, np.maximum(top, head), top)
    bot = np.where(q < 1, np.minimum(bot, -head * 0.62), bot)
    lip = np.clip(1 - np.abs((x - 64) / 21.0) ** 2.2 - (B / 27.5) ** 2.4, 0, 1) ** 0.5 * 14.8      # a smooth plate over the mouth
    top = np.maximum(top, np.where(lip > 0, lip, -99))
    bot = np.where(lip > 0, np.minimum(bot, -lip * 0.12), bot)
    trunk_w = np.interp(x, [-86, -60, -30, 10, 40, 56], [8.4, 11.5, 19.0, 28.0, 24.0, 14.0])
    trunk_h = np.interp(x, [-86, -60, -30, 10, 40, 56], [8.4, 10.8, 15.0, 18.6, 16.4, 12.0])
    tq = B / trunk_w
    on = (tq < 1) & (x > -86) & (x < 56)
    back = np.where(on, trunk_h * np.clip(1 - tq ** 2, 0, 1) ** 0.62, 0)
    top = np.where(on, np.maximum(top, back), top)
    bot = np.where(on, np.minimum(bot, -trunk_h * 0.62 * np.sqrt(np.clip(1 - tq ** 2.2, 0, 1))), bot)
    solid = top > bot
    # what stands off its back: long muscles either side of the spine, the ribs the veins lie in
    along = (x > -84) & (x < 52)
    mus = np.interp(x, [-84, -40, 5, 30, 52], [3.2, 6.0, 9.5, 9.0, 6.0])
    top = top + np.where(along, bump(B - mus, mus * 0.42) * 1.6 - bump(B, 1.5) * 1.1, 0)
    slope = 1.0 / np.sqrt(1 + np.gradient(vein_at(1, y[0]), CELL) ** 2)[None, :]
    ribs = []
    for k in range(3):
        far = VEINS[k][2] * SPAN
        d = (x - vein_at(k, y)) * slope
        fade = smooth(B, 15, 34) * np.clip((far - B) / 14, 0, 1)
        wd = np.interp(B, [13, far], [5.2, 2.0])
        # a rounded rib with a furrow along both sides
        top = top + np.where(wing, (bump(d, wd) * np.interp(B, [13, far], [3.4, 1.3]) - bump(np.abs(d) - wd * 2.0, wd * 0.6) * np.interp(B, [13, far], [1.1, 0.3])) * fade, 0)
        ribs.append((d, wd, far))
    top = top + bump(B - np.interp(x, [30, 80], [21.5, 15.0]), 3.0) * 2.6 * smooth(x, 34, 46) * (1 - smooth(x, 68, 78))          # brows
    pits = np.hypot((x - 68) / 1.45, B - 31)
    Zc = Z - MID
    body = solid[:, :, None] & (Zc <= top[:, :, None]) & (Zc >= bot[:, :, None])
    # hide: one dark tone, shaded by how it is built, with a few long pale streaks
    tone = np.full(x.shape, V.M[HIDE2], np.uint8)
    tone[wing & (B > 24) & (off < 0.30) & (on_ray > 0.25)] = V.M[HIDE]
    tone[wing & (B > 24) & (off > 0.80) & (on_ray > 0.55)] = V.M[HIDE3]
    tone[wing & (B > 30) & (x < trail + scallop + 2.2)] = V.M[HIDE3]
    tone[wing & (B > 30) & (off < 0.12) & (u > 0.62)] = V.M[LINE]
    tone[(tq < 0.92) & along] = V.M[HIDE]
    tone[(tq < 0.92) & along & (np.abs(B - mus * 1.75) < mus * 0.16)] = V.M[HIDE3]
    tone[(np.abs(B - mus) < mus * 0.13 + 0.2 * n) & (x > -78) & (x < 14)] = V.M[LINE]
    for k, (d, wd, far) in enumerate(ribs):
        a = np.abs(d)
        near = wing & (B > 15) & (B < far)
        tone[near & (a < wd * 1.5)] = V.M[HIDE]
        tone[near & (a > wd * 1.5) & (a < wd * 2.3) & (B > 24)] = V.M[HIDE3]
        root = smooth(B, 15, 30)                                       # it rises out of the shoulder
        c = np.interp(B, [13, far * 0.35, far], [1.15, 1.05, 0.42]) * root
        for i in range(7):                                             # each branches back towards the trailing edge, ever finer
            y0 = 26 + (far - 34) * (i / 7.0) ** 0.9
            ln = (24.0 - 13.0 * i / 7) * (1.0 if k < 2 else 1.15) * (1 + 0.18 * math.sin(i * 2.7 + k))
            t = (B - y0) / ln
            fx = vein_at(k, y0) - ln * (0.62 * t + 0.42 * t * t) + 0.7 * np.sin(t * 7 + i)
            br = wing & (t > 0) & (t < 1) & (np.abs(x - fx) < 1.0 * np.clip(1 - t, 0, 1) ** 0.7 + 0.12)
            tone[br] = V.M["ry_halo%d" % (k + 1)]
            top[br] += 0.35
        tone[near & (a < c * 2.0 + 0.30 * root)] = V.M["ry_halo%d" % (k + 1)]
        tone[near & (a < c)] = V.M["ry_vein%d" % (k + 1)]
    front = (x > 54) & (lip > 0)
    tone[front] = V.M[HIDE]
    snout = np.abs(B - 6.5 * (1 - ((x - 54) / 34.0) ** 2))              # two folds that run in to a point over its mouth
    tone[(snout < 0.9) & (x > 40) & (x < 80) & (B < 9)] = V.M[HIDE3]
    tone[front & (lip < 5.2) & (x > 60)] = V.M[LINE]
    tone[front & (lip < 3.4) & (x > 60)] = V.M[BONE2]
    tone[(np.abs(B - np.interp(x, [30, 80], [21.5, 15.0])) < 1.0) & (x > 46) & (x < 74)] = V.M[LINE]
    tone[pits < 8.0] = V.M[HIDE3]
    tone[pits < 6.2] = V.M[RIM]
    for i in range(5):                                                  # gill slits, a glow deep in them
        gx = 33 - i * 5.0
        g = np.abs(x - gx - (B - 24) * 0.45) < 0.9 - 0.08 * i
        tone[g & (B > 20.5) & (B < 28 - 0.6 * i)] = V.M[RIM]
        tone[g & (B > 22) & (B < 26.5 - 0.6 * i) & (np.abs(x - gx - (B - 24) * 0.45) < 0.42)] = V.M[GLOW3]
        top[g & (B > 20.5) & (B < 28)] -= 0.8
    body &= (Zc <= top[:, :, None])
    body |= solid[:, :, None] & (Zc <= top[:, :, None]) & (Zc >= bot[:, :, None])
    idx = np.broadcast_to(tone[:, :, None], body.shape)
    m.g[body] = idx[body]
    under = body & (Zc < np.minimum(bot + 1.7, -0.6)[:, :, None])
    btone = np.where((off < 0.22) & (B > 24), V.M[BELLY], V.M[BELLY2]).astype(np.uint8)
    btone[B <= 24] = V.M[BELLY]
    btone[(u > 0.84) & (B > 24)] = V.M[HIDE]
    btone[(u < 0.08) & (B > 24)] = V.M[HIDE]
    for k, (d, wd, far) in enumerate(ribs):                             # the veins show through its thin underside
        near = wing & (B > 26) & (B < far)
        btone[near & (np.abs(d) < 1.7)] = V.M["ry_halo%d" % (k + 1)]
    for i in range(5):
        g = np.abs(x - (26 - i * 6.5) + (B - 14) * 0.3) < 1.1
        btone[g & (B > 9) & (B < 20)] = V.M[GLOW2]
    bi = np.broadcast_to(btone[:, :, None], body.shape)
    m.g[under] = bi[under]
    m.fill(body & (Zc < 0.4) & (np.abs((X - 62) / 19) ** 2.6 + (np.abs(Y) / 24.5) ** 2.6 < 1), GLOW2)          # behind its lip, its throat
    for i in range(13):                                                 # its spine: small bone blades, lying back
        t = i / 12.0
        bx = 34 - 112 * t
        h = float(np.interp(bx, [-86, -60, -30, 10, 40], [8.4, 10.8, 15.0, 18.6, 16.4]))
        g = 0.62 + 0.55 * math.sin(math.pi * min(1.0, t * 1.15 + 0.12))
        tube(m, [(bx + 2.5 - SHIFT, 0, MID + h - 2.6), (bx - 1.5 * g - SHIFT, 0, MID + h + 1.0 * g), (bx - 7.5 * g - SHIFT, 0, MID + h + 3.6 * g)], [2.3 * g, 1.7 * g, 0.45], [BONE2, BONE2, BONE], n=14)
    ys = np.linspace(20, SPAN - 1, 60)                                  # a horny edge along the front, thinner outwards
    ex = np.array([float(edges(np.array(v))[0]) for v in ys]) - 0.6 - SHIFT
    for s in (-1, 1):
        for i in range(59):
            r = float(np.interp(i, [0, 8, 59], [0.5, 1.7, 0.75]))
            m.bar((ex[i], s * ys[i], MID), (ex[i + 1], s * ys[i + 1], MID), r, BONE2 if i < 34 else BONE)
        for i in range(BARBS):                                          # every fin ray runs out into a barb
            by = BARB0 + BARB_GAP * i
            if by > SPAN - 4:
                break
            a, b, _ = (float(q) for q in edges(np.array(by)))
            g = 0.72 + 0.55 * by / SPAN
            tube(m, [(b + 9 - SHIFT, s * (by - 2.5), MID + 0.2), (b - 2 * g - SHIFT, s * (by + 1), MID + 0.8), (b - 10 * g - SHIFT, s * (by + 4.5), MID + 2.6), (b - 17 * g - SHIFT, s * (by + 9.5), MID + 5.2)], [1.9, 1.8, 1.25, 0.4], [LINE, LINE, BONE2, BONE], n=18)
        for bx, g in ((71, 0.62), (62, 0.85), (52, 1.0), (42, 0.8)):   # thorns along each brow
            by = float(np.interp(bx, [30, 80], [21.5, 15.0])) - 2.2
            j = int((by + SKIN[1] / 2) / CELL)
            h = MID + float(top[int((bx - SHIFT + SKIN[0] / 2) / CELL), j])
            tube(m, [(bx + 2 - SHIFT, s * by, h - 2.4), (bx - 2 * g - SHIFT, s * (by - 0.4), h + 1.2 * g), (bx - 8 * g - SHIFT, s * (by - 0.8), h + 3.4 * g)], [2.3 * g, 1.6 * g, 0.45], [BONE2, BONE2, BONE], n=14)
        P = [(24, 17, 12), (8, 21, 16.5), (-10, 25, 20), (-27, 27, 21.6)]                    # a long spine off each shoulder
        tube(m, [(q[0] - SHIFT, s * q[1], MID + q[2] - 4) for q in P], [3.2, 2.6, 1.6, 0.5], [HIDE, BONE2, BONE2, BONE], n=30)
        tx = float(edges(np.array(152.0))[0]) - 4 - SHIFT
        tube(m, [(tx, s * 151, MID), (tx - 16, s * 157.5, MID + 0.6), (tx - 34, s * 161, MID + 2.4), (tx - 50, s * 161.5, MID + 5)], [2.6, 2.3, 1.5, 0.45], [LINE, BONE2, BONE, BONE], n=24)       # and the tip a hook
    return m


# ------------------------------------------------------------- loose parts


def polar(m, ax):
    X, Y, Z = m._grid()
    return X, np.arctan2(Y, Z - ax), np.hypot(Y, Z - ax)


def hide(m, on, A, seed):
    n = noise3(m.g.shape, 11, seed)
    w = np.broadcast_to(np.sin(A * 6), on.shape) + (n - 0.5) * 0.3
    m.fill(on, HIDE2)
    m.fill(on & (np.abs(A) < 1.0), HIDE)
    m.fill(on & (w < -0.93), HIDE3)


def tail(kind):
    """A length of tail, thickest it ever gets; the game draws it smaller further out."""
    m = V.Model(34, 28, 32)
    X, A, R = polar(m, 14)
    r = 9.4 + 0.9 * np.clip(np.cos(A), 0, 1) ** 6                      # a low keel
    on = np.broadcast_to(np.maximum(np.abs(X) - 4.5, 0) ** 2 / 2.6 ** 2 + (R / r) ** 2 < 1, m.g.shape)          # short ends: long ones show as rings
    hide(m, on, A, 21)
    m.fill(on & (np.abs(A) > 2.3), BELLY2)
    m.fill(on & (np.abs(np.abs(A) - 1.25) < 0.10), LINE)               # a pale line down each flank
    if kind == "b":
        for s in (-1, 1):                                              # a light on each flank, and a thorn over the spine
            d = (X / 4.6) ** 2 + ((A - s * 1.25) / 0.30) ** 2
            m.fill(np.broadcast_to((d < 1) & (R < r + 0.5), m.g.shape) & (R > r - 2), GLOW2)
            m.fill(np.broadcast_to((d < 0.36) & (R < r + 0.5), m.g.shape) & (R > r - 2), GLOW)
        tube(m, [(4, 0, 22.5), (-2, 0, 25.6), (-12, 0, 29.6)], [2.8, 2.1, 0.5], [BONE2, BONE2, BONE], n=16)
    if kind == "x":
        m.fill(np.broadcast_to(X > 5.0, m.g.shape), 0)
        cut = on & (X > 3.0)
        m.fill(cut, RAW)
        m.fill(cut & np.broadcast_to(R < 6.0, on.shape), RAW2)
        m.fill(cut & np.broadcast_to(R < 2.6, on.shape), GLOW2)
    return m


def blade():
    """The end of the tail: two long bone tines, live between them. Its joint at x = -36."""
    m = V.Model(92, 58, 24)
    m.bar((-37, 0, 11), (-24, 0, 11), 7.4, HIDE2, r2=5.6)
    m.bar((-24, 0, 11), (-17, 0, 11), 5.6, HIDE, r2=3.4)
    m.bar((-28.6, 0, 11), (-28.3, 0, 11), 6.5, GLOW2)
    for s in (-1, 1):
        t = np.linspace(0, 1, 70)
        cx = -24 + 67 * t
        cy = s * (2.5 + 17.5 * np.sin(np.pi * np.clip(t * 0.90 + 0.02, 0, 1)) ** 0.75)
        cz = 11 + 2.5 * t
        for i in range(69):
            r = float(np.interp(t[i], [0, 0.12, 0.45, 1], [3.6, 4.0, 3.0, 0.5]))
            c = HIDE if t[i] < 0.22 else LINE if t[i] < 0.27 else BONE2 if t[i] < 0.62 else BONE
            m.bar((cx[i], cy[i], cz[i]), (cx[i + 1], cy[i + 1], cz[i + 1]), r, c)
            if 0.10 < t[i] < 0.86:                                     # the live edge, inside
                m.bar((cx[i], cy[i] - s * r * 0.80, cz[i] + 0.4), (cx[i + 1], cy[i + 1] - s * r * 0.80, cz[i] + 0.4), r * 0.42, GLOW2 if i % 14 < 3 else GLOW)
        for i in range(12, 60, 9):                                     # teeth down the outside, pointing back
            r = float(np.interp(t[i], [0, 0.12, 0.45, 1], [3.6, 4.0, 3.0, 0.5]))
            m.bar((cx[i], cy[i] + s * r * 0.5, cz[i]), (cx[i] - 6.5, cy[i] + s * (r + 3.2), cz[i] + 0.6), r * 0.55, BONE, r2=0.4)
    return m


def horn(cut=False):
    """A scoop beside its mouth, whole and straight: a deep, thin paddle, its
    root at y = -38. The game bends it (art/bent.gd). cut: the stump."""
    m = V.Model(20, 80, 32)
    X, Y, Z = m._grid()
    Y = -Y                                                             # the game's y runs the other way
    ax = 16.0
    t = np.clip((Y + 38) / 76, 0, 1)
    full = np.interp(t, [0, 0.06, 0.25, 0.5, 0.72, 0.88, 1], [0.62, 0.90, 1.0, 0.96, 0.74, 0.40, 0.03])
    d = (np.abs(X) / (7.4 * full + 0.2)) ** 2.2 + (np.abs(Z - ax) / (12.6 * full + 0.2)) ** 2.2
    on = np.broadcast_to((d < 1) & (np.abs(Y) < 38), m.g.shape)
    A = np.arctan2(X / 7.4, (Z - ax) / 12.6)
    m.fill(on, HIDE2)
    m.fill(on & (np.abs(A) < 0.8), HIDE)
    for k in (0.55, 1.35, 2.0):                                        # long folds that run out to the point
        m.fill(on & (np.abs(np.abs(A) - k) < 0.07) & (t > 0.05 + 0.1 * k) & (t < 0.80), HIDE3)
    m.fill(on & (np.abs(A) < 0.10) & (t > 0.12), LINE)
    m.fill(on & (np.abs(A) > 2.62) & (t > 0.16), BONE2)                # worn to bone along its lower edge
    grain = 0.05 * np.sin(A * 7) + 0.03 * np.sin(A * 17 + 1)           # and at the point, in streaks
    m.fill(on & (t + grain > 0.74), LINE)
    m.fill(on & (t + grain > 0.80), BONE2)
    m.fill(on & (t + grain > 0.90), BONE)
    if cut:
        ragged = -9 + 2.5 * np.sin(A * 5 + 1)
        m.fill(np.broadcast_to(Y > ragged, m.g.shape), 0)
        m.fill(on & (Y > ragged - 2.0) & (Y <= ragged), RAW)
        m.fill(on & (Y > ragged - 2.0) & (Y <= ragged) & (d < 0.5), GLOW3)
    return m


def jaw():
    """The lower jaw: hinge at x = -22. A tray with its light in it."""
    m = V.Model(62, 66, 24)
    X, Y, Z = m._grid()
    B = np.abs(Y)
    q = np.where(X > -8, np.abs((X + 8) / 36.0) ** 2.6, np.abs((X + 8) / 20.0) ** 3) + (B / 29.0) ** 2.6
    low = 11 - 9.5 * np.clip(1 - q, 0, 1) ** 0.45
    on = np.broadcast_to((q < 1) & (Z > low) & (Z < 11.5), m.g.shape)
    m.fill(on, HIDE2)
    m.fill(on & (Z < 5.5), BELLY)
    m.fill(on & (Z < 5.5) & (np.sin(X * 0.7 + B * 0.25) > 0.7), BELLY2)
    m.fill(on & (q > 0.80) & (Z > 9), LINE)
    m.fill(on & (q > 0.86) & (Z > 10.4), BONE2)
    well = (q < 0.76) & (Z > 7.0)
    m.fill(np.broadcast_to(well, m.g.shape), 0)
    m.fill(np.broadcast_to((q < 0.80) & (Z > 5.4) & (Z <= 7.0), m.g.shape) & (Z > low), GLOW2)
    m.fill(np.broadcast_to((q < 0.45) & (Z > 5.4) & (Z <= 7.0), m.g.shape), GLOW)
    for a in np.linspace(-1.22, 1.22, 17):                              # baleen round the front, leaning in
        c, s = math.cos(a), math.sin(a)
        p = np.array((-8 + 33.0 * abs(c) ** (2 / 2.6), 26.6 * math.copysign(abs(s) ** (2 / 2.6), s)))
        m.bar((p[0] - 1.0, p[1] * 0.97, 9), (p[0] - 2.6, p[1] * 0.93, 18.5 - 2 * abs(s)), 1.15, BONE, r2=0.6)
    return m


def eye(shut=False):
    """Low in a dark socket under a hood of hide, with a slit across it."""
    m = V.Model(26, 20, 18)
    X, Y, Z = m._grid()
    d = (X / 10.5) ** 2 + (Y / 7.0) ** 2 + ((Z - 6) / 6.2) ** 2
    m.fill(d < 1, HIDE)
    q = (X / 7.8) ** 2 + (Y / 4.3) ** 2
    m.fill((d < 1.02) & (q < 1.35) & (Z > 5), RIM)
    if shut:
        m.fill((d < 1) & (q < 1.35) & (Z > 5), HIDE3)
        m.fill((d < 1.02) & (np.abs(Y) < 0.6) & (np.abs(X) < 7.5) & (Z > 7), RIM)
    else:
        m.fill((d < 1.06) & (q < 1) & (Z > 5), GLOW2)
        m.fill((d < 1.10) & (q < 0.62) & (Z > 5), GLOW)
        m.fill((d < 1.14) & ((X / 6.4) ** 2 + (Y / 1.15) ** 2 < 1) & (Z > 5), RIM)
    return m


def bust():
    """Its head and shoulders, cut off the skin."""
    s = skin()
    X, Y, Z = s._grid()
    cut = (X + SHIFT < 14 + 0.010 * Y * Y) | (np.abs(Y) > 46)
    edge = (X + SHIFT < 17 + 0.010 * Y * Y) | (np.abs(Y) > 43.5)
    s.fill(edge & (s.g > 0), RAW)
    s.fill(np.broadcast_to(cut, s.g.shape), 0)
    m = Fine(84, 96, SKIN[2], CELL)
    i0 = int(round((12 - SHIFT) / CELL + s.sx / 2))
    j0 = (s.sy - m.sy) // 2
    part = s.g[i0:i0 + m.sx, j0:j0 + m.sy]
    m.g[:part.shape[0]] = part
    for k in range(3):                                                  # what is left of the veins still glows a little
        m.fill(np.isin(m.g, [V.M["ry_vein%d" % (k + 1)]]), GLOW2)
        m.fill(np.isin(m.g, [V.M["ry_halo%d" % (k + 1)]]), GLOW3)
    return m


# ------------------------------------------------------------- its country


def rockface(m, on, seed):
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 9, seed)
    bed = np.sin((Z + 0.22 * X + (n - 0.5) * 9) * 0.62)
    m.fill(on, ROCK2)
    m.fill(on & (bed > 0.15), ROCK)
    m.fill(on & (bed < -0.72), ROCK3)
    top = on.copy()
    top[:, :, :-1] &= ~on[:, :, 1:]
    m.fill(top & (n > 0.40), ROCK4)


def glass_line(m, pts, r, hot, on=None):
    """Lightning gone to glass along a line through the points."""
    tube(m, pts, list(np.linspace(r, r * 0.45, len(pts))), GLOW2 if hot else GLASS2, n=26)
    if hot:
        tube(m, [(p[0], p[1] - r * 0.5, p[2]) for p in pts], list(np.linspace(r * 0.62, r * 0.3, len(pts))), GLOW, n=26)
    else:
        tube(m, [(p[0], p[1] - r * 0.5, p[2] + 0.3) for p in pts], list(np.linspace(r * 0.5, r * 0.25, len(pts))), GLASS, n=26)


def spire(k, state=0, hot=False):
    """A tall splinter of iron rock that every storm strikes, forked like the
    lightning that made it. state 1: cracked; 2: down."""
    m = Fine(76, 56, 92 if state < 2 else 26, 0.67)
    X, Y, Z = m._grid()
    rng = np.random.default_rng(70 + k)
    n = noise3(m.g.shape, 12, 71 + k)
    s = 1 if k == 0 else -1
    on = np.zeros(m.g.shape, bool)
    cols = [(0, 2, 15, 12, 82, 0.05), (13, 5, 10, 9, 50, 0.17), (-13, 3, 10, 9, 38, -0.15), (4, -8, 9, 7, 26, 0.05), (-20, 8, 8, 7, 20, -0.2)]
    for i, (x, y, rx, ry, h, lean) in enumerate(cols):
        x, lean = x * s, lean * s
        if state == 2:
            h, x, y = 6 + 9 * rng.random(), x * 1.15, y * 1.1
        u = np.clip(Z / h, 0, 1)
        cx = x + lean * Z + 2.2 * np.sin(Z * 0.16 + i) * (state < 2)
        a = np.arctan2(Y - y, X - cx)
        q = np.hypot((X - cx) / rx, (Y - y) / ry) * (1 + 0.10 * np.cos(a * 5 + i))
        on |= (q + (n - 0.5) * 0.30 < 1 - 0.80 * u ** 1.25) & (Z < h)
    foot = np.hypot(X / 30.0, Y / 21.0) + (n - 0.5) * 0.4
    on |= (foot < 1) & (Z < 5 * (1.2 - foot))
    if state == 1:
        for h0, sl in ((44, 0.5), (24, -0.35)):
            c = np.abs(Z - h0 - sl * X - (n - 0.5) * 14) < 1.1
            on &= ~c
        on &= ~((Z > 62) & (X * s > -2 + (n - 0.5) * 10))
    rockface(m, on, 73 + k)
    if state < 2:
        def at(x, z):
            """On its face, towards the camera."""
            i = int(np.clip((x * s + 38) / m.cell, 0, m.sx - 1))
            col = np.nonzero(on[i, :, int(min(z / m.cell, m.sz - 1))])[0]
            return (x * s, (col[0] * m.cell - 28) if len(col) else 0.0, z)
        glass_line(m, [at(1.5, 78 if state == 0 else 58), at(3, 60), at(-1, 46), at(4, 32), at(0, 18), at(5, 4)], 2.1, hot)
        glass_line(m, [at(-1, 46), at(-7, 36), at(-11, 26), at(-15, 12)], 1.5, hot)
        glass_line(m, [at(4, 32), at(10, 26), at(14, 40), at(19, 46)], 1.4, hot)
        glass_line(m, [at(0, 18), at(-5, 10), at(-6, 3)], 1.2, hot)
        if state == 0:
            m.bar((3 * s, 2, 78), (5.4 * s, 2, 89), 2.0, GLOW if hot else GLASS, r2=0.5)
    for _ in range(8 + 16 * state):
        a, d = rng.random() * math.tau, rng.uniform(0.8, 1.0)
        r = rng.uniform(1.2, 2.6 + 1.2 * state)
        p = (math.cos(a) * 28 * d, math.sin(a) * 19 * d, r * 0.4)
        m.dot(*p, GLASS2 if rng.random() < 0.3 else ROCK2, r)
    return m


def rod(state=0):
    """The bait: a lightning mast on a tripod, coils round its middle. 1: melted."""
    m = V.Model(46, 42, 74 if not state else 24)
    if state:
        tube(m, [(0, 0, 0), (2, 0, 9), (9, -2, 15), (17, -4, 9), (19, -5, 3)], [2.4, 2.2, 1.9, 2.0, 2.6], "ry_copper2", n=22)
        for a in (0.5, 2.6, 4.7):
            m.bar((math.cos(a) * 15, math.sin(a) * 13, 1.2), (math.cos(a) * 4, math.sin(a) * 4, 5), 1.3, "gunmetal2")
        m.dot(-9, 6, 1.0, CHAR, 4.0)
        m.dot(0, 0, 1.5, GLOW3, 2.2)
        return m
    for a in (0.5, 2.6, 4.7):
        m.bar((math.cos(a) * 18, math.sin(a) * 16, 0), (math.cos(a) * 1.6, math.sin(a) * 1.6, 28), 1.4, "steel2", r2=1.1)
        m.dot(math.cos(a) * 18, math.sin(a) * 16, 1.0, "gunmetal2", 2.8)
    m.bar((0, 0, 4), (0, 0, 66), 1.3, "ry_copper", r2=0.8)
    for i in range(6):
        m.bar((0, 0, 30 + i * 3.4), (0, 0, 31.8 + i * 3.4), 5.4 - i * 0.45, "ry_copper")
        m.bar((0, 0, 31.8 + i * 3.4), (0, 0, 33.4 + i * 3.4), 3.0, GLOW3)
    m.dot(0, 0, 66, GLOW, 3.0)
    m.fill((np.hypot(m._grid()[0], m._grid()[1]) > 2.2) & (m.g == V.M[GLOW]), GLOW2)
    m.bar((-7, -7, 0), (-7, -7, 9), 5.0, "hazard")
    m.bar((-7, -7, 9), (-7, -7, 10), 4.2, "gunmetal2")
    m.dot(-7, -11.6, 6, "lamp_red", 1.0)
    return m


def wreck():
    """A survey glider brought down: burnt in three stripes, a barb left in it."""
    m = V.Model(112, 84, 42)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 8, 90)
    tilt = 8 + Y * 0.16 + X * 0.05
    fus = (np.hypot((Y + 2) / 8.0, (Z - tilt - 4) / 8.0) < np.interp(X, [-44, -30, 24, 46], [0.45, 0.9, 1.0, 0.25])) & (np.abs(X) < 46) & (Z > 0)
    m.fill(np.broadcast_to(fus, m.g.shape), "white2")
    m.fill(np.broadcast_to(fus & (np.abs(Y + 2) < 2.0), m.g.shape), "hazard")
    span = (np.abs(X - 4 + np.abs(Y) * 0.16) < 11 - np.abs(Y) * 0.07) & (np.abs(Z - tilt - 5) < 1.5) & (np.abs(Y) < 39) & (Z > 0)
    span = np.broadcast_to(span, m.g.shape) & ~((Y > 18 + 6 * n) & (X > 2 + 5 * n)) & ~((Y < -24) & (np.sin(X + n * 9) > 0.2))
    m.fill(span, "white")
    m.fill(span & (np.abs(np.abs(Y) - 30) < 2.4), "hazard")
    m.fill(np.broadcast_to((np.abs(X + 38) < 5) & (np.abs(Y + 2) < 17) & (np.abs(Z - tilt - 8) < 1.2), m.g.shape), "white2")
    m.bar((-38, -2, 9), (-44, -2, 25), 2.0, "white2", r2=1.4)
    for c in (-18, -2, 15):                                               # three lines, a wing's width apart
        q = np.abs(X - c - 0.35 * Y - (n - 0.5) * 7)
        m.fill((m.g > 0) & (q < 4.2), CHAR)
        m.fill((m.g > 0) & (q < 1.0), GLOW3)
    m.fill((m.g > 0) & (X > 26) & (X < 36) & (Z > tilt + 6), "dark")
    tube(m, [(8, 14, 12), (5, 17, 24), (-3, 22, 33), (-12, 26, 38)], [4.0, 3.2, 1.9, 0.5], [HIDE2, HIDE3, EDGE], n=20)       # a piece of it
    rng = np.random.default_rng(91)
    for _ in range(16):
        a, d = rng.random() * math.tau, rng.uniform(0.6, 0.95)
        m.bar((math.cos(a) * 48 * d, math.sin(a) * 36 * d, 0.6), (math.cos(a) * 48 * d + rng.uniform(-4, 4), math.sin(a) * 36 * d + rng.uniform(-4, 4), rng.uniform(1, 3)), 1.1, "white2" if rng.random() < 0.5 else CHAR)
    from giant_kraken import quarter
    return quarter(m, (112, 84, 42))


def roost():
    """A spire it has fed at for years: rubbed smooth and hung with old skin."""
    m = spire(1, 1)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 95)
    band = (Z > 20) & (Z < 44) & (m.g > 0)
    m.fill(band & (n > 0.35), GLASS2)
    m.fill(band & (n > 0.60), GLASS)
    for i, (x, z) in enumerate(((-9, 40), (0, 46), (8, 38), (14, 30))):
        tube(m, [(x, -7, z), (x - 1, -12, z - 8), (x + 1.5, -14, z - 18), (x, -15, z - 27)], [2.4, 3.0, 2.2, 0.6], [EDGE, HIDE, HIDE3][i % 3], n=16)
    return m


def scar():
    """Three lines burnt across the rock, side by side, the ground in them gone to glass."""
    m = V.Model(150, 74, 7)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 13, 96)
    far = np.clip(1.15 - np.abs(X) / 72, 0, 1)
    for c in (-23, 0, 23):
        d = np.abs(Y - c - 0.05 * X - (n - 0.5) * 9)
        m.fill((d < 6.5 * far) & (Z < 1.0), CHAR)
        m.fill((d < 4.4 * far) & (Z < 1.6 + 2 * n), GLASS2)
        m.fill((d < 2.0 * far) & (Z < 1.2 + 3 * n), GLASS)
        m.fill((d < 0.7 * far) & (Z < 1.6 + 3 * n), GLOW3)
    return m


def scorch(k):
    m = V.Model(56, 56, 3)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 100 + k)
    a, r = np.arctan2(Y, X), np.hypot(X, Y)
    e = 13 + 11 * np.abs(np.sin(a * (2.5 + k) + k)) ** 5 + (n - 0.5) * 12
    m.fill(np.broadcast_to((r < e) & (Z < 0.6), m.g.shape), CHAR)
    m.fill(np.broadcast_to((r < e * 0.5) & (Z < 1.0), m.g.shape) & (n > 0.45), GLASS2)
    for i in range(5 + k):
        b = i * math.tau / (5 + k) + 0.4 * k
        q = r * np.abs(np.sin((a - b) * 0.5)) * 2
        m.fill(np.broadcast_to((q < 1.0) & (np.cos(a - b) > 0) & (r < 14 + 9 * ((i * 7 + k) % 3) / 2) & (Z < 1.0), m.g.shape), GLASS2 if i == 0 else ROCK3)
    return m


def shard(k):
    m = V.Model(16, 12, 12)
    rng = np.random.default_rng(110 + k)
    a, b = rng.normal(0, 1, 3) * (5, 3, 2) + (0, 0, 5), rng.normal(0, 1, 3) * (5, 3, 2) + (0, 0, 5)
    m.bar(a, b, 2.6 if k < 2 else 1.7, [ROCK2, ROCK3, GLASS2, GLASS][k], r2=1.0)
    m.dot(0, 0, 5, [ROCK, ROCK4, GLASS, GLOW2][k], 2.0)
    m.fill(np.broadcast_to(m._grid()[2] < 0.5, m.g.shape), 0)
    return m


PARTS = {"skin": skin, "jaw": jaw, "eye": eye, "eye_x": lambda: eye(True), "horn": horn, "horn_x": lambda: horn(True),
         "tail_a": lambda: tail("a"), "tail_b": lambda: tail("b"), "tail_x": lambda: tail("x"), "blade": blade, "bust": bust,
         "rod": rod, "rod_x": lambda: rod(1), "wreck": wreck, "roost": roost, "scar": scar}
for _k in range(2):
    for _n, _a in (("", (0, False)), ("_h", (0, True)), ("_c", (1, False)), ("_ch", (1, True)), ("_r", (2, False))):
        PARTS["spire_%d%s" % (_k, _n)] = lambda k=_k, a=_a: spire(k, *a)
PARTS.update({"scorch_%d" % k: (lambda k=k: scorch(k)) for k in range(3)})
PARTS.update({"shard_%d" % k: (lambda k=k: shard(k)) for k in range(4)})
LIMBS = ("skin", "jaw", "eye", "horn", "tail", "blade", "bust")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args:
            continue
        m = make()
        m.soft = False
        m.book = "ray"
        if not n.startswith(LIMBS):
            m.extra["true_shade"] = True
        for ax in range(3):                                            # nothing may be cut off at the edge of its box
            for side in (0, -1):
                if not (ax == 2 and side == 0) and np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        m.export("vx_gb_ray_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", (m.sx + 2) * (m.sz + 1))


if __name__ == "__main__":
    main()
