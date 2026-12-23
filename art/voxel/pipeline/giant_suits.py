"""Armour made from what the giants leave behind (planets/giants/): one set a
beast, built like the stealth suits (stealth.py calls the functions here by
name) and in the beast's own hide, bone and glow (giant_worm.py).

A hunter wearing a trophy, never a costume of the animal: plate first, and
the beast shows in what the plate is made of.

    greatworm  lapped shell with bone lips, a helm shut to a point like
               the worm's jaws, and its teeth stood round the neck as a collar

Room for guns: nothing on the back past 9 from the middle, the right thigh
(l.side < 0) clear.
"""
import math

import numpy as np

from figure import X, Y, Z, put
from stealth import AY, belt

HIDE, HIDE2, RIM, LIT, SKIN, GUM = "gb_hide", "gb_hide2", "gb_rim", "gb_hide", "gb_skin", "gb_gum"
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


def greatworm_helm(m, d):
    """Its jaws shut to a point: a long blade of a crown, bone along its edge,
    comes down over the lower jaw and the light burns in the gap."""
    r = (np.abs(X + 0.4) / 5.6) ** 3 + (AY / 5.6) ** 3
    skull = (r < 1) & (Z > 28) & (Z < 37)
    put(m, skull, RIM)
    put(m, skull & (np.floor(Z) % 3 == 0), HIDE2)
    # the lower jaw: two plates that meet in a dark seam
    slit = 33.0 + AY * 0.5
    reach = 9.0 - AY * 1.0
    low = 28.0 + np.clip(X - 3, 0, 9) * 0.42
    jaw = (X > 0) & (X < reach) & (AY < 5.8) & (Z > low) & (Z < slit - 0.6)
    put(m, jaw, HIDE)
    put(m, jaw & (AY > 3), HIDE2)
    put(m, jaw & ((AY < 1) | (Z < low + 1)), RIM)
    glow = (X > 0) & (X < reach - 0.8) & (X > reach - 3) & (np.abs(Z - slit) < 0.95) & (AY > 1) & (AY < 5)
    put(m, glow, GLOW)
    put(m, glow & (AY < 4), "neon_amber")
    # the crown: two flat faces to a ridge, from the point of the beak up and back past the neck
    ridge = np.interp(X, (-10.5, -6, -1, 4, 8, 10.6), (43.4, 42.6, 41.4, 39.2, 36.0, 32.8))
    wide = np.interp(X, (-10.5, -6, -2, 3, 10.6), (0.6, 3.6, 6.6, 6.4, 0.9))
    foot = np.where(X > -1, slit + 0.9, np.interp(X, (-10.5, -6, -1), (42.0, 38.0, 36.6)))
    top = ridge - AY * np.interp(X, (-6, 0, 6), (0.8, 0.62, 0.5))
    crown = (X > -10.5) & (X < 10.6) & (AY < wide) & (Z > foot) & (Z < top)
    put(m, crown, HIDE2)
    skin = crown & ~np.roll(crown, -1, 2)
    put(m, skin & (np.abs(AY - 3) < 0.6), RIM)                        # one long line down each face
    put(m, crown & (AY > wide - 1.2) & (X > -1), HIDE)                # its edge, lit
    put(m, crown & (Z < foot + 1) & (X > 2), RIM)                     # a hard shadow over the eyes
    thick = np.interp(X, (-10.5, -7, 3, 8, 10.6), (0.7, 2.4, 2.8, 2.4, 0.8))      # thin at both ends, so both are points
    put(m, (AY < 1) & (X > -10.5) & (X < 10.6) & (Z > ridge + 1.0 - thick) & (Z < ridge + 1.0), BONE)
    for sg in (1, -1):                                               # a blade swept back off each hinge
        tooth(m, ((2.6, 5.8 * sg, 34.8), (-2, 7.0 * sg, 36.6), (-6, 7.6 * sg, 37.8), (-10, 7.4 * sg, 39.2)), 1.9, 0.5)
        put(m, (np.hypot(X - 1.6, Z - 33.4) < 2.1) & (Y * sg > 5) & (Y * sg < 6.7), RIM)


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
