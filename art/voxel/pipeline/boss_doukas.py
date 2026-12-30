"""Theron Doukas, in loose parts (boss_kit.py), his chariot and what pulls it.

A general nobody took orders from any longer: the Strategos armour
(greek_suits.py) at a boss's size, black bronze edged in dull gold, a pale crest
from ear to ear, a kilt of straps and a red cloak. A spear with a leaf of fire
for a point, a round shield, and in his chest and on both a warm core.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    cape_0..2       the cloak, from the shoulders down
    spear, shield   in his hands. bolt: one made of light, thrown
    car, wheel, pole, wreck   the chariot; the wheel turns in the game
    ram_0..3, ram_s the woolbacks that pull it, in blankets of scale

    python3 art/voxel/pipeline/boss_doukas.py [part ...]
"""
import fauna
from boss_kit import Model, V, arc, cloth, limb, main, noise3, np, rr, rub, speck

BK, BK2, ED, GO, GO2 = "dk_black", "dk_black2", "dk_edge", "dk_gold", "dk_gold2"
WI, WI2, WI3, HA, HA2 = "dk_wine", "dk_wine2", "dk_wine3", "dk_hair", "dk_hair2"
C1, C2, C3 = "dk_core", "dk_core2", "dk_core3"
WD, WD2, WD3, TY, TY2 = "dk_wood", "dk_wood2", "dk_wood3", "dk_tyre", "dk_tyre2"


def torso():
    """A breastplate beaten to the shape of a chest, scale under it."""
    m = Model(18, 22, 19)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    wide = np.interp(Z, (0, 2.6, 7.5, 11.5, 14), (4.6, 4.2, 5.6, 6.8, 3.8))
    deep = np.interp(Z, (0, 2.6, 7.5, 11.5, 14), (3.6, 3.4, 4.4, 4.4, 2.8))
    q = (a / wide) ** 2.6 + (np.abs(X) / deep) ** 2.5
    m.fill((q < 1) & (Z < 14), BK2)
    scale = (q < 1.16) & (Z < 4.0)
    m.fill(scale, BK)
    m.fill(scale & ((np.floor(np.where(np.abs(X) > 3, Y, X) / 1.2) + np.floor(Z / 1.0)) % 2 == 0), GO2)
    plate = (q < 1.22) & (Z >= 3.6 + (X > 0) * np.clip(1.6 - a * 0.5, 0, 9)) & (Z < 13.6)
    m.fill(plate, BK)
    for s in (-1, 1):                                                              # the muscles of it
        pec = ((Y - 2.7 * s) / 2.7) ** 2 + ((Z - 10.0) / 2.2) ** 2
        m.fill((pec < 1) & (X > 2) & (q < 1.42), BK)
        m.fill((np.abs(pec - 1.0) < 0.16) & (Z < 10) & (X > 2) & (q < 1.45), ED)
        for z in (5.4, 7.0):
            m.fill((rr((Y - 1.3 * s, Z - z), (1.0, 0.6), 0.4) < 0) & (X > 2) & (q < 1.36), ED)
        m.bar((4.4, 6.0 * s, 13.2), (5.3, 2.0 * s, 9.6), 0.5, GO, 0.4)              # a gold V down to the core
    m.fill((np.hypot(Y, Z - 9.2) < 1.9) & (X > 3.4) & (X < 6.0), GO)
    m.fill((np.hypot(Y, Z - 9.2) < 1.15) & (X > 4.4) & (X < 6.4), C1)
    m.fill((np.hypot(Y, Z - 9.2) < 0.5) & (X > 4.4) & (X < 6.6), C2)
    m.fill((q < 1.32) & (np.abs(Z - 13.2) < 0.5) & (a > 2.4), GO)
    m.fill((q < 1.30) & (np.abs(Z - 4.2) < 0.45) & (X < 2), GO)
    r = np.hypot(X + 0.2, Y * 0.9)
    m.fill((r < 5.6) & (r > 2.6) & (Z > 12.6) & (Z < 16.2 - 0.45 * X - 0.2 * a), WI)      # the cloak, bunched round his neck
    m.fill((r < 5.6) & (r > 2.6) & (Z > 12.6) & (Z < 16.2 - 0.45 * X - 0.2 * a) & (np.floor((Y + X) / 1.3) % 3 == 0), WI2)
    for s in (-1, 1):
        m.dot(3.6, 4.2 * s, 13.6, GO, 1.2)
        m.dot(4.5, 4.2 * s, 13.6, C3, 0.6)
    return rub(m, (BK,), ED, 3, 0.66)


def hips():
    """The kilt: straps with a gold end, two deep, and the belt."""
    m = Model(17, 20, 13)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 8.4), (3.2, 4.6, 2.8), 1.6) < 0, BK2)
    ang = np.arctan2(Y * 0.8, X)
    k = np.floor((ang + np.pi) / (2 * np.pi) * 22).astype(int)
    for lay, (z0, g, mats) in enumerate(((1.4, 1.02, (WI, WI2)), (3.8, 1.10, (BK, ED)))):
        flare = 1 + np.clip(9.4 - Z, 0, 9) * 0.042
        q = ((np.abs(X) / (3.9 * flare * g)) ** 2.6 + (np.abs(Y) / (5.4 * flare * g)) ** 2.6)
        sk = (q < 1) & (q > 0.62) & (Z < 9.6) & (Z > z0 + (k % 2) * 0.7)
        m.fill(sk, mats[0])
        m.fill(sk & (k % 2 == 1), mats[1])
        m.fill(sk & (Z < z0 + 1.2 + (k % 2) * 0.7), GO)
    m.fill(rr((X, Y, Z - 10.0), (4.2, 5.5, 0.9), 0.9) < 0, BK)
    m.fill((rr((X, Y, Z - 10.0), (4.4, 5.7, 0.9), 0.9) < 0) & (np.abs(Z - 10.0) < 0.4), GO)
    m.fill((np.hypot(Y, Z - 10.0) < 1.6) & (X > 3.4) & (X < 5.2), GO)
    m.fill((np.hypot(Y, Z - 10.0) < 0.8) & (X > 4.4) & (X < 5.6), C3)
    m.soft = False
    return m


def head():
    """The closed helm and its crest, set across from ear to ear."""
    m = Model(18, 28, 23)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    q = (np.abs(X + 0.2) / 4.3) ** 2.5 + (a / 3.9) ** 2.5 + (np.abs(Z - 5.6) / 5.0) ** 2.5
    m.fill(q < 1, BK)
    m.fill((q < 1.2) & (X < -0.6) & (Z < 3.2), BK)                                  # its neck, kicked out behind
    m.fill((q < 1.26) & (X < -0.6) & (Z < 1.0), GO)
    cheek = (X > 0.6) & (X < 5.6 - a * 0.42) & (a < 4.0) & (Z < 6.4) & (Z > -0.6 + np.clip(4.4 - X, 0, 9) * 0.55 + a * 0.12)
    m.fill(cheek, BK)
    m.fill(cheek & (Z < 0.6 + np.clip(4.4 - X, 0, 9) * 0.55 + a * 0.12), GO)
    eye = (X > 1.6) & (a > 0.8) & (a < 3.3) & (Z < 6.3 + a * 0.12) & (Z > 4.6 + np.abs(a - 1.8) * 0.4)
    rim = (X > 1.4) & (q < 1.5) & (a > 0.5) & (a < 3.9) & (Z < 7.1 + a * 0.12) & (Z > 3.9 + np.abs(a - 1.8) * 0.4) & (X < 5.8 - a * 0.4)
    m.fill(rim, GO)
    slot = (X > 1.6) & (a < 0.7) & (Z < 4.2)
    m.fill(eye | slot, 0)
    m.fill((X > 0.2) & (X < 3.0) & (a < 3.2) & (Z > 1) & (Z < 7), BK2)
    m.fill((X > 2.4) & (X < 3.3) & (a > 1.0) & (a < 2.7) & (np.abs(Z - 5.4) < 0.45), C2)
    m.bar((4.6, 0, 7.4), (5.5, 0, 3.6), 0.65, GO, 0.5)                              # the nose guard
    for s in (-1, 1):
        m.bar((4.4, 0.8 * s, 7.4), (2.4, 4.4 * s, 9.2), 0.55, GO, 0.3)
        m.fill((np.hypot(X + 0.4, Z - 4.8) < 1.4) & (Y * s > 3.3) & (Y * s < 4.5), GO)
    an = np.arctan2(Z - 5.0, Y)
    r = np.hypot(Y, Z - 5.0)
    fan = (an > 0.20) & (an < np.pi - 0.20) & (np.abs(X + 0.8) < 1.1)
    n = np.floor(an * 13).astype(int)
    hair = fan & (r > 6.4) & (r < 12.6 - (n % 3 == 0) * 0.9 - 1.6 * np.abs(np.cos(an)) ** 3)
    m.fill(hair, HA)
    m.fill(hair & (n % 2 == 0), HA2)
    m.fill(hair & (r > 8.0) & (r < 9.2), WI)
    m.fill((an > 0.1) & (an < np.pi - 0.1) & (np.abs(X + 0.8) < 1.5) & (r > 5.0) & (r < 6.8) & (Z > 5.6), GO)
    return rub(m, (BK,), ED, 5, 0.72)


def pad():
    m = Model(15, 14, 15)
    X, Y, Z = m._grid()
    for i in range(3):
        q = (X / (4.9 - 0.25 * i)) ** 2 + ((Y - 0.2 - 0.9 * i) / 3.7) ** 2
        top = 8.8 - i * 2.1 - 0.13 * (Y - 0.9 * i + 0.6) ** 2 - 0.05 * X ** 2
        lap = (q < 1) & (np.abs(Z - top) < 1.0) & (Y > -4 + i * 1.8)
        m.fill(lap, BK if i != 1 else ED)
        m.fill(lap & (q > 0.78), GO)
    m.fill((np.hypot(X, Y - 0.6) < 1.2) & (Z > 8.4) & (Z < 10.0), GO)
    m.dot(0, 0.6, 9.8, C3, 0.7)
    return rub(m, (BK,), ED, 8, 0.7)


def arm():
    m, x, Y, z, q = limb(7.2, 8, [(0, 2.0, 2.0), (0.5, 2.3, 2.3), (1, 1.7, 1.7)], "dk_skin", BK2)
    m.fill((q < 1.12) & (x < 2.6), WI2)
    m.fill((q < 1.3) & (np.abs(x - 5.4) < 0.6), GO)
    return m


def fore():
    m, x, Y, z, q = limb(8.2, 10, [(0, 1.7, 1.7), (0.4, 2.4, 2.4), (1, 1.6, 1.6)], BK, BK2)
    m.fill((q < 1.25) & (x > 1.2) & (x < 7.4), BK)
    for u in (1.4, 7.0):
        m.fill((q < 1.42) & (np.abs(x - u) < 0.5), GO)
    m.fill((q < 1.42) & (z > 0) & (np.abs(Y) < 0.45) & (x > 1) & (x < 7), GO2)
    return m


def fist():
    m = Model(7, 7, 7)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3.2), (1.9, 1.8, 2.0), 0.8) < 0, BK2)
    m.fill((rr((X, Y, Z - 3.2), (2.2, 2.1, 2.2), 0.8) < 0) & (Z > 4.0), BK)
    m.fill((rr((X, Y, Z - 3.2), (2.3, 2.2, 2.3), 0.8) < 0) & (np.abs(Z - 4.2) < 0.3), GO)
    return m


def thigh():
    m, x, Y, z, q = limb(8.4, 10, [(0, 2.6, 2.6), (0.3, 3.0, 3.1), (1, 1.8, 1.8)], "dk_skin", BK2)
    m.fill((q < 1.1) & (x < 5.0), BK2)
    m.fill((q < 1.2) & (np.abs(x - 5.0) < 0.5), GO2)
    return m


def shin():
    """A greave, with its knee."""
    m, x, Y, z, q = limb(8.4, 11, [(0, 1.8, 1.9), (0.3, 2.2, 2.5), (1, 1.4, 1.5)], BK2, BK2)
    m.fill((q < 1.32) & (z > -0.8) & (x > 0.2), BK)
    m.fill((q < 1.5) & (z > 0) & (np.abs(Y) < 0.5) & (x > 1.4), GO)
    m.fill((q < 1.45) & (z > -0.8) & (np.abs(x - 7.4) < 0.45), GO)
    m.fill((x > -1.8) & (x < 1.6) & (np.hypot(x, Y) < 2.2) & (z > 0.6) & (z < 3.4), GO)
    m.fill((x > -1.2) & (x < 1.0) & (np.hypot(x, Y) < 1.2) & (z > 2) & (z < 3.8), BK)
    for u in (3.0, 5.6):
        m.fill((q < 1.2) & (z < -0.8) & (np.abs(x - u) < 0.4), WD3)
    return m


def foot():
    m = Model(15, 9, 5)
    X, Y, Z = m._grid()
    w = np.interp(X, (-4, 0, 3, 6), (1.8, 2.2, 2.5, 1.4))
    on = (np.abs(Y) < w) & (X > -3.6) & (X < 5.8)
    m.fill(on & (Z < 0.9), WD2)
    m.fill(on & (Z >= 0.9) & (Z < 3.2 - np.clip(X, 0, 9) * 0.26), BK2)
    m.fill(on & (Z >= 0.9) & (Z < 3.4 - np.clip(X, 0, 9) * 0.26) & (np.floor(X / 1.1) % 2 == 0), WD3)
    m.fill((np.abs(Y) < 1.0) & (X > 0) & (X < 5) & (Z < 3.8 - np.clip(X, 0, 9) * 0.3) & (Z > 1.5), BK)
    return m


def cape(i):
    """The cloak in three lengths, with a gold sun at its middle and a torn end."""
    w0, w1 = ((12.0, 15.0), (15.0, 17.0), (17.0, 17.5))[i]
    m = cloth(8.0, w0, w1, WI, WI2, None, 0.0 if i < 2 else 3.6, 11 + i, 1.4)
    X, Y, Z = m._grid()
    x = X + 4.0
    on = m.g > 0
    m.fill(on & (m.g == V.M[WI]) & (np.floor(Y / 1.5 + 0.4 * np.sin(x)) % 3 == 0), WI3 if i < 2 else WI)
    half = np.interp(x, (0, 8), (w0 / 2, w1 / 2))
    m.fill(on & (np.abs(Y) > half - 0.7), GO2)
    if i == 1:
        r = np.hypot(x - 3.4, Y)
        m.fill(on & (np.abs(r - 3.0) < 0.6), GO)
        m.fill(on & (r < 1.0), GO)
    if i == 2:
        m.fill(on & (noise3(m.g.shape, 3, 5) > 0.75) & (x > 3), 0)
        m.fill(on & (x > 6) & (m.g > 0), WI2)
    return m


def spear(light=False):
    """Along x, the hand at 0: the point is 30 out, the butt 24 behind."""
    m = Model(66, 11, 7)
    X, Y, Z = m._grid()
    x, z = X + 2.0, Z - 3.0
    r = np.hypot(Y, z)
    a = np.abs(Y)
    if not light:
        m.fill((x > -22) & (x < 21) & (r < 0.95), WD)
        m.fill((x > -22) & (x < 21) & (r < 0.95) & (np.floor(x / 5) % 2 == 0) & (z > 0), WD3)
        m.fill((np.abs(x) < 4) & (r < 1.3), WI2)
        m.fill((np.abs(np.abs(x) - 4.4) < 0.6) & (r < 1.7), GO)
        m.fill((x > 17.5) & (x < 21.5) & (r < np.interp(x, (17.5, 19.5, 21.5), (1.2, 2.0, 1.4))), GO)
        m.fill((x < -19) & (x > -27) & (r < np.interp(x, (-27, -21, -19), (0.3, 1.7, 1.2))), GO)
    else:
        m.fill((x > -20) & (x < 21) & (r < np.interp(x, (-20, 0, 21), (0.3, 0.9, 1.0))), C1)
        m.fill((x > -10) & (x < 21) & (r < 0.5), C2)
    w = np.interp(x, (20, 23.5, 26, 34), (0.8, 3.3, 3.0, 0.1))
    leaf = (x > 20) & (x < 34) & (a < np.maximum(w, 0.35)) & (np.abs(z) < 1.1 - a * 0.22)
    m.fill(leaf, C1)
    m.fill(leaf & (a > w - 0.8), C3)
    m.fill((x > 20) & (x < 33) & (a < 0.45) & (np.abs(z) < 1.3), C2)
    m.soft = False
    return m


def shield():
    """Flat in y and z, its face to +x: a black bowl, a gold rim, a sun."""
    m = Model(9, 28, 28)
    X, Y, Z = m._grid()
    z = Z - 14.0
    r, an = np.hypot(Y, z), np.arctan2(z, Y)
    c = 2.6 * (1 - (r / 12.6) ** 2) + 0.2
    f = np.abs(np.mod(an * 12 / (2 * np.pi), 1) - 0.5) * 2
    on = (r < 12.6) & (np.abs(X - c) < 1.1)
    face = on & (X > c - 0.3)
    m.fill(on, BK2)
    m.fill(face, BK)
    m.fill(face & (r > 2.8) & (r < 3.8 + 5.0 * f ** 3) & (f > 0.45), GO)
    m.fill(face & (np.abs(r - 9.4) < 0.4), C3)
    m.fill((r < 13.2) & (r > 11.0) & (np.abs(X - c) < 1.5), GO)
    m.fill((r < 12.8) & (r > 11.4) & (np.abs(X - c) < 1.7) & (np.floor(an * 11) % 4 == 0), BK)
    m.fill((r < 2.6) & (X > c - 0.4) & (X < c + 1.8), C1)
    m.fill((r < 1.3) & (X > c - 0.4) & (X < c + 2.2), C2)
    m.fill((np.abs(Y) < 1.0) & (np.abs(z) < 5) & (X < c - 0.8) & (X > c - 2.4), WD3)
    dent = noise3(m.g.shape, 4, 9) > 0.80                                          # it has seen use
    m.fill(face & dent & (r > 4), ED)
    return m


# --------------------------------------------------------------- the chariot


def car():
    """Open behind, its rail to his waist, the front one curve. +x is ahead."""
    m = Model(46, 40, 34)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    m.fill((X > -15) & (X < 14) & (a < 13.4) & (Z > 9.0) & (Z < 12.0) & (np.hypot(np.clip(X, 0, 99), Y) < 14.6), WD)
    m.fill((X > -15) & (X < 14) & (a < 13.4) & (Z > 11.4) & (Z < 12.0) & (np.floor(Y / 2.2) % 2 == 0) & (np.hypot(np.clip(X, 0, 99), Y) < 14.6), WD3)
    fr = np.hypot(np.clip(X - 0.6, 0, 99), Y * 0.97)
    top = 28.6 - np.clip(1.0 - X, 0, 99) * 0.86 + 1.2 * np.exp(-(Y / 5) ** 2) * (X > 6)
    side = (X < 0.8) & (X > -14) & (np.abs(a - 13.4) < 1.1)
    wall = (((fr > 12.4) & (fr < 14.6) & (X >= 0.6)) | side) & (Z > 9.4) & (Z < top)
    m.fill(wall, BK)
    m.fill(wall & (fr < 13.2) & (X > 0.6), WI2)                                    # lined with red hide
    out = wall & ((fr > 13.4) & (X > 0.6) | (a > 13.4) & (X <= 0.8))
    m.fill(out & (Z > 11.8) & (Z < top - 2.6) & (np.abs(Z - 12.6) < 0.5), GO2)
    for s in (-1, 1):                                                              # a running wave of gold on each side
        w = 18.4 + 1.6 * np.sin(X * 0.9)
        m.fill(out & (Y * s > 0) & (X < 6) & (np.abs(Z - np.minimum(w, top - 4)) < 0.6), GO)
    m.fill((((fr > 12.0) & (fr < 15.2) & (X >= 0.6)) | ((X < 0.8) & (X > -14) & (np.abs(a - 13.4) < 1.6))) & (np.abs(Z - top) < 0.9), GO)
    em = np.hypot(Y, Z - 19.6)
    m.fill((em < 5.2) & (em > 3.8) & (X > 11) & (X < 15.8), GO)
    m.fill((em < 2.4) & (X > 11) & (X < 15.6), C1)
    for k in range(8):
        t = k * np.pi / 4
        m.bar((15.0, 2.6 * np.cos(t), 19.6 + 2.6 * np.sin(t)), (15.0, 4.2 * np.cos(t), 19.6 + 4.2 * np.sin(t)), 0.5, GO)
    m.fill((np.hypot(X + 2.6, Z - 11.0) < 1.3) & (a < 19.6), ED)                    # the axle
    m.box(-14, -1.4, 7.0, 15, 1.4, 9.4, WD2)
    m.fill(rr((X + 2.6, Y, Z - 8.4), (3.6, 11.0, 1.2), 0.8) < 0, WD2)
    for s in (-1, 1):                                                              # a quiver of spears at his side
        m.bar((-8, 11.0 * s, 12), (-10.5, 11.6 * s, 31), 0.7, WD3)
        m.bar((-6, 11.0 * s, 12), (-7.6, 11.6 * s, 30), 0.7, WD3)
        m.dot(-10.8, 11.7 * s, 32.4, C3, 1.1)
        m.dot(-7.8, 11.7 * s, 31.4, C3, 1.1)
        m.box(-11.0, 10.2 * s - 0.9, 12, -5.0, 10.2 * s + 2.2, 19, WI2)
    return rub(m, (BK,), ED, 4, 0.7)


def wheel():
    """In x and z about its hub, 12.8 to the tread; y outward is +."""
    m = Model(29, 10, 29)
    X, Y, Z = m._grid()
    z = Z - 14.0
    r, an = np.hypot(X, z), np.arctan2(z, X)
    m.fill((r < 12.9) & (r > 9.8) & (np.abs(Y) < 2.1), TY)
    m.fill((r < 12.9) & (r > 11.8) & (np.abs(Y) < 2.1) & (np.floor(an * 14) % 2 == 0), TY2)
    m.fill((r < 10.6) & (r > 9.0) & (np.abs(Y) < 2.5), GO)
    m.fill((r < 9.4) & (np.abs(Y) < 1.2) & (np.abs(np.sin(an * 3)) * r < 1.25), GO)
    m.fill((r < 9.4) & (np.abs(Y) < 1.4) & (np.abs(np.sin(an * 3)) * r < 0.45), BK)
    m.fill((r < 3.8) & (np.abs(Y) < 3.0), GO)
    m.fill((r < 2.6) & (Y > 1.0) & (Y < 4.0), C3)
    m.fill((r < 1.4) & (Y > 1.0) & (Y < 4.6), C1)
    m.soft = False
    return m


def pole():
    """From under the car to the yoke, along x from 0 to 52."""
    m = Model(66, 38, 10)
    X, Y, Z = m._grid()
    x = X + 27.0
    m.bar((-27, 0, 3), (23, 0, 6.4), 1.25, WD)
    m.bar((22, -13, 6.4), (22, 13, 6.4), 1.2, WD3)
    for s in (-1, 1):
        m.fill((np.abs(x - 49) < 1.6) & (np.abs(np.hypot(Y - 11 * s, Z - 4.6) - 3.6) < 0.8) & (Z > 3.4), GO)
        m.dot(22, 13.4 * s, 6.4, GO, 1.7)
    m.fill((np.abs(x - 4) < 1.4) & (np.hypot(Y, Z - 3.6) < 1.9), GO)
    m.dot(24, 0, 6.6, GO, 1.8)
    m.soft = False
    return m


def ram(pose):
    """A woolback bred dark, in a blanket of scale with gold ribs."""
    m = fauna.woolback(pose)
    X, Y, Z = m._grid()
    for a, b in (("wood_warm2", TY2), ("fabric_oat2", ED), ("bark", TY)):
        m.fill(m.g == V.M[a], b)
    s = m.g > 0
    p = np.pad(s, 1)
    out = s.copy()
    for ax in range(3):
        for q in (1, -1):
            out |= np.roll(p, q, ax)[1:-1, 1:-1, 1:-1]
    sk = out & ~s & (X > -11) & (X < 5) & (Z > 9.5)
    m.fill(sk, BK)
    m.fill(sk & (np.floor(X * 2) % 7 < 2), GO)
    m.fill(sk & (Z < 11.0), WI)
    m.fill(out & ~s & (np.abs(X - 7.0) < 0.8) & (Z > 6), GO)
    m.fill(out & ~s & (np.abs(X - 5.8) < 0.5) & (Z > 6), WI)
    m.soft = False
    return m


def stake(m, x, y, h, lean=0.0):
    """One of his army's spears, butt down."""
    m.bar((x, y, 0), (x + lean, y, h - 7), 0.8, WD)
    m.bar((x + lean, y, h - 7.5), (x + lean * 1.2, y, h - 6), 1.2, GO)
    m.bar((x + lean * 1.2, y, h - 6), (x + lean * 1.4, y, h), 1.5, ED, r2=0.3)


def fence(k):
    """Spears in a row along x, two tiles, and the rope from one to the next."""
    m = Model(34, 8, 32)
    hs = ((23, 26, 24), (26, 22, 25))[k]
    xs = (-11, 0, 11)
    for x, h, l in zip(xs, hs, ((0.6, -0.8, 0.4), (-0.5, 0.9, -0.7))[k]):
        stake(m, x, 0, h, l)
        m.block(x - 2, -2, 0, x + 2, 2, 1.5, "rock3", 0.3)
    for z in (8, 14):
        for i in range(32):
            u = ((i + 0.5) / 32 * 3) % 1
            m.dot(-16 + i + 0.5, 0.8, z - 2.2 * np.sin(np.pi * u), WD3, 0.5)
    if k:
        m.block(-6.5, -1.2, 6, -4.5, 1.2, 14.5, WI, 0.2)
        m.block(-7, -1.4, 13.5, -4, 1.4, 14.5, GO, 0.2)
    return m


def gate():
    """What shuts a way: spears crossed in it, a tile wide, along x."""
    m = Model(18, 8, 32)
    for s in (-1, 1):
        m.bar((-7 * s, s, 0), (6 * s, s, 24), 0.9, WD)
        m.bar((6 * s, s, 24), (7.8 * s, s, 28), 1.5, ED, r2=0.3)
    m.bar((-8.5, 0, 9), (8.5, 0, 9), 0.7, GO2)
    m.dot(0, 0, 12.5, GO, 1.8)
    return m


def rein():
    m = Model(20, 4, 4)
    m.block(-9, -0.8, 0.8, 9, 0.8, 2.2, WD3, 0.2)
    for x in (-6, 0, 6):
        m.block(x - 0.6, -1.1, 0.5, x + 0.6, 1.1, 2.5, GO, 0.1)
    return m


def boulders(m, seed, rocks):
    """Broken crags leaning on each other: flat faces, each its own grey, dark where two meet. rocks: x, y, radius, height."""
    r = np.random.default_rng(seed)
    X, Y, Z = m._grid()
    best = np.full(m.g.shape, 9.0)
    for x, y, w, h in rocks:
        far, face = np.zeros(m.g.shape), np.zeros(m.g.shape, int)
        for i in range(11):
            a = r.uniform(0, 6.28)
            up = 1.0 if i == 0 else r.uniform(0.05, 0.75)
            d = np.array([np.cos(a), np.sin(a), 0]) * np.sqrt(1 - up * up)
            q = ((X - x) * d[0] + (Y - y) * d[1]) / (w * r.uniform(0.75, 1.0)) + Z * up / (h * (0.92 if i == 0 else r.uniform(0.8, 1.15)))
            if i == 0:
                q = q + (X - x) * r.uniform(-0.02, 0.02)
            on = q > far
            far[on], face[on] = np.broadcast_to(q, far.shape)[on], i
        tone = np.array([V.M[n] for n in ("rock4", "rock1", "rock1", "rock4", "rock2")])[r.integers(0, 5, 11)]
        tone[0] = V.M["rock4"]
        on = (far < 1) & (Z > 0)
        near = on & (far < best)
        m.g[near] = tone[face][near]
        m.g[on & (np.abs(far - best) < 0.05)] = V.M["rock3"]
        best = np.minimum(best, np.where(on, far, 9.0))


def heap(k):
    """Rocks on the cliff top, high enough to stand behind."""
    m = Model(48, 34, 28)
    m.soft = False
    boulders(m, 44 + k, (((-9, 1, 12, 21), (9, 2, 11, 16), (2, -7, 9, 11), (17, -6, 5, 6), (-18, -7, 5, 7)), ((8, 2, 12, 23), (-9, 1, 12, 15), (-3, -8, 8, 10), (18, -7, 5, 8), (-17, 6, 6, 9)))[k])
    return m


def broken(w, d):
    """What is left of them once he has been through."""
    m = Model(w, d, 9)
    m.soft = False
    r = np.random.default_rng(61)
    boulders(m, 62, [(r.uniform(-0.38, 0.38) * w, r.uniform(-0.34, 0.34) * d, r.uniform(2, 4.5), r.uniform(2, 6)) for _i in range(14)])
    return m


PARTS = {
    "fence_0": lambda: fence(0), "fence_1": lambda: fence(1), "gate": gate, "rein": rein, "heap_0": lambda: heap(0), "heap_1": lambda: heap(1),
    "heap_x": lambda: broken(44, 28),
    "torso": torso, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
    "cape_0": lambda: cape(0), "cape_1": lambda: cape(1), "cape_2": lambda: cape(2), "spear": spear, "bolt": lambda: spear(True), "shield": shield,
    "car": car, "wheel": wheel, "pole": pole, "ram": lambda: ram(""), "ram_0": lambda: ram("_w0"), "ram_1": lambda: ram("_w1"), "ram_2": lambda: ram("_w2"), "ram_3": lambda: ram("_w3"),
}

if __name__ == "__main__":
    main(PARTS, "vx_dk_", "doukas")
