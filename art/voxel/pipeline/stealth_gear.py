"""What makes each stealth suit its own: the big pieces laid over stealth.py's
close-cut base. The Revenant is the bar: ONE idea, pale on dark, said again on
the chest, both shoulders, the limbs and the back, with something loose or
broken in the outline. So every set here has a pale material (never dark on
dark), a sign on its back, and shoulders with a shape of their own.

HELM, BODY, PAD, ARM and LEG hold a function a set; stealth.py calls them after
its base (PAD instead of its own shoulder()). Room for guns: nothing on the back
past 9 from the middle, and the right thigh (l.side < 0) stays clear.
"""
import numpy as np

import figure as F
from figure import X, Y, Z, put
from stealth import AY, art, mirror, pal, seg


def spike(m, pts, r0, r1, mat, mirrored=False):
    """A tapering spike through the points."""
    n = len(pts) - 1
    for i in range(n):
        for k in range(4):
            a, b = (np.array(pts[i], float) + (np.array(pts[i + 1], float) - np.array(pts[i], float)) * t for t in (k / 4, (k + 1) / 4))
            seg(m, a, b, r0 + (r1 - r0) * (i + k / 4) / n, mat, mirror=mirrored)


def side_art(m, f, sg, top, rows, mats, out=1, mid=0):
    art(m, "left" if sg > 0 else "right", top - f.drop, rows, mats, out, mid)


def cap(X_, y, z, z0, z1, x1, y1, y0=5):
    ax = np.abs(X_)
    s = (ax < x1) & (y > y0) & (y < y1) & (z > z0) & (z < z1)
    return s & ~((ax > x1 - 1) & (y > y1 - 1)) & ~((z > z1 - 1) & ((ax > x1 - 1) | (y > y1 - 1)))


# ------------------------------------------------------------------ shade
# The masked knife: a white face in the dark of the hood, and knives everywhere.


def shade_helm(m, d):
    m.box(3, -4, 28, 6, 4, 36, "helix_white")
    m.box(6, -1, 30, 7, 1, 34, "helix_white")
    art(m, "front", 36, mirror(("WWWW", "KKWW", "GGKW", "KGGW", "WVWW", "WVWW", "WWKK", ".WWW")), {"W": "helix_white", "G": "neon_violet", "K": "st_ink2", "V": "umbra_violet"})


def shade_body(m, f, d, hang):
    art(m, "front", 27, mirror(("....SS", "....GS", "....GS", ".SSSSS", "..VVSS", "....WS", "....WS", "....WS", "....WS", "....WS", "....WS", ".....S")),
        {"S": "bare_metal", "W": "ivory", "G": "neon_violet", "V": "umbra_violet"}, out=1)
    for y in (-5, -3):                                            # throwing knives on the belt
        m.box(4, y, 10, 5, y + 1, 14, "bare_metal")
        m.box(4, y, 14, 6, y + 1, 16, "umbra_violet")
    if hang("cape"):
        art(m, "back", 27, mirror(("T......", "TT....W", "WTT...W", ".WTT.WW", ".WTTTGG", "..WTTGG", "...WT.W", "....W.W", "......W", "......W", "......W")), pal(d, W="ivory2", T="oru_plum", G="neon_violet"))


def shade_pad(m, f, y, z, sg, d):
    put(m, cap(X, y, z, 23, 28, 3.6, 10), "st_ash")
    dz = f.drop
    for i, (tip, mid) in enumerate((((-4, 13.5, 35), (-2, 11.5, 30)), ((-3, 14.5, 30), (-1, 12.5, 26.5)), ((-1, 14, 25), (0, 12, 23.4)))):
        root = (1.5 - i * 0.3, 7.5, 27.6 - i * 2)
        pts = [(p[0], p[1] * sg, p[2] - dz) for p in (root, mid, tip)]
        spike(m, pts, 1.7, 0.75, "st_ash" if i % 2 == 0 else "umbra_violet")
        spike(m, [(p[0] + 1.1, p[1], p[2] - 0.5) for p in pts], 0.9, 0.55, "bare_metal")


def shade_arm(m, l):
    put(m, l.band(13, 18, g=1), "st_ash")
    put(m, l.band(13, 14, g=1) | l.band(17, 18, g=1), "umbra_violet")
    e = l.band(8, 22, g=4, w0=0, corner=False) & (np.abs(l.U) < 1)
    out = l.W - l.hw
    put(m, e & (out > 0) & (out < 1.2 + (l.Q - 12) * 0.42) & (l.Q > 12) & (l.Q < 20), "umbra_violet")
    put(m, e & (out > 0.2 + (l.Q - 12) * 0.42) & (out < 1.4 + (l.Q - 12) * 0.42) & (l.Q > 12) & (l.Q < 20), "bare_metal")


def shade_leg(m, f, l, gap):
    put(m, l.band(1.5, 9, g=2, u0=1.2) & (np.abs(l.W) < 0.6 + (l.Q - 1) * 0.22) & gap, "st_ash")
    put(m, l.band(2, 9, g=2, u0=1.2) & (np.abs(l.W) < 1) & gap, "bare_metal")
    put(m, l.band(8.4, 11.6, g=3, u0=1.4) & (np.abs(l.W) < 11.2 - l.Q) & gap, "ivory")
    if l.side > 0:
        put(m, l.band(9, 14, g=2, w0=0) & (np.floor(l.U) % 2 == 0), "bare_metal")
        put(m, l.band(12, 13, g=2, w0=0), "umbra_violet")


# ------------------------------------------------------------- nightblade
# Moonlight: a full moon on the back, a crescent on the chest, half moons on the shoulders.

MOON, MOON2 = "ivory", "ivory2"


def nightblade_helm(m, d):
    m.box(4, -4, 28, 7, 4, 33, "steel")                          # a steel half mask, baring its teeth
    art(m, "front", 33, mirror((".SSS", "SSSS", "WKWK", "KWKW", "SSSS")), {"S": "bare_metal", "K": "st_ink2", "W": MOON})
    m.box(7, -1, 31, 8, 1, 33, "bare_metal")
    q = np.hypot(Y, Z - 42.5)                                    # one great crescent on the brow
    c = (q < 7.4) & (np.hypot(Y, Z - 45) > 6.6) & (X > 4) & (X < 6) & (Z < 48)
    put(m, (X > 2) & (X < 8) & (Z > 37.6) & (AY > 0) & (m.g == _id("bare_metal")), 0)
    put(m, c, MOON)
    put(m, c & (np.hypot(Y, Z - 45) < 7.4), MOON2)
    m.box(6, -1, 36, 7, 1, 38, "gold")
    put(m, (X < -5) & (Z < 33.5), 0)
    for sg, y1, z in ((1, 7.5, 27), (-1, 6, 30)):                 # the headband's ends, blown to the sides, off the moon
        seg(m, (-6.5, sg * 1.5, 34.5), (-7.5, sg * y1, z), 1.0, MOON2 if sg > 0 else MOON, mirror=False)


def nightblade_body(m, f, d, hang):
    q, r = np.hypot(Y, Z - 21), np.hypot(Y - 2.2, Z - 22.4)       # the crescent, over the wrap
    face = (X > 5) & (X < 7)
    put(m, (X > 3) & (X < 6) & (q < 5.4) & (AY < 5.5), "oru_indigo2", only_solid=True)
    put(m, face & (q < 5.2) & (r > 4.2), MOON)
    put(m, face & (q < 5.2) & (q > 4.2) & (r > 4.2), MOON2)
    for y in (-5, -3, 2, 4):                                      # knives in the belt
        m.box(4, y, 13, 6, y + 1, 18, "bare_metal")
        m.box(4, y, 16, 6, y + 1, 18, "st_ash")
    b = np.hypot(Y, Z - 22.5)                                     # the full moon behind
    put(m, (X < -4) & (X > -6.4) & (b < 5.6), MOON)
    put(m, (X < -4) & (X > -6.4) & (b < 5.6) & (b > 4.6), MOON2)
    for y, z, rr in ((2.5, 25, 1.2), (-2.5, 20.5, 1.5), (3, 20, 0.8)):
        put(m, (X < -5) & (np.hypot(Y - y, Z - z) < rr), "fabric_oat2", only_solid=True)


def nightblade_pad(m, f, y, z, sg, d):
    put(m, cap(X, y, z, 22, 28, 3.4, 10), "oru_indigo2")
    for i in range(3):                                            # long hung plates, pale laces
        top = 28.6 - i * 3
        s = (np.abs(X) < 4.6 - (i == 0)) & (y > 8.4 + i * 0.6 - (i == 0) * 3) & (y < 10.6 + i * 0.7) & (z > top - 3) & (z < top)
        s &= ~((np.abs(X) > 3.6 - (i == 0)) & (y > 9.6 + i * 0.7))
        put(m, s, "oru_indigo")
        put(m, s & (z < top - 2), "bare_metal")
    side_art(m, f, sg, 28, (".WWWW...", "WW......", "W.......", "W.......", "WW......", ".WWWW..."), {"W": MOON}, out=1)
    if sg > 0:
        put(m, cap(X, y, z, 25, 28.7, 3, 10) & (np.abs(X) < 1) & (z > 27), "orange", only_solid=True)


def nightblade_arm(m, l):
    put(m, l.band(12.4, 18, g=1), "st_ink")
    put(m, l.band(12.4, 18, g=2, w0=0) & (np.abs(l.U) < 1.6), "steel")
    put(m, l.band(12.4, 18, g=2, w0=0) & (np.abs(l.U) < 1), "bare_metal")
    for q in (13, 16):
        put(m, l.band(q, q + 1, g=1), MOON2)
    back = -l.U - l.hu                                            # hooks on the forearm
    for q in (13, 15.5, 18):
        put(m, l.band(q, q + 1, g=3, u1=0, corner=False) & (np.abs(l.W) < 1) & (back > 0) & (back < 2.2), "bare_metal")


def nightblade_leg(m, f, l, gap):
    put(m, l.band(2, 9, g=2, u0=1.2) & (np.abs(l.W) < 2) & gap, "steel")
    put(m, l.band(2, 9, g=2, u0=1.2) & (np.abs(l.W) < 1) & gap, "bare_metal")
    r = np.hypot(l.W, l.Q - 10)
    put(m, l.band(7.6, 12.4, g=3, u0=1.4) & (r < 2.4) & gap, MOON)
    for q in (3, 5):
        put(m, l.band(q, q + 1, g=1) & gap, MOON2)


# ----------------------------------------------------------------- mantis
# The insect: a pale ringed belly, great toothed scythes, wings half open.


def mantis_helm(m, d):
    for z, x in ((38, 5), (36.6, 6)):
        put(m, (X > x - 2) & (X < x) & (AY < 1) & (Z > z - 1) & (Z < z + 1), "st_acid")
    art(m, "front", 33, mirror((".AAA", "..AA", "...A")), {"A": "st_acid"})
    seg(m, (4, 2.5, 31), (8, 3.6, 29), 1.0, "ivory2")
    seg(m, (8, 3.6, 29), (9.5, 1.4, 27), 0.8, "ivory")


def mantis_body(m, f, d, hang):
    for i, z in enumerate((21, 19, 17, 15)):                       # belly rings, pale, each lapped by the last
        w = 5 - i * 0.6
        put(m, (X > 2) & (X < 6.6 - i * 0.4) & (AY < w) & (Z > z - 1) & (Z < z + 1), "ivory2")
        put(m, (X > 2) & (X < 6.6 - i * 0.4) & (AY < w) & (Z > z - 1) & (Z < z), "ochre2")
    art(m, "front", 27, mirror(("AMMMMM", "AAMMMA", ".AAMAA", "..AAAG", "...AAG", "....AA")), pal(d, A="st_acid", G="neon_pink"), out=1)
    for sg in (1, -1):                                            # clear wings, showing under the cases
        y = Y * sg
        for a0, z0, z1 in ((0.95, 3, 24), (0.6, 6, 22)):
            c = (Z - z0) / (z1 - z0)
            w = (c > 0) & (c < 1) & (np.abs(X + 7.2 - c * 1.5) < 0.7) & (y > 3.2) & (y < 3.2 + np.sin(np.clip(c, 0, 1) * np.pi) * 5.6 * a0 + 0.4)
            put(m, w, "helix_cyan" if a0 > 0.9 else "teal2")
            put(m, w & ((np.floor(Z + y) % 4) == 0), "st_ink")
    for sg in (1, -1):                                            # an eye on each case, to look back at you
        q = np.hypot(Y - 3 * sg, Z - 21)
        put(m, (X < -4) & (q < 2.5), "st_acid", only_solid=True)
        put(m, (X < -4) & (q < 1.6), "st_ink2", only_solid=True)
        put(m, (X < -4) & (q < 0.8), "neon_pink", only_solid=True)


def mantis_pad(m, f, y, z, sg, d):
    q = ((X + 0.3) / 5) ** 2 + ((y - 7.6) / 3.8) ** 2 + ((z - 25) / 4.4) ** 2      # a domed shell
    s = (q < 1) & (z > 21.4)
    put(m, s, d["main"])
    put(m, s & (z < 22.6), "st_acid")
    put(m, s & (np.abs(X + 0.3 - (z - 25) * 0.1) < 0.6), d["main2"])
    for x0, h in ((-3, 2.6), (0, 4.4), (3, 2.8)):
        spike(m, [(x0, 9 * sg, 27.4 - f.drop), (x0 - 0.8, (10 + h * 0.4) * sg, 27.4 + h - f.drop)], 1.0, 0.6, "ivory" if x0 == 0 else "st_acid")
    if sg > 0:
        put(m, s & (np.abs(X) < 1) & (z > 26.5) & (y < 9), "orange", only_solid=True)


def mantis_arm(m, l):
    put(m, l.band(12.4, 18.5, g=1), "st_beetle")
    for q in (14, 17):
        put(m, l.band(q, q + 1, g=1), "ivory2")
    e = l.band(8, 26, g=7, u1=0, corner=False) & (np.abs(l.W - 0.5) < 1)
    r = -l.U - l.hu                                              # the scythe: hinged at the wrist, its point behind the shoulder blade
    edge = 1.2 + (l.Q - 11) * 0.5
    blade = e & (r > 0) & (r < edge) & (l.Q > 11) & (l.Q < 21.5) & (r > (l.Q - 16.5) * 1.05)
    put(m, blade, "st_acid")
    put(m, blade & (r < edge - 1.6), "st_beetle2")
    teeth = e & (r > edge - 0.1) & (r < edge + 1.0) & (l.Q > 12) & (l.Q < 21) & (np.floor(l.Q) % 2 == 0)
    put(m, teeth, "ivory")


def mantis_leg(m, f, l, gap):
    for q in (3, 5, 7):
        put(m, l.band(q, q + 1, g=2, u0=1.0) & (np.abs(l.W) < 1.6) & gap, "ivory2")
    put(m, l.band(8, 13, g=4, u0=1.4) & (np.abs(l.W) < 1) & (l.U < l.hu + 1.4 + (l.Q - 8) * 0.8) & gap, "st_acid")
    out = l.W - l.hw
    for q in (4, 7, 11):
        if l.side > 0 or q < 9:
            put(m, l.band(q, q + 1.1, g=3, w0=0, corner=False) & (np.abs(l.U) < 1) & (out > 0) & (out < 2.2), "st_acid")


# ---------------------------------------------------------------- nightjar
# The night bird: a shroud of barred feathers over a trooper's kit, an owl on the back.

FEA, FEA2 = "fabric_oat2", "bark"


def feathers(m, sel, z0, row, mats=(FEA, FEA2, "ivory2")):
    """A row of hanging feathers: sel, down to a scalloped edge at z0, barred."""
    along = np.floor(np.where(AY < 6, Y, X) + row)
    low = z0 + (along % 3 == 0) * 1.4
    s = sel & (Z > low)
    put(m, s, mats[0])
    put(m, s & (np.floor(Z - z0 + (along % 2)) % 3 == 1), mats[1])
    put(m, s & (Z < low + 1), mats[2])


def nightjar_helm(m, d):
    for sg in (1, -1):                                            # ear tufts, barred
        spike(m, [(-1, 5 * sg, 37), (-2.5, 6.8 * sg, 41), (-5, 7.6 * sg, 45)], 1.7, 0.7, FEA, )
        spike(m, [(0, 5.6 * sg, 38), (-1.4, 7 * sg, 41.4)], 0.8, 0.7, "ivory2")
    for sg in (1, -1):
        y = Y * sg                                               # the owl's pale brow, a V over the lenses
        put(m, (X > 3) & (X < 8) & (y > 0) & (y < 7) & (np.abs(Z - 36.4 - y * 0.42) < 0.9), "ivory2")
    seg(m, (7, 0, 35), (9, 0, 32), 1.0, "ochre", mirror=False)   # the breather's beak
    seg(m, (9, 0, 32), (9, 0, 30), 0.8, "ochre2", mirror=False)
    ring = (np.abs(X) < 7) & (AY < 6.4) & ~((np.abs(X) > 6) & (AY > 5.4)) & (X < 3)
    feathers(m, ring & (Z < 35) & (X < -3), 29, 0)


def nightjar_body(m, f, d, hang):
    q = (np.abs(X) < 6.4) & (AY < 8) & ~((np.abs(X) > 5.4) & (AY > 7)) & (Z < 27.6)
    feathers(m, q & (Z < 25.6) & (X < 1), 19.5, 1)
    feathers(m, q & (np.abs(X) < 6), 23.6, 0)
    m.box(5, -5, 18, 7, 6, 23, "olive2")                         # the magazine rack, over the shroud
    for y in (-5, -1, 3):
        m.box(6, y, 18, 7.9, y + 3, 24, "olive")
        m.box(6, y, 22, 7.9, y + 3, 24, "st_ink")
        m.box(7, y + 1, 19, 8.6, y + 2, 21, "ivory2")
    for y in (-4, 4):                                            # a charge of light on each side of the belt
        m.box(4, y - 1, 11, 6, y + 1, 15, "st_ash")
        m.box(5, y - 1, 12, 6.5, y + 1, 14, "green_glow_dim")
    rows = mirror(("W.....", "WW...W", "WWWWWW", "WKKKWW", "WKGKWW", "WKKKWO", ".WWWOO", ".FWWWO", "..FWFW", "...FWF", "....FW"))
    m.box(-7, -6, 15, -5, 6, 26, "olive2")                       # the owl, painted on the back plate
    m.box(-7, -6, 25, -5, -5, 26, 0)
    m.box(-7, 5, 25, -5, 6, 26, 0)
    art(m, "back", 26, rows, {"W": "ivory", "K": "st_ink2", "G": "green_glow_dim", "O": "ochre", "F": "ivory2"})
    m.box(-7, 4, 26, -6, 5, 34, "st_ink2")
    m.box(-7, 4, 33, -6, 5, 34, "green_glow_dim")


def nightjar_pad(m, f, y, z, sg, d):
    for i in range(3):                                            # a folded wing, three rows of feathers
        s = (np.abs(X) < 4.6) & (y > 5) & (y < 9 + i * 0.8) & ~((np.abs(X) > 3.6) & (y > 8 + i * 0.8)) & (z < 28.6 - i * 2.6)
        zz = 24.6 - i * 2.7
        along = np.floor(X + i)
        low = zz + (along % 3 == 0) * 1.4
        s &= z > low
        put(m, s, FEA if i != 1 else "olive2")
        put(m, s & (np.floor(z - zz + (along % 2)) % 3 == 1), FEA2 if i != 1 else "olive")
        put(m, s & (z < low + 1), "ivory2")
    if sg > 0:
        put(m, cap(X, y, z, 26, 28.7, 3, 9) & (np.abs(X) < 1), "orange", only_solid=True)
    else:
        m_l = (np.hypot(X - 1, z - 27) < 1.9) & (y > 8) & (y < 10.6)          # a lamp
        put(m, m_l, "st_ink")
        put(m, m_l & (np.hypot(X - 1, z - 27) < 1) & (y > 9.4), "green_glow_dim")


def nightjar_arm(m, l):
    put(m, l.band(12, 18, g=1), "olive2")
    for q in (13, 15.6):
        put(m, l.band(q, q + 1, g=1), "ivory2")
    for w in (-1, 1):                                            # talons over the knuckles
        put(m, l.band(8.6, 12, g=2, u0=0, corner=False) & (np.abs(l.W - w) < 0.6), "ochre")


def nightjar_leg(m, f, l, gap):
    x, y, z = l.foot
    along = np.floor(l.W + l.U)
    put(m, l.band(8.5 + 0, 14, g=1) & (l.Q > 9 + (along % 3 == 0) * 1.4) & gap & ((l.side > 0) | (l.U > 0)), FEA)
    put(m, l.band(8.5, 14, g=1) & (np.floor(l.Q + (along % 2)) % 3 == 1) & gap & ((l.side > 0) | (l.U > 0)), FEA2, only_solid=True)
    put(m, l.band(6.6, 9.4, g=2, u0=1.2) & (np.abs(l.W) < 1.8) & gap, "ivory2")
    for w in (-1.6, 0, 1.6):                                     # and on the boots
        put(m, (X > x + 3) & (X < x + 6) & (np.abs(Y - y - w) < 0.6) & (Z > z) & (Z < z + 2.4 - (X - x - 3) * 0.4) & gap, "ochre")


# ------------------------------------------------------------------ mirage
# Broken glass: a suit caught halfway through vanishing, its pieces still in the air.


def shard(m, c, h, w, t, lean=(0, 0), mats=("helix_white", "helix_cyan"), ax="x"):
    """An upright splinter at c, h tall, w wide, t thick; lean per voxel of height."""
    k = (Z - c[2]) / h
    n, a = (X, Y) if ax == "x" else (Y, X)                        # thin along ax
    cn, ca = (c[0], c[1]) if ax == "x" else (c[1], c[0])
    d = a - ca - (Z - c[2]) * lean[0]
    ww = w * np.where(k < 0.35, k / 0.35, (1 - k) / 0.65)
    s = (k > 0) & (k < 1) & (np.abs(d) < np.maximum(ww, 0.55)) & (np.abs(n - cn - (Z - c[2]) * lean[1]) < t)
    put(m, s, mats[0])
    put(m, s & (d > ww - 1.1), mats[1])


def mirage_helm(m, d):
    for sg in (1, -1):                                            # a crown of splinters behind the visor
        for (x, y, z, h, w) in ((-2, 4.6, 36, 11, 1.7), (-4, 2.2, 37.5, 10, 1.4)):
            shard(m, (x, y * sg, z), h, w, 0.8, lean=(0.16 * sg, -0.25))
    art(m, "front", 38, mirror(("....", "GK..", "GGK.", ".GGG", "..GG", "...W", "..W.")), pal(d, G="neon_cyan", K="st_ink2", W="helix_cyan"))


def mirage_body(m, f, d, hang):
    q = AY + np.abs(Z - 22) * 0.75                                # the prism
    put(m, (X > 4) & (X < 7) & (q < 4.4), "helix_white")
    put(m, (X > 5) & (X < 7.6) & (q < 3.2), "helix_cyan")
    put(m, (X > 6) & (X < 8) & (q < 1.8), "neon_cyan")
    for y, z, h, w in ((-5.4, 13, 7, 1.2), (4.6, 11, 8, 1.4), (6, 17, 6, 1.1)):     # pieces adrift round the waist
        shard(m, (4.8, y, z), h, w, 0.8, lean=(0.05 * np.sign(y), 0))
    for y, z, h, w in ((0, 9, 19, 2.6), (3.6, 10, 15, 1.9), (-3.6, 12, 14, 1.9), (6.6, 14, 11, 1.5), (-6.6, 9, 11, 1.5)):   # a fan of mirror behind
        shard(m, (-6.6 - (abs(y) < 1), y, z), h, w, 0.9, lean=(0.05 * np.sign(y), -0.02), mats=("helix_white" if abs(y) < 5 else "st_haze2", "helix_cyan"))
    put(m, (X < -6) & (AY < 0.99) & (Z > 14) & (Z < 24), "neon_cyan", only_solid=True)


def mirage_pad(m, f, y, z, sg, d):
    s = cap(X, y, z, 22, 28, 3.6, 9.6)
    put(m, s, "st_haze")
    put(m, s & (z < 23), "helix_cyan")
    dz = f.drop
    for i, (x, yy, zz, h, w) in enumerate(((1.5, 9.8, 20, 13, 2.2), (-2, 10.4, 22, 14, 2.0), (4.2, 8.6, 23, 8, 1.4))):      # slabs of mirror, on edge
        shard(m, (x, yy * sg, zz - dz), h, w, 0.9, lean=(-0.12, 0.08 * sg), ax="y", mats=("helix_white" if i != 1 else "st_haze2", "helix_cyan"))
    if sg > 0:
        put(m, s & (np.abs(X) < 1) & (z > 26), "orange", only_solid=True)


def mirage_arm(m, l):
    if l.side < 0:                                               # this arm has all but gone
        put(m, l.band(9.9, 22), "glass")
        n = (np.floor(X) * 7 + np.floor(Y) * 13 + np.floor(Z) * 5) % 9
        put(m, l.band(9.9, 22) & (n < 1), "helix_cyan")
        put(m, l.band(12.6, 13.6, g=1), "helix_cyan")
        return
    put(m, l.band(12, 19, g=1), "st_haze2")
    put(m, l.band(12, 19, g=2, w0=0) & (np.abs(l.U) < (l.Q - 11) * 0.34), "helix_white")
    put(m, l.band(12, 19, g=2, w0=0) & (np.abs(l.U) < 1) & (l.Q > 14), "neon_cyan")


def mirage_leg(m, f, l, gap):
    r = np.abs(l.W) + np.abs(l.Q - 9.4) * 0.6                     # splinters for knees and shins
    put(m, l.band(1.5, 8, g=2, u0=1.2) & (np.abs(l.W) < 0.6 + (l.Q - 1) * 0.26) & gap, "st_haze2")
    put(m, l.band(1.5, 8, g=2, u0=1.2) & (np.abs(l.W) < 1) & gap, "helix_cyan")
    put(m, l.band(5.5, 13.6, g=3, u0=1.4) & (r < 2.5) & gap, "helix_white")
    put(m, l.band(10.4, 14, g=1, w0=0) & (l.Q > 11 + l.U * 0.6) & gap, "st_haze2")


# ----------------------------------------------------------------- corvid
# The plague raven: bone skulls and long feathers with an oily sheen.

SHEEN = "jet_deep"


def raven(m, x, y, z, sg):
    """A raven's skull looking forward."""
    q = ((X - x) / 3.0) ** 2 + ((Y - y) / 2.2) ** 2 + ((Z - z) / 2.4) ** 2
    put(m, q < 1, "ivory")
    spike(m, [(x + 2, y, z - 0.3), (x + 5, y, z - 1), (x + 7.4, y, z - 3.2)], 1.35, 0.6, "ivory2")
    put(m, (q < 1.4) & (np.hypot(X - x - 1, Z - z - 0.2) < 1.1) & ((Y - y) * sg > 0.8), "st_ink2", only_solid=True)


def corvid_helm(m, d):
    for sg in (1, -1):
        q = np.hypot(Y - 2.8 * sg, Z - 35.6)
        put(m, (X > 3) & (X < 7) & (q < 2.6), "brass")
        put(m, (X > 4) & (X < 7) & (q < 1.6), "window_dim")
        put(m, (X > 5) & (X < 7) & (np.hypot(Y - 2.3 * sg, Z - 36.2) < 0.8), "fire_yellow")
    for y0, h, c in ((5.6, 9, "ivory"), (6.4, 6.5, "ivory2"), (5.0, 7.5, SHEEN)):       # plumes in the hat band
        x0 = {9: -1, 6.5: 1.4, 7.5: -3.2}[h]
        spike(m, [(x0, y0, 40), (x0 - 1.4, y0 + 1.4, 40 + h * 0.6), (x0 - 4, y0 + 1.0, 40 + h)], 1.1, 0.6, c)
    rad = np.hypot(X + 0.5, Y)
    put(m, (rad < 5.6) & (rad > 4) & (Z > 40.2) & (Z < 41.2), "brass", only_solid=True)
    put(m, (rad > 7.8) & (rad < 9) & (Z > 37) & (Z < 38.2) & (np.floor(X + Y) % 3 == 0) & (X < 5), "st_ash")


def corvid_body(m, f, d, hang):
    art(m, "front", 26, mirror(("..III", ".IIII", "IIIII", "IKKII", "IKKKI", ".IIII", "..iIi", "...iI", "...iI", "....i", "....i")), {"I": "ivory", "i": "ivory2", "K": "st_ink2"}, out=2)
    for k in range(9):                                            # the chain it hangs by
        put(m, (X > 4) & (X < 7) & (np.abs(AY - 6.4 + k * 0.25) < 0.6) & (Z > 27 - k) & (Z < 28 - k) & (k % 2 == 0), "brass")
    m.box(4, -6, 13, 6, 6, 16, "bark2")
    for y, c in ((-6, "green_glow_dim"), (-3, "neon_violet"), (2, "window_dim"), (5, "neon_cyan2")):
        m.box(5, y, 11, 7, y + 2, 15, c)
        m.box(5, y, 15, 7, y + 2, 16, "brass")
    m.box(-1, 6, 10, 2, 9, 11, "brass")                          # a lantern on the left hip
    m.box(-1, 6, 11, 2, 9, 14, "window_dim")
    m.box(-1, 6, 14, 2, 9, 15, "brass")
    if hang("cape"):
        for i, z in enumerate((21, 16, 11, 7)):                   # feather tips that catch the light
            tip = z - (np.floor(Y + i) % 3)
            put(m, (X < -4) & (Z < tip) & (Z > tip - 1.1) & (AY < 9), SHEEN if i % 2 else "heat_blue", only_solid=True)
        art(m, "back", 27, mirror(("I.......", "II.....I", "III...II", ".IIIIIII", ".iIIIIII", "..iIiIII", "...i.iII", "......II", ".....iIi", "....i.i.")), {"I": "ivory", "i": "ivory2"}, out=1)


def corvid_pad(m, f, y, z, sg, d):
    for i in range(3):                                            # long feathers, then the skull on top
        zz = 23.6 - i * 2.8
        low = zz + (np.floor(X + i) % 3) * 0.9
        s = (np.abs(X) < 4.8) & (y > 5) & (y < 9 + i * 0.9) & (z > low) & (z < 28 - i * 2.6)
        put(m, s, "st_ash" if i % 2 else "st_ink")
        put(m, s & (z < low + 1), SHEEN)
    raven(m, -0.5, 8.6 * sg, 28.4 - f.drop, sg)


def corvid_arm(m, l):
    put(m, l.band(12, 18, g=1), "bark2")
    for q in (12.6, 15, 17):
        put(m, l.band(q, q + 1, g=1), "brass")
    put(m, l.band(12, 18, g=2, w0=0) & (np.abs(l.U) < 1), "ivory2")
    for w in (-1, 1):                                            # bone claws on the glove
        put(m, l.band(8, 12, g=2, u0=0, corner=False) & (np.abs(l.W - w) < 0.6), "ivory")


def corvid_leg(m, f, l, gap):
    x, y, z = l.foot
    r = np.hypot(l.W, (l.Q - 10) * 0.8)
    put(m, l.band(6.4, 12.6, g=3, u0=1.4) & (r < 2.2) & gap, "ivory")
    put(m, l.band(6.4, 9, g=4, u0=1.4) & (np.abs(l.W) < 1) & gap, "ivory2")
    put(m, l.band(9.8, 10.9, g=3, u0=1.4) & (np.abs(np.abs(l.W) - 1.5) < 0.6) & gap, "st_ink2")
    for w in (-1.6, 0, 1.6):
        put(m, (X > x + 3) & (X < x + 6) & (np.abs(Y - y - w) < 0.6) & (Z > z) & (Z < z + 2.4 - (X - x - 3) * 0.4) & gap, "ivory2")


# ------------------------------------------------------------------ cobra
# The snake king: a great gold collar, and live cobras reared on each shoulder.


def cobra_helm(m, d):
    w = np.interp(Z, (25, 28, 32, 36, 40, 42), (4.5, 7, 10, 10.4, 7.5, 4))
    hood = (X > -5) & (X < 0) & (AY < w) & (Z > 25.5) & (Z < 42)
    front = hood & (X > -2) & (X < -1)
    put(m, front, "gold", only_solid=True)
    put(m, front & (AY < w - 1.2) & (np.floor(Z) % 3 == 1), "teal2", only_solid=True)
    put(m, front & (AY < w - 1.2) & (np.floor(Z) % 3 == 2), "st_ink", only_solid=True)
    put(m, (X < -4) & (Z > 28) & (Z < 39) & (np.abs(AY - 5) < 0.6), "gold2", only_solid=True)
    put(m, (X < -4) & (AY < 4.4) & (Z > 25) & (Z < 34.4), "st_ink", only_solid=True)
    art(m, "back", 34, mirror(("..T", ".T.", ".T.", "..T", "..T", ".T.", "..T", "..T")), {"T": "gold"})
    for sg in (1, -1):
        spike(m, [(6.6, 1.8 * sg, 33), (7.4, 1.8 * sg, 28.6)], 0.95, 0.5, "ivory")
    seg(m, (8, 0, 33.4), (11, 0, 32), 0.6, "neon_red2", mirror=False)      # its tongue
    for sg in (1, -1):
        seg(m, (11, 0, 32), (12.6, 1.4 * sg, 31), 0.6, "neon_red2", mirror=False)


def cobra_body(m, f, d, hang):
    r = np.hypot(Y, (Z - 30.5) * 1.0)                              # a broad collar of gold and turquoise
    for lo, hi, c, x1 in ((3, 5, "gold", 7), (5, 6, "teal", 6), (6, 7.4, "gold", 7), (7.4, 8.6, "corv_navy", 6), (8.6, 10, "gold2", 7)):
        s = (X > 3) & (X < x1) & (r > lo) & (r < hi) & (AY < 6) & (Z < 28)
        put(m, s, c)
        if c == "gold2":
            put(m, s & (np.floor(Y) % 2 == 0), "gold")
    m.box(6, -1, 22, 8, 1, 25, "neon_amber")
    m.box(4, -6, 13, 6, 6, 16, "gold")
    m.box(5, -2, 12, 7, 2, 17, "corv_navy")
    m.box(6, -1, 13, 8, 1, 16, "neon_amber")
    s = (X > 3) & (X < 6) & (AY < 3 - (14 - Z) * 0.12) & (Z > 6) & (Z < 13)      # a hanging tongue of cloth
    put(m, s, "corv_navy")
    put(m, s & ((AY > 1.8) | (Z < 7.2)), "gold")
    for z, w in ((15, 2.6), (19.5, 3.8), (24, 4.6)):              # a diamondback, gold round turquoise
        q = AY / w + np.abs(Z - z) / 2.6
        put(m, (X < -4) & (X > -6.6) & (q < 1.05), "gold")
        put(m, (X < -4) & (X > -7) & (q < 0.5), "teal")


def cobra_pad(m, f, y, z, sg, d):
    for i in range(3):
        s = cap(X, y, z, 24.6 - i * 2.4, 28 - i * 2.2, 4 - (i == 0), 9.4 + i * 0.7)
        put(m, s, ("gold2", "st_ash", "st_ink")[i])
        put(m, s & (z < 25.6 - i * 2.4), "gold")
    dz = f.drop
    neck = [(0, 8.4 * sg, 26 - dz), (1, 11 * sg, 28 - dz), (2, 12 * sg, 31 - dz), (5, 12.2 * sg, 31.6 - dz)]
    spike(m, neck, 1.5, 1.3, "gold")
    h = np.abs(Y - 12 * sg)                                      # its hood, spread
    w = np.interp(z, (26, 28.6, 31, 32.6), (0.8, 2.9, 2.6, 1.2))
    s = (X > 0) & (X < 2) & (z > 26) & (z < 32.6) & (h < w)
    put(m, s, "corv_navy")
    put(m, s & (h > w - 1.0), "gold")
    put(m, (X > 4) & (X < 6) & (h > 0.6) & (h < 1.8) & (z > 31.6) & (z < 33), "neon_red")


def cobra_arm(m, l):
    put(m, l.band(12, 14, g=1) | l.band(17, 19, g=1), "gold")
    put(m, l.band(14, 17, g=1), "corv_navy")
    put(m, l.band(12, 19, g=2, w0=0) & (np.abs(l.U) < 1), "gold")
    put(m, l.band(14.6, 16.4, g=3, w0=0) & (np.abs(l.U) < 1), "neon_amber")


def cobra_leg(m, f, l, gap):
    fr = l.band(1.5, 9, g=2, u0=1.2) & (np.abs(l.W) < 2) & gap
    put(m, fr, "gold")
    put(m, fr & (np.floor(l.Q) % 3 == 0), "teal2")
    r = np.hypot(l.W, l.Q - 10)
    put(m, l.band(7.6, 12.4, g=3, u0=1.4) & (r < 2.3) & gap, "gold")
    put(m, l.band(7.6, 12.4, g=4, u0=1.4) & (r < 1.2) & gap, "neon_amber")
    for q in (2, 5, 8):
        put(m, l.band(q, q + 1, g=1) & gap, "gold2")
    if l.side > 0:
        ang = np.arctan2(l.W, l.U) / (2 * np.pi)
        put(m, l.band(9, 14.4, g=1) & (((l.Q / 3.4 + ang) % 1.0) < 0.4) & gap, "gold")


# ---------------------------------------------------------------- foxfire
# The shrine fox: masks, a straw rope with paper charms, three tails, cold flames.


def flame(m, x, y, z, h, w=1.5):
    spike(m, [(x, y, z), (x - 0.6, y, z + h * 0.45), (x - 2.0, y, z + h)], w, 0.55, "neon_cyan2")
    spike(m, [(x + 0.6, y, z), (x, y, z + h * 0.35), (x - 0.8, y, z + h * 0.65)], w * 0.7, 0.5, "helix_glow")


def foxfire_helm(m, d):
    art(m, "front", 37, mirror(("KK..R", ".KK.R", "GGKK.", ".GGK.", ".....")), {"K": "st_ink2", "G": "neon_cyan", "R": "war_red"})
    art(m, "front", 32, mirror(("RR...", "..RR.")), {"R": "war_red"})
    for sg in (1, -1):
        put(m, (X > -1) & (X < 2) & (np.abs(Y * sg - 3.8) < 1.0) & (Z > 38) & (Z < 42), "war_red2", only_solid=True)
        for z in (31, 28.6):                                     # tufts at the cheeks
            spike(m, [(1, 4.6 * sg, z), (-1.6, 7.6 * sg, z - 1.4)], 1.2, 0.6, "ivory")


def foxfire_body(m, f, d, hang):
    for k in range(13):                                           # big beads, every third one lit
        t = (k - 6) / 6.0
        y, z = t * 6.0, 19.4 + abs(t) ** 1.6 * 7.4
        c = np.sqrt((X - 5.6 + abs(t) * 0.8) ** 2 + (Y - y) ** 2 + (Z - z) ** 2) < 1.2
        put(m, c, "neon_cyan" if k % 3 == 0 else "war_red2")
    a, b = np.abs(X) - 4.6, AY - 6.6                              # the rope, twisted
    s = (a < 0.6) & (b < 0.6) & ~((a < -1.4) & (b < -1.4)) & (Z > 14) & (Z < 17)
    put(m, s, "atlas_cream")
    put(m, s & (np.floor(np.where(AY > 6, X, Y) + Z) % 3 == 0), "fabric_oat2")
    for y in (-4, 3):                                             # folded paper lightning
        for i, (dy, z) in enumerate(((0, 12), (1, 10), (0, 8))):
            m.box(6, y + dy - 1, z, 7, y + dy + 1, z + 2, "helix_white")
    m.box(5, -1, 13, 8, 1, 18, "war_red")                         # and the knot
    for sg in (1, -1):                                            # a tail each side of the first, fanned up
        pts = [(-5, 1 * sg, 14), (-9, 3.6 * sg, 12.5), (-11, 6 * sg, 17), (-10, 6.6 * sg, 22), (-9, 6.0 * sg, 26.5)]
        for (p0, p1), r, c in zip(zip(pts, pts[1:]), (1.5, 2.3, 2.0, 1.2), ("ivory", "ivory", "ivory2", "neon_cyan")):
            seg(m, p0, p1, r, c, mirror=False)
    art(m, "back", 27, mirror(("..I..", "..II.", "..III", "..III", "...IR", "....I", "....R")), {"I": "ivory", "R": "war_red"}, out=1)


def foxfire_pad(m, f, y, z, sg, d):
    s = cap(X, y, z, 21.4, 28, 4, 9.6)
    put(m, s, "st_ash")
    put(m, s & (z < 22.6), "teal2")
    side_art(m, f, sg, 30, ("W......W", "WW....WW", "WWW..WWW", "WWWRRWWW", "WKKWWKKW", "WWGKKGWW", ".WWWWWW.", ".RWWWWR.", "...KK..."), {"W": "ivory", "R": "war_red", "K": "st_ink2", "G": "neon_cyan"}, out=2)
    dz = f.drop
    flame(m, -2.6, 7.6 * sg, 27 - dz, 8.5)
    flame(m, 0.4, 8.2 * sg, 27 - dz, 5.5, 1.2)
    if sg > 0:
        put(m, s & (np.abs(X) < 1) & (z > 27), "orange", only_solid=True)


def foxfire_arm(m, l):
    ang = np.floor(l.U + l.W)
    lick = l.band(12.4, 20, g=2, u1=9) & (l.Q < 14.4 + (ang % 3) * 1.6)
    put(m, l.band(12.4, 14, g=2), "ivory")
    put(m, lick & (l.W > -1), "neon_cyan2")
    put(m, lick & (l.W > -1) & (l.Q < 13.6 + (ang % 3) * 0.9), "helix_glow")
    put(m, l.band(12, 13, g=2), "ivory")
    for w in (-1, 1):
        put(m, l.band(8.4, 11.6, g=2, u0=0, corner=False) & (np.abs(l.W - w) < 0.6), "ivory2")


def foxfire_leg(m, f, l, gap):
    put(m, l.band(7.4, 8.6, g=2) & gap, "war_red2")
    put(m, l.band(8.6, 11, g=2, u0=1.4) & (np.abs(l.W) < 1.8) & gap, "ivory")
    along = np.floor(l.U + l.W)
    if l.side > 0:
        put(m, l.band(10, 14, g=1, w0=0) & (l.Q < 12 + (along % 3)) & gap, "neon_cyan2")


# ------------------------------------------------------------------- mako
# Jaws everywhere: across the chest, round each shoulder, and a fin down the back.


def teeth(m, sel, along, z, top, h, mat="ivory"):
    """A row of points hanging from top (h < 0: standing up from it)."""
    k = np.abs((along % 2.0) - 1.0)                               # 0 at a point's middle
    s = sel & ((z < top) & (z > top - h + k * h * 0.7) if h > 0 else (z > top) & (z < top - h - k * -h * 0.7))
    put(m, s, mat)


def mako_helm(m, d):
    for sg in (1, -1):
        put(m, (X > 3) & (X < 7) & (Y * sg > 2.8) & (Y * sg < 6) & (Z > 36.4) & (Z < 38.4), "st_ink2", only_solid=True)
        put(m, (X > 4) & (X < 6) & (Y * sg > 2.8) & (Y * sg < 6) & (Z > 36.8) & (Z < 38), "neon_red", only_solid=True)
        for x0 in (-4, -2, 0):
            put(m, (X > x0) & (X < x0 + 1) & (Y * sg > 4) & (Z > 29.6) & (Z < 34.6), "war_red", only_solid=True)
    fin = (AY < 1) & (Z > 40) & (X < 3)
    lead = fin & (m.g != 0) & (np.roll(m.g, -1, 0) == 0)
    put(m, lead, "st_haze2")
    for a, b in (((6, 2.4, 40), (2, 3.4, 39.5)), ((7, 1, 39.4), (3, 1.4, 40.4))):      # old scars
        seg(m, a, b, 0.6, "st_haze2", mirror=False)
    ring = (X > 1) & (X < 8.6) & (AY < 5.6) & (Z > 32) & (Z < 34.6)
    put(m, ring & (m.g == _id("ivory")), "helix_white")


def mako_body(m, f, d, hang):
    q = (Y / 6.4) ** 2 + ((Z - 21) / 5.6) ** 2                    # the great mouth
    s = (X > 3) & (X < 7) & (AY < 6.6)
    put(m, s & (q < 1.1) & (X < 6), "st_ink2")
    put(m, s & (q < 1.12) & (q > 0.66), "war_red")
    put(m, s & (q < 1.32) & (q > 0.98) & (X < 6.4), "st_haze2")
    a = np.floor(Y) % 2 == 0
    put(m, (X > 4) & (X < 7.6) & (q < 0.86) & (np.abs(Z - 21) > 1.6 + (~a) * 1.4), "ivory")
    m.box(4, -6, 12, 6, 6, 15, "bark2")                          # a belt of teeth
    for y in (-4.5, -1.5, 1.5, 4.5):
        for k in range(4):                                       # each a clean point
            put(m, (X > 5) & (X < 7) & (np.abs(Y - y) < 1.6 - k * 0.45) & (Z > 13 - k) & (Z < 14 - k), "helix_white")
    u = -X - 4                                                   # the fin, over a pale spine
    fin = (AY < 1) & (u > 0) & (Z > 14.5 + u * 0.35) & (Z < 27.5 - u * 0.85)
    put(m, (X < -4) & (X > -6.6) & (AY < 4.4) & (Z > 15) & (Z < 27), "st_haze")
    put(m, (X < -4) & (X > -6.6) & (AY < 4.4) & (Z > 15) & (Z < 27) & (np.floor(Z) % 3 == 0), "st_ash")
    put(m, fin, "st_ash")
    put(m, fin & (Z > 27.5 - u * 0.85 - 1.5), "st_haze2")
    for sg in (1, -1):
        for z in (18, 20.5, 23):
            put(m, (X < -4) & (Y * sg > 1.4) & (Y * sg < 4) & (np.abs(Z - z - (Y * sg - 1.4) * 0.5) < 0.6), "war_red", only_solid=True)


def mako_pad(m, f, y, z, sg, d):
    q = ((X + 0.6) / 5.6) ** 2 + ((y - 7.4) / 4.2) ** 2 + ((z - 26) / 3.6) ** 2
    s = (q < 1) & (z > 24.6)
    put(m, s, "st_ash")
    put(m, s & (z < 25.7), "st_haze2")
    low = ((X + 0.6) / 5.4) ** 2 + ((y - 7.2) / 3.9) ** 2          # the mouth under it: gum, teeth, throat
    put(m, (low < 0.72) & (z > 20.6) & (z < 24.8) & (y > 4.6), "st_ink2")
    put(m, (low < 1) & (low > 0.6) & (z > 23.8) & (z < 24.8) & (y > 5), "war_red")
    along = np.where(y > 9, X, Y) + 100
    rim = (low < 1.02) & (low > 0.62) & (y > 5)
    teeth(m, rim, along, z, 23.9, 2.6, "helix_white")
    jaw = (low < 0.96) & (y > 4.8) & (z > 19) & (z < 20.8)
    put(m, jaw, "st_haze2")
    teeth(m, rim, along + 1, z, 20.6, -1.6, "ivory")
    fin = (np.abs(y - 8.4) < 0.9) & (X < 2) & (X > -5) & (z > 28) & (z < 29.6 + (2 - X) * 0.75)
    put(m, fin, "st_ash" if sg < 0 else "orange")
    put(m, (np.abs(y - 10.6) < 1.4) & (np.hypot(X - 2, z - 26.8) < 0.9), "neon_red", only_solid=True)


def mako_arm(m, l):
    put(m, l.band(12, 18, g=2, w0=0) & (np.abs(l.U) < 1.6), "st_haze2")
    for q in (13, 15, 17):
        put(m, l.band(q, q + 1, g=2, w0=0) & (np.abs(l.U) < 1.6), "st_ash")
    back = -l.U - l.hu
    e = l.band(9, 25, g=7, u1=0, corner=False) & (np.abs(l.W - 0.5) < 1) & (l.Q > 12) & (l.Q < 21.5)
    fin = e & (back > 0) & (back < (l.Q - 11) * 0.62) & (back > (l.Q - 18.6) * 1.7)
    put(m, fin, "st_ash")
    put(m, fin & (back > (l.Q - 11) * 0.62 - 1.2), "st_haze2")


def mako_leg(m, f, l, gap):
    fr = l.band(1.5, 9, g=2, u0=1.2) & (np.abs(l.W) < 1.8) & gap
    put(m, fr, "st_haze2")
    put(m, fr & (np.floor(l.Q) % 3 == 0), "st_haze")
    jaw = l.band(8.4, 12.6, g=3, u0=1.4) & (np.abs(l.W) < 2.4) & gap
    put(m, jaw, "st_ash")
    put(m, jaw & (l.Q > 9.4) & (l.Q < 11.4), "war_red")
    put(m, jaw & (l.Q > 9.4) & (l.Q < 11.4) & (np.floor(l.W + 0.5) % 2 == 0), "ivory")
    b2 = -l.U - l.hu
    fin = l.band(1, 9, g=6, u1=0, corner=False) & (np.abs(l.W) < 1) & (b2 > 0) & (b2 < 1 + (l.Q - 2) * 0.7) & (l.Q > 2) & (l.Q < 8) & gap
    put(m, fin, "st_ash")
    put(m, fin & (b2 > (l.Q - 2) * 0.7 - 0.2), "st_haze2")


# ----------------------------------------------------------------- static
# Loud: speakers on the shoulders, levels jumping on the chest, a sound system behind.


def cone(m, cx, cz, r, sel, hot, rim="helix_white2"):
    """A speaker facing out of sel's surface, round in the (cx, cz) plane."""
    put(m, sel & (np.hypot(*cx) < r), rim, only_solid=True)
    put(m, sel & (np.hypot(*cx) < r - 0.9), "st_ink2", only_solid=True)
    put(m, sel & (np.hypot(*cx) < r - 1.7), hot, only_solid=True)
    put(m, sel & (np.hypot(*cx) < r - 2.6), "st_ink2", only_solid=True)


BARS = ("neon_pink", "neon_pink", "neon_violet", "neon_violet", "neon_cyan", "neon_cyan")


def static_helm(m, d):
    for sg in (1, -1):                                            # headphones
        s = (Y * sg > 4.6) & (Y * sg < 7.4) & (np.hypot(X, Z - 34) < 3.6)
        put(m, s, "st_ash")
        cone(m, (X, Z - 34), 0, 3.6, s & (Y * sg > 6), "neon_pink" if sg < 0 else "neon_cyan")
    band = (np.abs(X) < 1.2) & (np.hypot(Y, Z - 34) > 5.6) & (np.hypot(Y, Z - 34) < 7) & (Z > 35) & (AY > 2)
    put(m, band, "helix_white2")
    put(m, (X > 3) & (AY < 5) & (Z > 37) & (Z < 38), "helix_white2", only_solid=True)
    put(m, (X > 3) & (AY < 5) & (Z > 30) & (Z < 31), "helix_white2", only_solid=True)


def static_body(m, f, d, hang):
    put(m, (X > 3) & (X < 6) & (AY < 6) & (Z > 16) & (Z < 27), "st_ink")
    put(m, (X > 3) & (X < 6) & (AY < 6) & ((Z > 26) | (Z < 17)) & (Z > 16) & (Z < 27), "helix_white2")
    for i, h in enumerate((4, 7, 9, 6, 8, 3)):                    # the levels
        y0 = -6 + i * 2
        s = (X > 4) & (X < 7) & (Y > y0 + 0) & (Y < y0 + 1.1) & (Z > 17) & (Z < 17 + h)
        put(m, s, BARS[i])
        put(m, (X > 4) & (X < 7) & (Y > y0) & (Y < y0 + 1.1) & (Z > 18 + h) & (Z < 19 + h) & (Z < 26), "helix_white")
    m.box(4, -6, 13, 6, 6, 15, "st_ash")
    for y in range(-6, 6, 2):                                     # studs
        m.box(5, y, 13, 7, y + 1, 14, "bare_metal")
    box = (X > -8) & (X < -4) & (AY < 7) & (Z > 14) & (Z < 27) & ~((AY > 6) & ((Z > 26) | (Z < 15)))       # the sound system
    put(m, box, "st_ash")
    put(m, box & ((AY > 6) | (Z > 26) | (Z < 15)), "helix_white2")
    for sg, c in ((1, "neon_cyan"), (-1, "neon_pink")):
        cone(m, (Y - 3.2 * sg, Z - 18.4), 0, 3.4, box & (X < -7), c)
    for i, h in enumerate((2, 3, 1, 3, 2, 3)):
        put(m, box & (X < -7) & (Y > -5 + i * 1.7) & (Y < -4 + i * 1.7) & (Z > 22) & (Z < 22 + h), BARS[i])
    for sg in (1, -1):                                            # a bolt on a stalk each side
        seg(m, (-6, 6 * sg, 26), (-6, 7 * sg, 31), 0.6, "steel", mirror=False)
        put(m, (np.abs(X + 6) < 1) & (np.abs(Y - 7 * sg) < 1) & (Z > 31) & (Z < 33), "neon_pink" if sg < 0 else "neon_cyan")


def static_pad(m, f, y, z, sg, d):
    hot = "neon_cyan" if sg > 0 else "neon_pink"
    rr = np.hypot(X, z - 25)
    s = (y > 5) & (y < 11) & (rr < np.interp(y, (5, 7, 9, 11), (3.0, 3.4, 4.4, 4.6)))      # a horn, widening outward
    put(m, s, "st_ash")
    put(m, s & (y > 8) & (y < 9), hot + "2", only_solid=True)
    cone(m, (X, z - 25), 0, 4.7, s & (y > 9.9), hot)
    for x0 in (-3, -0.5, 2):                                      # spikes
        spike(m, [(x0, 8 * sg, 28 - f.drop), (x0 - 0.6, 9 * sg, 32.6 - f.drop)], 1.0, 0.55, "bare_metal")
    if sg > 0:
        put(m, s & (z > 28) & (np.abs(X) < 1), "orange", only_solid=True)


def static_arm(m, l):
    if l.side > 0:
        put(m, l.band(12, 19, g=1), "bare_metal")
        for q in (13, 15, 17):
            put(m, l.band(q, q + 1, g=1), "st_ink")
        put(m, l.band(12, 19, g=2, w0=0) & (np.abs(l.U) < 1), "neon_cyan")
    else:
        put(m, l.band(12, 18, g=1), "st_ash")
        for q in (12, 17):
            put(m, l.band(q, q + 1, g=1), "helix_white2")
        for q in (13.4, 15.4):                                   # studs round the cuff
            put(m, l.band(q, q + 1, g=2) & (np.floor(l.U + l.W) % 2 == 0), "bare_metal")
        put(m, l.band(18.6, 21, g=1), "neon_pink2")


def static_leg(m, f, l, gap):
    hot = "neon_cyan" if l.side > 0 else "neon_pink"
    r = np.hypot(l.W, l.Q - 9.6)
    put(m, l.band(6.6, 13, g=3, u0=1.4) & (r < 2.6) & gap, "helix_white2")
    put(m, l.band(6.6, 13, g=3, u0=1.4) & (r < 1.4) & gap, hot)
    for q in (2.4, 4.4):                                         # buckled boots
        put(m, l.band(q, q + 1, g=2) & gap & (l.U > -1), "bare_metal")
    put(m, l.band(1, 8, g=2, w0=0) & (np.abs(l.U) < 1) & gap, hot)


# ------------------------------------------------------------------ widow
# Silver web over black, a red hourglass, and her children on her shoulders.

WEB = "st_haze2"


def web(m, sel, a, b, n=8, ring=2.6):
    """A spider's web round (0, 0) of the plane (a, b), on what sel covers."""
    r = np.hypot(a, b)
    t = (np.arctan2(b, a) / (2 * np.pi) * n) % 1.0
    near = np.minimum(t, 1 - t) * 2 * np.pi * r / n
    sag = r + np.minimum(t, 1 - t) * 1.6
    put(m, sel & ((near < 0.55) | ((sag % ring) < 0.8)), WEB, only_solid=True)


def spider(m, x, y, z, sg):
    put(m, (X - x) ** 2 / 4 + (Y - y) ** 2 / 3.6 + (Z - z) ** 2 / 3.4 < 1, "st_ink")
    q = (X - x + 3.4) ** 2 / 7.4 + (Y - y) ** 2 / 6 + (Z - z - 0.8) ** 2 / 6
    put(m, q < 1, "st_ink")
    put(m, (q < 1) & (Z > z + 1.4) & (np.abs(Y - y) < 1.1), "neon_red")
    for y0 in (-0.8, 0.8):
        put(m, (X > x + 1) & (X < x + 3) & (np.abs(Y - y - y0) < 0.6) & (np.abs(Z - z - 0.4) < 0.6), "neon_red")
    for i, dx in enumerate((3.4, 1.6, -1.2, -3.4)):               # legs over the edge, tips pale
        k0, k1 = (x + dx * 0.6, y + 2.6 * sg, z + 1.6), (x + dx * 1.25, y + 3.4 * sg, z - 3.4 - (i % 2))
        seg(m, (x + dx * 0.2, y, z), k0, 0.65, "st_ash", mirror=False)
        seg(m, k0, k1, 0.65, "st_ash", mirror=False)
        seg(m, k1, (k1[0], k1[1], k1[2] - 1.2), 0.6, "ivory", mirror=False)


def widow_helm(m, d):
    put(m, (X > 1) & (Z > 31) & (Z < 39), "st_ink", only_solid=True)
    web(m, (X < 3) & (Z > 28) & (m.g == _id("st_ink")), Y * 0.9, X + 1, 8, 9)
    for y, z, r in ((1.5, 34.5, 1.05), (3.5, 35.5, 0.8), (1.5, 37.5, 0.6), (4.5, 33.5, 0.6)):      # four pairs of eyes
        put(m, (X > 2) & (X < 7.6) & (np.hypot(AY - y, Z - z) < r), "neon_red", only_solid=True)
    for sg in (1, -1):
        spike(m, [(5, 1.8 * sg, 31), (7.6, 2.4 * sg, 29.6), (8, 1.4 * sg, 27.4)], 1.15, 0.6, "ivory")


def widow_body(m, f, d, hang):
    s = (X > 3) & (X < 6) & (AY < 6) & (Z > 16) & (Z < 27) & ~((X > 5) & (AY > 5))
    put(m, s, "st_ink")
    web(m, s & (X > 4), Y, Z - 22, 6, 4.2)
    h = AY - np.abs(Z - 21.5) * 0.85
    put(m, (X > 4) & (X < 7) & (h < 0) & (np.abs(Z - 21.5) < 4.6), "neon_red")
    put(m, (X > 4) & (X < 7) & (AY < 0.99) & (np.abs(Z - 21.5) < 1.6), "neon_red")
    m.box(4, -6, 13, 6, 6, 15, "war_red2")
    m.box(5, -2, 12, 7, 2, 16, "st_haze2")
    m.box(6, -1, 13, 8, 1, 15, "neon_red")
    q = ((X + 3.4) / 4.6) ** 2 + (Y / 6.6) ** 2 + ((Z - 20.6) / 7.6) ** 2      # the abdomen, webbed, the mark on it
    s = (q < 1) & (X < -3)
    put(m, s, "st_ink")
    web(m, s, Y, Z - 20.6, 8, 4.4)
    h = AY - np.abs(Z - 20.6) * 0.8
    put(m, s & (h < 0.3) & (np.abs(Z - 20.6) < 5) & (X < -4), "neon_red")
    for a, b in (((-4, 9, 37), (-3, 14, 43)), ((-3, 14, 43), (0, 15, 40)), ((-5, 12, 30), (-2, 15, 23)), ((-2, 15, 23), (1, 14.5, 18))):
        seg(m, np.array(b) * 0.55 + np.array(a) * 0.45, b, 0.8, "ivory" if b[2] in (40, 18) else "st_ash")


def widow_pad(m, f, y, z, sg, d):
    s = cap(X, y, z, 22, 27.4, 4, 9.6)
    put(m, s, "st_ash")
    put(m, s & (z < 23), "war_red")
    spider(m, 1.4, 8.2 * sg, 28.6 - f.drop, sg)
    if sg > 0:
        put(m, s & (X > 2) & (z > 25), "orange", only_solid=True)


def widow_arm(m, l):
    put(m, l.band(12.4, 18.4, g=1), "st_ink")
    web(m, l.band(12.4, 18.4, g=1), l.W * 1.2 + l.U, l.Q - 15.4, 6, 2.2)
    put(m, l.band(12, 13, g=1) | l.band(18, 19, g=1), "war_red")
    back = -l.U - l.hu
    for q in (14, 17):                                           # barbs
        put(m, l.band(q, q + 1, g=4, u1=0, corner=False) & (np.abs(l.W - 0.5) < 0.8) & (back > 0) & (back < 2.8), "ivory")


def widow_leg(m, f, l, gap):
    s = l.band(9, 14.2, g=1) & gap & ((l.side > 0) | (l.U > 0))
    put(m, s, "st_ink")
    web(m, s, l.W + l.U * 0.4, l.Q - 12, 6, 2.3)
    h = np.abs(l.W) - np.abs(l.Q - 9) * 0.5
    put(m, l.band(4.6, 12.6, g=3, u0=1.4) & (h < 0.55) & (np.abs(l.Q - 9) < 2.6) & gap, "war_red")
    for q in (3, 6):
        put(m, l.band(q, q + 1, g=1) & gap, WEB)


def _id(name):
    import voxlib
    return voxlib.M[name]


def _table(part):
    return {k[:-len(part) - 1]: v for k, v in globals().items() if k.endswith("_" + part) and not k.startswith("_")}


HELM, BODY, PAD, ARM, LEG = (_table(p) for p in ("helm", "body", "pad", "arm", "leg"))
