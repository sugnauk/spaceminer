"""The Squatter in parts (godot/src/galaxy/deep/squat_body.gd puts them together):
a hermit crab as long as two big ships, that wears a gutted warship for a shell.

    hull_0..3  the ship, cut across, from the torn end it looks out of to its engines
    rim        the plates bent up round a hole in it
    turret     one of the ship's old guns
    flesh_0..1 its soft back in a hole burned through the plating; flesh_<n>_g lit
               from inside (open), flesh_<n>_x burst
    collar     where its back runs in under its shield; ab_0..3 its back itself, from
               there to the hooks at its end (ab_0, ab_1 also _g and _x)
    shield     its head and shoulders; stalk an eye; palp, cord its mouth and feelers
    thigh, shin, toe     a walking leg
    arm, wrist, hand, finger     its big claw; the same with an s in front, the small one
    beam, beam_x, node, cradle, deck_0..1   the frame of the breakers' yard, whole and broken, and its floor
    bit_0..2   splinters of its armour, of the ship, of the frame

A cell is as big as one of a ship's (1.5 units). x runs forward, y to the left, z up,
from the joint a part hangs by. The design is panel 2A of the hermit crab sketches
(Angus, 2026-12-27).

    python3 art/voxel/pipeline/giant_squatter.py [part ...] [--fast]
"""
import math
import sys

import numpy as np
from scipy.ndimage import distance_transform_cdt, label

import voxlib as V
from giant_oldram import _field

M = V.M
RED, RED2, RED3, FOLD, WORN = "sq_red", "sq_red2", "sq_red3", "sq_red4", "sq_red5"
PEACH, PEACH2, KNOB, KNOB2 = "sq_peach", "sq_peach2", "sq_knob", "sq_knob2"
SOFT, SOFT2, SOFT3, CREASE = "sq_soft", "sq_soft2", "sq_soft3", "sq_soft4"
LIT, LIT2, LIT3, DEAD, DEAD2 = "sq_lit", "sq_lit2", "sq_lit3", "sq_dead", "sq_dead2"
HULL, HULL2, HULL3, STEEL, STEEL2, DARK = "sq_hull", "sq_hull2", "sq_hull3", "sq_steel", "sq_steel2", "sq_dark"
RUST, RUST2, STRIPE = "sq_rust", "sq_rust2", "sq_stripe"

HULL_L = 400                   # the ship, from the mouth back
CUT = 100                      # a length of it
FEET = 10                      # its keel stands this far over a length's own floor
# the holes in it: how far back, to which side, on what height its deck is there, how long and wide
HOLES = ((92, 38, 58, 29, 23), (172, -36, 60, 27, 22), (248, 38, 60, 28, 22), (322, -34, 56, 26, 21))


class Part(V.Model):
    """A box of cells from (x0, y0, z0) to (x1, y1, z1), counted from a joint."""

    def __init__(self, lo, hi):
        lo, hi = [int(math.floor(q)) for q in lo], [int(math.ceil(q)) for q in hi]
        for i in range(2):                             # an even number of cells keeps its middle on the grid
            hi[i] += (hi[i] - lo[i]) % 2
        super().__init__(*(hi[i] - lo[i] for i in range(3)))
        self.lo, self.hi = lo, hi
        self.ax = [np.arange(lo[i], hi[i]) + 0.5 for i in range(3)]
        self.X, self.Y, self.Z = self.ax[0][:, None, None], self.ax[1][None, :, None], self.ax[2][None, None, :]
        # where the joint is, from the box's middle and floor: put_limb()'s pivot (its y runs the other way)
        self.extra["joint"] = [-(lo[0] + hi[0]) / 2.0, (lo[1] + hi[1]) / 2.0, float(-lo[2])]

    def noise(self, sc, seed, octs=1):
        return _field(self.ax[0], self.ax[1], self.ax[2], float(sc), seed, octs)

    def put(self, mask, mat):
        self.g[np.broadcast_to(mask, self.g.shape)] = M[mat]

    def tint(self, mask, mat):
        self.g[np.broadcast_to(mask, self.g.shape) & (self.g > 0)] = M[mat]

    def cut(self, mask):
        self.g[np.broadcast_to(mask, self.g.shape)] = 0

    def is_(self, *mats):
        return np.isin(self.g, [M[q] for q in mats])

    def near(self, c, r):
        """Slices of the box within r of c: small things are drawn in their own corner."""
        out = []
        for i in range(3):
            a = int(max(0, math.floor(c[i] - r[i] - self.lo[i]) - 1))
            b = int(min(self.g.shape[i], math.ceil(c[i] + r[i] - self.lo[i]) + 1))
            if b <= a:
                return None
            out.append(slice(a, b))
        return tuple(out)

    def egg(self, c, rad, mat, pw=2.0, only=None):
        rad = (rad,) * 3 if np.isscalar(rad) else rad
        s = self.near(c, rad)
        if s is None:
            return
        q = np.abs((self.X[s[0]] - c[0]) / rad[0]) ** pw + np.abs((self.Y[:, s[1]] - c[1]) / rad[1]) ** pw + np.abs((self.Z[..., s[2]] - c[2]) / rad[2]) ** pw
        on = q < 1
        if only is not None:
            on = on & (self.g[s] == 0 if only == "empty" else self.g[s] > 0)
        self.g[s][on] = M[mat]

    def rod(self, a, b, r, mat, r2=None):
        a, b = np.asarray(a, float), np.asarray(b, float)
        r2 = r if r2 is None else r2
        s = self.near((a + b) / 2, np.abs(b - a) / 2 + max(r, r2))
        if s is None:
            return
        v = b - a
        x, y, z = self.X[s[0]] - a[0], self.Y[:, s[1]] - a[1], self.Z[..., s[2]] - a[2]
        t = np.clip((x * v[0] + y * v[1] + z * v[2]) / max(v @ v, 1e-9), 0, 1)
        d = (x - t * v[0]) ** 2 + (y - t * v[1]) ** 2 + (z - t * v[2]) ** 2
        self.g[s][d < (r + (r2 - r) * t) ** 2] = M[mat]

    def box(self, a, b, mat):
        s = tuple(slice(max(0, int(a[i]) - self.lo[i]), max(0, int(b[i]) - self.lo[i])) for i in range(3))
        self.g[s] = M[mat]

    def deep(self):
        """How many cells under the surface each is."""
        return distance_transform_cdt(np.pad(self.g > 0, 1), "chessboard")[1:-1, 1:-1, 1:-1]


# ------------------------------------------------------------------ its armour


def shell_tone(m, seed, up=None, on=None):
    """A crab's armour in flat steps of red: light on top and on ridges, dark below and in the hollows."""
    big, f = m.noise(17, seed, 2), m.noise(3.0, seed + 1)
    z = (m.Z / max(1.0, float(max(abs(m.lo[2]), abs(m.hi[2]))))) if up is None else up
    k = 0.62 * (big - 0.5) * 2 + 0.55 * z + 0.34 * (f - 0.5)
    on = m.is_(RED) if on is None else on & m.is_(RED)
    m.tint(on & (k > 0.30), RED3)
    m.tint(on & (k > 0.62), WORN)
    m.tint(on & (k < -0.22), RED2)
    m.tint(on & (k < -0.62), FOLD)


def tube(m, pts, rad, mat, flat=1.0, pw=2.4, n=60):
    """A limb through pts (x, z), its half-thickness given at each; squarish across."""
    p = np.array(pts, float)
    xs = np.linspace(p[0, 0], p[-1, 0], n)
    zc = np.interp(m.ax[0], p[:, 0], p[:, 1])[:, None, None]
    r = np.interp(m.ax[0], np.linspace(p[0, 0], p[-1, 0], len(rad)), rad)[:, None, None]
    del xs
    inside = (m.X >= p[0, 0]) & (m.X <= p[-1, 0])
    q = np.abs(m.Y / np.maximum(r * flat, 0.4)) ** pw + np.abs((m.Z - zc) / np.maximum(r, 0.4)) ** pw
    m.put(inside & (q < 1), mat)
    return zc, r


def spines(m, r, n, x0, x1, at, long_=(5, 11), wide=1.6):
    """Bristles, leaning forward. at(x): (middle height, half thick, half wide)."""
    for _ in range(n):
        x, v = r.uniform(x0, x1), r.uniform(-1.9, 1.9)
        zc, t, w = at(x)
        o = np.array((0.55, math.sin(v), math.cos(v)))
        a = np.array((x, w * math.sin(v) * 0.92, zc + t * math.cos(v) * 0.92))
        m.rod(a, a + o * r.uniform(*long_), wide, KNOB if r.random() < 0.7 else KNOB2, 0.7)


def knobs(m, r, n, x0, x1, at, size=(1.8, 3.4), v0=1.3):
    for _ in range(n):
        x, v = r.uniform(x0, x1), r.uniform(-v0, v0)
        zc, t, w = at(x)
        m.egg((x, w * math.sin(v) * 0.97, zc + t * math.cos(v) * 0.97), r.uniform(*size), KNOB if r.random() < 0.7 else KNOB2)


def segment(L, pts, rad, seed, hair, flat=0.92, tip=False, cap=0.0):
    """A length of a leg: x 0 at the joint nearer its body. Each has a soft ball at its far
    joint that the next one turns on, and a hard cuff over it."""
    R = max(rad) + 12
    m = Part((-18, -R, -R), (L + (4 if tip else 18), R, R))
    r = np.random.default_rng(seed)
    zc, t = tube(m, pts, rad, RED, flat)
    # hard edges: a keel along the top and a shelf down each side, a step proud of the rest
    at = lambda x: (float(np.interp(x, [p[0] for p in pts], [p[1] for p in pts])), float(np.interp(x, np.linspace(0, L, len(rad)), rad)), flat * float(np.interp(x, np.linspace(0, L, len(rad)), rad)))  # noqa: E731
    run = (m.X > 5) & (m.X < L * (0.96 if tip else 0.90))
    m.put(run & (np.abs(m.Y) < t * 0.42) & (m.Z - zc > 0) & (m.Z - zc < t * 1.0 + 1.8), RED)
    m.put(run & (np.abs(m.Y) < t * flat + 1.8) & (np.abs(m.Z - zc) < t * 0.26), RED)
    shell_tone(m, seed + 3, (m.Z - zc) / np.maximum(t, 1) * 0.9)
    # plates: a groove right round between them, stepped in
    for x in (0.30, 0.64):
        g = np.abs(m.X - L * x - 1.6 * np.sign(m.Y)) < 1.3
        m.tint(g, FOLD)
    if tip:
        dark = m.X > L * 0.70 + 6 * (m.noise(5, seed + 7) - 0.5)
        m.tint(dark, DEAD2)
        m.tint(m.X > L * 0.84 + 6 * (m.noise(5, seed + 7) - 0.5), DEAD)
    else:
        m.egg((L, 0, at(L)[0]), rad[-1] * 1.02, PEACH, 2.6)
        m.tint(m.is_(PEACH) & (m.noise(5, seed + 9, 2) < 0.45), PEACH2)
        m.tint(m.is_(PEACH, PEACH2) & (np.abs(np.sin((m.X - L) * 0.75)) < 0.25), CREASE)
        cuff = (m.X > L * 0.86) & (m.X < L * 0.93) & (np.abs(m.Y / (t * flat + 2.6)) ** 2.6 + np.abs((m.Z - zc) / (t + 2.6)) ** 2.6 < 1)
        m.put(cuff & (m.g == 0), RED3)
    if cap:
        m.egg((0, 0, pts[0][1]), cap, RED, 2.6, "empty")
        shell_tone(m, seed + 3)
    spines(m, r, hair, L * 0.12, L * (0.62 if tip else 0.84), at)
    knobs(m, r, hair, L * 0.10, L * (0.6 if tip else 0.84), at)
    return m


def thigh():
    return segment(122, [(0, 0), (52, 7), (122, 0)], (14, 17, 16, 12, 12), 11, 12, cap=16)


def shin():
    return segment(106, [(0, 0), (48, 5), (106, 0)], (11, 14, 13, 10, 10), 21, 12, cap=12)


def toe():
    return segment(118, [(0, 0), (52, 5), (118, -10)], (9, 11.5, 9, 5.5, 1.0), 31, 14, tip=True, cap=10)


def arm(k=1.0, seed=41, L=84):
    return segment(int(L), [(0, 0), (L / 2, 4 * k), (L, 0)], tuple(q * k for q in (16, 20, 21, 19, 17)), seed, int(16 * k), cap=18 * k)


def wrist(k=1.0, seed=51, L=64):
    m = segment(int(L), [(0, 0), (L / 2, 4 * k), (L, 0)], tuple(q * k for q in (17, 23, 28, 28, 24)), seed, int(12 * k), cap=20 * k)
    return m


def _finger(m, pts, rad, side, k, seed):
    """One finger of a claw through pts (x, y): y is across, blunt and toothed on its inner side."""
    p = np.array(pts, float)
    yc = np.interp(m.ax[0], p[:, 0], p[:, 1])[:, None, None]
    r = np.interp(m.ax[0], p[:, 0], rad)[:, None, None]
    run = (m.X >= p[0, 0]) & (m.X <= p[-1, 0])
    q = np.abs((m.Y - yc) / np.maximum(r, .5)) ** 2.4 + np.abs(m.Z / np.maximum(r * 0.98, .5)) ** 2.4
    on = run & (q < 1)
    m.put(on, RED)
    # white at the end, as if it were dipped
    end = p[-1, 0]
    m.tint(on & (m.X > end - 20 * k + 7 * (m.noise(5, seed) - 0.5)), KNOB)
    m.tint(on & (m.X > end - 11 * k + 7 * (m.noise(5, seed) - 0.5)), KNOB2)
    n = int((end - p[0, 0]) / (9 * k))
    for j in range(2, n):
        x = p[0, 0] + (end - p[0, 0]) * j / n
        y, rr = float(np.interp(x, p[:, 0], p[:, 1])), float(np.interp(x, p[:, 0], rad))
        s = max(2.8, rr * 0.46) * (1.3 if j % 2 == 0 else 0.85)
        m.egg((x, y + side * rr * 0.92, 1.0), (s, s * 1.05, s * 1.15), KNOB2, 3.0)
        if x < end - 24 * k:
            m.egg((x, y - side * rr * 0.30, rr * 0.92), 2.9 * k + 0.6, KNOB)


def hand(k=1.0, seed=61):
    """The palm and the finger that is one with it (to its right). The other hangs at HINGE."""
    m = Part((-16 * k, -66 * k, -44 * k), (176 * k, 62 * k, 48 * k))
    r = np.random.default_rng(seed)
    big = m.noise(20, seed + 1, 2)
    q = (np.abs((m.X - 50 * k) / (62 * k)) ** 2.5 + np.abs((m.Y + 2 * k) / (52 * k)) ** 2.5 + np.abs(m.Z / (41 * k)) ** 2.5) ** (1 / 2.5)
    m.put(q < 1 + 0.10 * (big - 0.5), RED)
    m.egg((0, 0, 0), 24 * k, RED, 2.6)
    _finger(m, ((62 * k, -27 * k), (108 * k, -42 * k), (146 * k, -37 * k), (174 * k, -10 * k)), (27 * k, 20 * k, 14 * k, 4 * k), 1, k, seed + 2)
    # a hard ridge round its outer edge and one over its back, each a step up
    m.put((q > 0.86) & (q < 1.07) & (np.abs(m.Z) < 5 * k) & (m.Y < 0) & (m.X < 96 * k), RED)
    m.put((q > 0.9) & (q < 1.06) & (np.abs(m.Y - 10 * k - 0.12 * m.X) < 4 * k) & (m.Z > 0), RED)
    shell_tone(m, seed + 4, m.Z / (41 * k) * 0.9)
    m.egg((84 * k, 28 * k, 0), 24 * k, PEACH, 2.4, "empty")                     # what its finger turns on
    m.tint(m.is_(PEACH) & (m.noise(5, seed + 9, 2) < 0.45), PEACH2)
    # knobs in loose rows, thick on its back, big ones at the wrist
    for i in range(int(120 * k)):
        a, b = r.uniform(-0.92, 0.92), r.uniform(-0.94, 0.94)
        h = 1 - abs(a) ** 2.5 - abs(b) ** 2.5
        if h > 0:
            b = round(b * 7) / 7 + r.normal(0, 0.03)
            m.egg(((50 + a * 62) * k, (-2 + b * 52) * k, 41 * k * max(h, 0.0) ** 0.4), r.choice((2.0, 2.6, 3.4, 5.4)) * (0.5 + 0.5 * k), KNOB if r.random() < 0.80 else KNOB2)
    return m


HINGE = (82, 27)               # of the finger that moves, from a hand's joint
FINGER = 92                    # how long it is


def finger(k=1.0, seed=71):
    m = Part((-24 * k, -26 * k, -28 * k), (96 * k, 42 * k, 30 * k))
    m.egg((0, 0, 0), (22 * k, 22 * k, 25 * k), RED, 2.5)
    _finger(m, ((-4 * k, 2 * k), (34 * k, 19 * k), (68 * k, 15 * k), (FINGER * k, -10 * k)), (22 * k, 18 * k, 12.5 * k, 4 * k), -1, k, seed)
    shell_tone(m, seed + 4, m.Z / (26 * k) * 0.9)
    return m


# --------------------------------------------------------------------- its head


def shield():
    """x 0 is where its collar runs in under it."""
    m = Part((-14, -62, -48), (124, 62, 56))
    r = np.random.default_rng(3)
    big = m.noise(18, 81, 2)
    rear = (np.abs((m.X - 34) / 48.0) ** 2.7 + np.abs(m.Y / 54.0) ** 2.7 + np.abs(m.Z / 41.0) ** 2.7) ** (1 / 2.7)
    front = (np.abs((m.X - 76) / 38.0) ** 2.7 + np.abs(m.Y / 42.0) ** 2.7 + np.abs((m.Z - 1) / 35.0) ** 2.7) ** (1 / 2.7)
    m.put(rear < 1 + 0.06 * (big - 0.5), RED)
    m.put(front < 1 + 0.06 * (big - 0.5), RED)
    # its shoulders are three plates, each a step under the one before it
    for x, w in ((8, 1.0), (24, 1.0), (42, 1.0)):
        m.put((np.abs(m.X - x) < 3.2) & (rear < 1.055 * w) & (m.Z > -14), RED)
        m.tint((np.abs(m.X - x - 4.4) < 1.2) & (m.Z > -20), FOLD)
    shell_tone(m, 83, m.Z / 41.0)
    groove = np.abs(m.X - 60 - 7 * np.cos(m.Y / 22.0)) < 1.9                     # between shoulders and head
    m.tint(groove & (m.Z > -10), KNOB)
    m.tint((np.abs(m.X - 57 - 7 * np.cos(m.Y / 22.0)) < 1.3) & (m.Z > -10), FOLD)
    for sd in (-1, 1):                                                          # a ridge from each eye back
        m.put((np.abs(m.Y - sd * (15 + 0.10 * (100 - m.X))) < 2.6) & (m.X > 64) & (m.X < 106) & (front > 0.9) & (front < 1.07) & (m.Z > 0), RED3)
        m.egg((104, sd * 17, 27), (9, 9, 9), PEACH, 2.4)                          # where a stalk turns
        for i in range(5):                                                      # thorns down its side
            x = 70 + 8 * i
            y = sd * 42 * max(0.0, 1 - abs((x - 76) / 38.0) ** 2.7) ** (1 / 2.7)
            m.rod((x, y * 0.95, 6), (x + 5, y + sd * 8, 9), 2.4, KNOB, 0.8)
    for y in (-10, 0, 10):                                                      # its beak
        m.rod((104, y, 26), (119 - abs(y) * 0.6, y, 29), 4.2, RED3, 1.2)
        m.egg((119 - abs(y) * 0.6, y, 29), 1.8, KNOB2)
    for _ in range(46):
        x, v = r.uniform(4, 108), r.uniform(-1.35, 1.35)
        h = (54, 41, 34) if x < 58 else (42, 35, 76)
        t = abs((x - h[2]) / (48.0 if x < 58 else 38.0))
        if t < 0.95:
            c = (1 - t ** 2.7) ** (1 / 2.7)
            m.egg((x, h[0] * c * math.sin(v), h[1] * c * math.cos(v)), r.uniform(1.5, 3.1), KNOB if r.random() < 0.75 else KNOB2)
    m.tint((m.X > 100) & (m.Z < 8) & (front < 1.1), PEACH2)                       # soft round its mouth
    m.tint((m.X > 100) & (m.Z < 8) & (m.noise(4, 88) > 0.6), CREASE)
    return m


def stalk():
    """An eye: its foot at 0, upright."""
    m = Part((-18, -16, -8), (20, 16, 66))
    for i, z in enumerate(np.linspace(0, 44, 12)):
        m.egg((0, 0, z), (7.5 - 0.14 * z * 0.4, 7.5 - 0.14 * z * 0.4, 4.4), (PEACH, RED3, PEACH2)[i % 3], 2.6)
    m.egg((0, 0, 50), (13.5, 13.5, 12.5), RED3, 2.4)
    m.egg((3.5, 0, 51), (13.5, 12.5, 11), "sq_eye", 2.3)
    m.put((m.X > 11.0) & (np.abs(m.Y) < 7.5) & (np.abs(m.Z - 51) < 2.6) & (m.g > 0), "sq_iris")
    m.put((m.X > 6) & (m.Z > 58.0) & (np.abs(m.Y - 4) < 2.0) & (m.g > 0), KNOB2)
    return m


def palp():
    m = Part((-8, -8, -40), (36, 8, 10))
    for a, b, r0, r1, c in (((0, 0, 0), (17, 0, -2), 6, 6, RED3), ((17, 0, -2), (25, 0, -17), 5.6, 5, PEACH), ((25, 0, -17), (17, 0, -34), 4.4, 1.6, KNOB)):
        m.rod(a, b, r0, c, r1)
    for z in range(-32, -14, 4):
        m.rod((22, 0, z), (30, 0, z - 4), 0.9, KNOB2)
    return m


def cord():
    m = Part((-10, -3, -3), (10, 3, 3))
    m.rod((-8, 0, 0), (8, 0, 0), 2.1, KNOB)
    m.tint(np.mod(m.X, 5) < 1.6, PEACH2)
    return m


# --------------------------------------------------------------------- its back


def skin(m, q, seed, state=0, at=(0.0, 0.0), reach=40.0):
    """Soft skin in folds. state 1: light inside, that comes through where it is thin,
    in steps from the middle out; the folds over it stay skin. 2: burst."""
    f, n = m.noise(3.2, seed), m.noise(10, seed + 1, 2)
    m.tint(q, SOFT)
    m.tint(q & (n + 0.3 * (f - 0.5) > 0.60), SOFT3)
    m.tint(q & (n + 0.3 * (f - 0.5) < 0.42), SOFT2)
    fold = np.cos((m.X + 0.012 * m.Y ** 2 + 5 * (n - 0.5)) * math.tau / 13.0)
    m.tint(q & (fold < -0.72), CREASE)
    if state == 0:
        return
    d = np.hypot(m.X - at[0], (m.Y - at[1]) * 1.05) / reach + (n - 0.5) * 0.45
    thin = q & (fold > -0.72)
    if state == 1:
        m.tint(thin & (d < 1.0), LIT3)
        m.tint(thin & (d < 0.66) & (fold > -0.40), LIT)
        m.tint(thin & (d < 0.36) & (fold > 0.10), LIT2)
    else:
        m.tint(q & (d < 1.1), DEAD2)
        m.tint(q & (d < 0.95) & (fold < 0.1), DEAD)
        m.tint(q & (d < 1.0) & (f > 0.70), RED2)


def flesh(k=0, state=0):
    """What bulges in a hole in the ship. z 0 is the deck."""
    m = Part((-34, -28, -20), (34, 28, 14))
    n = m.noise(11, 120 + k, 2)
    top = 9.5 if state != 2 else -5.0
    q = (np.abs(m.X / 32.0) ** 2.5 + np.abs(m.Y / 26.0) ** 2.5 + np.abs((m.Z + 16) / (16.0 + top)) ** 2.5) ** (1 / 2.5)
    fold = np.cos((m.X + 0.012 * m.Y ** 2 + 5 * (n - 0.5)) * math.tau / 13.0)
    on = q < 1.0 + 0.10 * (n - 0.5) + 0.045 * fold
    m.put(on, SOFT)
    if state == 2:                                        # a pit, torn
        m.cut((np.hypot(m.X / 20.0, m.Y / 15.0) + 0.6 * (n - 0.5) < 0.9) & (m.Z > -14))
    skin(m, m.g > 0, 120 + k, state, (2 - 4 * k, 1), 29.0)
    return m


# along its back from the collar: how long, half as wide and half as tall at both ends
AB = ((66, 46, 40, 47, 41), (62, 47, 41, 38, 33), (56, 38, 33, 25, 22), (50, 25, 22, 9, 9))
LAP = 12


def back(i, state=0):
    """A length of its bare back, x 0 at its front end, running behind it (to -L)."""
    L, w0, t0, w1, t1 = AB[i]
    m = Part((-L - 6, -w0 - 8, -t0 - 7), (LAP, w0 + 8, t0 + 8))
    u = np.clip(-m.X / L, 0, 1)
    n = m.noise(12, 140 + i, 2)
    ring = np.abs(np.sin(m.X * math.pi / 15.5))
    end = np.sqrt(np.clip(1 - np.clip((-m.X - L + 8) / 14.0, 0, 1) ** 2, 0, 1)) * np.sqrt(np.clip(1 - np.clip(m.X / LAP, 0, 1) ** 2 * 0.5, 0, 1))
    w, t = (w0 + (w1 - w0) * u) * end, (t0 + (t1 - t0) * u) * end
    q = (np.abs(m.Y / np.maximum(w, 1)) ** 2.4 + np.abs(m.Z / np.maximum(t, 1)) ** 2.4) ** (1 / 2.4)
    m.put((q < 0.97 + 0.05 * ring + 0.05 * (n - 0.5)) & (end > 0.05), SOFT)
    if state == 2:
        m.cut((np.hypot((m.X + L * 0.5) / 20.0, m.Y / 22.0) + 0.6 * (n - 0.5) < 0.85) & (m.Z > t0 * 0.62))
    skin(m, m.g > 0, 140 + i, 0)
    m.tint(ring < 0.16, CREASE)
    if state:
        skin(m, (m.g > 0) & (m.Z > -t0 * 0.45), 140 + i, state, (-L * 0.5, 0), 44.0)
        m.tint(ring < 0.12, CREASE)
    if i == 3:                                            # the hooks it holds on inside a ship by
        for sd in (-1, 1):
            for a, b, r0, r1 in (((-44, sd * 6, 0), (-50, sd * 17, 3), 5, 5), ((-50, sd * 17, 3), (-40, sd * 26, 7), 5, 1.4)):
                m.rod(a, b, r0, RED, r1)
        m.tint(m.is_(RED) & (m.noise(4, 9) > 0.55), RED3)
    return m


def collar():
    """x 0 under its shield, back to -58."""
    m = Part((-62, -56, -46), (12, 56, 46))
    n = m.noise(12, 160, 2)
    ring = np.abs(np.sin(m.X * math.pi / 15.5))
    q = (np.abs(m.Y / 47.0) ** 2.4 + np.abs(m.Z / 38.0) ** 2.4) ** (1 / 2.4)
    m.put((q < 0.98 + 0.06 * ring + 0.05 * (n - 0.5)) & (m.X > -58), SOFT)
    skin(m, m.g > 0, 160, 0)
    m.tint(ring < 0.16, CREASE)
    return m


# --------------------------------------------------------------------- the ship

_ship = None


def ship():
    """All of it at once: x from its mouth (0) back to its engines (-HULL_L)."""
    global _ship
    if _ship is not None:
        return _ship
    m = Part((-HULL_L, -106, -FEET), (34, 106, 112))
    r = np.random.default_rng(1905)
    x = -m.X
    wide = np.interp(m.ax[0] * -1, (-16, 0, 40, 90, 150, 230, 300, 350, 400), (56, 58, 64, 68, 72, 74, 72, 64, 58))[:, None, None]
    z = m.Z
    half = wide - np.clip(z - 40, 0, 99) * 1.0 - np.clip(16 - z, 0, 99) * 0.9
    m.put((np.abs(m.Y) < half) & (z > 0) & (z < 58), HULL)
    # what stands on it: (from, to, half wide or (y0, y1), top)
    for a, b, w, h in ((30, 62, 30, 66), (112, 156, 30, 70), (120, 148, 20, 84), (126, 142, 11, 100), (196, 232, 32, 70), (204, 226, 20, 80), (270, 304, 30, 72), (276, 298, 18, 88), (342, 400, 46, 68), (350, 396, 30, 80), (358, 380, 14, 96)):
        m.put((x > a) & (x < b) & (np.abs(m.Y) < w - np.clip(z - h + 5, 0, 9)) & (z > 30) & (z < h), HULL)
    for a, b, sd in ((40, 102, 1), (124, 194, 1), (222, 294, 1), (24, 88, -1), (110, 156, -1), (190, 266, -1), (312, 354, 1), (286, 352, -1)):     # sponsons down its sides
        c = np.clip(np.maximum(a + 14 - x, x - b + 14), 0, 14) * 1.2
        m.put((x > a) & (x < b) & (m.Y * sd > 30) & (m.Y * sd < 98 - c - np.clip(z - 36, 0, 9) - np.clip(20 - z, 0, 9)) & (z > 12) & (z < 42), HULL)
    for y in (-42, -14, 14, 42):                                                # engine bells, long cold
        d = np.hypot(m.Y - y, z - 29)
        m.put((x > 376) & (d < 15), STEEL)
        m.cut((x > 386) & (d < 10.5))
        m.tint((x > 380) & (d < 12) & (d > 9), DARK)
    deep = m.deep()
    # plating: every plate its own step and its own shade, a dark seam between two
    row = (np.floor((m.Y + 200) / 17.0) * 37 + np.floor((z + 40) / 10.0) * 101).astype(int)
    off = np.array([r.uniform(0, 30) for _ in range(512)])[row % 512]
    lng = np.array([r.choice((19, 26, 34, 42)) for _ in range(512)])[row % 512]
    px = (x + off + 60) / lng
    plate = (np.floor(px).astype(int) * 131 + row * 17) % 4096
    roll = r.random(4096)[plate]
    shade = r.random(4096)[plate]
    seam = (np.mod(px, 1) * lng < 1.0) | (np.mod(m.Y + 200, 17.0) < 1.0) & (z > 40) | (np.mod(z + 40, 10.0) < 1.0) & (z < 40)
    solid = m.g > 0
    body = m.is_(HULL)
    # a mouth that was torn open, and all of its fore part gutted
    teeth = 15 * np.abs(((np.arctan2(m.Y / 60.0, (z - 29) / 30.0) * 19 / math.tau) % 1) - 0.5) * 2 + 9 * (m.noise(8, 170) - 0.5)
    ragged = 2 + teeth
    m.cut(np.broadcast_to(x < ragged, m.g.shape))
    inner = (np.abs(m.Y) < half - 9) & (z > 8) & (z < 50) & (x < 112)
    m.cut(inner)
    gone = body & (roll < 0.075) & (x > 22)                                       # plates that are gone: ribs, and dark behind them
    m.g[body & (roll > 0.62) & (deep <= 1)] = 0
    m.g[body & (roll > 0.82) & (deep <= 3)] = 0
    m.g[gone & (deep <= 5)] = 0
    m.g[body & seam & (deep <= 1)] = 0
    m.g[solid & ~inner & (x >= ragged) & gone & (deep <= 5) & (np.mod(x, 7) < 2.0) & (deep > 1)] = M[STEEL]
    m.tint(body & (shade < 0.40), HULL2)
    m.tint(body & (shade < 0.14), HULL3)
    m.tint(body & seam, STEEL)
    m.tint(body & (deep > 3), STEEL2)
    m.tint(body & (deep > 6), DARK)
    m.tint(body & (np.mod(x, 200) > 150) & (np.mod(x, 200) < 170) & (z > 20) & (deep <= 3) & ~seam, STRIPE)
    m.tint(body & (x > 34) & (x < 150) & (np.abs(m.Y) > 21) & (np.abs(m.Y) < 26) & (z > 60) & (deep <= 3), STRIPE)
    # rust that starts at the edges and runs
    a, b = m.noise(24, 171, 2), m.noise(4, 172)
    wear = a + 0.16 * (b - 0.5) + 0.05 * (roll - 0.5)
    m.tint(body & (deep <= 4) & (wear > 0.585), RUST)
    m.tint(body & (deep <= 4) & (wear > 0.665), RUST2)
    m.tint(body & (deep <= 2) & (np.mod(np.floor(m.Y / 2) * 7, 19) == 3) & (z < 42) & (z > 16) & (a > 0.50), RUST2)
    # windows, dark now but for a few
    lit = np.random.default_rng(6).random((HULL_L + 40,))[np.clip(np.floor(x).astype(int) + 20, 0, HULL_L + 39)]
    win = body & (deep <= 2) & (np.mod(x, 6) < 2.4) & ((np.abs(z - 74) < 1.6) | (np.abs(z - 64) < 1.3) | (np.abs(z - 30) < 1.4)) & (roll > 0.35)
    m.tint(win, DARK)
    m.tint(win & (lit < 0.06), "sq_win")
    # pipes, hatches and masts
    for _ in range(46):
        x0, y0 = -r.uniform(30, 380), r.uniform(-54, 54)
        col = m.g[int(x0) - m.lo[0], int(y0) - m.lo[1]]
        top = int(np.nonzero(col)[0].max()) + m.lo[2] + 1 if col.any() else 0
        if top < 40:
            continue
        what = r.integers(4)
        if what == 0:
            m.box((x0 - 5, y0 - 4, top - 1), (x0 + 5, y0 + 4, top + 3), STEEL)
            m.box((x0 - 3, y0 - 2, top + 3), (x0 + 3, y0 + 2, top + 5), STEEL2)
        elif what == 1:
            m.rod((x0, y0, top + 1), (x0 + r.uniform(16, 34), y0, top + 1), 1.6, RUST2 if r.random() < 0.5 else STEEL)
        elif what == 2:
            m.rod((x0, y0, top), (x0 + r.uniform(-4, 4), y0, top + r.uniform(6, 13)), 1.0, STEEL)
        else:
            m.box((x0 - 4, y0 - 4, top - 1), (x0 + 4, y0 + 4, top + 2), RUST)
    # the torn plates of its mouth, bent out round the rim
    for j in range(26):
        v = j / 26.0 * math.tau
        e = np.array((0, math.cos(v) * 58, math.sin(v) * 27))
        o = np.array((-r.uniform(18, 30), 0, 29)) + e
        p = o + np.array((r.uniform(30, 54), 0, 0)) + e * r.uniform(0.06, 0.40)
        m.rod(o, p, r.uniform(6.0, 8.5), (HULL, HULL2, HULL3, RUST)[int(r.integers(4))], 2.4)
    # the holes burned through it from inside
    for i, (hx, hy, hz, rx, ry) in enumerate(HOLES):
        d = np.hypot((x - hx) / rx, (m.Y - hy) / ry) + 0.28 * (m.noise(7, 175 + i, 2) - 0.5)
        over = (z > hz - 24)
        # nothing stands in the way of it: decks are cut down to where the hole is
        m.cut((d < 1.30) & (z > hz))
        m.cut((d < 1.0) & over)
        rim = (d < 1.28) & (d >= 1.0) & over
        m.tint(rim, DEAD)
        m.tint((d < 1.5) & (d >= 1.18) & over & (b > 0.42), RUST2)
    drop_scraps(m.g, 60)
    _ship = m
    return m


def rim():
    """The plates bent up round a hole in it, z 0 the deck: drawn over what is in the hole."""
    m = Part((-40, -34, -8), (40, 34, 22))
    r = np.random.default_rng(1911)
    for j in range(21):
        v = j / 21.0 * math.tau
        e = np.array((math.cos(v) * 29, math.sin(v) * 23.5, 0))
        o = np.array((0, 0, -5.0)) + e
        m.rod(o, o + e * r.uniform(0.04, 0.20) + np.array((0, 0, r.uniform(9, 19))), 3.4, (STEEL, HULL3, RUST2, HULL2, STEEL2)[j % 5], 1.1)
    return m


def hull(i):
    s = ship()
    x1 = 34 if i == 0 else -CUT * i
    x0 = -CUT * (i + 1)
    keep = s.g[x0 - s.lo[0]:x1 - s.lo[0]]
    ys, zs = np.nonzero(keep.any((0, 2)))[0], np.nonzero(keep.any((0, 1)))[0]
    w = max(-(ys[0] + s.lo[1]), ys[-1] + 1 + s.lo[1]) + 1
    m = Part((x0, -w, -1), (x1, w, zs[-1] + s.lo[2] + 1))
    m.g[:] = s.g[x0 - s.lo[0]:x1 - s.lo[0], -w - s.lo[1]:w - s.lo[1], -1 - s.lo[2]:m.hi[2] - s.lo[2]]
    # nobody sees in there: its sheet packs smaller for being empty
    m.g[(m.deep() > 7) & (np.abs(m.X - (x0 + x1) / 2.0) < (x1 - x0) / 2.0 - 7)] = M[DARK]
    return m


def turret():
    """An old twin gun; it turns on 0, its barrels forward."""
    m = Part((-22, -16, -2), (48, 16, 20))
    m.put((np.hypot(m.X, m.Y) < 13) & (m.Z > -2) & (m.Z < 4), STEEL2)
    m.put((m.X > -17 + np.clip(m.Z - 10, 0, 9)) & (m.X < 15 - np.clip(m.Z - 7, 0, 9) * 1.2) & (np.abs(m.Y) < 14 - np.clip(m.Z - 10, 0, 9)) & (m.Z >= 4) & (m.Z < 16), HULL2)
    n = m.noise(6, 180, 2)
    m.tint(m.is_(HULL2) & (n > 0.56), RUST)
    m.tint(m.is_(HULL2) & (n < 0.40), HULL3)
    m.tint(m.is_(HULL2, HULL3) & (np.abs(m.X + 6) < 1), STEEL2)
    for y in (-6, 6):
        m.rod((8, y, 9), (44, y, 10), 2.9, STEEL)
        m.rod((38, y, 10), (46, y, 10), 3.7, STEEL2)
        m.rod((16, y, 9), (24, y, 9.4), 3.8, RUST2)
        m.rod((45, y, 10), (48, y, 10), 1.8, DARK)
    return m


# ---------------------------------------------------------------- where it walks


def deck(k):
    """Deck plate that fills one square of the frame: where ships stood to be cut. 0 worn through, 1 the painted edge of a berth."""
    m = Part((-94, -94, -3), (94, 94, 3))
    n, f, r = m.noise(30, 210 + k, 2), m.noise(4, 212 + k), np.random.default_rng(214 + k)
    ragged = 0.10 * (m.noise(9, 216 + k, 2) - 0.5)
    edge = np.maximum(np.abs(m.X), np.abs(m.Y)) / 94.0
    hole = np.hypot(m.X - (24 if k else -30), m.Y - (40 if k else 26)) / (30 if k else 46) + 5 * ragged < 1
    corner = (m.X * (1 if k else -1) + m.Y) > (118 if k else 92) + 160 * ragged
    on = ~hole & ~corner & (edge < 0.99)
    m.put(on & (m.Z < 0), DARK)
    m.put(on & (m.Z >= -1) & (m.Z < 1), STEEL2)
    i, j = np.floor((m.X + 94) / 47.0).astype(int), np.floor((m.Y + 94) / 31.4).astype(int)
    tone = r.random((5, 7))[np.clip(i, 0, 4), np.clip(j, 0, 6)]
    m.tint(m.is_(STEEL2) & (tone > 0.88), STEEL)
    m.put(on & (tone < 0.045) & (m.Z >= -1), "sq_dark")                                         # a plate taken up
    seam = (np.mod(m.X + 94, 47.0) < 1.2) | (np.mod(m.Y + 94, 31.4) < 1.2)
    m.cut(seam & (m.Z >= 0))
    if k:
        band = (np.abs(m.X + 74) < 7) & (m.Z >= -1)
        m.tint(band & m.is_(STEEL, STEEL2) & (np.mod(m.X + m.Y, 18) < 9) & (f < 0.62), STRIPE)
        m.tint(m.is_(STEEL, STEEL2) & (np.abs(np.hypot(m.X - 20, m.Y + 30) - 34) < 2.4) & (f < 0.6), HULL3)
    m.tint(m.is_(STEEL, STEEL2, HULL3) & (n + 0.2 * (f - 0.5) > 0.60), RUST2)
    lip = near_edge(on)
    m.tint(on & lip & m.is_(STEEL, STEEL2, RUST2), RUST2)
    for _ in range(5):                                                                         # cuts a torch left
        a, x, y = r.uniform(0, 3.1), r.uniform(-70, 70), r.uniform(-70, 70)
        u, w = (m.X - x) * math.cos(a) + (m.Y - y) * math.sin(a), (m.Y - y) * math.cos(a) - (m.X - x) * math.sin(a)
        m.tint((np.abs(u) < 22) & (np.abs(w) < 1.1) & (m.Z >= -1), "sq_dark")
    return m


def near_edge(on):
    """Two cells in from any edge, seen from above."""
    flat = np.pad(on.any(2), 1)
    return (distance_transform_cdt(flat, "chessboard")[1:-1, 1:-1] <= 2)[..., None]


def beam(broken=False, live=False):
    """A length of the yard's frame, 200 long: two rails, a lattice and a power line."""
    m = Part((-100, -14, -9), (100, 14, 11))
    n, f = m.noise(12, 190, 2), m.noise(3, 191)
    for sd in (-1, 1):
        m.put((np.abs(m.Y - sd * 10) < 3.2) & (np.abs(np.abs(m.Z) - 6) < 1.6), STEEL)
        m.put((np.abs(m.Y - sd * 10) < 1.2) & (np.abs(m.Z) < 6), STEEL)
    zig = np.abs(np.mod(m.X, 40) - 20) - 10
    m.put((np.abs(m.Y - zig) < 2.0) & (np.abs(m.Z - 5) < 1.6), STEEL)
    m.put((np.mod(m.X, 40) < 3.4) & (np.abs(m.Y) < 10) & (np.abs(m.Z - 5) < 1.8), STEEL)
    m.tint(n + 0.3 * (f - 0.5) > 0.54, RUST)
    m.tint(n + 0.3 * (f - 0.5) > 0.63, RUST2)
    m.tint(n + 0.3 * (f - 0.5) < 0.36, STEEL2)
    m.put((np.abs(m.Y - 1.5 * np.sin(m.X * 0.09)) < 1.7) & (np.abs(m.Z - 8.2) < 1.6), "sq_arc" if live else DARK)
    if live:
        m.tint(m.is_(STEEL, STEEL) & (np.abs(m.Y) < 9) & (m.Z > 3), "sq_arc2")
    for x in range(-80, 100, 40):
        m.put((np.abs(m.X - x) < 2.2) & (np.abs(m.Y) < 3.2) & (np.abs(m.Z - 8) < 2.4), STEEL2)
    if broken:
        m.cut(np.abs(m.X - 8 + 0.8 * m.Y) + 26 * (m.noise(6, 193, 2) - 0.5) < 26)
        m.tint((np.abs(m.X - 8 + 0.8 * m.Y) < 42) & (f > 0.4), DEAD)
    return m


def node():
    m = Part((-22, -22, -12), (22, 22, 16))
    d = np.maximum(np.maximum(np.abs(m.X), np.abs(m.Y)), (np.abs(m.X) + np.abs(m.Y)) * 0.74)
    m.put((d < 20) & (m.Z > -10) & (m.Z < 9), STEEL)
    m.put((d < 15) & (m.Z >= 9) & (m.Z < 12), STEEL)
    m.put((d < 8) & (m.Z >= 12) & (m.Z < 15), STEEL2)
    n = m.noise(7, 195, 2)
    m.tint(n > 0.56, RUST)
    m.tint(n > 0.66, RUST2)
    for i in range(8):
        a = i * math.tau / 8 + 0.39
        m.egg((math.cos(a) * 16, math.sin(a) * 16, 9), 1.8, HULL2)
    return m


def cradle():
    """One of the arms that held a ship while it was cut up: stands on 0, bends over at the top."""
    m = Part((-24, -13, -2), (58, 13, 118))
    for sd in (-1, 1):
        m.rod((0, sd * 9, 0), (-12, sd * 7, 58), 4.0, STEEL)
        m.rod((-12, sd * 7, 58), (18, sd * 5, 100), 4.0, STEEL, 3)
    for i in range(6):
        z = 8 + 14 * i
        x = -12 * min(1, z / 58.0) + max(0, z - 58) * 0.71
        m.rod((x, -8, z), (x - 2, 8, z + 8), 1.8, HULL3)
    m.box((-20, -12, -2), (14, 12, 6), STEEL2)
    m.rod((18, 0, 100), (46, 0, 104), 5, STRIPE, 4)
    m.rod((46, 0, 104), (52, 0, 78), 3, STEEL2, 1.5)
    m.tint(m.is_(STRIPE) & (np.mod(m.X, 10) < 4), DARK)
    n = m.noise(8, 197, 2)
    m.tint(m.is_(STEEL, HULL3, STEEL2) & (n > 0.55), RUST)
    m.tint(m.is_(STEEL, HULL3, STEEL2, RUST) & (n > 0.66), RUST2)
    return m


def bit(k):
    m = Part((-12, -10, -8), (12, 10, 8))
    if k == 0:
        m.egg((0, 0, 0), (9, 7, 5), RED, 3)
        shell_tone(m, 200)
        m.egg((2, 1, 4), 2.6, KNOB)
    elif k == 1:
        m.put((np.abs(m.X + 0.4 * m.Y) < 9) & (np.abs(m.Y) < 7) & (np.abs(m.Z - 0.2 * m.X) < 2), HULL)
        m.tint(m.noise(5, 201) > 0.5, RUST)
        m.tint(m.Z < 0.2 * m.X - 0.5, STEEL2)
    else:
        m.rod((-10, -4, 0), (10, 5, 2), 2.2, STEEL)
        m.rod((-3, -8, -1), (2, 8, 1), 1.8, RUST)
    return m


PARTS = {"hull_%d" % i: (lambda i=i: hull(i)) for i in range(4)}
PARTS.update({"rim": rim, "turret": turret, "collar": collar, "shield": shield, "stalk": stalk, "palp": palp, "cord": cord, "thigh": thigh, "shin": shin, "toe": toe})
PARTS.update({"arm": arm, "wrist": wrist, "hand": lambda: hand(0.96), "finger": lambda: finger(0.96), "sarm": lambda: arm(0.68, 42, 72), "swrist": lambda: wrist(0.62, 52, 52), "shand": lambda: hand(0.60, 62), "sfinger": lambda: finger(0.60, 72)})
for _i in range(2):
    for _s, _e in enumerate(("", "_g", "_x")):
        PARTS["flesh_%d%s" % (_i, _e)] = lambda i=_i, s=_s: flesh(i, s)
        PARTS["ab_%d%s" % (_i, _e)] = lambda i=_i, s=_s: back(i, s)
PARTS.update({"ab_2": lambda: back(2), "ab_3": lambda: back(3), "beam": beam, "beam_x": lambda: beam(True), "beam_g": lambda: beam(False, True), "node": node, "cradle": cradle, "deck_0": lambda: deck(0), "deck_1": lambda: deck(1)})
PARTS.update({"bit_%d" % k: (lambda k=k: bit(k)) for k in range(3)})


def drop_scraps(g, least=40):
    lab, n = label(g > 0, np.ones((3, 3, 3)))
    if n > 1:
        size = np.bincount(lab.ravel())
        size[0] = 0
        g[(lab > 0) & (size[lab] < least)] = 0


def trim(m):
    """Cut to what it fills, its joint written down again."""
    f = m.g > 0
    lo, hi = [], []
    for i in range(3):
        q = np.nonzero(f.any(tuple(a for a in range(3) if a != i)))[0]
        lo.append(int(q[0]))
        hi.append(int(q[-1]) + 1)
    for i in range(2):
        lo[i] -= 1
        hi[i] += 1 + (hi[i] - lo[i] + 1) % 2
    out = Part([lo[i] + m.lo[i] for i in range(3)], [hi[i] + m.lo[i] for i in range(3)])
    src = np.pad(m.g, 4)
    out.g[:] = src[lo[0] + 4:hi[0] + 4, lo[1] + 4:hi[1] + 4, lo[2] + 4:hi[2] + 4]
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    slow = "--fast" not in sys.argv
    total = 0
    for n, make in PARTS.items():
        if args and n not in args and n.split("_")[0] not in args:
            continue
        m = make()
        drop_scraps(m.g)
        m = trim(m)
        m.book = "squatter"
        if n.split("_")[0] not in ("cord", "bit", "beam"):
            m.extra["true_shade"] = True
        sheet = (m.sx + 2) * (m.sz + 1)
        assert sheet <= 16384, (n, sheet)
        total += sheet * (m.sy + 2)
        m.export("vx_dp_squat_" + n, blend=slow, preview=slow)
        print("%-10s %s sheet %d joint %s" % (n, m.g.shape, sheet, m.extra["joint"]), flush=True)
    print("%.1f M texels" % (total / 1e6))


if __name__ == "__main__":
    main()
