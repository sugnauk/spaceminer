"""The Crownless King, in loose parts (boss_kit.py), and the hall that kneels.

Black iron on something much bigger than a man, split by fire. Six horns in a
ring where a crown would sit, and nothing in the middle of it. A sword made
from a ship's keel plate in his right hand; his left is the Voidcaster, grown
into the arm, and it pulls.

    torso_0..1    his chest; 1: burst open
    hips, head, pad, arm, fore, fist, maw, thigh, shin, foot
    cape, cape_end
    sword_0..1    1: the edge alight
    horn          one of six, when they leave him
    throne, pillar_0..1, pillar_x, brazier_0..1, runner, husk_0..2, gate

    python3 art/voxel/pipeline/boss_king.py [part ...]
"""
from boss_kit import Model, arc, cloth, limb, main, noise3, np, rr, rub, speck

IR, IR2, ED, EM, EM2, HO, CA, VO = "ck_iron", "ck_iron2", "ck_edge", "ck_ember", "ck_ember2", "ck_horn", "ck_cape", "ck_void"


def cracks(m, mats, seed, w=0.030):
    """Fire in the seams."""
    from finer import V
    n = noise3(m.g.shape, 7, seed) + 0.35 * noise3(m.g.shape, 2.6, seed + 1)
    on = np.isin(m.g, [V.M[k] for k in mats])
    m.fill(on & (np.abs(n - 0.68) < w), EM2)
    m.fill(on & (np.abs(n - 0.68) < w * 0.4), EM)
    return m


def torso(k):
    m = Model(20, 24, 21)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 3, 9, 14, 17), (4.6, 4.6, 7.4, 8.8, 4.6))
    deep = np.interp(Z, (0, 3, 9, 14, 17), (3.6, 3.6, 5.2, 5.2, 3.2))
    a = np.abs(Y)
    q = (a / wide) ** 2.6 + (np.abs(X) / deep) ** 2.6
    on = (q < 1) & (Z < 17)
    m.fill(on, IR2)
    for i in range(4):                                                            # lames over the belly, each a fang
        z = 1.0 + i * 1.8
        lap = (q < 1.24) & (Z > z + a * 0.16) & (Z < z + 2.0 + a * 0.16)
        m.fill(lap, IR if i % 2 else IR2)
        m.fill(lap & (Z < z + 0.5 + a * 0.16), ED)
    chest = (q < 1.32) & (Z > 7.6 + a * 0.30) & (Z < 16.6 - a * 0.10)
    m.fill(chest, IR)
    m.fill(chest & (Z < 8.5 + a * 0.30), ED)
    m.fill(chest & (np.abs(a - 4.6) < 0.45) & (X > 0), IR2)
    core = np.hypot(Y, (Z - 11.6) * 0.86)
    if k:
        hole = (core < 3.6 + 1.0 * np.sin(np.arctan2(Z - 11.6, Y) * 5)) & (X > 1.4)
        m.fill(hole & (q < 1.6), 0)
        m.fill((core < 4.4) & (X > 0.6) & (X < 1.8), EM)
        m.fill((core < 2.2) & (X > 0.6) & (X < 2.6), "molten")
        for t in range(7):
            c, s = np.cos(t * 0.9), np.sin(t * 0.9)
            m.bar((4.6, 4.2 * c, 11.6 + 4.6 * s), (6.4, 5.6 * c, 11.6 + 6.0 * s), 0.8, IR2, 0.2)
    else:
        for s in (-1, 1):                                                         # a keyhole of fire, barred
            m.fill((np.abs(Y * s - 1.5 - 0.12 * (Z - 11)) < 0.45) & (X > 2) & (q < 1.36) & (Z > 9) & (Z < 14.6), EM)
        m.fill((a < 0.7) & (X > 2) & (q < 1.5) & (Z > 7) & (Z < 16), ED)
    for s in (-1, 1):                                                             # a gorget like a jaw
        for i, t in enumerate((0.35, 0.95, 1.6, 2.3)):
            x, y = 3.4 * np.cos(t), 4.0 * np.sin(t) * s
            m.bar((x, y, 15.6), (x * 1.35, y * 1.3, 18.6 + (i % 2)), 1.0, IR, 0.25)
    cracks(m, (IR, IR2), 11 + k, 0.026 + 0.03 * k)
    return rub(m, (IR,), ED, 3, 0.66)


def hips():
    m = Model(14, 18, 10)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 6.2), (3.6, 5.2, 2.8), 1.4) < 0, IR2)
    m.fill(rr((X, Y, Z - 8.0), (4.2, 6.0, 0.9), 0.8) < 0, IR)
    m.ellipsoid((4.2, 0, 7.6), (1.8, 2.0, 1.9), HO)                                      # a skull for a buckle
    for y in (-0.8, 0.8):
        m.dot(5.6, y, 7.9, EM, 0.55)
    for y in (-5.0, -2.6, 2.6, 5.0):
        on = (np.abs(Y - y) < 1.3) & (np.abs(X - 2.8) < 1.0) & (Z < 7) & (Z > 0.4 + np.abs(Y - y) * 0.9)
        m.fill(on, IR)
        m.fill(on & (Z < 1.4 + np.abs(Y - y) * 0.9), ED)
    return rub(m, (IR,), ED, 4, 0.66)


def _horn(m, s, root, pts, r):
    arc(m, [root] + pts, r, 0.25, HO)
    m.bar(pts[-2], pts[-1], 0.6, EM, 0.15)


def head():
    m = Model(26, 28, 27)
    X, Y, Z = m._grid()
    q = (np.abs(X) / 4.1) ** 2.4 + (np.abs(Y) / 3.7) ** 2.4 + (np.abs(Z - 4.8) / 4.8) ** 2.4
    m.fill(q < 1, IR)
    m.fill((q < 1.04) & (X > 1.0) & (np.abs(Y) < 3.0) & (Z < 7.4), IR2)
    for y in (-2.1, -0.7, 0.7, 2.1):                                                 # a grille of teeth
        m.fill((np.abs(Y - y) < 0.45) & (X > 2.6) & (q < 1.22) & (Z > 0.2) & (Z < 3.9), ED)
    m.fill((q < 1.0) & (q > 0.7) & (X > 2.4) & (Z < 3.6) & (Z > 0.6) & (m.g != 0) & (np.floor(Y / 0.7 + 20) % 2 == 0) & (np.abs(Y) < 2.6), EM2)
    for s in (-1, 1):
        eye = (np.abs(Z - 5.4 - 0.42 * (np.abs(Y) - 1.5)) < 0.62) & (np.abs(Y * s - 1.7) < 1.15) & (X > 2.0) & (q < 1.25)
        m.fill(eye, EM)
        m.bar((4.6, 0.4 * s, 6.2), (3.2, 3.6 * s, 7.6), 0.8, IR)
    m.fill((np.abs(Y) < 0.6) & (X > 2) & (q < 1.35) & (Z > 3) & (Z < 9), ED)
    m.fill((q < 1.22) & (np.abs(Z - 8.0) < 0.7), IR2)                                   # the band a crown would have
    # six horns: two up in front, two wide and forward, two swept back
    for s in (-1, 1):
        _horn(m, s, (2.4, 1.6 * s, 8.4), [(3.8, 2.4 * s, 12.6), (3.0, 3.2 * s, 17.4), (1.4, 3.0 * s, 21.4)], 1.15)
        _horn(m, s, (0.2, 3.2 * s, 7.8), [(1.0, 7.0 * s, 9.6), (3.8, 9.8 * s, 13.6), (5.0, 9.6 * s, 18.4)], 1.35)
        _horn(m, s, (-2.4, 2.4 * s, 8.4), [(-5.4, 4.0 * s, 11.6), (-8.0, 5.8 * s, 15.8), (-8.4, 6.8 * s, 20.2)], 1.2)
    n = noise3(m.g.shape, 3, 9)
    m.fill((m.g == mid(HO)) & (np.floor(Z * 0.7 + np.abs(Y) * 0.4) % 3 == 0) & (n > 0.4), IR2)
    return rub(m, (IR,), ED, 5, 0.66)


def mid(n):
    from finer import V
    return V.M[n]


def horn():
    """Loose, point at +x."""
    m = Model(30, 8, 10)
    arc(m, [(-12, 0, 2.6), (-6, 0, 5.4), (2, 0, 6.0), (13.4, 0, 4.0)], 1.9, 0.25, HO)
    m.bar((3, 0, 5.9), (13.4, 0, 4.0), 1.2, EM, 0.2)
    X, Y, Z = m._grid()
    m.fill((m.g == mid(HO)) & (np.floor(X * 0.7) % 3 == 0), IR2)
    m.bar((-13, 0, 2.2), (-11, 0, 3.0), 2.0, EM2)
    m.soft = False
    return m


def pad():
    """A pauldron like a wolf trap: three plates and three horns."""
    m = Model(17, 15, 19)
    X, Y, Z = m._grid()
    for i in range(3):
        z = 7.6 - i * 2.3
        out = 0.2 + 1.0 * i
        q = (X / (5.4 - 0.2 * i)) ** 2 + ((Y - out) / 4.0) ** 2
        lap = (q < 1) & (np.abs(Z - z + 0.10 * (Y - out + 1) ** 2) < 1.2) & (Y > -4 + i * 2)
        m.fill(lap, IR if i % 2 == 0 else IR2)
        m.fill(lap & (q > 0.76), ED)
    for x, h in ((-3.0, 7.0), (0.2, 9.0), (3.2, 6.4)):
        arc(m, [(x, 0.8, 8.4), (x * 1.1, 2.8, 8.6 + h * 0.5), (x * 1.0, 2.6, 8.6 + h)], 1.1, 0.2, HO)
        m.dot(x * 1.0, 2.6, 8.4 + h, EM, 0.6)
    cracks(m, (IR, IR2), 21, 0.024)
    return m


def arm():
    m, x, Y, z, q = limb(9.0, 10, [(0, 2.8, 2.8), (0.5, 3.1, 3.1), (1, 2.3, 2.3)], IR2, IR2)
    m.fill((q < 1.2) & (x > 3.0) & (x < 7.4), IR)
    m.fill((q < 1.3) & (np.abs(x - 7.2) < 0.45), ED)
    return cracks(m, (IR, IR2), 31, 0.03)


def fore():
    m, x, Y, z, q = limb(9.8, 11, [(0, 2.4, 2.4), (0.4, 3.2, 3.2), (1, 2.4, 2.4)], IR, IR2)
    for a in (1.2, 4.6, 8.4):
        m.fill((q < 1.2) & (np.abs(x - a) < 0.55), ED)
    for a in (2.4, 5.6):
        m.bar((a - 4.9, 0, 8.0), (a - 6.6, 0, 10.4), 1.0, IR2, 0.2)
    return cracks(m, (IR,), 33, 0.03)


def fist():
    m = Model(8, 8, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3.4), (2.6, 2.4, 2.6), 0.9) < 0, IR2)
    m.fill((rr((X, Y, Z - 3.4), (2.9, 2.8, 2.9), 0.9) < 0) & (Z > 4.4), IR)
    for y in (-1.8, 0, 1.8):
        m.dot(2.0, y, 6.2, ED, 0.8)
    return m


def maw(lit):
    """The Voidcaster where his left hand was. Wrist at 0, mouth at +x."""
    m = Model(24, 14, 14)
    X, Y, Z = m._grid()
    c = 6.4
    r = np.hypot(Y, Z - c)
    m.fill((r < np.interp(X, (-3, 0, 5), (2.4, 3.2, 3.8))) & (X > -3) & (X < 5), IR2)
    m.fill((np.abs(r - 3.6) < 0.6) & (np.abs(X - 0.4) < 0.7), ED)
    for i in range(5):                                                            # fingers of horn round a hole
        t = i * 2 * np.pi / 5 + 0.3
        s, k = np.sin(t), np.cos(t)
        arc(m, [(3.6, 3.4 * k, c + 3.4 * s), (7.4, 5.0 * k, c + 5.0 * s), (11.0, 2.6 * k, c + 2.6 * s)], 1.2, 0.3, HO)
    m.ellipsoid((6.4, 0, c), (2.6, 2.6, 2.6), VO if lit else "umbra_black")
    m.fill((((X - 6.4) ** 2 + Y ** 2 + (Z - c) ** 2) < 2.2), "umbra_black" if lit else VO)
    return m


def thigh():
    m, x, Y, z, q = limb(9.4, 11, [(0, 3.0, 3.0), (0.4, 3.4, 3.5), (1, 2.4, 2.4)], IR2, IR2)
    m.fill((q < 1.2) & (z > 0) & (x > 1.4) & (x < 7.6), IR)
    m.fill((q < 1.3) & (z > 0) & (np.abs(x - 7.4) < 0.5), ED)
    return cracks(m, (IR, IR2), 41, 0.026)


def shin():
    m, x, Y, z, q = limb(9.4, 12, [(0, 2.5, 2.5), (0.35, 2.8, 3.1), (1, 2.2, 2.2)], IR, IR2)
    m.fill((q < 1.25) & (z > 0) & (np.abs(Y) < 0.6), ED)
    m.fill((q < 1.2) & (np.abs(x - 8.0) < 0.6), ED)
    m.bar((-4.0, 0, 8.6), (-5.6, 0, 11.6), 1.4, HO, 0.2)
    return cracks(m, (IR,), 43, 0.028)


def foot():
    m = Model(17, 10, 5)
    X, Y, Z = m._grid()
    h = np.interp(X, (-4.6, 0, 5), (4.2, 3.8, 1.8))
    on = (rr((X - 0.4, Y), (5.0, 2.8), 1.2) < 0) & (Z < h)
    m.fill(on, IR)
    m.fill(on & (Z < 0.8), IR2)
    m.fill(on & (np.abs(X - 1.6) < 0.45), ED)
    for y in (-2.0, 0, 2.0):
        m.bar((4.6, y, 1.4), (7.6, y * 1.2, 0.4), 0.9, HO, 0.25)
    return m


def cape(end=False):
    m = cloth(8.0, 8.6 if not end else 9.4, 9.4 if not end else 8.4, CA, IR2, None, 0.0 if not end else 5.4, 8, 1.6)
    speck(m, CA, IR2, 9, 0.64, 5)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 2.2, 8)
    if end:
        m.fill((m.g > 0) & (X > 1.6) & (n > 0.62), EM2)
        m.fill((m.g > 0) & (X > 2.6) & (n > 0.72), EM)
    return m


def sword(hot):
    """Two hands long in the grip, and a slab of hull for a blade. Grip at 0."""
    m = Model(74, 12, 13)
    X, Y, Z = m._grid()
    c = 6.0
    m.bar((-7.0, 0, c), (4.0, 0, c), 0.95, IR2)
    for x in (-5.4, -3.0, -0.6, 1.8):
        m.bar((x, 0, c), (x + 0.8, 0, c), 1.2, CA)
    m.ellipsoid((-7.8, 0, c), (1.7, 1.7, 1.7), ED)
    for s in (-1, 1):
        arc(m, [(4.2, 0, c), (5.0, 0, c + 3.0 * s), (7.6, 0, c + 5.4 * s)], 1.3, 0.35, HO)
    x = X - 5.0
    half = np.interp(x, (0, 2, 5, 22, 28, 31), (1.6, 2.4, 3.4, 3.7, 2.6, 0.2))
    n = noise3(m.g.shape, 3, 50)
    bite_ = 0.9 * (n > 0.66)
    b = (x > 0) & (x < 31) & (np.abs(Z - c) < half - bite_) & (np.abs(Y) < 1.0 - 0.7 * np.abs(Z - c) / 3.7)
    m.fill(b, IR)
    m.fill(b & (np.abs(Z - c) > half - bite_ - 0.9), EM if hot else ED)
    m.fill(b & (np.abs(Z - c) < 0.6) & (x < 25), EM2 if not hot else EM)
    if hot:
        m.fill(b & (n > 0.56) & (n < 0.62), EM2)
    m.soft = False
    return m


# ------------------------------------------------------------------ his hall


def throne():
    m = Model(44, 28, 58)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 7, 60)
    a = np.abs(X)
    for i, (w, d) in enumerate(((20, 13), (16.4, 11))):
        m.fill((a < w) & (np.abs(Y) < d) & (Z < 2.4 * (i + 1)) & (Z >= 2.4 * i), IR2 if i else IR)
        m.fill((a < w) & (Y > d - 0.9) & (np.abs(Z - 2.4 * (i + 1) + 0.4) < 0.4), ED)
    m.fill((a < 9) & (Y > -7) & (Y < 6) & (Z > 4) & (Z < 9), IR)
    m.fill((a < 8) & (Y > -5) & (Y < 6.4) & (Z > 8.4) & (Z < 10), CA)
    back = (a < 9.6 - np.clip(Z - 40, 0, 20) * 0.45) & (Y > -10) & (Y < -6) & (Z > 4) & (Z < 52)
    m.fill(back, IR2)
    m.fill(back & (a > 7.6 - np.clip(Z - 40, 0, 20) * 0.45), IR)
    m.fill((a < 5.4) & (Y > -6.4) & (Y < -5.4) & (Z > 16) & (Z < 38), CA)
    for s in (-1, 1):
        m.fill((np.abs(X - 9.6 * s) < 1.9) & (Y > -7) & (Y < 6.6) & (Z > 4) & (Z < 16), IR)
        m.ellipsoid((9.6 * s, 6.4, 16.6), (2.4, 2.4, 2.4), HO)
        for y in (-0.9, 0.9):
            m.dot(9.6 * s + y, 8.4, 16.8, EM, 0.65)
        for z, l in ((20, 12), (30, 10), (40, 8)):                                     # swords for a fan behind it
            m.bar((8 * s, -8, z), (s * (9 + l), -8.6, z + l * 1.1), 1.2, ED, 0.4)
            m.dot(8 * s, -7.6, z, IR, 2.0)
    r = np.hypot(X, (Z - 45))
    m.fill((r < 4.4) & (r > 2.8) & (Y > -7) & (Y < -5), EM2)                           # a ring with nothing in it
    m.fill((r < 3.9) & (r > 3.2) & (Y > -7) & (Y < -4.8), EM)
    return cracks(m, (IR, IR2), 61, 0.016)


def pillar(k):
    m = Model(22, 22, 52)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    t = np.arctan2(Y, X)
    m.fill((rr((X, Y), (9.4, 9.4), 1.4) < 0) & (Z < 4), IR2)
    m.fill((rr((X, Y), (9.4, 9.4), 1.4) < 0) & (np.abs(Z - 4) < 0.5), ED)
    flute = 0.7 * np.abs(np.sin(t * 5))
    m.fill((r < 6.6 - flute) & (Z > 3) & (Z < 46), IR)
    for z in (9, 24, 39):
        m.fill((r < 7.3) & (np.abs(Z - z) < 1.0), IR2)
        for i in range(6):
            m.dot(7.2 * np.cos(i * 1.047), 7.2 * np.sin(i * 1.047), z, ED, 0.8)
    m.fill((rr((X, Y), (8.8, 8.8), 1.2) < 0) & (Z > 45) & (Z < 50), IR2)
    m.fill((rr((X, Y), (9.4, 9.4), 1.2) < 0) & (Z > 49) & (Z < 51), IR)
    if k:                                                                        # one with a banner on it
        on = (np.abs(X) < 4.2) & (Y > 6.4) & (Y < 7.6) & (Z > 14 + np.abs(X) * 1.2) & (Z < 38)
        m.fill(on, CA)
        rr_ = np.hypot(X, Z - 29)
        m.fill(on & (np.abs(rr_ - 2.4) < 0.6), EM2)
    return cracks(m, (IR, IR2), 65 + k, 0.014)


def pillar_x():
    m = Model(40, 34, 16)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 70)
    r = np.hypot(X, Y)
    m.fill((rr((X, Y), (9.4, 9.4), 1.4) < 0) & (Z < 4), IR2)
    m.fill((r < 6.4) & (Z < 5 + 10 * n + X * 0.4), IR)
    m.fill((r < 5.0) & (Z > 3 + 10 * n + X * 0.4) & (m.g > 0), EM2)
    g = np.random.default_rng(9)
    for _ in range(20):
        a, d, s = g.uniform(0, 6.28), g.uniform(8, 16), g.uniform(1.0, 3.2)
        x, y = d * np.cos(a) * 1.1, d * np.sin(a) * 0.9
        m.fill(rr((X - x, Y - y, Z - s * 0.7), (s * 1.3, s, s * 0.8), 0.3) < 0, (IR, IR2)[g.integers(2)])
    return cracks(m, (IR, IR2), 71, 0.03)


def brazier(lit):
    m = Model(16, 16, 27)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    for i in range(3):
        t = i * 2.094 + 0.5
        m.bar((6 * np.cos(t), 6 * np.sin(t), 0), (2.2 * np.cos(t), 2.2 * np.sin(t), 14), 0.8, IR)
    bowl = (r < np.interp(Z, (12, 15, 19), (2.4, 5.6, 6.8))) & (Z > 12) & (Z < 19)
    m.fill(bowl, IR2)
    m.fill(bowl & (Z > 18), ED)
    m.fill((r < 5.6) & (Z > 16.6) & (Z < 20), 0)
    n = noise3(m.g.shape, 2.6, 74)
    m.fill((r < 5.6) & (Z > 16) & (Z < 18 + 2 * n), "soot" if not lit else EM2)
    if lit:
        m.fill((r < 5.6 - (Z - 18) * 0.7 + 2 * (n - 0.5)) & (Z > 17) & (Z < 26), EM)
        m.fill((r < 3.0 - (Z - 18) * 0.5) & (Z > 17) & (Z < 23), "molten")
    for i in range(6):
        t = i * 1.047
        m.bar((6.6 * np.cos(t), 6.6 * np.sin(t), 18.4), (7.2 * np.cos(t), 7.2 * np.sin(t), 21), 0.7, IR, 0.2)
    return m


def runner():
    """A length of worn red carpet with a black border."""
    m = Model(46, 40, 2)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 77)
    on = (np.abs(X) < 22) & (Z < 0.9)
    m.fill(on, CA)
    m.fill(on & (np.abs(X) > 18.6), IR2)
    m.fill(on & (np.abs(np.abs(X) - 18.2) < 0.5), EM2)
    m.fill(on & (np.abs(np.hypot(X, Y) - 8) < 0.9), EM2)
    m.fill(on & (n > 0.70), IR2)
    m.fill(on & (n > 0.80), 0)
    m.soft = False
    return m


def husk(k):
    """One of the crew, on its knees to him. Faces +x; 2: gone over sideways."""
    m = Model(26, 18, 25)
    g = "hdeck2"
    if k == 2:
        m.ellipsoid((0, 0, 3), (7.0, 3.6, 3.0), IR2)
        m.ellipsoid((8.4, 1, 2.6), (2.6, 2.4, 2.5), HO)
        m.bar((-6, 1, 2), (-11, 4, 1.4), 1.6, g)
        m.bar((-5, -2, 2), (-9, -6, 1.2), 1.6, g)
        m.bar((4, 3, 2.6), (7, 7, 1), 1.2, IR2)
        m.dot(10.6, 0.2, 3.0, EM2, 0.7)
        return m
    low = (0.0, 5.0)[k]                                                           # 0 upright, 1 brow to the floor
    for s in (-1, 1):
        m.bar((-1, 2.2 * s, 6.4), (5.0, 2.6 * s, 1.8), 1.8, g)
        m.bar((5.0, 2.6 * s, 1.8), (-4.0, 2.6 * s, 1.4), 1.5, g)
    hip, top = (-2, 0, 6), (1.0 + low * 1.1, 0, 15 - low * 1.2)
    m.bar(hip, top, 3.2, IR2, 3.7)
    m.bar(hip, (hip[0], 0, 7.4), 3.4, g)
    for s in (-1, 1):
        sh = (top[0], 3.6 * s, top[2] - 0.6)
        ha = (top[0] + 5.0, 1.2 * s if k == 0 else 4.2 * s, top[2] - 4.0 if k == 0 else 1.0)
        el = ((sh[0] + ha[0]) / 2 - 0.4, 4.8 * s, (sh[2] + ha[2]) / 2 - 1.6)
        m.bar(sh, el, 1.4, IR2)
        m.bar(el, ha, 1.2, g)
        m.dot(*ha, HO, 1.2)
    hd = (top[0] + 2.4 + low * 0.5, 0, top[2] + 3.6 - low * 0.8)
    m.ellipsoid(hd, (2.7, 2.5, 2.8), HO)
    for y in (-1, 1):
        m.dot(hd[0] + 2.2, y, hd[2] - 0.2, EM, 0.6)
    m.bar((hd[0] - 1, 0, hd[2] + 2.2), (hd[0] - 1.6, 0, hd[2] + 4.0), 0.8, IR2, 0.2)
    return speck(m, IR2, g, 5, 0.6)


def gate():
    m = Model(17, 9, 33)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 2.0) & (Z < 27), IR2)
    m.fill((np.abs(Y) < 2.4) & (np.abs(np.abs(X) - 7.2) < 1.0) & (Z < 28), IR)
    for z in (4, 14, 24):
        m.fill((np.abs(Y) < 2.8) & (np.abs(Z - z) < 1.3), IR)
        m.fill((np.abs(Y) < 3.1) & (np.abs(Z - z) < 0.4), ED)
    for x in (-5.4, 0, 5.4):
        m.bar((x, 0, 27), (x, 0, 32.4), 1.2, HO, 0.2)
        m.dot(x, 0, 32, EM, 0.6)
    return cracks(m, (IR2,), 81, 0.03)


PARTS = {"hips": hips, "head": head, "horn": horn, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "cape": cape, "cape_end": lambda: cape(True), "throne": throne, "pillar_x": pillar_x, "runner": runner, "gate": gate}
for _k in range(2):
    PARTS["torso_%d" % _k] = lambda k=_k: torso(k)
    PARTS["maw_%d" % _k] = lambda k=_k: maw(k)
    PARTS["sword_%d" % _k] = lambda k=_k: sword(k)
    PARTS["pillar_%d" % _k] = lambda k=_k: pillar(k)
    PARTS["brazier_%d" % _k] = lambda k=_k: brazier(k)
for _k in range(3):
    PARTS["husk_%d" % _k] = lambda k=_k: husk(k)

if __name__ == "__main__":
    main(PARTS, "vx_king_", "bosses2")
