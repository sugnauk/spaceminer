"""Two suits in the shape of an ancient Greek warrior's, made for space.

    hoplite     worn bronze under a tall red crest, a red cloak: sold in shops
    strategos   a general in black bronze and old gold, his pale crest set
                across the head from ear to ear: only off a boss. All of it
                wakes a spear and a round shield of light (arc_pairs.py)

Functions as in regional_suits.py; stealth_gear.py adds them to its tables.
corinth() is the closed helm, muscle() the breastplate, straps() the kilt,
greave() and bracer() the limbs: use them for the next one. Room for guns:
nothing on the back past 9 from the middle, the right thigh (l.side < 0) clear.
"""
import numpy as np

from figure import X, Y, Z, put
from regional_suits import shell, speck
from stealth import AY, art, belt, cloak, mirror
from stealth_fighters import ball, cap, straight

FX, FY, FZ = np.floor(X), np.floor(Y), np.floor(Z)


def corinth(m, main, edge, dark, eye, slit=1.0, chin=27.0):
    """The closed Greek helm: one beaten shell, almond eyes, a nose guard, long
    cheeks that nearly meet and come to a point under the chin."""
    r = (np.abs(X + 0.3) / 6.0) ** 2.6 + (AY / 5.8) ** 2.6
    top = np.clip(1 - np.clip((Z - 34.5) / 6.0, 0, 1) ** 2.4, 0, 1)
    dome = (r < top) & (Z > 29) & (Z < 41)
    flare = np.clip(31.5 - Z, 0, 9) * 0.45                               # the neck kicks out behind
    neck = ((np.abs(X + 0.3) / (6.0 + flare)) ** 2.6 + (AY / (5.8 + flare * 0.5)) ** 2.6 < 1) & (X < 0.5) & (Z > 28) & (Z < 34)
    put(m, dome | neck, main)
    put(m, neck & (Z < 29.1), edge)
    keel = (X > 2) & (X < 7.6 - AY * 0.45) & (AY < 5.8) & (Z < 37) & (Z > chin + np.clip(5.5 - X, 0, 9) * 0.7 + AY * 0.25)
    put(m, keel, main)
    front = X > 2
    brow = 35.6 + AY * 0.15
    foot = 32.9 + np.abs(AY - 2.6) * 0.45
    eyes = front & (AY > 1) & (AY < 5) & (Z < brow) & (Z > foot)
    gap = front & (AY < slit) & (Z < 32)
    rim = keel & (AY > 1) & (AY < 5.6) & (Z < brow + 1) & (Z > foot - 1)
    put(m, rim | (keel & (AY < slit + 1) & (Z < 32)), edge)
    put(m, eyes | gap, 0)
    put(m, (X > 1) & (X < 4.4 - AY * 0.12) & (AY < 5) & (Z > 28) & (Z < 36.8), dark, only_empty=True)
    put(m, (X > 3.4) & (X < 4.5) & (AY > 1) & (AY < 3.2) & (Z > 33) & (Z < 34.1), eye)
    put(m, (X > 4.6) & (X < 8) & (AY < 1) & (Z > 32) & (Z < 37), edge)    # nose guard
    put(m, dome & (Z > 36.2) & (Z < 37.3), edge)                          # the brow line, right round


def crest_long(m, hair, hair2, box, x0=-8.5, x1=6.5, high=6.2, low=27.0, w=1.1):
    """Horsehair, front to back over the crown and down behind the neck."""
    cx, cz = -0.8, 34.0
    a = np.arctan2(Z - cz, X - cx)
    q = np.hypot((X - cx) * 0.94, Z - cz)
    arc = ((a > 0.62) | (a < -2.55)) & (AY < w)
    inner = 6.2
    outer = inner + high - np.clip(1.25 - a, 0, 1) * 4 * (a > 0)
    hairs = arc & (q > inner) & (q < outer) & (Z > low) & (X > x0 - 4)
    put(m, hairs, hair)
    put(m, hairs & (np.floor(a * 9) % 2 == 0), hair2)
    put(m, arc & (AY < w) & (q > inner - 1) & (q < inner + 1) & (Z > 30), box)


def straps(m, z0, z1, mats, stud, g=1.6):
    """A kilt of hung straps, all the way round."""
    along = np.where(np.abs(X) > 3.2, Y, X)
    hx, hy = 3 + g, 5 + g
    a, b = np.abs(X) - hx, AY - hy
    s = (a < 0) & (b < 0) & ~((a < -1.5) & (b < -1.5)) & ~((a > -0.9) & (b > -0.9)) & (Z < z1)
    k = np.floor((along + 60) / 2).astype(int)
    s = s & (Z > z0 + (k % 2) * 1.0) & ~((X < 1) & (X > -3) & (Y < -5) & (Z < 11))
    put(m, s, mats[0])
    put(m, s & (k % 2 == 1), mats[1])
    put(m, s & (Z < z0 + 1.1 + (k % 2)), stud)
    return s


# --------------------------------------------------------------- hoplite
# Worn bronze and a tall red crest: the old shape, plainly.


def hoplite_helm(m, d):
    corinth(m, "gk_bronze", "gk_bronze3", "soot", "neon_amber")
    crest_long(m, "war_red2", "gk_wine", "gk_bronze3")
    put(m, (m.g != 0) & (X < 4) & speck(37) & (Z < 39) & (AY > 2), "bark")
    for sg in (1, -1):                                                     # a mended crack on one cheek, hinge pins
        put(m, ball(-1, 5.8 * sg, 33, 1.2), "gk_bronze3")


def muscle(m, f, main, edge, dark):
    put(m, f.torso(16, 27, g=1), main)
    put(m, f.torso(20, 27, g=2) & (X > 0) & (AY < 6), main)
    art(m, "front", 26, mirror((".MMMMM", "MMMMMM", "MMMMMK", "KMMMMK", ".KKKKM", "MMEEMM", "KMMMMK", "MKKKKM", "MMMMMK", "KKKKKM")),
        {"M": main, "K": dark, "E": main})
    art(m, "front", 26, mirror((".EEE..", "EE....", "E.....")), {"E": edge})
    put(m, f.torso(26, 27, g=2) & (X > 0) & (AY > 2.5), edge)


def hoplite_body(m, f, d, hang):
    muscle(m, f, "gk_bronze", "gk_bronze3", "gk_bronze2")
    art(m, "front", 25, mirror(("....BB", "...B.G", "....BB")), {"B": "gk_bronze3", "G": "window_dim"})
    straps(m, 8, 15, ("bark2", "rust_streak"), "gk_bronze3")
    belt(m, f, "gk_bronze2", "gk_bronze3")
    put(m, f.torso(15.9, 17, g=1.6), "gk_bronze3")
    c = shell(5.8, 5.8, 26, 29) & (Z < 29 - np.clip(X, 0, 9) * 0.4)
    put(m, c, "gk_wine")
    art(m, "back", 26, mirror((".MMMM", "MMMMK", "MMMMK", ".KMMK", "..KMK")), {"M": "gk_bronze", "K": "gk_bronze2"}, out=1)
    if hang("cape"):
        cloak(m, "gk_wine", "war_red2", lambda a: 3.5 + (np.floor(a) % 3 == 1) * 1.0, y1=7.4)
        put(m, (X < -5) & (np.abs(Z - 6) < 0.6), "gk_bronze3", only_solid=True)
        for sg in (1, -1):
            put(m, ball(3.8, 5.6 * sg, 26.8, 1.7), "gk_bronze3")


def hoplite_pad(m, f, y, z, sg, d):
    for i in range(2):
        s = cap(y, z, 24.6 - i * 2.6, 28.8 - i * 2.8, 4.2 - i * 0.2, 10 + i * 0.6)
        put(m, s, "gk_bronze")
        put(m, s & (z < 25.6 - i * 2.6), "gk_bronze3")
    k = np.floor((X + 40) / 2) % 2
    s = (np.abs(X) < 3.8) & (y > 8) & (y < 10) & (z > 19.4 + k) & (z < 22.2)
    put(m, s, "gk_bronze2"); put(m, s & (k == 1), "rusty")
    if sg > 0:
        put(m, cap(y, z, 26, 28.8, 4.2, 10) & (np.abs(X) < 1), "orange", only_solid=True)


def bracer(m, l, main, edge, glove="soot"):
    put(m, l.band(12, 18, g=1), main)
    put(m, l.band(12, 13, g=1), edge)
    put(m, l.band(17, 18.4, g=1.6), edge)
    put(m, l.band(9.9, 12), glove)


def hoplite_arm(m, l):
    bracer(m, l, "gk_bronze", "gk_bronze3")
    put(m, l.band(13.4, 16.6, g=2, w0=0) & (np.abs(l.U) < 1), "gk_bronze3")


def greave(m, f, l, gap, main, edge, dark):
    put(m, l.band(1.4, 8.6, g=1) & gap & (l.U > -1.2), main)
    put(m, l.band(1.4, 8.6, g=2, u0=1) & (np.abs(l.W) < 1.2) & gap, main)
    put(m, l.band(1.4, 2.5, g=1) & gap & (l.U > -1.2), edge)
    put(m, l.band(7.6, 11.2, g=2, u0=1) & (np.abs(l.W) < 1.7 + (l.Q < 10)) & gap, main)
    put(m, l.band(10.4, 11.4, g=2, u0=1) & (np.abs(l.W) < 1.8) & gap, edge)
    put(m, l.band(8.4, 9.6, g=3, u0=1) & (np.abs(l.W) < 1) & gap, edge)
    for q in (3.4, 6):
        put(m, l.band(q, q + 1, g=1) & gap & (l.U < -1), dark)


def hoplite_leg(m, f, l, gap):
    greave(m, f, l, gap, "gk_bronze", "gk_bronze3", "gk_bronze2")
    put(m, l.band(2.6, 7.4, g=2, u0=1) & (np.abs(l.W) < 0.6) & gap, "gk_bronze3")
    put(m, f.boot(l, toe=2) & (l.Q < 2.6), "soot")


# ------------------------------------------------------------- strategos
# The general: black bronze edged in old gold, a pale crest set across the head
# from ear to ear, scale to the knee, and a red cloak that has seen every war.


def strategos_helm(m, d):
    corinth(m, "umbra_black", "gold2", "umbra_black2", "furnace", chin=25.6)
    a = np.arctan2(Z - 33.5, Y)                                              # the crest runs across
    q = np.hypot(Y, Z - 33.5)
    fan = (a > 0.32) & (a < np.pi - 0.32) & (np.abs(X + 1.2) < 1.2)
    n = np.floor(a * 11).astype(int)
    h = fan & (q > 6.5) & (q < 13.0 - (n % 3 == 0) * 0.8)
    put(m, h, "ivory2")
    put(m, h & (n % 2 == 0), "fabric_oat2")
    put(m, h & (q < 9.4) & (q > 8.2), "st_wine")
    put(m, (a > 0.2) & (a < np.pi - 0.2) & (np.abs(X + 1.2) < 1.7) & (q > 5.4) & (q < 7.4) & (Z > 34), "gold2")
    for sg in (1, -1):                                                       # brows swept up, like wings
        straight(m, (6.6, 1, 36), (4.6, 5.0 * sg, 38), 0.8, "gold2")
    s = shell(6.3, 5.9, 26.6, 31) & (X < 0)                                # mail down the neck
    put(m, s, "umbra_black2"); put(m, s & ((FX + FY + FZ) % 2 == 0), "gold2")


def strategos_body(m, f, d, hang):
    muscle(m, f, "umbra_black", "gold2", "umbra_black2")
    sc = f.torso(15.8, 21, g=1.2)
    put(m, sc, "umbra_black2")
    put(m, sc & ((np.floor(np.where(np.abs(X) > 3, Y, X) + FZ) % 2) == 0), "heat_gold")
    art(m, "front", 27, mirror(("GGGGGG", "BBBBBB", "GBBBBG", ".GBBGE", "..GGEE", "....GE", ".....G")), {"G": "gold2", "B": "umbra_black", "E": "furnace"}, out=1)
    straps(m, 6.6, 15, ("umbra_black", "st_wine"), "gold2", g=2.0)
    belt(m, f, "umbra_black2", "gold2")
    put(m, f.torso(15.6, 16.8, g=2), "gold2")
    if hang("cape"):
        rag = np.array([2, 4, 3, 6, 3, 2, 5, 3, 4])
        cloak(m, "st_wine", "red_dark", lambda a: rag[np.clip(np.floor(a).astype(int), 0, 8)] + 1.0 + (Y > 2), y1=8.0)
        art(m, "back", 22, mirror(("....GG", "..GG..", ".G...G", ".G..GG", ".G...G", "..GG..", "....GG")), {"G": "gold2"})
        put(m, (X < -5) & speck(17) & (Z < 14), "red_dark", only_solid=True)
        for (y, z) in ((-4, 9), (4, 12)):
            put(m, (X < -5) & (np.abs(Y - y) < 1) & (np.abs(Z - z) < 1), 0)
    c = shell(6.4, 7.2, 25.4, 28.4) & ~((X > 2) & (AY < 3))                # the cloak bunched on the shoulders
    put(m, c, "st_wine"); put(m, c & ((FX + FY) % 3 == 0), "red_dark")
    for sg in (1, -1):
        put(m, ball(5, 4.6 * sg, 26.4, 1.7), "gold2")


def strategos_pad(m, f, y, z, sg, d):
    for i in range(3):
        s = cap(y, z, 24.8 - i * 2.4, 29 - i * 2.6, 4.6 - i * 0.3, 10 + i * 0.6)
        put(m, s, "umbra_black")
        put(m, s & (z < 25.8 - i * 2.4), "gold2")
    if sg > 0:
        put(m, cap(y, z, 26, 29, 4.6, 10) & (np.abs(X) < 1), "orange", only_solid=True)


def strategos_arm(m, l):
    bracer(m, l, "umbra_black", "gold2", "umbra_black2")
    put(m, l.band(13.6, 16.6, g=2, w0=0) & (np.abs(l.U) < 1), "heat_gold")


def strategos_leg(m, f, l, gap):
    greave(m, f, l, gap, "umbra_black", "gold2", "umbra_black2")
    put(m, l.band(2.6, 7.4, g=2, u0=1) & (np.abs(l.W) < 0.6) & gap, "gold2")
