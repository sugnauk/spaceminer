"""Forgemistress Ada Kell in her loader suit, in loose parts (boss_kit.py), and
the foundry aboard Old Thunder she fights in (godot/src/onfoot/duels/kell.gd).

The suit moves ladles: legs like jacks, a furnace on its back, an open cab in a
roll cage with Kell strapped in it. On the right arm a press hammer off a drop
forge, on the left a claw that lifts castings. Clan red over iron, brass where
somebody cared, and the paint rubbed through where she leans on things.

    torso_0..1    the yoke and the furnace; 1: its doors blown open
    head_0..1     the cab, with her in it; 1: empty, the cage thrown up
    hips, pad, arm, fore, fist, thigh, shin, foot
    hammer_0..1   1: the head hot
    claw_0..1     shut, open
    mould, mould_x      a casting mould to stand behind, and what is left of it
    quench, quench_x    a water tower for cooling castings, and a burst one
    stamp, stamp_bed    a drop hammer's head, and the plate it comes down on
    ladle_0..1    on its rail; 1: tipped and pouring
    furnace_0..1  a furnace in the wall; 1: its door up
    names         the wall of names
    ingot, puddle_0..1, gate, floor

    python3 art/voxel/pipeline/boss_kell.py [part ...]
"""
from boss_kit import Model, limb, main, noise3, np, rr, rub

RE, RE2, WO, IR, IR2, DA, ST, ST2, BR, BR2 = ("ke_red", "ke_red2", "ke_worn", "ke_iron", "ke_iron2", "ke_dark", "ke_steel", "ke_steel2", "ke_brass", "ke_brass2")
HI, HI2, LA, WA, ME, ME2, EM, CR, HZ, CM = ("ke_hide", "ke_hide2", "ke_lamp", "ke_warn", "ke_melt", "ke_melt2", "ke_ember", "ke_crust", "ke_haz", "ke_cream")


def bolts(m, pts, mat=BR, r=0.6):
    for p in pts:
        m.dot(*p, mat, r)


def stripes(m, on, u, w=2.4):
    m.fill(on, HZ)
    m.fill(on & (np.floor((u + 80) / w) % 2 == 0), DA)


def worn(m, seed=1, odds=0.55):
    return rub(m, (RE, RE2), WO, seed, odds)


# ---------------------------------------------------------------- the suit


def torso(k):
    m = Model(38, 34, 34)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    # the spine column and a yoke across the shoulders
    m.fill(rr((X + 1, Y, Z - 5), (4.2, 5.0, 5.0), 1.6) < 0, IR2)
    for z in (1.6, 4.4, 7.2):
        m.fill(rr((X + 1, Y, Z - z), (4.8, 5.6, 0.9), 0.7) < 0, IR)
    yoke = rr((X + 2.6, Y, Z - 13), (4.8, 11.6, 3.6), 1.8) < 0
    m.fill(yoke, RE)
    m.fill(yoke & (np.abs(Z - 13) < 0.5), RE2)
    m.fill(yoke & (np.abs(a - 7.4) < 0.5), RE2)
    m.fill((rr((X + 2.6, Y, Z - 16.2), (4.0, 10.6, 0.8), 0.7) < 0), IR)
    for s in (-1, 1):
        m.fill((np.hypot(X + 0.5, Z - 13.6) < 3.6) & (np.abs(Y - 11.4 * s) < 1.4), IR2)
        m.fill((np.hypot(X + 0.5, Z - 13.6) < 2.2) & (np.abs(Y - 12.4 * s) < 1.0), BR)
        m.bar((2.6, 4.2 * s, 2.0), (3.6, 8.6 * s, 11.0), 1.0, ST2)                # jacks from hip to shoulder
        m.bar((2.6, 4.2 * s, 2.0), (3.1, 6.4 * s, 6.6), 1.6, IR)
        # belly plates, laid like shingles
        for i in range(3):
            on = (rr((Y - 3.4 * s, Z - 3.0 - i * 2.7), (3.1, 1.6), 0.6) < 0) & (X > 2.6) & (X < 4.6 + i * 0.5)
            m.fill(on, RE if i % 2 == 0 else RE2)
    # the furnace on its back: riveted drum, brick mouth, two stacks
    r = np.hypot(X + 10.2, Y * 0.86)
    drum = (r < 6.4) & (Z > 1.0) & (Z < 19)
    m.fill(drum, IR)
    m.fill(drum & (r > 5.4) & (np.abs((Z - 1) % 6 - 3) < 0.6), BR2)
    m.fill((r < 5.2) & (Z > 18.4) & (Z < 20.6), IR2)
    for s in (-1, 1):
        m.bar((-11.5, 3.6 * s, 18), (-12.5, 4.6 * s, 29.5), 1.9, IR2)
        m.fill((np.hypot(X + 12.4, Y - 4.5 * s) < 2.5) & (np.abs(Z - 29) < 0.9), BR)
        m.fill((np.hypot(X + 12.5, Y - 4.6 * s) < 1.4) & (Z > 28.8) & (Z < 30.4), EM if not k else ME2)
        m.bar((-6.0, 6.4 * s, 4), (-3.0, 7.4 * s, 11), 0.7, BR)
    back = (X < -14.6) & (X > -17.4) & (a < 4.8) & (Z > 3.4) & (Z < 15.4)
    m.fill(back, IR2)
    if k:                                                                     # the doors blown wide, all of it showing
        m.fill((X < -13.4) & (X > -17.0) & (a < 3.9) & (Z > 4.4) & (Z < 14.4), ME2)
        m.fill((X < -13.4) & (X > -17.4) & (a < 2.6) & (Z > 5.6) & (Z < 12.6), ME)
        for s in (-1, 1):
            m.fill((np.abs(Y - 6.4 * s) < 0.8) & (X < -14.4) & (X > -21.5) & (Z > 3.8) & (Z < 15.0), IR)
            m.fill((np.abs(Y - 5.7 * s) < 0.4) & (X < -15.4) & (X > -20.5) & (Z > 5) & (Z < 14), EM)
    else:
        door = (X < -16.4) & (X > -18.0) & (a < 4.2) & (Z > 4.2) & (Z < 14.6)
        m.fill(door, IR)
        m.fill(door & (np.abs((Z - 4.6) % 2.6 - 1.3) < 0.6) & (a < 3.2), ME2)           # it glows through the slats
        m.fill(door & (a < 0.5), BR2)
    # the gauge, and pipes over the yoke into the arms
    m.fill((np.hypot(Y - 3.2, Z - 13.6) < 1.5) & (X > 1.6) & (X < 3.0), CM)
    m.bar((2.8, 3.2, 13.6), (2.8, 4.0, 14.4), 0.35, WA)
    for s in (-1, 1):
        m.bar((-8, 3 * s, 20), (-4, 9.8 * s, 18.4), 1.0, BR2)
        m.bar((-4, 9.8 * s, 18.4), (-0.6, 11.8 * s, 15.8), 1.0, BR2)
    bolts(m, [(1.9, y, 15.0) for y in (-9.4, -5.6, 5.6, 9.4)])
    return worn(m, 3)


def vent(s):
    """A steam vent off the furnace, on her shoulder: a fat brass pot with a
    slotted cap. Pivot: its foot. s: which side its elbow turns in from."""
    m = Model(16, 18, 18)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.bar((0, -6.0 * s, 2.4), (0, 0, 2.4), 1.8, IR2)
    m.fill((r < 4.4) & (Z > 0.6) & (Z < 11), BR)
    for z in (1.4, 5.8, 10.4):
        m.fill((r < 5.1) & (np.abs(Z - z) < 0.8), IR)
    m.fill((r < 3.6) & (Z > 10) & (Z < 13), DA)
    for i in range(4):
        m.bar((3.4 * np.cos(i * 1.57 + 0.8), 3.4 * np.sin(i * 1.57 + 0.8), 11), (3.4 * np.cos(i * 1.57 + 0.8), 3.4 * np.sin(i * 1.57 + 0.8), 14), 0.8, IR2)
    m.fill((r < 4.8 - (Z - 13.4) * 0.9) & (Z > 13.4) & (Z < 16.4), BR2)
    return worn(m, 7)


def cab(empty):
    """The roll cage, and Kell strapped in under it. Her own middle is the
    model's: the pivot is the seat's foot."""
    m = Model(26, 24, 30)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    # the tub
    tub = (rr((X, Y, Z - 3.6), (6.0, 6.6, 3.6), 1.6) < 0)
    m.fill(tub, RE)
    m.fill(tub & (X < 4.6) & (a < 5.0) & (X > -4.4) & (Z > 2.0), 0)
    m.fill(tub & (np.abs(Z - 6.6) < 0.7), BR)
    m.fill((rr((X - 6.2, Y, Z - 3.4), (0.9, 5.0, 2.2), 0.5) < 0), RE2)
    stripes(m, (rr((X - 6.8, Y, Z - 1.6), (0.7, 5.4, 0.9), 0.3) < 0), Y, 1.6)
    for s in (-1, 1):                                                         # a lamp each side of her knees
        m.fill((np.hypot(Y - 4.0 * s, Z - 4.6) < 1.5) & (X > 5.8) & (X < 8.2), IR2)
        m.fill((np.hypot(Y - 4.0 * s, Z - 4.6) < 1.1) & (X > 7.4) & (X < 8.6), LA)
    m.fill(rr((X + 4.2, Y, Z - 9), (0.9, 3.8, 5.6), 0.7) < 0, HI2)              # the seat back
    if not empty:
        # Kell: hide apron over iron, bare arms on the levers, buzzed black hair
        q = (np.abs(X + 1.0) / 2.6) ** 2.4 + (a / 3.8) ** 2.4
        body = (q < 1) & (Z > 2.0) & (Z < 13.0)
        m.fill(body, "gunmetal2")
        m.fill((q < 1.25) & (X > -0.2) & (a < 2.9) & (Z > 2) & (Z < 11.8), HI)
        m.fill((q < 1.3) & (X > -0.2) & (np.abs(a - 2.6) < 0.4) & (Z > 2) & (Z < 11.8), HI2)
        for s in (-1, 1):
            m.fill((np.abs(Y - 2.2 * s) < 0.5) & (q < 1.34) & (Z > 11) & (Z < 13.4), HI2)
            m.dot(-0.8, 4.0 * s, 11.6, "ke_skin", 1.6)
            m.bar((-0.8, 4.3 * s, 11.4), (1.6, 5.0 * s, 8.2), 1.15, "ke_skin" if s > 0 else ST2)      # one arm isn't hers any more
            m.bar((1.6, 5.0 * s, 8.2), (4.6, 4.0 * s, 8.8), 1.0, "ke_skin" if s > 0 else BR)
            m.dot(4.9, 3.9 * s, 9.0, HI2, 1.3)
            m.bar((4.9, 3.9 * s, 5.0), (4.9, 3.9 * s, 10.6), 0.45, ST)
            m.dot(4.9, 3.9 * s, 10.9, WA if s > 0 else HZ, 0.8)
        hx, hz = X + 0.6, Z - 17.2
        h = (np.abs(hx) / 3.2) ** 2.6 + (a / 2.9) ** 2.6 + (np.abs(hz) / 3.9) ** 2.6
        m.fill((np.hypot(X + 0.8, Y) < 1.6) & (Z > 12.4) & (Z < 14.4), "ke_skin2")
        m.fill(h < 1, "ke_skin")
        m.fill((h < 1.12) & (hz > 0.9 + np.clip(hx, -9, 0) * 0.5) & ((hx < 1.6) | (hz > 2.6)), "ke_hair")
        m.fill((h < 1.02) & (hz < -2.7), "ke_skin2")
        m.bar((2.3, 0, 17.4), (3.3, 0, 16.2), 0.6, "ke_skin")
        m.fill((hx > 2.2) & (h < 1.12) & (np.abs(hz + 2.0) < 0.3) & (a < 1.1), "ke_skin2")
        for s in (-1, 1):
            y = Y - 1.35 * s
            m.fill((hx > 2.1) & (h < 1.14) & (np.abs(hz + 0.05) < 0.45) & (np.abs(y) < 0.7), CM)
            m.fill((hx > 2.1) & (h < 1.22) & (np.abs(hz + 0.05) < 0.5) & (np.abs(y) < 0.3), "ke_eye")
            m.fill((hx > 2.1) & (h < 1.26) & (np.abs(hz - 0.95) < 0.35) & (np.abs(y) < 0.95), "ke_hair")
        m.bar((2.6, 1.9, 18.6), (2.7, 1.2, 14.9), 0.25, WO)                          # the scar
        vis = (np.abs(np.hypot(hx * 0.95, Y) - 3.5) < 0.7) & (np.abs(hz - 3.9) < 1.0) & (hx > -1.0)          # a forge visor, pushed up
        m.fill(vis, BR)
        m.fill(vis & (hx > 1.4) & (a < 2.2) & (np.abs(hz - 3.9) < 0.5), "ke_ember")
        for s in (-1, 1):                                                     # straps
            m.bar((-2.4, 1.6 * s, 14.0), (2.0, 1.0 * s, 9.0), 0.4, DA)
        m.fill((np.hypot(Y, Z - 8.6) < 1.1) & (X > 1.4) & (X < 2.8), BR)
    else:
        m.bar((3.6, 3.2, 5.0), (4.9, 4.4, 9.4), 0.45, ST)
        m.bar((3.6, -3.2, 5.0), (4.9, -4.4, 9.4), 0.45, ST)
    # the cage: four posts, a brow with lamps, nothing in front of her face
    lift = 4.0 if empty else 0.0
    for s in (-1, 1):
        m.bar((-4.6, 5.8 * s, 5), (-4.8, 5.4 * s, 22.4), 0.95, IR)
        m.bar((4.6, 6.0 * s, 6), (2.2, 5.7 * s, 23.4 + lift), 0.55, IR)
        m.bar((-4.8, 5.4 * s, 22.4), (2.6, 5.6 * s, 22.4 + lift), 0.95, IR)
        m.bar((-4.7, 5.6 * s, 13), (3.4, 5.9 * s, 15), 0.6, BR2)
    roof = (np.abs(Z - 23.0 - (X + 4.8) * lift / 7.4) < 0.9) & (X > -5.4) & (X < 3.2) & (a < 5.8)
    m.fill(roof, RE)
    m.fill(roof & (np.abs((Y + 40) % 3.2 - 1.6) < 0.7) & (np.abs(X + 1) < 3), IR2)              # slats, so she can see up
    z = 23.6 + lift
    m.fill(rr((X - 3.0, Y, Z - z), (1.1, 5.2, 1.1), 0.6) < 0, IR2)
    if not empty:
        m.fill((np.abs(X - 1.6) < 0.6) & (a < 2.6) & (np.abs(Z - 21.9) < 0.5), LA)          # a cab light, so you can see her face
    for y in (-3.6, -1.2, 1.2, 3.6):
        m.fill((np.hypot(Y - y, Z - z) < 0.85) & (X > 3.4) & (X < 4.8), LA)
    return worn(m, 5)


def hips():
    m = Model(16, 22, 13)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    m.fill(rr((X, Y, Z - 7.0), (4.2, 5.6, 3.2), 1.6) < 0, IR)
    m.fill(rr((X, Y, Z - 10.2), (4.8, 6.0, 1.1), 0.8) < 0, RE2)
    for s in (-1, 1):
        m.fill((np.hypot(X, Z - 6.4) < 3.4) & (np.abs(Y - 6.2 * s) < 1.8), IR2)
        m.fill((np.hypot(X, Z - 6.4) < 1.9) & (np.abs(Y - 8.2 * s) < 1.0), BR)
        on = (rr((Y - 3.8 * s, Z - 5.0), (2.5, 3.6), 0.8) < 0) & (X > 3.0) & (X < 5.2)
        m.fill(on, RE)
        m.fill(on & (Z < 2.8), BR2)
    stripes(m, (a < 1.2) & (X > 3.6) & (X < 5.0) & (Z > 2.4) & (Z < 9), Z, 1.6)
    return worn(m, 7)


def pad():
    """A plate off a hull, still with somebody's number on it."""
    m = Model(20, 18, 16)
    X, Y, Z = m._grid()
    lift = 0.055 * (Y + 2.0) ** 2
    on = (rr((X, Y - 0.8), (6.6, 6.0), 2.2) < 0) & (np.abs(Z - 9.6 + lift) < 1.3)
    m.fill(on, RE)
    m.fill((rr((X, Y - 0.8), (6.9, 6.3), 2.2) < 0) & (rr((X, Y - 0.8), (5.6, 5.0), 1.8) > 0) & (np.abs(Z - 9.4 + lift) < 1.0), RE2)
    m.fill(on & (np.abs(X - 1.6) < 0.7) & (Z > 9 - lift), CM)
    m.fill(on & (np.abs(X + 1.0) < 0.7) & (Z > 9 - lift), CM)
    for x in (-5.2, 5.2):
        for y in (-3.2, 4.4):
            m.dot(x, y, 10.7 - 0.055 * (y + 2) ** 2, BR, 0.8)
    low = (rr((X, Y - 6.2), (5.4, 1.1), 0.7) < 0) & (Z > 1.6) & (Z < 7)
    m.fill(low, RE2)
    m.fill(low & (Z < 2.6), BR2)
    return worn(m, 9, 0.5)


def arm():
    m, x, Y, z, q = limb(10.5, 11, [(0, 3.0, 3.0), (0.3, 2.6, 2.6), (1, 2.4, 2.4)], IR, IR2)
    m.fill((q < 1.5) & (x > 2.6) & (x < 8.6) & (z > -0.6), RE)
    m.fill((q < 1.6) & (np.abs(x - 8.2) < 0.5) & (z > -0.8), BR)
    m.bar((-3.4, 3.6, 3.4), (3.6, 3.2, 3.4), 1.0, ST)                         # the ram that lifts it
    m.bar((-3.4, 3.6, 3.4), (0.0, 3.4, 3.4), 1.5, IR2)
    return worn(m, 11)


def fore():
    m, x, Y, z, q = limb(11.5, 13, [(0, 2.7, 2.7), (0.35, 3.8, 3.8), (0.85, 3.9, 3.9), (1, 3.0, 3.0)], IR, IR2)
    shell = (q < 1.32) & (x > 2.4) & (x < 9.6)
    m.fill(shell, RE)
    m.fill(shell & (np.abs(x - 6) < 0.5), RE2)
    m.fill((q < 1.42) & (np.abs(x - 9.8) < 0.6), BR)
    m.fill((q < 1.42) & (np.abs(x - 2.4) < 0.5), BR2)
    for y in (-1.6, 1.6):
        m.bar((-3, y, 11.0), (4.2, y, 11.0), 0.7, ST2)
    return worn(m, 13)


def fist():
    m = Model(10, 10, 10)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 5), (3.0, 3.2, 3.2), 1.1) < 0, IR2)
    m.fill((rr((X - 0.6, Y, Z - 5), (3.0, 3.6, 1.6), 0.8) < 0), IR)
    for y in (-2.1, 0, 2.1):
        m.bar((2.6, y, 6.6), (3.6, y, 3.6), 0.8, BR2)
    return m


def thigh():
    m, x, Y, z, q = limb(11.0, 12, [(0, 3.2, 3.2), (0.4, 3.0, 3.2), (1, 2.4, 2.4)], IR, IR2)
    m.fill((q < 1.5) & (z > 0.2) & (x > 2.0) & (x < 9.4), RE)
    m.fill((q < 1.6) & (z > 0.2) & (np.abs(x - 2.4) < 0.5), BR2)
    for s in (-1, 1):
        m.bar((-4, 3.7 * s, 4.6), (4.6, 3.1 * s, 4.6), 0.9, ST)
        m.bar((-4, 3.7 * s, 4.6), (0.4, 3.4 * s, 4.6), 1.4, IR2)
    return worn(m, 15)


def shin():
    m, x, Y, z, q = limb(11.0, 13, [(0, 2.6, 2.6), (0.3, 3.2, 3.6), (0.8, 3.6, 4.0), (1, 2.6, 2.6)], IR2, IR2)
    plate = (q < 1.36) & (z > -0.4) & (x > 1.2) & (x < 10.4)
    m.fill(plate, RE)
    m.fill(plate & (np.abs(x - 8.8) < 0.6), BR)
    stripes(m, plate & (x > 9.4), Y, 1.6)
    m.bar((0.4 - 5.5, 0, 10.6), (2.6 - 5.5, 0, 11.4), 1.9, RE2)                     # the knee
    m.bar((-2.6, 0, 1.4), (4.6, 0, 2.2), 1.1, ST2)
    return worn(m, 17)


def foot():
    """Three toes and a heel: it has to stand still under four tons."""
    m = Model(21, 14, 7)
    X, Y, Z = m._grid()
    m.fill(rr((X, Y, Z - 3.0), (4.0, 3.6, 3.0), 1.2) < 0, IR)
    for y, s in ((-3.6, -0.28), (0, 0), (3.6, 0.28)):
        t = Y - y - s * (X - 2) * 0.7
        on = (X > 1) & (X < 8.6) & (np.abs(t) < 1.55) & (Z < np.interp(X, (1, 5, 8.6), (4.6, 3.4, 1.6)))
        m.fill(on, RE if y == 0 else RE2)
        m.fill(on & (X > 7.0), ST2)
    m.fill((X < -2) & (X > -7) & (np.abs(Y) < 2.2) & (Z < 3.0), IR2)
    m.fill((X < -5.6) & (X > -7.2) & (np.abs(Y) < 2.4) & (Z < 2.4), ST2)
    return worn(m, 19)


def hammer(k):
    """A press head on a shaft, along +x from her fist."""
    m = Model(58, 20, 20)
    X, Y, Z = m._grid()
    z = Z - 10
    m.bar((-8, 0, 10), (19, 0, 10), 1.5, IR)
    for x in (-5, 0, 5, 10):
        m.fill((np.hypot(Y, z) < 2.1) & (np.abs(X - x) < 0.7), BR2)
    m.fill((np.hypot(Y, z) < 2.6) & (np.abs(X + 8.4) < 1.2), BR)
    for y in (-1, 1):                                                      # hoses to the ram
        m.bar((-4, 2.2 * y, 11.6), (14, 2.6 * y, 12.0), 0.6, DA)
    hd = rr((X - 21.5, Y, z), (4.8, 5.4, 8.6), 1.2) < 0
    m.fill(hd, IR)
    m.fill(hd & (np.abs(np.abs(z) - 5.4) < 0.6), IR2)
    m.fill((rr((X - 21.5, Y, z), (5.2, 5.8, 1.7), 0.7) < 0), RE)
    m.fill((rr((X - 21.5, Y, z), (5.4, 6.0, 0.5), 0.3) < 0), BR)
    face = (rr((X - 21.5, Y), (5.4, 6.0), 1.0) < 0) & (np.abs(z) > 7.2) & (np.abs(z) < 9.6)
    m.fill(face, ME2 if k else ST2)
    m.fill(face & (np.abs(z) > 8.6), ME if k else ST)
    if k:
        n = noise3(m.g.shape, 5, 4)
        m.fill(hd & (np.abs(z) > 4.4) & (n > 0.48), EM)
        m.fill(hd & (np.abs(z) > 5.8) & (n > 0.56), ME2)
    return m


def claw(k):
    """Three iron fingers for a casting, along +x."""
    m = Model(40, 26, 26)
    c = 13.0
    X, Y, Z = m._grid()
    m.fill((np.hypot(Y, Z - c) < 4.4) & (X > -3) & (X < 3.4), IR2)
    m.fill((np.hypot(Y, Z - c) < 4.8) & (np.abs(X - 2.4) < 0.9), BR)
    out = 8.4 if k else 5.8
    tip = 5.0 if k else 0.9
    for i in range(3):
        t = np.pi / 2 + i * 2 * np.pi / 3
        cs, sn = np.cos(t), np.sin(t)

        def at(x, r):
            return (x, r * cs, c + r * sn)
        m.bar(at(2, 3.4), at(8.4, out), 1.7, RE, 1.5)
        m.bar(at(8.4, out), at(15.6, tip), 1.5, IR, 0.9)
        m.bar(at(13.6, tip + (out - tip) * 0.28), at(16.6, max(0.4, tip - 0.8)), 1.0, ST)
        m.dot(*at(8.4, out), BR, 1.7)
        m.bar(at(1.0, 5.2), at(7.0, out + 1.6), 0.6, ST2)
    return worn(m, 21)


# --------------------------------------------------------------- her foundry


def mould(broken=False):
    """A casting box, two halves clamped, wide in y: it stops a man and a blow."""
    m = Model(24, 48, 30)
    X, Y, Z = m._grid()
    a = np.abs(Y)
    top = 24.0 if not broken else 5 + 6.5 * noise3(m.g.shape, 13, 8)
    on = (rr((X, Y), (6.4, 20.0), 1.4) < 0) & (Z < top)
    m.fill(on, IR)
    m.fill(on & (np.abs(X) < 0.6), DA)
    m.fill(on & (np.abs((Y + 40) % 10 - 5) > 4.1) & (np.abs(X) > 5.2), IR2)
    m.fill(on & (np.abs(Z - 12) < 0.9), IR2)
    if broken:
        m.fill(on & (Z > top - 1.6) & (np.abs(X) < 4.6), EM)
        r = np.random.default_rng(3)
        for _ in range(22):
            x, y, t, l = r.uniform(-9, 9), r.uniform(-20, 20), r.uniform(0, 3.1), r.uniform(1.6, 4.4)
            m.bar((x, y, 0.8), (x + l * np.cos(t), y + l * np.sin(t), 1 + r.random() * 2), 0.9, (IR, IR2, "ke_sand", EM)[r.integers(4)])
        return m
    m.fill((rr((X, Y), (6.8, 20.4), 1.4) < 0) & (np.abs(Z - 23.4) < 1.1), RE2)
    for y in (-13, 0, 13):                                                  # clamps, and the sprues on top
        m.fill((np.abs(X) < 7.6) & (np.abs(Y - y) < 1.6) & (np.abs(Z - 15) < 3.4), BR2)
        m.fill((np.abs(X) < 8.2) & (np.abs(Y - y) < 0.8) & (np.abs(Z - 15) < 2.2), BR)
    for y in (-7, 7):
        r = np.hypot(X, Y - y)
        m.fill((r < 3.4) & (Z > 23) & (Z < 27), IR2)
        m.fill((r < 2.3) & (Z > 25) & (Z < 27.4), ME2)
        m.fill((r < 1.3) & (Z > 25) & (Z < 27.6), ME)
    stripes(m, (np.abs(X) > 6.0) & (np.abs(X) < 7.0) & (a < 20) & (Z < 3), Y)
    return worn(rub(m, (IR,), ST2, 5, 0.66), 6)


def quench(burst=False):
    """A tank of water on four legs, with a shower head for castings."""
    m = Model(40, 40, 62)
    X, Y, Z = m._grid()
    r, t = np.hypot(X, Y), np.arctan2(Y, X)
    if burst:
        jag = 9 + 5 * np.abs(np.sin(t * 4.5)) + 2 * np.sin(t * 7)
        shell = (np.abs(r - 13.6 - Z * 0.12) < 1.2) & (Z < jag)
        m.fill((r < 17.5) & (Z < 0.8), "ke_tank2")
        m.fill((r < 12.6) & (Z < 1.4), "ke_water")
        m.fill(shell, "ke_tank")
        m.fill(shell & (Z > jag - 1.2), ST)
        for i in range(4):
            c, s = np.cos(i * np.pi / 2 + 0.8), np.sin(i * np.pi / 2 + 0.8)
            m.bar((10 * c, 10 * s, 0), (15 * c, 15 * s, 13 - 2 * i), 1.5, IR)
        for i in range(9):
            c, s = np.cos(i * 0.77), np.sin(i * 0.77)
            m.bar((15 * c, 15 * s, 0.8), (17.6 * c - 2 * s, 17.6 * s + 2 * c, 1.4), 1.0, "ke_tank")
        return m
    for i in range(4):
        c, s = np.cos(i * np.pi / 2 + np.pi / 4), np.sin(i * np.pi / 2 + np.pi / 4)
        m.bar((14 * c, 14 * s, 0), (11 * c, 11 * s, 24), 1.7, IR)
        c2, s2 = np.cos((i + 1) * np.pi / 2 + np.pi / 4), np.sin((i + 1) * np.pi / 2 + np.pi / 4)
        m.bar((13 * c, 13 * s, 6), (11.6 * c2, 11.6 * s2, 20), 0.7, ST2)
        m.fill((np.hypot(X - 14 * c, Y - 14 * s) < 2.8) & (Z < 1.4), IR2)
    m.fill((r < 13) & (Z < 1.0), "ke_tank2")
    m.fill((r < 10.6) & (Z < 1.4), "ke_water")
    m.bar((0, 0, 14), (0, 0, 26), 1.6, BR2)
    m.fill((r < 3.6) & (np.abs(Z - 13.4) < 1.0), BR)
    tank = (r < 14.6) & (Z > 23) & (Z < 50)
    m.fill(tank, "ke_tank")
    m.fill(tank & (r > 13.4) & (np.abs((t / (2 * np.pi) * 12) % 1 - 0.5) > 0.45), "ke_tank2")
    for z in (26, 36.5, 47):
        m.fill((r < 15.4) & (r > 13) & (np.abs(Z - z) < 1.0), BR2)
    m.fill((r < 15.2) & (r > 12.6) & (np.abs(Z - 50) < 1.0), IR)
    m.fill((r < 12.8) & (Z > 48) & (Z < 49.6), "ke_water")
    m.fill((np.abs(t) < 0.10) & (r > 14) & (r < 15.4) & (Z > 28) & (Z < 45), "ke_water")               # the level glass
    m.fill((np.abs(np.abs(t) - np.pi / 2) < 0.26) & (r > 14) & (r < 15.0) & (np.abs(Z - 41) < 2.0), CM)
    return m


def stamp():
    """The head of a drop hammer, as it comes down out of the dark."""
    m = Model(48, 48, 46)
    X, Y, Z = m._grid()
    r = np.hypot(X, Y)
    m.fill((rr((X, Y, Z - 9), (18, 18, 8), 2.4) < 0), IR)
    m.fill((rr((X, Y), (18.8, 18.8), 2.4) < 0) & (np.abs(Z - 2.0) < 2.0), ST2)
    stripes(m, (rr((X, Y), (18.6, 18.6), 2.4) < 0) & (np.abs(Z - 7) < 1.6), X + Y, 4)
    m.fill((rr((X, Y, Z - 18), (13, 13, 3), 1.4) < 0), RE)
    m.fill((r < 6.6) & (Z > 18) & (Z < 44), ST2)
    m.fill((r < 5.0) & (Z > 18) & (Z < 46), ST)
    for s in (-1, 1):
        m.bar((13 * s, 13 * s, 18), (13 * s, 13 * s, 44), 1.8, IR2)
        m.bar((13 * s, -13 * s, 18), (13 * s, -13 * s, 44), 1.8, IR2)
    for x in (-10, 10):
        for y in (-10, 10):
            m.dot(x, y, 21, BR, 1.6)
    return worn(rub(m, (IR,), ST2, 8, 0.6), 4)


def stamp_bed():
    m = Model(58, 58, 2)
    X, Y, Z = m._grid()
    box = np.maximum(np.abs(X), np.abs(Y))
    flat = Z < 0.9
    stripes(m, (box < 27) & flat, X + Y, 5)
    m.fill((box < 22.4) & flat, IR2)
    m.fill((box < 21) & (Z < 1.1), ST2)
    m.fill((box < 21) & (Z < 1.2) & ((np.abs((X + 40) % 10 - 5) < 0.5) | (np.abs((Y + 40) % 10 - 5) < 0.5)), IR)
    m.fill((np.abs(np.hypot(X, Y) - 13) < 0.8) & (Z < 1.3), EM)
    m.soft = False
    return m


def ladle(k):
    """Hung by its ears; +x is the lip. k: tipped, and running."""
    m = Model(40, 44, 52)
    X, Y, Z = m._grid()
    c, s = (np.cos(0.75), np.sin(0.75)) if k else (1.0, 0.0)
    zc = 18.0
    u, w = X * c - (Z - zc) * s, X * s + (Z - zc) * c
    r = np.hypot(u, Y)
    out = np.interp(w, (-12, 10), (9.5, 13.5))
    pot = (r < out) & (w > -12) & (w < 11)
    m.fill(pot, IR)
    m.fill(pot & (np.abs(np.abs(w) - 6) < 0.9), BR2)
    m.fill((r < out - 2.0) & (w > 4) & (w < 11), 0)
    m.fill((r < out - 1.6) & (w > 4) & (w < 7.6), ME)
    m.fill((r < out) & (r > out - 2.0) & (w > 9.6) & (w < 11), EM)
    m.fill((u > 11) & (u < 16.5) & (np.abs(Y) < 2.8) & (np.abs(w - 9.4) < 1.6), IR2)
    m.fill((u > 9) & (u < 16.5) & (np.abs(Y) < 1.7) & (w > 9) & (w < 11), ME if k else CR)
    for q in (-1, 1):
        m.fill((np.hypot(u, w - 2) < 2.4) & (np.abs(Y - 14.6 * q) < 2.0), BR)
        m.bar((0, 16 * q, zc + 2), (0, 14.4 * q, 44), 1.4, IR2)
    m.bar((0, -15, 44), (0, 15, 44), 2.0, RE)
    m.bar((0, 0, 44), (0, 0, 51.5), 1.7, ST2)
    return worn(m, 31)


def furnace(k):
    """Bricked into the wall, wide in x, its mouth towards +y (down the room)."""
    m = Model(62, 26, 58)
    X, Y, Z = m._grid()
    a = np.abs(X)
    body = (a < 28) & (Y < 6) & (Y > -12) & (Z < 46 - np.clip(a - 16, 0, 99) * 0.8)
    course = np.floor(Z / 3)
    m.fill(body, "ke_brick")
    m.fill(body & ((np.abs(Z % 3 - 0.2) < 0.4) | (np.abs((X + 100 + course % 2 * 3.5) % 7 - 0.3) < 0.4)), "ke_brick2")
    for x in (-24, 24):
        m.fill((np.abs(X - x) < 1.8) & (Y < 7.4) & (Y > -12) & (Z < 41), IR)
    for z in (4, 38):
        m.fill((a < 27) & (Y > 5) & (Y < 7.2) & (np.abs(Z - z) < 1.6), IR)
    hole = (a < 14) & (Z > 5) & (Z < 22 + np.sqrt(np.clip(14 ** 2 - X ** 2, 0, None)) * 0.7)
    m.fill((a < 16) & (Z > 3.4) & (Z < 24.4 + np.sqrt(np.clip(16 ** 2 - X ** 2, 0, None)) * 0.7) & (Y > 5) & (Y < 7.6), IR2)
    m.fill(hole & (Y > -4), 0)
    n = noise3(m.g.shape, 6, 12)
    m.fill(hole & (Y > -6) & (Y < -3), ME2)
    m.fill(hole & (Y > -6) & (Y < -3) & (n > 0.5), ME)
    m.fill(hole & (Y > -4) & (Z < 9) & (Y < 5), CR)
    m.fill(hole & (Y > -4) & (Z < 9) & (Y < 5) & (n > 0.52), EM)
    m.fill(hole & (Y > -4) & (Z < 9.4) & (Y < 5) & (n > 0.62), ME2)
    z0 = 27 if k else 5
    door = (a < 13.4) & (Z > z0) & (Z < z0 + 26) & (Y > 5.4) & (Y < 8.6)
    m.fill(door, IR)
    m.fill(door & (np.abs((X + 60) % 6 - 3) < 0.7), IR2)
    m.fill(door & (np.abs(Z - z0 - 1.2) < 1.2), EM if not k else ME2)
    m.fill((np.abs(Y - 8.8) < 0.7) & (a < 5) & (np.abs(Z - z0 - 16) < 1.0), BR)
    for x in (-16.5, 16.5):
        m.bar((x, 7.6, 4), (x, 7.6, 54), 1.1, ST2)
    m.fill((np.hypot(X, Z - 51) < 4.6) & (Y > -6) & (Y < 3), BR2)                   # the stack
    return m


def names():
    """Clan crews lost in the dark, a plate each: riveted up by whoever was
    left, some polished every day. Lamps along the foot."""
    m = Model(82, 14, 47)
    X, Y, Z = m._grid()
    a = np.abs(X)
    back = (a < 37) & (np.abs(Y + 1) < 2.6) & (Z < 44 - 0.0045 * X ** 2)
    m.fill(back, IR2)
    m.fill(back & (Z > 41.4 - 0.0045 * X ** 2), IR)
    for x in (-37, 37):
        m.fill((np.abs(X - x) < 2.4) & (np.abs(Y + 0.6) < 3.6) & (Z < 41), RE)
        m.dot(x, -0.6, 42, BR, 2.4)
    r = np.random.default_rng(40)
    for j, z in enumerate(np.arange(11.0, 35, 5.4)):
        x = -34.0 + (j % 2) * 2.4
        while x < 31:
            w = r.uniform(5.0, 9.5)
            if x + w > 35:
                break
            tilt = r.uniform(-0.05, 0.05)
            mat, ink = ((ST2, DA), (BR2, DA), (ST, DA), (BR, HI2), (RE2, CM), (IR, CM))[r.integers(6)]
            c = x + w / 2
            on = (np.abs(X - c) < w / 2 - 0.4) & (np.abs(Z - z - (X - c) * tilt) < 2.2) & (Y > 1.4) & (Y < 2.8)
            m.fill(on, mat)
            for l in (0.8, -0.8):
                on2 = (np.abs(X - c) < w / 2 - 1.4 - r.random()) & (np.abs(Z - z - l - (X - c) * tilt) < 0.4) & (Y > 1.4) & (Y < 3.1)
                m.fill(on2 & (np.floor((X + 90) / 0.5) % 5 != 0), ink)
            x += w + 0.3
    m.fill((a < 39) & (Y > -3.6) & (Y < 6) & (Z < 4), IR)
    m.fill((a < 39) & (Y > -3.6) & (Y < 6) & (np.abs(Z - 4) < 0.6), BR2)
    for i, x in enumerate(np.linspace(-32, 32, 9)):
        h = (1.4, 2.6, 2.0)[i % 3]
        m.fill((np.hypot(X - x, Y - 3.4) < 1.2) & (Z > 4) & (Z < 5 + h), CM if i % 2 else HI)
        m.fill((np.hypot(X - x, Y - 3.4) < 0.7) & (Z > 5 + h) & (Z < 7 + h), LA)
    return m


def ingot():
    m = Model(18, 11, 8)
    X, Y, Z = m._grid()
    on = (np.abs(X) < 7.4 - Z * 0.24) & (np.abs(Y) < 4.2 - Z * 0.24) & (Z < 6)
    m.fill(on, ME2)
    m.fill(on & (Z > 4), ME)
    m.fill(on & (noise3(m.g.shape, 4, 2) > 0.6), EM)
    return m


def puddle(cold):
    """Metal on the floor: running, and gone over."""
    m = Model(44, 44, 3)
    X, Y, Z = m._grid()
    t = np.arctan2(Y, X)
    r = np.hypot(X, Y) / (17.5 + 1.8 * np.sin(t * 3 + 0.6) + 1.3 * np.sin(t * 5 + 2))
    n = noise3(m.g.shape, 5, 21)
    flat = Z < 1.0
    m.fill((r < 1.08) & flat, CR)
    m.fill((r < 1.0) & flat, EM if cold else ME2)
    m.fill((r < 0.92) & flat & (n > (0.55 if cold else 0.42)), CR if cold else ME)
    m.fill((r < 1.0) & flat & (n < 0.30), CR if cold else EM)
    m.fill((np.abs(r - 0.98) < 0.06) & (Z < 1.6), EM)
    m.soft = False
    return m


def gate():
    """A roller shutter's slats, one tile of them."""
    m = Model(17, 8, 34)
    X, Y, Z = m._grid()
    on = (np.abs(X) < 8.2) & (np.abs(Y) < 1.8 + 0.8 * np.abs(np.sin(Z * np.pi / 4))) & (Z < 31)
    m.fill(on, RE2)
    m.fill(on & (np.abs(Z % 4 - 2) < 0.9), RE)
    m.fill(on & (np.abs(Z % 4 - 0.2) < 0.4), IR2)
    stripes(m, (np.abs(X) < 8.2) & (np.abs(Y) < 3.0) & (Z < 3.4), X, 3)
    m.fill((np.abs(X) < 8.2) & (np.abs(Y) < 3.0) & (np.abs(Z - 31.4) < 1.4), IR)
    return worn(m, 41)


def floor():
    """The casting bed: raked sand in a brick kerb, the clan's hammer let into it."""
    m = Model(150, 110, 2)
    X, Y, Z = m._grid()
    flat = Z < 0.9
    e = rr((X, Y), (73, 53), 22)
    m.fill((e < 0) & flat, "ke_brick")
    m.fill((e < 0) & (e > -5) & flat & (np.abs(((np.arctan2(Y, X)) * 30 / np.pi) % 1 - 0.5) > 0.42), "ke_brick2")
    n = noise3(m.g.shape, 10, 6)
    m.fill((e < -5) & flat, "ke_sand")
    m.fill((e < -5) & flat & (np.abs((np.hypot(X, Y * 1.1) + 6 * n) % 7 - 3.5) < 0.9), "ke_sand2")
    m.fill((e < -5) & flat & (n > 0.7), "ke_sand2")
    r = np.hypot(X, Y)
    m.fill((r < 25) & flat, IR2)
    m.fill((np.abs(r - 25) < 1.1) & (Z < 1.1), BR)
    m.fill((np.abs(r - 20.5) < 0.6) & flat, BR2)
    m.fill((np.abs(X) < 2.0) & (Y > -8) & (Y < 16) & flat, RE)
    m.fill((np.abs(Y + 9) < 4.6) & (np.abs(X) < 11.5) & flat, RE)
    m.fill((np.abs(Y + 9) < 4.6) & (np.abs(np.abs(X) - 10.4) < 1.1) & flat, BR)
    m.soft = False
    return m


PARTS = {"vent_l": lambda: vent(-1), "vent_r": lambda: vent(1), "torso_0": lambda: torso(0), "torso_1": lambda: torso(1), "head_0": lambda: cab(0), "head_1": lambda: cab(1), "hips": hips, "pad": pad, "arm": arm, "fore": fore,
         "fist": fist, "thigh": thigh, "shin": shin, "foot": foot, "hammer_0": lambda: hammer(0), "hammer_1": lambda: hammer(1), "claw_0": lambda: claw(0), "claw_1": lambda: claw(1),
         "mould": mould, "mould_x": lambda: mould(True), "quench": quench, "quench_x": lambda: quench(True), "stamp": stamp, "stamp_bed": stamp_bed,
         "ladle_0": lambda: ladle(0), "ladle_1": lambda: ladle(1), "furnace_0": lambda: furnace(0), "furnace_1": lambda: furnace(1), "names": names,
         "ingot": ingot, "puddle_0": lambda: puddle(0), "puddle_1": lambda: puddle(1), "gate": gate, "floor": floor}

if __name__ == "__main__":
    main(PARTS, "vx_kell_", "kell")
