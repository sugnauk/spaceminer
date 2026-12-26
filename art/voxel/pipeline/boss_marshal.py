"""The Glass Marshal, in loose parts (boss_kit.py), and the lens house she holds.

A tall officer in steel and mirror glass: a crown of clear blades, a cape of
glass feathers, a star on her chest that still means something to her. Clear Day
is longer than she is, with a glass bayonet, and she uses both ends.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    plume, plume_end    lengths of the cape
    gun_0..1, sabre     Clear Day (1: charged) and the glass sword
    pane_0..1, pane_x   standing mirrors, and one broken: her shots turn on them
    pane_2              one in an iron cage, that no bullet gets through
    lens_0..1           the great lens in the floor's middle, dark and lit
    spike, shard        glass out of the floor, glass in the air
    flag, gate

    python3 art/voxel/pipeline/boss_marshal.py [part ...]
"""
from boss_kit import Model, arc, cloth, limb, main, noise3, np, rr, rub

ST, ST2, DA, GL, GL2, LI, CL, BA = "gm_steel", "gm_steel2", "gm_dark", "gm_glass", "gm_glass2", "gm_lit", "gm_cloth", "gm_badge"


def torso():
    m = Model(15, 18, 16)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 2.6, 7.5, 11, 13), (3.5, 3.1, 4.8, 5.8, 3.2))
    deep = np.interp(Z, (0, 2.6, 7.5, 11, 13), (2.7, 2.5, 3.6, 3.4, 2.2))
    a = np.abs(Y)
    q = (a / wide) ** 2.5 + (np.abs(X) / deep) ** 2.4
    on = (q < 1) & (Z < 13)
    m.fill(on, CL)
    plate = (q < 1.36) & (Z > 4.6 + a * 0.35) & (Z < 12.6)
    m.fill(plate, ST)
    m.fill(plate & (np.abs(a - 2.0 - (Z - 5) * 0.32) < 0.4), GL)                         # facets, edges lit
    m.fill(plate & (Z < 5.6 + a * 0.35), ST2)
    m.fill(plate & (X > 0) & (a > 2.6 + (Z - 5) * 0.32), ST2)
    for z in (1.0, 2.4, 3.8):                                                     # frogging
        m.fill((q < 1.12) & (X > 0) & (np.abs(Z - z) < 0.35) & (a < 2.8), BA)
    # the star: five points, gold, off centre over the heart
    y, z = Y - 2.4, Z - 9.0
    t, r = np.arctan2(z, y), np.hypot(y, z)
    star = r < 1.15 + 0.85 * np.cos(5 * (t - np.pi / 2))
    m.fill(star & (X > 1.6) & (X < 4.4) & (q < 1.7), BA)
    m.fill((r < 0.6) & (X > 1.6) & (X < 4.6) & (q < 1.8), LI)
    m.bar((-2.0, -5.4, 12.2), (3.6, 1.0, 6.4), 0.6, BA)                                # a cord across
    m.fill((np.abs(Y) < 1.0) & (X < -2.4) & (q < 1.6) & (Z > 3) & (Z < 12), ST2)
    m.fill((np.abs(Y) < 0.5) & (X < -2.4) & (q < 1.8) & (Z > 4) & (Z < 11), LI)
    r = np.hypot(X + 0.2, Y)
    m.fill((r < 3.6) & (r > 2.4) & (Z > 11.6) & (Z < 14.6) & ((X < 1.2) | (Z < 12.8)), ST2)
    m.fill((r < 3.6) & (r > 2.4) & (Z > 14.0) & (Z < 14.6) & (X < 1.2), BA)
    return m


def hips():
    m = Model(12, 14, 9)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.4), (2.7, 3.9, 2.5), 1.4) < 0, CL)
    m.fill(rr((X, Y, Z - 7.0), (3.2, 4.5, 0.8), 0.7) < 0, ST2)
    m.box(2.8, -1.2, 6.2, 3.8, 1.2, 7.8, BA)
    for i in range(7):                                                            # a kilt of glass
        t = -2.6 + i * 0.87
        x, y = 3.0 * np.cos(t), 4.3 * np.sin(t)
        m.bar((x, y, 6.2), (x * 1.25, y * 1.2, 1.0 + (i % 2)), 1.0, GL2 if i % 2 else ST, 0.4)
    return m


def head():
    m = Model(16, 17, 24)
    X, Y, Z = m._grid()
    q = (np.abs(X) / 3.7) ** 2.4 + (np.abs(Y) / 3.3) ** 2.4 + (np.abs(Z - 4.6) / 4.6) ** 2.4
    m.fill(q < 1, ST)
    m.fill((q < 1.05) & (Z < 2.4), DA)
    # a face of one clear facet, keeled
    f = (np.abs(Y) < 2.9 - np.clip(2.4 - Z, 0, 3) * 0.6) & (X > 1.2) & (X < 4.8 - np.abs(Y) * 0.62) & (Z > 0.6) & (Z < 7.4)
    m.fill(f, GL2)
    m.fill(f & (np.abs(Y) < 0.45), GL)
    m.fill(f & (np.abs(Z - 4.8 + np.abs(Y) * 0.22) < 0.5), LI)
    m.fill((q < 1.2) & (np.abs(Z - 7.5) < 0.6) & (X > -2.5), BA)
    for i, (t, h) in enumerate(((0, 8.6), (0.5, 6.4), (-0.5, 6.4), (1.05, 7.6), (-1.05, 7.6), (1.65, 5.2), (-1.65, 5.2), (2.3, 6.4), (-2.3, 6.4))):      # the crown
        x, y = 2.8 * np.cos(t), 2.8 * np.sin(t)
        m.bar((x, y, 7.4), (x * 1.45, y * 1.55, 9.6 + h * 0.5), 0.95, GL, 0.7)
        m.bar((x * 1.45, y * 1.55, 9.6 + h * 0.5), (x * 1.3, y * 1.55, 9.0 + h * 1.35), 0.7, GL if i % 2 else LI, 0.15)
    for s in (-1, 1):
        m.fill((np.hypot(X + 0.3, Z - 4.6) < 1.5) & (Y * s > 2.8) & (Y * s < 4.0), ST2)
        m.fill((np.hypot(X + 0.3, Z - 4.6) < 0.8) & (Y * s > 3.4) & (Y * s < 4.3), LI)
    return m


def pad():
    """Three glass feathers standing off an epaulette."""
    m = Model(13, 13, 18)
    X, Y, Z = m._grid()
    q = (X / 3.6) ** 2 + ((Y - 0.4) / 3.0) ** 2
    m.fill((q < 1) & (np.abs(Z - 6.0 + 0.09 * (Y + 0.6) ** 2) < 1.0), ST)
    m.fill((q < 1.15) & (q > 0.75) & (np.abs(Z - 5.6 + 0.09 * (Y + 0.6) ** 2) < 0.6), BA)
    for x in np.arange(-3.0, 3.1, 1.2):
        m.bar((x, 3.2, 5.0), (x, 3.6, 2.2), 0.45, BA)
    for x, l, t in ((-2.0, 7.6, 1.6), (0.2, 9.6, 2.4), (2.2, 6.4, 1.8)):
        m.bar((x, 1.6, 6.4), (x - 0.8, 1.8 + t, 6.4 + l * 0.6), 0.9, GL2, 0.75)
        m.bar((x - 0.8, 1.8 + t, 6.4 + l * 0.6), (x - 1.8, 1.8 + t * 1.2, 6.4 + l), 0.75, GL, 0.1)
    return m


def arm():
    m, x, Y, z, q = limb(6.8, 7, [(0, 1.8, 1.8), (0.5, 2.0, 2.0), (1, 1.5, 1.5)], CL, DA)
    m.fill((q < 1.25) & (x > 2.0) & (x < 5.6) & (z > 0), ST)
    m.fill((q < 1.32) & (np.abs(x - 3.8) < 0.35) & (z > 0), BA)
    return m


def fore():
    m, x, Y, z, q = limb(7.8, 9, [(0, 1.6, 1.6), (0.4, 2.1, 2.1), (1, 1.5, 1.5)], ST2, DA)
    m.fill((q < 1.3) & (z > -0.2) & (x > 0.8) & (x < 7.2), ST)
    m.fill((q < 1.4) & (z > 0) & (np.abs(np.abs(Y) - 1.1) < 0.35) & (x > 1), GL)
    m.bar((-2.6, 0, 6.8), (-5.0, 0, 8.4), 0.9, GL, 0.15)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.7, 1.6, 1.8), 0.7) < 0, CL)
    m.fill((rr((X, Y, Z - 3), (2.0, 1.9, 2.0), 0.7) < 0) & (Z > 3.8), ST)
    return m


def thigh():
    m, x, Y, z, q = limb(8.0, 8, [(0, 2.0, 2.0), (0.35, 2.4, 2.5), (1, 1.6, 1.6)], CL, CL)
    m.fill((q < 1.25) & (z > 0.4) & (x > 1.6) & (x < 6.6), ST)
    m.fill((q < 1.02) & (np.abs(Y) > 1.5) & (np.abs(z) < 0.5), BA)                         # a stripe down the seam
    return m


def shin():
    m, x, Y, z, q = limb(8.0, 9, [(0, 1.7, 1.7), (0.3, 1.9, 2.1), (1, 1.3, 1.4)], DA, DA)
    m.fill((q < 1.35) & (z > 0) & (x > 0.4), ST)
    m.fill((q < 1.45) & (z > 0) & (np.abs(Y) < 0.4) & (x > 1.0), LI)
    m.fill((q < 1.25) & (np.abs(x - 1.0) < 0.45), BA)
    m.bar((-3.6, 0, 6.8), (-5.0, 0, 8.6), 1.0, GL, 0.2)
    return m


def foot():
    m = Model(12, 6, 4)
    X, Y, Z = m._grid()
    h = np.interp(X, (-3, 0, 5), (3.2, 2.8, 1.0))
    on = (np.abs(Y) < np.interp(X, (-3, 1, 5), (1.7, 1.8, 0.7))) & (X > -3) & (X < 5) & (Z < h)
    m.fill(on, DA)
    m.fill(on & (X > 1.8), ST)
    return m


def plume(end=False):
    """Glass feathers, lapped on a dark cloth."""
    m = cloth(7.0, 6.4 if not end else 7.0, 7.0 if not end else 6.0, CL, DA, None, 0.0 if not end else 2.6, 3)
    X, Y, Z = m._grid()
    x = X + 3.5
    for i, y in enumerate((-2.4, 0.0, 2.4)):
        for j in range(2):
            u = x - j * 3.4 - (1.2 if i == 1 else 0)
            on = (u > 0) & (u < 3.8) & (np.abs(Y - y) < 1.25 - np.clip(u - 2.2, 0, 2) * 0.7) & (m.g > 0)
            m.fill(on, GL2 if (i + j) % 2 else ST)
            m.fill(on & (np.abs(Y - y) < 0.35), GL)
            m.fill(on & (u > 3.0), LI if end else GL)
    return m


def gun(hot):
    """Clear Day. Grip at 0, muzzle at +x; two rails, a lens, a bayonet."""
    m = Model(58, 7, 14)
    X, Y, Z = m._grid()
    c = 7.0
    m.box(-1.0, -0.9, 1.6, 0.9, 0.9, 5.6, DA)
    m.fill(rr((X - 0.5, Y, Z - c), (5.4, 1.5, 2.0), 0.7) < 0, ST)
    m.fill((np.abs(Y) < 1.1) & (X > -12) & (X < -4) & (Z > c - 3.0 + (X + 12) * 0.16) & (Z < c + 0.9), ST)
    m.fill((np.abs(Y) < 1.2) & (X > -12.4) & (X < -11.2) & (Z > c - 3.4) & (Z < c + 1.2), BA)
    for s in (-1, 1):
        m.fill((X > 5) & (X < 24 + s) & (np.abs(Y) < 0.8) & (np.abs(Z - c - 1.35 * s) < 0.6), ST if s > 0 else ST2)
    m.fill((X > 5) & (X < 24) & (np.abs(Y) < 0.6) & (np.abs(Z - c) < 0.7), LI if hot else GL2)
    for x in (8, 12, 16, 20):
        m.fill((np.abs(X - x) < 0.6) & (rr((Y, Z - c), (1.3, 2.3), 0.4) < 0), GL if hot else ST2)
        m.bar((x, 0, c + 1.8), (x + 1.4, 0, c + 4.0), 0.55, GL, 0.15)
    m.fill((np.hypot(Y, Z - c - 3.4) < 1.5) & (X > -1.6) & (X < 4.4), ST2)
    m.fill((np.hypot(Y, Z - c - 3.4) < 1.0) & ((np.abs(X - 4.4) < 0.5) | (np.abs(X + 1.6) < 0.5)), LI)
    x = X - 17.0
    low = c - 2.2 - np.interp(x, (0, 2.4, 8, 11), (0.4, 1.8, 1.2, 0.0))
    b = (x > 0) & (x < 11) & (Z > low) & (Z < c - 1.6) & (np.abs(Y) < 0.5)
    m.fill(b, GL)
    m.fill(b & (Z < low + 0.6), LI)
    m.soft = False
    return m


def sabre():
    m = Model(36, 7, 9)
    X, Y, Z = m._grid()
    m.bar((-3.4, 0, 3.4), (2.0, 0, 3.4), 0.9, DA)
    m.dot(-3.8, 0, 3.4, BA, 1.2)
    arc(m, [(-3.2, 0, 3.0), (-1.4, 0, 0.8), (1.6, 0, 1.0), (2.6, 0, 3.0)], 0.5, 0.5, BA)
    m.fill((np.abs(X - 2.6) < 0.6) & (np.hypot(Y, Z - 3.4) < 1.9), BA)
    x = X - 3.0
    mid = 3.4 + 0.012 * x ** 2
    half = np.interp(x, (0, 8, 13.6), (1.0, 1.2, 0.1))
    b = (x > 0) & (x < 13.6) & (np.abs(Z - mid) < half) & (np.abs(Y) < 0.5)
    m.fill(b, GL)
    m.fill(b & (Z < mid - half + 0.7), LI)
    m.soft = False
    return m


# ------------------------------------------------------------ the lens house


def pane(k):
    """A standing mirror on an iron foot, wide in y, seen from both sides."""
    m = Model(12, 34, 34)
    X, Y, Z = m._grid()
    h = (30.0, 27.0)[k]
    m.fill((np.abs(X) < 4.4) & (np.abs(Y) < 14.6) & (Z < 1.6), ST2)
    for s in (-1, 1):
        m.fill((np.abs(X) < 1.6) & (np.abs(Y - 14.0 * s) < 1.4) & (Z < h), ST)
        m.bar((3.6, 13.6 * s, 1), (0.4, 13.6 * s, 9), 0.8, ST2)
        m.bar((-3.6, 13.6 * s, 1), (-0.4, 13.6 * s, 9), 0.8, ST2)
        m.dot(0, 14.0 * s, h + 0.6, LI, 1.1)
    on = (np.abs(X) < 0.8) & (np.abs(Y) < 12.8) & (Z > 2) & (Z < h)
    m.fill(on, GL2)
    m.fill(on & (np.abs((Y + Z * 0.8 + 40) % 13 - 3) < 1.5), GL)
    m.fill(on & (np.abs((Y + Z * 0.8 + 40) % 13 - 6) < 0.5), LI)
    m.fill((np.abs(X) < 1.3) & (np.abs(Y) < 13.4) & ((np.abs(Z - 2.2) < 0.6) | (np.abs(Z - h) < 0.7)), ST)
    return m


def pane_hard():
    """The tougher kind: thick posts, a braced foot, and bars over the glass."""
    m = Model(16, 38, 38)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 5.6) & (np.abs(Y) < 16.4) & (Z < 2.4), DA)
    m.fill((np.abs(X) < 4.6) & (np.abs(Y) < 15.4) & (np.abs(Z - 2.6) < 0.6), ST2)
    on = (np.abs(X) < 1.0) & (np.abs(Y) < 12.8) & (Z > 3) & (Z < 32)
    m.fill(on, GL2)
    m.fill(on & (np.abs((Y - Z * 0.8 + 60) % 13 - 3) < 1.7), GL)
    m.fill(on & (np.abs((Y - Z * 0.8 + 60) % 13 - 6.4) < 0.5), LI)
    for s in (-1, 1):
        m.fill((np.abs(X) < 2.5) & (np.abs(Y - 14.6 * s) < 1.9) & (Z < 34), ST)
        m.fill((np.abs(X) < 2.9) & (np.abs(Y - 14.6 * s) < 2.3) & (np.abs(Z % 10 - 5) < 0.9) & (Z < 34), ST2)
        for x in (-1, 1):
            m.bar((5.0 * x, 13.8 * s, 2), (1.6 * x, 14.4 * s, 15), 1.0, ST2)
        m.dot(0, 14.6 * s, 35.2, BA, 1.5)
        for y in (-6.6, 0, 6.6):                         # the cage: thin rods, both sides of the glass
            m.fill((np.abs(X - 1.9 * s) < 0.7) & (np.abs(Y - y) < 0.6) & (Z > 3) & (Z < 32), DA)
    m.fill((np.abs(X) < 2.5) & (np.abs(Y) < 14) & ((np.abs(Z - 32.6) < 1.1) | (np.abs(Z - 3.4) < 0.8)), ST)
    m.fill((np.abs(X) < 2.8) & (np.abs(Y) < 3.0) & (np.abs(Z - 34) < 1.6), BA)
    return m


def pane_x():
    m = Model(30, 38, 14)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 40)
    m.fill((np.abs(X) < 4.4) & (np.abs(Y) < 14.6) & (Z < 1.6), ST2)
    m.fill((np.abs(X) < 0.8) & (np.abs(Y) < 12.8) & (Z > 1) & (Z < 2 + 9 * n * (0.4 + np.abs(Y) / 13)), GL)
    for s in (-1, 1):
        m.fill((np.abs(X) < 1.6) & (np.abs(Y - 14 * s) < 1.4) & (Z < 10 + 2 * s), ST)
    r = np.random.default_rng(12)
    for _ in range(34):
        x, y, a, l = r.uniform(-13, 13), r.uniform(-16, 16), r.uniform(0, 3.1), r.uniform(0.8, 2.6)
        m.bar((x, y, 0.4), (x + l * np.cos(a), y + l * np.sin(a), 0.5 + r.random() * 1.4), 0.55, (GL, GL2, LI)[r.integers(3)], 0.15)
    return m


def lens(lit):
    """Flat in the deck: a ring of iron round a disc of glass."""
    m = Model(64, 64, 4)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    t = np.arctan2(Y, X)
    m.fill((r < 31) & (r > 26) & (Z < 1.6), ST2)
    m.fill((r < 31) & (r > 26) & (np.abs((t * 8 / np.pi) % 1 - 0.5) < 0.12) & (Z < 2.2), BA)
    m.fill((np.abs(r - 26.4) < 0.7) & (Z < 2.2), ST)
    disc = (r < 26) & (Z < 1.0)
    m.fill(disc, GL2 if lit else DA)
    f = np.abs((r + 1.4 * np.abs(np.sin(t * 4))) % 5.2 - 2.6) < 0.45
    m.fill(disc & f, LI if lit else GL2)
    m.fill(disc & (np.abs(np.sin(t * 4)) < 0.06), GL if lit else ST2)
    m.fill((r < 3.4) & (Z < 1.4), LI if lit else GL2)
    m.soft = False
    return m


def spike():
    m = Model(20, 20, 26)
    r = np.random.default_rng(14)
    for i in range(9):
        a, d = i * 2.4, 1.2 + (i % 4) * 1.5
        x, y, h = d * np.cos(a), d * np.sin(a), 24 - d * 3.2 + r.uniform(-2, 2)
        m.bar((x, y, 0), (x * 2.0, y * 2.0, h), 1.8, (GL2, GL, ST)[i % 3] if i else GL, 0.1)
        m.bar((x, y, h * 0.4), (x * 2.0, y * 2.0, h), 0.7, LI, 0.1)
    return m


def shard():
    """In the air or stood in the floor: point at +x."""
    m = Model(18, 6, 4)
    X, Y, Z = m._grid()
    half = np.interp(X, (-8, -3, 8), (0.3, 2.0, 0.1))
    on = (np.abs(Y) < half) & (np.abs(Z - 2) < 0.8) & (np.abs(X) < 8)
    m.fill(on, GL)
    m.fill(on & (np.abs(Y) < 0.4), LI)
    m.fill(on & (Y > half - 0.6), GL2)
    m.soft = False
    return m


def flag():
    m = Model(12, 5, 44)
    X, Y, Z = m._grid()
    m.bar((-4, 0, 0), (-4, 0, 43), 0.6, BA)
    m.fill((rr((X + 4, Y), (2.4, 2.2), 0.6) < 0) & (Z < 1.6), ST2)
    on = (X > -4) & (X < 5) & (np.abs(Y - 0.6 * np.sin(X * 0.8)) < 0.5) & (Z > 16 + np.abs(X - 0.5) * 0.7) & (Z < 41)
    m.fill(on, CL)
    m.fill(on & ((X > 4) | (Z > 40)), BA)
    y, z = X - 0.6, Z - 31
    t, r = np.arctan2(z, y), np.hypot(y, z)
    m.fill(on & (r < 2.2 + 1.2 * np.cos(5 * (t - np.pi / 2))), BA)
    return m


def gate():
    m = Model(17, 7, 29)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 1.0) & (Z < 27), GL2)
    m.fill((np.abs(Y) < 1.0) & (Z < 27) & (np.abs((X + Z * 0.7) % 9 - 3) < 1.1), GL)
    for z in (1.2, 9.6, 18.0, 26.4):
        m.fill((np.abs(Y) < 2.2) & (np.abs(Z - z) < 0.9), ST)
    m.fill((np.abs(Y) < 2.2) & (np.abs(np.abs(X) - 7.6) < 0.8) & (Z < 27), ST2)
    for x in (-5, 0, 5):
        m.dot(x, 0, 27.8, LI, 0.9)
    return m


PARTS = {"torso": torso, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "plume": plume, "plume_end": lambda: plume(True), "sabre": sabre, "pane_x": pane_x, "pane_2": pane_hard, "spike": spike, "shard": shard, "flag": flag, "gate": gate}
for _k in range(2):
    PARTS["gun_%d" % _k] = lambda k=_k: gun(k)
    PARTS["pane_%d" % _k] = lambda k=_k: pane(k)
    PARTS["lens_%d" % _k] = lambda k=_k: lens(k)

if __name__ == "__main__":
    main(PARTS, "vx_marsh_", "bosses2")
