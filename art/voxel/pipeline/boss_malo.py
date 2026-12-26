"""Rask "Two-Coat" Malo, in loose parts (boss_kit.py), and the yard he holds.

A bull of a man in Minotaur plate with a coat over it that is two coats sewn up
the back: the clans' rust on his right, the Concord's white on his left. He
turns whichever side suits. Turncoat is a saw gun as long as his arm, with the
blade still in it.

    torso_0..3    both coats (how you find him), the red one, neither, the blue one
    arm_red, arm_blue, pad_red, pad_blue   the sleeves and shoulders of each
    motor, plates what drives Turncoat's blade, and what a coat covers
    hips, head, pad_r, pad_l, pad, arm, fore, fist, thigh, shin, foot
    tail_r, tail_l, tail_r_end, tail_l_end   the skirts of the two coats
    gun_0..1      Turncoat, blade in and blade gone
    saw           one blade, flat
    heap, heap_x  a stack of cut-up ships to hide behind, and what is left of it
    pole_r, pole_l   his two flags; drum the fire he keeps, throne-less seat, wall_0..1, gate

    python3 art/voxel/pipeline/boss_malo.py [part ...]
"""
from boss_kit import Model, V, arc, cloth, limb, main, noise3, np, rr, rub, speck

RU, RU2, WH, BL, PL, PL2, HO, EY, SA = "rm_rust", "rm_rust2", "rm_white", "rm_blue", "rm_plate", "rm_plate2", "rm_horn", "rm_eye", "rm_saw"
DK = "gunmetal2"
CR, CR2 = "war_red", "war_red2"                                                    # the coat he charges in


def torso(k):
    m = Model(20, 24, 19)
    X, Y, Z = m._grid()
    wide = np.interp(Z, (0, 3, 8, 12, 15), (5.2, 5.0, 6.8, 7.8, 4.4))
    deep = np.interp(Z, (0, 3, 8, 12, 15), (4.2, 4.2, 5.2, 5.2, 3.2))
    a = np.abs(Y)
    q = (a / wide) ** 2.5 + (np.abs(X) / deep) ** 2.5
    m.fill((q < 1) & (Z < 15), PL2)
    for i in range(3):                                                            # belly plates, riveted
        z = 0.8 + i * 2.1
        lap = (q < 1.2) & (Z > z) & (Z < z + 1.9) & (a < 4.6)
        m.fill(lap, PL)
        m.fill(lap & (Z < z + 0.45), PL2)
    chest = (q < 1.3) & (Z > 7.0) & (Z < 14.2 - a * 0.08)
    m.fill(chest, PL)
    m.fill(chest & (a < 0.6), PL2)
    m.fill(chest & (np.abs(Z - 10.4 - a * 0.15) < 0.4) & (X > 0), PL2)
    m.ellipsoid((5.4, 0, 9.2), (1.2, 2.2, 2.2), PL2)                                   # a ring through the plate, as a bull has
    r = np.hypot(Y, Z - 7.6)
    m.fill((np.abs(r - 1.7) < 0.45) & (np.abs(X - 6.6) < 0.6), SA)
    sides = (((1, CR, CR2), (-1, BL, "vk_navy")), ((1, CR, CR2), (-1, CR, CR2)), (), ((1, BL, "vk_navy"), (-1, BL, "vk_navy")))[k]       # both, red, none, blue
    for s, c, c2 in sides:                                                          # half a coat each, open down the front
        on = (Y * s > 0) & (q > 1.15) & (q < 1.75) & (Z < 15) & ((X < 1.6) | (a > (0.5 if k == 1 else 3.2)))              # the red one is buttoned
        m.fill(on, c)
        m.fill(on & (X > 0) & (a < 4.2), c2)
        m.fill(on & (Z < 0.9), c2)
        m.fill((Y * s > 1.4) & (q < 2.0) & (np.abs(Z - 14.0) < 1.3) & (X < 3.4), c2)          # a collar turned up
        if c == CR:
            speck(m, CR, CR2, 5, 0.70, 4)
            for z in (3.4, 7.4, 11.4):
                m.fill(on & (np.abs(Z - z) < 0.35) & (X < 0), CR2)
        else:
            m.fill(on & (np.abs(Z - 6.4) < 0.7), WH)
            m.fill(on & (np.abs(Z - 4.8) < 0.3), WH)
    if k == 0:
        m.fill((a < 0.5) & (X < -3) & (q > 1.1) & (q < 1.95) & (np.floor(Z * 0.9) % 2 == 0), SA)    # stitched up the back
    if k == 2:
        for s in (-1, 1):
            for z in (9.0, 12.0):
                m.bar((3.4, 5.0 * s, z), (5.4, 6.0 * s, z + 0.6), 0.7, HO, 0.15)
        m.fill((q < 1.32) & (np.abs(Y - 0.6 * (Z - 8)) < 0.4) & (X > 0) & (Z > 7), "molten")
    return rub(m, (PL,), HO, 3, 0.80)


def hips():
    m = Model(14, 17, 9)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.6), (3.6, 5.2, 2.7), 1.3) < 0, PL2)
    m.fill(rr((X, Y, Z - 7.3), (4.2, 5.9, 0.9), 0.8) < 0, RU2)
    m.box(3.6, -1.8, 6.0, 5.0, 1.8, 8.6, PL)
    for y in (-3.6, 0, 3.6):
        on = (np.abs(Y - y) < 1.5) & (np.abs(X - 3.0) < 1.0) & (Z < 6.4) & (Z > 0.6 + np.abs(Y - y) * 0.4)
        m.fill(on, PL)
        m.fill(on & (Z < 1.5 + np.abs(Y - y) * 0.4), PL2)
    return m


def head():
    m = Model(22, 32, 20)
    X, Y, Z = m._grid()
    q = (np.abs(X) / 4.2) ** 2.4 + (np.abs(Y) / 3.9) ** 2.4 + (np.abs(Z - 5.0) / 4.8) ** 2.4
    m.fill(q < 1, PL)
    muzzle = rr((X - 4.4, Y, Z - 2.8), (2.6, 2.7, 2.2), 1.0) < 0
    m.fill(muzzle, PL2)
    m.fill(muzzle & (X > 6.2) & (np.abs(np.abs(Y) - 1.2) < 0.6) & (np.abs(Z - 3.4) < 0.7), "soot")       # nostrils
    r = np.hypot(Y, (Z - 1.4) * 0.9)
    m.fill((np.abs(r - 1.7) < 0.45) & (np.abs(X - 7.4) < 0.6) & (Z < 2.8), SA)                    # the ring
    m.fill((q < 1.15) & (np.abs(Y) < 0.8) & (Z > 4) & (X > -1), PL2)
    for s in (-1, 1):
        eye = (np.abs(Z - 6.0 + 0.4 * (np.abs(Y) - 2.0)) < 0.6) & (np.abs(Y * s - 2.0) < 1.1) & (X > 2.0) & (q < 1.25)
        m.fill(eye, EY)
        m.bar((4.0, 0.6 * s, 7.2), (2.4, 3.8 * s, 7.4), 0.8, PL2)
        arc(m, [(0, 3.4 * s, 7.4), (0.2, 7.8 * s, 7.6), (1.4, 11.8 * s, 9.6), (3.4, 13.4 * s, 13.8), (4.8, 12.6 * s, 17.8)], 1.9, 0.35, HO)   # horns: out, then up and in
        m.fill((np.abs(np.abs(Y) - 5.2) < 0.6) & (np.hypot(X - 0.1, Z - 7.5) < 2.4), RU if s > 0 else BL)
    m.fill((np.abs(Y) > 5.8) & (Y > 0) & (m.g == V.M[HO]) & (np.floor(Y * 0.8) % 4 == 0), RU)       # his kills, a side's colour each horn
    m.fill((np.abs(Y) > 5.8) & (Y < 0) & (m.g == V.M[HO]) & (np.floor(Y * 0.8) % 4 == 0), BL)
    return rub(m, (PL,), HO, 5, 0.82)


def pad():
    m = Model(16, 14, 13)
    X, Y, Z = m._grid()
    for i in range(3):
        z = 7.2 - i * 2.1
        q = (X / (5.2 - 0.2 * i)) ** 2 + ((Y - 0.2 - 0.9 * i) / 3.8) ** 2
        lap = (q < 1) & (np.abs(Z - z + 0.10 * (Y - 0.9 * i + 1) ** 2) < 1.15) & (Y > -4 + i * 2)
        m.fill(lap, PL if i % 2 == 0 else PL2)
        m.fill(lap & (q > 0.78), PL2)
    for x in (-2.4, 0.2, 2.8):
        m.bar((x, 1.2, 8.0), (x, 2.2, 11.4), 1.0, HO, 0.2)
    return rub(m, (PL,), HO, 6, 0.78)


def arm():
    m, x, Y, z, q = limb(7.8, 10, [(0, 2.8, 2.8), (0.5, 3.0, 3.0), (1, 2.2, 2.2)], PL2, PL2)
    m.fill((q < 1.2) & (x > 2.2) & (x < 6.4), PL)
    m.fill((q < 1.28) & (np.abs(x - 6.2) < 0.45), RU2)
    return m


def sleeve(c, c2):
    """His arm in the coat he has on, with its cuff."""
    m, x, Y, z, q = limb(7.8, 10, [(0, 3.2, 3.2), (0.5, 3.4, 3.4), (1, 3.1, 3.1)], c, c)
    m.fill((q < 1.2) & (x > 7.0), c2)
    return speck(m, CR, CR2, 7, 0.70, 4) if c == CR else m


def cape(c, c2):
    """... and the shoulder of it, over the plate."""
    m = Model(16, 14, 13)
    X, Y, Z = m._grid()
    q = (X / 5.8) ** 2 + ((Y - 0.9) / 5.0) ** 2
    top = 9.4 - 0.13 * (Y + 1) ** 2 - 0.05 * X ** 2
    on = (q < 1) & (Z < top) & (Z > top - 2.0)
    m.fill(on, c)
    m.fill(on & (q > 0.90), c2)
    for x in (-2.4, 0.2, 2.8):
        m.bar((x, 1.2, 8.0), (x, 2.2, 11.8), 1.0, HO, 0.2)
    return speck(m, CR, CR2, 8, 0.70, 4) if c == CR else m


def fore():
    m, x, Y, z, q = limb(8.6, 10, [(0, 2.4, 2.4), (0.45, 3.2, 3.2), (1, 2.4, 2.4)], PL, PL2)
    for a in (1.2, 4.2, 7.4):
        m.fill((q < 1.2) & (np.abs(x - a) < 0.5), PL2)
    m.bar((-2.4, 0, 7.6), (-4.2, 0, 9.4), 0.9, HO, 0.2)
    return rub(m, (PL,), HO, 7, 0.8)


def fist():
    m = Model(8, 8, 8)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3.2), (2.4, 2.3, 2.4), 0.8) < 0, RU2)
    m.fill((rr((X, Y, Z - 3.2), (2.7, 2.7, 2.7), 0.8) < 0) & (Z > 4.2), PL)
    return m


def thigh():
    m, x, Y, z, q = limb(8.8, 11, [(0, 3.0, 3.0), (0.4, 3.4, 3.5), (1, 2.4, 2.4)], PL2, PL2)
    m.fill((q < 1.2) & (z > 0) & (x > 1.4) & (x < 7.4), PL)
    m.fill((q < 1.3) & (z > 0) & (np.abs(x - 7.0) < 0.5), HO)
    return m


def shin():
    m, x, Y, z, q = limb(8.8, 11, [(0, 2.4, 2.4), (0.35, 2.8, 3.0), (1, 2.2, 2.2)], PL, PL2)
    m.fill((q < 1.22) & (z > 0) & (np.abs(Y) < 0.6), HO)
    m.fill((q < 1.2) & (np.abs(x - 7.4) < 0.6), PL2)
    m.fill((q < 1.2) & (z < -0.6), PL2)
    return m


def foot():
    """A hoof, near enough: split up the front."""
    m = Model(15, 10, 5)
    X, Y, Z = m._grid()
    h = np.interp(X, (-4, 0, 4.6), (4.0, 3.8, 2.4))
    on = (rr((X - 0.4, Y), (4.6, 3.0), 1.3) < 0) & (Z < h)
    m.fill(on, PL2)
    m.fill(on & (X > 1.0), HO)
    m.fill(on & (X > 2.0) & (np.abs(Y) < 0.5), 0)
    m.fill(on & (Z < 0.7), "soot")
    return m


def tail(c, c2, end=False):
    m = cloth(7.4, 7.0 if not end else 7.8, 7.8 if not end else 7.0, c, c2, None if c == CR else WH, 0.0 if not end else (4.4 if c == CR else 1.4), 8, 1.5)
    if c == CR:
        speck(m, CR, CR2, 9, 0.70, 4)
    elif end:
        X, Y, Z = m._grid()
        m.fill((m.g > 0) & (np.abs(X - 0.4) < 0.7), WH)
    return m


def motor():
    """What turns Turncoat's blade: a drum with fins, over the grip."""
    m = Model(15, 13, 12)
    X, Y, Z = m._grid()
    r = np.hypot(X, Z - 5.4)
    m.fill((r < 4.0) & (np.abs(Y) < 4.4), PL2)
    m.fill((r < 5.0) & (np.abs(Y) < 4.0) & (np.floor((Y + 9) / 1.0) % 2 == 0), SA)      # cooling fins
    m.fill((r < 2.2) & (np.abs(Y) < 5.0), DK)
    m.bar((-3.4, 0, 8.4), (-6.0, 0, 10.6), 0.9, DK)
    m.soft = False
    return m


def plates():
    """The two plates over his chest, that a coat hides."""
    m = Model(20, 20, 16)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    wide = np.interp(Z, (0, 3, 8, 12, 15), (5.2, 5.0, 6.8, 7.8, 4.4))
    deep = np.interp(Z, (0, 3, 8, 12, 15), (4.2, 4.2, 5.2, 5.2, 3.2))
    q = (a / wide) ** 2.5 + (np.abs(X) / deep) ** 2.5
    on = (q > 1.2) & (q < 2.0) & (X > 0.8) & (Z > 4.2 + a * 0.35) & (Z < 14.4 - a * 0.10) & (a > 0.5) & (a < 4.8)
    m.fill(on, SA)
    m.fill(on & (q < 1.4), PL2)
    m.fill(on & (np.abs(Z - 9.6 - a * 0.15) < 0.35), DK)
    for s in (-1, 1):
        for y, z in ((1.6, 12.6), (5.0, 12.4), (2.0, 6.4), (5.2, 7.6)):
            m.fill(on & (np.hypot(Y - y * s, Z - z) < 0.7), HO)
    return m


def _blade(m, cx, cz, r, axis="y", y=0.0):
    """A saw blade; axis is what it turns on."""
    X, Y, Z = m._grid()
    u, w, t = (X - cx, Z - cz, Y - y) if axis == "y" else (X - cx, Y - y, Z - cz)
    d, a = np.hypot(u, w), np.arctan2(w, u)
    tooth = r - 1.7 * ((a * 14 / (2 * np.pi)) % 1.0)
    on = (d < tooth) & (np.abs(t) < 0.55)
    m.fill(on, SA)
    m.fill(on & (d < r - 2.6), DK)
    m.fill(on & (np.abs(d - r * 0.5) < 0.5), RU)
    for i in range(4):
        m.fill(on & (np.hypot(u - r * 0.55 * np.cos(i * 1.571 + 0.4), w - r * 0.55 * np.sin(i * 1.571 + 0.4)) < 0.9), 0)
    m.fill((d < 1.5) & (np.abs(t) < 1.0), PL)


def saw():
    m = Model(20, 20, 4)
    _blade(m, 0, 2.0, 9.0, "z")
    m.soft = False
    return m


def gun(loaded):
    """Turncoat. Grip at 0, the blade out at +x."""
    m = Model(44, 9, 20)
    X, Y, Z = m._grid()
    c = 9.0
    m.box(-1.0, -1.0, 2.4, 1.2, 1.0, 7.0, RU2)
    m.fill(rr((X + 0.5, Y, Z - c), (6.4, 2.4, 2.6), 0.8) < 0, WH)
    m.fill((rr((X + 0.5, Y, Z - c), (6.4, 2.6, 2.6), 0.8) < 0) & (Y > 0), RU)               # one side each colour, like him
    m.fill((rr((X + 0.5, Y, Z - c), (6.6, 2.7, 2.8), 0.8) < 0) & (np.abs(X + 2.4) < 0.7), PL2)
    m.fill((np.abs(Y) < 1.4) & (X > -13) & (X < -6) & (np.abs(Z - c + 0.6) < 1.8), PL2)
    m.fill((np.abs(Y) < 1.6) & (X > -14) & (X < -12.4) & (np.abs(Z - c + 0.8) < 2.6), PL)
    for s in (-1, 1):                                                             # the fork the blade sits in
        m.fill((np.abs(Y - 1.7 * s) < 0.6) & (X > 5) & (X < 14.5) & (np.abs(Z - c) < 1.4), PL)
        m.fill((np.hypot(X - 13.4, Z - c) < 2.0) & (np.abs(Y - 1.8 * s) < 0.7), PL2)
    m.bar((0, 0, c + 2.6), (5, 0, c + 4.4), 0.7, PL2)
    m.bar((5, 0, c + 4.4), (9, 0, c + 3.0), 0.7, PL2)
    m.dot(4.6, 0, c + 3.0, EY, 0.8)
    if loaded:
        _blade(m, 13.4, c, 8.0)
    m.soft = False
    return m


# ------------------------------------------------------------------- his yard


def heap():
    """Half of three ships."""
    m = Model(36, 24, 28)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 5, 40)
    m.fill((rr((X, Y, Z - 3), (16, 9, 4.0), 1.2) < 0), PL2)
    m.fill((rr((X + 2, Y - 0.5, Z - 9), (12, 8, 3.6), 1.4) < 0), WH)
    m.fill((rr((X + 2, Y - 0.5, Z - 9), (12, 8.2, 3.6), 1.4) < 0) & (np.abs(Z - 9) < 0.8), BL)
    m.fill((rr((X - 1 - (Z - 16) * 0.3, Y, Z - 16), (9.5, 7.2, 4.2), 1.2) < 0), RU)
    m.fill((rr((X - 1 - (Z - 16) * 0.3, Y, Z - 16), (9.5, 7.4, 4.2), 1.2) < 0) & (np.floor(X / 2.6 + 40) % 3 == 0), RU2)
    for x, y, z in ((-9, 7.6, 9), (-3, 7.6, 9), (3, 7.6, 9)):
        m.box(x - 1.2, y - 0.6, z + 1.2, x + 1.2, y + 0.8, z + 2.8, "soot")
    m.bar((8, 2, 19), (15, 4, 25), 1.4, PL2)
    m.bar((-7, 0, 19), (-11, -2, 26), 1.0, SA, 0.6)
    m.bar((12, 6, 3), (17, 9, 9), 1.2, PL)
    m.fill((np.hypot(Y - 2, Z - 16) < 2.4) & (X > 9) & (X < 13.6), DK)
    m.fill((np.hypot(Y - 2, Z - 16) < 1.6) & (X > 13) & (X < 14.2), RU2)
    m.fill((m.g > 0) & (n > 0.70), RU2)
    m.fill((m.g == V.M[WH]) & (n > 0.60), PL2)
    return m


def heap_x():
    m = Model(42, 32, 11)
    X, Y, Z = m._grid()
    n = noise3(m.g.shape, 4, 41)
    m.fill((np.hypot(X, Y * 1.4) < 14) & (Z < 1 + 5 * n - 0.02 * X * X), PL2)
    g = np.random.default_rng(4)
    for i in range(22):
        a, d, s = g.uniform(0, 6.28), g.uniform(3, 17), g.uniform(1.0, 3.0)
        x, y = d * np.cos(a), d * np.sin(a) * 0.75
        m.fill(rr((X - x + 0.4 * (Z - 1), Y - y, Z - s * 0.6), (s * 1.7, s, s * 0.6), 0.3) < 0, (RU, WH, PL2, RU2, BL)[g.integers(5)])
    return m


def pole(c, c2):
    """One of his two flags. The cloth hangs to +x."""
    m = Model(30, 9, 62)
    X, Y, Z = m._grid()
    x = X + 11
    m.fill((np.hypot(x, Y) < 1.0) & (Z < 60), PL2)
    m.fill((rr((x, Y), (3.4, 3.4), 1.0) < 0) & (Z < 3), PL2)
    m.dot(-11, 0, 60, PL, 1.6)
    w = 0.9 * np.sin(x * 0.42)
    on = (x > 0.8) & (x < 21 - 2.0 * (np.abs(Z - 45) < 1.6)) & (np.abs(Y - w) < 0.7) & (np.abs(Z - 46 + 0.10 * x) < 10)
    m.fill(on, c)
    m.fill(on & (np.abs(np.abs(Z - 46 + 0.10 * x) - 8.6) < 0.9), c2)
    if c == RU:                                                                   # a broken wheel
        r, a = np.hypot(x - 10.5, Z - 45), np.arctan2(Z - 45, x - 10.5)
        m.fill(on & (np.abs(r - 4.6) < 0.9) & (np.floor(a * 4 / np.pi) % 4 != 1), HO)
        m.fill(on & (r < 1.6), HO)
        m.fill(on & (noise3(m.g.shape, 3, 5) > 0.78) & (x > 13), 0)
    else:                                                                         # a plain bar and star
        m.fill(on & (np.abs(Z - 45) < 1.3), c2)
        m.fill(on & (np.abs(x - 10.5) + np.abs(Z - 45) < 4.2), c2)
        m.fill(on & (np.abs(x - 10.5) + np.abs(Z - 45) < 2.4), WH)
    m.soft = False
    return m


def drum(lit):
    m = Model(14, 14, 22)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    n = noise3(m.g.shape, 2.6, 44)
    m.fill((r < 5.2) & (Z < 12), RU)
    m.fill((r < 5.5) & ((np.abs(Z - 4) < 0.5) | (np.abs(Z - 8) < 0.5) | (Z > 11) & (Z < 12)), RU2)
    m.fill((r < 5.2) & (n > 0.62) & (Z < 12), RU2)
    m.fill((r < 4.4) & (Z > 9.6) & (Z < 13), 0)
    m.fill((r > 4.4) & (np.abs(Z - 6) < 0.8) & (np.floor(np.arctan2(Y, X) * 5 / np.pi) % 2 == 0) & (r < 5.4), EY if lit else "soot")
    m.fill((r < 4.4) & (Z > 8.4) & (Z < 10 + 2 * n), "ember" if lit and "ember" in V.M else ("rm_eye" if lit else "soot"))
    if lit:
        m.fill((r < 4.2 - (Z - 11) * 0.45 + 2.4 * (n - 0.5)) & (Z > 9) & (Z < 20), "rm_eye")
        m.fill((r < 2.0 - (Z - 11) * 0.3) & (Z > 9) & (Z < 16), "vk_hot")
    return m


def seat():
    """A pilot's chair on a stack of tyres, facing +x."""
    m = Model(22, 22, 26)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    for z in (1.6, 4.4):
        m.fill((np.hypot(r - 6.6, (Z - z) * 1.2) < 1.9), "soot")
    m.fill((r < 6.4) & (Z < 6), PL2)
    m.fill(rr((X, Y, Z - 8), (6.4, 6.2, 1.8), 1.0) < 0, RU2)
    m.fill(rr((X + 5.8 + (Z - 15) * 0.12, Y, Z - 16), (1.6, 6.0, 8.0), 1.0) < 0, RU)
    m.fill(rr((X + 4.4 + (Z - 15) * 0.12, Y, Z - 16), (0.7, 4.6, 6.4), 0.6) < 0, RU2)
    for s in (-1, 1):
        m.fill(rr((X, Y - 6.8 * s, Z - 11.4), (5.4, 1.0, 0.9), 0.6) < 0, PL)
        m.fill(rr((X - 3, Y - 6.8 * s, Z - 9.6), (0.8, 0.8, 2.0), 0.4) < 0, PL2)
    return m


def wall(k):
    """Two tiles of fence: hull plate on edge, held up with whatever there was."""
    m = Model(34, 13, 26)
    X, Y, Z = m._grid()
    g = np.random.default_rng(60 + k)
    n = noise3(m.g.shape, 6, 61 + k)
    x = -16.5
    while x < 16.4:
        w = float(g.uniform(4.2, 8.0))
        h, c, y = float(g.uniform(13, 22)), (RU, PL2, WH, RU2, RU)[g.integers(5)], float(g.uniform(-0.8, 0.8))
        on = (X > x) & (X < min(x + w, 16.6)) & (np.abs(Y - y) < 1.2) & (Z < h - 0.8 * np.sin(X))
        m.fill(on, c)
        m.fill(on & ((X < x + 0.6) | (Z > h - 1.6)), PL2)
        if g.random() < 0.5:
            m.fill(on & (np.abs(Z - h * 0.6) < 0.8), (BL, RU2)[g.integers(2)])
        x += w
    m.fill((m.g > 0) & (n > 0.72), RU2)
    for bx in (-10, 9):
        m.bar((bx, 5.4, 0), (bx + 1, 0.8, 14), 0.9, PL2)
        m.bar((bx, -5.4, 0), (bx + 1, -0.8, 14), 0.9, PL2)
    for bx in np.arange(-14, 15, 7.0):
        m.bar((bx, 0, 14), (bx + g.uniform(-2, 2), g.uniform(-2, 2), 24), 0.6, SA, 0.15)
    if k:
        _blade(m, 3, 11, 5.4, "y", 1.6)
    return m


def gate():
    m = Model(17, 9, 27)
    X, Y, Z = m._grid()
    m.fill((np.abs(Y) < 1.4) & (Z < 22), RU)
    m.fill((np.abs(Y) < 1.5) & (np.abs((X + Z) % 8 - 4) < 1.4) & (Z > 3) & (Z < 19), PL2)
    for z in (2, 11, 20):
        m.fill((np.abs(Y) < 2.4) & (np.abs(Z - z) < 1.2), PL2)
    for x in (-5.6, 0, 5.6):
        m.bar((x, 0, 21), (x, 0, 26.4), 1.0, SA, 0.15)
    return speck(m, RU, RU2, 6, 0.62, 5)


PARTS = {"hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "tail_r": lambda: tail(CR, CR2), "tail_l": lambda: tail(WH, BL), "tail_r_end": lambda: tail(CR, CR2, True), "tail_l_end": lambda: tail(WH, BL, True),
         "arm_red": lambda: sleeve(CR, CR2), "arm_blue": lambda: sleeve(BL, "vk_navy"), "pad_red": lambda: cape(CR, CR2), "pad_blue": lambda: cape(BL, "vk_navy"),
         "motor": motor, "plates": plates, "saw": saw, "heap": heap, "heap_x": heap_x, "pole_r": lambda: pole(RU, RU2), "pole_l": lambda: pole(WH, BL), "seat": seat, "gate": gate}
for _k in range(4):
    PARTS["torso_%d" % _k] = lambda k=_k: torso(k)
for _k in range(2):
    PARTS["gun_%d" % _k] = lambda k=_k: gun(not k)
    PARTS["drum_%d" % _k] = lambda k=_k: drum(k)
    PARTS["wall_%d" % _k] = lambda k=_k: wall(k)

if __name__ == "__main__":
    main(PARTS, "vx_rm_", "bosses3")
