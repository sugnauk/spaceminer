"""What the people of your crew bring aboard: a footlocker with the
one thing they would save from a fire on top of it (onfoot/crew_gen.gd SPECIAL).
It stands by their bunk.

    python3 art/voxel/pipeline/crew_things.py [names...] [--fast]

vx_mate_<key> (cards: the game they play at the table), and vx_ct_<key> for what you carry in their stories. Built like keepsakes.py: a tile is 48 cells wide, three cells to
a game voxel, x = east, +y = north, z = up; the camera sees tops and SOUTH faces.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

from finer import noise3  # noqa: E402
from keepsakes import Piece, at  # noqa: E402

TAU = math.tau
TOP = 17                    # the lid: things stand on it


def locker(m, body, lid, trim, lock="brass"):
    """A travelling chest: a lid with a lip, two straps, corners and a catch."""
    m.slabr(-21, -11, 21, 11, 1, 13, 2, body)
    m.slabr(-22, -12, 22, 12, 13, TOP, 2.4, lid)
    m.slabr(-21.4, -11.4, 21.4, 11.4, 12, 13, 2, "soot")
    for s in (-1, 1):
        m.box(s * 13 - 1.5, -12.4, 1, s * 13 + 1.5, 11, 13, trim)
        m.box(s * 13 - 1.5, -12.6, 13, s * 13 + 1.5, 12, TOP + .1, trim)
        m.box(min(s * 18, s * 22), -12, 0, max(s * 18, s * 22), -8, 4, lock)
        m.box(min(s * 18, s * 22), 8, 0, max(s * 18, s * 22), 12, 4, lock)
    m.box(-3, -13, 9, 3, -11, 15, lock)
    m.box(-1, -13.4, 11, 1, -12, 13, "soot")


def book(m, x, y, z, w, d, h, cover, turn=0.0):
    c, s = math.cos(turn), math.sin(turn)
    u, v = (m.X - x) * c + (m.Y - y) * s, -(m.X - x) * s + (m.Y - y) * c
    on = (np.abs(u) < w) & (np.abs(v) < d) & (m.Z >= z) & (m.Z < z + h)
    m.fill(on, cover)
    m.fill(on & (m.Z >= z + 1) & (m.Z < z + h - 1) & (u > -w + 1.2), "ivory")
    return m


def marlow():
    """His pot, never quite empty, and the book with the page torn out."""
    m = Piece()
    locker(m, "wood_warm2", "wood_warm", "brass")
    x, y = -6, 1
    m.disc(x, y, 9, TOP, TOP + 2, "soot")
    m.disc(x, y, 9.6, TOP + 2, TOP + 15, "copper", r2=10.4)
    m.disc(x, y, 11, TOP + 14, TOP + 16, "brass", 8.6)
    m.disc(x, y, 8.7, TOP + 11, TOP + 16, 0)
    m.disc(x, y, 8.7, TOP + 11, TOP + 13, "ochre")
    n = noise3(m.g.shape, 3, 5)
    stew = (np.hypot(m.X - x, m.Y - y) < 8.4) & (m.Z >= TOP + 12) & (m.Z < TOP + 13)
    m.fill(stew & (n > .62), "orange2", only_solid=True)
    m.fill(stew & (n < .3), "leaf3", only_solid=True)
    for s in (-1, 1):
        m.path([(x + s * 10, y, TOP + 12), (x + s * 13.5, y, TOP + 11), (x + s * 13.5, y, TOP + 8), (x + s * 10, y, TOP + 7)], 1, "brass")
    m.ball(x - 7, y - 7.6, TOP + 6, 2.2, "rusty")                       # a dent, patched
    m.bar((x + 3, y + 2, TOP + 12), (x + 11, y + 4, TOP + 27), 1, "steel")
    book(m, 14, -3, TOP, 5, 6.5, 4, "red2", .25)
    m.bar((13, -3, TOP + 4), (16, -9, TOP + 4), .6, "corv_gold")
    return m.done((-6, -8))


def sparrow():
    """The Little Auk, the freighter she flew at eleven, whittled by her mother."""
    m = Piece()
    locker(m, "helix_white2", "helix_white", "orange")
    m.disc(0, 0, 7, TOP, TOP + 2, "wood_warm2")
    m.bar((0, 0, TOP), (0, 0, TOP + 12), 1, "brass")
    z = TOP + 17
    m.slabr(-15, -5, 11, 5, z - 4, z + 3, 2.5, "opt_yellow")
    m.slabr(-13, -5.4, -7, 5.4, z - 3, z + 5, 1, "orange")               # its boxes
    m.slabr(-6, -5.4, 0, 5.4, z - 3, z + 5, 1, "teal")
    m.slabr(1, -5.4, 7, 5.4, z - 3, z + 5, 1, "war_red")
    m.ellipsoid((12, 0, z), (7, 4.6, 4.4), "helix_white")
    m.slabr(11, -3, 16, 3, z + 2, z + 5, 1, "glass")
    for s in (-1, 1):
        m.bar((-18, s * 4, z), (-12, s * 4, z), 2.6, "gunmetal")
        m.ball(-18.4, s * 4, z, 1.8, "engine")
    m.box(4, -12, TOP, 14, -9, TOP + 1, "ivory")                          # a drawing, signed
    m.box(6, -11.4, TOP + 1, 11, -10.6, TOP + 1.6, "blue")
    return m.done((-18, -4))


def bartholomew():
    """Forty name tags on hooks, and one lamp that is still on."""
    m = Piece()
    locker(m, "teal2", "helix_white2", "steel")
    m.slabr(-19, 4, 19, 8, TOP, TOP + 35, 1.5, "wood_warm")
    m.slabr(-17.6, 3, 17.6, 5, TOP + 2, TOP + 33, 1, "ivory2")
    for r in range(5):
        for k in range(8):
            x, z = round(-14.7 + k * 4.2), TOP + 5 + r * 6
            m.box(x - 1, 1.6, z - 1.3, x + 1, 3.4, z + 1.3, "lamp_green" if (r, k) == (2, 5) else ("gunmetal" if (r * 5 + k * 3) % 7 else "brass"))
    m.slabr(-17, -10, -3, 1, TOP, TOP + 4, 2, "fabric_sage")              # a folded blanket
    m.slabr(-17, -10, -3, 1, TOP + 4, TOP + 6, 2, "fabric_oat")
    for k, c in ((6, "helix_cyan"), (11, "teal"), (15.5, "oru_lilac")):
        m.disc(k, -5, 2.1, TOP, TOP + 7, c)
        m.disc(k, -5, 1.3, TOP + 7, TOP + 9, "helix_white")
    return m.done((6, -4))


def hexley():
    """Good books, cold coffee, and a certificate turned to the wall."""
    m = Piece()
    locker(m, "corv_navy", "corv_navy2", "steel")
    z = TOP
    for c, h, w, t in (("red2", 5, 9, .05), ("atlas_green2", 4, 8.4, -.12), ("corv_gold2", 4, 8, .16), ("blue2", 5, 7, -.05)):
        book(m, -9, 1, z, w, 6.4, h, c, t)
        z += h
    m.wheel(-12, z + 1.6, 1.8, 2.8, -2, -1, "gunmetal")                   # his glasses, on top
    m.wheel(-6, z + 1.6, 1.8, 2.8, -2, -1, "gunmetal")
    m.box(-10, -2, z + 1.4, -8, -1, z + 2.4, "gunmetal")
    m.slabr(5, 6, 19, 9, TOP, TOP + 17, .5, "wood_warm")                   # its back to you
    m.box(6.5, 5.4, TOP + 2, 17.5, 6.4, TOP + 15.5, "ter_soil")
    m.bar((7, 5, TOP + 12), (17, 5, TOP + 12), .5, "brass")
    m.disc(10, -5, 3.4, TOP, TOP + 7, "white")
    m.disc(10, -5, 2.5, TOP + 3, TOP + 7, 0)
    m.disc(10, -5, 2.5, TOP + 3, TOP + 5, "bark2")
    m.wheel(14.4, TOP + 3.5, 1.2, 2.2, -5.6, -4.4, "white")
    return m.done((8, -8))


def ginger():
    """Forty centimetres of dock rail, bent by hand, and the coin from the bet."""
    m = Piece()
    locker(m, "rusty", "opt_iron", "hazard")
    m.slabr(-19, -3, 19, 5, TOP, TOP + 3, 1, "wood_warm2")
    m.path([(-15, 1, TOP + 3), (-15, 1, TOP + 14), (-8, 1, TOP + 17), (-1, 1, TOP + 10), (6, 1, TOP + 18), (14, 1, TOP + 13), (14, 1, TOP + 3)], 2, "hazard")
    m.fill((np.abs(m.Y - 1) < 3) & (m.Z > TOP + 3) & ((m.X + m.Z) % 9 < 3) & (m.Z < TOP + 22), "hazard_k", only_solid=True)
    for x, z in ((-11, 15.4), (2, 13.4), (10, 16)):
        m.ball(x, -1.2, TOP + z, 1.3, "soot")
    for k, h in enumerate((9, 6, 10)):                                     # spent shells
        m.disc(-14 + k * 5, -7.5, 1.8, TOP, TOP + h, "brass")
        m.disc(-14 + k * 5, -7.5, 1.1, TOP + h - 1, TOP + h, "soot")
    m.disc(12, -7.5, 4, TOP, TOP + 1.4, "gold")
    m.disc(12, -7.5, 2.4, TOP + 1.4, TOP + 2, "gold2")
    return m.done((12, -8))


def solenne():
    """A listening horn of brass and glass, and three bells tuned to it."""
    m = Piece()
    locker(m, "oru_plum2", "oru_plum", "oru_glow2")
    m.disc(-3, 2, 7, TOP, TOP + 2, "oru_indigo")
    m.path([(-3, 2, TOP + 2), (-3, 2, TOP + 9), (-7, 2, TOP + 14), (-5, 1, TOP + 21), (2, -1, TOP + 23)], 1.3, "brass", 2)
    a, b = np.array((2., -1, TOP + 23)), np.array((15., -7, TOP + 27))
    v = b - a
    t = ((m.X - a[0]) * v[0] + (m.Y - a[1]) * v[1] + (m.Z - a[2]) * v[2]) / float(v @ v)
    d = np.sqrt((m.X - a[0] - t * v[0]) ** 2 + (m.Y - a[1] - t * v[1]) ** 2 + (m.Z - a[2] - t * v[2]) ** 2)
    rr = 2 + 8.4 * np.clip(t, 0, 1) ** 1.8
    m.fill((t >= 0) & (t <= 1) & (d <= rr), "corv_gold")
    m.fill((t >= .35) & (t <= 1.01) & (d <= rr - 1.3), 0)
    m.fill((t >= .3) & (t <= .5) & (d <= rr - 1), "oru_glow")
    m.fill((t >= .9) & (t <= 1) & (d <= rr) & (d > rr - 1.4), "oru_glow2")
    for k, (r, c) in enumerate(((3.4, "oru_lilac"), (2.8, "oru_orchid"), (2.2, "oru_pale"))):
        x = -17 + k * 7
        m.disc(x, -7, r, TOP, TOP + r * 1.7, c, r2=r * .45)
        m.ball(x, -7, TOP + r * 1.9, .9, "oru_glow")
    return m.done((8, -8))


def fennel():
    """The medicine shelf: everything on it is alive."""
    m = Piece()
    locker(m, "atlas_green2", "wood_warm", "st_moss3")
    m.slabr(-20, -7, 20, 7, TOP, TOP + 2, 1, "wood_warm2")
    pots = ((-14, 0, 5, 7, "rust"), (-2, 1, 5.6, 9, "ivory2"), (11, -1, 5, 6, "teal2"))
    for x, y, r, h, c in pots:
        m.disc(x, y, r - 1.2, TOP + 2, TOP + 2 + h, c, r2=r)
        m.disc(x, y, r + .7, TOP + h, TOP + 2 + h, c, r - 1)
        m.disc(x, y, r - .7, TOP + h, TOP + 1 + h, "ter_soil")
    for k in range(9):                                                      # a mop of feathery leaves
        a, z = k * TAU / 9, TOP + 9
        m.path([(-14, 0, z), (-14 + 3.4 * math.cos(a), 3.4 * math.sin(a), z + 9), (-14 + 7 * math.cos(a), 7 * math.sin(a), z + 8 + k % 3)], 1.1, "leaf3" if k % 2 else "ter_tip", .7)
    for k in range(5):                                                      # tall, with blue lights
        a, h = k * TAU / 5 + .3, 14 + (k * 5) % 9
        p = (-2 + 4 * math.cos(a), 1 + 3 * math.sin(a), TOP + 11 + h)
        m.path([(-2, 1, TOP + 10), (-2 + 1.4 * math.cos(a), 1 + math.sin(a), TOP + 10 + h * .6), p], .9, "leaf1")
        m.ball(*p, 2.1, "neon_cyan")
        m.ball(-2 + 2.8 * math.cos(a), 1 + 2 * math.sin(a), TOP + 9 + h * .5, 1.5, "leaf3")
    m.ball(11, -1, TOP + 11, 5, "leaf2")
    for k in range(14):
        a = k * 2.4
        m.ball(11 + 4.6 * math.cos(a), -1 + 4.4 * math.sin(a), TOP + 9 + k % 6, 1, "ter_flower" if k % 3 else "oru_orchid")
    return m.done((-2, -8))


def tock():
    """A works clock with its front off. It runs backwards."""
    m = Piece()
    locker(m, "opt_yellow2", "opt_yellow", "gunmetal")
    z = TOP + 17
    m.slabr(-8, -4, 8, 6, TOP, TOP + 3, 1, "gunmetal")
    m.wheel(0, z, 0, 14.6, -2, 6, "gunmetal2")
    m.wheel(0, z, 12.6, 15.4, -4, 5, "brass")
    m.wheel(0, z, 0, 12.6, -2.6, -1.6, "ivory")
    for k in range(12):
        a = k * TAU / 12
        x, zz = 10.4 * math.cos(a), z + 10.4 * math.sin(a)
        m.box(x - .9, -3.4, zz - .9, x + .9, -2, zz + .9, "war_red" if k == 3 else "soot")
    q = np.hypot(m.X + 3, m.Z - z + 4)                                      # the works showing through
    m.fill((q < 6.6) & (m.Y < -1) & (m.Y > -3.4), "gunmetal2")
    cog = np.arctan2(m.Z - z + 4, m.X + 3)
    m.fill((q < 4.4 + (np.cos(cog * 8) > 0) * 1.4) & (q > 1.4) & (m.Y < -2) & (m.Y > -4), "corv_gold")
    m.bar((0, -4, z), (0, -4, z + 9), .8, "soot")
    m.bar((0, -4, z), (6, -4, z + 4), 1, "soot")
    m.ball(0, -4, z, 1.6, "war_red")
    for x, r in ((15, 3.6), (18, 2.2)):
        q = np.hypot(m.X - x, m.Y + 7)
        m.fill((q < r + (np.cos(np.arctan2(m.Y + 7, m.X - x) * 7) > 0)) & (q > 1) & (m.Z >= TOP) & (m.Z < TOP + 1.6), "brass")
    m.bar((-19, -8, TOP + 1), (-11, -9, TOP + 1), .9, "steel")
    m.bar((-11, -9, TOP + 1), (-8, -9.4, TOP + 1), 1.5, "war_red")
    return m.done((0, -8))


def velvet():
    """The moon she sold three times: a flag for each."""
    m = Piece()
    locker(m, "oru_plum3", "umbra_black", "corv_gold", "corv_gold")
    m.disc(0, 0, 8, TOP, TOP + 2, "corv_gold2")
    m.bar((0, 0, TOP), (0, 0, TOP + 7), 1.4, "corv_gold")
    c = (0, 0, TOP + 18)
    r = np.sqrt(m.X ** 2 + m.Y ** 2 + (m.Z - c[2]) ** 2)
    n = noise3(m.g.shape, 6, 21)
    m.fill(r < 12, "ter_rego3")
    m.fill((r < 12) & (n > .58), "ter_rego2")
    for a, e, s in ((4.3, .1, 3.4), (5.2, .5, 2.6), (4.9, -.4, 2.2), (3.7, .55, 2), (5.8, 0, 2.4)):
        p = np.array((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))) * 12 + c
        d = np.sqrt((m.X - p[0]) ** 2 + (m.Y - p[1]) ** 2 + (m.Z - p[2]) ** 2)
        m.fill((d < s) & (r > 10.6), 0)
        m.fill((d >= s) & (d < s + 1) & (r < 12), "ter_dust", only_solid=True)
    m.path([(0, 0, TOP + 5), (-13, 3, TOP + 9), (-14.5, 3, TOP + 20), (-9, 2, TOP + 30), (0, 0, TOP + 31.5)], .9, "corv_gold")
    for x, y, h, c2 in ((-7, -3, 9, "war_red"), (0, 1, 13, "corv_gold"), (6, -4, 8, "teal")):
        z0 = c[2] + math.sqrt(max(0., 144 - x * x - y * y)) - 1
        m.bar((x, y, z0), (x, y, z0 + h + 1), 1.1, "helix_white")
        m.box(x + 1, y - .6, z0 + h - 5, x + 6, y + .6, z0 + h, c2)
    m.box(12, -10, TOP, 19, -4, TOP + 1, "ivory")
    m.disc(17, -6, 1.3, TOP + 1, TOP + 2, "war_red")
    return m.done((0, -9))


def gus(chest=True):
    """Fern. She has a scarf."""
    m = Piece()
    if chest:
        locker(m, "atlas_green", "fabric_oat", "wood_warm2")
    TOP = 17 if chest else 0
    m.disc(0, 0, 7, TOP, TOP + 11, "rust", r2=9)
    m.disc(0, 0, 10, TOP + 9, TOP + 12, "rust", 7.6)
    m.disc(0, 0, 8.4, TOP + 9, TOP + 11, "ter_soil")
    m.disc(0, 0, 9.7, TOP + 4, TOP + 7.4, "war_red", 7.4)                   # the scarf
    m.fill((np.abs(m.Q - 9) < 1.6) & (m.Z >= TOP + 4) & (m.Z < TOP + 7.4) & (np.cos(m.A * 9) > .3), "ivory", only_solid=True)
    if chest:
        m.box(3, -11, TOP, 6, -8.6, TOP + 5, "war_red")
        m.box(3, -11, TOP, 6, -8.6, TOP + 1.4, "ivory")
    for k in range(13):                                                     # fronds, curling at the tip
        a = k * TAU / 13 + .2
        far, up = 12 + (k * 5) % 7, 15 + (k * 7) % 9
        pts = [(0, 0, TOP + 10), at(a, far * .35, TOP + 11 + up * .75), at(a, far * .8, TOP + 11 + up), at(a, far * 1.15, TOP + 8 + up * .72)]
        m.path(pts, 1.1, "leaf1" if k % 3 else "leaf2", .7)
        for i in range(1, 9):
            u = .25 + i * .085
            j = min(2, int(u * 3))
            f = u * 3 - j
            p = [pts[j][q] * (1 - f) + pts[j + 1][q] * f for q in range(3)]
            w = 4.2 * math.sin(math.pi * min(1, u * .95)) + .6
            for s in (-1, 1):
                m.bar(p, (p[0] - s * math.sin(a) * w, p[1] + s * math.cos(a) * w, p[2] - 1), .8, "leaf3" if (k + i) % 2 else "leaf1", .5)
    return m.done((0, -10 if chest else 0))


def nightshift():
    """A black case nobody may open, and a paper bird on it."""
    m = Piece()
    locker(m, "umbra_black", "gunmetal2", "umbra_black2", "gunmetal")
    m.slabr(-15, -4, 11, 7, TOP, TOP + 9, 1.6, "umbra_black2")
    m.slabr(-15.4, -4.4, 11.4, 7.4, TOP + 5, TOP + 6, 1.6, "gunmetal")
    for x in (-10, 6):
        m.box(x - 1.6, -5.4, TOP + 3.4, x + 1.6, -3.6, TOP + 7.4, "steel2")
    m.box(-3.4, -5.4, TOP + 3.4, -.6, -3.6, TOP + 6.4, "umbra_seam")
    z = TOP + 9
    m.path([(-6, 1, z + 1.4), (-1, 1, z + 3.4), (3, 1, z + 8)], 1.2, "helix_white", .8)       # the bird
    m.bar((3, 1, z + 8), (6, 0, z + 6.6), .8, "war_red", .5)
    for s in (-1, 1):
        t = (m.X + 6) / 9.0
        on = (t > 0) & (t < 1) & (s * (m.Y - 1) > 0) & (s * (m.Y - 1) < 9 * t * (1.7 - t)) & (np.abs(m.Z - z - 3 - s * (m.Y - 1) * .9) < .9)
        m.fill(on, "helix_white" if s < 0 else "helix_white2")
    m.bar((-6, 1, z + 1.4), (-9, 1, z + 5), .8, "helix_white2", .4)
    m.disc(16, -6, 2.6, TOP, TOP + 1.4, "steel")                             # a badge, face down
    return m.done((-2, -8))


# --------------------------------------------------- everyone else, by trade

def pilot():
    """The stick out of the first ship they flew, on a stand, and their old goggles."""
    m = Piece()
    locker(m, "corv_navy2", "helix_white2", "orange")
    m.slabr(-13, -4, 1, 8, TOP, TOP + 3, 1, "wood_warm2")
    m.disc(-6, 2, 5, TOP + 3, TOP + 6, "gunmetal", r2=3)
    m.disc(-6, 2, 3.4, TOP + 5, TOP + 8, "soot", r2=2.4)
    m.path([(-6, 2, TOP + 7), (-6, 2.6, TOP + 14), (-5, 1.6, TOP + 21), (-5, .6, TOP + 25)], 1.9, "gunmetal2", 2.7)
    m.slabr(-8.4, -2.4, -1.6, 3.6, TOP + 24, TOP + 29, 1.6, "soot")
    m.disc(-6.6, 0, 1.1, TOP + 29, TOP + 30.4, "war_red")
    m.disc(-3.4, 0, 1.1, TOP + 29, TOP + 30.4, "hazard")
    m.box(-6.4, -3.4, TOP + 17, -4, -1, TOP + 21, "war_red")                 # the trigger
    m.box(-9, -4.6, TOP + 1, -3, -3.8, TOP + 2.4, "brass")
    for x in (8, 15):                                                       # goggles on the lid
        m.wheel(x, TOP + 3.6, 2.2, 3.6, -8, -4.6, "brass")
        m.wheel(x, TOP + 3.6, 0, 2.3, -7.2, -6, "helix_cyan")
    m.box(11, -7.4, TOP + 3, 12, -5.4, TOP + 4.4, "brass")
    m.path([(4.6, -5, TOP + 3), (5, 1, TOP + 1.4), (12, 4, TOP + 1.2), (18, 1, TOP + 1.4), (18.4, -5, TOP + 3)], 1.1, "bark2")
    return m.done((8, -10))


def gunner():
    """A target with one hole in it, seven shots deep, and the shells beside it."""
    m = Piece()
    locker(m, "opt_iron", "gunmetal2", "war_red")
    m.slabr(-17, 4, 7, 7, TOP, TOP + 27, 1, "wood_warm2")
    m.slabr(-16, 3, 6, 5, TOP + 2, TOP + 26, .6, "ivory")
    for r, c in ((9.6, "soot"), (7.6, "ivory"), (5.6, "war_red"), (3.4, "ivory"), (1.9, "soot")):
        m.wheel(-5, TOP + 14, 0, r, 2.2, 3.4, c)
    for x, z in ((8, 5), (-14, 24), (3.6, 24)):
        m.ball(x if x < 6 else 4, 2.4, TOP + z - 1, .8, "brass")
    for k, h in enumerate((11, 11, 11, 7)):
        x = -14 + k * 4.4
        m.disc(x, -7, 1.8, TOP, TOP + h, "brass")
        m.disc(x, -7, 1.8, TOP + h, TOP + h + 4, "copper", r2=.6)
    m.slabr(9, -8, 19, 6, TOP, TOP + 9, 1, "atlas_green2")                  # a tin of oil and rags
    m.slabr(8.6, -8.4, 19.4, 6.4, TOP + 8, TOP + 10, 1, "atlas_green")
    m.box(12, -9, TOP + 3, 16, -8, TOP + 6, "ivory")
    m.path([(11, -1, TOP + 10), (11, -1, TOP + 14), (17, -1, TOP + 14), (17, -1, TOP + 10)], .8, "steel")
    return m.done((-14, -9))


def engineer():
    """An engine they are building for no reason, one spare part at a time."""
    m = Piece()
    locker(m, "hazard", "gunmetal", "gunmetal2", "steel")
    m.slabr(-17, -3, 5, 7, TOP, TOP + 2, 1, "gunmetal2")
    z = TOP + 11
    m.bar((-15, 2, z), (3, 2, z), 6, "steel2")
    for x in (-12, -7, -2):
        q = np.hypot(m.Y - 2, m.Z - z)
        m.fill((np.abs(m.X - x) < 1.2) & (q < 7.6), "copper")
    q = np.hypot(m.Y - 2, m.Z - z)
    m.fill((m.X > 2) & (m.X < 7) & (q < 3 + (m.X - 2) * .9), "gunmetal")
    m.fill((m.X > 5) & (m.X < 7.4) & (q < 4.6), "engine")
    for x in (-13, 1):
        m.box(x - 1, -2, TOP + 2, x + 1, 6, z - 4, "gunmetal")
    m.path([(-10, -2, z + 5), (-9, -4, z + 9), (-4, -3, z + 9), (-3, -1, z + 6)], 1, "war_red")
    m.path([(-13, 0, z + 5), (-12, 1, z + 11), (0, 1, z + 11), (0, 1, z + 5)], 1.1, "brass")
    m.bar((9, -8, TOP + 1.2), (18, -3, TOP + 1.2), 1.2, "steel")             # a spanner
    q = np.hypot(m.X - 18, m.Y + 3)
    m.fill((q < 3.2) & (q > 1.4) & (m.Z >= TOP) & (m.Z < TOP + 2.4), "steel")
    q = np.hypot(m.X - 13, m.Y - 5)
    m.fill((q < 3.6 + (np.cos(np.arctan2(m.Y - 5, m.X - 13) * 9) > 0) * 1.2) & (q > 1.4) & (m.Z >= TOP) & (m.Z < TOP + 2.6), "corv_gold")
    return m.done((6, -8))


def medic():
    """Their first bag, mended twice, and a drawing from somebody small."""
    m = Piece()
    locker(m, "helix_white2", "helix_white", "teal")
    m.slabr(-18, -5, 4, 6, TOP, TOP + 13, 3, "bark2")
    m.slabr(-17, -3.6, 3, 4.6, TOP + 12, TOP + 16, 3, "rusty")
    m.path([(-12, 0, TOP + 15), (-12, 0, TOP + 21), (-2, 0, TOP + 21), (-2, 0, TOP + 15)], 1.1, "soot")
    m.slabr(-12, -6.2, -2, -4.6, TOP + 2, TOP + 12, .6, "ivory")
    m.box(-8.2, -6.8, TOP + 3.4, -5.8, -5.8, TOP + 10.6, "war_red")
    m.box(-10.6, -6.8, TOP + 5.8, -3.4, -5.8, TOP + 8.2, "war_red")
    m.box(-17, -5.8, TOP + 8, -13.4, -4.6, TOP + 11, "blue2")               # a patch
    m.path([(8, -3, TOP + .8), (6, -8, TOP + .8), (11, -10, TOP + .8), (16, -7, TOP + .8), (14, -3, TOP + .8)], .9, "teal")
    m.disc(8, -3, 2.2, TOP, TOP + 1.8, "steel")
    m.slabr(7, 5, 19, 7, TOP, TOP + 15, .4, "wood_warm")                     # the drawing, framed
    m.box(8.4, 4.2, TOP + 1.6, 17.6, 5.4, TOP + 13.4, "ivory")
    m.ball(11, 4.2, TOP + 9.6, 1.5, "ochre")
    m.box(10.4, 3.6, TOP + 3, 11.6, 4.6, TOP + 8, "blue")
    m.ball(15, 4.2, TOP + 7.6, 1.2, "ochre")
    m.box(14.4, 3.6, TOP + 3, 15.6, 4.6, TOP + 6.4, "war_red")
    return m.done((14, -9))


def cook():
    """Knives in a roll nobody else may touch, and eight jars without labels."""
    m = Piece()
    locker(m, "wood_warm", "fabric_oat", "copper")
    m.slabr(-19, -9, 5, 0, TOP, TOP + 1.6, 1, "bark2")
    m.box(-19, -2, TOP + 1.6, 5, -.6, TOP + 2.6, "rusty")
    for k, (w, h) in enumerate(((1.7, 6), (1.3, 5), (1, 4.4), (1.5, 5.6))):
        x = -16 + k * 5.4
        m.box(x - w, -7.6 + (6 - h), TOP + 1.6, x + w, -2, TOP + 2.8, "steel2")
        m.box(x - 1, -2, TOP + 1.6, x + 1, 2.4, TOP + 3.6, "wood_warm2" if k % 2 else "soot")
    m.slabr(-19, 5, 19, 10, TOP, TOP + 2, 1, "wood_warm2")                   # the spice rack
    m.slabr(-19, 5, 19, 10, TOP + 13, TOP + 15, 1, "wood_warm2")
    for s in (-19, 17):
        m.box(s, 5, TOP, s + 2, 10, TOP + 24, "wood_warm2")
    jars = ("war_red", "ochre", "leaf2", "orange2", "bark2", "ter_flower", "hazard", "leaf1")
    for k, c in enumerate(jars):
        x, z = -12.6 + (k % 4) * 8.4, TOP + 2 + (k // 4) * 13
        m.disc(x, 7.2, 2.8, z, z + 6, c)
        m.disc(x, 7.2, 2.8, z + 6, z + 7.4, "helix_white")
        m.disc(x, 7.2, 2.2, z + 7.4, z + 9, "brass")
    m.disc(12.4, -5, 5, TOP, TOP + 3, "ivory", r2=6)
    m.disc(12.4, -5, 4.8, TOP + 2, TOP + 3, "orange2")
    return m.done((-16, -9))


def navigator():
    """The sky they were born under, in brass, and a chart with a hole worn in it."""
    m = Piece()
    locker(m, "oru_indigo", "corv_navy", "corv_gold", "corv_gold")
    x, y, z = -6, 2, TOP + 18
    m.disc(x, y, 6, TOP, TOP + 2, "wood_warm2")
    m.disc(x, y, 2, TOP + 2, TOP + 6, "corv_gold")
    r = np.sqrt((m.X - x) ** 2 + (m.Y - y) ** 2 + (m.Z - z) ** 2)
    ring = (r > 11) & (r < 13)
    m.fill(ring & (np.abs(m.Y - y) < 1.1), "brass")
    m.fill(ring & (np.abs((m.Z - z) - (m.X - x) * .42) < 1.2), "corv_gold")
    m.fill((r > 9) & (r < 10.6) & (np.abs((m.Z - z) * .9 + (m.X - x) * .8) < 1.2), "steel")
    m.bar((x, y, z - 11), (x, y, z + 11), .6, "brass")
    m.ball(x, y, z, 3.4, "ochre")
    m.ball(x + 7, y - 1, z + 3.4, 1.7, "teal")
    m.ball(x - 6.4, y - 1, z - 3, 1.4, "war_red")
    m.ball(x + 2, y - 5.4, z - 1.4, 1.2, "helix_cyan")
    m.bar((8, 6, TOP + 2.4), (19, 2, TOP + 2.4), 2.3, "ivory2")              # charts, rolled
    m.bar((9, 9, TOP + 2.4), (20, 6, TOP + 2.4), 2.1, "fabric_oat")
    m.slabr(5, -10, 19, -1, TOP, TOP + .9, .4, "ivory")
    m.path([(7, -8, TOP + 1), (11, -4, TOP + 1), (17, -6, TOP + 1)], .6, "war_red")
    m.disc(11, -4, 1.1, TOP + .6, TOP + 1.6, "blue")
    return m.done((5, -8))


def trader():
    """Honest scales, a ledger, and the first coin they ever made."""
    m = Piece()
    locker(m, "rust", "wood_warm2", "brass")
    m.disc(-5, 3, 6, TOP, TOP + 2.4, "wood_warm")
    m.bar((-5, 3, TOP + 2), (-5, 3, TOP + 25), 1.2, "brass")
    m.ball(-5, 3, TOP + 26, 1.9, "corv_gold")
    m.bar((-16, 3, TOP + 21), (6, 3, TOP + 24), 1, "brass")
    for x, z in ((-16, 21), (6, 24)):
        for s in (-4, 4):
            m.bar((x, 3, TOP + z), (x + s, 3, TOP + z - 11), .5, "steel")
        m.disc(x, 3, 3.4, TOP + z - 13, TOP + z - 11, "brass", r2=5)
    for k in range(3):
        m.disc(-16 + (k % 2) * .6, 3, 2.4, TOP + 10 + k * 1.5, TOP + 11.3 + k * 1.5, "gold")
    m.ball(6, 3, TOP + 14.6, 2.2, "teal")
    book(m, 12, -5, TOP, 6, 5, 4, "atlas_green2", -.12)
    m.bar((8, -7, TOP + 4.6), (15, -3, TOP + 4.6), .6, "corv_gold")
    m.box(-13, -10, TOP, -3, -5, TOP + 1.4, "soot")                          # the coin, under glass
    m.disc(-8, -7.5, 2.2, TOP + 1.4, TOP + 2.4, "gold2")
    return m.done((-13, -8))


def fern():
    """Fern without her locker: on her own feet, or on your back (vharr_nest.gd)."""
    return gus(False)


def log():
    """The galley log of the Kettledrum: tied with string, a mug ring on it."""
    m = Piece()
    book(m, 0, 0, 0, 8, 10, 6, "wood_warm2", 0)
    m.box(-8, -10, 5, -5.4, 10, 6, "wood_warm")                            # the spine
    r = np.hypot(m.X - 2.4, m.Y + 2.6)
    m.fill((np.abs(r - 3.6) < .7) & (m.Z >= 5) & (m.Z < 6), "ter_soil", only_solid=True)
    m.box(-8.6, -1, 0, 8.6, 0, 6.8, "fabric_oat")
    m.box(-1.4, -10.6, 0, -.4, 10.6, 6.8, "fabric_oat")
    for s in (-1, 1):                                                      # the bow
        m.path([(-1, -.5, 6.4), (-1 + s * 2.6, 1.6, 8), (-1 + s * 3.4, -.8, 7), (-1, -.5, 6.4)], .6, "fabric_oat")
    m.box(3, 10, 1.4, 6, 11.4, 3, "ivory")                                 # loose pages
    return m.done((0, 0))


def cards():
    """A match laid out on their table: the felt, five cards up, a pile and two
    hands' worth of chips (stations/crew_game.gd)."""
    m = Piece()
    m.slabr(-19, -12, 19, 12, 0, 1, 3, "gold")
    m.slabr(-18, -11, 18, 11, 0, 1, 2.4, "corv_navy")
    for i in range(5):
        x = -13 + i * 6
        m.box(x, -3, 1, x + 5, 4, 2, "ivory")
        m.box(x + 1.5, -1, 1.4, x + 3.5, 2, 2, "war_red" if i in (1, 3) else "soot", only_solid=True)
    m.box(-16, 5, 1, -11, 10, 4, "corv_navy2")
    m.box(-15, 6, 3, -12, 9, 4, "gold")
    for x, y, h, c in ((13, 7, 3, "war_red"), (9, 8, 2, "teal"), (-13, -8, 2, "teal"), (-9, -8, 4, "war_red"), (6, -8, 2, "gold")):
        m.disc(x, y, 1.9, 1, 1 + h, c)
    return m.done((0, 0))


KEYS = ("marlow", "sparrow", "bartholomew", "hexley", "ginger", "solenne", "fennel", "tock", "velvet", "gus", "nightshift",
        "pilot", "gunner", "engineer", "medic", "cook", "navigator", "trader", "cards")


LOOSE = ("fern", "log")            # what their stories have you carry: vx_ct_<key>


def main():
    args = sys.argv[1:]
    fast = "--fast" in args
    for k in [a for a in args if not a.startswith("--")] or KEYS + LOOSE:
        m = globals()[k]()
        man = m.export(("vx_ct_" if k in LOOSE else "vx_mate_") + k, blend=not fast, preview=not fast)
        print(k, "%dx%dx%d" % (m.sx, m.sy, m.sz), "sheet", man["w"] * (m.sz + 1))


if __name__ == "__main__":
    main()
