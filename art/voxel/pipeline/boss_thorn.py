"""Thornmother, in loose parts (boss_kit.py), and the briar she hunts from.

Red hide armour sewn with thorn and tooth, a beast's skull for a mask, a mane
of briar down her back. She runs bent low. Claws as long as her forearms on
one hand; Bitterroot, which is still alive, in the other.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    mane, mane_end    lengths of briar and hide
    claws, gun, glob_0..1, spine
    hound_0..3        one of her pack at a run; hound_sit
    briar, briar_x    a knot of thorn to get behind, and cut down
    hedge             a stretch of it that grows in from the walls
    trophy, wall_0..1, gate, tree

    python3 art/voxel/pipeline/boss_thorn.py [part ...]
"""
from boss_kit import Model, V, arc, cloth, limb, main, noise3, np, rr, rub, speck

HI, HI2, BO, TH, LE, AC, EY = "tt_hide", "tt_hide2", "tt_bone", "tt_thorn", "tt_leaf", "tt_acid", "tt_eye"


def stitch(m, mat, seed, a=0.62):
    n = noise3(m.g.shape, 4, seed)
    m.fill((m.g == V.M[mat]) & (n > a), HI2)
    return m


def torso():
    m = Model(17, 18, 17)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 2.6, 7, 10, 12), (3.4, 3.1, 4.6, 5.4, 3.2))
    deep = np.interp(Z, (0, 2.6, 7, 10, 12), (2.7, 2.6, 3.8, 3.6, 2.4))
    a = np.abs(Y)
    q = (a / wide) ** 2.3 + (np.abs(X) / deep) ** 2.3
    m.fill((q < 1) & (Z < 12), HI2)
    vest = (q < 1.34) & (Z > 3.4) & (Z < 11.8) & ((X < 1) | (a > 0.7))
    m.fill(vest, HI)
    stitch(m, HI, 3)
    for i in range(4):                                                            # somebody's ribs, tied on
        z = 4.4 + i * 1.8
        m.fill((q < 1.62) & (X > 0) & (np.abs(Z - z + a * 0.28) < 0.45) & (a < 4.2), BO)
    m.fill((a < 0.6) & (X > 2.4) & (q < 1.8) & (Z > 3.6) & (Z < 11), BO)
    for i in range(6):                                                            # thorns down the spine
        z = 1.6 + i * 2.0
        m.bar((-3.2, 0, z), (-6.0, 0, z + 1.6), 0.8, TH, 0.15)
    for s in (-1, 1):
        for i in range(3):
            m.bar((-1.6 + i * 1.6, 3.6 * s, 11.0), (-2.4 + i * 1.8, 5.2 * s, 13.6), 0.6, TH, 0.15)
    r = np.hypot(X + 0.2, Y)
    m.fill((r < 3.9) & (r > 2.3) & (Z > 10.8) & (Z < 13.2) & (np.floor(np.arctan2(Y, X) * 9 / np.pi + 40) % 2 == 0), LE)
    m.fill((r < 3.6) & (r > 2.4) & (Z > 10.8) & (Z < 12.4), TH)
    return m


def hips():
    m = Model(13, 15, 10)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.8), (2.7, 3.8, 2.4), 1.4) < 0, HI2)
    m.fill(rr((X, Y, Z - 7.4), (3.2, 4.4, 0.7), 0.7) < 0, TH)
    for i in range(9):                                                            # teeth on a belt
        t = -2.8 + i * 0.7
        x, y = 3.2 * np.cos(t), 4.4 * np.sin(t)
        m.bar((x, y, 6.8), (x * 1.15, y * 1.12, 3.8 - (i % 2) * 1.4), 0.7, BO if i % 2 else HI, 0.2)
    m.ellipsoid((3.4, 0, 7.2), (1.4, 1.6, 1.5), BO)
    for y in (-0.6, 0.6):
        m.dot(4.6, y, 7.4, "soot", 0.4)
    return m


def head():
    m = Model(22, 17, 21)
    X, Y, Z = m._grid()
    q = (np.abs(X + 0.8) / 3.7) ** 2.2 + (np.abs(Y) / 3.3) ** 2.2 + (np.abs(Z - 4.6) / 4.4) ** 2.2
    m.fill(q < 1, HI2)
    cowl = (q < 1.22) & ((X < 0.4) | (Z > 7.4))
    m.fill(cowl, HI)
    stitch(m, HI, 6)
    # a long-jawed skull worn low over her face
    w = np.interp(X, (0, 2.2, 5.4, 8), (3.4, 3.2, 1.8, 1.2))
    top = np.interp(X, (0, 2.2, 5.4, 8), (8.0, 7.6, 5.2, 4.2))
    sk = (np.abs(Y) < w) & (X > 0.4) & (X < 8.2) & (Z < top - np.abs(Y) * 0.35) & (Z > 2.4)
    m.fill(sk, BO)
    m.fill(sk & (np.hypot(X - 7.6, Z - 3.6) < 0.8) & (np.abs(Y) < 0.8), "soot")
    for s in (-1, 1):
        m.fill((np.hypot((X - 3.0) * 0.9, Z - 5.4) < 1.35) & (Y * s > 1.4) & (Y * s < 3.8), "soot")
        m.fill((np.hypot((X - 3.2), Z - 5.4) < 0.75) & (Y * s > 1.2) & (Y * s < 3.4), EY)
        m.dot(4.3, 1.9 * s, 5.8, EY, 0.7)
        for x in (3.4, 4.8, 6.2, 7.4):
            yy = float(np.interp(x, (0, 2.2, 5.4, 8), (3.4, 3.2, 1.8, 1.2))) - 0.4
            m.bar((x, yy * s, 2.6), (x + 0.2, yy * s, 0.9 if x != 6.2 else 0.0), 0.5, BO, 0.15)
        for i, (x0, l, h, o) in enumerate(((0.4, 3.6, 9.0, 5.0), (-1.6, 5.4, 6.4, 4.2), (-2.6, 6.6, 3.0, 3.6))):   # thorns for a crown
            arc(m, [(x0, 2.4 * s, 7.4 - i), (x0 - l * 0.4, (2.4 + o * 0.6) * s, 7.4 - i + h * 0.6), (x0 - l, (2.2 + o) * s, 7.4 - i + h)], 1.0, 0.15, TH)
        m.dot(-3.2, 2.4 * s, 9.6, LE, 1.1)
        m.dot(-1.2, 3.6 * s, 8.8, LE, 0.9)
    return m


def pad():
    m = Model(13, 13, 14)
    X, Y, Z = m._grid()
    q = (X / 3.6) ** 2 + ((Y - 0.6) / 3.2) ** 2 + ((Z - 5.4) / 3.0) ** 2
    m.fill((q < 1) & (Z > 3), HI)
    stitch(m, HI, 8)
    m.fill((q < 1.12) & (np.abs(Z - 3.4) < 0.6), TH)
    for x, y, l in ((-2.2, 1.6, 5.0), (0.2, 2.6, 7.0), (2.4, 1.6, 4.4), (-0.6, -0.6, 4.0)):
        arc(m, [(x, y, 6.8), (x - 0.5, y + 1.6, 6.8 + l * 0.6), (x - 1.4, y + 1.8, 6.8 + l)], 0.9, 0.12, TH)
    m.bar((2.6, 1.4, 5.0), (4.4, 2.6, 3.4), 0.7, BO, 0.2)
    return m


def arm():
    m, x, Y, z, q = limb(6.2, 8, [(0, 1.8, 1.8), (0.5, 2.0, 2.0), (1, 1.4, 1.4)], HI2, HI2)
    m.fill((np.abs(np.sin(x * 1.5 + np.arctan2(z, Y))) < 0.4) & (q < 1.25) & (x > 0.8), BO)       # wound in strips
    return m


def fore():
    m, x, Y, z, q = limb(7.0, 8, [(0, 1.5, 1.5), (0.35, 2.1, 2.1), (1, 1.3, 1.3)], HI, HI2)
    stitch(m, HI, 9)
    m.fill((q < 1.2) & (np.abs(x - 1.2) < 0.5), TH)
    m.fill((q < 1.2) & (np.abs(x - 5.8) < 0.5), TH)
    for a in (-1.6, 0.4, 2.2):
        m.bar((a, 0, 5.4), (a - 1.8, 0, 7.6), 0.6, TH, 0.12)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.6, 1.5, 1.7), 0.7) < 0, HI2)
    for y in (-1.0, 0.0, 1.0):
        m.bar((0.6, y, 4.0), (2.2, y, 3.2), 0.5, BO, 0.4)
    return m


def thigh():
    m, x, Y, z, q = limb(8.4, 9, [(0, 2.0, 2.1), (0.35, 2.5, 2.8), (1, 1.5, 1.5)], HI2, HI2)
    m.fill((q < 1.2) & (z > 0.3) & (x > 1.2) & (x < 7.0), HI)
    stitch(m, HI, 10)
    m.fill((q < 1.25) & (np.abs(x - 6.8) < 0.4), TH)
    return m


def shin():
    m, x, Y, z, q = limb(8.4, 8, [(0, 1.5, 1.6), (0.3, 1.8, 2.0), (1, 1.2, 1.2)], HI2, HI2)
    m.fill((q < 1.35) & (z > 0) & (x > 0.8) & (x < 7.4) & (np.abs(Y) < 1.2), BO)
    m.fill((np.abs(np.sin(x * 1.3)) < 0.35) & (q < 1.25) & (z < 0.4), TH)
    m.bar((-3.8, 0, 6.0), (-5.4, 0, 7.6), 0.8, TH, 0.15)
    return m


def foot():
    m = Model(13, 9, 4)
    X, Y, Z = m._grid()
    m.fill((rr((X, Y), (3.0, 1.9), 1.0) < 0) & (Z < 2.6), HI2)
    for y in (-1.7, 0, 1.7):
        m.bar((2.0, y, 1.6), (5.6, y * 1.3, 0.4), 0.8, BO, 0.2)
    return m


def mane(end=False):
    m = Model(12, 12, 7)
    X, Y, Z = m._grid()
    x = X + 3.4
    w = np.interp(x, (0, 7.4), (4.0, 4.6) if not end else (4.6, 1.6))
    on = (np.abs(Y) < w) & (x > -0.8) & (x < 7.4 - 2.6 * end * noise3(m.g.shape, 2, 4)) & (np.abs(Z - 2) < 0.8)
    m.fill(on, HI2)
    g = np.random.default_rng(11 + end)
    for i in range(11):
        a, b = g.uniform(-3.4, 3), g.uniform(-3.6, 3.6)
        m.bar((a, b, 2.4), (a + g.uniform(1, 2.6), b + g.uniform(-1.4, 1.4), 5.4), 0.55, TH, 0.12)
        if i % 3 == 0:
            m.dot(a + 1, b, 3.2, LE, 1.0)
    m.soft = False
    return m


def claws():
    """Four hooks off her knuckles, points at +x."""
    m = Model(34, 10, 9)
    for i, y in enumerate((-2.7, -0.9, 0.9, 2.7)):
        l = (12.5, 15.0, 14.4, 11.4)[i]
        arc(m, [(-1, y * 0.8, 3.4), (l * 0.5, y * 1.1, 5.2), (l, y * 1.2, 2.4)], 0.95, 0.12, BO)
        m.dot(l * 0.55, y * 1.1, 4.2, AC, 0.5)
    X, Y, Z = m._grid()
    m.fill(rr((X + 1.2, Y, Z - 3.4), (1.4, 3.2, 1.3), 0.6) < 0, TH)
    m.soft = False
    return m


def gun():
    """Bitterroot: a root with a throat in it."""
    m = Model(24, 9, 13)
    X, Y, Z = m._grid()
    c = 6.4
    arc(m, [(-1.4, 0, 0.8), (-0.8, 0, 3.6), (0.6, 0, 5.8)], 1.1, 1.3, TH)
    m.ellipsoid((1.8, 0, c), (4.6, 2.6, 2.8), HI)
    stitch(m, HI, 14)
    m.ellipsoid((1.4, 0, c + 0.6), (2.4, 2.9, 1.7), AC)
    m.fill((np.floor(X) % 2 == 0) & (np.hypot((X - 1.4) / 2.6, (Z - c - 0.6) / 1.9) < 1.1) & (np.abs(Y) > 2.0) & (m.g > 0), HI2)
    for t in range(5):
        a = t * 1.257
        arc(m, [(5.4, 1.6 * np.cos(a), c + 1.6 * np.sin(a)), (8.6, 2.6 * np.cos(a), c + 2.6 * np.sin(a)), (11.0, 1.6 * np.cos(a), c + 1.6 * np.sin(a))], 0.8, 0.2, BO if t % 2 else TH)
    m.fill((np.hypot(Y, Z - c) < 1.4) & (X > 5) & (X < 7.4), AC)
    return m


def tank():
    """The gourd on her back that Bitterroot drinks from: acid in a ribbed
    skin, tied on with thorn. Pivot: its foot, against her spine."""
    m = Model(16, 17, 21)
    X, Y, Z = m._grid()
    m.ellipsoid((-1.0, 0, 6.4), (4.6, 5.4, 5.8), AC)
    m.ellipsoid((-0.6, 0, 12.6), (2.6, 2.9, 3.4), AC)
    t = np.arctan2(Y, X + 1.0)
    m.fill((m.g > 0) & (np.cos(t * 5) > 0.86), HI2)
    for z, r in ((3.0, 5.2), (10.4, 3.9)):
        m.fill((np.abs(np.hypot(X + 1.0, Y * 0.9) - r) < 0.8) & (np.abs(Z - z) < 0.8), TH)
    arc(m, [(-0.6, 0, 15), (0.4, 2.0, 17.6), (2.6, 5.0, 16.0)], 0.9, 0.7, TH)
    return m


def glob(k):
    m = Model(12, 10, 9)
    m.ellipsoid((0, 0, 4), (3.4 + k, 3.0, 3.0), AC)
    m.ellipsoid((-3.4, 0.6, 4.4), (1.6, 1.4, 1.4), LE)
    m.ellipsoid((2.4, -1.4, 5.6), (1.1, 1.0, 1.0), "vk_hot")
    m.soft = False
    return m


def spine(k):
    """A thorn as tall as you, up out of the ground."""
    m = Model(18, 14, 34)
    g = np.random.default_rng(20 + k)
    arc(m, [(-2, 0, 0), (0.6, 0, 10), (1.0, 1, 20), (-2.4, 0, 30)], 2.4, 0.2, TH)
    for i in range(6):
        z, a = 3 + i * 4, g.uniform(0, 6.28)
        m.bar((0, 0, z), (5 * np.cos(a), 4.6 * np.sin(a), z + 4), 0.9, TH, 0.12)
    for s, h in ((-1, 13), (1, 17)):
        arc(m, [(3.6 * s, 0, 0), (5.4 * s, 1, h * 0.6), (3.8 * s, 0, h)], 1.4, 0.15, TH)
    m.dot(-2.2, 0, 29.4, AC, 0.8)
    m.dot(0, 1.6, 8, LE, 1.4)
    return m


def hound(k):
    """Hide and thorn on four legs, facing +x. 0..3 a gallop, 4 waiting."""
    m = Model(40, 13, 24)
    X, Y, Z = m._grid()
    ph = k * np.pi / 2
    up = 1.6 * np.sin(ph) if k < 4 else 0
    zb = 10.0 + up
    pitch = 0.10 * np.cos(ph) if k < 4 else 0.0
    if k == 4:
        zb, pitch = 7.4, 0.16
    zz = Z - zb - X * pitch
    m.fill((X / 9.5) ** 2 + (Y / (3.1 + 0.6 * (X > 0))) ** 2 + (zz / (3.0 + 0.09 * X)) ** 2 < 1, HI)
    stitch(m, HI, 30 + k, 0.56)
    nose = zb + 1.6 + 9 * pitch
    m.ellipsoid((10.6, 0, nose + 0.8), (3.8, 2.4, 2.4), HI2)
    m.bar((11, 0, nose + 0.4), (17.0, 0, nose - 0.8), 1.8, BO, 1.0)                        # a bare skull of a muzzle
    m.bar((11, 0, nose - 1.4), (15.6, 0, nose - 3.6), 1.1, BO, 0.6)
    for s in (-1, 1):
        m.dot(12.6, 1.7 * s, nose + 1.4, EY, 0.9)
        m.bar((9.4, 1.6 * s, nose + 2.4), (6.6, 2.8 * s, nose + 5.6), 1.0, TH, 0.15)
        for x in (13.4, 15.2):
            m.bar((x, 1.0 * s, nose - 0.9), (x, 1.0 * s, nose - 2.5), 0.4, BO, 0.1)
    for i in range(7):
        x = -8 + i * 2.6
        m.bar((x, 0, zb + 2.4 + x * pitch), (x - 2.0, 0, zb + 6.4 + x * pitch), 0.9, TH, 0.12)
    arc(m, [(-9, 0, zb + 0.6 - 9 * pitch), (-13, 0, zb + 2.6 - 9 * pitch), (-17.4, 0, zb + 1.0 - 9 * pitch)], 1.2, 0.2, TH)
    for f, s in ((1, -1), (1, 1), (0, -1), (0, 1)):
        x0 = 6.4 if f else -6.4
        if k < 4:
            sw = np.sin(ph + (0.5 if s > 0 else 0) + (0 if f else np.pi * 0.8)) * 6.0
            kn = (x0 + sw * 0.45 + (1.4 if not f else -0.6), 2.4 * s, zb - 4.0)
            ft = (x0 + sw, 2.4 * s, max(0.7, 1.0 + 2.6 * np.cos(ph + (0 if f else np.pi * 0.8))))
        else:
            kn = (x0 + (2 if not f else 0.4), 2.8 * s, 4.4)
            ft = (x0 + (0 if f else 2.6), 2.8 * s, 0.7)
        m.bar((x0, 2.4 * s, zb - 0.6 + x0 * pitch), kn, 1.5, HI2, 1.0)
        m.bar(kn, ft, 1.0, HI2, 0.8)
        m.bar(ft, (ft[0] + 2.0, ft[1], 0.5), 0.8, BO, 0.2)
    return m


# ------------------------------------------------------------------ her ground


def _tangle(m, seed, n, w, d, h, r0=1.7):
    """Ropes of briar arching in and out of the ground."""
    g = np.random.default_rng(seed)
    for i in range(n):
        x, y = g.uniform(-w, w), g.uniform(-d, d)
        x2, y2 = np.clip(x + g.uniform(-w * 0.9, w * 0.9), -w, w), g.uniform(-d, d)
        t = h * g.uniform(0.45, 1.0)
        mid = ((x + x2) / 2, (y + y2) / 2, t)
        arc(m, [(x, y, 0), ((x + mid[0]) / 2 - 0.6, (y + mid[1]) / 2, t * 0.78), mid, ((x2 + mid[0]) / 2 + 0.6, (y2 + mid[1]) / 2, t * 0.78), (x2, y2, 0)], r0, r0 * 0.6, TH)
        for u in np.linspace(0.12, 0.88, 5):
            px, py, pz = x + (x2 - x) * u, y + (y2 - y) * u, t * (1 - (2 * u - 1) ** 2) ** 0.7
            a, b = g.uniform(0, 6.28), g.uniform(0.2, 1)
            m.bar((px, py, pz), (px + 3.4 * np.cos(a), py + 2.4 * np.sin(a), pz + 3.6 * b), 0.8, TH if i % 3 else HI2, 0.1)
            if g.random() < 0.55:
                m.ellipsoid((px + g.uniform(-1, 1), py + g.uniform(-1, 1), pz + 0.8), (1.7, 1.5, 0.9), LE)
    return m


def briar():
    m = Model(34, 22, 26)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 50)
    m.fill((X / 13) ** 2 + (Y / 7) ** 2 + (Z / 15) ** 2 < 0.55 + 0.6 * n, HI2)
    m.fill((m.g > 0) & (n > 0.5), TH)
    _tangle(m, 51, 11, 13, 7, 21)
    for x, y, z in ((-7, 6, 9), (4, 7, 6), (9, 4, 12)):
        m.ellipsoid((x, y, z), (1.3, 1.2, 1.4), AC)
    return m


def briar_x():
    m = Model(40, 28, 9)
    _tangle(m, 52, 7, 16, 9, 5, 1.2)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 53)
    m.fill((np.hypot(X, Y * 1.6) < 12) & (Z < 3.6 * n), HI2)
    return m


def hedge():
    m = Model(34, 16, 15)
    _tangle(m, 54, 8, 15.4, 5, 11, 1.3)
    return m


def trophy():
    """A helmet on a stake, and what it was wearing."""
    m = Model(14, 12, 34)
    X, Y, Z = m._grid()
    arc(m, [(0, 0, 0), (1, 0, 10), (0, 0, 24)], 1.2, 0.9, TH)
    m.ellipsoid((0, 0.4, 26), (3.6, 3.4, 3.6), "vk_steel")
    m.fill((np.abs(Z - 26) < 1.6) & (Y > 1.6) & (np.hypot(X, Y) < 4.2) & (np.abs(X) < 2.8), "soot")
    m.bar((-4.4, 0, 20), (4.4, 0, 19), 0.7, TH)
    for x in (-3.4, -1, 2.6):
        m.bar((x, 0.4, 19.4), (x + 0.4, 0.8, 13.5), 0.6, BO, 0.4)
        m.dot(x + 0.4, 0.8, 13.2, BO, 0.8)
    for i in range(3):
        a = i * 2.1
        m.bar((0, 0, 4 + i * 4), (3 * np.cos(a), 3 * np.sin(a), 6.6 + i * 4), 0.6, TH, 0.1)
    return m


def tree():
    """What the hedge grew round: a dead trunk with something watching from it."""
    m = Model(50, 26, 62)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 56)
    r = np.hypot(X - 1.5 * np.sin(Z * 0.12), Y)
    t = np.arctan2(Y, X)
    m.fill(r < np.interp(Z, (0, 4, 14, 42), (11, 7.4, 5.4, 3.4)) + 0.9 * np.sin(t * 5 + Z * 0.1) * (Z < 42), TH)
    m.fill((Z > 42), 0)
    m.fill((m.g > 0) & (n > 0.62), HI2)
    for a, z, l, h in ((0.2, 38, 18, 17), (2.8, 34, 19, 19), (1.2, 40, 8, 18), (4.0, 28, 11, 12), (5.6, 30, 13, 10)):
        x, y = np.cos(a), np.sin(a) * 0.5
        arc(m, [(0, 0, z), (x * l * 0.5, y * l * 0.5, z + h * 0.35), (x * l, y * l, z + h)], 2.4, 0.3, TH)
        m.bar((x * l * 0.6, y * l * 0.6, z + h * 0.45), (x * l * 0.9, y * l * 0.6 + 2, z + h * 0.3), 0.9, TH, 0.15)
    m.fill((np.hypot(X * 0.9, (Z - 20) * 0.6) < 2.8) & (Y > 1), "soot")
    for s in (-1, 1):
        m.dot(1.2 * s, 3.4, 20.6, EY, 0.8)
    return m


def wall(k):
    m = Model(35, 17, 32)
    _tangle(m, 57 + k, 11, 15.6, 5, 23, 1.9)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 59 + k)
    m.fill((np.abs(X) < 16.6) & (np.abs(Y) < 4.4) & (Z < 9 + 7 * n) & (m.g == 0), HI2)
    m.fill((np.abs(X) < 16.6) & (np.abs(Y) < 4.6) & (Z < 9 + 7 * n) & (n > 0.56) & (m.g == V.M[HI2]), LE)
    return m


def gate():
    m = Model(18, 11, 28)
    _tangle(m, 63, 7, 7.4, 3.2, 21, 1.6)
    X, Y, Z = m._grid()
    for x in (-5, 0.4, 5.4):
        arc(m, [(x, 0, 0), (x + 1, 1, 12), (x - 0.6, 0, 25)], 1.6, 0.15, TH)
    m.fill((np.abs(X) < 8) & (np.abs(Y) < 2.4) & (Z < 9) & (m.g == 0), HI2)
    return m


PARTS = {"tank": tank, "torso": torso, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "mane": mane, "mane_end": lambda: mane(True), "claws": claws, "gun": gun, "hound_sit": lambda: hound(4),
         "briar": briar, "briar_x": briar_x, "hedge": hedge, "trophy": trophy, "tree": tree, "gate": gate}
for _k in range(2):
    PARTS["glob_%d" % _k] = lambda k=_k: glob(k)
    PARTS["spine_%d" % _k] = lambda k=_k: spine(k)
    PARTS["wall_%d" % _k] = lambda k=_k: wall(k)
for _k in range(4):
    PARTS["hound_%d" % _k] = lambda k=_k: hound(k)

if __name__ == "__main__":
    main(PARTS, "vx_tt_", "bosses3")
