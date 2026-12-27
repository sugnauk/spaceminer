"""Armour made from what the giants leave behind (planets/giants/): one set a
beast, built like the stealth suits (stealth.py calls the functions here by
name) and in the beast's own hide, bone and glow (giant_worm.py).

A hunter wearing a trophy, never a costume of the animal: plate first, and
the beast shows in what the plate is made of.

    greatworm  lapped shell with bone lips, a helm shut to a point like
               the worm's jaws, and its teeth stood round the neck as a collar
    hillback   shell stone under living turf, horns and a snapping beak
    kraken     deep blue hide, a crown of ice, four arms for a cape
    stormray   slim and dark, the ray's wings for a cloak
    crab       basalt columns lit from inside, a claw on the shoulder
    stilt      bark, root points and six amber eyes under a cloak of leaves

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
    ridge = np.interp(X, (-8, -5, -1, 4, 7, 9.6), (41.0, 41.0, 40.4, 38.4, 35.8, 33.0))
    wide = np.interp(X, (-8, -5, -2, 3, 9.6), (1.2, 4.6, 6.4, 6.2, 0.9))
    foot = np.where(X > -1, slit + 0.9, np.interp(X, (-8, -5, -1), (39.0, 36.8, 35.6)))
    top = ridge - AY * np.interp(X, (-6, 0, 6), (0.8, 0.62, 0.5))
    crown = (X > -8) & (X < 9.6) & (AY < wide) & (Z > foot) & (Z < top)
    put(m, crown, HIDE2)
    skin = crown & ~np.roll(crown, -1, 2)
    put(m, skin & (np.abs(AY - 3) < 0.6), RIM)                        # one long line down each face
    put(m, crown & (AY > wide - 1.2) & (X > -1), HIDE)                # its edge, lit
    put(m, crown & (Z < foot + 1) & (X > 2), RIM)                     # a hard shadow over the eyes
    thick = np.interp(X, (-8, -4, 3, 7, 9.6), (0.6, 1.4, 1.9, 2.0, 0.8))      # thin at both ends, so both are points
    put(m, (AY < 1) & (X > -8) & (X < 9.6) & (Z > ridge + 1.0 - thick) & (Z < ridge + 1.0), BONE)
    put(m, (np.hypot(X - 1.6, Z - 33.4) < 2.1) & (AY > 5) & (AY < 6.7), RIM)      # the hinges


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


# ----------------------------------------------------------- shared by the rest


def curve(pts, n=26):
    """Points along a smooth line through pts."""
    pts = np.asarray(pts, float)
    t = np.linspace(0, len(pts) - 1, n)
    q = np.stack([np.interp(t, range(len(pts)), pts[:, k]) for k in range(3)], 1)
    for _ in range(3):
        q[1:-1] = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4
    return q


def horn(m, pts, r0, r1, paint, sides=(1, -1), power=1.0):
    """A tapering curve on both sides of the body. paint(u) names the colour
    a share u of the way along it."""
    q = curve(pts)
    for sg in sides:
        for i, c in enumerate(q):
            u = i / (len(q) - 1.0)
            r = r1 + (r0 - r1) * (1 - u) ** power
            put(m, (X - c[0]) ** 2 + (Y - c[1] * sg) ** 2 + (Z - c[2]) ** 2 < r * r, paint(u))


def skin(s):
    """The cells of s you see from above."""
    return s & ~np.roll(s, -1, 2)


def grain(a, b, c, k=3.1):
    """A steady noise over cells, 0 to 1."""
    return np.mod(np.sin(np.floor(a) * 12.9 + np.floor(b) * 78.2 + np.floor(c) * 37.7) * 437.5 * k, 1.0)


# -------------------------------------------------------------- hillback


def turf(m, s):
    """What grows on it: grass over the top cells of s, in tufts."""
    n = grain(X / 2, Y / 2, Z / 2)
    put(m, s, "hb_turf")
    put(m, s & (n > 0.62), "hb_tip")
    put(m, s & (n < 0.2), "hb_sap2")


def scutes(m, s, u, v, big=4.0):
    """Shell in stones: seams dark, each stone a tone of its own, its upper edge worn."""
    row = np.floor(v / big)
    a = u / big + (row % 2) * 0.5
    fu, fv = np.mod(a, 1.0), np.mod(v / big, 1.0)
    n = grain(np.floor(a), row, 0)
    put(m, s, "hb_hide")
    put(m, s & (n > 0.55), "hb_hide2")
    put(m, s & (fv > 1 - 1.01 / big) & (n < 0.5), "bark2")
    put(m, s & ((fu < 1.0 / big) | (fv < 1.0 / big)), "hb_rim")


def hillback_helm(m, d):
    """A snapping turtle's skull cast in shell: a heavy brow, a hooked beak,
    and the two great horns that come down round the jaw."""
    w = np.interp(Z, (28, 31, 36, 40), (4.2, 5.6, 6.0, 4.4))
    s = (X > -5.6) & (X < 5.2) & (AY < w) & (Z > 28) & (Z < 40.4 - np.clip(-X - 2, 0, 9) * 0.5) & ~((X < -4.6) & (AY > w - 1.6))
    put(m, s, "hb_hide2")
    scutes(m, s & (X < 1), Y + 22, Z + 1, 4.0)
    # the beak: down over the mouth to a hook
    top = np.interp(X, (3, 6, 9.4), (38.0, 36.4, 32.4))
    foot = np.interp(X, (3, 6, 8, 9.4), (32.4, 32.0, 30.4, 29.0))
    beak = (X > 3) & (X < 9.4) & (AY < np.interp(X, (3, 7, 9.4), (5.0, 3.4, 1.1))) & (Z > foot) & (Z < top - AY * 0.35)
    put(m, beak, "hb_hide")
    put(m, beak & (Z < foot + 1.0), "hb_rim")
    put(m, beak & (AY < 1) & (Z > top - 1.6), "hb_hide2")
    put(m, beak & (X > 7.2) & (AY < 1.0) & (Z < 32.4), "st_tooth")                              # only its hook is bone
    jaw = (X > 0) & (X < 7.2 - AY * 0.5) & (AY < 4.4) & (Z > 27.6) & (Z < 30.4)
    put(m, jaw, "hb_hide2")
    put(m, jaw & (Z > 29.4), "hb_rim")
    # eyes, sunk under the brow
    eye = (X > 3) & (X < 7) & (AY > 2) & (AY < 5.4) & (np.abs(Z - 34.4 - (AY - 3) * 0.35) < 0.95)
    put(m, eye, "hb_sap", only_solid=True)
    brow = (X > 0.5) & (X < 7.4 - np.clip(AY - 2, 0, 9) * 0.35) & (AY < 6.8) & (Z > 35.6 + AY * 0.3) & (Z < 38.2 + AY * 0.3)
    put(m, brow, "hb_hide")
    put(m, brow & (Z < 36.6 + AY * 0.3), "hb_rim")
    cap = (X > -6) & (X < 3.5) & (AY < 5.4) & (Z > 37.4) & (Z < 41.6 - AY * 0.35 - np.abs(X + 1) * 0.28)
    turf(m, cap & skin(cap))
    put(m, cap & ~skin(cap), "hb_hide2")
    horn(m, ((-1, 5.0, 38), (-2, 9.4, 39.6), (-1, 13.0, 36), (3.6, 13.6, 31.4), (9, 12.0, 30), (13, 9.6, 33.4), (14, 8.6, 36)), 2.5, 0.5,
         lambda u: "hb_hide2" if u < 0.13 else ("fabric_oat2" if int(u * 26) % 5 == 0 and u < 0.7 else "st_tooth"), power=0.8)


def hillback_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), "hb_rim")
    front = f.torso(14.6, 27, g=3, gy=2) & (X > 0)                    # its belly plate: three pairs of slabs
    seam = (AY < 0.9) | (np.abs(Z - 18.4 - AY * 0.25) < 0.6) | (np.abs(Z - 22.6 + AY * 0.2) < 0.6)
    put(m, front, "hb_hide")
    put(m, front & (Z < 18.4 + AY * 0.25), "hb_hide2")
    put(m, front & (np.abs(Z - 21.4 + AY * 0.2) < 0.6) & (AY > 0.9), "bark2")
    put(m, front & seam, "hb_rim")
    crack = np.abs(Y - np.interp(Z, (15, 17, 19, 21, 23, 25, 27), (-0.5, 0.5, -1.5, 1.0, -0.5, 1.5, 0.5))) < 0.9
    put(m, front & crack, "hb_sap2")                                  # split down the middle, the sap still wet in it
    put(m, front & crack & (Z > 18.6) & (Z < 24.6), "hb_sap")
    # the shell: a dome on the back, low enough for a gun, in stones, grass on top
    r = (np.clip(-X - 2, 0, 99) / 7.0) ** 2.2 + (AY / 8.4) ** 2.6 + (np.abs(Z - 20) / 9.0) ** 2.8
    shell = (X < -2) & (r < 1)
    scutes(m, shell, Y + 22, Z + 1, 4.4)
    lip = shell & (r > 0.72) & (X > -4)
    put(m, lip, "st_tooth")
    top = shell & (Z > 24.2 + grain(X, Y / 2, 0) * 2.4)
    turf(m, top)
    for y0, z0 in ((3, 25), (-5, 24)):                                # and hanging off it
        put(m, shell & (np.abs(Y - y0) < 1.0) & (Z > z0 - 5) & (Z < z0) & (X < -6), "hb_turf")
    belt(m, f, "hb_hide2", "hb_sap", z0=13)
    for sg in (1, -1):
        y = Y * sg
        lame_c(m, (X > 3.6) & (X < 6) & (y > 0.6) & (y < 6) & (Z < 14), 8.0 + np.abs(y - 3) * 0.7, "hb_hide", "st_tooth")


def lame_c(m, s, foot, mat, lip):
    q = s & (Z > foot)
    put(m, q, mat)
    put(m, q & (Z < foot + 1), lip)


def hillback_pad(m, f, y, z, sg, d):
    """A boulder of shell on each shoulder with the ground still on it."""
    r = (np.abs(X) / 7.0) ** 2.4 + (np.abs(y - 6.5) / 6.6) ** 2.4 + (np.abs(z - 22.6) / 7.0) ** 2.4
    s = (r < 1) & (y > 4.6) & (z > 18.6 + np.abs(X) * 0.25)
    scutes(m, s, X + 22, z + 2, 4.2)
    put(m, s & (z < 19.7 + np.abs(X) * 0.25), "st_tooth")
    turf(m, s & (z > 26.4 + grain(X / 2, y, 0) * 1.8))
    if sg > 0:
        put(m, (np.abs(X) < 1) & (y > 11) & (z > 21) & (z < 24), "orange", only_solid=True)


def hillback_arm(m, l):
    put(m, l.band(17, 26), "hb_rim")
    s = l.band(11.6, 19, g=1)
    scutes(m, s, l.U + 20, l.Q, 3.6)
    s = l.band(12, 18.6, g=2, w0=-0.6)
    scutes(m, s, l.U + 21, l.Q + 1, 3.6)
    put(m, s & (l.Q < 13), "st_tooth")
    put(m, l.band(9.9, 11.6), "hb_hide2")


def hillback_leg(m, f, l, gap):
    put(m, l.band(1, 14.4) & gap, "hb_rim")
    s = l.band(8.4, 14, g=1) & gap
    scutes(m, s, l.W + 20, l.Q + 1, 3.6)
    s = l.band(1, 8, g=1) & gap
    scutes(m, s, l.W + 21, l.Q, 3.6)
    k = l.band(6.8, 11.4, g=3, u0=1.0) & (np.hypot(l.W, l.Q - 9.2) < 2.6) & gap       # its kneecap
    put(m, k, "st_tooth")
    put(m, k & (np.hypot(l.W, l.Q - 9.2) < 1.1), "hb_sap")
    put(m, f.boot(l, toe=3), "hb_hide")
    x, y, z = l.foot
    put(m, f.boot(l, toe=3) & (X > x + 3.6) & (np.floor(Y - y + 20.5) % 2 == 0) & (Z < 2), "st_tooth")
    put(m, f.boot(l) & (Z < z + 1), "hb_rim")


# ---------------------------------------------------------------- kraken


def flow(m, s, a, k=1.0, mats=("kr_suit", "kr_suit2", "kr_suit3")):
    """Wet hide: long lines along a, most of it dark."""
    w = np.floor(a * k) % 5
    put(m, s, mats[0])
    put(m, s & ((w == 1) | (w == 3)), mats[1])
    put(m, s & (w == 4), mats[2])


def shard(m, base, tip, r):
    """A splinter of the ice it lives under."""
    q = curve((base, tip), 14)
    for sg in ((1, -1) if base[1] else (1,)):
        for i, c in enumerate(q):
            rr = r * (1 - i / 14.0) + 0.45
            s = (np.abs(X - c[0]) + np.abs(Y - c[1] * sg) < rr * 1.25) & (np.abs(Z - c[2]) < 0.8)
            put(m, s, "ice_blue" if i < 5 else ("ice_white" if i < 10 else "ice_top"))


def kraken_helm(m, d):
    """The mantle drawn back to a point, two slit eyes, a crown of ice."""
    back = np.clip(-X, 0, 99)
    w = np.interp(X, (-9, -5, 0, 4, 6.4), (1.4, 4.4, 5.8, 5.0, 2.6)) - np.clip(31 - Z, 0, 9) * 0.55
    low = np.interp(X, (-9, -4, 0), (37, 29.4, 28))
    top = np.interp(X, (-9, -4, 1, 5, 6.4), (41.4, 41.6, 40.4, 37.4, 35)) - (AY / 5.6) ** 2 * 3.0
    s = (X > -9) & (X < 6.4) & (AY < w) & (Z > low) & (Z < top)
    flow(m, s, np.arctan2(Y, Z - 33) * 5 + 40, 0.9)
    put(m, s & (Z < low + 1), "kr_rim")
    # the mask: a plate of pale bone to a point under the eyes
    x1 = np.interp(Z, (27, 30, 34, 37), (6.6, 7.4, 7.0, 5.0)) - AY * 0.55
    mask = (X > 2) & (X < x1) & (AY < np.interp(Z, (27, 31, 36), (1.4, 3.6, 5.0))) & (Z > 27) & (Z < 36.4)
    put(m, mask, "kr_suit2")
    put(m, mask & (AY < 1) & (Z < 36), "kr_bone")
    put(m, mask & (np.abs(AY - 0.5 - (Z - 27) * 0.42) < 0.6) & (Z < 33), "kr_bone2")
    for sg in (1, -1):                                                # eyes: long, slanted, a slit in each
        y = Y * sg
        e = ((y - 3.2) / 2.5) ** 2 + ((Z - 34.4 - (y - 3.2) * 0.55) / 1.15) ** 2
        lid = (X > 2) & (X < 7) & (e < 1.7) & (m.g != 0)
        put(m, lid, "kr_rim")
        put(m, lid & (e < 1), "kr_glow")
    shard(m, (4.6, 0, 37), (6.6, 0, 46), 1.7)
    shard(m, (3.0, 3.2, 37.4), (4.6, 5.0, 44), 1.5)
    shard(m, (0, 5.0, 37), (0, 8.4, 41.6), 1.3)
    put(m, (X > -8) & (X < -2) & (AY < 1) & (Z > 40.4), "kr_glow2", only_solid=True)


def arm_(m, pts, r0, r1, sides=(1, -1), cups=(0, 0, 1)):
    """One of its arms, suckers along the side that cups points to."""
    q = curve(pts, 34)
    for sg in sides:
        for i, c in enumerate(q):
            u = i / 33.0
            r = r0 + (r1 - r0) * u
            dx, dy, dz = X - c[0], Y - c[1] * sg, Z - c[2]
            s = dx ** 2 + dy ** 2 + dz ** 2 < r * r
            put(m, s, "kr_suit" if i % 4 else "kr_suit2")
            side = (dx * cups[0] + dy * cups[1] * sg + dz * cups[2]) > r * 0.35
            if i % 3 != 2:
                put(m, s & side, "kr_cup" if i % 3 == 0 else "kr_belly2")
        c = q[-1]
        e = q[-1] - q[-4]
        e = e / max(np.linalg.norm(e), 1e-6)
        for k in range(5):                                            # its hook
            h = c + e * k * 0.7
            put(m, (X - h[0]) ** 2 + (Y - h[1] * sg) ** 2 + (Z - h[2]) ** 2 < (1.15 - k * 0.15) ** 2, "kr_bone")


def kraken_body(m, f, d, hang):
    flow(m, f.torso(13, 27, g=1), Y * 0.9 + np.abs(Z - 20) * 0.25 + 40, 0.9)
    chest = f.torso(18.5, 27, g=2) & (X > 0)                          # two plates that sweep in to its light
    foot = 19 + np.clip(4 - AY, 0, 9) * 0.0 + np.clip(AY - 1, 0, 9) * 0.55
    lame_c(m, chest & (AY > 0.6), foot, "kr_suit", "kr_bone")
    flow(m, chest & (AY > 0.6) & (Z > foot + 1), Z - AY * 0.6 + 40, 0.8)
    core = f.torso(18, 25, g=2) & (X > 2) & (((Y / 1.2) ** 2 + ((Z - 22.4) / 3.0) ** 2) < 1)
    put(m, core, "kr_glow")
    for z in (15.5, 17.5):                                            # suckers over the belly
        for y0 in (2.5,):
            put(m, f.torso(13, 20, g=2) & (X > 0) & (np.hypot(AY - y0, Z - z) < 0.95), "kr_cup")
    belt(m, f, "kr_rim", "kr_bone", z0=13)
    back = f.torso(17, 27, g=2) & (X <= 0)
    flow(m, back, AY + 40, 0.9)
    if hang("cape"):                                                  # four of its arms, hung down the back
        arm_(m, ((-5, 1.8, 26), (-7.2, 2.0, 20), (-7.4, 1.6, 13), (-8.0, 2.6, 7), (-9.4, 1.8, 3.6)), 1.9, 0.7, cups=(0, 1, 0))
        arm_(m, ((-4.6, 5.6, 26), (-6.8, 6.6, 20), (-7.2, 6.0, 14), (-7.6, 7.6, 9), (-8.6, 9.6, 7.6)), 1.8, 0.7, cups=(0, 1, 0))
    r = np.hypot(X * 0.95, Y * 0.8)                                   # a cowl under the chin
    put(m, (r < 6) & (r > 3) & (Z > 25) & (Z < 28.6 - np.clip(X - 1, 0, 9) * 0.3), "kr_suit2")
    put(m, (r < 6) & (r > 5) & (Z > 25) & (Z < 28.6 - np.clip(X - 1, 0, 9) * 0.3), "kr_suit3")


def kraken_pad(m, f, y, z, sg, d):
    r = (np.abs(X) / 5.6) ** 2.4 + (np.abs(y - 6) / 5.4) ** 2.4 + (np.abs(z - 22.4) / 6.0) ** 2.4
    s = (r < 1) & (y > 5) & (z > 19.4 + np.abs(X) * 0.5)
    flow(m, s, X * 0.9 + (z - 20) * 0.4 + 40, 0.9)
    put(m, s & (z < 20.5 + np.abs(X) * 0.5), "kr_bone")
    for x0, x1, k in ((-2.6, -4.4, 4.0), (1.4, 1.8, 6.0)):               # ice frozen on to it
        for i in range(9):
            u = i / 8.0
            c = (x0 + (x1 - x0) * u, 9.0 + 2.6 * u, 26.4 + k * u)
            put(m, (np.abs(X - c[0]) + np.abs(y - c[1]) < 1.9 * (1 - u) + 0.6) & (np.abs(z - c[2]) < 0.7), ("ice_blue", "ice_white", "ice_top")[min(2, int(u * 3))])


def kraken_arm(m, l):
    flow(m, l.band(12, 26), l.Q * 0.5 + l.W + 40)
    if l.side > 0:                                                    # one arm wound round the left forearm
        a = np.arctan2(l.W, l.U) / (2 * math.pi)
        s = l.band(11.4, 21, g=2, corner=True)
        w = np.mod(l.Q / 3.6 + a, 1.0)
        put(m, l.band(11.4, 21, g=1), "kr_suit2")
        put(m, s & (w < 0.68), "kr_suit")
        put(m, s & (w < 0.22), "kr_cup")
    else:
        s = l.band(12, 19, g=1)
        put(m, s, "kr_suit")
        put(m, l.band(12, 18.4, g=2, w0=0) & (np.abs(l.U) < 1.6), "kr_bone2")
        put(m, l.band(12.6, 17.6, g=2, w0=0) & (np.abs(l.U) < 0.7), "kr_glow")
    put(m, l.band(9.9, 11.6), "kr_rim")


def kraken_leg(m, f, l, gap):
    flow(m, l.band(1, 14.4) & gap, l.W + l.Q * 0.3 + 40)
    s = l.band(9, 14, g=1, w0=-1) & gap & (l.Q > 9.6 + np.abs(l.U) * 0.6)
    lame_c(m, s, -99, "kr_suit", "kr_suit")
    put(m, s & (l.Q < 10.8 + np.abs(l.U) * 0.6), "kr_bone2")
    flow(m, l.band(1, 8.2, g=1) & gap, l.W * 1.2 + 40)
    put(m, l.band(1.6, 9.4, g=2, u0=1) & (np.abs(l.W) < 0.6 + (l.Q - 1) * 0.24) & gap, "kr_suit2")
    k = l.band(6.6, 11.4, g=3, u0=1.2) & (np.abs(l.W) < 2.4 - np.abs(l.Q - 9.4) * 0.8) & gap
    put(m, k, "kr_bone2")
    put(m, k & (np.abs(l.W) < 1) & (l.Q < 10), "kr_bone")
    put(m, f.boot(l, toe=2), "kr_suit2")
    put(m, f.boot(l) & (Z < l.foot[2] + 1), "kr_rim")


# -------------------------------------------------------------- stormray


def veins(m, s, u, v, n=3, glow="ry_glow"):
    """Lightning under the skin: n lines from the root (v 0) to the edge (v 1)."""
    w = np.mod(u * n, 1.0)
    put(m, s & (np.abs(w - 0.5) < 0.17) & (v > 0.12) & (v < 0.92), "ry_glow2")
    put(m, s & (np.abs(w - 0.5) < 0.09) & (v > 0.2) & (v < 0.86), glow)


NARROW = 0.8


def stormray_helm(m, d):
    """Flat and wide like the ray itself: its two scoops curl forward past a
    dark mouth, and the eyes sit out at the sides. Drawn at full width and drawn in
    sideways as a whole, but for the fin: a narrow head."""
    Y, AY = globals()["Y"] / NARROW, globals()["AY"] / NARROW
    w = np.interp(X, (-6, -2, 3, 6), (3.0, 5.6, 5.8, 3.8)) - np.clip(31 - Z, 0, 9) * 0.6
    top = np.interp(X, (-6, -2, 3, 6.4), (37.4, 39.6, 38.6, 36.0)) - (AY / 6.0) ** 2 * 2.6
    s = (X > -6) & (X < 6.0) & (AY < w) & (Z > np.interp(X, (-6, -2), (32, 28))) & (Z < top)
    put(m, s, "ry_blue")
    put(m, s & (np.abs(AY - 2.4 - np.clip(-X, 0, 9) * 0.1) < 0.6) & skin(s), "ry_glow3")
    put(m, s & (Z < 31), "ry_hide3")
    # the face: black glass cut back under a hard edge
    g = (X > 1.5) & (X < 6.8 - np.clip(AY - 2, 0, 9) * 0.6) & (AY < 5.0) & (Z > 29) & (Z < 35.4)
    put(m, g, "ry_rim")
    vis = g & (np.abs(Z - 33.0 - AY * 0.30) < 0.85) & (AY > 0.8)
    put(m, vis, "ry_glow2")
    put(m, vis & (AY > 1.6) & (AY < 4), "ry_glow")
    brim = (X > 1) & (X < 7.8 - np.clip(AY - 1, 0, 9) * 0.5) & (AY < 6.0) & (Z > 35) & (Z < 36.6)
    put(m, brim, "ry_blue")
    put(m, brim & (Z < 36) & (X > 6.4 - np.clip(AY - 1, 0, 9) * 0.5), "ry_edge")
    chin = (X > 2) & (X < 6.8 - AY * 0.6) & (AY < 3) & (Z > 28) & (Z < 30.4)
    put(m, chin, "ry_blue2")
    # the scoops: a broad blade down each side, as tall as the helm, that runs forward past the face and curls in at the tip
    q = curve(((-1.5, 5.2, 33.9), (3, 7.4, 34.0), (7, 8.2, 33.8), (10.4, 7.0, 32.8), (12.2, 4.4, 31.0)), 60)
    for sg in (1, -1):
        face = np.zeros(X.shape, bool)                       # its outer side
        for i, c in enumerate(q):
            u = i / 59.0
            tall = np.interp(u, (0, 0.18, 0.55, 0.8, 1), (4.6, 5.7, 5.6, 4.2, 1.6))
            r = np.interp(u, (0, 0.2, 0.7, 1), (1.4, 1.7, 1.5, 0.8))
            e = ((X - c[0]) / r) ** 2 + ((Y * sg - c[1]) / (r * 0.85)) ** 2 + (np.abs(Z - c[2]) / tall) ** 3.2
            on = e < 1
            put(m, on, "ry_blue" if u < 0.82 else "ry_edge")
            put(m, on & (np.abs(Z - c[2]) > tall - 0.9), "ry_edge" if u > 0.3 else "ry_blue2")      # its pale rim, as on the ray's wings
            put(m, on & (Y * sg < c[1] - 0.5) & (u < 0.85), "ry_hide3")
            face |= on & (Y * sg > c[1] + 0.2) & (np.abs(Z - c[2]) < tall - 0.9)
        for x in (0.8, 2.8, 4.8):                                 # gills behind the cheek, and a line of light over them
            put(m, face & (np.abs(X - x - (Z - 32) * 0.35) < 0.5) & (Z > 30) & (Z < 34.4), "ry_hide3")
        put(m, face & (np.abs(Z - 36.2 + np.clip(X - 5, 0, 9) * 0.5) < 0.5) & (X < 10.5), "ry_glow3")
    fin = (globals()["AY"] < 1) & (X < 2) & (X > -9) & (Z > 36) & (Z < 41.4 + X * 0.1 - np.clip(X + 2, 0, 9) * 0.9) & (Z > 37.6 + np.clip(-5 - X, 0, 9) * 0.9)
    put(m, fin, "ry_blue2")
    put(m, skin(fin), "ry_edge")


def stormray_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), "ry_hide3")
    chest = f.torso(17, 27, g=2) & (X > 0) & (Z > 17.4 + AY * 0.85)     # its disc, drawn down to a point
    put(m, chest, "ry_blue")
    put(m, chest & (Z < 18.6 + AY * 0.85), "ry_edge")
    a = np.clip((AY - 0.5) / 6.0, 0, 1)
    put(m, chest & (np.abs(Z - 21.6 - AY * 0.85) < 0.55) & (AY > 0.6), "ry_glow")
    put(m, chest & (np.abs(Z - 24.4 - AY * 0.4) < 0.55) & (AY > 1.6), "ry_glow2")
    put(m, chest & (AY < 0.9) & (Z > 19) & (Z < 24), "ry_glow")
    for z in (14.6, 16.4):                                            # the pale gills underneath
        put(m, f.torso(13, 18, g=1) & (X > 0) & (np.abs(Z - z - AY * 0.35) < 0.5) & (AY > 1) & (AY < 5), "ry_belly2")
    belt(m, f, "ry_rim", "ry_edge", z0=13)
    back = f.torso(16, 27, g=1) & (X <= 0)
    put(m, back, "ry_blue2")
    if hang("cape"):                                                  # the wings, folded: two blades and the tail between
        for sg in (1, -1):
            y = Y * sg
            t = np.clip((27 - Z) / 23.0, 0, 1)                         # 0 at the shoulder, 1 at the tip
            y0, y1 = 0.5 + 5.4 * t ** 1.6, np.interp(t, (0, 0.3, 0.7, 1), (7.6, 9.4, 9.8, 8.4))
            x = -5.2 - 2.4 * np.sin(np.clip(t * 1.5, 0, 1) * 1.57) + np.clip(y - 5, 0, 9) * 0.35
            w = (y > y0) & (y < y1) & (Z > 4) & (Z < 27.4) & (np.abs(X - x) < 0.9)
            put(m, w, "ry_blue")
            v = np.clip((y - y0) / np.maximum(y1 - y0, 0.5), 0, 1)
            for k, (a0, a1) in enumerate(((2.2, 7.2), (5.4, 8.4))):      # lightning, root to tip, in unbroken lines
                c = a0 + (a1 - a0) * t ** 1.3
                on = w & (np.abs(y - c) < 0.5) & (Z < 24.5) & (Z > 7 + k * 2.0)
                put(m, on, "ry_glow2")
                put(m, on & (Z < 21 - k) & (Z > 10 + k * 2.0) & (k == 0), "ry_glow")
            put(m, w & ((y < y0 + 0.9) | (y > y1 - 0.9)), "ry_edge")
        q = curve(((-5.6, 0, 22), (-7.4, 0, 15), (-8.2, 0, 9), (-9.4, 0, 6)), 24)      # the tail, ending in its fork
        for i, c in enumerate(q):
            put(m, (X - c[0]) ** 2 + Y ** 2 + (Z - c[2]) ** 2 < (1.6 - 0.7 * i / 24) ** 2, "ry_blue2" if i % 4 else "ry_glow3")
        for sg in (1, -1):
            for i, c in enumerate(curve(((-9.4, 0.4, 6), (-9.8, 2.6, 5), (-10, 2.6, 2.6), (-10, 1.2, 1.2)), 14)):
                put(m, (X - c[0]) ** 2 + (Y - c[1] * sg) ** 2 + (Z - c[2]) ** 2 < 0.75, "ry_bone")
    r = np.hypot(X, Y * 0.85)
    put(m, (r < 5.6) & (r > 3) & (Z > 25) & (Z < 28.4) & ~((X > 3) & (AY < 2)), "ry_blue2")


def stormray_pad(m, f, y, z, sg, d):
    """The tip of a wing off each shoulder, one long point."""
    u = np.clip((y - 4.5) / 9.6, 0, 1)
    top = 28.2 - u * 1.2 + np.sin(u * 3.1) * 0.8
    wide = np.interp(u, (0, 0.4, 1), (5.4, 4.6, 0.7))
    c = -u * 3.0
    s = (y > 4.5) & (y < 14.2) & (np.abs(X - c) < wide) & (z < top) & (z > top - np.interp(u, (0, 0.5, 1), (4.4, 2.6, 1.2)))
    put(m, s, "ry_blue")
    up = s & (z > top - 1.0)
    v = (X - c + wide) / (2 * wide)
    veins(m, up, np.clip(v, 0, 0.999), u, 3)
    put(m, s & (np.abs(np.abs(X - c) - wide) < 1.0) & (z > top - 1.5), "ry_edge")
    low = (y > 5) & (y < 10.4) & (np.abs(X) < 3.4) & (z > 20.4 + np.abs(X) * 0.5) & (z < 25)
    put(m, low, "ry_blue2")
    put(m, low & (z < 21.6 + np.abs(X) * 0.5), "ry_glow3")


def stormray_arm(m, l):
    put(m, l.band(12, 26), "ry_hide3")
    s = l.band(12, 18.6, g=1)
    put(m, s, "ry_blue")
    put(m, s & (np.abs(l.U - 0.5) < 0.6) & (l.W > 0) & (l.Q > 13), "ry_glow2")
    fin = l.band(12, 20, g=4, w0=-0.6, w1=0.7, u1=0, corner=False) & (-l.U - l.hu < (l.Q - 12) * 0.45)      # a fin off the elbow
    put(m, fin, "ry_blue")
    put(m, fin & (-l.U - l.hu > (l.Q - 12) * 0.45 - 1), "ry_edge")
    put(m, l.band(9.9, 11.8), "ry_rim")


def stormray_leg(m, f, l, gap):
    put(m, l.band(1, 14.4) & gap, "ry_hide3")
    s = l.band(8.6, 14, g=1, w0=-0.6) & gap & (l.Q > 9 + np.abs(l.U) * 0.7)
    put(m, s, "ry_blue")
    put(m, s & (l.Q < 10.2 + np.abs(l.U) * 0.7), "ry_glow3")
    s = l.band(1.4, 10, g=1) & gap & (l.Q < 9.8 - np.abs(l.W) * 0.7 + (l.U < 0) * -2)
    put(m, s, "ry_blue")
    put(m, l.band(2, 8.6, g=2, u0=1) & (np.abs(l.W) < 0.7) & gap, "ry_glow2")
    put(m, l.band(3, 7.4, g=2, u0=1) & (np.abs(l.W) < 0.7) & gap, "ry_glow")
    fin = l.band(3, 8.4, g=3, u1=0, corner=False) & (np.abs(l.W) < 0.7) & (-l.U - l.hu < (l.Q - 3) * 0.5) & gap
    put(m, fin, "ry_edge")
    put(m, f.boot(l, toe=2), "ry_blue2")
    put(m, f.boot(l) & (Z < l.foot[2] + 1), "ry_rim")


# ------------------------------------------------------------------ crab


def basalt(m, s, u, v, big=3.4, lava=0.3, seed=0):
    """Black rock in blocks, the fire showing in some of the seams."""
    row = np.floor(v / big)
    a = u / big + (row % 2) * 0.5
    col = np.floor(a)
    n, k = grain(col + seed, row, 3), grain(col, row + seed, 9)
    put(m, s, "cr_rock2")
    put(m, s & (n > 0.45), "cr_rock")
    put(m, s & (n > 0.86), "cr_rock3")
    seam = (np.mod(a, 1.0) < 1.0 / big) | (np.mod(v / big, 1.0) < 1.0 / big)
    put(m, s & seam, "cr_rim")
    put(m, s & seam & (k < lava), "cr_glow3")
    put(m, s & seam & (k < lava * 0.55), "cr_glow2")


def crab_helm(m, d):
    """Its volcano for a helm: columns of basalt standing round a crater,
    the fire inside lighting them, and one hot slot to see out of."""
    w = np.interp(Z, (28, 30, 36, 40), (4.4, 5.8, 6.0, 5.4))
    s = (np.abs(X) < w - 0.2) & (AY < w) & (np.abs(X) + AY < w * 1.62) & (Z > 28) & (Z < 39)
    put(m, s, "cr_rock2")
    put(m, s & (Z < 31), "cr_rock")
    ang = np.arctan2(Y, X)
    k = np.floor(ang / (2 * math.pi) * 12 + 0.5) % 12                  # twelve columns, each its own height
    tall = np.array([44.6, 42.4, 43.6, 40.6, 42.6, 40.4, 41.6, 40.2, 42.0, 40.8, 45.4, 42.0])[k.astype(int)]
    r = np.maximum(np.abs(X), np.maximum(AY, (np.abs(X) + AY) * 0.72))
    ring = (r < 6.6) & (r > 3.6) & (Z > 36.4) & (Z < tall)
    edge = np.abs(np.mod(ang / (2 * math.pi) * 12 + 0.5, 1.0) - 0.5) > 0.36
    put(m, ring, "cr_rock")
    put(m, ring & (k % 3 == 1), "cr_rock2")
    put(m, ring & skin(ring), "cr_rock3")
    put(m, ring & edge, "cr_rim")
    put(m, ring & edge & (Z < 39.4) & (k % 2 == 0), "cr_glow3")
    put(m, ring & (r < 4.6), "cr_rim")
    put(m, ring & (r < 4.6) & (Z < 40.6), "cr_glow4")
    well = (r < 3.7) & (Z > 37) & (Z < 40)
    put(m, well, "cr_glow2")
    put(m, well & (r < 2.4), "cr_glow")
    # the face: a heavy plate with the slot in it, and jaw claws folded over the breath
    face = (X > 3) & (X < 7.0 - np.clip(AY - 2, 0, 9) * 0.6) & (AY < 5.4) & (Z > 28.6) & (Z < 37)
    put(m, face, "cr_rock")
    slot = face & (np.abs(Z - 34.0 - AY * 0.22) < 0.9) & (AY < 4.6)
    put(m, slot, "cr_glow2")
    put(m, slot & (AY > 1) & (AY < 3.4), "cr_glow")
    put(m, face & (AY < 0.9) & (Z > 32.6), "cr_rock2")
    brow = (X > 3) & (X < 8.0 - np.clip(AY - 2, 0, 9) * 0.55) & (AY < 6.2) & (Z > 35 + AY * 0.22) & (Z < 37.2 + AY * 0.22)
    put(m, brow, "cr_rock3")
    put(m, brow & (Z < 36 + AY * 0.22), "cr_rim")
    horn(m, ((3.6, 5.6, 31.6), (7.0, 5.0, 30.8), (8.6, 2.6, 29.0), (8.2, 0.8, 27.6)), 1.6, 0.6, lambda u: "cr_hide" if u < 0.5 else "cr_hide2")


def crab_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), "cr_char")
    belly = f.torso(13.4, 20, g=2) & (X > 0)                          # lapped bands of its underside
    band_ = np.floor((Z + AY * 0.3) / 2.2)
    put(m, belly, "cr_hide2")
    put(m, belly & (np.mod((Z + AY * 0.3) / 2.2, 1) < 0.46), "cr_rim")
    chest = f.torso(18.6, 27, g=3, gy=2) & (X > 0) & (Z > 19 + np.clip(3 - AY, 0, 9) * 0.5)
    basalt(m, chest, Y + 21.7, Z, 3.8, 0.22, 2)
    c = np.hypot(Y, Z - 22.4)                                         # the ember that won't go out, and what runs from it
    put(m, chest & (np.abs(AY - (Z - 22.4) * 0.9) < 0.6) & (Z > 22), "cr_glow2")
    put(m, chest & (np.abs(Z - 21.8 + AY * 0.35) < 0.5) & (AY < 5), "cr_glow3")
    core = f.torso(17, 27, g=4, gy=2) & (X > 4) & (c < 2.4)
    put(m, core, "cr_rim")
    put(m, core & (c < 1.7), "cr_glow2")
    put(m, core & (c < 0.9), "cr_glow")
    back = f.torso(16, 28, g=3, gy=2) & (X <= 0)
    basalt(m, back, Y + 22, Z + 1, 3.6, 0.1, 5)
    hump = (X < -4) & (X > -8.6 + np.abs(Z - 23) * 0.35) & (AY < 5.6 - np.abs(Z - 23) * 0.3) & (Z > 16) & (Z < 29)
    basalt(m, hump, Y + 22, Z + 1, 3.6, 0.0, 5)
    for y0, k in ((0.4, 0.0), (0.4, 0.55), (-0.4, -0.45)):            # lava running down from the neck
        run = hump & (np.abs(Y - y0 - (27 - Z) * k - np.sin(Z * 0.9) * 0.7) < 0.75) & (Z > 17)
        put(m, run, "cr_glow3")
        put(m, run & (Z > 21), "cr_glow2")
    belt(m, f, "cr_hide2", "cr_glow2", z0=13)
    for sg in (1, -1):                                                # three leg joints hung either side
        for k, y0 in enumerate((2.0, 4.6)):
            q = (X > 3.6) & (X < 6) & (np.abs(Y * sg - y0) < 1.15) & (Z < 14) & (Z > 8 + k * 1.4)
            put(m, q, "cr_hide")
            put(m, q & (Z < 9.4 + k * 1.4), "cr_bone3")


def crab_pad(m, f, y, z, sg, d):
    if sg > 0:                                                        # its crusher on the left shoulder, raised and open
        r = (np.abs(X) / 5.8) ** 2.4 + (np.abs(y - 9.2) / 5.4) ** 2.4 + (np.abs(z - 23.6) / 6.0) ** 2.4
        s = (r < 1) & (y > 4.6) & (z > 18.4)
        basalt(m, s, X + 22, z, 3.8, 0.14, 1)
        put(m, s & (z < 19.6), "cr_bone2")
        for pts, r0, r1 in (((( 0, 11.6, 25), (0.4, 15.0, 31), (0.8, 14.6, 37), (1.2, 10.6, 42)), 3.7, 0.8),
                            (((0.6, 8.4, 27), (1.4, 8.0, 31), (2.0, 8.6, 34.6), (2.4, 10.2, 37)), 2.3, 0.7)):
            q = curve(pts, 34)
            for i, c in enumerate(q):
                u = i / 33.0
                rr = r1 + (r0 - r1) * (1 - u) ** 0.75
                d2 = ((X - c[0]) / 1.12) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2
                b = d2 < rr * rr
                put(m, b, ("cr_rock", "cr_rock2", "cr_rock")[(i // 5) % 3] if u < 0.66 else ("cr_bone2" if u < 0.8 else "cr_bone"))
                if i % 5 == 0 and u < 0.62:
                    put(m, b & (np.abs(z - c[2]) < 0.6), "cr_glow3")
        put(m, (np.abs(X - 0.8) < 1.6) & (np.abs(y - 10.4) < 1.6) & (z > 26) & (z < 28) & (m.g != 0), "cr_glow3")
        put(m, (np.abs(X) < 1) & (y > 11) & (z > 20.6) & (z < 23.6), "orange", only_solid=True)
    else:                                                             # two slabs on the gun arm's side
        for z0, z1, y1 in ((18.6, 23.6, 10.4), (22, 28.8, 11.8)):
            r = (np.abs(X) / 5.6) ** 3 + (np.clip(y - 5, 0, 99) / (y1 - 5)) ** 3 + (np.clip(z - z1 + 4, 0, 99) / 4.0) ** 2.4
            low = z0 + np.abs(X) * 0.3
            s = (r < 1) & (y > 5) & (z > low)
            basalt(m, s, X + 22, z, 3.6, 0.12, 4)
            put(m, s & (z < low + 1), "cr_bone2" if z0 > 20 else "cr_rim")


def crab_arm(m, l):
    put(m, l.band(17, 26), "cr_hide2")
    s = l.band(11.8, 19, g=2 if l.side > 0 else 1)
    basalt(m, s, l.U + 21, l.Q, 3.4, 0.12, 2)
    put(m, s & (l.Q < 12.9), "cr_bone2")
    put(m, l.band(19, 20, g=1), "cr_glow4")
    put(m, l.band(9.9, 11.8), "cr_hide2")


def crab_leg(m, f, l, gap):
    put(m, l.band(1, 14.4) & gap, "cr_char")
    s = l.band(9.8, 14, g=1) & gap
    put(m, s, "cr_hide")
    put(m, s & (np.floor(l.Q) % 2 == 0), "cr_hide2")
    basalt(m, l.band(1, 8.4, g=1) & gap, l.W + 21, l.Q, 3.4, 0.0, 3)
    basalt(m, l.band(1, 7.6, g=2, u0=0) & gap & (np.abs(l.W) < 3), l.W + 22.7, l.Q + 1, 3.4, 0.12, 7)
    put(m, l.band(8.4, 9.6, g=1) & gap, "cr_glow4")
    k = l.band(7, 11.4, g=3, u0=1.0) & (np.abs(l.W) < 2.6 - np.abs(l.Q - 9.2) * 0.6) & gap
    put(m, k, "cr_rock3")
    put(m, k & (l.Q < 8), "cr_rim")
    put(m, f.boot(l, toe=3), "cr_rock2")
    put(m, f.boot(l, toe=3) & (X > l.foot[0] + 3.4) & (Z < 2), "cr_bone2")
    put(m, f.boot(l) & (Z < l.foot[2] + 1), "cr_rim")


# ----------------------------------------------------------------- stilt


def bark(m, s, a, b, k=1.0):
    """Old bark: ridges that run along b and wander, dark between them."""
    w = a * k + np.sin(b * 0.55) * 0.9 + np.sin(b * 0.23 + 2) * 0.8
    f = np.mod(w, 3.0)
    put(m, s, "sw_bark")
    put(m, s & (f < 1.0), "sw_bark2")
    put(m, s & (f > 2.2) & (grain(a / 2, b / 3, 1) > 0.7), "sw_bark3")
    put(m, s & (f < 1.0) & (grain(a, b / 3, 4) > 0.75), "sw_rim")


LEAVES = ("sw_leaf4", "sw_leaf2", "sw_leaf", "sw_leaf3", "sw_moss3")


def leaves(m, s, up, seed=0, bloom=0.985):
    """Foliage: clumps lit on top. up 0..1 is how high a cell sits in it."""
    n = grain(X / 1.6, Y / 1.6, Z / 1.6 + seed)
    k = np.clip((up * 3.2 + n * 2.2 - 0.6).astype(int), 0, 4)
    for i, c in enumerate(LEAVES):
        put(m, s & (k == i), c)
    put(m, s & (grain(X, Y, Z + seed, 2.3) > bloom), "sw_bloom")


def stilt_helm(m, d):
    """A stump split by lightning, six eyes in the split, its broken top
    left standing."""
    w = np.interp(Z, (28, 30, 35, 40), (4.6, 5.4, 5.6, 4.8))
    ang = np.arctan2(Y, X)
    r = np.hypot(X, Y)
    root = np.sin(ang * 5 + 0.6) * 0.45
    top = 40.6 + np.sin(ang * 3 + 1.0) * 1.6 + np.sin(ang * 7) * 1.0
    s = (r < w + root + np.clip(30 - Z, 0, 9) * 0.3) & (Z > 27.8) & (Z < top)
    bark(m, s, ang * 6 + 30, Z)
    put(m, s & (Z > top - 1.1) & (r > 3.4), "sw_wood")                 # fresh wood where it broke
    put(m, s & (Z > top - 2.4) & (r < 3.6), "sw_wood2")
    # brow and cheeks: two slabs of bark that close to a wedge
    x1 = np.interp(Z, (27.6, 30, 34, 38, 40), (5.6, 7.6, 7.4, 7.0, 5.4)) - AY * 0.5
    slab = (X > 1) & (X < x1) & (AY < np.interp(Z, (27.6, 31, 36, 40), (2.0, 4.4, 5.4, 4.2))) & (Z > 27.6) & (Z < 39.6)
    bark(m, slab, AY + 30, Z + AY)
    split = slab & (AY < np.interp(Z, (28, 31, 35, 37, 39), (0.4, 2.2, 4.3, 4.3, 2.0))) & (Z > 28.4) & (Z < 38.6) & (X > x1 - 1.6)
    put(m, split, 0)
    put(m, (X > 1) & (X < x1 - 1.5) & (AY < 4.4) & (Z > 28.4) & (Z < 38.6), "sw_deep")
    for y0, y1, z0, z1 in ((1, 3, 33, 35), (0, 1, 36, 37), (3, 4, 36, 37)):      # six eyes, two of them large
        e = (AY > y0) & (AY < y1) & (Z > z0) & (Z < z1) & (X > 3) & (X < 7)
        if y0 == 0:
            e = (AY > 1) & (AY < 2) & (Z > z0 + 1) & (Z < z1 + 1) & (X > 3) & (X < 7)
        put(m, e & ~((y1 == 3) & (AY < 2) & (Z > 34)), "sw_glow2", only_solid=True)      # the large ones frown
    # roots off the back, laid back over the skull like a crest
    horn(m, ((-2, 3.0, 38), (-5.4, 5.0, 42.4), (-8.6, 5.8, 43), (-10.6, 7.8, 45)), 1.6, 0.5, lambda u: "sw_bark" if u < 0.7 else "sw_bone2")
    horn(m, ((-2, 4.6, 36), (-5, 7.8, 38.4), (-8.4, 9.6, 38.6)), 1.3, 0.5, lambda u: "sw_bark2" if u < 0.6 else "sw_bone2")
    clump(m, (-4.6, 0, 40.4), 3.0, 1)


def clump(m, c, r, seed=0, flat=0.62):
    q = ((X - c[0]) ** 2 + (Y - c[1]) ** 2) / r ** 2 + ((Z - c[2]) / (r * flat)) ** 2 + (grain(X, Y, Z + seed) - 0.5) * 0.7
    leaves(m, q < 1, np.clip((Z - c[2]) / (r * flat) * 0.5 + 0.5, 0, 1), seed)


def stilt_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), "sw_rim")
    trunk = f.torso(14, 27, g=2) & (X > 0)
    bark(m, trunk, Y + np.sign(Y) * np.abs(Z - 20) * 0.35 + 30, Z)
    for a, b, c in (((6.0, 6.2, 26), (6.6, 2.4, 21), (5.4, 0.4, 14.6)), ((5.4, 6.4, 20), (5.6, 3.6, 17.6), (5.2, 0.8, 14))):
        horn(m, (a, b, c), 1.5, 0.9, lambda u: "sw_bark3" if u < 0.8 else "sw_ridge")      # roots that cross over the chest
    core = f.torso(18, 26, g=2) & (X > 3) & (AY < 1.9 - np.abs(Z - 22.6) * 0.42)
    put(m, core, "sw_glow2")
    put(m, core & (AY < 0.9) & (np.abs(Z - 22.6) < 1.2), "sw_glow")
    back = f.torso(14, 27, g=2) & (X <= 0)
    bark(m, back, Y + 30, Z)
    belt(m, f, "sw_rope", "sw_bone", z0=13)
    if hang("cape"):                                                  # a cloak of leaves, long on the left
        a = np.arctan2(Y, -X - 1)
        t = np.clip((27.5 - Z) / 23.0, 0, 1)
        y1 = 8.2 + 1.2 * t
        x = -5.4 - 2.2 * np.clip(t * 1.6, 0, 1) + np.clip(AY - 5, 0, 9) * 0.4
        scale = np.mod((Z + (np.floor((Y + 40) / 3) % 2) * 1.9) / 3.8, 1.0)
        hem = 5.0 + (2 - np.abs(np.mod(Y + 40, 4) - 2)) * 1.6 - Y * 0.32
        s = (AY < y1) & (Z > hem) & (Z < 27.5) & (np.abs(X - x + scale * 0.9) < 1.0)
        leaves(m, s, scale * 0.85, 3)
    clump(m, (-2.5, 5.4, 27.2), 4.0, 5)
    clump(m, (-2.5, -5.4, 27.2), 3.6, 8)
    clump(m, (-4.6, 0, 27.4), 3.8, 6)


def stilt_pad(m, f, y, z, sg, d):
    """The knee of a leg over each shoulder: bark, a pale joint, leaves out of it."""
    r = (np.abs(X) / 5.2) ** 2.2 + (np.abs(y - 6.4) / 5.6) ** 2.2 + (np.abs(z - 22.6) / 6.4) ** 2.2
    s = (r < 1) & (y > 4.8) & (z > 18.4 + np.abs(X) * 0.7)
    bark(m, s, X + 30, y + z)
    put(m, s & (z < 19.7 + np.abs(X) * 0.7), "sw_bone2")
    top = z > 25.2 + grain(X / 2, y / 2, 2) * 1.6
    leaves(m, (r < 1.25) & (y > 4.8) & top, np.clip((z - 25) / 4.0, 0, 1), 4 + sg)
    if sg > 0:
        put(m, (np.abs(X) < 1) & (y > 10.4) & (z > 21) & (z < 24), "orange", only_solid=True)


def stilt_arm(m, l):
    bark(m, l.band(12, 26), l.W + 30, l.Q)
    s = l.band(12, 19.4, g=1)
    bark(m, s, l.W + l.U + 30, l.Q)
    a = np.arctan2(l.W, l.U) / (2 * math.pi)
    put(m, l.band(12, 19.4, g=2) & (np.mod(l.Q / 5.0 + a, 1.0) < 0.24), "sw_ridge")      # a root wound up it
    put(m, l.band(19, 20.4, g=2, w0=-0.5), "sw_bone2")
    put(m, l.band(9.9, 11.8), "sw_rim")


def stilt_leg(m, f, l, gap):
    bark(m, l.band(1, 14.4) & gap, l.W + 30, l.Q)
    bark(m, l.band(9.6, 14, g=1, w0=-1) & gap, l.U + 30, l.Q)
    s = l.band(1, 8.4, g=1) & gap
    bark(m, s, l.W + l.U + 33, l.Q)
    a = np.arctan2(l.W, l.U) / (2 * math.pi)
    put(m, l.band(1, 8.4, g=2, u0=-1) & gap & (np.mod(l.Q / 6.0 - a, 1.0) < 0.2), "sw_ridge")
    k = l.band(7, 11.4, g=3, u0=1.0) & (np.abs(l.W) < 2.2 - np.abs(l.Q - 9.2) * 0.5) & gap
    put(m, k, "sw_bone2")
    put(m, k & (l.Q < 8.4), "sw_bone3")
    put(m, f.boot(l, toe=2), "sw_bark2")
    put(m, f.boot(l, toe=2) & (Z > 2.4), "sw_moss")
    put(m, f.boot(l) & (Z < l.foot[2] + 1), "sw_deep")
