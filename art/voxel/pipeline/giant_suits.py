"""Armour made from what the giants leave behind (planets/giants/): one set a
beast, built like the stealth suits (stealth.py calls the functions here by
name) and in the beast's own hide, bone and glow (giant_worm.py).

A hunter wearing a trophy, never a costume of the animal: plate first, and
the beast shows in what the plate is made of.

    greatworm  lapped shell with bone lips, a helm that closes in four like
               the worm's jaws, and its teeth stood round the neck as a collar

Room for guns: nothing on the back past 9 from the middle, the right thigh
(l.side < 0) clear.
"""
import math

import numpy as np

from figure import X, Y, Z, put
from stealth import AY, art, belt, mirror

HIDE, HIDE2, RIM, LIT, SKIN, GUM = "gb_hide", "gb_hide2", "gb_rim", "wood_warm2", "gb_skin", "gb_gum"
BONE, GLOW, DIM = "fabric_oat2", "window_dim", "ember"


def tooth(m, pts, r0, r1, root=0.0):
    """A curved tooth through pts, its root still stained."""
    pts = np.asarray(pts, float)
    n = 14
    t = np.linspace(0, len(pts) - 1, n)
    q = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    for i, c in enumerate(q):
        u = i / (n - 1)
        s = (X - c[0]) ** 2 + (Y - c[1]) ** 2 + (Z - c[2]) ** 2 < (r0 + (r1 - r0) * u) ** 2
        put(m, s, SKIN if u < root else BONE)


def streaks(m, s, along, k=1.0, low=False):
    """The hide's long lines, three tones. low: a tone up, for what sits in
    the shade of the shoulders, so the suit reads as one from above."""
    w = np.floor(along * k) % 3
    put(m, s, HIDE if low else HIDE2)
    put(m, s & (w == 1), LIT if low else HIDE)
    put(m, s & (w == 2), HIDE2 if low else RIM)


# -------------------------------------------------------------- greatworm


def pot(m, low=28.0, top=40.0):
    """A close dark helm, shell lapped over the crown from front to back."""
    d = np.clip(Z - 34, 0, 99)
    r = (np.abs(X + 0.4) / 5.8) ** 3 + (AY / 5.7) ** 3 + (d / (top - 34)) ** 2.4
    s = (r < 1) & (Z > low)
    put(m, s, HIDE2)
    put(m, s & (np.abs(AY - 2.5) < 0.6) & (Z > 35), RIM)
    put(m, s & (AY < 1) & (Z > 35), HIDE)
    for x0 in (-4, -1, 2):                                            # three plates, each edge a step darker
        put(m, s & (np.abs(X - x0) < 0.6) & (Z > 34), RIM)
    put(m, s & (X < -2) & (Z < 31), RIM)
    return s


def crest(m, n, z=39.0, h=2.6, x0=2.0, step=2.6):
    for i in range(n):
        x = x0 - i * step
        zz = z - max(-x - 1, 0) * 0.35
        k = 1 - abs(i - 1) * 0.15
        tooth(m, ((x, 0, zz), (x - 1.2, 0, zz + h * 0.7 * k), (x - 3.2, 0, zz + h * k)), 1.2, 0.45)


def helm_a(m, d):
    """The bite: a dark mouth barred with the worm's teeth under burning slits."""
    pot(m)
    out = 6.8 - AY * AY * 0.085
    mask = (X > 1) & (X < out + np.where(Z > 34, 0.9, 0) - np.clip(Z - 36, 0, 9) * 0.7) & (AY < 5.8) & (Z > 27.6) & (Z < 39.4)
    put(m, mask, HIDE2)
    put(m, mask & (Z > 34) & (np.abs(AY - 2.5) < 0.6), RIM)
    put(m, mask & (Z > 34) & (AY < 1), HIDE)
    art(m, "front", 38, mirror(("......", ".a....", ".eaa..", "..eeea", "....ee", "......")), {"a": "neon_amber", "e": GLOW})
    art(m, "front", 38, mirror((".R....", "..RR..", "....RR")), {"R": RIM})
    top = 33.6 + np.clip(AY - 2, 0, 9) * 0.35
    low = 29.4 + np.clip(AY - 2, 0, 9) * 0.6
    hole = mask & (Z < top) & (Z > low) & (AY < 4.9)
    put(m, hole & (X > out - 3), 0)
    put(m, hole & (X <= out - 2), "st_ink2")
    put(m, mask & (X > 3) & (np.abs(Z - top - 0.5) < 0.5) & (AY < 4.9), GUM)
    put(m, mask & (X > 3) & (Z < low) & (Z > low - 1) & (AY < 4.9), GUM)
    for sg in (1, -1):
        for y, l, r in ((0.5, 1.6, 0.7), (2.5, 3.2, 0.8), (4.5, 2.4, 0.8)):
            x = 6.3 - y * y * 0.085
            z = 34 + max(y - 2, 0) * 0.35
            tooth(m, ((x, y * sg, z), (x, y * sg, z - l)), r, 0.5)
        for y, l in ((1.5, 1.8), (3.5, 2.0)):
            x = 6.1 - y * y * 0.085
            tooth(m, ((x, y * sg, 29.4 + max(y - 2, 0) * 0.6), (x, y * sg, 29.4 + l)), 0.75, 0.5)
    crest(m, 3)


def helm_b(m, d):
    """The closed beak: four long blades run forward to a point, light in the gaps."""
    pot(m)
    reach = 9.6 - AY * 1.05
    top = 39.2 - np.clip(X, 0, 9) * 0.52
    low = 28.0 + np.clip(X - 3, 0, 9) * 0.42
    s = (X > 0) & (X < reach) & (AY < 6) & (Z > low) & (Z < top)
    put(m, s, HIDE2)
    slit = 33.2 + AY * 0.5
    over = s & (Z > slit + 0.9)
    put(m, over, HIDE2)
    put(m, over & (np.abs(AY - 2.5) < 0.6), RIM)
    put(m, over & (AY < 1), BONE)                                     # a keel of bone down the brow to the point
    put(m, over & (Z < slit + 2.0) & (AY > 1), HIDE)
    skin = X > reach - 1.7
    put(m, s & (np.abs(Z - slit) < 0.95) & skin, 0)
    glow = s & (np.abs(Z - slit) < 0.95) & (AY > 1) & (X < reach - 1.2) & (X > reach - 2.8)
    put(m, glow, GLOW)
    put(m, glow & (AY < 3.6), "neon_amber")
    under = s & (Z < slit - 0.9)
    put(m, under, HIDE)
    put(m, under & (AY > 3), HIDE2)
    put(m, under & (AY < 1), RIM)                                     # the lower two meet in a dark seam
    put(m, under & (Z < low + 1), BONE)
    for sg in (1, -1):                                               # hinges, a blade swept back off each
        tooth(m, ((2, 5.6 * sg, 34), (-2, 6.6 * sg, 36), (-6, 6.8 * sg, 38.6)), 1.3, 0.5)
        put(m, (np.hypot(X - 1.5, Z - 33) < 1.9) & (Y * sg > 5) & (Y * sg < 6.6), RIM)


def helm_c(m, d):
    """The bone mask: one plate of the worm's jaw, cut to a face, over a dark helm."""
    pot(m)
    wide = np.interp(Z, (27, 30, 34, 38, 40), (2.2, 3.4, 5.2, 4.9, 3.6))
    out = 6.8 - (AY / 5.4) ** 2 * 1.6 - np.clip(Z - 37, 0, 9) * 0.5
    s = (X > 3) & (X < out) & (AY < wide) & (Z > 27.4) & (Z < 39)
    put(m, s, BONE)
    face = s & ~np.roll(s, -1, 0)
    put(m, face & (Z > 37.6), SKIN)
    art(m, "front", 37, mirror(("......", ".KK...", ".aKKs.", ".KaaKs", "..KKKs", "....s.", "....ss", ".K.K..", ".K.K..", ".K.K..")), {"K": "st_ink2", "a": "neon_amber", "s": SKIN})
    art(m, "front", 39, ("......K...", ".....K....", "......K...", "......K..."), {"K": RIM})      # one old crack
    crest(m, 4, h=3.4, x0=3.4)


def helm_d(m, d):
    """The hunter's hood: ringed hide drawn down over a sand mask, two amber lenses."""
    for i, (x0, x1, h, w) in enumerate(((-6.2, -2, 39.4, 5.6), (-3.4, 1.6, 40.6, 6.1), (0.2, 5.4, 41.2, 6.4))):
        q = np.clip(Z - 34, 0, 99) / (h - 34)
        s = (X > x0) & (X < x1 - np.clip(34 - Z, 0, 9) * 0.35) & ((AY / w) ** 2.6 + q ** 2.4 < 1) & (Z > 27.6)
        put(m, s, HIDE2)
        put(m, s & (np.floor(np.arctan2(AY, Z - 33) * 5) % 3 == 1), HIDE)
        put(m, s & (X > x1 - 1.1 - np.clip(34 - Z, 0, 9) * 0.35) & ((AY / w) ** 2.6 + q ** 2.4 > 0.62), BONE if i == 2 else RIM)
    face = (X > 1) & (AY < 4.6) & (Z < 38 - AY * 0.4)
    put(m, face & (Z > 27.6) & ((AY / 4.6) ** 2.4 + (np.abs(Z - 33) / 5) ** 2.4 < 1), 0)
    put(m, (X > -2) & (X < 3.6) & (AY < 4.6) & (Z > 28) & (Z < 37.4), "st_ink2")
    put(m, (X > 3) & (X < 4.6) & (AY < 4.2) & (Z > 28) & (Z < 32), RIM)
    for sg in (1, -1):
        r = np.hypot(Y - 2.3 * sg, Z - 34.2)
        put(m, (X > 3) & (X < 5.6) & (r < 2.3), RIM)
        put(m, (X > 4) & (X < 5.6) & (r < 1.6), GLOW)
        put(m, (X > 4) & (X < 5.6) & (r < 1.0), "neon_amber")
        tooth(m, ((4.4, 2.6 * sg, 30.4), (7.4, 3.8 * sg, 29.2)), 1.5, 1.4)
        put(m, (X > 6.6) & (X < 8.6) & (np.hypot(Y - 3.8 * sg, Z - 29.2) < 1.5), HIDE)
    put(m, (X > 4) & (X < 7) & (AY < 1.6) & (Z > 28.6) & (Z < 32), RIM)
    put(m, (X > 6) & (X < 7.2) & (AY < 1.1) & (Z > 29) & (Z < 31.4) & (np.floor(Z) % 2 == 0), BONE)


import os
greatworm_helm = {"a": helm_a, "b": helm_b, "c": helm_c, "d": helm_d}[os.environ.get("WORM", "a")]


def lame(m, s, foot, along, lip=RIM, low=False):
    """One plate of shell. Its foot (a height a cell) ends in a lip: bone
    on the few that lead the eye, dark on the rest."""
    q = s & (Z > foot)
    streaks(m, q, along, low=low)
    put(m, q & (Z < foot + 1), lip)


def greatworm_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), RIM)
    core = f.torso(14, 26, g=1) & (X > 2) & (AY < 2)                  # the soft core, seen between the plates
    put(m, core, GUM)
    put(m, core & (AY < 1) & (Z > 16), DIM)
    put(m, core & (AY < 1) & (Z > 19) & (Z < 24), GLOW)
    side = (AY - 3) * 0.55
    for z0, z1 in ((14.4, 18), (17, 20.6)):                           # two lapped lames over the belly
        q = f.torso(13, z1, g=2)
        lame(m, q & ((X < 0) | (AY > 1)), z0 + np.abs(side) * (X > 0), Y + 20, low=True)
    chest = f.torso(17, 27, g=3, gy=2) & (X > 0) & (AY > 0.9 + np.clip(22 - Z, 0, 9) * 0.35)       # a great plate each side
    lame(m, chest, 19.4 + np.abs(AY - 3.4) * 0.6, AY, BONE)
    put(m, chest & (AY < 2) & (Z > 20.4), RIM)
    put(m, chest & (np.abs(Z - 24.4 + AY * 0.35) < 0.6) & (X > 6), HIDE2)
    back = f.torso(17, 27, g=3, gy=2) & (X <= 0)                      # and one across the back, cut to a point
    lame(m, back, 18.4 + AY * 0.75, Y + 20, BONE)
    lame(m, back & (Z < 27), 22.6 + AY * 0.5, Y + 20)
    for z in (25, 21.4):                                              # spines low enough to lie a gun on
        tooth(m, ((-6, 0, z), (-7.6, 0, z - 0.4), (-8.8, 0, z - 3)), 1.35, 0.5)
    belt(m, f, RIM, BONE, z0=13)
    for sg in (1, -1):                                                # two plates hung off the belt in front
        y = Y * sg
        lame(m, (X > 4) & (X < 6) & (y > 0.6) & (y < 5.6) & (Z < 14), 8.2 + np.abs(y - 3) * 0.9, y, low=True)
    collar(m)


FANGS = ((14, 2.4, 0.9), (38, 3.6, 1.3), (64, 5.2, 1.5), (92, 7.4, 1.6), (120, 9.6, 1.6), (149, 11.4, 1.6), (180, 12.2, 1.6))      # degrees from the front, height, thickness


def collar(m):
    """The worm's own mouth, stood round the wearer's neck: long fangs behind
    the head, short ones under the chin."""
    r = np.sqrt((X / np.where(X > 0, 7.4, 6.6)) ** 2 + (Y / 8.4) ** 2)
    ring = (r < 1.08) & (r > 0.74) & (Z > 25) & (Z < 28.4 - np.clip(X - 2, 0, 9) * 0.25)
    put(m, ring, HIDE2)
    put(m, ring & (Z < 26), RIM)
    put(m, ring & (r < 0.9), GUM)
    for deg, h, r in FANGS:
        for sg in ((1, -1) if deg < 180 else (1,)):
            a = math.radians(deg)
            u = np.array((math.cos(a) * (7.0 if deg < 90 else 6.0), math.sin(a) * 8.2 * sg, 0))
            o = u / np.hypot(u[0], u[1])
            z = 27.2 - max(u[0] - 2, 0) * 0.25
            out = 0.7 + 1.5 * abs(math.sin(a)) * min(h / 7, 1)          # they bow out, less behind, where guns hang
            tooth(m, (u + (0, 0, z), u + o * out + (0, 0, z + h * 0.35), u + o * out + (0, 0, z + h * 0.7), u - o * 0.8 + (0, 0, z + h)), r, 0.4, 0.2)


def greatworm_pad(m, f, y, z, sg, d):
    for i, (z0, z1, y1) in enumerate(((18.4, 23.6, 10.6), (21.4, 29.4, 12))):
        r = (np.abs(X) / (5.0 + i * 0.7)) ** 3 + (np.clip(y - 5, 0, 99) / (y1 - 5)) ** 3 + (np.clip(z - z1 + 4, 0, 99) / 4.0) ** 2.4
        low = z0 + np.abs(X) * 0.45
        s = (r < 1) & (y > 5) & (z > low)
        streaks(m, s, X + 20)
        put(m, s & (z < low + 1), BONE if i else RIM)
    ridge = (np.abs(np.abs(X) - 2.5) < 0.6) & (y > 5) & (z > 23.4) & (z < 29)       # two ribs over it
    put(m, ridge, HIDE2, only_solid=True)
    if sg > 0:
        put(m, (np.abs(X) < 1) & (y > 10) & (z > 23.4) & (z < 27), "orange", only_solid=True)


def greatworm_arm(m, l):
    put(m, l.band(17, 26), RIM)
    put(m, l.band(11.6, 19.4, g=1), HIDE)                             # rings of shell, one lip of bone at the wrist
    s = l.band(12.4, 18.6, g=2, w0=-0.6)
    put(m, s, HIDE)
    put(m, s & (np.floor(l.Q) % 3 == 0), HIDE2)
    put(m, s & (l.Q < 13.4), BONE)
    put(m, l.band(9.9, 11.8), RIM)
    put(m, l.band(9.9, 11, g=1, u0=0), HIDE2)
    back = -l.U - l.hu                                                # one spine off the elbow
    put(m, l.band(13, 24, g=5, u1=0, corner=False) & (np.abs(l.W - 0.5) < 1) & (back > 0) & (back < 5) & (np.abs(l.Q - 16.5 - back * 1.1) < 1.9 - back * 0.32), BONE)


def greatworm_leg(m, f, l, gap):
    put(m, l.band(1, 14.4) & gap, RIM)
    s = l.band(9.4, 14, g=1) & gap & ((l.side > 0) | (l.U > -1)) & (l.Q > 9.4 + np.abs(l.W) * 0.5)
    streaks(m, s, l.W + 20, low=True)
    put(m, l.band(1, 8.4, g=1) & gap, HIDE)
    for q in (3, 6):                                                  # rings of shell up the calf
        put(m, l.band(q, q + 1, g=1) & gap, RIM)
    s = l.band(1.4, 8.4, g=2, u0=0) & gap & (np.abs(l.W) < 3) & (l.Q > 1.4 + np.abs(l.W) * 0.5)       # one long plate down the shin
    streaks(m, s, l.W + 21, low=True)
    put(m, s & (np.abs(l.W) > 2), HIDE2)
    k = l.band(6.6, 11.6, g=3, u0=1.2) & (np.abs(l.W) < 2.4 - np.abs(l.Q - 9.4) * 0.6) & gap       # a tooth for a knee
    put(m, k, BONE)
    put(m, k & (l.Q < 8), SKIN)
    x, y, z = l.foot
    put(m, f.boot(l, toe=2), HIDE)
    put(m, f.boot(l) & (Z < z + 1), RIM)
