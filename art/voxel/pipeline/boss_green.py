"""Greenwing, in loose parts (boss_kit.py), and the cave she leaves a light on in.

A praying mantis the size of a door: a three-cornered head that is mostly eye,
a neck too long for it, hooked blades folded along her forearms, wing cases
down her back that lift off four glass wings. Firefly sits in a sling on her
hip and does its shooting from there.

    torso, hips, head, feeler, pad, arm, fore, fist, thigh, shin, foot
    blade         one forearm's hook, hinged at the wrist
    case, wing    one wing case and one wing; belly, belly_end
    gun, mote     the Firefly and one of what it lets fly
    trunk_0..2, trunk_x   the pale mushrooms that hold the roof up
    lure_0..2     a lantern on a stalk: out, lit, about to burst; bones, cocoon, gate

    python3 art/voxel/pipeline/boss_green.py [part ...]
"""
from boss_kit import Model, arc, cloth, limb, main, noise3, np, rr, rub

SH, SH2, AC, EY, WI, BO, DA, AM = "gw_shell", "gw_shell2", "gw_acid", "gw_eye", "gw_wing", "gw_bone", "gw_dark", "gw_amber"


def torso():
    m = Model(15, 16, 20)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 2, 6, 11, 14, 18), (2.6, 2.9, 3.6, 5.0, 3.6, 2.0))
    deep = np.interp(Z, (0, 2, 6, 11, 14, 18), (2.4, 2.6, 3.0, 3.7, 3.0, 1.9))
    a = np.abs(Y)
    q = (a / wide) ** 2.2 + (np.abs(X) / deep) ** 2.2
    on = (q < 1) & (Z < 18)
    m.fill(on, DA)
    for i in range(4):                                                            # belly plates, pale and lapped
        z = 1.0 + i * 1.9
        m.fill((q < 1.25) & (X > 0) & (a < 2.8) & (Z > z) & (Z < z + 1.6), BO if i % 2 else SH)
    chest = (q < 1.45) & (Z > 7.6 + a * 0.30) & (Z < 14.6 - a * 0.25)
    m.fill(chest, SH)
    m.fill(chest & (X > 0) & (np.abs(a - (Z - 7.0) * 0.55) < 0.5), AC)
    m.fill(chest & (a < 0.5), SH2)
    m.fill(chest & (X < -0.5) & (np.floor(Z) % 3 == 0), SH2)
    neck = (q < 1.35) & (Z > 14.2)
    m.fill(neck, SH2)
    m.fill(neck & (np.floor(Z * 0.8) % 2 == 0), SH)
    for s in (-1, 1):                                                             # thorns off the collar
        arc(m, [(-0.6, 4.2 * s, 12.6), (-1.6, 6.0 * s, 14.4), (-1.0, 6.8 * s, 16.6)], 0.8, 0.2, BO)
    return m


def hips():
    m = Model(11, 11, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.0), (2.5, 3.3, 2.4), 1.5) < 0, SH2)
    m.fill(rr((X, Y, Z - 6.6), (2.9, 3.6, 0.7), 0.7) < 0, SH)
    m.fill((np.abs(Y) < 1.5 - 0.2 * (5 - Z)) & (X > 1.8) & (X < 3.6) & (Z < 6) & (Z > 0.6), BO)
    for s in (-1, 1):
        m.ellipsoid((0, 3.2 * s, 4.0), (1.8, 1.5, 2.2), SH)
    return m


def head():
    m = Model(16, 20, 16)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    w = np.interp(Z, (0.4, 2.6, 6.0, 8.6, 10.6), (1.1, 2.2, 4.0, 5.2, 2.8))               # wide at the top, a point at the chin
    x1 = np.interp(Z, (0.4, 3, 7, 10.6), (4.4, 4.0, 3.2, 1.4)) - a * 0.28
    on = (a < w) & (X > -2.6) & (X < x1) & (Z > 0.4) & (Z < 10.6)
    m.fill(on, SH)
    m.fill(on & (a < 0.6), SH2)
    m.fill(on & (np.abs(a - (Z - 1.0) * 0.36) < 0.45) & (X > 1.4), BO)
    for s in (-1, 1):
        e = ((X - 1.4) / 3.0) ** 2 + ((Y * s - 5.0 - (Z - 7.4) * 0.30) / 2.5) ** 2 + ((Z - 7.4) / 3.5) ** 2
        m.fill(e < 1.35, SH2)
        m.fill((e < 1.18) & (X > -0.8), EY)
        m.fill((e < 1.18) & (X > 0.4) & ((np.floor(X * 1.3 + 9) + np.floor(Y * 1.3 + 40) + np.floor(Z * 1.3)) % 3 == 0), "neon_pink2")
        m.dot(3.6, (5.2) * s, 8.2, "lamp_white", 0.7)
        m.bar((3.6, 1.0 * s, 1.4), (5.4, 1.5 * s, 0.4), 0.55, BO, 0.35)                   # jaws
        m.bar((5.4, 1.5 * s, 0.4), (6.2, 0.4 * s, 0.6), 0.4, AC, 0.2)
        m.dot(0.6, 1.4 * s, 10.6, SH2, 0.9)
    m.dot(2.6, 0, 9.4, AC, 0.7)
    return m


def feeler():
    """Along x from its root."""
    m = Model(22, 3, 5)
    arc(m, [(-10, 0, 1.4), (-4, 0, 2.6), (3, 0, 2.6), (9.6, 0, 1.0)], 0.62, 0.3, DA)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (np.floor(X * 0.7) % 3 == 0), SH)
    m.dot(9.6, 0, 1.2, AC, 0.9)
    m.soft = False
    return m


def pad():
    m = Model(12, 11, 12)
    X, Y, Z = m._grid()
    q = (X / 3.2) ** 2 + ((Y - 0.6) / 3.0) ** 2 + ((Z - 5.0) / 3.0) ** 2
    m.fill((q < 1) & (Z > 2.6), SH)
    m.fill((q < 1.1) & (np.abs(X) < 0.6) & (Z > 3), AC)
    m.fill((q < 1.12) & (np.abs(Z - 3.2) < 0.5), SH2)
    for x, l in ((-1.8, 3.4), (0.4, 4.6), (2.2, 2.6)):
        arc(m, [(x, 2.2, 6.4), (x - 0.6, 3.6, 8.0), (x - 1.0, 4.0, 6.4 + l)], 0.75, 0.15, BO)
    return m


def arm():
    m, x, Y, z, q = limb(7.6, 7, [(0, 1.5, 1.5), (0.5, 1.8, 1.9), (1, 1.4, 1.4)], SH2, DA)
    m.fill((q < 1.3) & (z > 0.2) & (x > 1.4) & (x < 6.6), SH)
    m.fill((q < 1.4) & (z > 0.2) & (np.abs(Y) < 0.4) & (x > 1.6) & (x < 6.2), AC)
    return m


def fore():
    m, x, Y, z, q = limb(9.0, 9, [(0, 1.5, 1.6), (0.3, 2.1, 2.5), (0.8, 1.7, 1.9), (1, 1.2, 1.2)], SH, DA)
    m.fill((q < 1.1) & (z < -0.2), SH2)
    m.fill((q < 1.2) & (z > 0) & (np.abs(Y) < 0.4), AC)
    for i in range(5):                                                            # the comb she holds things with
        m.bar((-3.0 + i * 1.7, 0, 2.8), (-2.4 + i * 1.7, 0, 0.8), 0.5, BO, 0.15)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.4, 1.3, 1.5), 0.6) < 0, DA)
    for y in (-1.0, 0.4, 1.6):
        m.bar((1.0, y - 0.3, 3.6), (2.6, y - 0.3, 2.6), 0.45, SH, 0.2)
    return m


def blade():
    """The hook. Its joint at 0, cutting edge under it, the point at +x."""
    m = Model(48, 5, 16)
    X, Y, Z = m._grid()
    x = X + 2.0
    back = 8.0 + 4.6 * np.sin(np.clip(x / 23.0, 0, 1) * 2.2) - np.clip(x - 13, 0, 12) * 0.62
    deep = np.interp(x, (0, 3, 9, 17, 24), (2.4, 3.6, 3.8, 2.6, 0.2))
    on = (x > 0) & (x < 24) & (Z < back) & (Z > back - deep)
    thick = np.interp(back - Z, (0, 1.2, 3.6), (1.0, 0.8, 0.35))
    m.fill(on & (np.abs(Y) < thick), SH)
    m.fill(on & (np.abs(Y) < thick) & (Z > back - 1.0), SH2)
    m.fill(on & (np.abs(Y) < 0.6) & (Z < back - deep + 1.1), WI)
    for i in range(5):
        p = 4.0 + i * 3.2
        b = float(8.0 + 4.6 * np.sin(p / 23.0 * 2.2) - max(p - 13, 0) * 0.62)
        d = float(np.interp(p, (0, 3, 9, 17, 24), (2.4, 3.6, 3.8, 2.6, 0.2)))
        m.bar((p - 2.0, 0, b - d + 0.4), (p - 1.4, 0, b - d - 1.4), 0.5, BO, 0.15)
        m.bar((p - 2.0, 0, b - 0.3), (p - 3.2, 0, b + 1.2), 0.45, AC, 0.15)
    m.ellipsoid((-2.0, 0, 7.4), (2.0, 1.6, 2.0), DA)
    m.soft = False
    return m


def case():
    """Left wing case, hung by its top front corner: x back, y out, thin in z."""
    m = Model(26, 11, 5)
    X, Y, Z = m._grid()
    x = X + 12.0
    half = np.interp(x, (0, 3, 12, 20, 24), (1.6, 3.6, 4.6, 3.4, 0.4))
    dome = 2.0 + 1.5 * np.clip(1 - (Y / np.maximum(half, 0.1)) ** 2, 0, 1)
    on = (x > 0) & (x < 24) & (np.abs(Y) < half) & (Z < dome) & (Z > dome - 1.5)
    m.fill(on, SH)
    m.fill(on & (np.abs(Y) > half - 0.8), SH2)
    m.fill(on & (np.abs(Y - 0.10 * (x - 12)) < 0.45), SH2)
    for u, v, r in ((7, 0.8, 1.5), (13.6, -1.0, 1.9), (19, 0.6, 1.1)):
        d = np.hypot(x - u, Y - v)
        m.fill(on & (d < r), AC)
        m.fill(on & (d < r - 0.8), DA)
    m.soft = False
    return m


def wing():
    m = Model(36, 13, 3)
    X, Y, Z = m._grid()
    x = X + 17.0
    half = np.interp(x, (0, 6, 20, 30, 34), (0.7, 2.6, 5.4, 4.4, 0.8))
    on = (x > 0) & (x < 34) & (np.abs(Y) < half) & (np.abs(Z - 1) < 0.4)
    m.fill(on, WI)
    rib = (np.abs(Y - 0.10 * x + 1.2) < 0.3) | (np.abs(Y + 0.12 * x - 1.2) < 0.3) | (np.abs((x * 0.32 + 0.6 * np.abs(Y)) % 2.4 - 1.2) < 0.18)
    m.fill(on & ~rib & ((np.floor(X * 2) + np.floor(Y * 2)) % 2 == 0), 0)                 # half of it is air
    m.fill(on & ((np.abs(Y) > half - 0.5) | (np.abs(Y - 0.10 * x + 1.2) < 0.3)), SH)
    m.fill(on & (np.hypot(x - 25, Y) < 1.9), AC)
    m.soft = False
    return m


def thigh():
    m, x, Y, z, q = limb(9.6, 8, [(0, 1.8, 1.9), (0.3, 2.3, 2.6), (1, 1.1, 1.2)], SH2, DA)
    m.fill((q < 1.22) & (z > 0) & (x > 1.0) & (x < 8.0), SH)
    m.fill((q < 1.3) & (z > 0) & (np.abs(Y) < 0.4) & (x > 1.4) & (x < 7.0), AC)
    return m


def shin():
    m, x, Y, z, q = limb(9.6, 8, [(0, 1.2, 1.3), (0.3, 1.4, 1.5), (1, 0.8, 0.9)], SH, DA)
    m.fill((q < 1.2) & (z < 0), SH2)
    for i in range(4):
        m.bar((-2.6 + i * 1.8, 0, 2.6), (-3.6 + i * 1.8, 0, 1.0), 0.4, BO, 0.12)
    return m


def foot():
    m = Model(13, 9, 4)
    for y in (-2.4, 0, 2.4):
        arc(m, [(-1.4, y * 0.2, 1.8), (1.8, y * 0.8, 1.8), (4.6, y * 1.3, 0.4)], 0.9, 0.35, SH2)
        m.dot(4.6, y * 1.3, 0.5, BO, 0.6)
    m.bar((-1.0, 0, 1.8), (-4.0, 0, 0.6), 0.8, SH2, 0.3)
    m.dot(-0.8, 0, 2.2, SH, 1.4)
    return m


def belly(end=False):
    """What trails behind her: x from its joint."""
    m = Model(11, 10, 9)
    X, Y, Z = m._grid()
    x = X + 3.6
    r = np.interp(x, (0, 3, 6.6), (2.6, 3.4, 2.8)) if not end else np.interp(x, (0, 2, 7.6), (2.8, 2.6, 0.3))
    q = np.hypot(Y, (Z - 4) * 1.15)
    on = (q < r) & (x > -0.5) & (x < (6.8 if not end else 7.8))
    m.fill(on, SH)
    m.fill(on & (Z < 3.4), BO)
    m.fill(on & (np.floor(x * 0.9) % 2 == 0), SH2)
    m.fill(on & (Z > 4 + r * 0.6) & (np.abs(Y) < 0.6), AC)
    return m


def gun():
    m = Model(30, 8, 9)
    X, Y, Z = m._grid()
    r = np.hypot(Y, Z - 4.4)
    m.fill((r < np.interp(X, (-8, -3, 4, 13), (0.8, 2.2, 1.8, 0.5))) & (X > -8) & (X < 13), SH)
    m.fill((r < np.interp(X, (-8, -3, 4, 13), (0.8, 2.2, 1.8, 0.5))) & (Z < 4) & (X > -8) & (X < 13), SH2)
    m.ellipsoid((-1.0, 0, 4.8), (2.6, 2.8, 2.6), AM)
    m.fill((np.hypot(X + 1, Z - 4.8) < 1.0) & (np.abs(Y) > 1.8), DA)
    for x in (4.5, 7.0, 9.5):
        m.bar((x, 0, 5.4), (x - 1.0, 0, 8.0), 0.55, BO, 0.15)
        m.dot(x + 1.0, 0, 4.4, AM, 0.9)
    m.bar((0, 0, 3), (-1.4, 0, 0.4), 0.8, DA)
    return m


def mote():
    m = Model(9, 5, 5)
    m.bar((-3.4, 0, 2), (3.4, 0, 2), 0.5, AC, 0.25)
    m.ellipsoid((0.6, 0, 2.2), (1.5, 1.1, 1.1), AM)
    for s in (-1, 1):
        m.bar((0.2, 0.4 * s, 2.6), (-1.8, 2.0 * s, 3.4), 0.4, WI, 0.2)
    m.soft = False
    return m


# ------------------------------------------------------------------- her cave


def trunk(k):
    """A mushroom as thick as a man, pale, its cap lit from under."""
    m = Model(32, 32, 42)
    X, Y, Z = m._grid()
    h = (31.0, 26.0, 35.0)[k]
    n = noise3(m.g.shape, 6, 80 + k)
    r = np.hypot(X - 1.2 * np.sin(Z * 0.14 + k), Y - 0.8 * np.cos(Z * 0.12 + k))
    st = r < np.interp(Z, (0, 3, 9, h), (8.8, 7.0, 5.0, 4.2)) + (n - 0.5) * 1.4
    m.fill(st & (Z < h), BO)
    m.fill(st & (Z < h) & (np.floor(np.arctan2(Y, X) * 7 / np.pi + 0.2 * np.sin(Z * 0.4)) % 2 == 0), "hb_hide")
    R = np.hypot(X, Y)
    cap = (R < 14.6 - (k == 1) * 2) & (Z > h - 2 - R * 0.16) & (Z < h + 5.4 - (R * R) * 0.036)
    m.fill(cap, SH2)
    m.fill(cap & (n > 0.54), SH)
    m.fill((R < 13.4 - (k == 1) * 2) & (R > 4) & (np.abs(Z - h + 2.2 + R * 0.16) < 0.7) & (np.floor(np.arctan2(Y, X) * 14 / np.pi) % 2 == 0), WI)
    r_ = np.random.default_rng(30 + k)
    for _ in range(9):
        a, d = r_.uniform(0, 6.28), r_.uniform(2, 11)
        x, y = d * np.cos(a), d * np.sin(a)
        m.ellipsoid((x, y, h + 4.6 - d * d * 0.036), (1.5, 1.5, 0.9), BO)
    for x, y, s in ((8, 4, 5), (-7, 6, 3.6), (6, -7, 4)):
        m.bar((x, y, 0), (x, y, s), 0.9, BO)
        m.ellipsoid((x, y, s + 0.6), (2.0, 2.0, 1.2), SH)
    return m


def trunk_x():
    m = Model(40, 34, 12)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 84)
    r = np.hypot(X, Y)
    m.fill((r < 7.6) & (Z < 2.4 + 6 * n - 0.4 * r), BO)
    m.fill((r < 3.4) & (Z < 3 + 3 * n), "hb_hide")
    g = np.random.default_rng(7)
    for _ in range(16):
        a, d = g.uniform(0, 6.28), g.uniform(8, 16)
        x, y, s = d * np.cos(a), d * np.sin(a) * 0.85, g.uniform(1.4, 3.6)
        m.ellipsoid((x, y, s * 0.3), (s, s * 0.8, s * 0.6), (SH2, SH, BO)[g.integers(3)])
    m.fill((np.abs(Z - 0.6) < 0.5) & (r < 13) & (r > 6) & (n > 0.62), WI)
    return m


def lure(lit):
    """The light she leaves on: a stalk, a hook, a lantern grown on it."""
    m = Model(16, 10, 36)
    arc(m, [(-3, 0, 0), (-4, 0, 12), (-2.4, 0, 24), (1.6, 0, 30), (4.4, 0, 28.6), (4.6, 0, 26)], 1.2, 0.5, SH2)
    m.ellipsoid((4.6, 0, 22.4), (2.9, 2.9, 3.6), AM if lit == 1 else (DA if lit == 0 else EY))
    X, Y, Z = m._grid()
    a = np.arctan2(Y, X - 4.6)
    q = np.hypot(X - 4.6, Y) / 3.2
    m.fill((np.hypot(q, (Z - 22.4) / 3.9) < 1.08) & (np.hypot(q, (Z - 22.4) / 3.9) > 0.9) & (np.floor(a * 3 / np.pi) % 2 == 0) & (np.abs(Z - 22.4) > 1.6), SH)
    for y in (-2.6, 2.6):
        arc(m, [(-3, y * 0.3, 0.8), (-5, y, 2.6), (-7, y * 1.3, 1.0)], 0.7, 0.3, SH)
    return m


def bones():
    m = Model(26, 20, 7)
    r = np.random.default_rng(3)
    for _ in range(13):
        x, y, a, l = r.uniform(-8, 8), r.uniform(-5, 5), r.uniform(0, 3.1), r.uniform(2, 4.4)
        p, q = (x - l * np.cos(a), y - l * np.sin(a), 0.7 + r.random()), (x + l * np.cos(a), y + l * np.sin(a), 0.7 + r.random())
        m.bar(p, q, 0.55, BO)
        m.dot(*p, BO, 0.95)
        m.dot(*q, BO, 0.95)
    m.ellipsoid((2, 2, 2.4), (2.4, 2.1, 2.3), BO)
    X, Y, Z = m._grid()
    m.fill((np.hypot(X - 1.2, Z - 2.6) < 0.7) & (Y > 3.2), "soot")
    m.fill((np.hypot(X - 2.8, Z - 2.6) < 0.7) & (Y > 3.2), "soot")
    m.ellipsoid((-5, -1, 1.6), (2.4, 2.2, 1.8), DA)
    m.fill((np.abs(X + 5) < 1.6) & (np.abs(Z - 1.8) < 0.5) & (Y > 0.6), "hdeck2")
    return m


def cocoon():
    """A miner she is keeping."""
    m = Model(14, 14, 32)
    X, Y, Z = m._grid()
    w = np.interp(Z, (2, 6, 16, 23, 28, 31), (1.6, 3.6, 4.8, 3.6, 2.8, 0.6))
    a = np.arctan2(Y, X)
    n = noise3(m.g.shape, 3, 90)
    on = (np.hypot(X, Y) < w) & (Z > 1.6)
    m.fill(on, BO)
    m.fill(on & (np.abs((Z * 0.6 + a * 1.2) % 3 - 1.5) < 0.4), WI)
    m.fill(on & (n > 0.6), "hb_hide")
    m.fill((np.abs(Y) < 1.8) & (np.abs(Z - 24.4) < 1.4) & (X > 1.6) & (X < 4), DA)
    m.fill((np.abs(Y) < 1.4) & (np.abs(Z - 24.4) < 0.7) & (X > 2.6) & (X < 3.8), "lamp_amber")
    for i in range(6):
        t = i * 1.047
        m.bar((0, 0, 5), (6 * np.cos(t), 6 * np.sin(t), 0), 0.45, WI, 0.2)
    return m


def gate():
    m = Model(17, 9, 30)
    for i, x in enumerate((-6, -3, 0.2, 3.2, 6.2)):
        arc(m, [(x, 1.5 * (-1) ** i, 0), (x + 0.8, -0.8, 10), (x - 0.8, 0.8, 20), (x + 0.4, 0, 27 + (i % 2) * 2)], 1.3, 0.35, SH2 if i % 2 else SH)
        for z in (6, 13, 19):
            m.bar((x, 0, z), (x + 1.8 * (-1) ** (i + z), 2.6, z + 1.8), 0.6, BO, 0.15)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 1.0) & (np.abs(Z - 9 - np.sin(X)) < 0.7), DA)
    m.fill((np.abs(Y) < 1.0) & (np.abs(Z - 18 + np.sin(X)) < 0.7), DA)
    return m


PARTS = {"torso": torso, "hips": hips, "head": head, "feeler": feeler, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "blade": blade, "case": case,
         "wing": wing, "thigh": thigh, "shin": shin, "foot": foot, "belly": belly, "belly_end": lambda: belly(True), "gun": gun, "mote": mote,
         "trunk_x": trunk_x, "bones": bones, "cocoon": cocoon, "gate": gate}
for _k in range(3):
    PARTS["trunk_%d" % _k] = lambda k=_k: trunk(k)
    PARTS["lure_%d" % _k] = lambda k=_k: lure(k)

if __name__ == "__main__":
    main(PARTS, "vx_green_", "bosses2")
