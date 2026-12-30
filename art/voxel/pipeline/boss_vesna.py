"""Vesna Kroll, in loose parts (boss_kit.py), and the drill yard she waits in.

A scout in a Falconer suit, all legs and edges: a falcon's helmet, a bar of
visor, and folded on her back two wings of gold blades that open when she
leaves the ground. A Caromel in one hand, whose rounds turn on walls, and a
talon down the other forearm.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    wing_a, wing_b    the inner and the outer half of one wing
    sash, sash_end    what is left of three armies' colours
    gun, talon, round, mine
    slab_0..1, slab_x   poured blocks: rounds turn on them until they break
    mast_0..1, mast_x   floodlights, off, on and shot out
    post, wall_0..1, gate

    python3 art/voxel/pipeline/boss_vesna.py [part ...]
"""
from boss_kit import Model, V, arc, cloth, limb, main, noise3, np, rr, rub, speck

NA, NA2, GO, VI, ST, WI, HT, CO = "vk_navy", "vk_navy2", "vk_gold", "vk_visor", "vk_steel", "vk_wing", "vk_hot", "vk_conc"


def torso():
    m = Model(16, 18, 17)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 2.6, 7.5, 11, 13), (3.3, 2.9, 4.4, 5.6, 3.0))
    deep = np.interp(Z, (0, 2.6, 7.5, 11, 13), (2.6, 2.4, 3.6, 3.4, 2.2))
    a = np.abs(Y)
    q = (a / wide) ** 2.4 + (np.abs(X) / deep) ** 2.4
    m.fill((q < 1) & (Z < 13), NA2)
    keel = (q < 1.40) & (Z > 4.4 + a * 0.75) & (Z < 12.8 - a * 0.15)                   # a breastplate with a keel, like a bird's
    m.fill(keel, NA)
    m.fill(keel & (Z < 5.3 + a * 0.75), GO)
    m.fill((a < 0.7) & (X > 2.4) & (q < 1.9) & (Z > 4) & (Z < 12), NA)
    m.fill((np.hypot(Y, Z - 9.6) < 1.1) & (X > 3.0) & (X < 5.0), VI)
    for s in (-1, 1):
        m.fill(keel & (X > 0) & (np.abs(Y * s - 2.4 - (Z - 8) * 0.4) < 0.4), GO)
        m.fill((np.hypot(Y - 2.6 * s, Z - 10.4) < 1.8) & (X < -2.0) & (X > -4.8), ST)       # where the wings are hinged
        m.fill((np.hypot(Y - 2.6 * s, Z - 10.4) < 0.9) & (X < -2.0) & (X > -5.2), VI)
    for z in (1.0, 2.8):
        m.fill((q < 1.12) & (np.abs(Z - z) < 0.4), ST)
    r = np.hypot(X + 0.2, Y)
    m.fill((r < 3.5) & (r > 2.2) & (Z > 11.8) & (Z < 14.6 - 0.3 * X), NA)
    m.fill((r < 3.5) & (r > 2.2) & (np.abs(Z - 14.2 + 0.3 * X) < 0.5), GO)
    return rub(m, (NA,), ST, 3, 0.72)


def hips():
    m = Model(12, 14, 9)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.4), (2.6, 3.7, 2.4), 1.4) < 0, NA2)
    m.fill(rr((X, Y, Z - 7.0), (3.1, 4.3, 0.7), 0.7) < 0, ST)
    m.box(2.6, -1.0, 6.3, 3.7, 1.0, 7.8, GO)
    for s in (-1, 1):
        m.fill(rr((X, Y - 4.4 * s, Z - 4.8), (2.2, 0.9, 2.2), 0.6) < 0, NA)
        m.fill((np.abs(Z - 3.0) < 0.4) & (rr((X, Y - 4.4 * s, Z - 4.8), (2.2, 1.0, 2.2), 0.6) < 0), GO)
        m.bar((2.8, 2.6 * s, 6.4), (2.8, 3.0 * s, 4.4), 0.8, ST)
    return m


def head():
    m = Model(20, 15, 19)
    X, Y, Z = m._grid()
    q = (np.abs(X + 0.2) / 3.8) ** 2.3 + (np.abs(Y) / 3.3) ** 2.3 + (np.abs(Z - 4.7) / 4.4) ** 2.3
    m.fill(q < 1, NA)
    m.fill((q < 1.04) & (Z < 2.2), NA2)
    beak = (np.abs(Y) < 1.9 - (X - 2.4) * 0.42) & (X > 2.0) & (X < 7.0) & (Z < 6.4 - (X - 2.4) * 0.55) & (Z > 3.0 - (X > 5.6) * 0.9 - (X - 2.4) * 0.12)
    m.fill(beak, GO)
    m.fill(beak & (Z < 3.6) & (X < 5.4), NA2)
    vis = (np.abs(Z - 5.6 - 0.22 * (np.abs(Y) - 1.4)) < 0.85) & (X > 0.4) & (q < 1.22) & (np.abs(Y) > 0.7)
    m.fill(vis, VI)
    m.fill((q < 1.16) & (np.abs(Y) < 0.8) & (Z > 6) & (X > -2), GO)
    for s in (-1, 1):                                                             # ears swept back into a crest
        for i, (z0, l, u) in enumerate(((7.6, 8.4, 5.6), (6.4, 6.6, 3.0), (5.0, 4.6, 1.0))):
            m.bar((-0.6 - i * 0.4, 2.6 * s, z0), (-1.0 - l, (3.6 + i * 0.6) * s, z0 + u), 1.0 - i * 0.1, NA if i % 2 == 0 else ST, 0.2)
            m.dot(-0.8 - l, (3.6 + i * 0.6) * s, z0 + u, GO, 0.6)
        m.fill((np.hypot(X + 0.4, Z - 4.4) < 1.3) & (Y * s > 2.7) & (Y * s < 4.0), ST)
    return m


def pad():
    m = Model(13, 12, 13)
    X, Y, Z = m._grid()
    for i in range(3):                                                            # three feathers, lapped
        z = 7.2 - i * 1.9
        q = (X / (4.0 - 0.2 * i)) ** 2 + ((Y - 0.2 - 0.8 * i) / 2.9) ** 2
        lap = (q < 1) & (np.abs(Z - z + 0.13 * (Y - 0.8 * i + 0.6) ** 2) < 0.9) & (Y > -3 + i * 1.6)
        m.fill(lap, NA if i % 2 == 0 else NA2)
        m.fill(lap & (q > 0.74), GO)
    m.bar((-1.2, 0.6, 7.6), (-4.4, 2.4, 11.0), 0.9, WI, 0.15)
    return m


def arm():
    m, x, Y, z, q = limb(6.8, 7, [(0, 1.7, 1.7), (0.5, 1.9, 1.9), (1, 1.4, 1.4)], NA2, NA2)
    m.fill((q < 1.25) & (x > 2.0) & (x < 5.6) & (z > 0), NA)
    m.fill((q < 1.32) & (np.abs(x - 5.2) < 0.35), GO)
    return m


def fore():
    m, x, Y, z, q = limb(7.8, 9, [(0, 1.5, 1.5), (0.4, 2.0, 2.1), (1, 1.4, 1.4)], NA, NA2)
    m.fill((q < 1.3) & (z > 0.2) & (x > 0.8) & (x < 7.0), NA)
    m.fill((q < 1.4) & (z > 0) & (np.abs(Y) < 0.4) & (x > 1), GO)
    m.bar((-2.6, 0, 6.6), (-5.2, 0, 8.4), 0.9, ST, 0.15)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.6, 1.5, 1.7), 0.7) < 0, NA2)
    m.fill((rr((X, Y, Z - 3), (1.9, 1.8, 1.9), 0.7) < 0) & (Z > 3.8), ST)
    return m


def thigh():
    m, x, Y, z, q = limb(8.0, 8, [(0, 2.0, 2.0), (0.3, 2.4, 2.6), (1, 1.4, 1.4)], NA2, NA2)
    m.fill((q < 1.25) & (z > 0.3) & (x > 1.4) & (x < 6.8), NA)
    m.fill((q < 1.35) & (z > 0.3) & (np.abs(np.abs(Y) - 1.2) < 0.35) & (x > 1.6) & (x < 6.6), GO)
    return m


def shin():
    m, x, Y, z, q = limb(8.0, 9, [(0, 1.5, 1.6), (0.3, 1.7, 2.0), (1, 1.1, 1.2)], ST, NA2)
    m.fill((q < 1.3) & (z > 0) & (x > 0.4), NA)
    m.fill((q < 1.42) & (z > 0) & (np.abs(Y) < 0.4), GO)
    m.bar((-3.6, 0, 6.6), (-5.4, 0, 8.8), 0.9, GO, 0.15)
    m.fill((q < 1.3) & (z < -0.6) & (np.abs(x - 4) < 1.6), VI)                            # jump jets
    return m


def foot():
    """Three claws forward, one back."""
    m = Model(14, 9, 4)
    X, Y, Z = m._grid()
    m.fill((rr((X + 0.6, Y), (2.6, 1.7), 0.8) < 0) & (Z < 2.8), NA2)
    for y in (-2.0, 0, 2.0):
        arc(m, [(1.0, y * 0.5, 1.8), (3.6, y, 1.6), (5.8, y * 1.2, 0.4)], 0.9, 0.3, ST)
        m.dot(5.6, y * 1.2, 0.5, GO, 0.6)
    m.bar((-2.6, 0, 1.6), (-5.4, 0, 0.5), 0.7, ST, 0.25)
    return m


def wing(outer):
    """Along x from its hinge, flight blades out to -y, thin in z."""
    m = Model(26 if not outer else 34, 26, 4)
    X, Y, Z = m._grid()
    L = 11.0 if not outer else 13.0
    x = X + (11.0 if not outer else 15.0)
    m.bar((x.min() * 0 - (11.0 if not outer else 15.0), 0, 2), (L - (11.0 if not outer else 15.0), 0, 2), 1.1, NA, 0.8)
    n = 5 if not outer else 7
    for i in range(n):
        u = (i + 0.6) / n
        x0 = u * L - (11.0 if not outer else 15.0)
        l = (8.6 + 2.0 * u) if not outer else (11.4 - 1.0 * i * 0.4)
        a = -1.45 + (0.18 if not outer else 0.16) * i                                  # they fan towards the tip
        tip = (x0 + l * np.cos(a), l * np.sin(a), 1.6)
        m.bar((x0, -0.4, 1.8), tip, 0.95, ST, 0.35)
        m.dot(tip[0], tip[1], tip[2], HT, 0.45)
    m.dot(-(11.0 if not outer else 15.0), 0, 2, ST, 1.4)
    m.soft = False
    return m


def jets():
    """The pack that lifts her, between her wings: two burners and a tank."""
    m = Model(10, 14, 15)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 8.0), (2.0, 2.0, 4.4), 1.2) < 0, NA2)
    m.fill((rr((X, Y, Z - 8.0), (2.3, 2.3, 4.4), 1.2) < 0) & (np.abs(Z - 9.6) < 0.5), ST)
    for s in (-1, 1):
        r = np.hypot(X + 0.4, Y - 3.6 * s)
        m.fill((r < 2.2) & (Z > 4.0) & (Z < 12.0), ST)
        m.fill((r < 2.5) & (np.abs(Z - 10.6) < 0.5), NA)
        m.fill((r < 1.4 + (4.6 - Z) * 0.35) & (Z > 1.4) & (Z < 4.6), NA2)
        m.fill((r < 1.2) & (Z > 1.2) & (Z < 2.4), HT)
        m.bar((0, 1.4 * s, 11.4), (-0.4, 3.6 * s, 12.4), 0.6, NA)
    m.soft = False
    return m


def sash(end=False):
    m = cloth(6.0, 4.2 if not end else 4.0, 4.0 if not end else 3.0, "tt_hide", "tt_hide2", GO, 0.0 if not end else 3.0, 4, 1.2)
    return m


def gun():
    """The Caromel: a fat drum, a short fluted barrel. Grip at 0, muzzle +x."""
    m = Model(34, 9, 13)
    X, Y, Z = m._grid()
    c = 6.6
    m.box(-0.9, -0.8, 1.2, 0.9, 0.8, 5.0, NA2)
    m.fill(rr((X - 1.0, Y, Z - c), (4.6, 1.5, 1.7), 0.7) < 0, GO)
    r = np.hypot(X - 4.2, Z - c + 2.6)
    m.fill((r < 2.9) & (np.abs(Y) < 1.8), ST)
    m.fill((r < 2.0) & (np.abs(Y) < 2.1) & (np.floor(np.arctan2(Z - c + 2.6, X - 4.2) * 3 / np.pi + 9) % 2 == 0), HT)
    d = np.hypot(Y, Z - c)
    m.fill((d < 1.5) & (X > 5) & (X < 14), NA)
    m.fill((d < 1.8) & (X > 5) & (X < 14) & (np.floor(X * 0.8) % 2 == 0), GO)
    m.fill((d < 2.1 + (X - 14) * 0.3) & (X > 13.4) & (X < 16), ST)
    m.fill((d < 1.0) & (X > 14.6) & (X < 16.4), HT)
    m.fill((np.abs(Y) < 0.9) & (X > -8) & (X < -2.6) & (np.abs(Z - c + 0.4 + (X + 2.6) * 0.14) < 1.0), NA)
    m.bar((0, 0, c + 1.8), (6, 0, c + 2.8), 0.5, ST)
    m.soft = False
    return m


def talon():
    """Three blades side by side off a bracer, points at +x."""
    m = Model(40, 9, 6)
    for y in (-1.9, 0, 1.9):
        arc(m, [(-1, y, 2.4), (8, y * 1.15, 3.0), (18 - abs(y) * 1.4, y * 1.3, 1.6)], 0.85, 0.2, ST)
        arc(m, [(3, y, 1.9), (9, y * 1.15, 2.2), (17 - abs(y) * 1.4, y * 1.3, 1.2)], 0.4, 0.15, VI)
    X, Y, Z = m._grid()
    m.fill(rr((X + 1.4, Y, Z - 2.4), (1.6, 3.0, 1.2), 0.6) < 0, GO)
    m.soft = False
    return m


def round_():
    m = Model(13, 5, 5)
    m.bar((-5, 0, 2), (4.4, 0, 2), 0.7, WI, 0.9)
    m.dot(4.4, 0, 2, HT, 1.4)
    m.soft = False
    return m


def mine():
    m = Model(10, 10, 6)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((r < 3.4) & (Z < 2.2), ST)
    m.fill((r < 2.4) & (Z < 3.4), GO)
    m.dot(0, 0, 3.4, HT, 1.0)
    for i in range(3):
        a = i * 2.094
        m.bar((2.6 * np.cos(a), 2.6 * np.sin(a), 1.4), (4.6 * np.cos(a), 4.6 * np.sin(a), 0.4), 0.6, NA2)
    return m


# ----------------------------------------------------------------- her yard


def slab(k):
    """A poured block, chipped, painted once."""
    m = Model(36, 12, 24)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 30 + k)
    w = 4.6 - np.clip(Z, 0, 6) * 0.22
    on = (np.abs(X) < 16) & (np.abs(Y) < w) & (Z < 20 - 1.6 * (n > 0.68) * (np.abs(X) > 11))
    m.fill(on, CO)
    m.fill(on & (Z < 2), "vk_steel")
    m.fill(on & (np.abs(np.abs(X) - 14.6) < 0.9), ST)
    m.fill(on & (Z > 15.6) & (Z < 18.2) & (np.floor((X + Z) / 2.6 + 40) % 2 == 0), GO)
    m.fill(on & (Z > 15.6) & (Z < 18.2) & (np.floor((X + Z) / 2.6 + 40) % 2 == 1), NA2)
    if k:
        m.fill(on & (Y > 2) & (np.abs(X + 5) < 0.8) & (Z > 5) & (Z < 13), "vk_navy2")
        m.fill(on & (Y > 2) & (np.abs(np.hypot(X - 4, Z - 9) - 3) < 0.7), "vk_navy2")
    g = np.random.default_rng(8 + k)
    for _ in range(9):                                                            # her shooting
        x, z = g.uniform(-13, 13), g.uniform(4, 15)
        m.fill(on & (Y > 2.4) & (np.hypot(X - x, Z - z) < 0.9), "soot")
    for x in (-9, 0, 9):
        m.bar((x, 0, 19), (x + 0.6, 0.4, 22.6), 0.4, "rm_plate2")
    return m


def slab_x():
    m = Model(42, 26, 10)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 33)
    m.fill((np.abs(X) < 16) & (np.abs(Y) < 4.6) & (Z < 1.5 + 7 * n - 0.1 * np.abs(X)), CO)
    g = np.random.default_rng(3)
    for _ in range(20):
        x, y, s = g.uniform(-18, 18), g.uniform(-9, 9), g.uniform(0.8, 2.6)
        m.fill(rr((X - x, Y - y + 0.3 * (Z - 1), Z - s * 0.6), (s * 1.3, s, s * 0.7), 0.3) < 0, (CO, CO, ST)[g.integers(3)])
    for x in (-9, 0, 9):
        m.bar((x, 0, 2), (x + 2.4, 2.0, 9.0), 0.4, "rm_plate2")
    return m


def mast(k):
    """A floodlight. k: 0 off, 1 lit, 2 shot out and hanging."""
    m = Model(20, 16, 62)
    X, Y, Z = m._grid()
    m.fill((rr((X, Y), (4.6, 4.6), 1.0) < 0) & (Z < 3), CO)
    top = 52
    for x, y in ((-2, -1.4), (2, -1.4), (0, 2)):
        m.bar((x, y, 2), (x * 0.5, y * 0.5, top), 0.6, ST)
    for z in range(6, top, 7):
        m.bar((-1.8, -1.2, z), (1.8, -1.2, z + 3.5), 0.35, ST)
        m.bar((1.8, -1.2, z), (0, 1.8, z + 3.5), 0.35, ST)
    dz = -5 if k == 2 else 0
    tilt = 0.5 if k == 2 else 0.0
    for x in (-4.6, 0, 4.6):
        z = top + 4 + dz + x * tilt
        m.fill(rr((X - x, Y - 1.4, Z - z), (2.0, 1.6, 2.4), 0.6) < 0, NA2)
        m.fill(rr((X - x, Y - 3.0, Z - z), (1.6, 0.6, 1.9), 0.4) < 0, HT if k == 1 else "soot")
    m.bar((-7, 0, top + 1 + dz - 7 * tilt), (7, 0, top + 1 + dz + 7 * tilt), 0.7, ST)
    return m


def post():
    """Something to shoot at: a board man with three armies' badges nailed on."""
    m = Model(16, 8, 34)
    X, Y, Z = m._grid()
    m.fill((np.abs(X) < 0.9) & (np.abs(Y) < 0.9) & (Z < 26), "rm_plate2")
    body = (np.abs(Y - 1.2) < 0.6) & (((np.abs(X) < 5.4 - np.abs(Z - 17) * 0.2) & (Z > 9) & (Z < 24)) | (np.hypot(X, Z - 27.5) < 3.2))
    m.fill(body, "rm_horn")
    m.fill(body & (np.abs(np.hypot(X, Z - 17) - 3.6) < 0.6), "tt_hide")
    m.fill(body & (np.hypot(X, Z - 17) < 1.4), "tt_hide")
    for x, z, c in ((-2.4, 21.6, "rm_rust"), (0, 22.4, "rm_blue"), (2.4, 21.6, GO)):
        m.dot(x, 2.0, z, c, 1.1)
    g = np.random.default_rng(5)
    for _ in range(8):
        m.fill(body & (np.hypot(X - g.uniform(-3, 3), Z - g.uniform(12, 29)) < 0.7), "soot")
    return m


def wall(k):
    """Two tiles of an old fort: poured panel, bags on top, wire."""
    m = Model(34, 14, 23)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 50 + k)
    on = (np.abs(X) < 16.6) & (np.abs(Y) < 3.4 - 0.1 * np.clip(Z, 0, 8)) & (Z < 13)
    m.fill(on, CO)
    m.fill(on & (np.abs(np.abs(X) - 15.6) < 0.7), ST)
    m.fill(on & (n > 0.70), ST)
    m.fill(on & (Z < 1.6), ST)
    if k:
        m.fill(on & (np.abs(Z - 8) < 1.2), NA)
        m.fill(on & (np.abs(Z - 9.8) < 0.5), GO)
    g = np.random.default_rng(70 + k)
    for row, z in ((0, 14.4), (1, 16.8)):
        for i in range(5):
            x = -13.4 + i * 6.6 + row * 3.0
            if x < 15:
                m.ellipsoid((x, g.uniform(-0.6, 0.6), z), (3.4, 2.9, 1.5), "dirt" if "dirt" in V.M else "rm_plate2")
    for i in range(12):
        a = i * 1.15
        m.bar((-16 + i * 2.8, 1.6 * np.cos(a), 19.6 + 1.6 * np.sin(a)), (-13.2 + i * 2.8, 1.6 * np.cos(a + 1.15), 19.6 + 1.6 * np.sin(a + 1.15)), 0.35, ST)
    return m


def gate():
    m = Model(17, 9, 25)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 2.2) & (Z < 20), ST)
    m.fill((np.abs(Y) < 2.4) & (Z > 7) & (Z < 13) & (np.floor((X + Z) / 3 + 40) % 2 == 0), GO)
    m.fill((np.abs(Y) < 2.4) & (Z > 7) & (Z < 13) & (np.floor((X + Z) / 3 + 40) % 2 == 1), NA2)
    m.fill((np.abs(Y) < 2.9) & (np.abs(np.abs(X) - 7.4) < 0.9) & (Z < 21), NA2)
    m.fill((np.abs(Y) < 2.8) & (np.abs(Z - 20.4) < 0.8), NA)
    for x in (-4, 0, 4):
        m.dot(x, 0, 21.8, HT, 0.8)
    return m


PARTS = {"torso": torso, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "wing_a": lambda: wing(False), "wing_b": lambda: wing(True), "jets": jets, "sash": sash, "sash_end": lambda: sash(True), "gun": gun, "talon": talon, "round": round_, "mine": mine,
         "slab_x": slab_x, "post": post, "gate": gate, "mast_x": lambda: mast(2)}
for _k in range(2):
    PARTS["slab_%d" % _k] = lambda k=_k: slab(k)
    PARTS["mast_%d" % _k] = lambda k=_k: mast(k)
    PARTS["wall_%d" % _k] = lambda k=_k: wall(k)

if __name__ == "__main__":
    main(PARTS, "vx_vk_", "bosses3")
