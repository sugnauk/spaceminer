"""Keepsakes: the one showpiece each great station sells and nobody else does
(godot/src/stations/keepsakes.gd says which and what it costs). They stand in
your base or ship like any other decor.

    python3 art/voxel/pipeline/keepsakes.py [names...] [--fast]

vx_keep_<key> is the piece; vx_keep_<key>_m, where there is one, the part of it
that moves, drawn on top by decor.gd (its height, turn and bob are in the
catalogue there). Each fits one tile: 48 cells wide, three to a game voxel.
Coordinates are cells from the middle: x = east, +y = north, z = up; the camera
sees the top and the SOUTH (-y) faces.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import voxlib as V  # noqa: E402
from finer import mat_id, noise3  # noqa: E402

TAU = math.tau


class Piece(V.Model):
    def __init__(self, sx=50, sy=50, sz=90):
        super().__init__(sx, sy, sz)
        self.extra["fine"] = 0.3333
        self.X, self.Y, self.Z = self._grid()
        self.Q = np.hypot(self.X, self.Y)
        self.A = np.arctan2(self.Y, self.X)

    def bar(self, a, b, r, mat, r2=None):
        """A round bar, or a cone from r to r2, between two points."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        v = b - a
        t = np.clip(((self.X - a[0]) * v[0] + (self.Y - a[1]) * v[1] + (self.Z - a[2]) * v[2]) / max(float(v @ v), 1e-9), 0, 1)
        d2 = (self.X - a[0] - t * v[0]) ** 2 + (self.Y - a[1] - t * v[1]) ** 2 + (self.Z - a[2] - t * v[2]) ** 2
        rr = r if r2 is None else r + (r2 - r) * t
        return self.fill(d2 <= rr * rr, mat)

    def path(self, pts, r, mat, r2=None):
        n = max(1, len(pts) - 1)
        for i in range(n):
            q = r if r2 is None else r + (r2 - r) * i / n
            w = r if r2 is None else r + (r2 - r) * (i + 1) / n
            self.bar(pts[i], pts[i + 1], q, mat, w)
        return self

    def ball(self, x, y, z, r, mat):
        return self.fill((self.X - x) ** 2 + (self.Y - y) ** 2 + (self.Z - z) ** 2 <= r * r, mat)

    def disc(self, x, y, r, z0, z1, mat, hole=0.0, r2=None):
        q = np.hypot(self.X - x, self.Y - y)
        rr = r if r2 is None else r + (r2 - r) * np.clip((self.Z - z0) / max(z1 - z0, 1e-6), 0, 1)
        return self.fill((q <= rr) & (q >= hole) & (self.Z >= z0) & (self.Z < z1), mat)

    def wheel(self, x, z, r0, r1, y0, y1, mat):
        """A ring standing up, its axis north to south."""
        q = np.hypot(self.X - x, self.Z - z)
        return self.fill((q >= r0) & (q < r1) & (self.Y >= y0) & (self.Y < y1), mat)

    def slabr(self, x0, y0, x1, y1, z0, z1, r, mat):
        q = np.hypot(self.X - np.clip(self.X, x0 + r, x1 - r), self.Y - np.clip(self.Y, y0 + r, y1 - r))
        return self.fill((q <= r) & (self.Z >= z0) & (self.Z < z1), mat)

    def done(self, *lights):
        for x, y in lights:
            self.anchor("lights", x / 3.0, y / 3.0)
        top = int(self.heights().max()) + 1
        self.g, self.sz = self.g[:, :, :top], top       # one empty layer over the top, or it draws dark
        return self


def at(a, r, z=0.0):
    return (math.cos(a) * r, math.sin(a) * r, z)


# ---------------------------------------------------------------- the bases


def base_white(m, r=22):
    """Concord: white stone, a gold line, a teal light round the foot."""
    m.disc(0, 0, r, 0, 3, "gunmetal2")
    m.disc(0, 0, r + .4, 1, 2, "teal_glow_dim", r - 2)
    m.disc(0, 0, r - 1.5, 3, 7, "helix_white2")
    m.disc(0, 0, r - 1, 5, 6, "corv_gold", r - 3)
    m.disc(0, 0, r - 2.5, 7, 8, "helix_white")


def base_steel(m, r=22):
    """The Frontier: a working deck plate, bolts, amber running lights."""
    m.slabr(-r, -r + 3, r, r - 3, 0, 3, 5, "gunmetal2")
    m.slabr(-r + 1, -r + 4, r - 1, r - 4, 3, 6, 4, "steel2")
    m.slabr(-r + 3, -r + 6, r - 3, r - 6, 6, 7, 3, "gunmetal")
    for x in (-r + 4, r - 4):
        for y in (-r + 7, r - 7):
            m.disc(x, y, 1.4, 6, 8, "steel")
    for x in range(-12, 13, 8):
        m.box(x - 2, -r + 3, 3.6, x + 2, -r + 5, 5, "lamp_amber")


def base_iron(m, r=22):
    """The Clans: scrap plate on girders, rivets, one hazard edge."""
    m.slabr(-r, -r + 3, r, r - 3, 0, 5, 2, "opt_iron2")
    m.slabr(-r + 1, -r + 4, r - 1, r - 4, 5, 7, 1.5, "rusty")
    edge = (m.Y < -r + 5) & (m.Y > -r + 2) & (m.Z >= 1) & (m.Z < 4) & (np.abs(m.X) < r - 2)
    m.fill(edge, "hazard_k", only_solid=True)
    m.fill(edge & ((m.X + m.Z) % 8 < 4), "hazard", only_solid=True)
    for k in range(7):
        for y in (-r + 6, r - 6):
            m.disc(-r + 4 + k * (2 * r - 8) / 6.0, y, 1.1, 7, 8, "bare_metal")


def base_hive(m, r=21, seed=3):
    """The Swarm: a foot of black resin, ribbed, red light in the seams."""
    lobes = r - 2.5 + 2.4 * np.cos(m.A * 7 + seed)
    m.fill((m.Q < lobes - m.Z * 0.9) & (m.Z < 7), "umbra_black")
    m.fill((np.abs(m.Q - lobes + m.Z * 0.9) < 1.6) & (m.Z >= 2) & (m.Z < 6) & (np.cos(m.A * 7 + seed) < -0.72), "red_glow_dim")
    m.fill((m.Q < lobes - 8) & (m.Z >= 6) & (m.Z < 8), "st_wine")
    for k in range(7):
        a = (k * TAU - seed) / 7
        m.bar(at(a, r - 2, 1), at(a, r - 7, 7), 1.7, "umbra_black2", 1.0)
        m.bar(at(a, r - 1.5, 1.5), at(a, r - 5, 6), .8, "red_dark")


def base_gilt(m, r=22):
    """The free ports: navy lacquer and gold."""
    m.disc(0, 0, r, 0, 3, "corv_gold2")
    m.disc(0, 0, r - 1, 3, 7, "corv_navy")
    m.disc(0, 0, r - .4, 6, 8, "corv_gold", r - 3)
    m.disc(0, 0, r - 3, 7, 8, "corv_navy2")
    for k in range(12):
        x, y, _ = at(k * TAU / 12 + .26, r - 1)
        m.disc(x, y, 1.2, 4, 6, "neon_amber")


def base_relic(m, r=21, seed=5):
    """Uncharted space: a broken slab of old stone in a surveyor's cradle."""
    n = noise3(m.g.shape, 9, seed)
    m.fill((m.Q < r + (n - .5) * 5) & (m.Z < 6), "oru_stone")
    m.fill((m.Q < r - 2 + (n - .5) * 6) & (m.Z >= 5) & (m.Z < 7), "oru_stone3")
    m.fill((np.abs(m.Q - 14) < .8) & (m.Z >= 6) & (m.Z < 7), "neon_violet")
    for k in range(3):
        a = k * TAU / 3 - math.pi / 2
        m.bar(at(a, r + 1, 0), at(a, r - 1, 9), 1.6, "steel")
        m.ball(*at(a, r - 1, 9.6), 2, "lamp_white")


# ---------------------------------------------------------------- Concord


def kepler():
    """The Ring Docks in small: the old colony tower; the ring is the part."""
    m = Piece()
    base_steel(m)
    m.disc(0, 0, 9, 7, 11, "gunmetal", r2=6)
    m.disc(0, 0, 3, 11, 22, "steel")
    m.ellipsoid((0, 0, 40), (6, 6, 15), "white2")
    m.disc(0, 0, 7, 37, 43, "gunmetal")
    m.disc(0, 0, 7.6, 39, 41, "window", 6)
    for z in (29, 33, 47, 51):
        m.fill((m.Z >= z) & (m.Z < z + 1) & (m.Q < 7), "steel2", only_solid=True)
    m.disc(0, 0, 3.2, 53, 58, "orange")
    m.bar((0, 0, 58), (0, 0, 70), .9, "steel")
    m.ball(0, 0, 70, 1.8, "lamp_red")
    for s in (-1, 1):
        m.bar((s * 4, 0, 50), (s * 11, 0, 56), .8, "steel")
        m.slabr(min(s * 9, s * 17), -4, max(s * 9, s * 17), 4, 56, 57, 1, "solar")
        m.fill((np.abs(m.X - s * 13) < .6) & (np.abs(m.Y) < 4) & (m.Z >= 56) & (m.Z < 57), "solar_line")
    return m.done((0, -10))


def kepler_m():
    """The ring, four spokes and the ships tied up along it."""
    m = Piece(50, 50, 16)
    m.fill((np.hypot(m.Q - 19, (m.Z - 7) * 1.0) < 3.3), "white")
    m.fill((np.abs(m.Q - 19) < 3.4) & (np.abs(m.Z - 7) < .6), "gunmetal")
    m.fill((np.abs(m.Q - 19) < 1.4) & (m.Z >= 9) & (m.Z < 11) & (np.cos(m.A * 12) > .1), "window", only_solid=True)
    m.fill((np.abs(m.Q - 19) > 2) & (np.abs(m.Q - 19) < 3.2) & (np.cos(m.A * 4) > .9), "orange", only_solid=True)
    for k in range(4):
        a = k * TAU / 4 + .4
        m.bar(at(a, 7.6, 7), at(a, 17, 7), 1.1, "steel")
    for k, c in ((0, "opt_yellow"), (1, "helix_white"), (2, "war_red"), (3, "atlas_green"), (4, "opt_yellow")):
        a = k * TAU / 5 + 1.1
        m.bar(at(a, 19, 12), at(a + .32, 19.5, 12), 1.9, c, .9)
        m.ball(*at(a - .04, 19, 12), 1.3, "engine")
    return m.done()


def glacier():
    """A block cut out of the Shelf, and what was in it: a thing with a frill
    of fins, half melted out, still looking."""
    m = Piece()
    m.book = "kraken"                                         # its ice colours
    base_white(m)
    m.slabr(-19, -14, 19, 15, 8, 11, 3, "gunmetal")
    n = noise3(m.g.shape, 7, 4)
    blk = (np.abs(m.X) < 17 + (n - .5) * 3) & (m.Y > -9 + (n - .5) * 3) & (m.Y < 13) & (m.Z >= 11) & (m.Z < 55 + (n - .5) * 9 + m.X * .35)
    m.fill(blk, "ice_blue")
    m.fill(blk & (n > .6), "ice_top")
    m.fill(blk & (n < .33), "ice_deep")
    m.fill(blk & (m.Z > 50 + m.X * .35), "ice_white")
    m.fill(blk & (np.abs((m.X * .5 + m.Z + m.Y * .3) % 17 - 8) < .6), "ice_white")
    hole = ((m.X + 1) / 13.5) ** 2 + ((m.Y + 10) / 9.5) ** 2 + ((m.Z - 31) / 17.) ** 2       # what it is melting out of
    m.fill(hole < 1, 0)
    m.fill((hole >= 1) & (hole < 1.25) & (m.g != 0) & (m.Z > 11), "ice_dark")
    body = [(8, 0, 15), (3, -4, 18), (-3, -6, 24), (-2, -7, 31), (1, -9, 38)]
    m.path(body, 4.8, "oru_orchid", 4.2)
    m.path([(q[0], q[1] - 3, q[2] - .6) for q in body[1:]], 2.8, "oru_pale")
    for s in (-1, 1):
        for k in range(6):
            a = -.5 + k * .4
            m.bar((1 + s * 3, -8, 39), (1 + s * (3 + 10.5 * math.cos(a)), -7, 39 + 10.5 * math.sin(a)), 1.2, "neon_pink" if k % 2 else "oru_plum", .7)
    m.ellipsoid((1, -11, 39), (6, 5.4, 5), "oru_orchid")
    for s in (-1, 1):
        m.ball(1 + s * 3.2, -15, 40.4, 2.2, "neon_amber")
        m.box(1 + s * 3.2 - .5, -18.4, 38.6, 1 + s * 3.2 + .5, -16, 42.2, "umbra_black2")
        m.path([(1 + s * 3, -8, 28), (1 + s * 9, -13, 25), (1 + s * 8, -16, 19)], 1.6, "oru_orchid", 1)
        for k in (-1, 0, 1):
            m.bar((1 + s * 8, -16, 19), (1 + s * 8 + k * 2, -17, 15.6), .7, "oru_pale")
    m.fill((np.abs(m.X - 1) < 3.6) & (m.Y < -13) & (np.abs(m.Z - 36) < .6), "umbra_black", only_solid=True)
    for k in range(5):
        m.bar((-14 + k * 7, -13, 11), (-14 + k * 7, -13, 14), .8, "neon_cyan")
    return m.done((0, -10))


def aurora():
    """The Lightfall Resorts by night: hotel towers on a crystal rock; the
    curtains of light over them are the part."""
    m = Piece()
    base_white(m)
    n = noise3(m.g.shape, 6, 8)
    m.fill((m.Q < 17 - (m.Z - 8) * .8 + (n - .5) * 6) & (m.Z >= 8) & (m.Z < 18), "oru_indigo")
    m.fill((m.Q < 17 - (m.Z - 8) * .8 + (n - .5) * 6) & (m.Z >= 8) & (m.Z < 18) & (n > .6), "oru_plum2")
    rnd = random.Random(4)
    for x, y, h, r in ((0, 0, 40, 4.2), (-9, 2, 30, 3.4), (8, 4, 33, 3.2), (-5, -8, 24, 3), (7, -7, 27, 3), (14, -1, 21, 2.4), (-14, -4, 20, 2.4)):
        m.disc(x, y, r, 10, h, "blue2", r2=r * .75)
        m.fill((np.hypot(m.X - x, m.Y - y) < r + .5) & (m.Z > 14) & (m.Z < h - 2) & (m.Z.astype(int) % 3 == 0), "window", only_solid=True)
        m.fill((np.hypot(m.X - x, m.Y - y) < r + .5) & (m.Z > 14) & (m.Z < h - 2) & (m.Z.astype(int) % 3 == 0) & (np.cos(m.A * 9 + x) > .3), "helix_white2", only_solid=True)
        m.disc(x, y, r * .8, h, h + 1, "helix_white")
        m.bar((x, y, h), (x, y, h + 5), .6, "helix_glow")
    for _ in range(9):
        a, r = rnd.uniform(0, TAU), rnd.uniform(14, 18)
        m.bar(at(a, r, 8), at(a, r + 2, rnd.uniform(13, 18)), 1.6, rnd.choice(("neon_violet", "oru_lilac", "neon_cyan")), .5)
    return m.done((0, -6))


def aurora_m():
    """Two curtains, open to the south, their folds running up into violet."""
    m = Piece(50, 50, 40)
    for k, r0 in enumerate((19.5, 11)):
        w = r0 + 1.8 * np.sin(m.A * 6 + k * 2)
        on = (np.abs(m.Q - w) < .8) & (np.abs(m.A + 1.6 + k * .5) > .75 - k * .15)
        lo = 8 * k + 2 + 1.6 * np.sin(m.A * 3 + k)
        top = lo + 15 + 4.5 * np.sin(m.A * 5 + k * 2) + 1.5 * np.sin(m.A * 13)
        h = (m.Z - lo) / np.maximum(top - lo, 1)
        fold = np.sin(m.A * 30) > .1
        for a, b, c, d in ((0, .16, "teal_glow", "neon_cyan"), (.16, .5, "green_glow_dim", "rust_ring"), (.5, .78, "neon_cyan2", "neon_violet"), (.78, 1.0, "umbra_violet", "oru_plum")):
            q = on & (h >= a) & (h < b)
            m.fill(q, c)
            m.fill(q & fold, d)
        m.fill(on & ~fold & (h > .86), 0)
    return m.done()


def concord_prime():
    """The Senate Spires, in white and gold; the seal over them is the part."""
    m = Piece()
    base_white(m)
    for r, z in ((18, 8), (15, 10), (12, 12)):
        m.disc(0, 0, r, z, z + 2, "helix_white")
        m.disc(0, 0, r + .2, z + 1, z + 2, "corv_gold", r - 1)
    for k in range(6):
        a = k * TAU / 6 + TAU / 12
        x, y, _ = at(a, 11)
        h = 34 if k % 2 else 40
        m.disc(x, y, 3.2, 10, h, "helix_white2", r2=1.9)
        m.fill((np.hypot(m.X - x, m.Y - y) < 3.4) & (m.Z > 16) & (m.Z < h) & (m.Z.astype(int) % 4 == 0), "teal_glow_dim", only_solid=True)
        m.disc(x, y, 2.4, h, h + 2, "corv_gold")
        m.bar((x, y, h + 2), (x, y, h + 9), 1.3, "corv_gold", .4)
    m.disc(0, 0, 6.4, 12, 48, "helix_white", r2=3)
    for k in range(6):
        a = k * TAU / 6
        m.bar(at(a, 6.6, 12), at(a, 3.4, 48), .9, "corv_gold")
    m.fill((m.Q < 7) & (m.Z > 16) & (m.Z < 46) & (m.Z.astype(int) % 5 < 2) & (np.cos(m.A * 6) < -.35), "teal_glow", only_solid=True)
    m.disc(0, 0, 5, 48, 51, "corv_gold")
    m.bar((0, 0, 51), (0, 0, 62), 2.4, "helix_white", .8)
    m.box(-2.5, -13, 14, 2.5, -9, 21, "corv_navy")
    m.box(-1.5, -14, 14, 1.5, -10, 19, "teal_glow")
    return m.done((0, -10))


def concord_prime_m():
    """The Senate's seal: seven stars in a gold ring, a star in the middle."""
    m = Piece(40, 40, 11)
    m.fill((np.abs(m.Q - 15) < 1.4) & (np.abs(m.Z - 5) < 1.2), "corv_gold")
    m.fill((np.abs(m.Q - 15) < .7) & (np.abs(m.Z - 5) < 1.6), "teal_glow_dim")
    for k in range(7):
        x, y, _ = at(k * TAU / 7, 15)
        q = np.abs(m.X - x) + np.abs(m.Y - y) + np.abs(m.Z - 5)
        m.fill(q < 4.2, "helix_white")
        m.fill(q < 2.4, "teal_glow")
    return m.done()


def highbank():
    """A vault door from the Vault Ring, rolled back a hand on the gold."""
    m = Piece()
    base_white(m)
    m.slabr(-22, 2, 22, 15, 8, 52, 2, "helix_white2")
    m.slabr(-22.4, 1, 22.4, 15, 49, 53, 2, "corv_gold")
    for x in (-21, 21):
        m.box(x - 1, .6, 8, x + 1, 3, 50, "corv_gold2")
    cx, cz = 6, 28
    m.wheel(cx, cz, 0, 14.5, 0, 12, 0)
    m.wheel(cx, cz, 0, 14.5, 11, 13, "window_dim")
    m.wheel(cx, cz, 14, 17, 0, 3, "corv_gold")
    for r in range(6):                                        # the bars, stacked to the lintel
        for c in range(5):
            x, z = cx - 11.4 + c * 4.8 + (r % 2) * 1.4, 14.4 + r * 3.8
            if math.hypot(x + 2 - cx, z + 1.5 - cz) < 14:
                m.box(x, 6 + r * .7, z, x + 3.6, 12, z + 2.8, "gold")
                m.box(x, 6 + r * .7, z + 1.8, x + 3.6, 8 + r * .7, z + 2.8, "fire_yellow")
    dx, dz = -8, 25                                           # the door, on its rail
    m.box(-22, -7, 8, 22, -1, 10, "gunmetal")
    m.box(-22, -5, 10, 22, -3, 11, "corv_gold")
    m.wheel(dx, dz, 0, 14.4, -6, 0, "steel")
    m.wheel(dx, dz, 12.6, 14.6, -7, 0, "bare_metal")
    m.wheel(dx, dz, 9.6, 11, -8, -5, "corv_gold")
    m.wheel(dx, dz, 0, 9.6, -7, -5, "steel2")
    for k in range(12):
        a = k * TAU / 12
        m.wheel(dx + 13 * math.cos(a), dz + 13 * math.sin(a), 0, 1.3, -8.4, -6, "corv_gold")
    for k in range(5):                                        # its wheel
        a = k * TAU / 5 + TAU / 4
        m.bar((dx, -10, dz), (dx + 8 * math.cos(a), -10, dz + 8 * math.sin(a)), 1, "corv_gold")
        m.ball(dx + 8 * math.cos(a), -10, dz + 8 * math.sin(a), 1.7, "corv_gold")
    m.wheel(dx, dz, 5.4, 6.8, -11, -9, "corv_gold")
    m.wheel(dx, dz, 0, 2.6, -12, -6, "war_red")
    for x, y in ((9, -13), (13, -9), (4, -17)):               # and what has slid out
        m.box(x, y, 8, x + 5, y + 2.8, 10.4, "gold")
        m.box(x, y, 9.6, x + 5, y + .8, 10.4, "fire_yellow")
    for x, y in ((15, -13), (0, -14), (10, -17)):
        m.disc(x, y, 1.8, 8, 9.4, "gold")
    m.box(2, .4, 47, 10, 2, 48.6, "lamp_green")
    return m.done((6, -10))


# ---------------------------------------------------------------- the free ports


def free_port():
    """The Lucky Broker: a gilded trader who beckons all day. Its arm is the part."""
    m = Piece()
    base_gilt(m)
    for k in range(18):                                      # coins under it
        x, y, _ = at(k * 2.4, 11 + (k % 4) * 1.8)
        m.disc(x, y, 2.2, 8, 9 + k % 3, "gold" if k % 3 else "molten")
    m.ellipsoid((0, 1, 20), (12, 10.5, 13), "corv_gold")
    m.fill((((m.X) / 9.) ** 2 + ((m.Y + 4) / 8.) ** 2 + ((m.Z - 19) / 10.) ** 2 < 1), "ivory")
    for s in (-1, 1):
        m.ellipsoid((s * 8, -7, 11), (4.4, 5, 3.4), "corv_gold")
        for k in range(3):
            m.ball(s * 8 - 2 + k * 2, -11.6, 10.4, 1.1, "corv_gold2")
    m.disc(0, 0, 8, 30, 33, "war_red")
    m.disc(0, 0, 8.4, 31, 32, "gold", 7)
    m.ball(0, -9.4, 30, 2.6, "molten")
    m.box(-.4, -13, 28, .4, -11, 30, "umbra_black")
    m.ellipsoid((0, -1, 42), (12.4, 10, 10.4), "corv_gold")
    m.ellipsoid((0, -7, 39.6), (6.6, 5, 5), "ivory")
    for s in (-1, 1):                                        # long ears, rings in them; three eyes
        m.bar((s * 8, 1, 48), (s * 14, 3, 60), 3.4, "corv_gold", 1.2)
        m.bar((s * 8.4, -1.4, 49), (s * 12.8, 0.6, 57), 1.8, "war_red", .6)
        m.wheel(s * 14, 54, 1.4, 2.6, 1, 3, "molten")
        m.ellipsoid((s * 5.4, -9.6, 43.6), (2.6, 1.8, 2.2), "umbra_black")
        m.box(s * 5.4 - 2, -12, 43, s * 5.4 + 2, -11, 44, "neon_cyan")
        for k in (-1, 0, 1):
            m.bar((s * 5, -11, 39 + k), (s * 11.6, -11, 39 + k * 2.6), .5, "corv_gold2")
    m.ball(0, -10, 49, 2.4, "umbra_black")
    m.ball(0, -11.6, 49, 1.5, "neon_pink")
    m.ball(0, -11.8, 40.4, 1.2, "war_red")
    m.box(-2.6, -12.2, 36.6, 2.6, -11, 37.4, "umbra_black")
    m.bar((10, -4, 26), (12, -11, 17), 3, "corv_gold")       # its other hand on a slate
    m.slabr(4, -16, 17, -13, 9, 20, 1, "umbra_black")
    m.box(5, -17, 10, 16, -16, 19, "teal_glow_dim")
    for k, h in enumerate((3, 5, 4, 7)):
        m.box(6 + k * 2.6, -18, 11, 7.4 + k * 2.6, -16, 11 + h, "neon_amber")
    return m.done((0, -12))


def free_port_m():
    """The arm that beckons, from the shoulder up."""
    m = Piece(20, 20, 28)
    m.bar((0, 0, 4), (-1, -1, 17), 3.2, "corv_gold", 3)
    m.disc(-1, -1, 3.6, 14, 16, "war_red")
    m.ellipsoid((-1, -2, 20), (4.4, 4.2, 4.2), "corv_gold")
    for k in range(3):
        m.ball(-3.6 + k * 2.6, -5, 22, 1.4, "ivory")
    m.ball(-1, -5.6, 18.6, 1.8, "war_red")
    return m.done()


def crossroads():
    """The Four Lanes sign: a mast of arrows, a lane of traffic round its foot."""
    m = Piece()
    base_gilt(m)
    for r, c in ((18, "neon_pink"), (13, "neon_cyan")):
        m.disc(0, 0, r + .8, 8, 9, "umbra_black", r - 3)
        m.fill((np.abs(m.Q - r + 1) < .8) & (m.Z >= 8) & (m.Z < 10) & (np.cos(m.A * 14) > 0), c)
    m.disc(0, 0, 4, 8, 12, "gunmetal", r2=2.4)
    m.bar((0, 0, 12), (0, 0, 74), 1.6, "gunmetal2")
    signs = ((62, 1, "neon_pink", "neon_pink2"), (50, -1, "neon_cyan", "neon_cyan2"), (38, 1, "neon_amber", "neon_amber2"), (26, -1, "neon_violet", "umbra_violet"))
    for z, s, c, dim in signs:
        x0, x1, tip = -9 * s, 14 * s, 21 * s
        arrow = ((m.X * s > -9) & (m.X * s < 14) & (np.abs(m.Z - z) < 4.2)) | ((m.X * s >= 14) & (m.X * s < 21) & (np.abs(m.Z - z) < 6.6 - (m.X * s - 14) * .95))
        inner = ((m.X * s > -7.6) & (m.X * s < 14) & (np.abs(m.Z - z) < 2.8)) | ((m.X * s >= 13) & (m.X * s < 19) & (np.abs(m.Z - z) < 5 - (m.X * s - 14) * .95))
        m.fill(arrow & (m.Y > -5) & (m.Y < -1), "umbra_black")
        m.fill(arrow & ~inner & (m.Y > -6) & (m.Y < -4), c)
        for k in range(4):                                   # names in a script nobody reads the same
            x = s * (-5 + k * 5)
            m.box(min(x, x + 2.6 * s), -6, z - 1.4 + (k % 2), max(x, x + 2.6 * s), -5, z + .6 + (k % 2), dim)
            m.box(x - .5, -6, z - 2, x + .5, -5, z + 2, dim)
    m.ball(0, 0, 76, 3.4, "neon_amber")
    m.disc(0, 0, 5, 75.4, 76.6, "corv_gold", 3.4)
    return m.done((0, -10))


def crossroads_m():
    """The couriers running the lanes round it."""
    m = Piece(50, 50, 7)
    for k, (a, r, c) in enumerate(((.2, 17, "helix_white"), (1.5, 17, "opt_yellow"), (2.9, 17, "war_red"), (4.4, 17, "helix_white"), (5.3, 17, "atlas_green"))):
        p, q = at(a, r, 2.6), at(a + .3, r, 2.6)
        m.bar(p, q, 1.9, c, .8)
        m.ball(*at(a - .1, r, 2.6), 1.3, "neon_red")
        m.ball(*at(a + .36, r, 2.4), .9, "lamp_white")
    return m.done()


def outlaw_port():
    """A string of the Lantern Market: a post out of a wreck, hung with lamps."""
    m = Piece()
    m.disc(0, 0, 20, 0, 5, "rock3")
    n = noise3(m.g.shape, 6, 11)
    m.fill((m.Q < 21 - m.Z * .7 + (n - .5) * 7) & (m.Z < 9), "rock2")
    m.fill((m.Q < 21 - m.Z * .7 + (n - .5) * 7) & (m.Z < 9) & (n > .6), "rock4")
    m.path([(4, 3, 4), (2, 3, 26), (-2, 3, 48), (-3, 3, 70)], 3, "rusty", 1.8)
    m.path([(4.6, 1.4, 4), (2.8, 1.4, 26), (-1.4, 1.4, 48)], 1.2, "opt_iron")
    m.path([(-3, 3, 68), (6, 1, 73), (14, -1, 70), (19, -2, 64)], 1.6, "rusty", 1)
    m.path([(-2, 3, 55), (-10, 0, 58), (-17, -2, 53)], 1.5, "rusty", 1)
    m.path([(2, 3, 34), (10, 0, 38), (16, -3, 35)], 1.4, "rusty", .9)
    lamps = [(18, -3, 53, "neon_red", 4.6), (8, -1, 62, "neon_amber", 4), (-17, -3, 42, "neon_cyan", 4.6), (-8, -3, 47, "neon_pink", 3.8), (15, -5, 24, "neon_amber", 4.4), (6, -5, 27, "green_glow_dim", 3.4)]
    tops = [(19, -2, 64), (8, 0, 73), (-17, -2, 53), (-8, 0, 58), (16, -3, 35), (7, 0, 37)]
    for (x, y, z, c, r), t in zip(lamps, tops):
        m.bar(t, (x, y, z), .5, "umbra_black")
        m.ellipsoid((x, y, z), (r, r, r * 1.12), c)
        m.fill((np.hypot(m.X - x, m.Y - y) < r + .4) & (np.abs(m.Z - z) < r * 1.1) & (np.cos(np.arctan2(m.Y - y, m.X - x) * 8) > .86), "fire_yellow", only_solid=True)
        for s in (-1, 1):
            m.disc(x, y, r * .55, z + s * r * 1.05 - 1, z + s * r * 1.05 + 1, "umbra_black")
        m.bar((x, y, z - r * 1.1), (x, y, z - r * 1.1 - 4), .6, "war_red")
    # the noose the rock is named for, a price list, and a bottle left behind
    m.wheel(-9, 22, 2.8, 4.2, -5, -3.4, "fabric_oat")
    m.path([(-2, 0, 40), (-8, -4, 34), (-9, -4, 26)], .7, "fabric_oat")
    m.box(-15, -12, 8, -5, -10, 17, "wood_warm2")
    for k in range(3):
        m.box(-13.6, -13, 10 + k * 2.4, -13.6 + (7, 5, 6)[k], -12, 11 + k * 2.4, "neon_amber")
    m.disc(8, -12, 2, 7, 13, "leaf1")
    m.disc(8, -12, .9, 13, 16, "leaf1")
    return m.done((0, -8), (10, -4))


# ---------------------------------------------------------------- the Clans


def ember():
    """A core of the Cut in a miner's claw: rock outside, the claim still
    burning inside where it split."""
    m = Piece()
    base_iron(m)
    m.disc(0, 0, 8, 7, 12, "opt_iron", r2=5)
    n = noise3(m.g.shape, 8, 21)
    q = np.sqrt((m.X / 17) ** 2 + (m.Y / 15) ** 2 + ((m.Z - 34) / 18) ** 2) + (n - .5) * .22
    m.fill(q < 1, "rock3")
    m.fill((q < 1) & (n > .58), "rock2")
    m.fill((q < 1) & (n < .3), "ter_scorch")
    crack = np.abs(m.X * .8 + (m.Z - 34) * .35 + 3 * np.sin(m.Z * .24) + 1) < 3.4 + (m.Z - 34) * .1
    cut = crack & (m.Y < 3) & (q < 1.2)
    m.fill(cut, 0)
    m.fill(crack & (m.Y >= 3) & (m.Y < 6) & (q < 1), "fire_orange")
    m.fill(crack & (m.Y >= 2) & (m.Y < 6) & (q < 1) & (n > .56), "fire_yellow")
    edge = np.abs(np.abs(m.X * .8 + (m.Z - 34) * .35 + 3 * np.sin(m.Z * .24) + 1) - 4.2 - (m.Z - 34) * .1) < .9
    m.fill(edge & (m.Y < 5) & (q < 1), "fire_deep", only_solid=True)
    veins = (np.abs(np.sin(m.X * .32 + n * 5) + np.sin(m.Z * .3 - n * 4)) < .1) & (q > .84) & (q < 1)
    m.fill(veins, "ember", only_solid=True)
    for a in (-2.5, -.64, .9, 2.24):                          # the claw
        m.path([at(a, 6, 10), at(a, 18, 20), at(a, 19.5, 34), at(a, 13, 48)], 2.2, "opt_iron2", 1.1)
        m.ball(*at(a, 18.4, 21), 2.8, "opt_yellow")
        m.ball(*at(a, 19.7, 34), 2.2, "bare_metal")
    m.box(-6, -20, 8, 6, -17, 14, "rusty")                    # the claim plate
    m.box(-5, -21, 9, 5, -20, 13, "copper")
    return m.done((0, -10))


def clan_hold():
    """The Warlord's Seat: a chair cut from hull plate, banners and horns."""
    m = Piece()
    base_iron(m)
    m.box(-13, -10, 7, 13, 10, 12, "opt_iron2")
    m.box(-10, -10, 12, 10, 6, 20, "rusty")
    m.slabr(-9, -11, 9, 5, 20, 23, 2, "war_red2")
    m.fill((np.abs(m.X) < 9) & (m.Y < 5) & (m.Z >= 20) & (m.Z < 23) & ((m.X + 9).astype(int) % 6 == 0), "war_red", only_solid=True)
    back = (np.abs(m.X) < 12 - np.maximum(0, m.Z - 52) * .8) & (m.Y > 5) & (m.Y < 10) & (m.Z > 12) & (m.Z < 64)
    m.fill(back, "opt_iron")
    m.fill(back & (m.Y < 6.6) & (np.abs(m.X) < 8.6) & (m.Z > 23) & (m.Z < 50), "war_red2")
    q = np.maximum(np.abs(m.X) * 1.2, np.abs(m.Z - 41) * .9)
    m.fill((q < 7.4) & (m.Y > 3) & (m.Y < 6), "ochre")        # a cog and a hammer
    m.fill((np.hypot(m.X, m.Z - 41) < 4) & (m.Y > 2) & (m.Y < 5), "opt_iron2")
    m.box(-1, 1.6, 34, 1, 4, 45, "bare_metal")
    m.box(-3.6, 1.6, 42, 3.6, 4, 46, "bare_metal")
    for s in (-1, 1):
        m.box(min(s * 10, s * 14), -11, 12, max(s * 10, s * 14), 8, 27, "opt_iron")
        m.box(min(s * 9.6, s * 14.6), -13, 26, max(s * 9.6, s * 14.6), 6, 29, "rusty")
        m.ellipsoid((s * 12, -13, 28), (3.6, 3, 3.6), "ivory2")     # a beast's skull on each arm
        for e in (-1, 1):
            m.ball(s * 12 + e * 1.5, -15.4, 28.6, .9, "umbra_black2")
        m.box(s * 12 - 1.6, -16.6, 25, s * 12 + 1.6, -14, 26.6, "ivory")
        m.path([(s * 9, 7, 60), (s * 17, 5, 64), (s * 21, 3, 72), (s * 19, 2, 80)], 2.8, "ivory2", .7)
        m.bar((s * 9, 7, 60), (s * 13, 6, 62), 3.4, "ochre2")
        m.bar((s * 19, 9, 7), (s * 19, 9, 58), 1.1, "rusty")
        m.box(min(s * 15, s * 23.5), 8, 55, max(s * 15, s * 23.5), 10, 57, "rusty")
        flag = (np.abs(m.X - s * 19.2) < 4) & (m.Y > 6.4 + np.sin(m.Z * .3) * .8) & (m.Y < 8 + np.sin(m.Z * .3) * .8) & (m.Z < 55) & (m.Z > 26 + np.abs(m.X - s * 19.2) * 1.4)
        m.fill(flag, "banner" if s < 0 else "war_red")
        m.fill(flag & (np.abs(m.Z - 44) < 3) & (np.abs(m.X - s * 19.2) < 2.4), "ochre")
    m.box(-4, 5, 54, 4, 7, 57, "green_glow")
    m.box(-7, -12, 7, 7, -10, 11, "green_glow_dim")
    return m.done((0, -8))


def anvil():
    """Slagfall: the Great Smelter pouring down its terraces, for ever."""
    m = Piece()
    base_iron(m)
    n = noise3(m.g.shape, 7, 31)
    steps = ((6, 18, 17), (1, 16, 27), (-0, 13, 37))
    for i, (y, r, z) in enumerate(steps):
        on = (np.hypot(m.X * .95, m.Y - 3) < r + (n - .5) * 4) & (m.Z >= 7) & (m.Z < z)
        m.fill(on, ("rock3", "rock2", "ter_basalt")[i], only_empty=True)
        rim = on & (m.Z >= z - 1)
        m.fill(rim & (np.hypot(m.X * .95, m.Y - 3) < r - 2.4), "liq_lava")
    m.fill((m.g == mat_id("rock3")) & (n > .62), "ter_scorch")
    for x, w, z0, z1, y in ((0, 5, 36, 47, -7), (-6, 3.4, 26, 37, -10.6), (7, 3, 26, 37, -10.6), (1, 5, 16, 27, -13), (-10, 2.4, 16, 27, -12.6), (-3, 4, 7, 17, -15.6), (9, 3, 7, 17, -15.4)):
        m.fill((np.abs(m.X - x) < w) & (m.Y > y) & (m.Y < y + 5) & (m.Z >= z0) & (m.Z < z1), "liq_lava")
        m.fill((np.abs(m.X - x) < w * .35) & (m.Y > y - 1) & (m.Y < y + 1) & (m.Z >= z0) & (m.Z < z1), "fire_yellow")
    m.slabr(-19, -20, 19, -14, 6.6, 9, 2, "opt_iron2")        # the tray that catches it
    m.slabr(-17.4, -19, 17.4, -14, 8, 9, 2, "liq_lava")
    m.disc(0, 5, 9, 37, 52, "opt_iron", r2=11)                # the ladle on top
    m.disc(0, 5, 11.4, 49, 52, "hazard", 9)
    m.disc(0, 5, 11.6, 42, 44, "rusty", 8)
    m.disc(0, 5, 9, 50, 51, "liq_lava")
    m.disc(0, 5, 9, 51, 53, 0)
    m.box(-4, -8, 44, 4, 0, 47, "opt_iron2")
    m.box(-3, -8, 46, 3, 1, 48, "liq_lava")
    for s in (-1, 1):
        m.box(min(s * 13, s * 17), 4, 7, max(s * 13, s * 17), 8, 62, "rusty")
        m.bar((s * 10, 5, 45), (s * 15, 6, 45), 2, "bare_metal")
        m.disc(s * 15, 13, 3, 7, 66, "opt_iron2")
        m.disc(s * 15, 13, 3.3, 60, 62, "hazard")
        m.disc(s * 15, 13, 1.8, 65, 66, "fire_orange")
    m.box(-17, 4, 58, 17, 8, 62, "rusty")
    return m.done((0, -10), (0, 0))


def cinder():
    """A fire devil from the Burning Fields in a cage; the fire is the part."""
    m = Piece()
    base_iron(m)
    m.disc(0, 0, 15, 7, 11, "opt_iron", r2=17)
    m.disc(0, 0, 14, 10, 11, "fire_deep")
    m.fill((m.Q < 14) & (m.Z >= 10) & (m.Z < 12) & (noise3(m.g.shape, 4, 2) > .55), "ter_scorch")
    m.disc(0, 0, 17.4, 11, 13, "rusty", 14)
    for k in range(8):
        a = k * TAU / 8 + TAU / 16
        if math.sin(a) > -.1:                                 # the bars behind it; those in front are open
            m.path([at(a, 16, 12), at(a, 17.5, 32), at(a, 15, 52), at(a, 7, 64)], 1.1, "opt_iron2")
    m.disc(0, 0, 17.8, 33, 35, "rusty", 16)
    m.fill((m.Q < 19) & (m.Z >= 33) & (m.Z < 35) & (m.Y < -6), 0)
    m.disc(0, 0, 8, 63, 66, "opt_iron")
    m.disc(0, 0, 4, 66, 69, "hazard")
    m.wheel(0, 73, 2.6, 4.4, -1, 1.4, "bare_metal")
    for s in (-1, 1):
        m.path([(s * 14, -13, 7), (s * 15.4, -13, 16), (s * 13, -14, 24)], 1.6, "opt_iron", 1)
        m.box(s * 13 - 1.6, -16, 20, s * 13 + 1.6, -13, 22, "neon_amber")
    return m.done((0, -4))


def cinder_m():
    """A twist of flame, thin at the foot and broad at the top."""
    m = Piece(34, 34, 52)
    for k, (c, r) in enumerate((("fire_deep", 1.0), ("fire_orange", .8), ("fire_yellow", .55))):
        for arm in range(3):
            pts = []
            for i in range(30):
                t = i / 29.0
                a = arm * TAU / 3 + t * 6.2
                pts.append(at(a, (2.4 + 9 * t ** 1.3) * (1 - .3 * (t > .9)) * (1 - k * .13), 2 + t * 46))
            m.path(pts, 3.6 * r, c, 1.4 * r)
    m.bar((0, 0, 1), (0, 0, 30), 1.8, "fire_white", .8)
    return m.done()


def ironwake():
    """A pocket of the Grinding Belts; the rocks are the part."""
    m = Piece()
    base_iron(m)
    m.disc(0, 0, 13, 7, 14, "opt_iron2", r2=9)
    m.disc(0, 0, 10, 14, 16, "bare_metal")
    m.disc(0, 0, 7, 15, 17, "green_glow_dim", 4)
    for a in (.8, math.pi - .8, -math.pi / 2):
        m.path([at(a, 12, 8), at(a, 21, 18), at(a, 22, 30)], 2, "rusty", 1.4)
        m.ball(*at(a, 22, 31), 2.6, "hazard")
        m.ball(*at(a, 20.6, 31), 1.4, "green_glow")
    m.ellipsoid((0, 0, 32), (7, 7, 6.4), "rock_metal")
    n = noise3(m.g.shape, 5, 6)
    m.fill((m.Q < 8) & (m.Z > 24) & (n > .56), "bare_metal", only_solid=True)
    m.fill((m.Q < 8) & (m.Z > 24) & (n < .32), "copper", only_solid=True)
    m.bar((0, 0, 16), (0, 0, 26), .8, "rust_ring")
    return m.done((0, -10))


def ironwake_m():
    m = Piece(50, 50, 20)
    rnd = random.Random(12)
    for k in range(34):
        a, r, z = rnd.uniform(0, TAU), rnd.uniform(13, 21.5), rnd.uniform(6, 13)
        s = rnd.uniform(1.2, 3.4)
        c = rnd.choice(("rock1", "rock2", "rock3", "rock4", "rock_metal", "rusty", "rock1"))
        m.ellipsoid(at(a, r, z), (s, s * rnd.uniform(.7, 1), s * rnd.uniform(.6, 1)), c)
        if k % 5 == 0:
            m.ball(*at(a, r, z + s * .7), .9, rnd.choice(("gold", "crystal", "copper")))
    # and the big hull losing its plating in it
    p = at(4.0, 17, 14)
    m.bar(p, at(4.5, 17, 14), 2.8, "opt_yellow", 2)
    m.ball(*at(3.86, 17, 14), 1.8, "engine")
    m.ball(*at(4.62, 17, 15), 1.3, "window")
    return m.done()


def foundry():
    """A warship on the slip, plated as far as the welder has got; the arm
    with the torch is the part."""
    m = Piece()
    base_iron(m)
    for x in (-15, -5, 5, 15):
        m.box(x - 1.6, -8, 7, x + 1.6, 9, 11, "hazard" if x < 0 else "opt_yellow2")
    X, Y, Z = m.X, m.Y - 1, m.Z
    nose = np.clip((X - 8) / 14., 0, 1)
    lo, hi = 11 + 6 * nose ** 2, 29 - 5 * nose
    half = (7.6 - 6 * nose) * np.where(Z < 15, .5 + (Z - 11) * .12, 1)
    hull = (X > -21) & (X < 22) & (np.abs(Y) < half) & (Z >= lo) & (Z < hi)
    skin = hull & ((np.abs(Y) > half - 1.6) | (Z < lo + 1.6) | (Z > hi - 1.6))
    old = X < 3
    m.fill(skin & old, "rusty")
    m.fill(skin & old & ((X + 40).astype(int) % 7 == 0), "opt_iron2")
    m.fill(skin & old & (np.abs(Z - 24) < 2), "war_red")
    m.fill(skin & old & (np.abs(Z - 18.5) < .9) & ((X + 40).astype(int) % 4 < 2), "window")
    m.fill(skin & old & (Z < 14), "opt_iron")
    m.fill(hull & ~old & (np.abs(Y) < 2) & (Z < 20), "copper")
    m.fill(skin & ~old & ((X + 40).astype(int) % 5 < 2), "bare_metal")
    m.fill(skin & ~old & ((np.abs(Z - 20) < .8) | (np.abs(Z - 13) < .8) | (np.abs(Z - 27) < .8)), "steel")
    m.fill(skin & (np.abs(X - 3) < 1.1), "fire_orange")
    m.ellipsoid((9, 1, 20), (3.4, 3.4, 3.4), "furnace")
    m.slabr(-17, -3, -7, 5, 29, 34, 1.4, "opt_iron")          # tower, mast and a turret
    m.box(-16, -4, 31, -8, -2.6, 33, "window")
    m.bar((-14, 2, 34), (-14, 2, 45), .8, "bare_metal")
    m.box(-17, 1.6, 40, -11, 2.6, 41, "bare_metal")
    m.disc(-3, 1, 3.4, 29, 32, "opt_iron")
    for y in (-.8, 2.8):
        m.bar((-3, y, 31), (3.4, y, 32), .9, "bare_metal")
    for z in (17, 24):
        m.bar((-23.4, 1, z), (-20, 1, z), 2, "fire_yellow", 2.6)
    m.box(-23, 15, 7, 23, 20, 10, "gunmetal")                 # the rail behind it
    m.box(-23, 17, 10, 23, 18, 11, "bare_metal")
    for x, z in ((-19, 8), (15, 8)):                          # plates waiting
        m.box(x, -15, z - 1, x + 7, -11, z + 1, "steel")
    return m.done((0, -10))


def foundry_m():
    """The welder: a car on the rail, an arm up and over, the torch."""
    m = Piece(24, 50, 50)
    m.slabr(-6, 13, 6, 22, 0, 9, 2, "opt_yellow")
    m.fill((np.abs(m.X) < 6.6) & (m.Z >= 1) & (m.Z < 3), "hazard_k", only_solid=True)
    m.disc(0, 17, 4, 9, 13, "opt_iron2")
    m.path([(0, 17, 12), (-3, 18, 30), (0, 6, 41)], 2.8, "opt_yellow", 2.2)
    m.path([(0, 6, 41), (1, -6, 37), (1, -10.4, 27)], 2, "opt_yellow", 1.3)
    m.path([(2.4, 16, 14), (0, 16, 30), (2, 6, 38)], .8, "umbra_black")
    for q, r in (((-3, 18, 30), 3.8), ((0, 6, 41), 3.6), ((1, -6, 37), 2.8)):
        m.ball(*q, r, "opt_iron2")
    m.bar((1, -10.4, 27), (1, -10, 22), 1.1, "bare_metal")
    m.ball(1, -9.6, 19.4, 2.2, "jet_white")
    for a in range(7):
        m.ball(1 + 5 * math.cos(a * 2.4), -10.6, 18.4 + 4 * math.sin(a * 2.4), .9, "fire_yellow" if a % 2 else "jet_pale")
    return m.done()


# ---------------------------------------------------------------- the Swarm


def vharr_hive():
    """The Crown Hive: spires of resin round a heart; the heart is the part."""
    m = Piece()
    base_hive(m)
    for k in range(9):
        a = k * TAU / 9 + .2
        front = math.sin(a) < -.3
        h = 26 if front else 58 + 9 * math.sin(k * 2.3)
        m.path([at(a, 14, 5), at(a + .12, 17, h * .4), at(a + .2, 15, h * .75), at(a + .1, 11 if not front else 14, h)], 3.4, "umbra_black", .7)
        m.path([at(a + .02, 15.6, 8), at(a + .13, 18.6, h * .4), at(a + .2, 16.2, h * .72)], 1.1, "war_red2", .6)
        for z in (.3, .5):
            m.ball(*at(a + .13, 19.2, h * z), 1.1, "neon_red")
        if not front:
            m.bar(at(a + .1, 11, h), at(a + .05, 9.4, h + 6), 1, "st_tooth", .4)
    m.disc(0, 0, 8, 7, 14, "st_wine", r2=4)
    m.disc(0, 0, 3.4, 13, 15, "red_glow_dim")
    return m.done((0, -6))


def vharr_hive_m():
    m = Piece(30, 30, 34)
    n = noise3(m.g.shape, 5, 9)
    m.ellipsoid((0, 0, 16), (9.4, 9.4, 13), "war_red2")
    on = m.g != 0
    m.fill(on & (np.abs(np.sin(m.A * 3 + m.Z * .22)) < .34), "red_glow_dim")
    m.fill(on & (np.abs(np.sin(m.A * 3 + m.Z * .22)) < .14), "neon_red")
    m.fill(on & (n > .63), "umbra_black")
    for k in range(6):
        m.ball(*at(k * TAU / 6, 8.6, 19), 1.7, "neon_red")
    m.bar((0, 0, 27), (0, 0, 33), 2.4, "umbra_black", .5)
    m.bar((0, 0, 5), (0, 0, 0), 2.4, "umbra_black", .5)
    return m.done()


def keth():
    """A Shell Sentinel: a soldier's shell grown at the Resin Forges round
    nobody, on a spine."""
    m = Piece()
    base_hive(m, seed=1)
    m.path([(0, 3, 5), (0, 4, 18), (0, 2, 32), (0, 0, 44)], 2.6, "st_tooth", 2)
    for z in range(10, 30, 4):
        m.bar((0, 6, z), (0, 9, z + 2), 1.1, "st_tooth", .5)
    for k, (w, z) in enumerate(((7, 24), (9, 29), (11.4, 35), (13, 41))):      # rows of chest plate
        on = (np.abs(m.X) < w) & (np.hypot(m.X / w * 9, m.Y + 1) < 9.4) & (np.abs(m.Z - z + np.abs(m.X) * -.35 + 1) < 3.4)
        m.fill(on, "umbra_black")
        m.fill(on & (m.Z - z - np.abs(m.X) * .35 < -3), "war_red2")
    m.ellipsoid((0, -7, 36), (2.8, 3.4, 4), "red_glow_dim")
    m.ellipsoid((0, -8.4, 36), (1.6, 3, 2.4), "neon_red")
    for s in (-1, 1):                                         # shoulders, and arms ending in blades
        for k in range(3):
            m.ellipsoid((s * (13 + k * 2), 0, 46 - k * 4), (6.4 - k, 6.4 - k, 4), "umbra_black")
            m.fill((((m.X - s * (13 + k * 2)) / (6.9 - k)) ** 2 + (m.Y / (6.9 - k)) ** 2 < 1) & (np.abs(m.Z - 43.4 + k * 4) < .7), "war_red2", only_solid=True)
        m.bar((s * 15, 1, 49), (s * 21, 3, 58), 1.6, "st_tooth", .5)
        m.path([(s * 17, 0, 38), (s * 19, -6, 28), (s * 14, -13, 22)], 2.8, "umbra_black", 2)
        m.path([(s * 14, -13, 22), (s * 6, -17, 30), (s * -2, -17, 42)], 2, "st_tooth", .6)
        m.bar((s * 14, -13, 22), (s * 7, -16.6, 29), 2.2, "war_red2", 1.4)
    m.ellipsoid((0, -3, 53), (6, 7.6, 6), "umbra_black")      # the wedge of a head and its crest
    m.path([(0, -8, 50), (0, 0, 58), (0, 8, 66), (0, 13, 78)], 4.4, "umbra_black", 1)
    m.path([(0, -9, 53), (0, -1, 62), (0, 6, 70)], 1, "war_red2", .6)
    for s in (-1, 1):
        m.path([(s * 4.6, -4, 56), (s * 8.4, 3, 62), (s * 9, 8, 72)], 2, "umbra_black", .6)
        for k in range(3):
            m.ball(s * (2 + k * 1.5), -9.6 + k * 1.3, 53 + k * 1.3, 1.2, "neon_red")
        m.bar((s * 2.6, -9.4, 49), (s * 1, -11.4, 44), 1, "st_tooth", .5)
    return m.done((0, -10))


def silith():
    """A plant of grown circuitry out of the Glass Gardens."""
    m = Piece()
    base_hive(m, seed=5)
    m.disc(0, 0, 11, 7, 14, "umbra_black", r2=13)
    m.disc(0, 0, 13.4, 13, 15, "st_violet", 11)
    m.disc(0, 0, 11, 13, 14, "st_ink2")
    m.path([(0, 0, 13), (1, 0, 28), (-1, 0, 42), (0, 0, 54)], 2.4, "st_teal2", 1.2)
    rnd = random.Random(6)
    glass = (("neon_cyan2", "neon_cyan"), ("oru_plum", "neon_violet"), ("st_teal", "teal_glow"), ("neon_pink2", "neon_pink"))
    for k in range(13):                                       # leaves: flat blades of glass, a bus line down each
        a = k * 2.399 + .5
        z = 18 + k * 2.9
        L = 19 - abs(k - 4) * 1.0
        if math.sin(a) > .5:
            L *= .85
        body, line = glass[k % 4]
        ca, sa = math.cos(a), math.sin(a)
        u = m.X * ca + m.Y * sa
        v = -m.X * sa + m.Y * ca
        t = u / L
        wid = 4.4 * np.sin(np.clip(t, 0, 1) * math.pi) ** .7
        zz = z + 7 * np.sin(np.clip(t, 0, 1) * 1.9) - np.abs(v) * .35
        on = (t > 0) & (t < 1) & (np.abs(v) < wid) & (np.abs(m.Z - zz) < .9)
        m.fill(on, body)
        m.fill(on & (np.abs(v) < .7), line)
        m.fill(on & (np.abs((u - np.abs(v)) % 5) < 1) & (np.abs(v) < wid - 1), line)
        m.ball(ca * L * .97, sa * L * .97, z + 7 * math.sin(1.84), 1.3, line)
    for k in range(6):                                        # the flower: a cluster of crystals
        a = k * TAU / 6
        m.bar((0, 0, 53), (math.cos(a) * 7, math.sin(a) * 7, 66 - (k % 2) * 3), 2.4, "neon_violet" if k % 2 else "neon_cyan", .7)
    m.bar((0, 0, 53), (0, 0, 74), 2.8, "helix_glow", .8)
    for _ in range(9):
        a, r = rnd.uniform(0, TAU), rnd.uniform(6, 10)
        m.bar(at(a, r, 13), at(a, r + 1, rnd.uniform(16, 21)), 1.2, rnd.choice(("neon_violet", "neon_cyan2", "oru_lilac")), .5)
    return m.done((0, -8))


def broodfall():
    """A pod from the Nurseries with somebody in it, asleep. They promise."""
    m = Piece()
    base_hive(m, seed=2)
    for k in range(5):                                        # the cradle's fingers
        a = -math.pi / 2 + (k - 2) * 1.15 + math.pi
        m.path([at(a, 12, 5), at(a, 19, 18), at(a, 19, 34), at(a, 13, 48)], 2.8, "umbra_black", .9)
        m.path([at(a, 13.6, 7), at(a, 20.6, 19), at(a, 20.4, 33)], 1, "war_red2")
    q = np.sqrt((m.X / 14.5) ** 2 + (m.Y / 13) ** 2 + ((m.Z - 32) / 21) ** 2)
    n = noise3(m.g.shape, 6, 14)
    m.fill(q < 1, "st_wine")
    m.fill((q < 1) & (n > .56), "red2")
    m.fill((q < 1) & (np.abs(np.sin(m.A * 4 + m.Z * .1)) < .13), "umbra_black")
    e = (m.X / 12.) ** 2 + ((m.Z - 32) / 17.) ** 2
    win = (e < 1) & (m.Y < 0)                                 # the window: warm fluid
    m.fill(win & (q < 1.02), 0)
    m.fill(win & (m.Y > -4) & (q < 1), "fire_deep")
    m.fill(win & (m.Y > -4) & (q < 1) & (np.hypot(m.X, m.Z - 33) < 11), "fire_orange")
    m.fill(win & (m.Y > -4) & (q < 1) & (np.hypot(m.X, m.Z - 34) < 6), "fire_yellow")
    m.fill((e >= 1) & (e < 1.2) & (m.Y < 0) & (q < 1.04) & (q > .8), "umbra_black")
    # the broodling, curled up: crest, back, tail round its legs, eyes shut
    m.path([(2, -5, 40), (6, -5, 35), (6.4, -5, 28), (2, -6, 22), (-4, -6.4, 21), (-6.4, -7, 25)], 2.7, "umbra_black", .8)
    m.path([(5, -7, 38), (8, -6, 34), (8.4, -6, 28), (4, -8, 21)], .9, "war_red2")
    m.ellipsoid((-1, -7, 38), (4.6, 3.6, 3.6), "umbra_black")
    m.path([(1, -7, 40), (5, -6, 43), (8.4, -4, 42)], 2, "umbra_black", .7)
    m.path([(4, -8, 33), (-1, -9, 31), (-3, -9, 34)], 1.2, "war_red", .8)
    m.path([(3, -8, 26), (-2, -9.4, 27), (-1, -9.4, 24)], 1.2, "war_red2", .8)
    m.path([(0, -8.6, 41), (4, -8, 43)], .8, "st_tooth")
    for k in range(3):
        m.box(-4.6 + k * 2, -11.4, 37.4 + k * .6, -3.6 + k * 2, -9, 38.2 + k * .6, "neon_red2")
    for x, z in ((-8, 41), (-8, 30), (0, 46), (-1, 18)):
        m.ball(x, -4.6, z, 1.1, "fire_white")
    m.path([(0, 0, 51), (1, 1, 57), (4, 3, 62), (10, 5, 60)], 3, "umbra_black", 1.2)
    return m.done((0, -10))


def vharr_gate():
    """The Customs Eye in its maw; the eye is the part, and it follows you."""
    m = Piece()
    base_hive(m, seed=4)
    m.path([(0, 2, 5), (0, 5, 18)], 6, "umbra_black", 5)
    q = np.hypot(m.X, m.Z - 38)
    m.fill((q > 13.4) & (q < 20 + 1.6 * np.cos(np.arctan2(m.Z - 38, m.X) * 9)) & (m.Y > -4) & (m.Y < 8), "umbra_black")
    m.fill((q > 13) & (q < 15) & (m.Y > -5.4) & (m.Y < 6), "war_red2")
    m.fill((q < 14) & (m.Y > 4) & (m.Y < 7), "red_dark")
    for k in range(14):                                       # teeth all round
        a = k * TAU / 14
        c, s = math.cos(a), math.sin(a)
        m.bar((c * 15, -4.6, 38 + s * 15), (c * 10.6, -9, 38 + s * 10.6), 1.7, "st_tooth", .5)
    for k in range(5):                                        # spines over it
        a = math.pi * (.14 + k * .18)
        m.bar((math.cos(a) * 19, 3, 38 + math.sin(a) * 19), (math.cos(a) * 24, 8, 38 + math.sin(a) * 28), 2.2, "umbra_black", .6)
    for s in (-1, 1):
        m.path([(s * 17, -2, 24), (s * 20, -8, 15), (s * 15, -14, 8)], 2.6, "umbra_black", 1.2)
        m.ball(s * 17, -6, 45, 1.4, "neon_red")
    m.box(-9, -20, 8, 9, -15, 11, "umbra_black2")             # the declaration slab
    m.box(-7, -21, 10, 7, -16, 12, "red_glow_dim")
    return m.done((0, -10))


def vharr_gate_m():
    m = Piece(24, 24, 22)
    c = 10
    d = np.sqrt(m.X ** 2 + m.Y ** 2 + (m.Z - c) ** 2)
    m.fill(d < 9.6, "ivory2")
    n = noise3(m.g.shape, 4, 5)
    m.fill((d < 9.6) & (np.abs(n - .5) < .035), "red")
    q = np.hypot(m.X, m.Z - c)
    m.fill((d < 9.8) & (q < 6.4) & (m.Y < 0), "neon_amber")
    m.fill((d < 9.8) & (q < 6.4) & (q > 5.2) & (m.Y < 0), "war_red2")
    m.fill((d < 9.8) & (q < 5.2) & (np.cos(np.arctan2(m.Z - c, m.X) * 12) > .5) & (m.Y < 0), "fire_deep")
    m.fill((d < 10.2) & (np.abs(m.X) < 1.3) & (np.abs(m.Z - c) < 5) & (m.Y < 0), "umbra_black2")
    return m.done()


# ---------------------------------------------------------------- the open lanes


def haven():
    """Haven Shaft: a world with a hole clean through it and a headframe on
    top; the cage that runs the shaft is the part."""
    m = Piece()
    base_steel(m)
    m.disc(0, 0, 14, 7, 10, "gunmetal2", r2=11)
    n = noise3(m.g.shape, 8, 17)
    d = np.sqrt(m.X ** 2 + m.Y ** 2 + (m.Z - 29) ** 2) * 17 / 20 - (n - .5) * 2.4
    m.fill(d < 17, "ter_sand")
    m.fill((d < 17) & (n > .58), "ter_dust")
    m.fill((d < 17) & (n < .36), "ter_dirt")
    cut = (np.abs(m.X) < 5.6) & (m.Y < 3)                      # cut open on this side, so you see the levels
    m.fill(cut & (m.Z > 12) & (m.Z < 52), 0)
    m.fill((np.abs(m.X) < 5.6) & (m.Y >= 3) & (m.Y < 5) & (d < 17), "rock3")
    m.fill((np.abs(np.abs(m.X) - 6.2) < .9) & (m.Y < 4) & (d < 17), "steel2")
    for k, z in enumerate((20, 27, 34, 41)):
        m.box(-5, 1, z, 5, 4, z + 1, "steel")
        m.box(-5 if k % 2 else 2, 1, z + 3, -2 if k % 2 else 5, 4, z + 5, "window")
        for s in (-1, 1):                                     # galleries running off, lit
            m.fill((np.abs(m.X - s * 11) < 3.4) & (m.Y < 0) & (d > 13) & (np.abs(m.Z - z - 2) < 1.1), "window_dim", only_solid=True)
    for s in (-1, 1):                                         # the headframe
        m.bar((s * 7, -1, 47), (s * 2, 1, 64), 1.2, "orange")
        m.bar((s * 7, 8, 47), (s * 2, 3, 64), 1.2, "orange")
        m.bar((s * 5, 0, 53), (-s * 4, 0, 57), .7, "orange2")
    m.wheel(0, 65, 2.4, 4.6, -1, 2, "steel")
    m.wheel(0, 65, 0, 1.2, -2, 3, "lamp_amber")
    m.slabr(9, -4, 16, 3, 41, 48, 1, "white2")                 # the first huts
    m.box(10, -5, 43.4, 13, -4, 45.4, "window")
    m.slabr(-16, -3, -9, 4, 41, 47, 1, "rust2")
    m.box(-14, -4, 42.6, -11, -3, 44.6, "window")
    m.box(-15, -19, 8, 15, -16, 9, "gunmetal")
    return m.done((0, -10))


def haven_m():
    m = Piece(12, 12, 14)
    m.box(-4, -4, 0, 4, 3, 1, "orange")
    m.box(-4, -4, 9, 4, 3, 10, "orange")
    for x in (-3.5, 3.5):
        m.box(x - .6, -4, 0, x + .6, 3, 10, "orange2")
    m.box(-3, 1, 1, 3, 2.6, 9, "window")
    m.ball(-1, -1, 4, 1.4, "opt_yellow")
    m.box(-2, -2, 1, 0, 0, 3.4, "blue2")
    m.bar((0, 0, 10), (0, 0, 13), .6, "steel")
    return m.done()


def narrows():
    """A toll beacon off the Line, coins to the brim; its lamp is the part."""
    m = Piece()
    base_steel(m)
    m.slabr(-12, -11, 12, 11, 7, 30, 3, "gunmetal")
    for x0, x1 in ((-12, -9), (9, 12)):
        m.fill((m.X > x0 - .6) & (m.X < x1 + .6) & (np.abs(m.Y) < 11.6) & (m.Z >= 8) & (m.Z < 29) & ((m.Z + m.X * (1 if x0 < 0 else -1)) % 8 < 4), "hazard", only_solid=True)
    m.box(-7, -12, 12, 7, -6, 26, 0)                          # the hopper's window, full of coin
    m.box(-7, -7, 12, 7, -5, 26, "umbra_black2")
    rnd = random.Random(2)
    for _ in range(46):
        x, z = rnd.uniform(-6, 6), rnd.uniform(12.6, 21)
        m.ellipsoid((x, rnd.uniform(-10.4, -8), z), (1.7, 1.5, .8), rnd.choice(("gold", "gold", "gold2", "corv_gold", "bare_metal")))
    m.box(-8, -12, 26, 8, -10.6, 28, "lamp_amber")
    m.box(-3, -13, 9, 3, -11, 10.6, "umbra_black2")
    m.disc(0, 0, 13.4, 30, 33, "steel")
    m.disc(0, 0, 8, 33, 38, "gunmetal2", r2=5)
    for a in range(4):                                        # guns of whoever holds it
        x, y, _ = at(a * TAU / 4 + TAU / 8, 12)
        m.disc(x, y, 2.6, 33, 37, "gunmetal2")
        m.bar((x, y, 36), at(a * TAU / 4 + TAU / 8, 19, 38), 1, "bare_metal")
    m.disc(0, 0, 2.2, 38, 44, "steel")
    # flags of everyone who has held it, one over another
    m.bar((12, 9, 30), (12, 9, 74), .9, "steel")
    for k, c in enumerate(("white", "war_red", "oru_plum", "blue2")):
        f = (m.X > 12) & (m.X < 22 - k) & (np.abs(m.Y - 9 - np.sin(m.X * .5 + k) * .9) < .8) & (m.Z > 66 - k * 7) & (m.Z < 72 - k * 7)
        m.fill(f, c)
    return m.done((0, -12))


def narrows_m():
    m = Piece(40, 24, 18)
    m.slabr(-7, -6, 7, 6, 1, 14, 5, "hazard")
    m.fill((m.Q < 9) & (np.abs(m.Z - 7.4) < 3.4), "umbra_black", only_solid=True)
    for s in (-1, 1):
        m.fill((np.hypot(m.Y, m.Z - 7.4) < 3.8) & (m.X * s > 5) & (m.X * s < 8.4), "lamp_red")
        m.fill((np.hypot(m.Y, m.Z - 7.4) < 4.6) & (np.hypot(m.Y, m.Z - 7.4) > 3.6) & (m.X * s > 5) & (m.X * s < 9.4), "steel")
        m.fill((np.hypot(m.Y, m.Z - 7.4) < 2.2 + (m.X * s - 8) * .12) & (m.X * s > 8.4) & (m.X * s < 18) & ((m.X * s).astype(int) % 3 == 0), "lamp_red_dim")
    m.disc(0, 0, 3, 14, 16, "lamp_amber")
    return m.done()


def abandoned_works():
    """The Last Employee: a works robot that never got the order to stop.
    The hand that waves is the part."""
    m = Piece()
    base_steel(m)
    n = noise3(m.g.shape, 5, 41)
    m.slabr(-13, 2, 13, 14, 7, 17, 2, "rust2")                 # the crate it sits on
    m.box(-12, 1, 9, 12, 2.6, 15, "rusty")
    m.box(-8, .4, 11, 2, 1.4, 13, "stencil")
    m.slabr(-9, 1, 9, 12, 17, 36, 3, "teal2")                  # its body: company green, worn
    m.fill((np.abs(m.X) < 10) & (m.Y > 0) & (m.Z > 17) & (m.Z < 36) & (n > .62), "rusty", only_solid=True)
    m.box(-6, -.4, 22, 6, 1.6, 33, "gunmetal2")                # chest open, wires out
    for k, c in enumerate(("war_red", "opt_yellow", "blue", "copper")):
        m.path([(-4 + k * 2.4, 0, 30), (-5 + k * 2.6, -4, 25), (-4 + k * 2, -2, 20 - k)], .8, c)
    m.box(3, -1.4, 29, 5.4, 0, 31.4, "lamp_green")
    m.disc(0, 6, 3, 36, 40, "gunmetal")
    m.slabr(-10, -4, 10, 12, 40, 56, 4, "teal2")               # a big square head, one eye out
    m.fill((np.abs(m.X) < 11) & (m.Z > 39) & (m.Z < 56) & (n > .66), "rusty", only_solid=True)
    m.box(-8, -5, 43, 8, -2.6, 53, "umbra_black")
    m.wheel(-3.8, 48.4, 0, 3, -6, -4, "neon_amber")
    m.wheel(-3.8, 48.4, 0, 1.2, -7, -5, "fire_white")
    m.wheel(4, 48.4, 1.8, 3, -6, -4, "steel2")
    m.bar((2.4, -5.4, 50), (5.6, -5.4, 46.8), .6, "steel")
    m.box(-2.4, -6, 44, 3, -5, 45, "steel2")
    m.slabr(-11, -9, 11, 11, 56, 58, 3, "opt_yellow")          # hard hat
    m.ellipsoid((0, 3, 57), (9.4, 8.4, 7), "opt_yellow")
    m.fill((np.abs(m.X) < 1.2) & (m.Z > 57) & (m.Y > -6), "opt_yellow2", only_solid=True)
    m.bar((8, 8, 56), (11, 10, 68), .7, "steel")
    m.ball(11, 10, 69, 1.8, "lamp_red")
    for s in (-1, 1):                                          # legs over the edge; one foot is a wheel now
        m.path([(s * 5, 1, 19), (s * 6, -9, 18), (s * 6.4, -11, 11)], 2.4, "gunmetal", 2)
        m.ball(s * 6, -9, 18, 3, "opt_yellow2")
    m.slabr(-11, -17, -3, -8, 7, 11, 2, "teal2")
    m.wheel(6.4, 11, 0, 3.8, -14, -10, "umbra_black")
    m.wheel(6.4, 11, 0, 1.6, -15, -13, "steel")
    m.path([(9, 6, 33), (15, 2, 27), (12, -7, 23)], 2.2, "gunmetal", 1.9)      # the clipboard arm
    m.slabr(5, -12, 14, -9, 20, 32, 1, "fabric_oat")
    for k in range(4):
        m.box(6.4, -13, 22 + k * 2.4, 6.4 + (6, 4, 6, 5)[k], -12, 23 + k * 2.4, "gunmetal2")
    m.ball(-10.6, 6, 33, 3, "opt_yellow2")
    return m.done((0, -10))


def abandoned_works_m():
    m = Piece(20, 20, 30)
    m.path([(4, 0, 3), (-1, -1, 11), (0, -2, 20)], 2.2, "gunmetal", 1.8)
    m.ball(-1, -1, 11, 2.8, "opt_yellow2")
    m.slabr(-4, -4, 4, 1, 19, 24, 1.4, "teal2")
    for x in (-3, 0, 3):
        m.bar((x, -2, 23), (x * 1.3, -2, 28.4), 1.1, "steel")
    m.bar((-4, -2, 21), (-7.4, -2, 24), 1.1, "steel")
    return m.done()


# ---------------------------------------------------------------- uncharted


def eidolon():
    """A knot of the Fold over a relic plinth. The knot is the part."""
    m = Piece()
    base_relic(m)
    for k in range(3):
        a = k * TAU / 3 + math.pi / 2
        pts = [at(a, 15, 6), at(a + .1, 19, 18), at(a + .3, 17, 30)]
        m.path(pts, 2.8, "oru_stone2", 1)
        m.path([at(a, 13.4, 7), at(a + .1, 17.2, 18), at(a + .28, 15.6, 28)], .9, "neon_violet")
    m.disc(0, 0, 8, 6, 10, "oru_stone2", r2=6)
    m.disc(0, 0, 4.6, 9, 11, "neon_violet", 2.6)
    m.disc(0, 0, 2.6, 9, 11, "umbra_black2")
    return m.done((0, -6))


def eidolon_m():
    """A band tied through itself: three colours, no inside."""
    m = Piece(46, 46, 46)
    n = 150
    cols = ("oru_plum", "oru_pale", "oru_orchid")
    for i in range(n):
        def p(j):
            t = j * TAU / n
            r = 10.5 + 5.4 * math.cos(3 * t)
            return (r * math.cos(2 * t), r * math.sin(2 * t), 22 + 9.5 * math.sin(3 * t) + r * math.sin(2 * t) * .3)
        m.bar(p(i), p(i + 1), 2.9, "umbra_black" if (i // 5) % 5 == 4 else cols[(i // 25) % 3])
        if i % 5 == 2:
            q = p(i)
            m.ball(q[0] * 1.08, q[1] * 1.08, q[2] + 2.2, 1.3, "neon_violet" if (i // 25) % 3 else "neon_cyan")
    m.ball(0, 0, 22, 3.2, "helix_glow")
    return m.done()


def pale_reach():
    """The Pale Arch, and the starlight it keeps."""
    m = Piece()
    base_relic(m, seed=9)
    q = np.hypot(m.X, (m.Z - 26) * .82)
    n = noise3(m.g.shape, 6, 3)
    arch = (q > 13) & (q < 19.6 + (n - .5) * 1.6) & (np.abs(m.Y) < 5.4 + (n - .5) * 1.6) & (m.Z > 26)
    legs = (np.abs(np.abs(m.X) - 16.4) < 3.4 + (n - .5) * 1.4) & (np.abs(m.Y) < 5.4 + (n - .5) * 1.6) & (m.Z > 5) & (m.Z <= 27)
    m.fill(arch | legs, "ivory")
    m.fill((arch | legs) & (n > .6), "ivory2")
    m.fill((arch | legs) & (n < .27), "white2")
    for k in range(9):                                        # its script, lit
        a = math.pi * (.08 + k * .105)
        x, z = 16.4 * math.cos(a), 26 + 16.4 * math.sin(a) / .82
        m.box(x - 1.3, -7, z - 1.3, x + 1.3, -3, z + 1.3, "oru_glow" if k % 2 else "oru_glow2", only_solid=True)
    for s in (-1, 1):
        for k in range(3):
            m.box(s * 16.4 - .7, -7, 11 + k * 5, s * 16.4 + .7, -3, 14 + k * 5, "oru_glow2", only_solid=True)
    sky = (((q < 13.6) & (m.Z > 26)) | ((np.abs(m.X) < 13.6) & (m.Z > 7) & (m.Z <= 27))) & (np.abs(m.Y) < 1)
    m.fill(sky & (m.g == 0), "st_ink2")
    swirl = np.sin(np.arctan2(m.Z - 28, m.X) * 2 + np.hypot(m.X, m.Z - 28) * .42)
    m.fill(sky & (swirl > .35) & (m.g == mat_id("st_ink2")), "oru_indigo")
    m.fill(sky & (swirl > .78) & (m.g == mat_id("oru_indigo")), "neon_violet")
    rnd = random.Random(5)
    for _ in range(60):
        x, z = rnd.uniform(-12, 12), rnd.uniform(9, 40)
        if math.hypot(x, max(0, z - 26) * .82) < 12.4:
            m.box(x - .5, -1.6, z - .5, x + .5, 0, z + .5, rnd.choice(("lamp_white", "helix_glow", "plasma", "lamp_white")))
    m.ball(0, -.6, 28, 2.4, "lamp_white")
    return m.done((0, -8))


def farwatch():
    """A warden's listening set: tubes, dials, and a trace that sometimes
    answers. The dish is the part."""
    m = Piece()
    base_steel(m)
    m.slabr(-19, -9, 19, 11, 7, 32, 3, "olive2")
    m.slabr(-18, -8, 18, 10, 32, 34, 3, "olive")
    m.box(-19.4, -10, 29, 19.4, -8, 30, "brass")
    m.box(-17, -11, 14, 5, -8, 28, "umbra_black2")             # the trace
    tr = 21 + 4.4 * np.sin(m.X * .9) * np.exp(-((m.X + 6) / 6.) ** 2)
    m.fill((m.X > -16.4) & (m.X < 4.4) & (m.Y < -10) & (m.Y > -12) & (np.abs(m.Z - tr) < 1.1), "green_glow")
    for x in (-13, -8, -3, 2):
        m.box(x, -12, 15, x + .6, -11, 16, "green_glow_dim")
    for x, z in ((9, 24), (15, 24), (9, 17), (15, 17)):
        m.wheel(x, z, 0, 2.4, -12, -8, "brass")
        m.wheel(x, z, 0, 1.4, -13, -11, "umbra_black")
        m.box(x - .4, -14, z, x + .4, -12, z + 1.8, "ivory")
    for x in range(-15, 5, 4):
        m.wheel(x + 1, 10.6, 0, 1.2, -11, -8, ("lamp_amber", "lamp_red", "lamp_amber", "gunmetal", "lamp_green")[(x + 15) // 4])
    for x in (-14, -9, -4):                                    # valves glowing on the lid
        m.disc(x, 1, 2, 34, 40, "fire_orange")
        m.disc(x, 1, 2.3, 34, 36, "brass")
        m.ball(x, 1, 40, 2, "neon_amber")
    m.path([(17, -9, 13), (21, -14, 12), (20, -17, 8)], 1, "umbra_black")      # the headset
    m.wheel(14, 10, 2.8, 4, -19, -17, "gunmetal")
    m.disc(10.6, -18, 2, 7, 11, "fabric_rust")
    m.disc(17.4, -18, 2, 7, 11, "fabric_rust")
    m.disc(9, 2, 5, 34, 37, "gunmetal", r2=3.4)
    m.disc(9, 2, 1.8, 37, 42, "steel")
    return m.done((0, -12))


def farwatch_m():
    m = Piece(40, 40, 34)
    # a dish that looks up and out: its bowl opens toward -y and up
    ax = np.array((0, -math.cos(.75), math.sin(.75)))
    c = np.array((0, 1, 9.0))
    P = (m.X - c[0], m.Y - c[1], m.Z - c[2])
    along = P[0] * ax[0] + P[1] * ax[1] + P[2] * ax[2]
    off = np.sqrt(np.maximum(0, P[0] ** 2 + P[1] ** 2 + P[2] ** 2 - along ** 2))
    bowl = (off < 15.5) & (np.abs(along - off ** 2 * .034) < 1.1)
    m.fill(bowl, "white2")
    m.fill(bowl & (np.abs(off % 5 - 2.5) < .5), "steel2")
    m.fill(bowl & (off > 14.2), "orange")
    m.bar((0, 1, 0), tuple(c), 1.8, "gunmetal")
    f = c + ax * 14
    for k in range(3):
        a = k * TAU / 3 + .5
        u = np.array((1.0, 0, 0))
        w = np.cross(ax, u)
        e = c + ax * 5.6 + (u * math.cos(a) + w * math.sin(a)) * 12.6
        m.bar(tuple(e), tuple(f), .6, "steel")
    m.ball(*f, 2, "lamp_red")
    return m.done()


KEYS = ("kepler", "ember", "glacier", "aurora", "eidolon", "concord_prime", "free_port", "highbank", "clan_hold", "anvil", "cinder", "ironwake", "foundry",
        "vharr_hive", "keth", "silith", "broodfall", "vharr_gate", "haven", "crossroads", "outlaw_port", "narrows", "abandoned_works", "pale_reach", "farwatch")
MODELS = {}
for _k in KEYS:
    MODELS["vx_keep_" + _k] = globals()[_k]
    if _k + "_m" in globals():
        MODELS["vx_keep_" + _k + "_m"] = globals()[_k + "_m"]


def main():
    args = sys.argv[1:]
    names = [a for a in args if not a.startswith("--")] or list(MODELS)
    fast = "--fast" in args
    for n in names:
        m = MODELS[n]()
        man = m.export(n, blend=not fast, preview=not fast)
        print(n, "%dx%dx%d" % (m.sx, m.sy, m.sz), "sheet", man["w"] * (m.sz + 1))


if __name__ == "__main__":
    main()
