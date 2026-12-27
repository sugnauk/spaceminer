"""Galaxy at Large: aboard the criminal bases (stations/lair_deck.gd), and the
guns on them outside (galaxy/dens.gd). Black iron, rust and soot, lit by what
is cooking.

Run from the repo root, then a Godot import:
    python3 art/voxel/pipeline/lair_decks.py [piece ...]

Out: vx_ld_<piece>, vx_den_gun, vx_den_lab, and the hall kit in soot (<model>_den).
Fine voxels (lair_kit.py), written in world voxels: a floor tile is 16 x 16,
x = east, +y = NORTH, z = up; the camera sees tops and SOUTH faces. A big piece
comes in trimmed parts (finer.export_cut) that the game draws as one.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402

import finer as F  # noqa: E402
import interior as I  # noqa: E402
import lair_kit as L  # noqa: E402
import ship_interior as SI  # noqa: E402
import station_hall as H  # noqa: E402
import walls as W  # noqa: E402
from lair_kit import Model, TAU, band, bottle, chain, crate, disc, done, grid, lamp, letters, plate, rivets, studs, tube, wheel, width  # noqa: E402

M = L.M


def brew(m, x, y, r, z, seed, skins=9, mat="liq_acid"):
    """A round of what they cook, seen from above: a dark rim where it has
    dried on, skins adrift on it and bubbles coming up."""
    rnd = random.Random(seed)
    X, Y = m.xy()
    d, a = np.hypot(X - x, Y - y), np.arctan2(Y - y, X - x)
    pot = d < r
    m.col(pot, z - 1, z, mat)
    edge = r - 1.2 - 0.05 * r * (np.sin(a * 5 + seed) + 0.6 * np.sin(a * 11 + 2 * seed))
    m.col(pot & (d > edge), z - 0.5, z + 0.5, "st_moss2")
    m.col(pot & (np.abs(d - edge) < 0.5), z - 0.5, z, "st_moss3")
    for _ in range(skins):                                     # skins, each with a paler lip
        q, w, s = rnd.uniform(0, r * 0.82), rnd.uniform(0, TAU), rnd.uniform(0.05, 0.13) * r + 0.9
        u, v = X - x - q * math.cos(w), (Y - y - q * math.sin(w)) * 1.3
        b = np.arctan2(v, u)
        e = np.hypot(u, v) - s * (1 + 0.22 * np.sin(b * 3 + q) + 0.12 * np.sin(b * 5 + w))
        c = rnd.choice(["st_moss2", "st_moss", "st_moss2"])
        m.col(pot & (e < 0.6), z - 0.5, z, "st_moss3")
        m.col(pot & (e < 0), z - 0.5, z + 0.5, c)
    for _ in range(int(skins * 1.6)):
        q, w = r * 0.86 * math.sqrt(rnd.random()), rnd.uniform(0, TAU)
        s = rnd.uniform(0.6, 1.5)
        m.ellipsoid((x + q * math.cos(w), y + q * math.sin(w), z), (s, s, s * 0.8), "hb_sap" if rnd.random() < 0.4 else "st_acid")


# ================================================================= the vats


def vat():
    """The big one: a ship's fuel bowl sunk in the deck, brimming."""
    m = Model(132, 132, 14)
    X, Y = m.xy()
    r, a = np.hypot(X, Y), np.arctan2(Y, X)
    part = lambda n, w, at=0.0: np.abs((a * n / TAU + at + 0.5) % 1 - 0.5) * TAU / n * r < w      # n joints, w wide
    wall = (r < 63) & (r > 54)
    m.col(r < 63, 0, 3, "soot")
    m.col(wall, 0, 7, "opt_iron2")
    m.col(wall & (r > 62.4) & part(24, 0.3), 1, 7, "soot")
    m.col((r < 62.4) & (r > 61.6), 6.5, 7.5, "opt_iron")       # the hem of the skirt
    m.col((r < 60) & (r > 55), 7, 8.5, "rust_streak")          # a hoop, in lengths, bolted down
    m.col((r < 59.4) & (r > 55.6), 8.5, 9, "rust2")
    m.col((r < 60) & (r > 55) & part(16, 0.35, 0.5), 8, 9, "soot")
    m.col((r < 57.9) & (r > 57.1) & part(48, 0.5), 9, 9.5, "opt_iron")
    m.col(wall & part(24, 2.0, 0.5), 7, 9, "gunmetal2")        # the straps over it
    m.col(wall & part(24, 1.4, 0.5), 9, 9.5, "opt_iron2")
    for q in (56, 61.4):
        studs(m, 0, 0, q, 9.5, 24, "bare_metal", 0.7, 0.5)
    m.col(r < 54, 3, 14, 0)
    m.col((r < 55) & (r > 53.4), 3, 8, "soot")
    brew(m, 0, 0, 53.4, 4, 8, 26)
    for k in range(8):                                         # drip trays and valves
        w = k * TAU / 8 + 0.2
        x, y = 58 * math.cos(w), 58 * math.sin(w)
        m.block(x - 3.5, y - 3.5, 7, x + 3.5, y + 3.5, 10, "gunmetal2", 1)
        m.block(x - 2.5, y - 2.5, 9.5, x + 2.5, y + 2.5, 10, "soot", 0.5)
        for u in (-2.75, 2.75):
            for v in (-2.75, 2.75):
                m.dot(x + u, y + v, 10, "bare_metal", 0.5)
        m.cylinder((x, y, 9.5), 1, 2, "z", "opt_iron")
        c = "red2" if k % 2 else "ochre2"
        disc(m, x, y, 2.6, 11.5, 12.5, c, 1.7)
        for q in range(3):
            m.bar((x, y, 12), (x + 2 * math.cos(q * TAU / 3 + k), y + 2 * math.sin(q * TAU / 3 + k), 12), 0.4, c)
        u, v = 54.5 * math.cos(w), 54.5 * math.sin(w)
        tube(m, [(x * 0.96, y * 0.96, 10.5), (u, v, 10.5), (u * 0.97, v * 0.97, 7)], "copper", 0.8, "opt_iron")
    return done(m, 3, 0.26, 0.0, soft=False)


def pot(v):
    """A cook's cauldron on burners, tall enough to need steps."""
    m = Model(54, 50, 44)
    X, Y, Z = grid(m)
    h = 24 if v == 0 else 30
    skin = "opt_iron2" if v == 0 else "rust_streak"
    disc(m, 0, 0, 17, 0, 1, "soot")
    for k in range(6):                                         # feet, each with a pad
        w = k * TAU / 6
        x, y = 15 * math.cos(w), 14 * math.sin(w)
        disc(m, x, y, 2.6, 0, 1, "opt_iron2")
        m.bar((x, y, 0), (x * 0.94, y * 0.94, 6), 1.4, "soot")
    disc(m, 0, 0, 10, 1, 2, "opt_iron2", 7)                    # the ring of burners
    disc(m, 0, 0, 9, 1.5, 2.5, "green_glow_dim", 8)
    for k in range(14):
        w = k * TAU / 14
        m.bar((8.5 * math.cos(w), 8.5 * math.sin(w), 2), (9.6 * math.cos(w), 9.6 * math.sin(w), 5), 0.7, "green_glow_dim", 0.3)
    m.cylinder((0, 0, 4), 16, 1.5, "z", skin, 19)              # its belly turns under
    m.cylinder((0, 0, 5.5), 19, h - 5.5, "z", skin)
    a, r = np.arctan2(Y, X), np.hypot(X, Y)
    seam = np.abs((a * 8 / TAU + 0.25) % 1 - 0.5) * TAU / 8 * r < 0.3
    m.fill(seam & (r > 18) & (r < 19.2) & (Z > 5.5) & (Z < h - 2), "soot", only_solid=True)
    for z in (9, h - 8):
        band(m, 0, 0, 19.2, z, z + 2, "gunmetal2", 24)
    disc(m, 0, 0, 20.5, h - 2, h + 0.5, "gunmetal2", 15)
    disc(m, 0, 0, 20, h, h + 1, "opt_iron", 17)
    m.fill((r < 16.5) & (Z > h - 4), 0)
    brew(m, 0, 0, 16.5, h - 3, 5 + v, 7)
    n = np.abs(np.sin(a * 5 + v * 2 + 0.6)) * 9 + np.abs(np.sin(a * 13 + v)) * 4
    lane = np.abs(np.sin(a * 11 + v)) > 0.8                    # boiled over, down the front
    m.fill((r < 21) & (r > 18.6) & (Y < 2) & lane & (Z > h - 3 - n) & (Z < h + 1), "st_moss2")
    m.fill((r < 21) & (r > 18.6) & (Y < 2) & (np.abs(np.sin(a * 11 + v)) > 0.95) & (Z > h - 3 - n) & (Z < h - 1.5), "st_moss3")
    for x in (-24.5, -17.5):                                   # steps
        m.bar((x, -15, 0), (x, -9, h + 3), 0.8, "opt_iron")
        m.bar((x, -9, h + 3), (x + (2 if x < -20 else 1), -5, h + 1), 0.7, "opt_iron")
    for z in range(3, h, 4):
        y = -15 + z * 6 / (h + 3)
        m.box(-24, y - 1, z, -18, y + 1, z + 0.5, "bare_metal")
        m.box(-24, y - 1.5, z, -18, y - 1, z + 1, "opt_iron")
    if v == 0:                                                 # a paddle left in it
        m.bar((4, -4, h - 5), (18, 8, h + 15), 0.9, "bark")
        m.bar((3, -5, h - 6), (6, -2.5, h - 2), 1.8, "bark2")
        plate(m, -4, 5, 11, 19, -19, "gunmetal2")              # the regulator, a dial and a lamp
        m.box(-3, -20.5, 12, 4, -19, 18, "dark")
        m.cylinder((-1, -21.5, 15.5), 1.7, 1.5, "y", "brass")
        m.cylinder((-1, -22, 15.5), 1.2, 1, "y", "ivory2")
        m.bar((-1, -22, 15.5), (-0.4, -22, 16.4), 0.3, "red2")
        m.dot(2.5, -20.5, 16, "lamp_red", 0.8)
        m.box(1.5, -21, 13, 3.5, -20, 14, "opt_iron")
    else:                                                      # a hood and its flue
        for x in (-17, 16):
            m.bar((x, 13, h), (x, 13, h + 10), 0.8, "opt_iron")
            m.dot(x, 13, h + 1, "gunmetal2", 1.3)
        tube(m, [(-17, 13, h + 10), (16, 13, h + 10)], "opt_iron", 0.8)
        tube(m, [(0, 18, h + 9), (0, 20, h + 9), (20, 20, h + 9), (20, 20, 0)], "copper", 1.8, "opt_iron")
        for z in (6, 18, 30):
            disc(m, 20, 20, 2.6, z, z + 1, "opt_iron2")
        m.cylinder((0, 15, h + 5), 5, 4, "z", "copper", 1.8)
        disc(m, 0, 15, 5.4, h + 5, h + 5.5, "opt_iron2", 3.6)
    return done(m, 5 + v, 0.24, 0.18)


def still():
    """Copper bellies, coils and a rack of drip jars."""
    m = Model(62, 34, 50)
    m.box(-29, -8, 0, 29, 12, 3, "soot")
    m.box(-29.5, -8.5, 3, 29.5, 12.5, 4, "gunmetal2")
    m.box(-29.5, -8.5, 3, 29.5, -8, 3.5, "opt_iron")
    rivets(m, (-28, -8.5, 1.7), (28, -8.5, 1.7), 15, "opt_iron", 0.5)
    for x, r, h in ((-18, 9, 22), (4, 7, 17)):
        disc(m, x, 3, r - 1, 4, 5, "opt_iron2", r - 3)
        disc(m, x, 3, r - 2, 4, 5.5, "ember")
        m.cylinder((x, 3, 6), r - 0.5, 1, "z", "rust_streak")
        m.cylinder((x, 3, 7), r, h - 9, "z", "copper")
        m.ellipsoid((x, 3, h - 2), (r, r, 6), "copper")
        disc(m, x, 3, r + 0.5, h - 2.5, h - 1.5, "brass", r - 1)          # where the head is sweated on
        studs(m, x, 3, r + 0.4, h - 2, 18, "copper", 0.5)
        m.cylinder((x, 3, h + 2), r * 0.42, 3, "z", "brass", r * 0.25)
        m.ellipsoid((x, 3, h + 7), (r * 0.42, r * 0.42, 4), "brass")
        disc(m, x, 3, r * 0.46, h + 6.5, h + 7.5, "copper", r * 0.3)
        band(m, x, 3, r + 0.2, 10.5, 12, "opt_iron2", 14)
        for q in np.arange(-2, 2.1, 1):                        # the fire door, its bars lit
            m.box(x + q * 1.2 - 0.25, 3 - r - 1, 6.5, x + q * 1.2 + 0.25, 3 - r + 1, 9, "furnace")
        for z in (5.5, 9):
            m.box(x - 3, 3 - r - 1.5, z, x + 3, 3 - r + 1, z + 0.5, "opt_iron")
        m.cylinder((x + r * 0.4, 3 - r - 0.5, 15), 1.6, 1.5, "y", "brass")     # a dial
        m.cylinder((x + r * 0.4, 3 - r - 1, 15), 1.1, 1, "y", "ivory2")
        m.dot(x + r * 0.4, 3 - r - 1, 15.3, "red2", 0.4)
    tube(m, [(-18, 3, 32), (-12, 3, 40), (2, 3, 38), (4, 3, 27)], "copper", 1.1, "brass")
    tube(m, [(4, 3, 25), (10, 3, 34), (20, 3, 33)], "copper", 1.1, "brass")
    m.cylinder((20, 3, 4), 1, 30, "z", "opt_iron2")
    pts = [(20 + 6 * math.cos(k * 0.31), 3 + 5 * math.sin(k * 0.31), 33.5 - k * 0.2) for k in range(121)]      # the worm
    tube(m, pts, "copper", 0.75)
    tube(m, [pts[-1], (26, -4, 9), (26, -6, 9)], "copper", 0.75)
    for i, x in enumerate(range(-26, 27, 6)):                  # jars catching what drips
        c, t = ["st_acid", "hb_sap", "liq_violet", "st_acid"][i % 4], 4 + i % 3
        m.cylinder((x + 1, -6, 4), 1.8, t, "z", "glass")
        m.cylinder((x + 1, -6, 4), 1.8, t - 1.5, "z", c)
        disc(m, x + 1, -6, 1.5, 4 + t, 4.5 + t, "opt_iron")
    m.box(12, 8, 4, 28, 12, 26, "opt_iron2")
    m.box(11.5, 7.5, 26, 28.5, 12.5, 26.5, "gunmetal2")
    plate(m, 13, 27, 16.5, 24, 8, "gunmetal2")
    for x in range(15, 26, 3):
        m.box(x, 6, 18.5, x + 1.5, 7, 22, "lamp_red_dim")
    return done(m, 9, 0.2, 0.0)


def bench(v):
    """Where it is weighed, cut and bagged."""
    rnd = random.Random(20 + v)
    m = Model(46, 24, 26)
    for x in (-21, 18.5):
        for y in (-7, 5.5):
            m.box(x, y, 0, x + 2.5, y + 2.5, 9, "opt_iron")
            m.box(x - 0.5, y - 0.5, 0, x + 3, y + 3, 1, "soot")
        m.bar((x + 1.2, -5, 2), (x + 1.2, 6, 8), 0.5, "opt_iron2")
    m.box(-22, -8, 9, 22, 9, 10.5, "opt_iron2")
    m.box(-22.5, -8.5, 10.5, 22.5, 9.5, 11, "gunmetal2")
    m.box(-22.5, -9, 10, 22.5, -8.5, 11, "bare_metal")
    m.box(-20, -2, 3, 20, 7.5, 4, "soot")                      # a shelf under, and tins on it
    for q, (x, c) in enumerate(((-15, "rust_streak"), (-9, "olive2"), (6, "opt_iron"), (12, "red_dark"))):
        m.cylinder((x, 1, 4), 2.2, 3.5 + q % 2, "z", c)
        disc(m, x, 1, 2.4, 6 + q % 2, 6.5 + q % 2, "opt_iron")
    if v == 0:                                                 # powder, scales, bricks in cloth
        m.ellipsoid((-12, 0, 11), (6, 4, 3), "vapour")
        m.ellipsoid((-14.5, -2.4, 11), (3, 2, 1.2), "vapour")
        m.bar((-7, -5, 11.4), (-10, -2, 12.5), 0.5, "bare_metal")
        m.dot(-10, -2, 12.5, "bare_metal", 0.9)
        for k in range(8):
            h, c = 13 + (k % 3 == 0) * 2, rnd.choice(["fabric_oat2", "grime", "red_dark"])
            x, y = 1 + (k % 4) * 5, -5 + (k // 4) * 5
            m.block(x + 0.25, y, 11, x + 4.25, y + 3.75, h, c, 0.6)
            t = "bark" if c != "red_dark" else "fabric_oat2"   # tied with string
            m.box(x + 2, y - 0.5, 11, x + 2.5, y + 4, h + 0.5, t)
            m.box(x, y + 1.5, h, x + 4.5, y + 2, h + 0.5, t)
        disc(m, -1, 4, 2.4, 11, 12, "opt_iron2")
        m.bar((-1, 4, 11), (-1, 4, 21), 0.5, "brass")
        m.bar((-6, 4, 19), (4, 4, 20.5), 0.45, "brass")
        m.dot(-1, 4, 21, "corv_gold2", 0.9)
        for x, z in ((-6, 19), (4, 20.5)):
            for s in (-1.4, 1.4):
                m.bar((x, 4, z), (x + s, 4, z - 4.5), 0.3, "opt_iron")
            disc(m, x, 4, 2, z - 5.5, z - 4.5, "brass")
    elif v == 1:                                               # glassware
        for x in range(-19, 19, 5):
            y, c, t = rnd.choice([-5, -1, 3]), rnd.choice(["st_acid", "liq_violet", "hb_sap", "glass", "st_acid"]), rnd.randint(3, 7)
            if t > 5:                                          # a flask, wide at the foot
                m.cylinder((x + 1, y + 1, 11), 2.2, t - 2, "z", c, 0.7)
                m.cylinder((x + 1, y + 1, 9 + t), 0.7, 2, "z", "glass")
                disc(m, x + 1, y + 1, 1, 11 + t, 11.5 + t, "glass")
            else:
                bottle(m, x, y, 11, c, t)
        disc(m, 15, 2, 4.4, 11, 11.5, "opt_iron2")
        m.cylinder((15, 2, 11.5), 4, 7, "z", "glass")
        m.cylinder((15, 2, 11.5), 4, 3.5, "z", "st_acid")
        m.cylinder((15, 2, 18.5), 4, 1.5, "z", "glass", 1)
        tube(m, [(15, 2, 19), (12, 2, 23), (4, 2, 21), (4, 2, 16)], "copper", 0.7, "brass")
        m.bar((8, 5, 11), (8, 5, 23), 0.4, "opt_iron")
    else:                                                      # a press, moss and a cleaver
        m.box(-18, -4, 11, -6, 6, 13, "gunmetal2")
        m.box(-18, -4.5, 12.5, -6, 6, 13, "opt_iron")
        m.box(-17, -3, 21, -7, 5, 23, "opt_iron")
        rivets(m, (-16, -3, 22), (-8, -3, 22), 4)
        for x in (-16.5, -7.5):
            m.cylinder((x, 1, 13), 0.7, 8, "z", "bare_metal")
        m.cylinder((-12, 1, 15), 3, 1, "z", "bare_metal")
        for z in np.arange(16, 24, 1):                         # the screw
            disc(m, -12, 1, 1.4 if z % 2 else 1.1, z, z + 1, "bare_metal")
        m.bar((-17, -1, 24.5), (-7, 3, 24.5), 0.6, "opt_iron")
        m.dot(-17, -1, 24.5, "red2", 1)
        m.dot(-7, 3, 24.5, "red2", 1)
        for k in range(9):
            c = (rnd.uniform(0, 18), rnd.uniform(-5, 5), 12)
            s = rnd.choice(["st_moss", "st_moss2", "st_moss3"])
            m.ellipsoid(c, (3, 2, 1.6), s)
            for q in range(4):
                a = k * 2.4 + q * 1.7
                m.bar(c, (c[0] + 3.2 * math.cos(a), c[1] + 2.4 * math.sin(a), 12.6 + q % 2), 0.45, "st_moss3" if q % 2 else s, 0.3)
        m.box(3, -7.5, 11, 9, -4.5, 11.5, "white2")
        m.box(3, -8, 11, 9, -7.5, 11.5, "bare_metal")
        m.bar((9, -5.2, 11.5), (13, -5, 11.5), 0.6, "bark2")
    return done(m, 22 + v, 0.24, 0.16, soft=False)


def rack(v):
    """A drying line: moss, hides and masks on wire between two posts."""
    rnd = random.Random(40 + v)
    m = Model(74, 14, 44)
    for x in (-35, 33):
        m.block(x - 2, -5, 0, x + 4, 5, 2, "soot", 1)
        m.box(x, -1, 0, x + 2, 1, 40, "opt_iron")
        m.box(x + 0.5, -1.5, 3, x + 1.5, -1, 39, "opt_iron2")
        for s in (-1, 1):
            m.bar((x + 1, s * 4.5, 1), (x + 1, 0, 9), 0.6, "opt_iron2")
        m.box(x - 0.5, -3.5, 40, x + 2.5, 3.5, 41, "opt_iron2")
    for y, z in ((3, 40), (-3, 36)):
        sag = lambda x: z - 3 * (1 - (x / 34.5) ** 2)
        for q in range(-34, 34, 2):
            m.bar((q, y, sag(q)), (q + 2, y, sag(q + 2)), 0.4, "bare_metal")
        x = -31
        while x < 30:
            w, h = rnd.randint(4, 7), rnd.randint(10, 22)
            c = rnd.choice(["st_moss", "st_moss2", "st_moss3", "st_moss", "red_dark"] if v == 0 else ["grime", "bark2", "red_dark", "rust_streak", "st_moss2"])
            top, mid, dim = sag(x + w / 2), x + w / 2, {"st_moss3": "st_moss2", "red_dark": "soot", "st_moss": "st_moss2", "st_moss2": "st_moss3"}.get(c, "soot")
            if v == 0:                                         # bunches: stalks tied up, fronds down
                m.cylinder((mid, y, top - 2.5), 0.8, 3, "z", "bark")
                for q in range(int(w * 2.2)):
                    a = q * 2.399
                    t = math.sqrt((q + 0.5) / (w * 2.2))
                    ln = h * (1 - 0.45 * t) * (0.86 + 0.14 * math.sin(q * 5 + x))
                    e = (mid + w * 0.5 * t * math.cos(a), y + 1.3 * t * math.sin(a), top - ln)
                    m.bar((mid + 0.6 * math.cos(a), y, top - 2), e, 0.8, dim if q % 3 == 0 else c, 0.35)
            else:                                              # hides, pegged by the corners
                for q in range(h * 2):
                    f = q / (h * 2)
                    s = w * 0.5 * (1 - f ** 2 * 0.25 - 0.10 * math.sin(f * 9 + x))
                    if f > 0.9 and q % 2:
                        s *= 0.7
                    yy = y + 0.5 * math.sin(f * 4 + x)
                    zz = top - q * 0.5
                    m.box(mid - s, yy - 0.6, zz - 0.5, mid + s, yy + 0.5, zz, c)
                    m.box(mid - s, yy - 0.6, zz - 0.5, mid - s + 0.5, yy + 0.5, zz, dim)
                    m.box(mid + s - 0.5, yy - 0.6, zz - 0.5, mid + s, yy + 0.5, zz, dim)
                for s in (-1, 1):
                    m.box(mid + s * (w / 2 - 1) - 0.25, y - 1, top - 1, mid + s * (w / 2 - 1) + 0.25, y + 0.5, top + 1, "wood_warm2")
                for q in range(2):                             # a fold down it
                    m.box(mid - 1 + q * 2, y - 1.1, top - h * 0.8, mid - 0.5 + q * 2, y - 0.5, top - 2 - q * 2, dim, only_solid=True)
            x += w + rnd.randint(1, 4)
    return done(m, 42 + v, 0.2, 0.0, soft=False)


# ================================================================= the warnings


def hung():
    """The front half of a ship that crossed them, on chains from a gallows."""
    m = Model(118, 50, 78)
    for x in (-54, 50):
        m.block(x - 2, 8, 0, x + 7, 22, 4, "soot", 1)
        for u in (x - 0.5, x + 5.5):
            for w in (10, 20):
                m.dot(u, w, 4, "opt_iron", 0.9)
        m.box(x, 12, 0, x + 5, 18, 74, "opt_iron2")
        m.box(x + 1, 11.5, 5, x + 4, 12, 70, "soot")           # a channel up its face
        for z in range(8, 70, 9):
            m.box(x, 11.5, z, x + 5, 12, z + 1, "opt_iron")
        a, b = (x + 2, 15, 52), (x + (16 if x < 0 else -11), 15, 71)
        m.bar(a, b, 1.3, "opt_iron")
    m.box(-56, 11, 71, 57, 19, 76, "opt_iron2")
    m.box(-56, 10.5, 71, 57, 11, 72, "opt_iron")
    m.box(-56, 10.5, 75, 57, 11, 76, "opt_iron")
    for x in range(-52, 54, 9):
        m.box(x, 10.5, 71, x + 1, 11, 76, "opt_iron")
        for z in (72.7, 74.4):
            m.dot(x + 2.2, 11, z, "bare_metal", 0.5)
    x, y, z = grid(m)
    t = (x + 40) / 78.0                                        # 0 at the torn end, 1 at the nose
    k = np.clip(1.0 - np.clip(t, 0, 1) ** 2.2, 0, 1) ** 0.6
    zc = 34 - t * 8
    d = np.hypot((y - 2) / (17 * k + 0.1), (z - zc) / (12 * k + 0.1))
    ragged = 0.03 * np.sin(y * 0.9) + 0.025 * np.sin(z * 1.3 + y * 0.4)
    body = (d < 1) & (t > 0.03 + ragged) & (t < 1)
    shell = body & (d > 0.86)
    m.fill(shell, "grime")
    m.fill(shell & (d < 0.92), "soot")                         # the inside of the skin: holes read dark
    m.fill(shell & (np.mod(x, 9) < 0.5), "soot")               # plate joints, along and across
    m.fill(shell & (np.abs(np.mod(z - zc, 6) - 3) < 0.25) & (np.abs(z - zc) > 1), "soot")
    m.fill(shell & (np.abs(z - zc + 2.4) < 2) & (t < 0.5), "red2")          # her stripe, what is left of it
    m.fill(shell & (np.abs(z - zc + 2.4) < 2) & (t < 0.5) & (np.mod(x * 0.7 + z, 11) < 2.5), "grime")
    hole = np.random.default_rng(4).random((13, 9, 9)) < 0.34                # plates gone, ribs left
    ix = np.clip(((x + 45) // 9).astype(int), 0, 12)
    iy = np.clip(((y + 25) // 6).astype(int), 0, 8)
    iz = np.clip(((z - 14) // 5).astype(int), 0, 8)
    u, v, w = np.mod(x, 9), np.mod(y + 25, 6), np.mod(z - 14, 5)
    bite = 0.7 * np.sin(x * 1.1 + z) + 0.7 * np.sin(y * 1.3 + x * 0.4)
    gone = hole[ix, iy, iz] & shell & (np.minimum(np.minimum(u, 9 - u) - 0.6, np.minimum(np.minimum(v, 6 - v), np.minimum(w, 5 - w)) + 1.0) > bite * 0.6)
    m.g[gone] = 0
    rib = (d < 0.95) & (d > 0.78) & (t > 0) & (t < 0.97) & (np.mod(x, 9) < 1.5)
    m.fill(rib, "opt_iron", only_empty=True)
    m.fill(rib & (d < 0.83), "opt_iron2")
    for a in (0.6, 1.9, 3.3, 4.4, 5.4):                        # stringers inside
        pts = [(q, 2 + 14 * (max(0.0, 1 - ((q + 40) / 78) ** 2.2) ** 0.6) * math.cos(a), 34 - (q + 40) / 78 * 8 + 10 * (max(0.0, 1 - ((q + 40) / 78) ** 2.2) ** 0.6) * math.sin(a)) for q in range(-40, 30, 5)]
        tube(m, pts, "opt_iron2", 0.6)
    m.fill((d < 0.3) & (t > 0) & (t < 0.9), "soot")
    m.fill((d < 0.32) & (t > 0) & (t < 0.9) & (np.mod(x, 6) < 0.5), "opt_iron")
    pane = (d > 0.8) & (d < 1.02) & (t > 0.55) & (t < 0.72) & (z > zc + 2) & (np.abs(y - 2) < 7)      # one lamp still on in the cockpit
    m.fill(pane, "window_dim")
    m.fill(pane & ((np.abs(np.mod(y - 2, 4.6) - 2.3) < 0.3) | (np.abs(t - 0.635) < 0.005) | (t < 0.56) | (t > 0.71) | (np.abs(y - 2) > 6.4)), "opt_iron")
    m.fill((d < 1.0) & (d > 0.86) & (t > 0.60) & (t < 0.66) & (np.abs(y - 3 - (z - zc) * 0.3) < 0.8) & (z > zc + 2), "dark")
    rnd = random.Random(3)
    for q in range(9):                                         # cables out of the torn end
        yy, zz = rnd.uniform(-9, 12), rnd.uniform(26, 42)
        out, low, c = 44 + rnd.random() * 6, rnd.uniform(12, 26), rnd.choice(["copper", "soot", "red_dark"])
        pts = [(-36, yy, zz), (-out, yy, zz - 5), (-46, yy + 2, zz - low)]
        pts = [tuple((1 - s) ** 2 * p + 2 * s * (1 - s) * b + s * s * e for p, b, e in zip(*pts)) for s in np.linspace(0, 1, 9)]
        tube(m, pts, c, 0.6)
        m.dot(*pts[-1], "bare_metal", 0.6)
    for a, b in (((-30, 15, 71), (-26, 6, 44)), ((8, 15, 71), (4, 4, 42)), ((30, 15, 71), (22, 3, 34))):
        chain(m, a, b, 1.5)
        disc(m, a[0], 15, 2.4, 70, 71, "opt_iron")
        m.ellipsoid((b[0], b[1], b[2] - 0.5), (2.4, 2.4, 1.5), "opt_iron")
    for q in range(14):                                        # what fell off it
        px, py = rnd.randint(-44, 34), rnd.randint(-20, 8)
        w, dd, h, c = rnd.randint(2, 7), rnd.randint(2, 4), rnd.randint(1, 3), rnd.choice(["grime", "opt_iron", "bare_metal"])
        for i in range(w * 2):                                 # bent plates, not bricks
            zz = h * 0.7 * math.sin(i / (w * 2) * 2.6)
            m.box(px + i * 0.5, py + i * 0.12, zz, px + i * 0.5 + 0.5, py + dd + i * 0.12, zz + 0.5, c)
    return done(m, 61, 0.24, 0.24, soft=False)


def cage():
    """An iron cage off the floor. Nobody in it today."""
    m = Model(26, 24, 60)
    chain(m, (0, 0, 60), (0, 0, 46), 1.3)
    m.dot(0, 0, 45.5, "opt_iron", 1.6)
    disc(m, 0, 0, 10, 8, 9.5, "opt_iron2")
    disc(m, 0, 0, 10.4, 8.5, 9.5, "opt_iron", 9)
    X, Y = m.xy()
    m.col((np.hypot(X, Y) < 9) & (np.mod(X, 3) < 0.5), 9, 9.5, "soot")
    for k in range(16):
        w = k * TAU / 16
        x, y = 9.6 * math.cos(w), 9.6 * math.sin(w)
        m.bar((x, y, 9), (x, y, 36), 0.55, "opt_iron")
        a = [(x * f, y * f, 36 + 9 * (1 - f * f) ** 0.5) for f in (1, 0.9, 0.7, 0.4, 0.1)]
        tube(m, a, "opt_iron", 0.55)
    for z in (20, 32):
        disc(m, 0, 0, 10.4, z, z + 1, "rust_streak", 8.9)
        studs(m, 0, 0, 10.4, z + 0.5, 16, "opt_iron", 0.5)
    m.box(2.5, -11, 19, 6.5, -9.5, 23, "opt_iron2")            # the lock
    m.box(4, -11.5, 20, 5, -11, 21.5, "bare_metal")
    for x, y in ((-3.5, -2), (2.5, 0)):                        # a pair of boots
        m.block(x, y, 9.5, x + 2.5, y + 4.5, 11, "bark2", 0.8)
        m.block(x, y + 2, 11, x + 2.5, y + 4.5, 14, "bark2", 0.8)
        m.box(x, y, 9.5, x + 2.5, y + 4.5, 10, "soot")
        m.box(x + 1, y + 1.5, 11, x + 1.5, y + 2, 13.5, "fabric_oat2")
        m.box(x + 0.5, y + 2.5, 13.5, x + 2, y + 4, 14, 0)
    return done(m, 63, 0.24, 0.0, soft=False)


SHIPS = ("MARIGOLD", "OLD TOM", "PAX", "SECOND WIND", "ILSE", "HALCYON", "DRY LAND", "NO 7", "WREN", "GOOD ODDS", "TANSY", "LARKSPUR", "KEEPER", "MERCY B",
         "BRIGHT DAY", "ANNA K", "TERN", "PLENTY", "SO LONG", "VESPER")


def names():
    """Name plates off ships, screwed to a board."""
    rnd, rd = random.Random(71), random.Random(5)
    m = Model(70, 8, 40)
    m.box(-34, 0, 4, 34, 3, 38, "soot")
    m.box(-34.5, -0.5, 37.5, 34.5, 3, 38.5, "opt_iron2")
    for x in range(-34, 34, 8):                                # planks
        m.box(x, -0.5, 4, x + 7.5, 0, 37.5, "bark2")
    for x in (-32, 30):
        m.box(x, 0, 0, x + 2, 3, 5, "opt_iron")
        m.box(x - 0.5, -1, 0, x + 2.5, 4, 1, "opt_iron2")
    y0, used = 7, 0
    while y0 < 35:
        x = -32 + rnd.randint(0, 3)
        while x < 24:
            w = rnd.randint(9, 19)
            c = rnd.choice(["ivory2", "corv_navy", "olive2", "ochre2", "helix_white2", "red_dark", "gunmetal", "teal2"])
            for q in range(x + 2, min(31, x + w - 2), 2):      # (keeps the board as it was)
                if rnd.random() < 0.8:
                    rnd.randint(0, 1)
            e = min(33, x + w)
            tip = rd.choice((0, 0, 0, 0.5, -0.5))              # a few hang crooked
            ink = "dark" if c in ("ivory2", "helix_white2", "ochre2") else "ivory2"
            m.box(x, -1, y0 + tip, e, -0.5, y0 + 5 + tip, "opt_iron")
            m.box(x + 0.5, -1.5, y0 + 0.5 + tip, e - 0.5, -0.5, y0 + 4.5 + tip, c)
            fits = [s for s in SHIPS[used:] + SHIPS[:used] if width(s) <= e - x - 3]
            if fits:
                s = fits[0]
                used = (SHIPS.index(s) + 1) % len(SHIPS)
                letters(m, (x + e - width(s)) / 2, -1.5, y0 + 1.25 + tip, s, ink, rd, 0.06)
            for q in (x + 0.75, e - 1.25):
                m.box(q, -2, y0 + 2 + tip, q + 0.5, -1.5, y0 + 2.5 + tip, "bare_metal")
            if rd.random() < 0.3:                              # torn off by a corner
                m.box(e - 2, -2, y0 + 3.5 + tip, e, -0.5, y0 + 5 + tip, 0)
            x += w + rnd.randint(1, 3)
        y0 += 7
    return done(m, 71, 0.0, 0.0, soft=False)


# ================================================================= Slake's own room


def table():
    """A butcher's table: ledger, scales, a pistol, a dish she never offers."""
    m = Model(68, 30, 28)
    for x in (-29, 25):
        for y in (-9, 6):
            m.block(x, y, 0, x + 4, y + 4, 12, "bark2", 0.7)
            for z in (2, 9):
                m.box(x - 0.5, y - 0.5, z, x + 4.5, y + 4.5, z + 1, "opt_iron2")
    m.bar((-27, 0, 4), (27, 0, 4), 1, "bark2")
    X, Y, Z = grid(m)
    m.box(-32, -12, 12, 32, 12, 16, "bark2")                   # end grain in blocks, glued up
    row = np.floor((Y + 12) / 4)
    cell = np.floor((X + 32) / 6 + 0.5 * (row % 2))
    top = (Z > 15.4) & (Z < 16) & (np.abs(X) < 32) & (np.abs(Y) < 12)
    m.fill(top & ((cell * 5 + row * 3) % 7 < 3), "bark")
    m.fill(top & ((np.mod(Y + 12, 4) < 0.5) | (np.mod((X + 32) / 6 + 0.5 * (row % 2), 1) < 0.08)), "soot")
    m.box(-32.5, -12.5, 12.5, 32.5, -12, 15, "opt_iron2")
    rivets(m, (-31, -12.5, 13.7), (31, -12.5, 13.7), 17, "bare_metal", 0.5)
    for q in range(16):                                        # knife marks
        a = q * 2.1
        x, y = 14 + 6 * math.cos(a), -2 + 3 * math.sin(a * 1.7)
        m.bar((x, y, 15.9), (x + 2.5 * math.cos(a), y + 1.8 * math.sin(a), 15.9), 0.3, "soot")
    a = np.arctan2(Y + 2, X - 14)
    m.fill(top & (np.hypot(X - 14, (Y + 2) * 1.6) < 6.4 + np.sin(a * 5) + 0.6 * np.sin(a * 9)), "red_dark")
    m.box(-9.5, -8.5, 16, 3.5, 0.5, 16.5, "bark")              # the ledger, open
    for s in (0, 1):
        x0 = -9 if s == 0 else -2.75
        m.box(x0, -8, 16.5, x0 + 5.75, 0, 17.5, "fabric_oat2")
        m.box(x0 + (3.5 if s == 0 else 0), -8, 17.5, x0 + (5.75 if s == 0 else 2.25), 0, 18, "fabric_oat")
        for q in range(6):
            m.box(x0 + 0.5, -7 + q * 1.1, 17, x0 + (3, 2.5, 3.5, 2, 3, 1.5)[(q + s) % 6] + 1, -6.6 + q * 1.1, 17.5, "dark" if q != 3 else "red2")
    m.box(-3.25, -8, 17, -2.75, 0, 18, "dark")
    m.bar((1, 1, 16.7), (5, 3, 16.7), 0.35, "brass")           # and her pen
    m.box(-26, -4, 16, -16, 5, 16.5, "opt_iron")               # money, in blocks
    m.box(-26, -4, 16, -16, -3.5, 18, "opt_iron2")
    for k in range(5):
        x, y, h = -25.5 + (k % 3) * 3.2, -3 + (k // 3) * 4.2, 20 + k % 2
        m.box(x, y, 16.5, x + 2.8, y + 3.6, h, "corv_gold2")
        for z in np.arange(17.5, h, 1):
            m.box(x, y, z, x + 2.8, y + 0.5, z + 0.5, "ca_brass2")
        m.box(x + 1, y - 0.25, 16.5, x + 1.8, y + 3.8, h + 0.5, "ivory2")
    m.box(10, -7, 16.5, 18.5, -6, 18, "war_gun")               # the pistol
    m.box(10, -7, 18, 17, -6, 18.5, "gunmetal")
    m.box(9, -6.8, 17, 10, -6.2, 17.8, "dark")
    m.box(16.5, -6.5, 16, 19, -3.5, 17.5, "bark")
    m.box(15, -6.5, 16, 16.5, -5, 16.5, "gunmetal")
    m.bar((22, 3.5, 21), (24.4, 6.5, 27), 0.8, "bark2")        # cleaver, stood in the wood
    m.box(19, 2.5, 15.5, 25.5, 3.5, 21.5, "white2")
    m.box(19, 2.5, 15.5, 25.5, 3.5, 17, "bare_metal")
    m.box(19.5, 2, 20, 20.5, 4, 21, 0)
    disc(m, 8, 6, 4.5, 16, 17, "brass")
    disc(m, 8, 6, 4.5, 17, 18, "corv_gold2", 3.6)
    disc(m, 8, 6, 3.6, 17, 17.5, "st_acid")
    m.dot(7, 6.6, 17.6, "hb_sap", 0.8)
    m.dot(9.2, 5, 17.6, "hb_sap", 0.6)
    for x in (-12, 29):                                        # stub candles
        disc(m, x + 1, 8, 1.8, 16, 16.5, "opt_iron")
        m.cylinder((x + 1, 8, 16.5), 1.1, 3.5, "z", "ivory2")
        m.box(x + 0.5, 6.5, 16.5, x + 1, 7, 18.5, "ivory2")
        m.bar((x + 1, 8, 20), (x + 1, 8, 22), 0.7, "fire_orange", 0.25)
    return done(m, 80, 0.0, 0.0, soft=False)


def chair():
    """High-backed, made out of hooks."""
    m = Model(28, 24, 48)
    disc(m, 0, 0, 9, 0, 1, "soot")
    disc(m, 0, 0, 8, 1, 2, "opt_iron2")
    studs(m, 0, 0, 7, 2, 10, "opt_iron", 0.5)
    m.block(-7, -7, 2, 7, 7, 8, "bark2", 1)
    m.box(-7.5, -7.5, 6, 7.5, 7, 7, "opt_iron")
    m.block(-6.5, -7, 8, 6.5, 5, 10, "red_dark", 1.5)
    m.block(-7, 4, 10, 7, 7, 34, "red_dark", 1)
    for z in range(14, 33, 5):                                 # buttoned
        for x in ((-4, 0, 4) if z % 2 else (-2, 2)):
            m.dot(x, 4, z, "brass", 0.6)
    for x in (-9, 7):
        m.box(x, 4, 6, x + 2, 8, 37, "opt_iron")
        m.box(x + 0.5, 3.5, 8, x + 1.5, 4, 36, "opt_iron2")
        rivets(m, (x + 1, 3.6, 10), (x + 1, 3.6, 35), 7, "bare_metal", 0.5)
    for x in (-10, 8):
        m.block(x, -6, 13, x + 2, 6, 15, "opt_iron", 0.7)
        m.bar((x + 1, -5, 13), (x + 1, -5, 7), 0.6, "opt_iron")
        tube(m, [(x + 1, -6, 14.5), (x + 1, -7.6, 14), (x + 1, -7.6, 12.6), (x + 1, -6.4, 12)], "opt_iron", 0.6)
    for k in range(-3, 4):                                     # meat hooks fanned over the top
        x, z = k * 2.8, 41 - abs(k)
        tube(m, [(x, 6, 33), (x * 1.5, 6, z)], "bare_metal", 0.6)
        tube(m, [(x * 1.5 + 1.5 * (1 - math.cos(q)), 6, z + 1.8 * math.sin(q)) for q in np.linspace(0, 3.9, 8)], "bare_metal", 0.5)
    return done(m, 81, 0.2, 0.0, soft=False)


# ================================================================= deck furniture


def pad():
    """A patch of the slip burnt black by a lot of quick departures."""
    m = Model(108, 58, 4)
    X, Y = m.xy()
    ins = (np.abs(X) < 52) & (np.abs(Y) < 27) & (np.abs(X) * 0.6 + np.abs(Y) < 48)
    m.col(ins, 0, 1, "soot")
    rnd, rd = random.Random(2), random.Random(9)
    for x in range(-52, 52, 13):
        for y in (-27, -9, 9):
            c = rnd.choice(["opt_iron2", "gunmetal2", "soot", "rust_streak", "opt_iron2"])
            sel = ins & (X >= x + 0.25) & (X < x + 12.75) & (Y >= y + 0.25) & (Y < y + 17.75)
            m.col(sel, 1, 2 if rd.random() < 0.2 else 1.5, c)
            for u in (x + 1.5, x + 11.5):
                for v in (y + 1.5, y + 16.5):
                    if rd.random() < 0.8:
                        m.col(sel & (np.hypot(X - u, Y - v) < 0.7), 1, 2, "opt_iron")
            if rd.random() < 0.3:                              # chequer plate
                m.col(sel & (np.mod(X + Y, 3) < 0.6) & (np.mod(X - Y, 3) < 1.6), 1.5, 2, c)
    a = np.arctan2(Y, X)
    burn = np.hypot(X / 1.9, Y) + 3 * np.sin(a * 7) + 1.2 * np.sin(a * 17 + 1)
    m.col(ins & (burn < 13), 1, 1.5, "ter_scorch")
    m.col(ins & (burn < 8.5), 1, 1.5, "soot")
    for s in (-1, 1):                                          # two hooks for a mark
        u, w = X - s * 34, np.hypot(X - s * 34, Y)
        on = (np.abs(w - 11) < 1.1) & (s * X < 38)
        m.col(ins & on, 1, 2, "red2")
        m.col(ins & on & (np.mod(np.arctan2(Y, u) * 6, 1) < 0.12), 1.5, 2, 0)        # worn through
        for v in (-1, 1):                                      # a barb at each end
            m.col(ins & (np.abs(s * u - 4) + np.abs(Y - v * 10.2) * 0.8 < 2.2), 1, 2, "red2")
    for x, y in ((-49, 0), (49, 0), (-30, -25), (30, -25), (-30, 25), (30, 25)):
        m.block(x - 2, y - 2, 1, x + 2, y + 2, 2.5, "dark", 0.7)
        m.block(x - 1.5, y - 1.5, 2, x + 1.5, y + 1.5, 3, "opt_iron2", 0.7)
        m.dot(x, y, 2.8, "lamp_red", 1)
    return done(m, 4, 0.24, 0.0, soft=False)


def grate():
    """Gantry floor: you see what is under it."""
    m = Model(16, 16, 2)
    X, Y = np.broadcast_arrays(*m.xy())
    m.col(np.mod(X, 2) < 0.6, 0.5, 1.5, "opt_iron2")           # flats on edge, rods across
    m.col(np.mod(Y, 4) < 0.6, 0, 1.5, "opt_iron")
    m.col((np.mod(X, 2) < 0.6) & (np.mod(Y, 4) < 0.6), 1, 1.5, "bare_metal")
    m.col(np.mod(Y + 0.5, 8) < 1, 0, 1.5, "rust_streak")
    m.col((np.mod(X, 16) < 1) | (np.mod(X, 16) > 15), 0, 1.5, "opt_iron2")
    m.soft = False
    return m


def column():
    m = Model(24, 20, 72)
    m.box(-6, -4, 0, 6, 6, 72, "opt_iron2")
    for x in (-6, 4):                                          # flanges, with a web set back between
        m.box(x, -4.5, 5, x + 2, -4, 66, "opt_iron")
    m.box(-4, -4, 5, 4, -3, 66, 0)
    m.box(-4, -3, 5, 4, -2.5, 66, "soot")
    m.box(-2, -4, 5, 2, -3, 66, "gunmetal2")
    for z0, z1 in ((0, 5), (66, 72)):
        m.block(-9, -7, z0, 9, 9, z1, "soot", 1)
        m.block(-9.5, -7.5, z1 - 1 if z0 == 0 else z0, 9.5, 9.5, z1 if z0 == 0 else z0 + 1, "opt_iron2", 1)
        rivets(m, (-7, -7.2, (z0 + z1) / 2), (7, -7.2, (z0 + z1) / 2), 5, "bare_metal", 0.6)
    for z in range(10, 64, 9):
        for x in (-5, 5):
            m.dot(x, -4.5, z, "bare_metal", 0.6)
            m.dot(x, -4.5, z + 2, "bare_metal", 0.6)
        m.box(-4, -3.5, z + 0.5, 4, -3, z + 1.5, "opt_iron")
    m.cylinder((8, 0, 0), 1.2, 72, "z", "copper")
    m.cylinder((-8, 2, 30), 1, 42, "z", "rust_streak")
    m.dot(-8, 2, 30, "opt_iron", 1.5)
    for z in range(14, 66, 16):
        disc(m, 8, 0, 1.8, z, z + 1, "opt_iron2")
        if z > 30:
            disc(m, -8, 2, 1.6, z, z + 1, "opt_iron2")
    lamp(m, 0, -4, 43, 3, 2.5, "lamp_red_dim", "dark")
    tube(m, [(3, -5, 46), (5, -4.6, 50), (7, -1, 52)], "dark", 0.4)
    return done(m, 7, 0.22, 0.2)


def pipes():
    """A wall of pipework with one valve weeping."""
    m = Model(96, 14, 52)
    for i, (z, r, c) in enumerate(((8, 2.6, "opt_iron2"), (17, 2.0, "copper"), (25, 3.0, "rust_streak"), (35, 1.7, "copper"), (43, 2.4, "gunmetal2"))):
        m.cylinder((-48, 3, z), r, 96, "x", c)
        for x in range(-42 + i * 5, 46, 19):                   # flanges, two plates and their bolts
            m.cylinder((x, 3, z), r + 1, 1, "x", "soot")
            m.cylinder((x + 1, 3, z), r + 1, 1, "x", "opt_iron2")
            for k in range(8):
                a = k * TAU / 8 + 0.3
                m.dot(x + 1, 3 + (r + 0.9) * math.cos(a), z + (r + 0.9) * math.sin(a), "bare_metal", 0.5)
        for x in range(-34 + i * 7, 48, 32):                   # brackets back to the wall
            m.box(x, 3, z - r - 1, x + 1, 6, z + r + 1, "opt_iron2")
    for x in (-30, 6, 33):
        tube(m, [(x, 1, 8), (x, -1, 17), (x, 1, 25), (x, 1, 43)], "opt_iron", 1.1, "opt_iron2")
        m.cylinder((x, -4, 21), 0.8, 4, "y", "bare_metal")
        wheel(m, x, -3, 21, 4, "red2", "opt_iron")
    for z in np.arange(1, 16, 0.5):                            # the leak
        m.box(14 + 0.5 * math.sin(z * 1.7), 0, z, 14.75 + 0.5 * math.sin(z * 1.7), 0.75, z + 0.5, "st_acid")
    m.dot(14.3, 0.4, 15.5, "hb_sap", 0.8)
    X, Y = m.xy()
    pool = np.hypot((X - 14.5) / 4.6, (Y + 1.6) / 3) + 0.12 * np.sin(np.arctan2(Y + 1.6, X - 14.5) * 5)
    m.col(pool < 1, 0, 0.5, "liq_acid")
    m.col(np.hypot(X - 14.4, Y - 0.2) < 1.2, 0, 1, "hb_sap")
    lamp(m, -16, 0, 30, 4, 1.5, "lamp_red_dim", "dark")
    m.box(-17, -0.5, 26, -15, 3, 28, "opt_iron2")
    return done(m, 8, 0.24, 0.14, soft=False)


def drums():
    m = Model(46, 34, 30)
    rnd = random.Random(14)
    X, Y = m.xy()

    def drum(x, y, z, h, c, bung):
        m.cylinder((x, y, z), 6, h, "z", c)
        for q in (z + 5, z + 10):                              # rolled hoops
            if q < z + h - 2:
                disc(m, x, y, 6.5, q, q + 1, c, 4)
                disc(m, x, y, 6.2, q + 1, q + 1.5, "soot", 4)
        disc(m, x, y, 6.4, z, z + 1, "opt_iron2", 4)
        disc(m, x, y, 5.5, z + h - 0.5, z + h, 0)
        disc(m, x, y, 6.4, z + h - 1, z + h + 0.5, "opt_iron", 5.4)
        disc(m, x, y, 5.4, z + h - 1, z + h - 0.5, "gunmetal2")
        a = bung * 1.3
        disc(m, x + 3 * math.cos(a), y + 3 * math.sin(a), 1.2, z + h - 0.5, z + h, "bare_metal")
        disc(m, x - 3 * math.cos(a), y - 3 * math.sin(a), 0.8, z + h - 0.5, z + h, "soot")

    for i, (x, y, h) in enumerate(((-14, 7, 16), (-1, 8, 16), (12, 6, 16), (-8, -5, 16), (6, -6, 16))):
        drum(x, y, 0, h, rnd.choice(["olive2", "rust_streak", "opt_iron2", "red_dark"]), i)
    drum(-2, 7, 16, 12, "ochre2", 6)
    m.box(2.5, -13, 5.5, 9.5, -10.5, 11, "opt_iron2")          # a warning, bent round the front one
    m.box(3, -13.5, 6, 9, -10.5, 10.5, "ochre2")
    for k in range(6):
        m.box(6 - 0.25 - k * 0.4, -14, 9.5 - k * 0.5, 6 + 0.25 + k * 0.4, -13.5, 10 - k * 0.5, "dark")
    m.box(5.75, -14.5, 8, 6.25, -14, 9.25, "ochre2")
    a = np.arctan2(Y + 11, X - 17)
    m.col(np.hypot((X - 17) / 4.4, (Y + 11.5) / 3) + 0.14 * np.sin(a * 4) < 1, 0, 0.5, "liq_acid", only_empty=True)
    m.box(11.5, -8, 1, 12.5, -7, 8, "st_acid", only_empty=True)
    return done(m, 15, 0.24, 0.16, soft=False)


def gun():
    """The big turret on the hull outside, barrels to +x (top view, model scale)."""
    m = Model(66, 40, 26)
    disc(m, -8, 0, 17, 0, 5, "soot")
    disc(m, -8, 0, 17.4, 3.5, 5, "opt_iron2", 15)
    studs(m, -8, 0, 16.2, 5, 24, "bare_metal", 0.6)
    disc(m, -8, 0, 15, 5, 7, "gunmetal2")
    m.block(-24, -13, 7, 8, 13, 17, "opt_iron2", 2)
    m.block(-20, -11, 17, 2, 11, 21, "rust_streak", 2)
    X, Y = m.xy()
    lid = (np.abs(X + 9) < 11) & (np.abs(Y) < 11)
    m.col(lid & ((np.abs(X + 13) < 0.3) | (np.abs(np.abs(Y) - 5) < 0.3)), 20.5, 21, "soot")
    for x in (-18, -11, -4, 0):
        for y in (-9, 9):
            m.dot(x, y, 21, "opt_iron", 0.6)
    m.block(8, -10, 8, 13, 10, 16, "opt_iron2", 1)
    m.box(8, -10, 15.5, 13, 10, 16, "opt_iron")
    for y in (-13, 11):                                        # bolted-on armour, not matching
        c = "grime" if y < 0 else "olive2"
        m.block(-20, y, 8, 4, y + 2, 17.5, c, 0.7)
        for x in (-18, -10, -2, 2):
            m.dot(x, y + 1, 17.5, "bare_metal", 0.6)
        m.box(-9, y, 17, -8.5, y + 2, 17.5, "soot")
    for y in (-6, 6):
        m.cylinder((12, y, 12), 2.6, 18, "x", "gunmetal2")
        m.cylinder((15, y, 12), 3.2, 4, "x", "opt_iron")
        for x in (20, 22, 24):                                 # cooling fins
            m.cylinder((x, y, 12), 3, 1, "x", "opt_iron2")
        m.cylinder((27, y, 12), 3.4, 5, "x", "soot")
        for x in (28, 30):
            m.box(x, y - 4, 10.5, x + 1, y + 4, 13.5, "soot")
        m.cylinder((30, y, 12), 1.6, 3, "x", 0)
        m.cylinder((29.5, y, 12), 1.6, 0.5, "x", "dark")
    m.block(-14, -3, 21, -6, 3, 24, "dark", 1)
    m.box(-7, -2, 22, -5.5, 2, 23.5, "lamp_red_dim")
    m.dot(-6, 0, 23.5, "lamp_red", 1.2)
    crate(m, -24, -8, 21, 6, 7, 4, "red_dark", "opt_iron")
    tube(m, [(-18, -5, 23), (-15, -8, 21.5), (-6, -9, 21.5), (4, -8, 17.5), (10, -7, 16)], "dark", 0.8, "opt_iron")     # the belt feed
    return done(m, 90, 0.26, 0.0, soft=False)


def lab():
    """Another crew's lab adrift in a belt: tanks and a stolen hab strapped to
    a raft of scaffold, a red lamp and a leak (top view, model scale)."""
    m = Model(104, 72, 34)
    for x in (-42, -16, 12, 38):
        m.box(x, -30, 1, x + 3, 30, 4, "gunmetal2")
        m.box(x + 1, -30, 3.5, x + 2, 30, 4, "soot")
    for y in (-26, -9, 8, 25):                                 # the raft
        m.box(-44, y, 3, 44, y + 2, 6, "rust_streak")
        m.box(-44, y + 0.5, 5.5, 44, y + 1.5, 6, "opt_iron2")
        for x in (-42, -16, 12, 38):
            m.block(x - 0.5, y - 0.5, 4, x + 3.5, y + 2.5, 6.5, "opt_iron", 0.5)
            m.dot(x + 1.5, y + 1, 6.5, "bare_metal", 0.7)
    m.block(-40, -24, 6, -8, 6, 20, "opt_iron2", 2)            # the hab, one side patched
    m.block(-38, -22, 20, -12, 2, 22, "grime", 1.5)
    X, Y = m.xy()
    roof = (X > -38) & (X < -12) & (Y > -22) & (Y < 2)
    m.col(roof & ((np.abs(np.mod(X + 38, 6.5)) < 0.5) | (np.abs(Y + 10) < 0.3)), 21.5, 22, "soot")
    m.block(-34, -18, 22, -26, -8, 24, "dark", 1)              # a vent
    for y in np.arange(-17, -9, 1.5):
        m.box(-33, y, 23.5, -27, y + 0.75, 24.5, "opt_iron")
    m.block(-18, -20, 22, -12, -12, 24, "olive2", 1)
    m.box(-17, -19, 24, -13, -13, 24.5, "opt_iron2")
    plate_on = (X > -24) & (X < -19) & (Y > -7) & (Y < 0)
    m.col(plate_on, 22, 22.5, "rust_streak")
    for u in (-23.4, -19.6):
        for v in (-6.4, -0.6):
            m.dot(u, v, 22.6, "bare_metal", 0.5)
    for k in range(4):
        m.box(-38.5 + k * 7, 5, 10.5, -33.5 + k * 7, 7, 14.5, "opt_iron")
        m.box(-38 + k * 7, 5, 11, -34 + k * 7, 7.5, 14, "lamp_red" if k == 1 else "dark")
    for x, y, r, mat in ((8, -14, 11, "red_dark"), (31, -16, 9, "olive2"), (22, 14, 12, "opt_iron2")):   # tanks
        disc(m, x, y, r, 6, 19, mat)
        m.cylinder((x, y, 19), r, 2, "z", mat, r - 1.5)
        disc(m, x, y, r - 1.5, 20.5, 22, "soot")
        disc(m, x, y, r - 2, 22, 23, "opt_iron2")
        studs(m, x, y, r - 3, 23, 14, "opt_iron", 0.6)
        disc(m, x, y, r - 5, 23, 24, "helix_cyan" if mat == "olive2" else "gunmetal2")
        disc(m, x, y, r - 5, 23.5, 24.5, "opt_iron", r - 6)
        for z in (9, 15):
            disc(m, x, y, r + 0.5, z, z + 1.5, "opt_iron", r - 1)
        m.box(x - r - 1, y - 0.75, 6, x + r + 1, y + 0.75, 6.5, "ochre2")
    for x in (3, 26):                                          # straps over them
        m.box(x, -27, 6, x + 1, -26, 14, "ochre2")
    tube(m, [(-8, -6, 13), (14, -6, 13)], "bare_metal", 1.8, None)
    tube(m, [(-8, 12, 10), (14, 12, 10)], "gunmetal2", 1.8, None)
    for x in (-4, 2):
        m.cylinder((x, -6, 13), 2.5, 1, "x", "opt_iron")
        m.cylinder((x, 12, 10), 2.5, 1, "x", "opt_iron")
    crate(m, -38, 12, 6, 14, 12, 9, "red_dark", "opt_iron")
    crate(m, -20, 16, 6, 11, 10, 7, "olive2", "opt_iron")
    m.box(42, -2, 6, 45, 1, 28, "gunmetal2")                   # the mast
    for z in range(8, 28, 4):
        m.box(41.5, -2.5, z, 45.5, 1.5, z + 0.5, "opt_iron")
    m.block(41, -3, 28, 46, 2, 29, "soot", 0.7)
    m.ellipsoid((43.5, -0.5, 29.5), (2, 2, 1.8), "lamp_red")
    return done(m, 91, 0.24, 0.0, soft=False)


PIECES = {"vat": vat, "pot_0": lambda: pot(0), "pot_1": lambda: pot(1), "still": still,
          "bench_0": lambda: bench(0), "bench_1": lambda: bench(1), "bench_2": lambda: bench(2),
          "rack_0": lambda: rack(0), "rack_1": lambda: rack(1), "hung": hung, "cage": cage, "names": names,
          "table": table, "chair": chair, "pad": pad, "grate": grate, "column": column, "pipes": pipes, "drums": drums, "gun": gun, "lab": lab}


# The hall kit (interior.py, walls.py), still in whole voxels, gone to rust and soot, nothing on it lit
# but a few red lamps: <model>_den, picked by lair_deck.gd's kit.
SOOT = {"gunmetal2": "opt_iron2", "gunmetal": "opt_iron2", "steel2": "rust_streak", "steel": "gunmetal2", "white": "grime", "white2": "grime",
        "ivory": "grime", "ivory2": "soot", "cyan": "lamp_red_dim", "cyan_dim": "soot", "window": "lamp_red_dim", "window_dim": "soot",
        "lamp_amber": "lamp_red_dim", "ore_grey": "rust_streak", "corv_navy2": "soot", "umbra_black": "soot", "orange": "rust_streak", "orange2": "rust_streak",
        "teal_glow": "lamp_red_dim", "teal_glow_dim": "soot", "hdeck": "grime", "hdeck2": "soot", "hdeck3": "rust_streak"}
# floors, joints darkest: the dark tile is laid the other way round
PLATE = dict(SOOT, floor="grime", floor2="soot", floor3="rust_streak")
DARK = dict(SOOT, floor="dark", floor2="soot", floor3="rust_streak")


def _vs(n, k):
    return [n] + ["%s_v%d" % (n, i) for i in range(2, k + 1)]


KIT = (_vs("vx_int_wall_back", 8) + _vs("vx_int_deck_front", 8) + _vs("vx_int_floor_dark", 7) + _vs("vx_int_floor_walk", 7) +
       ["vx_int_wall_side", "vx_int_wall_front", "vx_int_rail", "vx_int_rail_side", "vx_int_stairs_wide"] + _vs("vx_int_hangar_deck", 6))
for _n in KIT:
    _b = W.MODELS.get(_n) or I.MODELS.get(_n) or H.MODELS.get(_n) or SI.MODELS.get(_n)
    if _b is None:
        continue
    PIECES["%s_den" % _n] = I.recolour(_b, DARK if "floor_dark" in _n else PLATE)


def main():
    L.save(PIECES, lambda n: "vx_den_" + n if n in ("gun", "lab") else n if n.startswith("vx_") else "vx_ld_" + n, sys.argv[1:], ("gun", "lab", "grate"))


if __name__ == "__main__":
    main()
