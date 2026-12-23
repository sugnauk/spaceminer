"""The Brood Warden, in loose parts (boss_kit.py), and the cradle it guards.

A Vharr grown to nurse: black shell in rows over red flesh, a wedge of a head
under a long crest, and a sac of unhatched young carried on its back. The left
arm ends in a claw as long as a man; the right in Lullaby, the biggest maw
ever grown, which hums the hatchery to sleep and can hum it awake.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    sac, sac_end, veil, veil_end    what hangs down its back
    maw_0..1    1: open, lit down the throat
    claw
    egg_0..1, egg_x     clutches to get behind: asleep, awake, burst
    nest, spit, gum, root, rib, comb_0..1, gate

    python3 art/voxel/pipeline/boss_warden.py [part ...]
"""
from boss_kit import Model, arc, limb, main, noise3, np, rr

SH, SH2, FL, RI, BO, EG, GL, GU = "hw_shell", "hw_shell2", "hw_flesh", "hw_rim", "hw_bone", "hw_egg", "hw_glow", "hw_gum"


def lap(m, on, t, n, rim=0.18):
    """Rows of shell over `on`, t running 0..1 down it, each with a red lip."""
    u = t * n
    k = np.floor(u)
    m.fill(on, SH)
    m.fill(on & (k % 2 == 1), SH2)
    m.fill(on & (u - k > 1 - rim), RI)
    return m


def torso():
    m = Model(22, 24, 20)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    wide = np.interp(Z, (0, 3, 8, 13, 16), (3.8, 3.4, 6.4, 8.0, 4.6))
    deep = np.interp(Z, (0, 3, 8, 13, 16), (3.0, 3.0, 5.0, 5.2, 3.2))
    q = (a / wide) ** 2.2 + (np.abs(X) / deep) ** 2.2
    m.fill((q < 1) & (Z < 16), FL)
    for z in (1.0, 2.8, 4.6):                                                     # a waist like a wasp's, ringed
        m.fill((q < 1.15) & (np.abs(Z - z) < 0.55), SH)
    ribs = (q < 1.34) & (Z > 5.6 + a * 0.20) & (Z < 15.6) & ((X < 0.4) | (a > 1.0 + 0.10 * (15 - Z)))
    lap(m, ribs, np.clip((16 - Z - a * 0.35 + 3) / 13.0, 0, 0.99), 4)
    m.fill((q < 1.12) & (X > 2) & (a < 1.0 + 0.10 * (15 - Z)) & (Z > 6), FL)
    for z in (8.0, 10.2, 12.4):                                                   # what it hums with
        m.fill((np.hypot(Y, (Z - z) * 1.1) < 1.1) & (X > 2) & (q < 1.3), GL)
    for s in (-1, 1):
        arc(m, [(3.8, 2.4 * s, 13.8), (6.4, 3.6 * s, 11.6), (7.6, 1.8 * s, 8.6)], 0.9, 0.2, BO)             # small arms folded on its breast
        arc(m, [(3.4, 3.4 * s, 9.6), (6.2, 4.2 * s, 7.6), (7.0, 2.0 * s, 5.4)], 0.8, 0.2, SH2)
        for i in range(3):
            m.bar((-3.6, 3.2 * s, 13.6 - i * 3), (-6.8 + i * 0.6, 5.0 * s, 17.0 - i * 3), 0.8, BO, 0.15)
    return m


def hips():
    m = Model(15, 18, 10)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.8), (3.2, 4.6, 2.8), 1.6) < 0, FL)
    on = (rr((X, Y, Z - 6.2), (3.9, 5.4, 2.8), 1.6) < 0) & (np.abs(Y) > 1.0)
    lap(m, on, np.clip((9 - Z) / 6.0, 0, 0.99), 2)
    for s in (-1, 1):
        for i in range(2):
            arc(m, [(1.6 - i * 3, 4.8 * s, 6.6), (1.6 - i * 3.4, 6.8 * s, 4.4), (1.8 - i * 3.4, 6.6 * s, 0.8)], 1.1, 0.2, SH if i else SH2)
    m.bar((3.0, 0, 6.6), (4.0, 0, 1.4), 1.2, SH, 0.3)
    return m


def head():
    """A wedge, all crest."""
    m = Model(40, 20, 22)
    X, Y, Z = m._grid()
    m.ellipsoid((0.6, 0, 4.6), (4.6, 3.4, 3.2), FL)
    m.bar((2.4, 0, 6.0), (-16.0, 0, 14.6), 3.9, SH, 1.0)
    m.bar((6.4, 0, 3.4), (1.0, 0, 6.8), 1.6, SH, 3.6)
    t = np.clip((2.4 - X) / 18.4, 0, 0.99)
    sh = m.g == mid(SH)
    m.fill(sh & (np.floor(t * 6) % 2 == 1), SH2)
    m.fill(sh & (t * 6 - np.floor(t * 6) > 0.80) & (X < 1), RI)
    for s in (-1, 1):
        m.bar((6.2, 1.4 * s, 4.4), (0, 3.6 * s, 6.2), 0.7, RI)
        m.bar((0, 3.6 * s, 6.2), (-15, 1.2 * s, 14.8), 0.7, RI, 0.5)
        for i in range(4):
            m.dot(5.4 - i * 1.5, (1.8 + i * 0.5) * s, 3.6 + 0.1 * i, GL, 0.75 - 0.06 * i)
        arc(m, [(3.6, 2.2 * s, 2.4), (6.8, 3.4 * s, 0.8), (9.0, 1.2 * s, 0.4)], 0.9, 0.2, BO)               # jaws
        for i in range(3):                                                        # a fan behind the crest
            arc(m, [(-3 - i * 3, 2.4 * s, 8.4 + i * 1.4), (-6 - i * 3, (5.6 - i * 0.7) * s, 11.4 + i * 1.6), (-10 - i * 3, (7.4 - i) * s, 14.0 + i * 2)], 0.8, 0.15, BO)
    m.bar((3.0, 0, 8.4), (-15.4, 0, 16.6), 0.7, BO, 0.4)
    return m


def mid(n):
    from finer import V
    return V.M[n]


def pad():
    m = Model(17, 16, 19)
    X, Y, Z = m._grid()
    for i in range(4):
        z = 9.2 - i * 2.1
        q = (X / (5.2 - 0.3 * i)) ** 2 + ((Y - 0.2 - 0.9 * i) / 3.8) ** 2
        on = (q < 1) & (np.abs(Z - z + 0.10 * (Y - 0.9 * i + 0.6) ** 2 + 0.05 * X ** 2) < 1.05) & (Y > -4 + i * 1.8)
        m.fill(on, SH if i % 2 == 0 else SH2)
        m.fill(on & (q > 0.78), RI)
    for x, l in ((-2.6, 5), (0.2, 7.5), (3.0, 4.6)):
        arc(m, [(x, 0.6, 9.4), (x - 0.8, 2.4, 9.4 + l * 0.6), (x - 2.2, 2.8, 9.4 + l)], 0.9, 0.12, BO)
    return m


def arm():
    m, x, Y, z, q = limb(9.0, 10, [(0, 2.2, 2.2), (0.5, 2.6, 2.6), (1, 1.7, 1.7)], FL, FL)
    on = (q < 1.3) & (z > -0.4) & (x > 1)
    return lap(m, on, np.clip(x / 9.0, 0, 0.99), 3)


def fore():
    m, x, Y, z, q = limb(9.8, 11, [(0, 1.8, 1.8), (0.4, 2.8, 2.9), (1, 1.9, 1.9)], FL, FL)
    on = (q < 1.3) & (z > -0.6) & (x > 0.6)
    lap(m, on, np.clip(x / 9.8, 0, 0.99), 3)
    for a in (-3, 0, 3):
        m.bar((a, 0, 7.6), (a - 2.6, 0, 10.4), 0.8, BO, 0.15)
    return m


def fist():
    m = Model(8, 8, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 4), (2.2, 2.0, 2.2), 1.0) < 0, FL)
    m.fill((rr((X, Y, Z - 4), (2.6, 2.4, 2.4), 1.0) < 0) & (Z > 4.6), SH)
    return m


def thigh():
    m, x, Y, z, q = limb(9.6, 11, [(0, 2.4, 2.6), (0.35, 3.1, 3.4), (1, 1.7, 1.7)], FL, FL)
    on = (q < 1.28) & (z > 0) & (x > 1)
    return lap(m, on, np.clip(x / 9.6, 0, 0.99), 3)


def shin():
    m, x, Y, z, q = limb(9.6, 11, [(0, 1.8, 1.9), (0.25, 2.3, 2.6), (1, 1.2, 1.2)], SH, FL)
    m.fill((q < 1.3) & (z > 0.4) & (x > 0.6), SH2)
    m.fill((q < 1.4) & (z > 0) & (np.abs(Y) < 0.5), RI)
    m.bar((-4.2, 0, 8.4), (-6.8, 0, 11.4), 1.1, BO, 0.15)
    return m


def foot():
    m = Model(17, 13, 5)
    X, Y, Z = m._grid()
    m.fill((rr((X, Y), (3.0, 2.2), 1.2) < 0) & (Z < 3.4), SH)
    for y in (-3.2, 0, 3.2):
        arc(m, [(0.8, y * 0.4, 2.4), (4.4, y, 2.6), (7.4, y * 1.2, 0.4)], 1.1, 0.2, SH2)
        m.dot(7.0, y * 1.2, 0.6, BO, 0.7)
    m.bar((-2.6, 0, 1.8), (-6.4, 0, 0.6), 0.9, BO, 0.2)
    return m


def sac(end=False):
    """Its young, along x from where they hang."""
    m = Model(18, 14, 11)
    X, Y, Z = m._grid()
    x = X + 5
    w = 5.4 if not end else 3.6
    q = ((x - 4.6) / 6.0) ** 2 + (Y / w) ** 2 + ((Z - 4.6) / (4.2 if not end else 3.0)) ** 2
    n = noise3(m.g.shape, 4, 5 + end)
    m.fill(q < 1, FL)
    g = np.random.default_rng(6 + end)
    for i in range(12 if not end else 6):
        a, b = g.uniform(-1.0, 1.0), g.uniform(0, 9)
        m.ellipsoid((b - 5, a * w * 0.8, 4.6 + (3.6 if not end else 2.6) * (1 - a * a) ** 0.5), (1.5, 1.4, 1.2), EG)
        m.dot(b - 5, a * w * 0.8, 5.6 + (3.6 if not end else 2.6) * (1 - a * a) ** 0.5, GL, 0.6)
    m.fill((q < 1.06) & (np.abs(n - 0.6) < 0.05), RI)
    m.soft = False
    return m


def veil(end=False):
    """Wing cases, split down the middle."""
    m = Model(16, 11, 5)
    X, Y, Z = m._grid()
    x = X + 6
    w = np.interp(x, (0, 12), (3.8, 4.4) if not end else (4.4, 0.6))
    on = (np.abs(Y) < w) & (x > -1) & (x < 12) & (np.abs(Z - 2 + 0.06 * Y ** 2) < 0.8)
    m.fill(on, SH if not end else SH2)
    m.fill(on & (np.abs(Y) > w - 0.9), RI)
    m.fill(on & (np.abs(Y) < 0.4), BO)
    m.soft = False
    return m


def maw(k):
    """Lullaby. Wrist at 0, throat at +x."""
    m = Model(44, 22, 22)
    X, Y, Z = m._grid()
    c = 10.5
    d = np.hypot(Y, Z - c)
    r = np.interp(X, (-6, 0, 6, 12, 17), (2.8, 4.6, 5.6, 5.0, 6.2 + k))
    on = (X > -6) & (X < 17) & (d < r)
    lap(m, on, np.clip((X + 6) / 23.0, 0, 0.99), 5, 0.24)
    m.fill(on & (np.abs(np.sin(np.arctan2(Z - c, Y) * 2)) < 0.22) & (X > 0), FL)
    m.fill((X > 7) & (d < r - 1.6 + (X - 12) * 0.12), 0)
    m.fill((X > 6) & (X < 8.4 + 2 * k) & (d < r - 1.6), GL if k else FL)
    m.fill((X > 7) & (X < 17) & (d < r - 1.5) & (d > r - 2.3), GL if k else FL)
    for i in range(7):
        a = i * 2 * np.pi / 7 + 0.3
        cy, cz = np.cos(a), np.sin(a)
        o = 9.4 if k else 5.4
        arc(m, [(16, 5.8 * cy, c + 5.8 * cz), (20, (o - 0.6) * cy * 0.95, c + (o - 0.6) * cz * 0.95), (24 - 2 * k, o * 0.62 * cy if not k else o * cy, c + (o * 0.62 if not k else o) * cz)], 1.2, 0.2, BO)
    for s in (-1, 1):
        m.ellipsoid((1.0, 5.0 * s, c - 1), (3.4, 2.0, 2.6), GL if k else EG)
        m.fill((np.abs(X - 1.0) < 0.5) & (Y * s > 4) & (np.hypot((X - 1) / 3.6, (Z - c + 1) / 2.8) < 1.05) & (Y * s < 7.2), SH2)
    m.soft = False
    return m


def claw():
    """Three talons and a thumb, wrist at 0, points at +x."""
    m = Model(48, 14, 13)
    for y, l, h in ((-3.4, 19, 5.4), (0, 23, 6.4), (3.4, 18, 5.4)):
        arc(m, [(-1, y * 0.6, 5.0), (l * 0.4, y * 1.2, 5.0 + h * 0.5), (l * 0.75, y * 1.2, 5.6), (l, y * 0.9, 2.2)], 1.5, 0.15, SH)
        arc(m, [(l * 0.4, y * 1.2, 4.0 + h * 0.5), (l * 0.75, y * 1.2, 4.6), (l - 0.6, y * 0.9, 1.8)], 0.8, 0.15, BO)
    arc(m, [(0, 0, 3.4), (5, 0, 0.8), (10, 0, 1.8)], 1.2, 0.2, BO)
    X, Y, Z = m._grid()
    m.fill(rr((X + 1.4, Y, Z - 5), (2.0, 3.6, 2.2), 0.8) < 0, SH2)
    m.fill((rr((X + 1.4, Y, Z - 5), (2.4, 3.9, 2.4), 0.8) < 0) & (np.abs(X - 0.6) < 0.6), RI)
    m.soft = False
    return m


# ------------------------------------------------------------------ the cradle


def egg(k):
    """A clutch glued to the floor. k: 0 asleep, 1 awake."""
    m = Model(30, 24, 27)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 20)
    m.fill((np.hypot(X, Y * 1.25) < 13 - 1.6 * n) & (Z < 1.2 + 2.6 * n), GU)
    for i, (x, y, r, h) in enumerate(((-1, -2.6, 6.0, 21), (-7.4, 1.4, 4.2, 14), (6.8, -0.4, 4.6, 16), (1.0, 5.0, 4.2, 12.5))):
        z = h * 0.5
        q = ((X - x) / r) ** 2 + ((Y - y) / r) ** 2 + ((Z - z) / (h * 0.55)) ** 2
        on = (q < 1) & (Z > 0.4)
        m.fill(on, EG if not k else GL)
        a = np.arctan2(Y - y, X - x)
        cup = on & ((Z < h * 0.38 + 1.8 * np.cos(a * 5)) | (np.abs(np.sin(a * 2.5 + i)) < 0.20))
        m.fill(cup, SH)
        m.fill(on & (np.abs(Z - h * 0.38 - 1.8 * np.cos(a * 5)) < 0.7), RI)
        m.fill(on & (np.abs(np.hypot(X - x, (Z - z) * 0.8) - r * 0.42) < 0.5) & (Y > y) & (not k), FL)       # it's curled up in there
        for t in range(4):
            b = t * 1.57 + 0.5
            arc(m, [(x + 1.6 * np.cos(b), y + 1.6 * np.sin(b), h + 0.2), (x + 2.0 * np.cos(b), y + 2.0 * np.sin(b), h + 2.0 + k), (x + (0.6 + 2 * k) * np.cos(b), y + (0.6 + 2 * k) * np.sin(b), h + 3.4)], 0.7, 0.2, SH2)
    return m


def egg_x():
    m = Model(34, 28, 10)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 21)
    m.fill((np.hypot(X, Y * 1.25) < 14 - 2 * n) & (Z < 0.8 + 2.0 * n), GU)
    m.fill((np.hypot(X, Y * 1.25) < 9 - 3 * n) & (Z < 1.6 + 1.4 * n), FL)
    for x, y, r in ((-1, -2.6, 6.0), (-7.4, 1.4, 4.2), (6.8, -0.4, 4.6), (1.0, 5.0, 4.2)):
        d = np.hypot(X - x, Y - y)
        a = np.arctan2(Y - y, X - x)
        m.fill((np.abs(d - r) < 0.9) & (Z < 3.4 + 3.2 * np.cos(a * 3 + x)), SH)
        m.fill((np.abs(d - r) < 0.9) & (np.abs(Z - 3.4 - 3.2 * np.cos(a * 3 + x)) < 0.6) & (Z > 1), RI)
    return m


def nest():
    """The great egg behind it. Whatever is inside is still asleep."""
    m = Model(54, 32, 50)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 22)
    m.fill((np.hypot(X, Y * 1.5) < 24 - 3 * n) & (Z < 1.5 + 5 * n), GU)
    q = (X / 13.0) ** 2 + (Y / 9.5) ** 2 + ((Z - 21) / 20.0) ** 2
    m.fill((q < 1) & (Z > 0.5), EG)
    a = np.arctan2(Y * 1.3, X)
    m.fill((q < 1.02) & (np.abs(np.sin(a * 3 + np.sin(Z * 0.16))) < 0.16), RI)
    m.fill((q < 1.0) & (Y > 0) & (np.abs(np.hypot(X, (Z - 21) * 0.7) - 6.5) < 1.2) & (X > -4), FL)             # a crest and a spine, curled
    m.fill((q < 1.0) & (Y > 0) & (np.hypot(X - 3.6, (Z - 26)) < 2.6), FL)
    m.fill((q < 1.04) & (Y > 0) & (np.hypot(X - 4.6, Z - 25.6) < 0.9), GL)
    for i in range(7):
        b = np.pi * (i / 6.0) + (0.0 if i % 2 else 0.0)
        x, y = 17 * np.cos(b), -9 * np.sin(b)
        arc(m, [(x, y, 0), (x * 1.25, y * 1.2, 16), (x * 1.0, y * 1.0, 32), (x * 0.45, y * 0.5, 44 + (i % 2) * 3)], 2.2, 0.3, SH if i % 2 else SH2)
        m.bar((x * 1.25, y * 1.2, 16), (x * 1.5, y * 1.4, 20), 1.0, BO, 0.15)
    for x in (-15, 15):
        arc(m, [(x, 7, 0), (x * 1.3, 9, 8), (x * 1.05, 8, 16)], 1.8, 0.2, SH)
    return m


def spit():
    m = Model(13, 11, 10)
    m.ellipsoid((0.6, 0, 4.6), (4.0, 3.4, 3.4), EG)
    m.ellipsoid((-3.6, 0, 4.6), (1.8, 1.6, 1.6), GU)
    m.dot(1.6, 0, 5.6, GL, 1.4)
    for y in (-2.6, 2.6):
        m.bar((3, y, 4.6), (-3, y, 4.6), 0.6, SH)
    m.soft = False
    return m


def gum():
    m = Model(36, 30, 3)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 24)
    r = np.hypot(X, Y * 1.2)
    m.fill((r < 17 - 6 * n) & (Z < 1.2), GU)
    m.fill((r < 12 - 6 * n) & (Z < 1.8) & (n > 0.5), EG)
    m.fill((r < 17 - 6 * n) & (r > 15.6 - 6 * n) & (Z < 1.8), FL)
    return m


def root():
    """Veins over the floor, out from a clutch. Dull: they do you no harm."""
    m = Model(58, 46, 3)
    g = np.random.default_rng(26)
    for i in range(9):
        a = i * 0.698 + g.uniform(-0.2, 0.2)
        p = [(2.0 * np.cos(a), 2.0 * np.sin(a), 0.5)]
        for k in range(4):
            a += g.uniform(-0.45, 0.45)
            p.append((p[-1][0] + 6.0 * np.cos(a), p[-1][1] + 4.8 * np.sin(a), 0.4))
        arc(m, p, 1.2, 0.3, SH if i % 3 else SH2)
    return m


def rib():
    """One of the arches the cradle hangs from, end on."""
    m = Model(20, 14, 58)
    arc(m, [(-5, 0, 0), (-7, 0, 16), (-3, 0, 36), (6, 0, 54)], 3.6, 0.6, SH)
    arc(m, [(-3.4, 2, 2), (-5.0, 2, 16), (-1.4, 2, 34), (6, 1, 50)], 1.6, 0.5, FL)
    for z, x in ((10, -7), (22, -7), (34, -5)):
        m.bar((x, 0, z), (x - 5 if x > -6 else x - 2.4, 0, z + 6), 1.2, BO, 0.15)
    m.ellipsoid((-4, 0, 1.5), (5.4, 6, 2.6), GU)
    return m


def comb(k):
    """A wall of cells, some sealed, some not."""
    m = Model(34, 10, 36)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 6, 30 + k)
    on = (np.abs(X) < 16) & (np.abs(Y) < 3) & (Z < 26 + 7 * n)
    m.fill(on, SH)
    g = np.random.default_rng(30 + k)
    for r in range(5):
        for c in range(4):
            x, z = -12 + c * 7.6 + (r % 2) * 3.8, 4 + r * 6.0
            if x > 15:
                continue
            d = np.maximum(np.abs(X - x) * 0.9 + np.abs(Z - z) * 0.5, np.abs(Z - z))
            m.fill(on & (d < 3.3) & (d > 2.4) & (Y > 1.6), RI)
            t = g.random()
            m.fill(on & (d < 2.5) & (Y > 1.0), EG if t < 0.45 else (0 if t < 0.7 else FL))
            if t < 0.45:
                m.dot(x, 2.6, z, GL, 0.9)
    return m


def gate():
    """It grew shut."""
    m = Model(18, 10, 28)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 40)
    web = (np.abs(X) < 8) & (np.abs(Y) < 1.6) & (Z < 24)
    m.fill(web & (np.abs(n - 0.5) < 0.22), GU)
    for i in range(5):
        x = -7 + i * 3.5
        arc(m, [(x, 0, 0), (x * 0.8, 1.6, 10), (x * 0.5, 0, 18), (x * 0.9, 0, 26)], 1.4, 0.3, SH if i % 2 else SH2)
    m.fill(web & (np.abs(Z - 12 - 0.05 * X ** 2) < 1.0), RI)
    m.ellipsoid((0, 1, 12.6), (2.4, 2.4, 2.8), FL)
    m.dot(0, 3, 12.6, GL, 1.0)
    return m


PARTS = {"torso": torso, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "sac": sac, "sac_end": lambda: sac(True), "veil": veil, "veil_end": lambda: veil(True), "claw": claw, "egg_x": egg_x, "nest": nest,
         "spit": spit, "gum": gum, "root": root, "rib": rib, "gate": gate}
for _k in range(2):
    PARTS["maw_%d" % _k] = lambda k=_k: maw(k)
    PARTS["egg_%d" % _k] = lambda k=_k: egg(k)
    PARTS["comb_%d" % _k] = lambda k=_k: comb(k)

if __name__ == "__main__":
    main(PARTS, "vx_hw_", "bosses3")
