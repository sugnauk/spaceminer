"""Records for the base's record player (godot/src/core/discs.gd DISCS,
godot/src/stations/record_player.gd):

    vx_rec_<key>      a record in its sleeve, facing south: the picture is built
                      up in layers in front of the board, the disc looks out on
                      the right. Shown whole on the player's screen, small in rooms
    vx_rec_blank      the place of one you have not found
    vx_rec_crate      the crate one leans on where somebody left it
    vx_rp_deck_0..4   the player on its console, with none to a full shelf of records
    vx_rp_disc        the disc that floats and turns over it (paint = its label)
    vx_rp_arm_0, _1   its reading arm, parked and over the disc
    vx_jb_body        a bar's jukebox (stations/jukebox.gd): the same disc turns
                      on its bed (paint = the inner arch, the song's colour)
    vx_jb_bubble      what rises in its two tubes while it plays

Run from the repo root:  python3 art/voxel/pipeline/records.py [names...] [--fast]

Fine voxels (half a world voxel), x = east, +y = north, z = up. A new record:
a function here that paints its sleeve, its name in SLEEVES and a row in DISCS.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402

W = 48                     # a sleeve's side
BACK = 4.0                 # the board's front face stands at this y; layers come toward you from it


class Grid(V.Model):
    def fill(self, mask, mat, **kw):
        return super().fill(np.broadcast_to(mask, self.g.shape), mat, **kw)


def model(sx, sy, sz):
    m = Grid(sx, sy, sz)
    m.extra["fine"] = 0.5
    m.book = "calm"
    return m


class Sleeve:
    """Paints on the board. u: -24..24 across, v: 0..48 up."""

    def __init__(self, ground, edge):
        self.m = model(W + 14, 14, W)
        x, y, z = self.m._grid()
        self.y = y
        self.u, self.v = x + 7, z
        r = np.hypot(self.u - 8, self.v - 24)
        self.m.fill((r < 22) & (y > 4.5) & (y < 6), "ca_black")
        self.m.fill((r < 22) & (np.abs(r % 4 - 2) < 0.5) & (y > 4.5) & (y < 6), "ca_coal")
        self.on = (np.abs(self.u) < 24) & (self.v < 48)
        self.m.fill(self.on & (y > BACK) & (y < 7), edge)
        self.art = (np.abs(self.u) < 22.5) & (self.v > 1.5) & (self.v < 46.5)
        self.lay(np.ones(1, bool), ground, 0)

    def lay(self, mask, mat, d=1):
        """A layer d voxels proud of the board (0: its own face)."""
        self.m.fill(mask & self.art & (self.y > BACK - d) & (self.y < BACK + 1), mat)

    def bands(self, mats, lo=0.0, hi=48.0):
        """The ground in bands of colour, bottom to top."""
        h = (hi - lo) / len(mats)
        for i, c in enumerate(mats):
            self.lay((self.v >= lo + i * h) & (self.v < lo + (i + 1) * h + 0.01), c, 0)

    def disc(self, cu, cv, r, mat, d=1, inner=0.0):
        q = np.hypot(self.u - cu, self.v - cv)
        self.lay((q < r) & (q >= inner), mat, d)

    def rect(self, u0, v0, u1, v1, mat, d=1):
        self.lay((self.u > u0) & (self.u < u1) & (self.v > v0) & (self.v < v1), mat, d)

    def line(self, u0, v0, u1, v1, w, mat, d=1):
        du, dv = u1 - u0, v1 - v0
        k = np.clip(((self.u - u0) * du + (self.v - v0) * dv) / (du * du + dv * dv), 0, 1)
        self.lay(np.hypot(self.u - u0 - k * du, self.v - v0 - k * dv) < w, mat, d)

    def stars(self, seed, n, mat="ca_white", lo=20):
        rng = np.random.RandomState(seed)
        for _ in range(n):
            a, b = rng.randint(-21, 21), rng.randint(lo, 45)
            self.rect(a, b, a + 1, b + 1, mat, 1)


def slow():
    """A ring station, turning."""
    s = Sleeve("ca_navy", "ca_cream")
    s.bands(["ca_teal", "ca_navy", "ca_navy", "ca_night"])
    s.stars(3, 22)
    s.disc(-4, 10, 17, "ca_sand", 1)
    s.disc(-7, 13, 12, "ca_cream", 2)
    q = np.hypot(s.u - 4, (s.v - 28) * 1.35)
    for k in range(6):
        a = k * math.pi / 3 + 0.3
        s.line(4, 28, 4 + 14 * math.cos(a), 28 + 10.4 * math.sin(a), 0.8, "ca_silver", 4)
    s.lay((q < 16) & (q > 12.6), "ca_white", 5)
    s.lay((q < 14.9) & (q > 13.8), "ca_teal", 6)
    s.disc(4, 28, 4, "ca_coral", 7)
    s.disc(4, 28, 1.8, "ca_cream", 8)
    return s.m


def ship():
    """One small ship before a very large sun."""
    s = Sleeve("ca_maroon", "ca_sand")
    s.bands(["ca_night", "ca_plum", "ca_maroon", "ca_rust"])
    for k, (r, c) in enumerate(((19, "ca_rust"), (16.5, "ca_orange"), (13.5, "ca_yellow"))):
        s.disc(3, 27, r, c, k + 1)
    for v in (15, 18.5, 22.5):
        s.rect(-24, v, 24, v + 1.2, "ca_maroon", 4)
    s.lay((np.abs(s.v - 27) < 2.4 - (s.u + 6) * 0.16) & (s.u > -13) & (s.u < 9), "ca_night", 6)
    s.lay((np.abs(s.v - 27) < (4 - s.u) * 0.55) & (s.u > -9) & (s.u < -1), "ca_night", 5)
    s.rect(-15, 25.6, -12.6, 28.4, "ca_ice", 6)
    s.line(-22, 27, -16, 27, 0.7, "ca_ice", 5)
    s.rect(3, 27.2, 6, 28.4, "ca_sky", 7)
    return s.m


def river():
    """The last train over the water, the town lit behind it."""
    s = Sleeve("ca_night", "ca_blue")
    s.bands(["ca_night", "ca_navy", "ca_plum", "ca_violet", "ca_pink"])
    h = [16, 27, 21, 33, 25, 38, 23, 30, 19, 28]
    rng = np.random.RandomState(5)
    for i, t in enumerate(h):
        a = -23 + i * 4.7
        d = 1 + i % 3
        s.rect(a, 12, a + 4.4, t + 6, ("ca_black", "ca_night", "ca_coal")[i % 3], d)
        for v in range(17, t + 4, 3):
            for w in (1, 3):
                if rng.rand() < 0.5:
                    s.rect(a + w - 0.5, v, a + w + 0.6, v + 1.4, ("ca_yellow", "ca_cyan", "ca_pink")[rng.randint(3)], d)
    s.rect(-24, 11, 24, 13, "ca_silver", 6)
    for a in (-16, 0, 16):
        s.rect(a - 1, 1, a + 1, 11, "ca_grey", 5)
    s.lay((s.u > -20) & (s.u < 15 - np.abs(s.v - 15.5) * 0.8) & (s.v > 13) & (s.v < 19), "ca_blue", 8)
    s.lay((s.u > -18) & (s.u < 10) & (s.v > 15.4) & (s.v < 17.4) & (((s.u + 40) % 4) < 3), "ca_cream", 9)
    for v in (3, 6, 8):
        s.lay((np.abs(((s.u * 1.0 + v * 5) % 13) - 6) < 3) & (s.v > v) & (s.v < v + 1), "ca_cyan", 2)
    return s.m


def moon():
    """A bar sign at the bottom of a deep round shaft."""
    s = Sleeve("ca_black", "ca_pink")
    for k, c in enumerate(("ca_plum", "ca_violet", "ca_night", "ca_plum", "ca_black")):
        r = 22 - k * 3.6
        s.disc(0, 26 - k * 1.2, r, c, 6 - k if k < 5 else 1, r - 3.6 if k < 4 else 0)
    s.disc(0, 22, 9, "ca_night", 1)
    s.lay((np.abs(s.u) < (s.v - 20) * 0.95) & (s.v < 27), "ca_cyan", 3)                 # a glass, half full
    s.lay((np.abs(s.u) < (s.v - 21.6) * 0.95) & (s.v > 24.6) & (s.v < 27), "ca_night", 4)
    s.rect(-0.8, 15.4, 0.8, 21, "ca_cyan", 3)
    s.rect(-3.6, 14.4, 3.6, 15.8, "ca_cyan", 3)
    s.line(0.6, 23.4, 5, 29.6, 0.6, "ca_yellow", 5)
    s.disc(1.2, 23.8, 1.3, "ca_pink", 5)
    for k in range(9):
        a = k * math.tau / 9
        s.disc(20 * math.cos(a), 26 + 20 * math.sin(a), 1.1, "ca_yellow", 7)
    return s.m


def dome():
    """Warm lamps under a glass dome, snow outside."""
    s = Sleeve("ca_ice", "ca_white")
    s.bands(["ca_ice", "ca_sky", "ca_blue", "ca_navy"])
    s.lay(s.v < 12 + 2 * np.sin(s.u * 0.2), "ca_white", 2)
    q = np.hypot(s.u, s.v - 11)
    s.lay((q < 18) & (s.v > 11), "ca_orange", 2)
    s.lay((q < 14.5) & (s.v > 11), "ca_yellow", 1)
    for a, w, h in ((-9, 5, 8), (-3, 6, 12), (4, 5, 9), (9.4, 4, 6)):
        s.rect(a - w / 2, 11, a + w / 2, 11 + h, "ca_brown", 4)
        s.rect(a - 0.9, 13.4, a + 0.9, 15.8, "ca_cream", 5)
    for a in (-0.5, 0.0, 0.5):
        s.lay((np.abs(s.u - math.sin(a) * q) < 0.7) & (q < 18) & (q > 12) & (s.v > 11), "ca_white", 5)
    s.lay((q < 19.4) & (q > 17.8) & (s.v > 10), "ca_white", 6)
    s.rect(-21, 9, 21, 11.4, "ca_silver", 6)
    rng = np.random.RandomState(9)
    for _ in range(30):
        a, b = rng.randint(-21, 21), rng.randint(5, 45)
        s.rect(a, b, a + 1.6, b + 1.6, "ca_white", 7)
    return s.m


def island():
    """The sun going into the sea behind a harbour light."""
    s = Sleeve("ca_coral", "ca_cream")
    s.bands(["ca_teal", "ca_teal", "ca_coral", "ca_orange", "ca_yellow", "ca_cream"])
    s.disc(-3, 20, 14, "ca_red", 2)
    s.disc(-3, 20, 11, "ca_coral", 3)
    s.lay(s.v < 18, "ca_teal", 4)
    for k in range(5):
        v = 15.6 - k * 3
        w = 13 - k * 1.7
        s.lay((np.abs(s.u + 3 + (k % 2) * 2) < w) & (s.v > v) & (s.v < v + 1.2), "ca_yellow" if k < 2 else "ca_cyan", 5)
    s.lay((np.hypot((s.u - 15) * 0.7, s.v - 14) < 8) & (s.v > 14), "ca_pine", 6)
    s.lay((np.abs(s.u - 15) < 3 - (s.v - 20) * 0.07) & (s.v > 18) & (s.v < 36), "ca_white", 7)
    s.lay((np.abs(s.u - 15) < 3) & (np.abs(s.v - 26) < 1.6), "ca_red", 7)
    s.rect(12, 36, 18, 37.4, "ca_night", 8)
    s.rect(13.2, 37.4, 16.8, 40, "ca_yellow", 7)
    s.lay((np.abs(s.u - 15) < 42.6 - s.v) & (s.v > 40), "ca_red", 7)
    s.lay((s.v > 9) & (s.v < 11.4) & (np.abs(s.u + 12) < 3 + (s.v - 9)), "ca_night", 7)
    s.lay((s.v > 11.8) & (s.u > -12) & (s.u < -12 + (20 - s.v) * 0.7), "ca_cream", 7)
    return s.m


def spire():
    """Crystal towers inside one another, six sides each."""
    s = Sleeve("ca_night", "ca_lilac")
    s.bands(["ca_violet", "ca_plum", "ca_night", "ca_night"])
    hexa = lambda r: np.maximum(np.abs(s.u), np.abs(s.u) * 0.5 + np.abs(s.v - 24) * 0.866) < r
    for k, c in enumerate(("ca_plum", "ca_violet", "ca_lilac", "ca_night")):
        s.lay(hexa(20.5 - k * 2.6), c, k + 1)
    for cu, w, top, c, c2 in ((-7, 3.4, 30, "ca_teal", "ca_cyan"), (7, 3.2, 27, "ca_blue", "ca_sky"), (0, 4.2, 38, "ca_cyan", "ca_ice")):
        body = (np.abs(s.u - cu) < np.minimum(w, (top - s.v) * 0.6)) & (s.v > 11)
        s.lay(body, c, 6)
        s.lay(body & (s.u < cu - 0.4), c2, 7)
    s.lay(hexa(13) & (s.v < 13.5), "ca_lilac", 8)
    return s.m


def fort():
    """A caravan coming in through the gate."""
    s = Sleeve("ca_sand", "ca_brown")
    s.bands(["ca_sand", "ca_orange", "ca_yellow", "ca_cream"])
    s.disc(0, 25, 10, "ca_white", 1)
    s.lay(s.v < 11 + 1.6 * np.sin(s.u * 0.25 + 1), "ca_sand", 2)
    arch = (np.abs(s.u) < 12) & ((s.v < 24) | (np.hypot(s.u, s.v - 24) < 12))
    s.lay(~arch & (s.v < 40), "ca_rust", 6)
    s.lay(~arch & (np.abs(s.u) < 14.4) & ((s.v < 24) | (np.hypot(s.u, s.v - 24) < 14.4)), "ca_brown", 7)
    s.lay((s.v >= 40) & (s.v < 43.4) & (((s.u + 24) % 8) < 4.6), "ca_rust", 6)
    for a, h in ((-19, 30), (19, 30)):
        s.rect(a - 1.2, h - 4, a + 1.2, h + 1, "ca_night", 6)
        s.disc(a, h + 1, 1.2, "ca_night", 6)
    for a, k in ((-7.4, 1.0), (0, 0.85), (6.4, 0.7)):           # beasts with loads
        z0 = 8.0
        s.lay((np.hypot((s.u - a) / (3.0 * k), (s.v - z0 - 5 * k) / (2.0 * k)) < 1), "ca_night", 4)
        s.rect(a - 1.6 * k, z0 + 5.5 * k, a + 1.2 * k, z0 + 9 * k, "ca_red", 4)
        s.line(a + 2.4 * k, z0 + 5 * k, a + 4 * k, z0 + 9 * k, 0.8 * k, "ca_night", 4)
        for q in (-1.8, 1.6):
            s.rect(a + q * k - 0.6, z0 - 1, a + q * k + 0.6, z0 + 5 * k, "ca_night", 4)
    return s.m


def crater():
    """The night shift at the furnace, pouring."""
    s = Sleeve("ca_maroon", "ca_coal")
    s.bands(["ca_black", "ca_maroon", "ca_maroon", "ca_red", "ca_rust"])
    for a, w, h in ((-18, 3, 34), (-11, 2.6, 40), (16, 3.4, 37)):
        s.rect(a - w, 6, a + w, h, "ca_night", 2)
        s.rect(a - w, h - 3, a + w, h - 1.6, "ca_orange", 3)
        for k in range(4):
            s.disc(a + k * 2.4, h + 2.6 + k * 2.2, 2.2 + k * 0.7, "ca_grey" if k % 2 else "ca_coal", 1)
    q = (np.abs(s.u - 3) < 8 + (s.v - 24) * 0.25) & (s.v > 22) & (s.v < 35)
    s.lay(q, "ca_coal", 5)
    s.lay(q & (s.v > 32.4), "ca_grey", 6)
    s.lay((np.abs(s.u - 3) < 8) & (s.v > 34) & (s.v < 36), "ca_yellow", 5)
    s.lay((np.abs(s.u + 6.4) < 1.5) & (s.v < 32) & (s.v > 6), "ca_yellow", 6)
    s.lay((np.abs(s.u + 6.4) < 2.6) & (s.v < 31) & (s.v > 6), "ca_orange", 5)
    s.lay(s.v < 7 + 3.4 * np.exp(-((s.u + 6.4) / 6) ** 2), "ca_orange", 6)
    s.lay(s.v < 4.4 + 2.4 * np.exp(-((s.u + 6.4) / 5) ** 2), "ca_yellow", 7)
    s.rect(12, 7, 14.4, 13.4, "ca_black", 8)                    # who minds it
    s.disc(13.2, 15, 1.7, "ca_black", 8)
    s.line(12.4, 12, 7.6, 14.4, 0.7, "ca_black", 8)
    return s.m


def concord():
    """A lantern over white columns."""
    s = Sleeve("ca_navy", "ca_brass")
    s.bands(["ca_navy", "ca_blue", "ca_navy", "ca_night"])
    ang = np.arctan2(s.v - 30, s.u)
    s.lay((np.abs((ang / (math.tau / 16)) % 1 - 0.5) < 0.2) & (np.hypot(s.u, s.v - 30) > 7), "ca_brass", 1)
    for a in (-18, -11, 11, 18):
        s.rect(a - 2.2, 6, a + 2.2, 25, "ca_white", 4)
        s.rect(a - 0.4, 7, a + 0.4, 24, "ca_silver", 5)
        s.rect(a - 3, 24, a + 3, 26, "ca_cream", 5)
    for k in range(3):
        s.rect(-23 + k * 1.6, 2 + k * 1.6, 23 - k * 1.6, 3.8 + k * 1.6, "ca_cream", 7 - k)
    s.disc(0, 30, 7.6, "ca_brass", 4)
    s.disc(0, 30, 5.6, "ca_cream", 5)
    s.disc(0, 30, 3, "ca_white", 6)
    s.rect(-1.2, 37, 1.2, 46, "ca_brass", 4)
    s.rect(-3.4, 6, 3.4, 16, "ca_night", 2)
    return s.m


def rust():
    """The haulers' fiddle."""
    s = Sleeve("ca_teal", "ca_rust")
    s.bands(["ca_pine", "ca_teal", "ca_teal", "ca_pine"])
    for k in range(7):
        s.line(-24 + k * 9, 0, -36 + k * 9 + 24, 48, 0.6, "ca_pine", 1)
    c, d = math.cos(0.5), math.sin(0.5)
    a = s.u * c - (s.v - 22) * d                               # along the fiddle's width and neck
    b = s.u * d + (s.v - 22) * c
    body = (np.hypot(a / 9.6, (b + 9) / 8.4) < 1) | (np.hypot(a / 7.6, (b - 3.4) / 6.4) < 1)
    waist = np.hypot(np.abs(a) - 10.4, b + 2.2) < 3.6
    s.lay(body & ~waist, "ca_brown", 4)
    inner = (np.hypot(a / 8.2, (b + 9) / 7) < 1) | (np.hypot(a / 6.2, (b - 3.4) / 5) < 1)
    s.lay(inner & ~(np.hypot(np.abs(a) - 10.4, b + 2.2) < 4.8), "ca_rust", 5)
    s.lay((np.abs(a) < 1.5) & (b > 0) & (b < 24), "ca_black", 6)
    s.lay((np.abs(a) < 2.6) & (np.abs(b - 22) < 2), "ca_brown", 6)
    s.lay((np.abs(np.abs(a) - 0.8) < 0.4) & (b > -11) & (b < 22), "ca_cream", 7)
    s.lay((np.abs(a) < 3) & (np.abs(b + 7) < 0.8), "ca_cream", 6)
    s.lay((np.abs(np.abs(a) - 4) < 0.6) & (np.abs(b + 6) < 3), "ca_black", 5)
    s.line(-21, 12, 20, 5, 0.8, "ca_sand", 8)                   # the bow
    s.line(-21, 13.6, 20, 6.6, 0.5, "ca_white", 8)
    return s.m


def outlaw():
    """A door left open, and somebody already in it."""
    s = Sleeve("ca_black", "ca_red")
    s.bands(["ca_black", "ca_night", "ca_night", "ca_black"])
    s.lay((s.v < 12) & (np.abs(s.u - (12 - s.v) * 0.0) < 6 + (12 - s.v) * 1.25), "ca_orange", 1)
    s.rect(-8.4, 11, 8.4, 41, "ca_maroon", 3)
    s.rect(-6.4, 11, 6.4, 39, "ca_yellow", 2)
    s.m.fill((np.abs(s.u) < 6.4) & (s.v > 12) & (s.v < 39) & (s.y < BACK - 2), "empty")
    s.lay((s.u > 6.4) & (s.u < 15) & (s.v > 11 - (s.u - 6.4) * 0.5) & (s.v < 39 + (s.u - 6.4) * 0.34), "ca_red", 5)
    s.disc(12.6, 24, 1.1, "ca_brass", 7)
    s.lay((np.abs(s.u + 0.6) < 3.6 - (s.v - 12) * 0.05) & (s.v > 10) & (s.v < 27), "ca_black", 6)
    s.disc(-0.6, 29.4, 2.6, "ca_black", 6)
    s.rect(-5.4, 30.6, 4.2, 31.8, "ca_black", 7)               # the hat
    s.rect(-3, 31.6, 1.8, 34.4, "ca_black", 6)
    s.line(-4, 24, -5.6, 16, 1.2, "ca_black", 6)
    s.lay((np.abs(s.u + 0.6 + (12 - s.v) * 0.3) < 2.6 + (12 - s.v) * 0.2) & (s.v < 11), "ca_black", 3)
    return s.m


def oruun():
    """Rings on still water under a bell."""
    s = Sleeve("ca_plum", "ca_lilac")
    s.bands(["ca_violet", "ca_plum", "ca_plum", "ca_night"])
    q = np.hypot(s.u * 0.62, (s.v - 12) * 1.5)
    for k in range(4):
        r = 14.4 - k * 3.6
        s.lay((q < r) & (q > r - 1.5), ("ca_violet", "ca_blue", "ca_sky", "ca_ice")[k], 2 + k)
    h = s.v - 22
    s.lay((h > 0) & (h < 14) & (np.abs(s.u) < 8.6 - 6.2 * (np.clip(h, 0, 14) / 14) ** 2.2), "ca_lilac", 5)
    s.lay((h > 1.6) & (h < 13) & (s.u < -1) & (np.abs(s.u) < 7 - 6 * (np.clip(h, 0, 14) / 14) ** 2.2), "ca_white", 6)
    s.rect(-10, 21, 10, 23, "ca_brass", 7)
    s.disc(0, 20, 2, "ca_brass", 6)
    s.rect(-1, 36, 1, 46, "ca_brass", 5)
    s.stars(12, 14, "ca_ice", 24)
    return s.m


def house():
    """Keys, a crescent and one star, after midnight."""
    s = Sleeve("ca_night", "ca_brass")
    s.bands(["ca_plum", "ca_navy", "ca_night", "ca_black"])
    s.disc(5, 31, 10.5, "ca_brass", 3)
    s.disc(5, 31, 8.8, "ca_cream", 4)
    bite = np.hypot(s.u - 9.4, s.v - 33.4) < 8.6
    s.m.fill(bite & (s.y < BACK) & s.art, "empty")
    s.lay(bite, "ca_night", 0)
    s.lay((np.abs(s.u + 11) + np.abs(s.v - 35) < 4.4) & (np.minimum(np.abs(s.u + 11), np.abs(s.v - 35)) < 1.2), "ca_white", 4)
    s.stars(8, 10, "ca_brass", 22)
    for k in range(8):
        a = -22.4 + k * 5.6
        s.rect(a + 0.4, 1, a + 5.4, 17, "ca_white", 5)
        s.rect(a + 0.4, 1, a + 5.4, 3, "ca_cream", 6)
    for k in (1, 2, 4, 5, 6):
        a = -22.4 + k * 5.6
        s.rect(a - 1.4, 7.4, a + 1.7, 17, "ca_black", 7)
    s.rect(-24, 17, 24, 19, "ca_red", 6)
    return s.m


def runner():
    """Already over the hills."""
    s = Sleeve("ca_red", "ca_white")
    s.bands(["ca_night", "ca_maroon", "ca_red", "ca_coral", "ca_orange", "ca_cream"])
    s.lay(s.v < 13 + 5 * np.sin(s.u * 0.16 + 0.8), "ca_night", 2)
    s.lay(s.v < 7 + 4 * np.sin(s.u * 0.2 + 3), "ca_black", 4)
    for k in range(9):
        v = 15 + k * 3.1
        s.rect(-24, v, -6 + (k * 7) % 11, v + 0.9, ("ca_white", "ca_yellow", "ca_cyan")[k % 3], 3 + k % 2)
    t = (s.u - 14) * 0.9 + (s.v - 30) * 0.44
    n = -(s.u - 14) * 0.44 + (s.v - 30) * 0.9
    s.lay((t < 7) & (t > -13) & (np.abs(n) < np.minimum(2.6, (7 - t) * 0.4)), "ca_white", 7)
    s.lay((t < -3) & (t > -12) & (np.abs(n) < (-1 - t) * 0.7), "ca_silver", 6)
    s.lay((t < 3) & (t > 0) & (np.abs(n) < 1.2), "ca_night", 8)
    s.lay((t < -13) & (t > -19) & (np.abs(n) < (t + 19) * 0.4), "ca_yellow", 6)
    return s.m


def roofs():
    """One window still lit."""
    s = Sleeve("ca_navy", "ca_sky")
    s.bands(["ca_blue", "ca_blue", "ca_navy", "ca_night"])
    s.stars(17, 16, "ca_ice", 26)
    s.disc(11, 36, 5.6, "ca_ice", 1)
    s.disc(9.6, 37, 1.2, "ca_silver", 2)
    s.disc(13, 34, 1.5, "ca_silver", 2)
    for a, w, h, c, d in ((-20, 6, 26, "ca_navy", 2), (-6, 7, 23, "ca_navy", 2), (10, 6, 25, "ca_navy", 2), (20, 5, 21, "ca_navy", 2),
                          (-14, 7, 18, "ca_night", 4), (3, 7, 16, "ca_night", 4), (17, 7, 14, "ca_night", 4), (-20, 8, 8, "ca_black", 7), (14, 11, 7, "ca_black", 7)):
        s.rect(a - w, 0, a + w, h, c, d)
        s.rect(a - w, h, a + w, h + 1.2, "ca_blue", d + 1)
    s.rect(-15, 19, -12, 24, "ca_night", 4)
    s.line(5, 17, 5, 25, 0.6, "ca_silver", 5)
    for v, w in ((19.6, 3.6), (22, 2.6), (24.4, 1.6)):
        s.line(5 - w, v, 5 + w, v, 0.45, "ca_silver", 5)
    s.disc(-8, 20.6, 2.4, "ca_night", 4)
    s.rect(-1, 8, 4.4, 13.4, "ca_brown", 5)
    s.rect(-0.2, 8.8, 3.6, 12.6, "ca_yellow", 6)
    s.rect(1.4, 8.8, 2, 12.6, "ca_brown", 7)
    return s.m


def ice():
    """The first light in months."""
    s = Sleeve("ca_navy", "ca_sky")
    s.bands(["ca_sky", "ca_ice", "ca_teal", "ca_blue", "ca_navy", "ca_night"])
    for k, c in enumerate(("ca_teal", "ca_green", "ca_cyan")):
        w = 36 + k * 2.4 + 3 * np.sin(s.u * 0.17 + k * 1.1)
        s.lay(np.abs(s.v - w) < 1.6, c, 1 + k)
    for a, h, k, c, c2, d in ((-13, 32, 1.1, "ca_sky", "ca_ice", 3), (13, 29, 1.2, "ca_sky", "ca_ice", 3), (1, 25, 1.3, "ca_ice", "ca_white", 5)):
        t = (h - s.v) / k
        s.lay(np.abs(s.u - a) < t, c, d)
        s.lay((s.u - a < 0) & (np.abs(s.u - a) < t), c2, d + 1)
    s.disc(22, 16, 5, "ca_yellow", 2)
    s.lay(s.v < 8 + np.sin(s.u * 0.3), "ca_white", 7)
    s.line(-12, 4, 8, 6, 0.7, "ca_sky", 8)
    return s.m


def green():
    """Lying in long grass under two moons."""
    s = Sleeve("ca_teal", "ca_green")
    s.bands(["ca_pine", "ca_green", "ca_teal", "ca_sky", "ca_ice", "ca_cream"])
    s.disc(-7, 31, 9.4, "ca_white", 1)
    s.disc(-4.6, 32.6, 6.4, "ca_cream", 2)
    s.disc(11, 38, 3.6, "ca_coral", 2)
    rng = np.random.RandomState(4)
    for k in range(34):
        a = rng.uniform(-23, 23)
        h = rng.uniform(13, 30) * (0.6 + 0.4 * abs(a) / 23)
        lean = rng.uniform(1, 6)
        d = 3 + k % 5
        c = ("ca_pine", "ca_green", "ca_olive", "ca_lime", "ca_pine")[k % 5]
        t = np.clip(s.v / h, 0, 1)
        s.lay((np.abs(s.u - a - lean * t ** 2) < 1.6 * (1 - t) + 0.45) & (s.v < h), c, d)
        if k % 6 == 0:
            s.disc(a + lean, h, 1.5, ("ca_yellow", "ca_white")[k % 4 // 2], d + 1)
    return s.m


def glass():
    """Crystals that ring, and the rings."""
    s = Sleeve("ca_night", "ca_teal")
    s.bands(["ca_teal", "ca_navy", "ca_night", "ca_night"])
    q = np.hypot(s.u, s.v - 12)
    for k in range(5):
        s.lay((np.abs(q - 15 - k * 5) < 0.9), ("ca_cyan", "ca_teal", "ca_blue", "ca_violet", "ca_plum")[k], 1)
    for a, lean, w, h, c, c2, d in ((-10, -0.5, 3, 16, "ca_teal", "ca_cyan", 3), (10, 0.5, 3, 17, "ca_teal", "ca_cyan", 3), (-5, -0.22, 3.4, 23, "ca_blue", "ca_sky", 5),
                                    (6, 0.24, 3, 20, "ca_blue", "ca_sky", 5), (0, 0.0, 3.8, 29, "ca_sky", "ca_white", 7)):
        cu = a * 0.5 + lean * (s.v - 8)
        body = (np.abs(s.u - cu) < np.minimum(w, (h + 5 - s.v) * 0.62)) & (s.v > 6)
        s.lay(body, c, d)
        s.lay(body & (s.u < cu - 0.3), c2, d + 1)
    s.lay(s.v < 9 - np.abs(s.u) * 0.1, "ca_black", 8)
    return s.m


def airless():
    """Noon, and the sky is black."""
    s = Sleeve("ca_black", "ca_grey")
    s.stars(21, 26, "ca_white", 16)
    s.disc(-12, 38, 4.4, "ca_white", 2)
    for a in range(8):
        t = a * math.pi / 4
        s.line(-12 + 6 * math.cos(t), 38 + 6 * math.sin(t), -12 + 8 * math.cos(t), 38 + 8 * math.sin(t), 0.6, "ca_cream", 2)
    q = np.hypot(s.u - 4, s.v + 26)
    s.lay(q < 43, "ca_grey", 3)
    s.lay(q < 40.6, "ca_silver", 4)
    for a, v, r in ((-12, 8, 3), (2, 6, 2.2), (-3, 11, 1.6), (17, 6, 2.6)):
        s.disc(a, v, r, "ca_grey", 5)
        s.disc(a + 0.5, v - 0.5, r - 1, "ca_coal", 5)
    for q_ in (-3.6, 3.6):                                      # a small lander
        s.line(10 + q_ * 0.5, 18, 10 + q_ * 1.3, 13.4, 0.7, "ca_brass", 6)
        s.rect(10 + q_ * 1.3 - 1.4, 12.6, 10 + q_ * 1.3 + 1.4, 13.8, "ca_brass", 7)
    s.rect(6, 17, 14, 21, "ca_brass", 6)
    s.lay((np.abs(s.u - 10) < 3.6 - np.maximum(s.v - 24, 0) * 0.8) & (s.v > 21) & (s.v < 27), "ca_white", 6)
    s.disc(10, 23.6, 1.3, "ca_sky", 7)
    return s.m


SLEEVES = {f.__name__: f for f in (slow, ship, river, moon, dome, island, spire, fort, crater, concord, rust, outlaw, oruun, house, runner, roofs, ice, green, glass, airless)}


def blank():
    m = model(W + 14, 14, W)
    x, y, z = m._grid()
    u = x + 7
    m.fill((np.abs(u) < 24) & (y > BACK) & (y < 7), "ca_coal")
    m.fill((np.abs(u) < 22.5) & (z > 1.5) & (z < 46.5) & (y > BACK) & (y < 5), "ca_night")
    q = np.hypot(u, z - 24)
    m.fill((q < 13) & (q > 11.4) & (y > BACK - 1) & (y < 5), "ca_grey")
    m.fill((q < 3) & (y > BACK - 1) & (y < 5), "ca_grey")
    return m


def crate():
    """Slatted wood, some old sleeves in it."""
    m = model(34, 20, 20)
    x, y, z = m._grid()
    m.fill((np.abs(x) < 15) & (np.abs(y) < 8) & (z < 14), "wood_warm2")
    m.fill((np.abs(x) < 13.6) & (np.abs(y) < 6.6) & (z > 1) & (z < 14), "empty")
    for k in range(3):
        m.fill((np.abs(x) < 16) & (np.abs(y) < 9) & ((np.abs(x) > 14) | (np.abs(y) > 7)) & (np.abs(z - 2.5 - k * 5) < 1.9), "wood_warm")
    for a in (-15, 15):
        for b in (-8, 8):
            m.fill((np.abs(x - a) < 1.4) & (np.abs(y - b) < 1.4) & (z < 15), "wood_warm2")
    cs = ["ca_teal", "ca_sand", "ca_navy", "ca_rust", "ca_cream", "ca_pine", "ca_plum", "ca_grey"]
    for k, c in enumerate(cs):
        m.fill((np.abs(x + 11.4 - k * 2.6) < 1.0) & (np.abs(y - 0.6) < 6) & (z > 1) & (z < 16 + (k * 5) % 3), c)
    return m


def rr(x, y, hx, hy, r):
    return np.hypot(np.maximum(np.abs(x) - hx + r, 0), np.maximum(np.abs(y) - hy + r, 0)) < r


DISC_X = -14                # the middle of the deck's well (record_player.gd DISC)


def deck(n):
    """A low console: white shell, wood on top, an open shelf for the records.
    On it the player: a dark well with a lit ring the disc floats over, and a
    ledge on the right for the sleeve of what is playing."""
    m = model(92, 28, 34)
    x, y, z = m._grid()
    m.fill(rr(x, y, 40, 10, 3) & (z < 3), "umbra_black")
    m.fill(rr(x, y, 43, 12, 4) & (z >= 3) & (z < 19), "helix_white")
    m.fill(rr(x, y, 44, 13, 4) & (z >= 19) & (z < 21), "wood_warm")
    for a in (-34.5, 34.5):                                     # speakers, a cloth front each
        m.fill((np.abs(x - a) < 6.4) & (y < -10) & (z >= 5) & (z < 17), "umbra_black")
        m.fill((np.abs(x - a) < 5.6) & (y < -11) & (z >= 6) & (z < 16) & ((np.floor(x) + np.floor(z)) % 2 == 0), "gunmetal")
        q = np.hypot(x - a, z - 11)
        m.fill((q < 4.4) & (q > 3.4) & (y < -11), "brass")
    m.fill((np.abs(x) < 26.5) & (y < 4) & (z >= 5) & (z < 17), "empty")      # the shelf
    m.fill((np.abs(x) < 26.5) & (y >= 4) & (y < 5) & (z >= 5) & (z < 17), "wood_warm2")
    m.fill((np.abs(x) < 26.5) & (y > -11) & (y < 5) & (z >= 3) & (z < 5), "wood_warm2")
    m.fill((np.abs(np.abs(x) - 9) < 0.6) & (y > -11) & (y < 4) & (z >= 5) & (z < 17), "wood_warm")
    cs = ["ca_teal", "ca_sand", "ca_navy", "ca_pink", "ca_cream", "ca_rust", "ca_lilac", "ca_pine", "ca_red", "ca_ice", "ca_brass", "ca_plum"]
    slots = [a for a in range(-25, 26, 2) if abs(abs(a) - 9) > 1.4]
    order = [a for a in slots if a < -9] + [a for a in slots if -9 < a < 9] + [a for a in slots if a > 9]
    for k, a in enumerate(order[:round(len(order) * n / 4)]):
        m.fill((np.abs(x - a) < 0.95) & (y > -9 + (k * 3) % 2) & (y < 4) & (z >= 5) & (z < 15 + (k * 7) % 3 * 0.5), cs[(k * 5) % 12])
    # the player: a slab of dark glass in a white rim
    q = np.hypot(x - DISC_X, y)
    m.fill(rr(x + 11, y, 21, 11.4, 3) & (z >= 21) & (z < 23), "helix_white")
    m.fill(rr(x + 11, y, 19.8, 10.2, 2) & (z >= 22) & (z < 23), "umbra_black")
    m.fill((q < 9.4) & (q > 8) & (z >= 22) & (z < 24), "teal_glow")
    m.fill((q < 2) & (z >= 22) & (z < 25), "brass")
    m.fill((np.hypot(x - 5, y - 6) < 2.6) & (z >= 23) & (z < 27), "helix_white2")    # what the arm turns on
    for k in range(3):
        m.fill((np.hypot(x - 1 - k * 3.2, y + 7.6) < 1.1) & (z >= 23) & (z < 24), ("teal_glow", "brass", "brass")[k])
    m.fill((np.abs(x - 26) < 13) & (y > 1) & (y < 8) & (z >= 21) & (z < 22), "wood_warm2")      # the sleeve's ledge
    m.fill((np.abs(x - 26) < 13) & (y > 1) & (y < 2) & (z >= 22) & (z < 23), "brass")
    return m


def disc():
    m = model(22, 22, 3)
    x, y, z = m._grid()
    q = np.hypot(x, y)
    m.fill((q < 10.4) & (z >= 1) & (z < 2), "ca_black")
    a = np.arctan2(y, x)
    m.fill((np.abs(q - 8.9) < 0.5) & (np.sin(a * 2) > 0.2) & (z >= 1) & (z < 2), "ca_grey")
    m.fill((np.abs(q - 6.9) < 0.5) & (np.sin(a * 2 + 0.9) > 0.3) & (z >= 1) & (z < 2), "ca_grey")
    m.fill((q < 5.2) & (z >= 1) & (z < 3), "orange")
    m.fill((np.hypot(x - 3, y) < 1.1) & (z >= 1) & (z < 3), "white")
    m.fill((q < 0.9) & (z < 3), "brass")
    return m


def arm(on):
    """Its pivot stands in the middle of the model."""
    m = model(34, 34, 5)
    x, y, z = m._grid()
    a = math.radians(214 if on else 268)
    dx, dy = math.cos(a), math.sin(a)
    t = x * dx + y * dy
    n = np.abs(-x * dy + y * dx)
    m.fill((np.hypot(x, y) < 2.2) & (z < 4), "brass")
    m.fill((t > -4) & (t < 14) & (n < 0.9) & (z >= 2) & (z < 4), "helix_white")
    m.fill((t > -5) & (t < -2) & (n < 1.7) & (z >= 1) & (z < 5), "gunmetal")
    m.fill((t > 12) & (t < 16) & (n < 1.5) & (z >= 1) & (z < 4), "teal_glow" if on else "gunmetal")
    return m


def jukebox():
    """A wooden cabinet with a bed for the disc on top, and behind it a lit
    arch with the cards of what it plays. Two glass tubes up the sides."""
    m = model(48, 30, 66)
    x, y, z = m._grid()
    m.fill(rr(x, y, 20, 12, 3) & (z < 3), "umbra_black")
    m.fill(rr(x, y, 21, 13, 4) & (z >= 3) & (z < 28), "war_red2")
    for a in (-16.6, 16.6):                                                        # lit pilasters down the front
        m.fill((np.abs(x - a) < 1.6) & (y < -11) & (z >= 6) & (z < 25), "orange")
    m.fill(rr(x, y, 21.6, 13.6, 4) & (((z >= 3) & (z < 5)) | ((z >= 26) & (z < 28))), "brass")
    front = y < -11.4
    m.fill((np.abs(x) < 12.4) & front & (z >= 6) & (z < 24), "umbra_black")            # the speaker, brass bars before cloth
    m.fill((np.abs(x) < 11.4) & front & (z >= 7) & (z < 23) & ((np.floor(x) + np.floor(z)) % 2 == 0), "wood_warm")
    for k, a in enumerate((0, 4.5, 9)):
        m.fill((np.abs(np.abs(x) - a) < 0.8) & (y < -12.4) & (z >= 7) & (z < 23 - k * 3), "brass")
    m.fill((np.hypot(x, (z - 14)) < 4) & (y < -12.4) & (z >= 7), "ca_red")
    m.fill((np.hypot(x, (z - 14)) < 2) & (y < -12.4), "ca_cream")
    # the bed the disc turns on, a little rim round it
    q = np.hypot(x, y + 3)
    m.fill((q < 13) & (y < 5) & (z >= 26) & (z < 28), "umbra_black")
    m.fill((q < 11.4) & (q > 10.2) & (z >= 27) & (z < 29), "lamp_amber")
    m.fill((q < 2) & (z >= 27) & (z < 30), "brass")
    m.fill((np.hypot(x - 15.5, y + 6) < 2) & (z >= 28) & (z < 32), "brass")            # where the coin goes
    m.fill((np.abs(x + 15.5) < 2.6) & (np.abs(y + 7) < 3.4) & (z >= 28) & (z < 29.5), "ca_cream")      # and its keys
    m.fill((np.abs(np.abs(x + 15.5) - 1.2) < 0.7) & (np.abs(np.abs(y + 7) - 1.6) < 0.9) & (z >= 29) & (z < 30.5), "ca_red")
    # the arch behind it
    e = np.where(z > 42, np.hypot(x, z - 42), np.abs(x))
    arch = (z >= 28) & (y > 4) & (y < 13)
    m.fill(arch & (e < 21), "war_red2")
    m.fill(arch & (e < 21.6) & (e > 20) & (y < 6), "brass")
    m.fill(arch & (e < 15) & (y < 6), "empty")
    m.fill(arch & (e < 15) & (y >= 6) & (y < 7), "umbra_black")
    m.fill(arch & (e < 15) & (e > 13) & (y > 4.5) & (y < 7), "orange")
    m.fill(arch & (e < 12.4) & (e > 11.4) & (y > 5.5) & (y < 7), "lamp_amber")
    for i in range(3):                                                             # the cards: what it has
        for sx in (-1, 1):
            c = (np.abs(x - sx * 4.6) < 3.8) & (np.abs(z - (47 - i * 5)) < 1.8) & (y > 5) & (y < 7)
            m.fill(c, "ca_cream")
            m.fill(c & (np.abs(x - sx * 4.6 + 2.6) < 1.1) & (y < 6), ("ca_red", "ca_teal", "ca_yellow", "ca_navy", "ca_pink", "ca_pine")[i * 2 + (sx > 0)])
    # the tubes: dark glass, a lit foot and cap
    for a in (-17.6, 17.6):
        t = np.hypot(x - a, y - 4)
        m.fill((t < 2.4) & (z >= 28) & (z < 46), "teal")
        m.fill((t < 3) & (((z >= 28) & (z < 30)) | ((z >= 44) & (z < 46))), "brass")
    return m


def bubble():
    m = model(8, 6, 4)
    x, y, z = m._grid()
    m.fill(np.hypot(np.hypot(x, y), z - 2) < 2, "lamp_white")
    return m


MODELS = {"vx_jb_body": jukebox, "vx_jb_bubble": bubble, **{"vx_rec_" + k: f for k, f in SLEEVES.items()}, "vx_rec_blank": blank, "vx_rec_crate": crate,
          **{"vx_rp_deck_%d" % n: (lambda n=n: deck(n)) for n in range(5)},
          "vx_rp_disc": disc, "vx_rp_arm_0": lambda: arm(False), "vx_rp_arm_1": lambda: arm(True)}


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for n in [a for a in args if not a.startswith("--")] or list(MODELS):
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "img", man["w"], man["h"])


if __name__ == "__main__":
    main()
