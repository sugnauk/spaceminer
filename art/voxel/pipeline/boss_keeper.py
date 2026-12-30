"""The Gravekeeper, in loose parts (boss_kit.py), and the chapel he made.

Very tall and very thin: a skull in a hood, a cage of ribs with a light kept in
it, rags to the floor. He holds Last Rites in one hand and in the other a chain,
and on the end of the chain is an iron-bound coffin.

    torso_0..1    ribs shut round the light; 1: standing open
    hips, head, pad, arm, fore, fist, thigh, shin, foot, gun
    tail, tail_end, hood      lengths of his rags
    coffin, coffin_open, lid, link
    rack, rack_x  coffins stacked to the roof; the great bell; candles_0..1
    post, soul, gate, slab

    python3 art/voxel/pipeline/boss_keeper.py [part ...]
"""
from boss_kit import Model, arc, cloth, limb, main, noise3, np, rr, rub, speck

CL, CL2, B, B2, I, I2, WD, WD2, S, S2 = "gk_cloth", "gk_cloth2", "gk_bone", "gk_bone2", "gk_iron", "gk_iron2", "gk_wood", "gk_wood2", "gk_soul", "gk_soul2"


def torso(k):
    m = Model(17, 20, 18)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 3, 9, 13, 15.6), (3.2, 3.0, 5.6, 6.9, 4.0))
    deep = np.interp(Z, (0, 3, 9, 13, 15.6), (2.6, 2.4, 4.2, 4.0, 2.6))
    q = (np.abs(Y) / wide) ** 2.4 + (np.abs(X) / deep) ** 2.4
    on = (q < 1) & (Z < 15.6)
    m.fill(on & ((X < -0.6) | (Z > 13.2) | (Z < 2.0)), CL)                          # the back of a coat
    m.fill((q < 1.2) & (X < 0.4) & (Z < 15.4) & (Z > 1), CL2)
    m.fill((q < 1.2) & (X < 0.4) & (noise3(m.g.shape, 4, 3) > 0.55) & (m.g > 0), CL)
    m.bar((-0.6, 0, 0), (-0.8, 0, 14), 0.9, B2)                                      # spine
    r = np.sqrt(X ** 2 + Y ** 2 + ((Z - 7.4) / 1.25) ** 2)                               # what he keeps in there
    m.fill(r < (2.0 if k == 0 else 2.8), S)
    m.fill((r < (2.0 if k == 0 else 2.8)) & (noise3(m.g.shape, 2.4, 8) > 0.62), S2)
    for i in range(5):                                                              # ribs
        z = 3.6 + i * 2.15
        band = np.abs(Z - z - 0.22 * np.abs(Y) + 0.12 * X) < 0.62
        open_ = np.abs(Y) > ((3.4 if i < 4 else 1.4) if k else 0.9)
        rib = (q < 1.25) & (q > 0.72) & band & (X > -0.4) & open_
        m.fill(rib, B)
        m.fill(rib & (np.abs(Y) > wide * 0.75), B2)
        if k and i < 4:
            for s in (-1, 1):
                m.bar((3.2, 3.4 * s, z + 0.6), (6.0, 4.6 * s, z + 0.9), 0.55, B, 0.3)
    if not k:
        m.fill((np.abs(Y) < 0.75) & (q > 0.75) & (q < 1.35) & (X > 0) & (Z > 4) & (Z < 13), B2)
    for s in (-1, 1):                                                               # collar bones, a mantle
        m.bar((2.6, 0.6 * s, 13.8), (0.6, 6.6 * s, 14.2), 0.75, B)
        m.bar((-1, 3.0 * s, 15.0), (-0.5, 7.4 * s, 13.6), 1.7, CL2)
    r2 = np.hypot(X, Y)
    m.fill((r2 < 3.6) & (r2 > 2.0) & (Z > 14.4) & (Z < 17) & (X < 2.4), CL2)
    return m


def hips():
    m = Model(12, 15, 9)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.4), (2.8, 4.2, 2.6), 1.4) < 0, CL)
    m.fill((rr((X, Y, Z - 6.8), (3.4, 4.8, 0.9), 0.9) < 0), I2)
    m.fill((np.hypot(Y, Z - 6.6) < 1.7) & (X > 2.4) & (X < 4.4), I)
    m.fill((np.hypot(Y, Z - 6.6) < 0.8) & (X > 3.6) & (X < 4.8), S2)
    for y, l in ((-3.4, 3.4), (-2.2, 4.6), (2.4, 4.2), (3.6, 5.0)):                     # keys
        m.bar((3.2, y, 6.0), (3.6, y, 6.0 - l + 1.0), 0.35, I)
        m.dot(3.6, y, 6.0 - l + 0.8, "iv_gold", 0.8)
    return m


def head():
    m = Model(17, 15, 17)
    X, Y, Z = m._grid()
    q = ((X + 0.8) / 5.4) ** 2 + (Y / 5.0) ** 2 + ((Z - 6.0) / 6.8) ** 2
    peak = ((X + 3.6) / 3.8) ** 2 + (Y / 2.6) ** 2 + ((Z - 11.0) / 3.6) ** 2
    hood = ((q < 1) | (peak < 1)) & ~((q < 0.66) & (X > -2)) & ~((X > 1.2) & (((Y / 3.7) ** 2 + ((Z - 5.4) / 5.0) ** 2) < 1))
    m.fill(hood, CL2)
    m.fill(hood & (noise3(m.g.shape, 4, 5) > 0.58), CL)
    m.fill(hood & (X > 2.6), CL)
    # the skull, well back in the dark of it
    s = ((X - 0.3) / 3.5) ** 2 + (Y / 2.9) ** 2 + ((Z - 6.2) / 3.5) ** 2
    m.fill(s < 1, B)
    m.fill((np.abs(Y) < 1.9) & (X > 0) & (X < 3.4) & (Z > 1.6) & (Z < 4.2), B)
    m.fill((np.abs(Y) < 1.9) & (X > 2.6) & (X < 3.8) & (np.abs(Z - 2.9) < 0.35), "soot")
    m.fill((np.abs(Y) < 1.8) & (X > 2.9) & (Z > 2.0) & (Z < 3.8) & (np.floor(Y * 1.4 + 9) % 2 == 0) & (m.g > 0), B2)
    for y in (-1.25, 1.25):
        e = np.hypot(Y - y, (Z - 5.9) * 0.9) < 1.0
        m.fill(e & (X > 1.4) & (m.g > 0), "soot")
        m.fill((np.hypot(Y - y, Z - 5.9) < 0.62) & (X > 1.6) & (X < 3.6), S)
    m.fill((np.abs(Y) < 0.5) & (np.abs(Z - 4.5) < 0.5) & (X > 2.8) & (m.g > 0), "soot")
    m.fill((np.abs(Y) < 2.6) & (np.abs(Z - 7.6 - 0.12 * Y ** 2 * -1) < 0.5) & (X > 2.0) & (X < 4.0) & (s < 1.25), B2)
    for y in (-1.6, 0, 1.6):                                                        # a row of nails for a crown
        m.bar((2.2 - abs(y) * 0.3, y, 9.4), (3.2 - abs(y) * 0.3, y * 1.2, 12.2 - abs(y) * 0.5), 0.5, I, 0.2)
    return m


def pad():
    """A skull with no jaw, face out, on a fringe of rag."""
    m = Model(13, 12, 12)
    X, Y, Z = m._grid()
    q = (X / 3.8) ** 2 + ((Y - 1.4) / 3.7) ** 2 + ((Z - 6.2) / 3.4) ** 2
    m.fill((np.abs(X) < 4.6) & (Y > -3) & (Y < 4.4) & (np.abs(Z - 4.4 + 0.10 * (Y + 1) ** 2 + 0.05 * X ** 2) < 1.0), CL2)
    m.fill(q < 1, B)
    m.fill((np.abs(X) < 2.4) & (Y > 2.0) & (Y < 5.0) & (Z > 2.6) & (Z < 4.8), B2)
    for x in (-1.5, 1.5):
        m.fill((np.hypot(X - x, Z - 5.8) < 1.05) & (Y > 3.0), "soot")
        m.fill((np.hypot(X - x, Z - 5.8) < 0.45) & (Y > 3.0) & (Y < 4.4), S2)
    m.fill((np.abs(X) < 0.4) & (np.abs(Z - 4.4) < 0.5) & (Y > 3.4), "soot")
    for x in (-3.6, -1.8, 0.0, 1.8, 3.6):
        m.bar((x, 3.6, 3.4), (x * 1.1, 4.4, 0.6 + (x % 1.3)), 0.6, CL, 0.3)
    return m


def arm():
    m, x, Y, z, q = limb(8.6, 8, [(0, 2.0, 2.0), (0.4, 2.1, 2.1), (1, 1.5, 1.5)], CL2, CL)
    speck(m, CL2, CL, 6, 0.55)
    m.fill((q < 1.35) & (z > 0.3) & (x > 4.4) & (x < 7.8) & (np.abs(Y) < 1.2), B)
    return m


def fore():
    m, x, Y, z, q = limb(9.6, 10, [(0, 1.5, 1.5), (0.25, 1.9, 1.9), (1, 1.2, 1.2)], CL, B2)
    for y in (-0.8, 0.8):                                                          # two long bones over a wrapped arm
        m.bar((-4.0, y, 6.7), (4.4, y * 0.8, 6.3), 0.62, B)
    for a in (2.0, 4.2, 6.4, 8.4):
        m.fill((q < 1.45) & (np.abs(x - a) < 0.4), I2 if a > 6 else CL2)
    sl = (np.abs(Y) < 2.4 - 0.1 * x) & (z < -1.0) & (z > -4.6 + 0.45 * x + 1.4 * noise3(m.g.shape, 2, 7)) & (x > 0) & (x < 7)
    m.fill(sl & (np.abs(Y) < 1.0), CL2)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.5, 1.5, 1.6), 0.6) < 0, B2)
    for y in (-1.4, -0.4, 0.6, 1.5):
        m.bar((1.2, y, 4.4), (2.2, y, 2.6), 0.5, B)
        m.dot(1.2, y, 4.5, B, 0.65)
    return m


def thigh():
    m, x, Y, z, q = limb(8.6, 9, [(0, 2.1, 2.1), (0.4, 2.4, 2.4), (1, 1.6, 1.6)], CL, CL)
    speck(m, CL, CL2, 8, 0.6)
    m.fill((q < 1.4) & (z > 0.6) & (np.abs(Y) < 0.9) & (x > 1) & (x < 7.6), B2)
    return m


def shin():
    m, x, Y, z, q = limb(8.6, 9, [(0, 1.7, 1.7), (0.3, 1.9, 2.0), (1, 1.3, 1.3)], CL, CL)
    m.fill((q < 1.5) & (z > 0.4) & (np.abs(Y) < 1.0) & (x > 1.0), B)
    m.dot(-4.2, 0, 6.6, B, 1.5)
    for a in (3.4, 6.2):
        m.fill((q < 1.5) & (np.abs(x - a) < 0.5), I2)
    return m


def foot():
    m = Model(12, 7, 4)
    X, Y, Z = m._grid()
    h = np.interp(X, (-3, 0, 5), (3.2, 2.8, 1.4))
    on = (rr((X - 1.0, Y), (4.4, 1.8), 1.0) < 0) & (Z < h)
    m.fill(on, I2)
    m.fill(on & (X > 2.0) & (Z > 0.7), B2)
    m.fill(on & (np.abs(X - 0.4) < 0.5), I)
    return m


def tail(end=False):
    m = cloth(6.6, 5.4 if not end else 5.8, 5.8 if not end else 5.0, CL2, CL, None, 0.8 if not end else 4.6, 4 if not end else 5)
    speck(m, CL2, CL, 9, 0.6, 5)
    return m


def gun():
    """Last Rites: a black lever rifle. Grip at 0, muzzle at +x."""
    m = Model(40, 6, 12)
    X, Y, Z = m._grid()
    c = 7.4
    m.fill((np.abs(Y) < 1.1) & (X > -11) & (X < -1) & (Z > c - 1.2 + (X + 1) * 0.42 - 1.4) & (Z < c + 0.9 + (X + 1) * 0.2), WD)
    m.fill((np.abs(Y) < 1.3) & (X > -11.2) & (X < -10) & (Z > c - 7) & (Z < c + 0.2), "iv_gold")
    m.fill(rr((X - 1.4, Y, Z - c), (3.6, 1.4, 1.9), 0.6) < 0, I2)
    m.fill((np.abs(X - 1.4) < 1.6) & (np.abs(Z - c) < 0.9) & (np.abs(Y) < 1.8), "iv_gold")
    m.fill((np.abs(X - 1.4) < 0.8) & (np.abs(Z - c) < 0.5) & (np.abs(Y) < 2.1), S)
    r = np.hypot((X - 1.0) / 1.25, Z - c + 3.4)                                         # the lever's loop
    m.fill((r < 2.3) & (r > 1.5) & (np.abs(Y) < 0.6) & (Z < c - 1.4), "iv_gold")
    m.bar((4, 0, c + 0.7), (18.6, 0, c + 0.7), 0.95, I)
    m.bar((4, 0, c - 0.9), (15.0, 0, c - 0.9), 0.8, I2)
    m.bar((5.0, 0, c - 0.6), (11.0, 0, c - 0.6), 1.3, WD)
    for x in (11.4, 15.0):
        m.fill((np.hypot(Y, Z - c) < 2.0) & (np.abs(X - x) < 0.5), "iv_gold")
    m.bar((17.8, 0, c + 0.7), (19.0, 0, c + 0.7), 1.3, I)
    m.dot(18.0, 0, c + 2.2, B, 0.6)
    m.soft = False
    return m


def _casket(m, X, Y, Z, top):
    """Along x, head at -x: the shape every coffin here has."""
    w = np.interp(X, (-13, -6, 13), (3.4, 6.0, 3.6))
    on = (np.abs(Y) < w) & (np.abs(X) < 13) & (Z < top)
    return on, w


def coffin(open_=False):
    m = Model(30, 15, 14)
    X, Y, Z = m._grid()
    on, w = _casket(m, X, Y, Z, 9.0)
    m.fill(on, WD)
    m.fill(on & (np.floor(Y * 0.8 + 20) % 2 == 0), WD2)
    m.fill(on & (np.floor(Z) % 3 == 0) & (np.abs(Y) > w - 0.8), WD2)
    for x in (-10.5, -3.0, 4.5, 10.5):
        band = (np.abs(X - x) < 1.0) & (np.abs(Y) < w + 0.5) & (Z < 9.5)
        m.fill(band & ((np.abs(Y) > w - 0.6) | (Z > 8.4) | (Z < 0.8)), I)
        for y in (-3.0, 0, 3.0):
            m.dot(x, y, 9.4, "iv_steel", 0.55)
    if open_:
        m.fill((np.abs(Y) < w - 1.2) & (np.abs(X) < 11.8) & (Z > 1.6), 0)
        n = noise3(m.g.shape, 3, 12)
        glow = (np.abs(Y) < w - 1.2) & (np.abs(X) < 11.8) & (Z > 1.2) & (Z < 3.4 + 4 * n)
        m.fill(glow, S2)
        m.fill(glow & (n > 0.5), S)
    else:
        m.fill((np.abs(Y) < w - 1.0) & (np.abs(X) < 12) & (Z > 8.8) & (Z < 9.6) & (np.abs(np.abs(Y) - w + 1.6) < 0.4), I2)
        m.fill((np.abs(Y) < 0.6) & (np.abs(X + 6) < 4) & (Z > 8.8) & (Z < 10.0), B2)
        m.fill((np.abs(X + 7.4) < 0.6) & (np.abs(Y) < 2.4) & (Z > 8.8) & (Z < 10.0), B2)
        m.fill((np.abs(Y) > w - 0.8) & on & (np.abs(Z - 7.6) < 0.4) & (noise3(m.g.shape, 3, 13) > 0.45), S2)
    m.bar((-13.6, 0, 5), (-12.6, 0, 5), 2.0, I)                                       # the ring the chain is on
    return m


def link():
    """One link of his chain, along x."""
    m = Model(8, 5, 5)
    X, Y, Z = m._grid()
    r = np.hypot(np.clip(np.abs(X) - 1.4, 0, 9), Y)
    m.fill((r < 1.7) & (r > 0.7) & (np.abs(Z - 2) < 0.6), I)
    m.fill((np.abs(Y) < 0.5) & (np.abs(X) > 2.2) & (np.abs(X) < 3.2) & (np.abs(Z - 2) < 1.4), "iv_steel")
    m.soft = False
    return m


def lid():
    m = Model(30, 15, 4)
    X, Y, Z = m._grid()
    on, w = _casket(m, X, Y, Z, 1.6)
    m.fill(on, WD)
    m.fill(on & (np.floor(Y * 0.8 + 20) % 2 == 0), WD2)
    for x in (-10.5, -3.0, 4.5, 10.5):
        m.fill(on & (np.abs(X - x) < 1.0), I)
    m.fill((np.abs(Y) < 0.6) & (np.abs(X + 6) < 4) & (Z < 2.4), B2)
    m.fill((np.abs(X + 7.4) < 0.6) & (np.abs(Y) < 2.4) & (Z < 2.4), B2)
    return m


# --------------------------------------------------------------- his chapel


def rack():
    """Four coffins in an iron frame: as much of a pillar as he needs."""
    m = Model(18, 34, 40)
    X, Y, Z = m._grid()
    r = np.random.default_rng(3)
    for i in range(4):
        z0 = 1.0 + i * 9.2
        dx, fl = r.uniform(-0.8, 0.8), 1 if i % 2 else -1
        w = np.interp(Y * fl, (-14, -6, 14), (4.0, 6.4, 4.2))
        on = (np.abs(X - dx) < w) & (np.abs(Y) < 14.4) & (Z > z0) & (Z < z0 + 7.2)
        m.fill(on, WD if i != 2 else CL2)
        m.fill(on & (np.floor(Z * 1.0) % 3 == 0), WD2)
        m.fill(on & (np.abs(np.abs(Y) - 9) < 0.8) & (np.abs(X - dx) > w - 0.9), I)
        m.fill((np.abs(X - dx) < 0.7) & (np.abs(Y * fl + 5) < 4) & (np.abs(Z - z0 - 7.3) < 0.5), B2)
        m.fill(on & (Y > 13.6) & (np.hypot(X - dx, Z - z0 - 3.6) < 1.3), "iv_gold")
        m.fill((np.abs(X) < 7.6) & (np.abs(Y) < 15) & (np.abs(Z - z0 + 0.5) < 0.6), I2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.bar((7.4 * sx, 14.6 * sy, 0), (7.4 * sx, 14.6 * sy, 38.4), 1.0, I)
    for x in (-4, 0, 4):
        m.bar((x, 15.0, 37.8), (x, 15.0, 40), 0.7, B)                              # candles on top
        m.dot(x, 15.0, 39.6, S, 0.7)
    return m


def rack_x():
    m = Model(30, 42, 14)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 20)
    m.fill((np.abs(X) < 6.6) & (np.abs(Y) < 14.4) & (Z < 2 + 8 * n), WD)
    m.fill((m.g > 0) & (np.floor(Y) % 3 == 0), WD2)
    r = np.random.default_rng(8)
    for _ in range(22):
        x, y, a = r.uniform(-12, 12), r.uniform(-18, 18), r.uniform(0, 3.14)
        l = r.uniform(2, 6)
        m.bar((x, y, 1 + r.random() * 3), (x + l * np.cos(a), y + l * np.sin(a), 1 + r.random() * 5), 0.9, (WD, WD2, I, B2)[r.integers(4)])
    for sx, sy in ((-1, 1), (1, -1)):
        m.bar((7.4 * sx, 14.6 * sy, 0), (8.6 * sx, 13.0 * sy, 12), 1.0, I)
    m.ellipsoid((3, 6, 5), (2.2, 2.0, 2.1), B)
    m.fill((np.hypot(X - 2.2, Z - 5) < 0.6) & (Y > 7) & (Y < 9), "soot")
    return m


def bell():
    """The great bell in its frame, against the back wall."""
    m = Model(54, 18, 46)
    X, Y, Z = m._grid()
    for s in (-1, 1):
        m.bar((23 * s, 0, 0), (19 * s, 0, 42), 2.2, WD2)
        m.fill((np.abs(X - 22.4 * s) < 3.6) & (np.abs(Y) < 5) & (Z < 2.4), I2)
        m.bar((21 * s, 0, 22), (13 * s, 0, 40), 1.2, WD)
        for z in (10, 26):
            m.fill((np.abs(X - (23 - z * 0.095) * s) < 2.7) & (np.abs(Y) < 2.8) & (np.abs(Z - z) < 0.9), I)
    m.bar((-22, 0, 41), (22, 0, 41), 2.2, WD2)
    m.fill((np.abs(X) < 3.2) & (np.abs(Y) < 2.9) & (np.abs(Z - 40.6) < 2.8), I)
    r = np.hypot(X, Y * 1.35)
    out = np.interp(Z, (10, 11.6, 16, 26, 33, 36), (11.6, 10.8, 8.4, 6.8, 5.6, 2.6))
    shell = (Z > 10) & (Z < 36) & (r < out) & (r > out - 2.0 - (Z > 34) * 4)
    m.fill(shell, "iv_gold")
    m.fill(shell & (noise3(m.g.shape, 6, 21) > 0.48), I)
    m.fill(shell & (noise3(m.g.shape, 6, 21) > 0.66), I2)
    for z in (13.0, 28.0, 31.0):
        m.fill((r < out + 0.5) & (r > out - 1.0) & (np.abs(Z - z) < 0.5), "iv_gold")
    crack = (np.abs(X - 2.0 + 0.9 * np.sin(Z * 0.9)) < 0.5) & (Y > 0) & (Z < 24)
    m.fill(shell & crack, S)
    m.bar((0, 0, 30), (0, 0, 10), 0.8, I2)
    m.ellipsoid((0, 0, 9.4), (2.4, 2.4, 2.8), I)
    return m


def frame():
    """What the bell hung in, once he has torn it out."""
    m = Model(54, 18, 46)
    X, Y, Z = m._grid()
    for s in (-1, 1):
        m.bar((23 * s, 0, 0), (19 * s, 0, 42 if s < 0 else 31), 2.2, WD2)
        m.fill((np.abs(X - 22.4 * s) < 3.6) & (np.abs(Y) < 5) & (Z < 2.4), I2)
        for z in (10, 26):
            m.fill((np.abs(X - (23 - z * 0.095) * s) < 2.7) & (np.abs(Y) < 2.8) & (np.abs(Z - z) < 0.9), I)
    m.bar((-21, 0, 22), (-13, 0, 40), 1.2, WD)
    m.bar((-22, 0, 41), (-2, 0, 40), 2.2, WD2)                                    # the beam, snapped, its end on the floor
    m.bar((-2, 0, 40), (1.6, 0, 37.4), 1.3, WD)
    m.bar((3, 1, 3), (20, -1, 27), 2.0, WD2)
    m.bar((1, 1.2, 1.6), (3, 1, 3.4), 1.0, WD)
    return m


def bob(crack=0):
    """The bell itself, on the end of his chain: its top at the top."""
    m = Model(30, 30, 30)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    out = np.interp(Z, (0, 1.6, 6, 16, 23, 26), (13.0, 12.2, 9.4, 7.8, 6.4, 3.0))
    shell = (Z < 26) & (r < out) & (r > out - 2.2 - (Z > 24) * 4)
    n = noise3(m.g.shape, 6, 21)
    m.fill(shell, WD)
    m.fill(shell & (n > 0.42), I)
    m.fill(shell & (n > 0.66), I2)
    for z in (3.0, 18.0, 21.0):
        m.fill((r < out + 0.6) & (r > out - 1.0) & (np.abs(Z - z) < 0.6), I)
    m.bar((0, 0, 20), (0, 0, 2), 0.9, I2)
    m.ellipsoid((0, 0, 1.6), (2.6, 2.6, 2.4), I)
    m.fill((np.hypot(X, Z - 27.4) < 2.4) & (np.hypot(X, Z - 27.4) > 1.0) & (np.abs(Y) < 0.9), I2)
    a = np.arctan2(Y, X)
    for k in range(3 * crack):                                                   # light through the cracks
        at = 0.5 + k * 2.09
        line = np.abs(np.angle(np.exp(1j * (a - at - 0.22 * np.sin(Z * 0.8 + k))))) < 0.11
        m.fill(shell & line & (Z < (24, 15, 19)[k % 3]), S)
    if crack:
        m.fill(shell & (np.abs(np.angle(np.exp(1j * (a - 0.5)))) < 0.42) & (Z < 7 + 3 * n), 0)
    return m


def rope():
    """What rings it: a rope to the floor with a grip woven round its end."""
    m = Model(9, 9, 46)
    X, Y, Z = m._grid()
    r = np.hypot(X - 0.5 * np.sin(Z * 0.35), Y)
    m.fill((r < 0.9) & (Z > 4), B2)
    m.fill((r < 0.9) & (Z > 4) & (np.floor(Z * 0.8) % 2 == 0), WD)
    m.fill((r < 1.9) & (Z > 11) & (Z < 20), CL2)
    m.fill((r < 2.1) & (Z > 11) & (Z < 20) & (np.floor(Z * 0.7) % 3 == 0), B2)
    m.fill((r < 1.8 + (6 - Z) * 0.12) & (Z > 2.0) & (Z < 7.5), B2)
    m.soft = False
    return m


def candles(lit):
    m = Model(14, 11, 14)
    r = np.random.default_rng(9)
    for x, y, h in ((-4, 0, 6), (-1.6, 2, 9), (0.6, -1.6, 11), (3, 1.4, 7), (4.6, -1, 4.5), (-2.4, -2.4, 4)):
        m.bar((x, y, 0), (x, y, h), 1.0, B)
        m.bar((x, y, 0), (x, y, 1.0), 1.7, B2)
        m.bar((x + 0.8, y, h - 2.5 * r.random()), (x + 0.8, y, h - 0.4), 0.4, B)
        if lit:
            m.dot(x, y, h + 0.8, S, 0.75)
        else:
            m.dot(x, y, h + 0.5, "soot", 0.5)
    return m


def soul():
    """A thing let out of the box: a skull-shaped light with a tail behind."""
    m = Model(15, 8, 8)
    X, Y, Z = m._grid()
    m.ellipsoid((3.0, 0, 4.2), (2.9, 2.6, 2.8), S)
    n = noise3(m.g.shape, 2.4, 30)
    t = (X < 3) & (np.hypot(Y - 0.5 * np.sin(X), Z - 4) < 2.4 * np.clip((X + 7) / 9.0, 0, 1))
    m.fill(t & (n > 0.42), S2)
    m.fill(t & (n > 0.62), S)
    for y in (-1.1, 1.1):
        m.fill((np.hypot(Y - y, Z - 4.7) < 0.75) & (X > 4.0), "soot")
    m.fill((np.abs(Y) < 1.3) & (np.abs(Z - 2.6) < 0.4) & (X > 4.0), "soot")
    m.soft = False
    return m


def slab():
    """A grave in the deck, its lid cut with a cross."""
    m = Model(16, 30, 2)
    X, Y, Z = m._grid()
    m.fill((rr((X, Y), (6.6, 13.4), 0.8) < 0) & (Z < 1.4), I2)
    m.fill((rr((X, Y), (5.6, 12.4), 0.8) < 0) & (Z < 1.4), "gv_stone2")
    m.fill((((np.abs(X) < 0.6) & (np.abs(Y) < 8)) | ((np.abs(Y + 3) < 0.6) & (np.abs(X) < 3))) & (Z > 0.6) & (Z < 1.4), S2)
    m.soft = False
    return m


def gate():
    m = Model(17, 8, 31)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 1.8) & (Z < 26), WD2)
    m.fill((np.abs(Y) < 1.8) & (Z < 26) & (np.floor((X + 8) / 3.2) % 2 == 0), WD)
    for z in (4.0, 14.0, 23.0):
        m.fill((np.abs(Y) < 2.6) & (np.abs(Z - z) < 1.2), I)
        for x in (-6, -2, 2, 6):
            m.dot(x, 2.4, z, "iv_steel", 0.8)
    for x in (-5.5, 0, 5.5):
        m.bar((x, 0, 26), (x, 0, 30.6), 0.9, I, 0.2)
    m.fill((np.abs(Y) < 2.8) & (np.abs(X) < 0.7) & (np.abs(Z - 18.4) < 3.4) | (np.abs(Y) < 2.8) & (np.abs(X) < 2.4) & (np.abs(Z - 19.4) < 0.7), S2)
    return m


PARTS = {"hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot, "gun": gun,
         "tail": tail, "tail_end": lambda: tail(True), "coffin": coffin, "coffin_open": lambda: coffin(True), "lid": lid, "link": link, "rack": rack, "rack_x": rack_x,
         "frame": frame, "bob_0": lambda: bob(0), "bob_1": lambda: bob(1), "rope": rope,
         "bell": bell, "candles_0": lambda: candles(False), "candles_1": lambda: candles(True), "soul": soul, "slab": slab, "gate": gate,
         "torso_0": lambda: torso(0), "torso_1": lambda: torso(1)}

if __name__ == "__main__":
    main(PARTS, "vx_keep_")
