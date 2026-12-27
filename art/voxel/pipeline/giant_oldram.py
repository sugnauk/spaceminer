"""The Old Ram in parts (godot/src/galaxy/deep/ram_body.gd strings them along a
line and turns them): a whale as long as four big ships, with a slab of bone
grown over its brow from all it has run down.

    seg_0..7   its trunk, cut across. All eight come out of one shape and one
               skin, so where it lies straight no cut shows; each reaches in under
               the one before it, so where it bends none gapes either.
    head, jaw  its head; the jaw's hinge is at its rear end
    ram_0..2   the bone: whole, cracked, broken
    vein_0..2  the light in the three great grooves of its left side (the right is
               the same, mirrored); vein_<n>_x burst
    fin, fluke its flipper (left, mirrored for the right) and its tail
    spear, cord, float   a harpoon, a length of its line, and what the line ends in
    rock_0..2  stone adrift
    bit_0..1   chips of bone; rag_0..1 of hide

Everything is measured in cells: s back from its snout, A round it from its
spine, R out from its middle line. The design is panel A of the big-ship
sketches (Angus, 2026-12-27).

    python3 art/voxel/pipeline/giant_oldram.py [part ...] [--fast]
"""
import math
import os
import sys

import numba as nb
import numpy as np

import voxlib as V

HIDE, HIDE2, HIDE3, FOLD, PALE = "om_hide", "om_hide2", "om_hide3", "om_hide4", "om_pale"
BELLY, BELLY2, SCAR, SCAR2 = "om_belly", "om_belly2", "om_scar", "om_scar2"
BONE, BONE2, BONE3, BONE4, BARN, BARN2 = "om_bone", "om_bone2", "om_bone3", "om_bone4", "om_barn", "om_bone3"
GLOW, HOT, DIM, DEAD, DEAD2, RAW, RAW2 = "om_glow", "om_hot", "om_dim", "om_dead", "om_dead2", "om_raw", "om_raw2"

# half as wide, and half as tall, as it is s cells behind its snout
KEYS = (0, 30, 70, 120, 200, 290, 380, 460, 540, 610, 650)
WIDE = (58, 72, 81, 85, 83, 73, 58, 43, 28, 17, 13)
TALL = (48, 60, 68, 73, 72, 64, 52, 40, 29, 21, 16)
HEAD = 100                     # where its head ends
SEG = 66                       # a length of its trunk
TUCK = 12                      # how far each reaches in under the one before
SEGS = 8
MID = 76                       # the middle line above a part's foot
# the grooves to shoot: which length each is in, and where round it its rear and front ends are
VEINS = ((0, 0.70, 0.90), (2, 0.66, 0.88), (4, 0.62, 0.86))


@nb.njit(cache=True)
def _h(i, j, k, s):
    n = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777215.0


@nb.njit(cache=True, parallel=True)
def _field(X, Y, Z, sc, seed, octs):
    """Smooth noise 0..1 at the same place in space whichever part asks."""
    out = np.zeros((X.size, Y.size, Z.size), np.float32)
    for a in nb.prange(X.size):
        for b in range(Y.size):
            for c in range(Z.size):
                t, w, amp, f = 0.0, 0.0, 1.0, 1.0 / sc
                for o in range(octs):
                    x, y, z = X[a] * f + 57.3, Y[b] * f + 91.7, Z[c] * f + 33.1
                    i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(z))
                    u, v, q = x - i, y - j, z - k
                    u, v, q = u * u * (3 - 2 * u), v * v * (3 - 2 * v), q * q * (3 - 2 * q)
                    r = 0.0
                    for p in range(8):
                        e, g, h = p & 1, (p >> 1) & 1, p >> 2
                        r += _h(i + e, j + g, k + h, seed + o * 7) * (u if e else 1 - u) * (v if g else 1 - v) * (q if h else 1 - q)
                    t += r * amp
                    w += amp
                    amp *= 0.5
                    f *= 2.0
                out[a, b, c] = t / w
    return out


class Part(V.Model):
    """A box of cells with its own place in the whale: x runs forward, so
    s = s0 - x; z from the middle line."""

    def __init__(self, sx, sy, sz, s0=0.0, mid=0.0):
        super().__init__(int(sx), int(sy), int(sz))
        self.x = np.arange(self.sx) + 0.5 - self.sx / 2.0
        self.y = np.arange(self.sy) + 0.5 - self.sy / 2.0
        self.z = np.arange(self.sz) + 0.5 - mid
        self.S = (s0 - self.x)[:, None, None]
        self.Y = self.y[None, :, None]
        self.Z = self.z[None, None, :]
        self.s = s0 - self.x

    def noise(self, sc, seed, octs=1):
        return _field(self.s, self.y, self.z, float(sc), seed, octs)

    def put(self, mask, mat):
        self.g[np.broadcast_to(mask, self.g.shape)] = V.M[mat]

    def tint(self, mask, mat):
        """Only what is there already."""
        self.g[np.broadcast_to(mask, self.g.shape) & (self.g > 0)] = V.M[mat]

    def egg(self, c, rad, mat, pw=2.0, rough=0.0, seed=0):
        q = (np.abs((self.S - c[0]) / rad[0]) ** pw + np.abs((self.Y - c[1]) / rad[1]) ** pw + np.abs((self.Z - c[2]) / rad[2]) ** pw) ** (1 / pw)
        if rough:
            q = q + (self.noise(6, seed, 2) - 0.5) * rough
        self.put(q < 1, mat)
        return q < 1

    def rod(self, a, b, r, mat, r2=None):
        """Round, from a to b (s, y, z)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        v = b - a
        t = np.clip(((self.S - a[0]) * v[0] + (self.Y - a[1]) * v[1] + (self.Z - a[2]) * v[2]) / max(v @ v, 1e-9), 0, 1)
        d = (self.S - a[0] - t * v[0]) ** 2 + (self.Y - a[1] - t * v[1]) ** 2 + (self.Z - a[2] - t * v[2]) ** 2
        rr = r if r2 is None else r + (r2 - r) * t
        self.put(d < rr * rr, mat)


def girth(s):
    return np.interp(s, KEYS, WIDE), np.interp(s, KEYS, TALL)


for _ in range(2):                                     # no corners in its outline
    _s = np.arange(0, 651, 10.0)
    _w, _t = girth(_s)
    k = np.array((1, 2, 3, 2, 1)) / 9.0
    WIDE = np.convolve(np.pad(_w, 2, mode="edge"), k, "valid")
    TALL = np.convolve(np.pad(_t, 2, mode="edge"), k, "valid")
    KEYS = _s


def round_(m):
    """(how far out of its surface a cell is, as a share; the angle from its spine; half its width there)."""
    w, t = girth(m.S)
    z = np.where(m.Z > 0, m.Z / t, m.Z / (t * 0.90))
    q = (np.abs(m.Y / w) ** 2.25 + np.abs(z) ** 2.25) ** (1 / 2.25)
    return q, np.arctan2(m.Y / w, z), w


# ----------------------------------------------------------------- its skin

RNG = np.random.default_rng(1851)
# long scars: s, A, how long, how much it winds round, how wide
SCARS = [(RNG.uniform(60, 560), RNG.normal(0, 0.75), RNG.uniform(28, 120), RNG.uniform(-0.75, 0.75), RNG.uniform(0.9, 2.0)) for _ in range(24)]
# rakes: four lines side by side, from something with a jaw of its own
RAKES = [(150, -0.75, 92, 0.55), (330, 0.42, 80, -0.50), (62, 0.30, 60, 0.42)]
for _s0, _a, _l, _d in RAKES:
    SCARS += [(_s0 + 7 * i, _a + 0.115 * i, _l * (1 - 0.12 * abs(i - 1.5)), _d, 1.9) for i in range(4)]
PITS = [(RNG.uniform(110, 520), RNG.normal(0, 0.7), RNG.uniform(3.5, 6.5)) for _ in range(9)]
# where barnacles have settled: s, A, how far
COLONIES = [(38, 0.0, 26), (92, -0.62, 24), (128, 0.30, 20), (232, -0.20, 26), (286, 0.75, 17), (350, 0.05, 22), (420, -0.5, 16), (505, 0.2, 16), (205, 1.15, 18)]
BARNS = []
for _s0, _a, _l in COLONIES:
    for _ in range(int(_l * 2.0)):
        r = _l * abs(RNG.normal(0, 0.55))
        th = RNG.uniform(0, math.tau)
        BARNS.append((_s0 + r * math.cos(th), _a + r * math.sin(th) / 78.0, RNG.uniform(1.6, 5.4) * (1.15 - 0.4 * min(1, r / _l))))


# The stars on its back: s, A, how big. "sky" is loose, thick in some places and
# thin in others like a night sky; "signs" are fewer and bigger, joined by lines.
STARS = os.environ.get("RAM_STARS", "sky")
STAR, STAR2, STAR3, STAR4 = "om_star", "om_star2", "om_star3", "om_star4"
# (s, A) of each star in a sign, then which are joined
SIGNS = [
    (((112, 0.42), (138, 0.10), (160, -0.22), (188, -0.08), (196, 0.34), (164, 0.50)), ((0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 1))),
    (((120, -0.95), (142, -0.62), (172, -0.66), (204, -0.44), (222, -0.70)), ((0, 1), (1, 2), (2, 3), (3, 4))),
    (((236, 0.10), (262, 0.36), (296, 0.22), (322, 0.44), (292, 0.66), (268, -0.16)), ((0, 1), (1, 2), (2, 3), (3, 4), (0, 5))),
    (((262, -0.60), (290, -0.34), (318, -0.52), (346, -0.22), (378, -0.40), (330, -0.86)), ((0, 1), (1, 2), (2, 3), (3, 4), (2, 5))),
    (((352, 0.20), (384, 0.02), (410, 0.34), (446, 0.20), (424, 0.62)), ((0, 1), (1, 2), (2, 3), (2, 4))),
    (((430, -0.30), (462, -0.06), (490, -0.36), (524, -0.14), (556, -0.34)), ((0, 1), (1, 2), (2, 3), (3, 4))),
    (((484, 0.42), (512, 0.18), (548, 0.30), (578, 0.06)), ((0, 1), (1, 2), (2, 3))),
]


def star_list():
    r = np.random.default_rng(77)
    out = []
    if STARS == "signs":
        for pts, _ in SIGNS:
            out += [(s, a, r.uniform(2.6, 4.6)) for s, a in pts]
        n, top = 130, 1.5
    else:
        n, top = 620, 4.8
    knots = [(r.uniform(90, 600), r.normal(0, 0.55), r.uniform(18, 46)) for _ in range(15)]
    while n > 0:
        if r.random() < 0.62:                              # in a cloud of them
            s0, a0, l = knots[r.integers(len(knots))]
            s, a = r.normal(s0, l), a0 + r.normal(0, l / 85.0)
        else:
            s, a = r.uniform(62, 622), r.uniform(-1.5, 1.5)
        n -= 1
        if 58 < s < 625 and abs(a) < 1.55:
            out.append((s, a, 0.8 + (top - 0.8) * r.random() ** 5))
    return out


STAR_LIST = star_list()


def stars(m, S, A, w, deep, free):
    """free: where there is room for them (not on the grooves to shoot)."""
    skin_ = free & (deep < 3.2)
    if STARS == "signs":
        for pts, lines in SIGNS:
            for i, j in lines:
                (s0, a0), (s1, a1) = pts[i], pts[j]
                if max(s0, s1) < m.s.min() or min(s0, s1) > m.s.max():
                    continue
                L = math.hypot(s1 - s0, (a1 - a0) * 72)
                t = np.clip(((S - s0) * (s1 - s0) + (A - a0) * (a1 - a0) * 72 ** 2) / L ** 2, 0, 1)
                d = np.hypot(S - s0 - t * (s1 - s0), (A - a0 - t * (a1 - a0)) * w * 0.9)
                m.tint(skin_ & (d < 0.95) & (t * L > 7) & ((1 - t) * L > 7), STAR3)
    for s0, a0, r in STAR_LIST:
        if s0 + 14 < m.s.min() or s0 - 14 > m.s.max():
            continue
        x, y = S - s0, (A - a0) * w * 0.9
        d = np.hypot(x, y)
        if r > 1.7:
            m.tint(skin_ & (d < r + 1.6), STAR4)
            glint = np.minimum(np.abs(x), np.abs(y))
            m.tint(skin_ & (glint < 0.7) & (d < r * 2.3), STAR3)
            m.tint(skin_ & (d < r), STAR2)
            m.tint(skin_ & (d < r * 0.66), STAR)
        else:
            m.tint(skin_ & (d < r), STAR2 if r > 1.05 else STAR3)


def groove(S, A, w, s0, a0, a1, L=62.0, thick=11.5):
    """1 down the middle of a groove to 0 at its lips: from (s0, a1) back to (s0 + L, a0), widest before its middle."""
    t = np.clip((S - s0) / L, 0, 1)
    mid = a1 + (a0 - a1) * t ** 0.8
    half = thick * np.sin(np.pi * np.clip(t, 0, 1) ** 0.80) ** 1.25
    d = np.abs(np.abs(A) - mid) * w * 0.86
    return np.where((S > s0) & (S < s0 + L), 1 - d / np.maximum(half, 0.01), -1.0)


def vein_s(k):
    return HEAD + VEINS[k][0] * SEG + 2.0


def skin(m, lift=0.0, slots=True):
    """The whale itself in the box m, with all that has happened to it."""
    q, A, w = round_(m)
    big, mid_, fine = m.noise(46, 3, 2), m.noise(15, 11, 2), m.noise(3.2, 23)
    S = m.S
    top = 1.0 + (mid_ - 0.5) * 0.050 + (fine - 0.5) * 0.020
    # folds that run round it behind the head, and slacker ones further back
    f1 = np.sin(S * 0.42 + 2.2 * np.cos(A * 1.5) + big * 5)
    neck = np.exp(-((S - 118) / 40.0) ** 2)
    top = top - 0.022 * neck * (f1 < -0.35)
    # knuckles down the ridge of its tail
    ridge = np.clip((S - 330) / 70, 0, 1) * np.exp(-(np.abs(A) / 0.20) ** 2)
    top = top + ridge * (0.10 + 0.09 * np.sin(S * 0.235)) * np.clip((640 - S) / 90, 0, 1)
    hump = np.exp(-((S - 352) / 26.0) ** 2) * np.exp(-(np.abs(A) / 0.24) ** 2)
    top = top + 0.13 * hump
    # pleats under its throat
    under = np.abs(A) > 1.86
    pl = np.sin(np.abs(A) * 34)
    top = top - 0.030 * (under & (pl < -0.2) & (S < 330))
    top = top - lift
    on = q < top
    deep = (top - q) * w                                      # cells under the surface
    m.put(on & (deep < 14), HIDE)                                       # (hollow: nothing sees inside it)
    n = big * 0.6 + mid_ * 0.4 + 0.30 * (fine - 0.5)
    m.tint(n > 0.60, HIDE3)
    m.tint(n > 0.70, PALE)
    m.tint(n < 0.42, HIDE2)
    m.tint((np.abs(A) < 0.30 + 0.25 * (mid_ - 0.5)) & (n < 0.60), HIDE2)
    m.tint((neck > 0.25) & (f1 < -0.35) & (deep < 3), FOLD)
    # its pale underside, frayed where the hide begins
    b = np.abs(A) + (mid_ - 0.5) * 0.7
    m.tint(b > 1.92, BELLY2)
    m.tint(b > 2.08, BELLY)
    m.tint(under & (pl < -0.2) & (S < 330) & (deep < 4), FOLD)
    if m.g.any():
        for s0, a0, L, d, r in SCARS:
            if s0 > m.s.max() + 2 or s0 + L < m.s.min() - 2:
                continue
            t = np.clip((S - s0) / L, 0, 1)
            k = np.abs(A - a0 - d * t - 0.05 * np.sin(t * 9 + s0)) * w * 0.9
            rr = r * np.sin(np.pi * np.clip(t, 0.02, 0.98)) ** 0.5
            line = (S > s0) & (S < s0 + L) & (deep < 3.0)
            m.tint(line & (k < rr + 1.3), HIDE2)
            m.tint(line & (k < rr), SCAR2)
            m.tint(line & (k < rr * 0.55) & (fine > 0.30), SCAR)
            m.g[np.broadcast_to(line & (k < rr * 0.5) & (deep < 1.0), m.g.shape)] = 0
        for s0, a0, r in PITS:                                # where something went in and came out again
            if abs(s0 - m.s.mean()) > m.sx / 2.0 + 12:
                continue
            k = np.hypot(S - s0, (A - a0) * w * 0.9)
            m.tint((k < r + 1.8) & (deep < 4), SCAR2)
            m.g[np.broadcast_to((k < r) & (deep < 1.8), m.g.shape)] = 0
            m.tint((k < r * 0.7) & (deep < 5), RAW2)
    # slots for the grooves you shoot, and the stars round them
    for k, (seg, a0, a1) in enumerate(VEINS):
        for sd in (-1, 1):
            side = A * sd > 0
            if slots:
                v = groove(S, A, w, vein_s(k), a0, a1)
                m.tint(side & (v > -0.42) & (deep < 6), HIDE2)
                m.tint(side & (v > -0.20) & (deep < 6), FOLD)
                m.g[np.broadcast_to(side & (v > 0) & (deep < 5.0), m.g.shape)] = 0
                m.put(side & (v > 0) & (deep >= 5.0) & (deep < 10), RAW2)
    free = np.ones(1, bool)
    for k, (seg, a0, a1) in enumerate(VEINS):
        free = free & (groove(S, A, w, vein_s(k), a0, a1) < -0.55)
    stars(m, S, A, w, deep, free)
    for s0, a0, r in BARNS:
        w0, t0 = (float(x) for x in girth(s0))
        if s0 + r < m.s.min() or s0 - r > m.s.max():
            continue
        c = (s0, w0 * math.sin(a0), t0 * math.cos(a0))
        d = np.sqrt((S - c[0]) ** 2 + (m.Y - c[1]) ** 2 + (m.Z - c[2]) ** 2)
        m.put(d < r, BARN if (int(s0 * 7) % 3) else BARN2)
        if r > 2.8:                                           # a mouth in the bigger ones
            e = np.array((0, math.sin(a0), math.cos(a0)))
            up = (m.Y - c[1]) * e[1] + (m.Z - c[2]) * e[2]
            m.g[np.broadcast_to((d < r) & (up > r * 0.62) & (d < r * 0.88), m.g.shape)] = 0
            m.tint((d < r) & (up > r * 0.35) & (d < r * 0.62), FOLD)
    return deep


def seg(i):
    s0, s1 = HEAD + i * SEG - TUCK, HEAD + (i + 1) * SEG
    w, t = girth(np.array((s0, s1, (s0 + s1) / 2.0)))
    mid = int(max(t) * 0.92) + 4
    top = int(max(t) * 1.22) + 5
    m = Part(s1 - s0 + 2, 2 * int(max(w) * 1.07 + 5), mid + top, (s0 + s1) / 2.0, mid)
    # what lies in under the part before it is a little thinner
    tuck = np.clip((s0 + TUCK - m.S) / TUCK, 0, 1) ** 0.6 * 0.045
    skin(m, tuck)
    m.g[np.broadcast_to((m.S > s1) | (m.S < s0), m.g.shape)] = 0
    m.extra["mid"] = mid
    return m


def vein(k, burst=False):
    """The light that lies in a great groove of its left side. Its middle is the box's."""
    seg_, a0, a1 = VEINS[k]
    s0 = vein_s(k)
    ss = np.linspace(s0, s0 + 62, 30)
    aa = a1 + (a0 - a1) * np.linspace(0, 1, 30) ** 0.8
    w, t = girth(ss)
    lo = np.array((s0 - 2, (w * np.sin(aa)).min() - 13, (t * np.cos(aa)).min() - 13))
    hi = np.array((s0 + 64, (w * np.sin(aa)).max() + 11, (t * np.cos(aa)).max() + 11))
    c = np.round((lo + hi) / 2)
    m = Part(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], c[0], -int(lo[2]))
    m.y = m.y + c[1]
    m.Y = m.y[None, :, None]
    q, A, w = round_(m)
    deep = (1.0 - q) * w
    v = groove(m.S, A, w, s0, a0, a1)
    n = m.noise(5, 40 + k, 2)
    swell = 3.4 * np.sqrt(np.clip(v, 0, 1)) + 1.5 * (n - 0.5)
    on = (v > 0) & (A > 0) & (deep < 7)
    if burst:
        m.put(on & (deep > 4.2 + 3 * (n - 0.5)), DEAD)
        m.tint(n > 0.58, RAW2)
        m.tint(n < 0.36, DEAD2)
        m.tint((v < 0.22) & (deep < 7), SCAR2)
    else:
        m.put(on & (deep > -swell), GLOW)
        m.tint(v < 0.24, DIM)
        m.tint((v > 0.46) & (n > 0.34), HOT)
        m.tint((np.sin((m.S - s0) * 0.62) > 0.90) & (deep < 1.5), DIM)         # it is ribbed, like a gill
    print("    vein_%d stands at s %.0f, y %.0f, foot z %.0f" % (k, c[0], c[1], lo[2]))
    return m


# ------------------------------------------------------------------ its head

RAM = 44                       # how far the bone stands out before its snout


def head():
    m = Part(104, 184, 142, 50.0, 68)
    q, A, w = round_(m)
    deep = skin(m)
    del deep
    # square in the brow: hide runs up to the bone
    b = (np.abs((m.S - 24) / 34.0) ** 2.8 + np.abs(m.Y / 82.0) ** 2.8 + np.abs((m.Z - 6) / 60.0) ** 2.8) ** (1 / 2.8)
    n, f = m.noise(15, 11, 2), m.noise(3.2, 23)
    add = (b + (n - 0.5) * 0.08 < 1) & (m.g == 0)
    m.put(add, HIDE)
    m.tint(add & (n + 0.3 * (f - 0.5) > 0.60), HIDE3)
    m.tint(add & (n + 0.3 * (f - 0.5) < 0.42), HIDE2)
    # nothing under the line of its mouth: that is the jaw's
    lip = -22 - 0.10 * (100 - m.S)
    under = np.broadcast_to((m.Z < lip) & (m.S < 88), m.g.shape)
    m.g[under] = 0
    roof = (m.Z < lip + 5) & (m.S < 88)
    m.tint(roof, RAW)
    m.tint(roof & (np.sin(m.Y * 0.8) > 0.2), RAW2)
    q2 = q
    m.tint((m.Z < lip + 3.4) & (m.Z > lip) & (m.S < 84) & (q2 > 0.80), GLOW)        # light runs along its lip
    for sd in (-1, 1):
        w0 = float(girth(74)[0])
        c = (76.0, sd * (w0 - 1.0), 8.0)
        m.egg(c, (15, 7, 12), HIDE2, 2.2)
        m.egg((c[0], c[1] + sd * 2.5, c[2]), (11, 7, 9), FOLD, 2.2)
        m.egg((c[0], c[1] + sd * 4.5, c[2] + 0.5), (7.5, 6.5, 6.5), GLOW)
        m.egg((c[0] - 1, c[1] + sd * 7.0, c[2] + 1.5), (3.4, 5, 3.2), HOT)
        for r in (15.5, 20.5):                                    # rings of old scar round it
            k = np.abs(np.hypot((m.S - c[0]) / 1.15, m.Z - c[2]) - r)
            m.tint((k < 1.1) & (m.Y * sd > 40) & (f > 0.24) & (m.Z > -12), SCAR)
        # a heavy brow over the eye
        for u in np.linspace(0, 1, 18):
            m.egg((54 + 44 * u, sd * (w0 - 6 - 7 * abs(u - 0.4)), 26 - 9 * (u - 0.3) ** 2 * 4), (6, 7 - 2 * u, 6), HIDE3 if int(u * 17) % 3 else HIDE, rough=0.3, seed=4)
    return m


def ram(k):
    """The bone over its brow. Its rear face stands against the head."""
    m = Part(116, 206, 126, -5.0, 58)
    n, f, big = m.noise(13, 60, 2), m.noise(4.0, 61), m.noise(34, 62)
    # a slab bowed round its brow, thick in the middle, with a lip that stands over its eyes
    y, z = m.Y / 92.0, (m.Z - 4) / 56.0
    edge = (np.abs(y) ** 2.9 + np.abs(z) ** 2.9) ** (1 / 2.9)
    front = -RAM + 24 * np.abs(y) ** 2.4 + 15 * np.abs(z) ** 2.6
    lump = (n - 0.5) * 17 + (big - 0.5) * 12
    back = 34 - 10 * np.abs(y)
    on = (m.S > front - lump) & (m.S < back) & (edge < 0.97 + (n - 0.5) * 0.24)
    on &= ~((np.abs(m.Y) < 70) & (np.abs(m.Z) < 42) & (m.S > 26))
    # it has grown back over its head in tongues, thinning out
    q, A, w = round_(m)
    over = (m.S >= 14) & (m.Z > -16) & (m.S < 30 + (n - 0.5) * 72 + (big - 0.5) * 26)
    thin = 0.20 * np.clip(1 - (m.S - 14) / 42, 0.15, 1) + (n - 0.5) * 0.10
    on |= over & (q > 0.93) & (q < 1.0 + thin)
    if k == 2:                                            # a third of it is gone
        gone = (m.Y * 0.8 + m.Z * 0.5 + (n - 0.5) * 34 > 42) & (m.S < 18 + (f - 0.5) * 10)
        gone |= (np.hypot(m.Y + 62, m.Z + 6) + (n - 0.5) * 22 < 22) & (m.S < 14)
        on &= ~gone
    m.put(on, BONE)
    depth = m.S - (front - lump)
    m.tint(n + 0.35 * (f - 0.5) < 0.44, BONE2)
    m.tint(big + 0.4 * (f - 0.5) > 0.66, BONE2)
    m.tint((n < 0.34) & (depth < 9), BONE3)
    pits = (m.noise(5.5, 64) > 0.70) & (depth < 3.2)
    m.g[pits & on] = 0
    m.tint((m.noise(5.5, 64) > 0.66) & (depth < 7), BONE3)
    # knobs where it has healed over and over
    r = np.random.default_rng(7)
    for _ in range(38):
        a, b = r.uniform(-0.9, 0.9), r.uniform(-0.8, 0.85)
        if k == 2 and (a * 92 * 0.8 + b * 56 * 0.5 > 30 or math.hypot(a * 92 + 62, b * 56 + 6) < 34):
            continue
        s0 = -RAM + 24 * abs(a) ** 2.4 + 15 * abs(b) ** 2.6
        m.egg((s0 + 3, a * 90, 4 + b * 55), (r.uniform(5, 10), r.uniform(5, 13), r.uniform(5, 11)), BONE if r.random() < 0.7 else BONE2, 2.3, 0.25, 9)
    # cracks: thin and dark in the whole one, wide with its light behind them later
    r = np.random.default_rng(12)
    for i in range(9 + 5 * k):
        p = np.array((r.uniform(-74, 74), r.uniform(-34, 48)))
        a = r.uniform(0, math.tau)
        for _ in range(int(r.integers(7, 13))):
            a += r.normal(0, 0.55)
            e = p + np.array((math.cos(a), math.sin(a) * 0.8)) * 7
            v = e - p
            t = np.clip(((m.Y - p[0]) * v[0] + (m.Z - p[1]) * v[1]) / (v @ v), 0, 1)
            d = np.hypot(m.Y - p[0] - t * v[0], m.Z - p[1] - t * v[1])
            wide = (0.75, 1.5, 1.8)[k] * (1.0 if i < 9 else 1.3)
            c = (d < wide) & (depth < 6)
            m.g[np.broadcast_to(c & (depth < (1.5 if k == 0 else 3.0)) , m.g.shape)] = 0
            m.tint(c, BONE4 if k == 0 or i % 3 == 2 else GLOW)
            m.tint((d < wide + 1.2) & (d >= wide) & (depth < 4), BONE3)
            p = e
    if k == 2:                                                 # raw where it broke away
        e = (m.g > 0) & (m.S < 30)
        m.tint(e & gone_near(gone), BONE2)
        m.tint(e & (m.Y * 0.8 + m.Z * 0.5 + (n - 0.5) * 34 > 36) & (f > 0.45), RAW)
    if k:                                                     # hull paint and steel, ground into it
        m.tint((m.noise(9, 71) > 0.74) & (depth < 2.5), "om_paint")
    m.tint((m.noise(11, 72) > 0.76) & (depth < 2.0), "om_iron")
    return m


def gone_near(g):
    p = np.pad(np.broadcast_to(g, g.shape), 2)
    return p[4:, 2:-2, 2:-2] | p[:-4, 2:-2, 2:-2] | p[2:-2, 4:, 2:-2] | p[2:-2, :-4, 2:-2] | p[2:-2, 2:-2, 4:] | p[2:-2, 2:-2, :-4]


def jaw():
    """Its hinge is at s 88, on the line of its lip."""
    m = Part(100, 156, 62, 40.0, 60)
    n, f = m.noise(15, 11, 2), m.noise(3.2, 23)
    t = np.clip((88 - m.S) / 92, 0, 1)                      # 0 at the hinge .. 1 at its chin
    w = 71 - 9 * t - 26 * np.clip((t - 0.55) / 0.45, 0, 1) ** 2.2
    d = 34 - 13 * t
    lip = -22 - 0.10 * (100 - m.S)
    z = (m.Z - lip) / d
    on = (m.S < 88) & (m.S > -6) & (z < 0) & (np.abs(m.Y / w) ** 2.4 + np.abs(z) ** 2.0 < 1 + (n - 0.5) * 0.08)
    m.put(on, HIDE)
    m.tint(n + 0.3 * (f - 0.5) > 0.58, HIDE3)
    low = z + (n - 0.5) * 0.5 < -0.34
    m.tint(low, BELLY2)
    m.tint(low & (n > 0.5), BELLY)
    pl = np.sin(m.Y * 0.62 + 0.6 * np.sin(m.S * 0.05))
    m.tint(on & (z < -0.40) & (pl < -0.35), FOLD)
    # the floor of its mouth: light, and a row of pegs
    inside = on & (z > -0.24) & (np.abs(m.Y) < w - 9) & (t < 0.92)
    m.g[np.broadcast_to(inside & (z > -0.12), m.g.shape)] = 0
    m.tint(inside, RAW)
    m.tint(inside & (np.abs(m.Y) < 26) & (np.sin(m.S * 0.33) > 0.3), GLOW)
    m.tint(on & (z > -0.20) & (np.abs(m.Y) > w - 9) & (np.abs(m.Y) < w - 5.5), GLOW)
    for i in range(12):
        u = 0.10 + 0.80 * i / 11
        s0 = 88 - 92 * u
        w0 = 71 - 9 * u - 26 * max(0, (u - 0.55) / 0.45) ** 2.2
        for sd in (-1, 1):
            r = 3.6 * (0.85 + 0.3 * math.sin(i * 2.3 + sd))
            l0 = -22 - 0.10 * (100 - s0)
            m.rod((s0, sd * (w0 - 8), l0 - 3), (s0 - 1.5, sd * (w0 - 9), l0 + 7.5), r, BONE if (i + sd) % 4 else BONE2, 1.2)
    return m


# ------------------------------------------------------------- fins and tail


def blade(m, u, half, thick, seed, tone=0.0):
    """Colours a fin: u 0 at the root to 1 at the tip; half -1 at its front edge to 1 behind."""
    n, f = m.noise(12, seed, 2), m.noise(3.0, seed + 1)
    k = n + 0.3 * (f - 0.5) + tone
    m.tint(m.g > 0, HIDE)
    m.tint(k > 0.60, HIDE3)
    m.tint(k > 0.72, PALE)
    m.tint(k < 0.41, HIDE2)
    m.tint(half < -0.82, HIDE3)
    m.tint((half > 0.86) & (f > 0.35), PALE)
    m.tint((np.abs(m.noise(17, seed + 2) - 0.5) < 0.012) & (n > 0.55), SCAR2)


def fin():
    """Its left flipper: the root at the middle of the box's near end, out along y, swept back."""
    m = Part(108, 168, 20, 0.0, 9)
    u = (m.Y + 80) / 158.0
    v = np.clip(u, 0, 1)
    mid = -20 + 52 * v ** 1.5
    ch = 31 * (1 - 0.72 * v ** 1.7) * np.clip((1.02 - u) * 9, 0, 1) ** 0.5 + 0.8 * np.sin(m.Y * 0.23) * (v > 0.2)
    h = (m.S - mid) / np.maximum(ch, 0.5)
    ch2 = np.where(h < 0, 1 + 0.10 * np.sin(m.Y * 0.36) * v, 1 - 0.10 * (m.noise(7, 80, 2) > 0.60) * (v > 0.25))       # knuckled in front, torn behind
    th = (7.6 - 5.0 * v) * np.sqrt(np.clip(1 - np.abs(h / ch2) ** 2.4, 0, 1)) + 0.2
    z = m.Z - 2.0 * np.sin(v * 2.6)
    m.put((u > 0) & (u < 1) & (np.abs(h) < ch2) & (np.abs(z) < th), HIDE)
    blade(m, u, h, z, 81)
    r = np.random.default_rng(3)
    for _ in range(16):
        y = r.uniform(-60, 60)
        q = (y + 80) / 158
        m.egg((-20 + 52 * q ** 1.5 - 28 * (1 - 0.72 * q ** 1.7), y, 3), (r.uniform(2, 4.4),) * 3, BARN if r.random() < 0.6 else BARN2)
    return m


def fluke():
    """Hinge at the middle of its front edge (x at the box's front)."""
    m = Part(116, 252, 30, 54.0, 14)
    u = np.abs(m.Y) / 122.0
    v = np.clip(u, 0, 1)
    front = 14 + 58 * v ** 1.35                                  # s of its leading edge
    back = 62 + 34 * np.sin(np.clip(v, 0, 1) * 2.3) ** 1.2 - 22 * np.exp(-(u / 0.07) ** 2) + 2.4 * np.sin(m.Y * 0.31 + 1.0) + 1.6 * np.sin(m.Y * 0.13)
    back = back - 12 * (np.abs(m.Y - 74) < 6) - 9 * (np.abs(m.Y + 40) < 5)                      # bitten
    back = np.minimum(back, 106) * (1 - 0.0 * v)
    half = (m.S - (front + back) / 2) / np.maximum((back - front) / 2, 0.5)
    th = (8.0 - 5.6 * v) * np.sqrt(np.clip(1 - np.abs(half) ** 2.6, 0, 1)) + 0.5
    z = m.Z - 3 * np.sin(v * 3.0)
    m.put((u < 1) & (np.abs(half) < 1) & (np.abs(z) < th), HIDE)
    # the stock that runs into it
    r_ = np.clip((60 - m.S) / 60, 0, 1) ** 0.6
    m.put((m.S > 1) & (m.S < 58) & ((m.Y / (15 * r_ + 0.1)) ** 2 + (m.Z / (12 * r_ + 0.1)) ** 2 < 1), HIDE)
    blade(m, u, half, z, 91)
    return m


# ------------------------------------------------------- what others left in it


def spear():
    """A whaler's harpoon, its point at the box's rear end, a ring for the line at the other."""
    m = Part(78, 18, 18, 0.0, 9)
    m.rod((34, 0, 0), (-28, 0, 0), 1.7, "om_iron")
    m.rod((14, 0, 0), (2, 0, 0), 2.7, "om_rust")
    m.rod((-6, 0, 0), (-9, 0, 0), 2.9, "om_iron2")
    for a in range(3):
        c, s = math.cos(a * 2.094 + 0.5), math.sin(a * 2.094 + 0.5)
        for u in np.linspace(0, 1, 9):
            m.rod((-14 - 12 * u, c * 1.0, s * 1.0), (-17 - 12 * u, c * (1.5 + 4.6 * u), s * (1.5 + 4.6 * u)), 0.75, "om_paint" if u < 0.7 else "om_rust")
    m.rod((-28, 0, 0), (-34, 0, 0), 2.6, "om_iron2")
    n = m.noise(4, 5, 2)
    m.tint((n > 0.60) & (m.g == V.M["om_iron"]), "om_rust")
    return m


def cord():
    m = Part(20, 5, 5, 0.0, 2.5)
    k = np.hypot(m.Y, m.Z)
    m.put((k < 1.5) & (np.abs(m.S) < 9), "om_iron2")
    m.tint(np.sin(m.S * 1.4 + np.arctan2(m.Z, m.Y)) > 0.2, "om_iron")
    m.tint(m.noise(5, 9) > 0.66, "om_rust")
    return m


def float_():
    """The drum its line ends in, meant to tire it out. The lamp still burns."""
    m = Part(40, 32, 38, 0.0, 14)
    r = np.hypot(m.Y, m.Z)
    a = np.arctan2(m.Z, m.Y)
    on = (np.abs(m.S) < 16) & (r < 12.4 - 1.5 * (np.abs(m.S) > 14))
    m.put(on, "om_paint")
    n = m.noise(6, 21, 2)
    m.tint(on & (np.abs(np.abs(m.S) - 7) < 2.6), "om_paint2")
    m.tint(on & (n > 0.60), "om_rust")
    m.tint(on & (n > 0.68), "om_rust2")
    m.put((np.abs(np.abs(m.S) - 13) < 1.3) & (r < 13.4), "om_iron2")
    m.g[np.broadcast_to((np.hypot(m.S + 2, a * 12 - 9) + (n - 0.5) * 5 < 3.6) & (r > 11.0) & (r < 12.6), m.g.shape)] = 0
    m.rod((0, 0, 11), (0, 0, 17), 2.4, "om_iron2")
    m.egg((0, 0, 19), (3.4, 3.4, 3.6), "om_lamp")
    for s in (-1, 1):
        m.rod((s * 3.8, 0, 12), (s * 3.8, 0, 22.5), 0.8, "om_iron")
    m.rod((-4, 0, 22.8), (4, 0, 22.8), 0.8, "om_iron")
    return m


def rock(k):
    """What drifts in its ground."""
    m = Part(52, 46, 40, 0.0, 20)
    m.egg((0, 0, 0), ((21, 15, 13), (16, 18, 15), (22, 12, 11))[k], "om_iron2", 2.5, 0.85, 110 + k)
    n, f = m.noise(9, 113 + k, 2), m.noise(3.0, 117)
    m.tint(n + 0.3 * (f - 0.5) > 0.52, "om_iron")
    m.tint(n + 0.3 * (f - 0.5) < 0.36, DEAD2)
    m.g[(m.noise(6.5, 120 + k) > 0.74)] = 0
    m.tint((n > 0.66) & (m.Z > 2), BARN2)
    return m


def bit(k):
    m = Part(26, 22, 18, 0.0, 9)
    m.egg((0, 0, 0), ((10, 6.5, 5.5), (7, 8, 6))[k], BONE, 2.6, 0.75, 30 + k)
    m.tint(m.noise(5, 33 + k, 2) > 0.56, BONE2)
    m.tint(m.noise(5, 33 + k, 2) < 0.36, BONE3)
    return m


def rag(k):
    m = Part(28, 20, 16, 0.0, 7)
    m.egg((0, 0, 0), ((11, 6.5, 3.4), (8, 7, 4))[k], HIDE, 2.2, 0.7, 50 + k)
    n = m.noise(5, 53 + k, 2)
    m.tint(n > 0.55, HIDE2)
    m.tint(m.Z < -0.8, RAW)
    m.tint((m.Z < -0.8) & (n > 0.6), GLOW)
    return m


PARTS = {"seg_%d" % i: (lambda i=i: seg(i)) for i in range(SEGS)}
PARTS.update({"head": head, "jaw": jaw, "fin": fin, "fluke": fluke, "spear": spear, "cord": cord, "float": float_})
PARTS.update({"ram_%d" % k: (lambda k=k: ram(k)) for k in range(3)})
PARTS.update({"vein_%d" % k: (lambda k=k: vein(k)) for k in range(3)})
PARTS.update({"vein_%d_x" % k: (lambda k=k: vein(k, True)) for k in range(3)})
PARTS.update({"rock_%d" % k: (lambda k=k: rock(k)) for k in range(3)})
PARTS.update({"bit_%d" % k: (lambda k=k: bit(k)) for k in range(2)})
PARTS.update({"rag_%d" % k: (lambda k=k: rag(k)) for k in range(2)})


def drop_scraps(g):
    """Leaves only what hangs together with the biggest piece."""
    from scipy.ndimage import label
    lab, n = label(g > 0, np.ones((3, 3, 3)))
    if n > 1:
        size = np.bincount(lab.ravel())
        size[0] = 0
        g[(lab > 0) & (size[lab] < 40)] = 0


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        drop_scraps(m.g)
        m.book = "oldram"
        if n.split("_")[0] in ("seg", "head", "ram", "jaw", "fin", "fluke"):
            m.extra["true_shade"] = True
        for ax in range(3):
            for side in (0, -1):
                if np.take(m.g, side, axis=ax).any():
                    print("  %s touches the edge of its box (axis %d, side %d)" % (n, ax, side))
        sheet = (m.sx + 2) * (m.sz + 1)
        assert sheet <= 16384, (n, sheet)
        m.export("vx_dp_ram_" + n, blend=slow, preview=slow)
        print(n, m.g.shape, "sheet", sheet, "mid", m.extra.get("mid", ""), flush=True)


if __name__ == "__main__":
    main()
