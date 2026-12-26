"""Fleet Admiral Holt, in loose parts (boss_kit.py), and the vault she guards
aboard the Steadfast Accord (godot/src/onfoot/duels/holt.gd).

Sixty, straight as a mast, in white command armour over navy, with more gold on
her than anyone. A service cutlass in one hand; in the other the fire control
slate the ship's own guns listen to.

    torso, hips, head, pad, arm, fore, fist, thigh, shin, foot
    tail, tail_end        lengths of her coat
    cutlass, slate_0..1   (1: calling a shot)
    door, door_x, slot    a blast door that comes up out of the deck, what a
                          broadside leaves of it, and the slot it waits in
    turret_0..1, gun      the vault's wall guns (1: loaded)
    gate                  what shuts you in
    flag, floor           fleet colours, the crest in the deck

    python3 art/voxel/pipeline/boss_holt.py [part ...]
"""
from boss_kit import Model, cloth, limb, main, np, rr, rub

PL, PL2, NA, NA2, GO, GO2, DA, ST, ST2, LI = ("ho_plate", "ho_plate2", "ho_navy", "ho_navy2", "ho_gold", "ho_gold2", "ho_dark", "ho_steel", "ho_steel2", "ho_lit")


def torso():
    m = Model(15, 18, 16)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    wide = np.interp(Z, (0, 2.6, 7.5, 11, 13), (3.7, 3.4, 4.9, 5.9, 3.2))
    deep = np.interp(Z, (0, 2.6, 7.5, 11, 13), (2.8, 2.6, 3.6, 3.4, 2.2))
    q = (a / wide) ** 2.5 + (np.abs(X) / deep) ** 2.4
    m.fill((q < 1) & (Z < 13), NA)
    plate = (q < 1.36) & (Z > 4.4) & (Z < 12.6)
    m.fill(plate, PL)
    m.fill(plate & ((Z < 5.4) | (a > wide * 0.98)), PL2)
    m.fill((q < 1.4) & (X > 0) & (a < 1.1) & (Z > 4.4) & (Z < 12.4), NA)          # the coat's front, down the middle
    for z in (6, 8, 10):                                                          # two rows of buttons
        for y in (-2.0, 2.0):
            m.fill((np.hypot(Y - y, Z - z) < 0.75) & (X > 1.5) & (q < 1.7), GO)
    for s in (-1, 1):                                                             # lapels edged in gold
        m.fill(plate & (X > 0) & (np.abs(a - 1.4 - (Z - 5) * 0.12) < 0.35), GO)
    m.fill((q < 1.15) & (np.abs(Z - 3.4) < 0.9), DA)                                # belt
    m.box(2.2, -1.1, 2.6, 4.0, 1.1, 4.3, GO)
    for i, c in enumerate((GO, "ho_red", LI, PL)):                                # ribbons over the heart
        m.fill((X > 2.0) & (q < 1.72) & (np.abs(Y - 3.0 - (i % 2) * 1.3 + 0.5) < 0.6) & (np.abs(Z - 9.4 + (i // 2) * 1.1) < 0.5), c)
    m.bar((2.2, -5.2, 11.8), (3.9, -1.4, 8.6), 0.55, GO)                             # an aiguillette
    m.bar((2.0, -4.6, 12.2), (3.8, -1.2, 9.8), 0.45, GO2)
    m.fill((np.abs(Y) < 2.2) & (X < -2.2) & (q < 1.7) & (Z > 4) & (Z < 11.6), PL2)      # the pack that runs the armour
    m.fill((np.abs(np.abs(Y) - 1.1) < 0.4) & (X < -2.4) & (q < 1.95) & (Z > 5) & (Z < 10.6), LI)
    r = np.hypot(X + 0.2, Y)
    m.fill((r < 3.5) & (r > 2.3) & (Z > 11.4) & (Z < 14.8) & ((X < 1.4) | (Z < 12.6)), NA)
    m.fill((r < 3.6) & (r > 2.3) & (Z > 14.2) & (Z < 14.8) & (X < 1.4), GO)
    return m


def hips():
    m = Model(12, 14, 9)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5.4), (2.8, 4.0, 2.5), 1.4) < 0, NA2)
    m.fill(rr((X, Y, Z - 7.0), (3.3, 4.6, 0.9), 0.7) < 0, DA)
    m.box(2.8, -1.2, 6.1, 3.9, 1.2, 7.9, GO)
    for s in (-1, 1):                                                           # tassets
        on = (rr((Y - 3.4 * s, Z - 4.2), (1.7, 2.6), 0.6) < 0) & (X > 1.4) & (X < 2.9)
        m.fill(on, PL)
        m.fill(on & (Z < 2.4), GO)
        m.fill((rr((X, Z - 4.0), (2.0, 2.8), 0.6) < 0) & (np.abs(Y - 4.6 * s) < 0.7), PL)
    return m


def head():
    m = Model(16, 17, 20)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    q = (np.abs(X + 0.1) / 3.5) ** 2.6 + (a / 3.05) ** 2.6 + (np.abs(Z - 4.6) / 4.7) ** 2.6
    m.fill(q < 1, "ho_skin")
    m.fill((q < 1.02) & (Z < 1.7), "ho_skin2")
    m.bar((3.1, 0, 5.3), (4.1, 0, 3.7), 0.65, "ho_skin")                             # a straight nose
    m.fill((X > 2.6) & (q < 1.12) & (np.abs(Z - 3.0) < 0.3) & (a < 1.2), "ho_skin2")    # a level mouth
    for s in (-1, 1):
        y = Y - 1.45 * s
        m.fill((X > 2.5) & (q < 1.12) & (np.abs(Z - 5.4) < 0.45) & (np.abs(y) < 0.75), PL)
        m.fill((X > 2.5) & (q < 1.2) & (np.abs(Z - 5.4) < 0.5) & (np.abs(y) < 0.35), "ho_eye")
        m.fill((X > 2.5) & (q < 1.25) & (np.abs(Z - 6.35 + 0.1 * s * y) < 0.35) & (np.abs(y) < 1.0), "ho_hair2")
        m.fill((X > 2.4) & (q < 1.1) & (np.abs(Z - 4.0) < 0.3) & (np.abs(y - 0.6 * s) < 0.4), "ho_skin2")
    hair = (q < 1.5) & (Z > 1.2) & (Z < 8) & ((X < 0.3) | ((a > 2.6) & (X < 1.6) & (Z > 2.6)))      # an iron grey bob
    m.fill(hair, "ho_hair")
    m.fill(hair & (np.abs(np.sin(Y * 2.4 + X * 0.7)) < 0.35), "ho_hair2")
    # the cap: navy band, white crown, gold everywhere there was room
    r = (np.abs(X) / 4.1) ** 2.4 + (a / 3.8) ** 2.4
    m.fill((r < 1) & (Z > 7.0) & (Z < 9.4), NA)
    m.fill((r < 1.06) & ((np.abs(Z - 7.2) < 0.4) | (np.abs(Z - 9.2) < 0.35)), GO)
    crown = (((X + 0.3) / 5.2) ** 2 + (Y / 4.9) ** 2 < 1) & (Z > 9.2) & (Z < 11.6 + X * 0.16)
    m.fill(crown, PL)
    m.fill(crown & (Z < 10.0), PL2)
    m.fill((X > 2.2) & (X < 6.4 - a * 0.45) & (a < 3.6) & (np.abs(Z - 7.0 + (X - 3) * 0.18) < 0.45), DA)       # the peak
    m.fill((X > 5.2 - a * 0.45) & (X < 6.4 - a * 0.45) & (a < 3.4) & (np.abs(Z - 7.0 + (X - 3) * 0.18) < 0.6), GO)
    t = np.arctan2(Z - 8.4, Y)
    rr_ = np.hypot(Y, Z - 8.4)
    m.fill((X > 3.4) & (X < 4.9) & (rr_ < 1.15 + 0.7 * np.cos(5 * (t - np.pi / 2))), GO)
    # command set: an ear cup and a mic
    m.fill((np.hypot(X + 0.2, Z - 5.0) < 1.3) & (Y > 2.9) & (Y < 4.0), DA)
    m.fill((np.hypot(X + 0.2, Z - 5.0) < 0.7) & (Y > 3.5) & (Y < 4.3), LI)
    m.bar((0.4, 3.6, 4.2), (3.4, 2.4, 2.4), 0.35, DA)
    return m


def pad():
    """An epaulette that stops bullets: white plate, gold fringe."""
    m = Model(13, 13, 14)
    X, Y, Z = m._grid()
    q = (X / 3.8) ** 2 + ((Y - 0.6) / 3.3) ** 2
    lift = 0.10 * (Y + 0.6) ** 2
    m.fill((q < 1) & (np.abs(Z - 6.4 + lift) < 1.2), PL)
    m.fill((q < 1.12) & (q > 0.72) & (np.abs(Z - 6.0 + lift) < 0.7), GO)
    m.fill((q < 0.42) & (np.abs(Z - 7.4 + lift) < 0.8), GO)
    m.fill((q < 0.14) & (np.abs(Z - 8.0 + lift) < 0.8), PL)
    for x in np.arange(-3.0, 3.1, 0.9):
        m.bar((x, 3.4 - abs(x) * 0.2, 4.8), (x, 3.9 - abs(x) * 0.2, 2.0), 0.42, GO if int(x * 10) % 2 else GO2)
    m.fill((rr((X, Y - 2.4, Z - 3.6), (2.6, 0.8, 1.6), 0.5) < 0), PL2)
    return m


def arm():
    m, x, Y, z, q = limb(6.8, 7, [(0, 1.8, 1.8), (0.5, 2.0, 2.0), (1, 1.6, 1.6)], NA, NA2)
    m.fill((q < 1.25) & (x > 2.4) & (x < 5.8) & (z > -0.4), PL)
    m.fill((q < 1.32) & (np.abs(x - 5.4) < 0.35), GO)
    return m


def fore():
    m, x, Y, z, q = limb(7.8, 9, [(0, 1.6, 1.6), (0.4, 2.0, 2.0), (1, 1.6, 1.6)], NA2, DA)
    m.fill((q < 1.3) & (z > -0.6) & (x > 0.8) & (x < 6.0), PL)
    for u in (5.0, 6.1, 7.0):                                                     # an admiral's rings
        m.fill((q < 1.35) & (np.abs(x - u) < 0.32), GO)
    m.fill((q < 1.42) & (z > 0) & (np.abs(Y) < 0.5) & (x > 1.4) & (x < 4.2), LI)
    return m


def fist():
    m = Model(6, 6, 6)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3), (1.8, 1.6, 1.8), 0.7) < 0, PL)
    m.fill((rr((X, Y, Z - 3), (2.0, 1.8, 2.0), 0.7) < 0) & (Z > 4.0), PL2)
    return m


def thigh():
    m, x, Y, z, q = limb(8.0, 8, [(0, 2.0, 2.0), (0.35, 2.4, 2.4), (1, 1.6, 1.6)], NA2, NA2)
    m.fill((q < 1.25) & (z > 0.5) & (x > 2.0) & (x < 6.8), PL)
    m.fill((q < 1.04) & (np.abs(Y) > 1.5) & (np.abs(z) < 0.5), GO)                  # the stripe
    return m


def shin():
    m, x, Y, z, q = limb(8.0, 9, [(0, 1.7, 1.7), (0.3, 1.9, 2.0), (1, 1.4, 1.4)], DA, DA)
    m.fill((q < 1.32) & (z > 0) & (x > 1.6), PL)
    m.fill((q < 1.4) & (np.abs(x - 1.2) < 0.45), GO)
    m.bar((0.2 - 4, 0, 6.6), (1.8 - 4, 0, 7.2), 1.2, PL)
    return m


def foot():
    m = Model(12, 6, 4)
    X, Y, Z = m._grid()
    h = np.interp(X, (-3, 0, 5), (3.2, 2.8, 1.2))
    on = (np.abs(Y) < np.interp(X, (-3, 1, 5), (1.7, 1.8, 1.0))) & (X > -3) & (X < 5) & (Z < h)
    m.fill(on, DA)
    m.fill(on & (X > 2.2), PL2)
    return m


def tail(end=False):
    return cloth(6.5, 5.4 if not end else 6.0, 6.0 if not end else 6.6, NA, "ho_red", GO, 0.0, 5)


def cutlass():
    m = Model(40, 8, 10)
    X, Y, Z = m._grid()
    m.bar((-3.4, 0, 3.4), (2.0, 0, 3.4), 0.9, DA)
    m.dot(-4.0, 0, 3.4, GO, 1.2)
    guard = (np.abs(np.hypot(X + 0.4, Z - 3.4) - 3.3) < 0.55) & (Z < 3.6) & (np.abs(Y) < 1.5)
    m.fill(guard, GO)
    m.fill((np.abs(X - 2.8) < 0.6) & (np.hypot(Y, Z - 3.4) < 2.1), GO)
    x = X - 3.2
    mid = 3.4 + 0.010 * x ** 2
    half = np.interp(x, (0, 7, 11.5, 15.4), (1.1, 1.25, 1.7, 0.1))
    b = (x > 0) & (x < 15.4) & (np.abs(Z - mid) < half) & (np.abs(Y) < 0.6)
    m.fill(b, ST)
    m.fill(b & (Z < mid - half + 0.9), "ho_blade")
    m.fill(b & (np.abs(Z - mid - 0.3) < 0.3) & (x < 10), LI)
    m.soft = False
    return m


def slate(on):
    """Fire control: a screen with a grip, held out like a mirror."""
    m = Model(12, 11, 9)
    X, Y, Z = m._grid()
    m.bar((-3.2, 0, 3.4), (1.0, 0, 3.4), 0.8, DA)
    m.fill((rr((X - 3.4, Y), (2.6, 4.0), 0.7) < 0) & (np.abs(Z - 3.4) < 0.8), ST2)
    m.fill((rr((X - 3.4, Y), (2.1, 3.5), 0.5) < 0) & (np.abs(Z - 4.3) < 0.45), "ho_warn" if on else LI)
    m.fill((rr((X - 3.4, Y), (2.1, 3.5), 0.5) < 0) & (np.abs(Z - 4.4) < 0.5) & (np.abs((X * 2) % 2 - 1) < 0.35), DA)
    m.bar((5.6, 3.2, 3.4), (8.6 - 3.0, 3.2, 7.4), 0.35, GO)
    return m


# --------------------------------------------------------------- the vault


def plates(m, on, X, u, Z):
    m.fill(on, "ho_door")
    m.fill(on & ((np.abs((u + 40) % 10 - 5) > 4.5) | (np.abs((Z + 40) % 9 - 4) > 4.2)), "ho_door2")
    m.fill(on & (np.abs(X) > 2.0) & (np.hypot((u + 40) % 10 - 5, (Z + 40) % 9 - 4) < 0.75), ST)


def stripes(m, on, u, Z):
    m.fill(on, "ho_haz")
    m.fill(on & (np.floor((u + Z + 60) / 2.4) % 2 == 0), DA)


def door():
    """Wide in y, 40 across; it comes up out of its slot."""
    m = Model(12, 44, 32)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    on = (np.abs(X) < 3.0) & (a < 20) & (Z < 27)
    plates(m, on, X, Y, Z)
    stripes(m, on & (Z > 23.4), Y, Z)
    m.fill((np.abs(X) < 3.6) & (np.abs(a - 19.4) < 1.6) & (Z < 28.4), ST2)
    m.fill((np.abs(X) < 3.6) & (a < 20) & (np.abs(Z - 27.4) < 0.9), ST)
    for y in (-10, 0, 10):
        m.fill((np.abs(X) < 3.7) & (np.abs(Y - y) < 1.4) & (np.abs(Z - 13.5) < 4.2), ST2)
        m.fill((np.abs(X) < 4.0) & (np.abs(Y - y) < 0.6) & (np.abs(Z - 13.5) < 3.2), LI)
    return m


def door_x():
    m = Model(26, 46, 16)
    X, Y, Z = m._grid()
    r = np.random.default_rng(5)
    top = 5 + 6 * np.abs(np.sin(Y * 0.37)) * (0.3 + np.abs(Y) / 24)
    on = (np.abs(X) < 3.0) & (np.abs(Y) < 20) & (Z < top)
    plates(m, on, X, Y, Z)
    m.fill(on & (Z > top - 1.0), "ho_warn")
    m.fill(on & (Z > top - 0.6), DA)
    for _ in range(16):
        x, y, a, l = r.uniform(-10, 10), r.uniform(-19, 19), r.uniform(0, 3.1), r.uniform(1.4, 4)
        m.bar((x, y, 0.8), (x + l * np.cos(a), y + l * np.sin(a), 1.0 + r.random() * 1.8), 0.8, ("ho_door", "ho_door2", ST, "ho_haz")[r.integers(4)])
    return m


def slot():
    m = Model(14, 46, 2)
    X, Y, Z = m._grid()
    on = (np.abs(X) < 5.6) & (np.abs(Y) < 22) & (Z < 0.9)
    stripes(m, on, Y, X)
    m.fill((np.abs(X) < 3.6) & (np.abs(Y) < 20.4) & (Z < 1.0), DA)
    m.fill((np.abs(X) < 0.6) & (np.abs(Y) < 20) & (Z < 1.1), ST2)
    m.soft = False
    return m


def turret(hot):
    """A wall gun on its yoke, barrel along +x."""
    m = Model(44, 24, 26)
    X, Y, Z = m._grid()
    m.fill((np.hypot(X + 8, Y) < 9) & (Z < 3), ST2)
    m.fill((np.hypot(X + 8, Y) < 7) & (Z < 5), PL2)
    for s in (-1, 1):
        m.fill((rr((X + 8, Z - 10), (4, 7), 1.2) < 0) & (np.abs(Y - 7 * s) < 1.4), PL)
        m.fill((np.hypot(X + 8, Z - 14) < 2.0) & (np.abs(Y - 8.4 * s) < 0.8), GO)
    m.fill(rr((X + 7, Y, Z - 14), (8, 5, 5), 1.6) < 0, PL)
    m.fill((rr((X + 7, Y, Z - 14), (8.3, 5.3, 1.2), 0.6) < 0), NA)
    for s in (-1, 1):
        m.bar((0, 2.4 * s, 14), (18, 2.4 * s, 14), 1.7, ST)
        m.bar((15, 2.4 * s, 14), (19, 2.4 * s, 14), 2.3, ST2)
        m.bar((18.8, 2.4 * s, 14), (19.6, 2.4 * s, 14), 1.2, "ho_warn" if hot else DA)
    m.fill((np.abs(X + 14.6) < 0.9) & (np.abs(Y) < 3) & (np.abs(Z - 15) < 2), "ho_warn" if hot else LI)
    return m


def gate():
    m = Model(17, 8, 30)
    X, Y, Z = m._grid()
    on = (np.abs(Y) < 2.4) & (np.abs(X) < 8.2) & (Z < 27)
    plates(m, on, Y, X, Z)
    stripes(m, on & (np.abs(Z - 3) < 1.6), X, Z)
    m.fill((np.abs(Y) < 3.0) & (np.abs(X) < 8.2) & (np.abs(Z - 27) < 1.0), ST)
    m.fill((np.abs(Y) < 3.2) & (np.abs(X) < 1.0) & (np.abs(Z - 15) < 5), "ho_warn")
    return m


def flag():
    m = Model(16, 6, 46)
    X, Y, Z = m._grid()
    m.bar((-6, 0, 0), (-6, 0, 45), 0.7, GO)
    m.fill((rr((X + 6, Y), (2.4, 2.4), 0.6) < 0) & (Z < 1.8), ST2)
    m.dot(-6, 0, 44.6, GO, 1.4)
    fold = 0.8 * np.sin(X * 0.7)
    on = (X > -6) & (X < 7) & (np.abs(Y - fold) < 0.6) & (Z > 15 + np.abs(X - 0.5) * 0.6) & (Z < 43)
    m.fill(on, NA)
    m.fill(on & ((X > 5.8) | (Z > 42) | (Z < 16.2 + np.abs(X - 0.5) * 0.6)), GO)
    m.fill(on & (np.abs(Z - 24) < 1.4), PL)
    t, r = np.arctan2(Z - 33, X - 0.5), np.hypot(X - 0.5, Z - 33)
    m.fill(on & (r < 2.6 + 1.5 * np.cos(5 * (t - np.pi / 2))), GO)
    return m


def floor():
    """The fleet's crest let into the deck round the case."""
    m = Model(120, 120, 2)
    X, Y, Z = m._grid()
    r, t = np.hypot(X, Y), np.arctan2(Y, X)
    flat = Z < 0.8
    m.fill((r < 58) & (r > 53) & flat, NA)
    m.fill((np.abs(r - 58) < 0.8) & flat, GO)
    m.fill((np.abs(r - 53) < 0.6) & flat, GO)
    m.fill((r < 58) & (r > 53) & (np.abs((t * 16 / np.pi) % 1 - 0.5) < 0.10) & flat, GO)
    star = r < 34 + 14 * np.cos(8 * t)
    m.fill(star & (r > 24) & flat, NA2)
    m.fill((np.abs(r - 34 - 14 * np.cos(8 * t)) < 0.9) & (r > 24) & flat, GO2)
    m.fill((r < 24) & flat, "ho_door2")
    m.fill((np.abs(r - 24) < 0.9) & (Z < 1.2), GO)
    m.fill((r < 24) & (np.abs((r + 1) % 6 - 3) < 0.35) & flat, ST2)
    m.soft = False
    return m


def dial():
    """What turns the Light: a ship's telegraph on its post, the face to +X."""
    m = Model(16, 22, 32)
    X, Y, Z = m._grid()
    m.fill((np.hypot(X, Y) < 5.0) & (Z < 1.6), "ho_dark")
    m.fill((np.hypot(X, Y) < 2.0) & (Z < 14), "ho_steel2")
    r = np.hypot(Y, Z - 19)
    m.fill((r < 9.0) & (np.abs(X) < 2.6), "ho_steel")
    m.fill((r < 7.2) & (X > 1.4) & (X < 2.8), "ho_navy")
    t = np.arctan2(Y, Z - 19)
    m.fill((r < 6.8) & (r > 4.6) & (X > 1.4) & (X < 3.4) & (np.cos(t * 8) > 0.5), "ho_steel")
    m.bar((3.2, 0, 19), (3.2, 3.6, 24.0), 0.9, "ho_lit")
    m.fill((r < 1.6) & (X > 1) & (X < 4.4), "ho_steel")
    m.bar((0, 9.0, 19), (0, 9.8, 27), 1.0, "ho_steel")
    return m


PARTS = {"dial": dial, "torso": torso, "hips": hips, "head": head, "pad": pad, "arm": arm, "fore": fore, "fist": fist, "thigh": thigh, "shin": shin, "foot": foot,
         "tail": tail, "tail_end": lambda: tail(True), "cutlass": cutlass, "slate_0": lambda: slate(0), "slate_1": lambda: slate(1),
         "door": lambda: rub(door(), ("ho_door", "ho_door2"), ST, 3, 0.6), "door_x": door_x, "slot": slot, "turret_0": lambda: turret(0), "turret_1": lambda: turret(1),
         "gate": gate, "flag": flag, "floor": floor}

if __name__ == "__main__":
    main(PARTS, "vx_holt_", "holt")
