"""Galaxy at Large SUIT DESIGNS: the armour sets that are one idea from head
to foot, drawn by hand instead of picked from the wardrobe in suits.py.

suits.py (helmet(), torso(), _pad()) hands over to HELM, BODY and PAD here for
every set they name, and keeps the shared undersuit, gauntlets, legs, belt and
cape. Run suits.py to build them. Same grid as suits.py: x forward, y left,
z up, head x, y -5..5, z 28..39, shoulders z 26, belt z 14..16, back x -5.

    drifter (key dockhand)  a freelancer's flight jacket and mirrored visor
    warden     a winged sentinel behind two tower shields
    vector     a jet: fin, intakes, swept wings and nozzles
    brace      an iron mask with a press for a jaw, plate held up by girders and rams
    aegis      an admiral: gold bearded mask, plumed tricorn, a round shield
    bulwark    slab on slab, white-edged, with a tusked skull of a helm
    scrapmail  a junkyard knight: saw blades, mail and welded plate
    slagplate  a walking crucible, brimming with molten metal
    scav       a wasteland wanderer: ragged hood, skull gas mask, tyre and rebar
    marine     a boarding marine: iron war mask, a T of red light, jets behind
    colossus   a mine: drill, crusher rollers, one great lamp

"orange" is the player's colour on every piece.
"""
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
    """Paint a picture on a face looking along x: letters run from y left to right
    (an even number of them, or give y0)."""
    for r, row in enumerate(art):
        left = len(row) / 2 if y0 is None else y0
        for c, ch in enumerate(row):
            if ch != ".":
                put(m, b(x0, x1, left - c - 1, left - c, top - r - 1, top - r), mats[ch])


def horn(m, sg, pts, r0, r1, mat, tip=None):
    """A horn or tusk through pts (x, y, z), tapering from r0 to r1."""
    n = len(pts) - 1
    for i in range(n):
        for k in range(6):
            t = k / 6
            c = [pts[i][a] + (pts[i + 1][a] - pts[i][a]) * t for a in range(3)]
            u = (i + t) / n
            q = np.sqrt((X - c[0]) ** 2 + (Y - c[1] * sg) ** 2 + (Z - c[2]) ** 2) < r0 + (r1 - r0) * u
            put(m, q, tip if tip and u > 0.62 else mat)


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
    """An iron mask: a press for a jaw, eyes under a heavy brow, cut-off steel horns."""
    r = np.maximum(np.maximum(np.abs(X + 0.2), AY), (np.abs(X + 0.2) + AY) * 0.71)
    dome = np.interp(Z, (27, 34, 38, 40.4), (5.8, 6.0, 5.0, 2.8))
    s = (r < dome) & (Z > 27.6) & (Z < 40.4)
    put(m, s, "opt_iron")
    put(m, s & (AY > 1.4) & (AY < 3) & (Z > 34), "blue2")
    put(m, (r < dome + 0.6) & (AY < 1.4) & (Z > 34) & (Z < 41), "orange")
    v = 34.2 + np.minimum(AY, 6) * 0.45                                              # the brow, a V
    put(m, (r < dome + 1.5) & (X > 1) & (Z > v) & (Z < v + 2.2), "atlas_cream")
    put(m, (r < dome + 1.6) & (X > 1) & (Z > v) & (Z < v + 0.7), "atlas_cream2")
    put(m, (r < dome + 0.3) & (X > 3) & (Z > 31.6) & (Z < v), "umbra_black")
    put(m, (r < dome + 0.9) & (X > 4) & (AY > 1.2) & (AY < 4) & (Z > 32.7 + (AY - 1.2) * 0.35) & (Z < 33.9 + (AY - 1.2) * 0.4), "lamp_amber")
    jaw = (X > 1) & (r < dome + 1.7) & (Z > 27.4) & (Z < 31.9) & (AY < 5.2)
    put(m, jaw, "steel2")                                                            # two rows of steel teeth
    put(m, jaw & (r > dome + 0.6) & (Z > 29.4) & (Z < 30), "umbra_black")
    put(m, jaw & (r > dome + 0.6) & (Z > 28.2) & (Z < 31.2) & (FY % 2 == 0), "umbra_black")
    put(m, jaw & (Z > 31), "atlas_cream")
    put(m, jaw & (Z < 28.2), "atlas_cream")
    for sg in (1, -1):
        horn(m, sg, [(-0.5, 5.6, 35.6), (-0.8, 8, 36.4), (-0.2, 9.2, 38.6), (0.4, 9.2, 41)], 1.9, 1.3, "steel", "bare_metal")
        put(m, (np.hypot(X + 0.6, Z - 35.8) < 2.6) & (np.abs(Y - 6.4 * sg) < 0.9), "gunmetal2")
        put(m, (np.hypot(Y - 5.9 * sg, X - 2.4 - (32 - Z) * 0.5) < 1.1) & (Z > 28) & (Z < 34), "steel")   # the rams that close it
    for i, z in enumerate((28, 30.6, 33.2)):
        q = (r < 7 - i * 0.4) & (X < -1.6) & (Z > z) & (Z < z + 2.6)
        put(m, q, "opt_iron2")
        put(m, q & (Z < z + 0.9), "blue2")


def brace_body(m, d, f, g):
    put(m, f.torso(14, 27, g=2), "opt_iron2")
    for i, z in enumerate((14.4, 17.2)):
        q = b(3, 6.8, -5.8, 5.8, z, z + 2.8)
        put(m, q, "blue2")
        put(m, q & (Z < z + 0.9), "steel2")
    ch = b(3, 8.4, -7.2, 7.2, 19.4, 28) & (Z > 18.4 + AY * 0.42) & ~((X > 7.2) & (AY > 6))
    put(m, ch, "blue2")                                                              # two great plates
    put(m, ch & ((AY > 6) | (Z < 19.8 + AY * 0.42)), "atlas_cream")
    put(m, ch & (AY > 3) & (AY < 4) & (Z > 22), "corv_navy")
    for sg in (1, -1):
        q = np.abs(Y * sg - 5.2 + (28 - Z) * 0.42)                                  # girders down to the belt
        put(m, (q < 1.1) & (X > 6) & (X < 9.6) & (Z > 15) & (Z < 28.4), "opt_iron")
        put(m, (q < 0.45) & (X > 9) & (X < 10.2) & (FZ % 3 == 0) & (Z > 16) & (Z < 28), "bare_metal")
    rows(m, 8, 9.4, 27.2, ("..II..", ".IIII.", "IDIIDI", ".IIII.", ".DIID."), {"I": "steel", "D": "umbra_black"})   # an iron skull between them
    q = np.hypot(Y, Z - 19)
    put(m, (q < 2.3) & (X > 5) & (X < 9), "gunmetal2")                             # the ram that drives it all
    put(m, (q < 1.5) & (X > 6) & (X < 9.8), "orange")
    r = np.maximum(np.abs(X), AY - 1.2)
    put(m, (r < 6.4) & (r > 4.8) & (Z > 26.6) & (Z < 29) & (X < 5), "steel2")
    # the back: a cylinder block between two girders
    for i, z in enumerate((14, 18.4, 22.8)):
        q = b(-7.2 - i * 0.5, -4, -6.6, 6.6, z, z + 4.6)
        put(m, q, "blue2")
        put(m, q & (Z < z + 1), "atlas_cream")
    for y in (-2.4, 0, 2.4):
        q = np.hypot(X + 8.4, Y - y)
        put(m, (q < 1.3) & (Z > 16) & (Z < 26), "gunmetal2")
        put(m, (q < 0.9) & (Z > 25) & (Z < 29.6), "steel")
        put(m, (q < 1.5) & (((Z > 16) & (Z < 17)) | ((Z > 25) & (Z < 26.2))), "atlas_cream")
    put(m, bb(-9.4, -5, 4.6, 6.4, 13.4, 31), "opt_iron")
    put(m, bb(-10, -9, 5.1, 5.9, 14, 31) & (FZ % 3 == 0), "bare_metal")
    put(m, b(-10, -5, -6.4, 6.4, 29.4, 31.4), "opt_iron")
    put(m, b(-10.4, -9, -1.6, 1.6, 29.8, 31), "orange")


def brace_pad(m, y, z, side, d):
    for i, (z0, out, half) in enumerate(((19, 11, 4.6), (22.4, 12.4, 5.6))):        # layered plate
        q = (np.abs(X) < half) & (y > 5) & (y < out) & (z > z0) & (z < z0 + 4.4) & ~((np.abs(X) > half - 1) & (y > out - 1))
        put(m, q, "blue2")
        put(m, q & (z < z0 + 1.1), "atlas_cream")
        put(m, q & (np.abs(np.abs(X) - half + 1.6) < 0.5) & (np.abs(z - z0 - 2.6) < 0.5) & (y > out - 1), "bare_metal")
    top = (np.abs(X) < 5.6 - np.maximum(0, z - 28) * 0.9) & (y > 4.8) & (y < 12.4 - np.maximum(0, z - 28) * 1.4) & (z > 26.8) & (z < 30.4)
    put(m, top, "opt_iron")
    put(m, top & (np.abs(X) < 1.2), "orange" if side > 0 else "blue2")
    horn(m, side, [(0, 11, 29), (0, 13, 30.4), (0, 13.6, 33)], 1.7, 0.8, "steel", "bare_metal")
    for x in (-2.4, 2.4):                                                            # rams down the arm
        r = np.hypot(X - x, y - 10.8)
        put(m, (r < 1.4) & (z > 16) & (z < 21), "gunmetal2")
        put(m, (r < 0.8) & (z > 12.4) & (z < 17), "steel")
    put(m, (np.abs(X) < 4) & (y > 9) & (y < 12) & (z > 11.4) & (z < 13.2), "opt_iron")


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
    r = np.maximum(np.maximum(np.abs(X + 0.2), AY), (np.abs(X + 0.2) + AY) * 0.72)
    dome = np.interp(Z, (27, 35, 38, 40), (6.0, 6.0, 4.8, 2.6))
    s = (r < dome) & (Z > 27.6) & (Z < 40)
    put(m, s, "atlas_green")
    put(m, s & (AY > 1.6) & (AY < 2.6) & (Z > 35), "atlas_green2")                 # ribs over the crown
    put(m, s & (AY < 0.9) & (Z > 35), "orange")
    put(m, (r < dome + 0.7) & (Z > 34.6) & (Z < 36.2), "atlas_cream")              # the band
    f = (r < dome + 0.9) & (X > 2.4) & (Z > 28) & (Z < 36)                          # a skull of a face plate
    put(m, f & (AY < 4.6), "atlas_cream")
    put(m, f & (AY < 4.6) & (Z < 31) & (AY > 3.2 - (31 - Z) * 0.4), "atlas_green")
    eye = (AY > 0.9) & (AY < 4.3) & (Z > 32 + (AY - 1) * 0.35) & (Z < 34.4 + (AY - 1) * 0.12)
    put(m, f & eye & (X > 3), "umbra_black")
    put(m, (r < dome + 0.9) & (X > 4) & (AY > 1.9) & (AY < 3.1) & (Z > 32.9) & (Z < 33.9), "furnace")
    put(m, f & (AY < 0.8) & (Z > 30.6) & (Z < 32), "umbra_black")
    for y in (0.0, 1.8):
        put(m, f & (np.abs(AY - y) < 0.45) & (Z < 30.2), "umbra_black")
    for sg in (1, -1):                                                              # tusks off the jaw, a stud at the hinge
        horn(m, sg, [(4.6, 4.4, 29), (7, 5.8, 29.6), (8, 6.2, 32), (7.6, 5.8, 35)], 1.4, 0.5, "atlas_cream", "atlas_cream2")
        put(m, (np.hypot(X, Z - 31.8) < 2.2) & (np.abs(Y - 6.2 * sg) < 1), "atlas_cream2")
        put(m, (np.hypot(X, Z - 31.8) < 1.1) & (np.abs(Y - 6.6 * sg) < 1), "gunmetal")
    for i, z in enumerate((28, 30.4, 32.8)):                                       # lames down the neck
        q = (r < 7.2 - i * 0.4) & (X < -1.4) & (Z > z) & (Z < z + 2.4)
        put(m, q, "atlas_green2")
        put(m, q & (Z < z + 0.9), "atlas_cream")


def bulwark_body(m, d, f, g):
    put(m, f.torso(14, 27, g=2), "atlas_green2")
    r = np.maximum(np.abs(X), AY - 1.2)
    for i, z in enumerate((14.4, 17, 19.6)):                                       # slabs over the belly, each under the next
        q = b(3, 6.6 + i * 0.5, -5.6 - i * 0.5, 5.6 + i * 0.5, z, z + 3) & ~((X > 6) & (AY > 4.6 + i * 0.5))
        put(m, q, "atlas_green")
        put(m, q & (Z < z + 1), "atlas_cream")
    ch = b(3, 9, -7.2, 7.2, 20.6, 28) & ~((X > 7.4) & (AY > 5.4)) & (Z > 20.6 + np.maximum(0, AY - 4) * 0.5)
    put(m, ch, "atlas_green")                                                       # the great breastplate
    put(m, ch & ((Z < 21.8 + np.maximum(0, AY - 4) * 0.5) | (Z > 27) | (AY > 6.2)), "atlas_cream")
    put(m, ch & (AY > 5.2) & (AY < 6) & (np.abs(Z - 24.5) < 0.6), "gunmetal")
    put(m, b(8, 9.9, -4, 4, 23, 24) | b(8, 9.9, -1, 1, 22.4, 26.4), "atlas_cream")   # its cross
    put(m, (r < 6.4) & (r > 4.8) & (Z > 26.6) & (Z < 29.2) & (X < 5.4), "atlas_green2")   # a high collar
    put(m, (r < 6.4) & (r > 4.8) & (Z > 28.4) & (Z < 29.4) & (X < 5.4), "atlas_cream")
    for i, z in enumerate((14.4, 18, 21.6, 25)):                                   # the back: slabs again, and a spine of spikes
        w = 5.6 + (i > 0) * 1.0 + (i > 1) * 0.6
        q = b(-7.4 - i * 0.5, -3, -w, w, z, z + 4) & ~((X < -6.6 - i * 0.5) & (AY > w - 1))
        put(m, q, "atlas_green")
        put(m, q & (Z < z + 1), "atlas_cream")
        put(m, q & (AY > w - 1.6) & (AY < w - 0.8) & (np.abs(Z - z - 2.4) < 0.5), "gunmetal")
    for z, h in ((17, 2.2), (20.6, 2.8), (24.2, 3.2), (27.6, 3)):
        q = np.maximum(AY, np.abs(Z - z - (-X - 7.5) * 0.45))
        put(m, (X < -6) & (X > -8.4 - h) & (q < np.interp(X, (-8.4 - h, -7), (0.5, 1.7))), "atlas_cream")


def bulwark_pad(m, y, z, side, d):
    for i, (z0, out, half) in enumerate(((17.6, 10.6, 4.4), (20.6, 11.8, 5.2), (23.6, 12.8, 6.0))):    # three lames
        q = (np.abs(X) < half) & (y > 5) & (y < out) & (z > z0) & (z < z0 + 4) & ~((np.abs(X) > half - 1) & (y > out - 1))
        put(m, q, "atlas_green")
        put(m, q & (z < z0 + 1.1), "atlas_cream")
        put(m, q & (np.abs(np.abs(X) - half + 1.8) < 0.5) & (np.abs(z - z0 - 2.2) < 0.5) & (y > out - 1), "gunmetal")
    top = (np.abs(X) < 5.6 - np.maximum(0, z - 27)) & (y > 4.6) & (y < 12.4 - np.maximum(0, z - 27) * 1.2) & (z > 27) & (z < 30)
    put(m, top, "atlas_green2")
    if side > 0:
        put(m, (np.abs(X) < 1.2) & (y > 11) & (y < 13.2) & (z > 24.7) & (z < 27.6), "orange")
    else:
        put(m, top & (np.abs(X) < 1.2), "orange")
    for x, h in ((-3, 33), (0.2, 35), (3.4, 33)):                                  # spikes along the ridge
        put(m, (np.hypot(X - x, y - 9.4 - (z - 29) * 0.25) < np.interp(z, (28, h), (1.7, 0.4))) & (z > 28) & (z < h), "atlas_cream")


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
    # a breastplate welded out of whatever was lying about: (y0, y1, z0, z1, how far out, metal, weld)
    for y0, y1, z0, z1, o, mat, edge in ((-7, 1, 14.6, 20, 6.4, "opt_iron", "gunmetal2"), (0, 7, 15.4, 21, 7.0, "rust2", "wood_warm2"), (-7, -1.6, 19, 27.6, 7.6, "rusty", "rust2"),
                                         (-2.4, 3.4, 20, 27, 8.4, "steel2", "gunmetal2"), (2.6, 7.2, 20.4, 28, 7.6, "opt_iron", "gunmetal2")):
        lean = (Y - (y0 + y1) / 2) * 0.16
        q = (X > 3) & (X < o) & (Y > y0) & (Y < y1) & (Z > z0 + lean) & (Z < z1 + lean)
        put(m, q, mat)
        rim = np.minimum(np.minimum(Y - y0, y1 - Y), np.minimum(Z - z0 - lean, z1 + lean - Z))
        put(m, q & (rim < 0.8) & (X > o - 1.4), edge)
        for y in (y0 + 1.6, y1 - 1.6):                                             # rivets
            put(m, (np.hypot(Y - y, Z - (z1 + (y - (y0 + y1) / 2) * 0.16 - 1.7)) < 0.6) & (X > 3) & (X < o + 0.7), "brass")
    for k in range(9):                                                             # hot weld beads down two seams
        put(m, (np.hypot(Y + 2.0 - 0.3 * (k % 2), Z - 19.6 - k * 0.85) < 0.5) & (X > 7) & (X < 8.8), "ember")
        put(m, (np.hypot(Y - 3.0 + 0.3 * (k % 2), Z - 20 - k * 0.8) < 0.5) & (X > 7) & (X < 8.8), "ember")
    put(m, b(7, 9, -1.6, 2.6, 23.2, 24.1) | b(7, 9, -1.2, 2.2, 21.6, 22.4), "umbra_black")               # vents cut in the middle plate
    for y in (-5.4, -2.6, 0.4, 3.4, 5.8):                                         # its torn lower edge
        put(m, (np.abs(Y - y) < (Z - 12.4) * 0.6) & (Z > 12.4) & (Z < 15.4) & (X > 4) & (X < 6.6), "steel2")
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


def _rivets(m, q, keep):
    """A row of bolt heads on a panel's face."""
    put(m, q & keep & (FY % 3 == 0) & (FZ % 3 == 0), "bare_metal")


def salvor_helm(m, d):
    """A welder's mask over a dented pot, a dead lamp bolted to one side."""
    pot = (egg((-1.0, 0, 33.4), (6.4, 6.2, 7.0)) < 1) & (Z > 27.2)
    put(m, pot, "opt_iron")
    put(m, pot & (Y < -1) & (X < 1) & (Z > 33), "rusty")                                       # one half is another hull's
    put(m, pot & (np.abs(Y + 1) < 0.5) & (X < 2) & (FX % 3 == 0) & (Z > 34), "bare_metal")
    put(m, (egg((-1.0, 0, 33.4), (6.9, 6.7, 7.4)) < 1) & (np.abs(Z - 34.4) < 0.7), "umbra_black")   # the head strap
    put(m, (np.maximum(np.abs(X + 1), AY) < 6.4) & (Z > 26.4) & (Z < 29) & (X < 3), "umbra_black2")
    half = np.interp(Z, (25, 28, 32, 38, 40.4), (2.6, 4.8, 6.2, 6.2, 4.6))                      # the mask: a folded plate, long in the chin
    front = 7.6 - np.maximum(0, AY - 3) * 0.75 - np.maximum(0, Z - 37) * 0.5
    mask = (AY < half) & (X > front - 1.7) & (X < front) & (Z > 25) & (Z < 40.4)
    mask |= (AY < 6.6) & (AY > 5) & (X > 0) & (X < 5) & (Z > 30.4) & (Z < 38)
    put(m, mask, "steel")
    put(m, mask & (Z > 37) & (Y > -1), "ore_grey")                                     # faded paint, a patch, scorched edges
    put(m, mask & (Y > 0.6) & (Z < 31.2) & (Z > 26.6), "rust2")
    put(m, mask & ((Z < 26) | (AY > half - 0.9)) & (X > 3.4), "gunmetal2")
    _rivets(m, mask, (Y > 1.6) & (Z < 31))
    box_ = (AY < 4.4) & (X > front - 1.8) & (X < front + 0.1) & (Z > 32) & (Z < 36.4)
    put(m, box_, "bare_metal")                                                                   # the window: one narrow dark slit
    put(m, (AY < 3.6) & (X > front - 1.8) & (X < front + 1) & (Z > 33) & (Z < 35.4), "umbra_black")
    for z in (28.2, 30.2):
        put(m, mask & (Y > -3.4) & (Y < -0.6) & (np.abs(Z - z) < 0.3), "umbra_black")              # breathing slots
    for sg in (1, -1):
        put(m, (np.hypot(X - 0.4, Z - 34.4) < 1.9) & (Y * sg > 5.6) & (Y * sg < 7.8), "ochre2")  # the hinge knobs
    q = np.hypot(Y - 6.6, Z - 39.2)
    put(m, (q < 2.0) & (X > -2.4) & (X < 3), "ochre2")
    put(m, (q < 1.3) & (X > 2) & (X < 3.4), "ter_dust")
    put(m, b(-2, 0, 4.6, 7, 35, 38), "gunmetal2")


def salvor_body(m, d, f, g):
    put(m, f.torso(13, 27, g=2), "umbra_black2")
    l = b(3, 7.6, 0.4, 7.4, 18.6, 28) & ~((X > 6.4) & (Y > 6.2)) & (Z > 19.6 - (Y - 0.4) * 0.16)   # three panels off three ships
    put(m, l, "ore_grey")
    put(m, l & (Z > 26.6), "rusty")
    put(m, l & (Y > 5.4) & (Z < 23), "steel2")                                                 # paint worn through
    for r, row in enumerate(("KKK.K", "K.KKK", "K.K.K", "K.K.K", "KKK.K")):                     # a stencilled number
        for c, ch in enumerate(row):
            if ch == "K":
                put(m, l & (np.floor(6.4 - Y) == c) & (np.floor(25.6 - Z) == r) & (X > 6.4), "gunmetal2")
    r_ = b(3, 8.4, -7.4, 1, 20.8, 27.4) & ~((X > 7.2) & (Y < -6.2))
    put(m, r_, "ochre2")
    put(m, r_ & (np.floor((Y + Z) / 1.6 + 30) % 2 == 0) & (Z < 22.8), "hazard_k")               # hazard stripes along its edge
    put(m, r_ & (Y < -4.6) & (Z > 25), "rusty")
    put(m, r_ & (Y > -0.2), "bare_metal")                                                      # a bright weld seam
    _rivets(m, r_ & (X > 7.4), (Z > 25.6) | (Y < -5.6))
    w = b(2, 7, -5.6, 5.4, 14.4, 19.2) & ~((X > 6) & (AY > 4.6))
    put(m, w, "rusty")
    put(m, w & (np.abs(Z - 16.8) < 0.5), "umbra_black")
    put(m, w & (Y > 1) & (Y < 3.6) & (Z < 18.4), "teal2")
    _rivets(m, w & (X > 6), Z > 17)
    put(m, b(5.6, 8.8, -6.4, -5.2, 21, 29) , "orange")                                          # a cargo strap in your colour
    q = np.hypot(X - 3.2, Z - 12.6)                                                            # a coil of cable at the hip
    put(m, (q < 3.7) & (q > 1.7) & (Y > 5.6) & (Y < 8.2), "copper")
    put(m, (q < 3.7) & (q > 1.7) & (Y > 5.6) & (Y < 8.2) & (np.floor(q * 2) % 2 == 0), "rusty")
    put(m, (q < 1.7) & (Y > 5.6) & (Y < 7), "umbra_black")
    put(m, b(5.4, 6.8, 2.2, 3.4, 6, 18), "bare_metal")                                          # a pry bar through the belt
    put(m, b(6.4, 8.6, 2.2, 3.4, 16.8, 18), "bare_metal")
    put(m, b(5.2, 7, 2, 3.6, 8.6, 12), "red2")
    # the haul on the back: a frame of pipe with parts lashed to it
    put(m, b(-6.4, -4, -6, 6, 14.6, 29), "gunmetal2")
    for sg in (1, -1):
        put(m, (np.hypot(X + 7, Y - 5.6 * sg) < 1.0) & (Z > 12.6) & (Z < 33), "ochre2")
    rad = b(-9.6, -6, -0.6, 5, 21.4, 30.6)                                                     # a radiator core
    put(m, rad, "gunmetal")
    put(m, rad & (FY % 2 == 0) & (Z > 22.4) & (Z < 29.6) & (X < -8.6), "steel")
    put(m, (np.hypot(X + 8.6, Y + 3.2) < 2.2) & (Z > 20.6) & (Z < 34), "ore_grey")         # a gas bottle
    put(m, (np.hypot(X + 8.6, Y + 3.2) < 2.3) & (np.abs(Z - 30) < 1.0), "red2")
    put(m, (np.hypot(X + 8.6, Y + 3.2) < 1.0) & (Z > 33) & (Z < 36), "ochre2")
    q = np.hypot(Y - 0.8, Z - 17.4)                                                             # a gear wheel
    t = np.arctan2(Z - 17.4, Y - 0.8)
    put(m, (q < 3.5 + (np.floor(t * 8 / np.pi + 20) % 2) * 0.9) & (q > 1.2) & (X > -9) & (X < -6), "rusty")
    put(m, (q < 2.2) & (q > 1.2) & (X > -9.6) & (X < -6), "steel")
    put(m, b(-9.4, -6, -5.8, -3.4, 13.4, 19.6), "teal2")                                        # a box of somebody's electronics
    put(m, b(-9.8, -9, -5.4, -3.8, 16.4, 18.8), "umbra_black")
    put(m, b(-10.2, -4, -6.6, 6.6, 20, 21.2), "umbra_black2")                                    # the strap over it all
    put(m, (np.hypot(X + 7.6, Y - 3.6) < 0.8) & (Z > 30) & (Z < 38), "rusty")          # pipe ends
    put(m, (np.hypot(X + 7.6, Y - 1.4) < 0.8) & (Z > 30) & (Z < 35), "steel2")


def salvor_pad(m, y, z, side, d):
    if side > 0:                                                                              # half an engine cowl, ribbed
        r = np.hypot(X, (z - 21) * 0.92)
        q = (r < 7.2) & (r > 4.2) & (y > 5) & (y < 12.6) & (z > 20.4)
        put(m, q, "steel2")
        put(m, q & (np.floor(y) % 3 == 0), "opt_iron2")
        put(m, (r < 7.8) & (r > 4.2) & (y > 11.4) & (y < 13) & (z > 20.4), "rusty")
        put(m, q & (X > -1) & (X < 3) & (y < 10), "olive")
    else:                                                                                     # a hatch cover, bent to fit
        slope = np.maximum(0, y - 8) * 0.7
        q = (np.abs(X) < 6) & (y > 4.6) & (y < 13) & (z > 25.4 - slope) & (z < 28.4 - slope)
        q |= (np.abs(X) < 6) & (y > 11.4) & (y < 13) & (z > 18.4) & (z < 25)
        q &= ~((np.abs(X) > 5) & (z < 19.6))
        put(m, q, "corv_navy")
        put(m, q & (np.floor(X * 0.7 + y * 0.9 + 40) % 4 == 0), "steel2")
        put(m, q & (np.abs(X) > 5), "opt_iron")
        put(m, q & (X > 1.4) & (z < 21.4), "rusty")
        put(m, q & (np.abs(X) > 5) & (FZ % 4 == 0), "bare_metal")
        q = np.hypot(X, z - 22.6)
        put(m, (q < 2.4) & (q > 1.2) & (y > 12.4) & (y < 13.8), "bare_metal")                    # its wheel
        put(m, (q < 0.7) & (y > 12.4) & (y < 14), "bare_metal")


# ------------------------------------------------------------------ marine


def marine_helm(m, d):
    """The boarding marine: a black iron war mask, a T of red light."""
    r = np.maximum(np.maximum(np.abs(X + 0.3), AY), (np.abs(X + 0.3) + AY) * 0.72)
    dome = np.interp(Z, (27, 34, 37.6, 40.4), (5.7, 6.0, 5.2, 2.8))
    s = (r < dome) & (Z > 27.6) & (Z < 40.4)
    put(m, s, "gunmetal")
    put(m, s & (AY > 2.4) & (AY < 3.4) & (Z > 35), "war_gun2")
    put(m, s & (np.abs(Z - 35.4) < 0.5) & (X < 2), "red_dark")
    crest = (AY < 1.2) & (X > -7) & (X < 6.4) & (np.hypot((X + 0.4) * 0.92, Z - 33.4) < 8.2) & (np.hypot((X + 0.4) * 0.92, Z - 33.4) > 5) & (Z > 33)
    put(m, crest, "red_dark")
    put(m, crest & (FX % 3 == 0), "red2")
    v = 34.6 + AY * 0.5
    brow = (r < dome + 1.7) & (X > 0.6) & (Z > v) & (Z < v + 2)
    put(m, brow, "war_gun2")
    put(m, brow & (Z < v + 0.8), "red2")
    f = (r < dome + 0.9) & (X > 2) & (Z > 27.6) & (Z < v)
    put(m, f, "war_gun2")
    put(m, (r < dome + 1.0) & (X > 4) & (AY < 4.2) & (Z > 32.6 + AY * 0.42) & (Z < 34.5 + AY * 0.42), "neon_red2")       # the T
    put(m, (r < dome + 1.0) & (X > 4) & (AY < 1) & (Z > 28.4) & (Z < 34), "neon_red2")
    for sg in (1, -1):                                                                          # cheek plates like fangs
        c = (Y * sg > 1.4) & (Y * sg < 5.6) & (X > 1) & (r < dome + 2) & (Z > 26.4 + np.abs(Y * sg - 2.6) * 0.9) & (Z < 32.2)
        put(m, c, "gunmetal")
        put(m, c & (Y * sg < 2.4), "steel2")
        put(m, c & (np.abs(Z - 29.8) < 0.45) & (Y * sg > 2.8), "dark")
        put(m, (np.hypot(X + 0.6, Z - 32.6) < 2.7) & (np.abs(Y - 6.3 * sg) < 1.1), "war_gun2")
        put(m, (np.hypot(X + 0.6, Z - 32.6) < 1.5) & (np.abs(Y - 6.9 * sg) < 1), "red2")
        put(m, b(-2, 0.8, *sorted((6 * sg, 7.4 * sg)), 34, 39.4) & (X < 0.8 - (Z - 34) * 0.3), "gunmetal")     # swept fins
        put(m, b(-2, 0.8, *sorted((6 * sg, 7.4 * sg)), 38, 39.4) & (X < 0.8 - (Z - 34) * 0.3), "red2")
    for i, z in enumerate((28, 30.6, 33.2)):
        q = (r < 7 - i * 0.4) & (X < -1.6) & (Z > z) & (Z < z + 2.6)
        put(m, q, "gunmetal")
        put(m, q & (Z < z + 0.9), "red_dark")


def marine_body(m, d, f, g):
    put(m, f.torso(14, 27, g=2), "war_gun2")
    for i, z in enumerate((14.4, 16.6, 18.8)):                                                 # ribs of plate over the belly
        q = b(3, 6 + i * 0.5, -4.6 - i * 0.5, 4.6 + i * 0.5, z, z + 2)
        put(m, q, "gunmetal")
        put(m, q & (Z < z + 0.8), "dark")
        put(m, q & (AY < 1) & (Z > z + 0.8), "red_dark")
    ch = b(3, 8.4, -7.2, 7.2, 19, 28) & (Z > 19.6 + np.maximum(0, AY - 1) * 0.55) & ~((X > 7.2) & (AY > 5.8))
    put(m, ch, "gunmetal")                                                                      # two chest plates round a core
    put(m, ch & (Z < 20.9 + np.maximum(0, AY - 1) * 0.55), "red2")
    put(m, ch & (Z > 27), "red_dark")
    put(m, ch & (np.abs(AY - 4.4) < 0.5) & (Z > 23) & (X > 7), "war_gun2")
    put(m, b(7, 9, 3, 6, 25, 26.2) , "ivory")                                                   # a name strip
    q = np.maximum(AY, np.abs(Z - 23.6) * 0.8) + np.minimum(AY, np.abs(Z - 23.6)) * 0.4
    put(m, (q < 2.9) & (X > 6) & (X < 9), "war_gun2")
    put(m, (q < 1.8) & (X > 7) & (X < 9.6), "neon_red2")
    for i in range(3):                                                                          # grenades on the ribs
        y = -5.6 + i * 1.9
        put(m, (np.hypot(X - 7, Y - y) < 0.95) & (Z > 15.6) & (Z < 19), "olive2")
        put(m, (np.hypot(X - 7, Y - y) < 0.95) & (Z > 18.2) & (Z < 19.4), "steel")
    r = np.maximum(np.abs(X), AY - 1.2)
    put(m, (r < 6.4) & (r > 4.8) & (Z > 26.6) & (Z < 29.4) & (X < 5), "gunmetal")
    put(m, (r < 6.4) & (r > 4.8) & (Z > 28.4) & (Z < 29.4) & (X < 5), "red_dark")
    # the back: a boarding jet, two nozzles round a spine
    bp = b(-8, -4, -6.6, 6.6, 17, 28) & ~((X < -7) & (AY > 5.6))
    put(m, bp, "gunmetal")
    put(m, bp & ((Z < 18.2) | (Z > 27)), "red_dark")
    for sg in (1, -1):
        q = np.hypot(X + 9, Y - 3.2 * sg)
        put(m, (q < 2.7) & (Z > 17) & (Z < 28.6), "war_gun2")
        put(m, (q < 2.9) & (((Z > 25.6) & (Z < 26.8)) | ((Z > 19) & (Z < 20))), "red_dark")
        put(m, (q < np.interp(Z, (13, 17.4), (3.1, 2.0))) & (Z > 13.4) & (Z < 17.4), "steel2")
        put(m, (q < 1.8) & (Z > 13.4) & (Z < 14.6), "furnace")
        put(m, (q < np.interp(Z, (28, 31), (2.7, 1))) & (Z > 28) & (Z < 31), "gunmetal")
    put(m, b(-9.6, -6, -1, 1, 15.4, 29), "steel2")
    put(m, b(-10, -9, -1, 1, 16, 29) & (FZ % 2 == 0), "red_dark")


def marine_pad(m, y, z, side, d):
    for i, (z0, out, half) in enumerate(((17.8, 10.8, 4.4), (20.8, 12, 5.2), (23.8, 13, 6))):
        slope = np.maximum(0, y - 9) * 0.5                                                      # three lames, swept down
        q = (np.abs(X) < half) & (y > 5) & (y < out) & (z > z0 - slope) & (z < z0 + 4 - slope) & ~((np.abs(X) > half - 1) & (y > out - 1))
        put(m, q, "gunmetal")
        put(m, q & (z < z0 + 1 - slope), "red2")
    top = (np.abs(X) < 5.4 - np.maximum(0, z - 27)) & (y > 4.8) & (y < 11.6 - np.maximum(0, z - 27) * 1.3) & (z > 26.4) & (z < 30)
    put(m, top, "war_gun2")
    face = (y > 11.6) & (y < 13.4) & (z > 21) & (z < 27) & (np.abs(X) < 5)
    if side > 0:                                                                                # a skull on one, bars on the other
        r_ = np.hypot(X, z - 25)
        put(m, face & (r_ < 2.4), "ivory")
        put(m, face & (np.abs(X) < 1.5) & (z > 21.8) & (z < 23.6), "ivory")
        put(m, face & (np.abs(np.abs(X) - 1) < 0.55) & (z > 24) & (z < 25.6), "umbra_black")
    else:
        for x, c in ((-2.4, "red2"), (0, "orange"), (2.4, "red2")):
            put(m, face & (np.abs(X - x) < 0.7) & (z > 22.4) & (z < 26.4), c)


HELM = {"marine": marine_helm, "scav": salvor_helm, "dockhand": drifter_helm, "warden": warden_helm, "vector": vector_helm, "brace": brace_helm, "aegis": aegis_helm,
        "bulwark": bulwark_helm, "scrapmail": scrapmail_helm, "slagplate": slagplate_helm, "colossus": colossus_helm}
BODY = {"marine": marine_body, "scav": salvor_body, "dockhand": drifter_body, "warden": warden_body, "vector": vector_body, "brace": brace_body, "aegis": aegis_body,
        "bulwark": bulwark_body, "scrapmail": scrapmail_body, "slagplate": slagplate_body, "colossus": colossus_body}
PAD = {"marine": marine_pad, "scav": salvor_pad, "dockhand": drifter_pad, "warden": warden_pad, "vector": vector_pad, "brace": brace_pad, "aegis": aegis_pad,
       "bulwark": bulwark_pad, "scrapmail": scrapmail_pad, "slagplate": slagplate_pad, "colossus": colossus_pad}
