"""Ivy Sorrow, in loose parts (boss_kit.py), and the graves she fights over.

A grave robber in black lacquer and gold: a red demon's mask, white horns and
a mane, a spade ground to an edge, and the Leech on her left hand, which pumps
what it drinks into a glass drum on her back.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    tank_0..2     the drum: empty, half full, swollen
    tail, tail_end, hair, hair_end      lengths of coat and mane
    spade, gun
    stone_0..2, stone_x, pit, lantern, lantern_x, mound, clod, gate, box

    python3 art/voxel/pipeline/boss_ivy.py [part ...]
"""
from boss_kit import Model, arc, cloth, limb, main, noise3, np, rr, rub, speck

LAC, LAC2, GOLD = "iv_lac", "iv_lac2", "iv_gold"


def torso():
    m = Model(14, 17, 14)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 2, 6, 9.5, 12), (3.7, 3.5, 5.0, 5.9, 3.4))
    deep = np.interp(Z, (0, 2, 6, 9.5, 12), (2.9, 2.8, 3.9, 3.7, 2.4))
    q = (np.abs(Y) / wide) ** 2.6 + (np.abs(X) / deep) ** 2.4
    on = (q < 1) & (Z < 12)
    m.fill(on, "iv_cloth")
    # a laced breastplate: five lames, each lapping the one below
    for i in range(5):
        z = 3.2 + i * 1.7
        lap = (q < 1.32 - 0.03 * i) & (Z > z) & (Z < z + 1.7) & (Z < 11.4)
        m.fill(lap, LAC if i % 2 else LAC2)
        m.fill(lap & (Z > z + 1.1) & (q > 1.02), GOLD if i in (0, 4) else LAC)
        m.fill(lap & (q > 1.05) & (np.floor(Y * 1.0 + 0.5) % 3 == 0) & (Z < z + 1.1), "iv_red2")
    m.fill((q < 1.36) & (Z > 0.4) & (Z < 3.0), "iv_red")                       # a sash, knotted at the hip
    m.fill((q < 1.40) & (np.abs(Z - 1.7) < 0.45), GOLD)
    m.ellipsoid((2.4, 3.6, 1.8), (1.6, 1.5, 1.5), "iv_red")
    v = np.abs(Y) - (Z - 7.0) * 0.55                                           # the open collar
    m.fill(on & (X > 1.5) & (v < 0) & (Z > 8.0), "iv_cloth")
    m.fill((q < 1.40) & (X > 1.2) & (np.abs(v) < 0.5) & (Z > 7.4) & (Z < 11.8), GOLD)
    r = np.hypot(X, Y)
    m.fill((r < 2.9) & (r > 1.6) & (Z > 10.8) & (Z < 13), LAC2)
    m.fill((np.hypot(Y, Z - 5.8) < 1.35) & (X > 3.0) & (X < 5.4), GOLD)          # a mirror over the heart
    m.fill((np.hypot(Y, Z - 5.8) < 0.8) & (X > 4.0) & (X < 5.6), "iv_blood")
    return rub(m, (LAC, LAC2), "iv_steel", 3, 0.72)


def tank(k):
    m = Model(10, 12, 16)
    X, Y, Z = m._grid()
    fat = (3.1, 3.5, 4.1)[k]
    r = np.hypot(X, Y)
    body = (r < fat * np.sqrt(np.clip(1.05 - ((Z - 7.0) / 6.4) ** 2, 0, 1)) + 0.4) & (Z > 2.0) & (Z < 12.2)
    m.fill(body, "iv_lac2")
    full = (4.6, 8.0, 12.4)[k]
    m.fill(body & (r > fat - 1.4) & (Z < full), "iv_blood")
    m.fill(body & (Z < full) & (Z > full - 0.6) & (k < 2), "iv_red")
    n = noise3(m.g.shape, 3, 5)
    m.fill(body & (Z < full) & (n > 0.66), "iv_red")
    for a in (0.0, np.pi / 2, np.pi, -np.pi / 2):                                # the cage that holds it
        c, s = np.cos(a + 0.78), np.sin(a + 0.78)
        m.fill((np.abs(X * s - Y * c) < 0.6) & (X * c + Y * s > 0) & (r < fat + 1.0) & (r > fat - 0.4) & (Z > 1) & (Z < 13), GOLD if k < 2 else "iv_steel")
    for z, h in ((1.4, 1.1), (12.8, 1.1)):
        m.fill((r < 3.5) & (np.abs(Z - z) < h), LAC)
        m.fill((r < 3.9) & (np.abs(Z - z) < 0.45), GOLD)
    m.bar((0, 0, 13.4), (0, 0, 15), 1.0, "iv_steel")
    m.bar((0, -2.6, 12.6), (3.0, -4.6, 9.0), 0.6, "iv_red2")
    m.bar((3.0, -4.6, 9.0), (3.6, -5.0, 4.0), 0.6, "iv_red2")
    return m


def hips():
    m = Model(11, 14, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.0), (3.0, 4.2, 2.4), 1.4) < 0, "iv_cloth")
    for s, y in ((1, 3.6), (-1, -3.6), (0, 0)):                                   # tassets
        for i in range(3):
            z = 4.6 - i * 1.6
            on = (np.abs(Y - y) < 1.7) & (X > 2.3 + 0.35 * i) & (X < 3.7 + 0.35 * i) & (Z > z) & (Z < z + 1.8)
            m.fill(on, LAC if i % 2 else LAC2)
            m.fill(on & (Z < z + 0.5), GOLD if i == 2 else "iv_red2")
    return m


def head():
    m = Model(18, 17, 20)
    X, Y, Z = m._grid()
    q = (X / 3.7) ** 2 + (Y / 3.5) ** 2 + ((Z - 4.6) / 4.6) ** 2
    m.fill(q < 1, LAC2)
    m.fill((q < 1.22) & (Z > 5.4) & (X < 1.6), LAC)                                 # the helmet's bowl
    m.fill((q < 1.32) & (np.abs(Z - 5.4) < 0.45) & (X < 2.6), GOLD)
    # the mask: a heavy brow, cheekbones, a snarl
    f = (np.abs(Y) < 3.1 - np.clip(3.0 - Z, 0, 3) * 0.5) & (X > 1.6) & (X < 4.6 - (Y / 3.0) ** 2 * 1.4) & (Z > 0.2) & (Z < 7.4)
    m.fill(f, "iv_red")
    m.fill(f & (np.abs(Z - 2.1) < 1.0) & (X > 2.6) & (np.abs(Y) < 2.2), "iv_red2")
    for s in (-1, 1):
        eye = (np.abs(Z - 4.5 - 0.35 * (np.abs(Y) - 1.4)) < 0.55) & (np.abs(Y * s - 1.5) < 0.95) & (X > 2.2) & (X < 5)
        m.fill(eye & (m.g > 0), "iv_lac2")
        m.fill(eye & (m.g > 0) & (np.abs(Y * s - 1.4) < 0.7), "iv_blood")
        m.bar((4.3, 0.5 * s, 5.2), (3.5, 2.9 * s, 6.5), 0.62, GOLD)
        m.bar((3.9, 1.35 * s, 1.4), (4.6, 1.5 * s, 3.1), 0.52, "iv_hair", 0.3)       # tusks, up
        m.bar((3.9, 0.6 * s, 2.7), (4.2, 0.6 * s, 1.5), 0.36, "iv_hair", 0.2)
        m.bar((3.1, 2.3 * s, 3.2), (3.5, 1.7 * s, 3.4), 0.7, "iv_red")
        arc(m, [(1.8, 2.2 * s, 7.2), (3.2, 3.8 * s, 9.6), (2.8, 4.9 * s, 12.6), (1.0, 5.2 * s, 15.4), (0.0, 4.6 * s, 17.4)], 1.05, 0.25, "iv_hair")
        m.bar((1.8, 2.2 * s, 7.0), (2.4, 2.9 * s, 8.2), 1.25, GOLD)
    m.bar((4.4, 0, 3.0), (4.9, 0, 3.9), 0.6, "iv_red")
    m.bar((3.2, 0, 6.6), (3.6, 0, 9.0), 0.8, GOLD, 0.3)
    for y in np.arange(-3.0, 3.1, 1.0):                                             # hair down round the helmet
        m.bar((-1.6 + 0.3 * abs(y), y, 7.0), (-4.2 + 0.25 * abs(y), y * 1.15, 1.2), 0.85, "iv_hair")
    speck(m, "iv_hair", "iv_hair2", 4, 0.62, 3)
    return m


def hair(end=False):
    m = cloth(6.0, 5.6 if not end else 5.0, 5.0 if not end else 1.6, "iv_hair", "iv_hair2", None, 1.0 if not end else 3.0, 3, 1.9)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (np.floor(Y * 1.0 + 0.4 * np.sin(X)) % 2 == 0), "iv_hair2")
    return m


def pad():
    """The left shoulder: three lames hung off the joint. The right is its mirror."""
    m = Model(11, 9, 11)
    X, Y, Z = m._grid()
    for i in range(4):
        z = 7.0 - i * 2.0
        out = 0.4 + 0.4 * i
        on = (np.abs(X) < 3.2 + 0.2 * i - 0.05 * Y ** 2) & (Y > out - 0.2) & (Y < out + 1.2) & (Z > z) & (Z < z + 2.4)
        m.fill(on, LAC if i % 2 == 0 else LAC2)
        m.fill(on & (Z < z + 0.6), GOLD)
        m.fill(on & (np.abs(np.abs(X) - 2.0) < 0.4) & (Z > z + 0.6), "iv_red")
    m.fill((np.abs(X) < 3.0) & (Y > -2.8) & (Y < 1.2) & (np.abs(Z - 8.6 + 0.10 * (Y + 0.5) ** 2) < 0.7), LAC)
    m.fill((np.abs(np.abs(X) - 2.8) < 0.4) & (Y > -2.8) & (Y < 1.2) & (np.abs(Z - 8.6 + 0.10 * (Y + 0.5) ** 2) < 0.9), GOLD)
    return m


def arm():
    m, x, Y, z, q = limb(6.2, 8, [(0, 2.0, 2.0), (0.5, 2.3, 2.3), (1, 1.7, 1.7)], "iv_cloth", "iv_cloth")
    m.fill((q < 1.3) & (x > 4.4) & (x < 5.4), GOLD)
    return m


def fore():
    m, x, Y, z, q = limb(7.0, 8, [(0, 1.8, 1.8), (0.35, 2.3, 2.3), (1, 1.5, 1.6)], LAC, "iv_cloth")
    m.fill((q < 1.25) & (z > 0.6) & (x > 1) & (x < 6.6), LAC2)
    m.fill((q < 1.35) & (z > 0.6) & (np.abs(Y) < 0.5) & (x > 1), GOLD)
    for a in (1.2, 6.2):
        m.fill((q < 1.35) & (np.abs(x - a) < 0.45), GOLD)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.9, 1.8, 1.9), 0.8) < 0, "iv_cloth")
    m.fill((rr((X, Y, Z - 3), (2.2, 2.1, 2.2), 0.8) < 0) & (Z > 3.8), LAC)
    return m


def thigh():
    m, x, Y, z, q = limb(8.4, 9, [(0, 2.1, 2.1), (0.4, 2.6, 2.7), (0.9, 2.2, 2.3), (1, 1.7, 1.7)], "iv_cloth", "iv_cloth")
    m.fill((q < 1) & (np.floor(np.arctan2(Y, z) * 5 / np.pi) % 2 == 0), LAC2)         # pleats
    m.fill((q < 1.12) & (x > 1.0) & (x < 6.0) & (z > 0.9), LAC)
    m.fill((q < 1.2) & (x > 5.4) & (x < 6.1) & (z > 0.8), GOLD)
    return m


def shin():
    m, x, Y, z, q = limb(8.4, 8, [(0, 1.7, 1.7), (0.3, 1.9, 2.0), (1, 1.2, 1.3)], LAC2, "iv_cloth")
    m.fill((q < 1.35) & (z > 0.2) & (x > 0.6), LAC)
    m.fill((q < 1.5) & (z > 0.2) & (np.abs(Y) < 0.45) & (x > 1.0), GOLD)
    m.fill((q < 1.5) & (np.abs(x - 7.4) < 0.4), GOLD)
    m.dot(-4.2, 0, 6.0, GOLD, 1.2)
    return m


def foot():
    m = Model(11, 7, 4)
    X, Y, Z = m._grid()
    h = np.interp(X, (-3, 0, 4.4), (3.0, 2.8, 1.5))
    on = (rr((X - 0.9, Y), (4.0, 1.9), 1.2) < 0) & (Z < h)
    m.fill(on, LAC2)
    m.fill(on & (Z < 0.6), "iv_cloth")
    m.fill(on & (X > 2.4) & (Z > 0.6), "iv_red2")
    return m


def tail(end=False):
    m = cloth(5.4, 4.6 if not end else 5.0, 5.0 if not end else 5.2, LAC2, "iv_red2", None, 0.0, 2)
    X, Y, Z = m._grid()
    m.fill((m.g > 0) & (np.abs(np.abs(Y) - 1.7) < 0.3) & (Z > 1.9), "iv_red2")
    if end:
        m.fill((m.g > 0) & (X > 2.2), GOLD)
    return m


def spade():
    """Grip at the shaft's middle, blade at +x."""
    m = Model(38, 10, 6)
    X, Y, Z = m._grid()
    m.bar((-13, 0, 3), (9, 0, 3), 0.72, "gk_wood")
    for x in (-9.0, -4.0, 2.0, 7.0):
        m.bar((x, 0, 3), (x + 0.9, 0, 3), 0.95, "iv_red2" if x < 6 else GOLD)
    m.bar((-13.4, -2.0, 3), (-13.4, 2.0, 3), 0.8, GOLD)
    x = X - 8.0
    half = np.interp(x, (0, 1.2, 6, 10), (2.2, 3.7, 3.5, 0.1))
    dish = 0.045 * Y ** 2
    blade = (x > 0) & (x < 10) & (np.abs(Y) < half) & (np.abs(Z - 3 - dish) < 0.62)
    m.fill(blade, "gk_iron2")
    m.fill(blade & (np.abs(Y) > half - 1.0) & (x > 1.0), "iv_steel")
    m.fill(blade & (np.abs(Y) < 0.6) & (x < 5.5), GOLD)
    m.fill(blade & (noise3(m.g.shape, 3, 6) > 0.7) & (x > 4), "iv_red2")
    m.soft = False
    return m


def gun():
    """The Leech: a bulb, a pipe, three needles. Grip at 0, muzzle at +x."""
    m = Model(20, 7, 8)
    X, Y, Z = m._grid()
    m.box(-1.0, -0.9, 0.2, 0.9, 0.9, 3.0, LAC2)
    m.fill(rr((X - 0.5, Y, Z - 4.4), (3.6, 1.7, 1.7), 0.9) < 0, "iv_cloth")
    m.ellipsoid((3.8, 0, 4.4), (2.6, 2.2, 2.2), "iv_blood")
    for x in (1.8, 3.8, 5.8):
        m.fill((np.hypot(Y, Z - 4.4) < 2.6) & (np.hypot(Y, Z - 4.4) > 1.4) & (np.abs(X - x) < 0.4), GOLD)
    for a in range(3):
        y, z = 1.1 * np.cos(a * 2.094 + 1.57), 1.1 * np.sin(a * 2.094 + 1.57)
        m.bar((6.0, y, 4.4 + z), (9.4, y * 0.5, 4.4 + z * 0.5), 0.45, "iv_steel", 0.25)
    m.bar((-3.0, 0, 4.2), (-5.0, 0, 2.0), 0.6, "iv_red2")
    return m


# ------------------------------------------------------------- her graveyard


def stone(k):
    m = Model(17, 9, 22)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 30 + k)
    w, h = ((5.6, 15.5), (6.4, 13.0), (4.6, 17.5))[k]
    if k == 0:                                                                       # a round head
        on = (np.abs(X) < w) & ((Z < h - w) | (np.hypot(X, Z - (h - w)) < w))
    elif k == 1:                                                                     # squat, stepped
        on = (np.abs(X) < w) & (Z < h) | (np.abs(X) < w - 2) & (Z < h + 2.2)
    else:                                                                            # a post with a crossbar
        on = (np.abs(X) < 1.9) & (Z < h + 1.5) | (np.abs(X) < 5.8) & (np.abs(Z - 12.6) < 1.7) | (np.abs(X) < 3.4) & (Z < 4)
    on = on & (np.abs(Y) < 2.0 + 0.3 * (n > 0.6))
    m.fill(on, "gv_stone")
    m.fill(on & (n > 0.56), "gv_stone2")
    m.fill((rr((X, Y), (w + 1.4, 3.4), 0.6) < 0) & (Z < 2.4), "gv_stone2")
    m.fill(((m.g > 0) & (noise3(m.g.shape, 5, 40 + k) > 0.62) & (Z < 9)), "gv_moss")
    if k < 2:
        for z in (6.0, 7.8, 9.6):                                                   # words nobody can read
            m.fill(on & (Y > 1.4) & (np.abs(Z - z) < 0.4) & (np.abs(X) < w - 1.8) & (np.floor(X * 1.2 + z) % 4 != 0), 0)
    return m


def stone_x():
    m = Model(20, 12, 8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3, 44)
    m.fill((rr((X, Y), (7.0, 3.4), 0.6) < 0) & (Z < 2.4), "gv_stone2")
    m.fill((np.abs(X) < 5.4) & (np.abs(Y) < 2.0) & (Z < 3.0 + 4 * n + 0.25 * X), "gv_stone")
    r = np.random.default_rng(4)
    for _ in range(9):
        a, d, k = r.random() * 6.28, 5.0 + r.random() * 3.4, 0.7 + r.random() * 1.0
        m.fill(rr((X - np.cos(a) * d, Y - np.sin(a) * d * 0.55, Z - k * 0.7), (k, k * 0.8, k * 0.8), 0.2) < 0, "gv_stone")
    return m


def pit():
    """An open grave, dug through the floor: heaped earth round a dark hole."""
    m = Model(24, 38, 6)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3, 50)
    q = rr((X, Y), (6.4, 13.0), 1.0)
    rim = 2.8 - np.abs(q - 2.4) * 1.0 + n * 2.4 + 0.9 * np.sin(Y * 0.6)
    m.fill((q > 0) & (q < 5.2) & (Z < rim), "gv_earth")
    m.fill((m.g > 0) & (n > 0.58), "gv_earth2")
    m.fill((q <= 0) & (Z < 0.5), "soot")
    m.fill((q <= 0) & (q > -1.0) & (Z < 1.0), "gv_earth2")
    m.soft = False
    return m


def shut():
    """The same grave filled in: a long heap, two boards across it."""
    m = Model(24, 38, 9)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3, 50)
    q = rr((X, Y), (6.4, 13.0), 1.0)
    h = 5.0 - np.clip(q + 5.0, 0, 9) * 0.55 + (n - 0.5) * 2.2
    m.fill((q < 4.6) & (Z < h), "gv_earth")
    m.fill((m.g > 0) & (n > 0.56), "gv_earth2")
    for y, a in ((-6.0, 0.18), (5.0, -0.22)):
        on = (np.abs(Y - y - X * a) < 1.7) & (np.abs(X) < 9.0) & (np.abs(Z - 5.6) < 0.7)
        m.fill(on, "gk_wood")
        m.fill(on & (np.floor(X * 0.7 + Y) % 4 == 0), "gk_wood2")
        for x in (-7.2, 7.2):
            m.dot(x, y + x * a, 6.4, "iv_steel", 0.9)
    return m


def mound():
    """The ground lifting over her as she comes."""
    m = Model(26, 22, 8)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 3, 55)
    h = 6.4 * np.clip(1 - (X / 12.0) ** 2 - (Y / 9.6) ** 2, 0, 1) ** 0.7 + (n - 0.5) * 2.6
    on = (Z < h) & ((X / 12.5) ** 2 + (Y / 10.5) ** 2 < 1)
    m.fill(on, "gv_earth")
    m.fill(on & (n > 0.55), "gv_earth2")
    m.fill(on & (np.abs(Y + 0.8 * np.sin(X)) < 0.6) & (Z > 1), "iv_red2")
    m.fill(on & (np.abs(Y + 0.8 * np.sin(X)) < 0.35) & (Z > 1) & (n < 0.55), "iv_blood")
    return m


def clod():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 2, 57)
    m.fill(X ** 2 + Y ** 2 + (Z - 3) ** 2 < 4.4 + 4 * n, "gv_earth")
    m.fill((m.g > 0) & (n > 0.6), "gv_earth2")
    return m


def lantern(lit=True):
    m = Model(12, 8, 32)
    m.bar((-2, 0, 0), (-2, 0, 27), 0.75, "gk_wood")
    m.bar((-2, 0, 26), (3.0, 0, 28), 0.6, "gk_wood")
    m.bar((3.0, 0, 28), (3.0, 0, 25.4), 0.3, "gk_iron")
    m.bar((3.0, 0, 24.6), (3.0, 0, 25.6), 1.9, "gk_iron", 0.8)
    m.bar((3.0, 0, 20.4), (3.0, 0, 24.6), 1.5, "lamp_amber" if lit else "soot")
    X, Y, Z = m._grid()
    c = np.maximum(np.abs(X - 3), np.abs(Y))
    m.fill((np.abs(np.abs(X - 3) - 1.7) < 0.4) & (np.abs(np.abs(Y) - 1.7) < 0.4) & (Z > 20) & (Z < 25), "gk_iron")
    m.fill((c < 2.2) & (Z > 19.4) & (Z < 20.4), "gk_iron")
    m.fill((np.hypot(X + 2, Y) < 2.6 - Z * 0.8) & (Z < 2.6), "gv_earth")
    return m


def gate():
    """One tile of what drops behind you: iron spikes, tied with bone."""
    m = Model(17, 6, 30)
    X, Y, Z = m._grid()
    for x in (-6.0, -2.0, 2.0, 6.0):
        m.bar((x, 0, 0), (x, 0, 25), 0.95, "gk_iron2")
        m.bar((x, 0, 25), (x, 0, 29), 1.3, "gk_iron", 0.2)
    for z in (6.0, 19.0):
        m.fill((np.abs(Y) < 1.2) & (np.abs(Z - z) < 0.9), "gk_iron")
        for x in (-6.0, -2.0, 2.0, 6.0):
            m.dot(x, 0.9, z, GOLD, 0.9)
    return m


def box():
    """A coffin she has been through, its lid off."""
    m = Model(16, 34, 10)
    X, Y, Z = m._grid()
    w = np.interp(Y, (-15, -6, 15), (3.6, 6.0, 3.4))
    on = (np.abs(X) < w) & (np.abs(Y) < 15)
    m.fill(on & (Z < 7.4), "gk_wood")
    m.fill((np.abs(X) < w - 1.1) & (np.abs(Y) < 13.9) & (Z > 1.4), 0)
    m.fill((np.abs(X) < w - 1.1) & (np.abs(Y) < 13.9) & (Z < 2.2), "iv_red2")
    m.fill(on & (np.floor(Z) % 3 == 0) & (m.g > 0), "gk_wood2")
    for y in (-13, 13):
        m.fill((np.abs(X) < w + 0.5) & (np.abs(Y - y) < 0.7) & (Z < 7.0) & (np.abs(X) > w - 1.2), GOLD)
    return m


PARTS = {"torso": torso, "hips": hips, "head": head, "hair": hair, "hair_end": lambda: hair(True), "pad": pad, "arm": arm, "fore": fore, "fist": fist,
         "thigh": thigh, "shin": shin, "foot": foot, "tail": tail, "tail_end": lambda: tail(True), "spade": spade, "gun": gun, "stone_x": stone_x,
         "pit": pit, "shut": shut, "mound": mound, "clod": clod, "lantern": lantern, "lantern_x": lambda: lantern(False), "gate": gate, "box": box}
for _k in range(3):
    PARTS["tank_%d" % _k] = lambda k=_k: tank(k)
    PARTS["stone_%d" % _k] = lambda k=_k: stone(k)

if __name__ == "__main__":
    main(PARTS, "vx_ivy_")
