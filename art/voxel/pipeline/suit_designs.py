"""Galaxy at Large SUIT DESIGNS: the armour sets that are one idea from head
to foot, drawn by hand instead of picked from the wardrobe in suits.py.

suits.py (helmet(), torso(), _pad()) hands over to HELM, BODY and PAD here for
every set they name, and keeps the shared undersuit, gauntlets, legs, belt and
cape. Run suits.py to build them. Same grid as suits.py: x forward, y left,
z up, head x, y -5..5, z 28..39, shoulders z 26, belt z 14..16, back x -5.

    drifter (key dockhand)  a freelancer's flight jacket and mirrored visor
    warden     a winged sentinel behind two tower shields
    vector     a jet: fin, intakes, swept wings and nozzles
    brace      a forklift you wear, crate and all
    aegis      an admiral: gold bearded mask, plumed tricorn, a round shield
    bulwark    a snapping turtle
    scrapmail  a junkyard knight: saw blades, mail and a road sign
    slagplate  a walking crucible, brimming with molten metal
    scav       a bone picker: vulture mask, feather ruff, finery made of finds
    colossus   a mine: drill, crusher rollers, one great lamp

"orange" is the player's colour on every piece.
"""
import os

import numpy as np

import suits as S
from figure import X, Y, Z, put

AY = np.abs(Y)
FX, FY, FZ = np.floor(X), np.floor(Y), np.floor(Z)


def b(x0, x1, y0, y1, z0, z1):
    return (X > x0) & (X < x1) & (Y > y0) & (Y < y1) & (Z > z0) & (Z < z1)


def bb(x0, x1, y0, y1, z0, z1):
    return (X > x0) & (X < x1) & (AY > y0) & (AY < y1) & (Z > z0) & (Z < z1)


def egg(c, r):
    return ((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2


def rows(m, x0, x1, top, art, mats, y0=None):
    """Paint a picture on a face looking along x: letters run from y left to right."""
    for r, row in enumerate(art):
        left = len(row) / 2 if y0 is None else y0
        for c, ch in enumerate(row):
            if ch != ".":
                put(m, b(x0, x1, left - c - 1, left - c, top - r - 1, top - r), mats[ch])


# ----------------------------------------------------------------- drifter


def drifter_helm(m, d):
    e = egg((0, 0, 33.8), (6.1, 5.6, 6.2))
    s = (e < 1) & (Z > 28)
    put(m, s, "atlas_cream")
    put(m, s & (Z < 30), "gunmetal2")
    put(m, s & (AY < 1) & (Z > 36), "orange")
    put(m, s & (AY > 2) & (AY < 3) & (Z > 36), "orange")
    v = (egg((0.6, 0, 33.8), (6.2, 5.4, 5.8)) < 1) & (X > 1.5) & (Z > 31) & (Z < 37)     # a mirrored visor
    put(m, v, "corv_gold")
    put(m, v & (Z < 33), "ochre2")
    put(m, v & (Y > 1) & (Y < 3) & (Z > 34) & (Z < 36), "ivory")
    put(m, (e < 1.12) & (X > 1) & (Z > 30.4) & (Z < 31.2), "gunmetal")
    put(m, bb(-2, 2, 5, 7, 31, 35), "gunmetal")                       # ear pods, a whip aerial
    put(m, bb(-1, 1, 6, 7.5, 32, 34), "orange")
    put(m, b(-2, -1, 5, 6, 35, 43), "steel")
    put(m, b(5, 7, -2, 2, 28, 30), "gunmetal")                        # a breather
    put(m, b(6, 7, -1, 1, 28, 29), "steel2")
    put(m, b(-7, -5, -3, 3, 30, 35), "gunmetal")                      # air unit behind, two dials
    put(m, b(-8, -6, -2, 0, 32, 34), "brass")
    put(m, b(-8, -6, 1, 2, 31, 34), "lamp_green")


def drifter_body(m, d, f, g):
    jacket, fur = d["main"], "fabric_oat2"
    put(m, f.torso(15, 27, g=1), jacket)
    put(m, f.torso(15, 16.9, g=1), "rusty")                           # its waistband
    put(m, f.torso(15, 27, g=1, x0=2, y0=-2, y1=1), "atlas_cream")     # shirt, a zip either side
    put(m, b(4, 5, 1, 2, 16, 26), "brass")
    put(m, b(4, 6, 2, 6, 20, 26) & ~b(5, 6, 5, 6, 20, 26), "steel")    # half a breastplate, strapped on
    put(m, b(5, 6, 2, 5, 20, 21), "gunmetal")
    put(m, b(5, 6, 3, 4, 22, 25), "orange")
    put(m, b(4, 6, -6, -3, 18, 21), "rusty")                          # chest pocket, a pen light
    put(m, b(5, 6, -5, -4, 21, 23), "lamp_amber")
    k = np.abs(Y * 0.9 + 21.5 - Z)
    put(m, (k < 1) & (np.abs(X) > 3) & (Z > 16) & (Z < 27) & (np.abs(X) < 5.2), "gunmetal2")
    a, c = np.abs(X) - 6, AY - 6                                       # fleece collar, open at the throat
    q = (a < 0) & (c < 0) & ~((a > -1) & (c > -1)) & (Z > 25) & (Z < 29) & ~((X > 1) & (AY < 1.5 + (28 - Z) * 0.3))
    q &= (Z > 26) | (X > -2)
    put(m, q & ~((a < -2) & (c < -2) & (Z < 27)), fur)
    put(m, q & (Z > 28) & (FX % 2 == 0), "atlas_cream2")
    rows(m, -6, -4, 24, ("T..IIII..T", "TT.IKIK.TT", "TTTIIIITTT", ".TT.II.TT.", "..T....T..", "...OOOO..."), {"I": "ivory", "K": "dark", "T": "atlas_cream2", "O": "orange"})


def drifter_pad(m, y, z, side, d):
    if side > 0:
        q = (np.abs(X) < 4) & (y > 5) & (y < 10) & (z > 23) & (z < 28) & ~((np.abs(X) > 3) & (y > 9)) & ~((z > 27) & ((y > 9) | (np.abs(X) > 3)))
        put(m, q, "steel")
        put(m, q & (z < 24), "gunmetal")
        put(m, q & (np.abs(X) < 1), "orange")
    else:
        q = np.hypot(X, z - 22.5)
        put(m, (q < 2.3) & (y > 8.5) & (y < 10), "orange")            # a squadron patch
        put(m, (q < 1.2) & (y > 8.5) & (y < 10), "ivory")


# ------------------------------------------------------------------ warden


def warden_helm(m, d):
    S.shell(m, "teal2")
    put(m, b(4, 6, -4, 4, 28, 38), "ivory")
    put(m, b(5, 6, -4, 4, 28, 29), "gold")
    put(m, b(5, 7, -4, 4, 32, 36), "gold")                            # the cross, framed
    put(m, b(5, 7, -2, 2, 28, 38), "gold")
    put(m, b(5, 7, -3.9, 3.9, 33, 35), "dark")
    put(m, b(5, 7, -1, 1, 29, 37), "dark")
    put(m, bb(6, 7, 1, 4, 33, 35), "teal_glow_dim")
    put(m, b(6, 7, -1, 1, 30, 36), "teal_glow_dim")
    put(m, b(-5, 5, -1, 1, 38, 40), "orange")
    put(m, b(5, 7, -1, 1, 37, 40), "gold")
    for sg in (1, -1):                                                 # wings off a gold boss
        y = Y * sg
        u = 2.0 - X                                                    # back from the temple
        top = np.interp(u, (0, 2, 5, 8, 11), (35, 41, 45, 46.5, 46))
        low = np.interp(u, (0, 3, 6, 9, 11), (32, 33.5, 36, 39, 42)) + (np.floor(u / 2) % 2) * 1.0
        w = (u > 0) & (u < 11) & (Z < top) & (Z > low) & (np.abs(y - 6.2 - np.clip(u - 2, 0, 9) * 0.12) < 0.95)
        put(m, w, "ivory")
        put(m, w & (Z < low + 2.2), "teal2")
        put(m, w & (np.abs(Z - (low + top) / 2) < 0.6) & (u > 3), "ivory2")
        put(m, w & (Z > top - 1.1), "gold")
        q = np.hypot(X, Z - 34)
        put(m, (q < 2.6) & (Y * sg > 5) & (Y * sg < 7.5), "gold")
        put(m, (q < 1.2) & (Y * sg > 6) & (Y * sg < 8.5), "teal")
    for i in range(3):                                                 # nape
        put(m, b(-6.5 - i, -3, -5, 5, 32 - i * 2 - 2, 32 - i * 2), "ivory" if i % 2 else "teal2")
        put(m, b(-6.5 - i, -5.5 - i, -5, 5, 30 - i * 2, 31 - i * 2), "gold")
    put(m, b(-6, -5, -1, 1, 32, 39), "gold")


def warden_body(m, d, f, g):
    put(m, f.torso(19, 27, g=1), "teal2")
    put(m, f.torso(16, 19, g=1), "ivory2")
    put(m, f.torso(16, 17, g=1) | f.torso(18, 19, g=1), "gunmetal")
    s = b(3, 6, -6, 6, 19, 27) & ~((X > 5) & ((AY > 5) | (Z > 26)))
    put(m, s, "teal2")
    put(m, s & (Z < 20 + AY * 0.4), "gold")
    put(m, b(3, 6, -6, 6, 26, 27), "gold")
    put(m, b(4, 7, -3, 3, 8, 25), "ivory")                            # a tabard with a gold sun
    put(m, b(4, 7, -3, 3, 8, 9) | (bb(4, 7, 2, 3, 8, 25)), "gold")
    rows(m, 6, 7, 25, ("O.OO.O", "..OO..", "OOTTOO", "OOTTOO", "..OO..", "O.OO.O"), {"O": "gold", "T": "teal_glow_dim"})
    a, c = np.abs(X) - 5, AY - 6
    put(m, (a < 0) & (c < 0) & ~((a > -1) & (c > -1)) & (Z > 26) & (Z < 28), "gold")


def warden_pad(m, y, z, side, d):
    q = (np.abs(X) < 4) & (y > 5) & (y < 10) & (z > 22) & (z < 28)
    put(m, q, "teal2")
    w = np.interp(z, (16, 21, 29, 32), (0.6, 4.6, 5.2, 4.0))           # a tower shield on each arm
    s = (np.abs(X) < w) & (y > 9) & (y < 11.5) & (z > 16) & (z < 32)
    put(m, s, "gold")
    put(m, s & (np.abs(X) < w - 1) & (z > 18) & (z < 31) & (y > 10), "ivory")
    put(m, s & (y > 10) & ((np.abs(X) < 1) | (np.abs(z - 26) < 1)) & (z > 18) & (z < 31) & (np.abs(X) < w - 1), "orange" if side > 0 else "teal2")
    put(m, (np.hypot(X, z - 26) < 1.7) & (y > 10) & (y < 12.6), "gold")


# ------------------------------------------------------------------ vector


def vector_helm(m, d):
    e = egg((-1.2, 0, 33.4), (7.6, 5.5, 6.0))
    s = (e < 1) & (Z > 28)
    put(m, s, "helix_white")
    put(m, s & (Z < 31.5), "hazard_k")
    v = s & (X > 1.0 - (Z - 34) * 0.5) & (Z > 31) & (Z < 36.5)          # wrap-round black glass
    put(m, v, "hazard_k")
    put(m, v & (Z > 33) & (Z < 34), "helix_cyan")
    put(m, b(4, 7.5, -1.5, 1.5, 28, 31), "helix_white")                # a wedge of a chin
    put(m, b(6, 7.5, -1, 1, 29, 30), "helix_cyan")
    top = np.interp(X, (-13, -9, -3, 2), (43, 44, 41, 38.5))            # the tail fin
    low = np.interp(X, (-13, -8, 2), (40.5, 36, 36))
    fin = (AY < 1) & (X > -13) & (X < 2) & (Z < top) & (Z > low)
    put(m, fin, "orange")
    put(m, fin & (Z > top - 1.2), "helix_white")
    put(m, fin & (X < -11), "helix_cyan")
    for sg in (1, -1):
        S.seg(m, (1, 5.5 * sg, 32), (-7, 7 * sg, 34.5), 1.2, "hazard_k")
        S.seg(m, (-5, 6.6 * sg, 34), (-9, 7.4 * sg, 35.5), 0.8, "helix_cyan")
    put(m, b(-9, -5, -3, 3, 29, 32), "hazard_k")
    put(m, bb(-9.5, -8, 1, 2.5, 30, 31.5), "cyan_dim")


def vector_body(m, d, f, g):
    put(m, f.torso(15, 27, g=1), "hazard_k")
    v = Z - 17 - AY * 0.9                                               # a white arrowhead of a breastplate
    s = b(3, 6.5, -6.5, 6.5, 17, 27) & (v > 0) & ~((X > 5) & (AY > 5))
    put(m, s, "helix_white")
    put(m, s & (v < 1.4), "helix_cyan")
    put(m, b(5, 7, -1, 1, 22, 26), "hazard_k")
    put(m, b(6, 7.5, -1, 1, 23, 25), "cyan_dim")
    put(m, bb(5, 6.2, 3, 5, 24, 25), "hazard_k")
    put(m, bb(-5, 3, 5.5, 7, 17, 19), "helix_cyan")
    S.rbox(m, -8, -4, 15, -4, 4, 27, "helix_white")                     # the pack: pod, nozzles, swept wings
    put(m, b(-9, -7, -1, 1, 16, 26), "hazard_k")
    put(m, b(-9, -8, -0.9, 0.9, 18, 24), "cyan_dim")
    for sg in (1, -1):
        y = Y * sg
        q = np.hypot(X + 7.5, y - 4.5)
        put(m, (q < 2.4) & (Z > 11) & (Z < 23), "hazard_k")
        put(m, (q < 2.4) & (((Z > 20) & (Z < 21)) | (Z < 12) & (Z > 11)), "steel")
        put(m, (q < 1.5) & (Z > 10) & (Z < 12), "engine_ring")
        lo = 21 + (y - 3) * 0.95
        hi = 27 + (y - 3) * 0.75
        w = (y > 3) & (y < 15) & (Z > lo) & (Z < hi) & (X > -9.4) & (X < -7.6)
        put(m, w, "helix_white")
        put(m, w & (Z < lo + 1.5), "hazard_k")
        put(m, w & (y > 12), "helix_cyan")
        put(m, w & (y > 6) & (y < 8), "orange")


def vector_pad(m, y, z, side, d):
    e = ((X + 1) / 6.6) ** 2 + ((y - 7.8) / 3.4) ** 2 + ((z - 25) / 3.6) ** 2   # an intake on each shoulder
    put(m, e < 1, "helix_white")
    put(m, (e < 1) & (z < 23.5), "hazard_k")
    q = np.hypot(y - 7.8, z - 25)
    put(m, (e < 1.5) & (q < 2.9) & (X > 2.5) & (X < 4.6), "helix_cyan")
    put(m, (q < 1.9) & (X > 2.5) & (X < 5), "hazard_k")
    put(m, (e < 1) & (z > 27) & (X < 1) & (y > 7) & (y < 9), "orange")


# ------------------------------------------------------------------- brace


def brace_helm(m, d):
    S.rbox(m, -5, -5, 28, 5, 5, 38, "blue2")
    put(m, b(-4, 4, -3, 3, 37, 39), "orange")
    put(m, b(4, 7, -5, 5, 29, 38) & ~((X > 6) & ((AY > 4) | (Z > 37))), "gunmetal")
    put(m, b(6, 8, -4, 4, 31, 37), "atlas_cream")                      # one wide lit window
    put(m, b(6, 8, -3, 3, 32, 36), "window")
    put(m, b(7, 8, -3, 3, 33.9, 34.6) | b(7, 8, -0.5, 0.5, 32, 36), "gunmetal2")
    put(m, bb(5, 7, 1, 4, 28, 30), "dark")
    for sg in (1, -1):                                                  # a roll cage
        y0, y1 = sorted((5 * sg, 6.5 * sg))
        for q in (b(-7, 8, y0, y1, 39, 40.5), b(6.6, 8, y0, y1, 30, 40), b(-7, -5.6, y0, y1, 28, 40), b(-7, 8, y0, y1, 29, 30.2)):
            put(m, q, "atlas_cream")
    for x in (-7, -1, 6.6):
        put(m, b(x, x + 1.4, -6, 6, 39, 40.5), "atlas_cream")
    put(m, b(-6.5, -4, -4, 4, 29, 36), "gunmetal")
    for z in (30, 32, 34):
        put(m, b(-7, -6, -3, 3, z, z + 1), "dark")


def brace_body(m, d, f, g):
    put(m, f.torso(15, 27, g=1), "blue2")
    put(m, f.torso(15, 27, g=1) & (FZ % 4 == 0), "corv_navy")
    fr = "atlas_cream"
    put(m, bb(3, 6.5, 3.6, 5.6, 13, 27), fr)                            # the frame, uprights and yoke
    put(m, b(3, 6.5, -6, 6, 24, 26.5), fr)
    put(m, b(4, 6.5, -6, 6, 17, 18.6), "gunmetal")
    for y in (4.6, -4.6):
        for z in (15, 21, 25):
            put(m, (np.hypot(Y - y, Z - z - 0.3) < 0.9) & (X > 5) & (X < 7.5), "gunmetal")
    q = np.hypot(Y, Z - 21.2)
    put(m, (q < 2.9) & (X > 4) & (X < 7), "gunmetal")                   # a load dial
    put(m, (q < 2.1) & (X > 5) & (X < 8), "stencil")
    put(m, b(6, 8.5, -0.5, 0.5, 21, 23) | b(6, 8.5, -0.5, 1.5, 20.6, 21.6), "war_red")
    for sg in (1, -1):                                                  # the mast, its tines and a crate
        y0, y1 = sorted((3.5 * sg, 5.5 * sg))
        put(m, b(-8, -5, y0, y1, 11, 38), fr)
        put(m, b(-9, -7, y0 + 0.5, y1 - 0.5, 11, 38), "gunmetal")
        put(m, b(-14, -7, y0, y1, 14, 15.5), "steel")
        put(m, (np.hypot(X + 6.5, Y - 4.5 * sg) < 1.6) & (Z > 37.5) & (Z < 40), "lamp_amber" if sg > 0 else "gunmetal")
    put(m, b(-8, -5, -5, 5, 34, 36) | b(-8, -5, -5, 5, 25, 26.5), fr)
    cr = b(-13, -8, -6, 6, 15, 24)
    put(m, cr, "wood_warm")
    edge = ((X < -12) | (X > -9)).astype(int) + (AY > 5) + ((Z < 16) | (Z > 23))
    put(m, cr & (edge > 1), "wood_warm2")
    put(m, cr & (np.abs(AY - 3) < 0.6), "orange")
    rows(m, -13, -12, 22, (".II.", "IIII", ".II.", ".II."), {"I": "stencil"})


def brace_pad(m, y, z, side, d):
    put(m, (np.abs(X) < 3) & (y > 5) & (y < 10) & (z > 24) & (z < 28), "blue2")
    q = np.hypot(X, z - 26)
    put(m, (q < 3.6) & (y > 9) & (y < 11), "atlas_cream")                 # a gear and a ram down the arm
    put(m, (q > 2.7) & (q < 4.4) & (y > 9) & (y < 11) & (np.floor(np.arctan2(z - 26, X) * 8 / np.pi) % 2 == 0), "atlas_cream")
    put(m, (q < 1.6) & (y > 10) & (y < 12), "orange" if side > 0 else "gunmetal")
    r = np.hypot(X, y - 11.2)
    put(m, (r < 1.1) & (z > 13) & (z < 24), "steel")
    put(m, (r < 1.8) & (z > 17) & (z < 23), "gunmetal")
    put(m, (np.abs(X) < 2) & (y > 9) & (y < 12) & (z > 12.5) & (z < 14.5), "atlas_cream")


# ------------------------------------------------------------------- aegis


def aegis_helm(m, d):
    S.shell(m, "ivory")
    put(m, b(4, 6, -4, 4, 28, 37), "gold")                              # a gold face
    put(m, bb(5, 6, 1, 4, 33, 35), "dark")
    put(m, bb(5, 6, 1, 3, 33, 34), "teal_glow_dim")
    for k in range(4):
        put(m, bb(5, 7, k, k + 1, 35 + k * 0.4, 36 + k * 0.4), "gold2")
    put(m, b(5, 7.5, -1, 1, 32, 36), "gold")
    put(m, bb(5, 7.5, 0, 3, 30.6, 32), "ivory")                         # powdered moustache and beard
    put(m, bb(4.5, 7, 3, 5, 31, 33), "ivory")
    put(m, b(5, 6.5, -1, 1, 30, 30.8), "dark")
    be = (X > 4) & (X < 7.5) & (AY < np.interp(Z, (23, 26, 30), (0.9, 3, 4))) & (Z > 23) & (Z < 30)
    put(m, be, "ivory")
    put(m, be & (FY % 2 == 0), "ivory2")
    put(m, b(4.5, 8, -2, 2, 25, 26), "gold")
    S.tricorn(m, "corv_navy", "gold", z=37, badge=False)
    q = np.hypot(Y - 4, Z - 41)
    put(m, (q < 2.2) & (X > 4) & (X < 7), "orange")                     # a cockade
    put(m, (q < 1) & (X > 5) & (X < 8), "gold")
    pts = ((1, 6, 41), (-2, 7.5, 46), (-7, 7.5, 48), (-12, 6.5, 45), (-14, 6, 40))   # an ostrich plume
    for i, (p, q_) in enumerate(zip(pts, pts[1:]) if "plume" not in S.LEFT_OFF else ()):
        S.seg(m, p, q_, (1.4, 2.2, 2.3, 1.6)[i], "war_red")
        S.seg(m, (p[0], p[1], p[2] + 0.8), (q_[0], q_[1], q_[2] + 0.8), 0.9, "red")
    put(m, b(-8, -5, -1, 1, 24, 36), "ivory")                           # the queue in its bow
    put(m, b(-8.5, -6, -3, 3, 32, 34), "orange")


def aegis_body(m, d, f, g):
    put(m, f.torso(15, 27, g=2), "corv_navy")
    s = b(3, 7, -5, 5, 16, 27) & ~((X > 6) & (AY > 4))
    put(m, s, "ivory")
    put(m, bb(3, 7, 5, 7, 18, 27), "corv_navy")
    put(m, bb(5, 7.5, 4, 5, 16, 27), "gold")                            # the coat's edge, frogging, buttons
    for z in (17, 19.5, 22, 24.5):
        put(m, bb(6, 7.5, 0.8, 4, z, z + 1), "gold")
        put(m, b(6, 8, -0.8, 0.8, z, z + 1), "gold2")
    for i, c in enumerate(("war_red", "teal", "opt_yellow")):            # medals
        put(m, b(6.5, 8, -6.4 + i * 1.1, -5.4 + i * 1.1, 23, 25), c)
        put(m, b(6.5, 8, -6.4 + i * 1.1, -5.4 + i * 1.1, 21.8, 23), "gold")
    k = np.abs(Y * 0.9 - 21.5 + Z)
    put(m, f.torso(16, 27, g=3) & (k < 1.4) & (X > 0), "orange")          # a sash of office
    S.collar(m, "corv_navy", "gold", z1=30)


def aegis_pad(m, y, z, side, d):
    if side < 0:
        q = (np.abs(X) < 5) & (y > 5) & (y < 12) & (z > 25) & (z < 29) & ~((np.abs(X) > 4) & (y > 11))
        put(m, q, "gold")
        put(m, q & (z > 28) & (np.abs(X) < 3) & (y < 10), "corv_navy")
        put(m, (np.abs(X) < 5) & (y > 10) & (y < 12) & (z > 21) & (z < 26) & (FX % 2 == 0), "gold")
        put(m, (np.abs(X) > 4) & (np.abs(X) < 5) & (y > 6) & (y < 12) & (z > 22) & (z < 26) & (np.floor(y) % 2 == 0), "gold")
        return
    q = np.hypot(X, z - 23.5)                                           # the shield
    put(m, (np.abs(X) < 4) & (y > 5) & (y < 11) & (z > 22) & (z < 28), "corv_navy")
    put(m, (q < 7.6) & (y > 10) & (y < 12), "gold")
    put(m, (q < 6.4) & (y > 11) & (y < 13), "ivory")
    put(m, (q < 4.6) & (y > 11) & (y < 13), "corv_navy")
    th = np.arctan2(z - 23.5, X)
    put(m, (q < 2.4 + 2.0 * np.cos(5 * (th - np.pi / 2))) & (y > 11) & (y < 14), "gold")
    put(m, (q > 5) & (q < 6) & (np.floor(th * 6 / np.pi) % 2 == 0) & (y > 12) & (y < 13), "orange")


# ----------------------------------------------------------------- bulwark


def bulwark_helm(m, d):
    e = egg((-0.5, 0, 33), (6.2, 5.8, 5.6))
    s = (e < 1) & (Z > 27)
    put(m, s, "atlas_green2")
    put(m, s & (Z > 35.5), "atlas_green")
    top = np.interp(X, (4, 9), (35.5, 32.5))                            # a snapping beak
    put(m, (X > 3) & (X < 9) & (AY < np.interp(X, (4, 9), (4.2, 1.2))) & (Z > 31) & (Z < top), "atlas_cream")
    put(m, b(8, 9.5, -1, 1, 29, 33), "atlas_cream")
    put(m, (X > 3) & (X < 7.5) & (AY < np.interp(X, (4, 8), (4, 2))) & (Z > 28) & (Z < 30), "atlas_cream2")
    put(m, (X > 3) & (X < 7) & (AY < 3.6) & (Z > 30) & (Z < 31), "dark")
    for sg in (1, -1):
        put(m, (egg((3.6, 3.6 * sg, 36), (2.6, 1.9, 1.7)) < 1), "atlas_green")   # hooded eyes
        put(m, (egg((4.8, 3.8 * sg, 35.4), (1.7, 1.4, 1.1)) < 1), "lamp_amber")
        put(m, b(5.4, 7, min(3 * sg, 5 * sg), max(3 * sg, 5 * sg), 36, 37), "atlas_green2")
    put(m, s & (AY < 1) & (Z > 36), "orange")
    for i, z in enumerate((38, 35, 32)):
        put(m, b(-7.6 + (i == 0) * 1.6, -5 + (i == 0) * 2, -1, 1, z - 1, z + 1.4), "atlas_cream")
    for i in range(3):                                                   # folds of the neck
        put(m, (np.maximum(np.abs(X), AY) < 5.5) & (Z > 26 + i) & (Z < 26.9 + i) & (X < 3), "olive2" if i % 2 else "atlas_green2")


def bulwark_body(m, d, f, g):
    put(m, f.torso(14, 27, g=2), "atlas_green2")
    pl = b(3, 7, -6, 6, 15, 27) & ~((X > 6) & (AY > 5))                   # the pale belly plates
    put(m, pl, "atlas_cream")
    put(m, pl & ((AY < 0.6) | (FZ % 4 == 2)), "atlas_cream2")
    put(m, pl & (AY < 0.6) & (FZ % 4 == 2), "olive2")
    put(m, bb(4, 7, 5, 7, 15, 27), "atlas_green")
    e = egg((-3.5, 0, 21), (8.6, 10.2, 10.6))                             # the shell
    s = (e < 1) & (X < -3)
    put(m, s, "atlas_green")
    r = np.sqrt((Y / 10.2) ** 2 + ((Z - 21) / 10.6) ** 2)
    th = np.arctan2(Z - 21, Y)
    seam = (np.abs(r - 0.4) < 0.06) | ((r > 0.4) & (r < 0.84) & (np.abs(((th / (np.pi / 3)) % 1) - 0.5) < 0.07 / np.maximum(r, 0.3)))
    shell_ = s & (egg((-3.5, 0, 21), (7.2, 8.8, 9.2)) > 1)
    put(m, shell_ & seam, "olive2")
    put(m, s & (r > 0.84), "atlas_cream")                                 # its rim
    put(m, (r < 0.16) & (X < -9) & (e < 1.2), "orange")                   # a boss in the middle


def bulwark_pad(m, y, z, side, d):
    e = (X / 5.8) ** 2 + ((y - 8) / 4.8) ** 2 + ((z - 24.5) / 5.4) ** 2
    s = (e < 1) & (z > 21) & (y > 4.5)
    put(m, s, "atlas_green")
    put(m, s & (z < 22.5), "atlas_cream")
    put(m, s & (np.abs(X) > 2) & (np.abs(X) < 3) & (z > 22.5), "atlas_green2")
    for x, h in ((0, 32.5),):
        put(m, (np.hypot(X - x, y - 8.5) < np.interp(z, (28, h), (2.2, 0.6))) & (z > 27) & (z < h), "atlas_cream")
    put(m, s & (np.abs(X) < 1) & (y > 11), "orange")


# --------------------------------------------------------------- scrapmail


def _saw(m, r, t, on, rad, mat="steel", teeth=14):
    """A toothed blade, r and t its polar coordinates."""
    saw_ = rad - 1.5 + 1.5 * ((t * teeth / (2 * np.pi)) % 1)
    put(m, on & (r < saw_), mat)
    put(m, on & (r < saw_) & (r > rad - 2.3), "bare_metal")


def scrapmail_helm(m, d):
    r = np.hypot(X, Y)
    s = (r < 5.8) & (Z > 27.5) & (Z < 39)
    put(m, s, "gunmetal")
    put(m, s & (Z > 37.5), "steel2")
    put(m, (r < 6.4) & ((np.abs(Z - 38) < 0.7) | (np.abs(Z - 28.2) < 0.8)), "brass")
    put(m, (r < 6.6) & (X > 3) & (AY < 1) & (Z > 28) & (Z < 38), "brass")   # the cross
    put(m, (r < 6.6) & (X > 2) & (Z > 32.5) & (Z < 36), "brass")
    put(m, (r < 6.8) & (X > 2) & (AY > 0.9) & (AY < 4.3) & (Z > 33.4) & (Z < 35), "furnace")
    for y in (-3, 2):
        for z in (29, 31):
            put(m, (r < 6.4) & (X > 3) & (Y > y) & (Y < y + 1) & (Z > z) & (Z < z + 1), "dark")
    q, t = np.hypot(X + 0.5, Z - 38), np.arctan2(Z - 38, X + 0.5)            # half a saw blade for a crest
    _saw(m, q, t, (AY < 0.9) & (Z > 38), 8.5)
    put(m, (q < 2.6) & (AY < 1.6) & (Z > 38), "orange")
    ma = (r < 6.6) & (X < -1.5) & (Z > 25.5) & (Z < 32)                      # mail over the nape
    put(m, ma, "steel2")
    put(m, ma & ((FX + FY + FZ) % 2 == 0), "gunmetal2")
    put(m, (r < 6.4) & (X < 0) & (np.abs(Z - 34.5) < 0.9), "rust2")


def scrapmail_body(m, d, f, g):
    t = f.torso(11, 27, g=1)
    put(m, t, "steel2")
    put(m, t & ((FX + FY + FZ) % 2 == 0), "gunmetal")
    put(m, t & (Z < 12) & (FY % 2 == 0), "brass")
    q = np.maximum(np.maximum(AY, np.abs(Z - 21.5)), (AY + np.abs(Z - 21.5)) * 0.72)
    put(m, (q < 5.6) & (X > 3) & (X < 6), "stencil")                          # a road sign for a breastplate
    put(m, (q < 4.7) & (X > 4) & (X < 6.5), "war_red")
    put(m, b(5, 7, -3.4, 3.4, 20.7, 22.3), "stencil")
    for sg in (1, -1):
        S.seg(m, (4.5, 5 * sg, 26), (4.5, 6 * sg, 28), 0.8, "steel")
        put(m, bb(5, 7, 3, 4, 24.4, 25.4), "gunmetal2")
    S.rbox(m, -7, -5, 17, -4, 5, 27, "rust2")                                 # a hatch on the back, chained shut
    put(m, b(-7, -4, -5, 5, 21.5, 22.5) | b(-7, -4, -5, 5, 17, 18), "brass")
    for sg in (1, -1):
        k = np.abs((Z - 22) - Y * sg * 0.95)
        c = (k < 0.9) & (X > -8.4) & (X < -6) & (AY < 5.4)
        put(m, c, "steel")
        put(m, c & (FY % 2 == 0), "gunmetal2")
    put(m, (np.hypot(Y, Z - 22) < 2) & (X > -9.4) & (X < -7), "orange")
    put(m, b(-9.6, -8, -0.5, 0.5, 21, 22.4), "dark")


def scrapmail_pad(m, y, z, side, d):
    q = (np.abs(X) < 4) & (y > 5) & (y < 10) & (z > 21) & (z < 28) & ~((np.abs(X) > 3) & (y > 9))
    put(m, q, "rust2")
    put(m, q & (z < 22), "wood_warm2")
    r, t = np.hypot(X, z - 26), np.arctan2(z - 26, X)
    _saw(m, r, t, (y > 9) & (y < 10.6), 7.4)
    put(m, (r < 2.4) & (y > 9) & (y < 12), "brass")
    put(m, (r < 1.1) & (y > 11) & (y < 13), "orange" if side > 0 else "gunmetal2")


# --------------------------------------------------------------- slagplate


def _drips(m, on, z1, seed, mats=("furnace", "ember")):
    """Runs of molten metal down a wall from height z1."""
    n = (np.floor(X) * 7 + np.floor(Y) * 13 + seed) % 11
    run = np.where(n < 3, 6.5, np.where(n < 5, 3.5, np.where(n < 6, 1.5, 0)))
    put(m, on & (Z < z1) & (Z > z1 - run), mats[1])
    put(m, on & (Z < z1) & (Z > z1 - run * 0.4), mats[0])


def slagplate_helm(m, d):
    r = np.hypot(X, Y)
    wide = np.interp(Z, (28, 32, 38, 41), (4.6, 5.6, 6.0, 6.8))                # a crucible, tapering to its foot
    s = (r < wide) & (Z > 28) & (Z < 41)
    put(m, s, "gunmetal")
    put(m, s & (Z > 39.5), "steel2")
    put(m, (r < 5.2) & (Z > 38) & (Z < 40.4), "furnace")
    put(m, (r < 5.2) & (Z > 39.6) & (Z < 40.4) & ((FX * 3 + FY * 5) % 7 < 2), "ember")
    put(m, (np.hypot(X - 1, Y) < 1.8) & (Z > 39.6) & (Z < 40.4), "molten")
    put(m, (r < 5.4) & (Z > 40.4) & (Z < 41), 0)
    sk = s & (r > wide - 1.3) & (r > 4)
    put(m, b(5, 8.5, -1.4, 1.4, 39.5, 41), "furnace")                           # the lip it pours from
    put(m, b(5.4, 8, -1.4, -0.4, 36, 40), "furnace")
    _drips(m, sk & ((X < 2) | (AY > 4)), 39.6, 4)
    put(m, (r < wide + 0.7) & (Z > 35.8) & (Z < 37) & (X > 0), "gunmetal2")     # an iron brow over two slits
    for k in range(4):
        put(m, (r < wide + 0.6) & (X > 2) & (AY > 0.9 + k * 0.8) & (AY < 1.8 + k * 0.8) & (Z > 33.2 + k * 0.4) & (Z < 34.6 + k * 0.4), "furnace")
    put(m, b(4, 6.8, -3, 3, 28, 32), "gunmetal2")
    for y in (-2.4, -0.4, 1.6):
        put(m, b(5, 7, y, y + 0.9, 28.6, 31.4), "furnace")
    for sg in (1, -1):                                                         # trunnions
        q = np.hypot(X, Z - 35)
        put(m, (q < 2.2) & (Y * sg > 5) & (Y * sg < 8), "rust2")
        put(m, (q < 1.2) & (Y * sg > 7) & (Y * sg < 8.6), "orange")


def slagplate_body(m, d, f, g):
    put(m, f.torso(15, 27, g=2), "gunmetal")
    put(m, f.torso(15, 27, g=2) & (FZ % 5 == 0), "gunmetal2")
    arch = lambda w, z1: (AY < w) & (Z > 16) & (Z < z1) & ((Z < z1 - w) | (np.hypot(Y, Z - (z1 - w)) < w))
    put(m, arch(6, 27) & (X > 3) & (X < 6.5), "rust2")                           # the furnace door, wide open
    put(m, arch(4.6, 25.8) & (X > 4) & (X < 7), "ember")
    put(m, arch(3.2, 22.6) & (X > 5) & (X < 7), "furnace")
    for y in (-3.4, -1.2, 1.0, 3.2):
        put(m, arch(5, 26) & (X > 6) & (X < 8) & (Y > y - 0.5) & (Y < y + 0.5), "gunmetal2")
    put(m, b(4, 8.5, -6, 6, 15.4, 17), "gunmetal2")
    put(m, bb(5, 8.5, 0.6, 5.4, 15.8, 16.6), "ember")
    S.rbox(m, -8, -5, 14, -4, 5, 26, "gunmetal2")                                # stoked from behind: two stacks and a hatch
    put(m, b(-9, -7, -2.6, 2.6, 17, 23), "rust2")
    put(m, b(-9.4, -8, -1.8, 1.8, 18, 22), "furnace")
    for z in (18.6, 20.4):
        put(m, b(-10, -8, -1.8, 1.8, z, z + 0.9), "gunmetal")
    for sg in (1, -1):
        q = np.hypot(X + 7.5, Y - 5.4 * sg)
        put(m, (q < 2.5) & (Z > 13) & (Z < 41), "gunmetal")
        for z in (18, 26, 34):
            put(m, (q < 2.9) & (Z > z) & (Z < z + 1.4), "rust2")
        put(m, (q < 3.1) & (Z > 39) & (Z < 41.5), "gunmetal2")
        put(m, (q < 1.9) & (Z > 39) & (Z < 42), "ember")
        put(m, (q < 1.0) & (Z > 41) & (Z < 44), "furnace")


def slagplate_pad(m, y, z, side, d):
    r = np.hypot(X, y - 8.2)
    wide = np.interp(z, (21, 24, 29), (2.6, 4.4, 5.2))                            # a ladle on each shoulder
    s = (r < wide) & (z > 21) & (z < 29.5)
    put(m, s, "gunmetal")
    put(m, s & (z > 28), "rust2")
    put(m, (r < 4.0) & (z > 27) & (z < 29), "furnace")
    put(m, (r < 4.0) & (z > 27) & (z < 29) & ((np.floor(X) + np.floor(y) * 2) % 5 < 2), "ember")
    put(m, (r < 4.0) & (z > 29) & (z < 30), 0)
    n = (np.floor(X) * 5 + np.floor(y) * 3) % 7
    put(m, s & (r > wide - 1.4) & (z < 28.4) & (z > 28.4 - np.where(n < 2, 4.5, np.where(n < 3, 2.5, 0))), "ember")
    put(m, s & (np.abs(X) < 1) & (y > 11) & (z < 26), "orange")


# ---------------------------------------------------------------- colossus


def colossus_helm(m, d):
    S.shell(m, "opt_iron", top=38)
    put(m, b(3, 6, -5, 5, 28, 38), "opt_iron2")
    q = np.hypot(Y, Z - 33.4)
    put(m, (q < 5) & (X > 4) & (X < 7), "opt_yellow")                             # one lamp for a face
    put(m, (q < 5) & (q > 3.9) & (X > 6) & (X < 7) & (np.floor(np.arctan2(Z - 33.4, Y) * 6 / np.pi) % 2 == 0), "hazard_k")
    put(m, (q < 3.9) & (X > 5) & (X < 8), "gunmetal2")
    put(m, (q < 3.0) & (X > 7) & (X < 9), "window")
    put(m, (q < 1.7) & (X > 8) & (X < 9), "lamp_amber")
    put(m, (q < 3.9) & (X > 7) & (X < 9.4) & ((AY < 0.5) & (Z > 33)), "gunmetal2")
    put(m, (q < 5.4) & (Z > 36.6) & (X > 5) & (X < 10), "opt_yellow")
    put(m, bb(-3, 3, 5, 7, 29, 36), "opt_yellow")
    put(m, bb(-2, 2, 6, 8, 30, 35), "opt_iron2")
    put(m, bb(-1, 1, 7, 8.6, 31.5, 33.5), "orange")
    put(m, b(-4, 4, -2, 2, 37, 39.5), "opt_iron2")
    put(m, bb(-3, 3, 0, 2, 38.6, 40) & (FX % 2 == 0), "opt_yellow")
    put(m, b(-7, -4, -4, 4, 28, 37), "opt_iron2")
    for z in (29, 31, 33, 35):
        put(m, b(-8, -6, -3, 3, z, z + 1), "steel2")
    put(m, bb(-8, -4, 3, 4.5, 28, 37), "opt_yellow")


def colossus_body(m, d, f, g):
    put(m, f.torso(15, 27, g=2), "opt_iron")
    put(m, f.torso(15, 19, g=2), "opt_iron2")
    fr = b(3, 8, -7, 7, 16, 28) & ~((X > 7) & (AY > 6))
    put(m, fr, "opt_yellow")
    put(m, fr & (AY > 5.6) & ((FX + FZ) % 4 < 2), "hazard_k")
    put(m, b(5, 8.5, -5.4, 5.4, 17.4, 26.6), "dark")                              # a crusher: two toothed rollers
    for zc, sh in ((19.6, 0), (24.4, 1)):
        q, t = np.hypot(X - 6.6, Z - zc), np.arctan2(Z - zc, X - 6.6)
        rad = 2.0 + 0.9 * ((np.floor(t * 4 / np.pi) + np.floor((Y + 20) / 2) + sh) % 2)
        put(m, (q < rad) & (AY < 5.4), "steel2")
        put(m, (q < rad) & (q > 1.9) & (AY < 5.4), "bare_metal")
    put(m, b(6, 8.4, -4, 4, 21.7, 22.4) & (FY % 3 == 0), "teal_glow_dim")            # ore going through it
    S.engine(m, d, 2)


def colossus_pad(m, y, z, side, d):
    q = (np.abs(X) < 5) & (y > 5) & (y < 12) & (z > 21) & (z < 29) & ~((np.abs(X) > 4) & (y > 11))
    put(m, q, "opt_iron")
    put(m, q & (z < 23), "opt_yellow")
    if side > 0:                                                                   # a drill
        r, t = np.hypot(X, y - 8.6), np.arctan2(y - 8.6, X)
        put(m, (r < 5.6) & (z > 27) & (z < 30), "opt_yellow")
        cone = (r < np.interp(z, (30, 44), (5.0, 0.6))) & (z > 30) & (z < 44)
        put(m, cone, "steel2")
        tw = ((t / np.pi + (z - 30) * 0.22) % 1) < 0.45
        put(m, (r < np.interp(z, (30, 44), (5.9, 1.0))) & (z > 30) & (z < 43) & tw, "bare_metal")
    else:                                                                          # and the chute that feeds it
        put(m, q & (z > 23) & ((np.floor(X) + np.floor(z)) % 6 < 3) & (y > 11), "hazard")
        put(m, (np.abs(X) < 3) & (y > 6) & (y < 11) & (z > 28) & (z < 31), "opt_yellow")
        put(m, (np.abs(X) < 2) & (y > 7) & (y < 10) & (z > 29) & (z < 31), "dark")
        put(m, (np.abs(X) < 1) & (y > 11) & (y < 12.6) & (z > 24) & (z < 27), "orange")


# -------------------------------------------------------------------- scav


def picker_helm(m, d):
    s = (egg((-0.5, 0, 33.6), (5.6, 5.4, 6.0)) < 1) & (Z > 27.5)
    put(m, s, "wood_warm")                                               # a stitched leather hood, bald as a vulture
    put(m, s & (AY < 0.6) & (Z > 35) & (FX % 2 == 0), "atlas_cream2")
    put(m, s & (Z < 30), "wood_warm2")
    put(m, s & (np.abs(Z - 34) < 1.1), "rusty")
    top = np.interp(X, (3, 7, 10, 13), (35.4, 34.4, 32.6, 29.6))          # the great hooked beak, a bone mask
    low = np.interp(X, (3, 7, 10, 11, 13), (29.4, 30, 29.4, 27, 25.6))
    wide = np.interp(X, (3, 7, 10, 13), (3.4, 2.2, 1.6, 0.9))
    k = (X > 3) & (X < 13) & (Z < top) & (Z > low) & (AY < wide)
    put(m, k, "ivory")
    put(m, k & (X > 10), "gunmetal2")
    put(m, k & (np.abs(Z - np.interp(X, (3, 10), (31, 30.6))) < 0.5) & (X < 10), "wood_warm2")
    put(m, k & (X > 6) & (X < 8) & (Z > 32) & (AY > 1), "dark")
    for sg in (1, -1):                                                     # goggles
        q = np.hypot(Y - 3.4 * sg, Z - 34.6)
        put(m, (q < 2.5) & (X > 2) & (X < 6.4), "brass")
        put(m, (q < 1.7) & (X > 5) & (X < 7.2), "green_glow_dim")
        put(m, (q < 2.7) & (Z > 36) & (X > 3) & (X < 7), "rusty")
    for i, (x, z, h) in enumerate(((-1, 38, 44), (-3, 37, 43.5), (-5, 35.5, 41)) if "plume" not in S.LEFT_OFF else ()):   # three feathers in the strap
        S.seg(m, (x, 1.5 - i * 1.5, z), (x - 3.5, 2.2 - i * 2.2, h), 0.9, ("orange", "umbra_black", "ivory2")[i])


def picker_body(m, d, f, g):
    put(m, f.torso(15, 27, g=1), "wood_warm2")
    put(m, f.torso(15, 27, g=1) & (X > 0) & (Y > 1) & (Z < 22), "rusty")
    put(m, f.torso(15, 27, g=1) & (X > 3) & (np.abs(Y - 1) < 0.6), "atlas_cream2")
    for z in (17, 19, 21):                                                 # bones laced across the chest
        put(m, b(4, 6, -4, 4, z, z + 1), "ivory")
        put(m, bb(4, 6.5, 4, 5, z - 0.5, z + 1.5), "ivory")
    lock = np.floor((X + Y) / 2) % 3                                        # the ruff
    e = ((X + 0.8) / 7.4) ** 2 + (Y / 7.8) ** 2
    q = (e < 1) & (e > 0.42) & (Z > np.where(X > 2, 23.4, 24.5) + lock * 0.8) & (Z < 29.4 - np.clip(X, 0, 9) * 0.35)
    put(m, q, "atlas_cream")
    put(m, q & (lock == 1), "fabric_oat2")
    put(m, q & (Z < 25.6 + lock * 0.8), "atlas_cream2")
    for y, z, c in ((-5, 14.5, "brass"), (-3, 12.5, "steel"), (3, 13, "teal"), (5, 14, "copper")):   # finds hung off the belt
        put(m, b(4.5, 5.5, y - 0.4, y + 0.4, z, 16), "dark")
        put(m, (np.hypot(Y - y, Z - z) < 1.5) & (X > 4.4) & (X < 6), c)
        put(m, (np.hypot(Y - y, Z - z) < 0.6) & (X > 4.4) & (X < 6.2), "dark")
    put(m, bb(-1, 2, 6, 8.4, 10, 15), "wood_warm")                          # a bag on each hip
    put(m, bb(-1, 2, 6, 8.6, 13.4, 15), "wood_warm2")


def picker_pad(m, y, z, side, d):
    for i in range(3):                                                      # black wing feathers down the shoulder
        tip = 24 - i * 2.4 + (np.floor(X / 2) % 2) * 1.3
        q = (np.abs(X + 0.5) < 5) & (y > 5 + i) & (y < 8.6 + i) & (z > tip) & (z < 29 - i * 1.6)
        put(m, q, "umbra_black" if i % 2 else "gunmetal2")
        put(m, q & (z < tip + 1), "gunmetal")
    if side > 0:                                                            # a beast's skull on one
        e = (X / 3.4) ** 2 + ((y - 9) / 3.2) ** 2 + ((z - 28.4) / 2.8) ** 2
        put(m, e < 1, "ivory")
        put(m, (np.abs(X - 3.6) < 1.8) & (np.abs(y - 9) < 1.6) & (z > 26) & (z < 28.6), "ivory2")
        put(m, (e < 1.1) & (X > 1.4) & (np.abs(np.abs(y - 9) - 1.5) < 0.7) & (z > 28.2) & (z < 30), "dark")
    else:
        put(m, (np.abs(X) < 1) & (y > 8) & (y < 11.2) & (z > 22) & (z < 25), "orange")


def wanderer_helm(m, d):
    s = (egg((0, 0, 33.8), (5.6, 5.6, 6.2)) < 1) & (Z > 27.5)
    put(m, s, "fabric_oat2")                                                # rags wound round the head
    w = np.floor(Z + Y * 0.35 + X * 0.2) % 3
    put(m, s & (w == 0), "ochre2")
    put(m, s & (w == 1) & (Z > 36), "atlas_cream2")
    put(m, b(3, 6, -4.4, 4.4, 28.4, 36) & (egg((0, 0, 33), (6.6, 5.4, 6.4)) < 1), "dark")
    for sg in (1, -1):                                                       # round lenses, a filter each side
        q = np.hypot(Y - 2.4 * sg, Z - 34)
        put(m, (q < 2.4) & (X > 4) & (X < 7), "steel2")
        put(m, (q < 1.6) & (X > 6) & (X < 7.6), "lamp_amber")
        q = np.hypot(X - 6.4, Z - 29.4)
        put(m, (q < 2.0) & (Y * sg > 2) & (Y * sg < 5.6), "gunmetal")
        put(m, (q < 2.0) & (Y * sg > 4.6) & (Y * sg < 5.6), "brass")
    put(m, b(5, 8.4, -1.6, 1.6, 28, 32), "gunmetal")
    put(m, b(7.4, 9, -1, 1, 28.8, 30.8), "steel")
    put(m, (np.maximum(np.abs(X), AY) < 6) & (Z > 35.6) & (Z < 37) & (egg((0, 0, 33.8), (6.4, 6.4, 7)) < 1), "orange")
    put(m, b(-8, -5, 1, 3, 26, 37), "orange")                                # the headband's tail


def wanderer_body(m, d, f, g):
    put(m, f.torso(15, 27, g=1), "wood_warm2")
    r = np.hypot(X, Y * 0.92)                                                # a ragged poncho
    hem = 16.5 + np.floor((np.arctan2(Y, X) + 4) * 4) % 3 - np.clip(X, 0, 8) * 0.25
    q = (r < np.interp(Z, (15, 22, 28), (8.2, 7.4, 5.4))) & (Z > hem) & (Z < 28.4) & (AY < 6.6)
    put(m, q, "ochre2")
    put(m, q & (Z < hem + 1.2), "wood_warm2")
    put(m, q & (np.floor(Z) == 23), "fabric_oat2")
    put(m, q & (Y > 1) & (Y < 5) & (Z > 18.5) & (Z < 22) & (X > 0), "teal2")   # patches
    put(m, q & (Y > -5) & (Y < -2) & (Z > 24) & (Z < 27) & (X > 0), "rusty")
    a, c = np.abs(X) - 5.6, AY - 5.6
    put(m, (a < 0) & (c < 0) & ~((a > -1) & (c > -1)) & (Z > 26.4) & (Z < 29.4), "fabric_oat2")
    for sg in (1, -1):
        put(m, bb(3, 8, 3.4, 5, 16, 28) & (r < 8.8) & (Y * sg > 0), "wood_warm2")
    # the pack: everything worth keeping, tied to a frame
    put(m, b(-7, -5, -6, 6, 13, 34), "wood_warm2")
    S.rbox(m, -13, -6, 14, -6, 6, 24, "olive")
    put(m, b(-14, -12, -4, 4, 15, 20), "olive2")
    put(m, b(-14, -6, -6.4, 6.4, 22, 23), "wood_warm")
    put(m, b(-13, -6, -7, 5, 24, 31), "rusty")                               # a battered crate
    put(m, b(-14, -6, -7, 5, 24, 25) | b(-14, -6, -7, 5, 30, 31), "steel2")
    put(m, b(-14, -12, -3, 1, 26, 29), "stencil")
    q = np.hypot(X + 9.6, Z - 33.4)                                          # a bedroll on top
    put(m, (q < 2.8) & (AY < 7.4), "atlas_cream2")
    put(m, (q < 1.4) & (AY < 7.6), "ochre2")
    put(m, (q < 3.1) & (np.abs(AY - 4) < 0.7), "wood_warm2")
    q = np.hypot(X + 9.5, Y - 7.4)                                            # a lantern, a pan, a mast with a flag
    put(m, (q < 1.8) & (Z > 24) & (Z < 29), "window")
    put(m, (q < 2.2) & (((Z > 23) & (Z < 24.4)) | ((Z > 28.4) & (Z < 29.8))), "gunmetal")
    q = np.hypot(X + 9.5, Z - 19)
    put(m, (q < 3.4) & (Y < -6) & (Y > -7.6), "gunmetal")
    put(m, (q < 2.2) & (Y < -7) & (Y > -7.7), "steel")
    put(m, b(-10, -9, -7.8, -6.6, 22, 29), "steel2")
    put(m, b(-8, -7, -6, -5, 24, 48), "steel2")
    fl = b(-8, -7, -5, 3, 41, 47)
    put(m, fl & (Y < 3 - np.abs(Z - 44) * 0.7), "orange")
    put(m, fl & (np.hypot(Y + 1.6, Z - 44) < 1.5), "ivory")


def wanderer_pad(m, y, z, side, d):
    if side > 0:
        q = (np.abs(X) < 4) & (y > 5) & (y < 10.4) & (z > 21.6) & (z < 28)
        put(m, q, "steel2")
        put(m, q & (z < 23), "rusty")
        put(m, q & (y > 9.4) & (np.abs(X) < 3) & (np.floor(X + z) % 4 < 2), "hazard")
    else:
        q = (np.abs(X) < 3.6) & (y > 5) & (y < 9.6) & (z > 20 + np.floor(X) % 2) & (z < 28)
        put(m, q, "fabric_oat2")
        put(m, q & (np.floor(z + X) % 3 == 0), "ochre2")


HELM = {"scav": picker_helm, "dockhand": drifter_helm, "warden": warden_helm, "vector": vector_helm, "brace": brace_helm, "aegis": aegis_helm,
        "bulwark": bulwark_helm, "scrapmail": scrapmail_helm, "slagplate": slagplate_helm, "colossus": colossus_helm}
BODY = {"scav": picker_body, "dockhand": drifter_body, "warden": warden_body, "vector": vector_body, "brace": brace_body, "aegis": aegis_body,
        "bulwark": bulwark_body, "scrapmail": scrapmail_body, "slagplate": slagplate_body, "colossus": colossus_body}
PAD = {"scav": picker_pad, "dockhand": drifter_pad, "warden": warden_pad, "vector": vector_pad, "brace": brace_pad, "aegis": aegis_pad,
       "bulwark": bulwark_pad, "scrapmail": scrapmail_pad, "slagplate": slagplate_pad, "colossus": colossus_pad}
if os.environ.get("SCAV") == "b":        # the other design on offer
    HELM["scav"], BODY["scav"], PAD["scav"] = wanderer_helm, wanderer_body, wanderer_pad
