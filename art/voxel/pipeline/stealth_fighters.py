"""The human half of the stealth suits: samurai, ninja, soldiers, an assassin.
No animals and no props, bar the shark, by request. Each is mostly dark and matt with ONE accent, and its
detail comes from layers, straps and gear, so every plate, strap and fold is a
shade apart from what it lies on (st_ink2, st_ink, st_slate, st_ash in order).

Functions as in stealth_gear.py, which adds these to its tables. Room for guns:
nothing on the back past 9 from the middle, the right thigh (l.side < 0) clear.
"""
import numpy as np

from figure import X, Y, Z, put
from stealth import AY, art, belt, cloak, mirror, seg, skirt, sym

INK2, INK, SLATE, ASH = "st_ink2", "st_ink", "st_slate", "st_ash"


def ring(x0, x1, y1, z0, z1, corner=1.0):
    """An upright block round the middle with its edges knocked off."""
    s = (X > x0) & (X < x1) & (AY < y1) & (Z > z0) & (Z < z1)
    return s & ~((AY > y1 - corner) & ((X < x0 + corner) | (X > x1 - corner)))


def cap(y, z, z0, z1, x1, y1, y0=5):
    ax = np.abs(X)
    s = (ax < x1) & (y > y0) & (y < y1) & (z > z0) & (z < z1)
    return s & ~((ax > x1 - 1) & (y > y1 - 1)) & ~((z > z1 - 1) & ((ax > x1 - 1) | (y > y1 - 1)))


def ball(x, y, z, r):
    return (X - x) ** 2 + (Y - y) ** 2 + (Z - z) ** 2 < r * r


def straight(m, a, b, r, mat):
    seg(m, a, b, r, mat, mirror=False)


# ------------------------------------------------------------------ ronin
# Black lacquer laced in dark red, and a wide iron war hat.


def lames(m, sel, z, top, n, h=2.0, along=None):
    """Lacquer strips, each lapped by the next, its foot tied in red cord."""
    along = Y if along is None else along
    for i in range(n):
        s = sel & (z < top - i * h) & (z > top - (i + 1) * h)
        put(m, s, SLATE if i % 2 else INK)
        put(m, s & (z < top - (i + 1) * h + 1) & (np.floor(along) % 3 != 0), "st_wine")


def ronin_helm(m, d):
    put(m, ring(-5, 5, 5, 28, 38), INK2)
    m.box(4, -4, 28, 6, 4, 33, SLATE)                             # a half mask, set in a snarl
    m.box(6, -1, 31, 7, 1, 34, SLATE)
    art(m, "front", 33, mirror(("AAA.", "A...", ".KKK", "A.AA", ".AAA")), {"A": ASH, "K": INK2})
    art(m, "front", 36, mirror((".GG.",)), {"G": "neon_red2"})
    for i, z in enumerate((33, 31, 29)):                           # neck guard, three lames flared out
        r = 6.0 + i * 0.7
        s = (X < 1) & (np.hypot(X * 0.95, Y) < r) & (np.hypot(X * 0.95, Y) > r - 1.6) & (Z > z - 1) & (Z < z + 1)
        put(m, s, INK if i % 2 else SLATE)
        put(m, s & (Z < z) & (np.floor(Y) % 3 == 0), "st_wine")
    rad = np.hypot(X, Y)
    rim = np.interp(rad, (0, 2, 9.2), (44.4, 43, 37))              # the hat: a low cone, its rim just over the eyes
    hat = (rad < 9.2) & (Z < rim) & (Z > rim - 1.9) & (Z > 35.9)
    put(m, hat, INK)
    ang = np.arctan2(Y, X) / (2 * np.pi) * 12
    put(m, hat & (np.abs(ang - np.round(ang)) * rad * 0.52 < 0.5) & (rad > 1.6), SLATE)      # ribs
    put(m, hat & (rad > 8.1), ASH)
    m.box(-1, -1, 43, 1, 1, 45, ASH)
    put(m, hat & (np.hypot(X - 5, Y) < 1.9), "brass")               # the one crest, a small brass disc
    for sg in (1, -1):                                             # chin cord
        straight(m, (1, 5.4 * sg, 37), (4.4, 2.0 * sg, 28.2), 0.6, "st_wine")


def ronin_body(m, f, d, hang):
    put(m, f.torso(16, 27, g=1), INK2)
    lames(m, f.torso(15, 23, g=1), Z + f.drop, 23, 4)
    put(m, f.torso(15, 22, g=2) & (X > 0) & (AY < 5) & (np.floor(Z) % 2 == 0), INK, only_empty=True)
    art(m, "front", 27, mirror((".SS...", ".SSSSS", ".AAAAA", "..SSSS", "..RRRR")), {"S": SLATE, "A": ASH, "R": "st_wine"}, out=1)
    for y in (-4, 3):                                              # shoulder straps, toggled
        m.box(5, y, 23, 7, y + 1, 27, "st_wine")
        m.box(6, y, 24, 7, y + 1, 25, "brass")
    put(m, f.torso(13, 16, g=2), INK)                              # a wound sash, a flat knot
    put(m, f.torso(14, 15, g=2), SLATE)
    m.box(5, 1, 12, 7, 4, 16, SLATE)
    m.box(5, 2, 9, 6, 3, 12, INK)
    for z, y1, b in ((15.4, 8, 9.2), (13.4, 8.6, 9.6)):            # two swords through it on the left
        straight(m, (-2, y1, z - 2), (-9, b, z - 6.4), 0.95, INK)
        straight(m, (-6, y1 + 0.6, z - 4.4), (-7, y1 + 0.8, z - 5), 1.2, "st_wine")
        straight(m, (4, 6.6, z), (5.2, 6.4, z + 0.6), 1.7, "brass")
        straight(m, (5.4, 6.3, z + 0.8), (9.6, 5.4, z + 3), 0.85, ASH if z > 14 else SLATE)
    lames(m, ring(-6.6, -3, 5, 15, 25), Z + f.drop, 25, 5)          # the back: laced plates and a great red bow
    art(m, "back", 27, mirror(("SSSSS", "SAAAA", "SSSSS")), {"S": SLATE, "A": ASH}, out=1)
    b = (X < -5) & (X > -8)
    for sg in (1, -1):
        q = np.hypot((Y * sg - 2.4) * 0.9, (Z - 22) * 1.25)
        put(m, b & (q < 2.5) & (q > 1.1), "war_red2")
        straight(m, (-7, 0.6 * sg, 21), (-7, 1.8 * sg, 14.6), 0.65, "war_red2")
    put(m, b & (AY < 1) & (np.abs(Z - 22) < 1.2), "brass")


def ronin_pad(m, f, y, z, sg, d):
    put(m, cap(y, z, 25, 28, 3.4, 9.6), SLATE)
    s = (np.abs(X) < 4) & (y > 8.4 + (28 - z) * 0.12) & (y < 10.4 + (28 - z) * 0.12) & (z > 18) & (z < 28)       # big square sleeves of plate
    s &= ~((np.abs(X) > 3) & (y > 9.6 + (28 - z) * 0.12))
    lames(m, s, z, 28, 5, along=X + 0.5)
    put(m, s & (z > 27), ASH)
    if sg > 0:
        put(m, s & (np.abs(X) < 1) & (z > 24) & (z < 26), "orange", only_solid=True)


def ronin_arm(m, l):
    put(m, l.band(9.9, 12.4, g=0), INK)
    put(m, l.band(12.4, 18.4, g=1), INK)
    put(m, l.band(12.4, 18.4, g=1) & (np.floor(l.U) % 2 == 0) & (l.W > 0), ASH)        # splints
    put(m, l.band(13.4, 14.4, g=1) | l.band(16.4, 17.4, g=1), "st_wine")
    put(m, l.band(9.9, 12.4, g=1, u0=0), SLATE)


def ronin_leg(m, f, l, gap):
    put(m, l.band(7, 14) & gap, INK)
    s = l.band(9, 15, g=2) & gap & (l.U > -1.4) & ((l.side > 0) | (l.W < 1.6))      # skirt plates, front and left
    lames(m, s, l.Q, 15, 3, along=np.where(l.U > 1.8, l.W, l.U))
    put(m, l.band(1, 8, g=1) & gap, INK)
    put(m, l.band(1.5, 8, g=2, u0=1) & (np.floor(l.W) % 2 == 0) & (np.abs(l.W) < 2.4) & gap, ASH)
    put(m, l.band(2.4, 3.4, g=1) & gap | l.band(6, 7, g=1) & gap, "st_wine")
    put(m, l.band(7.4, 9.6, g=2, u0=1.4) & (np.abs(l.W) < 2) & gap, SLATE)


# ---------------------------------------------------------------- shinobi
# Wrapped from head to split-toed boot, a teal scarf the only colour.


def shinobi_helm(m, d):
    q = ring(-5.6, 5, 5, 28, 39)
    q &= ~((Z > 38) & (np.hypot(X, Y) > 4.6)) & ~((Z > 37) & (np.hypot(X, Y) > 5.6)) & ~((X < -4.6) & (AY > 3.6))
    put(m, q, INK)
    put(m, q & (np.floor((Z + np.abs(Y) * 0.5) / 1.5) % 2 == 0) & (Z < 34), SLATE)      # the wrap, lapping
    put(m, q & (X > 3) & (AY < 4) & (Z > 33) & (Z < 36), INK2)
    m.box(4, -4, 28, 6, 4, 33, SLATE)                             # cloth drawn over the nose
    put(m, (X > 4) & (X < 6) & (AY < 4) & (Z > 28) & (Z < 33) & (np.floor(Z + AY * 0.6) % 2 == 0), INK, only_solid=True)
    m.box(5, -1, 32, 7, 1, 34, SLATE)
    art(m, "front", 35, mirror((".GG.",)), {"G": "neon_cyan2"})
    m.box(4, -4, 36, 6, 4, 38, ASH)                               # brow plate, riveted
    for y in (-4, 3):
        m.box(5, y, 36, 6, y + 1, 37, INK2)
    put(m, ring(-6, 5, 5.9, 36, 37.9, 1.6) & (X < 4), INK2)
    m.box(-7, -1, 35, -5, 2, 38, SLATE)                          # its knot and two short ends
    straight(m, (-6.6, 1.5, 36), (-7.6, 3.6, 31), 0.8, INK)
    straight(m, (-6.6, -0.5, 36), (-7.4, -2.4, 32.5), 0.8, INK)


def shinobi_body(m, f, d, hang):
    put(m, f.torso(14, 27, g=1), INK)
    for k in range(12):                                           # jacket crossed left over right, two edges deep
        z = 26 - k
        for off, c, x1 in ((0, ASH, 6), (1.2, SLATE, 6), (2.4, INK2, 5)):
            put(m, (X > 3) & (X < x1) & (np.abs(Y + 4.4 - off - k * 0.75) < 0.75) & (Z > z) & (Z < z + 1) & (AY < 6), c)
            if k < 6:
                put(m, (X > 3) & (X < 5.1) & (np.abs(Y - 4.4 + off + k * 0.75) < 0.75) & (Z > z) & (Z < z + 1), c)
    art(m, "front", 27, mirror(("...KAK", "....AK", ".....A")), {"K": INK2, "A": ASH})       # mail at the throat
    for z, c in ((13, INK2), (14, SLATE), (15, INK2), (16, SLATE)):
        put(m, f.torso(z, z + 1, g=1 + (z in (14, 15))), c)
    m.box(4, 3, 12, 7, 5, 17, INK2)                              # pouch and three darts
    m.box(4, 3, 16, 7, 5, 17, SLATE)
    for y in (-5, -3.5, -2):
        put(m, (X > 4) & (X < 6) & (np.abs(Y - y) < 0.6) & (Z > 11.5) & (Z < 17), ASH)
        put(m, (X > 4) & (X < 6) & (np.abs(Y - y) < 0.6) & (Z > 15) & (Z < 17), INK2, only_solid=True)
    straight(m, (4.8, -4.6, 26), (5, 4.6, 18), 0.8, INK2)          # strap of the sword behind
    for z in (17, 20, 23):                                        # folds across the back
        art(m, "back", z + 1, mirror((".SSS..", "...SSS")), {"S": SLATE})
    straight(m, (-6.4, 0, 12.6), (-6.6, 0, 26), 1.25, SLATE)         # a short straight sword down the spine
    for z in (14, 19, 24):
        put(m, (np.abs(X + 6.6) < 1.6) & (AY < 1.6) & (Z > z) & (Z < z + 1), ASH)
    put(m, (np.abs(X + 6.8) < 1.7) & (AY < 1.9) & (Z > 26) & (Z < 27), ASH)
    straight(m, (-6.9, 0, 27.4), (-7.8, 0, 34), 1.05, ASH)
    put(m, (np.abs(X + 7) < 1.4) & (AY < 1.4) & (Z > 27) & (Z < 33) & (np.floor(Z) % 2 == 0), INK2, only_solid=True)
    q = np.hypot(X + 0.3, Y * 0.86)                               # the scarf: two fat turns, dropped at the throat
    for z0, r1, c in ((25.4, 6.4, "st_teal2"), (27.2, 5.8, "st_teal")):
        s = (q < r1) & (q > 2.6) & (Z > z0 - np.clip(X, 0, 9) * 0.22) & (Z < z0 + 2.1 - np.clip(X, 0, 9) * 0.22)
        put(m, s, c)
        put(m, s & (np.floor(X + Y * 1.4) % 5 == 0), "st_teal2" if c == "st_teal" else INK)
    for pts in (((-6, 2.6, 26.4), (-7.4, 4.4, 21), (-7, 5.2, 14)), ((-6, 1.4, 26), (-7.8, 2.6, 21), (-8, 2.6, 17))):   # its two ends
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            straight(m, a, b, 1.15 - i * 0.15, "st_teal" if pts[0][1] > 2 else "st_teal2")


def shinobi_pad(m, f, y, z, sg, d):
    s = cap(y, z, 21, 27.8, 3.4, 9.6)
    put(m, s, INK)
    put(m, s & (np.floor(z + X * 0.4) % 3 == 0), SLATE)
    for i in range(2):                                            # two small plates sewn on
        q = (np.abs(X) < 2.6 - i * 0.4) & (y > 8.4) & (y < 10.4) & (z > 25 - i * 2.6) & (z < 27.2 - i * 2.6)
        put(m, q, ASH if i == 0 else SLATE)
    if sg > 0:
        put(m, (np.abs(X) < 1) & (y > 9.4) & (z > 25.4) & (z < 26.8), "orange", only_solid=True)


def shinobi_arm(m, l):
    put(m, l.band(17, 26), INK)
    put(m, l.band(17.6, 19.4, g=1), INK)
    for q in range(11, 18):                                       # bound forearms
        put(m, l.band(q, q + 1, g=1 if q > 11 else 0) & (np.floor(l.U + l.W + q) % 6 != 0), SLATE if q % 2 else INK2)
    put(m, l.band(12.6, 17, g=2, w0=0) & (np.abs(l.U) < 1.4), ASH)
    put(m, l.band(14.4, 15.4, g=2, w0=0) & (np.abs(l.U) < 1.4), INK2)


def shinobi_leg(m, f, l, gap):
    x, y, z = l.foot
    puff = l.band(7.4, 13.4, g=1) & gap                          # loose cloth gathered under the knee
    put(m, puff, INK)
    put(m, puff & (np.floor(l.U + l.W * 0.6 + l.Q * 0.4) % 3 == 0), SLATE)
    for q in range(1, 8):
        put(m, l.band(q, q + 1, g=q % 2) & gap, SLATE if q % 2 else INK2)
    put(m, l.band(2, 7, g=2, u0=1.2) & (np.abs(l.W) < 1.4) & gap, ASH)
    put(m, (X > x + 1) & (np.abs(Y - y) < 0.6) & (Z > z + 1) & (Z < z + 5) & gap & (l.Q < 5), INK2, only_solid=True)    # split toe
    if l.side > 0:                                               # a flat roll of blades on the left thigh
        put(m, l.band(9.4, 13, g=2, w0=0) & (np.abs(l.U) < 2.4), INK2)
        put(m, l.band(10, 13, g=2, w0=0) & (np.floor(l.U) % 2 == 0) & (np.abs(l.U) < 2.4), ASH)
        put(m, l.band(12, 13, g=1) & gap, INK2)


# --------------------------------------------------------------- blackout
# A night raid operator: goggles, plate carrier, pouches. Pale blue lenses.


def blackout_helm(m, d):
    put(m, ring(-5, 5, 5, 28, 38), INK2)
    art(m, "front", 34, mirror(("....", "..S.", ".SSS", "..S.")), {"S": INK})
    q = ring(-6, 5.4, 6, 33.6, 40.4, 1.4) & ~((Z > 39.4) & (np.hypot(X, Y) > 4.4)) & ~((Z > 38.4) & (np.hypot(X, Y) > 5.7))
    q &= ~((AY > 4) & (Z < 36.4) & (np.abs(X) < 3))               # cut high over the ears
    put(m, q, SLATE)
    put(m, q & (np.floor(X / 2) % 2 == 0) & (Z > 38.4) & (AY > 1), INK)
    for x in (-4, 0):                                             # velcro and vents on top
        m.box(x, -2, 40, x + 2, 2, 41, INK)
    sym(m, -4, 6, 36, 3, 7, 37, INK2)                             # rails
    sym(m, -3, 6, 37, 0, 7, 38, ASH)
    m.box(4, -2, 36, 7, 2, 40, INK2)                              # the shroud, the arm, two long tubes
    m.box(6, -1, 34, 8, 1, 38, ASH)
    for sg in (1, -1):
        r = np.hypot(Y - 2.4 * sg, Z - 34.6)
        put(m, (r < 1.95) & (X > 5) & (X < 10), INK)
        put(m, (r < 1.95) & (X > 6) & (X < 7), ASH)
        put(m, (r < 1.95) & (X > 9) & (X < 10), SLATE)
        put(m, (np.abs(Y - 2.5 * sg) < 1.2) & (np.abs(Z - 34.6) < 1.2) & (r < 1.95) & (X > 9) & (X < 10.1), "helix_cyan")
        c = ((X + 0.4) / 2.6) ** 2 + ((Z - 33) / 2.8) ** 2        # ear cups
        put(m, (c < 1) & (Y * sg > 4) & (Y * sg < 7), INK)
        put(m, (c < 0.4) & (Y * sg > 6) & (Y * sg < 7), ASH)
    straight(m, (1, 6, 31.6), (6, 3, 29.6), 0.6, ASH)               # boom mike
    m.box(5, 0, 29, 7, 3, 31, INK2)
    m.box(-8, -3, 34, -6, 3, 38, INK)                             # battery box, cable, a dim marker
    art(m, "back", 38, mirror(("ASS", "AKK", "AKK", "ASS")), {"A": ASH, "S": SLATE, "K": INK2})
    m.box(-9, -1, 36, -8, 1, 37, "helix_cyan")


def pouch(m, y, z, h, w=3, x=5, c=SLATE):
    m.box(x, y, z, x + 2, y + w, z + h, c)
    m.box(x, y, z + h - 2, x + 2, y + w, z + h, ASH if c != ASH else SLATE)
    m.box(x + 1, y + w // 2, z + h - 3, x + 2, y + w // 2 + 1, z + h - 1, INK2)


def blackout_body(m, f, d, hang):
    put(m, f.torso(13, 27), INK2)
    put(m, f.torso(17, 22, g=1), INK)                             # side plates, ladder stitched
    put(m, f.torso(17, 22, g=1) & (np.floor(Z) % 2 == 0), SLATE)
    art(m, "front", 27, mirror((".SS...", ".SS...", ".SSSSS", ".SSSSS", ".SSSSS", ".SSSSS", ".SSSSS", ".SSSSS", ".IIIII", ".IIIII")), {"S": SLATE, "I": INK}, out=1)
    art(m, "front", 25, ("KKKKKKKKKK", "..........", "KKKKKKKKKK"), {"K": INK2})
    for y in (-5, -1, 3):                                         # three magazines, tops showing
        pouch(m, y if y < 0 else 2, 16, 6)
    for y in (-4, 0, 3):
        m.box(5, y, 22, 6, y + 1, 23, INK2)
    m.box(5, -4, 23, 7, 0, 26, INK)                              # a map pocket with a small patch
    m.box(6, -3, 24, 7, -1, 25, ASH)
    m.box(5, 3, 22, 7, 5, 27, INK2)                              # radio, aerial over the shoulder
    m.box(6, 3, 25, 7, 4, 26, "helix_cyan")
    straight(m, (4.6, 5.4, 26), (0.5, 5.8, 32), 0.5, INK2)
    straight(m, (6, 1.4, 23), (6, -1, 27), 0.55, ASH)               # a cable
    put(m, f.torso(13, 15, g=1), INK)
    m.box(4, -1, 13, 6, 1, 15, ASH)
    for y0, y1 in ((-7, -5), (5, 8)):                             # belt pouches, left bigger
        if y0 > 0:
            m.box(-3, y0, 11, 2, y1, 16, SLATE)
            m.box(-3, y0, 15, 2, y1, 16, ASH)
    m.box(-7, -5, 17, -4, 5, 27, SLATE)                           # the back: plate, webbing, drag handle, folded tools
    art(m, "back", 26, mirror(("AAAAA", "KKKKK", ".....", "KKKKK", ".....", "KKKKK", ".....", "KKKKK", ".....")), {"A": ASH, "K": INK2})
    m.box(-8, -2, 26, -6, 2, 27, INK2)
    m.box(-8, -4, 18, -6, -1, 23, INK)
    m.box(-8, -4, 22, -6, -1, 23, ASH)
    m.box(-8, 1, 18, -6, 4, 22, INK)
    m.box(-8, 1, 21, -6, 4, 22, ASH)
    m.box(-8, -1, 24, -7, 1, 25, "helix_cyan")
    m.box(-6, -4, 13, -4, 4, 16, INK)
    a = (np.abs(X) < 5) & (AY < 5) & ~((np.abs(X) > 4) & (AY > 4)) & (Z > 26) & (Z < 29) & ~((np.abs(X) < 3) & (AY < 3))
    put(m, a, INK)                                                # scarf tucked in the collar
    put(m, a & (np.floor(X + Y + Z) % 3 == 0), SLATE)


def blackout_pad(m, f, y, z, sg, d):
    s = cap(y, z, 21.4, 28, 3.6, 9.8)                             # soft armour, stitched, one hard plate
    put(m, s, INK)
    put(m, s & (np.floor(z) % 2 == 0), SLATE)
    q = (np.abs(X) < 2.6) & (y > 8.4) & (y < 10.6) & (z > 22.6) & (z < 27)
    put(m, q, SLATE)
    put(m, q & ((z > 26) | (z < 23.6)), ASH)
    put(m, q & (np.abs(X) < 1) & (z > 24) & (z < 25.6), "orange" if sg > 0 else INK2, only_solid=True)


def blackout_arm(m, l):
    put(m, l.band(17, 26), INK)
    put(m, l.band(20.4, 21.2), SLATE)
    put(m, l.band(17.4, 20.4, g=1, u1=1), SLATE)                  # elbow
    put(m, l.band(18.2, 19.4, g=2, u1=0) & (np.abs(l.W) < 1), ASH)
    put(m, l.band(12.4, 17), INK)
    put(m, l.band(12, 13, g=1), SLATE)
    put(m, l.band(9.9, 12, g=1, u0=0) & (np.floor(l.W) % 2 == 0), ASH)
    if l.side > 0:                                                # map screen, turned down low
        put(m, l.band(13, 17, g=1, w0=0), INK2)
        put(m, l.band(13.4, 16.6, g=2, w0=0) & (np.abs(l.U) < 1.4), ASH)
        put(m, l.band(14, 16, g=2, w0=0) & (np.abs(l.U) < 1), "helix_cyan")


def blackout_leg(m, f, l, gap):
    put(m, l.band(1, 14.4) & gap, INK)
    put(m, l.band(9.6, 14) & gap & (np.floor(l.Q * 0.7 + l.U * 0.5) % 3 == 0), SLATE)
    put(m, l.band(1, 5.4, g=1) & gap, INK2)
    put(m, l.band(4.6, 5.6, g=1) & gap, SLATE)
    put(m, l.band(1, 4.6, g=1, u0=1) & (np.floor(l.Q) % 2 == 0) & (np.abs(l.W) < 1.4) & gap, ASH)
    put(m, l.band(6.8, 10.6, g=2, u0=1) & (np.abs(l.W) < 2) & gap, SLATE)
    put(m, l.band(7.6, 9.8, g=3, u0=1) & (np.abs(l.W) < 1.4) & gap, ASH)
    put(m, l.band(8, 9, g=1) & gap & (l.U < 1), INK2)
    if l.side > 0:                                                # drop pouch
        put(m, l.band(9.4, 13.4, g=2, w0=0) & (np.abs(l.U) < 2.4), SLATE)
        put(m, l.band(12.4, 13.4, g=2, w0=0) & (np.abs(l.U) < 2.4), ASH)
        put(m, l.band(10.4, 11.4, g=1) & gap, INK2)


# -------------------------------------------------------------- longwatch
# A sniper's scout in a cloak of rags. One amber scope.

RAGS = ("st_moss", INK, "st_moss2", "st_moss", INK2)


def rags(m, sel, z0, seed=0, tuft=True):
    """Strips of torn cloth hung over sel, cut ragged at z0."""
    along = np.floor(np.where(AY > 5.4, X + 40, Y) + seed)
    n = (along * 7 + seed * 3) % 5
    low = z0 + n * 0.9
    s = sel & (Z > low)
    for i in range(5):
        put(m, s & (n == i), RAGS[i])
    if tuft:
        put(m, s & ((np.floor(X) * 5 + np.floor(Y) * 11 + np.floor(Z) * 7) % 13 == 0), "bark2")
        put(m, s & ((np.floor(X) * 3 + np.floor(Y) * 7 + np.floor(Z) * 5) % 37 == 0), "st_moss3")
    return s


def longwatch_helm(m, d):
    put(m, ring(-4.6, 4.6, 4, 28, 37), INK2)
    lip = 6 + (AY < 2) * 1.0
    top = 41.6 - np.clip(AY - 2, 0, 9) * 0.7 - np.clip(-X - 2, 0, 9) * 0.35
    hood = (X > -7) & (X < lip) & (AY < 6.4) & (Z > 27) & (Z < top) & ~((AY > 5.4) & (X < -5.6))
    hood &= ~((X > -2) & (AY < 4.2) & (Z < 37.6)) & ~((X > 4) & (Z < 35))
    rags(m, hood, 27, 1)
    for i, (x, y, z) in enumerate(((5.6, 3, 38), (5.8, -1, 38.6), (3, 6, 33), (4, -5.6, 34), (-3, 6.4, 34), (-6.6, 2, 33), (-6.6, -3, 35), (0, -6.4, 32))):
        straight(m, (x, y, z), (x * 1.14, y * 1.14, z - 3.4 + (i % 3)), 0.75, RAGS[i % 4])       # loose ends
    for (x, y, h) in ((-1, 4, 4), (-4, -3, 3.4), (2, -3.6, 3)):      # dry stalks
        straight(m, (x, y, 39.4), (x - 1.6, y * 1.2, 39.4 + h), 0.5, "st_moss3")
    m.box(3, -4, 28, 5, 4, 33, "st_moss")                        # face wrapped in net
    put(m, (X > 4) & (X < 5) & (AY < 4) & (Z > 28) & (Z < 33) & (np.floor(Y + Z) % 2 == 0), INK, only_solid=True)
    r = np.hypot(Y + 2.2, Z - 34.8)                              # a scope over the right eye
    put(m, (r < 2) & (X > 3) & (X < 9), INK)
    put(m, (r < 2) & (X > 5) & (X < 6), ASH)
    put(m, (r < 2) & (X > 8) & (X < 9), ASH)
    put(m, (r < 1.2) & (X > 8) & (X < 9.1), "neon_amber")
    m.box(4, 1, 34, 5, 3, 35, ASH)
    straight(m, (3, -4.4, 36), (-1, -4.6, 37), 0.6, INK2)


def longwatch_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), INK)
    put(m, f.torso(13, 27, g=1) & (np.floor(Z + Y * 0.4) % 4 == 0), SLATE)
    for i in range(9):                                            # a bandolier of long rounds
        y, z = -5 + i * 1.25, 25 - i * 1.15
        put(m, (X > 4) & (X < 6) & (np.abs(Y - y) < 1.1) & (np.abs(Z - z) < 1.5), "bark2")
        put(m, (X > 5) & (X < 7) & (np.abs(Y - y) < 0.55) & (Z > z - 1.4) & (Z < z + 1.8), "brass" if i % 2 == 0 else INK2)
    m.box(5, 1, 21, 7, 5, 25, INK2)                              # rangefinder on its strap
    m.box(6, 2, 22, 7.9, 4, 24, ASH)
    belt(m, f, "bark2", ASH)
    for y in (-5, 2):
        m.box(4, y, 11, 6, y + 3, 15, "st_moss2")
        m.box(4, y, 14, 6, y + 3, 15, INK2)
    if hang("cape"):
        fl = np.clip((26 - Z) / 21.0, 0, 1)
        x = -5.4 - 2.2 * fl + (np.floor(Y) % 3 == 0) * (Z < 22) * 0.9
        s = (X < x) & (X > x - 1.8) & (AY < 7 + fl * 1.4) & (Z < 27)
        rags(m, s, 3.4, 2)
        for i, (y, z) in enumerate(((-5, 20), (-2, 16), (2, 22), (5, 15), (0, 11), (-6, 11), (4, 9), (-3, 23))):
            x0 = -6.4 - 2.2 * (26 - z) / 21
            straight(m, (x0, y, z), (x0 - 1.1, y + 0.6, z - 4), 0.8, RAGS[(i * 2) % 5])
    q = (np.abs(X) < 6.6) & (AY < 8.2) & ~((np.abs(X) > 5.6) & (AY > 7.2)) & (Z < 28.4) & ~((X > 3) & (AY < 3.4 - (Z - 24) * 0.3) & (Z < 28))
    rags(m, q, 21.6, 0)                                           # a mantle over the shoulders
    rags(m, (np.abs(X) < 5.2) & (AY < 6) & (Z < 29.4) & ~((np.abs(X) < 3) & (AY < 3)) & ~((np.abs(X) > 4.2) & (AY > 5)), 25, 3)


def longwatch_pad(m, f, y, z, sg, d):
    along = np.floor(X + sg)
    for i, (z0, y1) in enumerate(((18.4, 10.2), (22.4, 9.4))):
        n = (along * 7 + i * 3) % 5
        s = (np.abs(X) < 4.4 - i * 0.6) & (y > 5) & (y < y1) & (z < 28.4) & (z > z0 + n * 0.8) & ~((np.abs(X) > 3.4 - i * 0.6) & (y > y1 - 1)) & ~((z > 27.4) & (y > 8))
        for k in range(5):
            put(m, s & (n == k), RAGS[(k + i) % 5])
        put(m, s & ((np.floor(X) * 5 + np.floor(y) * 11 + np.floor(z) * 7) % 13 == 0), "bark2")
    if sg > 0:
        put(m, (np.abs(X) < 1) & (y > 8) & (z > 24.6) & (z < 26.4), "orange", only_solid=True)


def longwatch_arm(m, l):
    put(m, l.band(13, 26), "st_moss")
    put(m, l.band(13, 26) & (np.floor(l.Q + l.U * 0.7) % 4 == 0), INK)
    if l.side > 0:                                                # the arm the rifle rests on, padded
        put(m, l.band(12.4, 18.6, g=1), "bark2")
        for q in (13.4, 16):
            put(m, l.band(q, q + 1, g=1), INK2)
    else:
        for q in range(12, 18):
            put(m, l.band(q, q + 1, g=q % 2), INK if q % 2 else "st_moss2")
    put(m, l.band(9.9, 12), INK2)


def longwatch_leg(m, f, l, gap):
    put(m, l.band(7, 14.4) & gap, "st_moss")
    put(m, l.band(7, 14.4) & gap & (np.floor(l.Q * 0.8 + l.W + l.U) % 4 == 0), INK)
    put(m, l.band(1, 7, g=1) & gap, INK)
    for q in (2, 4, 6):
        put(m, l.band(q, q + 1, g=1) & gap, "bark2")
    put(m, l.band(6.8, 10.4, g=2, u0=1) & (np.abs(l.W) < 2) & gap, SLATE)
    put(m, l.band(7.8, 9.4, g=2, u0=1) & (np.abs(l.W) < 2) & gap, ASH)
    n = (np.floor(l.U + l.W) * 7) % 5
    if l.side > 0:                                               # rags tied round the thigh
        put(m, l.band(9.6, 13.4, g=2) & gap & (l.Q > 10 + n * 0.6), "st_moss2")
        put(m, l.band(12.4, 13.4, g=2) & gap, INK2)


# --------------------------------------------------------------- breacher
# First through the door: matt black slabs, a gas mask, charges. Amber lenses.


def breacher_helm(m, d):
    put(m, ring(-5.6, 5, 5.6, 28, 39.4, 1.2), INK)
    q = ring(-6.6, 5.8, 6.6, 35, 41, 1.6) & ~((Z > 40) & (np.hypot(X, Y) > 5.2))
    put(m, q, SLATE)                                             # a square pot of a helmet
    put(m, q & (Z < 36), ASH)
    m.box(-5, -1, 41, 5, 1, 42, INK)
    sym(m, -3, 6, 36, 2, 8, 39, INK)
    m.box(3, -5, 38, 7, 5, 40, INK)                              # blast visor, up
    m.box(6, -5, 38, 7, 5, 39, ASH)
    m.box(4, -4, 28, 6, 4, 36, INK2)                             # the mask
    for sg in (1, -1):
        r = np.hypot(Y - 2.4 * sg, Z - 34)
        put(m, (X > 5) & (X < 8) & (r < 2.4), INK)
        put(m, (X > 7) & (X < 8) & (r < 2.4) & (r > 1.5), ASH)
        put(m, (X > 6) & (X < 7.9) & (r < 1.5), "neon_amber2")
        put(m, (X > 6) & (X < 8) & (np.hypot(Y - 2.0 * sg, Z - 34.6) < 0.8), "neon_amber")
        straight(m, (5, 3.4 * sg, 30.6), (7.4, 5.4 * sg, 29), 1.7, INK)    # a filter each side
        straight(m, (7.2, 5.2 * sg, 29.2), (8, 5.8 * sg, 28.6), 1.7, ASH)
        straight(m, (2, 5.6 * sg, 34), (-5, 5.6 * sg, 36), 0.6, INK2)
    m.box(5, -2, 28, 8, 2, 32, SLATE)
    for z in (28.5, 30.5):
        m.box(7, -1, z, 8, 1, z + 1, INK2)
    m.box(-7, -4, 29, -5, 4, 35, INK)                           # neck plate
    art(m, "back", 40, mirror((".AAA", "ASSS", ".KKK", ".SSS", ".KKK", ".SSS")), {"A": ASH, "S": SLATE, "K": INK2})


def breacher_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), INK)
    s = f.torso(17, 27, g=2) & (X > 0)
    put(m, s, SLATE)
    put(m, s & (X > 5) & (AY < 1) & (Z < 22), INK2)
    art(m, "front", 27, mirror(("AAAAAA", "......", "......", "......", "KKKKKK")), {"A": ASH, "K": INK2})
    art(m, "front", 21, mirror(("SSSSS", "SSSSS", ".SSSS", ".AAAA")), {"S": INK, "A": ASH}, out=1)
    m.box(5, -5, 23, 8, -1, 26, INK)                             # a coil of det cord
    r = np.hypot(Y + 3, Z - 24.5)
    put(m, (X > 7) & (X < 8.4) & (r < 2.2) & (r > 0.9), "bark2")
    for y in (-5, -2, 1, 4):                                     # charges along the belt, each with a cap
        m.box(4, y - 1, 12, 7, y + 1, 17, INK2)
        m.box(4, y - 1, 15, 7, y + 1, 16, "ochre2" if y in (-2, 4) else ASH)
        m.box(5, y, 17, 6, y + 1, 18, ASH)
    a, b = np.abs(X) - 5.6, AY - 6.4                               # a high armoured collar, open in front
    c = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1.4) & (b < -1.4)) & (Z > 26) & (Z < 31 - np.clip(X, 0, 9) * 0.7)
    put(m, c & ~((X > 3) & (AY < 2)), SLATE)
    put(m, c & ~((X > 3) & (AY < 2)) & (Z > 30 - np.clip(X, 0, 9) * 0.7), ASH)
    m.box(-7, -6, 15, -4, 6, 27, INK)                            # an air set, sunk in the back plate
    m.box(-7, -6, 25, -5, 6, 27, SLATE)
    for sg in (1, -1):
        straight(m, (-7, 2.6 * sg, 17), (-7, 2.6 * sg, 23.6), 1.9, SLATE)
        put(m, (np.hypot(X + 7, Y - 2.6 * sg) < 2.1) & (Z > 19) & (Z < 20), ASH, only_solid=True)
        put(m, (np.hypot(X + 7, Y - 2.6 * sg) < 1.2) & (Z > 24.5) & (Z < 26.4), ASH)
        straight(m, (-6, 4.6 * sg, 25), (-3, 6.6 * sg, 28.6), 0.85, INK2)    # hoses round to the mask
        straight(m, (-3, 6.6 * sg, 28.6), (4, 6 * sg, 28), 0.85, INK2)
    m.box(-9, -1, 21, -7, 1, 23, "neon_amber2")
    m.box(-7, -5, 13, -4, 5, 16, INK2)
    art(m, "back", 16, ("AA.AA.AA.A",), {"A": ASH})
    straight(m, (3, 7.6, 16), (-6, 8.6, 7), 0.95, ASH)            # a pry bar on the left hip
    straight(m, (3, 7.6, 16), (4.6, 7.4, 16.4), 1.0, "ochre2")


def breacher_pad(m, f, y, z, sg, d):
    s = cap(y, z, 20.6, 29.4, 5, 11)                              # slabs
    put(m, s, SLATE)
    put(m, s & (z < 21.8), ASH)
    put(m, s & (z > 23.4) & (z < 24.4), INK2)
    put(m, cap(y, z, 25.4, 30.2, 4, 10), INK)
    put(m, cap(y, z, 25.4, 30.2, 4, 10) & (z < 26.4), ASH)
    for x in (-3, 2):
        put(m, (X > x) & (X < x + 1) & (y > 10) & (z > 22) & (z < 23), INK2, only_solid=True)
    if sg > 0:
        put(m, s & (y > 10) & (np.abs(X) < 1) & (z > 21.8) & (z < 23.4), "orange", only_solid=True)
    else:
        put(m, s & (y > 9.9) & (np.abs(X) < 3) & (z > 21.8) & (z < 23.4) & (np.floor(X + z) % 2 == 0), "ochre2", only_solid=True)


def breacher_arm(m, l):
    put(m, l.band(17, 26, g=0), INK)
    put(m, l.band(11.6, 18.6, g=1), SLATE)
    put(m, l.band(11.6, 18.6, g=2, w0=0) & (np.abs(l.U) < 2), INK)
    put(m, l.band(11.6, 12.6, g=2, w0=-1), ASH)
    put(m, l.band(17.6, 18.6, g=2, w0=-1), ASH)
    put(m, l.band(9.9, 11.6, g=1, u0=0), SLATE)
    if l.side > 0:
        put(m, l.band(14, 16, g=3, w0=0) & (np.abs(l.U) < 1), "neon_amber2")


def breacher_leg(m, f, l, gap):
    put(m, f.boot(l, g=1, toe=2) & (Z > l.foot[2] + 1), INK)
    put(m, l.band(0.8, 8.4, g=1) & gap, INK)
    put(m, l.band(1.6, 8, g=2, u0=0) & (np.abs(l.W) < 2.2) & gap, SLATE)
    put(m, l.band(4.4, 5.4, g=2, u0=0) & (np.abs(l.W) < 2.2) & gap, INK2)
    put(m, l.band(7.4, 11, g=3, u0=1) & (np.abs(l.W) < 2.2) & gap, SLATE)
    put(m, l.band(7.4, 8.4, g=3, u0=1) & (np.abs(l.W) < 2.2) & gap, ASH)
    put(m, l.band(11, 14, g=1, u0=0) & gap, INK)
    put(m, l.band(12, 13, g=1) & gap, INK2)
    if l.side > 0:
        put(m, l.band(9.6, 13.6, g=2, w0=0) & (np.abs(l.U) < 2.4), SLATE)
        put(m, l.band(10.6, 11.6, g=2, w0=0) & (np.abs(l.U) < 2.4), ASH)


# ----------------------------------------------------------------- vesper
# The duellist: a long black coat, plated sleeves, a fencer's blank mask.


def vesper_helm(m, d):
    put(m, ring(-5, 4.8, 4.8, 28, 38.6, 1.2), INK2)
    x1 = 6.6 - AY * 0.34 - np.abs(Z - 33) * 0.16                  # the mask, a smooth keel
    s = (X > 2) & (X < x1) & (AY < 4.4 - np.clip(31 - Z, 0, 9) * 0.6) & (Z > 28) & (Z < 38)
    put(m, s, SLATE)
    front = s & (X > x1 - 1.3)
    put(m, front & (Y > 0) & (np.floor(Y + Z) % 2 == 0), INK)       # mesh on one half, plain on the other
    put(m, front & (Y < 0), ASH)
    put(m, front & (AY < 1) & (Y > 0), "brass")
    art(m, "front", 35, ("..KKKKKK..",), {"K": INK2})
    art(m, "front", 35, ("..GG..GG..",), {"G": "window_dim"})
    top = 41 - np.clip(AY - 1, 0, 9) ** 1.3 * 0.6 - np.clip(-X - 1, 0, 9) ** 1.4 * 0.42
    fold = (np.floor(Y) % 2 == 0) * 0.9
    veil = (X > -6.4 - fold * (Z < 35)) & (X < 3.8) & (AY < 6 - (Z > 38)) & (Z < top) & (Z > 26.6 + np.clip(X, 0, 9) * 1.2)   # a soft hood, falling in folds
    veil &= ~((AY > 4.6) & (X < -4.4)) & ~((Z < 33) & (X > 1))
    veil &= ~((X > -3) & (AY < 4.6) & (Z < 38.6)) & ~((AY > 5) & (X < -5.4))
    put(m, veil, INK)
    put(m, veil & ((np.floor(np.where(AY > 4.6, X, Y)) % 3) == 0) & (Z < 37), SLATE)
    rim = veil & ~np.roll(veil, -1, 0) & (X > 1)
    put(m, rim, ASH)
    straight(m, (0, 5.6, 36.4), (0, 6.6, 36.4), 0.9, "brass")        # one pin


def vesper_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), INK)
    # double breasted, one lapel over the other, brass down one side
    for k in range(9):
        z = 26 - k
        put(m, (X > 4) & (X < 6) & (Y > -4.6 + k * 0.5) & (Y < -1.2 + k * 0.35) & (Z > z) & (Z < z + 1), SLATE)
        put(m, (X > 4) & (X < 6) & (Y < 4.6 - k * 0.5) & (Y > 1.4 - k * 0.1) & (Z > z) & (Z < z + 1), SLATE)
        put(m, (X > 5) & (X < 6) & (np.abs(Y + 4.6 - k * 0.5 - 0.5) < 0.6) & (Z > z) & (Z < z + 1), ASH, only_solid=True)
        put(m, (X > 5) & (X < 6) & (np.abs(Y - 4.6 + k * 0.5 + 0.5) < 0.6) & (Z > z) & (Z < z + 1), ASH, only_solid=True)
    art(m, "front", 27, mirror(("...KKK", "....KK", "....KK", ".....K")), {"K": INK2})
    m.box(5, -1, 23, 6, 1, 25, "brass")
    for z in (16, 18, 20):
        m.box(5, 3, z, 6, 4, z + 1, "brass")
    for z, c in ((13, INK2), (14, "bark2"), (15, INK2)):
        put(m, f.torso(z, z + 1, g=2), c)
    m.box(5, -2, 13, 7, 1, 16, ASH)
    m.box(6, -1, 14, 7, 0, 15, INK2)
    straight(m, (5.6, 5, 25), (5.2, -5.4, 16), 0.75, "bark2")       # the sword's shoulder belt
    a, b = np.abs(X) - 5, AY - 6                                   # collar stood up
    c = (a < 0) & (b < 0) & ~((a > -1) & (b > -1)) & ~((a < -1) & (b < -1)) & (Z > 26) & (Z < 31 - np.clip(X, 0, 9) * 0.9) & ~((X > 2) & (AY < 3))
    put(m, c, SLATE)
    put(m, c & (Z > 30 - np.clip(X, 0, 9) * 0.9), ASH)
    art(m, "back", 27, mirror(("SSSSS.", ".SSSSS", "..SSSS", "....SS", ".....A", ".....A", ".....A", "..AAAA", "..B...", ".....A")), {"S": SLATE, "A": ASH, "B": "brass"})   # yoke, seam and half belt
    straight(m, (2, 7.6, 14.6), (-9, 9.2, 4.6), 0.75, INK2)         # a long thin sword at the left hip
    q = ball(4.2, 7, 16.2, 2.3) & ~ball(4.8, 7, 17, 1.4)
    put(m, q, "brass")
    straight(m, (5, 6.9, 17), (7.8, 6.4, 19.2), 0.75, ASH)
    if hang("tails"):
        skirt(m, INK, SLATE, 3)
        put(m, (X < -3) & (AY < 7.6) & (Z < 14) & (m.g != 0) & (np.floor(AY) % 3 == 1) & (Z > 4), SLATE, only_solid=True)


def vesper_pad(m, f, y, z, sg, d):
    for i in range(3):                                            # small lapped plates, close to the arm
        s = cap(y, z, 25 - i * 2.4, 28.4 - i * 2.2, 3.6 - i * 0.2, 9.4 + i * 0.4)
        put(m, s, ASH if i == 0 else SLATE)
        put(m, s & (z < 26 - i * 2.4), INK2 if i else "brass")
    if sg > 0:
        put(m, cap(y, z, 25, 28.4, 3.6, 9.4) & (np.abs(X) < 1) & (z > 26) & (y > 7), "orange", only_solid=True)


def vesper_arm(m, l):
    put(m, l.band(12, 20.6, g=1), SLATE)                          # articulated steel, gauntlet flared at the cuff
    for q in (13.6, 15.6, 17.6, 19.6):
        put(m, l.band(q, q + 1, g=1), INK)
    put(m, l.band(15, 18.6, g=2, w0=0) & (np.abs(l.U) < (l.Q - 14) * 0.6), ASH)
    put(m, l.band(17.6, 18.6, g=2, w0=0) & (np.abs(l.U) < 1), "brass")
    put(m, l.band(9.9, 12), INK2)
    put(m, l.band(10, 12, g=1, u0=0) & (np.floor(l.W) % 2 == 0), ASH)


def vesper_leg(m, f, l, gap):
    put(m, l.band(8, 14.4) & gap, INK)
    put(m, l.band(1, 9.4, g=1) & gap, INK2)                       # tall boots, turned over at the knee
    put(m, l.band(8, 9.6, g=2) & gap & (l.Q > 8 - l.U * 0.2), SLATE)
    put(m, l.band(1, 8, g=1, u0=1) & (np.abs(l.W) < 1) & gap, SLATE)
    for q in (2.4, 5):
        put(m, l.band(q, q + 1, g=1) & gap, SLATE)


# ------------------------------------------------------------------- mako
# (Called Tiburon in the game: Angus swapped the two names, saves keep the keys.)
# A combat diver: ribbed black rubber, an air set worn flat, one wide blue mask.


def mako_helm(m, d):
    q = ring(-5.2, 5, 5, 28, 39, 1.4)                             # a rubber hood, close as skin
    q &= ~((Z > 38) & (np.hypot(X, Y) > 4)) & ~((Z > 37) & (np.hypot(X, Y) > 5.2))
    put(m, q, INK)
    put(m, q & (AY < 1) & (Z > 34), SLATE)                         # its seams
    put(m, q & (np.abs(X + 1) < 0.6) & (Z > 30), SLATE)
    s = (X > 3) & (X < 7.4 - AY * 0.3) & (AY < 5) & (Z > 32) & (Z < 37.4)       # the mask, one wide pane
    s &= ~((AY > 4) & ((Z < 33) | (Z > 36.4)))
    put(m, s, SLATE)
    pane = s & (AY < 3.9) & (Z > 33) & (Z < 36.4)
    put(m, pane, "jet_dark")
    put(m, pane & (np.abs(Z - 34.6 - Y * 0.24) < 0.6), "jet_blue")
    put(m, q & (Z > 34) & (Z < 35.6) & (X < 3), INK2)              # strap and buckle
    sym(m, -1, 5, 34, 1, 6, 36, ASH)
    m.box(4, -3, 28, 7, 3, 32, INK2)                              # mouthpiece, a hose off each side
    m.box(6, -2, 29, 8, 2, 31, SLATE)
    m.box(7, -1, 29, 8, 1, 30, ASH)
    for sg in (1, -1):
        for a, b in (((6, 2.8 * sg, 30), (4.4, 6.4 * sg, 28.6)), ((4.4, 6.4 * sg, 28.6), (-2, 7.0 * sg, 28.4)), ((-2, 7.0 * sg, 28.4), (-6.4, 4.2 * sg, 26))):
            straight(m, a, b, 1.05, INK)
        hose = (np.hypot(Y - 6.6 * sg, Z - 28.4) < 2.2) & (Z > 27) & (np.floor(X) % 2 == 0) & (np.abs(X) < 4.4)
        put(m, hose & (m.g != 0) & (AY > 5.4), ASH, only_solid=True)


def mako_body(m, f, d, hang):
    put(m, f.torso(13, 27, g=1), INK)
    put(m, f.torso(13, 27, g=1) & (np.floor(Z) % 3 == 0) & (AY > 3), SLATE)       # ribbed at the sides
    art(m, "front", 27, mirror(("SSS...", "SSSS..", ".SSSSS", "..SSSS", "..SSSS", "..SSSS", "..SSSS", "...SSS")), {"S": SLATE}, out=1)
    m.box(5, -4, 18, 8, 4, 24, SLATE)                             # the breathing set on the chest
    m.box(7, -4, 23, 8, 4, 24, ASH)
    m.box(7, -4, 18, 8, 4, 19, INK2)
    for y in (-3, 1):
        m.box(7, y, 20, 8.9, y + 2, 22, INK2)
    m.box(7, -1, 20, 9, 1, 22, "jet_dark")
    m.box(8, 0, 21, 9, 1, 22, "jet_blue")
    for sg in (1, -1):                                            # harness
        straight(m, (5.4, 4.6 * sg, 26), (5.4, 3.8 * sg, 18), 0.7, INK2)
    for z, c in ((13, INK2), (14, INK2)):
        put(m, f.torso(z, z + 1, g=1), c)
    for y in (-5, -2, 1, 4):                                      # lead weights
        m.box(4, y - 1, 12, 7, y + 1, 15, SLATE)
        m.box(4, y - 1, 14, 7, y + 1, 15, ASH)
    m.box(-6, -5, 15, -4, 5, 26, INK2)                            # behind: a flat shell over two slim bottles
    for sg in (1, -1):
        straight(m, (-6.8, 2.7 * sg, 15.6), (-6.8, 2.7 * sg, 23), 1.75, SLATE)
        for z in (16.5, 21):
            put(m, (np.hypot(X + 6.8, Y - 2.7 * sg) < 2.0) & (Z > z) & (Z < z + 1), INK2)
        put(m, (np.hypot(X + 6.8, Y - 2.7 * sg) < 1.1) & (Z > 24) & (Z < 26.6), ASH)
        straight(m, (-6.6, 2.7 * sg, 26), (-5.6, 4.6 * sg, 27.4), 0.9, INK)
    m.box(-8, -1, 17, -5, 1, 26, INK)
    m.box(-9, -1, 22, -8, 1, 24, "jet_blue")
    m.box(-7, -4, 25, -5, 4, 26, ASH)
    art(m, "back", 15, mirror(("AK.A.",)), {"A": ASH, "K": INK2})


def mako_pad(m, f, y, z, sg, d):
    s = cap(y, z, 22, 28, 3.4, 9.6)                               # moulded rubber, a hard edge
    put(m, s, SLATE)
    put(m, s & (z < 23.2), INK2)
    put(m, s & (z > 24) & (z < 25), INK)
    put(m, cap(y, z, 25.6, 28.6, 2.6, 9), ASH)
    if sg > 0:
        put(m, s & (np.abs(X) < 1) & (y > 8.6) & (z > 25) & (z < 27), "orange", only_solid=True)


def mako_arm(m, l):
    put(m, l.band(12, 26), INK)
    put(m, l.band(18, 24, u0=0.6), SLATE)
    put(m, l.band(12, 13.4, g=1) | l.band(17.4, 18.4, g=1), SLATE)
    for q in (14, 16):
        put(m, l.band(q, q + 1, g=1), INK)
    put(m, l.band(9.9, 12), INK2)
    if l.side > 0:                                                # depth gauge
        put(m, l.band(13.4, 16.6, g=2, w0=0) & (np.abs(l.U) < 1.6), ASH)
        put(m, l.band(14, 16, g=2, w0=0) & (np.abs(l.U) < 1), "jet_blue")


def mako_leg(m, f, l, gap):
    put(m, l.band(1, 14.4) & gap, INK)
    put(m, l.band(9, 14) & gap & (l.W > 1) & (np.floor(l.Q) % 3 != 0), SLATE)
    put(m, l.band(1, 5, g=1) & gap, INK2)
    put(m, l.band(4.4, 5.4, g=1) & gap, SLATE)
    put(m, l.band(7, 10.6, g=2, u0=1) & (np.abs(l.W) < 2) & gap, SLATE)
    for q in (7.6, 9.6):
        put(m, l.band(q, q + 1, g=2, u0=1) & (np.abs(l.W) < 2) & gap, ASH)
    if l.side > 0:                                                # knife down the calf, a swim fin folded behind it
        put(m, l.band(2, 8, g=2, w0=0) & (np.abs(l.U) < 1), INK2)
        put(m, l.band(6.4, 9.4, g=2, w0=0) & (np.abs(l.U) < 1), ASH)
        put(m, l.band(3, 4, g=1) & gap | l.band(6, 7, g=1) & gap, INK2)


# ---------------------------------------------------------------- tiburon
# The shark (its name in the game is Mako; the diver above is called Tiburon).
# A great head thrown back with its jaws wide open round the wearer's visor, so
# the teeth show from above; night blue over a pale ribbed belly; broad fins for
# shoulders, a crescent tail. Dark red gums and gills are the only colour.

BELLY, BELLY2, TOOTH = "st_belly", "st_belly2", "st_tooth"


def tiburon_helm(m, d):
    # From the real fish: a long cone of a snout, lifted in the bite; the mouth a U slung well back under it, its
    # corner below the eye; the lower jaw short and dropped at a slant, so the gape is a wedge; small teeth, close set.
    w = np.interp(X, (-7, -4, 0, 3, 7, 13), (3.0, 5.4, 6.4, 6.2, 4.4, 0.8))
    top = np.interp(X, (-7, -3, 2, 7, 13), (37.5, 41, 43, 43, 41.8))
    roof = np.interp(X, (-1.4, 7), (32, 36.6))                     # the line of the upper teeth
    floor = np.interp(X, (-1.4, 6.4), (31.4, 27.6))                 # and of the lower
    arch = 6.2 * np.sqrt(np.clip(1 - (np.clip(X + 1, 0, 9) / 8.4) ** 2.6, 0, 1))       # half the U, upper jaw
    arch2 = 5.8 * np.sqrt(np.clip(1 - (np.clip(X + 1, 0, 9) / 7.8) ** 2.4, 0, 1))      # and lower
    r = np.clip(AY / w, 0, 2) ** 2.2
    under = np.interp(X, (-1.4, 5, 8, 13), (34, 37.6, 38.6, 40.2))    # the belly of the snout
    skull = (X > -7) & (X < 13) & (r < 1) & (Z < top - r * 3.0)
    head = skull & np.where(X < -1.4, Z > np.interp(X, (-7, -3), (29, 28)), Z > under)
    put(m, head, SLATE)
    gum = (X > -1.4) & (X < 7.4) & (AY < arch) & (Z > roof) & (Z <= under + 0.5)      # the upper jaw, pushed out below it
    put(m, gum, BELLY)
    skin = head & ~(np.roll(head, 1, 2) & np.roll(head, -1, 2))
    put(m, skin & (AY < 1.2) & (Z > 38), INK)                      # a dark stripe along the crown
    pale = np.interp(X, (-7, -2, 4, 13), (32, 34.4, 38.4, 41))
    put(m, head & (Z < pale), BELLY)                              # dark above, white below, one clean line
    jaw = (X > -3) & (X < 6.8) & (AY < arch2) & (Z < floor) & (Z > np.interp(X, (-3, 6.8), (27, 25.4)))
    put(m, jaw, BELLY)
    put(m, jaw & (Z < np.interp(X, (-3, 6.8), (28, 26.2))), BELLY2)
    gape = (X > -1.4) & (Z > floor - 1) & (Z < roof + 1)
    put(m, gape & (AY < arch2 - 1.2) & (Z < floor) & jaw, "st_wine")                 # tongue
    put(m, gape & (X < 1) & (AY < 5.2) & (Z > floor) & (Z < roof), "st_wine")         # the corners
    put(m, (X > -2) & (X < 2) & (AY < 4) & (Z > 28) & (Z < 36), INK2)               # the wearer, deep in the throat
    for sg in (1, -1):
        put(m, (X > 1) & (X < 3) & (Y * sg > 1) & (Y * sg < 3) & (np.floor(Z) == 32), "neon_red")
    # gums, and a close row of small teeth on each: one voxel points, a gap between
    for jawm, line, up in ((AY < arch, roof, -1), (AY < arch2, floor, 1)):
        plan = jawm & (X > -1.4) & (X < 7.4)
        rim = plan & ~(np.roll(plan, 1, 1) & np.roll(plan, -1, 1) & np.roll(plan, -1, 0))
        off = (Z - line) * up
        put(m, rim & (off < 0) & (off > -1.01), "st_wine")
        along = np.where(X > (4 if up > 0 else 5), np.floor(Y) % 2 == 0, np.floor(X) % 2 == 0)
        long = (X > 4) & (AY < 3) & (up > 0)                      # the front few of the lower jaw stand taller
        put(m, rim & along & (off >= 0) & (off < np.where(long, 2, 1)), TOOTH)
    for sg in (1, -1):
        side = head & ~np.roll(head, -sg, 1) & (Y * sg > 1.5)      # what the flank shows
        for i in range(2):                                        # the crease at the corner of the mouth
            put(m, side & (np.floor(X) == -2 - i) & (np.floor(Z) == 31 - i), "st_wine")
        out = (Y * sg > 2.5) & head                               # eyes: big, round, black, over the corner of the mouth
        eye = np.hypot(X - 3.5, Z - 39.6)
        put(m, out & (eye < 1.8), INK2)
        put(m, out & (np.floor(X) == 4) & (np.floor(Z) == 39), "neon_red")
        put(m, (X > 1) & (X < 7) & (np.abs(Z - 42.2 + (X - 2) * 0.34) < 0.6) & (Y * sg < w - 0.4) & (Y * sg > 2), INK)      # a scowl of a brow
        for x0 in (-6, -4):                                       # gill slits, long, down the neck
            put(m, side & (np.floor(X) == x0) & (Z > 29.6) & (Z < 36.6), "st_wine")
        put(m, side & (np.floor(X) == 10) & (Z > 40.6), INK2)         # nostrils
    fin = (AY < 1) & (Z > 40) & (Z < 49) & (X < 1.6 - (Z - 41) * 0.62) & (X > -5.6 - np.clip(Z - 44, 0, 9) * 0.45 + np.clip(43 - Z, 0, 9) * 0.5)      # the fin, raked back
    fin &= ~((X < -4.6) & (np.floor(Z) == 44)) & ~((X < -5.6) & (np.floor(Z) == 46))                # with bites out of it
    put(m, fin, SLATE)
    put(m, fin & (np.roll(fin, -1, 0) == 0), ASH)
    put(m, fin & (Z > 46), INK)
    put(m, (AY < 1) & (X > -5) & (X < 0) & (Z > 41.9) & (Z < 43), "orange", only_solid=True)


def tiburon_body(m, f, d, hang):
    put(m, f.torso(14, 27, g=1), SLATE)
    belly = f.torso(14, 27, g=1) & (X > 2) & (AY < 3.4 + (Z - 14) * 0.16 + (np.floor(Z) % 3) * 0.8)      # a ragged edge to the dark
    put(m, belly, BELLY)
    for z in (16, 19, 22, 25):                                    # throat pleats
        put(m, belly & (np.floor(Z) == z), BELLY2)
    art(m, "front", 27, mirror(("SSSS..", "SSSSS.", "SSSS..", "SSS...", "SSS...", "SS....", "SS....", "SS....", "S.....")), {"S": SLATE}, out=1)      # the dark back wraps round the ribs to it
    art(m, "front", 27, mirror(("...A..", ".....A", "....A.", "...A..", "...A..", "..A...", "..A...", "..A...", ".A....")), {"A": ASH})
    for sg in (1, -1):
        for i, x0 in enumerate((-3.4, -1.6, 0.2, 2.0)):           # four long gills on each flank, lit from inside
            g = (np.abs(X - x0 - (Z - 20) * 0.34) < 0.6) & (Y * sg > 4.4) & (Z > 16.6) & (Z < 24.6 - i * 0.5)
            put(m, g, "neon_red2" if i % 2 else "st_wine", only_solid=True)
    put(m, f.torso(13, 15, g=2), INK2)                            # a plain belt, a harpoon point for a buckle
    put(m, f.torso(14, 14.9, g=2) & (np.floor(X + Y) % 3 == 0), INK)
    for k in range(4):
        put(m, (X > 5) & (X < 7) & (AY < 2.4 - k * 0.6) & (Z > 15 - k - 0.01) & (Z < 16 - k), ASH if k < 3 else "ivory2")
    hump = (X < -4) & (X > -5.4 - np.interp(Z, (14, 20, 25, 27), (0.4, 1.8, 2.0, 0.8)) + np.clip(AY - 2, 0, 9) * 0.45) & (AY < 5.6) & (Z > 14) & (Z < 27)      # behind: slabs of muscle, a stripe down them
    put(m, hump, SLATE)
    put(m, hump & (AY < 1), INK)
    for z in (17, 20, 23):
        put(m, hump & (np.abs(Z - z - AY * 0.6) < 0.6) & (AY > 1) & (AY < 5), INK)
    small = (AY < 1) & (X < -6) & (X > -9.4 + np.abs(Z - 20.6) * 0.5) & (Z > 18) & (Z < 24 + (X + 6) * 0.9)      # a second, smaller fin
    put(m, small, SLATE)
    put(m, small & (np.roll(small, 1, 0) == 0), ASH)
    for y0 in (-3, -4):                                           # a rake of old scars, faint
        put(m, hump & (np.abs(Y - y0 - (Z - 19) * 0.5) < 0.5) & (Z > 16) & (Z < 21), ASH)
    for a, b, rr in (((-5, 0, 15), (-9, 0, 11), 1.6), ((-9, 0, 11), (-11, 0, 10), 1.2), ((-10.4, 0, 10), (-13.4, 0, 14.6), 1.0),
                     ((-10.4, 0, 10), (-13, 0, 5.4), 1.0), ((-10.4, 0, 9.4), (-11.8, 0, 6.6), 1.0)):       # the tail, a crescent on a short stock
        straight(m, a, b, rr, SLATE)
    straight(m, (-12.6, 0, 13.4), (-13.8, 0, 15.2), 0.8, INK)
    straight(m, (-12.4, 0, 6.4), (-13.2, 0, 5), 0.8, INK)


def tiburon_pad(m, f, y, z, sg, d):
    # a pectoral fin off each shoulder, broad at the root, swept out and back
    q = ((X + 0.2) / 4.8) ** 2 + ((y - 7.2) / 3.6) ** 2 + ((z - 25) / 4) ** 2
    s = (q < 1) & (z > 23)
    t = np.clip((y - 6.6) / 8.6, 0, 1.2)
    zz = 27 - t * 4.6
    fin = (y > 6.6) & (y < 15.6) & (np.abs(z - zz) < 1.15 - t * 0.2) & (X < 5 - t * 6.4) & (X > -5 - t * 2.8 + np.clip(t - 0.75, 0, 1) * 5)
    put(m, fin, SLATE)
    put(m, fin & (z < zz - 0.2), BELLY2)
    lead = fin & ~np.roll(fin, -1, 0)
    put(m, lead, ASH)
    put(m, fin & (y > 13), INK)                                  # black tips
    put(m, s, SLATE)
    put(m, s & (np.abs(X) < 0.99) & (z > 27), INK)
    put(m, s & (z < 24), ASH)
    if sg > 0:
        put(m, fin & (y > 8.8) & (y < 10.6) & (np.abs(X + 1) < 1.1), "orange", only_solid=True)


def tiburon_arm(m, l):
    put(m, l.band(12, 26), SLATE)
    put(m, l.band(12, 26, w1=-0.4), BELLY2)                       # pale inside
    put(m, l.band(11.6, 18.8, g=1), SLATE)
    put(m, l.band(11.6, 18.8, g=1, w1=-0.6), BELLY)
    for q in (13, 15, 17):
        put(m, l.band(q, q + 1, g=1, w0=0.4), INK)
    put(m, l.band(18, 19, g=1), INK)
    back = -l.U - l.hu                                            # a raked blade of a fin, elbow to wrist
    e = l.band(9, 25, g=6, u1=0, corner=False) & (np.abs(l.W - 0.5) < 1) & (l.Q > 12) & (l.Q < 21.6)
    fin = e & (back > 0) & (back < (l.Q - 11.4) * 0.55) & (back > (l.Q - 18.4) * 1.5)
    put(m, fin, SLATE)
    put(m, fin & (back > (l.Q - 11.4) * 0.55 - 1), ASH)
    put(m, l.band(9.9, 12), INK2)
    for w in (-1.2, 0, 1.2):                                      # short dark claws
        put(m, l.band(9.2, 11, g=1, u0=0, corner=False) & (np.abs(l.W - w) < 0.4), ASH)


def tiburon_leg(m, f, l, gap):
    x, y, z = l.foot
    put(m, l.band(1, 14.4) & gap, SLATE)
    put(m, l.band(1, 14.4, u0=0.8) & (np.abs(l.W) < 1.6) & gap, BELLY2)
    put(m, l.band(8.6, 14, g=1) & (l.U < 1.6) & gap & ((l.side > 0) | (l.U > -9)), SLATE)      # heavy thighs
    put(m, l.band(1, 8, g=1) & gap, SLATE)
    fr = l.band(1.4, 7.4, g=1, u0=1) & (np.abs(l.W) < 1.8) & gap
    put(m, fr, BELLY)
    put(m, fr & (np.floor(l.Q) % 2 == 0), BELLY2)
    knee = l.band(7.2, 11.6, g=2, u0=1.2) & (np.abs(l.W) < 2.2 - np.clip(l.Q - 9.4, 0, 9) * 0.6) & gap      # a fang-shaped knee
    put(m, knee, ASH)
    put(m, l.band(7, 8, g=1) & gap, INK)
    for q in (9.8, 11.6):
        put(m, l.band(q, q + 0.99, g=1, w0=0.6) & gap, INK)
    b2 = -l.U - l.hu
    fin = l.band(1, 9, g=5, u1=0, corner=False) & (np.abs(l.W) < 1) & (b2 > 0) & (b2 < 1 + (l.Q - 2) * 0.62) & (l.Q > 2.6) & (l.Q < 8) & gap
    put(m, fin, SLATE)
    put(m, fin & (b2 > (l.Q - 2) * 0.62), ASH)
    put(m, f.boot(l, toe=2), INK)
    for w in (-1.6, 0, 1.6):
        put(m, (X > x + 3) & (X < x + 5) & (np.abs(Y - y - w) < 0.6) & (Z > z) & (Z < z + 1.4) & gap, ASH)


# ----------------------------------------------------------------- static
# The signal thief: a hood, a dead screen for a face, wires. One line of pink noise.


def static_helm(m, d):
    put(m, ring(-5, 4.6, 4.6, 28, 38), INK2)
    lip = 6.0 + np.clip(3 - AY, 0, 3) * 0.3
    top = 41 - np.clip(AY - 1, 0, 9) ** 1.3 * 0.55 - np.clip(-X - 1, 0, 9) ** 1.4 * 0.4
    hood = (X > -6.6) & (X < lip) & (AY < 6.2) & (Z > 27) & (Z < top) & ~((AY > 5.2) & (X < -5))
    hood &= ~((X > -2) & (AY < 4.8) & (Z < 38)) & ~((X > 4.6 - np.clip(34 - Z, 0, 9) * 0.4) & (Z < 36))
    put(m, hood, INK)
    put(m, hood & (X < 3) & (np.floor(Z - X * 0.5) % 5 == 0), SLATE)
    put(m, hood & ~np.roll(hood, -1, 0) & (X > 0), ASH)            # hemmed
    m.box(2, -4, 28, 4, 4, 38, INK2)
    x1 = np.where(AY < 2, 8, np.where(AY < 4, 7, 6)) - (Z < 30) - (Z > 36)      # one tall bowed screen, proud of the hood
    pane = (X > 2) & (X < x1) & (AY < 4.6) & (Z > 28.4) & (Z < 37.4)
    put(m, pane, INK2)
    put(m, pane & ((AY > 4) | (Z < 29.6)), SLATE)               # its frame
    put(m, pane & (Z > 30) & (Z < 32) & (AY < 2) & (np.floor(Y) % 2 == 0), INK)      # slats at the mouth
    wave = (0, 1, -1, 2, -1, 1, -1, 0)                            # one line of noise across it
    for i, h in enumerate(wave):
        q = pane & (np.floor(Y) == i - 4) & (np.floor(Z) >= 33 + min(0, h)) & (np.floor(Z) <= 33 + max(0, h)) & (AY < 4)
        put(m, q & (np.roll(m.g, -1, 0) == 0), "neon_pink" if abs(h) < 2 else "neon_pink2")
    brow = (X > 3) & (X < np.where(AY < 2, 9, np.where(AY < 4, 8, 7))) & (AY < 5) & (Z > 36.9) & (Z < 38.4)      # a slim brow over it
    put(m, brow, ASH)
    for sg in (1, -1):                                            # a pipe from under the chin, round the jaw
        straight(m, (5.4, 1.6 * sg, 28.6), (3.4, 5.2 * sg, 28.4), 0.85, ASH)
        straight(m, (3.4, 5.2 * sg, 28.4), (-1, 6.2 * sg, 28.6), 0.85, SLATE)
    m.box(-1, 5, 31, 2, 7, 35, SLATE)                            # an ear cup with a stub aerial, one side only
    m.box(-1, 6, 32, 1, 8, 34, ASH)
    m.box(-1, 7, 34, 0, 8, 40, ASH)


def static_body(m, f, d, hang):
    put(m, f.torso(14, 27, g=1), INK)
    for z in range(15, 27):                                       # a jacket zipped off centre, a flap over it
        put(m, (X > 4) & (X < 6) & (Y > -2 + (z - 15) * 0.25) & (Y < 6) & (Z > z) & (Z < z + 1), SLATE)
        put(m, (X > 4) & (X < 6.1) & (np.abs(Y + 2 - (z - 15) * 0.25) < 0.6) & (Z > z) & (Z < z + 1), ASH)
    for z in (17, 21):                                           # pocket seams
        m.box(5, 1, z, 6, 5, z + 1, INK2)
    flap = (X > 5) & (X < 7) & (Z > 21) & (Z < 27) & (Y > 0.4 + (Z - 21) * 0.25) & (Y < 5.4)      # the flap's top, folded back
    put(m, flap, INK)
    put(m, flap & (Y < 1.6 + (Z - 21) * 0.25), ASH)
    m.box(5, -5, 18, 8, -1, 25, SLATE)                            # the jammer, clipped high on one side
    m.box(5, -5, 24, 8, -1, 25, ASH)
    m.box(7, -5, 18, 8, -1, 19, INK2)
    for z, c in ((20, "neon_pink2"), (22, "neon_pink")):           # two coils
        put(m, (X > 7) & (X < 9) & (np.hypot(Y + 3, Z - z - 0.5) < 1.05), INK2)
        m.box(8, -3, z, 9, -2, z + 1, c)
    straight(m, (6.4, -3, 25), (5.2, -5, 28), 0.75, INK2)           # one cable up, one across to the belt
    straight(m, (7, -2, 18), (6.8, 2.4, 15.4), 0.7, INK2)
    straight(m, (6.8, 2.4, 15.4), (4, 6.4, 15), 0.7, INK2)
    straight(m, (7, -4, 18), (6.4, -5, 14.4), 0.55, "neon_pink2")
    q = (np.abs(X) < 5.6) & (AY < 6.6) & ~((np.abs(X) > 4.6) & (AY > 5.6)) & (Z > 25.6) & (Z < 28.6) & ~((np.abs(X) < 3) & (AY < 3))
    put(m, q, INK)                                                # the hood's thick collar
    put(m, q & (Z < 26.6), SLATE)
    for z, c in ((13, INK2), (14, SLATE), (15, INK2)):
        put(m, f.torso(z, z + 1, g=1 + (z == 14)), c)
    for y in (-5, 2):
        m.box(4, y, 11, 7, y + 3, 15, INK2)
        m.box(4, y, 14, 7, y + 3, 15, ASH)
    m.box(-7, -5, 15, -4, 5, 26, SLATE)                           # the rig: a flat slab of blades, wired
    for z in (17, 19, 21, 23):
        m.box(-7, -4, z, -6, 2, z + 1, INK2)
        m.box(-8, -4 + (z % 4 == 1), z + 1, -7, 1, z + 2, INK)
    m.box(-8, 2, 16, -6, 5, 25, INK)
    for z in (17, 19, 21, 23):
        m.box(-9, 3, z, -8, 4, z + 1, "neon_pink" if z == 21 else "neon_pink2")
    m.box(-7, -5, 25, -5, 5, 26, ASH)
    for sg, zz in ((1, 24), (-1, 20)):                            # looms to the shoulders and the arm
        straight(m, (-6.6, 4 * sg, zz), (-5.4, 6.6 * sg, 26), 0.8, INK2)
    straight(m, (-6.4, -3, 25), (-6.4, -3, 30), 0.6, ASH)


def static_pad(m, f, y, z, sg, d):
    s = cap(y, z, 20.6, 27.8, 3.4, 9.6)
    put(m, s, INK)
    put(m, s & (np.floor(z - X * 0.3) % 4 == 0), SLATE)
    if sg > 0:                                                    # one hard plate, one shoulder
        q = cap(y, z, 23.4, 28.6, 3.6, 10.2)
        put(m, q, SLATE)
        put(m, q & (z < 24.4), ASH)
        put(m, q & (np.abs(X) < 1) & (z > 25) & (z < 27), "orange", only_solid=True)


def static_arm(m, l):
    put(m, l.band(17, 26), INK)
    put(m, l.band(17, 20, g=1), INK)
    put(m, l.band(18, 19, g=1), SLATE)
    put(m, l.band(9.9, 12), INK2)
    put(m, l.band(12, 17), SLATE)
    if l.side > 0:                                                # the deck he works from
        put(m, l.band(11.6, 17.6, g=1), INK2)
        put(m, l.band(11.6, 17.6, g=2, w0=0) & (np.abs(l.U) < 2.4), SLATE)
        put(m, l.band(12.6, 16.6, g=2, w0=0) & (np.abs(l.U) < 1.4), INK2)
        put(m, l.band(14, 15, g=2, w0=0) & (np.abs(l.U) < 1.4), "neon_pink")
    else:
        for q in (12, 14, 16):
            put(m, l.band(q, q + 1, g=1), INK)
        put(m, l.band(17, 25, w0=0.4) & (np.abs(l.U) < 1), "neon_pink2")


def static_leg(m, f, l, gap):
    put(m, l.band(6, 14.4, g=0) & gap, INK)
    put(m, l.band(9, 14) & gap & (np.floor(l.Q + l.U * 0.6) % 4 == 0), SLATE)
    put(m, l.band(5, 8.4, g=1) & gap, INK)                        # loose trousers over high boots
    put(m, l.band(1, 5.6, g=1) & gap, INK2)
    for q in (2, 4):
        put(m, l.band(q, q + 1, g=1) & gap, ASH if q == 4 else SLATE)
    put(m, l.band(7.4, 10, g=2, u0=1) & (np.abs(l.W) < 2) & gap, SLATE)
    if l.side > 0:
        put(m, l.band(9.6, 13.4, g=2, w0=0) & (np.abs(l.U) < 2.2), SLATE)
        put(m, l.band(12.4, 13.4, g=2, w0=0) & (np.abs(l.U) < 2.2), ASH)
        put(m, l.band(10.6, 11.6, g=2, w0=0) & (np.abs(l.U) < 1), "neon_pink2")
