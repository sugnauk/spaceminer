"""Dax Hollow, in loose parts (boss_kit.py), and the hold he robs.

White plates over a black undersuit, one tall fin, one bar of light for a face,
and the Arc-9: two rails as long as he is, with a blade slung under them. The
capacitor on his back opens like a beetle when it has to breathe.

    torso_0..1    his chest; 1: the reactor in it uncovered
    pack, fin     the capacitor and one of its two covers (the other mirrored)
    hips, head, pad, arm, fore, fist, thigh, shin, foot, gun_0..1 (1: hot)
    crate_0..2    cargo tall enough to hide behind; crate_x: shot to pieces
    toll          the thing he drops and makes you pay for
    breaker_0..1  a wall cabinet, whole and burst; gate

    python3 art/voxel/pipeline/boss_dax.py [part ...]
"""
from boss_kit import Model, limb, main, noise3, np, rr, rub

W, G, D, K, C, C2 = "dx_white", "dx_grey", "dx_dark", "dx_black", "dx_cyan", "dx_cyan2"


def torso(k):
    m = Model(15, 18, 15)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 2.5, 7, 11, 13), (3.7, 3.6, 5.6, 6.5, 3.6))
    deep = np.interp(Z, (0, 2.5, 7, 11, 13), (2.8, 2.7, 3.9, 3.7, 2.2))
    q = (np.abs(Y) / wide) ** 2.6 + (np.abs(X) / deep) ** 2.4
    on = (q < 1) & (Z < 13)
    m.fill(on, K)
    m.fill(on & (np.floor(Z * 1.0) % 2 == 0) & (Z < 5.5), D)
    # two breastplates that sweep up from the breastbone, open between
    a = np.abs(Y)
    chest = (q < 1.42) & (X > -0.5) & (Z > 5.0 + a * 0.42) & (Z < 12.4 - a * 0.16) & (a > 0.9)
    m.fill(chest, W)
    m.fill(chest & (Z < 6.1 + a * 0.42), G)
    m.fill(chest & (np.abs(a - 3.9) < 0.35) & (Z > 8.5), C2)
    back = (q < 1.35) & (X <= -0.5) & (Z > 6.0) & (Z < 12.2)
    m.fill(back, W)
    m.fill(back & (np.abs(Z - 9) < 0.4), G)
    side = (q < 1.28) & (a > 2.0) & (Z > 1.6) & (Z < 4.8 + a * 0.2) & (np.abs(X) < 2.2)
    m.fill(side, G)
    core = np.hypot(Y, Z - 7.4)
    if k:
        m.fill((core < 3.1) & (X > 1.6) & (X < 5.6) & (q < 1.7), K)
        m.fill((core < 2.5) & (X > 2.0) & (X < 5.6) & (q < 1.7), C)
        for t in range(6):
            m.dot(4.4, 2.9 * np.cos(t * 1.047), 7.4 + 2.9 * np.sin(t * 1.047), G, 0.6)
    else:
        m.fill((a < 0.7) & (X > 2.0) & (Z > 4.6) & (Z < 11.0) & (q < 1.15), C)
        m.fill((core < 1.3) & (X > 2.0) & (X < 5.0), G)
        m.fill((core < 0.8) & (X > 2.6) & (X < 5.2), C)
    r = np.hypot(X, Y)
    m.fill((r < 3.2) & (r > 2.0) & (Z > 11.6) & (Z < 14) & ((X < 1.5) | (Z < 12.6)), W)
    return rub(m, (G, D), W, 3, 0.7)


def pack():
    m = Model(8, 12, 13)
    X, Y, Z = m._grid()
    m.fill(rr((X - 1.0, Y, Z - 6.0), (1.8, 4.0, 5.2), 1.2) < 0, D)
    for y in (-2.0, 0.0, 2.0):                                                   # three cells, bright
        m.bar((-0.9, y, 2.2), (-0.9, y, 9.8), 1.15, C)
        for z in (2.2, 5.0, 7.6, 9.8):
            m.fill((np.hypot(X + 0.9, Y - y) < 1.4) & (np.abs(Z - z) < 0.4), K)
    m.fill((np.abs(Y) < 4.2) & (np.abs(X) < 1.6) & ((np.abs(Z - 0.9) < 0.6) | (np.abs(Z - 11.0) < 0.6)), G)
    return m


def coil():
    """One of the two coils that take the heat out of his pack: they stand up out of it."""
    m = Model(9, 9, 17)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 1.5) & (Z < 13.4), K)
    for z in (1.6, 4.0, 6.4, 8.8, 11.2):                                         # windings, with air between
        m.fill((r < 3.0) & (np.abs(Z - z) < 0.8), G)
        m.fill((r < 3.0) & (r > 2.0) & (np.abs(Z - z) < 0.35), D)
    m.fill((r < 2.4) & (Z > 12.6) & (Z < 14.6), W)
    m.fill((r < 1.2) & (Z > 14.2) & (Z < 15.6), D)
    m.soft = False
    return m


def coil_x():
    """... and what is left of one."""
    m = Model(9, 9, 10)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 1.5) & (Z < 4.6 + 0.8 * X), K)
    m.fill((r < 3.0) & (np.abs(Z - 1.6) < 0.8), "soot")
    m.fill((r < 3.0) & (np.abs(Z - 4.0) < 0.8) & (X > -0.6), "soot")
    m.bar((0, 0, 3), (2.4, 1.0, 7.6), 0.6, G)
    m.dot(2.4, 1.0, 7.8, C, 0.6)
    m.soft = False
    return m


def fin():
    """The left cover, hinged at y = 4: shut it lies over y 0..4 of the cells."""
    m = Model(8, 7, 19)
    X, Y, Z = m._grid()
    m.fill((np.abs(X + 0.05 * (Y + 3) ** 2 - 0.4) < 0.75) & (Y > -2.6) & (Y < 2.0) & (Z > 0.6) & (Z < 11.6 + (Y + 2.6) * 1.1), W)
    m.fill((m.g > 0) & ((np.abs(Z - 3.4) < 0.35) | (np.abs(Z - 8.4) < 0.35)), G)
    m.fill((m.g > 0) & (np.abs(Y - 1.2) < 0.4) & (Z > 4.2) & (Z < 14), C2)
    m.fill((m.g > 0) & (Z > 10.4 + (Y + 2.6) * 1.1), D)
    return m


def hips():
    m = Model(11, 14, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.0), (2.8, 4.3, 2.4), 1.4) < 0, K)
    m.fill((rr((X, Y, Z - 6.4), (3.3, 4.8, 0.9), 0.8) < 0), G)
    m.box(2.6, -1.2, 5.2, 3.8, 1.2, 7.4, W)
    m.fill((np.abs(Y) < 0.6) & (X > 3.2) & (X < 4.2) & (np.abs(Z - 6.3) < 0.6), C)
    for s in (-1, 1):
        on = (np.abs(X) < 2.6 - 0.2 * Z * 0.3) & (Y * s > 4.0) & (Y * s < 5.4) & (Z > 1.4) & (Z < 6.6)
        m.fill(on, W)
        m.fill(on & (Z < 2.2), D)
        m.box(1.8, 1.8 * s - 1.3, 1.6, 3.2, 1.8 * s + 1.3, 5.2, W)
    return m


def head():
    m = Model(19, 11, 20)
    X, Y, Z = m._grid()
    q = (np.abs(X - 0.2) / 4.0) ** 2.3 + (np.abs(Y) / 3.4) ** 2.3 + (np.abs(Z - 4.4) / 4.7) ** 2.3
    m.fill(q < 1, W)
    m.fill((q < 1) & (Z < 2.6) & (X > -1), D)
    jaw = (q < 1.15) & (Z < 3.0) & (X > 0.6) & (np.abs(Y) > 0.7 + (3.0 - Z) * 0.2)
    m.fill(jaw, W)
    visor = (q < 1.06) & (np.abs(Z - 4.5 - 0.06 * X) < 1.25) & (X > -0.6)
    m.fill(visor, K)
    m.fill(visor & (np.abs(Z - 4.6 - 0.06 * X) < 0.5) & (X > 0.6), C)
    m.fill((q < 1.16) & (np.abs(Z - 6.2 - 0.06 * X) < 0.4) & (X > -0.5), G)
    # the fin: from the brow, over, and out behind him
    top = np.interp(X, (-9, -6, -1, 2.8, 3.8), (13.4, 14.6, 12.4, 9.0, 6.4))
    low = np.interp(X, (-9, -4, 0, 4), (12.8, 7.0, 7.0, 6.0))
    f = (np.abs(Y) < 0.75) & (Z > low) & (Z < top) & (X > -9) & (X < 3.8)
    m.fill(f, W)
    m.fill(f & (Z > top - 0.9), C)
    m.fill(f & (np.abs(Z - low - 1.6) < 0.35) & (X < 0), D)
    for s in (-1, 1):
        m.bar((-0.6, 3.2 * s, 4.6), (-0.6, 4.2 * s, 4.6), 1.5, G)
        m.bar((-0.6, 4.0 * s, 4.6), (-0.6, 4.5 * s, 4.6), 0.8, C2)
        m.bar((-1.0, 4.0 * s, 5.0), (-4.6, 3.9 * s, 8.2), 0.55, G, 0.25)
    return m


def pad():
    m = Model(13, 10, 11)
    X, Y, Z = m._grid()
    roof = 8.2 - 0.62 * np.clip(Y, 0, 9) - 0.10 * X ** 2 * 0.6
    on = (Z < roof) & (Z > roof - 2.4) & (Y > -3.0) & (Y < 4.4) & (np.abs(X) < 4.8 - 0.25 * np.clip(Y, 0, 9))
    m.fill(on, W)
    m.fill(on & (Z < roof - 1.6), K)
    m.fill(on & (np.abs(Y - 2.6) < 0.4), D)
    m.fill(on & (Y > 3.5), C)
    low = (np.abs(X) < 3.4) & (Y > 2.4) & (Y < 4.0) & (Z > 1.6) & (Z < roof - 2.0)
    m.fill(low, G)
    m.fill(on & (np.abs(np.abs(X) - 3.3) < 0.35) & (Y < 2), G)
    return m


def arm():
    m, x, Y, z, q = limb(6.6, 8, [(0, 1.9, 1.9), (0.5, 2.1, 2.1), (1, 1.7, 1.7)], K, D)
    m.fill((q < 1.3) & (x > 1.6) & (x < 5.2) & (z > 0.2), W)
    m.fill((q < 1.35) & (np.abs(x - 3.4) < 0.35) & (z > 0.2), C2)
    return m


def fore():
    m, x, Y, z, q = limb(7.6, 9, [(0, 1.8, 1.8), (0.4, 2.2, 2.2), (1, 1.6, 1.6)], K, G)
    m.fill((q < 1.35) & (z > -0.4) & (x > 1.0) & (x < 7.2), W)
    m.fill((q < 1.4) & (z > -0.4) & (np.abs(x - 6.2) < 0.35), D)
    m.fill((np.abs(Y) < 0.5) & (z > 1.6) & (z < 3.4 - 0.3 * x * 0.6) & (x > 0.8) & (x < 5.4), C2)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.9, 1.8, 1.9), 0.8) < 0, K)
    m.fill((rr((X, Y, Z - 3), (2.2, 2.1, 2.2), 0.8) < 0) & (Z > 3.8), G)
    return m


def thigh():
    m, x, Y, z, q = limb(7.2, 9, [(0, 2.3, 2.3), (0.35, 2.7, 2.8), (1, 1.9, 1.9)], K, D)
    m.fill((q < 1.3) & (z > 0.4) & (x > 0.8) & (x < 5.8), W)
    m.fill((q < 1.36) & (z > 0.4) & (np.abs(x - 4.8) < 0.35), C2)
    m.fill((q < 1.2) & (np.abs(Y) > 1.6) & (x > 1.4) & (x < 5.0) & (z < 0.4), G)
    return m


def shin():
    m, x, Y, z, q = limb(7.2, 10, [(0, 1.9, 1.9), (0.35, 2.3, 2.5), (1, 1.5, 1.6)], K, D)
    m.fill((q < 1.35) & (z > 0) & (x > 0.6), W)
    m.fill((q < 1.4) & (z > 0) & (np.abs(Y) < 0.45) & (x > 1.6), D)
    for s in (-1, 1):                                                            # jets in his calves
        m.bar((-2.0, 1.5 * s, 2.2), (2.2, 1.7 * s, 2.0), 1.0, G)
        m.bar((1.8, 1.7 * s, 2.0), (2.6, 1.7 * s, 2.0), 0.7, C)
    m.dot(-3.6, 0, 7.4, W, 1.4)
    return m


def foot():
    m = Model(12, 7, 4)
    X, Y, Z = m._grid()
    h = np.interp(X, (-3.4, 0, 4.8), (3.4, 3.0, 1.2))
    on = (rr((X - 1.0, Y), (4.4, 1.9), 1.0) < 0) & (Z < h)
    m.fill(on, W)
    m.fill(on & (Z < 0.8), K)
    m.fill(on & (np.abs(X - 1.6) < 0.4), D)
    m.fill(on & (X < -2.6) & (Z > 0.8) & (Z < 2.2), C)
    return m


def gun(hot):
    """The Arc-9. Grip at 0, muzzle at +x, a blade under it."""
    m = Model(48, 8, 13)
    X, Y, Z = m._grid()
    c = 7.0
    m.box(-1.0, -0.9, 1.4, 1.0, 0.9, 5.6, K)
    m.fill(rr((X + 0.5, Y, Z - c), (6.0, 1.8, 2.3), 0.9) < 0, W)
    m.fill((rr((X + 0.5, Y, Z - c), (6.2, 2.0, 0.8), 0.6) < 0), D)
    m.fill((np.abs(Y) < 1.2) & (X > -13) & (X < -5) & (Z > c - 2.6 + (X + 13) * 0.15) & (Z < c + 1.2), W)
    m.fill((np.abs(Y) < 1.3) & (X > -13.2) & (X < -12.0) & (Z > c - 3.0) & (Z < c + 1.4), K)
    m.fill((X > 5) & (X < 20.5) & (np.abs(Y) < 0.6) & (np.abs(Z - c) < 0.6), C)
    for s in (-1, 1):                                                            # the rails
        m.fill((X > 4) & (X < 22) & (np.abs(Y) < 1.15) & (np.abs(Z - c - 1.55 * s) < 0.75) & ((X < 21) | (np.abs(Y) < 0.6)), W if s > 0 else G)
    for x in (7.5, 11.5, 15.5, 19.0):
        m.fill((np.abs(X - x) < 0.65) & (rr((Y, Z - c), (1.7, 2.7), 0.6) < 0), C if hot and x > 9 else D)
    if hot:
        m.fill((X > 9) & (X < 22) & (np.abs(Y) < 1.0) & (np.abs(Z - c) < 0.9), C)
    m.fill((X > -3) & (X < 4) & (np.abs(Y) < 0.9) & (np.abs(Z - c - 3.0) < 0.7), K)
    m.fill((X > 3.4) & (X < 4.2) & (np.abs(Y) < 0.6) & (np.abs(Z - c - 3.0) < 0.4), C)
    x = X - 8.0                                                                  # the blade
    low = c - 3.0 - np.interp(x, (0, 3, 12, 16), (0.4, 2.4, 2.2, 0.0))
    b = (x > 0) & (x < 16) & (Z > low) & (Z < c - 2.6) & (np.abs(Y) < 0.55)
    m.fill(b, G)
    m.fill(b & (Z < low + 0.9), C)
    m.soft = False
    return m


# ---------------------------------------------------------------- the hold


def crate(k):
    """Freight, stacked and strapped. All three stand on the same ground."""
    m = Model(33, 20, 26)
    X, Y, Z = m._grid()
    h = (20.0, 24.0, 18.0)[k]
    main_, trim = (("dx_grey", "dx_dark"), ("dx_dark", "dx_grey"), ("dx_grey", "dx_dark"))[k]
    q = rr((X, Y), (15.0, 8.4), 0.6)
    m.fill((q < 0) & (Z < h), main_)
    m.fill((q < 0) & (q > -1.0) & (np.abs(X) < 13.6) & (np.floor(X / 1.6) % 2 == 0) & (Z > 2) & (Z < h - 1.6), trim)
    for z in (0.9, h - 0.8, h * 0.5):
        m.fill((rr((X, Y), (15.5, 8.9), 0.6) < 0) & (np.abs(Z - z) < 0.9), "dx_black")
    for sx in (-1, 1):
        m.fill((np.abs(X - 14.6 * sx) < 1.0) & (np.abs(np.abs(Y) - 8.0) < 1.0) & (Z < h), "dx_black")
    if k == 1:                                                                   # two of them, a seam between
        m.fill((np.abs(Z - 12.4) < 0.5) & (q < 0.6), "soot")
    face = (Y > 8.0) & (Y < 9.0)
    m.fill(face & (np.abs(X + 6) < 4.0) & (np.abs(Z - h * 0.3) < 1.8) & (m.g > 0), "dx_white")
    m.fill(face & (np.abs(X + 6) < 3.2) & (np.abs(Z - h * 0.3) < 0.4) & (m.g > 0), "dx_black")
    m.fill(face & (np.abs(X - 8) < 1.2) & (np.abs(Z - h * 0.74) < 0.6) & (m.g > 0), ("lamp_amber", "lamp_red", "lamp_amber")[k])
    m.fill((q < 0) & (Z > h - 0.6) & (np.abs(np.abs(X) - 7) < 1.0), "dx_black")
    n = noise3(m.g.shape, 5, 60 + k)
    m.fill((m.g == 0) & False, "soot")
    m.fill(np.isin(m.g, [m_id("dx_grey"), m_id("dx_dark")]) & (n > 0.76), "dx_black")
    return m


def m_id(n):
    from finer import V
    return V.M[n]


def crate_x():
    m = Model(40, 26, 14)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 70)
    q = rr((X, Y), (15.0, 8.4), 0.6)
    wall = (q < 0) & (q > -1.4) & (Z < 3 + 9 * n + 0.2 * X)
    m.fill((q < 0) & (Z < 1.4), "dx_black")
    m.fill(wall, "dx_grey")
    m.fill(wall & (np.floor(X / 1.6) % 2 == 0), "dx_dark")
    m.fill(wall & (Z > 1.6 + 9 * n + 0.2 * X), C2)
    r = np.random.default_rng(6)
    for _ in range(20):
        x, y, k = r.uniform(-17, 17), r.uniform(-11, 11), 0.8 + r.random() * 1.6
        m.fill(rr((X - x, Y - y, Z - k * 0.7), (k * 1.4, k, k * 0.7), 0.2) < 0, ("dx_grey", "dx_dark", "dx_black", "gk_wood")[r.integers(4)])
    return m


def toll():
    m = Model(12, 12, 7)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    a = np.arctan2(Y, X)
    m.fill((r < 5.2 - Z * 0.5) & (Z < 2.6), D)
    m.fill((r < 5.6) & (r > 3.6) & (Z < 1.6) & (np.cos(a * 3) > 0.4), W)
    m.fill((r < 3.4) & (r > 2.2) & (Z > 1.8) & (Z < 3.0), C)
    m.fill((r < 1.6) & (Z < 5.0), G)
    m.fill((r < 1.1) & (Z > 4.4) & (Z < 6.0), C)
    return m


def breaker(burst):
    m = Model(22, 7, 26)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y + 0.6, Z - 13), (9.6, 2.2, 12.4), 0.8) < 0, D)
    m.fill((np.abs(X) < 8.0) & (Y > 0.8) & (Y < 2.0) & (np.abs(Z - 13) < 10.6), G)
    for x in (-5.0, 0.0, 5.0):
        for z in (7.0, 13.0, 19.0):
            m.fill((np.abs(X - x) < 1.7) & (np.abs(Z - z) < 2.2) & (Y > 1.2) & (Y < 2.2), K)
            m.fill((np.abs(X - x) < 0.7) & (np.abs(Z - z - 0.8) < 0.8) & (Y > 1.8) & (Y < 3.0), "dx_white" if not burst else "soot")
    m.fill((np.abs(X) < 6.0) & (np.abs(Z - 23.6) < 0.6) & (Y > 1.2) & (Y < 2.4), "lamp_green" if not burst else "lamp_red")
    if burst:
        n = noise3(m.g.shape, 4, 71)
        hole = np.hypot(X - 1, (Z - 12) * 0.8) < 5.4 + 3 * (n - 0.5)
        m.fill(hole & (Y > 0.2), 0)
        m.fill(hole & (Y > -0.6) & (Y < 0.2), C)
        m.fill(hole & (Y > -0.6) & (Y < 0.2) & (n > 0.5), "soot")
        for x, z in ((-2, 14), (2, 10), (4, 15)):
            m.bar((x, -0.4, z), (x + 1.0, 2.8, z - 2.2), 0.45, "gk_wood")
    return m


def gate():
    m = Model(17, 8, 28)
    X, Y, Z = m._grid()
    m.fill(np.abs(Y) < 2.2, D)
    m.fill((np.abs(Y) < 2.8) & (np.floor(Z / 4.5) % 2 == 0), G)
    m.fill((np.abs(Y) < 3.0) & (np.abs(Z - 9.0) < 0.6), C)
    m.fill((np.abs(Y) < 3.0) & (np.abs(Z - 20.0) < 0.6), C)
    m.fill((np.abs(Y) < 3.1) & (Z < 1.6), K)
    return m


PARTS = {"pack": pack, "coil": coil, "coil_x": coil_x, "fin": fin, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin,
         "foot": foot, "crate_x": crate_x, "toll": toll, "gate": gate}
for _k in range(2):
    PARTS["torso_%d" % _k] = lambda k=_k: torso(k)
    PARTS["gun_%d" % _k] = lambda k=_k: gun(k)
    PARTS["breaker_%d" % _k] = lambda k=_k: breaker(k)
for _k in range(3):
    PARTS["crate_%d" % _k] = lambda k=_k: crate(k)

if __name__ == "__main__":
    main(PARTS, "vx_dax_")
