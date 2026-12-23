"""Orrin Vale, in loose parts (boss_kit.py), and the office he buys people in.

A thin man in a long silk coat with a high collar and a hood, and nothing in the
hood but two violet eyes. A gold-topped cane with a blade down the middle of
it, and Hush Money, a pistol as long as a forearm that nobody hears.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    tail, tail_end, scarf, scarf_end    lengths of coat and scarf
    cane, gun
    safe_0..1, safe_x   strongboxes to stand behind, and burst
    desk, lamp_0..1, rug, notes, coin, bar, gate

    python3 art/voxel/pipeline/boss_vale.py [part ...]
"""
from boss_kit import Model, arc, cloth, limb, main, noise3, np, rr, rub

CO, CO2, VE, SH, AU, VI, VI2, NO = "vl_coat", "vl_coat2", "vl_vest", "vl_shirt", "vl_gold", "vl_violet", "vl_violet2", "vl_note"


def torso():
    m = Model(14, 18, 18)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 3, 8, 11.5, 13.4), (3.5, 3.2, 4.9, 6.0, 3.2))
    deep = np.interp(Z, (0, 3, 8, 11.5, 13.4), (2.7, 2.5, 3.4, 3.3, 2.2))
    a = np.abs(Y)
    q = (a / wide) ** 2.4 + (np.abs(X) / deep) ** 2.4
    on = (q < 1) & (Z < 13.4)
    m.fill(on, VE)
    m.fill(on & (X > 0) & (np.floor(Y * 1.0 + Z * 0.5) % 3 == 0), CO2)                   # a watered silk waistcoat
    v = a - (Z - 7.6) * 0.42                                                      # shirt front, tie, pin
    m.fill((q < 1.12) & (X > 1) & (v < 0) & (Z > 7.6) & (Z < 13), SH)
    m.fill((q < 1.25) & (X > 1.4) & (a < 0.9 - np.abs(Z - 10) * 0.10) & (Z > 7.4) & (Z < 12.8), VI2)
    m.dot(3.4, 0, 9.8, VI, 0.8)
    for z in (2.2, 4.2, 6.2):
        m.dot(np.interp(z, (0, 3, 8), (2.8, 2.6, 3.5)) + 0.1, 0, z, AU, 0.65)
    coat = (q < 1.42) & ((X < 0.4) | (a > 2.0 + np.clip(8 - Z, -3, 9) * 0.10)) & (Z < 13)
    m.fill(coat, CO)
    lapel = coat & (X > 0.6) & (a < 3.6 + np.clip(8 - Z, -3, 9) * 0.10) & (Z > 4.2)
    m.fill(lapel, CO2)
    m.fill(lapel & (a > 3.0 + np.clip(8 - Z, -3, 9) * 0.10), AU)
    m.fill((q < 1.46) & (X < -0.5) & (a < 0.4) & (Z < 12.5), CO2)
    arc(m, [(2.8, 0.4, 4.6), (3.6, 1.6, 3.4), (3.2, 3.0, 4.6)], 0.35, 0.35, AU)                 # watch chain
    r = np.hypot(X + 0.4, Y)                                                       # the collar, high behind him
    top = 13.6 + np.clip(-X * 0.9 + 1.4, 0, 4)
    m.fill((r < 4.6) & (r > 3.4) & (Z > 11.6) & (Z < top) & (X < 2.0), CO)
    m.fill((r < 4.6) & (r > 3.4) & (Z > top - 0.8) & (Z < top) & (X < 2.0), AU)
    m.fill((r < 3.5) & (r > 2.6) & (Z > 11.6) & (Z < top - 0.6) & (X < 2.0), VI2)
    return m


def hips():
    m = Model(11, 13, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.0), (2.6, 3.8, 2.4), 1.4) < 0, CO2)
    m.fill(rr((X, Y, Z - 6.6), (3.0, 4.2, 0.7), 0.7) < 0, VE)
    m.box(2.6, -1.1, 5.8, 3.6, 1.1, 7.4, AU)
    for s in (-1, 1):                                                             # the coat's skirt, cut away
        on = (Y * s > 2.0) & (Y * s < 4.9) & (X < 2.4) & (Z < 6.4) & ((np.abs(Y) > 3.9) | (X < -2.0)) & (X > -3.4)
        m.fill(on, CO)
        m.fill(on & (Z < 0.8), AU)
    return m


def head():
    m = Model(20, 15, 17)
    X, Y, Z = m._grid()
    # a cowl drawn out over the brow, its point fallen back
    q = ((X + 0.6) / 4.7) ** 2 + (Y / 4.4) ** 2 + ((Z - 5.6) / 6.0) ** 2
    brow = ((X - 2.6) / 4.2) ** 2 + (Y / 3.4) ** 2 + ((Z - 8.6) / 2.5) ** 2
    dark = ((Y / 3.0) ** 2 + ((Z - 5.0) / 3.9) ** 2 < 1) & (X > -0.4)
    hood = ((q < 1) | (brow < 1)) & ~((q < 0.62) & (X > -1)) & ~dark
    m.fill(hood, CO)
    m.fill(((X + 0.4) / 3.3) ** 2 + (Y / 3.0) ** 2 + ((Z - 5.0) / 4.2) ** 2 < 1, CO2)       # nothing under it
    m.fill(hood & (X > 1.4) & (((Y / 3.6) ** 2 + ((Z - 5.0) / 4.6) ** 2) < 1.12), AU)
    arc(m, [(-3.0, 0, 9.6), (-6.4, 0, 9.0), (-8.6, 0, 6.6)], 1.9, 0.7, CO)
    m.dot(-8.8, 0, 6.0, AU, 0.8)
    for s in (-1, 1):
        eye = (np.abs(Z - 5.4 - 0.30 * (np.abs(Y) - 1.4)) < 0.55) & (np.abs(Y * s - 1.45) < 0.95) & (X > 1.2) & (X < 3.6)
        m.fill(eye, VI)
    m.fill((np.abs(Y) < 1.5) & (np.abs(Z - 2.6) < 0.35) & (X > 1.6) & (X < 3.0), VI2)    # half a smile
    return m


def scarf(end=False):
    m = cloth(6.0, 3.2, 3.4 if not end else 2.6, VI2, VE, None, 0.0 if not end else 1.4, 7)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (np.floor(X * 0.8) % 4 == 0), VI if end else VE)
    return m


def pad():
    """Silk over a shoulder, a gold cord round it."""
    m = Model(11, 9, 10)
    X, Y, Z = m._grid()
    q = (X / 3.5) ** 2 + ((Y - 0.6) / 3.0) ** 2 + ((Z - 5.0) / 3.2) ** 2
    m.fill((q < 1) & (Z > 2.6), CO)
    m.fill((q < 1.12) & (np.abs(Z - 3.4) < 0.45), AU)
    m.fill((q < 1.15) & (q > 0.8) & (np.abs(X) < 0.5) & (Z > 3.6), VI2)
    for x in (-2.0, 0.0, 2.0):
        m.bar((x, 3.2, 3.2), (x, 3.6, 1.0), 0.4, AU)
    return m


def arm():
    m, x, Y, z, q = limb(7.2, 7, [(0, 1.8, 1.8), (0.5, 1.9, 1.9), (1, 1.5, 1.5)], CO, CO2)
    m.fill((q < 1) & (np.abs(Y) < 0.4) & (z < 0), CO2)
    return m


def fore():
    m, x, Y, z, q = limb(7.6, 9, [(0, 1.5, 1.5), (0.6, 1.9, 1.9), (1, 2.3, 2.3)], CO, CO2)
    m.fill((x > 5.2) & (x < 7.4) & (q < 1.18), CO2)                                    # a turned-back cuff
    m.fill((np.abs(x - 5.4) < 0.4) & (q < 1.25), AU)
    m.fill((x > 7.0) & (x < 8.2) & (np.hypot(Y, z) < 1.7), SH)
    m.dot(2.4, 2.3, 4.5, VI, 0.6)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.6, 1.5, 1.7), 0.7) < 0, CO2)
    m.fill((rr((X, Y, Z - 3), (1.8, 1.7, 1.9), 0.7) < 0) & (np.abs(Z - 4.2) < 0.4), AU)
    return m


def thigh():
    m, x, Y, z, q = limb(8.4, 8, [(0, 2.0, 2.0), (0.4, 2.2, 2.2), (1, 1.5, 1.5)], CO2, CO2)
    m.fill((q < 1) & (np.floor(np.arctan2(Y, z) * 6 / np.pi) % 3 == 0), CO)               # a pinstripe
    return m


def shin():
    m, x, Y, z, q = limb(8.4, 8, [(0, 1.5, 1.5), (0.3, 1.7, 1.8), (1, 1.2, 1.2)], CO2, CO2)
    m.fill((q < 1) & (np.floor(np.arctan2(Y, z) * 6 / np.pi) % 3 == 0), CO)
    m.fill((q < 1.35) & (x > 5.0), SH)                                              # spats
    m.fill((q < 1.4) & (np.abs(x - 5.0) < 0.35), AU)
    return m


def foot():
    m = Model(12, 6, 4)
    X, Y, Z = m._grid()
    h = np.interp(X, (-3, 0, 5.2), (3.0, 2.6, 0.9))
    half = np.interp(X, (-3, 1, 5.2), (1.6, 1.7, 0.6))
    on = (np.abs(Y) < half) & (X > -3) & (X < 5.2) & (Z < h)
    m.fill(on, CO2)
    m.fill(on & (X < 0.6) & (Z > 1.0), SH)
    m.fill(on & (X > 4.2), AU)
    return m


def tail(end=False):
    m = cloth(6.2, 4.8 if not end else 5.0, 5.2 if not end else 3.4, CO, VI2, None, 0.0 if not end else 1.2, 2)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (np.abs(np.abs(Y) - 2.1) < 0.35), AU)
    return m


def cane():
    """Grip at 0, the blade at +x: a gold head, a black stick split by a blade."""
    m = Model(40, 7, 7)
    X, Y, Z = m._grid()
    m.ellipsoid((-5.4, 0, 3.4), (1.9, 1.7, 1.9), AU)
    m.dot(-5.4, 0, 5.2, VI, 0.9)
    m.bar((-4, 0, 3.4), (2.6, 0, 3.4), 0.95, CO2)
    for x in (-3.4, 2.6):
        m.bar((x, 0, 3.4), (x + 0.9, 0, 3.4), 1.35, AU)
    m.bar((3.2, 0, 3.4), (4.2, 0, 3.4), 1.6, AU, 0.9)
    x = X - 3.6
    half = np.interp(x, (0, 2, 11, 15.6), (0.8, 1.25, 0.95, 0.05))
    b = (x > 0) & (x < 15.6) & (np.abs(Z - 3.4) < half) & (np.abs(Y) < 0.5)
    m.fill(b, SH)
    m.fill(b & (np.abs(Z - 3.4) < 0.4), VI)
    m.soft = False
    return m


def gun():
    """Hush Money: gunmetal and gold, a silencer longer than the rest."""
    m = Model(30, 6, 9)
    X, Y, Z = m._grid()
    m.box(-1.1, -0.9, 0.2, 1.0, 0.9, 4.4, AU)
    m.fill(rr((X - 1.6, Y, Z - 5.4), (3.6, 1.2, 1.3), 0.5) < 0, CO2)
    m.fill((np.abs(Y) < 1.35) & (np.abs(Z - 5.4) < 0.4) & (X > -1.4) & (X < 4.6), AU)
    r = np.hypot(Y, Z - 5.4)
    m.fill((r < 1.6) & (X > 4.6) & (X < 14), CO2)
    for x in (5.2, 8.0, 10.8, 13.4):
        m.fill((r < 1.8) & (np.abs(X - x) < 0.5), AU)
    m.fill((r < 1.7) & (np.abs(Y) > 1.0) & (X > 6) & (X < 12.8) & (np.abs(Z - 5.4) < 0.5), VI)
    m.fill((r < 0.8) & (X > 13.4) & (X < 14.4), VI)
    m.soft = False
    return m


# ---------------------------------------------------------------- his office


def safe(k):
    m = Model(26, 20, 27)
    X, Y, Z = m._grid()
    h = (24.0, 20.0)[k]
    q = rr((X, Y, Z - h / 2 - 0.6), (11.4, 7.6, h / 2), 1.0)
    m.fill(q < 0, CO2)
    m.fill((q < 0) & (Y < 5.6) & (np.floor(Z / 6) % 2 == 0), CO)
    m.fill((rr((X, Y), (12.0, 8.2), 0.8) < 0) & (Z < 1.8), AU)
    face = (Y > 6.8) & (Y < 8.4)
    door = rr((X, Z - h / 2 - 0.6), (8.8, h / 2 - 2.4), 1.2)
    m.fill(face & (door < 0), CO)
    m.fill(face & (np.abs(door + 0.5) < 0.5), AU)
    m.fill((np.hypot(X + 1.5, Z - h / 2 - 0.6) < 3.4) & (Y > 7.6) & (Y < 9.2), AU)
    m.fill((np.hypot(X + 1.5, Z - h / 2 - 0.6) < 2.2) & (Y > 8.2) & (Y < 9.6), CO2)
    m.fill((np.hypot(X + 1.5, Z - h / 2 - 0.6) < 0.9) & (Y > 8.2), VI)
    for a in range(3):
        c, s = np.cos(a * 2.094 + 0.5), np.sin(a * 2.094 + 0.5)
        m.bar((5.2, 8.6, h / 2 + 0.6), (5.2 + 2.6 * c, 8.6, h / 2 + 0.6 + 2.6 * s), 0.5, AU)
    for z in (4.6, h - 3.4):
        m.box(8.4, 6.8, z - 1.2, 10.4, 9.0, z + 1.2, AU)
    if k == 0:                                                                    # ledgers on top of it
        m.box(-7, -5, h + 0.4, 0, 1, h + 2.0, VE)
        m.box(-6, -4, h + 2.0, 1, 2, h + 3.2, NO)
    else:
        for x, y, n in ((-5, -2, 4), (-2.4, 0, 6), (0.6, -2.6, 3)):
            m.bar((x, y, h), (x, y, h + n * 0.8), 1.2, AU)
    return m


def safe_x():
    m = Model(38, 28, 15)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 12)
    q = rr((X, Y), (11.4, 7.6), 1.0)
    m.fill((q < 0) & (Z < 1.6), AU)
    m.fill((q < 0) & (q > -1.6) & (Z < 3 + 9 * n - 0.4 * Y), CO2)
    r = np.random.default_rng(5)
    heap = (Z < 5.4 * np.clip(1 - (X / 12) ** 2 - ((Y - 3) / 9) ** 2, 0, 1) + n)
    m.fill(heap & (q < 3), AU)
    m.fill(heap & (q < 3) & (noise3(m.g.shape, 2.2, 13) > 0.55), NO)
    for _ in range(26):
        x, y, a = r.uniform(-17, 17), r.uniform(-11, 13), r.uniform(0, 3.1)
        c, s = np.cos(a), np.sin(a)
        m.fill((np.abs((X - x) * c + (Y - y) * s) < 1.7) & (np.abs((Y - y) * c - (X - x) * s) < 0.9) & (Z < 0.8), NO)
    for _ in range(18):
        m.dot(r.uniform(-16, 16), r.uniform(-10, 12), 0.5, AU, 0.75)
    m.bar((9, 9, 1), (15, 10, 3), 0.8, CO)
    return m


def desk():
    """Black wood and gold, a lamp of its own, two piles he was counting."""
    m = Model(56, 22, 21)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 26) & (np.abs(Y) < 9.0) & (np.abs(Z - 12.4) < 0.9), CO)
    m.fill((np.abs(X) < 26.6) & (np.abs(Y) < 9.6) & (np.abs(Z - 11.6) < 0.5), AU)
    m.fill((np.abs(X) < 21) & (np.abs(Y) < 6.6) & (np.abs(Z - 13.4) < 0.3), VE)
    for s in (-1, 1):
        ped = (np.abs(X - 18.6 * s) < 5.8) & (np.abs(Y) < 8.0) & (Z < 11.4)
        m.fill(ped, CO2)
        for z in (2.6, 6.0, 9.2):
            m.fill((np.abs(X - 18.6 * s) < 4.8) & (Y > 7.6) & (Y < 8.6) & (np.abs(Z - z) < 1.2), CO)
            m.dot(18.6 * s, 8.8, z, AU, 0.7)
    m.fill((np.abs(X) < 13) & (Y > 6.0) & (Y < 7.0) & (Z < 11.4) & (Z > 1), CO)
    m.fill((np.abs(np.abs(X) - 8) + np.abs(Z - 6) < 3.2) & (Y > 6.0) & (Y < 7.6), AU)
    for i, (x, y, h) in enumerate(((-14, 1, 5), (-11.4, -1.4, 7), (-8.8, 1.2, 3), (-12, 3.4, 2))):
        m.bar((x, y, 13.4), (x, y, 13.4 + h), 1.2, AU)
    for x, y, h in ((9, 0, 4), (13, 1, 3), (9.4, 4, 2)):
        m.box(x - 1.8, y - 1.1, 13.4, x + 1.8, y + 1.1, 13.4 + h, NO)
        m.box(x - 0.5, y - 1.3, 13.4, x + 0.5, y + 1.3, 13.6 + h, SH)
    m.bar((20, -2, 13), (20, -2, 19), 0.5, AU)
    m.bar((20, 1.6, 18.6), (20, -4.4, 18.6), 1.2, VI)
    m.box(-3, -2, 13.4, 3, 4, 14.0, SH)
    return m


def lamp(lit):
    m = Model(12, 12, 34)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 3.6 - Z * 0.9) & (Z < 2.4), AU)
    m.bar((0, 0, 0), (0, 0, 27), 0.6, AU)
    m.fill((r < 5.2 - (Z - 24) * 0.36) & (r > 3.0 - (Z - 24) * 0.36) & (Z > 24) & (Z < 32), VE if not lit else VI2)
    m.fill((r < 2.6) & (Z > 25) & (Z < 30), "lamp_white" if lit else "soot")
    m.fill((r < 5.4 - (Z - 24) * 0.36) & (Z > 23.6) & (Z < 24.6) & (r > 3.0), AU)
    return m


def rug():
    m = Model(84, 50, 2)
    X, Y, Z = m._grid()
    a, b = np.abs(X), np.abs(Y)
    on = (a < 41) & (b < 24) & (Z < 1.0)
    m.fill(on, VE)
    edge = np.maximum(a - 41, b - 24)
    m.fill(on & (edge > -3.0), CO2)
    m.fill(on & (np.abs(edge + 3.4) < 0.5), AU)
    d = a / 26.0 + b / 15.0
    m.fill(on & (np.abs(d - 1) < 0.05), AU)
    m.fill(on & (d < 0.95), CO)
    m.fill(on & (np.hypot(X, Y) < 8), VI2)
    m.fill(on & (np.abs(np.hypot(X, Y) - 8) < 0.6), AU)
    m.fill(on & (np.abs(X) < 1.0) & (np.abs(Y) < 6), AU)
    s = np.abs(np.hypot(X, np.abs(Y) - 2.2) - 2.8) < 0.7
    m.fill(on & s & ((X * np.sign(Y) < 0.6)), AU)
    m.fill(on & (a > 41 - 1.2) & (np.floor(Y) % 2 == 0), AU)
    m.soft = False
    return m


def notes():
    """A note in the air."""
    m = Model(5, 4, 2)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 2) & (np.abs(Y) < 1.1) & (np.abs(Z - 1 - 0.2 * np.sin(X * 1.6)) < 0.4), NO)
    m.fill((np.abs(X) < 0.6) & (np.abs(Y) < 0.6) & (m.g > 0), SH)
    m.soft = False
    return m


def coin():
    """The size of a plate, a violet eye in it: it counts, and then it bursts."""
    m = Model(12, 12, 4)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 5.0) & (Z < 1.8), AU)
    m.fill((r < 3.9) & (Z > 1.2), 0)
    m.fill((r < 2.0) & (Z < 2.0), VI)
    m.fill((r < 4.0) & (r > 2.0) & (Z < 1.2) & (np.floor(np.arctan2(Y, X) * 6 / np.pi) % 2 == 0), CO2)
    m.soft = False
    return m


def gate():
    m = Model(17, 7, 29)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 1.6) & (Z < 27), CO2)
    m.fill((np.abs(Y) < 2.0) & (np.abs(np.abs(X) - 7.4) < 0.8) & (Z < 27), AU)
    for z in (1.0, 13.5, 26.4):
        m.fill((np.abs(Y) < 2.4) & (np.abs(Z - z) < 0.9), AU)
    for z in (7.2, 20.0):
        d = np.abs(X) / 5.6 + np.abs(Z - z) / 5.0
        m.fill((np.abs(Y) < 2.1) & (np.abs(d - 1) < 0.16), AU)
        m.fill((np.abs(Y) < 2.1) & (d < 0.45), VI)
    return m


PARTS = {"torso": torso, "hips": hips, "head": head, "scarf": scarf, "scarf_end": lambda: scarf(True), "pad": pad, "arm": arm, "fore": fore, "fist": fist,
         "thigh": thigh, "shin": shin, "foot": foot, "tail": tail, "tail_end": lambda: tail(True), "cane": cane, "gun": gun, "safe_x": safe_x,
         "desk": desk, "rug": rug, "note": notes, "coin": coin, "gate": gate}
for _k in range(2):
    PARTS["safe_%d" % _k] = lambda k=_k: safe(k)
    PARTS["lamp_%d" % _k] = lambda k=_k: lamp(k)

if __name__ == "__main__":
    main(PARTS, "vx_vale_", "bosses2")
